local XUiGridDlcRelinkAttribute = require("XUi/XUiDlcRelink/Common/XUiGridDlcRelinkAttribute")

---@class XUiGridDlcRelinkEquipAttributePreview : XUiGridDlcRelinkAttribute
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkChangeEquipMiddle
local XUiGridDlcRelinkEquipAttributePreview = XClass(XUiGridDlcRelinkAttribute, "XUiGridDlcRelinkEquipAttributePreview")

function XUiGridDlcRelinkEquipAttributePreview:OnStart()
    if self.BtnNoEffective then
        self.BtnNoEffective:AddEventListener(handler(self, self.OnBtnNoEffectiveClick))
    end
end

---@param attribute XDlcRelinkDisplayFactor
function XUiGridDlcRelinkEquipAttributePreview:Refresh(attribute, index)
    if not attribute then
        return
    end
    self:SetBg(index)
    self:SetName(attribute.FactorId)
    self:SetLevel(attribute.FactorId, attribute.CurLevel)
    self:SetNum(attribute.FactorId, attribute.CurLevel)
    self:RefreshNoEffective(attribute)
end

--- 刷新对比信息（评分卸下/更换装备时与基础态的差异）
---@param status number ComparisonStatus
function XUiGridDlcRelinkEquipAttributePreview:RefreshComparison(status)
    if not self.PanelComparison then
        return
    end
    status = status or self._Control.ComparisonStatus.None
    -- 加成衬底仅属于装备预览，通用箭头交给基类。
    if self.ImgIsAffected then
        self.ImgIsAffected.gameObject:SetActiveEx(status ~= self._Control.ComparisonStatus.None)
    end
    XUiGridDlcRelinkEquipAttributePreview.Super.RefreshComparison(self, status)
end

-- 刷新词条未生效表现
---@param attribute XDlcRelinkDisplayFactor
function XUiGridDlcRelinkEquipAttributePreview:RefreshNoEffective(attribute)
    local isNoEffective = attribute.IsUnlock == false
    self.NoEffectiveDesc = isNoEffective and (attribute.UnlockDesc or "") or ""
    if self.PanelNoEffective then
        self.PanelNoEffective.gameObject:SetActiveEx(isNoEffective)
    end
    if self.BtnNoEffective then
        self.BtnNoEffective.gameObject:SetActiveEx(isNoEffective)
    end
end

-- 点击警示icon弹出宿主界面的未生效说明气泡
function XUiGridDlcRelinkEquipAttributePreview:OnBtnNoEffectiveClick()
    local ui = self.Parent and self.Parent.Parent
    if ui and ui.OnShowPanelDetail then
        ui:OnShowPanelDetail(self.Transform, self.NoEffectiveDesc)
    end
end

return XUiGridDlcRelinkEquipAttributePreview
