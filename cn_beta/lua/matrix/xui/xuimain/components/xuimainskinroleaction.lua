-- XUiMainSkinRoleAction：主界面角色表现编排 System（纯 XClass，无 GO）。
-- 职责：Favorability 角色动作三件套（PlayRoleActionUiDisableAnim/EnableAnim/BreakAnim，方法名即契约不可改）的
-- 触发决策与打断表现（Dark 遮罩补间 + Break Mask 所有权）、看板换模型特效（EVENT_MAINUI_CHANGE_MODEL 订阅）；
-- 整屏隐藏/恢复执行由 ScreenHide 系统承接（本系统只做决策），动画播放经 Node:PlayAnimation；
-- UiDisable/UiEnable 两条 Timeline 的 m_IsActive 轨道负责特效开关节点的显隐（根 alpha 补间盖不住粒子），与 ScreenHide 并存。
-- 契约经 XMVCA.XFavorability:AddRoleActionUiAnimListener(本系统) 注册（SkinNode:OnEnable 换绑指向本系统）。
-- 迁自 XUiMainSkinAnim（原 6 职责杂烩拆分，Anim 收敛为纯 UI 动画播报）。
-- 经 self.Node 反向引用 SkinNode；Other / CG 面板经 Node 取，RootUi 数据如 UiModelGo/Name 经 Node.Parent 取。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")

local UnityTime = CS.UnityEngine.Time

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
    -- 补间销毁时回调链被丢弃，Mask 须按持有标记兜底释放（详见 _HoldBreakMask 注释），否则全局 Mask 卡开最长 40s（XNormalMask 保底定时器）并阻断输入
    self:_CancelDarkFade()
    self:_ReleaseBreakMask()
end

-- ============================================================
-- 打断动画 Mask 所有权（防销毁时序泄漏）
-- ============================================================

-- PlayRoleActionUiBreakAnim 的补间回调链持有全局 Mask（无 key 计数式 SetMask(true/false)）。
-- 补间中途组件被销毁（换肤 ReloadSkinNode / 关闭界面均走 OnDestroyUi→OnDestroy）时回调被丢弃，
-- 回调里的 SetMask(false) 不会执行、Mask 保持开启；故开关统一经持有标记走 _HoldBreakMask/_ReleaseBreakMask，
-- OnDestroy 按标记兜底释放。销毁时只释放资源、不执行业务回调（回调会重开 Mask/重启补间/触碰垂死的 Other 系统）。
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

-- UiMainDarkEnable/UiMainDarkDisable 两条 Timeline 的录制曲线路径为 SafeAreaContentPane/Dark（旧 UiMain 根层级），
-- 皮肤 prefab 拆分后实际层级为 SafeAreaContentPane/UiMainSkinNode/Dark，曲线无法解析、播放静默无表现（遮罩不变）；
-- 此处以 Lua 补间直接驱动 Dark 的 CanvasGroup.alpha 与 Image.color.a 复刻两条 Timeline 的表现（时长对齐 0.42s），
-- 美术重录 Timeline（轨道绑皮肤根、曲线路径改 Dark）后可回退 PlayAnimationWithMask 写法。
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

-- 取消进行中的 Dark 补间（同遮罩重入只保留最新一次）
function XUiMainSkinRoleAction:_CancelDarkFade()
    if self._DarkFadeHandler then
        XScheduleManagerPro.UnSchedule(self._DarkFadeHandler, self)
        self._DarkFadeHandler = nil
    end
end

---补间 Dark 遮罩透明度（复刻 DarkEnable(target=1)/DarkDisable(target=0) 的 Timeline 表现）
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
    -- Image 颜色补间零分配：img.color 每次属性读分配新 Color userdata（实测 43B/帧），
    -- 缓存首次读出的实例（struct 值拷贝语义，独立于 UI 当前值），逐帧改 a 写回
    local imgColor = hasImg and img.color or nil

    local handler = function()
        elapsed = elapsed + UnityTime.deltaTime
        local t = math.min(elapsed / DARK_ANIM_DURATION, 1)
        -- 同步驱动 CanvasGroup.alpha 与 Image 颜色 alpha（对齐原 Timeline 两条曲线）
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
    -- 防御：热重载替换类方法函数地址会使 OnDisable 注销失配，残留旧实例监听（SkinNode 已 Release，Parent 为 nil）；
    -- 陈旧回调直接返回，避免空引用中断 EVENT_MAINUI_CHANGE_MODEL 整条分发链（生产无热重载，不存在此残留）
    local parent = self.Node and self.Node.Parent
    if not parent then
        return
    end
    -- 合法空态：UiModel 不存在/未加载时无换模型特效节点，跳过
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

-- IsShowHideUi=True的看板动作正式开始播放时，通过事件调用的（好感界面的交互也是监听了这个事件）
function XUiMainSkinRoleAction:PlayRoleActionUiDisableAnim(signBoardId, stopTime)
    -- stopTime 由事件回调契约注入，函数当前未消费
    local uiName = self.Node.Parent.SignBoardUiName
    if XMVCA.XFavorability:CheckIsUseNoneUiAnim(signBoardId, uiName) then
        return
    end

    -- SpecialTips中选择喝酒/念诗时，主界面已经处于隐藏状态，不重复播放隐藏动画
    if self.IsPlayingSpecialActionOption then
        return
    end

	--播放特殊动作时（目前只指休怠动作）
    local specialActionConfig = XMVCA.XFavorability:GetSignBoardSpecialActionConfig(signBoardId)
    if specialActionConfig then
        self:_PlaySpecialRoleActionUiDisableAnim(signBoardId, uiName, specialActionConfig)
        return
    end

	--播放常规动作时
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

    -- 同播 CG 的配置跳过隐藏：CG 在 PanelVideo 原地播放且黑模板已接管整屏，整屏隐藏反而会遮住视频。
    -- Lamiya 行沿旧版双 if 语义（Lamiya/Normal 判定独立、双命中），根隐藏与 Lamiya 面板动画并存
    local isSkinHidden = isNormal and not XTool.IsNumberValidEx(XMVCA.XFavorability:CheckCGBoardAct(signBoardId))
    if isSkinHidden then
        -- 整屏隐藏归 ScreenHide 补间（UiDisable Timeline 只录 7 个特效开关 + 2 条装饰，背景/签名板/PanelVideo 不在轨道内，详见其注释）
        self.Node:GetSystem("ScreenHide"):Hide()
    end

    XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BEGIN)

    -- 须在 Hide 之后加播：Hide 内 _PausePlayingTimelines 会暂停全部在播 director，先播会被一并暂停
    -- （实测 director time 恒 0）；Timeline 只录面板渐隐/特效开关（无根 alpha 曲线），与根补间写不同属性不冲突
    if isLamiya then
        self.Node:PlayAnimation("UiDisableLamiya")
    end
    -- UiDisable 的 7 条特效开关是 m_IsActive 录制曲线（含 BtnFight/PanelBtnFightEffect 等粒子），根 CanvasGroup 补间盖不住粒子，须照旧由 Timeline 关
    if isSkinHidden then
        self.Node:PlayAnimation("UiDisable")
    end
end

-- 看板动作停止调用，通过事件调用
function XUiMainSkinRoleAction:PlayRoleActionUiEnableAnim(signBoardId)
    -- 播放特殊动作结束时（目前只指休怠动作）
    if self.SpecialActionConfig then
        self:_PlaySpecialRoleActionUiEnableAnim(signBoardId)
        return
    end

    -- 播放常规动作结束时
    self:_RestoreRoleActionUi(signBoardId, XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_END)
end

function XUiMainSkinRoleAction:_PlaySpecialRoleActionUiEnableAnim(signBoardId)
    -- 第一阶段休怠结束后显示SpecialTip，用于选择喝酒/念诗
	-- 不管是通过Normal形式还是Self的形式这里都不应该播放Enable的动画，Ui透明状态下显示SpecialTip即可
	-- 这里做的是Normal的处理，Self的处理在SignboardPlayer中做了
    if not self.IsPlayingSpecialActionOption then
        XLuaUiManager.Open(
            "UiFullScreenSpecialActionTip",
            self.SpecialActionConfig,
            handler(self, self.PlaySpecialActionOption)
        )
        return
    end
	-- 第二阶段播放喝酒/念诗后结束
    self:_ClearSpecialRoleActionState()
    self:_RestoreRoleActionUi(signBoardId, XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_END)
end

function XUiMainSkinRoleAction:_ClearSpecialRoleActionState()
    self.SpecialActionConfig = nil
    self.SpecialActionSignBoardId = nil
    self.IsPlayingSpecialActionOption = false
end

---@param signBoardId number
---@param completedEventId number
---_RestoreRoleActionUi从PlayRoleActionUiEnableAnim抽离了出来，是为了在SpecialTips阶段点close能够
---在stand2状态下关闭tips并还原Ui，这个阶段Stop动作是没法触发Ui还原事件（loop的stand2，会无效），所以需要手动调_RestoreRoleActionUi里的逻辑（比如self.Node:PlayAnimation("UiEnable")）
function XUiMainSkinRoleAction:_RestoreRoleActionUi(signBoardId, completedEventId)
    self.IsInFullScreenCharacterAction = false
    if XLuaUiManager.IsUiLoad("UiFullScreenCharacterActionBreakTip") then
        XLuaUiManager.Close("UiFullScreenCharacterActionBreakTip")
    end

    local uiName = self.Node.Parent.SignBoardUiName
    local isLamiya = XMVCA.XFavorability:CheckCurSceneAnimIsGachaLamiya()
    local isNormal = XMVCA.XFavorability:CheckIsUseNormalUiAnim(signBoardId, uiName)
    if not isLamiya and not isNormal then
        return
    end

    -- 恢复决策与 Normal 对称：Lamiya 行的根隐藏由 Disable 侧完成（旧版双 if 双命中），
    -- 原 elseif 让 Lamiya 抢占分支令 ScreenHide:Restore 不执行，根 alpha 永久卡 0 黑屏
    local isCgBoard = XTool.IsNumberValidEx(XMVCA.XFavorability:CheckCGBoardAct(signBoardId))
    if isCgBoard then
        -- CG 配置未整屏隐藏，无需恢复，直接收尾
        XEventManager.DispatchEvent(completedEventId)
    else
        -- 恢复期输入封锁与 Mask 兜底释放由 ScreenHide 系统持有（防补间销毁丢回调卡全局 Mask，详见其注释）
        self.Node:GetSystem("ScreenHide"):Restore(function()
            XEventManager.DispatchEvent(completedEventId)
        end)
    end

    -- 面板渐显在 Restore 之后加播（Restore 先 pause 在播 director）；无根 alpha 曲线，与根补间不冲突
    if isLamiya then
        self.Node:PlayAnimation("UiEnableLamiya")
    end
    -- UiEnable 把 Disable 侧关掉的 7 个特效开关恢复（m_IsActive 轨道）；判定与 Disable 侧严格配对（谁关谁开），不被 Lamiya 抢占
    if isNormal and not isCgBoard then
        self.Node:PlayAnimation("UiEnable")
    end
end

---@param actionId number
function XUiMainSkinRoleAction:PlaySpecialActionOption(actionId)
    -- 这里做健壮性判断是为了防止播放动画出现问题导致IsPlayingSpecialActionOption恒为True的情况发生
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

-- 常规的动画通过BreakTip关闭，是直接stop，从而跳转到状态机指向的下一个动作（这里基本上都是跳到Idle）
-- 但特殊动画这里，休怠以及stand2待机在状态机指向的下个动作不是Idle，因此需要手动切换一下动作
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

-- 常规动作下点击BreakTip的关闭按钮
function XUiMainSkinRoleAction:PlayRoleActionUiBreakAnim()
    if not self.IsInFullScreenCharacterAction then
        return
    end
    if self.Node.CG:IsCGPlaying() then
        self.Node.Other:ForceStopAnim()
        self.Node.CG:StopCG(false, function()
            self.Node.Other:Stop()
            XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
        end)
    else
        -- DarkEnable/DarkDisable Timeline 曲线路径失效（详见 FadeDark 注释），改用 Lua 补间复刻；Mask 经所有权标记开关，销毁兜底释放（详见 _HoldBreakMask 注释）
        self:_HoldBreakMask()
        self:FadeDark(1, function()
            self:_ReleaseBreakMask()
            self.Node.Other:Stop()
            self:_HoldBreakMask()
            self:FadeDark(0, function()
                self:_ReleaseBreakMask()
                XEventManager.DispatchEvent(XEventId.EVENT_MAIN_SCENE_ANIM_PLAY_BREAK)
            end)
        end)
    end
end

-- 特殊动作（这里只指休怠动作，包括休怠结束后的Stand2动作）下点击BreakTip的关闭按钮
function XUiMainSkinRoleAction:_PlaySpecialRoleActionUiBreakAnim()
    -- SpecialTip阶段休怠已经自然结束，Other:Stop()不会再触发Ui恢复，需要在本流程手动恢复
    local needRestoreUi = XLuaUiManager.IsUiLoad("UiFullScreenSpecialActionTip")
    self.SpecialActionConfig = nil
    self.IsPlayingSpecialActionOption = false
    if needRestoreUi then
        XLuaUiManager.Close("UiFullScreenSpecialActionTip")
    end

    if not self.IsInFullScreenCharacterAction then
        return
    end

    if self.Node.CG:IsCGPlaying() then
        self.Node.Other:ForceStopAnim()
        self.Node.CG:StopCG(false, function()
            if needRestoreUi then
                XMVCA.XFavorability:SceneAnimStop()
            end
            self.Node.Other:Stop()
            self:_ResetRoleToDefaultStand()
            self:_CompleteSpecialRoleActionBreak(needRestoreUi)
        end)
        return
    end

    self:_HoldBreakMask()
    self:FadeDark(1, function()
        self:_ReleaseBreakMask()
        if needRestoreUi then
			-- SpecialTip阶段Break，需要手动重置镜头的位置，因为stop以为stand2不会有这个操作了
            XMVCA.XFavorability:SceneAnimStop()
        end
        self.Node.Other:Stop()
        self:_ResetRoleToDefaultStand()

        -- SpecialTip阶段的Ui恢复与FadeDark(0)并行，避免等待淡出完成后才开始恢复导致关闭速度偏慢
        if needRestoreUi then
            self:FadeDark(0)
            self:_CompleteSpecialRoleActionBreak(true)
            return
        end

        self:_HoldBreakMask()
        self:FadeDark(0, function()
            self:_ReleaseBreakMask()
            self:_CompleteSpecialRoleActionBreak(false)
        end)
    end)
end

return XUiMainSkinRoleAction
