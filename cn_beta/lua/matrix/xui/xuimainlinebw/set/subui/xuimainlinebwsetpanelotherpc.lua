local XUiMainLineBWSetPanelOther = require("XUi/XUiMainLineBW/Set/SubUi/XUiMainLineBWSetPanelOther")

---@class XUiMainLineBWSetPanelOtherPC : XUiMainLineBWSetPanelOther
---@field SliderAdaptation UnityEngine.UI.Slider
---@field TxtAdaptation UnityEngine.UI.Image
---@field SafeAreaContentPanel XUiSafeAreaAdapter
---@field TogCursor_1 UnityEngine.UI.Toggle
---@field TogCursor_2 UnityEngine.UI.Toggle
---@field TogCursor_3 UnityEngine.UI.Toggle
---@field TGroupCursor UnityEngine.UI.ToggleGroup
---@field Super XUiMainLineBWSetPanelOther
---@field ParentUi XUiMainLineBWSet
---@field _Control XBigWorldSetControl
local XUiMainLineBWSetPanelOtherPC = XMVCA.XBigWorldUI:Register(XUiMainLineBWSetPanelOther, "UiMainLineBWSetPanelOtherPC")

-- function XUiMainLineBWSetPanelOtherPC:OnTogCursorOneClick(value)
--     if value then
--         self._Setting:SetCursorSizeValue(XEnumConst.BWSetting.CursorSize.Small)
--     end
-- end

-- function XUiMainLineBWSetPanelOtherPC:OnTogCursorTwoClick(value)
--     if value then
--         self._Setting:SetCursorSizeValue(XEnumConst.BWSetting.CursorSize.Medium)
--     end
-- end

-- function XUiMainLineBWSetPanelOtherPC:OnTogCursorThreeClick(value)
--     if value then
--         self._Setting:SetCursorSizeValue(XEnumConst.BWSetting.CursorSize.Large)
--     end
-- end

function XUiMainLineBWSetPanelOtherPC:OnTogCursorGroupClick(index)
    self._Setting:SetCursorSizeValue(index - 1)
end

function XUiMainLineBWSetPanelOtherPC:_RegisterButtonClicks()
    self.Super._RegisterButtonClicks(self)

    self.TGroupCursor:Init({
        self.TogCursor_1,
        self.TogCursor_2,
        self.TogCursor_3,
    }, Handler(self, self.OnTogCursorGroupClick))
    -- self.TogCursor_1.onValueChanged:AddListener(Handler(self, self.OnTogCursorOneClick))
    -- self.TogCursor_2.onValueChanged:AddListener(Handler(self, self.OnTogCursorTwoClick))
    -- self.TogCursor_3.onValueChanged:AddListener(Handler(self, self.OnTogCursorThreeClick))
end

function XUiMainLineBWSetPanelOtherPC:_Refresh()
    self.Super._Refresh(self)
    self.TGroupCursor:SelectIndex(self._Setting:GetCursorSizeValue() + 1, false)
    -- self.TogCursor_1:SetIsOnWithoutNotify(self._Setting:GetCursorSizeValue() == XEnumConst.BWSetting.CursorSize.Small)
    -- self.TogCursor_2:SetIsOnWithoutNotify(self._Setting:GetCursorSizeValue() == XEnumConst.BWSetting.CursorSize.Medium)
    -- self.TogCursor_3:SetIsOnWithoutNotify(self._Setting:GetCursorSizeValue() == XEnumConst.BWSetting.CursorSize.Large)
    -- self.TogCursor_1.isOn = self._Setting:GetCursorSizeValue() == XEnumConst.BWSetting.CursorSize.Small
    -- self.TogCursor_2.isOn = self._Setting:GetCursorSizeValue() == XEnumConst.BWSetting.CursorSize.Medium
    -- self.TogCursor_3.isOn = self._Setting:GetCursorSizeValue() == XEnumConst.BWSetting.CursorSize.Large
end

return XUiMainLineBWSetPanelOtherPC
