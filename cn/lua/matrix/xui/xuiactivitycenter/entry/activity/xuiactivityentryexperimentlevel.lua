local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XDynamicTableCurve = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableCurve")

---@class ExperimentLevelGrid : XUiNode
local ExperimentLevelGrid = XClass(XUiNode, "ExperimentLevelGrid")

---@param trialLevelInfo XTableExperimentLevel
function ExperimentLevelGrid:UpdateData(levelId, trialLevelInfo)
    local cfg = XMVCA.XFubenExperiment:GetExperimentActivityConfig(levelId)
    local stageInfo = XDataCenter.FubenManager.GetStageInfo(trialLevelInfo.SingStageId)
    self.BtnExperiment:SetRawImage(cfg.TabIcon)
    self.BtnExperiment:ShowReddot(false)
    self.BtnExperiment:ShowTag(stageInfo.Passed)
end

function ExperimentLevelGrid:SetSelected(isSelected)
    local state = isSelected and CS.UiButtonState.Select or CS.UiButtonState.Normal
    self.BtnExperiment:SetButtonState(state)
    self.BtnExperiment.TempState = state
end

---@class XUiActivityEntryExperimentLevel:XUiActivityEntryBase
local XUiActivityEntryExperimentLevel = XClass(XUiActivityEntryBase, "XUiActivityEntryExperimentLevel")

function XUiActivityEntryExperimentLevel:_InitComponents()
    self._UpdateGotoTime = 0
    self._RewardGrids = {}
    self._GroupId = tonumber(self.Config.SubTableKey)
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryExperimentLevel:OnInitContent()
    self.PanelCondition.gameObject:SetActiveEx(false) --暂时用不到
    self.BtnExperiment.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)
    -- 幂等：Entry 缓存复用会二次 Open 再走一遍 OnInitContent，重复 New 会在同一节点上叠第二个列表
    if self._DynamicTable then return end
    self._DynamicTable = XDynamicTableCurve.New(self.PanelExperimentList)
    self._DynamicTable.Imp.IsClickTweenToIndex = true
    self._DynamicTable.Imp.IsForceTweenOver = true -- 刚好拖到中心再松手时，也需要收到吸附结束事件。
    self._DynamicTable:SetProxy(ExperimentLevelGrid, self)
    self._DynamicTable:SetDelegate(self)
end

function XUiActivityEntryExperimentLevel:OnInitFuncBtn()
    ---@type XUiActivityFuncBtnComponentBase
    self._GotoBtn = self:GetCommonComp("GotoBtn")
    self._GotoBtn:RegisterClick(self, self.OnGotoBtnClick)
    ---@type XUiActivityFuncBtnShopComponent
    self._FuncBtnShop = self:GetCommonComp("FuncBtnShop")
    self._FuncBtnShop:SetDefaultShopNameKey("ActivityEntryExperimentLevelShopName")
    self._FuncBtnShop:Show(true)
    self._FuncBtnShop:RegisterClick(self, self.OnFuncBtnShopClick)
end

function XUiActivityEntryExperimentLevel:OnShowContent()
    ---@type table<number, XTableExperimentLevel>
    self._TrailLevelInfos = {}
    self._LevelIds = XMVCA.XFubenExperiment:GetExperimentLevels(self._GroupId)
    self._LevelCount = #self._LevelIds
    local selectIndex = 1
    for i, levelId in ipairs(self._LevelIds) do
        local cfg = XMVCA.XFubenExperiment:GetExperimentActivityConfig(levelId)
        local trailLevelId = XFunctionConfig.GetSkipFuncCfg(cfg.SkipId).CustomParams[1]
        self._TrailLevelInfos[levelId] = XDataCenter.FubenExperimentManager.GetFashionTrailLevelById(trailLevelId)
        if cfg.Id == self._SelectId then
            selectIndex = i
        end
    end
    local showTabs = self._LevelCount > 1
    self._DynamicTable:SetDataSource(self._LevelIds)
    self._DynamicTable:SetActive(showTabs)
    self._CenterIndex = selectIndex - 1
    self:OnBtnTabClick(self._LevelIds[selectIndex])
    if showTabs then
        self._DynamicTable:ReloadData(self._CenterIndex)
    end
end

function XUiActivityEntryExperimentLevel:OnBtnTabClick(levelId)
    self._SelectId = levelId
    self._CurExperiment = XMVCA.XFubenExperiment:GetExperimentActivityConfig(self._SelectId)
    self._TrialLevelInfo = self._TrailLevelInfos[levelId]

    self.RawImage:SetRawImage(self._CurExperiment.BackgroundPath)
    self.RawImage.transform:SetLocalPosition(self._CurExperiment.OffsetX, self._CurExperiment.OffsetY, 0)
    self.RawImage.transform:SetLocalScale(self._CurExperiment.ScaleX, self._CurExperiment.ScaleY, 1)
    self.TxtActivityInfo.text = string.gsub(self._TrialLevelInfo.SingleDescription, "\\n", "\n")
    self._FuncBtnShop:ShowPermanentState(false, nil, self._CurExperiment.ShopName)

    local color = XUiHelper.Hexcolor2Color(self._CurExperiment.MaskColor)
    self.RawImgBg.color = color
    self.BgRight.color = color
    self.BgLeft.color = color
    
    self:UpdateReward()
    self:UpdateGotoBtn()
end

function XUiActivityEntryExperimentLevel:UpdateReward()
    local stage = XDataCenter.FubenManager.GetStageCfg(self._TrialLevelInfo.SingStageId)
    local stageInfo = XDataCenter.FubenManager.GetStageInfo(self._TrialLevelInfo.SingStageId)
    local rewardId = stage.FirstRewardShow
    local isPass = stageInfo.Passed

    for _, grid in ipairs(self._RewardGrids) do
        grid.GameObject:SetActiveEx(false)
    end

    if not XTool.IsNumberValid(rewardId) then
        return
    end

    local rewardsList = XRewardManager.GetRewardList(rewardId)
    if not rewardsList then
        return
    end

    for i = 1, #rewardsList do
        local grid = self._RewardGrids[i]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridReward, self.GridReward.parent)
            grid = XTool.InitUiObjectByUi({}, go)
            grid.RewardGrid = require("XUi/XUiObtain/XUiGridCommon").New(self, grid.Grid256New)
            table.insert(self._RewardGrids, grid)
        end
        grid.GameObject:SetActiveEx(true)
        grid.RewardGrid:Refresh(rewardsList[i], { ShowReceived = isPass })
    end
    self.TxtInProgress.gameObject:SetActiveEx(not isPass)
    self.TxtClaimed.gameObject:SetActiveEx(isPass)
end

function XUiActivityEntryExperimentLevel:UpdateGotoBtn()
    if not self._TrialLevelInfo then
        return
    end
    local timeId = self._TrialLevelInfo.TimeId
    local isBtnClose = XTool.IsNumberValid(timeId) and not XFunctionManager.CheckInTimeByTimeId(timeId)
    self._GotoBtn:Show(true)
    self._GotoBtn:SetDisable(isBtnClose)
end

--活动中心共享按钮状态，可能会把前往按钮状态刷掉
function XUiActivityEntryExperimentLevel:OnRefreshExtra()
    self:UpdateGotoBtn()
end

function XUiActivityEntryExperimentLevel:OnUpdateExtra(dt)
    if self._LevelCount > 1 then
        local centerIndex = self._DynamicTable:GetTweenIndex()
        if centerIndex ~= self._CenterIndex then
            self:UpdateCenterSelection(centerIndex)
        end
    end

    --每秒刷新活动入口时间（未开启→开启、开启→已结束）
    self._UpdateGotoTime = self._UpdateGotoTime - dt
    if self._UpdateGotoTime < 0 then
        self._UpdateGotoTime = 1
        self:UpdateGotoBtn()
    end
end

function XUiActivityEntryExperimentLevel:OnGotoBtnClick()
    local timeId = self._TrialLevelInfo.TimeId
    if XTool.IsNumberValid(timeId) and not XFunctionManager.CheckInTimeByTimeId(timeId) then
        local nowTime = XTime.GetServerNowTimestamp()
        local endTime = XFunctionManager.GetEndTimeByTimeId(timeId)
        if endTime > 0 and nowTime >= endTime then
            XUiManager.TipError(XUiHelper.GetText("ActivityBranchOver"))
            return
        end
        local startTime = XFunctionManager.GetStartTimeByTimeId(timeId)
        if startTime > nowTime then
            XUiManager.TipError(XUiHelper.GetText("ActivityBranchNotOpen"))
            return
        end
    end
    if not XTool.IsNumberValid(self._CurExperiment.SkipId) then
        XLog.Error("配置错误：未配置跳转Id")
        return
    end
    XFunctionManager.SkipInterface(self._CurExperiment.SkipId)
end

function XUiActivityEntryExperimentLevel:OnFuncBtnShopClick()
    local shopSkipId = self._CurExperiment.ShopSkipId
    if not XTool.IsNumberValid(shopSkipId) then
        XLog.Error("涂装试玩商店跳转Id未配置")
        return
    end
    XFunctionManager.SkipInterface(shopSkipId)
end

function XUiActivityEntryExperimentLevel:UpdateCenterSelection(centerIndex)
    self._CenterIndex = centerIndex
    for curveIndex, visibleGrid in pairs(self._DynamicTable:GetGrids()) do
        visibleGrid:SetSelected(curveIndex == centerIndex)
    end

    local levelId = self._LevelIds[centerIndex % self._LevelCount + 1]
    if levelId ~= self._SelectId then
        self:OnBtnTabClick(levelId)
    end
end

---@param index number 曲线列表的格子索引从 0 开始
---@param grid ExperimentLevelGrid
---@param centerLuaIndex number 曲线列表当前中心索引加 1
function XUiActivityEntryExperimentLevel:OnDynamicTableEvent(event, index, grid, centerLuaIndex)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local levelId = self._LevelIds[index % self._LevelCount + 1]
        local trailLevelInfo = self._TrailLevelInfos[levelId]
        grid:UpdateData(levelId, trailLevelInfo)
        grid:SetSelected(index == self._CenterIndex)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_TWEEN_OVER or (event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED and index + 1 == centerLuaIndex) then
        self:UpdateCenterSelection(centerLuaIndex - 1)
    end
end

return XUiActivityEntryExperimentLevel