-- ======== AUTO FIELDS BEGIN ========
---@class XUiMainLineBWHud : XBigWorldUi
---@field BtnMenu XUiComponent.XUiButtonExt
---@field BtnQuit XUiComponent.XUiButtonExt
---@field BtnTask XUiComponent.XUiButtonExt
---@field BtnTeam XUiComponent.XUiButtonExt
---@field BtnBag XUiComponent.XUiButtonExt
---@field BtnHandBook XUiComponent.XUiButtonExt
---@field BtnPhoto XUiComponent.XUiButtonExt
---@field BtnMessageList XUiComponent.XUiButtonExt
---@field BtnTeach XUiComponent.XUiButtonExt
---@field BtnSet XUiComponent.XUiButtonExt
---@field PanelTask UnityEngine.RectTransform
---@field PanelLittleMap UnityEngine.RectTransform
---@field ListMenu UnityEngine.RectTransform
---@field BtnMessage XUiComponent.XUiButtonExt
---@field BtnQuitDoor2 XUiComponent.XUiButtonExt
---@field BtnMenuPlayer XAudioObjectPlayer
---@field BtnFrist XUiComponent.XUiButtonExt
---@field BtnThird XUiComponent.XUiButtonExt
---@field BtnNews XUiComponent.XUiButtonExt
---@field BtnNewsTagTime UnityEngine.RectTransform
---@field PanelTime UnityEngine.RectTransform
---@field BtnCommander XUiComponent.XUiButtonExt
---@field TxtTime UnityEngine.UI.Text
---@field PanelDefenderHp UnityEngine.RectTransform
--- ======== AUTO FIELDS END ========
---@field private _LastLevelTime number|nil 上次显示的整数秒，仅缓存数值，不持有3C返回表
local XUiMainLineBWHud = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWHud")

---@type EnhancedInput.EnhancedInputSystem
local CSEnhancedInputSystem = CS.EnhancedInput.EnhancedInputSystem
---@type EnhancedInput.EInputMappingContext
local CSEInputMappingContext = CS.EnhancedInput.EInputMappingContext

local LevelTimeRefreshInterval = XScheduleManagerPro.SECOND * 0.5
local UnavailableLevelTimeText = "--:--"

local BtnIndex = {
    BtnQuit = 1,
    BtnQuitInst = 2,
    BtnMenu = 3,
    BtnPhoto = 4,
    BtnMessage = 5,
    BtnMessageNew = 6,
    BtnSetting = 7,
    BtnTeach = 8,
    BtnBag = 10,
    BtnQuest = 13, --埋点号沿用空花侧 BtnIndex.BtnQuest
    BtnCommander = 14, --指挥官养成入口
}


---初始化本次HUD实例的显示缓存与组件。
function XUiMainLineBWHud:OnAwake()
    self._LastLevelTime = nil
    self:InitUi()
    self:InitCb()
end

function XUiMainLineBWHud:OnStart()
    self:InitView()
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SET_UI_HUD_ACTIVE, self.OnSetActive, self)

    --HUD 新打开默认是显示态，仅需校正加载前丢掉的隐藏事件，避免 HUD 卡在隐藏状态
    if not XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetCacheHudActive() then
        self:OnSetActive(false)
    end
end

---恢复HUD时重新查询就绪状态，补上隐藏期间可能错过的关卡开始事件。
function XUiMainLineBWHud:OnEnable()
    self:RefreshBtnQuit()
    self:RefreshRedPoint()
    self:RefreshShield()
    self:AddEventHandler()

    -- 指挥官入口蓝点依赖巅峰数据；未同步开放Mark时先仅针对指挥官补发，再拉取数据。
    XMVCA.XCommander:RequestCommanderData()

    self:RefreshPanelTime()
    self:_RefreshTrackUIDisplay()
    self:_SyncIMCState()
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_FIGHT_UI_HUD_ENABLE)
    XMVCA.XCommander:FlushLevelTips()
end

---隐藏时回收轮询并清除文字，避免隐藏期间换关后沿用上一局显示。
function XUiMainLineBWHud:OnDisable()
    self:StopTimeTimer()
    self:ResetTime()
    self:RemoveEventHandler()
    self:_ClearIMC()
end

---销毁时幂等回收计时器与贯穿隐藏状态的HUD显隐监听。
function XUiMainLineBWHud:OnDestroy()
    self:StopTimeTimer()
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SET_UI_HUD_ACTIVE, self.OnSetActive, self)
end

function XUiMainLineBWHud:InitUi()
    self._IsShowMenu = false
    self.CanvasGroup = self.Transform:FindTransform("SafeAreaContentPane"):GetComponent(typeof(CS.UnityEngine.CanvasGroup))
    --左侧工具栏内的功能按钮（BtnPhoto节点同挂在ListMenu下），可见数量决定工具栏是否显示
    self._ListMenuButtons = { self.BtnMessageList, self.BtnSet, self.BtnTeach, self.BtnPhoto }
    --任务追踪面板：与空花共用同一套面板实现，PanelTask 节点随新 prefab（UiHaru2Hud）就位
    ---@type XUiBigWorldPanelQuest
    self.PanelQuest = require("XUi/XUiBigWorld/XHud/Panel/XUiBigWorldPanelQuest").New(self.PanelTask, self)
    --行为树附加显示面板：暂不支持多条目，显示首个有效条目(TODO 多条目/多目标并存待后续完善)
    ---@type XUiMainLineBWPanelDefenderHp
    self._PanelDefenderHpNode = require("XUi/XUiMainLineBW/Hud/Panel/XUiMainLineBWPanelDefenderHp").New(self.PanelDefenderHp, self)
    self._PanelDefenderHpNode:Close()
end

function XUiMainLineBWHud:InitCb()
    self._RefreshMenuAnimationCb = function()
        if XTool.UObjIsNil(self.ListMenu) then
            return
        end
        self.ListMenu.gameObject:SetActiveEx(self._IsShowMenu)
    end
    self.BtnQuit:AddEventListener(handler(self, self.OnBtnQuitClick))

    self.BtnQuitDoor2:AddEventListener(handler(self, self.OnBtnQuitClick))

    self.BtnMessage:AddEventListener(handler(self, self.OnBtnMessageClick))

    self.BtnMessageList:AddEventListener(handler(self, self.OnBtnMessageListClick))

    self.BtnPhoto:AddEventListener(handler(self, self.OnBtnPhotoClick))

    self.BtnSet:AddEventListener(handler(self, self.OnBtnSetClick))

    self.BtnTeach:AddEventListener(handler(self, self.OnBtnTeachClick))

    self.BtnBag:AddEventListener(handler(self, self.OnBtnBagClick))

    self.BtnMenu:AddEventListener(handler(self, self.OnBtnMenuClick))

    -- 指挥官养成入口（新 prefab 才有该节点）
    if self.BtnCommander then
        self.BtnCommander:AddEventListener(handler(self, self.OnBtnCommanderClick))
    end

    self._OnEnableAnimCb = handler(self, self.OnEnableAnimEnd)
    self._OnDisableAnimCb = handler(self, self.OnDisableAnimEnd)
end

---建立初始显示，关卡时间在启用且战斗就绪后读取。
function XUiMainLineBWHud:InitView()
    self:RefreshMenu()
    self.PanelTime.gameObject:SetActiveEx(false)
end

---重置显示值与文字，首次取数前使用零秒占位。
function XUiMainLineBWHud:ResetTime()
    self._LastLevelTime = nil
    local formattedTime = XUiHelper.GetTime(0, XUiHelper.TimeFormatType.MINUTE_SECOND)
    self.TxtTime.text = formattedTime
end

---面板由超难关身份决定，轮询必须等关卡开始更新后才能启动。
function XUiMainLineBWHud:RefreshPanelTime()
    local gamePlayAgency = XMVCA.XBigWorldGamePlay
    local stageId = gamePlayAgency:GetCurrentStageId()
    local isChallengeStage = false
    if gamePlayAgency:IsInGame() == ModuleId.XMainLineBW and XTool.IsNumberValid(stageId) then
        -- 大好感关卡不显示关卡计时面板，无需再走超难关判断
        if not XMVCA.XFavorability:IsFavorStoryLevel(gamePlayAgency:GetCurrentLevelId()) then
            isChallengeStage = XMVCA.XMainLineBW:IsChallengeStage(stageId)
        end
    end
    self.PanelTime.gameObject:SetActiveEx(isChallengeStage)
    if not isChallengeStage then
        self:StopTimeTimer()
        self:ResetTime()
        return
    end

    if not self:RefreshTime() then
        return
    end
    if not XScheduleManagerPro.HasSchedule(XUiMainLineBWHud.RefreshTime, self) then
        XScheduleManagerPro.ScheduleForever(XUiMainLineBWHud.RefreshTime, self, LevelTimeRefreshInterval)
    end
end

---读取战斗端整数秒；暂停时仍可读取，不以包含暂停条件的ShouldUpdateLevel判断就绪。
---@return boolean 是否成功读取关卡时间
function XUiMainLineBWHud:RefreshTime()
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    if not fight or not fight.CurrentLevel or not fight.UpdateLevelEnabled then
        self:StopTimeTimer()
        self:ResetTime()
        return false
    end

    local levelInfo = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_GET_CURRENT_LEVEL_INFO)
    if not levelInfo or type(levelInfo.LevelTime) ~= "number" then
        --就绪后空返回属于接口异常，停止本轮查询，避免未注册指令或异常处理器持续刷日志。
        self:StopTimeTimer()
        self._LastLevelTime = nil
        self.TxtTime.text = UnavailableLevelTimeText
        local stageId = XMVCA.XBigWorldGamePlay:GetCurrentStageId()
        local errorMessage = string.format("MainLineBW读取关卡用时失败，StageId=%s，CMD_GET_CURRENT_LEVEL_INFO未返回有效LevelTime", stageId)
        XLog.Error(errorMessage)
        return false
    end

    local levelTime = levelInfo.LevelTime
    if self._LastLevelTime ~= levelTime then
        local formattedTime = XUiHelper.GetTime(levelTime, XUiHelper.TimeFormatType.MINUTE_SECOND)
        self.TxtTime.text = formattedTime
        self._LastLevelTime = levelTime
    end
    return true
end

---回收当前HUD的计时轮询，可重复调用。
function XUiMainLineBWHud:StopTimeTimer()
    XScheduleManagerPro.UnSchedule(XUiMainLineBWHud.RefreshTime, self)
end

---关卡开始时刷新退出入口并立即同步接口用时，包含重开同一关卡。
function XUiMainLineBWHud:OnLevelBeginUpdate()
    self:RefreshBtnQuit()
    self:RefreshPanelTime()
end

---离关后3C处理器会注销，立即停止查询并隐藏面板。
function XUiMainLineBWHud:OnLeaveLevel()
    self:StopTimeTimer()
    self.PanelTime.gameObject:SetActiveEx(false)
    self:ResetTime()
    self._PanelDefenderHpNode:Close()
end

---附加显示条目变化：只处理当前追踪的行为树，避免其他行为树的数据串显。
---@param bTreeClassification number
---@param hostId number
function XUiMainLineBWHud:OnTrackUIDisplayChanged(bTreeClassification, hostId)
    if bTreeClassification ~= XMVCA.XBigWorldQuest:GetTrackBTreeClassification()
            or hostId ~= XMVCA.XBigWorldQuest:GetTrackQuestId() then
        return
    end
    self:_RefreshTrackUIDisplay()
end

---追踪目标切换/完成时同步刷新附加显示面板。
---@param opType number XBigWorldQuestAgency.QuestOpType
function XUiMainLineBWHud:OnQuestTrackStateChanged(opType)
    local questOpType = XMVCA.XBigWorldQuest.QuestOpType
    if opType == questOpType.QuestTrack or opType == questOpType.QuestUnTrack or opType == questOpType.QuestFinish then
        self:_RefreshTrackUIDisplay()
    end
end

---按当前追踪宿主刷新附加显示面板；无条目时关闭。
---TODO 暂不支持多条目/多目标并存显示，当前只取首个条目；后续需要时在此扩展。
function XUiMainLineBWHud:_RefreshTrackUIDisplay()
    if not self._PanelDefenderHpNode then
        return
    end
    --附加显示属于任务追踪UI，随任务功能屏蔽一起隐藏
    if XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Task) then
        self._PanelDefenderHpNode:Close()
        return
    end
    local bTreeClassification = XMVCA.XBigWorldQuest:GetTrackBTreeClassification()
    local hostId = XMVCA.XBigWorldQuest:GetTrackQuestId()
    local viewData = XMVCA.XBigWorldQuest:GetDisplayViewData(bTreeClassification, hostId)
    local entry = nil
    if viewData then
        entry = viewData:GetTrackUIDisplayEntry()
    end
    if not entry then
        self._PanelDefenderHpNode:Close()
        return
    end
    if not self._PanelDefenderHpNode:Refresh(entry) then
        self._PanelDefenderHpNode:Close()
        return
    end
    self._PanelDefenderHpNode:Open()
end

---注册HUD显示期间使用的玩法与关卡事件。
function XUiMainLineBWHud:AddEventHandler()
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_TEACH_UNLOCK, self.OnRefreshTeachRedPoint, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_TEACH_READ, self.OnRefreshTeachRedPoint, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FUNCTION_SHIELD_CHANEG, self.OnShieldChange, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FUNCTION_SHIELD_CONTROL, self.OnShieldControl, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MESSAGE_FINISH_NOTIFY, self.OnMessageChange, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_RECORD_MESSAGE_NOTIFY, self.OnMessageChange, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_RECEIVE_MESSAGE_NOTIFY, self.OnMessageChange, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_HUD_RED_POINT_REFRESH, self.OnRefreshRedPoint, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_FUNCTION_EVENT_BEGIN, self.RefreshFunction, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.OnLevelBeginUpdate, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FIGHT_LEAVE_LEVEL, self.OnLeaveLevel, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_BACKPACK_UPDATE, self.OnBackpackUpdate, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_QUEST_TRACK_UI_DISPLAY_CHANGED, self.OnTrackUIDisplayChanged, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.OnQuestTrackStateChanged, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.RefreshCommanderEntry, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.RefreshCommanderEntry, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.RefreshCommanderEntry, self)

    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAINLINE_BW_COMBAT_STATE_CHANGED, self.OnCombatStateChanged, self)
end

---与启用时的事件注册保持成对。
function XUiMainLineBWHud:RemoveEventHandler()
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_TEACH_UNLOCK, self.OnRefreshTeachRedPoint, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_TEACH_READ, self.OnRefreshTeachRedPoint, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FUNCTION_SHIELD_CHANEG, self.OnShieldChange, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FUNCTION_SHIELD_CONTROL, self.OnShieldControl, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MESSAGE_FINISH_NOTIFY, self.OnMessageChange, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_RECORD_MESSAGE_NOTIFY, self.OnMessageChange, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_RECEIVE_MESSAGE_NOTIFY, self.OnMessageChange, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_HUD_RED_POINT_REFRESH, self.OnRefreshRedPoint, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_FUNCTION_EVENT_BEGIN, self.RefreshFunction, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.OnLevelBeginUpdate, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_FIGHT_LEAVE_LEVEL, self.OnLeaveLevel, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_BACKPACK_UPDATE, self.OnBackpackUpdate, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_QUEST_TRACK_UI_DISPLAY_CHANGED, self.OnTrackUIDisplayChanged, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.OnQuestTrackStateChanged, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.RefreshCommanderEntry, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.RefreshCommanderEntry, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.RefreshCommanderEntry, self)

    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAINLINE_BW_COMBAT_STATE_CHANGED, self.OnCombatStateChanged, self)
end


--region 按钮交互
function XUiMainLineBWHud:OnBtnQuitClick()
    local EExplorationAbilityType = XMVCA.XBigWorldInstance.EExplorationAbilityType
    local isEExplorationAbilityEnable = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CHECK_EXPLORATION_ABILITY_ENABLE, {
        ExplorationAbilityEnum = EExplorationAbilityType.ScanPlus
    })
    if isEExplorationAbilityEnable.Enabled then
        XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_ENABLE_EXPLORATION_ABILITY, {
            ExplorationAbilityEnum = EExplorationAbilityType.ScanPlus,
            Enable = false
        })
    elseif XMVCA.XBigWorldGamePlay:IsInstLevel() then
        self:RecordHudClick(BtnIndex.BtnQuitInst)
        XMVCA.XBigWorldInstance:ShowExitLevelPopup()
    else
        self:RecordHudClick(BtnIndex.BtnQuit)
        if self:IsShowConfirm() then
            local data = XMVCA.XBigWorldCommon:GetPopupConfirmData()
            local tip = XMVCA.XBigWorldService:GetText("WordTipExit")
            local exitCb = function()
                self:SaveConfirm()
                XMVCA.XBigWorldGamePlay:ExitWorld()
            end
            data:InitInfo(nil, tip):InitSureClick(nil, exitCb):InitToggleActive(false)
            -- 打开界面失败，直接退出空花
            if not XMVCA.XBigWorldUI:OpenConfirmPopup(data) then
                XMVCA.XBigWorldGamePlay:ExitWorld()
            end
        else
            XMVCA.XBigWorldGamePlay:ExitWorld()
        end
    end
end

function XUiMainLineBWHud:OnBtnMessageClick()
    self:RecordHudClick(BtnIndex.BtnMessageNew)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenUnreadMessage()
end

function XUiMainLineBWHud:OnBtnMessageListClick()
    self:RecordHudClick(BtnIndex.BtnMessage)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenMessage()
end

function XUiMainLineBWHud:OnBtnPhotoClick()
    self:RecordHudClick(BtnIndex.BtnPhoto)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenPhoto(false)
end

function XUiMainLineBWHud:OnBtnSetClick()
    self:RecordHudClick(BtnIndex.BtnSetting)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenSetting()
end

function XUiMainLineBWHud:OnBtnTeachClick()
    self:RecordHudClick(BtnIndex.BtnTeach)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenTeaching()
end

function XUiMainLineBWHud:OnBtnBagClick()
    self:RecordHudClick(BtnIndex.BtnBag)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenBackpack()
end

function XUiMainLineBWHud:OnBtnCommanderClick()
    if XMVCA.XCommander:IsCommanderTrainingShielded() then
        XUiManager.TipMsg(XUiHelper.GetText("CommanderTrainingInCombatTip"))
        return
    end

    self:RecordHudClick(BtnIndex.BtnCommander)
    XMVCA.XCommander:OpenCultivateMainUi()
end

function XUiMainLineBWHud:OnBtnMenuClick()
    self._IsShowMenu = not self._IsShowMenu
    local cueKey = self._IsShowMenu and "Visibility" or "Collapsed"
    self.BtnMenuPlayer:PlayByKeyName(cueKey)
    self:RefreshMenu()
    self:RecordHudClick(BtnIndex.BtnMenu)
end

function XUiMainLineBWHud:RefreshMenu()
    local anim
    if self._IsShowMenu then
        anim = "ListMenuEnable"
    else
        anim = "ListMenuDisable"
    end
    self.ListMenu.gameObject:SetActiveEx(true)
    self:PlayAnimation(anim, self._RefreshMenuAnimationCb)
end

--endregion



--region 红点
function XUiMainLineBWHud:RefreshFunction()
    --相册功能Id按当前世界归属路由：空花=200006 主线=210001（服务端 RPC 门禁同锚），两侧解锁独立
    local checkAlbum = XMVCA.XBigWorldFunction:CheckFunctionOpen(XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetBelongFunctionId(XMVCA.XBigWorldFunction.FunctionId.BigWorldAlbum))
            and not XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Photo)

    self.BtnPhoto.gameObject:SetActiveEx(checkAlbum)
    self:RefreshBtnTeach()
    self:RefreshBtnSet()
    self:RefreshMessage()
    self:RefreshCommanderEntry()
end

function XUiMainLineBWHud:RefreshCommanderEntry()
    if not self.BtnCommander then
        return
    end

    local isCommanderOpen = XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.CommanderSystem)
    local isCommanderShielded = XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.CommanderTraining)
    local isTrainingShielded = XMVCA.XCommander:IsCommanderTrainingShielded()
    local hasBluePoint = XMVCA.XCommander:HasUnlockableBonusSkill() or XMVCA.XCommander:HasRemainPeakPoints()

    self.BtnCommander.gameObject:SetActiveEx(isCommanderOpen and not isCommanderShielded)
    self.BtnCommander:SetDisable(isTrainingShielded, true)
    self.BtnCommander:ShowReddot(isCommanderOpen and hasBluePoint)
end

function XUiMainLineBWHud:RefreshShield()
    XMVCA.XBigWorldFunction:GetSystemFunctionState()
    self:OnShieldChange()
end

function XUiMainLineBWHud:RefreshBtnQuit()
    local isInstLevel = XMVCA.XBigWorldGamePlay:IsInstLevel()
    self.BtnQuitDoor2.gameObject:SetActiveEx(isInstLevel)
    self.BtnQuit.gameObject:SetActiveEx(not isInstLevel)
end

---教学按钮是否显示：FunctionalOpen 210003 解锁且未被玩法屏蔽。
---@return boolean
function XUiMainLineBWHud:CheckBtnTeachActive()
    return XMVCA.XBigWorldFunction:CheckFunctionOpen(XMVCA.XBigWorldFunction.FunctionId.MainlineTeach)
            and not XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Teach)
end

function XUiMainLineBWHud:RefreshBtnTeach()
    self.BtnTeach.gameObject:SetActiveEx(self:CheckBtnTeachActive())
end

---设置按钮是否显示：FunctionalOpen 210004 解锁且未被玩法屏蔽。
---@return boolean
function XUiMainLineBWHud:CheckBtnSetActive()
    -- return XMVCA.XBigWorldFunction:CheckFunctionOpen(XMVCA.XBigWorldFunction.FunctionId.MainlineSet)
    --         and not XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Set)
    return false -- 主线侧暂不显示设置按钮
end

function XUiMainLineBWHud:RefreshBtnSet()
    self.BtnSet.gameObject:SetActiveEx(self:CheckBtnSetActive())
end

---左侧工具栏内还有可见按钮就显示工具栏（BtnPhoto节点同在ListMenu下，已纳入计数名单）。
function XUiMainLineBWHud:RefreshListMenu()
    local visibleCount = 0
    for _, button in ipairs(self._ListMenuButtons) do
        if button.gameObject.activeSelf then
            visibleCount = visibleCount + 1
        end
    end
    local isShowToolbar = visibleCount > 0
    self.BtnMenu.gameObject:SetActiveEx(isShowToolbar)
    self.ListMenu.gameObject:SetActiveEx(isShowToolbar and self._IsShowMenu)
end

function XUiMainLineBWHud:RefreshRedPoint()
    self:RefreshButtonHelpRedPoint()
    self:RefreshMessageRedPoint()
    self:RefreshBackpackRedPoint()
end

function XUiMainLineBWHud:RefreshButtonHelpRedPoint()
    self.BtnTeach:ShowReddot(XMVCA.XBigWorldGamePlay:GetCurrentAgency():HasUnreadTeach())
end

function XUiMainLineBWHud:RefreshMessageRedPoint()
    self.BtnMessageList:ShowReddot(XMVCA.XBigWorldGamePlay:GetCurrentAgency():HasUnreadMessage())
end

function XUiMainLineBWHud:RefreshBackpackRedPoint()
    local gameAgency = XMVCA.XBigWorldGamePlay:GetCurrentAgency()
    self.BtnBag:ShowReddot(gameAgency:HasUnreadBackpackItem())
end

--endregion

-- region 事件

function XUiMainLineBWHud:OnShieldChange()
    self:RefreshFunction()
    --任务追踪面板随屏蔽口显隐（FunctionType.Task=2，Level 表第39列未列即显示）
    if XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Task) then
        self.PanelQuest:Close()
    else
        self.PanelQuest:Open()
    end
    self:_RefreshTrackUIDisplay()
    local isBackpackShielded = XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Bag)
    local isBackpackUnavailable = not XMVCA.XBigWorldGamePlay:GetCurrentAgency():IsBackpackAvailable()
    if isBackpackShielded or isBackpackUnavailable then
        self.BtnBag.gameObject:SetActiveEx(false)
    else
        self.BtnBag.gameObject:SetActiveEx(true)
    end
    if XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.MainMenu) then
        self.BtnMenu.gameObject:SetActiveEx(false)
        self.ListMenu.gameObject:SetActiveEx(false)
    else
        self:RefreshListMenu()
    end
    if XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Exit) then
        self.BtnQuit.gameObject:SetActiveEx(false)
        self.BtnQuitDoor2.gameObject:SetActiveEx(false)
    else
        self:RefreshBtnQuit()
    end
end

function XUiMainLineBWHud:OnShieldControl()
    self:RefreshMessage()
    self:RefreshCommanderEntry()
end

function XUiMainLineBWHud:OnMessageChange()
    self:RefreshMessage()
    self:RefreshMessageRedPoint()
end

function XUiMainLineBWHud:OnBackpackUpdate()
    self:RefreshBackpackRedPoint()
end

-- endregion

function XUiMainLineBWHud:IsShowConfirm()
    local timeStamp = XTime.GetSeverNextRefreshTime()
    local key = XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetCookieKey(string.format("EXIT_CONFIRM_%s", timeStamp))
    local data = XSaveTool.GetData(key)
    if not data then
        return true
    end
    return false
end

function XUiMainLineBWHud:UpdateConfirm(isOn)
    self._IsShowConfirm = isOn
end

function XUiMainLineBWHud:SaveConfirm()
    if not self._IsShowConfirm then
        return
    end
    local timeStamp = XTime.GetSeverNextRefreshTime()
    local key = XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetCookieKey(string.format("EXIT_CONFIRM_%s", timeStamp))
    XSaveTool.SaveData(key, true)
end

function XUiMainLineBWHud:RefreshMessage()
    local gameAgency = XMVCA.XBigWorldGamePlay:GetCurrentAgency()
    --主线专属UI直查主线Id，与教学/设置同规；GetBelongFunctionId契约是空花Id入参，传主线Id会被路由判nil
    local isShowList = XMVCA.XBigWorldFunction:CheckFunctionOpen(XMVCA.XBigWorldFunction.FunctionId.MainlineMessage)
            and not XMVCA.XBigWorldFunction:CheckFunctionUiShield(XMVCA.XBigWorldFunction.FunctionType.Message)

    local isShow = gameAgency:HasUnreadMessage() and not gameAgency:IsUnreadMessageShielded()
            and isShowList and not gameAgency:HasForceMessage()

    self.BtnMessage.gameObject:SetActiveEx(isShow)
    self.BtnMessageList.gameObject:SetActiveEx(isShowList)
    if isShow then
        self.BtnMessage:ShowTag(gameAgency:HasUnrecordedMessage())
    end
    self:RefreshListMenu()
end

function XUiMainLineBWHud:OnSetActive(value)
    if self._Active == value then
        return
    end
    self._Active = value

    --当前帧
    local frameCount = CS.UnityEngine.Time.frameCount
    --同一帧内，设置多次，直接取最新结果，不再播放动画
    if frameCount == self._SetFrameCount then
        if self._PlayingAnima then
            self:StopAnimation(self._PlayingAnima, true, true)
        end
        self._PlayingAnima = false
        self:SetActive(value)
        --[[ TODO 临时注释代码，45-31 生命树关卡进入后，HUD界面的透明度一直是0
        self.CanvasGroup.alpha = value and 1 or 0
        ]]
        return
    end
    self._SetFrameCount = frameCount
    --有动画正在播放，立即停掉动画
    if self._PlayingAnima then
        self:StopAnimation(self._PlayingAnima, false, true)
    end
    if value then
        self:DoPlayEnable()
    else
        self:DoPlayDisable()
    end
end

function XUiMainLineBWHud:DoPlayEnable()
    local name = "Enable"
    self._PlayingAnima = name
    --先显示节点
    self:SetActive(true)
    --再播放动画
    self:PlayAnimation(name, self._OnEnableAnimCb)
end

function XUiMainLineBWHud:OnEnableAnimEnd()
    self._PlayingAnima = false
end

function XUiMainLineBWHud:DoPlayDisable()
    local name = "Disable"
    self._PlayingAnima = name
    --先播放动画。播放完成后再隐藏节点
    self:PlayAnimation(name, self._OnDisableAnimCb)
end

function XUiMainLineBWHud:OnDisableAnimEnd()
    self._PlayingAnima = false
    --隐藏节点
    self:SetActive(false)
end

function XUiMainLineBWHud:OnRefreshRedPoint()
    self:RefreshRedPoint()
end

function XUiMainLineBWHud:OnRefreshTeachRedPoint()
    self:RefreshButtonHelpRedPoint()
end

function XUiMainLineBWHud:RecordHudClick(btnIndex)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():RecordHudClick(btnIndex)
end

---任务追踪面板点击埋点（面板点标题时回调）
function XUiMainLineBWHud:RecordQuestClick()
    self:RecordHudClick(BtnIndex.BtnQuest)
end

---需求：主线 HUD 任务框点击不打开任务详情面板(标题条与目标条目两条入口)
---@return boolean
function XUiMainLineBWHud:IsQuestClickEnabled()
    return false
end

---处理玩法层转发的战斗状态变化。
---@param isInCombat boolean
function XUiMainLineBWHud:OnCombatStateChanged(isInCombat)
    self:_UpdateIMCState(isInCombat)

    if not isInCombat then
        XMVCA.XCommander:FlushLevelTips()
    end
end

---恢复显示时按玩法层缓存补齐战斗状态，避免错过隐藏期间的状态切换。
function XUiMainLineBWHud:_SyncIMCState()
    local gameAgency = XMVCA.XBigWorldGamePlay:GetCurrentAgency()
    if not gameAgency or not gameAgency.IsInCombat then
        return
    end

    self:_UpdateIMCState(gameAgency:IsInCombat())
end

function XUiMainLineBWHud:_ClearIMC()
    CSEnhancedInputSystem.Instance:RemoveMappingContext(CSEInputMappingContext.IMC_Haru2HudNotFight)
end

function XUiMainLineBWHud:_UpdateIMCState(isCombat)
    if not CSEnhancedInputSystem.Instance then
        return
    end
    
    if isCombat then
        CSEnhancedInputSystem.Instance:RemoveMappingContext(CSEInputMappingContext.IMC_Haru2HudNotFight)
    else
        CSEnhancedInputSystem.Instance:AddMappingContext(CSEInputMappingContext.IMC_Haru2HudNotFight, self:_GetIMCPriority())
    end
end

function XUiMainLineBWHud:_GetIMCPriority()
    local basePriority = CS.EnhancedInput.XInputPriority.UI or 0
    
    local uiSortingOrder = self.UiProxy.Ui.SortingOrder or 0
    
    return basePriority + uiSortingOrder
end

return XUiMainLineBWHud
