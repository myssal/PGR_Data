--v3
-- 7.0Relink小怪关_服务器
---@class XLevelScript9025_Logic
---@field _waveBuffLockTargets table<number, boolean> 狂暴锁跟踪：false为未解锁，true为已请求解除破韧锁。
---@field _shownWaveBuffWarningDeadline number 已显示的过载截止时间，0表示没有预告。
local XLevelScript9025 = XDlcScriptManager.RegLevelLogicScript(9025, "XLevel9025") -- 注册脚本类到管理器（逻辑脚本注册
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelAudioPlayer = require("Tools/Audio/XRelinkLevelAudioPlayer")
local XRelinkLevelSettlement = require("Level/Common/XRelinkLevelSettlement")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local XRelinkPlayerDefeat = require("Level/Common/XRelinkPlayerDefeat")
local pairs = pairs
local ipairs = ipairs
local next = next
local min = math.min
local max = math.max
local floor = math.floor
local sort = table.sort
local remove = table.remove
local DecisionClusterId = 1001 -- 9025整关复用同一个群组，不随换波卸载或重建。
local ELITE_MONSTER_KIND = 4
local BROKEN_STATE = 1
local NORMAL_BREAK_STATE = 0
local RAGE_MARKER_BUFF_ID = 9901361
local RAGE_ARMOR_BUFF_ID = 9901362
local RAGE_LOCK_BUFF_ID = 9901363
local RAGE_ELITE_EFFECT_BUFF_ID = 9901367
local _waveBuffCandidates = {}
local _waveBuffCandidatePool = {}
local _waveBuffIsFirstRound = false

---@param a table 原有候选记录。
---@param b table 原有候选记录。
---@return boolean
local function SortWaveBuffNpcId(a, b)
    return a.id < b.id
end

---@param a table 原有候选记录，补充最高仇恨数值。
---@param b table 原有候选记录，补充最高仇恨数值。
---@return boolean
local function SortWaveBuffPriority(a, b)
    if a.Threat ~= b.Threat then
        return a.Threat > b.Threat
    end
    if not _waveBuffIsFirstRound then
        if a.previous ~= b.previous then
            return not a.previous
        end
        if a.life ~= b.life then
            return a.life > b.life
        end
    end
    return a.order < b.order
end

local function GetDecisionClusterMember(proxy, npcId)
    local level = proxy.Level
    local npc = level and level:GetActor(npcId)
    local member = npc and npc.DecisionClusterComponent
    -- NPC可能仍缓存已回收的组件；不能让旧死亡记录操作回池后复用给新怪物的组件。
    if member and member.Actor == npc then return member, npc end
    return nil, npc
end

---@param proxy XDlcCSharpFuncs
function XLevelScript9025:Ctor(proxy) -- 构造计时器、玩家容器、每关掉线累计及原有关卡依赖实例。
    self._proxy = proxy               -- 脚本代理对象，通过它来调用战斗程序开放的函数接口。
    self._timer = Timer.New(proxy)    -- 计时器
    self._playerNpcContainer = XPlayerNpcContainer.New(proxy)
    self._playerDefeat = XRelinkPlayerDefeat.New(proxy)
    self._audioPlayer = XRelinkLevelAudioPlayer.New(proxy)
    self._levelSettlement = XRelinkLevelSettlement.New(proxy)
    self._levelEntry = XRelinkLevelEntry.New(proxy)
    self._waveBuffLockTargets = {}
    self._audioPlayer:Init(1200) --  初始化音频播放器
    self._audioPlayer:DisableLegacyChainCastCv()
end

function XLevelScript9025:Init() -- 初始化关卡、波次和入场通知；9025～9029同步公共NPC UUID，供其控制端创建可视空气墙，战斗不设置超时失败。 每关重置玩家累计掉线时间。 传送人数复用本关在线宽限记录。 重置本关逻辑停用状态。
    self._isLevelLogicStopped = false -- 发起切关前保持结算、掉落及传送门正常运行。
    for npcId in pairs(self._waveBuffLockTargets) do
        self._waveBuffLockTargets[npcId] = nil
    end
    self._playerDefeat:Init()
    --------注册事件-----------------------------------------------------------------------
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)     -- 事件注册：NPC死亡
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) -- 事件注册：NPC上BUFF
    self:InitLevelSpot()                              -- 初始化当前关卡的地图点位
    self:InitWaveConfig()                             -- 初始化当前关卡的怪物波次配置
    self:InitNextLevelID()                            -- 初始化结算后跳转的下一关ID
    ------------------变量初始化-------------------------------------------------------------
    self._levelId = self._proxy:GetCurrentLevelId()   -- 关卡ID,获取本关ID
    self._decisionClusterEnabled = self._levelId >= 9025 and self._levelId <= 9029 -- 9025～9029统一启用群组，主波与增援出生入组，死亡退出。
    if self._decisionClusterEnabled then
        self._decisionClusterDeadMonsters = {}
        self._decisionClusterRemoving = {}
        self._decisionClusterCleanupTime = 0
        self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    end
    if self._levelId >= 9025 and self._levelId <= 9029 then
        self._boundaryLinkNpcMemoryKey = 40008 -- 同步空气墙连线释放者：本关已有公共NPC的UUID。
        self._proxy:SetLevelMemoryInt(self._boundaryLinkNpcMemoryKey, 0)
    end
    self._localPlayer = 0
    self._currentLevelTime = 0
    self._currentWave = 0
    self._lastSyncedWave = 0
    self._maxWave = #self._waveConfig
    self._waveCurrentMemoryKey = 40006 -- 当前主波编号，供Present显示波次提示。
    self._waveMaxMemoryKey = 40007 -- 本关最大主波数，供Present显示波次提示。
    self._hasScheduledFirstWave = false -- 同一房间只允许启动一次首波计时。
    self._aliveWaveMonsters = {}
    self._aliveWaveMonsterCount = 0
    self._monsterCamp = ENpcCampType.Camp2
    self._monsterRot = { x = 0, y = 0, z = 0 }
    self._hasLevelSettled = false
    self._hasFinishedFight = false
    self._teleportedPlayerCount = 0 -- 公共Enter返回的累计出生传送人数。
    self._delayToLoseTime = 3
    self._levelSettleTime = 0
    self._finishFightDelay = 0
    self._waveBuffTargetRatio = 0.5                        -- 每次强化当前存活精英的比例（0~1），向下取整且最少为1只
    self._waveBuffInterval = 20                            -- 怪物强化检查间隔（秒）
    self._waveBuffMagicIds = { 9901361 } -- 怪物强化Buff对应的MagicId
    self._waveBuffGroups = {}
    self._waveBuffWarningDuration = 5 -- 先预告，再添加狂暴标记。
    self._waveBuffWarningMechanismId = 9025002
    self._shownWaveBuffWarningDeadline = 0
    self._waveBuffWarningSerial = 0
    self._waveBuffWarningSerialKey = 40009
    self._waveBuffWarningActiveKey = 40010
    self._proxy:SetLevelMemoryInt(self._waveBuffWarningSerialKey, 0)
    self._proxy:SetLevelMemoryInt(self._waveBuffWarningActiveKey, 0)
    self._levelSettlement:InitPortal(nil, self._playerDefeat)
    self._levelSettlement:InitTreasureChest()
    self._isPlayerWin = false
    self._playerNpcList = self._levelEntry:InitBornTeleport(
        self._playerNpcContainer, self._timer, self, self.TeleportBornPlayer
    )
    ------------------创建公共NPC------------------------------------------------------------
    local commonNpcId = 1200 -- 公共NPC
    local commonNpcCamp = ENpcCampType.Camp1
    local commonNpcBornPos = { x = 0, y = 0, z = 0 }
    local commonNpcBornRota = { x = 0, y = 180, z = 0 }
    self.commonNpc_UUID = self._proxy:GenerateNpc(commonNpcId, commonNpcCamp, commonNpcBornPos, commonNpcBornRota)
    if self._levelId >= 9025 and self._levelId <= 9029 then
        self._proxy:SetLevelMemoryInt(self._boundaryLinkNpcMemoryKey, self.commonNpc_UUID)
    end
    self._proxy:SetTeamWorkSkillActive(true, 300, 5)
    XLog.Warning("开启团队协作系统")
    -----------------------杂项----------------------------------------------------------
    XRelinkLevelEntry.InitLogicSync(self._proxy, true) -- 统一重置入场起播与UI恢复通知，供首波刷怪计时使用。
    self._proxy:SetLevelMemoryInt(40001, 0)
    self._proxy:SetLevelMemoryInt(self._waveCurrentMemoryKey, 0) -- 首波生成前不显示波次提示。
    self._proxy:SetLevelMemoryInt(self._waveMaxMemoryKey, self._maxWave) -- 各子关按实际波次数组长度同步最大波次。
end

function XLevelScript9025:InitLevelSpot() -- 初始化9025地图点位
    self._spawnPoint = {}
    local levelSpot = {
        200001, -- PB1
        200002, -- PB2
        200003, -- PB3
        200004, -- E101
        200005, -- E102
        200006, -- E103
        200007, -- E104
        200008, -- E201
        200009, -- E202
        200010, -- E203
        200011, -- E204
        200012, -- E301
        200013, -- E302
        200014, -- E303
        200015, -- E304
        200016, -- E305
        200017, -- E306
        200018  -- Center
    }
    for i = 1, #levelSpot do
        self._spawnPoint[i] = self._proxy:GetSpot(levelSpot[i])
    end -- 获取关卡编辑器中配置好的点
end

function XLevelScript9025:InitWaveConfig() -- 初始化9025怪物波次配置
    local enemyIdTable = { A = 9913, B = 9911, C = 9916, D = 9912, E = 9914, F = 9915 }
    self._waveConfig = {
        {                                               -- 第一波
            { npcId = enemyIdTable.A, spotIndex = 4 },  -- E101
            { npcId = enemyIdTable.A, spotIndex = 5 },  -- E102
            { npcId = enemyIdTable.D, spotIndex = 6 },  -- E103
            { npcId = enemyIdTable.D, spotIndex = 7 },  -- E104
        },
        {                                               -- 第二波
            { npcId = enemyIdTable.B, spotIndex = 8 },  -- E201
            { npcId = enemyIdTable.C, spotIndex = 9 },  -- E202
            { npcId = enemyIdTable.B, spotIndex = 10 }, -- E203
            { npcId = enemyIdTable.C, spotIndex = 11 }, -- E204
        },
        {                                               -- 第三波
            { npcId = enemyIdTable.A, spotIndex = 12 }, -- E301
            { npcId = enemyIdTable.A, spotIndex = 13 }, -- E302
            { npcId = enemyIdTable.A, spotIndex = 14 }, -- E303
            { npcId = enemyIdTable.D, spotIndex = 15 }, -- E304
            { npcId = enemyIdTable.D, spotIndex = 16 }, -- E305
            { npcId = enemyIdTable.D, spotIndex = 17 }, -- E306
        }
    }
end

function XLevelScript9025:InitNextLevelID() -- 9025～9029统一按连续作战列表确定下一关，无后续关卡时结束战斗。
    self._nextLevelId = XRelinkLevelSettlement.GetNextLevelId(self._proxy)
end


function XLevelScript9025:BornTeleportCheck() -- 复用公共Enter出生规则，仅回填累计人数以保持关卡原有启动条件。
    self._teleportedPlayerCount = self._levelEntry:UpdateBornTeleport()
end

---@param spotIndex number @公共Enter按到达顺序分配的出生点序号，取值1～3。
function XLevelScript9025:TeleportBornPlayer(playerNpcId, spotIndex) -- 设置本关出生点和朝向；出生去重及每关1次极限技规则统一交给公共Enter。
    self._proxy:SetNpcPosition(playerNpcId, self._spawnPoint[spotIndex])
    self._proxy:SetNpcFaceToPosition(playerNpcId, self._spawnPoint[1]) -- 保持现有朝向目标不变。
end

---@param playerNpcId number @目标关中任意一名有效玩家NPC，用于确定团队阵营。
function XLevelScript9025:RestoreInheritedTeamWorkEnergy(playerNpcId) -- 首名玩家生成后恢复上一关团队技能量，并消费继承数据
    XRelinkLevelSettlement.RestoreInheritedTeamWorkEnergy(self._proxy, playerNpcId)
end

function XLevelScript9025:SaveSwitchLevelData() -- 切关前保存团队技能量，角色血量和大招能量由切关接口直接继承
    XRelinkLevelSettlement.SaveSwitchLevelData(self._proxy, self._playerNpcContainer:GetPlayerNpcList())
end

function XLevelScript9025:Update(dt) -- 按需处理公共出生传送，继续推进原有关卡、入场和战斗流程。 先按未缩放时间累计玩家掉线时长，再执行原流程。 切关开始后停止更新，并在本帧切关后立即返回。
    if self._isLevelLogicStopped then return end
    self._playerDefeat:Update()
    self._audioPlayer:Update(dt)
    self:UpdateDecisionClusterCleanup(dt)
    self._timer:Update(dt)
    self._currentLevelTime = self._currentLevelTime + dt -- 记录关卡已进行时间
    self:BornTeleportCheck() -- 无玩家变化且未到单人保护节点时，公共Enter直接返回。
    self:UpdateLevelSettlement(dt)                       -- 处理关卡结算逻辑
    if self._isLevelLogicStopped then return end -- 本帧已发起切关，不再执行后续旧关逻辑。
    self:CheckFirstWaveStart()                           -- 收到有效UI就绪通知后延迟1秒生成首波。
    self:SyncWaveStageInfo()                             -- 首波生成及后续切波后同步当前/最大波次。
    self:UpdateWaveBuffs()                               -- 给怪物上强化
    self:UpdateWaveBuffBrokenLocks()                     -- 正常更新阶段解除破韧期间的狂暴锁，恢复后再补锁。
end

function XLevelScript9025:SyncWaveStageInfo() -- 当前主波变化时同步给Present，避免每帧重复写入关卡记忆。
    if self._currentWave == self._lastSyncedWave then return end
    self._lastSyncedWave = self._currentWave
    self._proxy:SetLevelMemoryInt(self._waveCurrentMemoryKey, self._currentWave)
end

-- 确认通知来自本关在场玩家；任意一人恢复UI即可启动1秒计时，其他通知不重复安排。
function XLevelScript9025:CheckFirstWaveStart()
    if self._hasLevelSettled or self._hasScheduledFirstWave or self._currentWave ~= 0 then return end
    local hasReadyPlayer, readyNpcId = self._proxy:TryGetBBInt(XVarDomain.Level, 0, XRelinkLevelEntry.EnterUIReadyBBKey)
    if not hasReadyPlayer or readyNpcId == 0 then return end
    for _, playerNpcId in ipairs(self._playerNpcList or {}) do
        if playerNpcId == readyNpcId and self._proxy:CheckNpc(playerNpcId) then
            self._hasScheduledFirstWave = true
            self._timer:Schedule(XRelinkLevelEntry.MobFirstWaveDelay, self, self.SpawnEnemy)
            return
        end
    end
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript9025:HandleEvent(eventType, eventArgs) -- 转发玩家和音频事件，处理群组与怪物死亡；末波胜利只进入结算，由公共入口统一复活。 切关开始后忽略事件，不再转发给关卡模块。
    if self._isLevelLogicStopped then return end
    self._playerNpcContainer:HandleEvent(eventType, eventArgs)
    self._audioPlayer:HandleEvent(eventType, eventArgs)     -- 音频播放事件监听
    if self._decisionClusterEnabled then
        if eventType == EWorldEvent.StateTreeTask
            and eventArgs.EventName == "DecisionClusterReturn"
            and (self._aliveWaveMonsters[eventArgs.NpcUUID]
                or self._decisionClusterDeadMonsters[eventArgs.NpcUUID]) then
            local succeeded = self:ReturnDecisionClusterTokens(eventArgs.NpcUUID)
            self._proxy:SetStateTreeTaskContext(eventArgs.ContextId,
                succeeded and EStateTreeRunStatus.Succeeded or EStateTreeRunStatus.Failed)
        elseif eventType == EWorldEvent.EnterFullChainHyperCompute then
            for npcId in pairs(self._aliveWaveMonsters) do
                if not self:ReturnDecisionClusterTokens(npcId) then
                    XLog.Error("9025连锁超算群组资源归还失败，NpcUUID=" .. npcId)
                end
            end
        elseif eventType == EWorldEvent.NpcDie and self._aliveWaveMonsters[eventArgs.NpcId] then
            local npcId = eventArgs.NpcId
            self._decisionClusterDeadMonsters[npcId] = true
            self:RemoveDecisionClusterMember(npcId)
        end
    end
    -- 群组清理不受结算状态影响；原死亡计数和胜负流程保持不变。
    if eventType == EWorldEvent.NpcDie then
        self._waveBuffLockTargets[eventArgs.NpcId] = nil
    end
    if self._hasLevelSettled then return end
    if eventType == EWorldEvent.NpcAddBuff then
        local buffId = eventArgs.BuffTableId
        local npcId = eventArgs.NpcUUID
        if (buffId == RAGE_MARKER_BUFF_ID or buffId == RAGE_ARMOR_BUFF_ID or buffId == RAGE_LOCK_BUFF_ID or buffId == RAGE_ELITE_EFFECT_BUFF_ID)
            and self._aliveWaveMonsters[npcId] and self._proxy:CheckNpc(npcId)
            and not self._proxy:IsNpcDead(npcId) and self._proxy:GetNpcKind(npcId) == ELITE_MONSTER_KIND then
            -- 回调仅登记；新的实际锁允许再次解锁，重复标记或特效不覆盖已发出的解锁请求。
            if buffId == RAGE_LOCK_BUFF_ID or self._waveBuffLockTargets[npcId] == nil then
                self._waveBuffLockTargets[npcId] = false
            end
        end
    elseif eventType == EWorldEvent.NpcDie then
        local npcId = eventArgs.NpcId
        if self._aliveWaveMonsters[npcId] then -- 怪物死亡检测
            self._aliveWaveMonsters[npcId] = nil
            self._aliveWaveMonsterCount = self._aliveWaveMonsterCount - 1
            if self._aliveWaveMonsterCount == 0 then
                if self._currentWave >= #self._waveConfig then
                    self:SettleLevel(true)
                else
                    self:SpawnEnemy()
                end
            end
        end
    end
end

function XLevelScript9025:EnsureDecisionCluster()
    if not self._decisionClusterEnabled then return true end
    -- 只检查群组管理器存在；具体群组由怪物入组时自动加载。
    local level = self._proxy.Level
    return level ~= nil and level.DecisionClusterManager ~= nil
end

function XLevelScript9025:JoinDecisionCluster(npcId)
    local member = GetDecisionClusterMember(self._proxy, npcId)
    if not member or self._proxy:IsNpcDead(npcId) then return false end
    if member.IsValid and member.ClusterId == DecisionClusterId then return true end
    return member:SetClusterId(DecisionClusterId)
end

function XLevelScript9025:RegisterDecisionClusterMonster(npcId)
    if not self._decisionClusterEnabled then return true end
    if not self:JoinDecisionCluster(npcId) then
        XLog.Error("9025怪物群组绑定失败，NpcUUID=" .. npcId)
        return false
    end
    -- 入组后初始化一次业务权重；技能概率由状态树在申请Token前选择。
    self._proxy:SetClusterSkillWeightUpper(npcId, 50)
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, npcId)
    return true
end

function XLevelScript9025:ReturnDecisionClusterTokens(npcId)
    local member = GetDecisionClusterMember(self._proxy, npcId)
    if not member or self._decisionClusterRemoving[member] then return true end
    if not member.IsValid then return member.ClusterId == nil end
    -- ReturnAllToken空申请也返回false；没有许可/使用/占用残留时视为幂等成功。
    return member:ReturnAllToken() or not member:HasPermitRequest()
end

function XLevelScript9025:RemoveDecisionClusterMember(npcId)
    local member, npc = GetDecisionClusterMember(self._proxy, npcId)
    if not member then
        self._decisionClusterDeadMonsters[npcId] = nil
        self._proxy:UnregisterEventByTarget(EWorldEvent.StateTreeTask, npcId)
        return true
    end
    if self._decisionClusterRemoving[member] then return true end
    self._decisionClusterRemoving[member] = true
    -- 停止树、清理申请与Token，再用已有组件生命周期退出群组权重统计。
    local ok, result = pcall(function()
        if npc.StateTreeComponent then npc.StateTreeComponent:StopTree() end
        if npc.LevelPlayStateTreeComponent then npc.LevelPlayStateTreeComponent:StopTree() end
        if member.IsValid then
            if not member:ReturnAllToken() and member:HasPermitRequest() then return false end
        elseif member.ClusterId ~= nil then
            return false
        end
        return npc:RemoveComponent(member)
    end)
    self._decisionClusterRemoving[member] = nil
    if not ok then
        XLog.Error("9025死亡怪物群组清理异常，NpcUUID=" .. npcId .. "：" .. tostring(result))
        return false
    end
    if result then
        self._decisionClusterDeadMonsters[npcId] = nil
        self._proxy:UnregisterEventByTarget(EWorldEvent.StateTreeTask, npcId)
    end
    return result
end

function XLevelScript9025:UpdateDecisionClusterCleanup(dt)
    if not self._decisionClusterEnabled or next(self._decisionClusterDeadMonsters) == nil then return end
    self._decisionClusterCleanupTime = self._decisionClusterCleanupTime + dt
    if self._decisionClusterCleanupTime < 1 then return end
    self._decisionClusterCleanupTime = 0
    for npcId in pairs(self._decisionClusterDeadMonsters) do
        self:RemoveDecisionClusterMember(npcId)
    end
end

function XLevelScript9025:SpawnEnemy() -- 生成下一波怪物，同步面向场地中心的朝向，并登记强化组。
    if self._hasLevelSettled or self._aliveWaveMonsterCount > 0 then return end

    local nextWave = self._currentWave + 1
    local waveConfig = self._waveConfig[nextWave]
    if not waveConfig then
        return
    end
    if not self:EnsureDecisionCluster() then
        XLog.Error("9025第" .. nextWave .. "波群组管理器未就绪，未生成怪物")
        return
    end
    self._currentWave = nextWave

    self._aliveWaveMonsters = {}
    self._aliveWaveMonsterCount = 0
    for _, monsterConfig in ipairs(waveConfig) do
        local npcId = self._proxy:GenerateNpc(monsterConfig.npcId, self._monsterCamp, self._spawnPoint[monsterConfig.spotIndex], self._monsterRot)
        self._proxy:SetNpcRotation(
            npcId,
            self._proxy:GetNpcOffsetRotation(npcId, self._spawnPoint[18], { x = 0, y = 0, z = 0 }, true)
        ) -- 面向200018中心点，并将朝向同步给怪物控制端。
        self:RegisterDecisionClusterMonster(npcId) -- 只处理实际战斗怪物，公共NPC和玩家不入组。
        self._aliveWaveMonsters[npcId] = true
        self._aliveWaveMonsterCount = self._aliveWaveMonsterCount + 1
    end
    XLog.Debug("召唤第" .. self._currentWave .. "波怪物，数量：" .. self._aliveWaveMonsterCount)
    self:StartWaveBuffs(self._aliveWaveMonsters)
end

---@param monsters table<number, boolean> 当前主波存活怪物表，增援仍共享此表。
---@return nil
function XLevelScript9025:StartWaveBuffs(monsters) -- 仅有存活精英的波次登记狂暴窗口，纯小怪波次不显示过载预告。
    if self._hasLevelSettled then
        return
    end
    local hasElite = false
    for npcId in pairs(monsters) do
        if self._proxy:CheckNpc(npcId) and not self._proxy:IsNpcDead(npcId) and self._proxy:GetNpcKind(npcId) == ELITE_MONSTER_KIND then
            hasElite = true
            break
        end
    end
    if not hasElite then
        return
    end
    local group = {
        monsters = monsters,
        lastTargets = {},
        pendingTargets = {},
        pendingTime = false,
        nextTime = self._currentLevelTime + self._waveBuffInterval
    }
    self._waveBuffGroups[#self._waveBuffGroups + 1] = group
end

---@return nil
function XLevelScript9025:UpdateWaveBuffs() -- 定时检查存活精英；破韧不取消预告或狂暴发放。
    if self._hasLevelSettled or not self._waveBuffGroups then
        return
    end
    local activeWarnings = 0
    local warningDeadline = 0
    for i = #self._waveBuffGroups, 1, -1 do
        local group = self._waveBuffGroups[i]
        local pendingTargets = group.pendingTargets
        if group.pendingTime then
            for targetIndex = #pendingTargets, 1, -1 do
                local npcId = pendingTargets[targetIndex]
                if group.pendingWave ~= self._currentWave or not self._proxy:CheckNpc(npcId)
                    or self._proxy:IsNpcDead(npcId) or self._proxy:GetNpcKind(npcId) ~= ELITE_MONSTER_KIND then
                    remove(pendingTargets, targetIndex)
                end
            end
            if #pendingTargets == 0 or self._currentLevelTime >= group.pendingTime then
                for _, npcId in ipairs(pendingTargets) do
                    group.lastTargets[npcId] = true
                    for _, magicId in ipairs(self._waveBuffMagicIds) do
                        self._proxy:ApplyMagic(npcId, npcId, magicId, 1)
                    end
                end
                for targetIndex = #pendingTargets, 1, -1 do
                    pendingTargets[targetIndex] = nil
                end
                group.pendingTime = false
            else
                activeWarnings = activeWarnings + 1
                if warningDeadline == 0 then
                    warningDeadline = group.pendingTime
                else
                    warningDeadline = min(warningDeadline, group.pendingTime)
                end
            end
        end
        if not group.pendingTime and self._currentLevelTime >= group.nextTime - self._waveBuffWarningDuration then
            local applyTime = max(group.nextTime, self._currentLevelTime + self._waveBuffWarningDuration)
            group.nextTime = applyTime + self._waveBuffInterval
            if self:ApplyWaveBuffs(group, false, false, applyTime) == 0 then
                remove(self._waveBuffGroups, i)
            elseif group.pendingTime then
                activeWarnings = activeWarnings + 1
                if warningDeadline == 0 then
                    warningDeadline = group.pendingTime
                else
                    warningDeadline = min(warningDeadline, group.pendingTime)
                end
            end
        end
    end
    self._proxy:SetLevelMemoryInt(self._waveBuffWarningActiveKey, activeWarnings)
    if warningDeadline ~= self._shownWaveBuffWarningDeadline then
        self._shownWaveBuffWarningDeadline = warningDeadline
        if warningDeadline > 0 then
            self._proxy:ShowMechanismBar(self._waveBuffWarningMechanismId, max(0, warningDeadline - self._currentLevelTime), 0, -10, 0, 0, true, true)
        else
            self._proxy:HideMechanismBar(self._waveBuffWarningMechanismId)
        end
    end
end

---@param group table @ 当前波次的怪物强化记录
---@param isFirstRound boolean @ 是否为波次刷新时的首次强化
---@param skipWarning boolean 是否跳过预告直接发放。
---@param applyTime number|nil 预告结束的关卡时间。
---@return number 当前存活的候选精英数量。
function XLevelScript9025:ApplyWaveBuffs(group, isFirstRound, skipWarning, applyTime) -- 按优先级选择怪物并施加强化Buff
    local candidates = _waveBuffCandidates
    for i = #candidates, 1, -1 do
        candidates[i] = nil
    end
    local aliveCount = 0
    for npcId in pairs(group.monsters) do
        if self._proxy:CheckNpc(npcId) and not self._proxy:IsNpcDead(npcId) and self._proxy:GetNpcKind(npcId) == ELITE_MONSTER_KIND then
            aliveCount = aliveCount + 1
            local targetNpcId = self._proxy:GetMaxThreatValueNpc(npcId)
            local threatValue = 0
            if targetNpcId ~= 0 then
                threatValue = self._proxy:GetThreatValue(npcId, targetNpcId)
            end
            -- 候选只用于本次同步排序；破韧精英仍正常参加选择。
            if not _waveBuffCandidatePool[aliveCount] then
                _waveBuffCandidatePool[aliveCount] = {}
            end
            local candidate = _waveBuffCandidatePool[aliveCount]
            candidate.id = npcId
            candidate.previous = group.lastTargets[npcId] == true
            candidate.life = self._proxy:GetNpcAttribValue(npcId, ENpcAttrib.Life)
            candidate.Threat = threatValue
            candidates[#candidates + 1] = candidate
        end
    end
    -- 固定初始顺序后洗牌，排名相同时使用随机顺序。
    sort(candidates, SortWaveBuffNpcId)
    for i = #candidates, 2, -1 do
        local j = self._proxy:Random(1, i)
        candidates[i], candidates[j] = candidates[j], candidates[i]
    end
    for i, candidate in ipairs(candidates) do
        candidate.order = i
    end
    _waveBuffIsFirstRound = isFirstRound
    sort(candidates, SortWaveBuffPriority)
    local targetCount = 0
    if #candidates > 0 then
        targetCount = max(1, min(#candidates, floor(#candidates * self._waveBuffTargetRatio)))
    end
    local selected = group.pendingTargets
    for i = #selected, 1, -1 do
        selected[i] = nil
    end
    for i = 1, targetCount do
        selected[#selected + 1] = candidates[i].id
    end
    for npcId in pairs(group.lastTargets) do
        group.lastTargets[npcId] = nil
    end
    group.pendingTime = false
    if skipWarning then
        for _, npcId in ipairs(selected) do
            group.lastTargets[npcId] = true
            for _, magicId in ipairs(self._waveBuffMagicIds) do
                self._proxy:ApplyMagic(npcId, npcId, magicId, 1)
            end
        end
    elseif #selected > 0 then
        group.pendingTime = applyTime or (self._currentLevelTime + self._waveBuffWarningDuration)
        group.pendingWave = self._currentWave
        self._waveBuffWarningSerial = self._waveBuffWarningSerial + 1
        self._proxy:SetLevelMemoryInt(self._waveBuffWarningActiveKey, 1)
        self._proxy:SetLevelMemoryInt(self._waveBuffWarningSerialKey, self._waveBuffWarningSerial)
    end
    for i = #candidates, 1, -1 do
        candidates[i] = nil
    end
    return aliveCount
end

---@return nil
function XLevelScript9025:UpdateWaveBuffBrokenLocks() -- 只增删狂暴专属锁，不强制恢复韧性，也不改变其他锁。
    if self._hasLevelSettled then
        return
    end
    for npcId, unlocked in pairs(self._waveBuffLockTargets) do
        if not self._aliveWaveMonsters[npcId] or not self._proxy:CheckNpc(npcId)
            or self._proxy:IsNpcDead(npcId) or self._proxy:GetNpcKind(npcId) ~= ELITE_MONSTER_KIND then
            self._waveBuffLockTargets[npcId] = nil
        elseif not self._proxy:CheckBuffByKind(npcId, RAGE_MARKER_BUFF_ID)
            and not self._proxy:CheckBuffByKind(npcId, RAGE_ARMOR_BUFF_ID)
            and not self._proxy:CheckBuffByKind(npcId, RAGE_ELITE_EFFECT_BUFF_ID) then
            -- 9904施放时会先删标记，因此同时核对霸体及特效；全部消失才视为狂暴结束。
            self._waveBuffLockTargets[npcId] = nil
        else
            local breakState = self._proxy:GetNpcBreakState(npcId)
            if breakState == BROKEN_STATE then
                if not unlocked and self._proxy:CheckBuffByKind(npcId, RAGE_LOCK_BUFF_ID) then
                    -- 先标记请求状态，等待远端同步期间不逐帧重复发送。
                    self._waveBuffLockTargets[npcId] = true
                    self._proxy:RemoveBuffByKindAndCount(npcId, RAGE_LOCK_BUFF_ID, 0)
                end
            elseif breakState == NORMAL_BREAK_STATE and unlocked and not self._proxy:CheckBuffByKind(npcId, RAGE_LOCK_BUFF_ID) then
                -- 若移除请求尚未同步，保留等待记录；看到锁消失后才补回。
                self._waveBuffLockTargets[npcId] = false
                self._proxy:ApplyMagic(npcId, npcId, RAGE_LOCK_BUFF_ID, 1)
            end
        end
    end
end

function XLevelScript9025:CheckPlayerRebornChance(uuid) -- 复用公共模块查询单人或装备复活机会，保留原接口。
    return XRelinkPlayerDefeat.CheckPlayerRebornChance(self._proxy, uuid)
end

function XLevelScript9025:CheckAllPlayerDead() -- 在线及累计掉线不超过15秒的玩家均参与生死和复活检查；超时且当前离线才忽略，全员无法继续战斗时判负。
    return XRelinkPlayerDefeat.CheckAllPlayersDefeated(self._proxy, self._playerDefeat)
end

function XLevelScript9025:RebornAllPlayers() -- 保留原关卡入口，统一通过公共模块直接复活当前全队死亡玩家。
    XRelinkLevelSettlement.RebornAllPlayers(self._proxy)
end

function XLevelScript9025:SettleLevel(isPlayerWin) -- 胜利启动宝箱，由公共结算入口复活死亡玩家再结算本关及必要的整场；失败保持原流程。
    if self._hasLevelSettled then return end
    self._hasLevelSettled = true
    self._waveBuffGroups = {} -- 结算后取消尚未执行的狂暴发放。
    for npcId in pairs(self._waveBuffLockTargets) do
        self._waveBuffLockTargets[npcId] = nil
    end
    self._shownWaveBuffWarningDeadline = 0
    self._proxy:HideMechanismBar(self._waveBuffWarningMechanismId)
    self._proxy:SetLevelMemoryInt(self._waveBuffWarningActiveKey, 0)
    self._isPlayerWin = isPlayerWin

    self._levelSettleTime = self._currentLevelTime
    self._finishFightDelay = self._delayToLoseTime
    self._proxy:SetLevelMemoryInt(40001, isPlayerWin and 1 or 2) --传参给UI脚本
    -- self._proxy:SetLevelMemoryInt(133027, isPlayerWin and 1 or 0)   等确定需要时再启用
    if isPlayerWin then
        for i = 1, #self._playerNpcList do
            self._proxy:ApplyMagic(self._playerNpcList[i], self._playerNpcList[i], 9001021) -- 胜利后全队无敌
        end
        self._audioPlayer:PlayAudioFightWin()
        self._levelSettlement:StartTreasureChest(self._nextLevelId)
    else
        for npcId, _ in pairs(self._aliveWaveMonsters) do
            if self._proxy:CheckNpc(npcId) then
                self._proxy:ApplyMagic(npcId, npcId, 9001022) -- 失败后锁定存活怪物血量
            end
        end
        self._audioPlayer:PlayAudioFightLose()
    end
    XRelinkLevelSettlement.Settle(self._proxy, isPlayerWin, self._nextLevelId)
end

function XLevelScript9025:UpdateLevelSettlement(dt) -- 按公共玩家败北条件检查失败并推进结算；切关继承角色血量、大招能量和团队技能量，目标关极限技次数重置为1。 保存继承数据后先停用旧关逻辑，再发起全队切关。
    if not self._hasLevelSettled then
        if self:CheckAllPlayerDead() then -- 每帧检查含15秒掉线宽限的公共判负条件。
            self:SettleLevel(false)
        end
    end
    if self._hasLevelSettled and not self._hasFinishedFight then
        local result
        if self._isPlayerWin then
            result = self._levelSettlement:Update(dt)
        elseif self._currentLevelTime - self._levelSettleTime >= self._finishFightDelay then
            result = XRelinkLevelSettlement.Result.FinishFight
        end
        if result then
            self._hasFinishedFight = true
            if result == XRelinkLevelSettlement.Result.SwitchLevel then
                self:SaveSwitchLevelData()
                self._isLevelLogicStopped = true -- 先屏蔽切关中同步派发的新房间事件。
                XRelinkLevelSettlement.SwitchLevel(self._proxy, self._nextLevelId)
            elseif result == XRelinkLevelSettlement.Result.FinishFight then
                self._proxy:FinishFight()
            end
        end
    end
end

return XLevelScript9025
