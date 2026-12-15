-- ======== AUTO FIELDS BEGIN ========
---@class XUiLoginRepair : XLuaUi
---@field TxtInfo UnityEngine.UI.Text
---@field BtnCancel XUiComponent.XUiButton
---@field BtnConfirm XUiComponent.XUiButton
---@field ImgBar UnityEngine.UI.Image
---@field TxtUpload UnityEngine.UI.Text
---@field PanelUpload UnityEngine.RectTransform
---@field TxtTips UnityEngine.UI.Text
---@field PanelScanResults UnityEngine.RectTransform
---@field ImgIconScanResultst1 UnityEngine.UI.Image
---@field ImgIconScanResultst2 UnityEngine.UI.Image
---@field TxScanResultstInfo UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========

--[[
    客户端修复弹窗（v7.1 需求，仅移动端）
    弹窗一共 7 个状态，同一时间只显示其中一个（Merging 是 Repairing 的子阶段）：
      1. ScanConfirm  扫描和修复提示        【取消】【确认】
      2. Scanning     扫描检测进度          不消耗流量 + 扫描中...（已扫描/总数）   【取消】
      3. ScanClean    扫描结果：没问题      所有文件均完整，无需修复              【确认】
      4. ScanDirty    扫描结果：有问题      检测到文件存在问题 + 需修复数量/大小  【暂不修复】【确认修复】
      5. Repairing    资源修复下载          进度/速度/预计剩余时间（不可取消，无按钮）
      6. Merging      资源合并              文件整理中...（已处理/总数，不可取消，无按钮）
      7. RepairDone   修复完成              所有文件已成功修复                    【确认】

    流程（修复 = 校验失败/缺失的资源补下载，资源清单与版本不变）：
      入口 -> 校验本地文件(FilesCheck) -> 失效文件加入下载列表(FilesCheckInvaildDownload)
           -> 管理器停在 TestPause，回调本界面展示扫描结果
           -> 【确认修复】下载补充(DownloadAb，下载器自带 sha1 校验)
           -> 临时目录整体合并到正式目录(FilesMerge，按文件数展示合并进度) -> 完成
      本文件只做“状态显示 + 按钮分发”，流程推进全部由 XModuleUpdateManager 负责。

    节点与需求对应（UiObject 自动绑定，禁止 Find/GetComponent）：
      TxtInfo              正文（扫描确认文案 / 修复中提示）
      TxtTips              提示行（扫描中“不消耗流量” / 修复中“预计剩余时间：xx:xx”）
      PanelUpload          进度区域（ImgBar 进度条 + TxtUpload 进度文案）
      PanelScanResults     结果区域（t1 正常图标 / t2 异常图标 + TxScanResultstInfo 结果文案）
      BtnConfirm           主按钮（确定 / 确认修复）
      BtnCancel            次按钮（取消 / 暂不修复）
      TxtTitle             标题（预制体未挂 UiObject，未绑定时不覆盖标题）
]]

local XUiLoginRepair = XLuaUiManager.Register(XLuaUi, "UiLoginRepair")

local CsTime = CS.UnityEngine.Time
local GetText = XUiHelper.GetText
local StringFormat = string.format
local MathMin = math.min
local MathMax = math.max
local MathFloor = math.floor
local TableInsert = table.insert
local TableRemove = table.remove
local Pairs = pairs

-- 需求中的 7 个显示状态（弹窗内部状态，非服务端状态）
---@enum XLoginRepairState
local XLoginRepairState = {
    None = 0,
    ScanConfirm = 1,    -- 扫描和修复提示
    Scanning = 2,       -- 扫描检测进度
    ScanClean = 3,      -- 扫描结果：没问题
    ScanDirty = 4,      -- 扫描结果：有问题
    Repairing = 5,      -- 资源修复下载
    Merging = 6,        -- 资源合并（Repairing 的子阶段）
    RepairDone = 7,     -- 客户端修复完成
}

-- 速度采样：滑动窗口，避免下载速度数值抖动
local SPEED_SAMPLE_WINDOW = 5
local SPEED_SAMPLE_INTERVAL = 1

local SIZE_UNIT = { "B", "KB", "MB", "GB" }
local SIZE_UNIT_MAX = #SIZE_UNIT

---字节数转显示文本（1034 -> "1.01 KB"，1048576 -> "1.00 MB"）
---@param size number
---@return string
local function FormatSize(size)
    size = MathMax(0, size or 0)
    local unitIndex = 1
    while size >= 1024 and unitIndex < SIZE_UNIT_MAX do
        size = size / 1024
        unitIndex = unitIndex + 1
    end
    if unitIndex >= 3 then
        return StringFormat("%0.2f %s", size, SIZE_UNIT[unitIndex])
    end
    return StringFormat("%0.0f %s", size, SIZE_UNIT[unitIndex])
end

---下载速度转显示文本（2411724 -> "2.30 MB/s"）
---@param speed number 字节/秒
---@return string
local function FormatSpeed(speed)
    return FormatSize(speed) .. "/s"
end

---剩余秒数转显示文本（35 -> "00:35"，3725 -> "01:02:05"）
---@param seconds number
---@return string
local function FormatRemainTime(seconds)
    if not seconds or seconds <= 0 then
        return "--:--"
    end
    seconds = MathFloor(seconds)
    local hour = MathFloor(seconds / 3600)
    local minute = MathFloor((seconds - hour * 3600) / 60)
    local second = seconds - hour * 3600 - minute * 60
    if hour > 0 then
        return StringFormat("%02d:%02d:%02d", hour, minute, second)
    end
    return StringFormat("%02d:%02d", minute, second)
end

-- region 生命周期

function XUiLoginRepair:OnAwake()
    self._State = XLoginRepairState.None
    self:RegisterComponentListeners()
end

function XUiLoginRepair:OnStart()
    -- 入口打开即进入需求 3.1.2「扫描和修复提示」
    self:ShowScanConfirm()
end

function XUiLoginRepair:OnEnable()
end

function XUiLoginRepair:OnDisable()
end

function XUiLoginRepair:OnDestroy()
    if self.XModuleUpdateManager then
        -- 中止可能仍在跑的校验/下载，再断开所有回调，避免回调到已销毁的界面
        self.XModuleUpdateManager:Abort()
        self.XModuleUpdateManager:SetCompleteCallback(nil)
        self.XModuleUpdateManager:SetProgressCallback(nil)
        self.XModuleUpdateManager:SetPauseCallback(nil)
        self.XModuleUpdateManager:SetMergeProgressCallback(nil)
        self.XModuleUpdateManager:ClearCache()
        self.XModuleUpdateManager:Clear()
        self.XModuleUpdateManager = nil
        collectgarbage("collect")
    end
    self._isScanning = false
    self._isRepairing = false
    self._SpeedSamples = nil
    self._RepairTotalSize = nil
    self._RepairDownloadedSize = nil
end

function XUiLoginRepair:RegisterComponentListeners()
    -- BtnConfirm = 主按钮（确定 / 确认修复），BtnCancel = 次按钮（取消 / 暂不修复）
    self:RegisterClickEvent(self.BtnCancel, self.OnBtnCancelClick)
    self:RegisterClickEvent(self.BtnConfirm, self.OnBtnConfirmClick)
end

-- endregion

-- region 状态显示

---@return number 当前显示状态 XLoginRepairState
function XUiLoginRepair:GetState()
    return self._State or XLoginRepairState.None
end

---1. 扫描和修复提示（需求 3.1.2）
---显示：标题 + 正文 + 【取消】【确认】
---数据接口：无（纯提示，点【确认】后进入扫描）
function XUiLoginRepair:ShowScanConfirm()
    self._State = XLoginRepairState.ScanConfirm
    self:SetTitle("UiLoginRepairTitleScanConfirm")
    self:SetInfoVisible(true, "UiLoginRepairInfoScanConfirm")
    self:SetTipsVisible(false)
    self:SetProgressPanelVisible(false)
    self:SetScanResultPanelVisible(false)
    self:SetButton(self.BtnCancel, true, GetText("CancelText"))
    self:SetButton(self.BtnConfirm, true, GetText("ConfirmText"))
end

---2. 扫描检测进度（需求 3.1.3）
---显示：标题 + “不消耗流量” + 扫描进度（已扫描/总数）+ 【取消】
---数据接口：扫描进度回调 -> UpdateScanProgress(scannedCount, totalCount)
function XUiLoginRepair:ShowScanning()
    self._State = XLoginRepairState.Scanning
    self:SetTitle("UiLoginRepairTitleScanning")
    self:SetInfoVisible(false)
    self:SetTipsVisible(false)
    self:SetProgressPanelVisible(true)
    self:SetScanResultPanelVisible(false)
    self:SetButton(self.BtnCancel, false)
    self:SetButton(self.BtnConfirm, true, GetText("CancelText"))
    self:UpdateScanProgress(0, 0)
end

---3. 扫描结果：没问题（需求 3.1.4）
---显示：标题 + 蓝色对勾 + “所有文件均完整，无需修复” + 【确认】
---数据接口：XModuleUpdateManager:GetMarkFileMap() 为空时进入本状态
function XUiLoginRepair:ShowScanResultClean()
    self._State = XLoginRepairState.ScanClean
    self:SetTitle("UiLoginRepairTitleScanResult")
    self:SetInfoVisible(false)
    self:SetTipsVisible(false)
    self:SetProgressPanelVisible(false)
    self:SetScanResultPanelVisible(true, false, GetText("UiLoginRepairInfoScanClean"))
    -- 需求 3.1.4：结果页只有一个【确定】，与扫描进度页的按钮位置保持一致
    self:SetButton(self.BtnConfirm, true, GetText("ConfirmText"))
    self:SetButton(self.BtnCancel, false)
end

---4. 扫描结果：有问题（需求 3.1.5）
---显示：标题 + 橙色感叹号 + 异常提示 + 需修复数量 + 需下载大小 + 【暂不修复】【确认修复】
---数据接口：
---  需修复数量 XModuleUpdateManager:GetMarkFileMap() 的 key 数量
---  需下载大小 无效文件在索引表中的 size 之和（外部算好可直接传参覆盖）
---@param repairFileCount number|nil 需修复文件数量，不传则由管理器扫描结果统计
---@param downloadSize number|nil 需下载字节数，不传则由管理器扫描结果统计
function XUiLoginRepair:ShowScanResultDirty(repairFileCount, downloadSize)
    self._State = XLoginRepairState.ScanDirty
    repairFileCount = repairFileCount or 0
    downloadSize = downloadSize or 0
    self._RepairFileCount = repairFileCount
    self._RepairDownloadSize = downloadSize

    -- 文案表里是 %s 占位，必须 string.format 填充
    local resultText = StringFormat("%s\n%s\n%s",
        GetText("UiLoginRepairInfoScanDirty"),
        StringFormat(GetText("UiLoginRepairInfoFileCount"), repairFileCount),
        StringFormat(GetText("UiLoginRepairInfoDownloadSize"), FormatSize(downloadSize)))

    self:SetTitle("UiLoginRepairTitleScanResult")
    self:SetInfoVisible(false)
    self:SetTipsVisible(false)
    self:SetProgressPanelVisible(false)
    self:SetScanResultPanelVisible(true, true, resultText)
    self:SetButton(self.BtnConfirm, true, GetText("UiLoginRepairBtnRepair"))
    self:SetButton(self.BtnCancel, true, GetText("UiLoginRepairBtnGiveUp"))
end

---5. 资源修复下载（需求 3.1.6）
---显示：标题 + 修复中提示 + 进度/速度/预计剩余时间；下载中不可取消，两个按钮都隐藏
---数据接口：下载进度回调 -> UpdateRepairProgress(downloadedSize, totalSize, speed, remainSeconds)
---@param totalSize number|nil 需下载总字节数，不传则沿用扫描结果统计值
function XUiLoginRepair:ShowRepairing(totalSize)
    self._State = XLoginRepairState.Repairing
    self._RepairTotalSize = totalSize or self._RepairDownloadSize or 0
    self._RepairDownloadedSize = 0
    self:ResetSpeedSampler()

    self:SetTitle("UiLoginRepairTitleRepairing")
    self:SetInfoVisible(true, "UiLoginRepairInfoRepairing")
    -- 提示行改为显示“预计剩余时间”，具体文本由 UpdateRepairProgress 刷新
    self:SetTipsVisible(false)
    self:SetProgressPanelVisible(true)
    self:SetScanResultPanelVisible(false)
    -- 下载中不可取消：两个按钮都隐藏
    self:SetButton(self.BtnCancel, false)
    self:SetButton(self.BtnConfirm, false)
    self:UpdateRepairProgress(0, self._RepairTotalSize)
end

---5.1 资源合并（Repairing 的子阶段：下载完成后把临时目录整体合并回正式目录）
---显示：标题 + 修复中提示 + 文件处理进度；与下载阶段一致，不可取消
---数据接口：合并进度回调 -> UpdateMergeProgress(processedCount, totalCount)
---@param totalCount number|nil 需合并的文件总数
function XUiLoginRepair:ShowMerging(totalCount)
    self._State = XLoginRepairState.Merging
    self:SetTitle("UiLoginRepairTitleRepairing")
    self:SetInfoVisible(true, "UiLoginRepairInfoRepairing")
    self:SetTipsVisible(false)
    self:SetProgressPanelVisible(true)
    self:SetScanResultPanelVisible(false)
    -- 合并中不可取消：两个按钮都隐藏
    self:SetButton(self.BtnCancel, false)
    self:SetButton(self.BtnConfirm, false)
    self:UpdateMergeProgress(0, totalCount)
end

---6. 客户端修复完成（需求 3.1.7）
---显示：标题 + 绿色对勾 + “所有文件已成功修复” + 【确认】
---数据接口：修复完成回调（XModuleUpdateManager:SetCompleteCallback）触发
function XUiLoginRepair:ShowRepairDone()
    self._State = XLoginRepairState.RepairDone
    self:SetTitle("UiLoginRepairTitleRepairDone")
    self:SetInfoVisible(true, "UiLoginRepairInfoRepairDone")
    self:SetTipsVisible(false)
    self:SetProgressPanelVisible(false)
    self:SetScanResultPanelVisible(false)
    -- 需求 3.1.7：完成页只有一个【确定】
    self:SetButton(self.BtnConfirm, true, GetText("ConfirmText"))
    self:SetButton(self.BtnCancel, false)
    self._RepairTotalSize = nil
end

-- endregion

-- region 显示设置

---标题（预制体需在 TxtTitle 上挂 UiObject 才能动态刷新，未绑定时保留预制体默认标题）
---@param textId string
---@param ... any
function XUiLoginRepair:SetTitle(textId, ...)
    if not self.TxtTitle then
        return
    end
    self.TxtTitle.text = GetText(textId, ...)
end

---正文显隐与文案
---@param visible boolean
---@param textId string|nil 可见时显示的文案 Id
---@param ... any 文案参数
function XUiLoginRepair:SetInfoVisible(visible, textId, ...)
    self.TxtInfo.gameObject:SetActiveEx(visible)
    if visible and textId then
        self.TxtInfo.text = GetText(textId, ...)
    end
end

---提示行显隐与文案
---@param visible boolean
---@param text string|nil 可见时显示的文本内容
function XUiLoginRepair:SetTipsVisible(visible, text)
    self.TxtTips.gameObject:SetActiveEx(visible)
    if visible and text then
        self.TxtTips.text = text
    end
end

---进度区域（进度条 + 进度文案）显隐
---@param visible boolean
function XUiLoginRepair:SetProgressPanelVisible(visible)
    self.PanelUpload.gameObject:SetActiveEx(visible)
end

---结果区域显隐：hasProblem=true 显示橙色感叹号图标，false 显示蓝色对勾图标
---@param visible boolean
---@param hasProblem boolean|nil
---@param text string|nil 结果文案
function XUiLoginRepair:SetScanResultPanelVisible(visible, hasProblem, text)
    self.PanelScanResults.gameObject:SetActiveEx(visible)
    if not visible then
        return
    end
    self.ImgIconScanResultst1.gameObject:SetActiveEx(hasProblem)
    self.ImgIconScanResultst2.gameObject:SetActiveEx(not hasProblem)
    if text then
        self.TxScanResultstInfo.text = text
    end
end

---按钮显隐与文本
---@param btn XUiComponent.XUiButton
---@param visible boolean
---@param text string|nil 可见时显示的按钮文本
function XUiLoginRepair:SetButton(btn, visible, text)
    if not btn then
        return
    end
    btn.gameObject:SetActiveEx(visible)
    if visible and text then
        btn:SetName(text)
    end
end

-- endregion

-- region 进度刷新（由数据层调用）

---扫描进度刷新（需求 3.1.3）
---@param scannedCount number 已扫描文件数
---@param totalCount number 需扫描文件总数
function XUiLoginRepair:UpdateScanProgress(scannedCount, totalCount)
    scannedCount = MathMax(0, MathFloor(scannedCount or 0))
    totalCount = MathMax(0, MathFloor(totalCount or 0))
    local ratio = 0
    if totalCount > 0 then
        ratio = MathMin(1, scannedCount / totalCount)
    end
    self.ImgBar.fillAmount = ratio
    self.TxtUpload.text = StringFormat(GetText("UiLoginRepairInfoScanning"), scannedCount, totalCount)
end

---修复下载进度刷新（需求 3.1.6）
---@param downloadedSize number 已下载字节数
---@param totalSize number 需下载总字节数
---@param speed number|nil 下载速度（字节/秒），不传则按进度采样计算
---@param remainSeconds number|nil 预计剩余秒数，不传则按速度换算
function XUiLoginRepair:UpdateRepairProgress(downloadedSize, totalSize, speed, remainSeconds)
    downloadedSize = MathMax(0, downloadedSize or 0)
    totalSize = MathMax(0, totalSize or 0)

    if not speed then
        speed = self:_SampleSpeed(downloadedSize)
    end
    if not remainSeconds then
        remainSeconds = 0
        if speed > 0 and totalSize > downloadedSize then
            remainSeconds = (totalSize - downloadedSize) / speed
        end
    end

    local ratio = 0
    if totalSize > 0 then
        ratio = MathMin(1, downloadedSize / totalSize)
    end
    self.ImgBar.fillAmount = ratio

    -- 进度行：下载：45.62 MB/128.45 MB (0.01 MB/s) 预计剩余时间：05:02
    -- 注意：GetText 内部走 C# string.Format（占位符 {0}），文案里的 %s 必须用 Lua StringFormat 填
    local remainText = StringFormat(GetText("UiLoginRepairInfoRemainTime"), FormatRemainTime(remainSeconds))
    self.TxtUpload.text = StringFormat(GetText("UiLoginRepairInfoDownloadingSize"),
        StringFormat("%s/%s (%s) %s",
            FormatSize(downloadedSize),
            FormatSize(totalSize),
            FormatSpeed(speed),
            remainText
        )
    )
end

---合并进度刷新（下载完成后的文件处理阶段，单位：个文件）
---@param processedCount number 已处理文件数
---@param totalCount number 需处理文件总数
function XUiLoginRepair:UpdateMergeProgress(processedCount, totalCount)
    processedCount = MathMax(0, MathFloor(processedCount or 0))
    totalCount = MathMax(0, MathFloor(totalCount or 0))

    local ratio = 0
    if totalCount > 0 then
        ratio = MathMin(1, processedCount / totalCount)
    end
    self.ImgBar.fillAmount = ratio
    self.TxtUpload.text = StringFormat(GetText("UiLoginRepairInfoMerging"), processedCount, totalCount)
end

-- endregion

-- region 速度采样

function XUiLoginRepair:ResetSpeedSampler()
    self._SpeedSamples = {}
    self._SpeedSizeSum = 0
    self._SpeedTimeSum = 0
    self._SpeedLastSize = nil
    self._SpeedLastTime = nil
    self._SpeedLastSpeed = 0
end

---按滑动窗口采样下载速度，避免单帧抖动导致速度跳变
---@param downloadedSize number 当前已下载字节数
---@return number 字节/秒
function XUiLoginRepair:_SampleSpeed(downloadedSize)
    if not self._SpeedSamples then
        self:ResetSpeedSampler()
    end

    local now = CsTime.realtimeSinceStartup
    if not self._SpeedLastTime then
        self._SpeedLastTime = now
        self._SpeedLastSize = downloadedSize
        return self._SpeedLastSpeed
    end

    local deltaTime = now - self._SpeedLastTime
    if deltaTime < SPEED_SAMPLE_INTERVAL then
        return self._SpeedLastSpeed
    end

    local deltaSize = downloadedSize - (self._SpeedLastSize or downloadedSize)
    self._SpeedLastTime = now
    self._SpeedLastSize = downloadedSize

    TableInsert(self._SpeedSamples, { Size = deltaSize, Time = deltaTime })
    self._SpeedSizeSum = self._SpeedSizeSum + deltaSize
    self._SpeedTimeSum = self._SpeedTimeSum + deltaTime

    if #self._SpeedSamples > SPEED_SAMPLE_WINDOW then
        local oldest = TableRemove(self._SpeedSamples, 1)
        if oldest then
            self._SpeedSizeSum = self._SpeedSizeSum - oldest.Size
            self._SpeedTimeSum = self._SpeedTimeSum - oldest.Time
        end
    end

    if self._SpeedTimeSum > 0 then
        local speed = self._SpeedSizeSum / self._SpeedTimeSum
        if speed >= 0 then
            self._SpeedLastSpeed = speed
        end
    end
    return self._SpeedLastSpeed
end

-- endregion

-- region 按钮事件

---次按钮：扫描中 -> 中断扫描；其余（取消 / 暂不修复）-> 直接关闭
function XUiLoginRepair:OnBtnCancelClick()
    if self:GetState() == XLoginRepairState.Scanning then
        self:CancelScan()
    end
    self:Close()
end

---主按钮：扫描确认 -> 开始扫描；扫描有问题 -> 下载修复；结果页 -> 关闭
function XUiLoginRepair:OnBtnConfirmClick()
    local state = self:GetState()
    if state == XLoginRepairState.ScanConfirm then
        self:ShowScanning()
        self:StartScan()
        return
    end

    if state == XLoginRepairState.Scanning then
        -- 扫描中这个按钮位置上显示的是【取消】文案，行为等同取消
        self:CancelScan()
        self:Close()
        return
    end

    if state == XLoginRepairState.ScanDirty then
        if self._isRepairing then
            return
        end
        XLaunchConst.CheckDiskSize(self._RepairDownloadSize, function()
            self:ShowRepairing(self._RepairDownloadSize)
            self:StartRepairDownload()
        end, XLaunchConst.EmptyFunc)
        return
    end

    -- 扫描无问题 / 修复完成：点确定关闭
    self:Close()
end

-- endregion

-- region 修复流程（对接 XModuleUpdateManager）

---创建/复用模块更新管理器（扫描、修复共用同一实例）
---@return XModuleUpdateManager
function XUiLoginRepair:GetUpdateManager()
    if not self.XModuleUpdateManager then
        local XModuleUpdateManagerClass = require("XLaunchUpdate/XModuleUpdateManager")
        self.XModuleUpdateManager = XModuleUpdateManagerClass.New()
        self.XModuleUpdateManager:Init(RES_FILE_TYPE.MATRIX_FILE)
    end
    return self.XModuleUpdateManager
end

---需求 3.1.2：点击【确定】开始扫描
--- 流程：ExecuteRepair() 依次跑 InitPackageIndex -> InitRemoteIndex -> InitFileInfo -> InitDlcAsset
---       -> FilesCheck（校验本地文件）-> FilesCheckInvaildDownload（失效文件进下载列表）
---       -> 停在 TestPause，由 SetPauseCallback 回调本界面展示扫描结果
function XUiLoginRepair:StartScan()
    if self._isScanning then
        return
    end
    self._isScanning = true
    self._ScanTotalCount = 0

    local updateManager = self:GetUpdateManager()

    -- 扫描进度：FilesCheck 每帧回调 (进度, 已校验总数)
    updateManager:SetProgressCallback(function(progress, totalCount)
        if self:IsDestroy() then
            return
        end
        if totalCount and totalCount > 0 then
            self._ScanTotalCount = totalCount
        end
        if self._ScanTotalCount > 0 then
            local scannedCount = MathFloor((progress or 0) * self._ScanTotalCount)
            self:UpdateScanProgress(scannedCount, self._ScanTotalCount)
        end
    end)

    -- 扫描结束（状态机停在 TestPause）：此时 MarkFileMap 与下载列表都已就绪
    updateManager:SetPauseCallback(function(manager)
        self._isScanning = false
        if self:IsDestroy() then
            return
        end
        local fileCount = manager:GetInvalidFileCount()
        if fileCount > 0 then
            self:ShowScanResultDirty(fileCount, manager:GetInvalidFileSize())
        else
            self:ShowScanResultClean()
        end
    end)

    updateManager:ExecuteRepair()
end

---需求 3.1.3：扫描中点击【取消】，中断扫描并关闭弹窗
function XUiLoginRepair:CancelScan()
    if self.XModuleUpdateManager then
        self.XModuleUpdateManager:Abort()
    end
end

---需求 3.1.5：点击【确认修复】下载并合并失效资源
--- 流程：NextState() 从 TestPause 继续 -> DownloadAb（下载补充资源，下载器自带 sha1 校验）
---       -> FilesMerge（临时目录整体合并到正式目录）-> FinishTask 触发 SetCompleteCallback -> ShowRepairDone
function XUiLoginRepair:StartRepairDownload()
    if self._isRepairing then
        return
    end
    self._isRepairing = true
    self._RepairDownloadedSize = 0

    local updateManager = self:GetUpdateManager()
    local totalSize = self._RepairTotalSize or self._RepairDownloadSize or 0
    if totalSize <= 0 then
        totalSize = updateManager:GetInvalidFileSize()
        self._RepairTotalSize = totalSize
    end

    -- 下载进度：只处理 Repairing 阶段，合并阶段的进度走 SetMergeProgressCallback，
    -- 否则合并进度（0~1 的文件比例）会被当成下载进度重刷成“已下载满”的文案
    updateManager:SetProgressCallback(function(progress)
        if self:IsDestroy() then
            return
        end
        if self:GetState() ~= XLoginRepairState.Repairing then
            return
        end
        local downloadedSize = MathFloor((progress or 0) * totalSize)
        if downloadedSize < self._RepairDownloadedSize then
            downloadedSize = self._RepairDownloadedSize
        end
        self._RepairDownloadedSize = downloadedSize
        self:UpdateRepairProgress(downloadedSize, totalSize)
    end)

    -- 合并进度：下载完成后 FilesMerge 开始按文件数回调，首次回调切到合并显示
    updateManager:SetMergeProgressCallback(function(processedCount, totalCount)
        if self:IsDestroy() then
            return
        end
        if self:GetState() ~= XLoginRepairState.Merging then
            self:ShowMerging(totalCount)
        end
        self:UpdateMergeProgress(processedCount, totalCount)
    end)

    -- 下载 + 合并完成
    updateManager:SetCompleteCallback(function(isAbort)
        self._isRepairing = false
        if isAbort or self:IsDestroy() then
            return
        end
        self:ShowRepairDone()
    end)

    updateManager:NextState()
end

-- endregion

return XUiLoginRepair

-- ======== UI INFO BEGIN ========
--[[
# UiLoginRepair UI 信息
- GameObject: `UiLoginRepair`
- Hierarchy 路径: `UiLoginRepair`
- 基类: XLuaUi

## 节点树（被 UiObject 引用的物体会标注变量名）
```
UiLoginRepair
└─ Animation
  └─ AnimEnable
└─ FullScreenBackground
  └─ ImgBlur
    └─ Animation
      └─ Enable
  └─ Dark
└─ SafeAreaContentPane
  └─ Bg
    └─ img1
    └─ img2
    └─ img3
    └─ img4
    └─ img5
    └─ img6
  └─ TxtTitle
  └─ TxtTips (被UiObject引用: TxtTips)
  └─ TxtInfo (被UiObject引用: TxtInfo)
  └─ PanelUpload (被UiObject引用: PanelUpload)
    └─ PanelBar
      └─ ImgBg
      └─ ImgBar (被UiObject引用: ImgBar)
    └─ TxtUpload (被UiObject引用: TxtUpload)
  └─ PanelScanResults (被UiObject引用: PanelScanResults)
    └─ TxScanResultstInfo (被UiObject引用: TxScanResultstInfo)
    └─ ImgIconScanResultst1 (被UiObject引用: ImgIconScanResultst1)
    └─ ImgIconScanResultst2 (被UiObject引用: ImgIconScanResultst2)
      └─ Bg
      └─ Bg
  └─ BtnCancel (被UiObject引用: BtnCancel)
    └─ Normal
      └─ ImgNormal
      └─ Text
    └─ Press
      └─ ImgNormal
      └─ Text
    └─ Select
    └─ Disable
      └─ ImgNormal
      └─ Text
  └─ BtnConfirm (被UiObject引用: BtnConfirm)
    └─ Normal
      └─ ImgNormal
      └─ Text
    └─ Press
      └─ ImgNormal
      └─ Text
    └─ Select
    └─ Disable
      └─ ImgNormal
      └─ Text
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `TxtInfo` | Text | `SafeAreaContentPane/TxtInfo` |
| `BtnCancel` | XUiButton | `SafeAreaContentPane/BtnCancel` |
| `BtnConfirm` | XUiButton | `SafeAreaContentPane/BtnConfirm` |
| `ImgBar` | Image | `SafeAreaContentPane/PanelUpload/PanelBar/ImgBar` |
| `TxtUpload` | Text | `SafeAreaContentPane/PanelUpload/TxtUpload` |
| `PanelUpload` | RectTransform | `SafeAreaContentPane/PanelUpload` |
| `TxtTips` | Text | `SafeAreaContentPane/TxtTips` |
| `PanelScanResults` | RectTransform | `SafeAreaContentPane/PanelScanResults` |
| `ImgIconScanResultst1` | Image | `SafeAreaContentPane/PanelScanResults/ImgIconScanResultst1` |
| `ImgIconScanResultst2` | Image | `SafeAreaContentPane/PanelScanResults/ImgIconScanResultst2` |
| `TxScanResultstInfo` | Text | `SafeAreaContentPane/PanelScanResults/TxScanResultstInfo` |
]]
-- ======== UI INFO END ========
