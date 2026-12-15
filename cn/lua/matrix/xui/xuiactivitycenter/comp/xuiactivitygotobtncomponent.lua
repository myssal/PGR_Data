local XUiActivityFuncBtnComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityFuncBtnComponentBase")

---@class XUiActivityGotoBtnComponent : XUiActivityFuncBtnComponentBase
local XUiActivityGotoBtnComponent = XClass(XUiActivityFuncBtnComponentBase, "XUiActivityGotoBtnComponent")

function XUiActivityGotoBtnComponent:InitBtn()
    self.Btn = self.BtnGoto
end

function XUiActivityGotoBtnComponent:SetInteractable(interactable)
    self.Btn.interactable = interactable
end

function XUiActivityGotoBtnComponent:Refresh(activityId)
    local agency = XMVCA.XActivityCenter
    local isOpen = agency:ExCheckInTime(activityId)
    self:SetState(isOpen and CS.UiButtonState.Normal or CS.UiButtonState.Disable)
    self:SetInteractable(isOpen)
    self:ShowReddot(self.Parent:IsActivityRedPointShow(activityId))
end

return XUiActivityGotoBtnComponent
