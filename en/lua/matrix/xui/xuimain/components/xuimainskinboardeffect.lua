-- XUiMainSkinBoardEffect：主界面看板预热小彩蛋特效 System（纯 XClass，无 GO）。
-- 数据流：服务端 NotifyBoardEffectData 下发活动数据 → Model 按 BoardEffectActivity.tab 配置驱动；
-- 功能事件结束（EVENT_FUNCTION_EVENT_END）→ Agency 概率+冷却判定 → BoardEffectTriggerRequest 网络请求 → 回调后挂特效。
-- 特效 prefab 挂场景侧（RootUi.UiModel.UiModelParent / 角色模型 RootName 节点，经 Node.Other:GetRoleModelTransform），
-- 与皮肤 prefab 无关，换肤整壳重建无需回绑；角色动作 UI 动画期间 gate 不显示；
-- 换角色前经 RootUi:OnRefreshRoleBefore → HideEffect 防特效挂在旧模型上。
-- 迁自 Legacy XUiMain/XUiMainBoardEffect（v7.0 主界面改版时掉链，本文件为 System 化重建）。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")

local XUiMainSkinBoardEffect = XClass(XUiMainSkinSystem, "XUiMainSkinBoardEffect")

-- self.Node 由基类 XUiMainSkinSystem.Ctor(node) 自动注入（勿显式调 Super.Ctor）
function XUiMainSkinBoardEffect:Ctor()
    -- 特效实例列表 { EffectGo, Time }，触发后由秒级定时器倒计时自动移除
    self.EffectDataList = {}
    self.IsInUIAnim = false
    self._IsTimerRunning = false
end

-- ============================================================
-- 生命周期（由 SkinNode:OnEnable/OnDisable/OnDestroy 经 _ForEachSystem 统一转发；自管事件订阅）
-- ============================================================

function XUiMainSkinBoardEffect:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_FUNCTION_EVENT_END, self.TriggerBoardEffect, self)
    XEventManager.AddEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_START, self.UIAnimStart, self)
    XEventManager.AddEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_END, self.UIAnimEnd, self)
    XEventManager.AddEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_BREAK, self.UIAnimBreak, self)
end

function XUiMainSkinBoardEffect:OnDisable()
    -- 界面隐藏即撤特效并停表（重入主界面重新走触发链）
    self:HideEffect()
    XEventManager.RemoveEventListener(XEventId.EVENT_FUNCTION_EVENT_END, self.TriggerBoardEffect, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_START, self.UIAnimStart, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_END, self.UIAnimEnd, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_BREAK, self.UIAnimBreak, self)
end

function XUiMainSkinBoardEffect:OnDestroy()
    -- 兜底：换肤整壳重建（ReloadSkinNode）等路径销毁时确保全局定时器停表（Schedule 不随对象回收）
    self:HideEffect()
end

-- ============================================================
-- 触发链
-- ============================================================

function XUiMainSkinBoardEffect:TriggerBoardEffect()
    XMVCA.XUiMain:TriggerBoardEffect(function()
        self:ShowEffect()
    end)
end

-- 角色动作 UI 动画 gate：动画期间不显示特效（与 Anim System 各自独立订阅同三事件，对齐 Legacy 行为）
function XUiMainSkinBoardEffect:UIAnimStart()
    self:HideEffect()
    self.IsInUIAnim = true
end

function XUiMainSkinBoardEffect:UIAnimEnd()
    self.IsInUIAnim = false
end

function XUiMainSkinBoardEffect:UIAnimBreak()
    self.IsInUIAnim = false
end

-- ============================================================
-- 特效挂载 / 隐藏
-- ============================================================

function XUiMainSkinBoardEffect:ShowEffect()
    if self.IsInUIAnim then
        return
    end
    -- 角色模型挂点有效隐含 UiModel 存活（模型即挂在 UiModelParent 下），直接链访问无需守卫
    local roleTransform = self.Node.Other:GetRoleModelTransform()
    if XTool.UObjIsNil(roleTransform) then
        return
    end
    local effectPaths = XMVCA.XUiMain:GetBoardEffectPaths()
    if XTool.IsTableEmpty(effectPaths) then
        return
    end
    local uiModelParent = self.Node.Parent.UiModel.UiModelParent
    for index, data in ipairs(effectPaths) do
        local rootName = data.RootName
        local path = data.Path
        local rootTransform
        if string.IsNilOrEmpty(rootName) then
            rootTransform = uiModelParent.transform
        else
            rootTransform = roleTransform:FindTransform(rootName)
        end
        if not XTool.UObjIsNil(rootTransform) then
            local effectGo = rootTransform:LoadPrefab(path, false)
            effectGo:SetActiveEx(true)
            self.EffectDataList[index] = { EffectGo = effectGo, Time = data.Time }
        end
    end
    self:StartTimer()
end

function XUiMainSkinBoardEffect:HideEffect()
    self:StopTimer()
    if XTool.IsTableEmpty(self.EffectDataList) then
        return
    end
    for _, data in pairs(self.EffectDataList) do
        if not XTool.UObjIsNil(data.EffectGo) then
            data.EffectGo:SetActiveEx(false)
        end
    end
    self.EffectDataList = {}
end

-- ============================================================
-- 定时器（秒级倒计时自动移除特效；OnDisable/OnDestroy 经 HideEffect 兜底停表）
-- ============================================================

function XUiMainSkinBoardEffect:StartTimer()
    if self._IsTimerRunning then
        return
    end
    self._IsTimerRunning = true
    XScheduleManagerPro.ScheduleForeverEx(self._OnEffectTimer, self, 1000)
end

function XUiMainSkinBoardEffect:_OnEffectTimer()
    -- 合法空态：SkinNode 已销毁（定时器是全局调度器，晚于对象回收触发）时停表退出
    if XTool.UObjIsNil(self.Node.GameObject) then
        self:StopTimer()
        return
    end
    if XTool.IsTableEmpty(self.EffectDataList) then
        self:StopTimer()
        return
    end
    -- 时间结束后自动移除
    for index = #self.EffectDataList, 1, -1 do
        local data = self.EffectDataList[index]
        if data.Time <= 0 then
            if not XTool.UObjIsNil(data.EffectGo) then
                data.EffectGo:SetActiveEx(false)
            end
            table.remove(self.EffectDataList, index)
        else
            data.Time = data.Time - 1
        end
    end
end

function XUiMainSkinBoardEffect:StopTimer()
    if self._IsTimerRunning then
        self._IsTimerRunning = false
        XScheduleManagerPro.UnSchedule(self._OnEffectTimer, self)
    end
end

return XUiMainSkinBoardEffect
