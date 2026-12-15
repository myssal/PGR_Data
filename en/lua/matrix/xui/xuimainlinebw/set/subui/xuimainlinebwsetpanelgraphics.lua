-- region XClass
---@class XUiMainLineBWSetPanelGraphics : XBigWorldUi
---@field TogQuality_1 XUiComponent.XUiButton
---@field TogQuality_2 XUiComponent.XUiButton
---@field TogQuality_3 XUiComponent.XUiButton
---@field TogQuality_4 XUiComponent.XUiButton
---@field TogQuality_0 XUiComponent.XUiButton
---@field TGroupAuto XUiButtonGroup
---@field TGroupGraphics XUiButtonGroup
---@field TogGraphics_1 XUiComponent.XUiButton
---@field TogGraphics_2 XUiComponent.XUiButton
---@field TogGraphics_3 XUiComponent.XUiButton
---@field TogGraphics_4 XUiComponent.XUiButton
---@field TGroupResolution XUiButtonGroup
---@field TogResolution_1 XUiComponent.XUiButton
---@field TogResolution_2 XUiComponent.XUiButton
---@field TogResolution_3 XUiComponent.XUiButton
---@field TogResolution_4 XUiComponent.XUiButton
---@field TGroupShadow XUiButtonGroup
---@field TogShadow_1 XUiComponent.XUiButton
---@field TogShadow_2 XUiComponent.XUiButton
---@field TogShadow_3 XUiComponent.XUiButton
---@field TogShadow_4 XUiComponent.XUiButton
---@field TGroupEffect XUiButtonGroup
---@field TogEffect_1 XUiComponent.XUiButton
---@field TogEffect_2 XUiComponent.XUiButton
---@field TogEffect_3 XUiComponent.XUiButton
---@field TogEffect_4 XUiComponent.XUiButton
---@field TGroupOtherEffect XUiButtonGroup
---@field TogOtherEffect_1 XUiComponent.XUiButton
---@field TogOtherEffect_2 XUiComponent.XUiButton
---@field TogOtherEffect_3 XUiComponent.XUiButton
---@field TogOtherEffect_4 XUiComponent.XUiButton
---@field TGroupMirror XUiButtonGroup
---@field TogMirror_1 XUiComponent.XUiButton
---@field TogMirror_2 XUiComponent.XUiButton
---@field TogMirror_3 XUiComponent.XUiButton
---@field TogMirror_4 XUiComponent.XUiButton
---@field TGroupBloom XUiButtonGroup
---@field TogBloom_1 XUiComponent.XUiButton
---@field TogBloom_2 XUiComponent.XUiButton
---@field TogBloom_3 XUiComponent.XUiButton
---@field TGroupDistortion XUiButtonGroup
---@field TogDistortion_1 XUiComponent.XUiButton
---@field TogDistortion_2 XUiComponent.XUiButton
---@field TogDistortion_3 XUiComponent.XUiButton
---@field TogHDR UnityEngine.UI.Toggle
---@field TogFXAA UnityEngine.UI.Toggle
---@field TogFrameRate UnityEngine.UI.Toggle
---@field PanelLiangge UnityEngine.RectTransform
---@field DistortionLevel UnityEngine.RectTransform
---@field OtherEffectLevel UnityEngine.RectTransform
---@field EffectLevel UnityEngine.RectTransform
---@field ResolutionLevel UnityEngine.RectTransform
---@field GraphicsLevel UnityEngine.RectTransform
---@field ShadowLevel UnityEngine.RectTransform
---@field MirrorLevel UnityEngine.RectTransform
---@field BloomLevel UnityEngine.RectTransform
---@field SafeAreaContentPanel XUiSafeAreaAdapter
---@field ParentUi XUiMainLineBWSet
---@field _Control XBigWorldSetControl
local XUiMainLineBWSetPanelGraphics = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWSetPanelGraphics")

-- endregion

function XUiMainLineBWSetPanelGraphics:OnAwake()
    ---@type XBWGraphicsSetting
    self._Setting = false
    self.RenderScaleSetting.gameObject:SetActive(false)

    self:_InitTogGroup()
    self:_RegisterButtonClicks()
end

function XUiMainLineBWSetPanelGraphics:OnStart()
    self._Setting = self._Control:GetSettingBySetType(XEnumConst.BWSetting.SetType.Graphics)
end

function XUiMainLineBWSetPanelGraphics:OnEnable()
    self:PlayAnimation("QieHuanEnable")
    self._Control:RefreshSpecialScreenOff(self.SafeAreaContentPanel)
    self:_Refresh()
    self:_RefreshQualityTag()
    self:_RegisterListeners()
    self:_RegisterSchedules()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBWSetPanelGraphics:OnDisable()
    self:_RemoveListeners()
    self:_RemoveSchedules()
end

function XUiMainLineBWSetPanelGraphics:OnDestroy()
end

-- region 按钮事件

function XUiMainLineBWSetPanelGraphics:OnTGroupAutoClick(index)
    self._Setting:SetGraphicsQualityValue(index - 1, true)
    self:_RefreshOther()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupGraphicsClick(index)
    self._Setting:SetGraphicsLevelValue(index)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupResolutionClick(index)
    self._Setting:SetResolutionLevelValue(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupShadowClick(index)
    self._Setting:SetShadowLevelValue(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupEffectClick(index)
    self._Setting:SetEffectLevelValue(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupOtherEffectClick(index)
    self._Setting:SetOtherEffectLevelValue(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupMirrorClick(index)
    self._Setting:SetMirrorLevelValue(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupBloomClick(index)
    self._Setting:SetBloomLevelValue(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupDistortionClick(index)
    self._Setting:SetDistortionLevelValue(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupCharacterShadowClick(index)
    self._Setting:SetCharacterShadowLevel(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupLightingQualityClick(index)
    self._Setting:SetLightingQualityLevel(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupCharacterQualityClick(index)
    self._Setting:SetRoleQualityLevel(index - 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTGroupSceneQualityClick(index)
    self._Setting:SetSceneQualityLevel(index - 1)
    self:_RefreshAutoGroup()
end

-- function XUiMainLineBWSetPanelGraphics:OnTGroupRenderScaleClick(index)
--     self._Setting:SetRenderScaleLevel(index - 1)
--     self:_RefreshAutoGroup()
-- end

function XUiMainLineBWSetPanelGraphics:OnTogHDRClick(value)
    self._Setting:SetHDRValue(value == 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTogFXAAClick(value)
    self._Setting:SetFAXXValue(value == 1)
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:OnTogFrameRateClick(value)
    if value == 1 then
        self._Setting:SetFrameRateLevelValue(XEnumConst.BWSetting.GraphicsFrameRate.Middle)
    else
        self._Setting:SetFrameRateLevelValue(XEnumConst.BWSetting.GraphicsFrameRate.Lowest)
    end
    self:_RefreshAutoGroup()
end

function XUiMainLineBWSetPanelGraphics:ShowHighFrameTips()
    local dialogData = XMVCA.XBigWorldCommon:GetPopupConfirmData()
    dialogData:InitInfo(nil, XUiHelper.ReplaceTextNewLine(XUiHelper.GetText("SettingHighFrameRateTips")))
    dialogData:InitSureClick(nil, nil, true):InitToggleActive(false):InitCancelActive(false)
    XMVCA.XBigWorldUI:OpenConfirmPopup(dialogData)
end

function XUiMainLineBWSetPanelGraphics:OnTogBigWorldHighFrameRateModeClick(value)
    if value == 1 then
        self._Setting:SetBigWorldFrameRateLevelValue(XEnumConst.BWSetting.GraphicsFrameRate.Middle)
        self:ShowHighFrameTips()
    else
        self._Setting:SetBigWorldFrameRateLevelValue(XEnumConst.BWSetting.GraphicsFrameRate.Lowest)
    end
    self:_RefreshAutoGroup()
end

-- endregion

function XUiMainLineBWSetPanelGraphics:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    self:_RegisterTGroupAuto()
    self:_RegisterTGroupGraphics()
    self:_RegisterTGroupResolution()
    self:_RegisterTGroupShadow()
    self:_RegisterTGroupEffect()
    self:_RegisterTGroupOtherEffect()
    self:_RegisterTGroupMirror()
    self:_RegisterTGroupBloom()
    self:_RegisterTGroupDistortion()
    self:_RegisterToggleHDR()
    self:_RegisterToggleFXAA()
    self:_RegisterToggleFrameRate()
    self:_RegisterTGroupCharacterShadow()
    self:_RegisterTGroupLightingQuality()
    self:_RegisterTGroupCharacterQuality()
    self:_RegisterTGroupSceneQuality()
    -- self:_RegisterTGroupRenderScale()
    self:_RegisterTogBigWorldHighFrameRateMode()
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupAuto()
    self.TGroupAuto:Init(self._TogQualityGroup, Handler(self, self.OnTGroupAutoClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupGraphics()
    self.TGroupGraphics:Init(self._TogGraphicsGroup, Handler(self, self.OnTGroupGraphicsClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupResolution()
    self.TGroupResolution:Init(self._TogResolutionGroup, Handler(self, self.OnTGroupResolutionClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupShadow()
    self.TGroupShadow:Init(self._TogShadowGroup, Handler(self, self.OnTGroupShadowClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupEffect()
    self.TGroupEffect:Init(self._TogEffectGroup, Handler(self, self.OnTGroupEffectClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupOtherEffect()
    self.TGroupOtherEffect:Init(self._TogOtherEffectGroup, Handler(self, self.OnTGroupOtherEffectClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupMirror()
    self.TGroupMirror:Init(self._TogMirrorGroup, Handler(self, self.OnTGroupMirrorClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupBloom()
    self.TGroupBloom:Init(self._TogBloomGroup, Handler(self, self.OnTGroupBloomClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupDistortion()
    self.TGroupDistortion:Init(self._TogDistortionGroup, Handler(self, self.OnTGroupDistortionClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupCharacterShadow()
    self.TGroupCharacterShadow:Init(self._TogCharacterShadowGroup, Handler(self, self.OnTGroupCharacterShadowClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupLightingQuality()
    self.TGroupLightingQuality:Init(self._TogLightingQualityGroup, Handler(self, self.OnTGroupLightingQualityClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupCharacterQuality()
    self.TGroupCharacterQuality:Init(self._TogCharacterQualityGroup, Handler(self, self.OnTGroupCharacterQualityClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTGroupSceneQuality()
    self.TGroupSceneQuality:Init(self._TogSceneQualityGroup, Handler(self, self.OnTGroupSceneQualityClick))
end

-- function XUiMainLineBWSetPanelGraphics:_RegisterTGroupRenderScale()
--     self.TGroupRenderScale:Init(self._TogRenderScaleGroup, Handler(self, self.OnTGroupRenderScaleClick))
-- end

function XUiMainLineBWSetPanelGraphics:_RegisterToggleHDR()
    self.TogHDR:AddEventListener(handler(self, self.OnTogHDRClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterToggleFXAA()
    self.TogFXAA:AddEventListener(handler(self, self.OnTogFXAAClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterToggleFrameRate()
    self.TogFrameRate:AddEventListener(handler(self, self.OnTogFrameRateClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterTogBigWorldHighFrameRateMode()
    if not self.TogHaru2HighFrameRateMode then
        return
    end
    self.TogHaru2HighFrameRateMode:AddEventListener(handler(self, self.OnTogBigWorldHighFrameRateModeClick))
end

function XUiMainLineBWSetPanelGraphics:_RegisterListeners()
    -- 在此处注册事件监听
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESET, self._Refresh, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESTORE, self._Refresh, self)
end

function XUiMainLineBWSetPanelGraphics:_RemoveListeners()
    -- 在此处移除事件监听
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESET, self._Refresh, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESTORE, self._Refresh, self)
end

function XUiMainLineBWSetPanelGraphics:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBWSetPanelGraphics:_RemoveSchedules()
    -- 在此处移除定时器
end

function XUiMainLineBWSetPanelGraphics:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

function XUiMainLineBWSetPanelGraphics:_Refresh()
    self:_RefreshAutoGroup()
    self:_RefreshOther()
end

function XUiMainLineBWSetPanelGraphics:_RefreshOther()
    self:_RefreshGraphicsGroup()
    self:_RefreshResolutionGroup()
    self:_RefreshShadowGroup()
    self:_RefreshEffectGroup()
    self:_RefreshOtherEffectGroup()
    self:_RefreshMirrorGroup()
    self:_RefreshBloomGroup()
    self:_RefreshDistortionGroup()
    self:_RefreshToggleHDR()
    self:_RefreshToggleFXAA()
    self:_RefreshToggleFrameRate()
    self:_RefreshTGroupCharacterShadow()
    self:_RefreshTGroupLightingQuality()
    self:_RefreshTGroupCharacterQuality()
    self:_RefreshTGroupSceneQuality()
    
    self:_RefreshTogBigWorldHighFrameRateMode()
    -- self:_RefreshTGroupRenderScale()
end

function XUiMainLineBWSetPanelGraphics:_RefreshAutoGroup()
    local index = self._Setting:GetGraphicsQualityValue() + 1
    index = math.min(index, #self._TogQualityGroup)
    self.TGroupAuto:SelectIndex(index)
end

function XUiMainLineBWSetPanelGraphics:_RefreshGraphicsGroup()
    self.TGroupGraphics:SelectIndex(self._Setting:GetGraphicsLevelValue(), false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshResolutionGroup()
    self.TGroupResolution:SelectIndex(self._Setting:GetResolutionLevelValue() + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshShadowGroup()
    self.TGroupShadow:SelectIndex(self._Setting:GetShadowLevelValue() + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshEffectGroup()
    self.TGroupEffect:SelectIndex(self._Setting:GetEffectLevelValue() + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshOtherEffectGroup()
    self.TGroupOtherEffect:SelectIndex(self._Setting:GetOtherEffectLevelValue() + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshMirrorGroup()
    self.TGroupMirror:SelectIndex(self._Setting:GetMirrorLevelValue() + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshBloomGroup()
    self.TGroupBloom:SelectIndex(self._Setting:GetBloomLevelValue() + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshDistortionGroup()
    self.TGroupDistortion:SelectIndex(self._Setting:GetDistortionLevelValue() + 1, false)
end
function XUiMainLineBWSetPanelGraphics:_RefreshTGroupCharacterShadow()
    local level = self._Setting:GetCharacterShadowLevel()
    self.TGroupCharacterShadow:SelectIndex(level + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshTGroupLightingQuality()
    local level = self._Setting:GetLightingQualityLevel()
    self.TGroupLightingQuality:SelectIndex(level + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshTGroupCharacterQuality()
    local level = self._Setting:GetRoleQualityLevel()
    self.TGroupCharacterQuality:SelectIndex(level + 1, false)
end

function XUiMainLineBWSetPanelGraphics:_RefreshTGroupSceneQuality()
    local level = self._Setting:GetSceneQualityLevel()
    self.TGroupSceneQuality:SelectIndex(level + 1, false)
end

-- function XUiMainLineBWSetPanelGraphics:_RefreshTGroupRenderScale()
--     local level = self._Setting:GetRenderScaleLevel()
--     self.TGroupRenderScale:SelectIndex(level + 1, false)
-- end

function XUiMainLineBWSetPanelGraphics:_RefreshToggleHDR()
    if self._Setting:GetHDRValue() then
        self.TogHDR:SetButtonState(CS.UiButtonState.Select)
    else
        self.TogHDR:SetButtonState(CS.UiButtonState.Normal)
    end
end

function XUiMainLineBWSetPanelGraphics:_RefreshToggleFXAA()
    if self._Setting:GetFAXXValue() then
        self.TogFXAA:SetButtonState(CS.UiButtonState.Select)
    else
        self.TogFXAA:SetButtonState(CS.UiButtonState.Normal)
    end
end

function XUiMainLineBWSetPanelGraphics:_RefreshToggleFrameRate()
    if self._Setting:GetFrameRateLevelValue() >= XEnumConst.BWSetting.GraphicsFrameRate.Middle then
        self.TogFrameRate:SetButtonState(CS.UiButtonState.Select)
    else
        self.TogFrameRate:SetButtonState(CS.UiButtonState.Normal)
    end
end

function XUiMainLineBWSetPanelGraphics:_RefreshTogBigWorldHighFrameRateMode()
    if not self.TogHaru2HighFrameRateMode then
        return
    end
    if self._Setting:GetBigWorldFrameRateLevelValue() >= XEnumConst.BWSetting.GraphicsFrameRate.Middle then
        self.TogHaru2HighFrameRateMode:SetButtonState(CS.UiButtonState.Select)
    else
        self.TogHaru2HighFrameRateMode:SetButtonState(CS.UiButtonState.Normal)
    end
end

function XUiMainLineBWSetPanelGraphics:_RefreshQualityTag()
    local quality = self._Setting:GetDefaultGraphicsQualityValue() + 1
    for index, tog in pairs(self._TogQualityGroup) do
        tog:ShowTag(quality == index)
    end
end

function XUiMainLineBWSetPanelGraphics:_InitTogGroup()
    self._TogQualityGroup = {
        self.TogQuality_0,
        self.TogQuality_1,
        self.TogQuality_2,
        self.TogQuality_3,
        self.TogQuality_4,
    }
    self._TogGraphicsGroup = {
        self.TogGraphics_1,
        self.TogGraphics_2,
        self.TogGraphics_3,
        self.TogGraphics_4,
    }
    self._TogResolutionGroup = {
        self.TogResolution_1,
        self.TogResolution_2,
        self.TogResolution_3,
        self.TogResolution_4,
    }
    self._TogShadowGroup = {
        self.TogShadow_1,
        self.TogShadow_2,
        self.TogShadow_3,
        self.TogShadow_4,
    }
    self._TogEffectGroup = {
        self.TogEffect_1,
        self.TogEffect_2,
        self.TogEffect_3,
        self.TogEffect_4,
    }
    self._TogOtherEffectGroup = {
        self.TogOtherEffect_1,
        self.TogOtherEffect_2,
        self.TogOtherEffect_3,
        self.TogOtherEffect_4,
    }
    self._TogMirrorGroup = {
        self.TogMirror_1,
        self.TogMirror_2,
        self.TogMirror_3,
        self.TogMirror_4,
    }
    self._TogBloomGroup = {
        self.TogBloom_1,
        self.TogBloom_2,
        self.TogBloom_3,
    }
    self._TogDistortionGroup = {
        self.TogDistortion_1,
        self.TogDistortion_2,
        self.TogDistortion_3,
    }

    self._TogCharacterShadowGroup = {
        self.TogCharacterShadow_1,
        self.TogCharacterShadow_2,
        self.TogCharacterShadow_3,
    }

    self._TogLightingQualityGroup = {
        self.TogLightingQuality_1,
        self.TogLightingQuality_2,
        self.TogLightingQuality_3,
        self.TogLightingQuality_4,
    }

    self._TogCharacterQualityGroup = {
        self.TogCharacterQuality_1,
        self.TogCharacterQuality_2,
        self.TogCharacterQuality_3,
    }

    self._TogSceneQualityGroup = {
        self.TogSceneQuality_1,
        self.TogSceneQuality_2,
        self.TogSceneQuality_3,
        self.TogSceneQuality_4,
    }

    self._TogRenderScaleGroup = {
        self.TogRenderScale_1,
        self.TogRenderScale_2,
        self.TogRenderScale_3,
        self.TogRenderScale_4,
        self.TogRenderScale_5,
    }
end

return XUiMainLineBWSetPanelGraphics
