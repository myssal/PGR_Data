
---@class XUiMainLineBWPhotographPopupPhotoReName : XLuaUi
local XUiMainLineBWPhotographPopupPhotoReName = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWPhotographPopupPhotoReName")

function XUiMainLineBWPhotographPopupPhotoReName:OnAwake()
    self:_RegisterButtonClicks()
end

function XUiMainLineBWPhotographPopupPhotoReName:OnStart(...)
    local photoIndex = self._Control:GetSelectPhotoIndex()
    -- 主线相册 RPC 未回数据时 GetPhotoDatas() 返回 nil；数据空=无选中照片，无从重命名，早退关闭
    local photoDatas = self._Control:GetPhotoDatas()
    local photoData = photoDatas and photoDatas[photoIndex]
    if not photoData then
        self:Close()
        return
    end
    self.InFSigm.text = photoData.Remark
    local num = self._Control:GetAlbumMaxRemarkLength()
    self.InFSigm.characterLimit = num
    if self.TextNum then
        self.TextNum.text = XMVCA.XBigWorldService:GetText("SG_P_RenameLimitText", num)
    end
end

function XUiMainLineBWPhotographPopupPhotoReName:OnBtnCloseClick()
    self:Close()
end

function XUiMainLineBWPhotographPopupPhotoReName:OnBtnNameCancelClick()
    self:Close()
end

function XUiMainLineBWPhotographPopupPhotoReName:OnBtnNameSureClick()
    self._Control:ModifyRemark(self.InFSigm.text, function()
        self:Close()
    end)
end

function XUiMainLineBWPhotographPopupPhotoReName:OnBtnTanchuangCloseClick()
    self:Close()
end

function XUiMainLineBWPhotographPopupPhotoReName:_RegisterButtonClicks()
    --在此处注册按钮事件
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnNameCancel:AddEventListener(handler(self, self.OnBtnNameCancelClick))
    self.BtnNameSure:AddEventListener(handler(self, self.OnBtnNameSureClick))
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnTanchuangCloseClick))
end

return XUiMainLineBWPhotographPopupPhotoReName
