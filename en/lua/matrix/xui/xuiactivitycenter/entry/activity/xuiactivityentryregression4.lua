local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XRegression4EnumConst = require("XModule/XRegression4/XRegression4EnumConst")

---@class XUiActivityEntryRegression4:XUiActivityEntryBase
---@field _Control XActivityCenterControl
local XUiActivityEntryRegression4 = XClass(XUiActivityEntryBase, "XUiActivityEntryRegression4")

---@param _config table
---@return number
function XUiActivityEntryRegression4.GetListLeftTime(_config)
    return XMVCA.XRegression4:GetLeftSeconds()
end

function XUiActivityEntryRegression4:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self.TitleTag:SetTimeProvider(XUiActivityEntryRegression4.GetListLeftTime)
    self.TxtActivityInfo.text = self.Config.ShortDes
    self.TxtActivityInfo.gameObject:SetActiveEx(true)
    self.PanelAcitvityTips.gameObject:SetActiveEx(false)
    local agency = XMVCA.XRegression4
    local viewModel = agency:GetMainViewModel()
    self._TaskName = ""
    self._ShopName = ""
    if not viewModel then
        return
    end
    local activityId = viewModel:GetProperty("_Id")
    for _, overview in ipairs(agency:GetActivityOverViewList(activityId)) do
        if overview.ActivityType == XRegression4EnumConst.ActivityType.Passport then
            self._TaskName = overview.Name
        elseif overview.ActivityType == XRegression4EnumConst.ActivityType.GiftShop then
            self._ShopName = overview.Name
        end
    end
end

function XUiActivityEntryRegression4:OnInitFuncBtn()
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnTaskClick)
    self:GetCommonComp("FuncBtnShop"):RegisterClick(self, self._OnShopClick)
    self:GetCommonComp("GotoBtn"):Show(true)
end

function XUiActivityEntryRegression4:OnEnable()
    XUiActivityEntryBase.OnEnable(self)
    XEventManager.AddEventListener(XEventId.EVENT_REGRESSION4_PASSPORT_STATUS_CHANGE, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_REGRESSION4_ACTIVITY_STATUS_CHANGE, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_REGRESSION4_SIGN_STATUS_CHANGE, self.OnRefreshExtra, self)
end

function XUiActivityEntryRegression4:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_REGRESSION4_PASSPORT_STATUS_CHANGE, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_REGRESSION4_ACTIVITY_STATUS_CHANGE, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_REGRESSION4_SIGN_STATUS_CHANGE, self.OnRefreshExtra, self)
    self:_UnregisterRedPointGOs()
    XUiActivityEntryBase.OnDisable(self)
end
    
function XUiActivityEntryRegression4:OnDisposeExtra()
    self:_UnregisterRedPointGOs()
end

function XUiActivityEntryRegression4:OnRefreshExtra()
    -- 异步切换期间旧 Entry 仍订阅事件，不能重新显示它的提示。
    if self.RootUi:GetCurSelectActivityId() == self.Config.Id then
        self.PanelAcitvityTips.gameObject:SetActiveEx(XMVCA.XRegression4:HasSignRewardToReceive())
    end
    self:_RegisterRedPointGOs()
    local shopComp = self:GetCommonComp("FuncBtnShop")
    shopComp:Show(true)
    shopComp:ShowPermanentState(false, nil, self._ShopName)
    local taskComp = self:GetCommonComp("FuncBtnTask")
    local accumulated, totalExp = XMVCA.XRegression4:GetPassportEntryProgress()
    if not XTool.IsNumberValid(totalExp) then
        taskComp:Show(false)
        return
    end
    taskComp:Show(true)
    if accumulated >= totalExp then
        taskComp:ShowCompletedState(self._TaskName, accumulated, totalExp, false)
    else
        taskComp:ShowPermanentState(self._TaskName, accumulated, totalExp, false)
    end
end

--region 红点 GO 注册（判断走配表 RedPointLogic = CONDITION_REGRESSION4_ALL，活动节点已算好）

function XUiActivityEntryRegression4:_RegisterRedPointGOs()
    if self._RedPointRegistered then
        return
    end
    local gotoBtn = self:GetCommonComp("GotoBtn"):GetBtn()
    self._GotoRedPointGo = gotoBtn.ReddotObj
    XMVCA.XActivityCenter:RegisterRedPointGO(tostring(self.Config.Id), self._GotoRedPointGo)
    self._RedPointRegistered = true
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

function XUiActivityEntryRegression4:_UnregisterRedPointGOs()
    if not self._RedPointRegistered then
        return
    end
    XMVCA.XActivityCenter:UnregisterRedPointGO(tostring(self.Config.Id), self._GotoRedPointGo)
    self._GotoRedPointGo = nil
    self._RedPointRegistered = nil
end

--endregion

function XUiActivityEntryRegression4:_OnTaskClick()
    XMVCA.XRegression4:EnterUiMain(XRegression4EnumConst.ActivityType.Passport)
end

function XUiActivityEntryRegression4:_OnShopClick()
    XMVCA.XRegression4:EnterUiMain(XRegression4EnumConst.ActivityType.GiftShop)
end

function XUiActivityEntryRegression4:_OnGotoClick()
    XMVCA.XRegression4:EnterUiMain()
end

return XUiActivityEntryRegression4
