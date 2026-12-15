---@class XBigWorldAlbumControl : XControl
---@field private _Model XBigWorldAlbumModel
local XBigWorldAlbumControl = XClass(XControl, "XBigWorldAlbumControl")

function XBigWorldAlbumControl:OnInit()
    --初始化内部变量
    self._TextureCache = false
    self._SelectPhotoIndex = 0
    self._PrefsAutoSaveKey = XPlayer.Id .. "_PG_AutoSave"
    self._PrefsDefaultFirstPersonKey = XPlayer.Id .. "_PG_DefaultFirstPerson"
end

function XBigWorldAlbumControl:AddAgencyEvent()
    --control在生命周期启动的时候需要对Agency及对外的Agency进行注册
end

function XBigWorldAlbumControl:RemoveAgencyEvent()

end

function XBigWorldAlbumControl:OnRelease()
    -- XLog.Error("这里执行Control的释放")
    self:RemoveTextureCache()
end

function XBigWorldAlbumControl:RemoveTextureCache()
    if self._TextureCache then
        CS.UnityEngine.Object.DestroyImmediate(self._TextureCache)
        self._TextureCache = false
    end
end

function XBigWorldAlbumControl:CaptureTextureNow(callback)
    CS.XScreenCapture.ScreenCaptureWithCallBack(XMVCA.XBigWorldGamePlay:GetCamera(), function(tex)
        self:RemoveTextureCache()
        self._TextureCache = tex
        if callback then callback(tex) end
    end)
end

function XBigWorldAlbumControl:CaptureTexture(...)
    --拍照结果弹窗按当前世界归属路由 UI 名(空花旧名/主线迁移名), prefab 差异走 Ui.tab
    local uiName
    if XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType() == XEnumConst.BWDataBelong.MainLine then
        uiName = "UiMainLineBWPhotographPopupPhoto"
    else
        uiName = "UiBigWorldPhotographPopupPhoto"
    end
    XMVCA.XBigWorldUI:Open(uiName, ...)
end

function XBigWorldAlbumControl:GetCaptureTexture()
    return self._TextureCache
end

function XBigWorldAlbumControl:SetRecordData(data)
    self._RecordDataCache = data
end

function XBigWorldAlbumControl:GetRecordData()
    return self._RecordDataCache
end

function XBigWorldAlbumControl:GetPhotoTexture(photoData, isSmall)
    if not photoData then return end
    return XMVCA.XBigWorldAlbum:GetPhotoTexture(photoData, isSmall)
end

--region 协议

-- 大世界相册删除相片请求
function XBigWorldAlbumControl:BigWorldAlbumDeletePhotoRequest(PhotoIds, cb)
    --发起时锁定归属：回包清理缓存与数据都按该归属处理，请求期间切世界不受影响
    local belongType = XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
    local rpc = XMVCA.XBigWorldAlbum:GetAlbumRpc(belongType)
    XNetwork.Call(
        rpc.DeletePhotoRequest,
        { PhotoIds = PhotoIds, },
        function(res)
            if res.Code ~= XCode.Success then
                XUiManager.TipCode(res.Code)
                return
            end
            local photoDatas = self._Model:GetPhotoDatasByBelong(belongType) or {}
            local cacheIdList = {}
            for i = 1, #PhotoIds do
                for j = 1, #photoDatas do
                    if photoDatas[j].Id == PhotoIds[i] then
                        table.insert(cacheIdList, XMVCA.XBigWorldAlbum:GetPhotoCacheId(photoDatas[j], belongType))
                        break
                    end
                end
            end
            CS.XTool.ClearPhotoImageByIds(XPlayer.Id, cacheIdList)
            self._Model:DeletePhotoDatasByBelong(PhotoIds, belongType)
            -- 刷新数据
            if cb then cb() end
        end
   )
end

-- 大世界相册更新相片请求
function XBigWorldAlbumControl:BigWorldAlbumUpdatePhotoRequest(PhotoId, Remark, cb)
    --发起时锁定归属：回包写备注按该归属选桶，请求期间切世界不受影响
    local belongType = XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
    local rpc = XMVCA.XBigWorldAlbum:GetAlbumRpc(belongType)
    XNetwork.Call(
        rpc.UpdatePhotoRequest,
        { PhotoId = PhotoId, Remark = Remark, },
        function(res)
            if res.Code ~= XCode.Success then
                XUiManager.TipCode(res.Code)
                return
            end
            XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("SG_P_SaveSucess"))
            self._Model:UpdatePhotoDatasByBelong(PhotoId, Remark, belongType)
            -- 刷新数据
            if cb then cb() end
        end
   )
end

--endregion

function XBigWorldAlbumControl:GetPhotoDatas()
    return self._Model:GetPhotoDatas()
end

function XBigWorldAlbumControl:GetPhotoCurrentNum()
    local photoDatas = self._Model:GetPhotoDatas()
    if not photoDatas then return 0 end
    return #photoDatas
end

function XBigWorldAlbumControl:GetPhotoMaxNum()
    return XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetInt("AlbumCapacity")
end

function XBigWorldAlbumControl:IsPhotoFull()
    return self:GetPhotoCurrentNum() >= self:GetPhotoMaxNum()
end

function XBigWorldAlbumControl:GetCameraMoveSpeed()
    return XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetFloat("AlbumCameraMoveSpeed")
end

function XBigWorldAlbumControl:GetAlbumMaxRemarkLength()
    return XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetInt("AlbumMaxRemarkLength")
end

function XBigWorldAlbumControl:SetSelectPhotoIndex(photoIndex)
    self._SelectPhotoIndex = photoIndex
end

function XBigWorldAlbumControl:GetSelectPhotoIndex()
    return self._SelectPhotoIndex
end

function XBigWorldAlbumControl:DeletePhoto(PhotoIds, cb)
    if #PhotoIds <= 0 then
        XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("SG_P_DeleteEmptyTips"))
        return
    end
    local confirmData = XMVCA.XBigWorldCommon:GetPopupConfirmData()
    confirmData:InitInfo(nil, XMVCA.XBigWorldService:GetText("SG_P_RemoveTips"))
    confirmData:InitToggleActive(false)
    confirmData:InitSureClick(nil, function()
        self:BigWorldAlbumDeletePhotoRequest(PhotoIds, cb)
    end)
    XMVCA.XBigWorldUI:OpenConfirmPopup(confirmData)
end

function XBigWorldAlbumControl:GetAutoSave()
    local isAuto = XSaveTool.GetData(self._PrefsAutoSaveKey)
    if isAuto == nil then return false end
    return isAuto == 1
end

function XBigWorldAlbumControl:SetAutoSave(isSave)
    XSaveTool.SaveData(self._PrefsAutoSaveKey, isSave and 1 or 0)
end

function XBigWorldAlbumControl:GetDefaultFirstPerson()
    local isAuto = XSaveTool.GetData(self._PrefsDefaultFirstPersonKey)
    if isAuto == nil then return false end
    return isAuto == 1
end

function XBigWorldAlbumControl:SetDefaultFirstPerson(isFirstPerson)
    XSaveTool.SaveData(self._PrefsDefaultFirstPersonKey, isFirstPerson and 1 or 0)
end

function XBigWorldAlbumControl:ModifySelectPhotoIndex(index)
    -- 相册数据未拉取（nil）时安全返回：不抛错不改选中索引（空花/主线共用，数据非空时行为不变）
    local photoDatas = self._Model:GetPhotoDatas()
    if not photoDatas then return end
    self._SelectPhotoIndex = self._SelectPhotoIndex + index
    if self._SelectPhotoIndex > #photoDatas then
        self._SelectPhotoIndex = 1
    elseif self._SelectPhotoIndex < 1 then
        self._SelectPhotoIndex = #photoDatas
    end
end

function XBigWorldAlbumControl:ModifyRemark(newName, cb)
    if string.IsNilOrEmpty(newName) then
        XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("SG_P_RenameEmpty"))
        return
    end
    local photoIndex = self:GetSelectPhotoIndex()
    -- 相册数据为空/无选中照片时无从重命名，安全早退
    local photoDatas = self:GetPhotoDatas()
    local photoData = photoDatas and photoDatas[photoIndex]
    if not photoData then return end
    self:BigWorldAlbumUpdatePhotoRequest(photoData.Id, newName, cb)
end

function XBigWorldAlbumControl:GetParamConfigById(envId)
    return self._Model:GetParamConfigById(envId)
end

function XBigWorldAlbumControl:GetFiltersConfig()
    return self._Model:GetFiltersConfig()
end

function XBigWorldAlbumControl:GetCharacterActionsConfig(characterId)
    return self._Model:GetCharacterActionsConfig(characterId)
end

function XBigWorldAlbumControl:ReadUnlock(unlockId, subId, isNew)
    self._Model:ReadUnlock(unlockId, subId, isNew)
end

function XBigWorldAlbumControl:IsShowRedDotContent(unlockId, subId)
    return self._Model:IsShowRedDotContent(unlockId, subId)
end

return XBigWorldAlbumControl