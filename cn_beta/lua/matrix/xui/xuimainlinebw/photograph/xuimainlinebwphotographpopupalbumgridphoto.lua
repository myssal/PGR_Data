local XUiGridBWItem = require("XUi/XUiBigWorld/XCommon/Grid/XUiGridBWItem")

---@class XUiMainLineBWPhotographPopupAlbumGridPhoto : XUiNode
local XUiMainLineBWPhotographPopupAlbumGridPhoto = XClass(XUiNode, "XUiMainLineBWPhotographPopupAlbumGridPhoto")

function XUiMainLineBWPhotographPopupAlbumGridPhoto:Ctor()
    self.GridPhoto:AddEventListener(handler(self, self.OnGridPhotoClick))
    self._defaultSize = self.ImgPhoto.transform.sizeDelta
    self._sizeAspectRatio = self._defaultSize.x / self._defaultSize.y
end

function XUiMainLineBWPhotographPopupAlbumGridPhoto:OnDestroy()
    self:_DestroyTexCache()
end

function XUiMainLineBWPhotographPopupAlbumGridPhoto:_DestroyTexCache()
    if self._photoTexCache then
        CS.UnityEngine.Object.DestroyImmediate(self._photoTexCache)
        self._photoTexCache = false
    end
end

function XUiMainLineBWPhotographPopupAlbumGridPhoto:OnGridPhotoClick()
    if self.Parent.OnPhotoClick then self.Parent:OnPhotoClick(self._photoIndex) end
end

function XUiMainLineBWPhotographPopupAlbumGridPhoto:SetSelected(isSelected)
    self.Select.gameObject:SetActive(isSelected)
end

function XUiMainLineBWPhotographPopupAlbumGridPhoto:ResetData(data, i)
    self._photoIndex = i
    self:_DestroyTexCache()
    self._photoTexCache = self._Control:GetPhotoTexture(data, true)
    if self._photoTexCache then
        self.ImgPhoto.texture = self._photoTexCache
        self.ImgPhoto.gameObject:SetActive(true)

        local textureAspectRatio = self._photoTexCache.width / self._photoTexCache.height
        if textureAspectRatio > self._sizeAspectRatio then
            self.ImgPhoto.transform.sizeDelta = CS.UnityEngine.Vector2(self._photoTexCache.width, self._photoTexCache.height) * (self._defaultSize.y / self._photoTexCache.height)
        else
            self.ImgPhoto.transform.sizeDelta = CS.UnityEngine.Vector2(self._photoTexCache.width, self._photoTexCache.height) * (self._defaultSize.x / self._photoTexCache.width)
        end
    else
        self.ImgPhoto.gameObject:SetActive(false)
    end
    self:SetSelected(self.Parent:IsSelectedByPhotoIndex(i))
end

return XUiMainLineBWPhotographPopupAlbumGridPhoto
