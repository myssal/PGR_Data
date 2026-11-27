local XUiPanelGachaAlpha700Scene = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700Scene")

---@class XUiGachaAlpha700DetailPreview : XLuaUi
local XUiGachaAlpha700DetailPreview = XLuaUiManager.Register(XLuaUi, "UiGachaAlpha700DetailPreview")

function XUiGachaAlpha700DetailPreview:OnAwake()
    self._SceneOptions = nil
    self:SetDetailTipVisible(false)
    self:InitButton()
    self.PanelSpecialTool.gameObject:SetActiveEx(false)
    self.Spine.gameObject:SetActiveEx(false)
end

function XUiGachaAlpha700DetailPreview:OnStart(gachaId, sceneOptions)
    self._GachaId = gachaId
    self._SceneOptions = sceneOptions
    self._Scene = XUiPanelGachaAlpha700Scene.New(self.Transform, self, self._SceneOptions)
    self._PreviewState = 1
    self._DetailLens = true
    self._NextSwitchTime = nil
end

function XUiGachaAlpha700DetailPreview:OnEnable()
    self:RefreshTexts()
    self:SetDetailTipVisible(false)
    self.BtnLensIn.gameObject:SetActiveEx(not self._DetailLens)
    self.BtnLensOut.gameObject:SetActiveEx(self._DetailLens)
    self:SetUiHidden(false)
    self:RefreshPreviewState()
    local stateReady = self._Scene:SetPreviewState(self._PreviewState)
    self.BtnSwitch:SetDisable(not stateReady)
    if not stateReady then
        XLog.Error("UiGachaAlpha700DetailPreview 缺少零/壹佰/拾萬数字 FX 的实例绑定及葫芦挂点")
    end
    local lensReady = self._Scene:SetPreviewLens(self._DetailLens)
    self.BtnLensIn:SetDisable(not lensReady)
    self.BtnLensOut:SetDisable(not lensReady)
    if not lensReady then
        XLog.Error("UiGachaAlpha700DetailPreview 缺少 FullCamera/DetailCamera 的实际机位映射")
    end
end

function XUiGachaAlpha700DetailPreview:SetDetailTipVisible(visible)
    self.PanelBubbleDetail.gameObject:SetActiveEx(visible)
end

function XUiGachaAlpha700DetailPreview:RefreshTexts()
    self.TxtPreviewTitle.text = XGachaConfigs.GetClientConfig("Alpha700DetailPreviewTitle")
    self.TxtPackageName.text = XGachaConfigs.GetClientConfig("Alpha700PackageName")
    self.TxtPackageDesc.text = XUiHelper.ConvertLineBreakSymbol(XGachaConfigs.GetClientConfig("Alpha700PackageDesc"))
    self.TxtAdvanceTitle.text = XGachaConfigs.GetClientConfig("Alpha700AdvanceTitle")
    self.TxtMechanismDesc.text = XUiHelper.ConvertLineBreakSymbol(XGachaConfigs.GetClientConfig("Alpha700MechanismDesc"))
    self.TxtCountRuleDesc.text = XUiHelper.ConvertLineBreakSymbol(XGachaConfigs.GetClientConfig("Alpha700CountRuleDesc"))
end

function XUiGachaAlpha700DetailPreview:RefreshPreviewState()
    local names = { "Alpha700PreviewStateOne", "Alpha700PreviewStateTwo", "Alpha700PreviewStateThree" }
    self.TxtSwitch.text = XUiHelper.GetText(names[self._PreviewState])
end

function XUiGachaAlpha700DetailPreview:SetUiHidden(hidden)
    self.PanelRight.gameObject:SetActiveEx(not hidden)
    self.PanelLens.gameObject:SetActiveEx(not hidden)
    self.TopControlWhite.gameObject:SetActiveEx(not hidden)
    self.BtnHelp.gameObject:SetActiveEx(not hidden)
    self.BtnHideUi.gameObject:SetActiveEx(not hidden)
    self.BtnShowUi.gameObject:SetActiveEx(hidden)
end

function XUiGachaAlpha700DetailPreview:OnDisable()
    self:SetDetailTipVisible(false)
    self:SetUiHidden(false)
end

function XUiGachaAlpha700DetailPreview:InitButton()
    self:BindExitBtns()
    self:RegisterClickEvent(self.BtnDetail, function() self:SetDetailTipVisible(true) end)
    self:RegisterClickEvent(self.BtnDetailClose, function() self:SetDetailTipVisible(false) end)
    self:RegisterClickEvent(self.BtnSwitch, function()
        local now = XTime.GetServerNowTimestamp()
        if self._NextSwitchTime and now < self._NextSwitchTime then
            return
        end
        local nextState = self._PreviewState % 3 + 1
        if not self._Scene:SetPreviewState(nextState) then
            XLog.Error("UiGachaAlpha700DetailPreview 三态预览接线无效，未切换到状态: " .. nextState)
            return
        end
        self._NextSwitchTime = now + 3
        self._PreviewState = nextState
        self:RefreshPreviewState()
    end)
    self:RegisterClickEvent(self.BtnHideUi, function() self:SetUiHidden(true) end)
    self:RegisterClickEvent(self.BtnShowUi, function() self:SetUiHidden(false) end)
    self:RegisterClickEvent(self.BtnLensIn, function() self:OnLensClick(true) end)
    self:RegisterClickEvent(self.BtnLensOut, function() self:OnLensClick(false) end)
    self:RegisterClickEvent(self.BtnHelp, function()
        local config = XGachaConfigs.GetGachas()[self._GachaId]
        if config then
            XLuaUiManager.Open("UiGachaAlpha700Log", config, 2)
        end
    end)
end

function XUiGachaAlpha700DetailPreview:OnLensClick(isDetail)
    if self._Scene:SetPreviewLens(isDetail) then
        self._DetailLens = isDetail
        self.BtnLensIn.gameObject:SetActiveEx(not isDetail)
        self.BtnLensOut.gameObject:SetActiveEx(isDetail)
    end
end

return XUiGachaAlpha700DetailPreview
