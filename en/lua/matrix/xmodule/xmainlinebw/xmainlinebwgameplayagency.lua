local XBigWorldAgency = require("XModule/XBigWorld/XBigWorldAgency")
local XLuaUiDramaNavigator = require("XCommon/XLuaUiDramaNavigator")
local ResultUiName = {
    Settlement = "UiMainLineBWSettlement",
    Defeat = "UiMainLineBWChallengeDefeatTips",
    Success = "UiMainLineBWChallengeSuccessTips",
}

---@type XBWFunctionId
local XBWFunctionId = require("XModule/XBigWorldFunction/XFunction/XBWFunctionId")

---@class XMainLineBWGamePlayAgency : XBigWorldAgency
---@field private _Model XMainLineBWModel
---@field private _MainAgency XMainLineBWAgency
---@field private _IsBigWorldRuntimeRegistered boolean
---@field private _IsInCombat boolean 最近一次C#推送的战斗状态，界面恢复显示时据此补齐
local XMainLineBWGamePlayAgency = XClass(XBigWorldAgency, "XMainLineBWGamePlayAgency")

---@type X3CCommand
local X3C_CMD = CS.X3CCommand

--region 生命周期

---初始化主线大世界的通用大世界生命周期。
function XMainLineBWGamePlayAgency:OnInit()
    XBigWorldAgency.OnInit(self)

    self:RegisterModule(ModuleId.XBigWorldAlbum)
    self:RegisterModule(ModuleId.XCommanderCollege)
    -- self:RegisterModule(ModuleId.XBigWorldBackpack)
    self:RegisterModule(ModuleId.XBigWorldMessage)
    self:RegisterModule(ModuleId.XBigWorldTeach)
    self:RegisterModule(ModuleId.XBigWorldSet)
    self:RegisterModule(ModuleId.XBigWorldLoading)
    self:RegisterModule(ModuleId.XBigWorldMap)

    self._IsBigWorldRuntimeRegistered = false
    self._IsInCombat = false
end

---战前剧情结束后，在原进战斗与Loading流程之前显示自动切关通关提示。
function XMainLineBWGamePlayAgency:OnBeforeEnter()
    self._MainAgency:ShowPendingCompleteTips()
end

---主线章节模块常驻，登录阶段不提前注册大世界运行期协议。
function XMainLineBWGamePlayAgency:InitRpc()
end

---主线章节模块常驻，登录阶段不提前注册大世界运行期事件。
function XMainLineBWGamePlayAgency:InitEvent()
end

function XMainLineBWGamePlayAgency:OnInitX3C()
    local register = function(cmd, func, obj)
        XMVCA.X3CProxy:RegisterHandler(cmd, func, obj)
    end

    -- 背包
    register(X3C_CMD.CMD_GET_ITEM_DATA, XMVCA.XMainLineBWItem.OnGetItemData, XMVCA.XMainLineBWItem)
    -- 关卡成就
    register(X3C_CMD.CMD_GET_ACHIEVEMENT_CFG, self.OnGetAchievementCfg, self)
    -- 战斗状态变化(入战/脱战)
    register(X3C_CMD.CMD_FIGHT_COMBAT_STATE_CHANGED, self.OnFightCombatStateChanged, self)
end

---注册通用大世界模块后，幂等注册主线大世界运行期协议与事件。
function XMainLineBWGamePlayAgency:DoRegisterMVCA()
    XBigWorldAgency.DoRegisterMVCA(self)
    self:_RegisterBigWorldRuntime()
end

---注销通用大世界模块后，重置主线大世界运行期状态。
function XMainLineBWGamePlayAgency:DoUnRegisterMVCA()
    XBigWorldAgency.DoUnRegisterMVCA(self)
    self:_ResetBigWorldRuntimeState()
end

---退出主线大世界时注销运行期协议与事件。
function XMainLineBWGamePlayAgency:OnUnRegisterMVCA()
    self:_UnregisterBigWorldRuntime()
end

function XMainLineBWGamePlayAgency:OnUpdatePlayerData(res)
    self:InitPerspective(res.FovData)
    XMVCA.XBigWorldTeach:UpdateTeachUnlockServerData(res.BigWorldHelpCourseList)
    XMVCA.XBigWorldMessage:UpdateAllMessageData(res.BigWorldMessageDict)
    XMVCA.XBigWorldMap:UpdateTrackReadyQuestMapPin(res.TraceQuestData)
end

function XMainLineBWGamePlayAgency:OnLevelBeginUpdate()
    XMVCA.XMainLineBWItem:InitConsumablesSlots()
end

function XMainLineBWGamePlayAgency:_RegisterBigWorldRuntime()
    if self._IsBigWorldRuntimeRegistered then
        return
    end

    XBigWorldAgency.InitRpc(self)
    self:AddRpc("NotifyBigWorldMainlineCompleteAchievement", handler(self, self.NotifyBigWorldMainlineCompleteAchievement))
    self:AddRpc("NotifyBigWorldMainlineHardModeStageFinish", handler(self, self.NotifyBigWorldMainlineHardModeStageFinish))
    XBigWorldAgency.InitEvent(self)
    self._IsBigWorldRuntimeRegistered = true
end

function XMainLineBWGamePlayAgency:_UnregisterBigWorldRuntime()
    if not self._IsBigWorldRuntimeRegistered then
        return
    end

    XBigWorldAgency.RemoveEvent(self)
    self:RemoveRpc()
    self._IsBigWorldRuntimeRegistered = false
end

---模块异常释放时兜底注销大世界运行期事件。
function XMainLineBWGamePlayAgency:RemoveEvent()
    self:_UnregisterBigWorldRuntime()
end

---重置单次进入主线大世界产生的运行期状态。
function XMainLineBWGamePlayAgency:_ResetBigWorldRuntimeState()
    self._InputMapIdStack = XStack.New()
    self._EnterInputMapId = nil
    self._IsDisablePerspective = false
    self._IsInCombat = false
    self._Model:ClearBigWorldRuntimeData()
end

--endregion

--region 指挥官形象

---NeedCommander 关卡进关前，指挥官 DIY 未初始化时必定弹窗；已初始化且已有任一此类关卡记录时直接进关。
---@param enterStageCallback function 继续进关
function XMainLineBWGamePlayAgency:ProcessCommanderBeforeEnterStage(enterStageCallback)
    if not self._CommanderStageIds then
        self._CommanderStageIds = {}
        for stageId, config in pairs(XMVCA.XBigWorldGamePlay:GetStageConfigs()) do
            if config.NeedCommander then
                table.insert(self._CommanderStageIds, stageId)
            end
        end
    end

    if XMVCA.XBigWorldCommanderDIY:IsInitDiy() and XMVCA.XBigWorldGamePlay:CheckEnteredStageList(self._CommanderStageIds) then
        enterStageCallback()
        return
    end

    local data = XMVCA.XBigWorldCommon:GetPopupConfirmData()

    data:InitInfo(XUiHelper.GetText("MainLineCommanderFashionTipTitle"),
        XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("MainLineCommanderFashionTipContent")))
    data:InitToggleActive(false)
    data:InitSureClick(XUiHelper.GetText("MainLineCommanderFashionTipGoSetting"), function()
        XMVCA.XBigWorldUI:OpenWithCloseCallback("UiMainLineBWDIY", enterStageCallback, true)
    end, true)
    data:InitCancelClick(XUiHelper.GetText("MainLineCommanderFashionTipNotUse"), nil, true)
    data:InitCloseClick("", nil, true)

    XMVCA.XBigWorldUI:Open("UiMainLineBWPopupConfirm", data)
end

--endregion

--region 退出流程

---结果界面仍在栈中时，延迟到战斗退出后清理，包含隐藏及资源已释放的栈项。
---@return boolean
function XMainLineBWGamePlayAgency:IsBigWorldUIClearDelayed()
    local uiManager = CS.XUiManager.Instance
    for _, uiName in pairs(ResultUiName) do
        if uiManager:IsStackUiExist(uiName) then
            return true
        end
    end
    return false
end

---主线中途离开先处理待结算关卡，无待结算时通过过渡黑幕退出。
---@param saveOption number|nil 兼容既有调用入口，主线退出不使用保存选项
function XMainLineBWGamePlayAgency:RequestLeaveInstLevel(saveOption)
    local currentStageId = XMVCA.XBigWorldGamePlay:GetCurrentStageId()

    -- 有待结算关卡时，追加当前进行中的关卡，退出交由结算界面处理。
    if self._Model.RuntimeModel:HasPendingSettlementStages() then
        self:_OpenSettlements(currentStageId)
    else
        XMVCA.XBigWorldGamePlay:ExitWorld(nil, true)
    end
end

---重开当前主线大世界关卡，复用普通关卡存档确认与木桩关直接重进流程。
function XMainLineBWGamePlayAgency:RequestRestartCurrentStage()
    local gamePlayAgency = XMVCA.XBigWorldGamePlay
    if gamePlayAgency:IsInGame() ~= ModuleId.XMainLineBW then
        XLog.Error("MainLineBW重开当前关卡失败，当前不在主线大世界玩法中")
        return
    end

    local stageId = gamePlayAgency:GetCurrentStageId()
    if not XTool.IsNumberValid(stageId) then
        XLog.Error("MainLineBW重开当前关卡失败，当前StageId无效：" .. tostring(stageId))
        return
    end

    self:RequestRestartStage(stageId, true)
end

---统一设置重开与失败重试；完成存档处理后重进，避免重复执行首次进关检查。
---@param stageId number 重开的关卡Id，退出前保存以供重新进入
---@param needConfirm boolean 是否弹出主线存档重置确认，无自身存档关卡忽略此参数
function XMainLineBWGamePlayAgency:RequestRestartStage(stageId, needConfirm)
    local restartStage = function()
        XMVCA.XBigWorldGamePlay:ExitWorld(function()
            XMVCA.XBigWorldGamePlay:ClearStagePendingCompletedAchievements(stageId)
            -- 普通关已完成存档重置，超难关无自身存档；传0避免重开再次查询和确认。
            self._MainAgency:RequestEnterStage(stageId, nil, true, 0)
        end, true)
    end

    -- 无存档关卡直接退出并重新进入，挑战关与木桩关不查询或删除存档。
    local needResetSave = self._Model.ConfigModel:HasChapterStageSave(stageId)
    if not needResetSave then
        restartStage()
        return
    end

    if needConfirm then
        self._MainAgency:RequestResetStageSave(stageId, restartStage)
    else
        self._MainAgency:RequestDeleteStageSave(stageId, restartStage)
    end
end

---在实际进战后记录时间轴最近挑战章节，木桩和其他玩法关卡不参与。
function XMainLineBWGamePlayAgency:OnEnterFight()
    XMVCA.XCommander:InitShieldController()

    local stageId = XMVCA.XBigWorldGamePlay:GetCurrentStageId()
    local configModel = self._Model.ConfigModel
    if configModel:IsStageInMainLineBW(stageId) and not configModel:IsTrainingStage(stageId) then
        XMVCA.XMainLine2:SetLastExhibitionChapterByStageId(stageId)
    end
end

---移除全部结果栈项后统一恢复界面，避免逐个关闭时重新加载旧结算。
function XMainLineBWGamePlayAgency:OnExitFight()
    XMVCA.XCommander:RemoveShieldController()

    for _, uiName in pairs(ResultUiName) do
        XLuaUiManager.Remove(uiName)
    end

    CS.XUiManager.Instance:RevertAll()
    self._MainAgency:OnExitBigWorld()
end

--endregion

--region X3C查询

---处理战斗状态变化：缓存最新状态并通知界面。
---C#仅在状态实际变化时推送，界面需配合IsInCombat补齐错过的通知。
---@param data { InCombat: boolean }
function XMainLineBWGamePlayAgency:OnFightCombatStateChanged(data)
    if not data then
        return
    end

    self._IsInCombat = data.InCombat == true
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_MAINLINE_BW_COMBAT_STATE_CHANGED,
            self._IsInCombat)
end

---查询当前是否处于战斗中，供界面恢复显示时补齐错过的状态通知。
---@return boolean
function XMainLineBWGamePlayAgency:IsInCombat()
    return self._IsInCombat == true
end

---查询单条主线大世界关卡成就配置。
---@param data { AchievementId: number }
---@return { Icon: string, Name: string, BriefDesc: string, Desc: string }|nil
function XMainLineBWGamePlayAgency:OnGetAchievementCfg(data)
    local achievementId = data and data.AchievementId
    if not XTool.IsNumberValid(achievementId) then
        XLog.Error("查询主线大世界关卡成就配置失败，AchievementId无效：" .. tostring(achievementId))
        return nil
    end

    local achievementConfig = self._Model.ConfigModel:GetStageAchievementConfig(achievementId, true)
    if not achievementConfig then
        XLog.Error("查询主线大世界关卡成就配置失败，找不到配置，AchievementId=" .. tostring(achievementId))
        return nil
    end

    return {
        Icon = achievementConfig.Icon or "",
        Name = achievementConfig.Name or "",
        BriefDesc = achievementConfig.BriefDesc or "",
        Desc = achievementConfig.Desc or "",
    }
end

--endregion

--region 关卡结算

---处理主线大世界关卡成就完成通知，按服务端通知直接记录成就。
---@param data { StageId: number, AchievementId: number }
function XMainLineBWGamePlayAgency:NotifyBigWorldMainlineCompleteAchievement(data)
    local stageId = data.StageId
    local achievementId = data.AchievementId
    XMVCA.XBigWorldGamePlay:AddStagePendingCompletedAchievement(stageId, achievementId)
end

---按通用完成通知处理普通关通关、剧情和连战；挑战关由专用协议结算，木桩仍直接退出。
---@param data { Code: number, StageId: number }
function XMainLineBWGamePlayAgency:OnBigWorldStageFinish(data)
    local stageId = data.StageId
    -- 木桩关完成后直接退出，不记录主线通关进度，也不进入结算或自动下一关流程。
    if self._Model.ConfigModel:IsTrainingStage(stageId) then
        XMVCA.XBigWorldGamePlay:ExitWorld()
        return
    end

    local stageConfig = self._Model.ConfigModel:GetStageConfig(stageId, true)
    -- 非主线Stage（如大好感关卡）也会收到通用完成通知，不走主线通关记录、战后剧情和结算队列，由各自玩法结算
    if not stageConfig then
        self:_HandleFavorStoryStageFinish(stageId)
        return
    end
    -- 通用完成通知也会发给挑战关，避免重复记录通关、播放剧情或进入普通结算队列。
    if stageConfig.MainlineStageType == self._MainAgency.EnumConst.STAGE_TYPE.HARD_MODE then
        return
    end

    self._MainAgency:RecordStageFinish(stageId)

    local endStoryId = XMVCA.XBigWorldGamePlay:GetEndStoryId(stageId)
    if endStoryId then
        XLuaUiDramaNavigator.Open(endStoryId, function()
            self:_HandleStageFinishAfterStory(stageId)
        end, 0, stageId)
    else
        self:_HandleStageFinishAfterStory(stageId)
    end
end

---大好感关卡完成：不走主线通关记录与结算队列，按通用Stage完成通知打开专用胜利结算。
---@param stageId number
function XMainLineBWGamePlayAgency:_HandleFavorStoryStageFinish(stageId)
    if not XMVCA.XFavorability:IsFavorStoryLevel(XMVCA.XBigWorldGamePlay:GetCurrentLevelId()) then
        return
    end

    local openSettle = function()
        self:GetSettle():DoSettle({ IsWin = true })
    end
    -- 配置了战后剧情时先播剧情，再开结算
    local endStoryId = XMVCA.XBigWorldGamePlay:GetEndStoryId(stageId)
    if endStoryId then
        XLuaUiDramaNavigator.Open(endStoryId, openSettle, 0, stageId)
    else
        openSettle()
    end
end

---普通关战后剧情结束后继续连战或展示结算。
---@param stageId number 本次通关的实际关卡Id
function XMainLineBWGamePlayAgency:_HandleStageFinishAfterStory(stageId)
    local stageConfig = self._Model.ConfigModel:GetStageConfig(stageId)
    -- 普通关卡先缓存通关结果，连战结束后统一展示。
    self._Model.RuntimeModel:AddPendingSettlementStage(stageId)
    local nextStageId = stageConfig.NextStageId
    local shouldAutoEnterNextStage = stageConfig.AutoEnterNextStage and XTool.IsNumberValid(nextStageId)
    if shouldAutoEnterNextStage then
        self._MainAgency:RequestAutoEnterStage(stageConfig.ChapterId, nextStageId)
    else
        self:_OpenSettlements()
    end
end

---按服务端结算通知处理胜负；胜利沿用通关记录和战后剧情，原始结果直接传给界面。
---@param resultData NotifyBigWorldMainlineHardModeStageFinishProtocol
function XMainLineBWGamePlayAgency:NotifyBigWorldMainlineHardModeStageFinish(resultData)
    local stageId = resultData.StageId
    if resultData.IsWin then
        self._MainAgency:RecordStageFinish(stageId)
        local endStoryId = XMVCA.XBigWorldGamePlay:GetEndStoryId(stageId)
        if endStoryId then
            XLuaUiDramaNavigator.Open(endStoryId, function()
                self:_OpenChallengeSettlement(resultData)
            end, 0, stageId)
            return
        end
    end
    self:_OpenChallengeSettlement(resultData)
end

---按本次胜负打开结果界面，历史数据的读取和事件监听由界面负责。
---@param resultData NotifyBigWorldMainlineHardModeStageFinishProtocol
function XMainLineBWGamePlayAgency:_OpenChallengeSettlement(resultData)
    if XMVCA.XBigWorldUI:IsShow(ResultUiName.Success) or XMVCA.XBigWorldUI:IsShow(ResultUiName.Defeat) then
        return
    end

    local uiName = resultData.IsWin and ResultUiName.Success or ResultUiName.Defeat
    XMVCA.XBigWorldUI:Open(uiName, resultData)
end

---展示待结算关卡，并可追加保存退出时的进行中关卡。
---@param underwayStageId number|nil 保存退出时的进行中关卡Id，正常结算时为空
function XMainLineBWGamePlayAgency:_OpenSettlements(underwayStageId)
    local settlementStageIds = self._Model.RuntimeModel:GetPendingSettlementStageIds()
    if XTool.IsNumberValid(underwayStageId) then
        table.insert(settlementStageIds, underwayStageId)
    end

    self._Model.RuntimeModel:ClearPendingSettlementStages()
    XMVCA.XBigWorldUI:Open(ResultUiName.Settlement, {
        SettlementStageIds = settlementStageIds,
        UnderwayStageId = underwayStageId,
    })
end

--endregion

--region 通用大世界能力覆写

---主线大世界使用自己的副本结算：好感剧情关卡胜利改用普通Stage结算界面。
---@return XMainLineBWSettle
function XMainLineBWGamePlayAgency:GetSettle()
    if not self._Settle then
        self._Settle = require("XModule/XMainLineBW/Settle/XMainLineBWSettle").New()
    end
    return self._Settle
end

---主线大世界使用空花输入映射，保证战前AVG结束后恢复到空花操作环境。
---@return number
function XMainLineBWGamePlayAgency:GetDefaultInputMapId()
    return CS.XInputMapId.SkyGarden
end

---主线大世界不启用空花活动 Agency。
---@return boolean
function XMainLineBWGamePlayAgency:IsActivityAgencyEnabled()
    return false
end

---主线章节模块在大世界外仍会使用，不启用退出释放流程。
---@return boolean
function XMainLineBWGamePlayAgency:IsModuleReleaseOnExitEnabled()
    return false
end

---主线大世界背包尚未接入，入口由 IsBackpackAvailable 隐藏。
function XMainLineBWGamePlayAgency:OpenBackpack()
    XMVCA.XMainLineBWItem:OpenBackpackUi()
end

---背包是否有未查看的新道具
---@return boolean
function XMainLineBWGamePlayAgency:HasUnreadBackpackItem()
    return not XTool.IsTableEmpty(XMVCA.XMainLineBWItem:GetUnreadItemIds())
end

---主线大世界背包尚未接入。
---@return boolean
function XMainLineBWGamePlayAgency:IsBackpackAvailable()
    return true
end

---主线副本退出入口使用主线设置界面。
function XMainLineBWGamePlayAgency:ShowExitLevelPopup()
    -- 好感剧情关卡直接复用主干原大好感战斗的设置界面
    local levelId = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()
    if XMVCA.XFavorability:IsFavorStoryLevel(levelId) then
        XLuaUiManager.Open("UiSet", true)
        return
    end
    XMVCA.XBigWorldUI:Open("UiMainLineBWSet")
end

---主线设置界面默认展示的页签类型；大好感关卡不展示关卡信息。
---@return number[]
function XMainLineBWGamePlayAgency:GetDefaultSetTypes()
    local setTypes = {
        XEnumConst.BWSetting.SetType.MainLineStageInfo,
        XEnumConst.BWSetting.SetType.MainLineVoice,
        XEnumConst.BWSetting.SetType.MainLineGraphics,
        XEnumConst.BWSetting.SetType.MainLineOther,
    }

    if XMVCA.XFavorability:IsFavorStoryLevel(XMVCA.XBigWorldGamePlay:GetCurrentLevelId()) then
        table.remove(setTypes, 1)
    end

    return setTypes
end

---主线大世界数据归属标识为主线，短信等共享数据按数据表 BelongType 字段过滤。
---@return number
function XMainLineBWGamePlayAgency:GetDataBelongType()
    return XEnumConst.BWDataBelong.MainLine
end

---空花功能Id到主线功能Id的映射（主线侧仅保留主线共享功能：短信/教学/设置直查 210002-210004；拍照/相册用 210001，与服务端 BigWorldMainlineAlbum RPC 门禁同锚）。
---映射表外的功能主线侧返回 nil，CheckFunctionOpen/DetectionFunction 对 nil 直接判关。
local SgToMainlineFunctionId = {
    [XBWFunctionId.BigWorldMessage] = XBWFunctionId.MainlineMessage,
    [XBWFunctionId.BigWorldAlbum] = XBWFunctionId.MainlinePhotograph,
}

---按主线玩法归属解析功能Id：共享模块持空花Id调用，经本表路由到主线 FunctionalOpen 行；表外功能返回 nil 判未开放。
---@param functionId number 空花侧功能Id（XBWFunctionId 2000xx 段；主线侧功能Id传入会被判 nil）
---@return number|nil 主线实际功能Id；nil=主线未开放
function XMainLineBWGamePlayAgency:GetBelongFunctionId(functionId)
    return SgToMainlineFunctionId[functionId]
end

---主线大世界使用专属拍照界面 UiMainLineBWPhotographControl，不复用空花的 UiBigWorldPhotographControl。
function XMainLineBWGamePlayAgency:OpenPhoto(isSequence, ...)
    if not XMVCA.XBigWorldFunction:DetectionFunction(self:GetBelongFunctionId(XMVCA.XBigWorldFunction.FunctionId.BigWorldAlbum)) then
        return
    end

    local t = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_CAN_OPEN)
    if t.CanOpen then
        XMVCA.XBigWorldUI:OpenWithFightSequence("UiMainLineBWPhotographControl", not isSequence, ...)
    else
        XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("CurStatusCannotOpen"))
    end
end

---主线大世界短信屏蔽状态与空花隔离。
---@return boolean
function XMainLineBWGamePlayAgency:IsUnreadMessageShielded()
    return false
end

---主线大世界使用专属 Hud 界面 UiMainLineBWHud，不复用空花大世界的 UiBigWorldHud。
function XMainLineBWGamePlayAgency:OpenHud()
    if XLuaUiManager.IsUiLoad("UiMainLineBWHud") then
        return
    end
    XMVCA.XBigWorldUI:Open("UiMainLineBWHud")
end

function XMainLineBWGamePlayAgency:CloseHud()
    XMVCA.XBigWorldUI:Close("UiMainLineBWHud")
end

function XMainLineBWGamePlayAgency:SetHudActive(value)
    if not XLuaUiManager.IsUiLoad("UiMainLineBWHud") then
        return
    end
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_SET_UI_HUD_ACTIVE, value)
end

---主线大世界的 HUD 界面名。
---@return string
function XMainLineBWGamePlayAgency:GetHudName()
    return "UiMainLineBWHud"
end

---主线大世界暂未配置开场引导，返回空列表以保持大世界流程契约。
---@return XTableBigWorldOpenGuide[]
function XMainLineBWGamePlayAgency:GetOpenGuideActionList()
    return table.empty
end

--endregion

-- region Config

function XMainLineBWGamePlayAgency:GetInt(key)
    local value = XMVCA.XMainLineBW:GetClientConfig(key)

    return value and tonumber(value) or 0
end

function XMainLineBWGamePlayAgency:GetFloat(key)
    local value = XMVCA.XMainLineBW:GetClientConfig(key)

    return value and tonumber(value) or 0
end

function XMainLineBWGamePlayAgency:GetBool(key)
    local value = XMVCA.XMainLineBW:GetClientConfig(key)

    return value and true or false
end

function XMainLineBWGamePlayAgency:GetString(key)
    return XMVCA.XMainLineBW:GetClientConfig(key)
end

function XMainLineBWGamePlayAgency:GetQualityIcon(quality)
    return XArrangeConfigs.GeQualityPath(quality)
end

-- endregion

return XMainLineBWGamePlayAgency
