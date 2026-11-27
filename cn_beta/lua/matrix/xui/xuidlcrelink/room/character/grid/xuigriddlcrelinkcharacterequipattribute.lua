local XUiGridDlcRelinkAttribute = require("XUi/XUiDlcRelink/Common/XUiGridDlcRelinkAttribute")

---@class XUiGridDlcRelinkCharacterEquipAttribute : XUiGridDlcRelinkAttribute
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkCharacterEquip
local XUiGridDlcRelinkCharacterEquipAttribute = XClass(XUiGridDlcRelinkAttribute, "XUiGridDlcRelinkCharacterEquipAttribute")

function XUiGridDlcRelinkCharacterEquipAttribute:OnStart()
    self.PanelComparison.gameObject:SetActiveEx(false)
    self.BtnNoEffective:AddEventListener(handler(self, self.OnBtnNoEffectiveClick))
end

---@param attribute XDlcRelinkDisplayFactor
function XUiGridDlcRelinkCharacterEquipAttribute:Refresh(attribute, index)
    if not attribute then
        return
    end
    self:SetBg(index)
    self:SetName(attribute.FactorId)
    self:SetLevel(attribute.FactorId, attribute.CurLevel)
    self:SetNum(attribute.FactorId, attribute.CurLevel)
    self:RefreshNoEffective(attribute)
end

-- 刷新词条未生效表现（整行置灰 + 警示icon）
---@param attribute XDlcRelinkDisplayFactor
function XUiGridDlcRelinkCharacterEquipAttribute:RefreshNoEffective(attribute)
    local isNoEffective = attribute.IsUnlock == false
    self.NoEffectiveDesc = isNoEffective and attribute.UnlockDesc or ""
    self.PanelNoEffective.gameObject:SetActiveEx(isNoEffective)
    self.BtnNoEffective.gameObject:SetActiveEx(isNoEffective)
end

-- 点击警示icon弹出说明气泡
function XUiGridDlcRelinkCharacterEquipAttribute:OnBtnNoEffectiveClick()
    local ui = self.Parent and self.Parent.Parent
    if ui and ui.OnShowPanelDetail then
        ui:OnShowPanelDetail(self.Transform, self.NoEffectiveDesc)
    end
end

return XUiGridDlcRelinkCharacterEquipAttribute
