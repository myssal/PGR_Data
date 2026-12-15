---@class XUiActivityComponentBase : XUiNode
---XUiNode 为框架启动时定义的全局变量（XUiNode.lua 无 return），直接引用全局即可；
---切勿 `local XUiNode = require(...)`，否则 require 返回 boolean true，作为 XClass 的 super 会导致
---组件创建时 create() 递归到 `true.Super` 报 "attempt to index a boolean value"
local XUiActivityComponentBase = XClass(XUiNode, "XUiActivityComponentBase")

---释放入口（防重入）：XLuaUi 父子链 ReleaseChildNodes 与外部 Dispose 都走这里
---XUiNode:Release 自身无防重入，二次释放会因 _ChildNodes=nil 等报错，故在此统一守卫
function XUiActivityComponentBase:Release()
    if self._IsActivityComponentDisposed then return end
    self._IsActivityComponentDisposed = true
    XUiNode.Release(self)
end

---外部主动释放入口（_AddComp 失败回滚等极少数场景）
function XUiActivityComponentBase:Dispose()
    self:Release()
end

function XUiActivityComponentBase:OnRelease()
    self:OnDispose()
end

function XUiActivityComponentBase:OnDispose()
end

function XUiActivityComponentBase:Refresh(activityId)
end

function XUiActivityComponentBase:OnUpdate(dt)
end

function XUiActivityComponentBase:SetUpdateInterval(interval)
    self._UpdateInterval = interval or 0
    self._UpdateAccum = 0
end

function XUiActivityComponentBase:TryUpdate(dt)
    local interval = self._UpdateInterval or 0
    if interval <= 0 then
        self:OnUpdate(dt)
        return
    end
    self._UpdateAccum = (self._UpdateAccum or 0) + dt
    if self._UpdateAccum >= interval then
        self._UpdateAccum = 0
        self:OnUpdate(interval)
    end
end

function XUiActivityComponentBase:SetCompName(name)
    self._CompName = name
end

function XUiActivityComponentBase:GetCompName()
    return self._CompName or ""
end

---活动中心组件分两类挂载点：独占内容节点（Entry/子 prefab 节点）与共享槽容器（Condition/RewardList 同挂
---ComActivityReward，FuncBtnTask/Shop 同挂 GroupFuncBtn）。共享槽容器的 activeSelf 归框架 XUiNode 持有：
---业务显隐一律切槽内内容节点，禁止 SetActiveEx(共享宿主)，否则同槽组件的节点状态与真实可见性脱钩。
---本模块内容层（PanelFullContent/PanelRightContent/PanelFullContent3）在 OnStart 创建、切层、空态、庆典整页时
---会被关掉，组件 Enable 时父链不可见属设计态，不算错；只有自身 GameObject 被关（有人违规关了共享宿主）
---才交回框架 _CheckUIActive 报错。
function XUiActivityComponentBase:_CheckUIActive()
    if self.GameObject.activeSelf then return end
    XUiNode._CheckUIActive(self)
end

return XUiActivityComponentBase
