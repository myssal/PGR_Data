---@class XUiGridDownloadChapter : XUiNode
local XUiGridDownloadChapter = XClass(XUiNode, "XUiGridDownloadChapter")

function XUiGridDownloadChapter:Refresh(data)
    if not data then
        return
    end

    self.Data = data
    self.TxtName.text = data.Name or ""
    local number = data.ExtraName or ""
    if data.FunctionType == XFunctionManager.FunctionName.ShortStory
        or data.FunctionType == XFunctionManager.FunctionName.ExtralChapter then
        -- 下载器小格只显示序号，去掉ER/EX前缀并保留前导0。
        number = string.gsub(number, "^%a+", "")
    end
    self.TxtNumber.text = number

    if not string.IsNilOrEmpty(data.Icon) then
        self.RImgChapterBannerProgressMask:SetRawImage(data.Icon)
    end

    self:RefreshTags()
    self:RefreshProgress()
end

function XUiGridDownloadChapter:RefreshTags()
    local data = self.Data
    if not data then
        return
    end

    self.TagSelect.gameObject:SetActiveEx(data.IsSelected)
    self.TagDownloading.gameObject:SetActiveEx(data.IsDownloading and not data.IsDownloaded)
end

function XUiGridDownloadChapter:UpdateSelectState(isSelected)
    if not self.Data then
        return
    end

    self.Data.IsSelected = isSelected
    self.TagSelect.gameObject:SetActiveEx(isSelected)
end

function XUiGridDownloadChapter:RefreshProgress(progress)
    if not self.Data then
        return
    end

    if progress == nil then
        local resItem = XMVCA.XSubPackage:GetResourceItem(self.Data.ResId)
        progress = resItem and resItem:GetProgress() or 0
    end

    progress = math.max(0, math.min(1, progress))
    self.RImgChapterBannerProgressMaskController:SetGrayScale(1 - progress)
    self.TxtDownloadProgress.text = math.floor(progress * 100) .. "%"
end

return XUiGridDownloadChapter
