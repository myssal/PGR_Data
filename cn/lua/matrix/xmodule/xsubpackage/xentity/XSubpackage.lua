local CSDownloadTaskGroupState = XTool.GetDownloadStateEnum()

---@class XSubpackage 分包数据
---@field _Id number
---@field _State number
---@field _TotalSize number
local XSubpackage = XClass(nil, "XSubpackage")

function XSubpackage:Ctor(packageId)
    self._Id = packageId
    self._TotalSize = -1
    self._DownSize = 0
    self._WaitPause = false
    self._PeakProgress = 0 -- 达到的最大进度
    ---@type XResource[]
    self._ResItemDic = {}
    self._TaskGroups = nil
end

function XSubpackage:InitState()
    -- [新增 Fix]：初始化时优先检查逻辑卸载状态
    -- 如果满足卸载条件（独占资源已卸载 或 共享资源被其他占用），则直接定为 UNINSTALLED
    -- 防止因为残留文件或共享文件导致状态被重置为 PAUSE
    if not XTool.IsTableEmpty(self._ResItemDic) then
        if self:UpdateUninstallState() then
            return
        end
    end

    -- [原有逻辑]：基于物理文件大小的判断
    local downloadSize = self:GetDownloadSize()
    local totalSize = self:GetTotalSize()
    if totalSize and totalSize < 0 then
        XLog.Error("XSubpackage:InitState SizeError, totalSize = " .. totalSize .. ", id = " .. self._Id)
    end

    if downloadSize <= 0 then
        if totalSize <= 0 then
            self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
        else
            self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.NOT_DOWNLOAD
        end

    elseif downloadSize > 0 and downloadSize < totalSize then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
    else
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
    end
end

function XSubpackage:GetState()
    if self._State == nil then
        self:InitState()
    end
    return self._State
end

function XSubpackage:GetProgress()
    if self:IsComplete() then
        return 1
    end
    if XTool.IsTableEmpty(self._ResItemDic) then
        return 0
    end

    local downloadSize = self:GetDownloadSize()
    local totalSize = self:GetTotalSize()
    if totalSize <= 0 then
        return 0
    end
    return downloadSize / totalSize
end

function XSubpackage:GetMaxProgress()
    return math.max(self:GetProgress(), self._PeakProgress)
end

function XSubpackage:UpdateMaxProgress()
    local prg = 0
    for k, resItem in pairs(self._ResItemDic) do
        prg = prg + resItem:GetMaxProgress()
    end
    self._PeakProgress = math.max(prg, self._PeakProgress)
end

-- 下载过程中，临时文件可能出错，删除掉会导致进度减少
function XSubpackage:IsProgressLess()
    return self:GetProgress() < self._PeakProgress
end

function XSubpackage:GetTotalSize()
    -- local size = 0
    -- for k, resItem in pairs(self._ResItemDic) do
    --     size = size + resItem:GetTotalSize()
    -- end
    return XMVCA.XSubPackage:GetSubpackageTotalSize(self._Id)
end

function XSubpackage:GetDownloadSize()
    return XMVCA.XSubPackage:GetSubpackageDownloadSize(self._Id)
end

function XSubpackage:StartResDownload()
    for resId, resItem in pairs(self._ResItemDic) do
        if not resItem:IsDownloadSatisfied() then
            XMVCA.XSubPackage:AddResToDownload(resId, true)
        end
    end
    XMVCA.XSubPackage:DoResDownload()
end

function XSubpackage:PrepareDownload()
    -- XLog.Debug("SP/DN _State PREPARE_DOWNLOAD |", self._Id)
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD
end

function XSubpackage:StartDownload()
    -- XLog.Debug("SP/DN _State DOWNLOADING", self._Id)
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING
end

--等待下载器确认暂停
function XSubpackage:PreparePause()
    self._WaitPause = true
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSING
end

function XSubpackage:Pause()
    self._WaitPause = false
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
end

function XSubpackage:Complete()
    -- XLog.Debug("SP/DN _State COMPLETE |", self._Id)
    self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
    self:Release()
end

function XSubpackage:IsComplete()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
end

function XSubpackage:IsPrepare()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD
end

function XSubpackage:IsPause()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
end

--- 只表示整包任务；单个Res下载不会让界面接管成整包下载。
function XSubpackage:HasDownloadTask()
    local state = self:GetState()
    local DOWNLOAD_STATE = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE
    return state == DOWNLOAD_STATE.PREPARE_DOWNLOAD
        or state == DOWNLOAD_STATE.DOWNLOADING
        or state == DOWNLOAD_STATE.PAUSING
end

---更新分包的卸载状态
---判定逻辑：如果所有“可卸载”的资源（即非共享资源）都已经卸载，则分包进入 UNINSTALLED 状态
function XSubpackage:UpdateUninstallState()
    if XTool.IsTableEmpty(self._ResItemDic) then return false end

    -- EMPTY 不参与卸载判定；全 EMPTY 时不能判为已卸载。
    -- 至少遇到一个非 EMPTY 资源，且它已卸载或被其他分包占用，才开始按已完成判断。
    local allUninstallableDone = false
    for resId, resItem in pairs(self._ResItemDic) do
        if not resItem:IsStateEmpty() then
            -- 检查资源是否被其他分包占用（不可卸载）
            local isLocked = XMVCA.XSubPackage:IsResUsedByOtherProcessSubpackage(resId, self._Id)

            -- 如果资源既没有卸载，也不是因为被占用而跳过，说明还没卸载完
            if not resItem:IsUninstalled() and not isLocked then
                allUninstallableDone = false
                break
            end
            allUninstallableDone = true
        end
    end

    if allUninstallableDone then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED
    end
    return allUninstallableDone
end

--- [F2] 根据所有子资源的实际状态，重新计算分包的聚合状态
--- 用于 Res级操作后同步 Sub 状态（如从 UNINSTALLED/NOT_DOWNLOAD 恢复时）
--- 调用时机：XResource:PrepareDownload 检测到父Sub为 UNINSTALLED/NOT_DOWNLOAD 时
function XSubpackage:UpdateAggregateState()
    if XTool.IsTableEmpty(self._ResItemDic) then
        local downloadSize = self:GetDownloadSize()
        local totalSize = self:GetTotalSize()
        if downloadSize <= 0 then
            if totalSize <= 0 then
                self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
            else
                self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.NOT_DOWNLOAD
            end
        elseif downloadSize < totalSize then
            self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
        else
            self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
        end
        return
    end

    if self:UpdateUninstallState() then
        return
    end

    local hasDownloading = false
    local hasPrepare = false
    local hasPause = false
    -- 子 Res 为 COMPLETE 或 EMPTY 都满足要求，但父 Sub 的完成状态仍是 COMPLETE。
    local allComplete = true

    for _, resItem in pairs(self._ResItemDic) do
        local state = resItem:GetState()
        if not resItem:IsDownloadSatisfied() then
            allComplete = false
        end
        if state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING then
            hasDownloading = true
        elseif state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD then
            hasPrepare = true
        elseif state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE then
            hasPause = true
        end
    end

    -- 子Res完成只刷新完整性，不能覆盖整包的排队、下载或暂停握手状态。
    if allComplete then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
    elseif self:HasDownloadTask() then
        return
    elseif hasDownloading or hasPrepare then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
    elseif hasPause then
        self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
    else
        local downloadSize = self:GetDownloadSize()
        local totalSize = self:GetTotalSize()
        if downloadSize > 0 and downloadSize < totalSize then
            self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
        elseif downloadSize >= totalSize then
            self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE
        else
            self._State = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.NOT_DOWNLOAD
        end
    end
end

function XSubpackage:IsUninstalled()
    return self:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED
end

function XSubpackage:GetSubpackageSizeWithUnit()
    local size = self:GetTotalSize()
    return XMVCA.XSubPackage:TransformSize(size)
end

function XSubpackage:InitResItem(resId)
    local resItem = self._ResItemDic[resId]
    if XTool.IsTableEmpty(resItem) then
        resItem = XMVCA.XSubPackage:GetResourceItem(resId)
        self._ResItemDic[resId] = resItem
    end
    return resItem
end

function XSubpackage:InitFileInfo(filePath, data, resId)
    local resItem = self:InitResItem(resId)
    resItem:InitFileInfo(filePath, data)
end

-- [XSubpackage.lua] 新增方法
function XSubpackage:RemoveResCache(resId)
    -- 1. 移除对旧 Res 对象的引用
    if self._ResItemDic[resId] then
        self._ResItemDic[resId] = nil
    end
    
    -- 2. 清除 TaskGroups 缓存 (因为它里面存的是旧 Res 的 TaskGroup)
    -- 下次调用 GetTaskGroups 时会自动重新获取新的
    self._TaskGroups = nil 
end

function XSubpackage:InvalidateTaskGroupsCache()
    self._TaskGroups = nil
end

function XSubpackage:FileInitComplete()
    self:InitState()
    return true
end

---@return CS.XHaruDownloader.XDownloadTaskGroup[]
function XSubpackage:GetTaskGroups()
    if self._TaskGroups then
        return self._TaskGroups
    end

    local res = {}
    for _, resItem in pairs(self._ResItemDic) do
        if resItem:HasDownloadTasks() then
            res[#res + 1] = resItem:GetTaskGroup()
        end
    end
    self._TaskGroups = res
    return res
end

function XSubpackage:OnStateChanged(resState)
    local state = nil
    local taskGroups = self:GetTaskGroups()
    if resState == CSDownloadTaskGroupState.CompleteError then
        state = CSDownloadTaskGroupState.CompleteError
    elseif self._WaitPause then
        -- 空任务组不参与暂停判定。
        local hasRegistered = false
        local hasComplete = false
        for k, resItem in pairs(self._ResItemDic) do
            if resItem:HasDownloadTasks() then
                local taskState = resItem:GetTaskGroup().State
                if taskState == CSDownloadTaskGroupState.Registered then
                    hasRegistered = true
                elseif taskState == CSDownloadTaskGroupState.Complete then
                    hasComplete = true
                else
                    -- 等待正在执行的任务结束暂停。
                    return
                end
            end
        end
        if hasRegistered or hasComplete then
            state = CSDownloadTaskGroupState.Registered
        end
    else
        -- 同步所有ResItem的TaskGroup状态
        -- 先检查完成状态
        local isResDownloadSatisfied = true
        for k, resItem in pairs(self._ResItemDic) do
            if not resItem:IsDownloadSatisfied() then
                isResDownloadSatisfied = false
            end
        end

        if isResDownloadSatisfied then
            state = CSDownloadTaskGroupState.Complete
        elseif #taskGroups > 0 then
            state = taskGroups[1].State
            if #taskGroups > 1 then
                for i = 2, #taskGroups do
                    if taskGroups[i].State ~= state then
                        return
                    end
                    state = taskGroups[i].State
                end
            end
            if state == CSDownloadTaskGroupState.Complete then
                return
            end
        end
    end

    -- print("SP/DN OnStateChanged", self._Id, resState, state, self._WaitPause)

    if state == CSDownloadTaskGroupState.Registered and self._WaitPause then
        self._WaitPause = false
        XMVCA.XSubPackage:OnSubpackageDownloadRelease()
    elseif state == CSDownloadTaskGroupState.Complete then
        local formattedStrings = {}
        for i = 1, #taskGroups do
            -- 使用 string.format 来格式化单个任务组的信息，并将其添加到表中
            table.insert(formattedStrings, string.format("%s, %s\n", taskGroups[i].Id, taskGroups[i].State))
        end

        -- 最后使用 table.concat 将所有格式化的字符串合并为一个完整的字符串
        local stringRes = table.concat(formattedStrings)
        -- print("SP/DN OnStateChanged 全子Res 完成？\n ",stringRes)

        self._WaitPause = false
        XMVCA.XSubPackage:OnSubpackageComplete(self._Id)
        XMVCA.XSubPackage:OnSubpackageDownloadRelease()
    elseif state == CSDownloadTaskGroupState.Pausing then
        self._WaitPause = true
        if self._State == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING then
            self:PreparePause()
        end
    elseif state == CSDownloadTaskGroupState.CompleteError then
        XMVCA.XSubPackage:DoDownloadError(self._Id)
        XMVCA.XSubPackage:OnSubpackageDownloadRelease()
    end
end

--下载完成后，将对应的数据结构与C#引用置空
function XSubpackage:Release()
    for k, resItem in pairs(self._ResItemDic) do
        resItem:Release()
    end
end

return XSubpackage
