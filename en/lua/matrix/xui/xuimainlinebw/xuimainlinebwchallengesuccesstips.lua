---@class XMainLineBWChallengeTaskUi
---@field TxtTask UnityEngine.UI.Text
---@field TxtNum UnityEngine.UI.Text
---@field TagComplete UnityEngine.RectTransform
---@field TagFailed UnityEngine.RectTransform

---@class XUiMainLineBWChallengeSuccessTips : XBigWorldUi
---@field private _Control XMainLineBWControl
---@field TxtStageName UnityEngine.UI.Text
---@field TxtTime UnityEngine.UI.Text 本次耗时
---@field TxtBestTime UnityEngine.UI.Text 历史最短耗时
---@field PanelTime UnityEngine.RectTransform
---@field PanelBestRating UnityEngine.RectTransform 历史记录区域
---@field ImgCurrentRating UnityEngine.UI.RawImage 本次评分图片
---@field ImgBestRating UnityEngine.UI.RawImage 历史评分图片
---@field TagNew UnityEngine.RectTransform 历史成绩新纪录标签
---@field PanelLevel UnityEngine.RectTransform 指挥官当前养成状态区域
---@field TxtLevel UnityEngine.UI.Text 当前指挥官基础等级
---@field TxtEnhance UnityEngine.UI.Text 当前版本累计获得的强化点
---@field PanelReward UnityEngine.RectTransform
---@field GridReward UnityEngine.RectTransform 通用奖励格子模板
---@field PanelChallengeTask UnityEngine.RectTransform 任务与奖励的纵向布局容器
---@field UiMainLineStageTask UiObject 挑战任务组件的节点绑定
---@field BtnRetry XUiComponent.XUiButton
---@field BtnExit XUiComponent.XUiButton
---@field private _StageId number 本次通关的实际关卡
---@field private _TaskUi XMainLineBWChallengeTaskUi 挑战任务组件的节点引用
---@field private _TaskPanel UnityEngine.Transform 任务布局区域
---@field private _LevelSEffect UnityEngine.Transform|nil 旧资源可以没有本次 S 特效
---@field private _LevelSPlusEffect UnityEngine.Transform|nil 旧资源可以没有本次 S+ 特效
---@field private _ResultData NotifyBigWorldMainlineHardModeStageFinishProtocol|nil 本次通知原始对象，只读
---@field private _RewardGrids XUiGridCommon[] 奖励格子实例缓存
---@field private _IsOperating boolean 已发起退出或重开，防止重复请求
local XUiMainLineBWChallengeSuccessTips = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWChallengeSuccessTips")

---初始化本次结果、按钮状态与奖励格子缓存。
function XUiMainLineBWChallengeSuccessTips:OnAwake()
    self._IsOperating = false
    self._StageId = 0
    self._ResultData = nil
    self._RewardGrids = {}
    self._TaskUi = {}
    self:InitComponents()
end

---使用任务组件绑定建立引用，初始化任务结果及其他占位区域。
function XUiMainLineBWChallengeSuccessTips:InitComponents()
    XTool.InitUiObjectByInstance(self.UiMainLineStageTask, self._TaskUi)
    self._TaskUi.TxtNum.gameObject:SetActiveEx(false)
    self._TaskUi.TagComplete.gameObject:SetActiveEx(false)
    self._TaskUi.TagFailed.gameObject:SetActiveEx(false)
    self._TaskPanel = self.PanelChallengeTask:Find("PanelTask")
    self.PanelTime.gameObject:SetActiveEx(true)
    self._LevelSEffect = self.PanelTime:Find("LevelSEffect")
    if XTool.UObjIsNil(self._LevelSEffect) then
        self._LevelSEffect = self.PanelTime:Find("LevelSEffect ") -- 当前资源的节点名带尾随空格
    end
    self._LevelSPlusEffect = self.PanelTime:Find("LevelSPlusEffect")
    local ratingIds = XMVCA.XMainLineBW.EnumConst.CHALLENGE_RATING_ID
    self:RefreshCurrentRatingEffects(ratingIds.NONE)
    self.ImgCurrentRating.gameObject:SetActiveEx(false)
    self.ImgBestRating.gameObject:SetActiveEx(false)
    self.TagNew.gameObject:SetActiveEx(false)
    self.PanelLevel.gameObject:SetActiveEx(true)
    self.GridReward.gameObject:SetActiveEx(false)
    self:RegisterClickEvent(self.BtnRetry, self.OnBtnRetryClick)
    self:RegisterClickEvent(self.BtnExit, self.OnBtnExitClick)
end

---保存并展示新结果，只在新结果进入时重置操作状态。
---@param resultData NotifyBigWorldMainlineHardModeStageFinishProtocol
function XUiMainLineBWChallengeSuccessTips:OnStart(resultData)
    self._ResultData = resultData
    self._StageId = resultData.StageId
    self._IsOperating = false
    self.BtnRetry:SetButtonState(CS.UiButtonState.Normal)
    self.BtnExit:SetButtonState(CS.UiButtonState.Normal)
    self:RefreshResult()
end

---首次显示或恢复显示时补读累计记录、任务状态和当前指挥官养成数据。
function XUiMainLineBWChallengeSuccessTips:OnEnable()
    self:RefreshBestRecord()
    self:RefreshTaskCompletion()
    self:RefreshCommanderInfo()
end

---释放本次结果、任务组件及奖励格子引用。
function XUiMainLineBWChallengeSuccessTips:OnRelease()
    self._TaskUi = nil
    self._TaskPanel = nil
    self._LevelSEffect = nil
    self._LevelSPlusEffect = nil
    self._ResultData = nil
    self._RewardGrids = nil
end

---由基类在显示期间管理事件订阅，隐藏及释放时自动移除。
---@return (number|string)[]
function XUiMainLineBWChallengeSuccessTips:OnGetLuaEvents()
    return {
        XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_STAGE_DATA_UPDATE,
        XEventId.EVENT_COMMANDER_DATA_UPDATE,
        XEventId.EVENT_COMMANDER_LEVEL_UPDATE,
    }
end

---按事件刷新对应区域，指挥官通知不重复刷新关卡记录。
---@param eventId number|string 关卡或指挥官数据更新事件
function XUiMainLineBWChallengeSuccessTips:OnNotify(eventId)
    if eventId == XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_STAGE_DATA_UPDATE then
        self:RefreshBestRecord()
        self:RefreshTaskCompletion()
    elseif eventId == XEventId.EVENT_COMMANDER_DATA_UPDATE or eventId == XEventId.EVENT_COMMANDER_LEVEL_UPDATE then
        self:RefreshCommanderInfo()
    end
end

---固定展示当前指挥官基础等级与当前版本累计强化点，缓存未加载时显示0。
function XUiMainLineBWChallengeSuccessTips:RefreshCommanderInfo()
    local baseLevel, totalPoints = XMVCA.XCommander:GetCultivateInfo()
    self.PanelLevel.gameObject:SetActiveEx(true)

    local levelText = XUiHelper.GetText("CommanderBaseLevelFormat", baseLevel)
    local enhanceText = XUiHelper.GetText("CommanderTotalPointsFormat", totalPoints)
    self.TxtLevel.text = levelText
    self.TxtEnhance.text = enhanceText
end

---新结果进入时刷新本次内容与固定配置，显示恢复时无需重复刷新。
function XUiMainLineBWChallengeSuccessTips:RefreshResult()
    self:RefreshStageName()
    self:RefreshCurrentRecord()
    self:RefreshRewards()
    self:RefreshTaskDescription()
    self:RefreshTaskCompletion()
end

---展示本次耗时、评分与对应特效，历史记录刷新不会影响本次特效。
function XUiMainLineBWChallengeSuccessTips:RefreshCurrentRecord()
    local ratingId = self:_RefreshRecord(self._ResultData.PassTime, self.TxtTime, self.ImgCurrentRating)
    self:RefreshCurrentRatingEffects(ratingId)
end

---按本次评级互斥显示特效。旧资源缺少动效时继续显示耗时和评分图片。
---@param ratingId number
function XUiMainLineBWChallengeSuccessTips:RefreshCurrentRatingEffects(ratingId)
    local ratingIds = XMVCA.XMainLineBW.EnumConst.CHALLENGE_RATING_ID
    if not XTool.UObjIsNil(self._LevelSEffect) then
        local isS = ratingId == ratingIds.S
        self._LevelSEffect.gameObject:SetActiveEx(isS)
    end
    if not XTool.UObjIsNil(self._LevelSPlusEffect) then
        local isSPlus = ratingId == ratingIds.S_PLUS
        self._LevelSPlusEffect.gameObject:SetActiveEx(isSPlus)
    end
end

---耗时文字与评分共用整数秒，未配置评分时仍保留耗时。
---@param passTimeMilliseconds number 调用方已确认可展示的毫秒耗时
---@param timeText UnityEngine.UI.Text 耗时文字
---@param ratingImage UnityEngine.UI.RawImage 评分图片
---@return number ratingId 传入耗时对应的评分标识
function XUiMainLineBWChallengeSuccessTips:_RefreshRecord(passTimeMilliseconds, timeText, ratingImage)
    local displayData = self._Control.StageControl:GetStageTimeScoreDisplay(self._StageId, passTimeMilliseconds)
    timeText.text = displayData.TimeText
    local hasRating = displayData.RatingIcon ~= ""
    ratingImage.gameObject:SetActiveEx(hasRating)
    if hasRating then
        ratingImage:SetRawImage(displayData.RatingIcon)
    end
    return displayData.RatingId
end

---按本次实际奖励复用格子，空列表隐藏区域和剩余实例。
function XUiMainLineBWChallengeSuccessTips:RefreshRewards()
    local rewards = self._ResultData.RewardGoodsList or table.empty
    local hasRewards = not XTool.IsTableEmpty(rewards)
    self.PanelReward.gameObject:SetActiveEx(hasRewards)
    XTool.UpdateDynamicGridCommon(self._RewardGrids, rewards, self.GridReward, self)
end

---重新读取服务端历史记录，本次毫秒耗时不高于历史最佳时显示新纪录标签。
function XUiMainLineBWChallengeSuccessTips:RefreshBestRecord()
    local stageData = self._Control.StageControl:GetStageData(self._StageId)
    local lowestPassTime = stageData and stageData.LowestPassTime
    local hasBestTime = XTool.IsNumberValid(lowestPassTime)
    local isNewRecord = hasBestTime and self._ResultData.PassTime <= lowestPassTime
    self.TagNew.gameObject:SetActiveEx(isNewRecord)
    self.PanelBestRating.gameObject:SetActiveEx(hasBestTime)
    if not hasBestTime then
        self.TxtBestTime.text = ""
        self.ImgBestRating.gameObject:SetActiveEx(false)
        return
    end

    self:_RefreshRecord(lowestPassTime, self.TxtBestTime, self.ImgBestRating)
end

---挑战章节直接使用关卡配置名称，其余关卡沿用编号与后缀格式。
function XUiMainLineBWChallengeSuccessTips:RefreshStageName()
    local stageName = self._Control.StageControl:GetStageBattleResultName(self._StageId)
    self.TxtStageName.text = stageName
end

---新结果进入时刷新任务说明和布局，累计记录更新不重复刷新固定内容。
function XUiMainLineBWChallengeSuccessTips:RefreshTaskDescription()
    local config = self._Control.StageControl:GetChallengeRewardConfig(self._StageId)

    local hasTask = config ~= nil and not string.IsNilOrEmpty(config.ChallengeQuestDesc)
    self._TaskPanel.gameObject:SetActiveEx(hasTask)
    self.UiMainLineStageTask.gameObject:SetActiveEx(hasTask)

    if hasTask then
        self._TaskUi.TxtTask.text = config.ChallengeQuestDesc
    end

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelChallengeTask)
end

---仅刷新配置中的第一个任务，完成状态取累计记录；未确认完成时默认显示失败标签。
function XUiMainLineBWChallengeSuccessTips:RefreshTaskCompletion()
    local isCompleted = self:GetTaskCompletion()
    local isIncomplete = not isCompleted
    self._TaskUi.TagComplete.gameObject:SetActiveEx(isCompleted)
    self._TaskUi.TagFailed.gameObject:SetActiveEx(isIncomplete)
end

---查询第一个挑战任务的累计完成状态，缺配置、空描述或无任务时视为未完成。
---@return boolean
function XUiMainLineBWChallengeSuccessTips:GetTaskCompletion()
    local config = self._Control.StageControl:GetChallengeRewardConfig(self._StageId)
    if not config then
        return false
    end

    local questIds = config.ChallengeQuestIds
    local objectiveIds = config.ChallengeQuestObjectiveIds
    assert(#questIds == #objectiveIds, "BigWorldMainlineChallengeReward的场景Id与任务Id数组必须等长，请检查源表的同下标配对")

    local questId = questIds[1]
    local objectiveId = objectiveIds[1]
    if questId == nil or string.IsNilOrEmpty(config.ChallengeQuestDesc) then
        return false
    end

    return XMVCA.XMainLineBW:CheckStageChallengeTaskCompleted(self._StageId, questId, objectiveId)
end

---锁定本次操作，在黑幕覆盖后重新挑战，无需再次确认。
function XUiMainLineBWChallengeSuccessTips:OnBtnRetryClick()
    if self._IsOperating then
        return
    end
    self._IsOperating = true
    local gamePlayAgency = XMVCA.XMainLineBW:GetBigWorldGamePlayAgency()
    gamePlayAgency:RequestRestartStage(self._StageId, false)
end

---锁定本次操作，并登记退出战斗后要在地图展现的胜利关卡。
function XUiMainLineBWChallengeSuccessTips:OnBtnExitClick()
    if self._IsOperating then
        return
    end
    self._IsOperating = true
    self._Control.ChapterControl:MarkPendingChallengeClearStage(self._StageId)
    XMVCA.XBigWorldGamePlay:ExitWorld(nil, true)
end

return XUiMainLineBWChallengeSuccessTips
