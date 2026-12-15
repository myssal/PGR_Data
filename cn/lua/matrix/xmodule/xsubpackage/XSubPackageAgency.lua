---@class XSubPackageAgency : XAgency
---@field private _Model XSubPackageModel
---@field private _SubpackageDownloadQueue number[] 分包下载Id列表
---@field private _LaunchDlcManager XLaunchDlcManager 下载管理器
---@field private _DownloadCenter CS.XHaruDownloader.XDownloadManager 多线程下载器
---@field private _RegisteredResTaskGroups table<number, boolean> 已注册下载任务组的ResId
local XSubPackageAgency = XClass(XAgency, "XSubPackageAgency")

local MIN_SIZE = 1024
local ORDERED_DELETE_BATCH_PARTS = 4
local MUSIC_SUBPACKAGE_ID = 3000

local CheckStageId = 10030304

local SingleThreadCount = 3 --单线程线程数
local MultiThreadCount = 10 --多线程线程数

local pairs = pairs
local ipairs = ipairs
local stringFormat = string.format

local DebugForceOpenSubpackage = false
local IsDebugBuild = CS.XApplication.Debug
local IsSkipGMTest = false
local CSDownloadTaskGroupState = XTool.GetDownloadStateEnum()

--分包下载源
local CsXApplication = CS.XApplication

function XSubPackageAgency:OnInit()
    self.DefaultSkipVideoPreloadDownloadTip = false
    self._SubpackageDownloadQueue = {}
    self._ResDownloadQueue = {}
    self._UserDownloadResIds = {} -- 按分包保留选中的 Res，失败重试不扩大到整包
    -- SubpackageId -> 物理文件名 -> 文件大小，避免跨 Res 共享文件重复累计
    self._SubpackageFileSizeMap = {}
    self._SubpackageDownloadBuriedSpot = {}

    self._IsUninstalling = false
    self._UninstallVersion = 0
    self._IsSubpackageDownloading = false
    self._DownloadingSubpackageId = 0
    self._DownloadingResId = 0
    self._IsDownloadGroup = false --是否为一组同时下载
    self._PausingSubpackageId = 0 --准备暂停的Id
    self._PausingResId = nil -- Res级异步暂停中的resId（对标Sub级的_PausingSubpackageId）
    self._PendingResumeResId = nil -- 暂停窗口期内缓存的恢复请求resId
    self._IsPause = false

    self._CheckTypeCountThisLogin = {}  -- 本次登录检测类型触发次数
    self._BattleFashionTipDismissedThisLogin = false  -- 战斗涂装未下载提示本次登录不再提示
    self._FashionDownloadPromptCacheKeyPrefix = "FashionDownloadPrompt_"  -- 涂装下载提示缓存Key前缀

    self._ThreadCount = SingleThreadCount --线程数

    self._OnPreEnterFightCb = handler(self, self.OnPreEnterFight)
    self._OnExitFightCb = handler(self, self.OnExitFight)
    self._OnNetworkReachabilityChangedCb = handler(self, self.OnNetworkReachabilityChanged)
    self._OnLoginSuccessCb = handler(self, self.OnLoginSuccess)
    self._OnLoginOutCb = handler(self, self.OnLoginOut)
    self._OnSingleTaskFinishCb = handler(self, self.OnSingleTaskFinish)

    self._LaunchDlcManager = require("XLaunchDlcManager")

    self._ResIndexInfo = self._LaunchDlcManager.GetIndexInfo()

    self._TipDialog = false

    self._ErrorSubpackageId = nil
    --是否需要测试
    self._IsNeedLaunchTest = CS.XResourceManager.NeedLaunchTest

    local ModuleUpdateInfoClass = require("XLaunchUpdate/XModuleUpdateInfo")
    local moduleUpdateInfo = ModuleUpdateInfoClass.New()
    moduleUpdateInfo:Init(RES_FILE_TYPE.MATRIX_FILE)

    self._ModuleUpdateInfo = moduleUpdateInfo
    self._DocumentFilePath = moduleUpdateInfo:GetDocumentFilePath()
    self._DocumentVersion = moduleUpdateInfo:GetNewVersion()

    self._DownloadCenter = nil
    self._RegisteredResTaskGroups = nil
    self._CanRegisterResTaskGroups = false
    self._IsNotifyingResState = false
    self._HasPendingResDownload = false

    self:ResolveResIndex()
end

function XSubPackageAgency:GetResIndexInfo()
    return self._ResIndexInfo
end

--- 获取涂装下载提示缓存Key
---@return string
function XSubPackageAgency:GetFashionDownloadPromptCacheKey()
    if not XPlayer.Id then
        return nil
    end
    return string.format("%s%d", self._FashionDownloadPromptCacheKeyPrefix, XPlayer.Id)
end

--- 检查是否已提示过涂装下载
---@return boolean
function XSubPackageAgency:HasPromptedFashionDownload()
    local cacheKey = self:GetFashionDownloadPromptCacheKey()
    if not cacheKey then
        return false
    end
    return XSaveTool.GetData(cacheKey) ~= nil
end

--- 标记已提示过涂装下载
function XSubPackageAgency:MarkFashionDownloadPrompted()
    local cacheKey = self:GetFashionDownloadPromptCacheKey()
    if cacheKey then
        XSaveTool.SaveData(cacheKey, true)
    end
end

--- 检查并弹出涂装下载提示（由FunctionEventManager打脸链调用）
---@return boolean 是否弹出了弹窗
function XSubPackageAgency:CheckFashionDownloadPrompt()
    -- 1. 获取配置的涂装数量阈值
    local threshold = CS.XGame.ClientConfig:GetInt("FashionDownloadPromptOwnCount") or 0
    if threshold <= 0 then
        return false
    end

    -- 2. 统计玩家拥有的涂装数量（仅计入 FashionDownloadConfig 中的涂装，剔除默认皮肤）
    local allConfigs = self._Model:GetAllFashionDownloadConfigs()
    local fashionCount = 0
    for fashionId, _ in pairs(allConfigs) do
        local control = self._Model:GetFashionDownloadDetailControl(fashionId)
        if not (control and control.NotShow) and XDataCenter.FashionManager.CheckHasFashion(fashionId) then
            fashionCount = fashionCount + 1
        end
    end
    if fashionCount < threshold then
        return false
    end

    -- 3. 检查本地缓存是否已提示过
    if self:HasPromptedFashionDownload() then
        return false
    end

    -- 4. 检查涂装分包(SubId=4000)是否已下载完成
    if self:CheckSubpackageComplete(4000) then
        return false
    end

    -- 5. 标记并打开
    self:MarkFashionDownloadPrompted()
    XLuaUiManager.Open("UiDownloadFashion")
    return true
end

--- 清除涂装下载提示标记（用于测试）
function XSubPackageAgency:ClearFashionDownloadPrompt()
    local cacheKey = self:GetFashionDownloadPromptCacheKey()
    if cacheKey then
        XSaveTool.SaveData(cacheKey, nil)
    end
end

---@return table<string, number[]>
function XSubPackageAgency:GetFileToResIds()
    return self._LaunchDlcManager.GetFileToResIds()
end

function XSubPackageAgency:InitRpc()
end

function XSubPackageAgency:InitEvent()
    --进入战斗
    XEventManager.AddEventListener(XEventId.EVENT_PRE_ENTER_FIGHT, self._OnPreEnterFightCb)
    CS.XGameEventManager.Instance:RegisterEvent(XEventId.EVENT_DLC_FIGHT_ENTER, self._OnPreEnterFightCb)

    --退出战斗
    CS.XGameEventManager.Instance:RegisterEvent(XEventId.EVENT_FIGHT_EXIT, self._OnExitFightCb)
    CS.XGameEventManager.Instance:RegisterEvent(XEventId.EVENT_DLC_FIGHT_EXIT, self._OnExitFightCb)

    --单个文件下载完毕
    CS.XGameEventManager.Instance:RegisterEvent(CS.XEventId.EVENT_MT_DOWNLOAD_SINGLE_TASK_FINISH, self._OnSingleTaskFinishCb)

    --网络状态改变
    CS.XNetworkReachability.AddListener(self._OnNetworkReachabilityChangedCb)

    --主界面可以操作
    XEventManager.AddEventListener(XEventId.EVENT_FIRST_ENTER_UI_MAIN, self._OnLoginSuccessCb)

    --注销登录
    XEventManager.AddEventListener(XEventId.EVENT_LOGIN_UI_OPEN, self._OnLoginOutCb)
end

function XSubPackageAgency:RemoveEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_PRE_ENTER_FIGHT, self._OnPreEnterFightCb)

    CS.XGameEventManager.Instance:RemoveEvent(XEventId.EVENT_DLC_FIGHT_ENTER, self._OnPreEnterFightCb)
    CS.XGameEventManager.Instance:RemoveEvent(XEventId.EVENT_FIGHT_EXIT, self._OnExitFightCb)
    CS.XGameEventManager.Instance:RemoveEvent(XEventId.EVENT_DLC_FIGHT_EXIT, self._OnExitFightCb)

    --单个文件下载完毕
    CS.XGameEventManager.Instance:RemoveEvent(CS.XEventId.EVENT_MT_DOWNLOAD_SINGLE_TASK_FINISH, self._OnSingleTaskFinishCb)

    CS.XNetworkReachability.RemoveListener(self._OnNetworkReachabilityChangedCb)

    XEventManager.RemoveEventListener(XEventId.EVENT_FIRST_ENTER_UI_MAIN, self._OnLoginSuccessCb)

    --注销登录
    XEventManager.RemoveEventListener(XEventId.EVENT_LOGIN_UI_OPEN, self._OnLoginOutCb)
end

function XSubPackageAgency:SetDebugForceOpenSubpackage(value)
    if not IsDebugBuild then
        return
    end

    DebugForceOpenSubpackage = value
end

function XSubPackageAgency:IsOpen()
    if DebugForceOpenSubpackage then
        return true
    end
    return self._LaunchDlcManager.CheckSubpackageOpen()
end

--- 检查当前是否有下载任务正在进行
function XSubPackageAgency:IsDownloading()
    return self._IsSubpackageDownloading or XTool.IsNumberValid(self._DownloadingResId)
end

--- 下载确认同时检查等待队列；暂停且未排队的任务不算正在下载。
function XSubPackageAgency:HasDownloadTask()
    return self:IsDownloading() or not XTool.IsTableEmpty(self._ResDownloadQueue) or not XTool.IsTableEmpty(self._SubpackageDownloadQueue)
end

--- 所选的待下载Res都已在传输时，点击下载只提示当前资源状态。
function XSubPackageAgency:AreSelectedResDownloading(selectedResIds)
    local hasDownloadingRes = false
    for resId in pairs(selectedResIds) do
        if not self:CheckResDownloadSatisfied(resId) then
            if self._DownloadingResId ~= resId or self:IsResPausing(resId)
                or self:GetResourceItem(resId):GetState() ~= XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING then
                return false
            end
            hasDownloadingRes = true
        end
    end
    return hasDownloadingRes
end

--- UI打开时清理已不在调度器中的整包任务，资源完整性由子Res重新计算。
--- 用于UI打开时修正脏状态（如上次关闭UI后下载完成但实体状态未回退）
function XSubPackageAgency:SyncSubpackageStates()
    for subId, item in pairs(self._Model:GetSubpackageDict()) do
        if item:HasDownloadTask() then
            local isScheduled = self._DownloadingSubpackageId == subId or self._PausingSubpackageId == subId
            if not isScheduled then
                for _, queueId in ipairs(self._SubpackageDownloadQueue) do
                    if queueId == subId then
                        isScheduled = true
                        break
                    end
                end
            end
            if not isScheduled then
                item:Pause()
                item:UpdateAggregateState()
            end
        end
    end
end

function XSubPackageAgency:OpenUiMain(groupId)
    if not self:IsOpen() then
        return
    end

    XLuaUiManager.Open("UiDownLoadMain", groupId)
end

function XSubPackageAgency:RecordTryDownload(uiName)
    if not self:IsOpen() then
        return
    end
    local trance = debug.traceback()
    CS.XResourceManager.AddDebugTrance(uiName, trance)
end

--- 转换单位
---@param size number 文件大小，对应字节byte
---@return number, string 文件大小，对应单位
--------------------------
function XSubPackageAgency:TransformSize(size)
    local unit = "B"
    local num = size
    if num >= MIN_SIZE then
        unit = "KB"
        num = num / MIN_SIZE
    end

    if num >= MIN_SIZE then
        unit = "MB"
        num = num / MIN_SIZE
    end

    return math.ceil(num), unit
end

function XSubPackageAgency:GetSubpackageDownloadSize(subpackageId)
    local map = self._SubpackageFileSizeMap[subpackageId]
    if not map then return 0 end
    local size = 0
    for fileName, fileSize in pairs(map) do
        if self._LaunchDlcManager.IsNameDownloaded(fileName) then
            size = size + fileSize
        end
    end
    return size
end

function XSubPackageAgency:GetSubpackageTotalSize(subpackageId)
    local map = self._SubpackageFileSizeMap[subpackageId]
    if not map then return 0 end
    local size = 0
    for _, fileSize in pairs(map) do
        size = size + fileSize
    end
    return size
end

function XSubPackageAgency:GetResTotalSize(resId)
    local size = 0

    -- 字典表优化
    local dict = self._tempDict
    if not dict then
        dict = {}
        self._tempDict = dict
    else
        -- 清空字典表，准备复用
        for k in pairs(dict) do
            dict[k] = nil
        end
    end

    local indexInfo = self._ResIndexInfo[resId]
    if indexInfo then
        for _, info in pairs(indexInfo) do
            local fileName = info[1]
            --如果有同名文件只记录一次
            if not dict[fileName] then
                dict[fileName] = true
                size = size + info[3]
            end
        end
    end
    return size
end

--- 批量ResId总大小（跨ResId去重共享文件）
--- 用于涂装分包UI全选时显示准确的总大小
function XSubPackageAgency:GetResListTotalSize(resIdTable)
    local size = 0
    local dict = self._tempDict
    if not dict then
        dict = {}
        self._tempDict = dict
    else
        for k in pairs(dict) do
            dict[k] = nil
        end
    end

    for resId, _ in pairs(resIdTable) do
        local indexInfo = self._ResIndexInfo[resId]
        if indexInfo then
            for _, info in pairs(indexInfo) do
                local fileName = info[1]
                if not dict[fileName] then
                    dict[fileName] = true
                    size = size + info[3]
                end
            end
        end
    end
    return size
end

--- 按文件名统计Res文件大小，供预览总量和进度使用
function XSubPackageAgency:CreateResListSizeInfo(resIds)
    local fileSizeMap = {}
    local totalSize = 0
    for _, resId in ipairs(resIds) do
        local indexInfo = self._ResIndexInfo[resId]
        if indexInfo then
            for _, info in pairs(indexInfo) do
                local fileName = info[1]
                if not fileSizeMap[fileName] then
                    local fileSize = info[3]
                    fileSizeMap[fileName] = fileSize
                    totalSize = totalSize + fileSize
                end
            end
        else
            CS.XLog.Warning(string.format("XSubPackageAgency:ResId %d 没有索引信息", resId))
        end
    end
    return {
        FileSizeMap = fileSizeMap,
        TotalSize = totalSize,
    }
end

--- 按文件落盘状态计算已下载大小
function XSubPackageAgency:GetSizeInfoDownloadSize(sizeInfo)
    local downloadSize = 0
    for fileName, fileSize in pairs(sizeInfo.FileSizeMap) do
        if self._LaunchDlcManager.IsNameDownloaded(fileName) then
            downloadSize = downloadSize + fileSize
        end
    end
    return downloadSize
end

--- Res粒度开始下载
--------------------------
function XSubPackageAgency:AddResToDownload(resId, deferStart)
    if not self._IsResolve or not XTool.IsNumberValid(resId) then
        XLog.Error("XSubPackageAgency:AddResToDownload MissingIndex, id = " .. tostring(resId))
        return
    end
    local resItem = self._Model:GetResourceItem(resId)
    if resItem:IsStateEmpty() then return end
    if not self._ResIndexInfo[resId] then
        XLog.Error("XSubPackageAgency:AddResToDownload MissingIndex, id = " .. resId)
        return
    end
    if resItem:GetState() == nil or resItem:GetTotalSize() < 0 then
        XLog.Error("XSubPackageAgency:AddResToDownload InvalidResource, id = " .. resId)
        return
    end
    if self._UninstallDownloadRequests then
        table.insert(self._UninstallDownloadRequests, function() self:AddResToDownload(resId, deferStart) end)
        return
    end
    self._LaunchDlcManager.SetResDownloadRequest(resId)
    self._LaunchDlcManager.RemoveUninstalledResId(resId)
    if resItem:IsDownloadSatisfied() then return end
    -- XLog.Warning("SP/DN AddResToDownload", resId, self._ResDownloadQueue)
    if self._DownloadingResId == resId then
        -- [修复] 如果该res正在异步暂停中，缓存恢复请求而不是丢弃
        if self._PausingResId == resId then
            self._PendingResumeResId = resId
        end
        return
    end
    -- 队列去重：检查resId是否已在等待队列中
    for _, id in ipairs(self._ResDownloadQueue) do
        if id == resId then
            return
        end
    end
    self:InitSubpackageDownloadBuriedSpot(resId)
    resItem:PrepareDownload()
    table.insert(self._ResDownloadQueue, resId)
    if not deferStart then
        self:DoResDownload()
    end
end

function XSubPackageAgency:DoResDownload()
    -- XLog.Warning("SP/DN DoResDownload", self._DownloadingResId, self._ResDownloadQueue)
    if self._IsNotifyingResState then
        self._HasPendingResDownload = true
        return
    end
    if XTool.IsNumberValid(self._DownloadingResId) then
        return
    end

    -- [安全网] 清理残留的Res级暂停标记（回调可能被Sub级接管跳过）
    if self._PausingResId then
        self._PausingResId = nil
        self._PendingResumeResId = nil
    end

    -- 跳过已完成的res，用限次循环防止意外无限
    local maxLoop = #self._ResDownloadQueue
    for _ = 1, maxLoop do
        if XTool.IsTableEmpty(self._ResDownloadQueue) then
            break
        end
        -- [安全网] 完成通知的递归回调可能已启动下一个Res，避免重复启动
        if XTool.IsNumberValid(self._DownloadingResId) then
            return
        end
        local targetResId = self._ResDownloadQueue[1]
        table.remove(self._ResDownloadQueue, 1)

        local resItem = self._Model:GetResourceItem(targetResId)
        if resItem and not resItem:IsDownloadSatisfied() then
            if resItem:GetState() == nil or resItem:GetTotalSize() < 0 then
                XLog.Error("XSubPackageAgency:DoResDownload InvalidResource, id = " .. targetResId)
                return
            end
            if not self:InitDownloader(targetResId) then
                XLog.Error("XSubPackageAgency:DoResDownload task group not registered, resId:", targetResId)
                resItem:Pause()
                return
            end
            local taskGroup, addedCount = resItem:EnsureTaskGroupBuilt(self._ResIndexInfo[targetResId])
            if not resItem:HasDownloadTasks() then
                -- 所有文件均已落盘（可能已被其他分包/资源先下载），无需真实下载，直接完成收尾
                resItem:Complete()
                self._LaunchDlcManager.SetLaunchDownloadRecord(targetResId)
                HaruPlayerPrefs.Save()
                self:_NotifySubpackageResComplete(targetResId)
                -- 不return，继续循环处理队列中的下一个Res
            else
                if addedCount > 0 then
                    taskGroup.NotifyProgressChanged = handler(self, self.OnProgressUpdate)
                    local subpackageIds = self._Model:GetSubpackageIdByResId(targetResId)
                    for _, subpackageId in ipairs(subpackageIds or {}) do
                        local subpackageItem = self._Model._SubpackageDict[subpackageId]
                        if subpackageItem then
                            subpackageItem:InvalidateTaskGroupsCache()
                        end
                    end
                end
                resItem:StartDownload()
                self._DownloadingResId = targetResId
                self._DownloadCenter:StartById(targetResId)
                return
            end
        end
    end

    -- 队列已空或全部已完成，尝试启动下一个Sub
    self:StartSubpackageDownload()
end

function XSubPackageAgency:OnResDownloadRelease(callbackResId)
    -- XLog.Warning("SP/DN OnResDownloadRelease", callbackResId, self._ResDownloadQueue, self._PausingSubpackageId, self._DownloadingResId)

    if self._DownloadCenter then
        self._DownloadCenter:SetFailedTaskGroupMethod(2)
    end
    -- 优先使用回调传入的resId，兜底用_DownloadingResId（兼容历史调用）
    local releasedResId = callbackResId or self._DownloadingResId
    -- 记录下载完成 不然登录会变成热更新
    if self._DownloadingResId then
        local resItem = self._Model:GetResourceItem(self._DownloadingResId)
        if resItem:IsComplete() then
            self._LaunchDlcManager.SetLaunchDownloadRecord(self._DownloadingResId)
            HaruPlayerPrefs.Save()
        end
        self._DownloadingResId = nil
    end

    -- [修复] Res级暂停收口（对标Sub级的_PausingSubpackageId逻辑）
    if self._PausingResId and self._PausingResId == releasedResId then
        self._PausingResId = nil
        -- 检查是否有暂停窗口期内缓存的恢复请求
        if self._PendingResumeResId == releasedResId then
            self._PendingResumeResId = nil
            -- 暂停已完成，立即恢复下载（不派发PAUSE事件）
            self:AddResToDownload(releasedResId)
            return
        end
        -- 无待恢复请求，正常落入PAUSE终态
        local resItem = self._Model:GetResourceItem(releasedResId)
        if resItem and not resItem:IsComplete() then
            resItem:Pause()
        end
        XEventManager.DispatchEvent(XEventId.EVENT_RES_PAUSE_COMPLETE, releasedResId)
        -- 注意：不return，继续走下方队列逻辑（Res级暂停不阻塞其他Res的队列）
    end

    if XTool.IsNumberValid(self._PausingSubpackageId) then
        local pausedSubpackageId = self._PausingSubpackageId
        -- [修正] Sub pause 完成收口：确保该 sub 下所有非 COMPLETE 的 res 都稳定落成 PAUSE
        -- 防止 PREPARE_DOWNLOAD 残留导致 IsSubOrResDownloading 误判
        local pauseTemplate = self._Model:GetSubpackageTemplate(pausedSubpackageId)
        if pauseTemplate and pauseTemplate.ResIds then
            local resQueueSet = {}
            for _, qId in ipairs(self._ResDownloadQueue) do
                resQueueSet[qId] = true
            end
            for _, resId in ipairs(pauseTemplate.ResIds) do
                if resId ~= self._DownloadingResId and not resQueueSet[resId] then
                    local resItem = self._Model:GetResourceItem(resId)
                    if resItem then
                        local resState = resItem:GetState()
                        if not resItem:IsDownloadSatisfied()
                            and resState ~= XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
                            and resState ~= XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED
                            and resState ~= XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.NOT_DOWNLOAD then
                            resItem:Pause()
                        end
                    end
                end
            end
        end

        self:OnSubpackageDownloadRelease()
        return
    end

    -- 等待父分包处理完当前 Res 状态，再切换下一批任务组。
    if self._IsNotifyingResState then
        self._HasPendingResDownload = true
        return
    end
    -- 队列优先下载 Res。
    if not XTool.IsTableEmpty(self._ResDownloadQueue) then
        self:DoResDownload()
    else
        self:StartSubpackageDownload()
    end
end

--- hyx：整包启动或继续时，恢复包内已暂停的资源。
---@param subpackageId number 分包Id
--------------------------
function XSubPackageAgency:AddSubpackageToDownload(subpackageId)
    -- XLog.Warning("SP/DN AddSubpackageToDownload", subpackageId, self._IsSubpackageDownloading, self._SubpackageDownloadQueue)
    if not self:IsOpen() then
        return
    end
    local item = self._Model:GetSubpackageItem(subpackageId)
    if not item then return end
    if self._UninstallDownloadRequests then
        table.insert(self._UninstallDownloadRequests, function() self:AddSubpackageToDownload(subpackageId) end)
        return
    end
    self._UserDownloadResIds[subpackageId] = nil
    if not self._SubpackageDownloadQueue then
        self._SubpackageDownloadQueue = {}
    end

    -- 已齐或已入队也属于整包下载请求。
    self._LaunchDlcManager.SetSubPackageActive(subpackageId, true)

    if self._IsSubpackageDownloading and self._DownloadingSubpackageId == subpackageId then
        self:ResumePausedResInSubpackage(subpackageId)
        return
    end
    if item:IsComplete() then
        return
    end
    for _, id in ipairs(self._SubpackageDownloadQueue) do
        if id == subpackageId then
            return
        end
    end
    table.insert(self._SubpackageDownloadQueue, subpackageId)
    item:PrepareDownload()

    -- [修正] 清除陈旧的 Finished 标记（历史上完整下载过，但后来部分卸载导致不完整）
    if self._LaunchDlcManager.IsSubPackageFinished(subpackageId) then
        self._LaunchDlcManager.SetSubPackageFinished(subpackageId, false)
    end

    if not self._IsSubpackageDownloading and not self._IsShowingWifiTip and XTool.IsTableEmpty(self._ResDownloadQueue) then
        self:StartSubpackageDownload()
    end
    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_PREPARE, subpackageId)
end

--- [F5] 恢复指定Sub下所有被Fashion暂停的Res到下载队列
function XSubPackageAgency:ResumePausedResInSubpackage(subpackageId)
    local template = self._Model:GetSubpackageTemplate(subpackageId)
    if not template or not template.ResIds then return end
    for _, resId in ipairs(template.ResIds) do
        local resItem = self._Model:GetResourceItem(resId)
        if resItem
            and resItem:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
            and not resItem:IsComplete() then
            self:AddResToDownload(resId)
        end
    end
end

--- 将必要资源添加到下载队列
function XSubPackageAgency:AddNecessaryToDownload()
    --开始下载必要资源
    local subIds = self._Model:GetNecessarySubIds()
    for _, subId in ipairs(subIds) do
        self:AddSubpackageToDownload(subId)
    end
end

--- Subpackage粒度开始下载
--------------------------
function XSubPackageAgency:StartSubpackageDownload()
    -- XLog.Warning("SP/DN StartSubpackageDownload", self._SubpackageDownloadQueue)
    --没有需要下载的了
    if XTool.IsTableEmpty(self._SubpackageDownloadQueue) or XTool.IsNumberValid(self._DownloadingResId) then
        return
    end
    local isWifi = CS.XNetworkReachability.IsViaLocalArea()
    --wifi or 已经弹过提示
    if isWifi or self._TipDialog then
        self:DoSubpackageDownload()
        return
    end

    if self._IsShowingWifiTip then
        return
    end
    self._IsShowingWifiTip = true
    XUiManager.DialogTip(XUiHelper.GetText("TipTitle"), XUiHelper.GetText("DlcDownloadWIFIText"), nil, function()
        self:PauseAll()
        self._IsShowingWifiTip = false
    end, function()
        self._IsShowingWifiTip = false
        self._TipDialog = true
        self:DoSubpackageDownload()
    end)
end

--执行下载逻辑
function XSubPackageAgency:DoSubpackageDownload()
    -- XLog.Warning("SP/DN DoSubpackageDownload 1 ", self._SubpackageDownloadQueue, self._IsSubpackageDownloading, self._DownloadingSubpackageId)

    if not self:IsOpen() then
        return
    end
    if XTool.IsTableEmpty(self._SubpackageDownloadQueue) or self._IsSubpackageDownloading or XTool.IsNumberValid(self._DownloadingSubpackageId) then
        return
    end
    -- XLog.Warning("SP/DN DoSubpackageDownload 2 ", self._SubpackageDownloadQueue, self._IsSubpackageDownloading, self._DownloadingSubpackageId)

    -- Res级下载可能在等待期间补齐整包，已齐项不再启动空任务。
    for index = #self._SubpackageDownloadQueue, 1, -1 do
        local queuedSubpackageId = self._SubpackageDownloadQueue[index]
        local queuedItem = self._Model:GetSubpackageItem(queuedSubpackageId)
        queuedItem:UpdateAggregateState()
        if queuedItem:IsComplete() then
            table.remove(self._SubpackageDownloadQueue, index)
        end
    end
    if XTool.IsTableEmpty(self._SubpackageDownloadQueue) then
        self._IsDownloadGroup = false
        self:ChangeThread(true)
        return
    end

    local index = 1
    local subpackageId = self._SubpackageDownloadQueue[index]
    table.remove(self._SubpackageDownloadQueue, index)
    self._DownloadingSubpackageId = subpackageId
    self._IsSubpackageDownloading = true
    self:DoRecordSubpackageDoDownload(subpackageId)

    local item = self._Model:GetSubpackageItem(subpackageId)
    --更新状态
    -- XLog.Warning("SP/DN DoSubpackageDownload 3 ", subpackageId, item:GetState())
    item:StartDownload()
    -- XLog.Warning("SP/DN DoSubpackageDownload 4 ", subpackageId, item:GetState())
    --恢复下载状态
    self._IsPause = false
    --事件通知（无实际下载任务时可能同步完成）
    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_START, subpackageId)
    --开始下载
    item:StartResDownload()
end

--标记为暂停状态
function XSubPackageAgency:PauseSubpackageDownload(subpackageId)
    -- XLog.Warning("SP/DN PauseSubpackageDownload", subpackageId, self._SubpackageDownloadQueue)
    -- [修复] Sub级暂停接管时，清除Res级暂停标记，避免残留
    self._PausingResId = nil
    self._PendingResumeResId = nil
    local subpackageItem = self._Model:GetSubpackageItem(subpackageId)
    subpackageItem:PreparePause()
    self._IsPause = true
    local resIdList = self._Model:GetSubpackageTemplate(subpackageId).ResIds
    local removeIndices = {}
    local targetPauseResId = nil
    for i, resId in ipairs(resIdList) do
        for k, resIdInQueue in pairs(self._ResDownloadQueue) do
            if resId == resIdInQueue then
                table.insert(removeIndices, k)
            end
        end
        local resItem = self._Model:GetResourceItem(resId)
        if resItem:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING then
            targetPauseResId = resId
            -- XLog.Warning("SP/DN 暂停TG 0 ", targetPauseResId, resItem:GetTaskGroup().State)
        end
    end
    table.sort(removeIndices, function (a, b)
        return a < b
    end)

    -- [修正] 被从队列移除的 res，同步设为 PAUSE（不留 PREPARE_DOWNLOAD 脏状态）
    for i = #removeIndices, 1, -1 do
        local removedResId = self._ResDownloadQueue[removeIndices[i]]
        local removedResItem = self._Model:GetResourceItem(removedResId)
        if removedResItem and removedResItem:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PREPARE_DOWNLOAD then
            removedResItem:Pause()
        end
        table.remove(self._ResDownloadQueue, removeIndices[i])
    end
    -- 先设置暂停标记，PauseById 可能同步触发状态回调。
    self._PausingSubpackageId = subpackageId
    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_PREPARE, subpackageId)
    if self._DownloadCenter and targetPauseResId and self._RegisteredResTaskGroups[targetPauseResId] then
        self._Model:GetResourceItem(targetPauseResId):MarkTaskGroupPausePending()
        self._DownloadCenter:PauseById(targetPauseResId)
    else
        self:OnSubpackageDownloadRelease()
    end
end

-- 暂停必要资源下载
function XSubPackageAgency:PauseNecessaryDownload()
    local subIds = self._Model:GetNecessarySubIds()

    if not XTool.IsTableEmpty(subIds) then
        for _, subId in ipairs(subIds) do
            if subId == self._DownloadingSubpackageId then
                self:PauseSubpackageDownload(subId)
            else
                self:ProcessSubpackagePrepare(subId)
            end
        end
    end
end

--暂停队列中的所有下载
function XSubPackageAgency:PauseAll()
    if not self:IsOpen() then
        return
    end
    if self._IsSubpackageDownloading and XTool.IsNumberValid(self._DownloadingSubpackageId) then
        self:PauseSubpackageDownload(self._DownloadingSubpackageId)
    end
    local subpackageQueue = self._SubpackageDownloadQueue
    self._SubpackageDownloadQueue = {}
    for _, subId in pairs(subpackageQueue) do
        local item = self._Model:GetSubpackageItem(subId)
        item:Pause()
        item:UpdateAggregateState()
    end

    for _, resId in pairs(self._ResDownloadQueue) do
        local item = self._Model:GetResourceItem(resId)
        item:InitState()
    end
    self._ResDownloadQueue = {}

    self:ChangeThread(true)
    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_COMPLETE)
end

-- 分包暂停、完成或失败后，清理调度状态并继续下载队列。
function XSubPackageAgency:OnSubpackageDownloadRelease()
    if not self:IsOpen() then
        return
    end

    local releasedSubpackageId = self._DownloadingSubpackageId
    local pausedSubpackageId = self._PausingSubpackageId
    if XTool.IsNumberValid(pausedSubpackageId) then
        releasedSubpackageId = pausedSubpackageId
        self._TipDialog = false
    end

    if XTool.IsTableEmpty(self._SubpackageDownloadQueue) then
        self:ChangeThread(true)
    end

    self._IsSubpackageDownloading = false
    self._IsDownloadGroup = false
    self._DownloadingSubpackageId = 0
    self._PausingSubpackageId = 0
    self._PausingResId = nil
    self._PendingResumeResId = nil
    self._IsPause = false
    self._Downloader = nil

    -- 暂停或失败释放后，先落定Sub状态，再通知界面及推进其他任务。
    if XTool.IsNumberValid(releasedSubpackageId) then
        local item = self._Model:GetSubpackageItem(releasedSubpackageId)
        if not item:IsComplete() then
            item:Pause()
            item:UpdateAggregateState()
        end
    end
    if XTool.IsNumberValid(pausedSubpackageId) then
        XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_PAUSE, pausedSubpackageId)
    end

    if not XTool.IsNumberValid(self._DownloadingResId) then
        self:DoResDownload()
    end
end

--处理等待中
function XSubPackageAgency:ProcessSubpackagePrepare(subpackageId)
    if not self:IsOpen() then
        return
    end
    --等到暂停结束
    if self:IsSubpackagePausing() and self._PausingSubpackageId == subpackageId then
        return
    end
    local index
    --从下载队列里移除
    for idx, subId in pairs(self._SubpackageDownloadQueue) do
        if subId == subpackageId then
            index = idx
            break
        end
    end
    local item = self._Model:GetSubpackageItem(subpackageId)
    if index then
        table.remove(self._SubpackageDownloadQueue, index)
        item:Pause()
    end
    item:UpdateAggregateState()

    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_PREPARE, subpackageId)
end

--单个分包下载完毕
function XSubPackageAgency:OnSubpackageComplete(subpackageId)
    self._IsSubpackageDownloading = false
    -- local id = self._DownloadingSubpackageId
    local id = subpackageId
    self._CompleteIdCache = id
    self._DownloadingSubpackageId = 0

    -- 如果有相关任务 告诉服务端完成
    local subpackageCfg = self._Model:GetSubpackageTemplate(id)
    if subpackageCfg and XTool.IsNumberValid(subpackageCfg.DownloadTaskId) then
        self:RequestTask(subpackageCfg.DownloadTaskId)
    end

    -- XLog.Warning("SP/DN OnSubpackageComplete", id, self._SubpackageDownloadQueue, self._ResDownloadQueue)
    XUiManager.PopupLeftTip(XUiHelper.GetText("DlcDownloadCompleteTitle"), self._Model:GetSubPackageName(id))
    local item = self._Model:GetSubpackageItem(id)
    item:Complete()
    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_COMPLETE)

    if not self.IsSyncScene and self:CheckNecessaryComplete() then
        self.IsSyncScene = true
        XEventManager.DispatchEvent(XEventId.EVENT_PHOTO_SYNC_CHANGE_TO_MAIN)
    end

    --埋点
    self:DoRecordSubpackageComplete(id)
    XLog.Debug(string.format("[SubPackage] Subpackage(%s) Download Complete!", subpackageId))
    self._LaunchDlcManager.SetSubPackageFinished(subpackageId, true)
end

function XSubPackageAgency:OnProgressUpdate(progress, taskGrpId)
    local resItem = self._Model:GetResourceItem(taskGrpId)
    if resItem then
        if resItem:IsStateEmpty() then return end
        resItem:UpdateMaxProgress(progress)
        XEventManager.DispatchEvent(XEventId.EVENT_RES_UPDATE, taskGrpId, progress)
    end
    local subpackageIds = self._Model:GetSubpackageIdByResId(taskGrpId)
    if not XTool.IsTableEmpty(subpackageIds) then
        for _, subpackageId in pairs(subpackageIds) do
            local subpackageItem = self._Model:GetSubpackageItem(subpackageId)
            XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_UPDATE, subpackageId, subpackageItem:GetProgress())
        end
    end
end

-- [新增] 检查资源是否被其他分包占用
function XSubPackageAgency:IsResUsedByOtherProcessSubpackage(checkResId, excludeSubpackageId)
    local ownerSubIds = self._Model:GetSubpackageIdByResId(checkResId)
    if XTool.IsTableEmpty(ownerSubIds) then
        return false 
    end

    for _, subId in ipairs(ownerSubIds) do
        -- 排除当前正在卸载的这个分包
        if subId ~= excludeSubpackageId then
            -- 同一 Res 的请求不区分父包；只有其他父包需求才阻止整包卸载。
            if self._LaunchDlcManager.IsBaseAssetByResId(checkResId)
                or self._LaunchDlcManager.IsSubPackageActive(subId)
                or self._LaunchDlcManager.HasLegacyResDownloadKeep(checkResId) then
                return true
            end
        end
    end
    return false
end

-- 批量资源卸载接口（替代原 UninstallResourceById，复刻 UninstallSubpackageById 的稳定模式）
-- 单协程串行处理，每个 Res 之间无条件让帧，保证遮罩可见
function XSubPackageAgency:UninstallResourcesByIds(resIds, cb)
    if self:HasDownloadTask() then
        local request, subQueue, resQueue = {pcall(table.concat, resIds or {}, ", ")}, {pcall(table.concat, self._SubpackageDownloadQueue or {}, ", ")}, {pcall(table.concat, self._ResDownloadQueue or {}, ", ")}
        print(stringFormat("[XSubPackageAgency] 有下载任务，拒绝卸载 | request Res=[%s] | active Sub=%s Res=%s | queued Sub=[%s] Res=[%s]", request[1] and request[2] or "invalid ID list", (self._IsSubpackageDownloading and type(self._DownloadingSubpackageId) == "number") and tostring(self._DownloadingSubpackageId) or "-", (type(self._DownloadingResId) == "number" and self._DownloadingResId ~= 0) and tostring(self._DownloadingResId) or "-", subQueue[1] and subQueue[2] or "invalid ID list", resQueue[1] and resQueue[2] or "invalid ID list"))
        XUiManager.TipText("SubpackageUninstallRejectDownloading")
        return false
    end
    if resIds then
        local uninstallResIds = {}
        for _, resId in ipairs(resIds) do
            -- EMPTY 不参与卸载，不产生卸载记录。
            if not self._Model:GetResourceItem(resId):IsStateEmpty() then
                table.insert(uninstallResIds, resId)
            end
        end
        resIds = uninstallResIds
    end
    if not resIds or #resIds == 0 then
        if cb then cb() end
        return
    end

    if self._IsUninstalling then
        XLog.Warning("正在卸载资源，请稍候...")
        return false
    end

    -- 递增版本号，使旧协程失效
    self._UninstallVersion = self._UninstallVersion + 1
    local currentVersion = self._UninstallVersion

    self._IsUninstalling = true
    local downloadRequests = {}
    self._UninstallDownloadRequests = downloadRequests
    RunAsyn(function()
        XLog.Warning(string.format("[XSubPackageAgency] 开始批量卸载 ResIds 数量=%d", #resIds))

        local plans, orderedBatch = self:_PlanOrderedUninstall(resIds)
        for ordinal, resId in ipairs(resIds) do
            -- 版本号校验
            if self._UninstallVersion ~= currentVersion then
                XLog.Warning("[XSubPackageAgency] UninstallResourcesByIds 协程被取消")
                return
            end

            local cancelled = self:_UninstallResCore(resId, currentVersion, plans[ordinal], orderedBatch)
            if cancelled then return end

            -- 无条件让出一帧，保证遮罩可渲染（复刻 UninstallSubpackageById:979）
            asynWaitSecond(0)
            -- yield 恢复后再次校验
            if self._UninstallVersion ~= currentVersion then
                XLog.Warning("[XSubPackageAgency] UninstallResourcesByIds 协程被取消")
                return
            end

            -- 逐个刷新事件
            local affectedSubpackageIds = self._Model:GetSubpackageIdByResId(resId)
            if affectedSubpackageIds then
                for _, subId in ipairs(affectedSubpackageIds) do
                    local subItem = self._Model:GetSubpackageItem(subId)
                    if subItem then
                        XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_UPDATE, subId, subItem:GetProgress())
                        XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_PREPARE, subId)
                    end
                end
            end
            XEventManager.DispatchEvent(XEventId.EVENT_RES_UPDATE, resId, 0)
        end

        -- 最终校验
        if self._UninstallVersion ~= currentVersion then
            return
        end

        -- 卸载后销毁下载器，确保下次下载时重新创建并重新按需注册 TaskGroup
        self:_ResetDownloadCenter()

        self._IsUninstalling = false
        XLog.Warning("[XSubPackageAgency] 批量资源卸载完成")
        self._UninstallDownloadRequests = nil
        for _, request in ipairs(downloadRequests) do request() end
        if cb then cb() end
    end)
end

-- [重构] 分包卸载接口
function XSubPackageAgency:UninstallSubpackageById(subpackageId, cb)
    if not subpackageId or subpackageId <= 0 then return false end
    if self:HasDownloadTask() then
        local subQueue, resQueue = {pcall(table.concat, self._SubpackageDownloadQueue or {}, ", ")}, {pcall(table.concat, self._ResDownloadQueue or {}, ", ")}
        print(stringFormat("[XSubPackageAgency] 有下载任务，拒绝卸载 | request Sub=[%s] | active Sub=%s Res=%s | queued Sub=[%s] Res=[%s]", type(subpackageId) == "number" and tostring(subpackageId) or "-", (self._IsSubpackageDownloading and type(self._DownloadingSubpackageId) == "number") and tostring(self._DownloadingSubpackageId) or "-", (type(self._DownloadingResId) == "number" and self._DownloadingResId ~= 0) and tostring(self._DownloadingResId) or "-", subQueue[1] and subQueue[2] or "invalid ID list", resQueue[1] and resQueue[2] or "invalid ID list"))
        XUiManager.TipText("SubpackageUninstallRejectDownloading")
        return false
    end
    local template = self:GetSubpackageTemplate(subpackageId)
    local resIds = {}
    if template and template.ResIds then
        for _, resId in ipairs(template.ResIds) do
            -- EMPTY 不参与卸载，不产生卸载记录。
            if not self._Model:GetResourceItem(resId):IsStateEmpty() then
                table.insert(resIds, resId)
            end
        end
        if #resIds == 0 then
            if cb then cb() end
            return
        end
    end

    if self._IsUninstalling then
        XLog.Warning("正在卸载资源，请稍候...")
        return false
    end

    -- 递增版本号，使旧协程失效
    self._UninstallVersion = self._UninstallVersion + 1
    local currentVersion = self._UninstallVersion

    self._IsUninstalling = true
    local downloadRequests = {}
    self._UninstallDownloadRequests = downloadRequests
    RunAsyn(function()
        if not template or not template.ResIds then
            self._UninstallDownloadRequests = nil
            self._IsUninstalling = false
            if cb then cb() end
            return
        end

        local currentMusicInfo = XLuaAudioManager.GetCurrentMusicAudioInfo()
        local currentCueId = currentMusicInfo and currentMusicInfo.CueId
        local fallbackAlbumId = CS.XGame.ClientConfig:GetInt("MusicPlayerFallbackAlbumId")
        local fallbackAlbumCo = XMVCA.XMusicPlayer:COGetMusicPlayerAlbumCOByid(fallbackAlbumId)
        local fallbackCueId = fallbackAlbumCo and fallbackAlbumCo.CueId

        -- 卸载CD机分包且当前正在播放CD机音乐时，先切换到不依赖该分包的fallback音乐，再释放旧CueSheet
        if subpackageId == MUSIC_SUBPACKAGE_ID and XTool.IsNumberValid(currentCueId) and CS.XAudioManager.CheckCueIsCDMusic(currentCueId) and currentCueId ~= fallbackCueId then
            local oldCueSheetId = currentMusicInfo.CueSheetId
            if not XMVCA.XMusicPlayer:TryEnterFallbackForUninstall() then
                self._UninstallDownloadRequests = nil
                self._IsUninstalling = false
                XLog.Warning("[XSubPackageAgency] CD机分包卸载前切换fallback音乐失败")
                if cb then cb() end
                return
            end

            CS.XAudioManager.RemoveCueSheetById(oldCueSheetId)
            -- RemoveCueSheetById没有句柄释放完成回调，物理删除前让出一帧，为旧AudioInfo和CueSheet提供释放边界
            asynWaitSecond(0)
            if self._UninstallVersion ~= currentVersion then return end
        end

        XLog.Warning(string.format("[XSubPackageAgency] 开始协程卸载 SubpackageId=%d", subpackageId))

        local plans, orderedBatch = self:_PlanOrderedUninstall(resIds, subpackageId)
        for ordinal, resId in ipairs(resIds) do
            -- 版本号校验
            if self._UninstallVersion ~= currentVersion then
                XLog.Warning("[XSubPackageAgency] UninstallSubpackageById 协程被取消")
                return
            end

            local orderedFiles = plans and plans[ordinal]
            if not orderedFiles then
                XLog.Warning(string.format("跳过 ResId=%d", resId))
            else
                -- [关键] 直接调用 Core，因为它已经支持 yield，且当前已经在协程里
                local cancelled = self:_UninstallResCore(resId, currentVersion, orderedFiles, orderedBatch)
                if cancelled then return end

                -- Res 之间的额外休息（可选）
                asynWaitSecond(0)
                -- yield 恢复后再次校验
                if self._UninstallVersion ~= currentVersion then
                    XLog.Warning("[XSubPackageAgency] UninstallSubpackageById 协程被取消")
                    return
                end
            end
        end

        -- 最终校验
        if self._UninstallVersion ~= currentVersion then
            return
        end

        -- 统一刷新
        local item = self._Model:GetSubpackageItem(subpackageId)
        if item then
            XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_UPDATE, subpackageId, item:GetProgress())
            XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_PREPARE, subpackageId)
        end
        XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_COMPLETE)

        -- 卸载后销毁下载器，确保下次下载时重新创建并重新按需注册 TaskGroup
        self:_ResetDownloadCenter()

        self._IsUninstalling = false
        XLog.Warning("[XSubPackageAgency] 卸载完成")
        -- 用户卸载分包，标记为非激活状态
        self._LaunchDlcManager.SetSubPackageActive(subpackageId, false)
        self._LaunchDlcManager.SetSubPackageFinished(subpackageId, false)
        self._UninstallDownloadRequests = nil
        for _, request in ipairs(downloadRequests) do request() end
        if cb then cb() end
    end)
end

-- 按 Res 卸载顺序列出各阶段可删的物理文件。
function XSubPackageAgency:_PlanOrderedUninstall(resIds, subpackageId)
    local manager = self._LaunchDlcManager
    local uninstalled = {}
    local raw = CS.Haru.Sqlite.Storage.PlayerPrefs.GetString("KEY_UNINSTALLED_RESID_LIST", "")
    for token in string.gmatch(raw, "[^,]+") do
        local id = tonumber(token)
        if id then uninstalled[id] = true end
    end

    local position, plans = {}, {}
    for ordinal, resId in ipairs(resIds) do
        if not subpackageId or not self:IsResUsedByOtherProcessSubpackage(resId, subpackageId) then
            plans[ordinal] = {}
            if self._ResIndexInfo[resId] and not position[resId] then
                position[resId] = ordinal
            end
        end
    end

    local fileOwners = self:GetFileToResIds()
    local ownerBlockUntil, nameBlockUntil, scheduled = {}, {}, {}
    local function getOwnerBlockUntil(ownerId)
        local cached = ownerBlockUntil[ownerId]
        if cached ~= nil then return cached end
        local untilOrdinal = 0
        if not uninstalled[tonumber(ownerId)] then
            local keeps = manager.IsBaseAssetByResId(ownerId) or manager.HasResDownloadRequest(ownerId)
                or manager.HasLegacyResDownloadKeep(ownerId)
            if not keeps then
                for _, subId in ipairs(self._Model:GetSubpackageIdByResId(ownerId) or {}) do
                    if manager.IsSubPackageActive(subId) then keeps = true break end
                end
            end
            if keeps then untilOrdinal = position[ownerId] or math.huge end
        end
        ownerBlockUntil[ownerId] = untilOrdinal
        return untilOrdinal
    end

    local total = 0
    for ordinal, resId in ipairs(resIds) do
        local plan = plans[ordinal]
        if plan then
            for _, info in pairs(self._ResIndexInfo[resId] or {}) do
                local name = info[1]
                local untilOrdinal = nameBlockUntil[name]
                if untilOrdinal == nil then
                    untilOrdinal = 0
                    for _, ownerId in ipairs(fileOwners[name] or {}) do
                        untilOrdinal = math.max(untilOrdinal, getOwnerBlockUntil(ownerId))
                    end
                    nameBlockUntil[name] = untilOrdinal
                end
                -- 等最后一个保护它的 Res 释放后再删；本次不卸载的持有者继续保护。
                if untilOrdinal <= ordinal and not scheduled[name] then
                    plan[#plan + 1] = info
                    scheduled[name] = true
                    total = total + 1
                end
            end
        end
    end
    return plans, { total = total, threshold = math.ceil(total / ORDERED_DELETE_BATCH_PARTS), deleted = 0 }
end

-- [修复] 内部辅助：检查某个物理文件是否被"当前操作目标以外"的活跃资源占用
-- @param physicalFileName 物理文件名（hash名，即 info[1]），与 GetFileToResIds 的 key 维度一致
-- @param excludeResIds table 需要排除的资源ID列表（通常是当前要卸载的分包包含的所有ResId）
function XSubPackageAgency:_IsFileProtected(physicalFileName, excludeResIds)
    local owners = self:GetFileToResIds()[physicalFileName]
    if not owners then return false end

    for _, ownerResId in ipairs(owners) do
        -- 如果该 ownerResId 不在“排除列表”中（说明属于其他分包或独立资源）
        local isTargetRes = false
        for _, exId in ipairs(excludeResIds) do
            if ownerResId == exId then
                isTargetRes = true
                break
            end
        end

        -- 用户已卸载的 Res 不再保护残留共享文件。
        if not isTargetRes and not self._LaunchDlcManager.HasUninstalledResId(ownerResId) then
            if self._LaunchDlcManager.IsBaseAssetByResId(ownerResId)
                or self._LaunchDlcManager.HasResDownloadRequest(ownerResId)
                or self._LaunchDlcManager.HasLegacyResDownloadKeep(ownerResId) then
                return true
            end
            local ownerSubIds = self._Model:GetSubpackageIdByResId(ownerResId)
            for _, subId in ipairs(ownerSubIds or {}) do
                if self._LaunchDlcManager.IsSubPackageActive(subId) then
                    return true
                end
            end
        end
    end
    return false
end

-- [新增] 获取分包下所有实际_UninstallResCore删除时会删的文件
-- @param subpackageId 分包Id
-- @return table { [resId] = { "path1", "path2", ... } }
function XSubPackageAgency:GetUninstallableFileInfoBySubpackageId(subpackageId)
    local result = {}
    if not subpackageId or subpackageId <= 0 then return result end

    local template = self:GetSubpackageTemplate(subpackageId)
    if not template or not template.ResIds then return result end

    local currentSubResIds = template.ResIds

    for _, resId in ipairs(currentSubResIds) do
        local resItem = self._Model:GetResourceItem(resId)
        -- 只有本地确实存在的资源才需要统计
        if resItem and resItem:GetDownloadSize() > 0 then
            local indexInfo = self._ResIndexInfo[resId]
            if indexInfo then
                local deletableFiles = {}
                for assetPath, info in pairs(indexInfo) do
                    local physicalFileName = info[1]
                    -- 判定逻辑：传入物理文件名（与 GetFileToResIds 的 key 维度一致）
                    if not self:_IsFileProtected(physicalFileName, currentSubResIds) and CS.System.IO.File.Exists(self:GetSavePath(physicalFileName)) then
                        -- info[1] 通常是文件的全路径或相对路径名
                        table.insert(deletableFiles, info[1])
                    end
                end
                
                -- 如果该 Res 下有可删文件，存入结果
                if #deletableFiles > 0 then
                    result[resId] = deletableFiles
                end
            end
        end
    end

    return result
end

-- [F10 重构] 检查分包是否有可卸载的资源 (控制删除按钮显示)
-- 逻辑：状态为暂停或完成，且有真实下载过的 Res（排除共享文件假象）
function XSubPackageAgency:CheckSubpackageCanUninstall(subpackageId)
    if not subpackageId or subpackageId <= 0 then
        return false
    end

    local item = self._Model:GetSubpackageItem(subpackageId)
    if not item then
        return false
    end

    -- 1. 检查状态 (暂停 或 完成)
    local state = item:GetState()
    local STATE_ENUM = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE
    if state ~= STATE_ENUM.PAUSE and state ~= STATE_ENUM.COMPLETE then
        return false
    end

    -- 2. 检查是否有下载过的内容
    local downloadSize = item:GetDownloadSize()
    return downloadSize > 0
end

-- [新增] 核心卸载逻辑（私有，必须在协程中运行）
--- @param resId number 资源Id
function XSubPackageAgency:_UninstallResCore(resId, currentVersion, orderedFiles, orderedBatch)
    if self._Model:GetResourceItem(resId):IsStateEmpty() then return false end
    local indexInfo = self._ResIndexInfo[resId]
    if not indexInfo then return false end

    print(string.format("[Core] 开始执行物理删除 ResId=%d", resId))

    -- 1. 业务数据清理
    self._LaunchDlcManager.ClearDownloadRecord(resId)
    self._LaunchDlcManager.ClearResDownloadRequest(resId) -- 实际卸载时撤销下载意图。
    self._LaunchDlcManager.AddUninstalledResId(resId)
    local unistallResItem = self._Model:GetResourceItem(resId)
    unistallResItem:Uninstall()

    local affectedResIdSet = { [resId] = true }
    local fileToResIds = self:GetFileToResIds()

    for _, info in ipairs(orderedFiles) do
        local physicalFileName = info[1]
        local savePath = self:GetSavePath(physicalFileName)

        -- 3. 删除文件后清记录，避免重下时跳过已删除文件
        CS.XFileTool.DeleteFile(savePath)
        -- 已有共享文件删除后，其他引用者的大小和待下载清单也要重建。
        if self._LaunchDlcManager.IsNameDownloaded(physicalFileName) then
            for _, ownerResId in ipairs(fileToResIds[physicalFileName] or {}) do
                if self._Model._ResourceDict[ownerResId] then
                    affectedResIdSet[ownerResId] = true
                end
            end
        end
        self._LaunchDlcManager.SetDownloadedFile(physicalFileName, false)
        orderedBatch.deleted = orderedBatch.deleted + 1
        if orderedBatch.threshold > 0 and orderedBatch.deleted < orderedBatch.total
            and orderedBatch.deleted % orderedBatch.threshold == 0 then
            -- 按整包实际待删文件数分四批，跨 Res 累计；批间让出主线程供 UI 刷新，末批不额外等。
            asynWaitSecond(0)
            -- 版本号校验：重连/登出后旧协程应立即退出
            if currentVersion and self._UninstallVersion ~= currentVersion then
                XLog.Warning("[XSubPackageAgency] _UninstallResCore 协程被取消")
                return true -- true 表示被取消
            end
        end
    end

    -- 4. 重建当前 Res 和被共享文件删除影响的其他 Res。
    local affectedSubpackageIdSet = {}
    for affectedResId in pairs(affectedResIdSet) do
        self._Model:RemoveResCache(affectedResId)

        -- 通过父 Sub 重建文件信息，同时恢复其对新 Res 的引用。
        local subpackageIds = self._Model:GetSubpackageIdByResId(affectedResId)
        if subpackageIds then
            for _, subId in ipairs(subpackageIds) do
                local subItem = self._Model:GetSubpackageItem(subId)
                if subItem then
                    affectedSubpackageIdSet[subId] = true
                    for assetPath, info in pairs(self._ResIndexInfo[affectedResId]) do
                        subItem:InitFileInfo(assetPath, info, affectedResId)
                    end
                end
            end
        end

        local newResItem = self._Model:GetResourceItem(affectedResId)
        if newResItem then
            newResItem:FileInitComplete()
        end
    end

    -- 所有受影响 Res 就绪后，再统一刷新父 Sub。
    for subId in pairs(affectedSubpackageIdSet) do
        self._Model:GetSubpackageItem(subId):FileInitComplete()
    end
end

function XSubPackageAgency:ResolveResIndex()
    if not self:IsOpen() then
        return
    end
    if self._IsResolve then
        return
    end
    XLog.Warning("XSubPackageAgency:ResolveResIndex Start")

    for resId, indexInfo in pairs(self._ResIndexInfo) do
        if resId and resId > 0 then
            -- 原有的 Item 初始化逻辑
            local subpackageIds = self._Model:GetSubpackageIdByResId(resId)
            if not XTool.IsTableEmpty(subpackageIds) then
                for _, subpackageId in pairs(subpackageIds) do
                    local item = self._Model:GetSubpackageItem(subpackageId)
                    if item then
                        local fileSizeMap = self._SubpackageFileSizeMap[subpackageId]
                        if not fileSizeMap then
                            fileSizeMap = {}
                            self._SubpackageFileSizeMap[subpackageId] = fileSizeMap
                        end
                        for assetPath, info in pairs(indexInfo) do
                            fileSizeMap[info[1]] = info[3]
                            item:InitFileInfo(assetPath, info, resId)
                        end
                    end
                end
            else
                XLog.Error("XSubPackageAgency:ResolveResIndex subpackageIds is empty, resId:", resId)
            end
        end
    end

    self._IsResolve = self._Model:ResolveComplete()
    if self._IsResolve then
        local resIds = {}
        for resId in pairs(self._ResIndexInfo) do
            if resId > 0 then
                resIds[resId] = true
            end
        end
        -- 缺失键补无请求初值，不把已有文件进度当作下载意图。
        self._LaunchDlcManager.InitResDownloadRequests(resIds)
    end
    return self._IsResolve
end

-- 下载中心只能在初始化状态注册任务组；下一批 Res 切换下载中心。
---@param targetResId number 当前准备下载的 Res
---@return boolean 是否已注册目标任务组
function XSubPackageAgency:InitDownloader(targetResId)
    if self._DownloadCenter and self._RegisteredResTaskGroups
        and not self._RegisteredResTaskGroups[targetResId]
        and not self._CanRegisterResTaskGroups then
        self:_ResetDownloadCenter()
    end

    if not self._RegisteredResTaskGroups then
        self._DownloadCenter = self._DownloadCenter or XTool.CreateDownloadManager()
        self._DownloadCenter:SetThreadNumber(self._ThreadCount)
        self._RegisteredResTaskGroups = {}
        self._CanRegisterResTaskGroups = true
    end

    if self._CanRegisterResTaskGroups then
        self:_RegisterResTaskGroup(targetResId)
        for _, resId in ipairs(self._ResDownloadQueue) do
            self:_RegisterResTaskGroup(resId)
        end
        if next(self._RegisteredResTaskGroups) then
            self._DownloadCenter:Run()
            self._CanRegisterResTaskGroups = false
        end
    end
    return self._RegisteredResTaskGroups[targetResId] or false
end

--- 下载中心 Run 后不能注册；先登记任务组用于统计，首次启动时再填充任务
---@param resId number
function XSubPackageAgency:_RegisterResTaskGroup(resId)
    if self._RegisteredResTaskGroups[resId] then
        return
    end

    local resItem = self._Model:GetResourceItem(resId)
    -- 已完成的Res无需下载，跳过注册（其任务组可能已Release）
    if resItem:IsDownloadSatisfied() then
        return
    end

    if resItem:GetState() == nil or resItem:GetTotalSize() < 0 then
        XLog.Error("XSubPackageAgency:_RegisterResTaskGroup InvalidResource, id = " .. resId)
        return
    end
    local taskGroup = resItem:PrepareTaskGroupRegistration()

    taskGroup.NotifyStateChanged = handler(self, self.OnTaskGroupStateChanged)
    taskGroup.NotifyUrlDownloadFinish = function(url)
        self:OnSingleTaskFinishByUrl(url)
    end
    self._DownloadCenter:RegisterTaskGroup(taskGroup)
    if self._DownloadCenter:GetGroupById(resId) == taskGroup then
        self._RegisteredResTaskGroups[resId] = true
    end
end

--- 无需下载时，通知所属分包更新完成状态
---@param resId number
function XSubPackageAgency:_NotifySubpackageResComplete(resId)
    local subpackageIds = self._Model:GetSubpackageIdByResId(resId)
    if XTool.IsTableEmpty(subpackageIds) then return end

    for _, subpackageId in pairs(subpackageIds) do
        local subpackageItem = self._Model:GetSubpackageItem(subpackageId)
        if subpackageItem then
            subpackageItem:OnStateChanged(CSDownloadTaskGroupState.Complete)
        end
    end
end

--- 卸载或切换批次后重置下载中心
function XSubPackageAgency:_ResetDownloadCenter()
    if self._DownloadCenter then
        self._DownloadCenter:Clear()
        self._DownloadCenter = nil
    end
    for resId in pairs(self._RegisteredResTaskGroups or {}) do
        local resItem = self._Model._ResourceDict[resId]
        if resItem then
            resItem:ResetDownloadTasks(self._ResIndexInfo[resId])
        end
        local subpackageIds = self._Model:GetSubpackageIdByResId(resId)
        if subpackageIds then
            for _, subpackageId in ipairs(subpackageIds) do
                local subpackageItem = self._Model._SubpackageDict[subpackageId]
                if subpackageItem then
                    subpackageItem:InvalidateTaskGroupsCache()
                end
            end
        end
    end
    self._RegisteredResTaskGroups = nil
    self._CanRegisterResTaskGroups = false
end

function XSubPackageAgency:GetSavePath(fileName)
    return stringFormat("%s/%s/%s", self._DocumentFilePath, RES_FILE_TYPE.MATRIX_FILE, fileName)
end

function XSubPackageAgency:GetUrlPath(fileName, version)
    local DocumentUrl = self._ModuleUpdateInfo:GetUrlByVersion(version)
    return stringFormat("%s/%s/%s/%s", DocumentUrl, version, RES_FILE_TYPE.MATRIX_FILE, fileName)
end

function XSubPackageAgency:GetNecessarySubIds()
    return self._Model:GetNecessarySubIds()
end

--- 获取指定分包资源总大小
function XSubPackageAgency:GetSubPackageTotalSizeBySubId(subId)
    local subPackage = self:GetSubpackageItem(subId)

    if subPackage then
        return subPackage:GetTotalSize()
    else
        XLog.Error('找不到对应的分包资源数据，subId：' .. tostring(subId))
        return 0
    end
end

--- 获取指定分包资源已经下载部分的大小
function XSubPackageAgency:GetSubPackageDownloadSizeBySubId(subId)
    local subPackage = self:GetSubpackageItem(subId)

    if subPackage then
        return subPackage:GetDownloadSize()
    else
        XLog.Error('找不到对应的分包资源数据，subId：' .. tostring(subId))
        return 0
    end
end

function XSubPackageAgency:ChangeThread(isSingle)

    local count = isSingle and SingleThreadCount or MultiThreadCount

    if isSingle and self._IsSubpackageDownloading and self._ThreadCount == MultiThreadCount then
        XUiManager.TipText("QuitFullDownloadTip")
    end

    self._ThreadCount = count
    if self._DownloadCenter then
        self._DownloadCenter:SetThreadNumber(self._ThreadCount)
    end

    XEventManager.DispatchEvent(XEventId.EVENT_SUBPACKAGE_MULTI_COUNT_CHANGED)
end

function XSubPackageAgency:IsMultiThread()
    if not self._IsSubpackageDownloading then
        return false
    end
    return self._ThreadCount == MultiThreadCount
end

--正在切换线程数量
function XSubPackageAgency:IsChangingThread()
    if not self._IsSubpackageDownloading then
        return false
    end

    if not self._DownloadCenter then
        return false
    end
    return self._DownloadCenter:GetCurrentRunningTaskNumber() ~= self._ThreadCount
end

function XSubPackageAgency:OnTaskGroupStateChanged(taskGroupId, taskGroupState)
    local item = self._Model:GetResourceItem(taskGroupId)
    if item then
        local wasNotifyingResState = self._IsNotifyingResState
        self._IsNotifyingResState = true
        local success, err = pcall(item.OnTaskGroupStateChanged, item, taskGroupState)
        self._IsNotifyingResState = wasNotifyingResState
        if not success then
            error(err, 0)
        end
        if not wasNotifyingResState and self._HasPendingResDownload then
            self._HasPendingResDownload = false
            self:DoResDownload()
        end
    end
end

---判断分包是否下载完成
---@return boolean
function XSubPackageAgency:CheckSubpackageComplete(subpackageId)
    if not self:IsOpen() then
        return true
    end

    if type(subpackageId) ~= "number" then
        return true
    end

    --无需下载
    if subpackageId == XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.INVALID then
        return true
    elseif subpackageId == XEnumConst.SUBPACKAGE.CUSTOM_SUBPACKAGE_ID.NECESSARY then --检测必要资源
        return self:CheckNecessaryComplete()
    end

    local item = self._Model:GetSubpackageItem(subpackageId)
    if not item then
        return true
    end

    --当前分包未下载完
    if not item:IsComplete() then
        return false
    end
    local complete = true
    local template = self._Model:GetSubpackageTemplate(subpackageId)
    local bindIds = template.PreIds
    if XTool.IsTableEmpty(bindIds) then
        return complete
    end
    --检查当前分包绑定的分包是否下载完毕
    for _, bindId in ipairs(bindIds) do
        local item = self._Model:GetSubpackageItem(bindId)
        if item and not item:IsComplete() then
            complete = false
            break
        end
    end

    return complete
end

function XSubPackageAgency:SetHasResIdCheckStoryId(storyId)
    self._Model.HasResIdCheckStoryId[storyId] = true
end

function XSubPackageAgency:GetHasResIdCheckStoryId(storyId)
    return self._Model.HasResIdCheckStoryId[storyId]
end

function XSubPackageAgency:CheckResDownloadComplete(resId)
    if not self._IsResolve or not XTool.IsNumberValid(resId) or not self._ResIndexInfo[resId] then
        return false
    end
    local resItem = self._Model:GetResourceItem(resId)
    resItem:RefreshDownloadedFilesForCompletionCheck()
    local flag = resItem:IsStateComplete()
    return flag
end

function XSubPackageAgency:CheckResDownloadSatisfied(resId)
    if not self._IsResolve or not XTool.IsNumberValid(resId) then
        return false
    end
    local resItem = self._Model:GetResourceItem(resId)
    resItem:RefreshDownloadedFilesForCompletionCheck()
    local flag = resItem:IsDownloadSatisfied()
    return flag
end

--- 按当前平台视频地址反查共享文件的包外Res归属。
---@param videoId number
---@param logMissingOwners boolean 条件配置预期包外资源时，记录无归属警告
---@return number[]|nil resIds
---@return boolean success
function XSubPackageAgency:GetVideoResIds(videoId, logMissingOwners)
    -- 1. 按当前平台获取视频播放地址。
    local config = CS.XVideoManager.GetVideoConfig(videoId)
    local url = CS.XUiPc.XUiPcManager.IsPcMode() and config.VideoUrlPc or config.VideoUrl

    -- 2. 通过外部资源表取得物理文件名。
    local hasFile, fileInfo = CS.XResourceManager.ExternalUrlTable:TryGetValue(url)
    if not hasFile then
        XLog.Error("XSubPackageAgency:GetVideoResIds MissingFileKey, url = " .. url)
        return nil, false
    end

    -- 3. 包内视频没有包外Res归属，关卡批量检查正常跳过。
    local resIds = self:GetFileToResIds()[fileInfo.ResourceName]
    if not resIds and logMissingOwners then
        XLog.Warning("XSubPackageAgency:GetVideoResIds MissingResOwners, videoId = " .. videoId .. ", url = " .. url .. ", file = " .. fileInfo.ResourceName)
    end
    return resIds, true
end

-- 视频任一所属 Res 满足下载要求即可放行。
---@param skipMissingOwnersLog boolean|nil 关卡包含包内视频，不记无归属警告
---@return boolean downloaded
---@return number[]|nil pendingResIds 未下载视频的归属，反查失败时为空
function XSubPackageAgency:CheckVideoDownloadComplete(videoId, skipMissingOwnersLog)
    if not self:IsOpen() then
        return true
    end
    if not self._IsResolve then
        return false
    end
    local resIds, success = self:GetVideoResIds(videoId, not skipMissingOwnersLog)
    if not success then
        return false
    end
    if not resIds then
        return true
    end
    for _, resId in ipairs(resIds) do
        if self:CheckResDownloadSatisfied(resId) then
            return true
        end
    end
    return false, resIds
end

-- 检查关卡关联视频，任一所属Res满足下载要求即可放行。
function XSubPackageAgency:CheckStageIdListResIdListDownloadComplete(stageIdList, downloadedCb)
    if (not self:IsOpen()) or XMVCA.XSubPackage:GetDefaultSkipVideoPreloadDownloadTip() then
        if downloadedCb then downloadedCb() end
        return true
    end
    if not self._IsResolve then
        return false
    end

    -- 1. 关卡表只提供视频Id，按当前平台运行时反查Res。
    local videoIdSet = {}
    for _, stageId in ipairs(stageIdList) do
        local config = self._Model:GetStageVideoDependencyConfigByStageId(stageId)
        if config then
            for _, videoId in ipairs(config.VideoConfigIds) do
                videoIdSet[videoId] = true
            end
        end
    end

    -- 2. 已满足的视频直接放行，只把未满足的视频交给弹窗。
    local pendingVideoIds = {}
    for videoId, _ in pairs(videoIdSet) do
        local videoDownloaded, resIds = self:CheckVideoDownloadComplete(videoId, true)
        if not videoDownloaded then
            if not resIds then
                return false
            end
            table.insert(pendingVideoIds, videoId)
        end
    end

    -- 3. 弹窗按视频生成下载条目，任一归属满足即可放行。
    local allDownloaded = #pendingVideoIds == 0
    if allDownloaded then
        if downloadedCb then downloadedCb() end
    else
        XLuaUiManager.Open("UiVideoPreloadDownloadTip", pendingVideoIds, downloadedCb)
    end

    return allDownloaded
end


-- 检查必要资源是否下载完毕
function XSubPackageAgency:CheckNecessaryComplete()
    if not self:IsOpen() then
        return true
    end
    local complete = true
    local necessaryIds = self._Model:GetNecessarySubIds()
    for _, subpackageId in ipairs(necessaryIds) do
        local item = self._Model:GetSubpackageItem(subpackageId)
        if item and not item:IsComplete() then
            complete = false
            break
        end
    end
    return complete
end

--- 检查必要资源是否正在下载中
function XSubPackageAgency:CheckNecessaryDownloading()
    if not self:IsOpen() then
        return true
    end
    local downloading = false
    local necessaryIds = self._Model:GetNecessarySubIds()
    for _, subpackageId in ipairs(necessaryIds) do
        local item = self._Model:GetSubpackageItem(subpackageId)
        if item and item:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING then
            downloading = true
            break
        end
    end
    return downloading
end

--- 检查必要资源是否处于下载队列且未暂停
function XSubPackageAgency:CheckNecessaryIsReadyDownload()
    if not self:IsOpen() then
        return true
    end
    local isReady = false
    local necessaryIds = self._Model:GetNecessarySubIds()
    for _, subpackageId in ipairs(necessaryIds) do
        local item = self._Model:GetSubpackageItem(subpackageId)
        if item then
            if item:HasDownloadTask() then
                isReady = true
                break
            end
        end
    end
    return isReady
end

--- 检查必要资源是否处于暂停中
function XSubPackageAgency:CheckNecessaryIsPaused()
    if not self:IsOpen() then
        return true
    end
    local isPause = true
    local necessaryIds = self._Model:GetNecessarySubIds()
    for _, subpackageId in ipairs(necessaryIds) do
        local item = self._Model:GetSubpackageItem(subpackageId)
        if item then
            local state = item:GetState()
            
            if state ~= XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE and
                    state ~= XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.COMPLETE then
                isPause = false
                break
            end
        end
    end
    return isPause
end

function XSubPackageAgency:CheckAllComplete()
    if not self:IsOpen() then
        return true
    end
    local complete = true
    local groupIds = self._Model:GetGroupIdList()
    for _, groupId in pairs(groupIds) do
        local template = self._Model:GetGroupTemplate(groupId)
        for _, subpackageId in ipairs(template.SubPackageId) do
            local item = self._Model:GetSubpackageItem(subpackageId)
            if not item:IsComplete() then
                complete = false
                break
            end
        end
        if not complete then
            break
        end
    end

    return complete
end

--- 检查指定功能类型所需的分包是否已经全部下载完成
--- @param enterType any 功能入口类型，例如 XFunctionManager.FunctionName.MainLine
--- @param param any 附加参数，例如关卡id、角色id等
function XSubPackageAgency:CheckSubpackageDownloadByFunctionType(enterType, param)
    return self:CheckSubpackage(enterType, param, true)
end

function XSubPackageAgency:CheckSubpackage(enterType, param, ignorePopUi)
    -- 1. 功能未开启，直接放行
    if not self:IsOpen() then
        return true
    end

    local isChapter = enterType == XFunctionManager.FunctionName.MainLine or enterType == XFunctionManager.FunctionName.ShortStory or enterType == XFunctionManager.FunctionName.ExtralChapter
    -- 章节主页允许浏览，进入具体章节时再检查当前章资源。
    if isChapter and param == nil then
        return true
    end

    -- 2. 收集强Sub选项数据
    local subIds = self._Model:GetAllSubpackageIds(enterType, param)
    local hasStrongSub = false
    if not XTool.IsTableEmpty(subIds) then
        for _, subId in pairs(subIds) do
            if not self:CheckSubpackageComplete(subId) then
                hasStrongSub = true
                break
            end
        end
    end

    -- 3. 收集弱Sub选项数据
    local weakSubIds = self._Model:GetWeakSubpackageIds(enterType, param)
    local hasWeakSub = false
    if not XTool.IsTableEmpty(weakSubIds) then
        for _, subId in pairs(weakSubIds) do
            if not self:CheckSubpackageComplete(subId) then
                hasWeakSub = true
                break
            end
        end
    end

    -- 4. 收集散装涂装和当前章节Res（传入Sub的resIdSet用于去重）
    local subResIdSet = self:_BuildSubResIdSet(subIds, weakSubIds)
    local interceptConfig = self._Model:GetSubpackageInterceptConfig(enterType, param)
    local isWeakRes = interceptConfig and interceptConfig.IsWeakRes or false
    local fashionResIds, allFashionResIds = self:CollectFashionResIds(enterType, subResIdSet)
    local chapterResIds, allChapterResIds
    if isChapter then
        chapterResIds, allChapterResIds = {}, {}
        local resIdSet = {}
        -- 先展开章节组，再判断完成状态；本章齐全也必须检查关联章节。
        for _, key in ipairs(self._Model:GetChapterDownloadGroupKeys(enterType, param)) do
            local functionType = math.floor(key / 10000)
            local chapterConfigId = key % 10000
            local resId = self._Model:GetChapterDownloadResId(functionType, chapterConfigId)
            if not XTool.IsNumberValid(resId) then
                if IsDebugBuild then
                    XLog.Error(stringFormat("[章节下载配置错误] 找不到章节ResId, FunctionType=%s ChapterConfigId=%s", functionType, chapterConfigId))
                end
            elseif not resIdSet[resId] then
                resIdSet[resId] = true
                local isSatisfied = self:CheckResDownloadSatisfied(resId)
                if not subResIdSet[resId] then
                    allChapterResIds[#allChapterResIds + 1] = resId
                    if not isSatisfied then
                        chapterResIds[#chapterResIds + 1] = resId
                    end
                end
            end
        end
    end
    local hasFashionRes = not XTool.IsTableEmpty(fashionResIds)
    local hasChapterRes = not XTool.IsTableEmpty(chapterResIds)
    local hasExtraRes = hasFashionRes or hasChapterRes
    -- 章节和涂装同属散装Res，强弱都由入口IsWeakRes决定。
    local hasStrongExtraRes = hasExtraRes and not isWeakRes

    -- 5. 判断是否全部完成
    local hasAnyContent = hasStrongSub or hasWeakSub or hasExtraRes
    if not hasAnyContent then
        return true
    end

    -- 6. Debug日志
    if IsDebugBuild then
        local strSubId = XTool.IsTableEmpty(subIds) and "nil" or table.concat(subIds, ", ")
        local strWeakSubId = XTool.IsTableEmpty(weakSubIds) and "nil" or table.concat(weakSubIds, ", ")
        local strFashionRes = XTool.IsTableEmpty(fashionResIds) and "nil" or table.concat(fashionResIds, ", ")
        local strChapterRes = XTool.IsTableEmpty(chapterResIds) and "nil" or table.concat(chapterResIds, ", ")
        local log = stringFormat("[拦截] 类型:%s 参数:%s 强Sub:%s 弱Sub:%s 涂装Res:%s(weak=%s) ChapterRes:%s", enterType, param, strSubId, strWeakSubId, strFashionRes, tostring(isWeakRes), strChapterRes)
        XLog.Error(log)
    end

    -- 7. 如果参数要求忽略弹窗，则只检查强选项是否完成
    -- （弱选项不应拦截ignorePopUi=true的调用，如CheckSubpackageDownloadByFunctionType）
    if ignorePopUi then
        local hasStrong = hasStrongSub or hasStrongExtraRes
        return not hasStrong
    end

    -- 8. 构建checkResult
    local hasStrong = hasStrongSub or hasStrongExtraRes
    local checkResult = {
        subIds = subIds,
        weakSubIds = weakSubIds,
        extraResOptions = {},
        enterType = enterType,
        param = param,
        hasStrong = hasStrong,
    }

    -- 散装选项用 allResIds 展示完整容量和进度，resIds 只保留待下载项。
    if hasFashionRes then
        table.insert(checkResult.extraResOptions, {
            resType = 1,  -- 涂装Res
            resIds = fashionResIds,
            allResIds = allFashionResIds,
            isWeak = isWeakRes,
        })
    end

    if hasChapterRes then
        table.insert(checkResult.extraResOptions, {
            resType = 2,
            resIds = chapterResIds,
            allResIds = allChapterResIds,
            isWeak = isWeakRes,
        })
    end

    -- 8.5 防误配校验：强选项不应配置IgnoreInterput
    if IsDebugBuild then
        local sortedSubConfigs = self._Model:GetSortedSubModeConfigs()
        -- 选项1（强Sub）
        if hasStrongSub and #sortedSubConfigs >= 1 then
            local cfg = self._Model:GetDownloadPreviewControlConfig(sortedSubConfigs[1].Id)
            if cfg and cfg.IgnoreInterput then
                XLog.Error("[分包配置错误] 强选项(Id=" .. sortedSubConfigs[1].Id .. ")不应配置IgnoreInterput=1")
            end
        end
        -- 散装强Res
        if hasStrongExtraRes then
            for _, extraOpt in ipairs(checkResult.extraResOptions) do
                if not extraOpt.isWeak then
                    local ctrlId, cfg = self._Model:GetControlConfigByResType(extraOpt.resType)
                    if cfg and cfg.IgnoreInterput then
                        XLog.Error("[分包配置错误] 强选项(ResType=" .. extraOpt.resType .. ")不应配置IgnoreInterput=1")
                    end
                end
            end
        end
    end

    -- 9. 三层拦截决策：检查是否应该跳过弹窗
    if self:_ShouldSkipPreviewPopup(checkResult) then
        return true
    end

    -- 10. 触发拦截弹窗逻辑
    local checkTypeKey = self:_GenerateCheckTypeKey(enterType, {param})

    -- 记录本次登录触发次数
    self._CheckTypeCountThisLogin[checkTypeKey] = (self._CheckTypeCountThisLogin[checkTypeKey] or 0) + 1

    -- 记录本地缓存触发次数
    local playerId = XPlayer.Id
    local countCacheKey = "SubPackageCheckCount_" .. playerId .. "_" .. checkTypeKey
    local currentCount = XSaveTool.GetData(countCacheKey) or 0
    XSaveTool.SaveData(countCacheKey, currentCount + 1)

    -- 埋点并打开界面
    self:DoRecordIntercept(enterType, param)
    XLuaUiManager.Open("UiDownloadPreview", checkResult)

    return false
end

function XSubPackageAgency:CheckSubpackageByCvType(cvType)
    local isComplete = self:CheckCvDownload(cvType)
    if not isComplete then
        local subpackageIds = self._Model:GetAllSubpackageIds(XFunctionManager.FunctionName.CharacterVoice, cvType)
        if not XTool.IsTableEmpty(subpackageIds) then
            XLog.Warning(stringFormat("[Subpackage Intercept(CV)]:\n\tCVType:%s\tSubpackageIds:%s",
                    tostring(cvType), table.concat(subpackageIds, ", ")))
            local checkResult = {
                subIds = subpackageIds,
                weakSubIds = nil,
                extraResOptions = {},
                enterType = XFunctionManager.FunctionName.CharacterVoice,
                param = cvType,
                hasStrong = true,
            }
            XLuaUiManager.Open("UiDownloadPreview", checkResult)
        else
            isComplete = true
        end
    end
    return isComplete
end

function XSubPackageAgency:CheckCvDownload(cvType)
    if not self:IsOpen() then
        return true
    end

    local subId = self._Model:GetEntrySubpackageId(XFunctionManager.FunctionName.CharacterVoice, cvType)
    return self:CheckSubpackageComplete(subId)
end

function XSubPackageAgency:DownloadAllByGroup(groupId)
    if not self:IsOpen() then
        return
    end
    local template = self._Model:GetGroupTemplate(groupId)
    local subIds = template.SubPackageId
    local downloading = {}
    for _, subId in pairs(self._SubpackageDownloadQueue) do
        downloading[subId] = subId
    end
    local need = {}
    for _, subId in ipairs(subIds) do
        --没在正在下载的列表
        if not downloading[subId] then
            local item = self._Model:GetSubpackageItem(subId)
            --未下载完
            if not item:IsComplete() then
                table.insert(need, subId)
            end
        end
    end

    table.sort(need, function(a, b)
        return a < b
    end)
    for _, subId in ipairs(need) do
        self:StartSubpackageDownloadByUser(subId)
    end
    self._IsDownloadGroup = true
end

function XSubPackageAgency:IsNecessaryGroup(groupId)
    local template = self._Model:GetGroupTemplate(groupId)
    local subIds = template and template.SubPackageId or {}
    local subId = subIds[1]
    if not XTool.IsNumberValid(subId) then
        return false
    end
    local subT = self._Model:GetSubpackageTemplate(subId)
    return subT.Type == XEnumConst.SUBPACKAGE.SUBPACKAGE_TYPE.NECESSARY
end

---@return string
function XSubPackageAgency:GetDownloadingTip()
    if not self:IsOpen() then
        return
    end
    if not self._IsSubpackageDownloading and not XTool.IsNumberValid(self._CompleteIdCache) then
        return
    end
    local id
    if self._IsSubpackageDownloading then
        id = self._DownloadingSubpackageId
        return XUiHelper.GetText("DlcDownloadingItemText", self._Model:GetSubPackageName(id))
    else
        id = self._CompleteIdCache
        self._CompleteIdCache = nil
        return XUiHelper.GetText("DlcItemCompleteText", self._Model:GetSubPackageName(id))
    end
end

function XSubPackageAgency:GetWifiAutoState(groupId)
    if self:IsNecessaryGroup(groupId) then
        return self._LaunchDlcManager.IsSelectWifiAutoDownload()
    end
    return self._Model:GetWifiAutoSelect(groupId)
end

function XSubPackageAgency:SetWifiAutoState(groupId, value)
    if self:IsNecessaryGroup(groupId) then
        self._LaunchDlcManager.SetSelectWifiAutoDownloadValue(value)
    else
        self._Model:SaveWifiAutoSelect(groupId, value)
    end

    self:OnNetworkReachabilityChanged()
end

function XSubPackageAgency:OnPreEnterFight()

end

function XSubPackageAgency:OnExitFight()
    if not self._ErrorSubpackageId then
        return
    end
    self:ShowDownloadErrorDialog(self._ErrorSubpackageId)
    self._ErrorSubpackageId = nil

end

function XSubPackageAgency:MarkErrorDialogOnFight(subpackageId)
    self._ErrorSubpackageId = subpackageId
    self:PauseAll()
end

function XSubPackageAgency:DoDownloadError(subpackageId)
    --如果在战斗中
    if not CS.XFightInterface.IsOutFight then
        self:MarkErrorDialogOnFight(subpackageId)
        return
    end
    self:PauseAll()
    self:ShowDownloadErrorDialog(subpackageId)
end

function XSubPackageAgency:ShowDownloadErrorDialog(subpackageId)
    -- 固定弹窗打开时的选章范围；nil 表示整包，空表表示选章已全部取消。
    local resIds = self._UserDownloadResIds[subpackageId]
    self:ErrorDialog("FileManagerInitFileTableInGameDownloadError", nil, function()
        if resIds and #resIds == 0 then
            return
        end
        self:StartSubpackageDownloadByUser(subpackageId, resIds)
    end, nil, CsXApplication.GetText("Retry"))
end

function XSubPackageAgency:ErrorDialog(errorCode, cancelCb, confirmCb, cancelStr, confirmStr)

    cancelCb = cancelCb or function()
    end
    confirmCb = confirmCb or function()
    end

    CS.XTool.WaitCoroutine(CsXApplication.CoDialog(CsXApplication.GetText("Tip"),
            CsXApplication.GetText(errorCode), cancelCb, confirmCb, cancelStr, confirmStr))
end

function XSubPackageAgency:OnNetworkReachabilityChanged()
    if not self:IsOpen() then
        return
    end

    local notConnected = CS.XNetworkReachability.IsNotReachable()
    if notConnected and self._IsSubpackageDownloading then
        self:DoDownloadError(self._DownloadingSubpackageId)
        return
    end

    local isWifi = CS.XNetworkReachability.IsViaLocalArea()

    if isWifi then
        if self._IsUninstalling then return end
        local mainlineResIds = self._LaunchDlcManager.IsSelectWifiAutoDownloadMainline() and self._Model:GetClientConfigValue("WifiAutoDownloadMainlineResIds") or ""
        local handledResIds = {}
        -- 原 Wi-Fi 自动下载按已开启的分组排 Sub；必要资源勾选只控制必要组。
        local groupIds = self._Model:GetGroupIdList()
        for _, groupId in ipairs(groupIds) do
            if self:GetWifiAutoState(groupId) then
                self:DownloadAllByGroup(groupId)
                if mainlineResIds ~= "" then
                    -- 整组下载由上面的 DownloadAllByGroup 负责；这里仅记录本组覆盖的 ResId，供主线查重，不逐个发起下载。
                    for _, subId in ipairs(self._Model:GetGroupTemplate(groupId).SubPackageId) do
                        for _, resId in ipairs(self._Model:GetSubpackageTemplate(subId).ResIds) do
                            handledResIds[resId] = true
                        end
                    end
                end
            end
        end
        if mainlineResIds ~= "" then
            -- 当期主线独立按配置排 ResId，仅跳过本轮已选 Sub 覆盖项和列表重复项；未选 Sub 不参与去重。
            for _, value in ipairs(string.Split(mainlineResIds, "|")) do
                local resId = tonumber(value)
                if resId and resId > 0 and resId % 1 == 0 and not handledResIds[resId] then
                    handledResIds[resId] = true
                    self:AddResToDownload(resId)
                end
            end
            self._LaunchDlcManager.ClearSelectWifiAutoDownloadMainline()
        end
    else
        self:PauseAll()
    end
end

function XSubPackageAgency:OnLoginSuccess()
    self._BattleFashionTipDismissedThisLogin = false
    if not self:IsOpen() then
        return
    end
    -- 登录时 Wi-Fi 状态可能没有变化，仍需检查各组的自动下载设置
    if not CS.XNetworkReachability.IsViaLocalArea() then
        return
    end
    self:OnNetworkReachabilityChanged()
end

function XSubPackageAgency:OnLoginOut()
    if not self:IsOpen() then
        return
    end

    -- 递增版本号，使正在运行的卸载协程失效
    self._UninstallVersion = (self._UninstallVersion or 0) + 1
    self._UninstallDownloadRequests = nil
    self._IsUninstalling = false
    self._FashionModelFallbackMap = nil
    self._UserDownloadResIds = {}
    self._ErrorSubpackageId = nil
    self:PauseAll()
    self._SubpackageDownloadBuriedSpot = {}
end

function XSubPackageAgency:OnSingleTaskFinishByUrl(url)
    local fileName = XLaunchConst.GetFileName(url)
    self._LaunchDlcManager.SetDownloadedFile(fileName, true)
end

function XSubPackageAgency:OnSingleTaskFinish(eventName, args)
    -- 完整url
    local resourceName = args[0]
    self:OnSingleTaskFinishByUrl(resourceName)
end

function XSubPackageAgency:IsSubpackagePausing()
    return XTool.IsNumberValid(self._PausingSubpackageId)
end

--- Res级是否正在异步暂停中
function XSubPackageAgency:IsResPausing(resId)
    if resId then
        return self._PausingResId == resId
    end
    return self._PausingResId ~= nil
end

--是否为可选资源
function XSubPackageAgency:IsOptional(subpackageId)
    local template = self._Model:GetSubpackageTemplate(subpackageId)
    return template.Type == XEnumConst.SUBPACKAGE.SUBPACKAGE_TYPE.OPTIONAL
end

function XSubPackageAgency:CheckRedPoint()
    return self:CheckTaskRedPont()
end

function XSubPackageAgency:CheckTaskRedPont()
    local taskId = CS.XGame.ClientConfig:GetInt("SubpackageNecessaryTaskId")
    if not XTool.IsNumberValid(taskId) then
        return false
    end

    local taskData = XDataCenter.TaskManager.GetTaskDataById(taskId)
    if not taskData then
        return false
    end

    return taskData.State == XDataCenter.TaskManager.TaskState.Achieved
end

--选择基础包任务完成
function XSubPackageAgency:RequestSelectSubTask()
    --未选择基础包
    -- 1:基础资源 2:完整资源
    local downloadMode = self._LaunchDlcManager.IsFullDownload(CS.XInfo.Version) and 2 or 1
    if downloadMode == 2 then
        return
    end
    local taskId = CS.XGame.ClientConfig:GetInt("SubpackageTaskId")
    if not XTool.IsNumberValid(taskId) then
        return
    end

    self:RequestTask(taskId)
end

--必要资源下载完成任务完成
function XSubPackageAgency:RequestNecessaryTask(responseCb, faultCb)
    local taskId = CS.XGame.ClientConfig:GetInt("SubpackageNecessaryTaskId")
    if not XTool.IsNumberValid(taskId) then
        if faultCb then
            faultCb()
        end
        return
    end

    self:RequestTask(taskId, responseCb, faultCb)
end

--- 判断必要资源下载任务是否领取奖励
function XSubPackageAgency:CheckNecessaryTaskState(state)
    local taskId = CS.XGame.ClientConfig:GetInt("SubpackageNecessaryTaskId")
    
    if not XTool.IsNumberValid(taskId) then
        XLog.Error('判断必要资源下载任务是否领取奖励, 没有找到任务配置：SubpackageNecessaryTaskId')
        return false
    end
    
    local data = XDataCenter.TaskManager.GetTaskDataById(taskId)
    if not data then
        XLog.Error('必要资源下载任务数据不存在，taskId：'..tostring(taskId))
        return false
    end

    return data.State == state
end

function XSubPackageAgency:RequestTask(taskId, responseCb, faultCb)
    --分包未开放
    if not self:IsOpen() then
        return
    end

    local data = XDataCenter.TaskManager.GetTaskDataById(taskId)
    if not data then
        if faultCb then
            faultCb()
        end
        return
    end

    if data.State == XDataCenter.TaskManager.TaskState.Achieved
            or data.State == XDataCenter.TaskManager.TaskState.Finish then
        if faultCb then
            faultCb()
        end
        return
    end

    XDataCenter.TaskManager.RequestClientTaskFinish(taskId, responseCb, faultCb)
end

function XSubPackageAgency:GetSubpackageIdByResId(resId)
    return self._Model:GetSubpackageIdByResId(resId)
end

function XSubPackageAgency:GetSubpackageItem(subpackageId)
    return self._Model:GetSubpackageItem(subpackageId)
end

function XSubPackageAgency:GetResourceItem(resId)
    return self._Model:GetResourceItem(resId)
end

function XSubPackageAgency:GetSubpackageTemplate(subpackageId)
    return self._Model:GetSubpackageTemplate(subpackageId)
end

function XSubPackageAgency:GetAllResAndSubpackageItemDic()
    return self._Model._ResourceDict, self._Model._SubpackageDict
end

function XSubPackageAgency:SetDefaultSkipVideoPreloadDownloadTip(flag)
    self.DefaultSkipVideoPreloadDownloadTip = flag
end

function XSubPackageAgency:GetDefaultSkipVideoPreloadDownloadTip()
    return self.DefaultSkipVideoPreloadDownloadTip
end

---------------------------------------------------------
-- 打印所有 SubIndexInfo 数据（单条日志）
-- 结构：
-- ResId
--   - FileName | Size | Sha1
---------------------------------------------------------
function XSubPackageAgency:PrintAllSubIndexInfo()
    local indexInfo = self._ResIndexInfo
    if XTool.IsTableEmpty(indexInfo) then
        XLog.Warning("[分包Info][SubIndexInfo] EMPTY")
        return
    end

    local lines = {}
    lines[#lines + 1] = "================ [分包Info _ResIndexInfo数据] BEGIN ================"

    for resId, fileDict in pairs(indexInfo) do
        lines[#lines + 1] = string.format("ResId: %s", tostring(resId))

        if XTool.IsTableEmpty(fileDict) then
            lines[#lines + 1] = "  (Empty)"
        else
            for _, info in pairs(fileDict) do
                -- info = { fileName, sha1, size }
                local fileName = info[1]
                local sha1 = info[2]
                local size = info[3]

                lines[#lines + 1] = string.format(
                    "  - %s | Size: %s | Sha1: %s",
                    tostring(fileName),
                    tostring(size),
                    tostring(sha1)
                )
            end
        end
    end

    lines[#lines + 1] = "================ [分包Info][SubIndexInfo] END =================="

    -- 一次性输出，保证只有一条日志
    XLog.Warning(table.concat(lines, "\n"))
end

function XSubPackageAgency:PrintAllItemInfo()
    local resItemDic, subpackageItemDic = self:GetAllResAndSubpackageItemDic()
    local resItemString = "[分包Info Item数据]\nResInfo\n"
    local subPackageItemString = "\nSubpackageInfo\n"

    for _, item in pairs(resItemDic) do
        local formatted = string.format("ResId:%s, State:%s, TaskGropState:%s, DownloadSize:%s, TotalSize:%d, 进度:%s\n", 
        item._Id, item:GetState(), item:GetTaskGroup().State, item:GetDownloadSize(), item:GetTotalSize(), item:GetProgress())

        resItemString = resItemString .. formatted
    end

    for _, item in pairs(subpackageItemDic) do
        local formatted = string.format("SubpackageId:%s, State:%s, DownloadSize:%s, TotalSize:%s, 进度:%s\n", item._Id, item:GetState(), item:GetDownloadSize(), item:GetTotalSize(), item:GetProgress())
        subPackageItemString = subPackageItemString .. formatted
    end

    XLog.Warning(resItemString .. subPackageItemString)
end

-- 沿用80012：固定计划文件大小和首次起点；重试不重算，扩选只补新文件。
function XSubPackageAgency:InitSubpackageDownloadBuriedSpot(resId)
    for _, subpackageId in ipairs(self._Model:GetSubpackageIdByResId(resId) or {}) do
        local buriedSpot = self._SubpackageDownloadBuriedSpot[subpackageId]
        if not buriedSpot then
            buriedSpot = { StartTime = os.time(), Size = 0, Files = {} }
            self._SubpackageDownloadBuriedSpot[subpackageId] = buriedSpot
        end
        for _, info in pairs(self._ResIndexInfo[resId]) do
            local fileName = info[1]
            if not buriedSpot.Files[fileName] and not self._LaunchDlcManager.IsNameDownloaded(fileName) then
                buriedSpot.Files[fileName] = true
                buriedSpot.Size = buriedSpot.Size + info[3]
            end
        end
    end
end

function XSubPackageAgency:DoRecordSubpackageDoDownload(subpackageId)
    local subpackageItem = self:GetSubpackageItem(subpackageId)
    local dict = {}
    dict["subpackage_id"] = subpackageId
    dict["subpackage_totalSize"] = subpackageItem:GetTotalSize()
    dict["document_version"] = CS.XRemoteConfig.DocumentVersion
    dict["app_version"] = CS.XRemoteConfig.ApplicationVersion
    CS.XRecord.Record(dict, "80037", "SubpackageDoDownload")
end

function XSubPackageAgency:DoRecordSubpackageComplete(subpackageId)
    if not self._LaunchDlcManager then
        return
    end
    local buriedSpot = self._SubpackageDownloadBuriedSpot[subpackageId]
    self._SubpackageDownloadBuriedSpot[subpackageId] = nil
    local cost = buriedSpot and math.max(0, os.time() - buriedSpot.StartTime) or 0
    local dict = {
        speed = cost > 0 and math.floor(buriedSpot.Size / cost) or 0,
        cost = cost,
    }
    if self:IsOptional(subpackageId) then
        local subpackageItem = self:GetSubpackageItem(subpackageId)
        dict["subpackage_id"] = subpackageId
        dict["subpackage_totalSize"] = subpackageItem:GetTotalSize()
        dict["document_version"] = CS.XRemoteConfig.DocumentVersion
        dict["app_version"] = CS.XRemoteConfig.ApplicationVersion
        dict["role_id"] = XPlayer.Id
        dict["role_level"] = XPlayer.GetLevel()
        dict["cv_hk_complete"] = tostring(self:CheckCvDownload(XEnumConst.CV_TYPE.HK))
        dict["cv_en_complete"] = tostring(self:CheckCvDownload(XEnumConst.CV_TYPE.EN))
        dict["cv_jp_complete"] = tostring(self:CheckCvDownload(XEnumConst.CV_TYPE.JPN))
        CS.XRecord.Record(dict, "80034", "SubpackageOptional")
    else
        local stageInfo = XDataCenter.FubenManager.GetStageInfo(CheckStageId)
        dict["document_version"] = CS.XRemoteConfig.DocumentVersion
        dict["app_version"] = CS.XRemoteConfig.ApplicationVersion
        dict["role_id"] = XPlayer.Id
        dict["role_level"] = XPlayer.GetLevel()
        dict["pass_main_line"] = tostring(stageInfo.Passed)
        dict["subpackage_id"] = tostring(subpackageId)
        dict["necessary_complete"] = tostring(self:CheckNecessaryComplete())

        CS.XRecord.Record(dict, "80033", "SubpackageNecessary")
    end
end

function XSubPackageAgency:DoRecordIntercept(entryType, param)
    local dict = {}
    dict["document_version"] = CS.XRemoteConfig.DocumentVersion
    dict["app_version"] = CS.XRemoteConfig.ApplicationVersion
    dict["role_id"] = XPlayer.Id
    dict["role_level"] = XPlayer.GetLevel()
    dict["ui_name"] = XLuaUiManager.GetTopUiName()
    dict["entry_type"] = tostring(entryType or "empty")
    dict["param"] = tostring(param or "empty")
    CS.XRecord.Record(dict, "80035", "SubpackageIntercept")
end

function XSubPackageAgency:DoRecordDownloadError(fileName, fileSize)
    local dict = {}
    dict["file_name"] = fileName
    dict["file_size"] = fileSize
    dict["version"] = self._DocumentVersion
    dict["type"] = RES_FILE_TYPE.MATRIX_FILE

    CS.XRecord.Record(dict, "80007", "XFileManagerDownloadError")
end

--region 涂装分包相关接口

--- 获取涂装对应的资源Id
---@param fashionId number 涂装Id
---@return number 资源Id，无配置返回0
function XSubPackageAgency:GetFashionResId(fashionId)
    local config = self._Model:GetFashionDownloadConfig(fashionId)
    if config then
        return config.ResId
    end
    return 0
end

--- 构建涂装ModelId → 默认ModelId的反向映射表（懒加载）
function XSubPackageAgency:_BuildFashionModelFallbackMap()
    self._FashionModelFallbackMap = {}
    local allConfigs = self._Model:GetAllFashionDownloadConfigs()
    if not allConfigs then
        return
    end

    for fashionId, config in pairs(allConfigs) do
        local resId = config.ResId
        if XTool.IsNumberValid(resId) then
            -- fashionId → resourcesId → modelId
            local fashionTemplate = XDataCenter.FashionManager.GetFashionTemplate(fashionId)
            if fashionTemplate then
                local resourcesId = fashionTemplate.ResourcesId
                local modelId = XMVCA.XCharacter:GetCharResModel(resourcesId)

                if modelId then
                    -- fashionId → characterId → DefaultNpcFashtionId → defaultResourcesId → defaultModelId
                    local characterId = fashionTemplate.CharacterId
                    local charTemplate = XMVCA.XCharacter:GetCharacterTemplate(characterId, true)
                    if charTemplate and XTool.IsNumberValid(charTemplate.DefaultNpcFashtionId) then
                        local defaultResourcesId = XDataCenter.FashionManager.GetResourcesId(charTemplate.DefaultNpcFashtionId)
                        if defaultResourcesId then
                            local defaultModelId = XMVCA.XCharacter:GetCharResModel(defaultResourcesId)
                            if defaultModelId then
                                self._FashionModelFallbackMap[modelId] = {
                                    ResId = resId,
                                    DefaultModelId = defaultModelId,
                                }
                            end
                        end
                    end
                end
            end
        end
    end
end

--- 查询涂装modelId的回退modelId（供XModelManager底层拦截用）
--- 如果modelId对应未下载的涂装，返回默认皮肤的modelId；否则返回nil
---@param modelId string 模型ID
---@return string|nil 回退的默认modelId，nil表示不需要回退
function XSubPackageAgency:GetFashionModelFallback(modelId)
    if not self:IsOpen() then
        return nil
    end

    -- 懒加载反向表
    if not self._FashionModelFallbackMap then
        self:_BuildFashionModelFallbackMap()
    end

    local entry = self._FashionModelFallbackMap[modelId]
    if not entry then
        return nil
    end

    -- 满足下载要求就不需要回退
    if self:CheckResDownloadSatisfied(entry.ResId) then
        return nil
    end

    return entry.DefaultModelId
end

--- 设置战斗涂装未下载提示本次登录不再提示
---@param value boolean
function XSubPackageAgency:SetBattleFashionTipDismissed(value)
    self._BattleFashionTipDismissedThisLogin = value
end

--- 获取战斗涂装未下载提示是否本次登录不再提示
---@return boolean
function XSubPackageAgency:IsBattleFashionTipDismissed()
    return self._BattleFashionTipDismissedThisLogin
end

--- 涂装资源是否满足下载要求，无配置或功能关闭时放行。
---@param fashionId number 涂装Id
---@return boolean 是否满足下载要求（无配置或分包未开启时返回true）
function XSubPackageAgency:CheckFashionDownloaded(fashionId)
    if not self:IsOpen() then
        return true
    end
    local resId = self:GetFashionResId(fashionId)
    if not XTool.IsNumberValid(resId) then
        return true
    end
    return self:CheckResDownloadSatisfied(resId)
end

--- 获取涂装资源大小（格式化字符串）
---@param fashionId number 涂装Id
---@return string 格式化后的大小字符串
function XSubPackageAgency:GetFashionResSizeText(fashionId)
    local resId = self:GetFashionResId(fashionId)
    if not XTool.IsNumberValid(resId) then
        return "0MB"
    end
    local size = self:GetResTotalSize(resId)
    local num, unit = self:TransformSize(size)
    return string.format("%d%s", num, unit)
end

--- 下载涂装资源
---@param fashionId number 涂装Id
function XSubPackageAgency:DownloadFashionRes(fashionId)
    local resId = self:GetFashionResId(fashionId)
    if XTool.IsNumberValid(resId) then
        self:AddResToDownload(resId)
    end
end

--- 获取所有下载预览控制配置
---@return table<number, XTableUiDownloadPreviewControl>
function XSubPackageAgency:GetAllDownloadPreviewControlConfigs()
    return self._Model:GetAllDownloadPreviewControlConfigs()
end

function XSubPackageAgency:GetFashionDownloadDetailControl(fashionId)
    return self._Model:GetFashionDownloadDetailControl(fashionId)
end

function XSubPackageAgency:GetAllFashionDownloadConfigs()
    return self._Model:GetAllFashionDownloadConfigs()
end

--- 设置分包跳过热更自动补全标记
---@param subId number
---@param isSkip boolean
function XSubPackageAgency:SetSubPackageSkipAutoComplete(subId, isSkip)
    self._LaunchDlcManager.SetSubPackageSkipAutoComplete(subId, isSkip)
end

--- 检查分包是否跳过热更自动补全
---@param subId number
---@return boolean
function XSubPackageAgency:IsSubPackageSkipAutoComplete(subId)
    return self._LaunchDlcManager.IsSubPackageSkipAutoComplete(subId)
end

--region 章节下载相关接口

function XSubPackageAgency:GetChapterDownloadTabList()
    local chapterFunctionTypes = {
        XFunctionManager.FunctionName.MainLine,
        XFunctionManager.FunctionName.ShortStory,
        XFunctionManager.FunctionName.ExtralChapter,
    }
    local result = {}
    for _, functionType in ipairs(chapterFunctionTypes) do
        local config = self._Model:GetChapterDownloadConfig(functionType)
        if config then
            result[#result + 1] = config
        end
    end
    return result
end

function XSubPackageAgency:GetChapterDownloadResId(functionType, chapterConfigId)
    return self._Model:GetChapterDownloadResId(functionType, chapterConfigId)
end

function XSubPackageAgency:GetChapterDownloadViewModel(functionType, chapterConfigId)
    if functionType == XFunctionManager.FunctionName.MainLine
        or functionType == XFunctionManager.FunctionName.ShortStory then
        return XMVCA.XMainLine2:GetExhibitionViewModel(chapterConfigId)
    end
    if functionType == XFunctionManager.FunctionName.ExtralChapter then
        return XDataCenter.ExtraChapterManager:ExGetChapterViewModelByMainId(chapterConfigId)
    end
end

function XSubPackageAgency:GetChapterDownloadItemList(functionType)
    local config = self._Model:GetChapterDownloadConfig(functionType)
    if not config then
        return nil
    end

    local result = {}
    local chapterConfigIds = config.ChapterConfigIds
    local resIds = config.ResIds
    for index = 1, math.min(#chapterConfigIds, #resIds) do
        local chapterConfigId = chapterConfigIds[index]
        local resId = resIds[index]
        local viewModel = self:GetChapterDownloadViewModel(functionType, chapterConfigId)
        if viewModel then
            local control = self._Model:GetChapterDownloadDetailControl(functionType, chapterConfigId)
            local name = viewModel:GetName()
            local extraName = viewModel:GetExtralName()
            local icon = viewModel:GetIcon()
            if IsDebugBuild and (string.IsNilOrEmpty(name) or string.IsNilOrEmpty(icon)) then
                XLog.Error(stringFormat("[章节下载配置错误] 章节展示数据为空, FunctionType=%s ChapterConfigId=%s Name=%s Icon=%s",
                    tostring(functionType), tostring(chapterConfigId), tostring(name), tostring(icon)))
            end
            result[#result + 1] = {
                FunctionType = functionType,
                ChapterConfigId = chapterConfigId,
                ResId = resId,
                Name = name,
                ExtraName = extraName,
                Icon = icon,
                AutoDownload = control and control.AutoDownload or false,
                NotShow = control and control.NotShow or false,
            }
        elseif IsDebugBuild then
            XLog.Error(stringFormat("[章节下载配置错误] 无法解析章节ViewModel, FunctionType=%s ChapterConfigId=%s",
                tostring(functionType), tostring(chapterConfigId)))
        end
    end
    return result
end

--endregion

--- 用户主动开始下载，允许启动热更继续补全该分包
---@param subpackageId number
---@param resIds number[]|nil 为空时下载整个分包
function XSubPackageAgency:StartSubpackageDownloadByUser(subpackageId, resIds)
    if self._UninstallDownloadRequests then
        local requestedResIds = resIds and appendArray({}, resIds)
        table.insert(self._UninstallDownloadRequests, function() self:StartSubpackageDownloadByUser(subpackageId, requestedResIds) end)
        return
    end
    self._LaunchDlcManager.SetSubPackageSkipAutoComplete(subpackageId, false)
    if XTool.IsTableEmpty(resIds) then
        self:AddSubpackageToDownload(subpackageId)
        return
    end

    -- 合并同一分包尚未完成的选择，重试时保留前后两批。
    local requestResIds = {}
    local resIdSet = {}
    for _, resId in ipairs(self._UserDownloadResIds[subpackageId] or {}) do
        local resItem = self._Model:GetResourceItem(resId)
        if not resItem:IsDownloadSatisfied() then
            table.insert(requestResIds, resId)
            resIdSet[resId] = true
        end
    end
    for _, resId in ipairs(resIds) do
        if not resIdSet[resId] then
            table.insert(requestResIds, resId)
            resIdSet[resId] = true
        end
    end
    -- 已有整包下载流程时，保留整包重试范围。
    if not self._Model:GetSubpackageItem(subpackageId):HasDownloadTask() then
        self._UserDownloadResIds[subpackageId] = requestResIds
    end
    for _, resId in ipairs(resIds) do
        self:AddResToDownload(resId, true)
    end
    self:DoResDownload()
end

--- 用户主动取消下载，阻止启动热更继续补全该分包
---@param subpackageId number
---@param resIds number[]|nil
function XSubPackageAgency:CancelSubpackageDownloadByUser(subpackageId, resIds)
    if self._UninstallDownloadRequests then
        local requestedResIds = resIds and appendArray({}, resIds)
        table.insert(self._UninstallDownloadRequests, function() self:CancelSubpackageDownloadByUser(subpackageId, requestedResIds) end)
        return
    end
    local item = self._Model:GetSubpackageItem(subpackageId)
    if item:IsPrepare() then
        self:ProcessSubpackagePrepare(subpackageId)
    elseif item:HasDownloadTask() then
        self:PauseSubpackageDownload(subpackageId)
    end

    self:PauseResListDownload(resIds)
    -- 从重试范围移除取消项，避免其他章节失败时将它重新入队。
    local requestResIds = self._UserDownloadResIds[subpackageId]
    if requestResIds then
        local remainingResIds = {}
        local cancelledResIds = {}
        for _, resId in ipairs(resIds or requestResIds) do
            cancelledResIds[resId] = true
        end
        for _, resId in ipairs(requestResIds) do
            if not cancelledResIds[resId] then
                table.insert(remainingResIds, resId)
            end
        end
        self._UserDownloadResIds[subpackageId] = remainingResIds
    end
    self._LaunchDlcManager.SetSubPackageSkipAutoComplete(subpackageId, true)
end

--- 检查指定resId是否在下载队列或正在下载中
---@param resId number
---@return boolean
function XSubPackageAgency:IsResInDownloadQueue(resId)
    if self._DownloadingResId == resId then
        return true
    end
    for _, queueResId in ipairs(self._ResDownloadQueue) do
        if queueResId == resId then
            return true
        end
    end
    return false
end

--- 检查resId是否在等待队列中（不含正在下载的那个）
---@param resId number
---@return boolean
function XSubPackageAgency:IsResWaitingInQueue(resId)
    for _, queueResId in ipairs(self._ResDownloadQueue) do
        if queueResId == resId then
            return true
        end
    end
    return false
end

--- 获取Sub模式排序后的配置（代理层透传）
---@return table[]
function XSubPackageAgency:GetSortedSubModeConfigs()
    return self._Model:GetSortedSubModeConfigs()
end

--- 收集玩法关联的散装涂装，排除已归入Sub选项的Res。
---@param enterType number 入口类型（对应FunctionIdFashionRelative的FunctionId）
---@param subResIdSet table<number, boolean>|nil Sub选项已包含的resId集合，用于去重
---@return number[]|nil resIds 待下载的Res
---@return number[]|nil allResIds 选项包含的全部Res
function XSubPackageAgency:CollectFashionResIds(enterType, subResIdSet)
    if not enterType then
        return nil
    end

    -- 收集玩法关联配置（FunctionIdFashionRelative）
    local funcConfig = self._Model:GetFunctionIdFashionRelativeConfig(enterType)
    if not funcConfig or XTool.IsTableEmpty(funcConfig.FashionIds) then
        return nil
    end

    local resIds = {}
    local allResIds = {}
    local resIdDict = {}
    for _, fashionId in ipairs(funcConfig.FashionIds) do
        local resId = self:GetFashionResId(fashionId)
        if XTool.IsNumberValid(resId) then
            local isSatisfied = self:CheckResDownloadSatisfied(resId)
            -- 散装resId与Sub选项resId去重
            if subResIdSet and subResIdSet[resId] then
                if not isSatisfied then
                    XLog.Warning(stringFormat("[分包配置警告] 散装涂装resId=%d(fashionId=%d)与Sub选项resId重复，已从散装选项中去除", resId, fashionId))
                end
            elseif not resIdDict[resId] then
                resIdDict[resId] = true
                table.insert(allResIds, resId)
                if not isSatisfied then
                    table.insert(resIds, resId)
                end
            end
        end
    end

    if XTool.IsTableEmpty(resIds) then
        return nil
    end
    return resIds, allResIds
end

-- 暂停指定的resId列表（从下载队列移除）
function XSubPackageAgency:PauseResListDownload(resIdList)
    if XTool.IsTableEmpty(resIdList) then
        return
    end

    local resIdSet = {}
    for _, resId in ipairs(resIdList) do
        resIdSet[resId] = true
    end

    -- 情况A：resId在等待队列中，每个resId只移除一个匹配项，保留Sub级入队的副本
    local removedSet = {}
    for i = #self._ResDownloadQueue, 1, -1 do
        local queueResId = self._ResDownloadQueue[i]
        if resIdSet[queueResId] and not removedSet[queueResId] then
            local resItem = self._Model:GetResourceItem(queueResId)
            if resItem then
                resItem:Pause()
            end
            table.remove(self._ResDownloadQueue, i)
            removedSet[queueResId] = true
        end
    end

    -- 情况B：resId正在被下载（_DownloadingResId），通过PauseById暂停C#下载
    -- 先设置暂停标记；排队任务的 PauseById 会同步回调完成。
    if resIdSet[self._DownloadingResId] and self._DownloadCenter then
        local resId = self._DownloadingResId
        self._PausingResId = resId
        self._PendingResumeResId = nil -- 新的暂停请求清除之前的待恢复
        self._DownloadCenter:PauseById(resId)
    end
end

--- 构建Sub选项涉及的resId集合（用于散装Res去重）
---@param subIds table|nil 强Sub的subId列表
---@param weakSubIds table|nil 弱Sub的subId列表
---@return table<number, boolean> resId集合
function XSubPackageAgency:_BuildSubResIdSet(subIds, weakSubIds)
    local resIdSet = {}
    local function collectFromSubIds(ids)
        if XTool.IsTableEmpty(ids) then return end
        for _, subId in ipairs(ids) do
            local template = self._Model:GetSubpackageTemplate(subId)
            if template and template.ResIds then
                for _, resId in ipairs(template.ResIds) do
                    resIdSet[resId] = true
                end
            end
        end
    end
    collectFromSubIds(subIds)
    collectFromSubIds(weakSubIds)
    return resIdSet
end

--- 生成检测类型唯一key
function XSubPackageAgency:_GenerateCheckTypeKey(enterType, params)
    local paramsStr = params and table.concat(params, "_") or ""
    return tostring(enterType) .. "_" .. paramsStr
end

--- 三层拦截决策：检查是否应该跳过弹窗
---@param checkResult table CheckSubpackage组装的结果
---@return boolean 是否跳过弹窗
function XSubPackageAgency:_ShouldSkipPreviewPopup(checkResult)
    -- 1. 有强选项内容，必须弹窗
    if checkResult.hasStrong then
        return false
    end

    -- 2. 走到这里说明只有弱选项有内容
    local enterType = checkResult.enterType
    local param = checkResult.param
    local playerId = XPlayer.Id

    -- 3. 检查是否所有弱选项都已升级为"版本忽略选项"
    local allIgnored = true
    local weakControlIds = self:_CollectWeakControlIds(checkResult)

    if not XTool.IsTableEmpty(weakControlIds) then
        for _, controlId in ipairs(weakControlIds) do
            local config = self._Model:GetDownloadPreviewControlConfig(controlId)
            if config and config.IgnoreInterput then
                local cacheKey = "SubPackageIgnoreVersion_" .. playerId .. "_" .. tostring(enterType or "") .. "_" .. tostring(param or "") .. "_" .. controlId
                if not XSaveTool.GetData(cacheKey) then
                    allIgnored = false
                    break
                end
            else
                -- 该弱选项没有IgnoreInterput，不可能升级为版本忽略选项
                allIgnored = false
                break
            end
        end
    end

    if allIgnored and not XTool.IsTableEmpty(weakControlIds) then
        return true  -- 永久跳过
    end

    -- 4. 本次登录第二次同类型Check，跳过
    local checkTypeKey = self:_GenerateCheckTypeKey(enterType, {param})
    local countThisLogin = self._CheckTypeCountThisLogin[checkTypeKey] or 0
    if countThisLogin >= 1 then
        return true
    end

    return false
end

--- 收集checkResult中所有弱选项对应的controlId
---@param checkResult table
---@return table controlId列表
function XSubPackageAgency:_CollectWeakControlIds(checkResult)
    local controlIds = {}
    local controlIdSet = {}

    -- 弱Sub选项：取Sub模式中Order第二小的行（选项2）
    if not XTool.IsTableEmpty(checkResult.weakSubIds) then
        local sortedConfigs = self._Model:GetSortedSubModeConfigs()
        if #sortedConfigs >= 2 and not controlIdSet[sortedConfigs[2].Id] then
            controlIdSet[sortedConfigs[2].Id] = true
            table.insert(controlIds, sortedConfigs[2].Id)
        end
    end

    -- 散装Res弱选项：通过ResType匹配
    for _, extraOpt in ipairs(checkResult.extraResOptions or {}) do
        if extraOpt.isWeak then
            local controlId = self._Model:GetControlConfigByResType(extraOpt.resType)
            if controlId and not controlIdSet[controlId] then
                controlIdSet[controlId] = true
                table.insert(controlIds, controlId)
            end
        end
    end

    return controlIds
end

--endregion

--- [F5/F6辅助] 检查Sub是否曾被用户激活（持久化标记）
function XSubPackageAgency:IsSubpackageActivated(subpackageId)
    return self._LaunchDlcManager.IsSubPackageActive(subpackageId)
end

--- [F9/F4修正] 检查Sub是否已完成过下载（持久化标记）
function XSubPackageAgency:IsSubpackageFinished(subpackageId)
    return self._LaunchDlcManager.IsSubPackageFinished(subpackageId)
end

--- [F8] 检查指定 Sub 或其下的 Res 是否有正在下载中的
--- 用于 Main 卡片删除按钮的显隐判定（替代全局 IsDownloading）
function XSubPackageAgency:IsSubOrResDownloading(subpackageId)
    -- Sub级：正在下载 或 在等待队列中
    if self._DownloadingSubpackageId == subpackageId then return true end
    for _, queueId in ipairs(self._SubpackageDownloadQueue or {}) do
        if queueId == subpackageId then return true end
    end
    -- Res级：只检查当前正在下载的 Res 是否属于该 sub（不依赖 Res 实体状态，避免暂停后残留误判）
    if self._DownloadingResId then
        local template = self._Model:GetSubpackageTemplate(subpackageId)
        if template and template.ResIds then
            for _, resId in ipairs(template.ResIds) do
                if self._DownloadingResId == resId then return true end
            end
        end
    end
    return false
end

function XSubPackageAgency:SkipGMTest()
    if not IsDebugBuild or not IsSkipGMTest then
        return
    end
    local AsyncFunc = function(func)
        return coroutine.wrap(function(...)
            local _, res = pcall(func, ...)
            return res
        end)()
    end
    local SkipUiName = {
        ["UiCharacterSystemV2P6"] = true,
        ["SkipToCharacterV2P6"] = true,
        ["UiNewFuben"] = true,
        ["UiWelfare"] = true,
        ["UiBag"] = true,
        ["UiPurchase"] = true,
        ["UiTask"] = true,
    }
    AsyncFunc(function()
        local templates = XFunctionConfig.GetAllSkipFunctionalTemplate()
        for id, template in pairs(templates) do
            if not IsSkipGMTest then
                break
            end
            if template.Origin == XFunctionManager.SkipOrigin.Main
                    or template.Origin == XFunctionManager.SkipOrigin.ActivityUrl
                    or template.Origin == XFunctionManager.SkipOrigin.SonSystem
                    or template.Origin == XFunctionManager.SkipOrigin.Section
                    or template.Origin == XFunctionManager.SkipOrigin.Webpage
            then
                goto continue
            end
            if string.IsNilOrEmpty(template.UiName) or SkipUiName[template.UiName] then
                goto continue
            end
            local result = XFunctionManager.SkipInterface(id)
            if result == false then
                goto continue
            end
            print("[SkipGMTest]跳转成功, Id = " .. id)
            asynWaitSecond(1)
            if XFightUtil.IsFighting() then
                asynWaitSecond(9)
            end
            if template.Origin == XFunctionManager.SkipOrigin.Dormitory then
                asynWaitSecond(4)
            end
            if XFightUtil.IsFighting() then
                XFightUtil.ClearFight()
            end
            XLuaUiManager.RunMain()
            asynWaitSecond(0.2)
            ::continue::
        end
        XLog.Error("跳转测试结束！")
    end)
end

function XSubPackageAgency:IsSkipGMTest()
    return IsSkipGMTest
end

function XSubPackageAgency:ToggleSkipGMTest()
    IsSkipGMTest = not IsSkipGMTest
end

return XSubPackageAgency
