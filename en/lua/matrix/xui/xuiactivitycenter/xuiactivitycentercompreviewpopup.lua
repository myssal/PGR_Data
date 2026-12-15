local XUiActivityCenterPreviewTaskGrid = require("XUi/XUiActivityCenter/XUiActivityCenterPreviewTaskGrid")
local XUiNodeList = require("XUi/XUiCommon/XUiNodeList")

---@class XUiActivityCenterComPreviewPopup : XLuaUi
local XUiActivityCenterComPreviewPopup = XLuaUiManager.Register(XLuaUi, "UiActivityCenterComPreviewPopup")

---@param taskGroupId number TaskTimeLimit 表的任务组 Id
function XUiActivityCenterComPreviewPopup:OnStart(taskGroupId)
    self._TaskGroupId = taskGroupId or 0
end
function XUiActivityCenterComPreviewPopup:OnAwake()
    self.BtnTanchuangClose:AddLuaEventListener(self.Close, self)
    self.BtnClosePopup:AddLuaEventListener(self.Close, self)
    self.TaskList = XUiNodeList.New(self.GridTask, self.PanelSet.transform, XUiActivityCenterPreviewTaskGrid, self)
    self._TaskDataList = {}
end


function XUiActivityCenterComPreviewPopup:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.RefreshTaskList, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.RefreshTaskList, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self.RefreshTaskList, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_FINISH_FAIL, self.RefreshTaskList, self)
    self.TaskTimeTimerId = XScheduleManager.ScheduleForever(handler(self, self.RefreshTaskTime), XScheduleManager.SECOND)
    self:RefreshTaskList()
end

function XUiActivityCenterComPreviewPopup:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.RefreshTaskList, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.RefreshTaskList, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self.RefreshTaskList, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_FINISH_FAIL, self.RefreshTaskList, self)
    self:StopTaskTimeTimer()
    self.TaskList:CloseAll()
end

function XUiActivityCenterComPreviewPopup:RefreshTaskTime()
    local taskGroupConfig = XTaskConfig.GetTimeLimitTaskCfg(self._TaskGroupId)
    local _, endTime = XTaskConfig.GetTimeLimitTaskTime(self._TaskGroupId)
    local leftTime = XTimeUtil.GetLeftTime(endTime)
    if leftTime <= 0 then
        self:StopTaskTimeTimer()
        self:Close()
        XUiManager.TipMsg(XUiHelper.GetText("ActivityAlreadyOver"))
        return
    end
    if #taskGroupConfig.DayTaskId > 0 then
        leftTime = math.min(leftTime, XTimeUtil.GetLeftTime(XTime.GetSeverNextRefreshTime()))
    elseif #taskGroupConfig.WeekTaskId > 0 then
        local weekOfDay, epochTime = XDataCenter.TaskManager.GetWeeklyTaskRefreshTime()
        leftTime = math.min(leftTime, XTime.GetNextWeekOfDayStartWithMon(weekOfDay, epochTime))
    end
    self.PanelTime.gameObject:SetActiveEx(leftTime > 0)
    self.TxtTime.text = leftTime > 0 and XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY) or ""
end

function XUiActivityCenterComPreviewPopup:StopTaskTimeTimer()
    if self.TaskTimeTimerId then
        XScheduleManager.UnSchedule(self.TaskTimeTimerId)
        self.TaskTimeTimerId = nil
    end
end

function XUiActivityCenterComPreviewPopup:RefreshTaskList()
    self._TaskDataList = XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(self._TaskGroupId)
    self.TaskList:Refresh(#self._TaskDataList, function(index, grid)
        grid:Update(self._TaskDataList[index])
    end)
    self:RefreshTaskTime()
end

function XUiActivityCenterComPreviewPopup:OnDestroy()
    self:StopTaskTimeTimer()
end

return XUiActivityCenterComPreviewPopup
