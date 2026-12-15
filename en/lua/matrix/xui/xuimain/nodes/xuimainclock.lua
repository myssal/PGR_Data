-- XUiMainClock：XUiNode 子类，承载主界面时钟/时间显示（场景时钟指针动画 + 手机时间 + 终端日期时间）。
-- 由 XUiMain 创建，挂 UiMain 根 Transform，parent = UiMain，rootUi = UiMain。
-- 时间字段跨皮肤节点：TxtPhoneTime 在 PanelRightTop（SkinNode.RightTop 反射）；
-- 终端时间字段在 PanelRightMidSecond（SkinNode.Terminal 反射，其刷新方法 RefreshTime 与旧 UiMain 共用的 Terminal 类持有，
-- 本节点仅驱动刷新时机，避免与旧 UiMain 重复实现）。
local XUiMainClock = XClass(XUiNode, "XUiMainClock")

-- 终端日期/时间刷新间隔（对齐原 XUiMainTerminal 每分钟刷新）
local Minute = XScheduleManager.SECOND * 60

function XUiMainClock:OnStart(rootUi)
    self.RootUi = rootUi
    local skinNode = self.RootUi.SkinNode
    self.RightTop = skinNode.RightTop
    self.Terminal = skinNode.Terminal
end

function XUiMainClock:OnEnable()
    -- 场景时钟指针动画（RootUi.UiSceneInfo 由场景加载后有效，场景由 XUiMainScene 先于本节点加载）
    self.ClockTimer = XUiHelper.SetClockTimeTempFun(self.RootUi)
    -- 手机时间 1 秒刷新
    self._PhoneTimeSchedule = XScheduleManager.ScheduleForever(function()
        self:UpdateNowTimeTimer()
    end, XScheduleManager.SECOND)
    -- 终端日期/时间立即刷新 + 每分钟刷新
    self:RefreshTime()
    self._TerminalTimeSchedule = XScheduleManager.ScheduleForever(function()
        self:RefreshTime()
    end, Minute)
end

function XUiMainClock:OnDisable()
    if self.ClockTimer then
        XUiHelper.StopClockTimeTempFun(self.RootUi, self.ClockTimer)
        self.ClockTimer = nil
    end
    if self._PhoneTimeSchedule then
        XScheduleManager.UnSchedule(self._PhoneTimeSchedule)
        self._PhoneTimeSchedule = nil
    end
    if self._TerminalTimeSchedule then
        XScheduleManager.UnSchedule(self._TerminalTimeSchedule)
        self._TerminalTimeSchedule = nil
    end
end

-- 手机时间显示（TxtPhoneTime 在 PanelRightTop，prefab 缺失节点时为 nil）
function XUiMainClock:UpdateNowTimeTimer()
    -- TODO[TxtPhoneTime 节点不存在，先跳过，待 prefab 补节点后恢复]
    if XTool.UObjIsNil(self.RightTop.TxtPhoneTime) then return end
    self.RightTop.TxtPhoneTime.text = XTime.TimestampToGameDateTimeString(XTime.GetServerNowTimestamp(), "HH:mm")
end

-- 终端日期/时间显示刷新（TxtDate/TxtWeekday/BtnWeek/TxtTime 在 PanelRightMidSecond）
function XUiMainClock:RefreshTime()
    self:UpdateNowTimeTimer()
    self.Terminal:RefreshTime()
end

return XUiMainClock
