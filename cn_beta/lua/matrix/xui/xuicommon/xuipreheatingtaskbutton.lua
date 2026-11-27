---@class XUiPreHeatingTaskButton : XUiNode
local XUiPreHeatingTaskButton = XClass(XUiNode, "XUiPreHeatingTaskButton")

function XUiPreHeatingTaskButton:OnStart()
    self.TaskGroupId = 0
    self.TimeId = 0
    self.TaskEndTime = 0
    self.BtnTask = self.Transform:GetComponent(typeof(CS.XUiComponent.XUiButton))
    self.BtnTask:AddEventListener(handler(self, self.OnClickTask))
end

function XUiPreHeatingTaskButton:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.RefreshDisplay, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.RefreshDisplay, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self.RefreshDisplay, self)
    self:RefreshDisplay()
end

function XUiPreHeatingTaskButton:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.RefreshDisplay, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.RefreshDisplay, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self.RefreshDisplay, self)
    self:StopCountDown()
end

---@param gameActivityId number 对应玩法活动表的 Id
---@param gameType number XEnumConst.PreHeatingTask.GameType
function XUiPreHeatingTaskButton:Refresh(gameActivityId, gameType)
    self.TaskGroupId = XMVCA.XPreHeatingTask:GetActivityTaskGroupId(gameType, gameActivityId)
    if XTool.IsNumberValid(self.TaskGroupId) and XTaskConfig.IsTimeLimitTaskInTime(self.TaskGroupId) then
        self:Open()
        self:RefreshDisplay()
    else
        self:Close()
    end
end

function XUiPreHeatingTaskButton:RefreshDisplay()
    if not XTool.IsNumberValid(self.TaskGroupId) then
        return
    end
    if not XTaskConfig.IsTimeLimitTaskInTime(self.TaskGroupId) then
        self:Close()
        return
    end
    local _, endTime = XTaskConfig.GetTimeLimitTaskTime(self.TaskGroupId)
    self.TaskEndTime = endTime
    local done, total, reddot, timeId = XMVCA.XPreHeatingTask:GetTaskGroupProgress(self.TaskGroupId)
    self.BtnTask:SetNameByGroup(0, CS.XTextManager.GetText("ActivityCenterNormalMissions"))
    self.BtnTask:SetNameByGroup(1, done .. "/" .. total)
    self.BtnTask:ShowReddot(reddot)
    local isCompleted = total > 0 and done >= total
    self.Completed.gameObject:SetActiveEx(isCompleted)
    local isTimeLimit = not isCompleted and XTool.IsNumberValid(timeId)
    self.TimeId = isTimeLimit and timeId or 0
    self.BtnTask:ShowTag(isTimeLimit)
    self:RefreshLimitedTime()
    -- 完成态不显示倒计时，但仍检查任务组到期，届时隐藏整个按钮。
    if self.TaskEndTime > 0 and not self.CountDownTimerId then
        self.CountDownTimerId = XScheduleManager.ScheduleForever(handler(self, self.RefreshLimitedTime), XScheduleManager.SECOND, 0)
    elseif self.TaskEndTime <= 0 then
        self:StopCountDown()
    end
end

function XUiPreHeatingTaskButton:RefreshLimitedTime()
    if self.TaskEndTime > 0 and XTimeUtil.GetLeftTime(self.TaskEndTime) <= 0 then
        self.TaskEndTime = 0
        self:Close()
        return
    end
    local text = ""
    if XTool.IsNumberValid(self.TimeId) then
        local leftTime = XTimeUtil.GetLeftTimeByTimeId(self.TimeId)
        text = XTimeUtil.FormatDurationSingle(leftTime, XTimeUtil.DurationStyle.Short)
    end
    self.BtnTask:SetTxtByObjName("TxtNew", text, true)
end

function XUiPreHeatingTaskButton:StopCountDown()
    if self.CountDownTimerId then
        XScheduleManager.UnSchedule(self.CountDownTimerId)
        self.CountDownTimerId = nil
    end
end

function XUiPreHeatingTaskButton:OnClickTask()
    if XTool.IsNumberValid(self.TaskGroupId) then
        if not XTaskConfig.IsTimeLimitTaskInTime(self.TaskGroupId) then
            self:RefreshDisplay()
            XUiManager.TipMsg(CS.XTextManager.GetText("ActivityAlreadyOver"))
            return
        end
        XLuaUiManager.Open("UiActivityCenterComPreviewPopup", self.TaskGroupId)
    end
end

function XUiPreHeatingTaskButton:OnRelease()
    self:StopCountDown()
end

return XUiPreHeatingTaskButton
