--v1
---@class XLevelScript9012_logic
local XRelinkLevelAudioPlayer = require("Tools/Audio/XRelinkLevelAudioPlayer")
local XLevelScript9012 = XDlcScriptManager.RegLevelLogicScript(9012, "XLevelLogicScript9012") -- 注册训练场逻辑脚本。

---@param proxy XDlcCSharpFuncs
function XLevelScript9012:Ctor(proxy) -- 构造训练场逻辑脚本并保存代理对象。
    self._proxy = proxy
    ---@type XRelinkLevelAudioPlayer
    self._audioPlayer = XRelinkLevelAudioPlayer.New(proxy) --训练场也启用统一CV调度，否则互动语音不生效且热重载会报file never loaded
end

function XLevelScript9012:Init() -- 初始化白龙Lua开关与其他怪物的Buff开关；1号点为玩家PB1，5号点为训练怪出生点。
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.RelinkTrainingSetMonsterSwitch)

    --必须在任何GenerateNpc/ApplyMagic之前初始化，NPC出生Buff会立即触发音频事件
    self._audioPlayer:Init(1200)
    self._audioPlayer:DisableLegacyChainCastCv()

    self._spawnPoint = {}
    for i = 1, 5 do
        self._spawnPoint[i] = self._proxy:GetSpot(i) -- 1～3为PB1～PB3，4为Center，5为BOSS出生点。
    end
    self._playerNpcList = {}
    self._hasInitializedPlayer = false
    self._monsterNpcList = {}
    self._monsterId = 0
    self._monsterCount = 0
    self._monsterAIActive = false -- 记录客户端最后一次AI开关，初次进入默认关闭，切换怪物时保留。
    self._monsterGroupRadius = 3 -- 多只训练怪围绕5号点分散出生，避免重叠。
    self._whiteDragonMonsterId = 8012 -- 训练白龙沿用Lua事件开关AI。
    self._monsterAIInitDelay = 1 -- 保留白龙出生1秒内的Lua开关初始化。
    self._monsterAIBuffId = 9012001
    self._monsterLockLifeMagicId = 1000446

    local commonNpcId = 1200 -- 公共NPC。
    local commonNpcCamp = ENpcCampType.Camp1
    local commonNpcBornPos = self._spawnPoint[1]
    local commonNpcBornRota = { x = 0, y = 180, z = 0 }

    self:SwitchTrainingMonsters(self._whiteDragonMonsterId, 1) -- 默认仍为一只白龙训练怪。

    self.commonNpc_UUID = self._proxy:GenerateNpc(commonNpcId, commonNpcCamp, commonNpcBornPos, commonNpcBornRota)
    self._proxy:SetTeamWorkSkillActive(true, 300, 5)
    XLog.Debug("开启团队协作系统")
    XLog.Debug("初始化完毕")
end

---@param dt number @ delta time
function XLevelScript9012:Update(dt) -- 维持怪物出生后的AI初始化时序，并等待单名玩家创建完成后初始化出生位置。
    self._audioPlayer:Update(dt)
    self:TryInitializeMonsterAI(dt)
    self:TryInitializePlayer()
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript9012:HandleEvent(eventType, eventArgs) -- 记录训练怪Buff开关并打印状态变化方向，切怪时保留；白龙继续通知Lua AI，忽略旧怪销毁和无关NPC的Buff事件。
    self._audioPlayer:HandleEvent(eventType, eventArgs) --先交给统一CV调度处理战斗/角力/连锁语音事件
    if eventType == EWorldEvent.RelinkTrainingSetMonsterSwitch then
        self:SwitchTrainingMonsters(eventArgs.MonsterId, eventArgs.MonsterCount)
    elseif (eventType == EWorldEvent.NpcAddBuff or eventType == EWorldEvent.NpcRemoveBuff)
        and eventArgs.BuffTableId == self._monsterAIBuffId then
        for _, npcUUID in ipairs(self._monsterNpcList) do
            if npcUUID == eventArgs.NpcUUID then
                local isActivated = eventType == EWorldEvent.NpcAddBuff
                if self._monsterAIActive ~= isActivated then
                    XLog.Debug(string.format("[9012训练场] 怪物AI：%s → %s，怪物ID：%d，NPC UUID：%d",
                        self._monsterAIActive and "开启" or "关闭", isActivated and "开启" or "关闭",
                        self._monsterId, npcUUID))
                end
                self._monsterAIActive = isActivated
                if self._monsterId == self._whiteDragonMonsterId then
                    self:SetMonsterAIActive(self._monsterAIActive)
                end
                return
            end
        end
    end
end

---@param monsterId number @面板传回的Npc表ID。
---@param monsterCount number @本次召唤数量。
function XLevelScript9012:SwitchTrainingMonsters(monsterId, monsterCount) -- 替换训练怪并保持已记录的AI开关；旧怪先移出列表，新怪沿用白龙Lua或其他怪物Buff控制。
    if monsterId <= 0 or monsterCount <= 0 then -- 事件参数由C#提供整数，仅校验配置值为正。
        XLog.Error("训练场怪物切换参数无效")
        return
    end

    if self._monsterId == monsterId and self._monsterCount == monsterCount
        and #self._monsterNpcList == monsterCount then
        return
    end

    local previousMonsters = self._monsterNpcList
    self._monsterNpcList = {} -- 旧怪销毁后的Buff移除不再作为当前训练怪的开关通知。
    for _, npcUUID in ipairs(previousMonsters) do
        self._proxy:DestroyNpc(npcUUID) -- 接口已处理NPC不存在的情况；旧怪全部清除后才生成新怪。
    end
    self.monster_UUID = 0
    self._monsterId = monsterId
    self._monsterCount = monsterCount

    for i = 1, monsterCount do
        local bornPos = self:GetTrainingMonsterBornPosition(i, monsterCount)
        local npcUUID = self._proxy:GenerateNpc(monsterId, ENpcCampType.Camp2, bornPos, { x = 0, y = 180, z = 0 })
        if npcUUID and npcUUID ~= 0 then
            self._monsterNpcList[#self._monsterNpcList + 1] = npcUUID
            self._proxy:SetNpcFaceToPosition(npcUUID, self._spawnPoint[1])
            self._proxy:ApplyMagic(npcUUID, npcUUID, self._monsterLockLifeMagicId, 1)
        else
            XLog.Error("训练场怪物生成失败，怪物ID：" .. monsterId)
        end
    end
    self.monster_UUID = self._monsterNpcList[1] or 0 -- 保留首只训练怪引用。
    --self:SetMonsterAIActive(self._monsterAIActive)
    self._monsterAIInitElapsed = monsterId == self._whiteDragonMonsterId and 0 or nil
    self._proxy:ReapplyEnemyBuffs()
end

function XLevelScript9012:GetTrainingMonsterBornPosition(index, count) -- 单只使用5号原点，多只以该点为中心均匀分散，保持原点位配置不变。
    local center = self._spawnPoint[5]
    if count == 1 then return center end

    local angle = (index - 1) * math.pi * 2 / count
    return { x = center.x + math.sin(angle) * self._monsterGroupRadius,
        y = center.y, z = center.z + math.cos(angle) * self._monsterGroupRadius }
end

function XLevelScript9012:TryInitializePlayer() -- 仅初始化第一名玩家，传送到1号PB1点并面向5号BOSS点，设置99次极限技使用次数。
    if self._hasInitializedPlayer then return end

    self._playerNpcList = self._proxy:GetPlayerNpcList()
    local playerNpcId = self._playerNpcList[1]
    if not playerNpcId or not self._proxy:CheckNpc(playerNpcId) then
        return
    end

    self._proxy:SetNpcPosition(playerNpcId, self._spawnPoint[1])
    self._proxy:SetNpcFaceToPosition(playerNpcId, self._spawnPoint[5])
    self._proxy:StopNpcPerformAnim(playerNpcId)
    self._proxy:SetTeamWorkSkillNpcRemainUseCount(playerNpcId, 99)
    self._hasInitializedPlayer = true
end

function XLevelScript9012:TryInitializeMonsterAI(dt) -- 保留白龙出生1秒内的Lua AI初始化；其他怪物不执行跨帧开关，以自身9012001 Buff为准。
    if self._monsterAIInitElapsed == nil then return end

    self:SetMonsterAIActive(self._monsterAIActive)
    if self._monsterAIInitElapsed >= self._monsterAIInitDelay then
        self._monsterAIInitElapsed = nil
    else
        self._monsterAIInitElapsed = self._monsterAIInitElapsed + dt
    end
end

---@param isActivated boolean
function XLevelScript9012:SetMonsterAIActive(isActivated) -- 白龙沿用Lua事件开关；其他怪物通过添加或移除9012001 Buff开启或关闭整组AI。
    self._monsterAIActive = isActivated
    for _, npcUUID in ipairs(self._monsterNpcList) do
        if self._proxy:CheckNpc(npcUUID) then
            if self._monsterId == self._whiteDragonMonsterId then
                self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, EFightLuaEvent.RelinkSetAIActivate,
                    { NpcUUid = npcUUID, IsActivated = isActivated })
            else
                local hasAIBuff = self._proxy:CheckBuffByKind(npcUUID, self._monsterAIBuffId)
                if isActivated and not hasAIBuff then
                    self._proxy:ApplyMagic(npcUUID, npcUUID, self._monsterAIBuffId, 1)
                elseif not isActivated and hasAIBuff then
                    self._proxy:RemoveBuff(npcUUID, self._monsterAIBuffId)
                end
            end
        end
    end
end

function XLevelScript9012:Terminate() -- 训练场脚本卸载时无需执行额外结算或清理。
    self._audioPlayer:Terminate()
end

return XLevelScript9012
