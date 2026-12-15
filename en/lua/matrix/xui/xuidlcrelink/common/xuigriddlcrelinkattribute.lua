---@class XUiGridDlcRelinkAttribute : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkAttribute = XClass(XUiNode, "XUiGridDlcRelinkAttribute")

-- 默认装备词条底色
function XUiGridDlcRelinkAttribute:SetBg(index)
    self:SetBackground(index, self.ImgBg01.gameObject, self.ImgBg02.gameObject)
end

---@param index number
---@param oddBackground UnityEngine.GameObject|nil
---@param evenBackground UnityEngine.GameObject|nil
function XUiGridDlcRelinkAttribute:SetBackground(index, oddBackground, evenBackground)
    local isEven = index % 2 == 0
    if oddBackground then
        oddBackground:SetActiveEx(not isEven)
    end
    if evenBackground then
        evenBackground:SetActiveEx(isEven)
    end
end

function XUiGridDlcRelinkAttribute:SetName(factorId)
    self.TxtName.text = self._Control:GetFactorDescName(factorId)
end

-- 普通装备词条区分未满、满级、超上限；其他等级表现由子类覆写。
function XUiGridDlcRelinkAttribute:SetLevel(factorId, level)
    self.NormalTxt.text = level
    self.MaxTxt.text = level
    self.ExceedLimitTxt.text = level

    local maxLevel = self._Control:GetFactorDescMaxLevel(factorId)
    self.TxtMaxLevel.text = maxLevel
    self.Normal.gameObject:SetActiveEx(level < maxLevel)
    self.Max.gameObject:SetActiveEx(level == maxLevel)

    local isOverMaxLevel = level > maxLevel
    self.ExceedLimit.gameObject:SetActiveEx(isOverMaxLevel)
    self.ImgBgExceedLimit.gameObject:SetActiveEx(isOverMaxLevel)
end

function XUiGridDlcRelinkAttribute:SetNum(factorId, level)
    local factorType = self._Control:GetFactorType(factorId, level)
    if factorType == XEnumConst.DlcRelink.FactorType.MainSkill then
        self.TxtNum.text = self._Control:GetFactorDesc(factorId, level)
    else
        local isPercent = self._Control:GetFactorDescIsPercent(factorId)
        local params = self._Control:GetFactorParams(factorId, level)
        local num = params[1] or 0
        self.TxtNum.text = self:Format(num, isPercent)
    end
end

-- 装备词条普通正数带加号，百分比不带加号。
function XUiGridDlcRelinkAttribute:Format(value, isPercent)
    return self:FormatValue(value, isPercent, true)
end

---@param value number|nil
---@param isPercent boolean
---@param showPlus boolean|nil 是否为非负普通数值添加加号
---@return string
function XUiGridDlcRelinkAttribute:FormatValue(value, isPercent, showPlus)
    value = value or 0
    if isPercent then
        local percentValue = value / 100
        local intPart, fracPart = math.modf(percentValue)
        if fracPart == 0 then
            percentValue = intPart
        end
        return string.format("%s%%", percentValue)
    end
    if showPlus and value >= 0 then
        return string.format("+%s", value)
    end
    return tostring(value)
end

-- 角色基础属性与词条使用不同的配置查询和节点。
function XUiGridDlcRelinkAttribute:SetPropertyName(attrName)
    if self.Icon then
        local iconPath = self._Control:GetCharacterAttribIcon(attrName)
        if not string.IsNilOrEmpty(iconPath) then
            self.Icon:SetSprite(iconPath)
        end
    end
    if self.TxtAttributeName then
        self.TxtAttributeName.text = self._Control:GetCharacterAttribName(attrName)
    end
end

function XUiGridDlcRelinkAttribute:RefreshComparison(status)
    if not self.PanelComparison then
        return
    end
    status = status or self._Control.ComparisonStatus.None
    -- 持平横线：有加成且数值不变
    if self.ImgUnchange then
        self.ImgUnchange.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Same)
    end
    -- 绿色上升箭头
    if self.ImgUp then
        self.ImgUp.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Up)
    end
    -- 红色下降箭头
    if self.ImgDown then
        self.ImgDown.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Down)
    end
    -- 新增标识
    if self.ImgAdd then
        self.ImgAdd.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Add)
    end
    self.PanelComparison.gameObject:SetActiveEx(true)
end

function XUiGridDlcRelinkAttribute:HideComparison()
    if self.PanelComparison then
        self.PanelComparison.gameObject:SetActiveEx(false)
    end
end

return XUiGridDlcRelinkAttribute
