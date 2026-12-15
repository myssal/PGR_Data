---@class XQuestBaseAction
---@field _Container XQuestActionContainer
local XQuestBaseAction = XClass(nil, "XQuestBaseAction")

--HUD行为类型：纯表现层概念，归属Action层自身(此前引用 XMVCA.XBigWorldQuest.ActionType，
--该枚举在任务模块重构后的XDefine中已不存在，运行时会取到nil)
XQuestBaseAction.ActionType = {
    PlayAnimation = 1, --播放动画
    Timer = 2, --延迟
    Func = 3, --函数调用
}

function XQuestBaseAction:Ctor()
end

function XQuestBaseAction:Init(container, ...)
    self._Container = container
    self:OnInit(...)
end

function XQuestBaseAction:OnInit(...)
end

function XQuestBaseAction:Execute()
end

function XQuestBaseAction:Finish()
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
function XQuestBaseAction:Abort()
    if self:IsFinished() then
        return
    end
    self:OnDestroy()
    local container = self._Container
    self._Container = nil
    container:RecycleAction(self)
end

function XQuestBaseAction:OnFinish()
end

function XQuestBaseAction:IsFinished()
    return self._Container == nil
end

function XQuestBaseAction:OnPause()
end

function XQuestBaseAction:OnResume()
    if self:IsFinished() then
        return
    end
    self._Container:RunNext()
end

function XQuestBaseAction:OnDestroy()
end

function XQuestBaseAction:GetActionType()
    XLog.Error("子类请实现此方法")
end

return XQuestBaseAction
