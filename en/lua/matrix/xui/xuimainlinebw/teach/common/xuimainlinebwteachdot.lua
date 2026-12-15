
---@class XUiMainLineBWTeachDot : XUiNode
---@field ImgOff UnityEngine.UI.Image
---@field ImgOn UnityEngine.UI.Image
---@field _Control XBigWorldTeachControl
local XUiMainLineBWTeachDot = XClass(XUiNode, "XUiMainLineBWTeachDot")

function XUiMainLineBWTeachDot:Refresh(isCurrent)
    self.ImgOff.gameObject:SetActiveEx(not isCurrent)
    self.ImgOn.gameObject:SetActiveEx(isCurrent)
end

return XUiMainLineBWTeachDot
