local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
---@class XUiPanelWheelchairManualStepReward: XUiNode
---@field _Control XWheelchairManualControl
local XUiPanelWheelchairManualStepReward = XClass(XUiNode, "XUiPanelWheelchairManualStepReward")
local XUiGridWheelchairManualStepRewardPlan = require('XUi/XUiWheelchairManual/UiPanelWheelchairManualStepReward/XUiGridWheelchairManualStepRewardPlan')
local XUiGridWheelchairManualStepRewardGet = require('XUi/XUiWheelchairManual/UiPanelWheelchairManualStepReward/XUiGridWheelchairManualStepRewardGet')
local GridShowAnimationInterval = 0.05

function XUiPanelWheelchairManualStepReward:OnStart()
    self.TabId = XMVCA.XWheelchairManual:GetCurActivityTabIdAndPanelUrlByTabType(XEnumConst.WheelchairManual.TabType.StepReward)
    self.DynamicTable = XDynamicTableNormal.New(self.ListStep)
    self.DynamicTable:SetDelegate(self)
    self.DynamicTable:SetProxy(XUiGridWheelchairManualStepRewardPlan, self, self.Parent)
    self.GridStep.gameObject:SetActiveEx(false)
    self:InitCharacterAndWeaponShow()
    self.BtnTask.CallBack = handler(self, self.OnBtnGetClick)
    XMVCA.XWheelchairManual:SetSubActivityIsOld(XEnumConst.WheelchairManual.ReddotKey.StepRewardNew)
    self._IsRequestingPlanReward = false
    
    local agency = XMVCA.XWheelchairManual
    self._RewardTipsText = agency:GetWheelchairManualConfigString("PlanLimitedRewardTips",1)
    self._RewardTipsTimeId = agency:GetWheelchairManualConfigNum("PlanLimitedRewardTips",2)
end

function XUiPanelWheelchairManualStepReward:OnEnable()
    self:RefreshPlanShow(true)
    self:RefreshCharacterAndWeaponShow()
    self:RefreshRewardTimeTips()
    self:StartRewardTimeTimer()
    self:PlayAnimation("Enable")
end

function XUiPanelWheelchairManualStepReward:OnDisable()
    self:StopGridEnterAnimation()
    self:StopRewardTimeTimer()
    self.DynamicTable:RecycleAllTableGrid()
end

function XUiPanelWheelchairManualStepReward:InitCharacterAndWeaponShow()
    local cfg = self._Control:GetCurActivityCharacterPlanCfg()
    local planIds = self._Control:GetCurActivityPlanIds()
    self._BtnCharacter = XUiGridWheelchairManualStepRewardGet.New(self.BtnCharacter, self, 'UiCharacterDetail', cfg.CharacterId, XMVCA.XCharacter:GetCharacterFullNameStr(cfg.CharacterId), planIds[cfg.CharacterPlanIndex], cfg.CharacterPlanIndex)
    self._BtnCharacter:Open()

    self._BtnWeapon = XUiGridWheelchairManualStepRewardGet.New(self.BtnWeapon, self, 'UiEquipPreviewV2P6', cfg.WeaponId, XMVCA.XEquip:GetEquipName(cfg.WeaponId), planIds[cfg.WeaponPlanIndex], cfg.WeaponPlanIndex)
    self._BtnWeapon:Open()
end

function XUiPanelWheelchairManualStepReward:RefreshPlanShow(playAnimation)
    self:StopGridEnterAnimation()
    self._PlayGridEnterAnimation = playAnimation == true
    local planIds = self._Control:GetCurActivityPlanIds()
    
    -- 优先索引到最早可领取的阶段
    local currentPlanIndex = self._Control:GetCurActivityMinPlanCanGetIndex()
    
    -- 如果没有可领取的，那么显示当前进行的阶段
    if not XTool.IsNumberValid(currentPlanIndex) then
        currentPlanIndex = self._Control:GetCurActivityCurrentPlanIndex()
    end
    
    if not XTool.IsTableEmpty(planIds) then
        self.DynamicTable:SetDataSource(planIds)
        self.DynamicTable:ReloadDataSync(currentPlanIndex)
    end
    self._IsAllPlanRewardsReceived  = XMVCA.XWheelchairManual:CheckAllPlanRewardsReceived()
    self.BtnTask:SetButtonState(self._IsAllPlanRewardsReceived and CS.UiButtonState.Disable or CS.UiButtonState.Normal)
end

function XUiPanelWheelchairManualStepReward:RefreshCharacterAndWeaponShow()
    self._BtnCharacter:RefreshState()
    self._BtnWeapon:RefreshState()
end

function XUiPanelWheelchairManualStepReward:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Open()

    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:StopAnimation("GridEnable", false, false)
        grid:ForceSkipToEndAnimation("GridEnable")
        grid:RefreshData(self.DynamicTable.DataSource[index], index)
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

function XUiPanelWheelchairManualStepReward:OnBtnGetClick()
    if self._IsAllPlanRewardsReceived  then
        return
    end
    
    local tabId = XMVCA.XWheelchairManual:GetCurActivityTabIdAndPanelUrlByTabType(XEnumConst.WheelchairManual.TabType.StepTask)
    if XTool.IsNumberValid(tabId) then
        local tabIndex = XMVCA.XWheelchairManual:GetCurActivityTabIndexByTabType(tabId)

        if XTool.IsNumberValid(tabIndex) then
            XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_TAB_GOTO, tabIndex)
        end
    end
end

function XUiPanelWheelchairManualStepReward:RequestPlanReward()
    if self._IsRequestingPlanReward then
        return
    end

    self._IsRequestingPlanReward = true
    XDataCenter.ItemManager.SetAutoGiftRewardShowLock(true)

    XMVCA.XWheelchairManual:RequestWheelchairManualGetPlanReward(function(success, rewardList)
        self._IsRequestingPlanReward = false

        if success then
            self:RefreshPlanShow()
            self:RefreshCharacterAndWeaponShow()
            self._Control:ShowRewardList(rewardList)
        else
            XDataCenter.ItemManager.SetAutoGiftRewardShowLock(false)
        end
    end)
end

function XUiPanelWheelchairManualStepReward:StartRewardTimeTimer()
    self:StopRewardTimeTimer()
    self._RewardTimeStates = {}
    local agency = XMVCA.XWheelchairManual
    local planIds = self._Control:GetCurActivityPlanIds() or {}

    for _, planId in ipairs(planIds) do
        for _, entry in ipairs(agency:GetPlanRewardEntries(planId)) do
            if entry.IsLimited then
                self._RewardTimeStates[entry.TimeId] = entry.IsInTime
            end
        end
    end

    if XTool.IsTableEmpty(self._RewardTimeStates)  and not XTool.IsNumberValid(self._RewardTipsTimeId) then
        return
    end
    
    XScheduleManagerPro.ScheduleForever(XUiPanelWheelchairManualStepReward.OnRewardTimeTick, self, XScheduleManagerPro.SECOND)
end

function XUiPanelWheelchairManualStepReward:StopRewardTimeTimer()
    XScheduleManagerPro.UnSchedule(XUiPanelWheelchairManualStepReward.OnRewardTimeTick,self)
    self._RewardTimeStates = nil
end

function XUiPanelWheelchairManualStepReward:OnRewardTimeTick()
    self:RefreshRewardTimeTips()
    local agency = XMVCA.XWheelchairManual
    local hasChanged = false

    for timeId, oldInTime in pairs(self._RewardTimeStates or {}) do
        local isInTime = agency:CheckInTime(timeId)
        if oldInTime ~= isInTime then
            self._RewardTimeStates[timeId] = isInTime
            hasChanged = true
        end
    end

    local planIds = self.DynamicTable.DataSource or {}
    for index, grid in pairs(self.DynamicTable:GetGrids() or {}) do
        local planId = planIds[index]
        if planId then
            if hasChanged then
                -- 奖励开始或结束：更新道具列表、领取状态和倒计时
                grid:RefreshData(planId, index)
            else
                -- 时间范围没变：只更新倒计时
                grid:RefreshRewardTimes()
            end
        end
    end

    if hasChanged then
        local isAllPlanRewardsReceived = agency:CheckAllPlanRewardsReceived()

        if self._IsAllPlanRewardsReceived ~= isAllPlanRewardsReceived then
            self._IsAllPlanRewardsReceived = isAllPlanRewardsReceived
            self.BtnTask:SetDisable(isAllPlanRewardsReceived)
        end
        XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT)
        XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_MAINLEFTENTRANCE_REDDOT)
    end
end

function XUiPanelWheelchairManualStepReward:RefreshRewardTimeTips()
    local timeId = self._RewardTipsTimeId
    local showTips = not string.IsNilOrEmpty(self._RewardTipsText) and XTool.IsNumberValid(timeId) and XFunctionManager.CheckInTimeByTimeId(timeId, false)
    
    local leftTime = 0
    if showTips then
        leftTime = XFunctionManager.GetEndTimeByTimeId(timeId) - XTime.GetServerNowTimestamp()
        showTips = leftTime > 0
    end
    self.TxtTipsTime.gameObject:SetActiveEx(showTips)
    if showTips then
        local timeText = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY)
        self.TxtTipsTime.text = XUiHelper.FormatText(self._RewardTipsText,timeText)
    end
end

function XUiPanelWheelchairManualStepReward:StopGridEnterAnimation()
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

return XUiPanelWheelchairManualStepReward
