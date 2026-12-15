-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainAttrInfoDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field TxtDesc UnityEngine.UI.Text
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainAttrInfoDetail = XClass(XUiNode, "XUiHaru2CommanderCultureMainAttrInfoDetail")

function XUiHaru2CommanderCultureMainAttrInfoDetail:OnStart()
    self.BtnDetailClose:AddEventListener(Handler(self, self.OnBtnDetailCloseClick))
end

function XUiHaru2CommanderCultureMainAttrInfoDetail:OnEnable()
end

function XUiHaru2CommanderCultureMainAttrInfoDetail:OnDisable()
end

function XUiHaru2CommanderCultureMainAttrInfoDetail:OnDestroy()
end

function XUiHaru2CommanderCultureMainAttrInfoDetail:OnBtnDetailCloseClick()
    self:Close()
end

---@param desc string 属性说明文本
function XUiHaru2CommanderCultureMainAttrInfoDetail:Refresh(desc)
    self.TxtDesc.text = XUiHelper.ReplaceTextNewLine(desc)
end

return XUiHaru2CommanderCultureMainAttrInfoDetail
