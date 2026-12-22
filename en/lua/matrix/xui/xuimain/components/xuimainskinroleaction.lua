-- XUiMainSkinRoleAction：主界面角色表现编排 System（纯 XClass，无 GO）。
-- 职责：Favorability 三件套契约（PlayRoleActionUiDisableAnim/EnableAnim/BreakAnim，方法名不可改）的触发决策，
-- 以及打断表现（Dark 补间 + Break Mask 所有权）、看板换模型特效；整屏隐藏/恢复执行归 ScreenHide 系统。
-- 经 self.Node 反向引用 SkinNode；RootUi 数据如 UiModelGo 经 Node.Parent 取。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")

local UnityTime = CS.UnityEngine.Time

-- CG 行 UiDisable（0.42s）播完后收口的延迟：留一帧余量再冻结隐藏态
local CG_BOARD_HIDE_SETTLE_DELAY_MS = 500
-- CG 行起播超时：视频迟迟不进 Playing 时按失败收尾，避免全屏锁（射线关闭）一直挂到行 Duration
local CG_BOARD_START_TIMEOUT_MS = 5000

-- 中断链看门狗：动作已停但全屏动作状态未收敛时的自愈探测
local WATCHDOG_INTERVAL_MS = 500
-- 连续命中的周期数：排除 Stop 与下一次 Play 之间的同帧空窗
local WATCHDOG_HIT_LIMIT = 3
local MAIN_UI_NAME = "UiMain"
-- 全屏看板动作自身打开的交互层，打开它们不代表已离开看板收尾期，不能终止保底
local ACTION_SELF_UI_NAMES = {
    UiFullScreenCharacterActionBreakTip = true,
    UiFullScreenSpecialActionTip = true,
}
-- 「静止黑屏」判定阈值：皮肤根 alpha 低于这个值且有状态已解除，即认为界面不可见
local WATCHDOG_BLACK_ALPHA_THRESHOLD = 0.95
-- 入场/菜单动画：它们本身把皮肤根 alpha 从 0 拉到 1（XUiMain:OnEnable→PlayEnterAnim），
-- 在播期间不能判「静止黑屏」，否则重新显示主界面时入场动画会被兜底截断
local ENTRANCE_TIMELINE_NAMES = {
    AnimEnter = true,
    AnimEnter2 = true,
    AnimReenter = true,
    AnimInto = true,
    AnimOutto = true,
}
-- 第一版只记录不恢复（真机日志确认零误报后再改成 true）
local WATCHDOG_ENFORCE_RECOVER = true

local XUiMainSkinRoleAction = XClass(XUiMainSkinSystem, "XUiMainSkinRoleAction")

-- ============================================================
-- 生命周期（由 SkinNode:OnEnable/OnDisable/OnDestroy 转发；自管事件订阅）
-- ============================================================

function XUiMainSkinRoleAction:OnEnable()
    -- 上次界面被强关（重登/一键登录）时 Dark 补间可能停在 1.0（全黑遮罩），开界面即复位
    self:_CancelDarkFade()
    self:ForceDarkOff()
    self:_ReleaseBreakMask()
    self.IsInFullScreenCharacterAction = false
    -- IsHiddenUiFlowExpected 判据消费的流程标记整体复位：这些标记的流程清点都在
    -- InFull 守卫之后（OnCgFinished 早退）或依赖收尾回调，界面强关重开（OnDisable
    -- 不清）会残留，卡住 true 将把 ScreenHide 看门狗自愈在该实例内永久豁免
    self._WaitCgFinished = nil
    self._CgBoardSignBoardId = nil
    self.SpecialActionConfig = nil
    self.IsPlayingSpecialActionOption = false
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_CHANGE_MODEL, self.PlayChangeModelEffect, self)
    if self._OnOtherUiEnableHandler == nil then
        self._OnOtherUiEnableHandler = function(evt, args)
            self:_OnOtherUiEnable(evt, args)
        end
    end
    CS.XGameEventManager.Instance:RegisterEvent(CS.XEventId.EVENT_UI_ENABLE, self._OnOtherUiEnableHandler)
    self:_StartInterruptWatchdog()
end

function XUiMainSkinRoleAction:OnDisable()
    XScheduleManagerPro.UnSchedule(self._OnCgStartTimeout, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_CHANGE_MODEL, self.PlayChangeModelEffect, self)
    if self._OnOtherUiEnableHandler ~= nil then
        CS.XGameEventManager.Instance:RemoveEvent(CS.XEventId.EVENT_UI_ENABLE, self._OnOtherUiEnableHandler)
    end
    self:_StopInterruptWatchdog()
    self:_CancelDarkFade()
    self:_ReleaseBreakMask()
end

function XUiMainSkinRoleAction:OnDestroy()
    XScheduleManagerPro.UnSchedule(self._OnCgStartTimeout, self)
    if self._OnOtherUiEnableHandler ~= nil then
        CS.XGameEventManager.Instance:RemoveEvent(CS.XEventId.EVENT_UI_ENABLE, self._OnOtherUiEnableHandler)
    end
    -- 补间回调链被丢弃时 Mask 会卡开（最长 40s 并阻断输入），按持有标记兜底释放
    self:_StopInterruptWatchdog()
    self:_CancelDarkFade()
    self:_ReleaseBreakMask()
end

-- ============================================================
-- 打断动画 Mask 所有权（防销毁时序泄漏）
-- ============================================================

-- 全局 Mask 是无 key 计数式开关，补间中途销毁会丢 SetMask(false) 回调；
-- 故统一经持有标记开关，OnDestroy 兜底释放（只释放资源，不跑业务回调）。
function XUiMainSkinRoleAction:_HoldBreakMask()
    self._IsBreakMaskHeld = true
    XLuaUiManager.SetMask(true)
end

function XUiMainSkinRoleAction:_ReleaseBreakMask()
    if self._IsBreakMaskHeld then
        self._IsBreakMaskHeld = false
        XLuaUiManager.SetMask(false)
    end
end

-- ============================================================
-- 中断链兜底：业务调用一律隔离，收尾（Dark 淡出 / 事件派发）必须执行
-- ============================================================

-- 打断链是「Dark→1 → 停动作 → Dark→0 → 派 BREAK」的串行回调。中间任何一步业务调用抛异常，
-- 后面的 Dark→0 与事件派发就会被整段跳过，表现是 Dark 停在全遮罩 1.0 的纯黑且无自愈入口；
-- 故业务调用统一经 xpcall，成败都继续往下走。

---停看板动作（模型侧业务，可能抛）；异常只记日志，不阻断后续 Dark 淡出与事件派发
function XUiMainSkinRoleAction:_SafeStopSignBoard()
    local other = self.Node and self.Node.Other
    if not other then
        return
    end
    local ok, err = xpcall(other.Stop, debug.traceback, other)
    if not ok then
        XLog.Error("[XUiMainSkinRoleAction] Other:Stop 异常（已兜住）: " .. tostring(err))
    end
end

---切回默认待机（角色模型可能已被销毁/替换）
function XUiMainSkinRoleAction:_SafeResetStand()
    local ok, err = xpcall(self._ResetRoleToDefaultStand, debug.traceback, self)
    if not ok then
        XLog.Error("[XUiMainSkinRoleAction] 恢复默认待机异常（已兜住）: " .. tostring(err))
    end
end

---关闭看板台词条（PanelChat + 分段 CV 文本）。
---Stop 侧只在 PlayUi:OnStop 里关（XUiPanelSignBoard:OnStop → ShowNormalContent(false)），
---而 PlayingElement 已被摘掉时 Stop 会提前返回、异常时 OnStop 也可能没跑到，
---这两种中断现场台词条会留在屏上，故中断链必须自己关一次（幂等）。
function XUiMainSkinRoleAction:_SafeCloseSignBoardContent()
    local other = self.Node and self.Node.Other
    local signBoard = other and other.SignBoard
    if not signBoard then
        return
    end
    local ok, err = xpcall(signBoard.ShowNormalContent, debug.traceback, signBoard, false)
    if not ok then
        XLog.Error("[XUiMainSkinRoleAction] 关闭看板台词条异常（已兜住）: " .. tostring(err))
    end
end

---停镜头动画
function XUiMainSkinRoleAction:_SafeSceneAnimStop()
    local agency = XMVCA.XFavorability
    local ok, err = xpcall(agency.SceneAnimStop, debug.traceback, agency)
    if not ok then
        XLog.Error("[XUiMainSkinRoleAction] SceneAnimStop 异常（已兜住）: " .. tostring(err))
    end
end

---强制把 Dark 遮罩拉到全透明：补间链中断时兜底，防纯黑遮罩卡在 1.0
function XUiMainSkinRoleAction:ForceDarkOff()
    self:_CancelDarkFade()
    local dark = self:_GetDarkParts()
    if XTool.UObjIsNil(dark) then
        return
    end
    if self._DarkCg and not XTool.UObjIsNil(self._DarkCg) then
        self._DarkCg.alpha = 0
    end
    if self._DarkImg and not XTool.UObjIsNil(self._DarkImg) then
        local imgColor = self._DarkImg.color
        imgColor.a = 0
        self._DarkImg.color = imgColor
    end
end

-- ============================================================
-- 中断链看门狗：动作已停但全屏动作状态未收敛时自愈
-- ============================================================

function XUiMainSkinRoleAction:_StartInterruptWatchdog()
    self:_StopInterruptWatchdog()
    XScheduleManagerPro.ScheduleForever(self._OnInterruptWatchdogTick, self, WATCHDOG_INTERVAL_MS, 0)
end

function XUiMainSkinRoleAction:_StopInterruptWatchdog()
    XScheduleManagerPro.UnSchedule(self._OnInterruptWatchdogTick, self)
    self._WatchdogHitCount = 0
    self._IsWatchdogReported = false
    self._WatchdogArmedByAction = false
end

---全屏动作收尾后打开其他界面（如聊天等），说明主界面已进入其他业务交互，终止静止黑屏保底
function XUiMainSkinRoleAction:_OnOtherUiEnable(_, args)
    if not self._WatchdogArmedByAction then
        return
    end
    if self.IsInFullScreenCharacterAction or self:IsHiddenUiFlowExpected() then
        return
    end
    if not args or args.Length == 0 then
        return
    end
    local ui = args[0]
    if not ui or not ui.UiData then
        return
    end
    local uiName = ui.UiData.UiName
    if string.IsNilOrEmpty(uiName) or uiName == MAIN_UI_NAME or ACTION_SELF_UI_NAMES[uiName] then
        return
    end
    self._WatchdogArmedByAction = false
    self._WatchdogHitCount = 0
end

---@return table|nil player 看板播放器（无看板/空态时 nil）, table|nil playingElement
function XUiMainSkinRoleAction:_GetSignBoardPlayState()
    local other = self.Node and self.Node.Other
    local player = other and other.SignBoard and other.SignBoard.SignBoardPlayer
    if not player then
        return nil
    end
    return player, player.PlayerData.PlayingElement
end

function XUiMainSkinRoleAction:_OnInterruptWatchdogTick()
    -- 看门狗自身不能成为新的异常源，整体兜住
    local ok, err = xpcall(self._CheckInterruptStuck, debug.traceback, self)
    if not ok then
        XLog.Error("[XUiMainSkinRoleAction] 看门狗检查异常（已兜住）: " .. tostring(err))
        self:_StopInterruptWatchdog()
    end
end

---@return UnityEngine.CanvasGroup|nil 皮肤根 CanvasGroup（缓存，失效重取）
function XUiMainSkinRoleAction:_GetSkinRootCg()
    if self._WatchdogSkinRootCg == nil or XTool.UObjIsNil(self._WatchdogSkinRootCg) then
        self._WatchdogSkinRootCg = self.Node.Transform:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
    end
    return self._WatchdogSkinRootCg
end

---皮肤 Animation 下所有在播 director 直接 Pause（恢复被它们每帧写 alpha 覆盖时用）
function XUiMainSkinRoleAction:_PauseAllPlayingTimelines()
    local animRoot = self.Node.Transform:Find("Animation")
    if XTool.UObjIsNil(animRoot) then
        return 0
    end
    local count = 0
    for i = 0, animRoot.childCount - 1 do
        local director = animRoot:GetChild(i):GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
        if director and director.playableAsset and director.playableGraph
                and director.playableGraph:IsValid() and director.playableGraph:IsPlaying() then
            director:Pause()
            count = count + 1
        end
    end
    return count
end

---@param names table<string, boolean>
---@return boolean 皮肤 Animation 下是否有指定名字的 director 正在播
function XUiMainSkinRoleAction:_IsAnyTimelinePlaying(names)
    local animRoot = self.Node.Transform:Find("Animation")
    if XTool.UObjIsNil(animRoot) then
        return false
    end
    for i = 0, animRoot.childCount - 1 do
        local child = animRoot:GetChild(i)
        if names[child.name] then
            local director = child:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
            if director and director.playableAsset and director.playableGraph
                    and director.playableGraph:IsValid() and director.playableGraph:IsPlaying() then
                return true
            end
        end
    end
    return false
end

---「静止黑屏」指纹：没有动作在播、没有补间在跑、状态已解除，但皮肤根 alpha 仍然很低。
---三道闸：①必须真的进过一次全屏动作（主界面刚打开时入场动画把根 alpha 从 0 拉到 1，不能判）；
---        ②当前栈顶必须为 UiMain（聊天等覆盖型 UI 叠在主界面上隐藏主界面属正常）；
---        ③入场/菜单动画正在播时不判（它们本身就在驱动根 alpha）。
function XUiMainSkinRoleAction:_IsStaticBlackScreen(player)
    if not self._WatchdogArmedByAction then
        return false
    end
    if XLuaUiManager.GetTopUiName() ~= MAIN_UI_NAME then
        return false
    end
    if self:_IsAnyTimelinePlaying(ENTRANCE_TIMELINE_NAMES) then
        return false
    end
    if self.IsInFullScreenCharacterAction then
        return false
    end
    if player == nil or player:IsPlaying() or player.PlayerData.PlayingElement ~= nil then
        return false
    end
    local screenHide = self.Node and self.Node:GetSystem("ScreenHide")
    if screenHide and screenHide._SkinRootFadeHandler ~= nil then
        return false
    end
    local cg = self:_GetSkinRootCg()
    if XTool.UObjIsNil(cg) then
        return false
    end
    return cg.alpha < WATCHDOG_BLACK_ALPHA_THRESHOLD
end

---静黑兜底：停掉写 alpha 的动画 + 直接把根 alpha 拉回 1（不跑补间）
function XUiMainSkinRoleAction:_ForceRecoverStaticBlackScreen()
    self._WatchdogRecoverCount = (self._WatchdogRecoverCount or 0) + 1
    self._WatchdogArmedByAction = false
    local paused = self:_PauseAllPlayingTimelines()
    local screenHide = self.Node:GetSystem("ScreenHide")
    screenHide:_CancelSkinRootFade()
    screenHide:_RestoreSkinRootCg()
    screenHide:_ReleaseMask()
    self:ForceDarkOff()
    self:_ReleaseBreakMask()
    local cg = self:_GetSkinRootCg()
    XLog.Error(string.format(
            "[XUiMainSkinRoleAction] 检测到静止黑屏（无动作在播但根 alpha=%s），已兜底恢复并暂停 %d 个在播 Timeline",
            tostring(cg and cg.alpha), paused))
end

function XUiMainSkinRoleAction:_CheckInterruptStuck()
    local player, playingElement = self:_GetSignBoardPlayState()
    if not player then
        self._WatchdogHitCount = 0
        return
    end

    -- Dark 遮罩卡在高位（补间被打断/界面被强关）且没有补间在跑：与 InFull 无关的独立异常
    local darkCg = self:_GetDarkCgIfAlive()
    if darkCg and darkCg.alpha > 0.05 and self._DarkFadeHandler == nil and not self.IsInFullScreenCharacterAction then
        self._DarkStuckHit = (self._DarkStuckHit or 0) + 1
        if self._DarkStuckHit >= WATCHDOG_HIT_LIMIT then
            self._DarkStuckHit = 0
            XLog.Error("[XUiMainSkinRoleAction] 检测到 Dark 遮罩卡住（alpha>=0.05 且无补间），强制清空")
            self:ForceDarkOff()
            self:_ReleaseBreakMask()
        end
    else
        self._DarkStuckHit = 0
    end

    -- 休怠播完后在 Stand2 等待选择，播放器没有正在播放的元素
    local isWaitingSpecialActionOption = self.SpecialActionConfig ~= nil
            and not self.IsPlayingSpecialActionOption
            and XLuaUiManager.IsUiLoad("UiFullScreenSpecialActionTip")

    -- 指纹一：动作已停但播放元素残留（收尾链被异常打断，见 _ForceRecoverFromStuckInterrupt）
    -- 指纹二：静止黑屏（恢复完成后被 Resume 的 Timeline 把根 alpha 写回 0，见 _ForceRecoverStaticBlackScreen）
    local stuckKind
    if self.IsInFullScreenCharacterAction and player:IsStuckOnStaleElement() then
        stuckKind = "stale-element"
    elseif playingElement == nil and self.IsInFullScreenCharacterAction and not player:IsPlaying()
            and not isWaitingSpecialActionOption then
        stuckKind = "no-element"
    elseif self:_IsStaticBlackScreen(player) then
        stuckKind = "static-black"
    end
    if stuckKind == nil then
        self._WatchdogHitCount = 0
        self._IsWatchdogReported = false
        return
    end

    self._WatchdogHitCount = (self._WatchdogHitCount or 0) + 1
    if self._WatchdogHitCount < WATCHDOG_HIT_LIMIT then
        return
    end
    if WATCHDOG_ENFORCE_RECOVER then
        self._WatchdogHitCount = 0
        if stuckKind == "stale-element" or stuckKind == "no-element" then
            XLog.Error(string.format(
                    "[XUiMainSkinRoleAction] 看板动作已停但全屏动作状态未收敛（signBoardId=%s, maskHeld=%s, darkAlpha=%s），执行兜底恢复",
                    tostring(playingElement and playingElement.SignBoardConfig and playingElement.SignBoardConfig.Id),
                    tostring(self._IsBreakMaskHeld),
                    tostring(self._DarkCg and self._DarkCg.alpha)))
            self:_ForceRecoverFromStuckInterrupt()
        else
            self:_ForceRecoverStaticBlackScreen()
        end
        return
    end
    if not self._IsWatchdogReported then
        self._IsWatchdogReported = true
        XLog.Error(string.format("[XUiMainSkinRoleAction] 看门狗命中（%s），WATCHDOG_ENFORCE_RECOVER=false 仅记录不恢复", stuckKind))
    end
end

---兜底恢复：不依赖任何补间回调，直接把状态/Dark/Mask/根 alpha 拉回可见态
function XUiMainSkinRoleAction:_ForceRecoverFromStuckInterrupt()
    XScheduleManagerPro.UnSchedule(self._OnCgStartTimeout, self)
    self._CgBoardSignBoardId = nil
    -- 同 OnEnable：CG 收尾等待标记随状态一并收敛，防 OnCgFinished 早退后永久残留
    self._WaitCgFinished = nil
    -- 单调计数供诊断/用例断言：命中后 _IsWatchdogReported 会被下一轮复位，不看它
    self._WatchdogRecoverCount = (self._WatchdogRecoverCount or 0) + 1
    self.IsInFullScreenCharacterAction = false
    self.SpecialActionConfig = nil
    self._IsSkinHiddenForAction = nil
    self.SpecialActionSignBoardId = nil
    self.IsPlayingSpecialActionOption = false
    self._BreakNeedRestoreUi = nil
    if XLuaUiManager.IsUiLoad("UiFullScreenCharacterActionBreakTip") then
        XLuaUiManager.Close("UiFullScreenCharacterActionBreakTip")
    end
    if XLuaUiManager.IsUiLoad("UiFullScreenSpecialActionTip") then
        XLuaUiManager.Close("UiFullScreenSpecialActionTip")
    end
    self:_SafeStopSignBoard()
    self:_SafeCloseSignBoardContent()
    -- Stop 若在摘元素之前就失败（模型侧异常），这里强制清掉，避免看门狗每轮都命中同一现场
    local player = self:_GetSignBoardPlayState()
    if player and player.PlayerData.PlayingElement ~= nil then
        player.PlayerData.PlayingElement = nil
    end
    self:_SafeResetStand()
    self:_SafeSceneAnimStop()
    self:ForceDarkOff()
    self:_ReleaseBreakMask()
    local node = self.Node
    if node and node.Parent then
        node:GetSystem("ScreenHide"):ForceRestore()
    end
    XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
end

-- ============================================================
-- Dark 遮罩补间（Timeline 曲线路径失效的 Lua 复刻）
-- ============================================================

-- 旧 UiMain 根的 DarkEnable/DarkDisable 曲线路径为 SafeAreaContentPane/Dark，
-- 皮肤拆分后实际层级多一层 UiMainSkinNode，曲线解析不到、播放无表现，故用 Lua 补间复刻（时长对齐 0.42s）。
local DARK_NODE_PATH = "Dark"
local DARK_ANIM_DURATION = 0.42

-- 惰性查找并缓存 Dark 及其组件，补间高频路径避免重复 Find/GetComponent
---取 Dark 的 CanvasGroup（宿主可能已销毁，返回 nil 表示不可用）
function XUiMainSkinRoleAction:_GetDarkCgIfAlive()
    self:_GetDarkParts()
    if self._DarkCg ~= nil and not XTool.UObjIsNil(self._DarkCg) then
        return self._DarkCg
    end
    return nil
end

function XUiMainSkinRoleAction:_GetDarkParts()
    if self.Node == nil or self.Node.Transform == nil then
        return nil
    end
    if self._DarkTrans == nil then
        local dark = self.Node.Transform:Find(DARK_NODE_PATH)
        self._DarkTrans = dark
        if not XTool.UObjIsNil(dark) then
            self._DarkCg = dark:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
            self._DarkImg = dark:GetComponent(typeof(CS.UnityEngine.UI.Image))
        end
    end
    return self._DarkTrans
end

function XUiMainSkinRoleAction:_CancelDarkFade()
    if self._DarkFadeHandler then
        XScheduleManagerPro.UnSchedule(self._DarkFadeHandler, self)
        self._DarkFadeHandler = nil
    end
end

---补间 Dark 遮罩透明度（复刻 DarkEnable(target=1)/DarkDisable(target=0)）
---@param targetAlpha number 目标透明度（1=全遮罩，0=无）
---@param cb function|nil 完成回调
function XUiMainSkinRoleAction:FadeDark(targetAlpha, cb)
    local dark = self:_GetDarkParts()
    if XTool.UObjIsNil(dark) then
        if cb then cb() end
        return
    end

    self:_CancelDarkFade()
    local cg = self._DarkCg
    local img = self._DarkImg
    local hasCg = not XTool.UObjIsNil(cg)
    local hasImg = not XTool.UObjIsNil(img)
    local startCgA = hasCg and cg.alpha or targetAlpha
    local startImgA = hasImg and img.color.a or targetAlpha
    local elapsed = 0
    -- img.color 每次读都会分配新 userdata（实测 43B/帧），缓存首次读出的实例逐帧改 a 再写回
    local imgColor = hasImg and img.color or nil

    local handler = function()
        elapsed = elapsed + UnityTime.deltaTime
        local t = math.min(elapsed / DARK_ANIM_DURATION, 1)
        if hasCg then
            cg.alpha = startCgA + (targetAlpha - startCgA) * t
        end
        if imgColor then
            imgColor.a = startImgA + (targetAlpha - startImgA) * t
            img.color = imgColor
        end
        if t >= 1 then
            self:_CancelDarkFade()
            if cb then cb() end
        end
    end
    self._DarkFadeHandler = handler
    XScheduleManagerPro.ScheduleForever(handler, self, 0, 0)
end

-- ============================================================
-- 看板换模型特效
-- ============================================================

function XUiMainSkinRoleAction:PlayChangeModelEffect()
    -- 防御：热重载会让 OnDisable 注销失配、残留旧实例（SkinNode 已 Release），陈旧回调直接返回
    local parent = self.Node and self.Node.Parent
    if not parent then
        return
    end
    -- 合法空态：UiModel 未加载时无换模型特效节点
    local uiModelGo = parent.UiModelGo
    if XTool.UObjIsNil(uiModelGo) then
        return
    end
    self.ChangeActionEffect = uiModelGo.transform:FindTransform("ChangeActionEffect")
    if not self.ChangeActionEffect or XTool.UObjIsNil(self.ChangeActionEffect) then return end
    self.ChangeActionEffect.gameObject:SetActiveEx(false)
    self.ChangeActionEffect.gameObject:SetActiveEx(true)
end

-- ============================================================
-- 角色动作三件套（Favorability 契约，方法名不可改）
-- ============================================================

---取宿主界面；SkinNode 已销毁时返回 nil 并报错（监听未随生命周期注销的现场）
---@return XLuaUi|nil
function XUiMainSkinRoleAction:_GetHostUiOrLog()
    local node = self.Node
    if not node or not node.Parent then
        XLog.Error("[XUiMainSkinRoleAction] 已销毁的 RoleAction 仍收到角色动作事件，事件监听未随 SkinNode 生命周期注销")
        return nil
    end
    return node.Parent
end

-- IsShowHideUi=True 的看板动作开始播放时通过事件调用
function XUiMainSkinRoleAction:PlayRoleActionUiDisableAnim(signBoardId, stopTime)
    -- stopTime 由事件回调契约注入，函数当前未消费
    local hostUi = self:_GetHostUiOrLog()
    if not hostUi then
        return
    end
    local uiName = hostUi.SignBoardUiName
    if XMVCA.XFavorability:CheckIsUseNoneUiAnim(signBoardId, uiName) then
        return
    end

    -- SpecialTips 中选择喝酒/念诗时主界面已隐藏，不重播隐藏动画
    if self.IsPlayingSpecialActionOption then
        return
    end

    -- 特殊动作（休怠）
    local specialActionConfig = XMVCA.XFavorability:GetSignBoardSpecialActionConfig(signBoardId)
    if specialActionConfig then
        self:_PlaySpecialRoleActionUiDisableAnim(signBoardId, uiName, specialActionConfig)
        return
    end

    -- 常规动作
    self:_StartRoleActionUiDisableAnim(
        signBoardId,
        uiName,
        handler(self, self.PlayRoleActionUiBreakAnim),
        false
    )
end

---@param specialActionConfig XTableSignBoardSpecialAction
function XUiMainSkinRoleAction:_PlaySpecialRoleActionUiDisableAnim(signBoardId, uiName, specialActionConfig)
    self.SpecialActionConfig = specialActionConfig
    self.SpecialActionSignBoardId = signBoardId
    self.IsPlayingSpecialActionOption = false
    self:_StartRoleActionUiDisableAnim(
        signBoardId,
        uiName,
        handler(self, self._PlaySpecialRoleActionUiBreakAnim),
        true
    )
end

function XUiMainSkinRoleAction:_StartRoleActionUiDisableAnim(signBoardId, uiName, breakCallback, isSpecialAction)
    self.IsInFullScreenCharacterAction = true
    self._WatchdogArmedByAction = true

    if isSpecialAction then
        XLuaUiManager.OpenWithCloseCallback("UiFullScreenCharacterActionBreakTip", breakCallback, true)
    else
        XLuaUiManager.OpenWithCloseCallback("UiFullScreenCharacterActionBreakTip", breakCallback)
    end

    local isLamiya = XMVCA.XFavorability:CheckCurSceneAnimIsGachaLamiya()
    local isNormal = XMVCA.XFavorability:CheckIsUseNormalUiAnim(signBoardId, uiName)
    if not isLamiya and not isNormal then
        return
    end

    -- CG 行不跑整屏隐藏（PanelVideo 在皮肤根下，根 alpha 会把视频一起淡掉）；
    -- 其面板让位改由镜头 prefab 自带的 UiDisable 承担，皮肤这层只关特效开关
    local isCgBoard = XTool.IsNumberValidEx(XMVCA.XFavorability:CheckCGBoardAct(signBoardId))
    local isSkinHidden = isNormal and not isCgBoard
    -- 记录本次动作是否真的做了整屏隐藏：打断时据此决定是否需要 Dark 全黑过渡
    self._IsSkinHiddenForAction = isSkinHidden
    if isSkinHidden then
        self.Node:GetSystem("ScreenHide"):Hide()
    end

    XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BEGIN)

    -- 须在 Hide 之后播：Hide 会暂停全部在播 director（先播会被一并暂停）
    if isLamiya then
        self.Node:PlayAnimation("UiDisableLamiya")
    end
    if isNormal then
        if isCgBoard then
            -- CG 行没人暂停其它 Hold 末帧 Timeline，它们每帧会把面板 alpha 写回 1 盖掉 UiDisable
            self.Node:GetSystem("ScreenHide"):PrepareCgBoardHide()
            XScheduleManagerPro.UnSchedule(self._OnCgStartTimeout, self)
            XScheduleManagerPro.ScheduleOnce(self._OnCgStartTimeout, self, CG_BOARD_START_TIMEOUT_MS)
            self._CgBoardSignBoardId = signBoardId
        end
        self.Node:PlayAnimation("UiDisable")
        if isCgBoard then
            -- 播完再收一次，把隐藏态冻结住（防后续 Hold 曲线写回 1）
            XScheduleManagerPro.ScheduleOnce(self._OnCgBoardHideSettle, self, CG_BOARD_HIDE_SETTLE_DELAY_MS)
        end
    end
end

---CG 行 UiDisable 播完后的收口：冻结隐藏态
function XUiMainSkinRoleAction:_OnCgBoardHideSettle()
    if not self.Node or not self.Node.Parent or not self.IsInFullScreenCharacterAction then
        return
    end
    self.Node:GetSystem("ScreenHide"):PrepareCgBoardHide()
end

-- 看板动作停止调用，通过事件调用
function XUiMainSkinRoleAction:PlayRoleActionUiEnableAnim(signBoardId)
    -- 特殊动作（休怠）
    if self.SpecialActionConfig then
        self:_PlaySpecialRoleActionUiEnableAnim(signBoardId)
        return
    end

    -- 常规动作
    self:_RestoreRoleActionUi(signBoardId, XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_END)
end

function XUiMainSkinRoleAction:_PlaySpecialRoleActionUiEnableAnim(signBoardId)
    -- 第一阶段休怠结束：Normal/Self 都不播 Enable 动画，透明态直接显示 SpecialTip
    if not self.IsPlayingSpecialActionOption then
        XLuaUiManager.Open(
            "UiFullScreenSpecialActionTip",
            self.SpecialActionConfig,
            handler(self, self.PlaySpecialActionOption)
        )
        return
    end
    -- 第二阶段喝酒/念诗后结束
    self:_ClearSpecialRoleActionState()
    self:_RestoreRoleActionUi(signBoardId, XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_END)
end

function XUiMainSkinRoleAction:_ClearSpecialRoleActionState()
    self.SpecialActionConfig = nil
    self._IsSkinHiddenForAction = nil
    self.SpecialActionSignBoardId = nil
    self.IsPlayingSpecialActionOption = false
end

---HUD 隐藏属于流程预期的等待态（ScreenHide 看门狗兜底恢复的豁免判据）：
---休怠特殊动作第一阶段自然结束后的 SpecialTip 选项等待、CG 行起播/自然结束后等 CG 收尾，
---这些窗口动作已停（IsSignBoardActionPlaying=false）但隐藏必须持续到对应流程收尾。
function XUiMainSkinRoleAction:IsHiddenUiFlowExpected()
    if self.SpecialActionConfig and not self.IsPlayingSpecialActionOption then
        return true
    end
    return self._CgBoardSignBoardId ~= nil or self._WaitCgFinished == true
end

---从 PlayRoleActionUiEnableAnim 抽离的原因：SpecialTips 阶段点 close 时处于 loop 的 stand2，
---Stop 动作触发不到 Ui 还原事件，需要手动走这里的还原逻辑
---@param signBoardId number
---@param completedEventId number
function XUiMainSkinRoleAction:_RestoreRoleActionUi(signBoardId, completedEventId)
    XScheduleManagerPro.UnSchedule(self._OnCgStartTimeout, self)
    self._CgBoardSignBoardId = nil
    -- 与 _CgBoardSignBoardId 同段置位的 CG 等待对（OnCgFinished 早退后二者必然同时残留），同批清
    self._WaitCgFinished = nil
    self.IsInFullScreenCharacterAction = false
    self._IsSkinHiddenForAction = nil
    -- 台词条只在 PlayUi:OnStop 里关：自然结束走 StopActionAnim/StopSpecialActionOnFinish、
    -- CG 自然结束走 PlayStopPerform，这些路都不经过 OnStop，部分动画结束时台词条会留在屏上
    self:_SafeCloseSignBoardContent()
    if XLuaUiManager.IsUiLoad("UiFullScreenCharacterActionBreakTip") then
        XLuaUiManager.Close("UiFullScreenCharacterActionBreakTip")
    end

    local hostUi = self:_GetHostUiOrLog()
    if not hostUi then
        return
    end
    local uiName = hostUi.SignBoardUiName
    local isLamiya = XMVCA.XFavorability:CheckCurSceneAnimIsGachaLamiya()
    local isNormal = XMVCA.XFavorability:CheckIsUseNormalUiAnim(signBoardId, uiName)
    if not isLamiya and not isNormal then
        -- 不做 UI 动画恢复的行（含部分 CG 行）：无需补间，但隐藏期间挂起的主界面动画必须接续，否则永久停住
        self.Node:GetSystem("ScreenHide"):ResumeSuspendedTimelines()
        self.Node:GetSystem("ScreenHide"):DisarmHiddenWatchdog()
        return
    end

    -- Lamiya 与 Normal 判定独立（旧版双 if 双命中），不能让 Lamiya 抢占分支，否则根 alpha 永久卡 0
    local isCgBoard = XTool.IsNumberValidEx(XMVCA.XFavorability:CheckCGBoardAct(signBoardId))
    if isCgBoard then
        -- CG 行未做整屏隐藏，无需 Restore；皮肤这层 UiEnable 与 Disable 侧配对
        if isNormal then
            self.Node:PlayAnimation("UiEnable")
        end
        -- CG 行走不到 ScreenHide:Restore，补一次接续，避免主界面循环动画在看板4 播完后停住
        self.Node:GetSystem("ScreenHide"):ResumeSuspendedTimelines()
        self.Node:GetSystem("ScreenHide"):DisarmHiddenWatchdog()
        XEventManager.DispatchEvent(completedEventId)
    else
        self.Node:GetSystem("ScreenHide"):Restore(function()
            XEventManager.DispatchEvent(completedEventId)
        end)
    end

    -- 面板渐显须在 Restore 之后（Restore 先 pause 在播 director）
    if isLamiya then
        self.Node:PlayAnimation("UiEnableLamiya")
    end
    if isNormal and not isCgBoard then
        self.Node:PlayAnimation("UiEnable")
    end
end

---@param actionId number
function XUiMainSkinRoleAction:PlaySpecialActionOption(actionId)
    -- 健壮性判断：防播放异常导致 IsPlayingSpecialActionOption 恒 True
    if not self.SpecialActionConfig or not XTool.IsNumberValid(actionId) then
        return
    end

    local actionConfig = XMVCA.XFavorability:GetSignBoardConfigById(actionId)
    if not actionConfig then
        return
    end

    if not XMVCA.XFavorability:CheckCharacterActionUnlockBySignBoardActionId(actionId) then
        return
    end

    self.IsPlayingSpecialActionOption = true
    self.Node.Other:PlaySpecialSignBoardAction(actionId)
end

-- 常规动画通过 BreakTip 关闭即 stop，状态机会跳到下个动作（基本是 Idle）；
-- 特殊动画（休怠/stand2）下个动作不是 Idle，需要手动切回默认待机
function XUiMainSkinRoleAction:_ResetRoleToDefaultStand()
    local roleModel = self.Node.Other:GetRoleModel()
    if not roleModel then
        return
    end

    roleModel:PlayDefaultStandAnima()
end

---@param needRestoreUi boolean
function XUiMainSkinRoleAction:_CompleteSpecialRoleActionBreak(needRestoreUi)
    local signBoardId = self.SpecialActionSignBoardId
    self.SpecialActionSignBoardId = nil

    if needRestoreUi and XTool.IsNumberValid(signBoardId) then
        self:_RestoreRoleActionUi(signBoardId, XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
        return
    end

    XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
end

-- 常规动作下点击 BreakTip 的关闭按钮；动作自然结束也走这条路径
function XUiMainSkinRoleAction:PlayRoleActionUiBreakAnim()
    if not self.IsInFullScreenCharacterAction then
        return
    end
    if self.Node.CG:IsCGPlaying() then
        if not self.Node.Other:IsSignBoardActionPlaying() then
            -- 自然结束：等 CG 播完回调（OnCgFinished）收尾，不再空等到行 Duration
            self._WaitCgFinished = true
            return
        end
        -- 玩家主动打断：立即停 CG
        self.Node.Other:ForceStopAnim()
        self.Node.CG:StopCG(false, handler(self, self._OnCgStopForRoleActionBreak))
        return
    end
    -- 该行没有真正整屏隐藏（既非 Lamiya 也非 Normal 等），打断时不需要 Dark 全黑过渡，直接收尾
    if self._IsSkinHiddenForAction == false then
        self:_SafeStopSignBoard()
        self:_SafeCloseSignBoardContent()
        XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
        return
    end
    -- 自然到点：BreakTip 跟随 UIANIM_END 自动关闭会回调到这里，Stop 已先 SetStatus(IDLE) 再派 END，
    -- 正常播完不需要 Dark 全黑过渡（UI 恢复由 PlayRoleActionUiEnableAnim 走 Restore）；玩家点击打断时仍是 PLAYING
    if not self.Node.Other:IsSignBoardActionPlaying() then
        return
    end
    self:_HoldBreakMask()
    self:FadeDark(1, handler(self, self._OnDarkEnableForRoleActionBreak))
end

---CG 播完/被停（XUiPanelCharacterCG:OnCGStop 回调）：立刻收尾全屏动作态。
---原先自然结束只广播、等行 Duration 到点，视频比 Duration 短时 UI 会被多锁一段；幂等，打断路径重复调用无副作用。
function XUiMainSkinRoleAction:OnCgFinished()
    if not self.IsInFullScreenCharacterAction then
        return
    end
    local signBoardId = self._CgBoardSignBoardId
    self._CgBoardSignBoardId = nil
    self._WaitCgFinished = nil
    XScheduleManagerPro.UnSchedule(self._OnCgStartTimeout, self)
    -- 停动作可能已无播放元素（Duration 已到点），不依赖 Other:Stop 派发 UIANIM_END，这里兜底再走一次恢复
    self:_SafeStopSignBoard()
    self:_SafeCloseSignBoardContent()
    if not self.IsInFullScreenCharacterAction then
        return
    end
    if signBoardId then
        self:_RestoreRoleActionUi(signBoardId, XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_END)
    else
        self:_ForceRecoverFromStuckInterrupt()
    end
end
---CG 行超时仍未起播：按失败收尾（关黑模板 + 复位 CG 状态 + 停动作广播）
function XUiMainSkinRoleAction:_OnCgStartTimeout()
    if not self.IsInFullScreenCharacterAction then
        return
    end
    local cg = self.Node and self.Node.CG
    if cg and cg:IsCGPlaying() then
        return
    end
    XLog.Error("[XUiMainSkinRoleAction] CG 行起播超时，执行兜底收尾")
    if cg then
        pcall(function() cg:HideCG() end)
    end
    self:OnCgFinished()
end

---CG 停机回调：停动作并广播打断结束
function XUiMainSkinRoleAction:_OnCgStopForRoleActionBreak()
    self:_SafeStopSignBoard()
    self:_SafeCloseSignBoardContent()
    XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
end

---Dark 全遮罩完成：释放 Mask → 停动作 → 再淡出
function XUiMainSkinRoleAction:_OnDarkEnableForRoleActionBreak()
    self:_ReleaseBreakMask()
    self:_SafeStopSignBoard()
    self:_SafeCloseSignBoardContent()
    self:_HoldBreakMask()
    self:FadeDark(0, handler(self, self._OnDarkDisableForRoleActionBreak))
end

function XUiMainSkinRoleAction:_OnDarkDisableForRoleActionBreak()
    self:_ReleaseBreakMask()
    XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
end

---特殊动作（休怠）打断后 CG 停机回调：还原镜头/角色并完成收尾
function XUiMainSkinRoleAction:_OnSpecialCgStopForBreak()
    local needRestoreUi = self._BreakNeedRestoreUi
    self._BreakNeedRestoreUi = nil
    if needRestoreUi then
        self:_SafeSceneAnimStop()
    end
    self:_SafeStopSignBoard()
    self:_SafeCloseSignBoardContent()
    self:_SafeResetStand()
    self:_CompleteSpecialRoleActionBreak(needRestoreUi)
end

-- 特殊动作（休怠，含结束后的 Stand2）下点击 BreakTip 的关闭按钮
function XUiMainSkinRoleAction:_PlaySpecialRoleActionUiBreakAnim()
    -- SpecialTip 阶段休怠已自然结束，Other:Stop() 不会再触发 Ui 恢复，需在本流程手动恢复
    local needRestoreUi = XLuaUiManager.IsUiLoad("UiFullScreenSpecialActionTip")
    self.SpecialActionConfig = nil
    self._IsSkinHiddenForAction = nil
    self.IsPlayingSpecialActionOption = false
    if needRestoreUi then
        XLuaUiManager.Close("UiFullScreenSpecialActionTip")
    end

    if not self.IsInFullScreenCharacterAction then
        return
    end

    -- 补间/StopCG 回调都无参，需跨帧传递的标记统一走实例字段（不写匿名闭包捕获）
    self._BreakNeedRestoreUi = needRestoreUi
    if self.Node.CG:IsCGPlaying() then
        self.Node.Other:ForceStopAnim()
        self.Node.CG:StopCG(false, handler(self, self._OnSpecialCgStopForBreak))
        return
    end

    self:_HoldBreakMask()
    self:FadeDark(1, handler(self, self._OnSpecialDarkEnableForBreak))
end

---特殊动作打断：Dark 全遮罩完成 → 释放 Mask、恢复镜头/角色 → 按需并行 Ui 恢复
function XUiMainSkinRoleAction:_OnSpecialDarkEnableForBreak()
    local needRestoreUi = self._BreakNeedRestoreUi
    self._BreakNeedRestoreUi = nil
    self:_ReleaseBreakMask()
    if needRestoreUi then
        -- SpecialTip 阶段 Break：stop 认为 stand2 不会有这个操作，需手动重置镜头位置
        self:_SafeSceneAnimStop()
    end
    self:_SafeStopSignBoard()
    self:_SafeCloseSignBoardContent()
    self:_SafeResetStand()

    -- Ui 恢复与 FadeDark(0) 并行，避免等淡出完成后才恢复导致关闭速度偏慢
    if needRestoreUi then
        self:FadeDark(0)
        self:_CompleteSpecialRoleActionBreak(true)
        return
    end

    self:_HoldBreakMask()
    self:FadeDark(0, handler(self, self._OnSpecialDarkDisableForBreak))
end

function XUiMainSkinRoleAction:_OnSpecialDarkDisableForBreak()
    self:_ReleaseBreakMask()
    self:_CompleteSpecialRoleActionBreak(false)
end

return XUiMainSkinRoleAction
