local XUiPlotExhibitionUtil = require("XUi/XUiPlotExhibition/XUiPlotExhibitionUtil")

---@class XUiMainLineBWDetailBattle:XLuaUi
---@field private _Control XMainLineBWControl
---@field private _SavedStageId number|nil 当前主线存档关卡Id，nil表示未查询完成，0表示没有存档
---@field UnlockedStageIds number[] 可在详情中选择的关卡，木桩关仅包含自身
---@field PanelCharacter UnityEngine.Transform 角色头像区域
---@field TxtDesc UnityEngine.UI.Text 关卡描述文本
local XUiMainLineBWDetailBattle = XLuaUiManager.Register(XLuaUi, "UiMainLineBWDetailBattle")

function XUiMainLineBWDetailBattle:OnAwake()
    self.BtnMode.gameObject:SetActiveEx(false)
    self.ImgVtTag.gameObject:SetActiveEx(false)
    -- 复用 MainLine2 预制体，MainLineBW 不支持条件进度关卡，静态隐藏预制体默认显示的进度文本。
    self.TxtTargetProgress.gameObject:SetActiveEx(false)

    self.AchievementUiObjs = { self.GridAchievement }
    self.CharacterUiObjs = { self.GridCharacter }
    self.StagePointUiObjs = { self.GridPoint }
    self:RegisterUiEvents()
    XUiPlotExhibitionUtil.Init(self, "SafeAreaContentPane/UiPlotExhibitionPanelMode/BtnToggle")
end

--- 初始化主线关卡详情及存档状态。
---@param stageId number 当前关卡标识
---@param chapterId number 所属章节标识
---@param mainId number 所属主线标识
function XUiMainLineBWDetailBattle:OnStart(stageId, chapterId, mainId)
    self._SavedStageId = nil
    self.ChapterId = chapterId
    self.MainId = mainId

    self:InitStageSelection(stageId)
    self:InitStagePoints()
    self:RequestStageSaveInfo()
end

function XUiMainLineBWDetailBattle:OnEnable()
    self:Refresh()
end

function XUiMainLineBWDetailBattle:OnRelease()
    self.AchievementUiObjs = nil
    self.CharacterUiObjs = nil
    self.StagePointUiObjs = nil
    self.UnlockedStageIds = nil
end

function XUiMainLineBWDetailBattle:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnClose, self.OnBtnCloseClick)
    self:RegisterClickEvent(self.BtnEnter, self.OnBtnEnterClick)
    self:RegisterClickEvent(self.BtnLeft, self.OnBtnLeftClick)
    self:RegisterClickEvent(self.BtnRight, self.OnBtnRightClick)
    self:RegisterClickEvent(self.BtnAchievement, self.OnBtnAchievementClick)
    self:RegisterClickEvent(self.BtnReset, self.OnBtnResetClick)
    self:RegisterClickEvent(self.BtnContinue, self.OnBtnEnterClick)
end

function XUiMainLineBWDetailBattle:OnBtnCloseClick()
    self:Close()
end

---通过主线业务路由进关，复用详情页已查询的存档，关闭前保存进关参数。
function XUiMainLineBWDetailBattle:OnBtnEnterClick()
    if self._SavedStageId == nil then
        return
    end

    local stageId = self.StageId
    local savedStageId = self._SavedStageId
    local chapterId = self.ChapterId
    self:Close()
    XMVCA.XMainLineBW:RequestEnterStage(stageId, nil, nil, savedStageId, chapterId)
end

---弹出重置关卡缓存确认框。
function XUiMainLineBWDetailBattle:OnBtnResetClick()
    XMVCA.XMainLineBW:RequestResetStageSave(self._SavedStageId, function()
        if self:IsDestroy() then
            return
        end

        self._SavedStageId = 0
        self:RefreshStageSaveButtons()
    end)
end

---按MainId请求当前主线的关卡存档，并刷新进入按钮状态。
function XUiMainLineBWDetailBattle:RequestStageSaveInfo()
    if not self._Control.StageControl:HasChapterStageSave(self.StageId) then
        self._SavedStageId = 0
        self:RefreshStageSaveButtons()
        return
    end

    XMVCA.XMainLineBW:RequestStageSaveInfo(self.MainId, function(savedStageId)
        if self:IsDestroy() then
            return
        end

        self._SavedStageId = savedStageId
        self:RefreshStageSaveButtons()
    end)
end

function XUiMainLineBWDetailBattle:OnBtnAchievementClick()
    XLuaUiManager.Open("UiMainLineBWDetailAchievement", self.StageId)
end

function XUiMainLineBWDetailBattle:OnBtnLeftClick()
    local selectedStageIndex = self.SelectedStageIndex - 1
    if selectedStageIndex < 1 then
        selectedStageIndex = #self.UnlockedStageIds
    end
    self:SelectStage(selectedStageIndex)
end

function XUiMainLineBWDetailBattle:OnBtnRightClick()
    local selectedStageIndex = self.SelectedStageIndex + 1
    if selectedStageIndex > #self.UnlockedStageIds then
        selectedStageIndex = 1
    end
    self:SelectStage(selectedStageIndex)
end

--- 木桩关按单关展示；普通关在节点的已解锁关卡中选中传入关卡，未找到时选第一关。
---@param stageId number 打开详情时指定的关卡标识
function XUiMainLineBWDetailBattle:InitStageSelection(stageId)
    local stageControl = self._Control.StageControl
    if stageControl:IsTrainingStage(stageId) then
        self.UnlockedStageIds = { stageId }
    else
        local stageNodeData = stageControl:GetStageNodeData(stageId)
        self.UnlockedStageIds = self:GetUnlockedStageIds(stageNodeData.StageIds)
        if #self.UnlockedStageIds == 0 then
            local entryStageIdText = tostring(stageNodeData.EntryStageId)
            local errorMessage = string.format("MainLineBW关卡节点%s没有已解锁的战斗关卡", entryStageIdText)
            XLog.Error(errorMessage)
            self.UnlockedStageIds = { stageId }
        end
    end

    self.SelectedStageIndex = 1
    for index, unlockedStageId in ipairs(self.UnlockedStageIds) do
        if unlockedStageId == stageId then
            self.SelectedStageIndex = index
            break
        end
    end
    self.StageId = self.UnlockedStageIds[self.SelectedStageIndex]
end

---初始化组内已解锁关卡对应的圆点和切换按钮。
function XUiMainLineBWDetailBattle:InitStagePoints()
    local isMultipleStage = #self.UnlockedStageIds > 1
    self.PanelPoint.gameObject:SetActiveEx(isMultipleStage)
    self.BtnLeft.gameObject:SetActiveEx(isMultipleStage)
    self.BtnRight.gameObject:SetActiveEx(isMultipleStage)
    if not isMultipleStage then
        return
    end

    for index = 1, #self.UnlockedStageIds do
        if not self.StagePointUiObjs[index] then
            local gameObject = CS.UnityEngine.Object.Instantiate(self.GridPoint.gameObject, self.PanelPoint.transform)
            self.StagePointUiObjs[index] = gameObject:GetComponent("UiObject")
        end
    end
end

function XUiMainLineBWDetailBattle:Refresh()
    self:RefreshInfo()
    self:RefreshClearTag()
    self:RefreshAchievements()
    self:RefreshCharacters()
    self:RefreshStagePoints()
    self:RefreshBtnEnter()
    self:RefreshStageSaveButtons()
    XUiPlotExhibitionUtil.UpdateSpeedrunBtnToggle(self, self.StageId)
end

---挑战章节直接显示配置名称，并将描述中的换行标记转换为实际换行。
---目标描述留空时隐藏整个目标区域。
function XUiMainLineBWDetailBattle:RefreshInfo()
    local stageCfg = self._Control.StageControl:GetStageConfig(self.StageId)
    local commonStageCfg = self._Control.StageControl:GetCommonStageConfig(self.StageId)
    local stageName, stageSubtitle = self._Control.StageControl:GetStageBattleDetailNames(self.StageId)
    self.RImgIcon:SetRawImage(commonStageCfg.StoryIcon)
    self.TxtName.text = stageName
    self.TxtName2.text = stageSubtitle
    local description = XUiHelper.ConvertLineBreakSymbol(commonStageCfg.Description)
    self.TxtDesc.text = description

    local targetDesc = stageCfg.TargetDesc
    local hasTargetDesc = not string.IsNilOrEmpty(targetDesc)
    if hasTargetDesc then
        self.TxtTarget.text = targetDesc
    end
    -- 共享预制体未绑定 PanelTarget，它是 TxtTarget 的直接父节点。
    local panelTarget = self.TxtTarget.transform.parent
    panelTarget.gameObject:SetActiveEx(hasTargetDesc)

    local tipText = stageCfg.TipText
    local isShowEstimatedTime = not string.IsNilOrEmpty(tipText)
    self.PanelEstimatedTime.gameObject:SetActiveEx(isShowEstimatedTime)
    if isShowEstimatedTime then
        self.TxtEstimatedTime.text = tipText
    end
end

-- 刷新关卡通关标识。
function XUiMainLineBWDetailBattle:RefreshClearTag()
    local isPass = self._Control.StageControl:IsStagePassed(self.StageId)
    self.ClearTag.gameObject:SetActiveEx(isPass)
end

-- 刷新成就列表
function XUiMainLineBWDetailBattle:RefreshAchievements()
    local achieveInfos = self._Control.StageControl:GetStageAchievementInfos(self.StageId)
    local achievementType = XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE
    local isPanelShow = false
    for _, uiObj in ipairs(self.AchievementUiObjs) do
        uiObj.gameObject:SetActiveEx(false)
    end

    for i, info in ipairs(achieveInfos) do
        local uiObj = self.AchievementUiObjs[i]
        if not uiObj then
            local go = CS.UnityEngine.Object.Instantiate(self.GridAchievement.gameObject, self.GridAchievement.transform.parent)
            uiObj = go:GetComponent("UiObject")
            self.AchievementUiObjs[i] = uiObj
        end
        uiObj.gameObject:SetActiveEx(true)

        -- 隐藏显示
        local isHide = info.Type == achievementType.HIDE and not info.IsUnLock
        if isHide then
            uiObj.gameObject:SetActiveEx(false)
            goto CONTINUE
        end

        isPanelShow = true
        -- 解锁状态
        uiObj:GetObject("PanelOn").gameObject:SetActiveEx(info.IsUnLock)
        uiObj:GetObject("PanelOff").gameObject:SetActiveEx(not info.IsUnLock)

        -- 图标
        local isNormal = info.Type == achievementType.NORMAL
        local isSpecial = info.Type == achievementType.SPECIAL
        local isHide = info.Type == achievementType.HIDE

        uiObj:GetObject("RImgNormalOn").gameObject:SetActiveEx(isNormal)
        uiObj:GetObject("RImgNormalOff").gameObject:SetActiveEx(isNormal)
        uiObj:GetObject("RImgSpecialOn").gameObject:SetActiveEx(isSpecial)
        uiObj:GetObject("RImgSpecialOff").gameObject:SetActiveEx(isSpecial)

        local rImgRealHideOn = uiObj:GetObject("RImgRealHideOn")
        local rImgRealHideOff = uiObj:GetObject("RImgRealHideOff")

        if rImgRealHideOn then
            rImgRealHideOn.gameObject:SetActiveEx(isHide)
        end

        if rImgRealHideOff then
            rImgRealHideOff.gameObject:SetActiveEx(isHide)
        end

        -- 描述
        uiObj:GetObject("TxtDescOn").text = info.Name
        uiObj:GetObject("TxtDescOff").text = info.Name

        ::CONTINUE::
    end
    -- 无配置成就 / 配置隐藏成就但是隐藏成就完成没显示出来，都不显示整个成就面板
    self.PanelAchievement.gameObject:SetActiveEx(isPanelShow)
end

---刷新当前实际关卡对应的选中圆点。
function XUiMainLineBWDetailBattle:RefreshStagePoints()
    for index, pointUiObj in ipairs(self.StagePointUiObjs) do
        local isActive = index <= #self.UnlockedStageIds
        pointUiObj.gameObject:SetActiveEx(isActive)
        if isActive then
            local isSelected = index == self.SelectedStageIndex
            pointUiObj:GetObject("ImgOn").gameObject:SetActiveEx(isSelected)
            pointUiObj:GetObject("ImgOff").gameObject:SetActiveEx(not isSelected)
        end
    end
end

---切换组内当前实际关卡并刷新详情内容。
---@param selectedStageIndex number
function XUiMainLineBWDetailBattle:SelectStage(selectedStageIndex)
    self.SelectedStageIndex = selectedStageIndex
    self.StageId = self.UnlockedStageIds[selectedStageIndex]
    self:Refresh()
end

---过滤节点内尚未解锁的实际关卡。
---@param stageIds number[]
---@return number[] unlockedStageIds
function XUiMainLineBWDetailBattle:GetUnlockedStageIds(stageIds)
    local unlockedStageIds = {}
    for _, stageId in ipairs(stageIds) do
        if self._Control.StageControl:IsStageUnlocked(stageId) then
            table.insert(unlockedStageIds, stageId)
        end
    end
    return unlockedStageIds
end

--- 刷新敌方头像，无头像项时隐藏角色区域；MainLineBW当前不支持机器人配置。
function XUiMainLineBWDetailBattle:RefreshCharacters()
    for _, uiObj in pairs(self.CharacterUiObjs) do
        uiObj.gameObject:SetActiveEx(false)
    end

    local stageConfig = self._Control.StageControl:GetStageConfig(self.StageId)
    local monsterHeads = stageConfig.MonsterHeads
    local hasMonsterHeads = #monsterHeads > 0
    self.PanelCharacter.gameObject:SetActiveEx(hasMonsterHeads)
    local replaceOrders = stageConfig.MonsterReplaceOrders
    for i, head in ipairs(monsterHeads) do
        local order = replaceOrders[i]
        self:RefreshCharacter(order, head)
    end
    self.TxtCharacterTips.gameObject:SetActiveEx(false)
end

--- 在指定槽位刷新机器人或怪物头像。
---@param order number 角色槽位序号
---@param headIcon string 头像资源路径
function XUiMainLineBWDetailBattle:RefreshCharacter(order, headIcon)
    local uiObj = self.CharacterUiObjs[order]
    if not uiObj then
        local go = CS.UnityEngine.Object.Instantiate(self.GridCharacter.gameObject, self.CharacterList.transform)
        uiObj = go:GetComponent("UiObject")
        self.CharacterUiObjs[order] = uiObj
    end
    uiObj:GetObject("RImgCharater"):SetRawImage(headIcon)
    uiObj:GetObject("FirstTag").gameObject:SetActiveEx(order == 1)
    uiObj:GetObject("BtnChange").gameObject:SetActiveEx(false)
    uiObj.gameObject:SetActiveEx(true)
end

-- 刷新进入按钮
function XUiMainLineBWDetailBattle:RefreshBtnEnter()
    self.BtnEnter:SetNameByGroup(0, XUiHelper.GetText('MainLine2BattleStartTips'))
end

---根据查询状态和当前关卡存档，刷新进入、继续和重置按钮。
function XUiMainLineBWDetailBattle:RefreshStageSaveButtons()
    local isSavedStage = self.StageId == self._SavedStageId
    self.BtnEnter.gameObject:SetActiveEx(not isSavedStage)
    self.BtnReset.gameObject:SetActiveEx(isSavedStage)
    self.BtnContinue.gameObject:SetActiveEx(isSavedStage)

    local isQueryPending = self._SavedStageId == nil
    self.BtnEnter:SetDisable(isQueryPending)
    self.BtnReset:SetDisable(isQueryPending)
    self.BtnContinue:SetDisable(isQueryPending)
end

return XUiMainLineBWDetailBattle
