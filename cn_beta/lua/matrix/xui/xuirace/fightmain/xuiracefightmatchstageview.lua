-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightMatchStageView : XUiNode 赛程阶段提醒视图
---@field PanelTips UnityEngine.RectTransform
---@field TxtTips UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
local XUiRaceFightMatchStageView = XClass(XUiNode, "XUiRaceFightMatchStageView")

-- 提示时长暂定 3s（UE"相应的出场效果+N秒自动消失"未定值；RaceBroadcast 表为局外预约横幅语义，非局内展示时长）
local TIP_DURATION = 3

function XUiRaceFightMatchStageView:OnStart()
    self:_HideTips()
end

function XUiRaceFightMatchStageView:OnEnable()
    self:_SetEvent(true)
end

function XUiRaceFightMatchStageView:OnDisable()
    self:_SetEvent(false)
    self:_HideTips()
end

function XUiRaceFightMatchStageView:OnDestroy()
end

---region event

---事件增删统一收口（A17）：监听赛程横幅边沿事件；反注册同时兜底取消展示定时器
---@param flag boolean
function XUiRaceFightMatchStageView:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self._Control:AddEventListener(EventId.EVENT_FIGHT_BANNER, self._OnBanner, self)
    else
        self._Control:RemoveEventListener(EventId.EVENT_FIGHT_BANNER, self._OnBanner, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightMatchStageView._OnHideTipsScheduleCb, self)
    end
end

---endregion

---赛程横幅到达（EVENT_FIGHT_BANNER）：按 BannerType 枚举取多语言文案，渐显后 3s 淡出。
---文案出处：系统文档 4.7（多语言 Key：RaceFightInHalfDistanceTip/RaceFightInFinalSprintTip）
---@param bannerType number XMVCA.XRace.Enum.BannerType（HalfDistance/FinalSprint；None 不派发）
function XUiRaceFightMatchStageView:_OnBanner(bannerType)
    local BannerEnum = XMVCA.XRace.Enum.BannerType
    local textKey
    if bannerType == BannerEnum.HalfDistance then
        textKey = "RaceFightInHalfDistanceTip"
    elseif bannerType == BannerEnum.FinalSprint then
        textKey = "RaceFightInFinalSprintTip"
    end
    if not textKey then
        return
    end
    self.TxtTips.text = self._Control:GetText(textKey)
    self.PanelTips.gameObject:SetActive(true)
    self.TxtTips:CrossFadeAlpha(0, 0, true)
    self.TxtTips:CrossFadeAlpha(1, 0.2, true)
    XScheduleManagerPro.UnSchedule(XUiRaceFightMatchStageView._OnHideTipsScheduleCb, self)
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightMatchStageView._OnHideTipsScheduleCb,
        self, XScheduleManagerPro.SECOND * TIP_DURATION)
end

function XUiRaceFightMatchStageView:_HideTips()
    self.TxtTips:CrossFadeAlpha(1, 0, true)
    self.PanelTips.gameObject:SetActive(false)
end

function XUiRaceFightMatchStageView:_OnHideTipsScheduleCb()
    self:_HideTips()
end

return XUiRaceFightMatchStageView
