---@type XUiMainLineBWChapterBase
local XUiMainLineBWChapter = XClassPartial("XUiMainLineBWChapterBase")

-- 本文件负责主章节成就、进度奖励和章节通关后的跳转入口。

---@param rewardId number
local function OpenRewardPreview(rewardId)
    local rewardList = XRewardManager.GetRewardList(rewardId)
    if #rewardList == 1 then
        XLuaUiManager.Open("UiTip", { Id = rewardList[1].TemplateId })
    else
        XUiManager.OpenUiTipRewardByRewardId(rewardId)
    end
end

---@param self XUiMainLineBWChapter
---@param isReceived boolean
---@param isReached boolean
---@param rewardId number
local function HandleMainRewardClick(self, isReceived, isReached, rewardId)
    if isReached and not isReceived then
        self._Control.ChapterControl:RequestReceiveMainTreasure(self.MainId, function()
            self:RefreshRewards()
            self:RefreshCurrentChapterUiColor()
            self:RefreshChapterJumpEntries()
        end)
        return
    end
    OpenRewardPreview(rewardId)
end

---@param self XUiMainLineBWChapter
---@param displayDataList XMainLineBWTreasureDisplayData[]
---@param passedCount number
local function RefreshRewardList(self, displayDataList, passedCount)
    for _, uiObject in ipairs(self.RewardUiObjects) do
        uiObject.gameObject:SetActiveEx(false)
    end

    local reachedProgress = 0
    local instantiate = CS.UnityEngine.Object.Instantiate
    for index, displayData in ipairs(displayDataList) do
        local uiObject = self.RewardUiObjects[index]
        if not uiObject then
            local gameObject = instantiate(self.GridReward.gameObject, self.PanelRewardList.transform)
            uiObject = gameObject:GetComponent("UiObject")
            self.RewardUiObjects[index] = uiObject
        end
        uiObject.gameObject:SetActiveEx(true)
        uiObject:GetObject("TxtValue").text = tostring(displayData.RequiredStageCount)

        local highlightRewardList = XRewardManager.GetRewardList(displayData.HighlightRewardId)
        local highlightReward = highlightRewardList[1]
        local highlightItem = uiObject:GetObject("GridItem1")
        highlightItem:GetObject("GetTag").gameObject:SetActiveEx(displayData.IsReceived)
        highlightItem:GetObject("PanelEffect").gameObject:SetActiveEx(not displayData.IsReceived and displayData.IsReached)
        local icon = XItemConfigs.GetItemIconById(highlightReward.TemplateId)
        highlightItem:GetObject("ImgIcon"):SetSprite(icon)
        highlightItem:GetObject("TxtNum").text = tostring(highlightReward.Count)
        highlightItem:GetObject("BtnClick").CallBack = function()
            HandleMainRewardClick(self, displayData.IsReceived, displayData.IsReached, displayData.HighlightRewardId)
        end

        local rewardItem = uiObject:GetObject("GridItem2")
        rewardItem:GetObject("GetTag").gameObject:SetActiveEx(displayData.IsReceived)
        rewardItem:GetObject("PanelEffect").gameObject:SetActiveEx(not displayData.IsReceived and displayData.IsReached)
        rewardItem:GetObject("TxtNum").gameObject:SetActiveEx(false)
        rewardItem:GetObject("BtnClick").CallBack = function()
            HandleMainRewardClick(self, displayData.IsReceived, displayData.IsReached, displayData.RewardId)
        end

        local previousRequiredCount = index == 1 and 0 or displayDataList[index - 1].RequiredStageCount
        if displayData.IsReached then
            reachedProgress = reachedProgress + 1
        elseif passedCount > previousRequiredCount then
            local interval = displayData.RequiredStageCount - previousRequiredCount
            reachedProgress = reachedProgress + (passedCount - previousRequiredCount) / interval
        end
    end
    self.ImgProgress.fillAmount = #displayDataList > 0 and reachedProgress / #displayDataList or 0
end

---@param self XUiMainLineBWChapter
local function RefreshMainRewards(self)
    self.PanelReward.gameObject:SetActiveEx(false)
    local displayDataList = self._Control.ChapterControl:GetMainTreasureDisplayData(self.MainId)
    if #displayDataList == 0 or self._Control.ChapterControl:IsMainTreasureComplete(self.MainId) then
        return
    end

    self.PanelReward.gameObject:SetActiveEx(true)
    local passedCount, maximum = self._Control.ChapterControl:GetMainProgress(self.MainId)
    self.TxtClearNum.text = tostring(passedCount)
    self.TxtAllNum.text = "/" .. tostring(maximum)
    RefreshRewardList(self, displayDataList, passedCount)
end

--- 处理主章节成就按钮点击。
function XUiMainLineBWChapter:OnBtnAchievementClick()
    self._Control.ChapterControl:DoHandleMainAchievement(self.MainId, function()
        self:RefreshAchievements()
    end)
end

--- 挑战章节隐藏成就入口，其他章节按主章节成就数据刷新展示。
function XUiMainLineBWChapter:RefreshAchievements()
    local displayData = self._Control.ChapterControl:GetMainAchievementDisplayData(self.MainId)
    local isShowAchievementEntry = not self:IsChallengeChapter() and displayData ~= nil
    self.BtnAchievement.gameObject:SetActiveEx(isShowAchievementEntry)
    if not isShowAchievementEntry then
        return
    end

    local progressConfig = self._Control:GetClientConfig("AchievementProgress")
    self.TxtAchievementProgress.text = string.format(progressConfig.Params[1], displayData.Current, displayData.Maximum)
    local isUnlocked = displayData.Maximum > 0 and displayData.Current >= displayData.Maximum
    self.BtnAchievement:ShowReddot(isUnlocked and not displayData.IsReceived)
    self.ImgAchievementComplete.gameObject:SetActiveEx(displayData.IsReceived)
    self.RImgAchievement.gameObject:SetActiveEx(not isUnlocked)
    self.RImgAchievementUnlock.gameObject:SetActiveEx(isUnlocked)
    self.RImgAchievement:SetRawImage(displayData.LockIcon)
    self.RImgAchievementUnlock:SetRawImage(displayData.Icon)
end

--- 刷新主章节总进度奖励。
function XUiMainLineBWChapter:RefreshRewards()
    local mainConfig = self._Control.ChapterControl:GetMainConfig(self.MainId)
    if mainConfig.TreasureId == 0 then
        if self.PanelReward then
            self.PanelReward.gameObject:SetActiveEx(false)
        end
        return
    end

    if not self.PanelReward or not self.PanelRewardList or not self.GridReward or not self.ImgProgress
        or not self.TxtClearNum or not self.TxtAllNum then
        XLog.Error("MainLineBW 已配置进度奖励，但当前章节 Prefab 缺少奖励展示组件，MainId=" .. tostring(self.MainId))
        return
    end

    RefreshMainRewards(self)
end

--- 刷新章节通关且奖励领取完成后显示的跳转入口。
function XUiMainLineBWChapter:RefreshChapterJumpEntries()
    for _, button in ipairs(self.ChapterJumpButtons) do
        button.gameObject:SetActiveEx(false)
    end

    if not self._Control.ChapterControl:IsChapterPassed(self.CurrentChapterId) then
        return
    end
    if not self._Control.ChapterControl:IsMainTreasureComplete(self.MainId) then
        return
    end
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.CurrentChapterId)
    for index, skipId in ipairs(chapterConfig.SkipIds) do
        local condition = chapterConfig.SkipConditions[index]
        local icon = chapterConfig.SkipIcons[index]
        local name = chapterConfig.SkipNames[index]
        local chapterName = chapterConfig.SkipChapterNames[index] or ""

        ---@type XUiComponent.XUiButton
        local button = self.ChapterJumpButtons[index]
        if not button then
            local gameObject = CS.UnityEngine.Object.Instantiate(self.BtnJump.gameObject, self.JumpBtnList.transform)
            button = gameObject:GetComponent("XUiButton")
            self.ChapterJumpButtons[index] = button
        end

        local isConditionMet = XConditionManager.CheckCondition(condition)
        button.gameObject:SetActiveEx(isConditionMet)
        button:SetNameByGroup(0, name)
        button:SetNameByGroup(1, chapterName)
        button:SetRawImageEx(icon)
        local targetSkipId = skipId
        button.CallBack = function()
            XFunctionManager.SkipInterface(targetSkipId)
        end
    end
end

return XUiMainLineBWChapter
