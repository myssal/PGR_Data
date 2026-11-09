local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiGridSkyTowerStorage = require("XUi/XUiSkyTower/XUiGrid/XUiGridSkyTowerStorage")
local XUiPanelSkyTowerNavigation = require("XUi/XUiSkyTower/XUiPanel/XUiPanelSkyTowerNavigation")

local MaskKeyTips = "UiSkyTowerMainTips"
local SkyTowerUpgradeCoinEvent = XEventId.EVENT_ITEM_COUNT_UPDATE_PREFIX .. XMVCA.XSkyTower.ItemId.SkyTowerUpgradeCoin

---@class XUiSkyTowerMain : XLuaUi
---@field GridSkillEffectActive UiObject
---@field private _Control XSkyTowerControl
local XUiSkyTowerMain = XLuaUiManager.Register(XLuaUi, "UiSkyTowerMain")

--region 生命周期
function XUiSkyTowerMain:OnAwake()
    self.PanelTips.gameObject:SetActiveEx(false)
    self.PanelSkillEffectActive.gameObject:SetActiveEx(false)
    self.GridSkillEffectActive.gameObject:SetActiveEx(false)
    self.BtnSkyTower:SetRawImage(self._Control:GetItemIcon(XMVCA.XSkyTower.ItemId.SkyTowerCoin))
    self:InitDynamicTable()
    self:InitNavigationPanel()
    self:RegisterUiEvents()

    -- 固定节点只缓存一次，显隐状态在每次起拖时重新记录
    self._DragHiddenUiList = {
        self.PanelAsset,
        self.BtnHelp,
        self.PanelTitle,
        self.PanelBtnDown,
        self.PanelListWarehouse,
        self.PanelDemand,
        self.PanelNavigation,
        self.PanelGoldChange,
    }
    self._DragHiddenUiStates = {}
    ---@type XUiGridSkyTowerStorage[]
    self._GridDishs = {}
end

function XUiSkyTowerMain:OnStart(isOpenLevelUp)
    self._ActivityAssetPanel = self._Control:NewPanelActivityAsset({ XMVCA.XSkyTower.ItemId.SkyTowerUpgradeCoin, XMVCA.XSkyTower.ItemId.SkyTowerAccelerate, XMVCA.XSkyTower.ItemId.SkyTowerCoin, }, self.PanelAsset, self)
    self:InitView(isOpenLevelUp)
    XLuaUiManager.OpenWithCallback("UiSkyTowerCommon", function()
        if XTool.UObjIsNil(self.GameObject) then
            return
        end
        self.PanelGameplayUi.sortingOrder = self._Control:GetCommonSortingOrder() + 1
    end)
end

function XUiSkyTowerMain:OnEnable()
    self._StorageRefreshEnabled = true
    self._StorageStates = nil
    local isFirstOpen = not self._CameraInputInvited
    self:EnableCameraInput()
    self:RefreshView()
    if isFirstOpen and self._CameraInputInvited then
        -- 打开界面并定位后，显示当前分区的事件/订单提示，沿用点击按钮的隐藏计时
        self.NavigationPanel:RefreshTip(self.NavigationPanel:GetSelectedGroupId(), true)
    end
    self:UpdateTotalGoldSpeed()
end

function XUiSkyTowerMain:OnDisable()
    self._StorageRefreshEnabled = false
    self:CancelStorageRefresh()
    self:HideStorageTip()
    self:DisableCameraInput()
    self:ClearDragState()
    self:HideSkillEffectTip()
    self:StopTipTimer()
end

function XUiSkyTowerMain:OnDestroy()
    self._StorageRefreshEnabled = false
    self:CancelStorageRefresh()
    self:ReleaseCameraInput()
    self:StopTipTimer()
    self:StopProfitRefreshTimer()
end

function XUiSkyTowerMain:OnRelease()
    XLuaUiManager.Remove("UiSkyTowerCommon")
end

function XUiSkyTowerMain:Close()
    XLuaUiManager.Close("UiSkyTowerCommon")
    XUiSkyTowerMain.Super.Close(self)
end
--endregion

--region 事件
function XUiSkyTowerMain:OnGetLuaEvents()
    return {
        SkyTowerUpgradeCoinEvent,
        XEventId.EVENT_SKY_TOWER_SHOW_ASSIGN_WORK,
        XEventId.EVENT_SKY_TOWER_STAFF_CHANGE,
        XEventId.EVENT_SKY_TOWER_LEVEL_CHANGE,
        XEventId.EVENT_SKY_TOWER_LEVEL_CONDITION_CHANGE,
        XEventId.EVENT_SKY_TOWER_DATA_CHANGE,
        XEventId.EVENT_SKY_TOWER_DRAG_STATE_CHANGE,
        XEventId.EVENT_SKY_TOWER_SKILL_ACTIVE_CHANGE,
        XEventId.EVENT_SKY_TOWER_STORAGE_CHANGE,
        XEventId.EVENT_SKY_TOWER_WORK_POS_CHANGE,
        XEventId.EVENT_FINISH_TASK,
        XEventId.EVENT_TASK_SYNC,
        XEventId.EVENT_SKY_TOWER_HIDE_UI,
        XEventId.EVENT_SKY_TOWER_HIDE_GAMEPLAY_UI,
        XEventId.EVENT_SKY_TOWER_UPDATE_LEVEL_UP_CAM,
        XEventId.EVENT_SKY_TOWER_FLOOR_CHANGE,
    }
end

function XUiSkyTowerMain:OnNotify(event, ...)
    if event == XEventId.EVENT_SKY_TOWER_SHOW_ASSIGN_WORK then
        self:ShowTips(...)
    elseif event == XEventId.EVENT_SKY_TOWER_DRAG_STATE_CHANGE then
        self:OnDragStateChange(...)
    elseif event == XEventId.EVENT_SKY_TOWER_SKILL_ACTIVE_CHANGE then
        self:RefreshSkillEffectTip()
        self:RequestStorageRefresh()
        self:OnProfitRefresh()
    elseif event == XEventId.EVENT_SKY_TOWER_STORAGE_CHANGE then
        self:RequestStorageRefresh(...)
    elseif event == XEventId.EVENT_SKY_TOWER_WORK_POS_CHANGE then
        --员工光环可能影响其他楼层，统一比较当前分区各材料的最终净产出
        self:RequestStorageRefresh()
        self:OnProfitRefresh()
    elseif event == XEventId.EVENT_SKY_TOWER_STAFF_CHANGE then
        self:RefreshStaffCount()
        self:RequestStorageRefresh()
        self:OnProfitRefresh()
    elseif event == XEventId.EVENT_SKY_TOWER_LEVEL_CHANGE
        or event == XEventId.EVENT_SKY_TOWER_DATA_CHANGE then
        self:RefreshView()
        self:RequestStorageRefresh()
        self:OnProfitRefresh()
    elseif event == XEventId.EVENT_SKY_TOWER_LEVEL_CONDITION_CHANGE
        or event == SkyTowerUpgradeCoinEvent then
        self:RefreshUpgradeRedPoint()
    elseif event == XEventId.EVENT_FINISH_TASK or event == XEventId.EVENT_TASK_SYNC then
        self:RefreshTaskRedPoint()
    elseif event == XEventId.EVENT_SKY_TOWER_HIDE_UI then
        self:HideUi(...)
    elseif event == XEventId.EVENT_SKY_TOWER_HIDE_GAMEPLAY_UI then
        self:SetGameplayUiVisible(...)
    elseif event == XEventId.EVENT_SKY_TOWER_UPDATE_LEVEL_UP_CAM then
        self:PlayOpenLevelUpCamAnim()
    elseif event == XEventId.EVENT_SKY_TOWER_FLOOR_CHANGE then
        self:OnProfitRefresh()
    end
end
--endregion

--region 界面刷新
function XUiSkyTowerMain:HideUi(isHide)
    local isShow = not isHide
    self.FullScreenBackground.gameObject:SetActiveEx(isShow)
    self.SafeAreaContentPane.gameObject:SetActiveEx(isShow)
end

function XUiSkyTowerMain:SetGameplayUiVisible(isHide)
    self.PanelGameplayUi.gameObject:SetActiveEx(not isHide)
end

function XUiSkyTowerMain:InitView(isOpenLevelUp)
    local endTime = self._Control:GetActivityEndTime()
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            XMVCA.XSkyTower:OnActivityEnd()
        end
    end)

    if isOpenLevelUp then
        self:OnBtnSkyTowerClick()
    end
end

function XUiSkyTowerMain:RefreshView()
    self:RefreshSkyTowerLevel()
    self:RefreshUpgradeRedPoint()
    self:RefreshTaskRedPoint()
    self:RefreshStaffCount()
    self.NavigationPanel:RefreshView()
end

function XUiSkyTowerMain:RefreshSkyTowerLevel()
    local lv = self._Control:GetSkyTowerLv()
    self.BtnSkyTower:SetNameByGroup(0, self._Control:GetClientConfigText("SkyTowerLevelName", 1, lv))
end

function XUiSkyTowerMain:RefreshUpgradeRedPoint()
    self.BtnSkyTower:ShowReddot(XMVCA.XSkyTower:CheckLevelUpRedPoint())
    --显示升级所需金币和条件
    local isShowGold, isShowEvent, needGold, needEvent
    if not self._Control:IsFloorMaxLevel() then
        local targetLv = self._Control:GetSkyTowerLv() + 1
        local template = self._Control:GetLvConfig(targetLv)
        if XTool.IsNumberValid(template.ConditionId) then
            local result, desc = XConditionManager.CheckCondition(template.ConditionId)
            if not result then
                isShowEvent = true
                needEvent = desc
            end
        end
        if not isShowEvent then
            isShowGold = true
            needGold = template.NeedGoldCount
        end
    end
    self.PanelGold.gameObject:SetActiveEx(isShowGold)
    if needGold then
        self.BtnSkyTower:SetNameByGroup(1, self._Control:GetLargeNumber(needGold))
    end
    self.PanelEvent.gameObject:SetActiveEx(isShowEvent)
    if needEvent then
        self.BtnSkyTower:SetNameByGroup(2, needEvent)
    end
end

function XUiSkyTowerMain:RefreshTaskRedPoint()
    self.BtnTask:ShowReddot(self._Control:CheckTaskRedPoint())
end

function XUiSkyTowerMain:RefreshStaffCount()
    local total = #self._Control:GetAllCharacterIds()
    self.BtnWorker:SetNameByGroup(0, string.format("%s/%s", self._Control:GetUnlockCharacterCount(), total))
end

function XUiSkyTowerMain:ShowTips(tips)
    if XTool.UObjIsNil(self.PanelTips) then
        return
    end
    self:StopTipTimer()
    self.TxtTips.text = tips
    self.PanelTips.gameObject:SetActiveEx(true)
    XLuaUiManager.SetMask(true, MaskKeyTips)
    XScheduleManagerPro.ScheduleOnce(self._OnStopTipTimerScheduleCb, self, XMVCA.XSkyTower.TipShowTime * XScheduleManager.SECOND)
end

function XUiSkyTowerMain:_OnStopTipTimerScheduleCb()
    self:StopTipTimer()
    if not XTool.UObjIsNil(self.PanelTips) then
        self.PanelTips.gameObject:SetActiveEx(false)
    end
end

function XUiSkyTowerMain:StopTipTimer()
    XScheduleManagerPro.UnSchedule(self._OnStopTipTimerScheduleCb, self)
    if XLuaUiManager.IsMaskShow(MaskKeyTips) then
        XLuaUiManager.SetMask(false, MaskKeyTips)
    end
end
--endregion

--region 镜头输入
function XUiSkyTowerMain:EnableCameraInput()
    local camera = self._Control:GetCameraModel()
    if not camera then
        return
    end
    camera:ShowDefault()
    if not self._CameraInputInvited then
        self._CameraInputInvited = true
        camera:BindMainInput(self.PanelCameraInput, handler(self, self.OnCameraFloorChanged))
        -- 定位到入口当前注视的楼层，首次进入活动时默认为已解锁的最高楼层
        self._Control:LocateFloor(camera:GetEntranceFloorId(), true, camera:GetDefaultLocalOffsetY())
    else
        camera:SetMainInputEnabled(true)
    end
end

function XUiSkyTowerMain:DisableCameraInput()
    local camera = self._Control:GetCameraModel()
    if camera then
        camera:SetMainInputEnabled(false)
    end
    self.PanelGameplayUi.gameObject:SetActiveEx(true)
end

function XUiSkyTowerMain:ReleaseCameraInput()
    local camera = self._Control:GetCameraModel()
    if camera then
        camera:ReleaseMainInput()
    end
    self._CameraInputInvited = false
end

-- 镜头移动导致所处楼层变化
---@param floorId number
function XUiSkyTowerMain:OnCameraFloorChanged(floorId)
    self._Control:SetCurFloorId(floorId)
end

-- 供场景编辑器实时调参用，正常流程不会调到
function XUiSkyTowerMain:RefreshCameraParamFromEditor(cameraParam)
    local camera = self._Control:GetCameraModel()
    if camera then
        camera:RefreshCameraParam(cameraParam)
    end
end
--endregion

--region 升级镜头动画
-- 播放打开升级弹窗时的镜头动画
function XUiSkyTowerMain:PlayOpenLevelUpCamAnim()
    if self._Control:IsFloorMaxLevel() then
        return
    end
    local lv = self._Control:GetSkyTowerLv()
    local nextLv = lv + 1
    local floorId = self._Control:GetLvFloorId(lv)
    local nextFloorId = self._Control:GetLvFloorId(nextLv)
    local isNewFloor = floorId ~= nextFloorId
    local unlockWorkNum = self._Control:GetLvUnlockWorkNum(nextLv)
    --解锁新楼层 镜头聚焦到最高层
    if isNewFloor then
        self._Control:GetCameraModel():ShowFloorCamera(floorId)
        return
    end
    --解锁工作台 镜头聚焦到新工作台
    if unlockWorkNum > 0 then
        local _, lastWorkPosIndex = self._Control:GetLastUnlockedWork()
        local newWorkIndex = lastWorkPosIndex + unlockWorkNum
        local maxWork = self._Control:GetFloorWorkNum(floorId)
        local index = math.min(newWorkIndex, maxWork)
        self._Control:GetCameraModel():ShowWorkCamera(floorId, index)
        self._Control:GetRoom(floorId):ShowLockFurnitureEffect(index)
        return
    end
    --聚焦到舞台
    local danceFloorId = self._Control:GetDanceFloorId()
    self._Control:GetCameraModel():ShowDanceCamera(danceFloorId)
end

-- 关闭镜头动画
function XUiSkyTowerMain:CloseCamAnim()
    self._Control:GetCameraModel():ShowDefault()
    for floorId = 1, self._Control:GetMaxFloorId() do
        if self._Control:IsExistRoom(floorId) then
            self._Control:GetRoom(floorId):DestoryLockFurnitureEffect()
        end
    end
end
--endregion

--region 分区与事件面板
function XUiSkyTowerMain:InitNavigationPanel()
    ---@type XUiPanelSkyTowerNavigation
    self.NavigationPanel = XUiPanelSkyTowerNavigation.New(self.PanelNavigation, self, handler(self, self.OnNavigationGroupSelected))
end

-- 分区选中回调
---@param groupId number 分区Id，0表示当前没有可用分区
function XUiSkyTowerMain:OnNavigationGroupSelected(groupId)
    self.SelectedGroupId = groupId
    if not XTool.IsNumberValid(groupId) then
        self:HideStorage()
        return
    end
    self:ShowStorageGroup(groupId)
end

-- 分区内要展示的事件Id，已完成的优先，其次取进行中的第一个
function XUiSkyTowerMain:GetGroupStoryPerformId(groupId)
    local onGoingId = 0
    for _, performId in ipairs(self._Control:GetAllPerformIds()) do
        local floorId = self._Control:GetFloorId(performId)
        if XTool.IsNumberValid(floorId)
            and self._Control:GetFloorGroupIdByFloorId(floorId) == groupId then
            if self._Control:CheckPerformFinish(performId) then
                return performId
            end
            if not XTool.IsNumberValid(onGoingId) and self._Control:IsOnGoing(performId) then
                onGoingId = performId
            end
        end
    end
    return onGoingId
end
--endregion

--region 仓库
function XUiSkyTowerMain:InitDynamicTable()
    ---@type XDynamicTableNormal
    self.StorageTable = XDynamicTableNormal.New(self.PanelList)
    self.StorageTable:SetDelegate(self)
    self.StorageTable:SetProxy(XUiGridSkyTowerStorage, self)
    self.GridItem.gameObject:SetActiveEx(false)
    self.PanelListWarehouse.gameObject:SetActiveEx(false)
    self.StorageWorkType = XMVCA.XSkyTower.WorkType.Food
    self.BtnExpand:SetButtonState(CS.UiButtonState.Normal)
    self.GridDish.gameObject:SetActiveEx(false)
    self.PanelDemand.gameObject:SetActiveEx(false)
    self._DemandContent = self.PanelDemand.transform:Find("ImgBg")
    self.BtnDemandClose.gameObject:SetActiveEx(false)
end

-- 展示选中分区的库存
---@param groupId number
function XUiSkyTowerMain:ShowStorageGroup(groupId)
    if self.StorageGroupId ~= groupId then
        self._StorageStates = nil
        self:HideStorageTip()
    end
    self.StorageGroupId = groupId
    self.PanelListWarehouse.gameObject:SetActiveEx(true)
    self:RefreshStorageTitle()
    self:RequestStorageRefresh()
end

function XUiSkyTowerMain:HideStorage()
    self:CancelStorageRefresh()
    self:HideStorageTip()
    self.StorageGroupId = nil
    self._StorageListGroupId = nil
    self._StorageStates = nil
    self.PanelListWarehouse.gameObject:SetActiveEx(false)
end

-- 分区名与当前仓库类型
function XUiSkyTowerMain:RefreshStorageTitle()
    self.TxtArea.text = self._Control:GetFloorGroupName(self.StorageGroupId)
    local index = self.StorageWorkType == XMVCA.XSkyTower.WorkType.Ingredient and 1 or 2
    self.BtnExpand:SetNameByGroup(0, self._Control:GetClientConfigText("MainBtnExpandText", index))
end

-- 同一帧的工位、库存及数据事件合并到下一帧，只读取最终状态
---@param changedGroupId number 库存变化的分区，为空表示全量变化
function XUiSkyTowerMain:RequestStorageRefresh(changedGroupId)
    if not self._StorageRefreshEnabled or not self.StorageTable or not XTool.IsNumberValid(self.StorageGroupId) then
        return
    end
    if XTool.IsNumberValid(changedGroupId) and changedGroupId ~= self.StorageGroupId then
        return
    end
    if self._StorageRefreshTimer then
        return
    end
    self._StorageRefreshCb = self._StorageRefreshCb or handler(self, self.OnStorageRefresh)
    self._StorageRefreshTimer = XScheduleManager.ScheduleNextFrame(self._StorageRefreshCb)
end

function XUiSkyTowerMain:OnStorageRefresh()
    self._StorageRefreshTimer = nil
    if self._StorageRefreshEnabled and not XTool.UObjIsNil(self.GameObject) then
        self:RefreshStorageList()
    end
end

function XUiSkyTowerMain:CancelStorageRefresh()
    if self._StorageRefreshTimer then
        XScheduleManager.UnSchedule(self._StorageRefreshTimer)
        self._StorageRefreshTimer = nil
    end
end

-- 仓库读取库存状态，需求材料复用同一份分区统计的趋势
function XUiSkyTowerMain:GetStorageProductState(data, groupData)
    local productType = self._Control:GetProductTypeByWorkType(data.WorkType)
    local products = groupData and groupData.Products[productType]
    local profit = products and products[data.ProductId]
    --共享统计使用每小时理论净速率，沿用仓库原有每秒精度判断
    local speed = profit and profit.TheoreticalChangeSpeed / XMVCA.XSkyTower.TimeUnit.Hour or 0
    local trend = self._Control:IsZero(speed) and 0 or (speed > 0 and 1 or -1)
    local count = profit and profit.Count or self._Control:GetStorageProductCount(self.StorageGroupId, productType, data.ProductId)
    local limit = self._Control:GetStorageProductLimit(self.StorageGroupId, productType, data.ProductId)
    return count, limit, trend
end

-- 首次展示更新全部格子，后续只刷新数量、容量或趋势发生变化的材料
function XUiSkyTowerMain:RefreshStorageList()
    if not self.StorageTable or not XTool.IsNumberValid(self.StorageGroupId) then
        return
    end
    local groupData = self._Control:GetProductionStatistics()[self.StorageGroupId]
    local productList = self._Control:GetFloorGroupProductList(self.StorageGroupId, self.StorageWorkType)
    local oldList = self.StorageProductList
    local sameProducts = self._StorageListGroupId == self.StorageGroupId and oldList and #oldList == #productList
    if sameProducts then
        for index, data in ipairs(productList) do
            local oldData = oldList[index]
            if oldData.WorkType ~= data.WorkType or oldData.ProductId ~= data.ProductId then
                sameProducts = false
                break
            end
        end
    end
    --数量刷新复用外层及每个材料的状态表，仅首次出现时分配
    local states = self._StorageStates
    if not states then
        states = {}
        self._StorageStates = states
    end
    for index, data in ipairs(productList) do
        local count, limit, trend = self:GetStorageProductState(data, groupData)
        local state = states[index]
        local hadState = state ~= nil
        --先比较再写回，避免复用同一张表后丢失旧值
        local changed = not state or state.Count ~= count or state.Limit ~= limit or state.Trend ~= trend
        if not state then
            state = {}
            states[index] = state
        end
        state.Count, state.Limit, state.Trend = count, limit, trend
        if sameProducts then
            local grid = self.StorageTable:GetGridByIndex(index)
            if grid then
                if not hadState then
                    grid:Refresh(data, self.StorageGroupId, state)
                elseif changed then
                    grid:RefreshAmount(count, limit, trend)
                end
            end
        end
    end
    for index = #productList + 1, #states do
        states[index] = nil
    end
    self:RefreshStorageDemand(groupData)
    if sameProducts then
        return
    end
    self._StorageListGroupId = self.StorageGroupId
    self.StorageProductList = productList
    self.StorageTable:SetDataSource(self.StorageProductList)
    self.StorageTable:ReloadDataSync()
end

---@param grid XUiGridSkyTowerStorage
function XUiSkyTowerMain:OnDynamicTableEvent(evt, index, grid)
    if evt == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self.StorageProductList[index], self._StorageListGroupId, self._StorageStates and self._StorageStates[index])
        grid:UpdateSelect(self._IsStorageHighLight)
    elseif evt == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        self:OnStorageProductClick(index)
    end
end

-- 点击仓库物品，首次选中并定位，再次点击同一物品取消选中
---@param index number 列表下标
function XUiSkyTowerMain:OnStorageProductClick(index)
    local data = self.StorageProductList and self.StorageProductList[index]
    if not data then
        return
    end
    if self._SelectedStorageProductId == data.ProductId and self._SelectedStorageWorkType == data.WorkType then
        self:HideStorageTip()
        return
    end
    self:ShowStorageTip(data.ProductId, data.WorkType)
    self:LocateStorageProduct(data)
end

-- 仓库和需求材料共用定位逻辑，定位正在采集/制作/售卖此物品的最高楼层
function XUiSkyTowerMain:LocateStorageProduct(data)
    local floorId = self._Control:GetGroupMaxProduceFloorId(self.StorageGroupId, data.WorkType, data.ProductId)
    if not XTool.IsNumberValid(floorId) then
        return
    end
    self._Control:LocateFloor(floorId, false)
end

function XUiSkyTowerMain:SetHighLightStorage(id, isStorage, workType)
    self._IsStorageHighLight = isStorage
    local productType = workType and self._Control:GetProductTypeByWorkType(workType)
    self._Control:SetHighLightProductId(id, productType)
    ---@type XUiGridSkyTowerStorage[]
    local grids = self.StorageTable:GetGrids()
    for _, grid in pairs(grids) do
        grid:UpdateSelect(isStorage)
    end
    for _, grid in ipairs(self._GridDishs) do
        grid:UpdateSelect(id ~= nil and not isStorage)
    end
end

function XUiSkyTowerMain:ShowStorageTip(productId, workType)
    -- 单独记录仓库点击项，需求材料的高亮变化不影响再次点击关闭。
    self._SelectedStorageProductId = productId
    self._SelectedStorageWorkType = workType
    local isProduct = workType == XMVCA.XSkyTower.WorkType.Food
    local productList = {}
    if isProduct then
        for _, consume in ipairs(self._Control:GetFoodConsumes(productId)) do
            productList[#productList + 1] = { WorkType = consume.WorkType, ProductId = consume.Id }
        end
    end
    self._DemandProductList = productList
    -- 只有产品开启外侧点击关闭；没有配方时不显示空的需求框。
    self._DemandContent.gameObject:SetActiveEx(#productList > 0)
    self.BtnDemandClose.gameObject:SetActiveEx(isProduct)
    self.PanelDemand.gameObject:SetActiveEx(isProduct)
    self.PanelListWarehouse.transform:SetAsLastSibling()
    self:RefreshStorageDemand(self._Control:GetProductionStatistics()[self.StorageGroupId], true)
    self:SetHighLightStorage(productId, true, workType)
end

function XUiSkyTowerMain:RefreshStorageDemand(groupData, refreshAll)
    local productList = self._DemandProductList
    if not productList then
        return
    end
    for i, data in ipairs(productList) do
        local grid = self._GridDishs[i]
        local isNewGrid = not grid
        if not grid then
            local ui = XUiHelper.Instantiate(self.GridDish, self.GridDish.parent)
            grid = XUiGridSkyTowerStorage.New(ui, self)
            self._GridDishs[i] = grid
            grid.GridDish:AddEventListener(function()
                self:OnDemandProductClick(i)
            end)
        end
        local count, limit, trend = self:GetStorageProductState(data, groupData)
        -- 数量、满仓与趋势统一使用当前分区库存状态
        if refreshAll or isNewGrid then
            grid:Refresh(data, self.StorageGroupId, { Count = count, Limit = limit, Trend = trend })
        else
            grid:RefreshAmount(count, limit, trend)
        end
        grid:Open()
    end
    for i = #productList + 1, #self._GridDishs do
        self._GridDishs[i]:Close()
    end
end

-- 需求项只切换选中与工位定位，保留当前产品的一层配方
function XUiSkyTowerMain:OnDemandProductClick(index)
    local data = self._DemandProductList and self._DemandProductList[index]
    if not data then
        return
    end
    self:SetHighLightStorage(data.ProductId, false, data.WorkType)
    self:LocateStorageProduct(data)
end

function XUiSkyTowerMain:HideStorageTip()
    self.PanelDemand.gameObject:SetActiveEx(false)
    self._SelectedStorageProductId = nil
    self._SelectedStorageWorkType = nil
    self._DemandProductList = nil
    self:SetHighLightStorage(nil, false)
end

--endregion

--region 拖动换位提示
-- 工位拖动状态变化，由XUiSkyTowerCommon广播
---@param fromFloorId number 拖动源楼层，为空表示拖动结束
---@param fromIndex number 拖动源工位下标
---@param toFloorId number 当前悬浮的楼层，为空表示未悬浮在任何工位上
---@param toIndex number 当前悬浮的工位下标
function XUiSkyTowerMain:OnDragStateChange(fromFloorId, fromIndex, toFloorId, toIndex)
    if not XTool.IsNumberValid(fromFloorId) then
        self:ClearDragState()
        self:HideSkillEffectTip()
        return
    end
    self._DragFromFloorId = fromFloorId
    self._DragFromIndex = fromIndex
    self._DragToFloorId = toFloorId
    self._DragToIndex = toIndex
    self:SetOtherUiVisibleForDrag(false)
    self:RefreshSkillEffectTip()
end

function XUiSkyTowerMain:ClearDragState()
    self._DragFromFloorId = nil
    self._DragFromIndex = nil
    self._DragToFloorId = nil
    self._DragToIndex = nil
end

-- 按当前拖动参数重算提示条，不按相同落点缓存，避免漏掉拖动期间的数据变化
function XUiSkyTowerMain:RefreshSkillEffectTip()
    if not XTool.IsNumberValid(self._DragFromFloorId) then
        return
    end
    self:ShowSkillEffectTip(self._Control:GetDragSkillEffectPreview(self._DragFromFloorId, self._DragFromIndex, self._DragToFloorId, self._DragToIndex))
end

-- 刷新角色技能生效状态提示
---@param list XSkyTowerSkillEffectItem[]
function XUiSkyTowerMain:ShowSkillEffectTip(list)
    if XTool.UObjIsNil(self.GridSkillEffectActive) then
        return
    end
    local count = list and #list or 0
    self.PanelSkillEffectActive.gameObject:SetActiveEx(count > 0)
    self._SkillEffectUiList = self._SkillEffectUiList or {}

    for index = 1, count do
        local grid = self._SkillEffectUiList[index]
        if not grid then
            local ui = XUiHelper.Instantiate(self.GridSkillEffectActive, self.PanelSkillEffectActive)
            grid = XTool.InitUiObjectByUi({}, ui)
            self._SkillEffectUiList[index] = grid
            grid.TxtActiveDec.requestImage = XMVCA.XSkyTower.RichTextImageCallBack
        end
        grid.GameObject:SetActiveEx(true)
        local data = list[index]
        -- 头像
        local icon = self._Control:GetCharacterPortrait(data.CharacterId)
        grid.RImgHead:SetRawImageEx(icon)
        -- 描述
        grid.TxtActiveDec.text = self._Control:GetSkillEffectStateDesc(data.SkillId, data.State, true)
        grid.TxtActiveDec:ForcePopulateIcons()
        -- 即将生效/即将失效才画箭头，已生效与未生效是静态状态
        grid.ImgArrow.gameObject:SetActiveEx(data.State == XMVCA.XSkyTower.SkillEffectState.WillActive or data.State == XMVCA.XSkyTower.SkillEffectState.WillDeactivate)
    end

    for index = count + 1, #self._SkillEffectUiList do
        self._SkillEffectUiList[index].GameObject:SetActiveEx(false)
    end
end

function XUiSkyTowerMain:HideSkillEffectTip()
    self.PanelSkillEffectActive.gameObject:SetActiveEx(false)
    self:SetOtherUiVisibleForDrag(true)
end

-- 拖动期间只保留提示条与3D场景，其余UI暂时收起
function XUiSkyTowerMain:SetOtherUiVisibleForDrag(visible)
    if visible then
        if not self._OtherUiHiddenForDrag then
            return
        end
        self._OtherUiHiddenForDrag = false
        local uiList = self._DragHiddenUiList
        local states = self._DragHiddenUiStates
        for i, ui in pairs(uiList) do
            local active = states[i]
            states[i] = nil
            if not XTool.UObjIsNil(ui) then
                ui.gameObject:SetActiveEx(active)
            end
        end
        return
    end
    if self._OtherUiHiddenForDrag then
        return
    end
    self._OtherUiHiddenForDrag = true
    -- 特效节点保持激活会在货币栏恢复显示时重播，起拖时先清掉。
    self._ActivityAssetPanel:HideFx()
    local states = self._DragHiddenUiStates
    for i, ui in pairs(self._DragHiddenUiList) do
        if not XTool.UObjIsNil(ui) then
            -- 每轮重新记录activeSelf，避免恢复时显示本该隐藏的面板
            states[i] = ui.gameObject.activeSelf
            ui.gameObject:SetActiveEx(false)
        end
    end
end
--endregion

--region 按钮
function XUiSkyTowerMain:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnMainUi:AddEventListener(handler(self, self.OnBtnMainUiClick))
    self.BtnTask:AddEventListener(handler(self, self.OnBtnTaskClick))
    self.BtnStatistics:AddEventListener(handler(self, self.OnBtnStatisticsClick))
    self.BtnWorker:AddEventListener(handler(self, self.OnBtnWorkerClick))
    self.BtnSkyTower:AddEventListener(handler(self, self.OnBtnSkyTowerClick))
    self.BtnExpand:AddEventListener(handler(self, self.OnBtnExpandClick))
    self.BtnDemandClose:AddEventListener(handler(self, self.HideStorageTip))
    self:BindHelpBtn(self.BtnHelp, "UiSkyTowerMain")
end

function XUiSkyTowerMain:OnBtnBackClick()
    self:Close()
end

function XUiSkyTowerMain:OnBtnMainUiClick()
    XLuaUiManager.RunMain()
end

function XUiSkyTowerMain:OnBtnTaskClick()
    self._Control:OpenTask()
end

function XUiSkyTowerMain:OnBtnStatisticsClick()
    self._Control:OpenStatistics()
end

function XUiSkyTowerMain:OnBtnWorkerClick()
    XLuaUiManager.Open("UiSkyTowerCook")
end

function XUiSkyTowerMain:OnBtnSkyTowerClick()
    self:PlayOpenLevelUpCamAnim()
    XLuaUiManager.OpenWithCloseCallback("UiSkyTowerLevelUp", function()
        self:CloseCamAnim()
    end)
end

function XUiSkyTowerMain:OnBtnExpandClick()
    self:HideStorageTip()
    local workType = XMVCA.XSkyTower.WorkType
    self.StorageWorkType = self.StorageWorkType == workType.Food and workType.Ingredient or workType.Food
    self._StorageStates = nil
    self:RefreshStorageTitle()
    self:CancelStorageRefresh()
    self:RefreshStorageList()
end
--endregion

function XUiSkyTowerMain:OnProfitRefresh()
    self:StopProfitRefreshTimer()
    self._ProfitRefreshTimer = XScheduleManager.ScheduleNextFrame(function()
        if XTool.UObjIsNil(self.GameObject) then
            return
        end
        self:UpdateTotalGoldSpeed()
    end)
end

function XUiSkyTowerMain:StopProfitRefreshTimer()
    if self._ProfitRefreshTimer then
        XScheduleManager.UnSchedule(self._ProfitRefreshTimer)
        self._ProfitRefreshTimer = nil
    end
end

function XUiSkyTowerMain:UpdateTotalGoldSpeed()
    local goldSpeed = 0
    local profitData = self._Control:GetProductionStatistics()
    for _, groupData in pairs(profitData) do
        goldSpeed = goldSpeed + self._Control:GetFloorValue(groupData and groupData.GoldSpeed or 0, XMVCA.XSkyTower.Digital.One)
    end
    self.TxtGoldSpeed.text = self._Control:GetLargeNumber(goldSpeed) .. "/h"
end

return XUiSkyTowerMain
