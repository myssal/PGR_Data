local XMainLineBWQuestBaseAction = require("XUi/XUiMainLineBW/Hud/Action/XMainLineBWQuestBaseAction")

---@class XMainLineBWQuestTimerAction : XMainLineBWQuestBaseAction
local XMainLineBWQuestTimerAction = XClass(XMainLineBWQuestBaseAction, "XMainLineBWQuestTimerAction")

function XMainLineBWQuestTimerAction:OnInit(delay)
    self._Delay = delay or 0
end

function XMainLineBWQuestTimerAction:Execute()
    self:StopTimer()
    if self._Delay and self._Delay > 0 then
        XScheduleManagerPro.ScheduleOnce(XMainLineBWQuestTimerAction._OnFinishScheduleCb, self, self._Delay)

    else
        self:Finish()
    end
end

function XMainLineBWQuestTimerAction:OnFinish()
    self:StopTimer()
end

function XMainLineBWQuestTimerAction:OnDestroy()
    self:StopTimer()
end

function XMainLineBWQuestTimerAction:StopTimer()
    XScheduleManagerPro.UnSchedule(XMainLineBWQuestTimerAction._OnFinishScheduleCb, self)
end

function XMainLineBWQuestTimerAction:OnPause()
    self:StopTimer()
    self:Finish()
end

function XMainLineBWQuestTimerAction:GetActionType()
    return XMainLineBWQuestBaseAction.ActionType.Timer
end

function XMainLineBWQuestTimerAction:_OnFinishScheduleCb()
    self:Finish()
end

return XMainLineBWQuestTimerAction