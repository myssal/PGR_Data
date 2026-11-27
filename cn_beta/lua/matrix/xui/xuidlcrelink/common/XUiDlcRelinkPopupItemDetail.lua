-- 物品详情弹窗
local XUiTip = require("XUi/XUiTip/XUiTip")
---@class XUiDlcRelinkPopupItemDetail : XUiTip
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkPopupItemDetail = XLuaUiManager.Register(XUiTip, "UiDlcRelinkPopupItemDetail")

function XUiDlcRelinkPopupItemDetail:RefreshQualityIcon(quality, qualityIcon)
    if not self.ImgQuality then
        return
    end

    if not string.IsNilOrEmpty(qualityIcon) then
        self:SetUiSprite(self.ImgQuality, qualityIcon)
    elseif quality then
        XUiHelper.SetQualityIcon(self, self.ImgQuality, quality)
    else
        return
    end
    self:SetUiActive(self.ImgQuality, true)
end

return XUiDlcRelinkPopupItemDetail
