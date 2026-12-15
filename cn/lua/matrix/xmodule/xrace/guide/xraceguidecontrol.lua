--region 赛事引导控制声明

local GuideConfigKey = "RaceGuideIds"
local MainUiName = "UiRaceMain"
local PredictUiName = "UiRacePredict"
local PredictSettlementUiName = "UiRaceFightPredictSettlement"
local EventRecordTodayUiName = "UiRacePopupEventRecordToday"
local GameStartPopupUiName = "UiRacePopupGameStart"
local ChatUiName = "UiChatServeMain"

---@class XRaceGuideControl : XControl 赛事活动引导调度子控制器
---@field private _MainControl XRaceControl
---@field private _GuideIdMainFirst number|nil 主界面首次进入引导Id（65221）
---@field private _GuideIdPredict number|nil 竞猜应援界面引导Id（65222）
---@field private _GuideIdMainCourse number|nil 主界面赛程引导Id（65223）
---@field private _GuideIdMainTask number|nil 主界面任务引导Id（65224）
---@field private _IsMainViewReady boolean 主界面是否已完成入场动画可操作
---@field private _IsMainPopupFinished boolean 主界面本轮自动弹窗链路是否已结束
---@field private _IsPredictViewReady boolean 竞猜界面是否已完成入场动画可操作
---@field private _IsPredictPopupFinished boolean 竞猜界面本轮自动小报链路是否已结束
---@field private _RecheckTimerId number|nil 引导结束后下一帧衔接复查定时器Id
local XRaceGuideControl = XClass(XControl, "XRaceGuideControl")

--endregion 赛事引导控制声明

--region 生命周期与事件注册

function XRaceGuideControl:OnInit()
    self._IsMainViewReady = false
    self._IsMainPopupFinished = false
    self._IsPredictViewReady = false
    self._IsPredictPopupFinished = false
    self._RecheckTimerId = nil
    self:_LoadGuideIds()
    self:_SetMainControlEvents(true)
end

function XRaceGuideControl:AddAgencyEvent()
    XEventManager.AddEventListener(XEventId.EVENT_FUNCTION_EVENT_COMPLETE, self._OnGuideEnd, self)
end

function XRaceGuideControl:RemoveAgencyEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_FUNCTION_EVENT_COMPLETE, self._OnGuideEnd, self)
end

function XRaceGuideControl:OnRelease()
    self:_CancelRecheckTimer()
    self:_SetMainControlEvents(false)
    self._GuideIdMainFirst = nil
    self._GuideIdPredict = nil
    self._GuideIdMainCourse = nil
    self._GuideIdMainTask = nil
    self._IsMainViewReady = false
    self._IsMainPopupFinished = false
    self._IsPredictViewReady = false
    self._IsPredictPopupFinished = false
end

---@param flag boolean
function XRaceGuideControl:_SetMainControlEvents(flag)
    local mainControl = self._MainControl
    if not mainControl then
        return
    end
    local eventIds = XMVCA.XRace.EventIds
    if flag then
        mainControl:AddEventListener(eventIds.EVENT_AUTO_POPUP_MAIN_START, self._OnMainPopupStart, self)
        mainControl:AddEventListener(eventIds.EVENT_AUTO_POPUP_MAIN_FINISHED, self._OnMainPopupFinished, self)
        mainControl:AddEventListener(eventIds.EVENT_AUTO_POPUP_PREDICT_START, self._OnPredictPopupStart, self)
        mainControl:AddEventListener(eventIds.EVENT_AUTO_POPUP_PREDICT_FINISHED, self._OnPredictPopupFinished, self)
        mainControl:AddEventListener(eventIds.EVENT_VIEW_MAIN_ALLOW_OPERATE, self._OnMainAllowOperate, self)
        mainControl:AddEventListener(eventIds.EVENT_VIEW_MAIN_DISABLE, self._OnMainDisable, self)
        mainControl:AddEventListener(eventIds.EVENT_VIEW_PREDICT_ALLOW_OPERATE, self._OnPredictAllowOperate, self)
        mainControl:AddEventListener(eventIds.EVENT_VIEW_PREDICT_DISABLE, self._OnPredictDisable, self)
    else
        mainControl:RemoveEventListener(eventIds.EVENT_AUTO_POPUP_MAIN_START, self._OnMainPopupStart, self)
        mainControl:RemoveEventListener(eventIds.EVENT_AUTO_POPUP_MAIN_FINISHED, self._OnMainPopupFinished, self)
        mainControl:RemoveEventListener(eventIds.EVENT_AUTO_POPUP_PREDICT_START, self._OnPredictPopupStart, self)
        mainControl:RemoveEventListener(eventIds.EVENT_AUTO_POPUP_PREDICT_FINISHED, self._OnPredictPopupFinished, self)
        mainControl:RemoveEventListener(eventIds.EVENT_VIEW_MAIN_ALLOW_OPERATE, self._OnMainAllowOperate, self)
        mainControl:RemoveEventListener(eventIds.EVENT_VIEW_MAIN_DISABLE, self._OnMainDisable, self)
        mainControl:RemoveEventListener(eventIds.EVENT_VIEW_PREDICT_ALLOW_OPERATE, self._OnPredictAllowOperate, self)
        mainControl:RemoveEventListener(eventIds.EVENT_VIEW_PREDICT_DISABLE, self._OnPredictDisable, self)
    end
end

function XRaceGuideControl:_LoadGuideIds()
    local configControl = self._MainControl:GetConfigControl()
    local values = configControl:GetClientConfigs(GuideConfigKey) or table.empty
    self._GuideIdMainFirst = tonumber(values[1])
    self._GuideIdPredict = tonumber(values[2])
    self._GuideIdMainCourse = tonumber(values[3])
    self._GuideIdMainTask = tonumber(values[4])
end

function XRaceGuideControl:_CancelRecheckTimer()
    if self._RecheckTimerId then
        XScheduleManager.UnSchedule(self._RecheckTimerId)
        self._RecheckTimerId = nil
    end
end

--endregion 生命周期与事件注册

--region 事件响应

function XRaceGuideControl:_OnMainPopupStart()
    self._IsMainPopupFinished = false
end

function XRaceGuideControl:_OnMainPopupFinished()
    self._IsMainPopupFinished = true
    self:_TryTriggerMainGuide()
end

function XRaceGuideControl:_OnMainAllowOperate()
    self._IsMainViewReady = true
    self:_TryTriggerMainGuide()
end

function XRaceGuideControl:_OnMainDisable()
    self._IsMainViewReady = false
    self._IsMainPopupFinished = false
end

function XRaceGuideControl:_OnPredictPopupStart()
    self._IsPredictPopupFinished = false
end

function XRaceGuideControl:_OnPredictPopupFinished()
    self._IsPredictPopupFinished = true
    self:_TryTriggerPredictGuide()
end

function XRaceGuideControl:_OnPredictAllowOperate()
    self._IsPredictViewReady = true
    self:_TryTriggerPredictGuide()
end

function XRaceGuideControl:_OnPredictDisable()
    self._IsPredictViewReady = false
    self._IsPredictPopupFinished = false
end

---前一条引导结束或跳过重置后延迟1帧复查：
---覆盖65221进入竞猜页后收尾回包晚到补起65222，以及65223在主界面结束后顺接65224
function XRaceGuideControl:_OnGuideEnd()
    self:_CancelRecheckTimer()
    self._RecheckTimerId = XScheduleManager.ScheduleNextFrame(function()
        self._RecheckTimerId = nil
        if not self:_TryTriggerPredictGuide() then
            self:_TryTriggerMainGuide()
        end
    end)
end

---比赛开始时立即中断赛事模块内正在运行的引导；是否完成由引导行为树自身决定，此处不干预完成标记
function XRaceGuideControl:InterruptGuideOnGameStart()
    self:_CancelRecheckTimer()
    if XLuaUiManager.IsUiLoad(MainUiName) and XDataCenter.GuideManager.CheckIsInGuide() then
        XDataCenter.GuideManager.ResetGuide()
    end
end

--endregion 事件响应

--region 引导判定与启动

---按顺序链取主界面当前应触发的引导Id：
---65221 -> 65223（需65221与65222均完成） -> 65224（需65221、65222、65223均完成）
---@return number|nil
function XRaceGuideControl:_GetNextMainGuideId()
    local guideMgr = XDataCenter.GuideManager
    local firstId = self._GuideIdMainFirst
    if not XTool.IsNumberValid(firstId) then
        return nil
    end
    if not guideMgr.CheckIsGuide(firstId) then
        return firstId
    end

    local predictId = self._GuideIdPredict
    if not XTool.IsNumberValid(predictId) or not guideMgr.CheckIsGuide(predictId) then
        return nil
    end

    local courseId = self._GuideIdMainCourse
    if not XTool.IsNumberValid(courseId) then
        return nil
    end
    if not guideMgr.CheckIsGuide(courseId) then
        return courseId
    end

    local taskId = self._GuideIdMainTask
    if XTool.IsNumberValid(taskId) and not guideMgr.CheckIsGuide(taskId) then
        return taskId
    end
    return nil
end

---@return boolean 是否成功触发引导
function XRaceGuideControl:_TryTriggerMainGuide()
    if not self._IsMainViewReady or not self._IsMainPopupFinished then
        return false
    end
    if not XLuaUiManager.IsTopUiShow(MainUiName)
        or XLuaUiManager.IsUiShow(PredictSettlementUiName)
        or XLuaUiManager.IsUiShow(EventRecordTodayUiName)
        or XLuaUiManager.IsUiPushing(EventRecordTodayUiName)
        or XLuaUiManager.IsUiShow(GameStartPopupUiName)
        or XLuaUiManager.IsUiShow(ChatUiName)
        or XLuaUiManager.IsUiPushing(ChatUiName) then
        return false
    end
    local guideId = self:_GetNextMainGuideId()
    if not guideId then
        return false
    end
    return self:_TryExecuteGuide(guideId)
end

---@return boolean 是否成功触发引导
function XRaceGuideControl:_TryTriggerPredictGuide()
    if not self._IsPredictViewReady or not self._IsPredictPopupFinished then
        return false
    end
    if not XLuaUiManager.IsTopUiShow(PredictUiName)
        or XLuaUiManager.IsUiShow(EventRecordTodayUiName)
        or XLuaUiManager.IsUiPushing(EventRecordTodayUiName)
        or XLuaUiManager.IsUiShow(ChatUiName)
        or XLuaUiManager.IsUiPushing(ChatUiName) then
        return false
    end
    local firstId = self._GuideIdMainFirst
    local predictId = self._GuideIdPredict
    if not XTool.IsNumberValid(firstId) or not XTool.IsNumberValid(predictId) then
        return false
    end
    local guideMgr = XDataCenter.GuideManager
    if not guideMgr.CheckIsGuide(firstId) or guideMgr.CheckIsGuide(predictId) then
        return false
    end
    return self:_TryExecuteGuide(predictId)
end

---@param template XTableGuideGroup
---@return boolean
function XRaceGuideControl:_IsGuideConditionMet(template)
    for _, conditionId in pairs(template.ConditionId or table.empty) do
        if XTool.IsNumberValid(conditionId) and not XConditionManager.CheckCondition(conditionId) then
            return false
        end
    end
    return true
end

---@param guideId number
---@return boolean
function XRaceGuideControl:_TryExecuteGuide(guideId)
    if not XTool.IsNumberValid(guideId) then
        return false
    end
    if self._MainControl:IsAllMatchFinish() then
        return false
    end
    local guideMgr = XDataCenter.GuideManager
    if guideMgr.CheckIsInGuide() --[[or guideMgr.CheckFuncDisable()]] then
        return false
    end
    local template = guideMgr.GetGuideGroupTemplatesById(guideId)
    if not template or not self:_IsGuideConditionMet(template) then
        return false
    end
    return guideMgr.TryActiveGuide(template, true)
end

--endregion 引导判定与启动

--region 模块导出

return XRaceGuideControl

--endregion 模块导出
