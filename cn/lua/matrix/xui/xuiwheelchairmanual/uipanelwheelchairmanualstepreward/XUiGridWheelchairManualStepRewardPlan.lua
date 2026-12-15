local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
---@class XUiGridWheelchairManualStepRewardPlan: XUiNode
---@field _Control XWheelchairManualControl
local XUiGridWheelchairManualStepRewardPlan = XClass(XUiNode, 'XUiGridWheelchairManualStepRewardPlan')

---@param rootUi XLuaUi
function XUiGridWheelchairManualStepRewardPlan:OnStart(rootUi)
    self.Grid256New.gameObject:SetActiveEx(false)
    self.RootUi = rootUi
end

function XUiGridWheelchairManualStepRewardPlan:RefreshData(planId, index)
    self.PlanId = planId
    self.Index= index
    local isSpecial = self._Control:GetManualPlanIsSpecial(self.PlanId)
    local isCurrent = self.PlanId == self._Control:GetCurActivityCurrentPlanId()
    self.ImgBg.gameObject:SetActiveEx(not isSpecial)
    self.ImgSpecialBg.gameObject:SetActiveEx(isSpecial)

    -- 判断当前进度
    local passCount, allCount = XMVCA.XWheelchairManual:GetPlanProcess(self.PlanId)
    local isProcessValid = XTool.IsNumberValid(allCount)
    
    
    -- 奖励领取情况
    local isFinish = XMVCA.XWheelchairManual:CheckPlanTasksFinished(self.PlanId)
    local isAchieved = self._Control:CheckPlanIsGetReward(self.PlanId)

    self.PanelReceive.gameObject:SetActiveEx(false)
    self.Collect.gameObject:SetActiveEx(false)

    self._CanReceive = XMVCA.XWheelchairManual:CheckPlanCanGetReward(self.PlanId)
    self.BtnClick:ShowReddot(self._CanReceive)

    -- 进度显示控制
    if isCurrent and not isAchieved then
        if isProcessValid then
            self.TxtProcess.text = XUiHelper.FormatText(XMVCA.XWheelchairManual:GetWheelchairManualConfigString('CommonProcessLabel'), passCount, allCount)
        end
    end
    self.TxtProcess.gameObject:SetActiveEx(isProcessValid and isCurrent and not isAchieved)
    self.PanelOngoing.gameObject:SetActiveEx(isCurrent and not isFinish)
    self.Normal.gameObject:SetActiveEx(not isCurrent or isFinish)
    -- 刷新奖励道具
    self:RefreshRewardGrids()
    
    self.BtnClick:SetNameByGroup(0, XUiHelper.FormatText(XMVCA.XWheelchairManual:GetWheelchairManualConfigString('PlanTitle'), self.Index))
    self.BtnClick:SetRawImage(self._Control:GetManualPlanTitleIcon(self.PlanId))
end

function XUiGridWheelchairManualStepRewardPlan:RefreshRewardGrids()
    self._RewardGrids = self._RewardGrids or {}
    self._RewardTimeEntries = {}
    
    -- 隐藏旧格子，后面按当前奖励列表重新使用
    for _, grid in ipairs(self._RewardGrids) do
        grid.GameObject:SetActiveEx(false)
    end
    local agency = XMVCA.XWheelchairManual
    local rewardGoodList = {}

    -- 奖励包展开成道具列表，每个道具保留所属奖励包的状态
    for _, entry in ipairs(agency:GetPlanRewardEntries(self.PlanId)) do
        if entry.IsInTime then
            local rewards = XRewardManager.GetRewardList(entry.RewardId) or {}
            for _, reward in ipairs(rewards) do
                rewardGoodList[#rewardGoodList + 1] = {
                    Reward = reward,
                    Entry = entry,
                }
            end
        end
    end

    for index, item in ipairs(rewardGoodList) do
        local grid = self._RewardGrids[index]
        if not grid then
            local go = CS.UnityEngine.GameObject.Instantiate(self.Grid256New, self.Grid256New.transform.parent)
            grid = XUiGridCommon.New(self.RootUi, go)
            self._RewardGrids[index] = grid

            grid:SetProxyClickFunc(function()
                local currentEntry = self._RewardTimeEntries[index]
                if currentEntry and XMVCA.XWheelchairManual:CheckPlanRewardEntryCanReceive(self.PlanId, currentEntry.RewardType, currentEntry.RewardId) then
                    self.Parent:RequestPlanReward()
                    return false
                end
                return true
            end)
        end
        local entry = item.Entry
        self._RewardTimeEntries[index] = entry
        grid:Refresh(item.Reward)
        grid.GameObject:SetActiveEx(true)
        
        grid.PanelEffect.gameObject:SetActiveEx(entry.CanReceive)
        grid:SetReceived(entry.IsReceived)
    end
    
    self:RefreshRewardTimes()
end

function XUiGridWheelchairManualStepRewardPlan:RefreshRewardTimes()
    local now = XTime.GetServerNowTimestamp()
    local agency = XMVCA.XWheelchairManual

    for index, entry in ipairs(self._RewardTimeEntries or {}) do
        local grid = self._RewardGrids[index]
        local endTime = entry.IsLimited and XFunctionManager.GetEndTimeByTimeId(entry.TimeId) or 0
        local showTime = endTime > now and agency:CheckInTime(entry.TimeId)
        
        grid.TagLimitedTimeReward.gameObject:SetActiveEx(showTime)
        if showTime then
            grid.TxtTime.text = XUiHelper.GetTime(endTime - now, XUiHelper.TimeFormatType.ACTIVITY)
        end
    end
end

function XUiGridWheelchairManualStepRewardPlan:OnClickEvent()
    if not XMVCA.XWheelchairManual:CheckPlanCanGetReward(self.PlanId) then
        return
    end
    self.Parent:RequestPlanReward()
end

function XUiGridWheelchairManualStepRewardPlan:SetRootCanvasGroupAlpha(alpha)
    self.CanvasGroup.alpha = alpha
end

return XUiGridWheelchairManualStepRewardPlan
