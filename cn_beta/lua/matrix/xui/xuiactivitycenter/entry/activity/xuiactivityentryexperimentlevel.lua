local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryExperimentLevel:XUiActivityEntryBase
local XUiActivityEntryExperimentLevel = XClass(XUiActivityEntryBase, "XUiActivityEntryExperimentLevel")

function XUiActivityEntryExperimentLevel:_InitComponents()
    self._UpdateGotoTime = 0
    ---@type XUiComponent.XUiButton[]
    self._BtnTabs = {}
    self._RewardGrids = {}
    self._GroupId = tonumber(self.Config.SubTableKey)
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryExperimentLevel:OnInitContent()
    self.PanelCondition.gameObject:SetActiveEx(false) --暂时用不到
    self.BtnExperiment.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)
end

function XUiActivityEntryExperimentLevel:OnInitFuncBtn()
    ---@type XUiActivityFuncBtnComponentBase
    self._GotoBtn = self:GetCommonComp("GotoBtn")
    self._GotoBtn:RegisterClick(self, self.OnGotoBtnClick)
    ---@type XUiActivityFuncBtnShopComponent
    local funcBtnShop = self:GetCommonComp("FuncBtnShop")
    funcBtnShop:Show(true)
    funcBtnShop:SetDefaultShopNameKey("ActivityEntryExperimentLevelShopName")
    funcBtnShop:RegisterClick(self, self.OnFuncBtnShopClick)
    funcBtnShop:ShowPermanentState(false, nil)
end

function XUiActivityEntryExperimentLevel:OnShowContent()
    ---@type XTableExperimentLevel[]
    self._TrailLevelInfos = {}
    self._LevelIds = XMVCA.XFubenExperiment:GetExperimentLevels(self._GroupId)
    local count = #self._LevelIds
    local selectIndex = 1
    for i = 1, count do
        local cfg = XMVCA.XFubenExperiment:GetExperimentActivityConfig(self._LevelIds[i])
        local trailLevelId = XFunctionConfig.GetSkipFuncCfg(cfg.SkipId).CustomParams[1]
        local trialLevelInfo = XDataCenter.FubenExperimentManager.GetFashionTrailLevelById(trailLevelId)
        local stageInfo = XDataCenter.FubenManager.GetStageInfo(trialLevelInfo.SingStageId)
        local btnTab = self._BtnTabs[i] or XUiHelper.Instantiate(self.BtnExperiment, self.BtnExperiment.transform.parent)
        btnTab.gameObject:SetActiveEx(true)
        btnTab:SetSprite(cfg.TabIcon)
        btnTab:ShowReddot(false)
        btnTab:ShowTag(stageInfo.Passed)
        if cfg.Id == self._SelectId then
            selectIndex = i
        end
        self._BtnTabs[i] = btnTab
        self._TrailLevelInfos[i] = trialLevelInfo
    end
    for i = count + 1, #self._BtnTabs do
        self._BtnTabs[i].gameObject:SetActiveEx(false)
    end
    self.PanelExperiment:Init(self._BtnTabs, handler(self, self.OnBtnTabClick))
    self.PanelExperiment:SelectIndex(selectIndex)
    self.PanelExperiment.gameObject:SetActiveEx(count > 1)
end

function XUiActivityEntryExperimentLevel:OnBtnTabClick(i)
    self._SelectId = self._LevelIds[i]
    self._CurExperiment = XMVCA.XFubenExperiment:GetExperimentActivityConfig(self._SelectId)
    self._TrialLevelInfo = self._TrailLevelInfos[i]

    self.RawImage:SetRawImage(self._CurExperiment.BackgroundPath)
    self.RawImage.transform:SetLocalPosition(self._CurExperiment.OffsetX, self._CurExperiment.OffsetY, 0)
    self.RawImage.transform:SetLocalScale(self._CurExperiment.ScaleX, self._CurExperiment.ScaleY, 1)
    self.TxtActivityInfo.text = string.gsub(self._TrialLevelInfo.SingleDescription, "\\n", "\n")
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

--每秒刷新活动入口时间（未开启→开启、开启→已结束）
function XUiActivityEntryExperimentLevel:OnUpdateExtra(dt)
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
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.ShopCommon) then
        return
    end
    XLuaUiManager.Open("UiShop", XShopManager.ShopType.Skin)
end

return XUiActivityEntryExperimentLevel