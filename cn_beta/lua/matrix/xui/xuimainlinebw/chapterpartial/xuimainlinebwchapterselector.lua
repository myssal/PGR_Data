---@type XUiMainLineBWChapterBase
local XUiMainLineBWChapter = XClassPartial("XUiMainLineBWChapterBase")

-- 本文件负责章节选项的初始化、展开、收起和选择。

---@param index number ChapterIds 中的章节序号
function XUiMainLineBWChapter:OnChapterOptionClick(index)
    if self.IsChapterSelectorOpen then
        self:SelectChapterOption(index)
    else
        self:OpenChapterSelector()
    end
end

--- 查询页面选项的解锁状态；挑战优先检查剧情通关，再检查目标章节原有条件。
---@param index number ChapterIds 中的章节序号
---@return boolean isUnlocked
---@return string tips 未解锁时的提示
function XUiMainLineBWChapter:GetChapterOptionUnlockState(index)
    local enumConst = XMVCA.XMainLineBW.EnumConst
    if self.ChapterOptionType == enumConst.CHAPTER_OPTION_TYPE.MODE and index == enumConst.CHAPTER_MODE_INDEX.CHALLENGE then
        local storyChapterId = self.ChapterIds[enumConst.CHAPTER_MODE_INDEX.STORY]
        if not self._Control.ChapterControl:IsChapterPassed(storyChapterId) then
            local tipsConfig = self._Control:GetClientConfig("ChallengeModeUnlockTips")
            return false, tipsConfig.Params[1]
        end
    end
    return self._Control.ChapterControl:IsChapterUnlocked(self.ChapterIds[index])
end

--- 选择已解锁的章节；未解锁时显示页面选项对应的提示。
---@param index number ChapterIds 中的章节序号
function XUiMainLineBWChapter:SelectChapterOption(index)
    local isUnlocked, tips = self:GetChapterOptionUnlockState(index)
    if not isUnlocked then
        XUiManager.TipMsg(tips)
        return
    end

    if self.CurrentChapterIndex ~= index then
        self:SwitchChapter(index)
    else
        self:CloseChapterSelector()
    end
end

function XUiMainLineBWChapter:OpenChapterSelector()
    self.IsChapterSelectorOpen = true
    self.BtnCloseDifficult.gameObject:SetActiveEx(true)
    for index, chapterId in ipairs(self.ChapterIds) do
        local button = self.ChapterOptionButtons[index]
        button.gameObject:SetActiveEx(true)
        if self.CurrentChapterIndex == index then
            button.transform:SetAsFirstSibling()
            button:ShowReddot(false)
        else
            button.transform:SetAsLastSibling()
            button:ShowReddot(false)
        end
    end
end

function XUiMainLineBWChapter:CloseChapterSelector()
    self.IsChapterSelectorOpen = false
    self.BtnCloseDifficult.gameObject:SetActiveEx(false)
    if self.ChapterOptionType == XMVCA.XMainLineBW.EnumConst.CHAPTER_OPTION_TYPE.MODE then
        return
    end
    for _, button in ipairs(self.ChapterOptionButtons) do
        button.gameObject:SetActiveEx(false)
    end

    local currentButton = self.ChapterOptionButtons[self.CurrentChapterIndex]
    currentButton.gameObject:SetActiveEx(true)
    currentButton:ShowReddot(false)
end

--- 初始化章节选项。
function XUiMainLineBWChapter:InitChapterSelector()
    self.IsChapterSelectorOpen = false
    self.ChapterOptionUiObjects = {}
    self.ChapterOptionButtons = {}
    self.BtnCloseDifficult.gameObject:SetActiveEx(false)
    local isMode = self.ChapterOptionType == XMVCA.XMainLineBW.EnumConst.CHAPTER_OPTION_TYPE.MODE
    self.PanelModel.gameObject:SetActiveEx(isMode)
    self.PanelTopDifficult.gameObject:SetActiveEx(false)
    if isMode then
        self:InitChapterModeButtons()
        return
    end
    if #self.ChapterIds == 1 then
        return
    end

    local instantiate = CS.UnityEngine.Object.Instantiate
    local colorUtility = CS.UnityEngine.ColorUtility
    for index, chapterId in ipairs(self.ChapterIds) do
        local button = index == 1 and self.BtnDifficult or instantiate(self.BtnDifficult, self.PanelTopDifficult)
        local uiObject = button:GetComponent("UiObject")
        self.ChapterOptionButtons[index] = button
        self.ChapterOptionUiObjects[index] = uiObject

        local chapterConfig = self._Control.ChapterControl:GetChapterConfig(chapterId)
        uiObject:GetObject("TextName").text = chapterConfig.ChapterOptionName
        uiObject:GetObject("TxetNameOff").text = chapterConfig.ChapterOptionName
        uiObject:GetObject("TextEn").text = chapterConfig.ChapterOptionEnName
        local isSuccess, color = colorUtility.TryParseHtmlString(chapterConfig.ChapterOptionColor)
        if isSuccess then
            button:SetColor(color)
        end

        local optionIndex = index
        button.CallBack = function()
            self:OnChapterOptionClick(optionIndex)
        end
        button.gameObject:SetActiveEx(self.CurrentChapterIndex == index)
    end
end

--- 初始化模式按钮，点击切换到另一模式。
function XUiMainLineBWChapter:InitChapterModeButtons()
    local modeIndex = XMVCA.XMainLineBW.EnumConst.CHAPTER_MODE_INDEX
    self.ChapterOptionButtons[modeIndex.STORY] = self.BtnModelStory
    self.ChapterOptionButtons[modeIndex.CHALLENGE] = self.BtnModelChallenge
    for index, button in ipairs(self.ChapterOptionButtons) do
        button.SelectObj = button.SelectCloseObj
        button.PressCloseObj = button.PressObj
        local targetIndex = index == modeIndex.STORY and modeIndex.CHALLENGE or modeIndex.STORY
        button.CallBack = function()
            self:SelectChapterOption(targetIndex)
        end
    end
end

--- 显示当前模式并刷新对应文案；置灰按切换目标判断，置灰时仍可点击查看提示。
function XUiMainLineBWChapter:RefreshChapterModeButtons()
    local currentIndex = self.CurrentChapterIndex
    for index, button in ipairs(self.ChapterOptionButtons) do
        local isVisible = currentIndex == index
        button.gameObject:SetActiveEx(isVisible)
        button:ShowReddot(false)
    end

    local currentButton = self.ChapterOptionButtons[currentIndex]
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.ChapterIds[currentIndex])
    -- Prefab 文本组含空引用和另一模式文案，直接刷新按钮自身各状态文本。
    local textType = typeof(CS.UnityEngine.UI.Text)
    local texts = currentButton:GetComponentsInChildren(textType, true)
    local colorUtility = CS.UnityEngine.ColorUtility
    local isSuccess, color = colorUtility.TryParseHtmlString(chapterConfig.ChapterOptionColor)
    for textIndex = 0, texts.Length - 1 do
        texts[textIndex].text = chapterConfig.ChapterOptionName
        if isSuccess then
            texts[textIndex].color = color
        end
    end

    local modeIndex = XMVCA.XMainLineBW.EnumConst.CHAPTER_MODE_INDEX
    local targetIndex = currentIndex == modeIndex.STORY and modeIndex.CHALLENGE or modeIndex.STORY
    local isUnlocked = self:GetChapterOptionUnlockState(targetIndex)
    currentButton:SetDisable(not isUnlocked, true)
end

--- 刷新章节选项的显示状态、解锁状态和通关进度。
function XUiMainLineBWChapter:RefreshChapterOptions()
    local isMode = self.ChapterOptionType == XMVCA.XMainLineBW.EnumConst.CHAPTER_OPTION_TYPE.MODE
    if not isMode and #self.ChapterIds == 1 then
        return
    end

    local mainConfig = self._Control.ChapterControl:GetMainConfig(self.MainId)
    local isShowSelector = mainConfig.HideChapterOption ~= 1 or self._Control.ChapterControl:IsMainPassed(self.MainId)
    local panel = isMode and self.PanelModel or self.PanelTopDifficult
    panel.gameObject:SetActiveEx(isShowSelector)
    if isMode then
        self:RefreshChapterModeButtons()
        return
    end
    if not isShowSelector then
        return
    end

    for index, chapterId in ipairs(self.ChapterIds) do
        local uiObject = self.ChapterOptionUiObjects[index]
        local button = self.ChapterOptionButtons[index]
        local passedCount, maximum = self._Control.ChapterControl:GetChapterProgress(chapterId)
        local progress = maximum > 0 and math.floor(passedCount * 100 / maximum) or 0
        local isUnlocked = self._Control.ChapterControl:IsChapterUnlocked(chapterId)
        button:SetDisable(not isUnlocked)
        uiObject:GetObject("TextProgress").text = progress
    end
end

return XUiMainLineBWChapter
