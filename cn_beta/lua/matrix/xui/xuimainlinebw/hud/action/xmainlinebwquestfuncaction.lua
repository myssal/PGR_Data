local XMainLineBWQuestBaseAction = require("XUi/XUiMainLineBW/Hud/Action/XMainLineBWQuestBaseAction")

---@class XMainLineBWQuestFuncAction : XMainLineBWQuestBaseAction
local XMainLineBWQuestFuncAction = XClass(XMainLineBWQuestBaseAction, "XMainLineBWQuestFuncAction")

function XMainLineBWQuestFuncAction:OnInit(func, caller, ...)
    self._Func = func
    self._Caller = caller
    local n = select("#", ...)
    if n > 0 then
        self._Args = {...}
    else
        self._Args = nil
    end
    self._IsPause = false
end

function XMainLineBWQuestFuncAction:Execute()
    if not self._Func then
        return self:Finish()
    end
    if self._Args then
        self._Func(self._Caller, table.unpack(self._Args))
    else
        self._Func(self._Caller)
    end
    
    self:Finish()
end

function XMainLineBWQuestFuncAction:OnDestroy()
    self:OnFinish()
end

function XMainLineBWQuestFuncAction:Finish()
    --结束时被暂停了，则不执行完成逻辑
    if self._IsPause then
        return
    end
    XMainLineBWQuestBaseAction.Finish(self)
end

function XMainLineBWQuestFuncAction:OnFinish()
    self._Func = nil
    self._Caller = nil
    self._Args = nil
end

function XMainLineBWQuestFuncAction:OnPause()
    self._IsPause = true
end

function XMainLineBWQuestFuncAction:OnResume()
    --暂停窗口期挡掉的Finish在恢复时补完成(此前_IsPause置位后无人复位，
    --该行为永远无法Finish回收，走基类OnResume会跳过本行为直接跑下一个导致泄漏)
    if self._IsPause then
        self._IsPause = false
        return XMainLineBWQuestBaseAction.Finish(self)
    end
    XMainLineBWQuestBaseAction.OnResume(self)
end

function XMainLineBWQuestFuncAction:GetActionType()
    return XMainLineBWQuestBaseAction.ActionType.Func
end

return XMainLineBWQuestFuncAction