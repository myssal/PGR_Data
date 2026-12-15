---@class XBigWorldAgency : XAgency
---@field private _Model XBigWorldModel
---@field private _InputMapIdStack XStack
---@field private _OpenGuide XBigWorldOpenGuide
local XBigWorldAgency = XClass(XAgency, "XBigWorldAgency")

---@type X3CCommand
local X3C_CMD = CS.X3CCommand

---@type XBWFunctionId
local XBWFunctionId = require("XModule/XBigWorldFunction/XFunction/XBWFunctionId")

local CsBigWorldConfig = CS.XBigWorldConfig
local HARU2_CE_LEVEL_ID = 1000001

function XBigWorldAgency:OnInit()
    self._QualityPathKey = {
        [1] = "BigWorldSkyGardenQuality1",
        [2] = "BigWorldSkyGardenQuality2",
        [3] = "BigWorldSkyGardenQuality3",
        [4] = "BigWorldSkyGardenQuality4",
        [5] = "BigWorldSkyGardenQuality5",
        [6] = "BigWorldSkyGardenQuality6",
        [7] = "BigWorldSkyGardenQuality7",
    }

    --大世界通用
    self._MVCAList = {}

    self:RegisterModule(ModuleId.XBigWorldFunction)
    self:RegisterModule(ModuleId.XBigWorldQuest)
    self:RegisterModule(ModuleId.XBigWorldNews)
    self:RegisterModule(ModuleId.XBigWorldInstance)
    self:RegisterModule(ModuleId.XBigWorldSkipFunction)
    self:RegisterModule(ModuleId.XLowMemory)

    self._InputMapIdStack = XStack.New()

    self._IsDisablePerspective = false
end

function XBigWorldAgency:InitRpc()
    self:AddRpc("BigWorldNotifyReward", handler(self, self.BigWorldNotifyReward))
end

function XBigWorldAgency:InitEvent()
    XMVCA.XDlcHelper:AddDlcModelIdGetterWithWorldType(XEnumConst.DlcWorld.WorldType.BigWorld, self)

    XMVCA.XBigWorldUI:AddFightUiCb("UiBigWorldFirstPerson", handler(self, self.OnFightOpenFirstPerson))

    self:InitConditionCheck()
end

function XBigWorldAgency:RemoveEvent()
    XMVCA.XDlcHelper:RemoveDlcModelIdGetterWithWorldType(XEnumConst.DlcWorld.WorldType.BigWorld, self)
    self:ReleaseConditionCheck()
end

function XBigWorldAgency:InitConditionCheck()
    XMVCA.XBigWorldService:RegisterConditionFunc(10101008, handler(self, self.CheckParamMarkedCondition))

    self:OnInitConditionCheck()
end

function XBigWorldAgency:ReleaseConditionCheck()
    if not XMVCA:IsRegisterAgency(ModuleId.XBigWorldService) then
        return
    end
    XMVCA.XBigWorldService:UnRegisterConditionFunc(10101008)
    self:OnReleaseConditionCheck()
end

function XBigWorldAgency:RegisterModule(moduleId)
    table.insert(self._MVCAList, moduleId)
end

function XBigWorldAgency:OnInitConditionCheck()
end

function XBigWorldAgency:OnReleaseConditionCheck()
end

--- 初始化X3C注册,
function XBigWorldAgency:InitX3C()
    local register = function(cmd, func, obj)
        XMVCA.X3CProxy:RegisterHandler(cmd, func, obj)
    end
    
    -- 大世界任务
    register(X3C_CMD.CMD_LEVEL_BT_UPDATE_UI_SHOW_INFO, XMVCA.XBigWorldQuest.OnBTNodeDisplayUpdate, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_NODE_STATE_CHANGED, XMVCA.XBigWorldQuest.OnBTNodeStateUpdate, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_OBJECTIVE_PROGRESS_CHANGED, XMVCA.XBigWorldQuest.OnBTObjNodeProgressUpdate, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_TRACK_UI_DISPLAY_ENTRY_PROGRESS_CHANGED, XMVCA.XBigWorldQuest.OnBTTrackUIDisplayEntryProgressUpdate,
        XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_STEP_TEXT_REFRESH, XMVCA.XBigWorldQuest.OnBTCompositeNodeTextRefresh, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_OBJECTIVE_START_UP_COMPLETE, XMVCA.XBigWorldQuest.OnBTNodeStartComplete, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_PLAY_TRACK, XMVCA.XBigWorldQuest.OnLevelPlayTrackStateChange, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_DESTROY, XMVCA.XBigWorldQuest.OnBTreeDestroy, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_ROLLBACK_BEGIN, XMVCA.XBigWorldQuest.OnBTRollBackBegin, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_LEVEL_BT_ROLLBACK_END, XMVCA.XBigWorldQuest.OnBTRollBackEnd, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_QUEST_UNDERTAKEN, XMVCA.XBigWorldQuest.OnQuestUndertaken, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_QUEST_RELAUNCH, XMVCA.XBigWorldQuest.OnQuestRelaunch, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_QUEST_FINISH_NOTIFY, XMVCA.XBigWorldQuest.OnQuestFinished, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_NOTIFY_OPEN_QUEST_DELIVERY, XMVCA.XBigWorldQuest.OpenPopupDelivery, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_OPEN_QUEST_PROCESS_POP, XMVCA.XBigWorldQuest.PopupTaskObtainByFight, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_NOTIFY_QUEST_MISSED_OCCUPATION_INFO, XMVCA.XBigWorldQuest.OnQuestOccupied, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_QUEST_AUTO_GO_TARGET, XMVCA.XBigWorldQuest.OnAutoGoToQuestTarget, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_ECOLOGY_CONSTRUCT_LOAD_COMPLETE, XMVCA.XBigWorldQuest.OnEnvironmentGroupChangeComplete, XMVCA.XBigWorldQuest)
    register(X3C_CMD.CMD_OPEN_MAINLINE_SKIP_TIP, XMVCA.XBigWorldQuest.OnOpenMainlineSkipTip, XMVCA.XBigWorldQuest)
    
    -- 大世界角色
    -- 大世界角色加载完毕
    register(X3C_CMD.CMD_TRIAL_NPC_JOIN_TEAM, XMVCA.XBigWorldCharacter.OnTrialNpcJoinTeam,
        XMVCA.XBigWorldCharacter)
    register(X3C_CMD.CMD_TRIAL_NPC_LEAVE_TEAM, XMVCA.XBigWorldCharacter.OnTrialNpcLeaveTeam,
        XMVCA.XBigWorldCharacter)

    -- 指挥官DIY
    register(X3C_CMD.CMD_SHOW_PLAYER_DIY_UI, XMVCA.XBigWorldCommanderDIY.OpenMainUi, XMVCA.XBigWorldCommanderDIY)

    -- 短信系统
    register(X3C_CMD.CMD_BIG_WORLD_MESSAGE_RECEIVE, XMVCA.XBigWorldMessage.OnReceiveMessage, XMVCA.XBigWorldMessage)
    -- 地图系统
    register(X3C_CMD.CMD_SET_MAP_PIN_VISIBLE, XMVCA.XBigWorldMap.OnDisplayMapPins, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_AUTO_STOP_TRACK_MAP_PIN, XMVCA.XBigWorldMap.OnCancelTrackMapPin, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_PLAYER_ENTER_SCENE_REGION, XMVCA.XBigWorldMap.OnPlayerEnterArea, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_PLAYER_EXIT_SCENE_REGION, XMVCA.XBigWorldMap.OnPlayerExitArea, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_ADD_QUEST_MAP_PIN, XMVCA.XBigWorldMap.OnAddQuestMapPin, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_SET_MAP_PIN_SHOW_TYPE, XMVCA.XBigWorldMap.OnMapPinShowTypeChange, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_REMOVE_QUEST_MAP_PIN, XMVCA.XBigWorldMap.OnRemoveQuestMapPin, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_REMOVE_QUEST_ALL_MAP_PIN, XMVCA.XBigWorldMap.OnRemoveQuestAllMapPins, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_START_TRACK_QUEST_MAP_PIN, XMVCA.XBigWorldMap.OnTrackQuestMapPin, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_STOP_TRACK_QUEST_MAP_PIN, XMVCA.XBigWorldMap.OnCancelTrackQuestMapPin, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_TELEPORT_PLAYER_COMPLETE, XMVCA.XBigWorldMap.OnTeleportComplete, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_SET_MAP_PIN_ASSISTED_TRACK, XMVCA.XBigWorldMap.OnAssistedTrackMapPin, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_UPDATE_MAP_PIN_POSITION, XMVCA.XBigWorldMap.OnUpdateMapPinPosition, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_GET_LITTLE_MAP_RADIUS, XMVCA.XBigWorldMap.OnGetLittleMapRadius, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_FIGHT_OPEN_BIG_MAP, XMVCA.XBigWorldMap.OnOpenBigMap, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_MAP_PIN_OUT_OF_LITTLE_MAP_RANGE, XMVCA.XBigWorldMap.OnLittleMapPinRemove, XMVCA.XBigWorldMap)
    register(X3C_CMD.CMD_ECOLOGY_CONSTRUCT_CLEAR_STATE_CHANGED, XMVCA.XBigWorldMap.OnAiMemoryClearStateChange, XMVCA.XBigWorldMap)

    -- 通用功能
    register(X3C_CMD.CMD_OPEN_CONFIRM_POPUP_UI, XMVCA.XBigWorldUI.OpenConfirmPopupUiWithCmd, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_FIGHT_OPEN_UI_NOTIFY, XMVCA.XBigWorldUI.OnFightOpenUi, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_FIGHT_CLOSE_UI_NOTIFY, XMVCA.XBigWorldUI.OnFightCloseUi, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_SHOW_BIG_WORLD_OBTAIN, XMVCA.XBigWorldUI.OpenBigWorldObtainWithCmd, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_SHOW_BIG_WORLD_REWARD_SIDEBAR, XMVCA.XBigWorldUI.OpenBigWorldRewardSidebarWithCmd, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_SHOW_BIG_WORLD_REWARD_GOODS, XMVCA.XBigWorldUI.OpenBigWorldRewardGoodsWithCmd, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_OPEN_DRAMA_SKIP_POPUP_UI, XMVCA.XBigWorldUI.OpenDramaSkipPopupWithCmd, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_OPEN_QUIT_CONFIRM_POPUP_UI, XMVCA.XBigWorldUI.OpenQuitConfirmPopupWithCmd, XMVCA.XBigWorldUI)
    register(X3C_CMD.CMD_CAMERA_PHOTOGRAPH_NOTIFY_CUR_SCALE_RANGE, XMVCA.XBigWorldAlbum.NotifyCurScaleRange, XMVCA.XBigWorldAlbum)
    register(X3C_CMD.CMD_CAMERA_PHOTOGRAPH_DETECTED_ACTORS_CHANGED, XMVCA.XBigWorldAlbum.NotifyActorChange, XMVCA.XBigWorldAlbum)
    register(X3C_CMD.CMD_CAMERA_OPEN_PHOTOGRAPH_UI, XMVCA.XBigWorldAlbum.OpenPhotoGraphUi, XMVCA.XBigWorldAlbum)
    register(X3C_CMD.CMD_CAMERA_TAKE_PHOTOGRAPH_SILENT, XMVCA.XBigWorldAlbum.TakePhotoSilent, XMVCA.XBigWorldAlbum)
    register(X3C_CMD.CMD_REQUEST_SKIP_INTERFACE, XMVCA.XBigWorldFunction.OnSkipInterface, XMVCA.XBigWorldFunction)
    register(X3C_CMD.CMD_TRY_ACTIVE_GUIDE, XMVCA.XBigWorldGamePlay.TryActiveGuide, XMVCA.XBigWorldGamePlay)
    register(X3C_CMD.CMD_PRESS_QUIT_LEVEL_OR_EXIT, XMVCA.XBigWorldGamePlay.QuitLevelOrExit, XMVCA.XBigWorldGamePlay)

    -- 实例关卡相关功能(InstanceLevel)
    register(X3C_CMD.CMD_OPEN_LEAVE_INST_LEVEL_POPUP, XMVCA.XBigWorldInstance.ShowExitLevelPopup, XMVCA.XBigWorldCommon)

    -- 加载Level
    register(X3C_CMD.CMD_DLC_FIGHT_ENTER_LEVEL, XMVCA.XBigWorldGamePlay.OnEnterLevel, XMVCA.XBigWorldGamePlay)
    register(X3C_CMD.CMD_DLC_FIGHT_LEAVE_LEVEL, XMVCA.XBigWorldGamePlay.OnLeaveLevel, XMVCA.XBigWorldGamePlay)
    register(X3C_CMD.CMD_DLC_FIGHT_BEGIN_UPDATE_LEVEL, XMVCA.XBigWorldGamePlay.OnLevelBeginUpdate, XMVCA.XBigWorldGamePlay)

    -- 切换实例关卡
    register(X3C_CMD.CMD_REQUEST_ENTER_INST_LEVEL, XMVCA.XBigWorldGamePlay.CmdRequestEnterInstLevel, XMVCA.XBigWorldGamePlay)
    register(X3C_CMD.CMD_REQUEST_LEAVE_INST_LEVEL, XMVCA.XBigWorldGamePlay.CmdRequestLeaveInstLevel, XMVCA.XBigWorldGamePlay)

    -- 打开玩法主入口
    register(X3C_CMD.CMD_BIG_WORLD_MAIN_OPEN_GAMEPLAY_MAIN_ENTRANCE, XMVCA.XBigWorldGamePlay.OnOpenMainUi, XMVCA.XBigWorldGamePlay)

    -- 图文教程
    register(X3C_CMD.CMD_BIG_WORLD_SHOW_TEACH, XMVCA.XBigWorldTeach.OnShowTeach, XMVCA.XBigWorldTeach)
    register(X3C_CMD.CMD_BIG_WORLD_OPEN_TEACH_POPUP, XMVCA.XBigWorldTeach.OnOpenTeachPopup, XMVCA.XBigWorldTeach)

    -- Loading
    register(X3C_CMD.CMD_FIGHT_OPEN_LOADING, XMVCA.XBigWorldLoading.OnCmdOpenLoading, XMVCA.XBigWorldLoading)
    register(X3C_CMD.CMD_FIGHT_CLOSE_LOADING, XMVCA.XBigWorldLoading.OnCmdCloseLoading, XMVCA.XBigWorldLoading)

    -- 功能屏蔽
    register(X3C_CMD.CMD_SYSTEM_FUNCTION_ENABLE_CHANGED, XMVCA.XBigWorldFunction.OnFunctionsShieldChanged, XMVCA.XBigWorldFunction)
    register(X3C_CMD.CMD_CONTROL_SYSTEM_FUNCTION, XMVCA.XBigWorldFunction.OnControlFunctionShield, XMVCA.XBigWorldFunction)
    register(X3C_CMD.CMD_CHECK_FUNCTION_UNLOCK, XMVCA.XBigWorldFunction.CheckFunctionOpenWithCmd, XMVCA.XBigWorldFunction)

    --结算
    register(X3C_CMD.CMD_OPEN_INSTANCE_SETTLEMENT, XMVCA.XBigWorldInstance.OpenSettle, XMVCA.XBigWorldInstance)

    --战斗界面显隐
    register(X3C_CMD.CMD_FIGHT_UI_ON_ENABLED_NOTIFY, XMVCA.XBigWorldGamePlay.OnFightUiEnable, XMVCA.XBigWorldGamePlay)
    register(X3C_CMD.CMD_FIGHT_UI_ON_DISABLED_NOTIFY, XMVCA.XBigWorldGamePlay.OnFightUiDisable, XMVCA.XBigWorldGamePlay)
    register(X3C_CMD.CMD_FIGHT_BIG_WORLD_REVIVE_UI_SHOW_CHANGED, XMVCA.XBigWorldUI.OnFightBigWorldReviveUiShowChanged,
        XMVCA.XBigWorldUI)

    -- 第一人称
    register(X3C_CMD.CMD_SEND_SET_PLAYER_FIRST_PERSON_MODE_EVENT, XMVCA.XBigWorldGamePlay.OnPerspectiveModeChanged, XMVCA.XBigWorldGamePlay)
    register(X3C_CMD.CMD_GET_SYSTEM_SAVED_FIRST_PERSON_MODE, XMVCA.XBigWorldGamePlay.OnFightGetPerspectiveState, XMVCA.XBigWorldGamePlay)

    self:OnInitX3C()
end

function XBigWorldAgency:OnInitX3C()
end

---处理大世界关卡完成通知，由具体玩法覆写。
---@param data { StageId: number }
function XBigWorldAgency:OnBigWorldStageFinish(data)
    XLog.Error("当前大世界玩法未实现关卡完成处理，StageId=" .. tostring(data.StageId))
end

function XBigWorldAgency:InitConfig()
    CsBigWorldConfig.Instance:Init()
    XMVCA.XBigWorldUI:OnEnterBigWorld()
end

function XBigWorldAgency:DisposeConfig()
    XMVCA.XBigWorldUI:OnExitBigWorld()
    CsBigWorldConfig.Instance:Dispose()
end

function XBigWorldAgency:BeforeEnterGame()
    self:OnBeforeEnter()
end

function XBigWorldAgency:OnBeforeEnter()
end

function XBigWorldAgency:AfterEnterGame()
    self:OnAfterEnterGame()
end

function XBigWorldAgency:OnAfterEnterGame()
end

function XBigWorldAgency:EnterFight()
    self:InitInputMapStack()
    -- 回放复用调试链路(IsInDebugGame=true)，但仍应按常规入场打开大世界 Hud，故排除回放态
    local isDebugInstLevel = XMVCA.XBigWorldGamePlay:IsInDebugGame() and not XMVCA.XBigWorldGamePlay:IsReplaying() and XMVCA.XBigWorldGamePlay:IsInstLevel()
    local isHaru2CeLevel = XMVCA.XBigWorldGamePlay:GetCurrentLevelId() == HARU2_CE_LEVEL_ID
    -- 6018 调试副本与正式 CE 副本都只显示 Haru2 战斗 UI，不叠加空花大世界 Hud
    if isDebugInstLevel or isHaru2CeLevel then
        self:CloseHud()
    else
        self:OpenHud()
    end
    XMVCA.XBigWorldMap:InitMapPinData(XMVCA.XBigWorldGamePlay:GetCurrentWorldId())
    XMVCA.XBigWorldFunction:RegisterFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.Perspective, self,
            self.OnPerspectiveChangeControlState)
    self:OnEnterFight()
end

function XBigWorldAgency:OnEnterFight()
end

function XBigWorldAgency:ExitFight()
    XMVCA.XBigWorldNews:SaveAllLocalData()
    XMVCA.XBigWorldFunction:RemoveFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.Perspective, self,
            self.OnPerspectiveChangeControlState)
    self:CloseHud()
    self:OnExitFight()
end

function XBigWorldAgency:OnExitFight()
end

---退出大世界时是否延迟清理界面。
---@return boolean
function XBigWorldAgency:IsBigWorldUIClearDelayed()
    return false
end

function XBigWorldAgency:EnterLevel(levelId)
    self:OnEnterLevel(levelId)
end

function XBigWorldAgency:OnEnterLevel(levelId)
end

function XBigWorldAgency:LeaveLevel(levelId)
    XMVCA.XBigWorldMap:ClearCurrentAreaGroupData()
    self:OnLeaveLevel(levelId)
end

function XBigWorldAgency:OnLeaveLevel(levelId)
end

---按副本类型打开默认退出弹窗，玩法可覆写此入口。
function XBigWorldAgency:ShowExitLevelPopup()
    local instanceAgency = XMVCA.XBigWorldInstance
    local levelId = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()
    ---@type StatusSyncFight.XTableLevel
    local template = CS.StatusSyncFight.XLevelConfig.GetTemplate(levelId)
    local levelSubType = template and template.LevelSubType or nil
    if levelSubType == instanceAgency.LevelSubType.StoryInst then
        instanceAgency:ShowExitStoryInstPopup(levelId)
    elseif levelSubType == instanceAgency.LevelSubType.LevelPlayInst then
        instanceAgency:ShowExitPlayInstPopup(levelId)
    else
        XLog.Error("打开二次确认弹窗失败 LevelId = " .. tostring(levelId) .. " LevelSubType = " .. tostring(levelSubType))
    end
end

---提供本玩法的大世界副本结算对象，玩法可覆写此入口换用自己的结算。
---@return XBigWorldSettle
function XBigWorldAgency:GetSettle()
    if not self._Settle then
        self._Settle = require("XModule/XBigWorldInstance/Settle/XBigWorldSettle").New()
    end
    return self._Settle
end

---请求离开当前副本。
---@param saveOption number
function XBigWorldAgency:RequestLeaveInstLevel(saveOption)
    XMVCA.XBigWorldGamePlay:RequestLeaveInstLevel(saveOption)
end

function XBigWorldAgency:LevelBeginUpdate(levelId)
    XMVCA.XBigWorldMap:SendCurrentTrackCommand()
    XMVCA.XBigWorldTeach:TryShowTeach()
    self:OnLevelBeginUpdate()
end

function XBigWorldAgency:OnLevelBeginUpdate()
end

function XBigWorldAgency:UpdatePlayerData(res)
    if not res then
        return
    end
    self._Model:UpdateFinishGuideDict(res.BigWorldGuideData)
    self._Model:InitCustomParam(res.CustomParamMarkData)
    self:OnUpdatePlayerData(res)
end

function XBigWorldAgency:OnUpdatePlayerData(res)
end

--- 更新世界数据
---@param res Protocol.Protocol.Frontend.DlcWorldSaveDataResponse
function XBigWorldAgency:UpdateWorldData(res)
    self:OnUpdateWorldData(res)
end

function XBigWorldAgency:OnUpdateWorldData(res)
end

function XBigWorldAgency:Exit()
    --- 清理试用角色
    XMVCA.XBigWorldCharacter:ClearTrialCharacterIds()
    self:OnExit()
end

function XBigWorldAgency:OnExit()
end

function XBigWorldAgency:DoRegisterMVCA()
    if self._IsMVCARegistered then
        return
    end
    self._IsMVCARegistered = true
    local newlyRegistered = {}
    --先注册BigWorld
    for _, moduleId in ipairs(self._MVCAList) do
        if not XMVCA:IsRegisterAgency(moduleId) then
            XMVCA:RegisterAgency(moduleId)
            newlyRegistered[#newlyRegistered + 1] = moduleId
        end
    end
    --再初始化，为了不影响Agency顺序；只对本次新建的调 InitDynamicRegister，避免重复 hook RPC/Event
    for _, moduleId in ipairs(newlyRegistered) do
        local agency = XMVCA:GetAgency(moduleId)
        if agency then
            agency:InitDynamicRegister()
        end
    end
    --在注册子类
    self:OnRegisterMVCA()
end

function XBigWorldAgency:OnRegisterMVCA()
end

function XBigWorldAgency:DoUnRegisterMVCA()
    if not self._IsMVCARegistered then
        return
    end
    self._IsMVCARegistered = false
    --先注销子类
    self:OnUnRegisterMVCA()
    --再注销BigWorld
    for i = #self._MVCAList, 1, -1 do
        local moduleId = self._MVCAList[i]
        if XMVCA:IsRegisterAgency(moduleId) then
            XMVCA:ReleaseModule(moduleId)
        end
    end
end

function XBigWorldAgency:OnUnRegisterMVCA()
end

---当前玩法是否启用大世界活动 Agency。
---@return boolean
function XBigWorldAgency:IsActivityAgencyEnabled()
    return true
end

---退出大世界时是否启用当前玩法所属模块的释放流程。
---@return boolean
function XBigWorldAgency:IsModuleReleaseOnExitEnabled()
    return true
end

function XBigWorldAgency:OnRelease()
    self._IsMVCARegistered = nil
end

function XBigWorldAgency:InitPerspective(perspectiveData)
    self._Model:InitPerspective(perspectiveData)
end

function XBigWorldAgency:UpdatePerspective(groupId, perspectiveId)
    self._Model:UpdatePerspective(groupId, perspectiveId)
end

function XBigWorldAgency:IsSavePerspective(levelId)
    return self._Model:IsSavePerspective(levelId)
end

function XBigWorldAgency:GetPerspective(levelId)
    return self._Model:GetPerspective(levelId)
end

function XBigWorldAgency:GetPerspectiveGroupId(levelId)
    return self._Model:GetPerspectiveGroupId(levelId)
end

---@param controlData XBWFunctionControlData
function XBigWorldAgency:OnPerspectiveChangeControlState(controlData)
    local disable = controlData:GetArgByIndex(1)

    self._IsDisablePerspective = disable

    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_PERSPECTIVE_DISABLE)
end

function XBigWorldAgency:IsDisablePerspective()
    return self._IsDisablePerspective
end

--region BigWorldConfig

function XBigWorldAgency:GetInt(key)
    return CsBigWorldConfig.Instance:GetInt(key)
end

function XBigWorldAgency:GetFloat(key)
    return CsBigWorldConfig.Instance:GetFloat(key)
end

function XBigWorldAgency:GetBool(key)
    return CsBigWorldConfig.Instance:GetBool(key)
end

function XBigWorldAgency:GetString(key)
    return CsBigWorldConfig.Instance:GetString(key)
end

function XBigWorldAgency:GetCookieKey(key)
    return self._Model:GetCookieKey(key)
end

function XBigWorldAgency:GetQualityIcon(quality)
    local key = self._QualityPathKey[quality]

    return self:GetString(key)
end

--endregion BigWorldConfig

--region 主界面跳转

function XBigWorldAgency:OpenMenu()
    XMVCA.XBigWorldUI:Open("UiBigWorldMenu")
end

function XBigWorldAgency:OpenQuest(index, questId)
    index = index or 1
    questId = questId or XMVCA.XBigWorldQuest:GetTrackQuestId()
    XMVCA.XBigWorldQuest:OpenQuestMain(index, questId)
end

function XBigWorldAgency:OpenBackpack()
    XMVCA.XBigWorldUI:Open("UiBigWorldBackpack")
end

---背包是否存在未查看物品。
---@return boolean
function XBigWorldAgency:HasUnreadBackpackItem()
    return XMVCA.XBigWorldBackpack:CheckHasNotRecord()
end

---当前玩法是否提供背包功能。
---@return boolean
function XBigWorldAgency:IsBackpackAvailable()
    return true
end

---空花设置界面默认展示的页签类型。
---@return number[]
function XBigWorldAgency:GetDefaultSetTypes()
    return {
        XEnumConst.BWSetting.SetType.Voice,
        XEnumConst.BWSetting.SetType.Graphics,
        XEnumConst.BWSetting.SetType.Other,
        XEnumConst.BWSetting.SetType.Input,
    }
end

---当前大世界的数据归属标识，供共享模块按数据表 BelongType 字段过滤：1空花 2主线。
---@return number
function XBigWorldAgency:GetDataBelongType()
    return XEnumConst.BWDataBelong.BigWorld
end

---按当前玩法归属解析功能Id：本类为空花语义，传空花Id原样返回；主线等其它玩法在各自 Agency 覆写自持映射。
---共享功能显隐与门禁统一走 CheckFunctionOpen(GetBelongFunctionId(空花Id))。
---@param functionId number 空花侧功能Id（XBWFunctionId 2000xx 段；主线侧功能Id传入会被判 nil）
---@return number|nil 当前玩法实际功能Id
function XBigWorldAgency:GetBelongFunctionId(functionId)
    return functionId
end

---当前玩法是否存在未读短信。玩法接入专属短信数据后覆写本方法实现数据隔离。
---@return boolean
function XBigWorldAgency:HasUnreadMessage()
    return XMVCA.XBigWorldMessage:CheckUnReadMessage()
end

---当前玩法的未读短信是否被玩法屏蔽。
---@return boolean
function XBigWorldAgency:IsUnreadMessageShielded()
    return XMVCA.XBigWorldMessage:CheckUnReadMessageShield()
end

---当前玩法是否存在强制短信。
---@return boolean
function XBigWorldAgency:HasForceMessage()
    return XMVCA.XBigWorldMessage:CheckHaveForceMessage()
end

---当前玩法是否存在未记录短信。
---@return boolean
function XBigWorldAgency:HasUnrecordedMessage()
    return XMVCA.XBigWorldMessage:CheckMessageUnRecord()
end

---打开未读短信界面。
function XBigWorldAgency:OpenUnreadMessage()
    XMVCA.XBigWorldMessage:OpenUnReadMessageUi()
end

---当前玩法是否存在未读教学。玩法接入专属教学数据后覆写本方法实现数据隔离。
---@return boolean
function XBigWorldAgency:HasUnreadTeach()
    return XMVCA.XBigWorldTeach:CheckHasUnReadTeach()
end

function XBigWorldAgency:OpenMessage()
    if not XMVCA.XBigWorldFunction:DetectionFunction(self:GetBelongFunctionId(XMVCA.XBigWorldFunction.FunctionId.BigWorldMessage)) then
        return
    end
    XMVCA.XBigWorldMessage:OpenMessageUi()
end

function XBigWorldAgency:OpenTeam()
    if not XMVCA.XBigWorldFunction:DetectionFunction(self:GetBelongFunctionId(XMVCA.XBigWorldFunction.FunctionId.BigWorldTeam)) then
        return
    end
    if XMVCA.XBigWorldGamePlay:IsCurrentNpcSit() then
        XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("CurStatusCannotOpen"))
        return
    end
    XMVCA.XBigWorldUI:Open("UiBigWorldRoleRoom")
end

function XBigWorldAgency:OpenExplore()
    XMVCA.XBigWorldCourse:OpenMainUi(nil, true)
end

function XBigWorldAgency:OpenPhoto(isSequence, ...)
    if not XMVCA.XBigWorldFunction:DetectionFunction(self:GetBelongFunctionId(XMVCA.XBigWorldFunction.FunctionId.BigWorldAlbum)) then
        return
    end

    local t = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_CAN_OPEN)
    if t.CanOpen then
        XMVCA.XBigWorldUI:OpenWithFightSequence("UiBigWorldPhotographControl", not isSequence, ...)
    else
        XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("CurStatusCannotOpen"))
    end
end

function XBigWorldAgency:OpenTeaching()
    XMVCA.XBigWorldTeach:OpenTeachMainUi()
end

function XBigWorldAgency:OpenSetting()
    XMVCA.XBigWorldSet:OpenSettingUi()
end

function XBigWorldAgency:OpenMap()
    XMVCA.XBigWorldMap:OpenBigWorldMapUi()
end

function XBigWorldAgency:OpenFashion(characterId, typeIndex)
    XMVCA.XBigWorldUI:Open("UiBigWorldCoating", characterId, typeIndex)
end

---当前玩法的 HUD 界面名，主线大世界覆写为主线 HUD。
---@return string
function XBigWorldAgency:GetHudName()
    return "UiBigWorldHud"
end

function XBigWorldAgency:OpenHud()
    local hudName = self:GetHudName()
    if XLuaUiManager.IsUiLoad(hudName) then
        return
    end
    XMVCA.XBigWorldUI:Open(hudName)
end

function XBigWorldAgency:CloseHud()
    XMVCA.XBigWorldUI:Close(self:GetHudName())
end

function XBigWorldAgency:SetHudActive(value)
    --HUD 未加载时事件会被丢弃，先缓存目标状态，HUD 加载后按缓存校正，避免显隐事件丢失导致 HUD 状态错误
    self._CacheHudActive = value and true or false
    if not XLuaUiManager.IsUiLoad(self:GetHudName()) then
        return
    end
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_SET_UI_HUD_ACTIVE, value)
end

---获取最近一次 SetHudActive 的目标状态（缺省为显示）
function XBigWorldAgency:GetCacheHudActive()
    if self._CacheHudActive == nil then
        return true
    end
    return self._CacheHudActive
end

function XBigWorldAgency:OnFightOpenFirstPerson(data)
    if not data then
        XLog.Error("OnFightOpenFirstPerson data is nil")
        return
    end
    XMVCA.XBigWorldUI:OpenPerspectiveUi(data.LevelId, data.IsShowClose, data.TxtExplain, data.ConfirmCb)
end

function XBigWorldAgency:RecordHudClick(btnIndex)
end

--endregion 主界面跳转


--region 引导配置

function XBigWorldAgency:LoadGuide()
end

function XBigWorldAgency:UnloadGuide()
end

---@return table<number, XTableBigworldGuideGroup>
function XBigWorldAgency:GetBigWorldGuideGroupTemplates()
    return self._Model:GetBigWorldGuideGroupTemplates()
end

---@return XTableBigworldGuideGroup
function XBigWorldAgency:GetBigWorldGuideGroupTemplateById(guideId)
    return self._Model:GetBigWorldGuideGroupTemplateById(guideId)
end

---@return table<number, XTableGuideComplete>
function XBigWorldAgency:GetBigWorldGuideCompleteTemplates()
    return self._Model:GetBigWorldGuideCompleteTemplates()
end

---@return XTableGuideComplete
function XBigWorldAgency:GetBigWorldGuideCompleteTemplateById(completeId)
    return self._Model:GetBigWorldGuideCompleteTemplateById(completeId)
end

---@return XTableGuideText
function XBigWorldAgency:GetBigWorldGuideTextTemplate(textId)
end

---@return string
function XBigWorldAgency:GetBigWorldGuideIcon(iconId)
end

--endregion


--region 通用奖励弹窗
function XBigWorldAgency:BigWorldNotifyReward(data)
    if not data then
        return
    end
    XMVCA.XBigWorldUI:OpenBigWorldRewardGoods(data.RewardGoodsList)
end

function XBigWorldAgency:RequestBigWorldMarkParam(paramId, isUnmark, cb)
    if not paramId or paramId <= 0 then
        XLog.Warning("RequestBigWorldMarkParam paramId is invalid")
        return
    end
    if self:CheckParamMarked(paramId) then
        XLog.Error("RequestBigWorldMarkParam paramId is already marked")
        return
    end
    XNetwork.Call("BigWorldMarkCustomParamRequest", { Id = paramId, IsUnmark = isUnmark }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        if isUnmark then
            self._Model:RemoveCustomParam(paramId)
        else
            self._Model:AddCustomParam(paramId)
        end
        if cb then
            cb()
        end
    end)
end

-- 批量标记/取消标记自定义参数。marks = { [customParamId] = isMark } ，isMark=true 标记，false 取消标记。
-- 参数结构对齐前端协议 BigWorldMultiMarkCustomParamRequest.ChangedCustomParamMarks(value 语义为 IsMark)。
function XBigWorldAgency:RequestBigWorldMarkParamBatch(marks, cb)
    if XTool.IsTableEmpty(marks) then
        XLog.Warning("RequestBigWorldMarkParamBatch marks is empty")
        return
    end
    XNetwork.Call("BigWorldMultiMarkCustomParamRequest", { ChangedCustomParamMarks = marks }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        -- 通讯成功后同步刷新本地 _CustomParamDict：IsMark=true 标记(Add)，IsMark=false 取消(Remove)
        for paramId, isMark in pairs(marks) do
            if isMark then
                self._Model:AddCustomParam(paramId)
            else
                self._Model:RemoveCustomParam(paramId)
            end
        end
        if cb then
            cb()
        end
    end)
end

--endregion

function XBigWorldAgency:BeginOpenGuide()
    if XMVCA.XBigWorldGamePlay.IsDisableOpenGuide() then
        return XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_OPEN_GUIDE_FINISH)
    end
    local openGuideActionList = self:GetOpenGuideActionList()
    if XTool.IsTableEmpty(openGuideActionList) then
        return XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_OPEN_GUIDE_FINISH)
    end
    ---@type XBigWorldOpenGuide
    local beginGuide = require("XModule/XBigWorldGamePlay/OpeningGuide/XBigWorldOpenGuide").New()
    for _, template in ipairs(openGuideActionList) do
        if not self:CheckOpenGuideFinish(template.Id) then
            beginGuide:AddAction(template)
        end
    end
    self._OpenGuide = beginGuide

    beginGuide:Start()
end

--- 退出开场引导
function XBigWorldAgency:TryExitOpenGuide()
    if not self._OpenGuide then
        return
    end
    self._OpenGuide:PreExit()
    self._OpenGuide = nil
end

function XBigWorldAgency:IsInOpenGuide()
    return self._OpenGuide ~= nil
end

---@return XTableBigWorldOpenGuide[]
function XBigWorldAgency:GetOpenGuideActionList()
end

function XBigWorldAgency:CheckOpenGuideFinish(guideId)
    return self._Model:CheckOpenGuideFinish(guideId)
end

function XBigWorldAgency:AddFinishGuideDict(guideId)
    self._Model:AddFinishGuideDict(guideId)
end

function XBigWorldAgency:GetDefaultInputMapId()
    return CS.XInputMapId.System
end

function XBigWorldAgency:InitInputMapStack()
    self._EnterInputMapId = self:GetDefaultInputMapId()
    self:OnInputMapChanged(self._EnterInputMapId)
end

function XBigWorldAgency:OnInputMapChanged(inputMapId)
    local current = CS.XInputManager.CurInputMapID
    --将当前操作类型压栈
    self._InputMapIdStack:Push(inputMapId)
    --类型一致，则不设置
    if current == inputMapId then
        return
    end
    CS.XInputManager.SetCurInputMap(inputMapId)
end

function XBigWorldAgency:OnInputMapResume()
    --不应该出现这种情况
    if self._InputMapIdStack:Count() <= 0 then
        CS.XInputManager.SetCurInputMap(self._EnterInputMapId)
        return
    end
    --栈内只剩一个元素
    if self._InputMapIdStack:Count() == 1 then
        CS.XInputManager.SetCurInputMap(self._InputMapIdStack:Peek())
        return
    end
    --出栈
    self._InputMapIdStack:Pop()
    local current = CS.XInputManager.CurInputMapID
    local peek = self._InputMapIdStack:Peek()
    if current == peek then
        return
    end
    --设置为栈顶类型
    CS.XInputManager.SetCurInputMap(peek)
end

function XBigWorldAgency:CheckParamMarked(paramId)
    return self._Model:CheckParamMarked(paramId)
end

---@param template XTableCondition
function XBigWorldAgency:CheckParamMarkedCondition(template)
    local worldId = template.Params[1]
    local paramId = template.Params[2]
    local isMarked = template.Params[3] == 1
    if not paramId or paramId <= 0 then
        XLog.Error("CheckParamMarkedCondition paramId is invalid", template.Id)
        return true, ""
    end
    return self:CheckParamMarked(paramId) == isMarked, template.Desc
end

--region DLC区分 - 大世界

function XBigWorldAgency:ExGetDlcModelIdByCharacterData(characterData)
    return XMVCA.XBigWorldCharacter:ExGetDlcModelIdByCharacterData(characterData)
end

function XBigWorldAgency:ExGetDlcModelIdByFashionId(fashionId, colorId)
    local uiModelId = XMVCA.XBigWorldCharacter:GetUiModelIdByFashionId(fashionId, colorId, true)

    return XMVCA.XBigWorldResource:GetDlcModelId(uiModelId)
end

function XBigWorldAgency:GetFightCharHeadIcon(worldNpcData)
    return XMVCA.XBigWorldCharacter:GetFightCharHeadIcon(worldNpcData)
end

function XBigWorldAgency:CheckLevelPlayFullCleared(levelPlayId)
    return XMVCA.XBigWorldInstance:CheckLevelPlayFullCleared(levelPlayId)
end

function XBigWorldAgency:CheckLevelPlayCleared(levelPlayId)
    return XMVCA.XBigWorldInstance:CheckLevelPlayCleared(levelPlayId)
end

function XBigWorldAgency:GetAnimExpressionSOGroupId(fashionId)
    return XMVCA.XBigWorldCharacter:GetAnimExpressionSOGroupId(fashionId)
end

--endregion

return XBigWorldAgency
