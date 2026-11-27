---@class XUiGridRoleElement
local XUiGridRoleElement = XClass(XUiNode, "XUiGridRoleElement")

function XUiGridRoleElement:OnStart()
    self._PanelElementTransform = XTool.InitUiObjectByUi({}, self.PanelElementTransform)
end

function XUiGridRoleElement:Refresh(elementId, isTransformed)
    local elementConfig = XMVCA.XCharacter:GetCharElement(elementId)
    self.RImgElement.gameObject:SetActiveEx(not isTransformed)
    self.PanelElementTransform.gameObject:SetActiveEx(isTransformed)

    if isTransformed then
        self._PanelElementTransform.RImgElementTransform:SetRawImage(elementConfig.IconTrans)
    else
        self.RImgElement:SetRawImage(elementConfig.Icon)
    end

    self._PanelElementTransform.TransformEffectRoot.gameObject:SetActiveEx(isTransformed)
    local effectNameMap = XEnumConst.CHARACTER.TransformEffectName.Element
    for effectElementId, effectName in pairs(effectNameMap) do
        self._PanelElementTransform[effectName].gameObject:SetActiveEx(isTransformed and effectElementId == elementId)
    end
end

return XUiGridRoleElement
