local XUiGridDlcRelinkAttribute = require("XUi/XUiDlcRelink/Common/XUiGridDlcRelinkAttribute")

---@class XUiGridDlcRelinkCharacterLevelUpProperty : XUiGridDlcRelinkAttribute
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkCharacterLevelUpProperty = XClass(XUiGridDlcRelinkAttribute, "XUiGridDlcRelinkCharacterLevelUpProperty")

--- 刷新属性条目
---@param attr { AttrName:string, OldValue:number, NewValue:number }
function XUiGridDlcRelinkCharacterLevelUpProperty:Refresh(attr)
    self:SetPropertyName(attr.AttrName)

    -- 有NewValue才是升级对比态，主文本显示提升后值，箭头内显示提升前值
    local isCompare = attr.NewValue ~= nil
    if self.TxtAttributeAfter then
        local mainValue = isCompare and attr.NewValue or attr.OldValue
        self.TxtAttributeAfter.text = self:FormatAttrValue(attr.AttrName, mainValue)
    end
    if self.NextArrow then
        self.NextArrow.gameObject:SetActiveEx(isCompare)
    end
    if self.TxtAttributeBefore and isCompare then
        self.TxtAttributeBefore.text = self:FormatAttrValue(attr.AttrName, attr.OldValue)
    end
end

function XUiGridDlcRelinkCharacterLevelUpProperty:SetBg(gridIndex)
    self:SetBackground(gridIndex, self.Image01 and self.Image01.gameObject, self.Image02 and self.Image02.gameObject)
end

function XUiGridDlcRelinkCharacterLevelUpProperty:FormatAttrValue(attrName, v)
    local isPercent = self._Control:GetCharacterAttribIsPercent(attrName)
    if not v then
        return ""
    end
    return self:FormatValue(v, isPercent)
end

return XUiGridDlcRelinkCharacterLevelUpProperty
