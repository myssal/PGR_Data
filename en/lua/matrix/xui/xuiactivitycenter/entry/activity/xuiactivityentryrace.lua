local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiPanelRaceMatchInfo = require("XUi/XUiRace/Main/XUiPanelRaceMatchInfo")

---@class XUiActivityEntryRace : XUiActivityEntryBase
---@field PanelTitle UnityEngine.RectTransform
---@field TxtActivityInfo UnityEngine.UI.Text
---@field NameImageTrans UnityEngine.Transform
---@field RImgActivityName UnityEngine.UI.RawImage
---@field GroupTag UiObject
---@field PanelMatchInfo UiObject
---@field private _TaskRedPointGo UnityEngine.GameObject|nil 任务按钮红点节点
---@field private _RedPointRegistered boolean|nil 红点是否已注册到活动中心红点树
local XUiActivityEntryRace = XClass(XUiActivityEntryBase, "XUiActivityEntryRace")

function XUiActivityEntryRace:_InitComponents()
    local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self._MatchInfoPanel = XUiPanelRaceMatchInfo.New(self.PanelMatchInfo, self)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

function XUiActivityEntryRace:OnInitFuncBtn()
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnTaskClick)
    self:GetCommonComp("FuncBtnShop"):RegisterClick(self, self._OnShopClick)
end

function XUiActivityEntryRace:OnShowContent()
    self._MatchInfoTimeLeft = 0
    self:OnInitFuncBtn()
    self:_SetEvent(true)
    self:OnRefreshExtra()
    XMVCA.XRace:GetActivityAgency():RequestEntryShopInfo(function()
        if self:IsValid() and self.GameObject.activeInHierarchy then
            self:OnRefreshExtra()
        end
    end)
end

function XUiActivityEntryRace:OnHideContent()
    self:_SetEvent(false)
    self:_UnregisterRedPointGOs()
    XUiActivityEntryBase.OnHideContent(self)
end

function XUiActivityEntryRace:OnDisposeExtra()
    self:_SetEvent(false)
    self:_UnregisterRedPointGOs()
    self._MatchInfoPanel = nil
end

function XUiActivityEntryRace:OnRefreshExtra()
    self:GetCommonComp("RewardList"):Refresh(self.Config.Id)
    self._MatchInfoPanel:Update()
    local task = self:GetCommonComp("FuncBtnTask")
    task:Show(true)
    local done, total, timeId = XMVCA.XRace:GetActivityAgency():GetEntryTaskProgress()
    local taskName = CS.XTextManager.GetText("ActivityCenterNormalMissions")
    local isTaskRed = XMVCA.XRace:CheckTaskRedPoint()
    if XTool.IsNumberValid(timeId) then
        task:ShowTimeLimitState(taskName, done, total, timeId, isTaskRed)
    else
        task:ShowPermanentState(taskName, done, total, isTaskRed)
    end
    task:SetTextActive(task.TxtType.TaskNum, true)
    local shop = self:GetCommonComp("FuncBtnShop")
    local isOpen, shopName, endTime = XMVCA.XRace:GetActivityAgency():GetEntryShopInfo()
    shop:Show(isOpen)
    if isOpen then
        if endTime then
            shop:ShowTimeLimitState(nil, false, nil, shopName, endTime)
        else
            shop:ShowPermanentState(false, nil, shopName)
        end
    end
    self:_RegisterRedPointGOs()
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

function XUiActivityEntryRace:_SetEvent(flag)
    local eventId = XMVCA.XRace.EventIds.EVENT_VIEW_CLICK_RACE_COURSE
    if flag then
        self:AddUIEventListener(eventId, self._OnCourseClick, self)
        XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
        XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
        XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    else
        self:RemoveUIEventListener(eventId, self._OnCourseClick, self)
        XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
        XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
        XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    end
end

function XUiActivityEntryRace:OnUpdateExtra(dt)
    self._MatchInfoTimeLeft = self._MatchInfoTimeLeft - dt
    if self._MatchInfoTimeLeft <= 0 then
        self._MatchInfoTimeLeft = 1
        self._MatchInfoPanel:Update()
    end
end

function XUiActivityEntryRace:_RegisterRedPointGOs()
    if self._RedPointRegistered or not self.Config then
        return
    end
    local taskComp = self:GetCommonComp("FuncBtnTask")
    local taskBtn = taskComp and taskComp:GetBtn()
    local reddotObj = taskBtn and taskBtn.ReddotObj
    if XTool.UObjIsNil(reddotObj) then
        return
    end
    local registered = XMVCA.XActivityCenter:RegisterRedPointGO(self.Config.Id .. ".FuncBtnTask", reddotObj)
    if registered then
        self._TaskRedPointGo = reddotObj
        self._RedPointRegistered = true
    end
end

function XUiActivityEntryRace:_UnregisterRedPointGOs()
    if not self._RedPointRegistered or not self.Config then
        return
    end
    XMVCA.XActivityCenter:UnregisterRedPointGO(self.Config.Id .. ".FuncBtnTask", self._TaskRedPointGo)
    self._TaskRedPointGo = nil
    self._RedPointRegistered = nil
end

function XUiActivityEntryRace:_OnCourseClick()
    -- self._Control:RequestAllRoundResult(function()
    --     if self:IsValid() then
    --         XLuaUiManager.Open("UiRaceCourse")
    --     end
    -- end)
end

function XUiActivityEntryRace:_OnTaskClick()
    XLuaUiManager.Open("UiRaceMissionShop", 1)
end

function XUiActivityEntryRace:_OnShopClick()
    XLuaUiManager.Open("UiRaceMissionShop", 2)
end

return XUiActivityEntryRace
