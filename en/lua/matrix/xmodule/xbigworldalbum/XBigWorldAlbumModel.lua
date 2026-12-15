---@class XBigWorldAlbumModel : XModel
local XBigWorldAlbumModel = XClass(XModel, "XBigWorldAlbumModel")

local TableKey = {
    BigWorldPhotographActions = { CacheType = XConfigUtil.CacheType.Normal, },
    BigWorldPhotographCharacterActions = {},
    BigWorldPhotographFilters = { CacheType = XConfigUtil.CacheType.Normal, },
    BigWorldPhotographParams = {},
    BigWorldPhotographFunctionalUnlock = { CacheType = XConfigUtil.CacheType.Normal, },
    -- BigWorldPhotographParams = { DirPath = XConfigUtil.DirectoryType.Client },
}

function XBigWorldAlbumModel:OnInit()
    --初始化内部变量
    --这里只定义一些基础数据, 请不要一股脑把所有表格在这里进行解析
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Common/Photograph", TableKey)
    self._RedDotKey = XPlayer.Id .. "_PG__RedDot_"
    --相册数据按归属分桶(1空花 2主线)，主线/空花照片互不可见
    self._AlbumBuckets = {}
end

function XBigWorldAlbumModel:ClearPrivate()
    --这里执行内部数据清理
    -- XLog.Error("请对内部数据进行清理")
end

function XBigWorldAlbumModel:ResetAll()
    --这里执行重登数据清理
    -- XLog.Error("重登数据清理")
    self._AlbumBuckets = {}
end

--region 相册数据分桶

---取指定归属的相册数据桶(惰性创建)。
---@param belongType number XEnumConst.BWDataBelong
---@return table
function XBigWorldAlbumModel:_GetAlbumBucket(belongType)
    local bucket = self._AlbumBuckets[belongType]
    if not bucket then
        bucket = {
            PhotoDatas = nil,
            TaskPhotoDatas = nil,
            RefId2Photo = {},
            RefId2TaskPhoto = {},
        }
        self._AlbumBuckets[belongType] = bucket
    end
    return bucket
end

---当前世界的相册归属(1空花 2主线)。
---@return number
function XBigWorldAlbumModel:_GetCurrentBelongType()
    return XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
end

function XBigWorldAlbumModel:SetPhotoDatas(photoDatas, belongType)
    belongType = belongType or self:_GetCurrentBelongType()
    --标记该归属相册本会话已拉取（通知或RPC），供本地缓存全量清理判断保留集是否完整
    self:_GetAlbumBucket(belongType).Fetched = true
    if not XTool.IsTableEmpty(photoDatas) then
        for _, photoData in pairs(photoDatas) do
            self:AddPhotoData(photoData, belongType)
        end
    end
end

function XBigWorldAlbumModel:SetTaskPhotoDatas(photoDatas, belongType)
    belongType = belongType or self:_GetCurrentBelongType()
    self:_GetAlbumBucket(belongType).Fetched = true
    if not XTool.IsTableEmpty(photoDatas) then
        for _, photoData in pairs(photoDatas) do
            self:AddTaskPhotoData(photoData, belongType)
        end
    end
end

function XBigWorldAlbumModel:GetTaskPhotoDataByShotId(shotId)
    local bucket = self._AlbumBuckets[self:_GetCurrentBelongType()]
    local taskPhotoDatas = bucket and bucket.TaskPhotoDatas
    if not taskPhotoDatas then return end
    return taskPhotoDatas[shotId]
end

function XBigWorldAlbumModel:GetPhotoDatas()
    return self:GetPhotoDatasByBelong(self:_GetCurrentBelongType())
end

---按归属取普通相册照片列表（RPC 回调须传发起时归属，避免请求期间切世界取错桶）。
---@param belongType number
---@return table|nil
function XBigWorldAlbumModel:GetPhotoDatasByBelong(belongType)
    local bucket = self._AlbumBuckets[belongType]
    return bucket and bucket.PhotoDatas or nil
end

function XBigWorldAlbumModel:UpdatePhotoData(photoData, belongType)
    belongType = belongType or self:_GetCurrentBelongType()
    photoData.BelongType = belongType
    --通知可能先于全量下发到达（桶未创建），惰性建桶保证 RefId 映射不丢
    local bucket = self:_GetAlbumBucket(belongType)
    if photoData.IsTaskHidePhoto then
        if photoData.PhotoRefId > 0 then
            bucket.RefId2TaskPhoto[photoData.PhotoRefId] = photoData
        end
        if bucket.TaskPhotoDatas then
            for j = 1, #bucket.TaskPhotoDatas do
                if bucket.TaskPhotoDatas[j].Id == photoData.Id then
                    bucket.TaskPhotoDatas[j] = photoData
                    break
                end
            end
        end
        return
    end
    if photoData.PhotoRefId > 0 then
        bucket.RefId2Photo[photoData.PhotoRefId] = photoData
    end
    if bucket.PhotoDatas then
        for j = 1, #bucket.PhotoDatas do
            if bucket.PhotoDatas[j].Id == photoData.Id then
                bucket.PhotoDatas[j] = photoData
                break
            end
        end
    end
end

---按短信引用Id跨桶查普通照片。
---@return table photoData
---@return number belongType 照片归属(1空花 2主线)
function XBigWorldAlbumModel:GetPhotoDataByMessageRefId(messageRefId)
    local belongType = self:_GetCurrentBelongType()
    local otherBelongType = belongType == XEnumConst.BWDataBelong.MainLine and XEnumConst.BWDataBelong.BigWorld or XEnumConst.BWDataBelong.MainLine
    local bucket = self._AlbumBuckets[belongType]
    local photoData = bucket and bucket.RefId2Photo[messageRefId] or nil
    if not photoData then
        bucket = self._AlbumBuckets[otherBelongType]
        photoData = bucket and bucket.RefId2Photo[messageRefId] or nil
        belongType = otherBelongType
    end
    return photoData, belongType
end

---按短信引用Id跨桶查任务照片。
---@return table photoData
---@return number belongType 照片归属(1空花 2主线)
function XBigWorldAlbumModel:GetTaskPhotoDataByMessageRefId(messageRefId)
    local belongType = self:_GetCurrentBelongType()
    local otherBelongType = belongType == XEnumConst.BWDataBelong.MainLine and XEnumConst.BWDataBelong.BigWorld or XEnumConst.BWDataBelong.MainLine
    local bucket = self._AlbumBuckets[belongType]
    local photoData = bucket and bucket.RefId2TaskPhoto[messageRefId] or nil
    if not photoData then
        bucket = self._AlbumBuckets[otherBelongType]
        photoData = bucket and bucket.RefId2TaskPhoto[messageRefId] or nil
        belongType = otherBelongType
    end
    return photoData, belongType
end

function XBigWorldAlbumModel:AddPhotoData(photoData, belongType)
    belongType = belongType or self:_GetCurrentBelongType()
    photoData.BelongType = belongType
    local bucket = self:_GetAlbumBucket(belongType)
    if not bucket.PhotoDatas then bucket.PhotoDatas = {} end
    table.insert(bucket.PhotoDatas, photoData)
    if photoData.PhotoRefId > 0 then
        bucket.RefId2Photo[photoData.PhotoRefId] = photoData
    end
    return photoData
end

function XBigWorldAlbumModel:AddTaskPhotoData(photoData, belongType)
    belongType = belongType or self:_GetCurrentBelongType()
    photoData.BelongType = belongType
    local bucket = self:_GetAlbumBucket(belongType)
    if not bucket.TaskPhotoDatas then bucket.TaskPhotoDatas = {} end
    table.insert(bucket.TaskPhotoDatas, photoData)
    if photoData.PhotoRefId > 0 then
        bucket.RefId2TaskPhoto[photoData.PhotoRefId] = photoData
    end
    return photoData
end

function XBigWorldAlbumModel:DeletePhotoDatas(photoIdList)
    self:DeletePhotoDatasByBelong(photoIdList, self:_GetCurrentBelongType())
end

---按归属删除普通相册照片（删除 RPC 回调须传发起时归属）。
---@param photoIdList number[]
---@param belongType number
function XBigWorldAlbumModel:DeletePhotoDatasByBelong(photoIdList, belongType)
    local bucket = self._AlbumBuckets[belongType]
    if not bucket or not bucket.PhotoDatas then return end
    for i = 1, #photoIdList do
        local id = photoIdList[i]
        for j = 1, #bucket.PhotoDatas do
            if bucket.PhotoDatas[j].Id == id then
                table.remove(bucket.PhotoDatas, j)
                break
            end
        end
    end
end

function XBigWorldAlbumModel:UpdatePhotoDatas(photoId, remake)
    self:UpdatePhotoDatasByBelong(photoId, remake, self:_GetCurrentBelongType())
end

---按归属写照片备注（改名 RPC 回调须传发起时归属，避免请求期间切世界写错桶）。
---@param photoId number
---@param remake string
---@param belongType number
function XBigWorldAlbumModel:UpdatePhotoDatasByBelong(photoId, remake, belongType)
    local bucket = self._AlbumBuckets[belongType]
    if not bucket or not bucket.PhotoDatas then return end
    for j = 1, #bucket.PhotoDatas do
        if bucket.PhotoDatas[j].Id == photoId then
            bucket.PhotoDatas[j].Remark = remake
            break
        end
    end
end

---指定归属相册本会话是否拉取过数据（通知或RPC到达）。
---@param belongType number
---@return boolean
function XBigWorldAlbumModel:IsAlbumBucketFetched(belongType)
    local bucket = self._AlbumBuckets[belongType]
    return bucket ~= nil and bucket.Fetched == true
end

---两个归属相册是否都已拉取：本地缓存做全量清理的保留集完整前提。
---@return boolean
function XBigWorldAlbumModel:IsAllAlbumBucketFetched()
    return self:IsAlbumBucketFetched(XEnumConst.BWDataBelong.BigWorld)
            and self:IsAlbumBucketFetched(XEnumConst.BWDataBelong.MainLine)
end

---取所有已拉取相册的普通+任务照片（带归属标记），供本地缓存清理构造双桶保留集。
---任务照（TaskPhotoDatas）被任务/短信引用且无下载通道，必须一并保留。
---@return table
function XBigWorldAlbumModel:GetAllLoadedPhotoDatas()
    local photoDatas = {}
    local belongTypes = { XEnumConst.BWDataBelong.BigWorld, XEnumConst.BWDataBelong.MainLine }
    for i = 1, #belongTypes do
        local bucket = self._AlbumBuckets[belongTypes[i]]
        if bucket and bucket.Fetched then
            if bucket.PhotoDatas then
                for j = 1, #bucket.PhotoDatas do
                    photoDatas[#photoDatas + 1] = bucket.PhotoDatas[j]
                end
            end
            if bucket.TaskPhotoDatas then
                for j = 1, #bucket.TaskPhotoDatas do
                    photoDatas[#photoDatas + 1] = bucket.TaskPhotoDatas[j]
                end
            end
        end
    end
    return photoDatas
end

--endregion 相册数据分桶

function XBigWorldAlbumModel:GetParamConfigById(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldPhotographParams, id)
end

function XBigWorldAlbumModel:GetAnimationConfigById(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldPhotographActions, id)
end

function XBigWorldAlbumModel:GetFilterConfigById(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldPhotographFilters, id)
end

function XBigWorldAlbumModel:GetUnlockConfigById(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldPhotographFunctionalUnlock, id)
end

function XBigWorldAlbumModel:GetFiltersConfig()
    local filtersList = {}
    local filters = self._ConfigUtil:GetByTableKey(TableKey.BigWorldPhotographFilters)
    for _, filter in pairs(filters) do
        table.insert(filtersList, filter)
    end
    return filtersList
end

function XBigWorldAlbumModel:GetCharacterActionsConfig(characterId)
    local charAction = self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldPhotographCharacterActions, characterId)
    local list = {}
    for _, actionId in pairs(charAction.ActionId) do
        table.insert(list, self:GetAnimationConfigById(actionId))
    end
    return list
end

--region 滤镜/动作归属过滤

function XBigWorldAlbumModel:GetFilterBelongTypeById(id)
    local cfg = self:GetFilterConfigById(id)
    if not cfg then return XEnumConst.BWDataBelong.Unlimited end
    return cfg.BelongType or XEnumConst.BWDataBelong.Unlimited
end

function XBigWorldAlbumModel:GetActionBelongTypeById(id)
    local cfg = self:GetAnimationConfigById(id)
    if not cfg then return XEnumConst.BWDataBelong.Unlimited end
    return cfg.BelongType or XEnumConst.BWDataBelong.Unlimited
end

--endregion 滤镜/动作归属过滤

function XBigWorldAlbumModel:IsUnlock(unlockId)
    local unlockConfig = self:GetUnlockConfigById(unlockId)
    if unlockConfig.ConditionId == 0 then return true end
    return XMVCA.XBigWorldService:CheckCondition(unlockConfig.ConditionId)
end

----------public start----------

--region 获取相册数据

function XBigWorldAlbumModel:ReadUnlock(unlockId, subId, isNew)
    local ext = string.format("_%s_%s", unlockId, subId or 0)
    local key = self._RedDotKey .. ext
    local isLocalUnlock = XSaveTool.GetData(key)
    if isLocalUnlock then return end
    local isUnlock = self:IsUnlock(unlockId)
    if not isUnlock then return end
    XSaveTool.SaveData(key, not isNew)
end

function XBigWorldAlbumModel:IsShowRedDotContent(unlockId, subId)
    local ext = string.format("_%s_%s", unlockId, subId or 0)
    local isUnlock = XSaveTool.GetData(self._RedDotKey .. ext)
    if isUnlock then return true, false end

    isUnlock = self:IsUnlock(unlockId)
    return isUnlock, true
end

--功能解锁红点 id 按当前世界归属换段: 空花 1-4, 主线 2001-2004(BigWorldPhotographFunctionalUnlock)
--数据更新通知不带归属字段, 以推送到达时的当前世界为准
local MainLineUnlockIdMap = {
    [2] = 2002, -- 动作
    [3] = 2003, -- 滤镜
}

function XBigWorldAlbumModel:GetFunctionalUnlockIdByBelong(unlockId)
    if XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType() == XEnumConst.BWDataBelong.MainLine then
        return MainLineUnlockIdMap[unlockId] or unlockId
    end
    return unlockId
end

function XBigWorldAlbumModel:UpdateBigWorldPhotographData(bigWorldPhotographData, isInit)
    if not isInit and bigWorldPhotographData then
        if self._bigWorldPhotographData then
            local lastUnlockedCameraFiltersCnt = 0
            if self._bigWorldPhotographData.UnlockedCameraFilters then
                lastUnlockedCameraFiltersCnt = #self._bigWorldPhotographData.UnlockedCameraFilters
            end
            if bigWorldPhotographData.UnlockedCameraFilters and lastUnlockedCameraFiltersCnt ~= #bigWorldPhotographData.UnlockedCameraFilters then
                self:ReadUnlock(self:GetFunctionalUnlockIdByBelong(3), 0, true)
            end
            local lastUnlockedCharacterActionsCnt = 0
            if self._bigWorldPhotographData.UnlockedCharacterActions then
                lastUnlockedCharacterActionsCnt = #self._bigWorldPhotographData.UnlockedCharacterActions
            end
            if bigWorldPhotographData.UnlockedCharacterActions and lastUnlockedCharacterActionsCnt ~= #bigWorldPhotographData.UnlockedCharacterActions then
                self:ReadUnlock(self:GetFunctionalUnlockIdByBelong(2), 0, true)
            end
        else
            if bigWorldPhotographData.UnlockedCameraFilters then
                self:ReadUnlock(self:GetFunctionalUnlockIdByBelong(3), 0, true)
            end
            if bigWorldPhotographData.UnlockedCharacterActions then
                self:ReadUnlock(self:GetFunctionalUnlockIdByBelong(2), 0, true)
            end
        end
    end
    self._bigWorldPhotographData = bigWorldPhotographData
end

function XBigWorldAlbumModel:GetUnlockedCameraFilters()
    if not self._bigWorldPhotographData then return end
    return self._bigWorldPhotographData.UnlockedCameraFilters
end

function XBigWorldAlbumModel:GetUnlockedCharacterActions()
    if not self._bigWorldPhotographData then return end
    return self._bigWorldPhotographData.UnlockedCharacterActions
end

--endregion

----------public end----------

----------private start----------


----------private end----------

----------config start----------


----------config end----------


return XBigWorldAlbumModel
