-- XUiMainSkinRoleAction：主界面角色表现编排 System（纯 XClass，无 GO）。
-- 职责：Favorability 三件套契约（PlayRoleActionUiDisableAnim/EnableAnim/BreakAnim，方法名不可改）的触发决策，
-- 以及打断表现（Dark 补间 + Break Mask 所有权）、看板换模型特效；整屏隐藏/恢复执行归 ScreenHide 系统。
-- 经 self.Node 反向引用 SkinNode；RootUi 数据如 UiModelGo 经 Node.Parent 取。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")

local UnityTime = CS.UnityEngine.Time

-- CG 行 UiDisable（0.42s）播完后收口的延迟：留一帧余量再冻结隐藏态
local CG_BOARD_HIDE_SETTLE_DELAY_MS = 500

local XUiMainSkinRoleAction = XClass(XUiMainSkinSystem, "XUiMainSkinRoleAction")

-- ============================================================
-- 生命周期（由 SkinNode:OnEnable/OnDisable/OnDestroy 转发；自管事件订阅）
-- ============================================================

function XUiMainSkinRoleAction:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_CHANGE_MODEL, self.PlayChangeModelEffect, self)
end

function XUiMainSkinRoleAction:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_CHANGE_MODEL, self.PlayChangeModelEffect, self)
    self:_CancelDarkFade()
    self:_ReleaseBreakMask()
end

function XUiMainSkinRoleAction:OnDestroy()
    -- 补间回调链被丢弃时 Mask 会卡开（最长 40s 并阻断输入），按持有标记兜底释放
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
-- Dark 遮罩补间（Timeline 曲线路径失效的 Lua 复刻）
-- ============================================================

-- 旧 UiMain 根的 DarkEnable/DarkDisable 曲线路径为 SafeAreaContentPane/Dark，
-- 皮肤拆分后实际层级多一层 UiMainSkinNode，曲线解析不到、播放无表现，故用 Lua 补间复刻（时长对齐 0.42s）。
local DARK_NODE_PATH = "Dark"
local DARK_ANIM_DURATION = 0.42

-- 惰性查找并缓存 Dark 及其组件，补间高频路径避免重复 Find/GetComponent
function XUiMainSkinRoleAction:_GetDarkParts()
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
    self.SpecialActionSignBoardId = nil
    self.IsPlayingSpecialActionOption = false
end

---从 PlayRoleActionUiEnableAnim 抽离的原因：SpecialTips 阶段点 close 时处于 loop 的 stand2，
---Stop 动作触发不到 Ui 还原事件，需要手动走这里的还原逻辑
---@param signBoardId number
---@param completedEventId number
function XUiMainSkinRoleAction:_RestoreRoleActionUi(signBoardId, completedEventId)
    self.IsInFullScreenCharacterAction = false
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
        return
    end

    -- Lamiya 与 Normal 判定独立（旧版双 if 双命中），不能让 Lamiya 抢占分支，否则根 alpha 永久卡 0
    local isCgBoard = XTool.IsNumberValidEx(XMVCA.XFavorability:CheckCGBoardAct(signBoardId))
    if isCgBoard then
        -- CG 行未做整屏隐藏，无需 Restore；皮肤这层 UiEnable 与 Disable 侧配对
        if isNormal then
            self.Node:PlayAnimation("UiEnable")
        end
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
            -- 自然结束：让视频播完（PLAYEND → OnCGStop → PlayStopPerform 收尾），此处只广播
            XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
            return
        end
        -- 玩家主动打断：立即停 CG
        self.Node.Other:ForceStopAnim()
        self.Node.CG:StopCG(false, handler(self, self._OnCgStopForRoleActionBreak))
        return
    end
    self:_HoldBreakMask()
    self:FadeDark(1, handler(self, self._OnDarkEnableForRoleActionBreak))
end

---CG 停机回调：停动作并广播打断结束
function XUiMainSkinRoleAction:_OnCgStopForRoleActionBreak()
    self.Node.Other:Stop()
    XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
end

---Dark 全遮罩完成：释放 Mask → 停动作 → 再淡出
function XUiMainSkinRoleAction:_OnDarkEnableForRoleActionBreak()
    self:_ReleaseBreakMask()
    self.Node.Other:Stop()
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
        XMVCA.XFavorability:SceneAnimStop()
    end
    self.Node.Other:Stop()
    self:_ResetRoleToDefaultStand()
    self:_CompleteSpecialRoleActionBreak(needRestoreUi)
end

-- 特殊动作（休怠，含结束后的 Stand2）下点击 BreakTip 的关闭按钮
function XUiMainSkinRoleAction:_PlaySpecialRoleActionUiBreakAnim()
    -- SpecialTip 阶段休怠已自然结束，Other:Stop() 不会再触发 Ui 恢复，需在本流程手动恢复
    local needRestoreUi = XLuaUiManager.IsUiLoad("UiFullScreenSpecialActionTip")
    self.SpecialActionConfig = nil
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
        XMVCA.XFavorability:SceneAnimStop()
    end
    self.Node.Other:Stop()
    self:_ResetRoleToDefaultStand()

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
