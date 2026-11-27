---@class XUiHaru2MainLineCompleteTips : XLuaUi
---@field TxtTitle UnityEngine.UI.Text
---@field TxtComplete UnityEngine.UI.Text
---@field private _Title string 上一关通关标题
---@field private _ShowTime number 提示停留秒数
local XUiHaru2MainLineCompleteTips = XLuaUiManager.Register(XLuaUi, "UiHaru2MainLineCompleteTips")

---接收业务层生成的通关标题与配置停留时间。
---@param title string
---@param showTime number
function XUiHaru2MainLineCompleteTips:OnStart(title, showTime)
    self._Title = title
    self._ShowTime = showTime
end

---启用时刷新标题，并沿用LeftTips的单次定时关闭方式。
function XUiHaru2MainLineCompleteTips:OnEnable()
    self.TxtTitle.text = self._Title
    local delay = XScheduleManagerPro.SECOND * self._ShowTime
    XScheduleManagerPro.ScheduleOnce(self._OnCloseScheduleCb, self, delay)
end

---隐藏时取消计时，避免旧回调关闭后续打开的提示。
function XUiHaru2MainLineCompleteTips:OnDisable()
    XScheduleManagerPro.UnSchedule(self._OnCloseScheduleCb, self)
end

---销毁时释放定时器引用。
function XUiHaru2MainLineCompleteTips:OnDestroy()
    XScheduleManagerPro.UnSchedule(self._OnCloseScheduleCb, self)
end

---停留结束后交由框架播放退场动画并关闭。
function XUiHaru2MainLineCompleteTips:_OnCloseScheduleCb()
    self:Close()
end

return XUiHaru2MainLineCompleteTips
