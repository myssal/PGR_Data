local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

---@class XUiDlcRelinkGridCommon : XUiGridCommon
local XUiDlcRelinkGridCommon = XClass(XUiGridCommon, "XUiDlcRelinkGridCommon")

function XUiDlcRelinkGridCommon:Ctor()
    -- 只替换默认物品详情，保留父类的点击拦截和特殊奖励入口。
    self:SetCustomItemTip(handler(self, self.OnOpenItemDetail))
end

function XUiDlcRelinkGridCommon:ResetUi()
    XUiDlcRelinkGridCommon.Super.ResetUi(self)
    self:SetUiActive(self.ImgQuality1, false)
    self:SetImgClear(false)
end

---@param quality number
---@param qualityIcon string
function XUiDlcRelinkGridCommon:RefreshQualityIcon(quality, qualityIcon)
    self:SetUiActive(self.ImgQuality, false)
    self:SetUiActive(self.ImgQuality1, false)

    local itemType = XArrangeConfigs.GetType(self.TemplateId)
    -- 铭牌由父类单独渲染，不显示品质底框。
    if itemType == XArrangeConfigs.Types.Nameplate then
        return
    end
    local imgQuality = self.ImgQuality1
    if itemType == XArrangeConfigs.Types.RelinkItem then
        imgQuality = self.ImgQuality
    end
    if not imgQuality then
        return
    end

    local icon = qualityIcon
    if string.IsNilOrEmpty(icon) then
        local displayQuality = self.SyncQuality or quality
        icon = displayQuality and XArrangeConfigs.GeQualityPath(displayQuality)
    end
    if string.IsNilOrEmpty(icon) then
        return
    end
    imgQuality:SetSprite(icon)
    self:SetUiActive(imgQuality, true)
end

function XUiDlcRelinkGridCommon:SetImgClear(isClear)
    self:SetUiActive(self.ImgClear, isClear)
end

function XUiDlcRelinkGridCommon:OnOpenItemDetail(data, hideSkipBtn, rootUiName, lackNum)
    XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", data, hideSkipBtn, rootUiName, lackNum)
end

return XUiDlcRelinkGridCommon
