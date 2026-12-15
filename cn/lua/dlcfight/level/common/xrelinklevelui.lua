--v3
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelSettlement = require("Level/Common/XRelinkLevelSettlement")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")

---@class XRelinkLevelUI Relink关卡公共UI表现，仅供Present脚本使用
---@field _hiddenPortalPlayerNames number[] @开始传送淡出时在本端隐藏名称的玩家NPC UUID，离关时逐项释放。
---@field _outOfBoundsTipSilentDuration number @每次关卡初始化后屏蔽越界文本的秒数，传送逻辑不受影响。
---@field _outOfBoundsTipElapsed number @本端关卡Update累计的越界提示保护计时，不使用整场继承时间。
local XRelinkLevelUI = XClass(nil, "XRelinkLevelUI")

-- 接入方式：Ctor中New(proxy)，Init中Init()，Update中Update(dt)。
-- 使用本模块控制UI或传送门的Present须在Terminate中调用本模块Terminate，配对解除按键及相机禁用；屏幕特效由框架清理。
-- Present收到EnterLevel后先SetLocalPlayerNpc，再调用PlayEnterScreenEffect准备入场；关卡开始Update后按配置延迟起播。
-- 关卡自行判断胜负阶段并调用ShowWinUI()/ShowLoseUI()；模块读取传送门同步记忆更新表现，但不管理音频。
local HIDDEN_UI_TYPES = {
    EFightUiType.CommonJoystick,
    EFightUiType.CommonControl,
    EFightUiType.CommonTargetInfo,
    EFightUiType.CommonLockTarget,
    EFightUiType.CommonMenu,
    EFightUiType.CommonEnergy,
    EFightUiType.RelinkTeamInfo,
    EFightUiType.RelinkGameplay,
    EFightUiType.RelinkControl,
    EFightUiType.RelinkRoulette,
    EFightUiType.RelinkTeammateIndicator,
    EFightUiType.RelinkTips
}

local DISABLED_OPERATIONS = {
    ENpcOperationKey.Attack,
    ENpcOperationKey.Dodge,
    ENpcOperationKey.Ball1,
    ENpcOperationKey.Ball2,
    ENpcOperationKey.Ball3,
    ENpcOperationKey.Ball4,
    ENpcOperationKey.Focus,
    ENpcOperationKey.Jump,
    ENpcOperationKey.Move,
    ENpcOperationKey.ExSkill,
    ENpcOperationKey.RelinkLimitSkill,
    ENpcOperationKey.EmojiPanel,
    ENpcOperationKey.QuickEmoji
}

local HIDDEN_OPERATION_UI_CONFIG = {
    { uiType = EFightUiType.CommonJoystick, operationKey = ENpcOperationKey.Move },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Dodge },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Focus },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.ExSkill },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Ball1 },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Ball2 },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Ball3 },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Ball4 },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Jump },
    { uiType = EFightUiType.CommonControl,  operationKey = ENpcOperationKey.Attack }
}

---@param proxy XDlcCSharpFuncs
-- 构造公共UI依赖，保存NPC销毁后的输入清理兜底，并记录本实例持有的按键禁用及传送名称隐藏状态。
function XRelinkLevelUI:Ctor(proxy)
    self._proxy = proxy
    self._timer = Timer.New()
    self._inputManager = CS.StatusSyncFight.XFightClient.FightInstance.InputManager
    self._disabledOperations = {}
    self._hiddenPortalPlayerNames = {}
end

---@param enterTimelineConfig table|nil @可选的BOSS入场动作配置。
---@param playerBornSpotNames string[]|nil @玩家出生点名称，默认PB1～PB3。
function XRelinkLevelUI:Init(enterTimelineConfig, playerBornSpotNames) -- 初始化入场配置、运镜及胜利UI状态，每次初始化重置前三秒越界文本保护。
    self._outOfBoundsTipSilentDuration = 3 -- 仅屏蔽入场初期的90204文本，不拦截关卡死区传送。
    self._outOfBoundsTipElapsed = 0 -- 首次Update前也保持静默，之后按本关dt累计。
    self._enterTimingOverride = nil
    self._enterCameraConfig = nil -- 仅显式接入的关卡启用两段Buff运镜。
    self._enterCameraStage = 0 -- 0无镜头Buff，1初始镜头，2屏幕特效期间的移动镜头。
    self._localPlayerNpc = nil
    self._hasWinUiShown = false
    self._hasLoseUiShown = false
    self._enterScreenEffectId = nil
    self._enterTimelineConfig = enterTimelineConfig
    self._enterPlayerBornSpotNames = playerBornSpotNames or { "PB1", "PB2", "PB3" }
    self._hasStartedEnter = false
    self._isWaitingEnterScreenEffect = false -- EnterLevel只准备入场，首次关卡Update后按配置延迟起播。
    self._enterScreenEffectDelayElapsed = nil -- 首次关卡Update作为起播延迟的计时起点。
    self._hasFinishedEnter = false
    self._hasOpenedEnterUI = false -- 只在入场结束且实际恢复UI后置为true。
    self._enterElapsed = 0
    self._enterPlayerStates = {}
    self._enterCenterEffectSpotName = nil -- 关卡可指定中心特效点；未指定时保留三个出生点求中心的原流程。
    self._enterCenterEffectPositionOffset = nil -- 相对指定点位的世界坐标偏移，单位米。
    self._hasCreatedEnterCenterEffect = false
    self._hasStoppedEnterEffects = false
    self._hasRequestedEnterTimeline = false
    self._enterTimelineElapsed = nil
    self._lastPortalProgress = nil
    self._hasPortalCompleteTip = false
    self._hasPortalScreenEffect = false
    self._hasPortalInputLocked = false
    self._hasPortalPlayerFadeStarted = false -- 淡出开始后不再重新显示满充提示或DPS。
    self._victoryTaskNode = nil -- 记录关卡施加隐藏的任务节点，离关时解除此持久UI状态。
    self._dpsPanelOperations = { -- DPS开关、页签轮切和翻页；模型开始淡出时关闭输入。
        ENpcOperationKey.RelinkSwitchStageInfoPanel,
        ENpcOperationKey.RelinkCycleDpsPanel,
        ENpcOperationKey.RelinkNextDpsPage
    }
    self._hasCameraInputLocked = false -- 本模块只持有一次相机禁用，UI关闭和传送锁定共用。
    self._portalPlayerFadeDuration = nil
    self._portalPlayerFadeDelayRemaining = nil
    self._portalPlayerFadeRemaining = nil
end

---@param npcId number @本端玩家NPC，在Present的EnterLevel事件中获取
function XRelinkLevelUI:SetLocalPlayerNpc(npcId)
    self._localPlayerNpc = npcId
end

---@param dt number @delta time
function XRelinkLevelUI:Update(dt) -- 累计本关前三秒越界文本保护，再推进入场、UI计时器及传送淡出，保留原有表现顺序。
    local tipElapsed = self._outOfBoundsTipElapsed
    if tipElapsed < self._outOfBoundsTipSilentDuration then
        self._outOfBoundsTipElapsed = tipElapsed + dt
    end
    self._timer:Update(dt)
    self:UpdateEnterPresentation(dt)
    self:UpdatePortalPlayerFade(dt)
    self:UpdateVictoryPortalUI()
end

function XRelinkLevelUI:UpdateVictoryPortalUI() -- 同步充能提示；满充显示90206并仅保留DPS，按配置延迟淡出全队及播放屏幕特效，90206在淡出开始时关闭。
    if not self._localPlayerNpc or not self._proxy:CheckLevelMemoryInt(XRelinkLevelSettlement.StateMemoryKey) then return end
    local state = self._proxy:GetLevelMemoryInt(XRelinkLevelSettlement.StateMemoryKey)
    if state == XRelinkLevelSettlement.State.Charging then
        if not self._proxy:CheckLevelMemoryInt(XRelinkLevelSettlement.ProgressMemoryKey) then return end
        local progress = self._proxy:GetLevelMemoryInt(XRelinkLevelSettlement.ProgressMemoryKey)
        if progress > 0 and self._lastPortalProgress ~= progress then
            self._lastPortalProgress = progress
            self._proxy:ShowTip(90205, progress)
        end
    else
        if self._lastPortalProgress ~= nil then
            self._proxy:CloseTip(90205)
            self._lastPortalProgress = nil
        end
        if state == XRelinkLevelSettlement.State.ChargeComplete
            or state == XRelinkLevelSettlement.State.PlayingScreenEffect then
            if not self._hasPortalInputLocked then
                self._hasPortalInputLocked = true
                self:ControlLevelUI(false)
                self:HideVictoryTaskPanel()
                self._proxy:SetLevelUiState(EFightUiType.RelinkTips, self._localPlayerNpc, 1)
                self:SetDpsInputEnabled(true)
            end
            if not self._hasPortalCompleteTip and not self._hasPortalPlayerFadeStarted then
                self._hasPortalCompleteTip = true
                self._proxy:ShowTip(90206)
            end
            if not self._portalPlayerFadeDuration
                and self._proxy:CheckLevelMemoryFloat(XRelinkLevelSettlement.PlayerFadeDelayMemoryKey)
                and self._proxy:CheckLevelMemoryFloat(XRelinkLevelSettlement.PlayerFadeDurationMemoryKey) then
                self._portalPlayerFadeDuration = self._proxy:GetLevelMemoryFloat(XRelinkLevelSettlement.PlayerFadeDurationMemoryKey)
                self._portalPlayerFadeDelayRemaining = self._proxy:GetLevelMemoryFloat(XRelinkLevelSettlement.PlayerFadeDelayMemoryKey)
                if self._portalPlayerFadeDelayRemaining <= 0 then self:PlayPortalPlayerFadeOut() end
            end
        end
        if state == XRelinkLevelSettlement.State.PlayingScreenEffect and not self._hasPortalScreenEffect then
            self._hasPortalScreenEffect = true
            self._proxy:PlayStayScreenEffectById(XRelinkLevelSettlement.ScreenEffectId)
        end
    end
end

---@param dt number @本帧时长。
function XRelinkLevelUI:UpdatePortalPlayerFade(dt) -- 分阶段推进淡出前等待与淡出时长，跨过等待阈值的当帧不提前缩短实际淡出。
    if self._portalPlayerFadeDelayRemaining then
        self._portalPlayerFadeDelayRemaining = self._portalPlayerFadeDelayRemaining - dt
        if self._portalPlayerFadeDelayRemaining <= 0 then self:PlayPortalPlayerFadeOut() end
    elseif self._portalPlayerFadeRemaining then
        self._portalPlayerFadeRemaining = self._portalPlayerFadeRemaining - dt
        if self._portalPlayerFadeRemaining <= 0 then
            self._portalPlayerFadeRemaining = nil
            self:HidePortalPlayerAfterFade()
        end
    end
end

function XRelinkLevelUI:PlayPortalPlayerFadeOut() -- 淡出开始的同帧关闭90206、任务/DPS及其输入，并隐藏全队名称，随后按同步时长淡出模型。
    self._hasPortalPlayerFadeStarted = true
    self._portalPlayerFadeDelayRemaining = nil
    local proxy = self._proxy
    proxy:CloseTip(90206)
    proxy:SetLevelUiState(EFightUiType.RelinkTips, self._localPlayerNpc, 3)
    self:SetDpsInputEnabled(false)
    local hiddenPlayerNames = self._hiddenPortalPlayerNames
    local playerNpcList = proxy:GetPlayerNpcList()
    for index = 1, #playerNpcList do
        local npcId = playerNpcList[index]
        if proxy:CheckNpc(npcId) then
            proxy:SetNpcTopInfoActive(npcId, false)
            hiddenPlayerNames[#hiddenPlayerNames + 1] = npcId
            proxy:SetNpcFade(npcId, false, self._portalPlayerFadeDuration)
        end
    end
    self._portalPlayerFadeRemaining = self._portalPlayerFadeDuration
end

-- 淡出结束后隐藏本端模型和装备并同步其他端；全队名称已在开始淡出时关闭。
function XRelinkLevelUI:HidePortalPlayerAfterFade()
    local localPlayerNpc = self._localPlayerNpc
    local proxy = self._proxy
    if localPlayerNpc and proxy:CheckNpc(localPlayerNpc) then
        proxy:SetRLNpcActive(localPlayerNpc, false)
    end
end

---@param isShow boolean @是否显示关卡UI并启用玩家操作
function XRelinkLevelUI:ControlLevelUI(isShow) -- 统一切换关卡UI并记录角色、DPS按键禁用，配对控制相机输入；传送充能完成后不再恢复操作。
    if not self._localPlayerNpc or (isShow and self._hasPortalInputLocked) then return end
    self:SetCameraInputEnabled(isShow)
    local uiState = isShow and 1 or 3
    for _, uiType in ipairs(HIDDEN_UI_TYPES) do
        self._proxy:SetLevelUiState(uiType, self._localPlayerNpc, uiState)
    end
    for _, operationKey in ipairs(DISABLED_OPERATIONS) do
        self:SetOperationInputEnabled(operationKey, isShow)
    end
    self:SetDpsInputEnabled(isShow)
    for _, config in ipairs(HIDDEN_OPERATION_UI_CONFIG) do
        self._proxy:SetLevelOperationUiState(config.uiType, config.operationKey, self._localPlayerNpc, uiState)
    end
end

-- 通过关卡接口切换本端按键，并记录尚未解除的Level禁用，供离关时逐项释放。
function XRelinkLevelUI:SetOperationInputEnabled(operationKey, isEnabled)
    self._proxy:SetLevelButtonOpEnabled(operationKey, self._localPlayerNpc, isEnabled)
    self._disabledOperations[operationKey] = not isEnabled or nil
end

-- 独立控制并记录DPS开关及翻页输入，保留面板时可操作，淡出时不能通过快捷键重新开启。
function XRelinkLevelUI:SetDpsInputEnabled(isEnabled)
    for _, operationKey in ipairs(self._dpsPanelOperations) do
        self:SetOperationInputEnabled(operationKey, isEnabled)
    end
end

-- 仅在本端给任务子节点施加Level隐藏并解除DPS遮挡，不修改DPS开关和页签。
-- 当前proxy只能控制任务与DPS共用的根节点，暂用CS定位任务子节点，并显式传入GameObject匹配XLua签名。
function XRelinkLevelUI:HideVictoryTaskPanel()
    if self._victoryTaskNode then return end
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    if not fight then return end
    local ui = fight.UiManager:GetUi(typeof(CS.StatusSyncFight.XUiFightDlcRelinkStageInfo))
    if not ui or not ui.UiNodes then return end
    local taskType = typeof(CS.StatusSyncFight.XUiFightDlcRelinkStageInfoNode)
    for index = 0, ui.UiNodes.Count - 1 do
        local node = ui.UiNodes[index]
        if node:GetType() == taskType then
            node:SetUiState(node.GameObject, CS.StatusSyncFight.EUiStateControlSource.Level, CS.StatusSyncFight.EUiState.Disable)
            self._victoryTaskNode = node
            return
        end
    end
end

---@param isEnabled boolean @是否解除本模块施加的相机输入禁用。
function XRelinkLevelUI:SetCameraInputEnabled(isEnabled) -- 按状态变化配对调用相机接口，重复关UI不累加禁用，恢复时不解除其他系统的锁定。
    local isLocked = not isEnabled
    if (self._hasCameraInputLocked == true) == isLocked then return end
    self._proxy:SetCameraOpEnable(isEnabled)
    self._hasCameraInputLocked = isLocked
end

-- 入场开始前设置本实例专用时序副本和中心特效开关；未调用时沿用公共配置，不影响其他关卡。
function XRelinkLevelUI:SetEnterTimingOverride(timing, playCenterEffect)
    if self._hasStartedEnter then return false end
    self._enterTimingOverride = {}
    for field, value in pairs(timing) do
        self._enterTimingOverride[field] = value
    end
    if playCenterEffect == false then self._enterTimingOverride.centerEffectDelay = nil end
    return true
end

function XRelinkLevelUI:SetEnterCameraConfig(config) -- 入场开始前接入本关运镜配置；未设置时不改变原镜头流程。
    if self._hasStartedEnter then return false end
    self._enterCameraConfig = config
    return true
end

function XRelinkLevelUI:SetEnterCameraStage(stage) -- 只操作本端玩家：先按Kind移除旧组，再施加新组；stage为0时释放镜头并沿用Buff退出过渡。
    local config = self._enterCameraConfig
    if not config or not config.enabled or self._enterCameraStage == stage then return end
    local npcId = self._localPlayerNpc
    if not npcId or npcId == 0 or not self._proxy:CheckNpc(npcId) then
        self._enterCameraStage = 0
        return
    end
    local oldIds = self._enterCameraStage == 1 and config.initialMagicIds
        or self._enterCameraStage == 2 and config.movingMagicIds
    for _, magicId in ipairs(oldIds or {}) do
        self._proxy:RemoveBuff(npcId, magicId) -- 当前B005四个Buff的Kind与Magic ID一致；不直接执行其内部镜头Magic。
    end
    self._enterCameraStage = stage
    local newIds = stage == 1 and config.initialMagicIds or stage == 2 and config.movingMagicIds
    for _, magicId in ipairs(newIds or {}) do
        self._proxy:ApplyMagic(npcId, npcId, magicId, 1)
    end
end

-- 每关仅准备一次入场：已开战则恢复当前表现，否则隐藏本端角色和UI、保持可选初始镜头，由关卡Update按配置延迟起播。
function XRelinkLevelUI:PlayEnterScreenEffect()
    if not self._localPlayerNpc or self._localPlayerNpc == 0 or self._hasStartedEnter then return end
    if XRelinkLevelEntry.HasEnteredBattle(self._proxy) then
        self:RestoreReconnectPresentation()
        return
    end
    self._hasStartedEnter = true
    self._isWaitingEnterScreenEffect = true
    self._enterTiming = self._enterTimingOverride or XRelinkLevelEntry.GetTiming(self._proxy:GetLevelEnterType())
    self:ControlLevelUI(false)
    self:UpdateEnterPlayers()
    self:SetEnterCameraStage(1)
end

-- 起播前持续检查开战进度；已开战则释放运镜并恢复表现，否则首次关卡Update开始计时，经过配置延迟后切第二镜头、起播特效并通知服务端。
function XRelinkLevelUI:UpdateEnterPresentation(dt)
    if not self._hasStartedEnter or self._hasFinishedEnter then return end
    if self._isWaitingEnterScreenEffect then
        if XRelinkLevelEntry.HasEnteredBattle(self._proxy) then
            self:RestoreReconnectPresentation()
            return
        end
        if self._hasLoseUiShown or self._hasWinUiShown or self._hasPortalInputLocked then
            self:FinishEnterPresentation()
            return
        end
        self:UpdateEnterPlayers() -- 起播延迟期间仅保持本端角色隐藏，不修改队友的同步显隐。
        if self._enterScreenEffectDelayElapsed == nil then
            self._enterScreenEffectDelayElapsed = 0
            if self._enterTiming.screenEffectStartDelay > 0 then return end
        else
            self._enterScreenEffectDelayElapsed = self._enterScreenEffectDelayElapsed + dt
            if self._enterScreenEffectDelayElapsed < self._enterTiming.screenEffectStartDelay then return end
        end
        self._isWaitingEnterScreenEffect = false
        self._enterElapsed = 0
        self._enterScreenEffectId = self._enterTiming.screenEffectId
        self:SetEnterCameraStage(2) -- 在屏幕特效真正起播的同帧，从第一镜头过渡到第二镜头。
        self._proxy:PlayStayScreenEffectById(self._enterScreenEffectId)
        self._proxy:SetBBBoolean(XVarDomain.Level, 0, XRelinkLevelEntry.EnterStartedBBKey, true)
        return
    end
    self._enterElapsed = self._enterElapsed + dt
    local timing = self._enterTiming
    if timing.centerEffectDelay and self._enterElapsed >= timing.centerEffectDelay
        and not self._hasCreatedEnterCenterEffect then
        self._hasCreatedEnterCenterEffect = true
        self:CreateEnterCenterEffect()
    end
    self:UpdateEnterPlayers()
    if self._enterElapsed >= timing.screenEndTime and not self._hasStoppedEnterEffects then
        self._hasStoppedEnterEffects = true
        self:StopEnterScreenEffect()
    end
    if self._enterElapsed < timing.timelineStartTime then return end
    if self._hasLoseUiShown or self._hasWinUiShown or self._hasPortalInputLocked then
        self:FinishEnterPresentation()
        return
    end
    if not self._enterTimelineConfig then
        self:FinishEnterPresentation()
    elseif self._enterTimelineElapsed == nil then
        self:TryPlayEnterTimeline()
    else
        self._enterTimelineElapsed = self._enterTimelineElapsed + dt
        if self._enterTimelineElapsed >= self._enterTimelineConfig.duration then
            self:FinishEnterPresentation()
        end
    end
end

-- 仅控制本端角色的入场显隐与淡入，同帧触发数码构建及全端音效Magic一次；沿用全队序号错开淡入，队友声音由Magic广播。
function XRelinkLevelUI:UpdateEnterPlayers()
    local timing = self._enterTiming
    for index, npcId in ipairs(self._proxy:GetPlayerNpcList() or {}) do
        if npcId == self._localPlayerNpc and self._proxy:CheckNpc(npcId) then
            local state = self._enterPlayerStates[npcId]
            local fadeStartTime = timing.playerFadeDelay
            if index >= 2 then fadeStartTime = fadeStartTime + timing.secondPlayerFadeDelay end
            if index >= 3 then fadeStartTime = fadeStartTime + timing.thirdPlayerFadeDelay end
            local shouldFadeIn = self._enterElapsed >= fadeStartTime
            if shouldFadeIn and state ~= "FadingIn" then
                self._enterPlayerStates[npcId] = "FadingIn"
                self._proxy:SetRLNpcActive(npcId, true) -- 先恢复模型与装备，隐藏状态会中止底层淡入。
                self._proxy:ApplyMagic(npcId, npcId, XRelinkLevelEntry.PlayerFadeMagicId, 1) -- 淡入起始帧播放数码构建特效。
                self._proxy:ApplyMagic(npcId, npcId, XRelinkLevelEntry.PlayerFadeSoundMagicId, 1) -- 仅所属端触发一次；PlaySound Magic的全端参数使队友也能听到。
                self._proxy:SetNpcFade(npcId, true, timing.playerFadeDuration)
            elseif not shouldFadeIn and not state then
                self._enterPlayerStates[npcId] = "Hidden"
                self._proxy:SetRLNpcActive(npcId, false)
            end
        end
    end
end

function XRelinkLevelUI:SetEnterCenterEffectSpotName(spotName, positionOffset) -- 入场开始前指定特效点及可选世界坐标偏移（米）；不传偏移时在点位原处生成，未指定点位仍求出生点中心。
    if self._hasStartedEnter then return false end
    self._enterCenterEffectSpotName = spotName
    self._enterCenterEffectPositionOffset = positionOffset
    return true
end

-- 指定点位时叠加位置偏移，否则求有效出生点中心；最终统一应用LevelEntry配置的高度偏移，缺失点位报错。
function XRelinkLevelUI:CreateEnterCenterEffect()
    local center = { x = 0, y = 0, z = 0 }
    local count = 0
    if self._enterCenterEffectSpotName then
        local point = self._proxy:GetSpotByName(self._enterCenterEffectSpotName)
        if not point or (point.x == 0 and point.y == 0 and point.z == 0) then
            XLog.Error("Relink入场表现：中心特效点位未配置：" .. self._enterCenterEffectSpotName)
            return
        end
        local offset = self._enterCenterEffectPositionOffset
        center = {
            x = point.x + (offset and offset.x or 0),
            y = point.y + (offset and offset.y or 0),
            z = point.z + (offset and offset.z or 0)
        }
        count = 1
    else
        for i = 1, 3 do
            local point = self._proxy:GetSpotByName(self._enterPlayerBornSpotNames[i])
            if point and (point.x ~= 0 or point.y ~= 0 or point.z ~= 0) then
                center.x = center.x + point.x
                center.y = center.y + point.y
                center.z = center.z + point.z
                count = count + 1
            end
        end
    end
    if count > 0 then
        center.x, center.y, center.z = center.x / count, center.y / count, center.z / count
    else
        XLog.Error("Relink入场表现：三个玩家出生点均未配置，使用原点创建中心特效。关卡ID："
            .. self._proxy:GetCurrentLevelId())
    end
    local effectRefId = XRelinkLevelEntry.CenterEffectRefId
    if not self._proxy:CheckLevelEffectExist(effectRefId) then
        self._proxy:CreateLevelEffect(effectRefId, XRelinkLevelEntry.CenterEffectName,
            center.x, center.y, center.z, 0, 0, 0, 0, XRelinkLevelEntry.CenterEffectHeightOffset, 0)
    end
end

-- 等待本端收到实际出生动作再按配置计时；配置Timeline Magic时由Logic触发，否则只请求一次出生事件，5秒未起播则报错放行。
function XRelinkLevelUI:TryPlayEnterTimeline()
    local config = self._enterTimelineConfig
    if self._proxy:CheckLevelMemoryInt(config.npcMemoryKey) then
        local npcId = self._proxy:GetLevelMemoryInt(config.npcMemoryKey)
        if npcId and npcId ~= 0 and self._proxy:CheckNpc(npcId) then
            if self._proxy:CheckNpcCurrentAction(npcId, config.actionId) then
                local success, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(npcId)
                self._enterTimelineElapsed = success and elapsed or 0
                return
            end
            if not config.timelineMagicId and not self._hasRequestedEnterTimeline then
                self._hasRequestedEnterTimeline = true
                -- NPC脚本仅在控制端注册事件；出生动作及其相机由现有动作/Buff链同步给其他玩家。
                self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, EFightLuaEvent.RelinkAIBorn, { NpcUUid = npcId })
            end
        end
    end
    if self._enterElapsed - self._enterTiming.timelineStartTime >= 5 then
        XLog.Error("Relink入场表现：等待BOSS出生动作超时，跳过Timeline。关卡ID：" .. self._proxy:GetCurrentLevelId())
        self:FinishEnterPresentation()
    end
end

-- 已开战的慢入或重连跳过入场并释放运镜；恢复战斗UI，已结算交给胜负流程，满充后保留传送阶段的DPS及淡出状态。
function XRelinkLevelUI:RestoreReconnectPresentation()
    self:SetEnterCameraStage(0)
    self._hasStartedEnter = true
    self._hasFinishedEnter = true
    self._isWaitingEnterScreenEffect = false
    self:UpdateVictoryPortalUI()
    if not self._hasPortalInputLocked and self._proxy:CheckNpc(self._localPlayerNpc) then
        self._proxy:SetRLNpcActive(self._localPlayerNpc, true)
    end
    local state = self._proxy:CheckLevelMemoryInt(40001) and self._proxy:GetLevelMemoryInt(40001) or 0
    local isMobSettled = self._proxy:CheckLevelMemoryInt(40007) and (state == 1 or state == 2)
    local isSettled = isMobSettled or state == 7 or state == 100 or self._proxy:CheckLevelMemoryInt(133027)
    if not self._hasPortalInputLocked then
        if isSettled then
            self:ControlLevelUI(false)
        else
            self:ControlLevelUI(true)
            self._hasOpenedEnterUI = true -- 入场中断后重连仍允许重发就绪通知，服务端负责开战去重。
        end
    end
end

-- 入场结束后释放运镜、恢复仍处于战斗中的玩家UI，并记录已恢复状态供小怪关通知服务端。
function XRelinkLevelUI:FinishEnterPresentation()
    self:SetEnterCameraStage(0)
    self._hasFinishedEnter = true
    if self._localPlayerNpc and self._localPlayerNpc ~= 0
        and not self._hasLoseUiShown and not self._hasWinUiShown and not self._hasPortalInputLocked then
        self:ControlLevelUI(true)
        self._hasOpenedEnterUI = true
    end
end

-- 查询入场UI是否已恢复；已结算或已锁定传送操作时不允许发出开战通知。
function XRelinkLevelUI:IsEnterUIReady()
    return self._hasOpenedEnterUI and not self._hasLoseUiShown
        and not self._hasWinUiShown and not self._hasPortalInputLocked
end

-- 一并移除本端入场屏幕与中心特效，并释放第二组镜头Buff，使镜头按退出过渡回到角色。
function XRelinkLevelUI:StopEnterScreenEffect()
    self:SetEnterCameraStage(0)
    if self._enterScreenEffectId then
        self._proxy:KillStayScreenEffectById(self._enterScreenEffectId)
        self._enterScreenEffectId = nil
    end
    if self._hasCreatedEnterCenterEffect and self._proxy:CheckLevelEffectExist(XRelinkLevelEntry.CenterEffectRefId) then
        self._proxy:RemoveLevelEffect(XRelinkLevelEntry.CenterEffectRefId)
    end
end

-- 本关Update累计不足三秒时跳过越界文本，之后正常显示；静默期间不补播提示，关卡位置修正始终照常执行。
function XRelinkLevelUI:ShowOutOfBoundsTip()
    if self._outOfBoundsTipElapsed < self._outOfBoundsTipSilentDuration then
        return
    end
    self._proxy:ShowTip(90204)
end

-- 显示BOSS关卡的Buff目标进度，关卡根据Buff事件传入是否完成。
---@param isCompleted boolean @目标是否已完成
function XRelinkLevelUI:ShowBossStageInfo(isCompleted)
    self._proxy:ShowStageInfo(90005211, 90005212, 1, isCompleted, {}, { isCompleted and 1 or 0, 1 })
end

---@return boolean @本次是否首次执行胜利表现
function XRelinkLevelUI:ShowWinUI() -- 胜利后保留DPS、摇杆、跳跃、镜头及表情轮盘，记录其他战斗按钮禁用供离关释放；满充后的迟到胜利事件不改变传送UI。
    if not self._localPlayerNpc or self._hasWinUiShown then return false end
    self._hasWinUiShown = true
    self:SetEnterCameraStage(0)
    if self._hasPortalInputLocked then return true end
    self:ControlLevelUI(false)
    self:HideVictoryTaskPanel()
    self._proxy:SetLevelUiState(EFightUiType.RelinkTips, self._localPlayerNpc, 1)
    self:SetDpsInputEnabled(true)
    self:SetCameraInputEnabled(true)
    self._proxy:SetLevelUiState(EFightUiType.CommonJoystick, self._localPlayerNpc, 1)
    self._proxy:SetLevelUiState(EFightUiType.CommonControl, self._localPlayerNpc, 1)
    self._proxy:SetLevelUiState(EFightUiType.RelinkRoulette, self._localPlayerNpc, 1)
    for _, operationKey in ipairs({ ENpcOperationKey.Move, ENpcOperationKey.Jump,
        ENpcOperationKey.EmojiPanel, ENpcOperationKey.QuickEmoji }) do
        self:SetOperationInputEnabled(operationKey, true)
    end
    self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick, ENpcOperationKey.Move, self._localPlayerNpc, 1)
    self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl, ENpcOperationKey.Jump, self._localPlayerNpc, 1)
    return true
end

---@return boolean @本次是否首次执行失败表现
function XRelinkLevelUI:ShowLoseUI() -- 失败时释放入场运镜、关闭战斗UI并显示退出提示。
    if not self._localPlayerNpc or self._hasLoseUiShown then return false end
    self._hasLoseUiShown = true
    self:SetEnterCameraStage(0)
    self:ControlLevelUI(false)
    self._proxy:SetLevelUiState(EFightUiType.CommonRevive, self._localPlayerNpc, 3)
    self._proxy:ShowTip(90203) -- 挑战失败，即将退出关卡。
    self._timer:Schedule(3, self, function()
        self._proxy:CloseTip(90203)
    end)
    XLog.Debug("检测到所有玩家死亡,关闭战斗UI并显示失败提示")
    return true
end

-- 离关时释放本实例记录的Level按键禁用、名称、任务节点及镜头持久状态，保留其他来源的禁用。
-- 玩家NPC仍有效时优先通过proxy恢复输入；已销毁时显式转换按键和Level来源枚举，并按三个参数调用输入管理器，避免XLua参数匹配失败中断清理。
function XRelinkLevelUI:Terminate()
    local playerNpcId = self._proxy:GetLocalPlayerNpcId()
    local canRestoreByProxy = playerNpcId ~= 0 and self._proxy:CheckNpc(playerNpcId)
    for operationKey in pairs(self._disabledOperations) do
        if canRestoreByProxy then
            self._proxy:SetLevelButtonOpEnabled(operationKey, playerNpcId, true)
        else
            local key = CS.StatusSyncFight.ENpcOperationKey.__CastFrom(operationKey)
            local controlSource = CS.StatusSyncFight.EOperationKeyControlSource.__CastFrom("Level")
            self._inputManager:SetButtonOpEnabled(key, true, controlSource)
        end
        self._disabledOperations[operationKey] = nil
    end
    local taskNode = self._victoryTaskNode
    if taskNode and taskNode.GameObject then
        taskNode:SetUiState(taskNode.GameObject, CS.StatusSyncFight.EUiStateControlSource.Level, CS.StatusSyncFight.EUiState.Show)
    end
    self._victoryTaskNode = nil
    local hiddenPlayerNames = self._hiddenPortalPlayerNames
    for index = #hiddenPlayerNames, 1, -1 do
        self._proxy:SetNpcTopInfoActive(hiddenPlayerNames[index], true)
        hiddenPlayerNames[index] = nil
    end
    self:SetEnterCameraStage(0)
    self._hasPortalInputLocked = false
    self:SetCameraInputEnabled(true)
end

return XRelinkLevelUI
