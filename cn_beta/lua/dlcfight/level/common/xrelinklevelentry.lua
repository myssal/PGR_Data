--v1
-- Relink小怪关与BOSS关共用的入场流程和配置；时间单位均为秒，各时间参数的起止节点见字段备注。
---@class XRelinkLevelEntry
local XRelinkLevelEntry = XClass(nil, "XRelinkLevelEntry")
local XRelinkLevelSettlement = require("Level/Common/XRelinkLevelSettlement")

XRelinkLevelEntry.EnterStartedBBKey = 9025011 -- 关卡黑板：任一客户端实际起播入场特效后置true，BOSS据此开始开战计时。

XRelinkLevelEntry.EnterUIReadyBBKey = 9025010 -- 关卡黑板：任一玩家恢复入场UI后写入自己的NPC ID，供服务端确认。
XRelinkLevelEntry.MobFirstWaveDelay = 1 -- 从服务端确认任一玩家UI已恢复开始，到生成小怪关首波怪物的延迟。
XRelinkLevelEntry.BossAIStartDelay = 1 -- 从服务端确认任一玩家UI已恢复开始，到给BOSS施加开启AI Magic的延迟。
XRelinkLevelEntry.BossAIStartMagicId = 9012001 -- UI恢复延迟结束后由服务端给BOSS施加的开启AI Magic。
XRelinkLevelEntry.PlayerFadeMagicId = 9022002 -- 每名玩家开始淡入时施加的数码构建特效Magic。
XRelinkLevelEntry.PlayerFadeSoundMagicId = 902200800 -- 9022008导出的音效主Magic：22000029，全端播放；直接执行一次，避免外层3秒Buff结束时重复播放。
XRelinkLevelEntry.CameraAlignDistance = 1 -- 玩家水平位置距离任一出生点不超过该值时，视为服务端出生传送已同步完成。

XRelinkLevelEntry.Normal = {
    screenEffectId = 900101, -- 正常进入时播放的屏幕特效ID。
    screenEffectStartDelay = 0.3, -- 从首次关卡Update开始，到播放正常进入屏幕特效的延迟；当前Relink加载关闭在Update前同步完成。
    centerEffectDelay = 0.5, -- 从屏幕特效实际起播开始，到在有效玩家出生点中心创建关卡特效的延迟。
    playerFadeDelay = 2.3, -- 从屏幕特效实际起播开始，到恢复第一名玩家模型并开始淡入的延迟。
    secondPlayerFadeDelay = 0.3, -- 从第一名玩家开始淡入，到第二名玩家开始淡入的延迟。
    thirdPlayerFadeDelay = 0.3, -- 从第二名玩家开始淡入，到第三名玩家开始淡入的延迟。
    playerFadeDuration = 0.5, -- 从玩家开始淡入，到淡入完成的持续时间。
    screenEndTime = 3, -- 从屏幕特效实际起播开始，到移除屏幕特效和中心关卡特效的时间。
    timelineStartTime = 3.5, -- 从屏幕特效实际起播开始，到触发或请求BOSS入场Timeline；无动作时直接恢复玩家UI的延迟。
}
XRelinkLevelEntry.Switch = {
    screenEffectId = 900103, -- 切关进入时播放的屏幕特效ID；本方式不配置中心特效延迟，因此不会创建中心关卡特效。
    screenEffectStartDelay = 0, -- 从首次关卡Update开始，到播放切关进入屏幕特效的延迟；0表示首次Update立即起播。
    playerFadeDelay = 1, -- 从屏幕特效实际起播开始，到恢复第一名玩家模型并开始淡入的延迟。
    secondPlayerFadeDelay = 0.2, -- 从第一名玩家开始淡入，到第二名玩家开始淡入的延迟。
    thirdPlayerFadeDelay = 0.1, -- 从第二名玩家开始淡入，到第三名玩家开始淡入的延迟。
    playerFadeDuration = 1, -- 从玩家开始淡入，到淡入完成的持续时间。
    screenEndTime = 2.5, -- 从屏幕特效实际起播开始，到移除屏幕特效的时间。
    timelineStartTime = 2.5, -- 从屏幕特效实际起播开始，到触发或请求BOSS入场Timeline；无动作时直接恢复玩家UI的延迟。
}
XRelinkLevelEntry.CenterEffectName = "FxBlockedBarBlull01" -- 正常进入时创建的中心关卡特效资源名，生成位置由关卡指定点位或有效玩家出生点中心确定。
XRelinkLevelEntry.CenterEffectHeightOffset = 0.1 -- 中心特效相对生成点的Y轴高度偏移（米）：正数向上，负数向下；0保持生成点高度，独立于水平位置偏移。
XRelinkLevelEntry.CenterEffectRefId = 9025005 -- 中心关卡特效的脚本引用ID，与结算传送门、宝箱的9025001～9025004区分。

-- 所有有Timeline的BOSS共用白龙现有节奏且不创建中心特效；关卡覆写不会修改此公共表。
XRelinkLevelEntry.Timeline = {
    bossPlayerEntryTime = 4.4, -- Normal：从BOSS动作实际起播到接入玩家表现；Switch立即接入，不使用此等待。
    bossCameraStopDelay = 6, -- Normal/Switch共用镜头截止参考秒数；关卡需显式填写，nil或负数禁用，0立即停止，只停镜头不打断动作。
    Normal = { screenEffectStartDelay = 0, playerFadeDelay = 2, screenEndTime = 2.7, timelineStartTime = 3.2 },
    Switch = {}, -- 玩家淡入和UI恢复时间统一由bossPlayerEntryTime加Normal对应时间计算，其余沿用公共Switch。
}
XRelinkLevelEntry.TimelineSync = {
    readyBBKey = 9025012, playerEntryMemoryKey = 50002, aiStateMemoryKey = 50003,
    cameraStopMemoryKey = 50004,
    timingMemoryKeys = {
        screenEffectId = 50010, screenEffectStartDelay = 50011,
        playerFadeDelay = 50013, secondPlayerFadeDelay = 50014, thirdPlayerFadeDelay = 50015,
        playerFadeDuration = 50016, screenEndTime = 50017, timelineStartTime = 50018,
    },
}

-- 未配置动作的BOSS沿用普通玩家入场；配置actionId的BOSS统一先播Timeline，再按Normal/Switch接入玩家表现。
XRelinkLevelEntry.Boss = {
    [9002] = {
        actionId = 8005315, -- 白龙出生动作，由Logic在客户端进入通知到达后起播。
        cameraName = "CTMb1JueanhtMd010001Attack315", -- 出生镜头轨道。
        useAIEvent = true, -- Present响应同步AI许可，发送角色Lua事件。
        duration = 8.033, -- 出生动作时长参考；玩家UI与AI按公共Timeline时序推进。
        npcMemoryKey = 50001, -- 保存白龙NPC UUID的关卡记忆Key，Present通过它定位入场动作目标。
    },
    [90009] = {
        actionId = 8053033, -- 千子当前入场动作ActionG010/Born2；与状态树实际释放ID一致，Present据此确认动作起播，避免误判超时。
        timelineMagicId = 9012002, -- 客户端进入后由Logic请求状态树起播；不直接CastAction，保留角色开场门控。
        cameraName = "CTMb1MortalpersonMd010011RM_Born2", -- 805305900出生镜头轨道。
        duration = 10.2, -- 出生动作时长参考；角色状态树仍拥有自身开场收尾。
        npcMemoryKey = 50001, -- 保存千子NPC UUID的关卡记忆Key，Present通过它定位入场动作目标。
    },
    [90011] = {
        actionId = 8112051, -- 巴拉德出生动作Attack100；战斗侧通过9012002接入，关卡只检查实际动作进度。
        timelineMagicId = 9012002, -- 与千子共用：玩家进入后请求BOSS播放出生Timeline。
        cameraName = "CTMb1GeneralMd010002_Attack100", -- 当前MagicG016配置的出生镜头轨道。
        duration = 8.36, -- 当前动作表时长参考；玩家入场和AI按关卡覆写节奏推进。
        npcMemoryKey = 50001, -- Logic同步BOSS UUID，供Present定位出生动作目标。
    },
}

---@param proxy XDlcCSharpFuncs
---@return boolean @BOSS已进入Battle或后续阶段、小怪关已开始首波时返回true。
function XRelinkLevelEntry.HasEnteredBattle(proxy) -- 按现有同步记忆判断是否已开战，不以重连标记或整场战斗时间推断。
    if proxy:CheckLevelMemoryInt(40007) then -- 小怪关用最大波数记忆区分，胜负状态不能当作BOSS阶段读取。
        return proxy:CheckLevelMemoryInt(40006) and proxy:GetLevelMemoryInt(40006) > 0
    end
    return proxy:CheckLevelMemoryInt(40001) and proxy:GetLevelMemoryInt(40001) >= 2
end

-- 按进入方式返回时序；无效类型沿用正常进入的保底表现。
function XRelinkLevelEntry.GetTiming(enterType)
    return enterType == 2 and XRelinkLevelEntry.Switch or XRelinkLevelEntry.Normal
end

---@param proxy XDlcCSharpFuncs
---@param shouldTrackUIReady boolean @是否需要等待任一玩家恢复UI后再启动战斗流程。
function XRelinkLevelEntry.InitLogicSync(proxy, shouldTrackUIReady) -- 统一注册并重置入场起播与UI恢复黑板，避免继承上一关通知。
    if shouldTrackUIReady then
        proxy:RegisterBBSync(XVarDomain.Level, 0, XRelinkLevelEntry.EnterUIReadyBBKey)
        proxy:SetBBInt(XVarDomain.Level, 0, XRelinkLevelEntry.EnterUIReadyBBKey, 0)
    end
    proxy:RegisterBBSync(XVarDomain.Level, 0, XRelinkLevelEntry.EnterStartedBBKey)
    proxy:SetBBBoolean(XVarDomain.Level, 0, XRelinkLevelEntry.EnterStartedBBKey, false)
end

---@param proxy XDlcCSharpFuncs
---@param levelUI XRelinkLevelUI|nil @Present传入公共UI，Logic出生传送不需要UI实例。
function XRelinkLevelEntry:Ctor(proxy, levelUI) -- 保存脚本代理和可选公共UI，分别供Logic出生传送与Present本地入场使用。
    self._proxy = proxy
    self._levelUI = levelUI
end

---@param playerNpcContainer XPlayerNpcContainer @本关已有玩家容器，事件仍由关卡HandleEvent转发。
---@param timer Level.Common.XTaskScheduler @本关已有计时器。
---@param owner table @执行关卡差异回调的关卡脚本。
---@param teleportPlayer fun(owner:table, npcId:number, spotIndex:number) @按分配的1～3号出生点传送并初始化本次玩家。
---@return table @玩家容器维护的只读列表引用，供关卡其他逻辑复用。
function XRelinkLevelEntry:InitBornTeleport(playerNpcContainer, timer, owner, teleportPlayer) -- Logic统一初始化出生规则；已有玩家和后续创建/销毁均只标记待检查，不在初始化调用栈中传送。
    self._bornTimer = timer
    self._bornOwner = owner
    self._teleportBornPlayer = teleportPlayer
    self._bornPlayerLimit = 3
    self._singlePlayerProtectionDelay = 5
    self._singlePlayerProtectionMagicIds = { 1000495, 1000516 }
    self._teleportedPlayerNpcIds = {}
    self._teleportedPlayerCount = 0
    self._bornTeleportDirty = true
    self._singlePlayerProtectionReady = false
    self._hasSinglePlayerProtection = false
    local onPlayerChanged = function() -- 合并同一帧内的玩家变动，延后到关卡原有Update位置处理。
        self:RequestBornTeleportCheck()
    end
    playerNpcContainer:Init(onPlayerChanged, onPlayerChanged)
    self._bornPlayerNpcList = playerNpcContainer:GetPlayerNpcList()
    return self._bornPlayerNpcList
end

function XRelinkLevelEntry:RequestBornTeleportCheck() -- 玩家列表变化时唤醒一次检查；已完成三个出生名额后不再扫描。
    if self._teleportedPlayerCount < self._bornPlayerLimit then
        self._bornTeleportDirty = true
    end
end

function XRelinkLevelEntry:OnSinglePlayerProtectionReady() -- 首次传送五秒后仅唤醒仍需单人保护的关卡；是否发放仍在正常Update中校验。
    self._singlePlayerProtectionReady = true
    if self._teleportedPlayerCount == 1 and not self._hasSinglePlayerProtection then
        self:RequestBornTeleportCheck()
    end
end

---@return number @已完成出生传送的累计玩家NPC数，供关卡保持原有阶段启动条件。
function XRelinkLevelEntry:UpdateBornTeleport() -- Logic按需去重传送，每关为各玩家重置1次极限技，再恢复继承能量；无变化时仅返回计数。
    if not self._bornTeleportDirty then return self._teleportedPlayerCount end
    self._bornTeleportDirty = false
    local playerNpcList = self._bornPlayerNpcList
    if #playerNpcList == 0 then return self._teleportedPlayerCount end

    for _, playerNpcId in ipairs(playerNpcList) do
        if self._teleportedPlayerCount >= self._bornPlayerLimit then break end
        if not self._teleportedPlayerNpcIds[playerNpcId] and self._proxy:CheckNpc(playerNpcId) then
            local spotIndex = self._teleportedPlayerCount + 1
            self._teleportBornPlayer(self._bornOwner, playerNpcId, spotIndex)
            self._proxy:SetTeamWorkSkillNpcRemainUseCount(playerNpcId, 1) -- 每关重新发放1次，已初始化玩家不因后续检查补回次数。
            self._teleportedPlayerNpcIds[playerNpcId] = true
            self._teleportedPlayerCount = spotIndex
            if spotIndex == 1 then
                self._bornTimer:Schedule(self._singlePlayerProtectionDelay, self, self.OnSinglePlayerProtectionReady)
            end
            XLog.Debug("玩家传送完成，NpcId：" .. playerNpcId .. "，点位序号：" .. spotIndex)
        end
    end

    -- 本批玩家极限技次数重置后，仅恢复切关前的团队技能量；切关黑板在玩家创建前已继承。
    XRelinkLevelSettlement.RestoreInheritedTeamWorkEnergy(self._proxy, playerNpcList[1])
    if self._teleportedPlayerCount >= self._bornPlayerLimit then
        XLog.Debug("全部玩家传送完成，玩家数：" .. self._teleportedPlayerCount)
        return self._teleportedPlayerCount
    end

    -- 保持原规则：累计仅传送一人、当前也仅一人，且首人传送满五秒后才发放一次。
    if self._singlePlayerProtectionReady and not self._hasSinglePlayerProtection
        and self._teleportedPlayerCount == 1 and #playerNpcList == 1 then
        local playerNpcId = playerNpcList[1]
        if self._proxy:CheckNpc(playerNpcId) then
            for _, magicId in ipairs(self._singlePlayerProtectionMagicIds) do
                if not self._proxy:CheckBuffByKind(playerNpcId, magicId) then
                    self._proxy:ApplyMagic(playerNpcId, playerNpcId, magicId)
                end
            end
            self._hasSinglePlayerProtection = true
            XLog.Debug("当前为单人模式，已发放单人复活保护")
        end
    end
    return self._teleportedPlayerCount
end

-- Logic初始化Timeline参数并同步；Switch淡入/UI恢复自动取bossPlayerEntryTime加Normal最终值，镜头nil禁用，不配置中心特效。
function XRelinkLevelEntry:InitTimelineLogic(scriptId, overrides)
    self._timelineConfig = XRelinkLevelEntry.Boss[scriptId]
    assert(self._timelineConfig and self._timelineConfig.actionId, "Timeline入场缺少BOSS动作配置")
    overrides = overrides or {}
    local defaults = XRelinkLevelEntry.Timeline
    self._bossPlayerEntryTime = overrides.bossPlayerEntryTime
    if self._bossPlayerEntryTime == nil then self._bossPlayerEntryTime = defaults.bossPlayerEntryTime end
    local cameraDelay = overrides.bossCameraStopDelay
    if cameraDelay == nil then cameraDelay = -1 end -- nil禁用提前停止镜头，以负值同步给各端，不回退公共秒数。
    self._isSwitchEntry = self._proxy:GetLevelEnterType() == 2
    local mode = self._isSwitchEntry and "Switch" or "Normal"
    local timingOverrides = overrides[mode] or {}
    local sync = XRelinkLevelEntry.TimelineSync
    for field, key in pairs(sync.timingMemoryKeys) do
        local value
        if self._isSwitchEntry and (field == "playerFadeDelay" or field == "timelineStartTime") then
            local normalOverrides = overrides.Normal or {}
            local normalValue = normalOverrides[field]
            if normalValue == nil then normalValue = defaults.Normal[field] end
            if normalValue == nil then normalValue = XRelinkLevelEntry.Normal[field] end
            value = self._bossPlayerEntryTime + normalValue -- 忽略Switch旧覆写，始终跟随本关Normal的最终配置。
        else
            value = timingOverrides[field]
            if value == nil then value = defaults[mode][field] end
            if value == nil then value = XRelinkLevelEntry[mode][field] end
        end
        self._proxy:SetLevelMemoryFloat(key, value == nil and -1 or value)
    end
    self._proxy:SetLevelMemoryFloat(sync.cameraStopMemoryKey, cameraDelay)
    self._proxy:SetLevelMemoryInt(sync.playerEntryMemoryKey, 0)
    self._proxy:SetLevelMemoryInt(sync.aiStateMemoryKey, 0)
    self._proxy:RegisterBBSync(XVarDomain.Level, 0, sync.readyBBKey)
    self._proxy:SetBBInt(XVarDomain.Level, 0, sync.readyBBKey, 0)
    XRelinkLevelEntry.InitLogicSync(self._proxy, true)
    self._hasStartedBossTimeline = false
    self._hasBossTimelineActionStarted = false
    self._bossTimelineElapsed = nil
    self._hasAllowedPlayerEntry = false
    self._hasScheduledBossAIStart = false
    self._hasStartedBossAI = false
end

-- 校验黑板通知确实来自本关仍有效的玩家，避免陈旧通知或无效NPC推进入场。
function XRelinkLevelEntry:IsEntryPlayerReady(bbKey, playerNpcList)
    local success, readyNpcId = self._proxy:TryGetBBInt(XVarDomain.Level, 0, bbKey)
    if not success or readyNpcId == 0 then return false end
    for _, npcId in ipairs(playerNpcList or {}) do
        if npcId == readyNpcId and self._proxy:CheckNpc(npcId) then return true end
    end
    return false
end

-- Logic先请求BOSS起播，再按实际动作进度放行Normal玩家表现；Switch立即接入；首个有效UI恢复通知后等待公共延迟开启AI。
function XRelinkLevelEntry:UpdateTimelineLogic(dt, bossNpcId, playerNpcList, timer, owner, onAIStart, canContinue)
    if not canContinue(owner) or not bossNpcId or bossNpcId == 0
        or not self._proxy:CheckNpc(bossNpcId) or self._proxy:IsNpcDead(bossNpcId) then return end
    local config = self._timelineConfig
    local sync = XRelinkLevelEntry.TimelineSync
    if not self._hasStartedBossTimeline then
        if not self:IsEntryPlayerReady(sync.readyBBKey, playerNpcList) then return end
        if config.timelineMagicId then
            self._proxy:ApplyMagic(bossNpcId, bossNpcId, config.timelineMagicId, 1)
            self._hasStartedBossTimeline = true -- Buff是一次性请求，实际起播仍由角色状态树负责。
        else
            self._hasStartedBossTimeline = self._proxy:CastAction(bossNpcId, config.actionId)
        end
        if not self._hasStartedBossTimeline then return end
    end
    if self._proxy:CheckNpcCurrentAction(bossNpcId, config.actionId) then
        self._hasBossTimelineActionStarted = true
    end
    if not self._hasAllowedPlayerEntry then
        if self._proxy:CheckNpcCurrentAction(bossNpcId, config.actionId) then
            local success, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(bossNpcId)
            if success then self._bossTimelineElapsed = elapsed end
        elseif self._bossTimelineElapsed ~= nil then
            self._bossTimelineElapsed = self._bossTimelineElapsed + dt
        end
        if self._isSwitchEntry or (self._bossTimelineElapsed ~= nil
            and self._bossTimelineElapsed >= self._bossPlayerEntryTime) then
            self._hasAllowedPlayerEntry = true
            self._proxy:SetLevelMemoryInt(sync.playerEntryMemoryKey, 1)
        end
    end
    if not self:HasStartedTimeline() or not self._hasAllowedPlayerEntry or self._hasScheduledBossAIStart or self._hasStartedBossAI
        or not self:IsEntryPlayerReady(XRelinkLevelEntry.EnterUIReadyBBKey, playerNpcList) then return end
    self._hasScheduledBossAIStart = true
    timer:Schedule(XRelinkLevelEntry.BossAIStartDelay, self, function() -- 多人通知只安排一次；关卡结束或BOSS死亡后不再开启。
        if not canContinue(owner) or self._hasStartedBossAI
            or not self._proxy:CheckNpc(bossNpcId) or self._proxy:IsNpcDead(bossNpcId) then return end
        self._hasStartedBossAI = true
        self._proxy:ApplyMagic(bossNpcId, bossNpcId, XRelinkLevelEntry.BossAIStartMagicId, 1)
        self._proxy:SetLevelMemoryInt(sync.aiStateMemoryKey, 1)
        onAIStart(owner)
    end)
end

-- Logic在CastAction成功或状态树实际进入动作后允许出生传送，保留先播BOSS、后传送玩家的顺序。
function XRelinkLevelEntry:HasStartedTimeline()
    return self._hasStartedBossTimeline == true and (not self._timelineConfig.timelineMagicId
        or self._hasBossTimelineActionStarted == true)
end

---@param enterTimelineConfig table|nil @BOSS入场动作配置；小怪关或无动作BOSS传nil。
---@param playerBornSpotNames table|nil @三个玩家出生点名称，默认PB1、PB2、PB3。
---@param shouldNotifyUIReady boolean|nil @UI恢复后是否向Logic写入本端玩家NPC ID。
function XRelinkLevelEntry:Init(enterTimelineConfig, playerBornSpotNames, shouldNotifyUIReady) -- 初始化公共UI与出生状态；按关卡同步进度跳过已开战补入；所有配置动作的BOSS统一使用先行Timeline。
    self._playerBornSpotNames = playerBornSpotNames or { "PB1", "PB2", "PB3" }
    self._shouldNotifyUIReady = shouldNotifyUIReady == true
    self._localPlayerNpc = nil
    self._isReconnectEntry = XRelinkLevelEntry.HasEnteredBattle(self._proxy) -- 兼容原字段：表示初始化时已开战的补入，不再依赖系统Lua环境。
    self._hasAlignedCamera = XRelinkLevelEntry.HasEnteredBattle(self._proxy) -- 已开战的补入保留当前位置与镜头，不再等待出生点校准。
    self._hasNotifiedUIReady = false
    self._playerBornPositions = {}
    for i = 1, 3 do
        self._playerBornPositions[i] = self._proxy:GetSpotByName(self._playerBornSpotNames[i])
    end
    self._timelineConfig = enterTimelineConfig
    self._isSwitchEntry = self._proxy:GetLevelEnterType() == 2
    self._hasEnteredLevel = false
    self._hasNotifiedBossTimelineReady = false
    self._hasStartedPlayerEntry = false
    self._hasStoppedBossEnterCamera = self._isReconnectEntry
    self._bossEnterActionElapsed = nil
    self._appliedBossAINpcId = nil
    self._appliedBossAIState = nil
    self._hasCheckedReconnectAI = not self._isReconnectEntry
    self._hiddenEntryPlayers = {}
    self._levelUI:Init(nil, self._playerBornSpotNames) -- Timeline统一先行播放，玩家UI节点不再请求出生动作。
end

---@return number @本端玩家NPC ID；无有效玩家时返回0。
function XRelinkLevelEntry:HandleEnterLevel() -- 取得本端玩家；Timeline关Normal等待BOSS节点、Switch立即接入，已开战补入直接恢复表现。
    self._localPlayerNpc = self._proxy:GetLocalPlayerNpcId()
    if not self._localPlayerNpc or self._localPlayerNpc == 0 then return 0 end
    self._hasEnteredLevel = true
    self._levelUI:SetLocalPlayerNpc(self._localPlayerNpc)
    if self._timelineConfig and not XRelinkLevelEntry.HasEnteredBattle(self._proxy) then
        self._levelUI:ControlLevelUI(false)
        if self._isSwitchEntry then self:NotifyBossTimelineReady() end
        self:UpdateBossEntryWait()
        return self._localPlayerNpc
    end
    if XRelinkLevelEntry.HasEnteredBattle(self._proxy) then
        self._hasAlignedCamera = true
        self._hasStartedPlayerEntry = true
        self._hasStoppedBossEnterCamera = true
        self._levelUI:RestoreReconnectPresentation()
    else
        self._levelUI:PlayEnterScreenEffect()
    end
    return self._localPlayerNpc
end

---@return boolean @初始化时关卡是否已开战；包含慢入和重连，不表示网络重连身份。
function XRelinkLevelEntry:IsReconnectEntry() -- 保留原接口名称，按初始化时的开战进度为白龙提供AI恢复保护。
    return self._isReconnectEntry
end

---@param dt number @本帧时长。
function XRelinkLevelEntry:Update(dt) -- Present统一响应Timeline AI许可、起播通知和镜头截止，再推进玩家入场、出生镜头校准及UI恢复通知。
    if self._timelineConfig then
        self:UpdateBossAIState()
        self:NotifyBossTimelineReady()
        self:UpdateBossEnterCamera(dt)
        self:UpdateBossEntryWait()
    end
    self._levelUI:Update(dt)
    self:AlignCameraAfterBornTeleport()
    self:NotifyUIReady()
end

function XRelinkLevelEntry:AlignCameraAfterBornTeleport() -- 未开战时到达出生点后校准本端镜头一次；已开战的补入保留当前镜头。
    if XRelinkLevelEntry.HasEnteredBattle(self._proxy) then self._hasAlignedCamera = true end
    if self._hasAlignedCamera or not self._localPlayerNpc
        or not self._proxy:CheckNpc(self._localPlayerNpc) then return end

    local playerPosition = self._proxy:GetNpcPosition(self._localPlayerNpc)
    local maxDistanceSquare = XRelinkLevelEntry.CameraAlignDistance * XRelinkLevelEntry.CameraAlignDistance
    for i = 1, 3 do
        local bornPosition = self._playerBornPositions[i]
        if bornPosition then
            local dx = playerPosition.x - bornPosition.x
            local dz = playerPosition.z - bornPosition.z
            if dx * dx + dz * dz <= maxDistanceSquare then
                self._hasAlignedCamera = true
                self._proxy:ResetCamera(true, 0, true) -- 清除俯仰偏移，并按角色参考方向恢复默认镜头供实机对比。
                return
            end
        end
    end
end

function XRelinkLevelEntry:NotifyUIReady() -- 需要开战通知的关卡在本端UI恢复后仅向Logic写入一次有效玩家NPC ID。
    if not self._shouldNotifyUIReady or self._hasNotifiedUIReady
        or not self._levelUI:IsEnterUIReady() then return end
    if not self._localPlayerNpc or self._localPlayerNpc == 0
        or not self._proxy:CheckNpc(self._localPlayerNpc) then return end

    self._proxy:SetBBInt(XVarDomain.Level, 0, XRelinkLevelEntry.EnterUIReadyBBKey, self._localPlayerNpc)
    self._hasNotifiedUIReady = true
end

-- 正常进入首帧、切关进入事件先完成对应BOSS的AI关闭响应再通知Logic；实体或AI状态未同步时重试，不等待加载关闭或传送。
function XRelinkLevelEntry:NotifyBossTimelineReady()
    if XRelinkLevelEntry.HasEnteredBattle(self._proxy) then return end
    if not self._hasEnteredLevel or self._hasNotifiedBossTimelineReady
        or not self._localPlayerNpc or self._localPlayerNpc == 0
        or not self._proxy:CheckNpc(self._localPlayerNpc) then return end
    local bossMemoryKey = self._timelineConfig.npcMemoryKey
    if not self._proxy:CheckLevelMemoryInt(bossMemoryKey) then return end
    local bossNpcId = self._proxy:GetLevelMemoryInt(bossMemoryKey)
    if not bossNpcId or bossNpcId == 0 or not self._proxy:CheckNpc(bossNpcId) then return end
    if not self:UpdateBossAIState() then return end
    self._proxy:SetBBInt(XVarDomain.Level, 0, XRelinkLevelEntry.TimelineSync.readyBBKey, self._localPlayerNpc)
    self._hasNotifiedBossTimelineReady = true
end

-- 两种进入方式按本端BOSS实际动作进度停止镜头一次；配置nil同步为负值并禁用，不打断动作、不改变UI或AI。
function XRelinkLevelEntry:UpdateBossEnterCamera(dt)
    if not self._hasEnteredLevel or not self._timelineConfig.cameraName then return end
    if self._hasStoppedBossEnterCamera
        or not self._proxy:CheckLevelMemoryFloat(XRelinkLevelEntry.TimelineSync.cameraStopMemoryKey) then return end
    local delay = self._proxy:GetLevelMemoryFloat(XRelinkLevelEntry.TimelineSync.cameraStopMemoryKey)
    if delay < 0 then return end
    local config = self._timelineConfig
    if not self._proxy:CheckLevelMemoryInt(config.npcMemoryKey) then return end
    local bossNpcId = self._proxy:GetLevelMemoryInt(config.npcMemoryKey)
    if not bossNpcId or bossNpcId == 0 or not self._proxy:CheckNpc(bossNpcId) then return end
    if self._proxy:CheckNpcCurrentAction(bossNpcId, config.actionId) then
        local success, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(bossNpcId)
        if success then self._bossEnterActionElapsed = elapsed end
    elseif self._bossEnterActionElapsed ~= nil then
        self._bossEnterActionElapsed = self._bossEnterActionElapsed + dt -- 已确认起播后动作退场，继续收尾镜头截止计时。
    end
    if self._bossEnterActionElapsed ~= nil and self._bossEnterActionElapsed >= delay then
        self._hasStoppedBossEnterCamera = true
        self._proxy:StopCameraTimeline(self._timelineConfig.cameraName, bossNpcId)
    end
end

-- 仅响应入场AI许可；角力期间或战斗中重连不派发AI事件，并消费当前状态，避免角力结束后补写旧许可。
function XRelinkLevelEntry:UpdateBossAIState()
    if not self._timelineConfig.useAIEvent then return true end -- 状态树BOSS沿用Magic AI门控，不发送无接收方事件。
    local bossMemoryKey = self._timelineConfig.npcMemoryKey
    if not self._proxy:CheckLevelMemoryInt(bossMemoryKey)
        or not self._proxy:CheckLevelMemoryInt(XRelinkLevelEntry.TimelineSync.aiStateMemoryKey) then return false end
    local bossNpcId = self._proxy:GetLevelMemoryInt(bossMemoryKey)
    local state = self._proxy:GetLevelMemoryInt(XRelinkLevelEntry.TimelineSync.aiStateMemoryKey)
    if not bossNpcId or bossNpcId == 0 or not self._proxy:CheckNpc(bossNpcId)
        or self._proxy:IsNpcDead(bossNpcId) or (state ~= 0 and state ~= 1) then return false end
    if self._proxy:Wrestle2GetFlowType() == 1 then -- T位角力由角色与角力系统恢复，关卡不处理AI。
        self._appliedBossAINpcId = bossNpcId
        self._appliedBossAIState = state
        self._hasCheckedReconnectAI = true
        return true
    end
    if not self._hasCheckedReconnectAI then
        self._hasCheckedReconnectAI = true
        if state == 1 then -- 已开战的恢复沿用角色同步状态，不重新开启AI。
            self._appliedBossAINpcId = bossNpcId
            self._appliedBossAIState = state
            return true
        end
    end
    if self._appliedBossAINpcId ~= bossNpcId or self._appliedBossAIState ~= state then
        self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, EFightLuaEvent.RelinkSetAIActivate,
            { NpcUUid = bossNpcId, IsActivated = state == 1 })
        self._appliedBossAINpcId = bossNpcId
        self._appliedBossAIState = state
    end
    return true
end

-- 未开战时正常进入等待BOSS节点、切关接入Switch；已开战则跳过等待并恢复表现，时序完整后仅启动一次入场。
function XRelinkLevelEntry:UpdateBossEntryWait()
    if self._hasStartedPlayerEntry or not self._localPlayerNpc or self._localPlayerNpc == 0 then return end
    if XRelinkLevelEntry.HasEnteredBattle(self._proxy) then
        self._hasStartedPlayerEntry = true
        self._hasStoppedBossEnterCamera = true
        self:HandleEnterLevel()
        return
    end
    local npcId = self._localPlayerNpc
    if not self._hiddenEntryPlayers[npcId] and self._proxy:CheckNpc(npcId) then
        self._hiddenEntryPlayers[npcId] = true
        self._proxy:SetRLNpcActive(npcId, false)
    end
    if self._isSwitchEntry or (self._proxy:CheckLevelMemoryInt(XRelinkLevelEntry.TimelineSync.playerEntryMemoryKey)
        and self._proxy:GetLevelMemoryInt(XRelinkLevelEntry.TimelineSync.playerEntryMemoryKey) == 1) then
        if not self:ApplyPlayerEntryTiming() then return end
        self._hasStartedPlayerEntry = true
        self._levelUI:PlayEnterScreenEffect()
    end
end

-- 读取公共Logic同步的Timeline入场时序，统一禁用中心特效；数据缺失时等待，避免默认值提前起播。
function XRelinkLevelEntry:ApplyPlayerEntryTiming()
    local memoryKeys = XRelinkLevelEntry.TimelineSync.timingMemoryKeys
    local timing = {}
    for field, key in pairs(memoryKeys) do
        if not self._proxy:CheckLevelMemoryFloat(key) then return false end
        local value = self._proxy:GetLevelMemoryFloat(key)
        if value >= 0 then timing[field] = value end
    end
    return self._levelUI:SetEnterTimingOverride(timing, false) -- 所有Timeline BOSS固定不创建CenterEffect，不提供关卡覆写开关。
end

-- Present主控变化后重新消费AI状态，新控制端可接收入场AI事件；状态树BOSS保持自身门控。
function XRelinkLevelEntry:HandleMasterControllerChanged()
    self._appliedBossAINpcId = nil
    self._appliedBossAIState = nil
end

function XRelinkLevelEntry:Terminate() -- 离关时清理公共UI持有的跨关输入状态。
    self._levelUI:Terminate()
end

return XRelinkLevelEntry
