-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderGridAttr : XUiNode
---@field TxtAttrName UnityEngine.UI.Text
---@field TxtAttrValue UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderGridAttr = XClass(XUiNode, "XUiHaru2CommanderGridAttr")

function XUiHaru2CommanderGridAttr:OnStart()
end

function XUiHaru2CommanderGridAttr:OnEnable()
end

function XUiHaru2CommanderGridAttr:OnDisable()
end

function XUiHaru2CommanderGridAttr:OnDestroy()
end

---@param name string 类别名称
---@param displayType number 展示类型 XEnumConst.Commander.ModuleDisplayType
---@param baseValue number 基础值
---@param addValue number|nil 加值（0或nil时仅显示基础值）
function XUiHaru2CommanderGridAttr:Refresh(name, displayType, baseValue, addValue)
    self.TxtAttrName.text = name
    self.TxtAttrValue.text = self._Control:GetModuleBonusShowValueText(displayType, baseValue, addValue)
end

return XUiHaru2CommanderGridAttr
