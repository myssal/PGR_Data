local XFubenActivityAgency = require("XModule/XBase/XFubenActivityAgency")

---@class XStageMemoryAgency : XAgency
---@field private _Model XStageMemoryModel
local XStageMemoryAgency = XClass(XFubenActivityAgency, "XStageMemoryAgency")
function XStageMemoryAgency:OnInit()
    --初始化一些变量
    self:RegisterActivityAgency()
    XMVCA.XFuben:RegisterFuben(XEnumConst.FuBen.StageType.StageMemory, ModuleId.XStageMemory)
end

function XStageMemoryAgency:InitRpc()
    --实现服务器事件注册
    XRpc.NotifyStageMemoryActivity = handler(self, self.NotifyStageMemoryActivity)
end

function XStageMemoryAgency:NotifyStageMemoryActivity(data)
    self._Model:SetServerData(data)
    self:RefreshRedPoint()
end

function XStageMemoryAgency:InitEvent()
    XEventManager.AddEventListener(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE, self.RefreshRedPoint, self)
    XEventManager.AddEventListener(XEventId.EVENT_ETCD_TIME_CHANGE, self.RefreshRedPoint, self)
    self:RefreshRedPoint()
end

function XStageMemoryAgency:RemoveEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE, self.RefreshRedPoint, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_ETCD_TIME_CHANGE, self.RefreshRedPoint, self)
    XScheduleManagerPro.UnSchedule(self.OnRedPointTimer, self)
    self._NextRedPointRefreshTime = nil
end

-- 只安排下一次开放/结束时刻的单次刷新。
function XStageMemoryAgency:RefreshRedPoint()
    local now = XTime.GetServerNowTimestamp()
    local nextTime = 0
    local config = self._Model:GetActivityConfig()
    if config then
        local function CheckTime(timeId)
            local startTime, endTime = XFunctionManager.GetTimeByTimeId(timeId)
            if startTime and startTime > now and (nextTime == 0 or startTime < nextTime) then
                nextTime = startTime
            end
            if endTime > now and (nextTime == 0 or endTime < nextTime) then
                nextTime = endTime
            end
        end
        CheckTime(self:ExGetConfig().TimeId)
        CheckTime(config.TimeId)
        for _, timeId in ipairs(config.StageTimeIds) do
            CheckTime(timeId)
        end
    end

    if self._NextRedPointRefreshTime ~= nextTime then
        XScheduleManagerPro.UnSchedule(self.OnRedPointTimer, self)
        self._NextRedPointRefreshTime = nextTime
        if nextTime > now then
            XScheduleManagerPro.ScheduleOnce(self.OnRedPointTimer, self,
                (nextTime - now) * XScheduleManagerPro.SECOND)
        end
    end
    XEventManager.DispatchEvent(XEventId.EVENT_STAGE_MEMORY_UPDATE_RED_POINT)
end

function XStageMemoryAgency:OnRedPointTimer()
    self._NextRedPointRefreshTime = nil
    self:RefreshRedPoint()
end

function XStageMemoryAgency:RequestStageChoiceGetReward(index)
    XNetwork.Call("StageMemoryGetRewardRequest", { Index = index }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        XUiManager.OpenUiObtain(res.RewardList)
        self._Model:SetRewardReceived(index)
        XEventManager.DispatchEvent(XEventId.EVENT_STAGE_MEMORY_UPDATE_REWARD)
    end)
end

function XStageMemoryAgency:ExCheckInTime()
    if not self.Super.ExCheckInTime(self) then
        return false
    end
    local config = self._Model:GetActivityConfig()
    if not config then
        return false
    end
    local timeId = config.TimeId
    return XFunctionManager.CheckInTimeByTimeId(timeId)
end

function XStageMemoryAgency:IsShowChallengeRedPoint()
    local config = self._Model:GetActivityConfig()
    if not config then
        return false
    end
    for _, stageId in ipairs(config.StageIds) do
        if self:IsShowStageRedPoint(stageId) then
            return true
        end
    end
    return false
end

function XStageMemoryAgency:IsShowRewardRedPoint()
    if self:ExGetIsLocked() then
        return false
    end
    if self:ExCheckInTime() then
        local config = self._Model:GetActivityConfig()
        if not config then
            return false
        end
        local stages = config.StageIds
        local stageAmount = 0
        for i = 1, #stages do
            local stageId = stages[i]
            local isPassed = XMVCA.XFuben:CheckStageIsPass(stageId)
            if isPassed then
                stageAmount = stageAmount + 1
                --else
                --    -- 未通关 但是已开放
                --    if XFunctionManager.CheckInTimeByTimeId(config.StageTimeIds[i]) then
                --        return true
                --    end
            end
        end

        for i = 1, #config.RequireStages do
            local amount = config.RequireStages[i]
            if stageAmount >= amount then
                if not self._Model:IsRewardReceived(i) then
                    return true
                end
            end
        end
    end
    return false
end

function XStageMemoryAgency:ExGetProgressTip()
    ---@type XTable.XTableStageMemoryActivity
    local activityConfig = self._Model:GetActivityConfig()
    if not activityConfig then
        XLog.Error("[XStageMemoryControl] 找不到活动配置")
        return ""
    end
    local passedStageAmount = 0
    local stages = activityConfig.StageIds
    local totalAmount = #stages
    for i = 1, totalAmount do
        local stageId = stages[i]
        if XMVCA.XFuben:CheckStageIsPass(stageId) then
            passedStageAmount = passedStageAmount + 1
        end
    end
    return passedStageAmount .. "/" .. totalAmount
end

function XStageMemoryAgency:ShowReward(winData)
    XLuaUiManager.Open("UiStageMemorySettlement", winData)
end

function XStageMemoryAgency:IsDisableInstruction(stageId)
    local stageConfig = self._Model:GetStageConfig(stageId)
    if stageConfig then
        if stageConfig.NoInstructionOnUiFightPause then
            return true
        end
    end
    return false
end

-- 活动复开时使用新的开始时间，避免沿用上一期的已读记录。
function XStageMemoryAgency:GetStageViewedKey(stageId)
    local config = self._Model:GetActivityConfig()
    if not config or not stageId or not XPlayer.Id or XPlayer.Id == 0 then
        return nil
    end
    local startTime = XFunctionManager.GetStartTimeByTimeId(config.TimeId) or 0
    return table.concat({
        "StageMemoryStageViewed",
        tostring(XPlayer.Id),
        tostring(config.Id),
        tostring(config.TimeId),
        tostring(startTime),
        tostring(stageId),
    }, "_")
end

function XStageMemoryAgency:IsStageUnlocked(stageId)
    if self:ExGetIsLocked() or not self:ExCheckInTime() then
        return false
    end
    local config = self._Model:GetActivityConfig()
    if not config then
        return false
    end
    for index, id in ipairs(config.StageIds) do
        if id == stageId then
            return XFunctionManager.CheckInTimeByTimeId(config.StageTimeIds[index])
        end
    end
    return false
end

function XStageMemoryAgency:IsStageViewed(stageId)
    local key = self:GetStageViewedKey(stageId)
    return key ~= nil and XSaveTool.GetData(key) == true
end

function XStageMemoryAgency:SetStageViewed(stageId)
    if not self:IsStageUnlocked(stageId) then
        return
    end
    local key = self:GetStageViewedKey(stageId)
    if not key or XSaveTool.GetData(key) == true then
        return
    end
    XSaveTool.SaveData(key, true)
    XEventManager.DispatchEvent(XEventId.EVENT_STAGE_MEMORY_UPDATE_RED_POINT)
end

function XStageMemoryAgency:IsShowStageRedPoint(stageId)
    if not self:IsStageUnlocked(stageId) then
        return false
    end
    -- 兼容旧版已通关的关卡，不重新补发新关卡提示。
    if XMVCA.XFuben:CheckStageIsPass(stageId) then
        return false
    end
    return not self:IsStageViewed(stageId)
end

function XStageMemoryAgency:OpenMain()
    if self:ExCheckInTime() then
        XLuaUiManager.Open("UiStageMemory")
        return true
    end
    XUiManager.TipText("FestivalActivityNotInActivityTime")
    return false
end

function XStageMemoryAgency:CheckActivityComplete(activityId)
    local config = self._Model:GetActivityConfig()
    if not config or config.Id ~= activityId then
        return false
    end

    if XTool.IsTableEmpty(config.RewardIds) then
        return false
    end

    for index = 1, #config.RewardIds do
        if not self._Model:IsRewardReceived(index) then
            return false
        end
    end

    return true
end

-- 返回已领取奖励档数、总奖励档数
function XStageMemoryAgency:GetRewardProgress()
    local config = self._Model:GetActivityConfig()
    if not config or XTool.IsTableEmpty(config.RewardIds) then
        return 0, 0
    end

    local receivedCount = 0
    local totalCount = #config.RewardIds

    for index = 1, totalCount do
        if self._Model:IsRewardReceived(index) then
            receivedCount = receivedCount + 1
        end
    end

    return receivedCount, totalCount
end

return XStageMemoryAgency
