-- 7.0Relink小怪关_服务器
---@class XLevelScript9025_Logic
local XLevelScript9025 = XDlcScriptManager.RegLevelLogicScript(9025, "XLevel9025") -- 注册脚本类到管理器（逻辑脚本注册
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelAudioPlayer = require("Tools/Audio/XRelinkLevelAudioPlayer")
local XRelinkLevelSettlement = require("Level/Common/XRelinkLevelSettlement")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local XRelinkPlayerDefeat = require("Level/Common/XRelinkPlayerDefeat")
local DecisionClusterId = 1001 -- 9025整关复用同一个群组，不随换波卸载或重建。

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
    self._audioPlayer:Init(1200) --  初始化音频播放器
end

function XLevelScript9025:Init() -- 初始化关卡、波次和入场通知；9025～9029同步公共NPC UUID，供其控制端创建可视空气墙，战斗不设置超时失败。 每关重置玩家累计掉线时间。 传送人数复用本关在线宽限记录。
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
    self._waveBuffTargetRatio = 0.5                        -- 每次强化当前存活怪物的比例（0~1），向下取整且最少为1只
    self._waveBuffInterval = 20                            -- 怪物强化检查间隔（秒）
    self._waveBuffMagicIds = { 9901361 } -- 怪物强化Buff对应的MagicId
    self._waveBuffGroups = {}
    self._waveBuffWarningDuration = 5 -- 先预告，再添加狂暴标记。
    self._waveBuffWarningMechanismId = 9025002
    self._shownWaveBuffWarningDeadline = nil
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

function XLevelScript9025:Update(dt) -- 按需处理公共出生传送，继续推进原有关卡、入场和战斗流程。 先按未缩放时间累计玩家掉线时长，再执行原流程。
    self._playerDefeat:Update()
    self._audioPlayer:Update(dt)
    self:UpdateDecisionClusterCleanup(dt)
    self._timer:Update(dt)
    self._currentLevelTime = self._currentLevelTime + dt -- 记录关卡已进行时间
    self:BornTeleportCheck() -- 无玩家变化且未到单人保护节点时，公共Enter直接返回。
    self:UpdateLevelSettlement(dt)                       -- 处理关卡结算逻辑
    self:CheckFirstWaveStart()                           -- 收到有效UI就绪通知后延迟1秒生成首波。
    self:SyncWaveStageInfo()                             -- 首波生成及后续切波后同步当前/最大波次。
    self:UpdateWaveBuffs()                               -- 给怪物上强化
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
function XLevelScript9025:HandleEvent(eventType, eventArgs) -- 事件响应逻辑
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
            if not self:RemoveDecisionClusterMember(npcId) then
                XLog.Error("9025死亡怪物群组清理失败，保留资源并延迟重试，NpcUUID=" .. npcId)
            end
        end
    end
    -- 群组清理不受结算状态影响；原死亡计数和胜负流程保持不变。
    if self._hasLevelSettled then return end
    if eventType == EWorldEvent.NpcDie then
        local npcId = eventArgs.NpcId
        if self._aliveWaveMonsters[npcId] then -- 怪物死亡检测
            self._aliveWaveMonsters[npcId] = nil
            self._aliveWaveMonsterCount = self._aliveWaveMonsterCount - 1
            if self._aliveWaveMonsterCount == 0 then
                if self._currentWave >= #self._waveConfig then
                    self:RebornAllPlayers()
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

function XLevelScript9025:StartWaveBuffs(monsters) -- 只登记主波存活表和强化计时；出生时不指定狂暴怪，增援共享后续筛选。
    if self._hasLevelSettled or next(monsters) == nil then return end
    local group = {
        monsters = monsters,
        lastTargets = {},
        nextTime = self._currentLevelTime + self._waveBuffInterval
    }
    self._waveBuffGroups[#self._waveBuffGroups + 1] = group
end

function XLevelScript9025:UpdateWaveBuffs() -- 定时检查各波次怪物并再次执行强化
    if self._hasLevelSettled or not self._waveBuffGroups then return end
    local activeWarnings = 0
    local warningDeadline = nil
    for i = #self._waveBuffGroups, 1, -1 do
        local group = self._waveBuffGroups[i]
        if group.pendingTargets then
            local validTargets = {}
            if group.pendingWave == self._currentWave then
                for _, npcId in ipairs(group.pendingTargets) do
                    if self._proxy:CheckNpc(npcId) and not self._proxy:IsNpcDead(npcId)
                        and self._proxy:GetNpcBreakState(npcId) ~= 1 then
                        validTargets[#validTargets + 1] = npcId
                    end
                end
            end
            group.pendingTargets = validTargets
            if #validTargets == 0 or self._currentLevelTime >= group.pendingTime then
                for _, npcId in ipairs(validTargets) do
                    group.lastTargets[npcId] = true
                    for _, magicId in ipairs(self._waveBuffMagicIds) do
                        self._proxy:ApplyMagic(npcId, npcId, magicId, 1)
                    end
                end
                group.pendingTargets = nil
            else
                activeWarnings = activeWarnings + 1
                warningDeadline = math.min(warningDeadline or group.pendingTime, group.pendingTime)
            end
        end
        if not group.pendingTargets and self._currentLevelTime >= group.nextTime - self._waveBuffWarningDuration then
            local applyTime = math.max(group.nextTime, self._currentLevelTime + self._waveBuffWarningDuration)
            group.nextTime = applyTime + self._waveBuffInterval
            if self:ApplyWaveBuffs(group, false, false, applyTime) == 0 then
                table.remove(self._waveBuffGroups, i)
            elseif group.pendingTargets then
                activeWarnings = activeWarnings + 1
                warningDeadline = math.min(warningDeadline or group.pendingTime, group.pendingTime)
            end
        end
    end
    self._proxy:SetLevelMemoryInt(self._waveBuffWarningActiveKey, activeWarnings)
    if warningDeadline ~= self._shownWaveBuffWarningDeadline then
        self._shownWaveBuffWarningDeadline = warningDeadline
        if warningDeadline then
            self._proxy:ShowMechanismBar(self._waveBuffWarningMechanismId, math.max(0, warningDeadline - self._currentLevelTime), 0, -10, 0, 0, true, true)
        else
            self._proxy:HideMechanismBar(self._waveBuffWarningMechanismId)
        end
    end
end

---@param group table @ 当前波次的怪物强化记录
---@param isFirstRound boolean @ 是否为波次刷新时的首次强化
---@return number @ 当前存活的候选怪物数量
function XLevelScript9025:ApplyWaveBuffs(group, isFirstRound, skipWarning, applyTime) -- 按优先级选择怪物并施加强化Buff
    local candidates = {}
    local aliveCount = 0
    for npcId in pairs(group.monsters) do
        if self._proxy:CheckNpc(npcId) and not self._proxy:IsNpcDead(npcId) then
            aliveCount = aliveCount + 1
            -- Break=0是正常削韧阶段，Broken=1才是破韧；只排除真正破韧的怪物。
            if self._proxy:GetNpcBreakState(npcId) ~= 1 then
                candidates[#candidates + 1] = {
                    id = npcId,
                    previous = group.lastTargets[npcId] == true,
                    life = self._proxy:GetNpcAttribValue(npcId, ENpcAttrib.Life)
                }
            end
        end
    end
    -- 固定初始顺序后洗牌，排名相同时使用随机顺序。
    table.sort(candidates, function(a, b) return a.id < b.id end)
    for i = #candidates, 2, -1 do
        local j = self._proxy:Random(1, i)
        candidates[i], candidates[j] = candidates[j], candidates[i]
    end
    for i, candidate in ipairs(candidates) do candidate.order = i end
    if not isFirstRound then
        table.sort(candidates, function(a, b)
            if a.previous ~= b.previous then return not a.previous end
            if a.life ~= b.life then return a.life > b.life end
            return a.order < b.order
        end)
    end
    local targetCount = 0
    if #candidates > 0 then
        targetCount = math.max(1, math.min(#candidates, math.floor(#candidates * self._waveBuffTargetRatio)))
    end
    local selected = {}
    for i = 1, targetCount do
        selected[#selected + 1] = candidates[i].id
    end
    group.lastTargets = {}
    if skipWarning then
        for _, npcId in ipairs(selected) do
            group.lastTargets[npcId] = true
            for _, magicId in ipairs(self._waveBuffMagicIds) do
                self._proxy:ApplyMagic(npcId, npcId, magicId, 1)
            end
        end
    elseif #selected > 0 then
        group.pendingTargets = selected
        group.pendingTime = applyTime or (self._currentLevelTime + self._waveBuffWarningDuration)
        group.pendingWave = self._currentWave
        self._waveBuffWarningSerial = self._waveBuffWarningSerial + 1
        self._proxy:SetLevelMemoryInt(self._waveBuffWarningActiveKey, 1)
        self._proxy:SetLevelMemoryInt(self._waveBuffWarningSerialKey, self._waveBuffWarningSerial)
    end
    return aliveCount
end

function XLevelScript9025:CheckPlayerRebornChance(uuid) -- 复用公共模块查询单人或装备复活机会，保留原接口。
    return XRelinkPlayerDefeat.CheckPlayerRebornChance(self._proxy, uuid)
end

function XLevelScript9025:CheckAllPlayerDead() -- 在线及累计掉线不超过15秒的玩家均参与生死和复活检查；超时且当前离线才忽略，全员无法继续战斗时判负。
    return XRelinkPlayerDefeat.CheckAllPlayersDefeated(self._proxy, self._playerDefeat)
end

function XLevelScript9025:RebornAllPlayers() -- 复活所有已死亡的玩家
    for i = 1, #self._playerNpcList do
        local playerNpcId = self._playerNpcList[i]
        if self._proxy:IsNpcDead(playerNpcId)
            and not self._proxy:CheckNpcFullActionState(playerNpcId, ENpcAction.Revive, ENpcReviveSubState.Reviving) then
            self._proxy:ApplyMagic(playerNpcId, playerNpcId, 8060042, 1) -- 参考千子WinStart的复活方式
        end
    end
end

function XLevelScript9025:SettleLevel(isPlayerWin) -- 胜利启动宝箱并先结算本关，无下一关时再结算整场；失败先按当前关卡ID结算本关，再结算整场。
    if self._hasLevelSettled then return end
    self._hasLevelSettled = true
    self._waveBuffGroups = {} -- 结算后取消尚未执行的狂暴发放。
    self._shownWaveBuffWarningDeadline = nil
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

function XLevelScript9025:UpdateLevelSettlement(dt) -- 按公共玩家败北条件检查失败并推进结算；切关继承角色血量、大招能量和团队技能量，目标关极限技次数重置为1。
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
                XRelinkLevelSettlement.SwitchLevel(self._proxy, self._nextLevelId)
            elseif result == XRelinkLevelSettlement.Result.FinishFight then
                self._proxy:FinishFight()
            end
        end
    end
end

return XLevelScript9025
