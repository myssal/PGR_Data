---@class XUiMainLineBWSetPanelOther : XBigWorldUi
---@field SliderAdaptation UnityEngine.UI.Slider
---@field TxtAdaptation UnityEngine.UI.Text
---@field SafeAreaContentPanel XUiSafeAreaAdapter
---@field ParentUi XUiMainLineBWSet
---@field _Control XBigWorldSetControl
local XUiMainLineBWSetPanelOther = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWSetPanelOther")

function XUiMainLineBWSetPanelOther:OnAwake()
    ---@type XBWOtherSetting
    self._Setting = false

    self:_RegisterButtonClicks()
end

function XUiMainLineBWSetPanelOther:OnStart()
    self._Setting = self._Control:GetSettingBySetType(XEnumConst.BWSetting.SetType.Other)
end

function XUiMainLineBWSetPanelOther:OnEnable()
    self:_Refresh()
    self:_RegisterListeners()
    self:_RegisterSchedules()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBWSetPanelOther:OnDisable()
    self:_RemoveListeners()
    self:_RemoveSchedules()
end

function XUiMainLineBWSetPanelOther:OnDestroy()
end

function XUiMainLineBWSetPanelOther:OnSliderAdaptationValueChanged(value)
    if math.abs(value - self._Setting:GetScreenOffValue()) > 0.001 then
        self._Setting:SetScreenOffValue(value)
        self:_ChangeAdaptation()
    end
end

function XUiMainLineBWSetPanelOther:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    XUiHelper.RegisterSliderChangeEvent(self, self.SliderAdaptation, self.OnSliderAdaptationValueChanged, true)
end

function XUiMainLineBWSetPanelOther:_RegisterListeners()
    -- 在此处注册事件监听
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESET, self._Refresh, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESTORE, self._Refresh, self)
end

function XUiMainLineBWSetPanelOther:_RemoveListeners()
    -- 在此处移除事件监听
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESET, self._Refresh, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_SETTING_RESTORE, self._Refresh, self)
end

function XUiMainLineBWSetPanelOther:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBWSetPanelOther:_RemoveSchedules()
    -- 在此处移除定时器
end

function XUiMainLineBWSetPanelOther:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

function XUiMainLineBWSetPanelOther:_ChangeAdaptation()
    self.ParentUi:UpdateSpecialScreenOff()
    self._Control:RefreshSpecialScreenOff(self.SafeAreaContentPanel)
end

function XUiMainLineBWSetPanelOther:_Refresh()
    self.SliderAdaptation.value = self._Setting:GetScreenOffValue()
    self:_ChangeAdaptation()
end

return XUiMainLineBWSetPanelOther
