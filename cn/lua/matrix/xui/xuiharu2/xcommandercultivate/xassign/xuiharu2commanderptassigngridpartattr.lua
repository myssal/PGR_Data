-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderPtAssignGridPartAttr : XUiNode
---@field ImgIcon UnityEngine.UI.Image
---@field TxtAttrName UnityEngine.UI.Text
---@field TxtAttrValue UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderPtAssignGridPartAttr = XClass(XUiNode, "XUiHaru2CommanderPtAssignGridPartAttr")

function XUiHaru2CommanderPtAssignGridPartAttr:OnStart()
end

function XUiHaru2CommanderPtAssignGridPartAttr:OnEnable()
end

function XUiHaru2CommanderPtAssignGridPartAttr:OnDisable()
end

function XUiHaru2CommanderPtAssignGridPartAttr:OnDestroy()
end

---@param name string 类别名称
---@param displayType number 展示类型 XEnumConst.Commander.ModuleDisplayType
---@param baseValue number 基础值
---@param addValue number|nil 加值（0或nil时仅显示基础值）
function XUiHaru2CommanderPtAssignGridPartAttr:Refresh(name, icon, displayType, baseValue, addValue)
    self.TxtAttrName.text = name
    self.TxtAttrValue.text = self._Control:GetModuleBonusShowValueText(displayType, baseValue, addValue)

    if not string.IsNilOrEmpty(icon) then
        self.ImgIcon:SetImage(icon)
    end
end

return XUiHaru2CommanderPtAssignGridPartAttr
