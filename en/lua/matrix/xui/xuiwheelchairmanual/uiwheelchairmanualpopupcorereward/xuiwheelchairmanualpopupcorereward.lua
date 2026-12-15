---@class XUiWheelChairManualPopupCoreReward : XLuaUi
---@field _Control XWheelchairManualControl
local XUiWheelChairManualPopupCoreReward = XLuaUiManager.Register(XLuaUi, "UiWheelChairManualPopupCoreReward")
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiGridWheelChairManualCoreReward = require("XUi/XUiWheelchairManual/UiWheelChairManualPopupCoreReward/XUiGridWheelChairManualCoreReward")
local GridShowAnimationInterval = 0.05

function XUiWheelChairManualPopupCoreReward:OnAwake()
    self.BtnCancel.CallBack = handler(self, self.Close)
    
    self.GridCoreReward.gameObject:SetActiveEx(false)
    self.DynamicTable = XDynamicTableNormal.New(self.ScrollViewReward)
    self.DynamicTable:SetProxy(XUiGridWheelChairManualCoreReward, self)
    self.DynamicTable:SetDelegate(self)
end

function XUiWheelChairManualPopupCoreReward:OnStart()
    self.TxtTitle.text = XMVCA.XWheelchairManual:GetWheelchairManualConfigString("CoreRewardTitle")

    self.TxtRewardNum.text = ""
    self.TxtRewardNum2.text = ""
    self:InitRewardList()
end

function XUiWheelChairManualPopupCoreReward:OnEnable()
    self:RefreshRewardList(true)
    if not XTool.IsTableEmpty(self._CoreRewardTimeStates) then
        XScheduleManagerPro.ScheduleForever(self.OnRewardTimeTick, self, XScheduleManagerPro.SECOND)
    end
end

function XUiWheelChairManualPopupCoreReward:OnDisable()
    self:StopGridEnterAnimation()
    XScheduleManagerPro.UnSchedule(self.OnRewardTimeTick, self)
end

function XUiWheelChairManualPopupCoreReward:OnGetLuaEvents()
    return {
        XEventId.EVENT_WHEELCHAIRMANUAL_LOTTO_DRAW_SUCCESS,
        XEventId.EVENT_LOTTO_UPDATE_GROUP_DATA,
        XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE
    }
end

function XUiWheelChairManualPopupCoreReward:OnNotify(event, ...)
    if event == XEventId.EVENT_WHEELCHAIRMANUAL_LOTTO_DRAW_SUCCESS then
        local lottoId = ...
        if not XMVCA.XWheelchairManual:CheckCoreRewardContainsLottoId(lottoId) then
            return
        end
    end
    self:RefreshRewardList()
end

function XUiWheelChairManualPopupCoreReward:InitRewardList()
    self._AllRewardConfigs = self._Control:GetWheelchairManualCoreRewardCfgs()
end

function XUiWheelChairManualPopupCoreReward:RefreshRewardList(playAnimation)
    self:StopGridEnterAnimation()
    self._PlayGridEnterAnimation = playAnimation == true
    local agency = XMVCA.XWheelchairManual
    local receivedCount = 0
    local totalCount = 0
    local completedById = {}

    self._RewardConfigs = {}
    self._CoreRewardTimeStates = {}

    for _, cfg in pairs(self._AllRewardConfigs) do
        local received, total = agency:GetCoreRewardProgress(cfg)
        if XTool.IsNumberValid(cfg.TimeId) then
            self._CoreRewardTimeStates[cfg.TimeId] = agency:CheckInTime(cfg.TimeId)
        end

        if total > 0 then
            self._RewardConfigs[#self._RewardConfigs + 1] = cfg
            completedById[cfg.Id] = received == total
            receivedCount = receivedCount + received
            totalCount = totalCount + total
        end
    end

    table.sort(self._RewardConfigs, function(a, b)
        -- 未全部领取的在前，全部领取的在后
        if completedById[a.Id] ~= completedById[b.Id] then
            return not completedById[a.Id]
        end

        -- 同领取状态下，限时卡片在前
        local aIsLimited = XTool.IsNumberValid(a.TimeId)
        local bIsLimited = XTool.IsNumberValid(b.TimeId)
        if aIsLimited ~= bIsLimited then
            return aIsLimited
        end

        return a.Id < b.Id
    end)

    self.TxtRewardNum.text = tostring(receivedCount)
    self.TxtRewardNum2.text = "/" .. tostring(totalCount)

    self.DynamicTable:SetDataSource(self._RewardConfigs)
    self.DynamicTable:ReloadDataSync()
end

function XUiWheelChairManualPopupCoreReward:OnRewardTimeTick()
    local agency = XMVCA.XWheelchairManual

    for timeId, wasInTime in pairs(self._CoreRewardTimeStates or table.empty) do
        if wasInTime ~= agency:CheckInTime(timeId) then
            self:RefreshRewardList()
            return
        end
    end

    for _, grid in pairs(self.DynamicTable:GetGrids() or table.empty) do
        grid:RefreshTime()
    end
end

function XUiWheelChairManualPopupCoreReward:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Open()

    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:StopAnimation("GridEnable", false, false)
        grid:ForceSkipToEndAnimation("GridEnable")
        grid:Refresh(self.DynamicTable.DataSource[index])
        grid:SetRootCanvasGroupAlpha(self._PlayGridEnterAnimation and 0 or 1)

    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE then
        -- 滚动回收时，结束旧队列，避免操作已复用的格子。
        if self._GridEnterAnimationTimer then
            self:StopGridEnterAnimation()
        end
        grid:SetRootCanvasGroupAlpha(1)
        grid:Close()

    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        if not self._PlayGridEnterAnimation then
            return
        end
        self._PlayGridEnterAnimation = false

        local indexes = {}
        for gridIndex in pairs(self.DynamicTable:GetGrids()) do
            indexes[#indexes + 1] = gridIndex
        end
        table.sort(indexes)

        if #indexes == 0 then
            return
        end

        local position = 1
        self._GridEnterAnimationTimer = XScheduleManager.Schedule(function()
            local item = self.DynamicTable:GetGridByIndex(indexes[position])
            if item then
                item:SetRootCanvasGroupAlpha(1)
                item:PlayAnimation("GridEnable")
            end

            position = position + 1
            if position > #indexes then
                self._GridEnterAnimationTimer = nil
            end
        end, GridShowAnimationInterval * XScheduleManager.SECOND, #indexes, 0)
    end
end

function XUiWheelChairManualPopupCoreReward:StopGridEnterAnimation()
    if self._GridEnterAnimationTimer then
        XScheduleManager.UnSchedule(self._GridEnterAnimationTimer)
        self._GridEnterAnimationTimer = nil
    end

    self._PlayGridEnterAnimation = false

    for _, grid in pairs(self.DynamicTable:GetGrids()) do
        grid:StopAnimation("GridEnable", false, false)
        grid:ForceSkipToEndAnimation("GridEnable")
        grid:SetRootCanvasGroupAlpha(1)
    end
end

function XUiWheelChairManualPopupCoreReward:OnDestroy()
    self.DynamicTable:RecycleAllTableGrid()
end

return XUiWheelChairManualPopupCoreReward
