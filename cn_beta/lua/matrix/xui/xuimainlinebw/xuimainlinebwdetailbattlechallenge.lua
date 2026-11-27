local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

local TimeScoreUpperBoundFormat = "≤ %s"
local TimeScoreLowerBoundFormat = "> %s"
local UnlimitedTimeText = "∞"

--- 有限档显示上限，不限时档显示前一档的下限；单一不限时档显示无穷。
---@param ratingTimeList XMainLineBWRatingTimeData[] 已按门槛排序的评分列表
---@param index number 当前评分在列表中的下标
---@return string
local function FormatTimeScoreThreshold(ratingTimeList, index)
    local ratingTime = ratingTimeList[index]
    local thresholdSeconds = ratingTime.MaxPassTimeSeconds
    local thresholdFormat = TimeScoreUpperBoundFormat
    if ratingTime.IsUnlimited then
        if index == 1 then
            return UnlimitedTimeText
        end
        local previousRatingTime = ratingTimeList[index - 1]
        thresholdSeconds = previousRatingTime.MaxPassTimeSeconds
        thresholdFormat = TimeScoreLowerBoundFormat
    end

    local formattedTime = XUiHelper.GetTime(thresholdSeconds, XUiHelper.TimeFormatType.MINUTE_SECOND)
    return string.format(thresholdFormat, formattedTime)
end

---@class XMainLineBWChallengeTimeScoreUi
---@field TxtTime UnityEngine.UI.Text
---@field RImgScoreIcon UnityEngine.UI.RawImage

---@class XMainLineBWChallengeTimeUi : XMainLineBWChallengeTimeScoreUi
---@field BtnTimeScoreDetails XUiComponent.XUiButton
---@field PanelTimeScore UnityEngine.RectTransform
---@field GridTimeScore UiObject

---@class XMainLineBWChallengeDetailTaskUi
---@field TxtDesc UnityEngine.UI.Text 挑战任务描述
---@field RImgNormalOn UnityEngine.UI.RawImage 挑战任务未完成图标
---@field RImgComplete UnityEngine.UI.RawImage 挑战任务完成图标

---@class XUiMainLineBWDetailBattleChallenge : XLuaUi
---@field private _Control XMainLineBWControl
---@field BtnClose XUiComponent.XUiButton
---@field BtnEnter XUiComponent.XUiButton
---@field TxtName UnityEngine.UI.Text
---@field TxtDesc UnityEngine.UI.Text
---@field PanelPoint UnityEngine.RectTransform
---@field GridPoint UiObject
---@field ImgVtTag UnityEngine.UI.Image
---@field PanelAchievement UnityEngine.RectTransform Prefab 的 PanelTask 节点沿用此绑定名
---@field BtnMode XUiComponent.XUiButton
---@field CharacterList UnityEngine.RectTransform
---@field GridCharacter UiObject
---@field RImgIcon UnityEngine.UI.RawImage
---@field BtnLeft XUiComponent.XUiButton
---@field BtnRight XUiComponent.XUiButton
---@field BtnBackpackInfo XUiComponent.XUiButton
---@field PanelBackpackBubble UnityEngine.RectTransform 携带物品未满提示
---@field PanelReward UnityEngine.RectTransform
---@field GridReward UnityEngine.RectTransform
---@field GridTask UnityEngine.RectTransform
---@field GridTaskReward UnityEngine.RectTransform
---@field TxtName2 UnityEngine.UI.Text
---@field TxtCharacterTips UnityEngine.UI.Text
---@field PanelTime UiObject 历史时间与评分说明的节点绑定
---@field BtnClosePanelTime UnityEngine.RectTransform 评分说明的关闭遮罩
---@field private _StageId number 当前选中的实际关卡
---@field private _UnlockedStageIds number[] 节点内已解锁关卡
---@field private _SelectedStageIndex number 当前关卡在已解锁列表中的位置
---@field private _CharacterUiObjects table<number, UiObject> 按槽位缓存的敌方头像
---@field private _StagePointUiObjects UiObject[] 关卡切换圆点实例缓存
---@field private _RewardGrids XUiGridCommon[] 通关奖励格子缓存
---@field private _RewardFirstTags UnityEngine.Transform[] 奖励格子的首通标签缓存
---@field private _TaskUi XMainLineBWChallengeDetailTaskUi 任务区域的节点引用
---@field private _TaskRewardGrid XUiGridCommon 单道具任务奖励
---@field private _TimeUi XMainLineBWChallengeTimeUi 时间区域的节点引用
---@field private _TimeScoreRoot UnityEngine.Transform 包含说明背景和评分列表的整体节点
---@field private _TimeScoreUiObjects XMainLineBWChallengeTimeScoreUi[] 评分行实例缓存
---@field private _TimeScoreGroupId number 当前格子已填充的评分组，0表示尚未填充
local XUiMainLineBWDetailBattleChallenge = XLuaUiManager.Register(XLuaUi, "UiMainLineBWDetailBattleChallenge")

---初始化实例缓存和组件。
function XUiMainLineBWDetailBattleChallenge:OnAwake()
    self._UnlockedStageIds = {}
    self._CharacterUiObjects = { self.GridCharacter }
    self._StagePointUiObjects = { self.GridPoint }
    self._RewardGrids = {}
    self._RewardFirstTags = {}
    self._TaskUi = {}
    self._TimeUi = {}
    self._TimeScoreUiObjects = {}
    self._TimeScoreGroupId = 0
    self:InitComponents()
end

---初始化任务与时间组件，设置固定文案、奖励标记和初始显隐并注册交互。
function XUiMainLineBWDetailBattleChallenge:InitComponents()
    XTool.InitUiObjectByInstance(self.PanelTime, self._TimeUi)
    -- 背景与列表为兄弟节点，由共同父节点统一显隐。
    self._TimeScoreRoot = self._TimeUi.PanelTimeScore.parent
    self.PanelTime.gameObject:SetActiveEx(false)
    self:SetTimeScoreVisible(false)
    XTool.InitUiObjectByUi(self._TaskUi, self.GridTask)
    self._TaskRewardGrid = XUiGridCommon.New(self, self.GridTaskReward)
    self._TaskRewardGrid.TextOwned.gameObject:SetActiveEx(false)
    local rewardReceivedTag = self.GridReward.transform:Find("TextOwned")
    rewardReceivedTag.gameObject:SetActiveEx(false)
    self.BtnEnter:SetNameByGroup(0, XUiHelper.GetText("MainLine2BattleStartTips"))
    self._TaskRewardGrid.GameObject:SetActiveEx(false)
    self.BtnMode.gameObject:SetActiveEx(false)
    self.ImgVtTag.gameObject:SetActiveEx(false)
    self.GridPoint.gameObject:SetActiveEx(false)
    self.PanelAchievement.gameObject:SetActiveEx(false)
    self.GridCharacter.gameObject:SetActiveEx(false)
    self.TxtCharacterTips.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)
    self.PanelReward.gameObject:SetActiveEx(false)
    self.PanelBackpackBubble.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()
end

---确定节点内可切换关卡，初始选择调用方指定的关卡。
---@param stageId number 当前关卡标识
function XUiMainLineBWDetailBattleChallenge:OnStart(stageId)
    local stageNodeData = self._Control.StageControl:GetStageNodeData(stageId)
    self._UnlockedStageIds = self:GetUnlockedStageIds(stageNodeData.StageIds)
    if #self._UnlockedStageIds == 0 then
        XLog.Error(string.format("MainLineBW超难关节点%s没有已解锁的战斗关卡", tostring(stageNodeData.EntryStageId)))
        self._UnlockedStageIds = { stageId }
    end
    self._SelectedStageIndex = 1
    for index, unlockedStageId in ipairs(self._UnlockedStageIds) do
        if unlockedStageId == stageId then
            self._SelectedStageIndex = index
            break
        end
    end
    self._StageId = self._UnlockedStageIds[self._SelectedStageIndex]
    self:InitStagePoints()
end

---重新显示界面时刷新当前关卡。
function XUiMainLineBWDetailBattleChallenge:OnEnable()
    self:Refresh()
end

---隐藏时关闭评分说明，恢复显示后仍按需展开。
function XUiMainLineBWDetailBattleChallenge:OnDisable()
    self:SetTimeScoreVisible(false)
end

---由基类管理显示期间的关卡数据订阅。
---@return (number|string)[]
function XUiMainLineBWDetailBattleChallenge:OnGetLuaEvents()
    return { XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_STAGE_DATA_UPDATE }
end

---关卡数据更新时刷新历史记录、任务状态和奖励标记，保留已经展开的评分说明。
function XUiMainLineBWDetailBattleChallenge:OnNotify()
    self:RefreshTime()
    self:RefreshTaskCompletion()
    self:RefreshRewards()
end

---释放由当前界面持有的实例和关卡列表引用。
function XUiMainLineBWDetailBattleChallenge:OnRelease()
    self._CharacterUiObjects = nil
    self._StagePointUiObjects = nil
    self._UnlockedStageIds = nil
    self._RewardGrids = nil
    self._RewardFirstTags = nil
    self._TaskUi = nil
    self._TaskRewardGrid = nil
    self._TimeUi = nil
    self._TimeScoreRoot = nil
    self._TimeScoreUiObjects = nil
end

---注册关闭、进入、关卡切换、背包说明和评分说明交互。
function XUiMainLineBWDetailBattleChallenge:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnClose, self.OnBtnCloseClick)
    self:RegisterClickEvent(self.BtnEnter, self.OnBtnEnterClick)
    self:RegisterClickEvent(self.BtnLeft, self.OnBtnLeftClick)
    self:RegisterClickEvent(self.BtnRight, self.OnBtnRightClick)
    self:RegisterClickEvent(self.BtnBackpackInfo, self.OnBtnBackpackInfoClick)
    self:RegisterClickEvent(self.BtnClosePanelTime, self.OnBtnClosePanelTimeClick)
    local onTimeScoreDetailsClick = handler(self, self.OnBtnTimeScoreDetailsClick)
    self._TimeUi.BtnTimeScoreDetails:AddEventListener(onTimeScoreDetailsClick)
end

---首次展开或评分组变更时填充列表，同组重复展开只切换显隐。
function XUiMainLineBWDetailBattleChallenge:OnBtnTimeScoreDetailsClick()
    local isVisible = not self._TimeScoreRoot.gameObject.activeSelf
    if isVisible then
        isVisible = self:RefreshTimeScore()
    end
    self:SetTimeScoreVisible(isVisible)
end

---点击关闭遮罩时收起说明。
function XUiMainLineBWDetailBattleChallenge:OnBtnClosePanelTimeClick()
    self:SetTimeScoreVisible(false)
end

---评分说明背景、列表和关闭遮罩保持相同的可见状态。
---@param isVisible boolean 是否展开评分说明
function XUiMainLineBWDetailBattleChallenge:SetTimeScoreVisible(isVisible)
    self._TimeScoreRoot.gameObject:SetActiveEx(isVisible)
    self.BtnClosePanelTime.gameObject:SetActiveEx(isVisible)
end

---查看当前实际关卡的携带限制和临时赠送道具。
function XUiMainLineBWDetailBattleChallenge:OnBtnBackpackInfoClick()
    XLuaUiManager.Open("UiMainLineBWChallengeBackpackPopup", self._StageId)
end

---关闭超难关详情。
function XUiMainLineBWDetailBattleChallenge:OnBtnCloseClick()
    self:Close()
end

---关闭详情前保存关卡Id，由主线入口取得实际章节并处理存档确认。
function XUiMainLineBWDetailBattleChallenge:OnBtnEnterClick()
    local stageId = self._StageId
    self:Close()
    XMVCA.XMainLineBW:RequestEnterStage(stageId)
end

---循环切换至上一个已解锁关卡。
function XUiMainLineBWDetailBattleChallenge:OnBtnLeftClick()
    local selectedStageIndex = self._SelectedStageIndex - 1
    if selectedStageIndex < 1 then
        selectedStageIndex = #self._UnlockedStageIds
    end
    self:SelectStage(selectedStageIndex)
end

---循环切换至下一个已解锁关卡。
function XUiMainLineBWDetailBattleChallenge:OnBtnRightClick()
    local selectedStageIndex = self._SelectedStageIndex + 1
    if selectedStageIndex > #self._UnlockedStageIds then
        selectedStageIndex = 1
    end
    self:SelectStage(selectedStageIndex)
end

---过滤节点内未解锁的实际关卡，保持配置顺序。
---@param stageIds number[] 节点关卡列表
---@return number[] unlockedStageIds
function XUiMainLineBWDetailBattleChallenge:GetUnlockedStageIds(stageIds)
    local unlockedStageIds = {}
    for _, stageId in ipairs(stageIds) do
        if self._Control.StageControl:IsStageUnlocked(stageId) then
            table.insert(unlockedStageIds, stageId)
        end
    end
    return unlockedStageIds
end

---仅组合关卡显示切换入口，并按已解锁关卡数建立圆点。
function XUiMainLineBWDetailBattleChallenge:InitStagePoints()
    local isMultipleStage = #self._UnlockedStageIds > 1
    self.PanelPoint.gameObject:SetActiveEx(isMultipleStage)
    self.BtnLeft.gameObject:SetActiveEx(isMultipleStage)
    self.BtnRight.gameObject:SetActiveEx(isMultipleStage)
    if not isMultipleStage then
        return
    end
    for index = 1, #self._UnlockedStageIds do
        if not self._StagePointUiObjects[index] then
            local gameObject = CS.UnityEngine.Object.Instantiate(self.GridPoint.gameObject, self.PanelPoint.transform)
            self._StagePointUiObjects[index] = gameObject:GetComponent("UiObject")
        end
    end
end

---按当前实际关卡调度各展示区域的刷新。
function XUiMainLineBWDetailBattleChallenge:Refresh()
    self:RefreshInfo()
    self:RefreshTask()
    self:RefreshCharacters()
    self:RefreshRewards()
    self:RefreshStagePoints()
    self:RefreshTime()
    self:RefreshBackpackInfo()
end

---入口按配置行显隐；携带配置合法时，提示任一道具常驻数量不足。
function XUiMainLineBWDetailBattleChallenge:RefreshBackpackInfo()
    local backpackConfig = self._Control.StageControl:GetStageItemLimitConfig(self._StageId)
    local hasBackpackConfig = backpackConfig ~= nil
    self.BtnBackpackInfo.gameObject:SetActiveEx(hasBackpackConfig)
    -- 先清理上次提示，避免缺配置或配置非法时残留气泡。
    self.PanelBackpackBubble.gameObject:SetActiveEx(false)
    if not hasBackpackConfig then
        return
    end

    local itemIds = backpackConfig.ItemLimitIds
    local itemCounts = backpackConfig.ItemLimitCounts
    if #itemIds ~= #itemCounts then
        local errorMessage = string.format("超难关背包配置错误：StageId=%s，携带道具Id与数量未一一对应", self._StageId)
        XLog.Error(errorMessage)
        return
    end
    local hasInsufficientItems = false
    -- 发现不足后仍继续校验，全部携带配置合法才显示气泡。
    for index, itemId in ipairs(itemIds) do
        local limitCount = itemCounts[index]
        if itemId <= 0 or limitCount <= 0 then
            local errorMessage = string.format("超难关背包配置错误：StageId=%s，携带列表第%s项道具Id或数量非法", self._StageId, index)
            XLog.Error(errorMessage)
            return
        end
        local itemExists = XMVCA.XMainLineBWItem:CheckItemExist(itemId)
        if not itemExists then
            local errorMessage = string.format("超难关背包配置错误：StageId=%s，携带道具Id=%s不存在", self._StageId, itemId)
            XLog.Error(errorMessage)
            return
        end
        -- 仅比较常驻数量，未加载或缺道具按零处理；临时数量及赠送列表不参与判断。
        local ownedCount = XMVCA.XMainLineBWItem:GetSaveItemCount(itemId)
        if ownedCount < limitCount then
            hasInsufficientItems = true
        end
    end
    self.PanelBackpackBubble.gameObject:SetActiveEx(hasInsufficientItems)
end

---满足超难关、首通与有效耗时条件时填入成绩，否则清理时间和评分显示。
function XUiMainLineBWDetailBattleChallenge:RefreshTime()
    local isChallengeStage = XMVCA.XMainLineBW:IsChallengeStage(self._StageId)
    local stageData = self._Control.StageControl:GetStageData(self._StageId)
    local lowestPassTime = stageData and stageData.LowestPassTime
    local hasPassed = stageData ~= nil and stageData.Passed == true
    local hasPassTime = lowestPassTime ~= nil and lowestPassTime > 0
    local isVisible = isChallengeStage and hasPassed and hasPassTime

    local timeText = ""
    local ratingIcon = ""
    if isVisible then
        local displayData = self._Control.StageControl:GetStageTimeScoreDisplay(self._StageId, lowestPassTime)
        timeText = displayData.TimeText
        ratingIcon = displayData.RatingIcon
    end

    local hasRating = ratingIcon ~= ""
    self.PanelTime.gameObject:SetActiveEx(isVisible)
    self._TimeUi.TxtTime.text = timeText
    self._TimeUi.RImgScoreIcon.gameObject:SetActiveEx(hasRating)
    self._TimeUi.BtnTimeScoreDetails.gameObject:SetActiveEx(hasRating)
    if hasRating then
        self._TimeUi.RImgScoreIcon:SetRawImage(ratingIcon)
    else
        self:SetTimeScoreVisible(false)
    end
end

---复用当前组的评分行，不缓存其他组；空结果不标记为已填充。
---@return boolean hasRatings 是否有可展开的评分说明
function XUiMainLineBWDetailBattleChallenge:RefreshTimeScore()
    local stageConfig = self._Control.StageControl:GetStageConfig(self._StageId)
    local groupId = stageConfig.RatingGroupId
    if groupId ~= 0 and self._TimeScoreGroupId == groupId then
        return true
    end

    local ratingTimeList = self._Control.StageControl:GetStageRatingTimeList(self._StageId)
    if #ratingTimeList == 0 then
        return false
    end
    self._TimeScoreUiObjects = XUiHelper.RefreshUiObjectList(self._TimeScoreUiObjects, self._TimeUi.PanelTimeScore, self._TimeUi.GridTimeScore, #ratingTimeList, function(index, grid)
        local ratingTime = ratingTimeList[index]
        local timeText = FormatTimeScoreThreshold(ratingTimeList, index)
        grid.TxtTime.text = timeText
        grid.RImgScoreIcon:SetRawImage(ratingTime.Config.Icon)
    end)
    self._TimeScoreGroupId = groupId
    return true
end

---读取当前关卡的标题、描述和详情图片，挑战章节直接使用配置名称。
function XUiMainLineBWDetailBattleChallenge:RefreshInfo()
    local commonStageConfig = self._Control.StageControl:GetCommonStageConfig(self._StageId)
    local stageName, stageSubtitle = self._Control.StageControl:GetStageBattleDetailNames(self._StageId)
    self.RImgIcon:SetRawImage(commonStageConfig.StoryIcon)
    self.TxtName.text = stageName
    self.TxtName2.text = stageSubtitle
    self.TxtDesc.text = commonStageConfig.Description
end

---汇总首通和普通通关奖励，首通奖励优先展示并按累计通关状态显示已领取标记。
function XUiMainLineBWDetailBattleChallenge:RefreshRewards()
    local config = self._Control.StageControl:GetChallengeRewardConfig(self._StageId)
    local rewardGoods = {}
    local firstPassRewardCount = 0
    if config then
        if config.FirstPassRewardId > 0 then
            local firstPassRewards = XRewardManager.GetRewardList(config.FirstPassRewardId)
            for _, reward in ipairs(firstPassRewards) do
                table.insert(rewardGoods, reward)
            end
            firstPassRewardCount = #rewardGoods
        end
        if config.NormalPassRewardId > 0 then
            local normalPassRewards = XRewardManager.GetRewardList(config.NormalPassRewardId)
            for _, reward in ipairs(normalPassRewards) do
                table.insert(rewardGoods, reward)
            end
        end
    end

    local stageData = self._Control.StageControl:GetStageData(self._StageId)
    local hasPassed = stageData ~= nil and stageData.Passed == true
    XTool.UpdateDynamicGridCommon(self._RewardGrids, rewardGoods, self.GridReward, self)
    self.PanelReward.gameObject:SetActiveEx(#rewardGoods > 0)
    for index = 1, #rewardGoods do
        local firstTag = self._RewardFirstTags[index]
        if not firstTag then
            firstTag = self._RewardGrids[index].Transform:Find("TagFirst")
            self._RewardFirstTags[index] = firstTag
        end
        local isFirstPassReward = index <= firstPassRewardCount
        firstTag.gameObject:SetActiveEx(isFirstPassReward)
        local receivedTag = self._RewardGrids[index].Transform:Find("TextOwned")
        local isReceived = isFirstPassReward and hasPassed
        receivedTag.gameObject:SetActiveEx(isReceived)
    end
end

---展示首个挑战任务和对应奖励，缺配置或空描述时隐藏任务区域。
function XUiMainLineBWDetailBattleChallenge:RefreshTask()
    local config = self._Control.StageControl:GetChallengeRewardConfig(self._StageId)
    local isVisible = config ~= nil and not string.IsNilOrEmpty(config.ChallengeQuestDesc)
    self.PanelAchievement.gameObject:SetActiveEx(isVisible)
    self.GridTask.gameObject:SetActiveEx(isVisible)
    self._TaskRewardGrid.GameObject:SetActiveEx(false)

    self:RefreshTaskCompletion()
    if not isVisible then
        return
    end

    self._TaskUi.TxtDesc.text = config.ChallengeQuestDesc
    local rewardId = config.ChallengeRewardIds[1]
    if not rewardId or rewardId <= 0 then
        return
    end
    local rewardGoods = XRewardManager.GetRewardList(rewardId)
    local rewardGood = rewardGoods[1]
    if rewardGood then
        self._TaskRewardGrid:Refresh(rewardGood)
        self._TaskRewardGrid.GameObject:SetActiveEx(true)
    end
end

---只读取首个任务的累计完成记录，同步刷新图标和奖励已领取标记，空任务清理显示状态。
function XUiMainLineBWDetailBattleChallenge:RefreshTaskCompletion()
    local config = self._Control.StageControl:GetChallengeRewardConfig(self._StageId)
    local questId = config and config.ChallengeQuestIds[1]
    local hasTask = questId ~= nil and not string.IsNilOrEmpty(config.ChallengeQuestDesc)
    local isCompleted = false
    if hasTask then
        local objectiveId = config.ChallengeQuestObjectiveIds[1]
        isCompleted = XMVCA.XMainLineBW:CheckStageChallengeTaskCompleted(self._StageId, questId, objectiveId)
    end

    local isIncomplete = hasTask and not isCompleted
    self._TaskUi.RImgNormalOn.gameObject:SetActiveEx(isIncomplete)
    self._TaskUi.RImgComplete.gameObject:SetActiveEx(isCompleted)
    self._TaskRewardGrid.TextOwned.gameObject:SetActiveEx(isCompleted)
end

---按配置槽位刷新敌方头像，隐藏切换前关卡遗留的头像。
function XUiMainLineBWDetailBattleChallenge:RefreshCharacters()
    for _, uiObject in pairs(self._CharacterUiObjects) do
        uiObject.gameObject:SetActiveEx(false)
    end
    local stageConfig = self._Control.StageControl:GetStageConfig(self._StageId)
    for index, headIcon in ipairs(stageConfig.MonsterHeads) do
        local order = stageConfig.MonsterReplaceOrders[index]
        self:RefreshCharacter(order, headIcon)
    end
end

---刷新指定槽位的敌方头像。
---@param order number 头像槽位
---@param headIcon string 头像资源路径
function XUiMainLineBWDetailBattleChallenge:RefreshCharacter(order, headIcon)
    local uiObject = self._CharacterUiObjects[order]
    if not uiObject then
        local gameObject = CS.UnityEngine.Object.Instantiate(self.GridCharacter.gameObject, self.CharacterList.transform)
        uiObject = gameObject:GetComponent("UiObject")
        self._CharacterUiObjects[order] = uiObject
    end
    uiObject:GetObject("RImgCharater"):SetRawImage(headIcon)
    uiObject:GetObject("FirstTag").gameObject:SetActiveEx(order == 1)
    uiObject:GetObject("BtnChange").gameObject:SetActiveEx(false)
    uiObject.gameObject:SetActiveEx(true)
end

---刷新关卡圆点的显示及选中状态。
function XUiMainLineBWDetailBattleChallenge:RefreshStagePoints()
    for index, uiObject in ipairs(self._StagePointUiObjects) do
        local isActive = #self._UnlockedStageIds > 1 and index <= #self._UnlockedStageIds
        uiObject.gameObject:SetActiveEx(isActive)
        if isActive then
            local isSelected = index == self._SelectedStageIndex
            uiObject:GetObject("ImgOn").gameObject:SetActiveEx(isSelected)
            uiObject:GetObject("ImgOff").gameObject:SetActiveEx(not isSelected)
        end
    end
end

---切换实际关卡后统一刷新详情内容。
---@param selectedStageIndex number 已解锁关卡列表中的位置
function XUiMainLineBWDetailBattleChallenge:SelectStage(selectedStageIndex)
    self:SetTimeScoreVisible(false)
    self._SelectedStageIndex = selectedStageIndex
    self._StageId = self._UnlockedStageIds[selectedStageIndex]
    self:Refresh()
end

return XUiMainLineBWDetailBattleChallenge
