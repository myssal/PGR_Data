local XUiGridDlcRelinkAttribute = require("XUi/XUiDlcRelink/Common/XUiGridDlcRelinkAttribute")

---@class XUiGridDlcRelinkCharacterProperty : XUiGridDlcRelinkAttribute
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkCharacterProperty = XClass(XUiGridDlcRelinkAttribute, "XUiGridDlcRelinkCharacterProperty")

function XUiGridDlcRelinkCharacterProperty:Refresh(attrStr, attrValue)
    self:SetPropertyName(attrStr)
    local isPercent = self._Control:GetCharacterAttribIsPercent(attrStr)
    if self.TxtAttributeAfter then
        self.TxtAttributeAfter.text = self:Format(attrValue, isPercent)
    end
    if self.NextArrow then
        self.NextArrow.gameObject:SetActiveEx(false)
    end
end

function XUiGridDlcRelinkCharacterProperty:SetBg(gridIndex)
    self:SetBackground(gridIndex, self.Image01 and self.Image01.gameObject, self.Image02 and self.Image02.gameObject)
end

function XUiGridDlcRelinkCharacterProperty:Format(v, isPercent)
    return self:FormatValue(v, isPercent)
end

return XUiGridDlcRelinkCharacterProperty
