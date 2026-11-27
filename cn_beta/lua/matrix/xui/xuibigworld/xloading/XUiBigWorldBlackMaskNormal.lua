
local XUiBigWorldBlackMaskLoading = require("XUi/XUiBigWorld/XLoading/XUiBigWorldBlackMaskLoading")

---@class XUiBigWorldBlackMaskNormal : XUiBigWorldBlackMaskLoading
---@field _Control
local XUiBigWorldBlackMaskNormal = XMVCA.XBigWorldUI:Register(XUiBigWorldBlackMaskLoading, "UiBigWorldBlackMaskNormal")

---退出流程接管黑幕时取消动画及旧回调，防止透明度再次被动画覆盖。
function XUiBigWorldBlackMaskNormal:SetBlackImmediately()
    self._EnableStartCb = nil
    self._EnableFinishCb = nil
    self.DarkEnable:StopTimelineAnimation(true, false)
    self.DarkDisable:StopTimelineAnimation(true, false)
    local panelDark = self.Transform:Find("FullScreenBackground/UiBigWorldDark/PanelDark")
    local canvasGroup = panelDark:GetComponent("CanvasGroup")
    canvasGroup.alpha = 1
end

function XUiBigWorldBlackMaskNormal:IsSetMask()
    return false
end

function XUiBigWorldBlackMaskNormal:IsRegisterX3CClose()
    return false
end

