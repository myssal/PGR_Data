-- XUiMainSkinAnim：主界面皮肤 UI 动画播报 System（纯 XClass，无 GO）。
-- 职责（纯 UI 动画播报，同质内聚）：聊天进出动画、菜单切换动画（MenuState 编排后调本系统播放）、
-- 装备引导入口动画、签名板开关；角色表现编排（Favorability 角色动作三件套/Dark 补间打断表现/看板换模型特效）
-- 已拆至 RoleAction 系统。
-- 经 self.Node 反向引用 SkinNode（动画一律经 Node:PlayAnimation 在皮肤根 Animation 节点查找播放；
-- Other / RightMid 面板经 Node 取）。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")
local XUiMainCamera = require("XUi/XUiMain/Nodes/XUiMainCamera")

local XUiMainSkinAnim = XClass(XUiMainSkinSystem, "XUiMainSkinAnim")

local MenuType = require("XUi/XUiMain/Components/XUiMainMenuType")

-- 公告铃铛动效：Timeline 挂在皮肤根 Animation 下（新版 prefab 才有）。它自带 Loop，是有内容期间常驻的摇铃
local NoticeBellAnimation = "BtnNoticeBellRelling"

-- ============================================================
-- 签名板 / 聊天 / 装备引导
-- ============================================================

function XUiMainSkinAnim:SetSignPanelEnable(enable)
    self.Node.Other:SetSignBoardEnable(enable)
end

function XUiMainSkinAnim:PlayMainChatOut()
    self:SetSignPanelEnable(true)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CAMERA_CHANGE, XUiMainCamera.CameraIndex.Main)
    self.Node:PlayAnimation("AnimChatIn")
end

function XUiMainSkinAnim:PlayMainChatIn()
    self:SetSignPanelEnable(false)
    self.Node.Other:Stop()
    self.Node:GetSystem("ScreenHide"):CancelRestoreSettle()
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CAMERA_CHANGE, XUiMainCamera.CameraIndex.MainChatEnter)
    self.Node:PlayAnimation("AnimChatOut")
end

function XUiMainSkinAnim:PlayEquipGuide(isFirst)
    -- 队伍养成推荐入口动画（原 EquipGuideManager 已下线，判定对齐主干 XUiMain:PlayTeamRecommend）
    local hasTeamRecommendTarget = XMVCA.XTeamRecommend:GetFirstServerCharacterTargetId() ~= nil
    if not hasTeamRecommendTarget then
        return
    end
    local anim = isFirst and "EquipGuideEnableLong" or "EquipGuideEnableShort"
    self.Node:PlayAnimation(anim, function()
        self.Node.RightMid:SetBtnEquipGuideState(false)
    end, function()
        self.Node.RightMid:SetBtnEquipGuideState(true)
    end)
end

-- ============================================================
-- 公告铃铛
-- ============================================================

---公告条有内容时循环摇铃（公告条显隐驱动，幂等；旧 prefab 无该 Timeline 时无表现、不报错）
--- 不走 XUiNode:PlayAnimation：XUiPlayTimelineAnimation 按 elapsed 推 Director.time，到 duration 就钉末帧，
--- 传 DirectorWrapMode.Loop 也不会循环；且 extrapolationMode 只在 Director 首次播放时写入，复播不生效
---@param isPlaying boolean
function XUiMainSkinAnim:SetNoticeBellPlaying(isPlaying)
    if not isPlaying then
        self:_StopNoticeBell()
        return
    end
    if self._IsNoticeBellPlaying then
        return
    end
    local director = self:_GetNoticeBellDirector()
    if not director then
        return
    end
    director.extrapolationMode = CS.UnityEngine.Playables.DirectorWrapMode.Loop
    director:Stop()
    director:Evaluate()
    director:Play()
    self._IsNoticeBellPlaying = true
end

---停铃不看节点是否还取得到：皮肤 Close 时 Animation 已失活、GetTimelineTransform 直接返 nil，
---播放标志必须无条件归零，否则重新显示时 SetNoticeBellPlaying(true) 会被幂等判据挡掉
function XUiMainSkinAnim:_StopNoticeBell()
    self._IsNoticeBellPlaying = false
    local director = self._NoticeBellDirector
    if not director then
        return
    end
    director:Stop()
    director.time = 0
    director:Evaluate()
end

---@return UnityEngine.Playables.PlayableDirector|nil
function XUiMainSkinAnim:_GetNoticeBellDirector()
    if self._NoticeBellDirector then
        return self._NoticeBellDirector
    end
    local animTrans = self.Node:GetTimelineTransform(NoticeBellAnimation)
    if not animTrans then
        return nil
    end
    local director = animTrans:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
    if not director then
        return nil
    end
    -- 常驻动效只由公告条显隐启停，禁掉 Awake 自播（否则没有未读时也在摇铃）
    director.playOnAwake = false
    self._NoticeBellDirector = director
    return director
end

-- 皮肤隐藏/关闭时收口：Timeline 的 GameObject 虽会被连带失活，但 Director 状态得显式归位
function XUiMainSkinAnim:OnDisable()
    self:_StopNoticeBell()
end

-- ============================================================
-- 菜单切换动画（供 MenuState 编排后调）
-- ============================================================

-- 周历过渡动画（LeftCalendarEnable/Disable）在 V7P0 皮肤 prefab 上暂缺（Timeline 资产未从 legacy UiMain 移植，美术任务），
-- PlayAnimationWithMask 对缺失动画静默跳过（beginCb 不执行、不卡 Mask，仅无过渡表现），此处显式告警便于验收跟进（一次性去重）
local WARNED_MISSING_TIMELINE = {}

local function _WarnIfTimelineMissing(node, animName)
    if WARNED_MISSING_TIMELINE[animName] then
        return
    end
    if node:GetTimelineTransform(animName) then
        return
    end
    WARNED_MISSING_TIMELINE[animName] = true
    XLog.Warning("[XUiMainSkinAnim] 皮肤动画缺失: " .. animName .. "，该流程无过渡表现（美术待补 Timeline）")
end

-- 回到主页动画：prevType=切换前菜单态；playAnimation=是否播过渡
function XUiMainSkinAnim:PlayMainEnter(prevType, playAnimation)
    self:SetSignPanelEnable(true)
    if prevType == MenuType.Second then
        if playAnimation then
            self.Node:PlayAnimationWithMask("RightMidSecondDisable")
        end
        -- 非动画路径（引导触发）也须收起终端，与 PlayTerminalEnter 的无条件 Open 对称，保证 _RightMidType 与画面一致
        self.Node.Terminal:Close()
    end
    if playAnimation and prevType == MenuType.Calendar then
        _WarnIfTimelineMissing(self.Node, "LeftCalendarDisable")
        self.Node:PlayAnimationWithMask("LeftCalendarDisable")
    end
    -- 停掉互斥的 Disable 动画：Hold 模式下播完仍保持 IsPlaying，若不停止会在全屏动作 _SuspendPlayingTimelines 按子物体顺序采末帧时把 RightMid.alpha 覆写回 0
    self.Node:StopAnimation("RightDisable", true, false)
    -- RightEnable 照旧播（右上角/一级按钮区回显）；【改版屏蔽】只屏左侧组（开关见 XUiMainMenuType.MaskSecondMenuYield）
    self.Node:PlayAnimation("RightEnable")
    if not MenuType.MaskSecondMenuYield then
        self.Node:PlayAnimation("LeftUiEnable")
    end
end

-- 进入终端动画；onTransitionEnd=过渡完成回调（RightMidSecondEnable 播完触发，无过渡可播时同步执行）
function XUiMainSkinAnim:PlayTerminalEnter(playAnimation, onTransitionEnd)
    self.Node.Other:ForceStop()
    self:SetSignPanelEnable(false)
    -- 缺时间线时 PlayAnimationWithMask 静默跳过（finCb 不执行），完成回调改同步执行
    local playTransition = playAnimation and self.Node:GetTimelineTransform("RightMidSecondEnable") ~= nil
    if playAnimation and not playTransition then
        _WarnIfTimelineMissing(self.Node, "RightMidSecondEnable")
    end
    if playTransition then
        self.Node:PlayAnimationWithMask("RightMidSecondEnable", onTransitionEnd)
        -- RightDisable 照旧播（右上角/一级按钮区让位）；【改版屏蔽】只屏左侧组（开关见 XUiMainMenuType.MaskSecondMenuYield）
        self.Node:StopAnimation("RightEnable", true, false)
        self.Node:PlayAnimation("RightDisable")
        if not MenuType.MaskSecondMenuYield then
            self.Node:PlayAnimation("LeftUiDisable")
        end
    elseif onTransitionEnd then
        onTransitionEnd()
    end
    self.Node.Terminal:Open()
end

-- 进入周历动画
function XUiMainSkinAnim:PlayCalendarEnter(playAnimation)
    self:SetSignPanelEnable(false)
    self.Node.Other:Stop()
    if playAnimation then
        _WarnIfTimelineMissing(self.Node, "LeftCalendarEnable")
        self.Node:PlayAnimationWithMask("LeftCalendarEnable")
        -- RightDisable 照旧播；【改版屏蔽】只屏左侧组（同 PlayTerminalEnter；开关见 XUiMainMenuType.MaskSecondMenuYield）
        self.Node:StopAnimation("RightEnable", true, false)
        self.Node:PlayAnimation("RightDisable")
        if not MenuType.MaskSecondMenuYield then
            self.Node:PlayAnimation("LeftUiDisable")
        end
    end
end

return XUiMainSkinAnim
