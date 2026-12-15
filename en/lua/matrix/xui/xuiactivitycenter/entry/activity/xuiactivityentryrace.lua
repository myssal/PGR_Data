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
---@field private _GotoRedPointGo UnityEngine.GameObject|nil 前往按钮红点节点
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
    local eventIds = XMVCA.XRace.EventIds
    if flag then
        self:AddUIEventListener(eventIds.EVENT_VIEW_CLICK_RACE_COURSE, self._OnCourseClick, self)
        XMVCA.XRace:AddEventListener(eventIds.EVENT_RACE_DATA_CHANGED, self.OnRefreshExtra, self)
        XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
        XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
        XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    else
        self:RemoveUIEventListener(eventIds.EVENT_VIEW_CLICK_RACE_COURSE, self._OnCourseClick, self)
        XMVCA.XRace:RemoveEventListener(eventIds.EVENT_RACE_DATA_CHANGED, self.OnRefreshExtra, self)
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
    local agency = XMVCA.XActivityCenter
    local activityId = self.Config.Id
    local hasRegistered = false

    local taskComp = self:GetCommonComp("FuncBtnTask")
    local taskBtn = taskComp and taskComp:GetBtn()
    local taskReddotObj = taskBtn and taskBtn.ReddotObj
    if not XTool.UObjIsNil(taskReddotObj)
        and agency:RegisterRedPointGO(activityId .. ".FuncBtnTask", taskReddotObj) then
        self._TaskRedPointGo = taskReddotObj
        hasRegistered = true
    end

    local gotoComp = self:GetCommonComp("GotoBtn")
    local gotoBtn = gotoComp and gotoComp:GetBtn()
    local gotoReddotObj = gotoBtn and gotoBtn.ReddotObj
    if not XTool.UObjIsNil(gotoReddotObj)
        and agency:RegisterRedPointGO(activityId .. ".GotoBtn", gotoReddotObj) then
        self._GotoRedPointGo = gotoReddotObj
        hasRegistered = true
    end

    if hasRegistered then
        self._RedPointRegistered = true
    end
end

function XUiActivityEntryRace:_UnregisterRedPointGOs()
    if not self._RedPointRegistered or not self.Config then
        return
    end
    local agency = XMVCA.XActivityCenter
    local activityId = self.Config.Id
    if self._TaskRedPointGo then
        agency:UnregisterRedPointGO(activityId .. ".FuncBtnTask", self._TaskRedPointGo)
        self._TaskRedPointGo = nil
    end
    if self._GotoRedPointGo then
        agency:UnregisterRedPointGO(activityId .. ".GotoBtn", self._GotoRedPointGo)
        self._GotoRedPointGo = nil
    end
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
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.Race) then
        return
    end
    XLuaUiManager.Open("UiRaceMissionShop", 1)
end

function XUiActivityEntryRace:_OnShopClick()
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.Race) then
        return
    end
    XLuaUiManager.Open("UiRaceMissionShop", 2)
end

return XUiActivityEntryRace
