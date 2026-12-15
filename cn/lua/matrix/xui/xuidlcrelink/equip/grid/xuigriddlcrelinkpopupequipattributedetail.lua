local XUiGridDlcRelinkAttribute = require("XUi/XUiDlcRelink/Common/XUiGridDlcRelinkAttribute")

---@class XUiGridDlcRelinkPopupEquipAttributeDetail : XUiGridDlcRelinkAttribute
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkPopupEquipAttributeDetail
local XUiGridDlcRelinkPopupEquipAttributeDetail = XClass(XUiGridDlcRelinkAttribute, "XUiGridDlcRelinkPopupEquipAttributeDetail")

---@param data { FactorId: number, IsCur:boolean, Level:number, IsShowSkillDesc: boolean, IsPreview: boolean, PreviewStatus: number }
function XUiGridDlcRelinkPopupEquipAttributeDetail:Refresh(data)
    self.PanelCur.gameObject:SetActiveEx(data.IsCur)
    self:SetBg(data.Level)
    self:SetLevel(data.FactorId, data.Level)
    if data.IsShowSkillDesc then
        self.TxtNum.text = self._Control:GetFactorSkillDesc(data.FactorId, data.Level)
    else
        self:SetNum(data.FactorId, data.Level)
    end
    self:SetPreview(data.IsPreview, data.PreviewStatus)
end

function XUiGridDlcRelinkPopupEquipAttributeDetail:SetBg(index)
    self:SetBackground(index, self.Image1.gameObject, self.Image2.gameObject)
end

function XUiGridDlcRelinkPopupEquipAttributeDetail:SetLevel(factorId, level)
    self.NormalTxt.text = level
    self.MaxTxt.text = level
    local maxLevel = self._Control:GetFactorDescMaxLevel(factorId)
    local isMaxLevel = level >= maxLevel
    self.Normal.gameObject:SetActiveEx(not isMaxLevel)
    self.Max.gameObject:SetActiveEx(isMaxLevel)
end

function XUiGridDlcRelinkPopupEquipAttributeDetail:SetPreview(isPreview, previewStatus)
    if self.PanelPreview then
        self.PanelPreview.gameObject:SetActiveEx(isPreview)
    end
    if isPreview and previewStatus and previewStatus ~= self._Control.ComparisonStatus.None then
        self:RefreshComparison(previewStatus)
    else
        self:HideComparison()
    end
end

return XUiGridDlcRelinkPopupEquipAttributeDetail
