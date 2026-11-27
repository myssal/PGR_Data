-- ======== AUTO FIELDS BEGIN ========
---@class XUiMainLineBWPanelDefenderHp : XUiNode
---@field ImgIcon UnityEngine.UI.RawImage
---@field TxtPercentage UnityEngine.UI.Text
---@field TxtTitle UnityEngine.UI.Text
---@field SliderDefenderHp UnityEngine.UI.Slider
-- ======== AUTO FIELDS END ========
local XUiMainLineBWPanelDefenderHp = XClass(XUiNode, "XUiMainLineBWPanelDefenderHp")

local DefaultPercentFormat = "{0}%"

--与C# EBtTrackUIDisplayType对齐，当前仅进度条
local DisplayType = {
    ProgressBar = 1,
}

---刷新附加显示条目。
---@param entry TrackUIDisplayEntry
---@return boolean 是否已按支持的类型刷新
function XUiMainLineBWPanelDefenderHp:Refresh(entry)
    if not entry or entry.DisplayType ~= DisplayType.ProgressBar then
        return false
    end
    self:_RefreshIcon(entry.DisplayType)
    self.TxtTitle.text = entry.Description or ""
    local curProgress = entry.CurProgress or 0
    local maxProgress = entry.MaxProgress or 0
    local ratio = 0
    if maxProgress > 0 then
        ratio = curProgress / maxProgress
        if ratio < 0 then
            ratio = 0
        elseif ratio > 1 then
            ratio = 1
        end
    end
    self.SliderDefenderHp.value = ratio
    self.TxtPercentage.text = self:_FormatPercent(math.floor(ratio * 100))
    return true
end

---按展示类型取图标路径；配置缺失时保留prefab默认图。
---@param displayType number
function XUiMainLineBWPanelDefenderHp:_RefreshIcon(displayType)
    if not displayType then
        return
    end
    local iconPath = XMVCA.XMainLineBW:GetClientConfig("TrackUIDisplayIcon", displayType, "", true)
    if string.IsNilOrEmpty(iconPath) then
        return
    end
    self.ImgIcon:SetRawImage(iconPath)
end

---百分比文本走主线大世界专属配置；缺配置时退回默认格式。
---@param percent number
---@return string
function XUiMainLineBWPanelDefenderHp:_FormatPercent(percent)
    local format = XMVCA.XMainLineBW:GetClientConfig("TrackUIDisplayPercentText", 1, DefaultPercentFormat, true)
    if string.IsNilOrEmpty(format) then
        format = DefaultPercentFormat
    end
    
    return XUiHelper.FormatTextEx(format, percent)
end

return XUiMainLineBWPanelDefenderHp
