---@class XBigWorldAlbumAgency : XAgency
---@field private _Model XBigWorldAlbumModel
local XBigWorldAlbumAgency = XClass(XAgency, "XBigWorldAlbumAgency")

--相册RPC按数据归属路由：1空花(空花协议) 2主线(DLC主线协议)，服务端两侧相册数据独立存储
local AlbumRpcByBelong = {
    [XEnumConst.BWDataBelong.BigWorld] = {
        DataRequest = "BigWorldSkyGardenAlbumDataRequest",
        AddPhotoRequest = "BigWorldSkyGardenAlbumAddPhotoRequest",
        DeletePhotoRequest = "BigWorldSkyGardenAlbumDeletePhotoRequest",
        UpdatePhotoRequest = "BigWorldSkyGardenAlbumUpdatePhotoRequest",
    },
    [XEnumConst.BWDataBelong.MainLine] = {
        DataRequest = "BigWorldMainlineAlbumDataRequest",
        AddPhotoRequest = "BigWorldMainlineAlbumAddPhotoRequest",
        DeletePhotoRequest = "BigWorldMainlineAlbumDeletePhotoRequest",
        UpdatePhotoRequest = "BigWorldMainlineAlbumUpdatePhotoRequest",
    },
}

--主线照片本地缓存键偏移：两个相册的 PhotoIdSequence 独立自增，本地缓存以 md5(id) 为键会互相覆盖，
--主线统一加偏移隔离；空花沿用历史裸 id 兼容存量本地缓存。服务端 PhotoIdSequence 受相册容量约束
--实际不可达 1e8，空花裸 id 与该偏移区间无交集。
local MainLinePhotoCacheIdOffset = 200000000

function XBigWorldAlbumAgency:OnInit()
    --初始化一些变量
end

function XBigWorldAlbumAgency:InitRpc()
    --实现服务器事件注册
    --XRpc.XXX
    self:AddRpc("NotifyBigWorldPhotographDataUpdate", handler(self, self.NotifyBigWorldPhotographDataUpdate))
    self:AddRpc("NotifyBigWorldAlbumPhotoDataUpdate", handler(self, self.NotifyBigWorldAlbumPhotoDataUpdate))
    self:AddRpc("NotifyBigWorldAlbumUpdate", handler(self, self.NotifyBigWorldAlbumUpdate))
end

---协议 UniverseType(0 None/1 SkyGarden/2 Mainline) 转 BWDataBelong 归属，None/异常归 0。
---@param universeType number
---@return number
local function UniverseTypeToBelong(universeType)
    if universeType == XEnumConst.BWDataBelong.BigWorld or universeType == XEnumConst.BWDataBelong.MainLine then
        return universeType
    end
    return XEnumConst.BWDataBelong.Unlimited
end

function XBigWorldAlbumAgency:NotifyBigWorldPhotographDataUpdate(data)
    self._Model:UpdateBigWorldPhotographData(data.BigWorldPhotographData)
end

function XBigWorldAlbumAgency:NotifyBigWorldAlbumPhotoDataUpdate(data)
    self._Model:UpdatePhotoData(data.PhotoData, UniverseTypeToBelong(data.UniverseType))
end

function XBigWorldAlbumAgency:NotifyBigWorldAlbumUpdate(data)
    local belongType = UniverseTypeToBelong(data.UniverseType)
    self._Model:SetPhotoDatas(data.AlbumData.PhotoDatas, belongType)
    self._Model:SetTaskPhotoDatas(data.AlbumData.TaskHidePhotoData, belongType)
end

function XBigWorldAlbumAgency:InitEvent()
    --实现跨Agency事件注册
    --self:AddAgencyEvent()
end

----------public start----------

--region X3C定义
---return CurScaleRange : float
function XBigWorldAlbumAgency:X3CCameraPhotographEnter(photographArgs, detectionNpcPlaceIdList, detectionSceneObjectPlaceIdList, playerNpcAnimationDict, levelNpcAnimationDict, photoFilterId, photoAllFiltersId)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_ENTER_MODE, {
        PhotographArgs = photographArgs,
        DetectionNpcPlaceIdList = detectionNpcPlaceIdList,
        DetectionSceneObjectPlaceIdList = detectionSceneObjectPlaceIdList,
        PlayerNpcAnimationDict = playerNpcAnimationDict,
        LevelNpcAnimationDict = levelNpcAnimationDict,
        PhotoFilterId = photoFilterId,
        PhotoAllFiltersId = photoAllFiltersId,
    })
end

function XBigWorldAlbumAgency:X3CChangeFilter(filterId, photoFilterId)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_FILTER_CHANGED, {
        FilterId = filterId,
        PhotoFilterId = photoFilterId,
    })
end

-- 改变视角
function XBigWorldAlbumAgency:X3CChangePerspective(isThirdPerson)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_CHANGE_PERSPECTIVE, {
        IsThirdPerson = isThirdPerson or false,
    })
end

function XBigWorldAlbumAgency:X3CPlayAnimation(animationName)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_PLAY_ANIMATION, {
        AnimationName = animationName
    })
end

function XBigWorldAlbumAgency:X3CCameraPhotographExit()
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_EXIT_MODE)
end

function XBigWorldAlbumAgency:X3CCameraPhotographSetOffset(X, Y)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_SET_OFFSET, {
        X = X,
        Y = Y,
    })
end

function XBigWorldAlbumAgency:X3CCameraPhotographSetScale(Scale)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_SET_SCALE, {
        Scale = Scale,
    })
end

function XBigWorldAlbumAgency:X3CCameraPhotographSetCharRot(RotationValue)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_SET_CHARACTER_ROTATION, {
        RotationValue = RotationValue,
    })
end

function XBigWorldAlbumAgency:X3CCameraPhotographLookAtCam(IsLookAtCamera)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_LOOK_AT_CAMERA, {
        IsLookAtCamera = IsLookAtCamera,
    })
end

function XBigWorldAlbumAgency:X3CCameraPhotographReset()
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_RESET, {})
end

function XBigWorldAlbumAgency:X3CCameraPhotographSetDof(apply, blurSize)
    return XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_SET_DOF, {
        Apply = apply,
        BlurSize = blurSize,
    })
end

-- fake值
function XBigWorldAlbumAgency:IsFakeOn()
    return self._fakeOn or false
end

function XBigWorldAlbumAgency:SetFakeOn(isOn, isInit)
    if self._fakeOn == isOn then return end
    self._fakeOn = isOn
    if not isInit then
        self:X3CCameraPhotographSetDof(self._fakeOn, self._fakeValue)
    end
end

function XBigWorldAlbumAgency:GetFakeValue()
    return self._fakeValue or 0.5
end

function XBigWorldAlbumAgency:SetFakeValue(value, isInit)
    if self._fakeValue == value then return end
    self._fakeValue = value
    if not isInit then
        self:X3CCameraPhotographSetDof(self._fakeOn, self._fakeValue)
    end
end

function XBigWorldAlbumAgency:NotifyCurScaleRange(data)
    if self._NotifyCurScaleRangeCallback then
        self._NotifyCurScaleRangeCallback(data.CurScaleRange)
    end
end

function XBigWorldAlbumAgency:SetNotifyCurScaleRangeCallback(cb)
    self._NotifyCurScaleRangeCallback = cb
end

function XBigWorldAlbumAgency:NotifyActorChange(data)
    if self._NotifyActorChangeCallback then
        self._NotifyActorChangeCallback(data.DetectedActorIdsDic, data.HasDetectedAllQuestObjTarget, data.DetectedQuestObjectiveDic)
    end
end

function XBigWorldAlbumAgency:SetNotifyActorChangeCallback(cb)
    self._NotifyActorChangeCallback = cb
end

function XBigWorldAlbumAgency:OpenPhotoGraphUi(data)
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenPhoto(not data.DontUseSequentialJob, data)
end

function XBigWorldAlbumAgency:TakePhotoSilent(data)
    local cameraGo = CS.UnityEngine.GameObject("SilentCamera")
    local camera = cameraGo:AddComponent(typeof(CS.UnityEngine.Camera))
    camera.transform.position = data.ShotPos or Vector3.zero
    camera.transform.eulerAngles = data.ShotRot or Vector3.zero
    camera.fieldOfView = data.Fov or 45
    camera.farClipPlane = 1500
    CS.UnityEngine.Rendering.Universal.UniversalRenderPipeline.SetupDeferredCamera(camera, true, false)
    local ratio = 0.68
    local width = math.floor(CS.UnityEngine.Screen.width * ratio)
    local height = math.floor(CS.UnityEngine.Screen.height * ratio)
    -- XLog.Debug("TakePhotoSilent:", width, height, CS.UnityEngine.Screen.width, CS.UnityEngine.Screen.height)
    if width <= 0 then
        width = 1280
    end
    if height <= 0 then
        height = 720
    end
    local rt = CS.XRenderTextureManager.GetTemporary(width, height, 0, CS.UnityEngine.RenderTextureFormat.Default, CS.UnityEngine.RenderTextureReadWrite.Default, false)
    camera.targetTexture = rt
    XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_TEMPORARY_SET_FIRST_PERSON_PART_ENABLE, { Enable = true, })
    
    XScheduleManager.ScheduleOnce(function()
        cameraGo:SetActive(false)
        -- camera:Render()
        camera:RenderInCameraRenderingProcess()

        CS.UnityEngine.RenderTexture.active = rt
        local tex = XTool.GenTexture2DReleaseManually(width, height, CS.UnityEngine.TextureFormat.RGBA32, false)
        tex:ReadPixels(CS.UnityEngine.Rect(0, 0, width, height), 0, 0)
        tex:Apply()
        CS.UnityEngine.RenderTexture.active = nil

        --回包异常也必须走资源释放，抽公共路径防止泄漏临时相机/RT/纹理
        local function releaseResources()
            XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_TEMPORARY_SET_FIRST_PERSON_PART_ENABLE, { Enable = false, })
            CS.XRenderTextureManager.ReleaseTemporary(rt)
            CS.UnityEngine.Object.DestroyImmediate(tex)
            CS.UnityEngine.Object.DestroyImmediate(cameraGo)
        end

        self:BigWorldAlbumAddPhotoRequest(true, data.ShotId, function(photoData, belongType)
            if not photoData then
                --服务端成功回包却缺 PhotoData 属异常数据，跳过缓存但通知战斗侧与释放照常执行
                XLog.Error("XBigWorldAlbumAgency:TakePhotoSilent 加照回包缺少 PhotoData")
                releaseResources()
                return
            end
            local photoId = photoData.Id or 0

            local descaleTimes = 6
            --缓存键必须与 AddPhotoRequest 发起时锁定的归属一致（回调透传），
            --不能用回调时的当前世界：静默拍照跨帧/网络往返期间切世界会写错桶的键位
            self:CacheTexture(tex, math.floor(width / descaleTimes), math.floor(height / descaleTimes), self:GetPhotoCacheId(photoData, belongType), photoData.CheckSalt or 0)

            XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAMERA_PHOTOGRAPH_PHOTO_UPLOADED, {
                PhotoId = photoId,
                ShotId = data.ShotId or 0,
            })

            releaseResources()
        end, function()
            releaseResources()
        end)
    end, 120)

    -- data.ShotId
    -- data.ShotPos
    -- data.ShotRot
    -- data.Fov
end

--endregion

---按归属取相册 RPC 名称表（供 Control 侧删除/改名等请求路由）。
---@param belongType number
---@return table
function XBigWorldAlbumAgency:GetAlbumRpc(belongType)
    return AlbumRpcByBelong[belongType]
end

-- 获取相册数据
function XBigWorldAlbumAgency:InitPhotoDatas(cb)
    local functionId = XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetBelongFunctionId(XMVCA.XBigWorldFunction.FunctionId.BigWorldAlbum)
    if not XMVCA.XBigWorldFunction:CheckFunctionOpen(functionId) then
        return
    end
    local datas = self._Model:GetPhotoDatas()
    if datas then
        if cb then cb(datas) end
        return
    end
    local belongType = XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
    local rpc = AlbumRpcByBelong[belongType]
    if not rpc then
        XLog.Error("XBigWorldAlbumAgency:InitPhotoDatas 未支持的相册归属: " .. tostring(belongType))
        return
    end
    XNetwork.Call(
        rpc.DataRequest,
        nil,
        function(res)
            if res.Code ~= XCode.Success then
                XUiManager.TipCode(res.Code)
                return
            end
            self._Model:SetPhotoDatas(res.PhotoDatas, belongType)
            self._Model:SetTaskPhotoDatas(res.TaskPhotoData, belongType)
            -- 本地图片无下载通道，删除即永久丢失：全量清理只在两个归属相册本会话都已拉取
            -- （保留集完整）时执行，且保留集覆盖两个相册的照片，避免误删另一相册的本地图片
            if self._Model:IsAllAlbumBucketFetched() then
                local photoIdList = {}
                local photoDatas = self._Model:GetAllLoadedPhotoDatas()
                for i = 1, #photoDatas do
                    photoIdList[i] = self:GetPhotoCacheId(photoDatas[i], photoDatas[i].BelongType)
                end
                CS.XTool.CheckClearPhotoImageByIds(XPlayer.Id, photoIdList)
            end
            -- 刷新数据：回包数据已按发起时归属 belongType 入桶，回调里也必须从同一桶取，
            -- 不能经 GetPhotoDatas() 走当前世界（请求期间切世界会取到另一相册或 nil）
            if cb then cb(self._Model:GetPhotoDatasByBelong(belongType)) end
        end
    )
end

---两个相册的 PhotoIdSequence 独立自增，本地图片缓存以 md5(id) 为键会互相覆盖；
---主线加 MainLinePhotoCacheIdOffset 偏移防撞，空花沿用历史裸 id 兼容存量本地缓存。
---@param photoData table
---@param belongType number|nil 缺省取当前世界归属
---@return number
function XBigWorldAlbumAgency:GetPhotoCacheId(photoData, belongType)
    belongType = belongType or XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
    if belongType == XEnumConst.BWDataBelong.MainLine then
        return MainLinePhotoCacheIdOffset + (photoData and photoData.Id or 0)
    end
    return photoData and photoData.Id or 0
end

-- 大世界相册增加相片请求
function XBigWorldAlbumAgency:BigWorldAlbumAddPhotoRequest(isHide, uniqueId, cb, failCb)
    if isHide == nil then
        isHide = true
    end
    -- 策划决定不配置Id时，不上传保存
    if isHide and (not uniqueId or uniqueId <= 0) then
        if failCb then failCb() end
        return
    end
    local belongType = XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
    local rpc = AlbumRpcByBelong[belongType]
    if not rpc then
        XLog.Error("XBigWorldAlbumAgency:BigWorldAlbumAddPhotoRequest 未支持的相册归属: " .. tostring(belongType))
        if failCb then failCb() end
        return
    end
    XNetwork.Call(
        rpc.AddPhotoRequest,
        {
            IsTaskHidePhoto = isHide,
            PhotoRefId = uniqueId or 0,
        },
        function(res)
            if res.Code ~= XCode.Success then
                XUiManager.TipCode(res.Code)
                if failCb then failCb() end
                return
            end
            if not res.PhotoData then
                --成功回包缺 PhotoData 属异常数据：跳过入桶但透传归属，让调用方兜底释放资源
                XLog.Error("XBigWorldAlbumAgency:BigWorldAlbumAddPhotoRequest 回包缺少 PhotoData")
                if cb then cb(nil, belongType) end
                return
            end
            if not isHide then
                XUiManager.TipMsgEnqueue(XMVCA.XBigWorldService:GetText("SG_P_UploadSucess"))
            end
            if isHide then
                self._Model:AddTaskPhotoData(res.PhotoData, belongType)
            else
                self._Model:AddPhotoData(res.PhotoData, belongType)
            end
            -- 刷新数据
            if cb then cb(res.PhotoData, belongType) end
        end
   )
end

function XBigWorldAlbumAgency:UploadTakeTexture(isPhotograph, isHide, uniqueId, texture, cb, failCb, width, height)
    local function onPhotoAdded(photoData, addedBelongType)
        if not photoData then
            if cb then cb(nil) end
            return
        end
        --缓存键按请求发起时归属（addedBelongType 透传），与照片入桶归属保持一致
        self:CacheTexture(texture, width, height, self:GetPhotoCacheId(photoData, addedBelongType), photoData.CheckSalt or 0)
        if cb then cb(photoData) end
    end
    self:BigWorldAlbumAddPhotoRequest(isHide, uniqueId, onPhotoAdded, failCb)
    if isPhotograph then
        self:BigWorldAlbumAddPhotoRequest(false, uniqueId, onPhotoAdded, failCb)
    end
end

function XBigWorldAlbumAgency:CacheTexture(texture, width, height, photoDataId, photoDataSalt)
    CS.XTool.SavePhotoImage(XPlayer.Id, photoDataId or 0, photoDataSalt or 0, texture)
    local smallTexture = CS.XTool.ResizeTexture(width or 308, height or 174, texture)
    CS.XTool.SavePhotoImage(XPlayer.Id, photoDataId or 0, photoDataSalt or 0, smallTexture, true)
    CS.UnityEngine.Object.DestroyImmediate(smallTexture)
end

function XBigWorldAlbumAgency:UpdateBigWorldPhotographData(bigWorldPhotographData, isInit)
    self._Model:UpdateBigWorldPhotographData(bigWorldPhotographData, isInit)
end

function XBigWorldAlbumAgency:GetPhotoDatas()
    return self._Model:GetPhotoDatas()
end

function XBigWorldAlbumAgency:GetPhotoTexture(photoData, isSmall)
    if not photoData then return end
    -- 相册数据分桶后 photoData 可能来自另一归属的桶（如短信跨桶取图），按桶标记解析缓存键
    local cacheId = self:ResolvePhotoCacheId(photoData)
    return CS.XTool.GetPhotoImage(XPlayer.Id, cacheId, photoData.CheckSalt, isSmall or false)
end

---按 photoData 的归属标记合成缓存 id（空花裸 id/主线 2e8 前缀），未标记时按当前世界归属。
---@param photoData table
---@return number
function XBigWorldAlbumAgency:ResolvePhotoCacheId(photoData)
    return self:GetPhotoCacheId(photoData, photoData.BelongType)
end

function XBigWorldAlbumAgency:GetPhotoTextureByMessageRefId(msgRefId, isSmall)
    local photoData, belongType = self._Model:GetPhotoDataByMessageRefId(msgRefId)
    if not photoData then
        photoData, belongType = self._Model:GetTaskPhotoDataByMessageRefId(msgRefId)
    end
    if not photoData then return end
    local cacheId = self:GetPhotoCacheId(photoData, belongType)
    return CS.XTool.GetPhotoImage(XPlayer.Id, cacheId, photoData.CheckSalt, isSmall or false)
end

function XBigWorldAlbumAgency:GetAnimationConfigById(id)
    return self._Model:GetAnimationConfigById(id)
end

function XBigWorldAlbumAgency:GetFilterConfigById(id)
    return self._Model:GetFilterConfigById(id)
end

function XBigWorldAlbumAgency:GeAnimParams(templateId)
    local t = self._Model:GetAnimationConfigById(templateId)
    return {
        RewardType = XRewardManager.XRewardType.Anim,
        TemplateId = templateId,
        Icon = t.SmallIcon,
        -- Quality = 1,
        Name = t.Name,
        WorldDesc = t.WorldDesc,
        Description = t.Desc
    }
end

function XBigWorldAlbumAgency:GetFilterParams(templateId)
    local t = self._Model:GetFilterConfigById(templateId)
    return {
        RewardType = XRewardManager.XRewardType.Filter,
        TemplateId = templateId,
        Icon = t.SmallIcon,
        -- Quality = 1,
        Name = t.Name,
        WorldDesc = t.WorldDesc,
        Description = t.Desc
    }
end


function XBigWorldAlbumAgency:IsUnlockFilterId(_filterId)
    local cfg = self._Model:GetFilterConfigById(_filterId)
    if cfg.ObtainType == 1 then
        for _, conditionId in pairs(cfg.ConditionIds) do
            local isUnlock, desc = XMVCA.XBigWorldService:CheckCondition(conditionId)
            if not isUnlock then
                return isUnlock, desc
            end
        end
        return true
    end

    if cfg.ObtainType == 0 then
        local unlockedFilters = self._Model:GetUnlockedCameraFilters()
        if not unlockedFilters then return false, cfg.LockDesc end
        for _, filterId in pairs(unlockedFilters) do
            if filterId == _filterId then
                return true
            end
        end
        return false, cfg.LockDesc
    end
    return true
end

function XBigWorldAlbumAgency:IsUnlockCharacterActionId(_actionId)
    local cfg = self._Model:GetAnimationConfigById(_actionId)
    if cfg.ObtainType == 1 then
        for _, conditionId in pairs(cfg.ConditionIds) do
            local isUnlock, desc = XMVCA.XBigWorldService:CheckCondition(conditionId)
            if not isUnlock then
                return isUnlock, desc
            end
        end
        return true
    end

    if cfg.ObtainType == 0 then
        local unlockedCharacterActions = self._Model:GetUnlockedCharacterActions()
        if not unlockedCharacterActions then return false, cfg.LockDesc end
        for _, actionId in pairs(unlockedCharacterActions) do
            if actionId == _actionId then
                return true
            end
        end
        return false, cfg.LockDesc
    end
    return true
end

----------public end----------

--region 滤镜/动作归属过滤

---白名单语义：只有 BelongType 显式为 1(仅空花)/2(仅主线) 才限制，留空/异常值一律放行。
---@param belongType number
---@return boolean
function XBigWorldAlbumAgency:CheckBelongCanViewInCurrentWorld(belongType)
    if belongType == XEnumConst.BWDataBelong.BigWorld or belongType == XEnumConst.BWDataBelong.MainLine then
        return belongType == XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
    end
    return true
end

---滤镜在当前世界是否可见（表 BelongType 字段过滤）。
---@param filterId number
---@return boolean
function XBigWorldAlbumAgency:CheckFilterCanViewInCurrentWorld(filterId)
    return self:CheckBelongCanViewInCurrentWorld(self._Model:GetFilterBelongTypeById(filterId))
end

---动作在当前世界是否可见（表 BelongType 字段过滤）。
---@param actionId number
---@return boolean
function XBigWorldAlbumAgency:CheckActionCanViewInCurrentWorld(actionId)
    return self:CheckBelongCanViewInCurrentWorld(self._Model:GetActionBelongTypeById(actionId))
end

--endregion 滤镜/动作归属过滤

----------private start----------


----------private end----------

return XBigWorldAlbumAgency