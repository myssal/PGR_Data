---@class XUiDownloadChapter : XLuaUi
local XUiDownloadChapter = XLuaUiManager.Register(XLuaUi, "UiDownloadChapter")
local DOWNLOAD_STATE = XEnumConst.SUBPACKAGE.DOWNLOAD_STATE

local FilterType = {
    All = 0,
    UnDownload = 1,
    Download = 2,
}

local DownloadMode = {
    Res = "Res",
    Sub = "Sub",
}

local function GetSessionKey()
    return "DownloadChapter_Session_" .. (XPlayer.Id or 0)
end

function XUiDownloadChapter:OnAwake()
    self:InitButton()
    self:InitDynamicTable()
end

function XUiDownloadChapter:OnStart()
    self._ChapterSubId = self:GetChapterSubId()
    self._FilterType = FilterType.UnDownload
    self._SelectedResIds = {}
    self._DownloadMode = nil
    self._DownloadSubId = nil
    self._IsDownloading = false
    self._IsPaused = false
    self._IsPausing = false
    self._DownloadingResIds = {}
    self._DownloadSizeInfo = nil
    self:InitTabs()
end

function XUiDownloadChapter:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_SUBPACKAGE_COMPLETE, self.RefreshView, self)
    XEventManager.AddEventListener(XEventId.EVENT_RES_UPDATE, self.OnResUpdate, self)
    XEventManager.AddEventListener(XEventId.EVENT_RES_COMPLETE, self.OnResComplete, self)
    XEventManager.AddEventListener(XEventId.EVENT_SUBPACKAGE_PREPARE, self.OnSubpackagePrepareOrStart, self)
    XEventManager.AddEventListener(XEventId.EVENT_SUBPACKAGE_START, self.OnSubpackagePrepareOrStart, self)
    XEventManager.AddEventListener(XEventId.EVENT_SUBPACKAGE_PAUSE, self.OnSubpackagePause, self)
    XEventManager.AddEventListener(XEventId.EVENT_RES_PAUSE_COMPLETE, self.OnResPauseComplete, self)

    self:CheckDownloadingState()
    self:RefreshView()
end

function XUiDownloadChapter:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_SUBPACKAGE_COMPLETE, self.RefreshView, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_RES_UPDATE, self.OnResUpdate, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_RES_COMPLETE, self.OnResComplete, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SUBPACKAGE_PREPARE, self.OnSubpackagePrepareOrStart, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SUBPACKAGE_START, self.OnSubpackagePrepareOrStart, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SUBPACKAGE_PAUSE, self.OnSubpackagePause, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_RES_PAUSE_COMPLETE, self.OnResPauseComplete, self)
end

function XUiDownloadChapter:InitButton()
    self.BtnTanchuangCloseBig:AddEventListener(handler(self, self.Close))
    self.BtnFilterAll:AddEventListener(handler(self, self.OnBtnFilterAllClick))
    self.BtnFilterUnDownload:AddEventListener(handler(self, self.OnBtnFilterUnDownloadClick))
    self.BtnFilterDownload:AddEventListener(handler(self, self.OnBtnFilterDownloadClick))
    self.ToggleSelectAll:AddEventListener(handler(self, self.OnToggleSelectAllClick))
    self.BtnDownload:AddEventListener(handler(self, self.OnBtnDownloadClick))
    self.BtnUninstall:AddEventListener(handler(self, self.OnBtnUninstallClick))
    self.BtnContinue:AddEventListener(handler(self, self.OnBtnContinueClick))
    self.BtnPause:AddEventListener(handler(self, self.OnBtnPauseClick))
    self.BtnCancelDownload:AddEventListener(handler(self, self.OnBtnCancelDownloadClick))

    self._TxtProgressDownloading = self.TxtDownloading.transform:Find("TxtTotalProgressNum"):GetComponent(typeof(CS.UnityEngine.UI.Text))
    self._TxtProgressWaiting = self.TxtWaiting.transform:Find("TxtTotalProgressNum"):GetComponent(typeof(CS.UnityEngine.UI.Text))
    self._TxtProgressPause = self.TxtPause.transform:Find("TxtTotalProgressNum"):GetComponent(typeof(CS.UnityEngine.UI.Text))
end

function XUiDownloadChapter:InitDynamicTable()
    local XUiGridDownloadChapter = require("XUi/XUiSubPackage/XUiGrid/XUiGridDownloadChapter")
    self.DynamicList = XUiHelper.DynamicTableNormal(self, self.DynamicList, XUiGridDownloadChapter)
    self.DynamicList:SetDynamicEventDelegate(function(event, index, grid) self:OnDynamicTableEvent(event, index, grid) end)
end

function XUiDownloadChapter:InitTabs()
    self.BtnChapter.gameObject:SetActiveEx(false)
    self._TabButtons = {}
    self._TabConfigs = {}
    self._FunctionTypeToTabIndex = {}

    for _, config in ipairs(XMVCA.XSubPackage:GetChapterDownloadTabList()) do
        local hasVisibleItem = false
        for _, item in ipairs(XMVCA.XSubPackage:GetChapterDownloadItemList(config.FunctionType)) do
            if not item.NotShow then
                hasVisibleItem = true
                break
            end
        end

        if hasVisibleItem then
            local index = #self._TabButtons + 1
            local button = XUiHelper.Instantiate(self.BtnChapter, self.TabGroupList.transform)
            button.gameObject:SetActiveEx(true)
            button:SetNameByGroup(0, config.Name or "")
            self._TabButtons[index] = button
            self._TabConfigs[index] = config
            self._FunctionTypeToTabIndex[config.FunctionType] = index
        end
    end

    if not XTool.IsTableEmpty(self._TabButtons) then
        self.TabGroupList:Init(self._TabButtons, handler(self, self.OnChapterTabSelected))
        self.TabGroupList:SelectIndex(1)
    end
end

function XUiDownloadChapter:UpdateTabProgress()
    for index, config in ipairs(self._TabConfigs) do
        local totalCount = 0
        local downloadedCount = 0
        for _, item in ipairs(XMVCA.XSubPackage:GetChapterDownloadItemList(config.FunctionType) or {}) do
            if not item.NotShow then
                totalCount = totalCount + 1
                -- 与已下载筛选保持一致，包含资源已满足、无需再次下载的章节。
                if XMVCA.XSubPackage:CheckResDownloadSatisfied(item.ResId) then
                    downloadedCount = downloadedCount + 1
                end
            end
        end
        local percent = totalCount > 0 and math.floor(downloadedCount * 100 / totalCount) or 0
        self._TabButtons[index]:SetNameByGroup(1, percent .. "%")
    end
end

function XUiDownloadChapter:OnChapterTabSelected(index)
    local config = self._TabConfigs[index]
    if not config or self._CurrentFunctionType == config.FunctionType then
        return
    end

    self.TxtTitle.text = XUiHelper.GetText("ChapterDownloadTitle", config.Name)
    self._CurrentFunctionType = config.FunctionType
    self:ClearSelection()
    self:RefreshView(true)
end

function XUiDownloadChapter:OnBtnFilterAllClick()
    self:SetFilterType(FilterType.All)
end

function XUiDownloadChapter:OnBtnFilterUnDownloadClick()
    self:SetFilterType(FilterType.UnDownload)
end

function XUiDownloadChapter:OnBtnFilterDownloadClick()
    self:SetFilterType(FilterType.Download)
end

function XUiDownloadChapter:SetFilterType(filterType)
    if self._FilterType == filterType then
        return
    end

    self._FilterType = filterType
    self:ClearSelection()
    self:RefreshView(true)
end

function XUiDownloadChapter:OnToggleSelectAllClick()
    if self._IsDownloading then
        XUiManager.TipText("DownloadingFashionTip")
        return
    end

    local isSelectAll = self.ToggleSelectAll:GetToggleState()
    if not isSelectAll then
        self._SelectedResIds = {}
    end

    for _, data in ipairs(self._DataList) do
        data.IsSelected = isSelectAll
        self._SelectedResIds[data.ResId] = isSelectAll or nil
    end

    self:RefreshDynamicTable(-1)
    self:UpdateBottomBtnState()
end

function XUiDownloadChapter:OnBtnDownloadClick()
    self:ConfirmResDownload(handler(self, self.StartSelectedDownload), self._SelectedResIds)
end

function XUiDownloadChapter:ConfirmResDownload(startDownload, resIdSet)
    local download = function()
        if not XTool.UObjIsNil(self.GameObject) then
            startDownload()
        end
    end
    if XMVCA.XSubPackage:HasDownloadTask() then
        if XMVCA.XSubPackage:AreSelectedResDownloading(resIdSet) then
            XUiManager.TipText("SubpackageSelectedResDownloading")
            return
        end
        XUiManager.DialogTip(XUiHelper.GetText("TipTitle"), XUiHelper.GetText("SubpackageDownloadBusyConfirm"), nil, nil, download)
        return
    end
    download()
end

function XUiDownloadChapter:StartSelectedDownload()
    local resIds = {}
    for resId in pairs(self._SelectedResIds) do
        if not XMVCA.XSubPackage:CheckResDownloadSatisfied(resId) then
            table.insert(resIds, resId)
        end
    end

    if XTool.IsTableEmpty(resIds) then
        XUiManager.TipText(next(self._SelectedResIds) and "ChapterAlreadyDownloaded" or "SelectChapterToDownload")
        return
    end

    if not self._ChapterSubId then
        return
    end
    table.sort(resIds)
    self._DownloadMode = DownloadMode.Res
    self._DownloadSubId = nil
    self._IsDownloading = true
    self._IsPaused = false
    self._IsPausing = false
    self._DownloadingResIds = resIds
    self._DownloadSizeInfo = nil
    self:SaveDownloadSession(DownloadMode.Res, nil, resIds)
    XMVCA.XSubPackage:StartSubpackageDownloadByUser(self._ChapterSubId, resIds)

    self:ClearSelection()
    self:RefreshGridDataOnly()
    self:UpdatePanelState()
end

function XUiDownloadChapter:OnBtnUninstallClick()
    if self._IsDownloading or XMVCA.XSubPackage:IsDownloading() then
        XUiManager.TipText("SubpackageUninstallRejectDownloading")
        return
    end

    local resIds = {}
    for resId in pairs(self._SelectedResIds) do
        if XMVCA.XSubPackage:CheckResDownloadComplete(resId) then
            table.insert(resIds, resId)
        end
    end

    if XTool.IsTableEmpty(resIds) then
        XUiManager.TipText("SelectChapterToUninstall")
        return
    end

    local sureCb = function()
        self.DeleteMask.gameObject:SetActiveEx(true)
        XMVCA.XSubPackage:UninstallResourcesByIds(resIds, function()
            if XTool.UObjIsNil(self.GameObject) then
                return
            end
            self.DeleteMask.gameObject:SetActiveEx(false)
            self:ClearSelection()
            self:RefreshView()
        end)
    end
    XUiManager.DialogTip(XUiHelper.GetText("TipTitle"), XUiHelper.GetText("UninstallChapterConfirm"), nil, nil, sureCb)
end

function XUiDownloadChapter:OnBtnContinueClick()
    if self._DownloadMode == DownloadMode.Sub then
        self:ContinueSubMode()
        return
    end

    if XTool.IsTableEmpty(self._DownloadingResIds) then
        return
    end
    local resIdSet = {}
    for _, resId in ipairs(self._DownloadingResIds) do
        resIdSet[resId] = true
    end
    self:ConfirmResDownload(handler(self, self.ContinueResMode), resIdSet)
end

function XUiDownloadChapter:ContinueResMode()
    if not self._ChapterSubId or self._DownloadMode ~= DownloadMode.Res or XTool.IsTableEmpty(self._DownloadingResIds) then
        return
    end

    self._IsPaused = false
    self._IsPausing = false
    XMVCA.XSubPackage:StartSubpackageDownloadByUser(self._ChapterSubId, self._DownloadingResIds)
    self:UpdateDownloadBtnState()
    self:UpdateDownloadProgress()
end

function XUiDownloadChapter:OnBtnPauseClick()
    if self._DownloadMode == DownloadMode.Sub then
        self:PauseSubMode()
        return
    end

    if self._IsPausing then
        return
    end

    local hasActiveDownload = false
    for _, resId in ipairs(self._DownloadingResIds) do
        local resItem = XMVCA.XSubPackage:GetResourceItem(resId)
        if resItem and resItem:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING then
            hasActiveDownload = true
            break
        end
    end
    if not hasActiveDownload then
        XUiManager.TipText("WaitingForDownloadFashionTip")
        return
    end

    self._IsPausing = true
    XMVCA.XSubPackage:PauseResListDownload(self._DownloadingResIds)
    self:UpdateDownloadBtnState()
end

function XUiDownloadChapter:OnBtnCancelDownloadClick()
    if not self._ChapterSubId then
        return
    end
    XMVCA.XSubPackage:CancelSubpackageDownloadByUser(self._ChapterSubId, self._DownloadingResIds)
    self:ClearDownloadState()
    self:ClearSelection()
    self:RefreshView()
    self:UpdatePanelState()
end

function XUiDownloadChapter:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self.DynamicList.DataSource[index])
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        self:OnGridClick(grid)
    end
end

function XUiDownloadChapter:OnGridClick(grid)
    if self._IsDownloading or not grid or not grid.Data then
        return
    end

    local isSelected = not grid.Data.IsSelected
    grid:UpdateSelectState(isSelected)
    self._SelectedResIds[grid.Data.ResId] = isSelected or nil
    self:UpdateBottomBtnState()
end

function XUiDownloadChapter:GetChapterDownloadList()
    local result = {}
    if not self._CurrentFunctionType then
        return result
    end

    for _, item in ipairs(XMVCA.XSubPackage:GetChapterDownloadItemList(self._CurrentFunctionType)) do
        if not item.NotShow then
            local isDownloaded = XMVCA.XSubPackage:CheckResDownloadSatisfied(item.ResId)
            local passFilter = self._FilterType == FilterType.All or self._FilterType == FilterType.UnDownload and not isDownloaded or self._FilterType == FilterType.Download and isDownloaded

            if passFilter then
                table.insert(result, {
                    FunctionType = item.FunctionType,
                    ChapterConfigId = item.ChapterConfigId,
                    ResId = item.ResId,
                    Name = item.Name,
                    ExtraName = item.ExtraName,
                    Icon = item.Icon,
                    AutoDownload = item.AutoDownload,
                    IsDownloaded = isDownloaded,
                    IsDownloading = self:IsResDownloading(item.ResId),
                    IsSelected = self._SelectedResIds[item.ResId] or false,
                })
            end
        end
    end
    return result
end

function XUiDownloadChapter:IsResDownloading(resId)
    if not self._IsDownloading then
        return false
    end

    local resItem = XMVCA.XSubPackage:GetResourceItem(resId)
    if resItem and resItem:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING then
        return true
    end

    for _, downloadResId in ipairs(self._DownloadingResIds) do
        if downloadResId == resId then
            return true
        end
    end
    return false
end

function XUiDownloadChapter:RefreshView(resetPosition)
    -- 只有切换页签或筛选才回顶部；状态刷新保留当前滚动的像素距离。
    local scrollRect = self.DynamicList.Imp.ScrRect
    local scrollOffset
    if resetPosition ~= true and self._DataList then
        local scrollRange = math.max(0, scrollRect.content.rect.height - scrollRect.viewport.rect.height)
        scrollOffset = (1 - math.max(0, math.min(1, scrollRect.verticalNormalizedPosition))) * scrollRange
    end

    if self._DownloadMode == DownloadMode.Sub and self._DownloadSubId then
        local subItem = XMVCA.XSubPackage:GetSubpackageItem(self._DownloadSubId)
        if subItem and subItem:IsComplete() then
            self:ClearDownloadState()
        end
    end

    self._DataList = self:GetChapterDownloadList()
    self.DynamicList:SetDataSource(self._DataList)
    self.PanelNothing.gameObject:SetActiveEx(XTool.IsTableEmpty(self._DataList))
    self:RefreshDynamicTable(resetPosition == true and 1 or -1)
    if scrollOffset then
        -- SetDataSource 会置 Dirty，-1 仍会重新定位，重载后显式恢复位置并限制在新边界内。
        local scrollRange = math.max(0, scrollRect.content.rect.height - scrollRect.viewport.rect.height)
        scrollRect:StopMovement()
        scrollRect.verticalNormalizedPosition = scrollRange > 0
            and math.max(0, math.min(1, 1 - scrollOffset / scrollRange)) or 1
    end
    self:UpdateFilterBtnState()
    self:UpdateTabProgress()
    self:UpdateBottomBtnState()
    self:UpdatePanelState()
end

function XUiDownloadChapter:RefreshDynamicTable(index)
    self.DynamicList:ReloadDataSync(index or 1)
end

function XUiDownloadChapter:RefreshGridDataOnly()
    -- 开始下载只更新已有数据和格子，不重建列表，避免 Dirty 重载使画面跳动。
    for _, data in ipairs(self._DataList) do
        data.IsSelected = self._SelectedResIds[data.ResId] or false
        data.IsDownloading = self:IsResDownloading(data.ResId)
    end
    for _, grid in pairs(self.DynamicList:GetGrids()) do
        if grid.Data then
            grid:Refresh(grid.Data)
        end
    end
end

function XUiDownloadChapter:UpdateFilterBtnState()
    self.BtnFilterAll:SetButtonState(self._FilterType == FilterType.All and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    self.BtnFilterUnDownload:SetButtonState(self._FilterType == FilterType.UnDownload and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    self.BtnFilterDownload:SetButtonState(self._FilterType == FilterType.Download and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiDownloadChapter:UpdateBottomBtnState()
    local downloadResIds = {}
    local downloadResIdList = {}
    local uninstallResIds = {}
    for resId in pairs(self._SelectedResIds) do
        if XMVCA.XSubPackage:CheckResDownloadComplete(resId) then
            uninstallResIds[resId] = true
        elseif not XMVCA.XSubPackage:CheckResDownloadSatisfied(resId) then
            downloadResIds[resId] = true
            table.insert(downloadResIdList, resId)
        end
    end

    local sizeInfo = XMVCA.XSubPackage:CreateResListSizeInfo(downloadResIdList)
    local downloadSize = sizeInfo.TotalSize - XMVCA.XSubPackage:GetSizeInfoDownloadSize(sizeInfo)
    local uninstallSize = XMVCA.XSubPackage:GetResListTotalSize(uninstallResIds)
    self.BtnDownload:SetNameByGroup(1, string.format("%.1fMB", downloadSize / 1024 / 1024))
    self.BtnUninstall:SetNameByGroup(1, string.format("%.1fMB", uninstallSize / 1024 / 1024))
    self.BtnDownload:SetDisable(next(downloadResIds) == nil)
    self.BtnUninstall:SetDisable(next(uninstallResIds) == nil)
end

function XUiDownloadChapter:ClearSelection()
    self._SelectedResIds = {}
    self.ToggleSelectAll:SetButtonState(CS.UiButtonState.Normal)
end

function XUiDownloadChapter:UpdatePanelState()
    local showUninstall = not self._IsDownloading and self._FilterType == FilterType.Download
    local showDownload = not self._IsDownloading and not showUninstall
    local showProgress = self._IsDownloading and self._FilterType ~= FilterType.Download

    self.PanelSelecting.gameObject:SetActiveEx(showDownload)
    self.PanelDownloading.gameObject:SetActiveEx(showProgress or showUninstall)
    self.ToggleSelectAll:SetDisable(self._IsDownloading)

    self.BtnUninstall.gameObject:SetActiveEx(showUninstall)
    self.PanelBar.gameObject:SetActiveEx(showProgress)
    self.BtnCancelDownload.gameObject:SetActiveEx(showProgress)

    if showProgress then
        self:UpdateDownloadBtnState()
        self:UpdateDownloadProgress()
    else
        self.BtnPause.gameObject:SetActiveEx(false)
        self.BtnContinue.gameObject:SetActiveEx(false)
        self.TxtDownloading.gameObject:SetActiveEx(false)
        self.TxtWaiting.gameObject:SetActiveEx(false)
        self.TxtPause.gameObject:SetActiveEx(false)
        self.PausingMask.gameObject:SetActiveEx(false)
    end
end

function XUiDownloadChapter:UpdateDownloadBtnState()
    self.BtnPause.gameObject:SetActiveEx(not self._IsPaused)
    self.BtnContinue.gameObject:SetActiveEx(self._IsPaused)
    self.PausingMask.gameObject:SetActiveEx(self._IsPausing)
end

function XUiDownloadChapter:UpdateDownloadProgress()
    if not self._DownloadSizeInfo then
        self._DownloadSizeInfo = XMVCA.XSubPackage:CreateResListSizeInfo(self._DownloadingResIds)
    end
    local totalSize = self._DownloadSizeInfo.TotalSize
    local downloadedSize = XMVCA.XSubPackage:GetSizeInfoDownloadSize(self._DownloadSizeInfo)
    local hasActiveDownload = false

    for _, resId in ipairs(self._DownloadingResIds) do
        local resItem = XMVCA.XSubPackage:GetResourceItem(resId)
        if resItem then
            if resItem:GetState() == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.DOWNLOADING
                or XMVCA.XSubPackage:IsResInDownloadQueue(resId)
                    and not XMVCA.XSubPackage:IsResWaitingInQueue(resId) then
                hasActiveDownload = true
            end
        end
    end

    self.TxtPause.gameObject:SetActiveEx(self._IsPaused)
    if self._IsPaused then
        self.TxtDownloading.gameObject:SetActiveEx(false)
        self.TxtWaiting.gameObject:SetActiveEx(false)
    else
        self.TxtDownloading.gameObject:SetActiveEx(hasActiveDownload)
        self.TxtWaiting.gameObject:SetActiveEx(not hasActiveDownload)
    end

    local progress = totalSize > 0 and downloadedSize / totalSize or 0
    self.ImgFillBar.fillAmount = progress

    local progressText = string.format("%.1fMB/%.1fMB", downloadedSize / 1024 / 1024, totalSize / 1024 / 1024)
    self._TxtProgressDownloading.text = progressText
    self._TxtProgressWaiting.text = progressText
    self._TxtProgressPause.text = progressText
end

function XUiDownloadChapter:OnResUpdate(resId, progress)
    for _, grid in pairs(self.DynamicList:GetGrids()) do
        if grid.Data and grid.Data.ResId == resId then
            grid:RefreshProgress(progress)
            break
        end
    end

    if self._IsDownloading then
        self:UpdateDownloadProgress()
        self:CheckDownloadComplete()
    end
end

function XUiDownloadChapter:OnResComplete(resId)
    for _, grid in pairs(self.DynamicList:GetGrids()) do
        if grid.Data and grid.Data.ResId == resId then
            grid.Data.IsDownloaded = true
            grid.Data.IsDownloading = false
            grid:Refresh(grid.Data)
            break
        end
    end
    self:UpdateTabProgress()
    self:UpdateBottomBtnState()
    self:CheckDownloadComplete()
end

function XUiDownloadChapter:OnSubpackagePrepareOrStart(subpackageId)
    if not self._ChapterSubId or subpackageId ~= self._ChapterSubId then
        return
    end

    local subState = XMVCA.XSubPackage:GetSubpackageItem(subpackageId):GetState()
    if subState == DOWNLOAD_STATE.DOWNLOADING
        or subState == DOWNLOAD_STATE.PREPARE_DOWNLOAD then
        self:TryEnterSubMode(subpackageId)
    end
end

function XUiDownloadChapter:OnSubpackagePause(subpackageId)
    if self._DownloadMode == DownloadMode.Sub and self._DownloadSubId == subpackageId then
        self._IsPaused = true
        self._IsPausing = false
        self:SaveDownloadSession(DownloadMode.Sub, subpackageId, self._DownloadingResIds)
        self:UpdateDownloadBtnState()
        self:UpdateDownloadProgress()
    end
end

function XUiDownloadChapter:OnResPauseComplete(resId)
    if not self._IsPausing then
        return
    end

    local isRelevant = false
    for _, downloadResId in ipairs(self._DownloadingResIds) do
        if downloadResId == resId then
            isRelevant = true
            break
        end
    end
    if not isRelevant then
        return
    end

    self._IsPausing = false
    self._IsPaused = true
    self:UpdateDownloadBtnState()
    self:UpdateDownloadProgress()
end

function XUiDownloadChapter:PauseSubMode()
    local subId = self._DownloadSubId
    local subState = XMVCA.XSubPackage:GetSubpackageItem(subId):GetState()
    if subState == DOWNLOAD_STATE.PREPARE_DOWNLOAD then
        XMVCA.XSubPackage:ProcessSubpackagePrepare(subId)
        XMVCA.XSubPackage:PauseResListDownload(self._DownloadingResIds)
    elseif subState == DOWNLOAD_STATE.DOWNLOADING
        or subState == DOWNLOAD_STATE.PAUSING then
        XMVCA.XSubPackage:PauseSubpackageDownload(subId)
    end

    self._IsPaused = true
    self._IsPausing = XMVCA.XSubPackage:GetSubpackageItem(subId):GetState() == DOWNLOAD_STATE.PAUSING
    self:SaveDownloadSession(DownloadMode.Sub, subId, self._DownloadingResIds)
    self:UpdateDownloadBtnState()
    self:UpdateDownloadProgress()
end

function XUiDownloadChapter:ContinueSubMode()
    XMVCA.XSubPackage:StartSubpackageDownloadByUser(self._DownloadSubId)
    self._IsPaused = false
    self._IsPausing = false
    self:SaveDownloadSession(DownloadMode.Sub, self._DownloadSubId, self._DownloadingResIds)
    self:UpdateDownloadBtnState()
    self:UpdateDownloadProgress()
end

function XUiDownloadChapter:CheckDownloadingState()
    local session = self:LoadDownloadSession()
    if self._ChapterSubId and session and not XTool.IsTableEmpty(session.ResIds) then
        if self:TryRestoreFromSession(session) then
            return
        end
        self:ClearDownloadSession()
    end

    if self._ChapterSubId and self:TryRestoreSubModeWithoutSession() then
        return
    end
    self:ClearDownloadState(false)
end

function XUiDownloadChapter:TryRestoreFromSession(session)
    if session.Mode == DownloadMode.Sub and session.SubId == self._ChapterSubId then
        local resIds = self:GetChapterSubResIds()
        if self:CheckResListDownloadSatisfied(resIds) then
            return false
        end

        local subItem = XMVCA.XSubPackage:GetSubpackageItem(self._ChapterSubId)
        local subState = subItem:GetState()
        local isFinished = XMVCA.XSubPackage:IsSubpackageFinished(self._ChapterSubId)
        if not subItem:HasDownloadTask() and (subState ~= DOWNLOAD_STATE.PAUSE or isFinished) then
            return false
        end

        self._DownloadMode = DownloadMode.Sub
        self._DownloadSubId = self._ChapterSubId
        self._IsDownloading = true
        self._DownloadingResIds = resIds
        self._IsPaused = subState ~= DOWNLOAD_STATE.DOWNLOADING
            and subState ~= DOWNLOAD_STATE.PREPARE_DOWNLOAD
        self._IsPausing = subState == DOWNLOAD_STATE.PAUSING
        return true
    end

    local needDownloadResIds = {}
    local hasActiveDownload = false
    local hasPausedDownload = false
    local hasNotDownloaded = false
    for _, resId in ipairs(session.ResIds) do
        local resItem = XMVCA.XSubPackage:GetResourceItem(resId)
        if resItem then
            local state = resItem:GetState()
            if not resItem:IsDownloadSatisfied() and state ~= XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.UNINSTALLED then
                table.insert(needDownloadResIds, resId)
                hasActiveDownload = hasActiveDownload or XMVCA.XSubPackage:IsResInDownloadQueue(resId)
                hasPausedDownload = hasPausedDownload or state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.PAUSE
                hasNotDownloaded = hasNotDownloaded or state == XEnumConst.SUBPACKAGE.DOWNLOAD_STATE.NOT_DOWNLOAD
            end
        end
    end
    if XTool.IsTableEmpty(needDownloadResIds)
        or not hasActiveDownload and not hasPausedDownload and not hasNotDownloaded then
        return false
    end

    self._DownloadMode = DownloadMode.Res
    self._DownloadSubId = nil
    self._IsDownloading = true
    self._DownloadingResIds = needDownloadResIds
    self._DownloadSizeInfo = nil
    if hasActiveDownload then
        self._IsPaused = false
        self._IsPausing = false
    else
        local anyResPausing = false
        for _, resId in ipairs(session.ResIds) do
            if XMVCA.XSubPackage:IsResPausing(resId) then
                anyResPausing = true
                break
            end
        end
        self._IsPausing = anyResPausing
        self._IsPaused = not anyResPausing
    end

    if XMVCA.XSubPackage:GetSubpackageItem(self._ChapterSubId):HasDownloadTask() then
        self:TryEnterSubMode(self._ChapterSubId)
    end
    return true
end

function XUiDownloadChapter:TryRestoreSubModeWithoutSession()
    local resIds = self:GetChapterSubResIds()
    if XTool.IsTableEmpty(resIds) or self:CheckResListDownloadSatisfied(resIds) then
        return false
    end

    local subItem = XMVCA.XSubPackage:GetSubpackageItem(self._ChapterSubId)
    local subState = subItem:GetState()
    if not subItem:HasDownloadTask() then
        return false
    end

    self._DownloadMode = DownloadMode.Sub
    self._DownloadSubId = self._ChapterSubId
    self._IsDownloading = true
    self._DownloadingResIds = resIds
    self._DownloadSizeInfo = nil
    self._IsPaused = subState ~= DOWNLOAD_STATE.DOWNLOADING
        and subState ~= DOWNLOAD_STATE.PREPARE_DOWNLOAD
    self._IsPausing = subState == DOWNLOAD_STATE.PAUSING
    self:SaveDownloadSession(DownloadMode.Sub, self._ChapterSubId, resIds)
    return true
end

function XUiDownloadChapter:TryEnterSubMode(subpackageId)
    if subpackageId ~= self._ChapterSubId then
        return
    end

    self._DownloadMode = DownloadMode.Sub
    self._DownloadSubId = self._ChapterSubId
    self._IsDownloading = true
    self._IsPaused = false
    self._IsPausing = false
    self._DownloadingResIds = self:GetChapterSubResIds()
    self._DownloadSizeInfo = nil
    self:SaveDownloadSession(DownloadMode.Sub, self._ChapterSubId, self._DownloadingResIds)

    if XMVCA.XSubPackage:GetSubpackageItem(self._ChapterSubId):GetState() == DOWNLOAD_STATE.DOWNLOADING then
        for _, resId in ipairs(self._DownloadingResIds) do
            local resItem = XMVCA.XSubPackage:GetResourceItem(resId)
            if resItem and resItem:IsPause() then
                XMVCA.XSubPackage:AddResToDownload(resId)
            end
        end
    end
    self:UpdatePanelState()
end

function XUiDownloadChapter:GetChapterSubId()
    for _, config in ipairs(XMVCA.XSubPackage:GetChapterDownloadTabList()) do
        for _, resId in ipairs(config.ResIds or {}) do
            if XTool.IsNumberValid(resId) then
                local subIds = XMVCA.XSubPackage:GetSubpackageIdByResId(resId)
                return subIds and subIds[1]
            end
        end
    end
end

function XUiDownloadChapter:GetChapterSubResIds()
    local template = XMVCA.XSubPackage:GetSubpackageTemplate(self._ChapterSubId)
    local result = {}
    for _, resId in ipairs(template and template.ResIds or {}) do
        if not XMVCA.XSubPackage:GetResourceItem(resId):IsStateEmpty() then
            table.insert(result, resId)
        end
    end
    table.sort(result)
    return result
end

function XUiDownloadChapter:CheckResListDownloadSatisfied(resIds)
    if XTool.IsTableEmpty(resIds) then
        return false
    end
    for _, resId in ipairs(resIds) do
        if not XMVCA.XSubPackage:CheckResDownloadSatisfied(resId) then
            return false
        end
    end
    return true
end

function XUiDownloadChapter:CheckDownloadComplete()
    if not self:CheckResListDownloadSatisfied(self._DownloadingResIds) then
        return
    end

    self:ClearSelection()
    self:ClearDownloadState()
    self:RefreshView()
end

function XUiDownloadChapter:ClearDownloadState(removeSession)
    if removeSession ~= false then
        self:ClearDownloadSession()
    end
    self._IsDownloading = false
    self._IsPaused = false
    self._IsPausing = false
    self._DownloadingResIds = {}
    self._DownloadSizeInfo = nil
    self._DownloadMode = nil
    self._DownloadSubId = nil
end

function XUiDownloadChapter:SaveDownloadSession(mode, subId, resIds)
    XSaveTool.SaveData(GetSessionKey(), {
        Version = 1,
        Mode = mode or DownloadMode.Res,
        SubId = subId or 0,
        ResIds = resIds or {},
    })
end

function XUiDownloadChapter:LoadDownloadSession()
    local session = XSaveTool.GetData(GetSessionKey())
    return session and session.Version and session
end

function XUiDownloadChapter:ClearDownloadSession()
    XSaveTool.RemoveData(GetSessionKey())
end

function XUiDownloadChapter:OnDestroy()
    XEventManager.DispatchEvent(XEventId.EVENT_FUNCTION_EVENT_COMPLETE)
end
