---@class XUiWheelChairManualPopupCoreReward : XLuaUi
---@field _Control XWheelchairManualControl
local XUiWheelChairManualPopupCoreReward = XLuaUiManager.Register(XLuaUi, "UiWheelChairManualPopupCoreReward")
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiGridWheelChairManualCoreReward = require("XUi/XUiWheelchairManual/UiWheelChairManualPopupCoreReward/XUiGridWheelChairManualCoreReward")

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
    self:RefreshRewardList()
    if not XTool.IsTableEmpty(self._CoreRewardTimeStates) then
        XScheduleManagerPro.ScheduleForever(self.OnRewardTimeTick, self, XScheduleManagerPro.SECOND)
    end
end

function XUiWheelChairManualPopupCoreReward:OnDisable()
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

function XUiWheelChairManualPopupCoreReward:RefreshRewardList()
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
    self.DynamicTable:ReloadDataASync()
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
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self._RewardConfigs[index])
    end
end

function XUiWheelChairManualPopupCoreReward:OnDestroy()
    self.DynamicTable:RecycleAllTableGrid()
end

return XUiWheelChairManualPopupCoreReward
