local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local RED_POINT_CHILD_KEY = ".FuncBtnTask"
local RED_POINT_GOTO_KEY = ".GotoBtn"

---@class XUiActivityEntryDyeMerge : XUiActivityEntryBase
local XUiActivityEntryDyeMerge = XClass(XUiActivityEntryBase, "XUiActivityEntryDyeMerge")

--region 虚方法 override

function XUiActivityEntryDyeMerge:_InitComponents()
    -- GroupTag / TxtActivityInfo 由子 Prefab 根 UiObject 反射（UiActivityCenterDyeMergev2.prefab 已注册标题区契约）
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)

    self.TxtActivityInfo.text = self.Config.ShortDes
    self.TxtActivityInfo.gameObject:SetActiveEx(true)
end

function XUiActivityEntryDyeMerge:OnInitFuncBtn()
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnTaskClick)
end

function XUiActivityEntryDyeMerge:OnRefreshExtra()
    -- 共享 GotoBtn 组件的 Refresh 会按活动节点写一次 Reddot，托管给红点树后必须再按 GotoBtn 子节点纠正
    self:_RegisterGotoRedPointGO()

    ---@type XUiActivityFuncBtnTaskComponent
    local taskComp = self:GetCommonComp("FuncBtnTask")

    local agency = XMVCA.XDyeMergeGame
    local done, total = agency:GetCurTaskProgress()
    if not XTool.IsNumberValid(total) then
        taskComp:Show(false)
        return
    end

    taskComp:Show(true)
    self:_RegisterRedPointGO()

    local name = CS.XTextManager.GetText("ActivityCenterNormalMissions")
    local reddot = agency:GetHasAnyTaskAchieved() and true or false
    if agency:GetCurTaskRewardedCount() >= total then
        taskComp:ShowCompletedState(name, done, total, reddot)
        return
    end

    local activityCfg = agency:GetCurActivityCfg(true)
    local timeId = activityCfg and activityCfg.TimeId
    if XTool.IsNumberValid(timeId) then
        taskComp:ShowTimeLimitState(name, done, total, timeId, reddot)
    else
        taskComp:ShowPermanentState(name, done, total, reddot)
    end
end

function XUiActivityEntryDyeMerge:OnHideContent()
    XUiActivityEntryBase.OnHideContent(self)
    self:_UnregisterRedPointGO()
    self:_UnregisterGotoRedPointGO()
end

---XUiNode:InitNode 在 Ctor 期就取事件列表，那时 self.Config 还是 nil，列表必须静态
function XUiActivityEntryDyeMerge:OnGetLuaEvents()
    return { XEventId.EVENT_TASK_SYNC }
end

function XUiActivityEntryDyeMerge:OnNotify(event)
    if event == XEventId.EVENT_TASK_SYNC then
        -- 红点树只靠10s定时器刷新，任务事件需主动标脏才能即时重算 FuncBtnTask 红点
        XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
        self:OnRefreshExtra()
    end
end

---共享 FuncBtnTask/FuncBtnShop 的限时倒计时已改为组件自驱动 1s 定时器（Center 以 needUpdate=false 创建），此处不再手动 TryUpdate

--endregion

--region 红点 GO 托管（判断在 XActivityRedNodeDyeMerge）

function XUiActivityEntryDyeMerge:_RegisterRedPointGO()
    if self._ReddotObj or not self.Config then return end
    local btn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    if not btn or not btn.ReddotObj then return end

    local agency = XMVCA.XActivityCenter
    self._ReddotObj = btn.ReddotObj
    agency:RegisterRedPointGO(self.Config.Id .. RED_POINT_CHILD_KEY, self._ReddotObj)
    agency:ForceRefreshActivity(self.Config.Id)
end

---面板整体销毁时走不到这里，由 Agency 的 _CleanupDestroyedGOs 兜底清悬挂引用
function XUiActivityEntryDyeMerge:_UnregisterRedPointGO()
    if not self._ReddotObj or not self.Config then return end
    XMVCA.XActivityCenter:UnregisterRedPointGO(self.Config.Id .. RED_POINT_CHILD_KEY, self._ReddotObj)
    self._ReddotObj = nil
end

function XUiActivityEntryDyeMerge:_RegisterGotoRedPointGO()
    if self._GotoReddotObj or not self.Config then return end
    local btn = self:GetCommonComp("GotoBtn"):GetBtn()
    if not btn or not btn.ReddotObj then return end

    local agency = XMVCA.XActivityCenter
    self._GotoReddotObj = btn.ReddotObj
    agency:RegisterRedPointGO(self.Config.Id .. RED_POINT_GOTO_KEY, self._GotoReddotObj)
    agency:ForceRefreshActivity(self.Config.Id)
end

function XUiActivityEntryDyeMerge:_UnregisterGotoRedPointGO()
    if not self._GotoReddotObj or not self.Config then return end
    XMVCA.XActivityCenter:UnregisterRedPointGO(self.Config.Id .. RED_POINT_GOTO_KEY, self._GotoReddotObj)
    self._GotoReddotObj = nil
end

--endregion

--region 点击

---加上主表 TaskSkipTo 列后改走 XFunctionManager.SkipInterface
function XUiActivityEntryDyeMerge:_OnTaskClick()
    XLuaUiManager.Open("UiDyeMergeTask")
end

--endregion

return XUiActivityEntryDyeMerge
