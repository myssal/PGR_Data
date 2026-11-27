-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainGridBaseAttr : XUiNode
---@field ImgIcon UnityEngine.UI.Image
---@field TxtAttrName UnityEngine.UI.Text
---@field TxtAttrNum UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainGridBaseAttr = XClass(XUiNode, "XUiHaru2CommanderCultureMainGridBaseAttr")

function XUiHaru2CommanderCultureMainGridBaseAttr:OnStart()
end

function XUiHaru2CommanderCultureMainGridBaseAttr:OnEnable()
end

function XUiHaru2CommanderCultureMainGridBaseAttr:OnDisable()
end

function XUiHaru2CommanderCultureMainGridBaseAttr:OnDestroy()
end

---@param name string 属性名称
---@param icon string 属性图标
---@param displayType number 展示类型 XEnumConst.Commander.ModuleDisplayType
---@param value number 属性值（浮点属性为万分数）
function XUiHaru2CommanderCultureMainGridBaseAttr:Refresh(name, icon, displayType, value)
    self.TxtAttrName.text = name
    self.TxtAttrNum.text = self._Control:FormatAttrShowValue(displayType, value)

    if not string.IsNilOrEmpty(icon) then
        self.ImgIcon:SetImage(icon)
    end
end

return XUiHaru2CommanderCultureMainGridBaseAttr
