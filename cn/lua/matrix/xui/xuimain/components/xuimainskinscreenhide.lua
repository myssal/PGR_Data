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
    -- 幂等持有：全局 Mask 是计数式开关，重入 Restore 重复 Hold 会多占一层；
    -- 布尔标记即“本系统当前持有一层”的语义，重复进入直接返回
    if self._IsMaskHeld then
        return
    end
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

--- 取消进行中的整屏隐藏补间（重入只保留最新一次）。
-- 被后续 Hide/Restore/ForceRestore 顶掉时，把上一条的目标值直接落定：补间的完成回调不会再执行，
-- 若上一条是「恢复」（目标 1），不落定就会丢 alpha=1 与 _ReleaseMask，表现为 Mask 卡开 + 界面永久不可见。
---@return boolean cancelledRestore true=被顶掉的是恢复方向补间（Mask 是否释放由调用方决定：
---新补间仍是恢复方向时不动 Mask，由其完成回调统一释放；隐藏方向/销毁路径需自行释放）
function XUiMainSkinScreenHide:_CancelSkinRootFade()
    if self._SkinRootFadeHandler == nil then
        return false
    end
    XScheduleManagerPro.UnSchedule(self._SkinRootFadeHandler, self)
    self._SkinRootFadeHandler = nil
    local targetAlpha = self._SkinRootFadeTargetAlpha
    self._SkinRootFadeTargetAlpha = nil
    if targetAlpha and targetAlpha >= 1 then
        self:_RestoreSkinRootCg()
        return true
    end
    return false
end

-- 必须落到终态的 Timeline：它们写皮肤根/面板 alpha（Hold 末帧会持续覆盖 Lua 补间），
-- 且带 m_IsActive 轨道（特效开关），只暂停会停在中间态，故先采样到末帧再暂停，恢复后不再回放。
local FINISH_TO_END_TIMELINE_NAMES = {
    UiDisable = true,
    UiEnable = true,
    UiDisableLamiya = true,
    UiEnableLamiya = true,
    DarkEnable = true,
    DarkDisable = true,
    DarkEnableLamiya = true,
    DarkDisableLamiya = true,
}

local function IsFinishToEndTimeline(timelineName)
    if FINISH_TO_END_TIMELINE_NAMES[timelineName] == true then
        return true
    end
    -- 隐藏/显示类 Timeline（LeftUiDisable / RightDisable / RightMidSecondDisable / LeftUiEnable / ...）
    -- 只代表“落到终态”，恢复后绝不能续播——否则 Disable 会在恢复后把面板再次写成 0（实测左上/左下/右中恢复后回落 0）。
    return timelineName:match("Disable$") ~= nil or timelineName:match("Enable$") ~= nil
end

-- 挂起皮肤 Animation 节点下在播的 Timeline：入场/菜单 Timeline 以 DirectorWrapMode.Hold 播完挂在末帧持续 Evaluate，
-- 会每帧把根 CanvasGroup.alpha 顶回 1，补间期间必须让它们停写 alpha。按类处理：
--   * FINISH_TO_END_TIMELINE_NAMES：采样到末帧 + 暂停（终态与 m_IsActive 落位，恢复后不回放）；
--   * 其余（二级菜单循环 RightMidSecondLoop / 公告铃 BtnNoticeBellRelling / 装备引导 EquipGuideEnableShort 等）：
--     记录当前位置后暂停，恢复时由 _ResumeSuspendedTimelines 接续——不记录的话恢复 alpha 后没人重播，
--     表现为「主界面动画播一半被打断、再也不动」。
function XUiMainSkinScreenHide:_SuspendPlayingTimelines()
    local animRoot = self.Node.Transform:Find(SKIN_ANIM_NODE_PATH)
    if XTool.UObjIsNil(animRoot) then
        return
    end
    local suspended = self._SuspendedTimelines
    if suspended == nil then
        suspended = {}
        self._SuspendedTimelines = suspended
    end
    for i = 0, animRoot.childCount - 1 do
        local child = animRoot:GetChild(i)
        local director = child:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
        if director and director.playableAsset and director.playableGraph
                and director.playableGraph:IsValid() and director.playableGraph:IsPlaying() then
            if IsFinishToEndTimeline(child.name) then
                director.time = director.duration
                director:Evaluate()
                director:Pause()
            else
                suspended[child.name] = director.time
                director:Pause()
            end
        end
    end
end

-- 恢复完成后的常驻写收口：本皮肤 Timeline 的 alpha 曲线末帧普遍录"隐藏"态（录反），持末帧续评估
-- 会每帧把刚复位的根/面板 alpha 压回 0（真机"主界面UI消失"的逐帧覆写源）。把"已到末帧仍在播"的
-- 一律经 StopAnimation 停播（必须走 C# XUiPlayTimelineAnimation 的正规停播：它按 elapsed 自行推进
-- Director.time 并逐帧 Evaluate，直接 director:Pause() 拦不住组件的继续求值）。已采样姿态保留，
-- 中途循环件（t<duration）不受影响。
function XUiMainSkinScreenHide:_StopHeldAtEndTimelines()
    if self.Node == nil or XTool.UObjIsNil(self.Node.Transform) then
        return
    end
    local animRoot = self.Node.Transform:Find(SKIN_ANIM_NODE_PATH)
    if XTool.UObjIsNil(animRoot) then
        return
    end
    for i = 0, animRoot.childCount - 1 do
        local child = animRoot:GetChild(i)
        local director = child:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
        if director and director.playableAsset and director.playableGraph
                and director.playableGraph:IsValid() and director.playableGraph:IsPlaying() then
            local duration = director.duration
            if duration and duration > 0 and director.time >= duration - 0.001 then
                self:_HardStopTimeline(child, director)
            end
        end
    end
end

---双路径硬停一个皮肤 Timeline（清扫持末帧者与停 RightMidSecondLoop 常驻循环共用）：
---① XUiNode:StopAnimation 走 C# XUiPlayTimelineAnimation 正规停播（组件驱动的在播由它停；第一参传 true=静默清回调
---   不触发——该参映射 C# isClearFinishCallBack，传 false 会先 Invoke finCb(false)，点燃回调里的重播链）；
---② 再对 PlayableDirector 图直接收停。②不可省：C# 组件的 Director 字段只在 Play 时绑定，StopAnim 对无组件的
---   "裸播图"会静默空转——GetOrAdd 新建空组件 Director==null，Stop() 什么都不做，图由引擎自走每帧求值停不住
---   （实测：StopAnimation 后 graph:IsPlaying 仍 true、t 继续推进、面板继续被压 0）。
--- playOnAwake=false 断引擎自播：本皮肤 RightMidSecondLoop 系 prefab 资产侧 playOnAwake+Loop 自播（Lua 侧无任何
---   Play 调用点），GO 失活→再激活（换肤重建/界面关开）会引擎自动复播，须显式关掉。
--- 先①后②：①清完回调，②收最后一刀。
function XUiMainSkinScreenHide:_HardStopTimeline(animTrans, director)
    -- 直调 Transform 扩展方法（不走 XUiNode:StopAnimation 的按名 FindTransform 递归解析——同名深层节点
    -- 会错位，且 GetTimelineTransform 对失活 GO 静默返 nil）
    pcall(function() animTrans:StopTimelineAnimation(true, false) end)
    if director and director.playableGraph and director.playableGraph:IsValid() then
        pcall(function() director.playOnAwake = false end)
        if director.playableGraph:IsPlaying() then
            pcall(function() director:Stop() end)
        end
    end
end

---按名双路径硬停皮肤 Timeline（停二级菜单常驻循环用）
function XUiMainSkinScreenHide:_HardStopSkinTimeline(name)
    local animRoot = self.Node and self.Node.Transform and self.Node.Transform:Find(SKIN_ANIM_NODE_PATH)
    if animRoot == nil or XTool.UObjIsNil(animRoot) then
        return
    end
    local animTrans = animRoot:Find(name)
    if animTrans == nil or XTool.UObjIsNil(animTrans) then
        return
    end
    local director = animTrans:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
    self:_HardStopTimeline(animTrans, director)
end

-- 接续 _SuspendPlayingTimelines 记录下来的 Timeline：时间回填到暂停点后 Resume（不重置，循环从暂停处继续）。
-- alpha 补间此时已完成（目标 1），这些 Timeline 的 Hold 末帧同为可见态，不冲突。
function XUiMainSkinScreenHide:_ResumeSuspendedTimelines()
    local suspended = self._SuspendedTimelines
    self._SuspendedTimelines = nil
    if suspended == nil then
        return
    end
    local animRoot = self.Node and self.Node.Transform:Find(SKIN_ANIM_NODE_PATH)
    if XTool.UObjIsNil(animRoot) then
        return
    end
    for name, resumeTime in pairs(suspended) do
        local child = animRoot:Find(name)
        if child ~= nil and not XTool.UObjIsNil(child) then
            local director = child:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
            if director and director.playableAsset and director.playableGraph
                    and director.playableGraph:IsValid() then
                director.time = resumeTime
                director:Resume()
            end
        end
    end
end

---CG 行整屏隐藏前置：挂起皮肤 Animation 下在播的 Timeline（同上分类处理，CG 行播完经 ResumeSuspendedTimelines 接续）
function XUiMainSkinScreenHide:PrepareCgBoardHide()
    self:_ArmHiddenWatchdog()
    self:_SuspendPlayingTimelines()
end

---CG 行恢复后接续被挂起的主界面动画（CG 行不走 Restore 补间，需显式调用）
function XUiMainSkinScreenHide:ResumeSuspendedTimelines()
    self:_ResumeSuspendedTimelines()
end

---整屏隐藏只作用于 HUD/菜单面板，不动看板面板（PanelOther/PanelSignBoard）。
---台词条（PanelChat/PanelLayout）挂在 PanelSignBoard 下，若连皮肤根一起淡，字幕会被一并淡掉
---（实测隐藏 0.9s 时台词条不可见）；列表里的节点若没有 CanvasGroup 则补一个，保证能独立补间。
local SKIN_HIDE_PANEL_PATHS = {
    "PanelLeftTop",
    "PanelLeftBottom",
    "PanelRightMid",
    "PanelRightTop",
    "PanelRightBottom",
    "BtnRole",
    "ImgBgJianBian",
}

---收集/缓存隐藏目标的 CanvasGroup
function XUiMainSkinScreenHide:_GetHideTargetCgs()
    if self._HideTargetCgs ~= nil then
        return self._HideTargetCgs
    end
    local list = {}
    local root = self.Node and self.Node.Transform
    if root == nil or XTool.UObjIsNil(root) then
        return list
    end
    for _, path in ipairs(SKIN_HIDE_PANEL_PATHS) do
        local node = root:Find(path)
        if node ~= nil and not XTool.UObjIsNil(node) then
            local cg = node:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
            if XTool.UObjIsNil(cg) then
                cg = node.gameObject:AddComponent(typeof(CS.UnityEngine.CanvasGroup))
            end
            if not XTool.UObjIsNil(cg) then
                list[#list + 1] = cg
            end
        end
    end
    self._HideTargetCgs = list
    return list
end

function XUiMainSkinScreenHide:_RestoreSkinRootCg()
    local skinNode = self.Node
    if skinNode and skinNode._ForceHideImageBlack then
        skinNode:_ForceHideImageBlack()
    end
    for _, cg in ipairs(self:_GetHideTargetCgs()) do
        if not XTool.UObjIsNil(cg) then
            cg.alpha = 1
        end
    end
    local rootCg = self:_GetSkinRootCg()
    if not XTool.UObjIsNil(rootCg) then
        rootCg.alpha = 1
        rootCg.blocksRaycasts = true
    end
end

---补间 HUD/菜单面板 alpha（看板与台词条不参与，保持可见）
---@param targetAlpha number 目标透明度（0=隐藏 HUD/菜单，1=恢复）
---@param cb function|nil 完成回调
function XUiMainSkinScreenHide:FadeSkinRoot(targetAlpha, cb)
    local targets = self:_GetHideTargetCgs()
    if #targets == 0 then
        if cb then cb() end
        return
    end

    local cancelledRestore = self:_CancelSkinRootFade()
    -- 被顶掉的是恢复补间且本次是隐藏方向：其完成回调不会再执行（也不该执行），这里代为释放那一层 Mask；
    -- 本次仍是恢复方向（重入 Restore）时不释放，由本次补间的完成回调统一释放，保证计数收支平衡
    if cancelledRestore and targetAlpha < 0.5 then
        self:_ReleaseMask()
    end
    local rootCg = self:_GetSkinRootCg()
    if not XTool.UObjIsNil(rootCg) then
        rootCg.blocksRaycasts = targetAlpha >= 0.5
    end
    -- 每个面板记录各自起始 alpha：隐藏/恢复都是相对补间，重入时不会跳变
    local startAlphas = {}
    for i, cg in ipairs(targets) do
        startAlphas[i] = XTool.UObjIsNil(cg) and 1 or cg.alpha
    end
    local elapsed = 0
    self._SkinRootFadeTargetAlpha = targetAlpha

    local handler = function()
        -- 逐帧挂起在播 Timeline（能力边界：只拦得住"原生 director 自走"的在播——playOnAwake/资产侧激活轨道；
        -- 经 Lua PlayAnimation 播出的由 C# XUiPlayTimelineAnimation 组件自推 Director 求值，Pause 拦不住，
        -- 补间期间的互踩由完成回调的终态收口 + 600ms 延迟落锁统一兜底）
        self:_SuspendPlayingTimelines()
        elapsed = elapsed + UnityTime.deltaTime
        local t = math.min(elapsed / SKIN_ROOT_FADE_DURATION, 1)
        for i, cg in ipairs(targets) do
            if not XTool.UObjIsNil(cg) then
                cg.alpha = startAlphas[i] + (targetAlpha - startAlphas[i]) * t
            end
        end
        if t >= 1 then
            if targetAlpha >= 0.5 then
                local rootCg = self:_GetSkinRootCg()
                if not XTool.UObjIsNil(rootCg) then
                    rootCg.alpha = 1
                end
            end
            self._SkinRootFadeTargetAlpha = nil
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
    self:_ArmHiddenWatchdog()
    -- 新实现只淡 HUD/菜单面板，皮肤根必须保持 alpha=1；这里兜底纠正历史残留（旧版本淡根后未复位会整屏不可见）
    local rootCg = self:_GetSkinRootCg()
    if not XTool.UObjIsNil(rootCg) then
        rootCg.alpha = 1
    end
    self:_SuspendPlayingTimelines()
    self:FadeSkinRoot(0)
end

---恢复主界面皮肤（恢复期持全局 Mask 防误触，完成后释放并回调）
---@param cb function|nil
function XUiMainSkinScreenHide:Restore(cb)
    self:_SuspendPlayingTimelines()
    self:_HoldMask()
    self:FadeSkinRoot(1, function()
        -- 先接续主界面动画再释放 Mask（Resume 只写 Timeline 属性，不涉及输入）
        -- RoleAction 在 Restore 返回后才播 UiEnable（面板 alpha 录反为 0），先把在播 Timeline 采样到末帧并暂停，
        -- 面板 alpha 由本类终态判定 + 采样暂停负责，恢复完成后解除隐藏态自检。
        self:_SuspendPlayingTimelines()
        self:_DisarmHiddenWatchdog()
        self:_ResumeSuspendedTimelines()
        -- 终态收口（打断链不走菜单回主态流程，无人做这些）：停写持末帧续评估的 Timeline（本皮肤 alpha
        -- 曲线末帧普遍录"隐藏"态，录反）→ 二级收起态硬停 RightMidSecondLoop → 重落可见终态（根/七面板/
        -- 一级菜单条）。整段 pcall：前段异常不得吞掉其后的 Mask 释放与落锁排程（调度器对抛错的 handler
        -- 会整段摘除跳过）
        pcall(function() self:_SettleSkinTerminal() end)
        self:_ReleaseMask()
        -- 延迟终态落锁（排在业务 cb 之前，cb 链抛异常也不能吞掉）：RoleAction 在 Restore 返回后可能重播
        -- UiEnable（面板 alpha 录反为 0）等晚到的写者，600ms（0.42s 播完留余量）后停写+重落终态。
        -- 重入 Restore 先清旧排程防重复落锁；OnDisable/OnDestroy/节点释放由 _CancelRestoreSettle/自身守卫兜底
        self:_CancelRestoreSettle()
        XScheduleManagerPro.ScheduleOnce(self._OnRestoreSettle, self, 600)
        if cb then cb() end
    end)
end

---终态收口（Restore 完成/延迟落锁/看门狗兜底三路共用）：停写持末帧续评估的 Timeline → 二级收起态
---硬停 RightMidSecondLoop（其曲线录"一级让位"态，每帧压五面板——真机"主界面UI消失/一级菜单不展开"
---的逐帧覆写源）→ 重落可见终态（皮肤根/七面板）→ 一级菜单条经 RightMid 面板自身收口复位。
---打断链不走菜单回主态流程，这些终态无人落。皮肤已释放/销毁（Node/Transform 失效）时直接作废
---（_RestoreSkinRootCg 会调 _ForceHideImageBlack，其对 Transform:Find 无守卫）。
function XUiMainSkinScreenHide:_SettleSkinTerminal()
    if self.Node == nil or XTool.UObjIsNil(self.Node.Transform) then
        return
    end
    self:_StopHeldAtEndTimelines()
    local menuState = self.Node:GetSystem("MenuState")
    if menuState and not menuState:IsShowTerminal() then
        self:_HardStopSkinTimeline("RightMidSecondLoop")
        -- 一级菜单条复位走 RightMid 面板自身的收口（停 RightDisable 残留+复位透明度+底部栏），
        -- 不在皮肤系统里直查菜单面板内部节点。与 Loop 停播同门控：恢复窗口内玩家开了二级时
        -- "一级让位"是正确姿态，无条件复位会掐断刚播的让位动画、复活一级按钮区
        local rightMidPanel = self.Node.RightMid
        if rightMidPanel and rightMidPanel.SetRightMidButtonsVisible then
            rightMidPanel:SetRightMidButtonsVisible(true)
        end
    end
    self:_RestoreSkinRootCg()
end

---取消延迟终态落锁（界面失活/销毁/新一轮补间重入时）
---Release 的 UnScheduleAllByHandlerObject 按节点清理，够不到以 System 为 handler 的本排程，须自管
function XUiMainSkinScreenHide:_CancelRestoreSettle()
    XScheduleManagerPro.UnSchedule(self._OnRestoreSettle, self)
end

---对外：主界面主动切入其他隐藏态动画（如 AnimChatOut）前取消未到点的延迟落锁，避免 600ms 后强拉可见态覆写
function XUiMainSkinScreenHide:CancelRestoreSettle()
    self:_CancelRestoreSettle()
end

---恢复完成后的延迟终态落锁：停写持末帧续评估的 Timeline 并重落可见终态（含 RoleAction 重播 UiEnable 的末位写者）
function XUiMainSkinScreenHide:_OnRestoreSettle()
    if self._SkinRootFadeHandler ~= nil then
        return -- 已进入新一轮补间，本次落锁作废
    end
    pcall(function() self:_SettleSkinTerminal() end)
end

---强制恢复可见态（异常兜底：中断链/补间回调丢失时由看门狗调用；不做补间、不跑业务回调）
---兜底同样要拔写者：只复位不拔会被在写 Timeline 同帧压回（真机看门狗命中后仍不可见的现场）
function XUiMainSkinScreenHide:ForceRestore()
    self:_DisarmHiddenWatchdog()
    self:_CancelSkinRootFade()
    pcall(function() self:_SettleSkinTerminal() end)
    self:_ReleaseMask()
end

-- ============================================================
-- 隐藏态自愈兜底：面板被淡到 0 后若既没有补间在跑、也没有动作处于全屏态
-- （播完/打断链提前 return/异常丢回调都会留下这种现场），主界面会永久不可见。
-- 这里周期性自检，连续命中即强制恢复；不依赖任何业务回调。
-- ============================================================
local SKIN_HIDDEN_WATCHDOG_MS = 1000   -- 1s 一次：7 个 CanvasGroup 的读 alpha 成本很低，但没必要 500ms 那么密
local SKIN_HIDDEN_WATCHDOG_HITS = 2     -- 连续 2 次（约 2s）命中才恢复，避开正常收尾窗口

function XUiMainSkinScreenHide:_IsHudHidden()
    local targets = self:_GetHideTargetCgs()
    if #targets == 0 then
        return false
    end
    for _, cg in ipairs(targets) do
        if not XTool.UObjIsNil(cg) and cg.alpha > 0.05 then
            return false
        end
    end
    return true
end

function XUiMainSkinScreenHide:_OnHiddenWatchdogTick()
    if self._SkinRootFadeHandler ~= nil then
        self._HiddenWatchdogHit = 0
        return
    end
    -- 面板全 0，或皮肤根 alpha 被旧实现/异常写成 0 且没有补间在跑，都算异常隐藏
    local rootCg = self:_GetSkinRootCg()
    local rootHidden = (not XTool.UObjIsNil(rootCg)) and rootCg.alpha < 0.05
    if not self:_IsHudHidden() and not rootHidden then
        self._HiddenWatchdogHit = 0
        return
    end
    -- 判据用动作是否真的在播：强关界面/重登后残留的 InFull=true 会让自愈永不触发
    local other = self.Node and self.Node.Other
    if other and other.IsSignBoardActionPlaying and other:IsSignBoardActionPlaying() then
        -- 动作确实还在播：隐藏是预期，交给动作侧收尾
        self._HiddenWatchdogHit = 0
        return
    end
    -- 流程预期的隐藏等待（SpecialTip 选项/CG 收尾等）：动作已停但隐藏仍属正常，交给对应流程收尾
    local roleAction = self.Node and self.Node:GetSystem("RoleAction")
    if roleAction and roleAction.IsHiddenUiFlowExpected and roleAction:IsHiddenUiFlowExpected() then
        self._HiddenWatchdogHit = 0
        return
    end
    if self._HiddenWatchdogHit < SKIN_HIDDEN_WATCHDOG_HITS then
        -- 连续命中计数：此前各分支只清零不递增，阈值永远达不到，兜底恢复不可达
        self._HiddenWatchdogHit = self._HiddenWatchdogHit + 1
        return
    end
    self._HiddenWatchdogHit = 0
    XLog.Error(string.format(
            "[XUiMainSkinScreenHide] 检测到主界面面板处于隐藏态但无动作/无补间（连续 %d 次），执行兜底恢复",
            SKIN_HIDDEN_WATCHDOG_HITS))
    self:ForceRestore()
end

---界面重新打开时复位可见态：上次界面被强关（重登/一键登录）或补间回调丢失时，
---挂在皮肤根下的面板可能保持 alpha=0 被下一个实例继承（实测：强关后重进主界面，再播同一动作结束后 UI 不恢复）。
function XUiMainSkinScreenHide:OnEnable()
    self:_CancelSkinRootFade()
    self._SuspendedTimelines = nil
    self._HiddenWatchdogHit = 0
    self:_RestoreSkinRootCg()
    -- 取消恢复补间不再内部释放 Mask（重入收支由 FadeSkinRoot 决定），此处按持有标记兜底释放一次
    self:_ReleaseMask()
end

---只在“面板真的被隐藏/视频播放期间”武装自检：空闲时不跑定时器。
---解除点：恢复完成（Restore 回调 / ForceRestore）、CG 行恢复、界面失活/销毁。
function XUiMainSkinScreenHide:_ArmHiddenWatchdog()
    if self._HiddenWatchdogArmed then
        return
    end
    self._HiddenWatchdogArmed = true
    self._HiddenWatchdogHit = 0
    XScheduleManagerPro.ScheduleForever(self._OnHiddenWatchdogTick, self, SKIN_HIDDEN_WATCHDOG_MS, 0)
end

function XUiMainSkinScreenHide:_DisarmHiddenWatchdog()
    if not self._HiddenWatchdogArmed then
        return
    end
    self._HiddenWatchdogArmed = false
    self._HiddenWatchdogHit = 0
    XScheduleManagerPro.UnSchedule(self._OnHiddenWatchdogTick, self)
end

---对外：CG 行结束/不做 UI 动画的行恢复后解除自检（由 RoleAction 调用）
function XUiMainSkinScreenHide:DisarmHiddenWatchdog()
    self:_DisarmHiddenWatchdog()
end
-- ============================================================
-- 生命周期（SkinNode _ForEachSystem 统一转发）
-- ============================================================

function XUiMainSkinScreenHide:OnDisable()
    self:_DisarmHiddenWatchdog()
    -- 补间随界面失活终止并复位，防整屏隐藏态/全局 Mask 残留到下次 OnEnable
    self:_CancelSkinRootFade()
    self:_CancelRestoreSettle()
    self._SuspendedTimelines = nil
    self:_RestoreSkinRootCg()
    self:_ReleaseMask()
end

function XUiMainSkinScreenHide:OnDestroy()
    self:_DisarmHiddenWatchdog()
    -- 补间销毁时回调链被丢弃，Mask 按持有标记兜底释放（详见 _HoldMask 注释）
    self:_CancelSkinRootFade()
    self:_CancelRestoreSettle()
    self._SuspendedTimelines = nil
    self:_ReleaseMask()
end

return XUiMainSkinScreenHide
