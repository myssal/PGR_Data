-- XUiMainSkinScreenHide：主界面皮肤整屏隐藏 System。
-- 职责：角色全屏动作期间整屏隐藏/恢复主界面皮肤（补间皮肤根 CanvasGroup + 恢复期全局 Mask 管理）；
-- 触发决策（None/Normal/CG 豁免判断与事件派发）归 Anim System，本系统只承接执行，经 skinNode:GetSystem("ScreenHide") 访问。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")

local UnityTime = CS.UnityEngine.Time

local XUiMainSkinScreenHide = XClass(XUiMainSkinSystem, "XUiMainSkinScreenHide")

-- ============================================================
-- 恢复期 Mask 所有权（防销毁时序泄漏，与 Anim 的 break Mask 同机制）
-- ============================================================

-- Restore 的补间回调链持有全局 Mask（无 key 计数式 SetMask(true/false)）。
-- 补间中途组件被销毁（换肤 ReloadSkinNode / 关闭界面均走 OnDestroyUi→OnDestroy）时回调被丢弃，
-- 回调里的 SetMask(false) 不会执行、Mask 保持开启；故开关统一经持有标记走 _HoldMask/_ReleaseMask，
-- OnDisable/OnDestroy 按标记兜底释放（否则全局 Mask 卡开最长 40s（XNormalMask 保底定时器）并阻断输入）。
function XUiMainSkinScreenHide:_HoldMask()
    self._IsMaskHeld = true
    XLuaUiManager.SetMask(true)
end

function XUiMainSkinScreenHide:_ReleaseMask()
    if self._IsMaskHeld then
        self._IsMaskHeld = false
        XLuaUiManager.SetMask(false)
    end
end

-- ============================================================
-- 整屏隐藏补间（UiDisable Timeline 轨道覆盖不全的 Lua 复刻）
-- ============================================================

-- UiDisable/UiEnable 两条 Timeline 只录了 2 条装饰轨道（BtnPassport/Normal/EffectTag、PanelLeftTop/RolePanel/Bg）
-- 和 7 个特效开关节点（m_IsActive，由 RoleAction 侧保持播放），
-- 背景渐变/签名板/PanelVideo 等其余根级节点不在轨道内，整屏隐藏表现缺失（与 Dark 曲线路径失效同类迁移问题）；
-- 此处补间皮肤根 CanvasGroup.alpha 完成整屏隐藏/恢复（时长对齐 Dark 0.42s），blocksRaycasts 配套开关输入；
-- 美术补全 Timeline 轨道（根 CanvasGroup 及背景等节点）后可回退 Anim 侧 PlayAnimation 写法并下线本系统。
local SKIN_ROOT_FADE_DURATION = 0.42
local SKIN_ANIM_NODE_PATH = "Animation"

-- 惰性查找并缓存皮肤根 CanvasGroup，补间高频路径避免重复 GetComponent
function XUiMainSkinScreenHide:_GetSkinRootCg()
    if self._SkinRootCg == nil then
        self._SkinRootCg = self.Node.Transform:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
    end
    return self._SkinRootCg
end

-- 取消进行中的整屏隐藏补间（重入只保留最新一次）
function XUiMainSkinScreenHide:_CancelSkinRootFade()
    if self._SkinRootFadeHandler then
        XScheduleManagerPro.UnSchedule(self._SkinRootFadeHandler, self)
        self._SkinRootFadeHandler = nil
    end
end

-- 暂停皮肤 Animation 节点下处于播放态的全部 PlayableDirector。
-- 入场/菜单 Timeline 以 DirectorWrapMode.Hold 播完挂在末帧持续 Evaluate，其 AnimationTrack 绑皮肤根 Animator，
-- 会每帧把根 CanvasGroup.alpha 顶回 1，整屏隐藏补间的赋值被持续覆盖（实测直调 Hide 后 alpha 恒 1）；
-- 补间前统一暂停，让 Lua 补间独占 alpha 通路。各 Timeline 播完态即终态，恢复后无需回放。
function XUiMainSkinScreenHide:_PausePlayingTimelines()
    local animRoot = self.Node.Transform:Find(SKIN_ANIM_NODE_PATH)
    if XTool.UObjIsNil(animRoot) then
        return
    end
    for i = 0, animRoot.childCount - 1 do
        local director = animRoot:GetChild(i):GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
        if director and director.playableAsset and director.playableGraph
                and director.playableGraph:IsValid() and director.playableGraph:IsPlaying() then
            director:Pause()
        end
    end
end

-- 把 Hide 之后才起播的 Timeline 采样到末帧再暂停。典型是 RoleAction 在 Hide 之后才 PlayAnimation("UiDisable")：
-- 它带根 CanvasGroup.alpha 的常量曲线，Hold 末帧会每帧把整屏隐藏补间顶回 1（实测补间期 alpha 恒 1）；
-- 采样到末帧可让它的 m_IsActive 特效开关落到终态，暂停后 alpha 通路只由 Lua 补间写。
function XUiMainSkinScreenHide:_FinishAndPausePlayingTimelines()
    local animRoot = self.Node.Transform:Find(SKIN_ANIM_NODE_PATH)
    if XTool.UObjIsNil(animRoot) then
        return
    end
    for i = 0, animRoot.childCount - 1 do
        local director = animRoot:GetChild(i):GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
        if director and director.playableAsset and director.playableGraph
                and director.playableGraph:IsValid() and director.playableGraph:IsPlaying() then
            director.time = director.duration
            director:Evaluate()
            director:Pause()
        end
    end
end

-- 复位整屏状态（失活/销毁路径兜底）
---CG 行整屏隐藏前置：把皮肤 Animation 下其它在播 Timeline 采样到末帧并暂停。
---它们以 Hold 末帧持续 Evaluate，每帧把面板/根 alpha 写回 1，会把随后播放的 UiDisable 盖成无效
---（实测暂停其它 7 条在播 Timeline 后，UiDisable 立即把 PanelLeftTop/PanelLeftBottom 收到 0.00）。
function XUiMainSkinScreenHide:PrepareCgBoardHide()
    self:_FinishAndPausePlayingTimelines()
end

function XUiMainSkinScreenHide:_RestoreSkinRootCg()    local cg = self:_GetSkinRootCg()
    if not XTool.UObjIsNil(cg) then
        cg.alpha = 1
        cg.blocksRaycasts = true
    end
end

---补间皮肤根 CanvasGroup.alpha
---@param targetAlpha number 目标透明度（0=整屏隐藏，1=恢复）
---@param cb function|nil 完成回调
function XUiMainSkinScreenHide:FadeSkinRoot(targetAlpha, cb)
    local cg = self:_GetSkinRootCg()
    if XTool.UObjIsNil(cg) then
        if cb then cb() end
        return
    end

    self:_CancelSkinRootFade()
    cg.blocksRaycasts = targetAlpha >= 0.5
    local startA = cg.alpha
    local elapsed = 0

    local handler = function()
        -- 隐藏与恢复都逐帧收掉在播的 Timeline：UiDisable/UiEnable 的根 CanvasGroup.alpha 曲线录反了
        -- （UiDisable 常量 1、UiEnable 常量 0），它们以 Hold 末帧每帧写 alpha，会盖掉本补间的赋值——
        -- 隐藏侧盖成 1（UI 不隐藏）、恢复侧盖成 0（取消待机演出后主界面不恢复）。
        -- 采样到末帧再暂停后它们不再写 alpha，由本补间独占。
        self:_FinishAndPausePlayingTimelines()
        elapsed = elapsed + UnityTime.deltaTime
        local t = math.min(elapsed / SKIN_ROOT_FADE_DURATION, 1)
        cg.alpha = startA + (targetAlpha - startA) * t
        if t >= 1 then
            self:_CancelSkinRootFade()
            if cb then cb() end
        end
    end
    self._SkinRootFadeHandler = handler
    XScheduleManagerPro.ScheduleForever(handler, self, 0, 0)
end

-- ============================================================
-- 公开 API（Anim 决策后调用）
-- ============================================================

---整屏隐藏主界面皮肤（对齐原 UiDisable Timeline：隐藏期不持全局 Mask，全屏动作期间输入由上层流程管理）
function XUiMainSkinScreenHide:Hide()
    self:_PausePlayingTimelines()
    self:FadeSkinRoot(0)
end

---恢复主界面皮肤（恢复期持全局 Mask 防误触，完成后释放并回调）
---@param cb function|nil
function XUiMainSkinScreenHide:Restore(cb)
    self:_PausePlayingTimelines()
    self:_HoldMask()
    self:FadeSkinRoot(1, function()
        self:_ReleaseMask()
        if cb then cb() end
    end)
end

-- ============================================================
-- 生命周期（SkinNode _ForEachSystem 统一转发）
-- ============================================================

function XUiMainSkinScreenHide:OnDisable()
    -- 补间随界面失活终止并复位，防整屏隐藏态/全局 Mask 残留到下次 OnEnable
    self:_CancelSkinRootFade()
    self:_RestoreSkinRootCg()
    self:_ReleaseMask()
end

function XUiMainSkinScreenHide:OnDestroy()
    -- 补间销毁时回调链被丢弃，Mask 按持有标记兜底释放（详见 _HoldMask 注释）
    self:_CancelSkinRootFade()
    self:_ReleaseMask()
end

return XUiMainSkinScreenHide
