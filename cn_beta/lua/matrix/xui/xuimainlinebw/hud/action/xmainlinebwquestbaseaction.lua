---@class XMainLineBWQuestBaseAction
---@field _Container XMainLineBWQuestActionContainer
local XMainLineBWQuestBaseAction = XClass(nil, "XMainLineBWQuestBaseAction")

--HUD行为类型：纯表现层概念，归属Action层自身(此前引用 XMVCA.XBigWorldQuest.ActionType，
--该枚举在任务模块重构后的XDefine中已不存在，运行时会取到nil)
XMainLineBWQuestBaseAction.ActionType = {
    PlayAnimation = 1, --播放动画
    Timer = 2, --延迟
    Func = 3, --函数调用
}

function XMainLineBWQuestBaseAction:Ctor()
end

function XMainLineBWQuestBaseAction:Init(container, ...)
    self._Container = container
    self:OnInit(...)
end

function XMainLineBWQuestBaseAction:OnInit(...)
end

function XMainLineBWQuestBaseAction:Execute()
end

function XMainLineBWQuestBaseAction:Finish()
    if self:IsFinished() then
        return
    end

    self:OnFinish()
    local container = self._Container
    self._Container = nil
    container:RecycleAction(self)
    container:RunNext()
end

--- 中止并回收(容器Clear时使用)。
--- 先置完成态再回收：动画/定时器等异步回调迟到后再调 Finish 会被 IsFinished 挡住，避免双重回收污染对象池
function XMainLineBWQuestBaseAction:Abort()
    if self:IsFinished() then
        return
    end
    self:OnDestroy()
    local container = self._Container
    self._Container = nil
    container:RecycleAction(self)
end

function XMainLineBWQuestBaseAction:OnFinish()
end

function XMainLineBWQuestBaseAction:IsFinished()
    return self._Container == nil
end

function XMainLineBWQuestBaseAction:OnPause()
end

function XMainLineBWQuestBaseAction:OnResume()
    if self:IsFinished() then
        return
    end
    self._Container:RunNext()
end

function XMainLineBWQuestBaseAction:OnDestroy()
end

function XMainLineBWQuestBaseAction:GetActionType()
    XLog.Error("子类请实现此方法")
end

return XMainLineBWQuestBaseAction
