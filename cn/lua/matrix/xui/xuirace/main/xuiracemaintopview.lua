-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceMainTopView : XUiNode 主界面顶部视图（顶部控制/货币栏/帮助/倒计时/皮肤入口/赛程信息，自消化刷新）
---@field TopControlWhite UnityEngine.RectTransform 顶部控制（返回/主界面）挂载点
---@field PanelSpecialTool UnityEngine.RectTransform 货币栏挂载点
---@field BtnHelp XUiComponent.XUiButton 帮助按钮
---@field TxtTime UnityEngine.UI.Text 活动倒计时
---@field BtnSkin XUiComponent.XUiButton 皮肤奖励按钮
---@field PanelMatchInfo UiObject 赛程信息面板挂载点
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRaceMain
---@field _Control XRaceControl
---@field private _MatchInfoPanel XUiPanelRaceMatchInfo 赛程信息面板
---@field private _EndTime number 活动结束时间
---@field private _RoundInfo table 当前轮次信息（子面板经 Parent 读）
local XUiRaceMainTopView = XClass(XUiNode, "XUiRaceMainTopView")

function XUiRaceMainTopView:OnStart()
    self._ActivityConfig = self._Control:GetCurrentConfig()
    self._EndTime = self._Control:GetTime()
    --顶部控制需 XLuaUi 宿主（返回/主界面回调依赖），经 Parent 绑定
    XUiHelper.NewPanelTopControl(self.Parent, self.TopControlWhite)
    XUiHelper.NewPanelActivityAssetSafe({ self._ActivityConfig.ItemId }, self.PanelSpecialTool, self)
    --BindHelpBtn 为 XLuaUi 基类 API，经 Parent 宿主绑定本视图按钮
    self.Parent:BindHelpBtn(self.BtnHelp, "RaceMainHelp")

    self._MatchInfoPanel = require("XUi/XUiRace/Main/XUiPanelRaceMatchInfo").New(self.PanelMatchInfo, self)
    self.BtnSkin:SetSprite(self._Control:GetClientConfig("SkinIcon"))
    self:_BuildUIEvent(true)
    self:_Refresh()
end

function XUiRaceMainTopView:OnEnable()
    self:_SetEvent(true)
end

function XUiRaceMainTopView:OnDisable()
    self:_SetEvent(false)
end

function XUiRaceMainTopView:OnDestroy()
    self:_BuildUIEvent(false)
end

--region ui event

---按钮事件绑定收口（生命周期式，OnStart 建/OnDestroy 收）
---@param flag boolean
function XUiRaceMainTopView:_BuildUIEvent(flag)
    if flag then
        self.BtnSkin:AddLuaEventListener(self._OnBtnSkinClick, self)
    else
        self.BtnSkin:RemoveLuaEventListener()
    end
end

function XUiRaceMainTopView:_OnBtnSkinClick()
    XLuaUiManager.OpenWithCloseCallback("UiRacePopupSkin", function()
        self:_UpdateSkinBtn()
    end)
end

--endregion

--region event

---事件增删统一收口（A17）：秒级自轮询（倒计时/赛程信息/皮肤态，自消化不依赖父级驱动）
---@param flag boolean
function XUiRaceMainTopView:_SetEvent(flag)
    local eventId = XMVCA.XRace.EventIds.EVENT_VIEW_CLICK_RACE_COURSE
    if flag then
        self:AddUIEventListener(eventId, self._OnCourseClick, self)
        XScheduleManagerPro.ScheduleForever(XUiRaceMainTopView._OnTickScheduleCb, self, XScheduleManagerPro.SECOND)
    else
        self:RemoveUIEventListener(eventId, self._OnCourseClick, self)
        XScheduleManagerPro.UnSchedule(XUiRaceMainTopView._OnTickScheduleCb, self)
    end
end

function XUiRaceMainTopView:_OnCourseClick()
    self._Control:RequestAllRoundResult(function()
        XLuaUiManager.Open("UiRaceCourse")
    end)
end

---秒级轮询入口
function XUiRaceMainTopView._OnTickScheduleCb(self)
    self:_Refresh()
end

--endregion

--region 私有

---自刷新：倒计时/赛程信息/皮肤按钮态
function XUiRaceMainTopView:_Refresh()
    local leftTime = self._EndTime - XTime.GetServerNowTimestamp()
    self.TxtTime.text = XUiHelper.GetText("RaceMainCountDown", XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.CHATEMOJITIMER))

    --赛程信息子面板经 Parent._RoundInfo 读，刷新前自取
    self._RoundInfo = self._Control:GetCurRoundInfo()
    self._MatchInfoPanel:Update()
    self:_UpdateSkinBtn()
end

---皮肤按钮态（Disable表示已领取）
function XUiRaceMainTopView:_UpdateSkinBtn()
    self.BtnSkin:SetButtonState(self._Control:IsSkinRewardGain() and XUiButtonState.Disable or XUiButtonState.Normal)
end



--endregion

return XUiRaceMainTopView
