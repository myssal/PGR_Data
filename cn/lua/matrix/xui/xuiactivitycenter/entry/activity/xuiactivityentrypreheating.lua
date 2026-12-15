local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryPreHeating : XUiActivityEntryBase
local XUiActivityEntryPreHeating = XClass(XUiActivityEntryBase, "XUiActivityEntryPreHeating")

function XUiActivityEntryPreHeating:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self._TaskComp = self:GetCommonComp("FuncBtnTask")
    self._TaskGroupId = 0
    self._TaskEndTime = 0
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

function XUiActivityEntryPreHeating:OnInitFuncBtn()
    self._TaskComp:RegisterClick(self, self._OnTaskClick)
end

function XUiActivityEntryPreHeating:OnShowContent()
    self:OnInitFuncBtn()
    self:OnInitContent()
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
    self:OnRefreshExtra()
end

function XUiActivityEntryPreHeating:OnHideContent()
    self:_RemoveTaskEvents()
    XUiActivityEntryBase.OnHideContent(self)
end

function XUiActivityEntryPreHeating:OnDisposeExtra()
    self:_RemoveTaskEvents()
end

function XUiActivityEntryPreHeating:_RemoveTaskEvents()
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
end

function XUiActivityEntryPreHeating:OnRefreshExtra()
    self._TaskGroupId = XMVCA.XPreHeatingTask:GetTaskGroupIdByConfigId(self.Config.Id)
    local taskComp = self._TaskComp
    local hasTaskGroup = XTool.IsNumberValid(self._TaskGroupId) and XTaskConfig.IsTimeLimitTaskInTime(self._TaskGroupId)
    self._TaskEndTime = 0
    taskComp:Show(hasTaskGroup)
    if hasTaskGroup then
        local _, endTime = XTaskConfig.GetTimeLimitTaskTime(self._TaskGroupId)
        self._TaskEndTime = endTime
        local done, total, reddot, timeId = XMVCA.XPreHeatingTask:GetTaskGroupProgress(self._TaskGroupId)
        local name = CS.XTextManager.GetText("ActivityCenterNormalMissions")
        if total > 0 and done >= total then
            taskComp:ShowCompletedState(name, done, total, reddot)
        else
            taskComp:ShowTimeLimitState(name, done, total, timeId, reddot)
        end
    end
    if self.TxtProgress and self.TxtProgressNumber then
        local textKey, current, total = XMVCA.XPreHeatingTask:GetPreHeatingProgress(self.Config.Id)
        local isVisible = not string.IsNilOrEmpty(textKey)
        self.TxtProgress.text = isVisible and CS.XTextManager.GetText(textKey) or ""
        self.TxtProgressNumber.text = current .. "/" .. total
        self.TxtProgress.gameObject:SetActiveEx(isVisible)
        self.TxtProgressNumber.gameObject:SetActiveEx(isVisible)
    end
end

function XUiActivityEntryPreHeating:OnUpdateExtra(dt)
    if self._TaskEndTime > 0 and XTimeUtil.GetLeftTime(self._TaskEndTime) <= 0 then
        self:OnRefreshExtra()
    end
end

function XUiActivityEntryPreHeating:_OnTaskClick()
    if XTool.IsNumberValid(self._TaskGroupId) then
        if not XTaskConfig.IsTimeLimitTaskInTime(self._TaskGroupId) then
            self:OnRefreshExtra()
            XUiManager.TipMsg(CS.XTextManager.GetText("ActivityAlreadyOver"))
            return
        end
        if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.DiceGame) then
            return
        end
        XLuaUiManager.Open("UiActivityCenterComPreviewPopup", self._TaskGroupId)
    end
end

return XUiActivityEntryPreHeating
