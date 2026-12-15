---@class XResource
---@field _Id number
---@field _TaskGroup CS.XHaruDownloader.XDownloadTaskGroup 下载任务组（延迟到实际下载时才构建任务）
---@field _PendingFileInfos table[]|nil 待下载文件信息数组，任务构建后释放
local XResource = XClass(nil, "XResource")
local XLaunchDlcManager = require("XLaunchDlcManager")
local CSDownloadTaskGroupState = XTool.GetDownloadStateEnum()

function XResource:Ctor(resId)
    self._Id = resId
    self._RepeatName = {}
    self._DownSize = 0
    self._TotalSize = nil
    self._MaxProgress = 0
    -- 首次下载时再构建任务组。
    self._TaskGroup = nil
    self._TaskGroupBuilt = false
    self._HasDownloadTasks = false
    self._PendingFileInfos = {}
    self._WaitPause = false
end

function XResource:InitState()
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.EMPTY then
        return true
    end
    local totalSize = self:GetTotalSize()
    if totalSize < 0 then
        XLog.Error("XResource:InitState SizeError, totalSize = " .. totalSize .. ", id = " .. self._Id)
        return false
    end
    -- 当前包没有下载内容的资源，初始化为 EMPTY。
    if totalSize == 0 then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.EMPTY
        return true
    end
    if XLaunchDlcManager.HasUninstalledResId(self._Id) then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED
        return true
    end

    local downloadSize = self:GetDownloadSize()
    if downloadSize <= 0 then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.NOT_DOWNLOAD
    elseif downloadSize < totalSize then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
    else
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
    end
    return true
end

function XResource:RefreshDownloadedFilesForCompletionCheck()
    -- 下载器已接管、等待暂停或用户已卸载时，不改缓存。
    if self._TaskGroupBuilt or self:IsTaskGroupRegistered() or self._WaitPause or XLaunchDlcManager.HasUninstalledResId(self._Id) then
        return
    end
    -- 已完成、无下载内容或仍在排队时，不改缓存。
    local state = self._State
    if state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE or state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.EMPTY
        or state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD then
        return
    end
    local fileInfos = XMVCA.XSubPackage:GetResIndexInfo()[self._Id]
    if not fileInfos or not next(fileInfos) then return end
    -- 检查完整文件清单（包括非视频文件）；有缺失就保持原状态和进度。
    for _, info in pairs(fileInfos) do
        if not XLaunchDlcManager.IsNameDownloaded(info[1]) then
            return
        end
    end
    self._DownSize = self:GetTotalSize()
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
end

function XResource:GetState()
    if self._State == nil then
        self:InitState()
    end
    return self._State
end

function XResource:PrepareDownload()
    if self:IsStateEmpty() then
        return
    end
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE then
        XLog.Warning("XResource:PrepareDownload, already complete, id = " .. self._Id .. ", state = " .. self._State)
        return
    end

    XLaunchDlcManager.RemoveUninstalledResId(self._Id)
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD

    -- [F1] 通知父分包更新聚合状态（从 UNINSTALLED/NOT_DOWNLOAD 恢复）
    local subpackageIdList = XMVCA.XSubPackage:GetSubpackageIdByResId(self._Id)
    if not XTool.IsTableEmpty(subpackageIdList) then
        for _, subPackageId in pairs(subpackageIdList) do
            local subpackageItem = XMVCA.XSubPackage:GetSubpackageItem(subPackageId)
            if subpackageItem then
                local subState = subpackageItem:GetState()
                if subState == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED
                    or subState == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.NOT_DOWNLOAD then
                    subpackageItem:UpdateAggregateState()
                    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_PREPARE, subPackageId)
                end
            end
        end
    end
end

function XResource:StartDownload()
    if self:IsStateEmpty() then
        return
    end
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE then
        XLog.Warning("XResource:StartDownload, already complete, id = " .. self._Id .. ", state = " .. self._State)
        return
    end

    XLaunchDlcManager.RemoveUninstalledResId(self._Id)
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING
    -- XLog.Debug(string.format("[SubPackage] Resource(%s) Start to Download!", self._Id))
end

--等待状态
function XResource:PreparePause()
    if self:IsStateEmpty() then
        return
    end
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE then
        XLog.Warning("XResource:PreparePause, already complete, id = " .. self._Id .. ", state = " .. self._State)
        return
    end

    XLaunchDlcManager.RemoveUninstalledResId(self._Id)
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD
end

function XResource:Pause()
    if self:IsStateEmpty() then
        return
    end
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE then
        XLog.Warning("XResource:Pause, already complete, id = " .. self._Id .. ", state = " .. self._State)
        return
    end

    XLaunchDlcManager.RemoveUninstalledResId(self._Id)
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
    -- XLog.Debug(string.format("[SubPackage] Resource(%s) Paused!", self._Id))
end

function XResource:Uninstall()
    if self:IsStateEmpty() then
        return
    end
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED then
        XLog.Warning("XResource:Unistall, already UNINSTALLED, id = " .. self._Id .. ", state = " .. self._State)
        return
    end
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED
    
    -- 获取该资源所属的所有分包 Id，并通知它们刷新状态
    local subpackageIdList = XMVCA.XSubPackage:GetSubpackageIdByResId(self._Id)
    if not XTool.IsTableEmpty(subpackageIdList) then
        for _, subPackageId in pairs(subpackageIdList) do
            local subpackageItem = XMVCA.XSubPackage:GetSubpackageItem(subPackageId)
            if subpackageItem then
                -- 调用刚才新增的同步方法
                subpackageItem:UpdateUninstallState()
            end
        end
    end

    -- XLog.Debug(string.format("[SubPackage] Resource(%s) Unistall!", self._Id))
end

-- EMPTY 无需收尾，有内容的资源保持下载完成协议。
function XResource:Complete()
    if self:IsStateEmpty() then
        return true
    end
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
    -- 在Release前使所属Subpackage的TaskGroups缓存失效，避免缓存已释放的C#对象
    -- 同时通知Sub级进度更新，确保UiDownLoadMain的进度条在单个res完成时也能刷新
    local subpackageIdList = XMVCA.XSubPackage:GetSubpackageIdByResId(self._Id)
    if not XTool.IsTableEmpty(subpackageIdList) then
        for _, subPackageId in pairs(subpackageIdList) do
            local subpackageItem = XMVCA.XSubPackage:GetSubpackageItem(subPackageId)
            if subpackageItem then
                subpackageItem:InvalidateTaskGroupsCache()
                subpackageItem:UpdateAggregateState()
            end
        end
    end
    -- 完成通知中的UI会读取父包状态，先更新所有父包，再按原顺序通知Res和Sub进度。
    XEventManager.DispatchEvent(XEventId.EVENT_RES_COMPLETE, self._Id)
    for _, subPackageId in pairs(subpackageIdList or {}) do
        local subpackageItem = XMVCA.XSubPackage:GetSubpackageItem(subPackageId)
        if subpackageItem then
            XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_UPDATE, subPackageId, subpackageItem:GetProgress())
        end
    end
    self:Release()
    XLog.Debug(string.format("[SubPackage] Resource(%s) Download Complete!", self._Id))
    return true
end

function XResource:IsStateComplete()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
end

function XResource:IsStateEmpty()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.EMPTY
end

-- 已完成或没有下载内容，都满足资源下载要求。
function XResource:IsDownloadSatisfied()
    return self:IsStateComplete() or self:IsStateEmpty()
end

function XResource:IsPrepare()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD
end

function XResource:IsPause()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
end

function XResource:IsUninstalled()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED
end

function XResource:GetSourceSizeWithUnit()
    local size = self:GetTotalSize()
    return XMVCA.XSubPackage:TransformSize(size)
end

function XResource:InitFileInfo(filePath, data)
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.EMPTY then
        return
    end
    local fileName, size = data[1], data[3]
    if self._RepeatName[fileName] then
        return
    end
    self._RepeatName[fileName] = true
    local isComplete = XLaunchDlcManager.IsNameDownloaded(fileName)
    if isComplete then
        self._DownSize = self._DownSize + size
    else
        -- 已按物理文件名去重，连续保存 info 以减少哈希表占用。
        local pendingFileInfos = self._PendingFileInfos
        pendingFileInfos[#pendingFileInfos + 1] = data
    end
end

function XResource:FileInitComplete()
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.EMPTY then
        return true
    end
    self._TotalSize = nil
    local initialized = self:InitState()
    self._RepeatName = nil
    return initialized
end

---@return CS.XHaruDownloader.XDownloadTaskGroup
function XResource:GetTaskGroup()
    if not self._TaskGroup then
        self._TaskGroup = XTool.CreateDownloadTaskGroup(self._Id)
    end
    return self._TaskGroup
end

--- 是否包含待执行的下载任务
---@return boolean
function XResource:HasDownloadTasks()
    return self._HasDownloadTasks
end

function XResource:IsTaskGroupRegistered()
    return self._TaskGroup and self._TaskGroup.State == CSDownloadTaskGroupState.Registered
end

function XResource:PrepareTaskGroupRegistration()
    local taskGroup = self:GetTaskGroup()
    local downloadedSize = self._DownSize
    local pendingSize = 0
    for _, info in ipairs(self._PendingFileInfos) do
        if XLaunchDlcManager.IsNameDownloaded(info[1]) then
            downloadedSize = downloadedSize + info[3]
        else
            pendingSize = pendingSize + math.max(info[3], 1)
        end
    end
    taskGroup.TotalDownloadBytes = pendingSize
    taskGroup:AddFinishedSizeAfterAddTask(downloadedSize)
    return taskGroup
end

--- 首次启动时按最新完成缓存补计共享文件，仅添加仍待下载的任务
---@return CS.XHaruDownloader.XDownloadTaskGroup|nil taskGroup
---@return number addedCount 本次新增任务数（0表示所有文件已落盘，无需真实下载）
function XResource:EnsureTaskGroupBuilt(fileInfos)
    if self:IsStateEmpty() then
        return nil, 0
    end
    if self._TaskGroupBuilt then
        return self._TaskGroup, 0
    end

    local taskGroup = self:GetTaskGroup()
    local downloadedSize = 0
    local addedCount = 0
    local fileNames = {}
    taskGroup.TotalDownloadBytes = 0
    for _, info in pairs(fileInfos) do
        local fileName = info[1]
        if not fileNames[fileName] then
            fileNames[fileName] = true
            if XLaunchDlcManager.IsNameDownloaded(fileName) then
                downloadedSize = downloadedSize + info[3]
            else
                taskGroup:AddTask(XMVCA.XSubPackage:GetUrlPath(fileName, info[4]), XMVCA.XSubPackage:GetSavePath(fileName), info[3], info[2])
                addedCount = addedCount + 1
            end
        end
    end
    taskGroup.TotalDownloadBytes = taskGroup.TotalDownloadBytes + downloadedSize
    taskGroup:AddProgress(downloadedSize - taskGroup.DownloadedBytes)
    self._PendingFileInfos = nil
    self._TaskGroupBuilt = true
    self._HasDownloadTasks = addedCount > 0
    return taskGroup, addedCount
end

-- 下载中心清空后，按当前落盘状态重建待下载文件，保留业务状态。
---@param fileInfos table
function XResource:ResetDownloadTasks(fileInfos)
    if self:IsStateEmpty() then
        return
    end
    self:Release()
    self._TaskGroup = nil
    self._TaskGroupBuilt = false
    self._HasDownloadTasks = false
    self._PendingFileInfos = {}
    self._DownSize = 0
    self._MaxProgress = 0
    self._WaitPause = false
    self._RepeatName = {}
    for filePath, info in pairs(fileInfos) do
        self:InitFileInfo(filePath, info)
    end
    self._RepeatName = nil
end

function XResource:GetProgress()
    if self:IsDownloadSatisfied() then
        return 1
    end

    if not self._TaskGroupBuilt and not self:IsTaskGroupRegistered() then
        local totalSize = self:GetTotalSize()
        if totalSize and totalSize > 0 then
            return self._DownSize / totalSize
        end
        return 0
    end
    return self._TaskGroup.ProgressRatio
end

function XResource:GetMaxProgress()
    return math.max(self:GetProgress(), self._MaxProgress)
end

function XResource:UpdateMaxProgress(progress)
    self._MaxProgress = math.max(progress, self._MaxProgress)
end

-- 下载过程中，临时文件可能出错，删除掉会导致进度减少
function XResource:IsProgressLess()
    return self:GetProgress() < self._MaxProgress
end

function XResource:GetTotalSize()
    if self._TotalSize == nil then
        local indexInfo = XMVCA.XSubPackage:GetResIndexInfo()
        if not indexInfo[self._Id] then
            return 0
        end
        self._TotalSize = XMVCA.XSubPackage:GetResTotalSize(self._Id)
    end
    return self._TotalSize
end

function XResource:GetDownloadSize()
    -- 任务组释放后会清空统计，已完成资源返回完整大小。
    if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE then
        return self:GetTotalSize()
    end
    if not self._TaskGroupBuilt and not self:IsTaskGroupRegistered() then
        return self._DownSize
    end
    return self._TaskGroup.DownloadedBytes
end

function XResource:IsComplete()
    return self:IsDownloadSatisfied()
end

--- 整包暂停排队中的 Res 时，C# 会同步回调 Registered，需提前标记以释放下载槽。
function XResource:MarkTaskGroupPausePending()
    if self._TaskGroup.State == CSDownloadTaskGroupState.Queuing then
        self._WaitPause = true
    end
end

function XResource:OnTaskGroupStateChanged()
    if self:IsStateEmpty() then
        return
    end
    local taskGroupState = self._TaskGroup.State
    local shouldNotifyResState
    -- print("SP/DN XResource:OnTaskGroupStateChanged", self._Id, taskGroupState)
    if taskGroupState == CSDownloadTaskGroupState.Registered and (self._WaitPause or XMVCA.XSubPackage:IsResPausing(self._Id)) then
        self._WaitPause = false
        XMVCA.XSubPackage:OnResDownloadRelease(self._Id)
        shouldNotifyResState = self:IsPause()
    elseif taskGroupState == CSDownloadTaskGroupState.Downloading then
        -- Lua 调度会预置 DOWNLOADING，等下载器确认后再通知界面。
        shouldNotifyResState = true
    elseif taskGroupState == CSDownloadTaskGroupState.Complete then
        self:Complete()
        XMVCA.XSubPackage:OnResDownloadRelease(self._Id)
        self._WaitPause = false
        shouldNotifyResState = true
    elseif taskGroupState == CSDownloadTaskGroupState.Pausing then
        self._WaitPause = true
    elseif taskGroupState == CSDownloadTaskGroupState.CompleteError then
        XMVCA.XSubPackage:OnResDownloadRelease(self._Id)
    end

    if shouldNotifyResState then
        XEventManager.DispatchEvent(XEventId.EVENT_RES_STATE_CHANGED, self._Id, self._State)
    end

    local subpackageIdList = XMVCA.XSubPackage:GetSubpackageIdByResId(self._Id)
    if XTool.IsTableEmpty(subpackageIdList) then
        return
    end
    for k, subPackageId in pairs(subpackageIdList) do
        local subpackageItem = XMVCA.XSubPackage:GetSubpackageItem(subPackageId)
        if subpackageItem then
            subpackageItem:OnStateChanged(taskGroupState)
        end
    end
end

function XResource:Release()
    if not self._TaskGroup then
        return
    end
    self._TaskGroup:Release()
end

return XResource
