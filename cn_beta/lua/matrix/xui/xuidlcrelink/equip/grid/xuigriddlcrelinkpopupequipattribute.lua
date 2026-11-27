local XUiGridDlcRelinkAttribute = require("XUi/XUiDlcRelink/Common/XUiGridDlcRelinkAttribute")

---@class XUiGridDlcRelinkPopupEquipAttribute : XUiGridDlcRelinkAttribute
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkPopupEquipAttribute = XClass(XUiGridDlcRelinkAttribute, "XUiGridDlcRelinkPopupEquipAttribute")

function XUiGridDlcRelinkPopupEquipAttribute:OnStart()
    self.PanelComparison.gameObject:SetActiveEx(false)
end

---@param attribute XDlcRelinkEquipAttribute
function XUiGridDlcRelinkPopupEquipAttribute:Refresh(attribute, index)
    if not attribute then
        return
    end
    self:SetBg(index)
    self:SetName(attribute.FactorId)
    self:SetLevel(attribute.FactorId, attribute.Level)
    self:SetNum(attribute.FactorId, attribute.Level)
end

return XUiGridDlcRelinkPopupEquipAttribute
