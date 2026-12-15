local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")

---@class XUiActivityFuncBtnComponentBase : XUiActivityComponentBase
---按钮接缝：
---  GetBtn()  —— 必选，默认读 self.Btn；子类按钮字段名不同（如 BtnTask）必须 override
---  InitBtn() —— 可选，UiObject 注入失败时（节点改名/未挂 UiObject 组件/字段含非法字符）的代码兜底
local XUiActivityFuncBtnComponentBase = XClass(XUiActivityComponentBase, "XUiActivityFuncBtnComponentBase")

function XUiActivityFuncBtnComponentBase:Ctor()
    self:InitBtn()
end

---【可选 override】代码兜底绑定按钮字段
---触发场景：prefab 节点未挂 UiObject 组件，或节点名带空格/特殊字符导致 InitUiObject 反射不到字段（self.BtnXxx 为 nil）
---示例：
---  function XxxComp:InitBtn()
---      self.BtnTask = self.Transform:Find("BtnArea/BtnTask"):GetComponent(typeof(CS.XUiComponent.XUiButton))
---  end
---注：本方法不取按钮，只负责把字段补齐；取按钮永远走 GetBtn()
function XUiActivityFuncBtnComponentBase:InitBtn()
end

---【必选 override（按钮字段名 ≠ Btn 时）】返回此组件操作的按钮
---默认假设 prefab 节点名为 Btn → self.Btn；子类如 BtnTask/BtnShop/BtnGoto 必须 override
---@return XUiButton
function XUiActivityFuncBtnComponentBase:GetBtn()
    local btn = self.Btn
    if not btn then
        XLog.Error(string.format("%s:GetBtn() 取不到按钮：self.Btn 为 nil，且子类未 override GetBtn()", tostring(self.__cname)))
    end
    return btn
end

function XUiActivityFuncBtnComponentBase:Show(show)
    if not show then
        self:_ResetState()
    end
    self:GetBtn().gameObject:SetActiveEx(show)
end

function XUiActivityFuncBtnComponentBase:_ResetState()
end

function XUiActivityFuncBtnComponentBase:SetState(state)
    self:GetBtn():SetButtonState(state)
end

function XUiActivityFuncBtnComponentBase:ShowReddot(show)
    self:GetBtn():ShowReddot(show)
end

function XUiActivityFuncBtnComponentBase:SetDisable(disable, needCallBack)
    if needCallBack == nil then needCallBack = true end
    self:GetBtn():SetDisable(disable, needCallBack)
end

---注册点击：走池化 Lua 回调（XLuaCallback 复用同一份委托 + LuaFunction 引用）
---旧写法 AddEventListener(handler(obj, callback)) 每次都新建闭包 + C# Action<int> + LuaFunction 包装，
---profiler 实测每次注册 Lua 侧 ~22KB、Mono 侧 ~7.8KB
function XUiActivityFuncBtnComponentBase:RegisterClick(obj, callback)
    self._ClickObj = obj
    self._ClickCb = callback
    self:GetBtn():AddLuaEventListener(callback, obj)
end

---反注册点击：必须真把监听摘掉，但只能由"当前注册者"摘
---共享按钮只有一个池化回调槽：切活动时新 Entry 在构造期（InitNode 自动 Open → OnInitFuncBtn）已先注册，
---紧接着旧 Entry 的 Close 若无条件摘除会把新 Entry 的注册抹掉，而新 Entry 的 Show 因 _IsNodeShow 已是 true
---不会再走 OnEnable 补注册 → 首次切到新活动后 GotoBtn/FuncBtnTask/FuncBtnShop 三个按钮全哑。
---@param clickObj table|nil 调用方 Entry；传 nil 表示强制摘除（组件自身销毁/释放路径）
function XUiActivityFuncBtnComponentBase:UnregisterClick(clickObj)
    if clickObj ~= nil and self._ClickObj ~= clickObj then
        return
    end
    if self._ClickObj then
        self:GetBtn():RemoveLuaEventListener()
    end
    self._ClickObj = nil
    self._ClickCb = nil
end

function XUiActivityFuncBtnComponentBase:Refresh(activityId)
    self:ShowReddot(XMVCA.XActivityCenter:ExCheckIsShowRedPoint(activityId))
end

--region 限时倒计时自驱动（仅 TimeLimit 态开 1s 定时器；状态变更/隐藏/释放即停）
-- 不用 Center needUpdate=true 常驻心跳：空闲态也会逐帧 TryUpdate、隐藏时每秒刷不可见文本（同类空转见 README 已知问题③）

---【子类 override】限时态刷新倒计时文本
function XUiActivityFuncBtnComponentBase:_RefreshLimitedTimeText()
end

---启动 1s 倒计时定时器（幂等：先停再起）
function XUiActivityFuncBtnComponentBase:StartCountDown()
    self:StopCountDown()
    self._CountDownTimerId = XScheduleManager.ScheduleForever(function()
        -- 状态已被切走（还没轮到 Stop）→ 自停，避免空转
        if not self._IsTimeLimitState then
            self:StopCountDown()
            return
        end
        self:_RefreshLimitedTimeText()
    end, XScheduleManager.SECOND, 0)
end

function XUiActivityFuncBtnComponentBase:StopCountDown()
    if self._CountDownTimerId then
        XScheduleManager.UnSchedule(self._CountDownTimerId)
        self._CountDownTimerId = nil
    end
end

---组件隐藏（面板关闭/被切走）→ 停表，避免刷不可见节点
function XUiActivityFuncBtnComponentBase:OnDisable()
    self:StopCountDown()
end

---重新可见且仍处于限时态 → 恢复计时（隐藏期间文本由 Entry Refresh 推过）
function XUiActivityFuncBtnComponentBase:OnEnable()
    if self._IsTimeLimitState then
        self:StartCountDown()
    end
end

function XUiActivityFuncBtnComponentBase:OnDispose()
    self:StopCountDown()
    self:UnregisterClick()
end

return XUiActivityFuncBtnComponentBase
