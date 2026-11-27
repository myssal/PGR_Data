local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")

---@class XUiActivityPopupComponent : XUiActivityComponentBase
local XUiActivityPopupComponent = XClass(XUiActivityComponentBase, "XUiActivityPopupComponent")

function XUiActivityPopupComponent:Ctor()
    self:Show(false)
end

---@param isShow boolean
function XUiActivityPopupComponent:Show(isShow)
    self.PanelPopup.gameObject:SetActiveEx(isShow)
end

return XUiActivityPopupComponent
