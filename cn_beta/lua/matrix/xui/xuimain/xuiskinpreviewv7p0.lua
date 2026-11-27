-- UiSkinPreviewV7P0：皮肤预览版大厅，继承 XUiMain。
-- 目的：在设置界面皮肤页点选皮肤时，全屏打开一个"只有皮肤 Node（右侧组件）"的预览大厅，
--   复用 UiMain 的 prefab（UiMainV7_0.prefab）与皮肤加载链路（_CreateSkinNode/OnSkinSyncChange 整壳换肤），
--   但裁剪掉主界面专属业务：不建 Scene/Camera/Clock/SwitchableScene、不播入场动画、不请求公告/邀请。
-- 与父类差异：
--   1) InitPanel 只建 SkinNode（父类额外建 SwitchableScene/CameraNode/SceneNode/ClockNode）；
--   2) OnStart/OnEnable/OnDisable/OnDestroy 裁剪主界面业务，只保留皮肤换肤事件监听；
--   3) _CreateSkinNode 建完皮肤后隐藏非右侧组件（PanelRightTop/PanelRightMid 之外全隐藏），换肤整壳重建后同样生效；
--      皮肤动效接入后根/各面板 CanvasGroup.alpha 初值 0 由 Timeline 末帧驱动，建完采样入场/菜单动画到末帧恢复可见（不播入场动画）。
---@class XUiSkinPreviewV7P0 : XUiMain
local XUiMain = require("XUi/XUiMain/XUiMain")

local XUiSkinPreviewV7P0 = XLuaUiManager.Register(XUiMain, "UiSkinPreviewV7P0")

local DEFAULT_SKIN_ID = 0

-- 皮肤 prefab 根下保留展示的组件白名单；其余根级子节点（PanelRightTop/BtnRole/PanelVideo/PanelLeftTop/PanelOther/PanelArenaOnline/ImageBlack/Dark 等）隐藏
local PREVIEW_KEEP_CHILD_SET = {
    PanelRightMid = true,
    -- PanelRightBottom 是皮肤根的直接子级（BtnOpen 挂其下），不在 PanelRightMid 内，漏掉会被兜底隐藏连坐
    PanelRightBottom = true,
}

-- 预览采样末帧的动画集合（顺序=主界面播放顺序，后采样者在共享绑定上生效）：
--   RightEnable/LeftUiEnable  菜单归位动画（SkinNode:OnEnable 经 MenuState 启动，驱动 PanelRightTop/PanelRightMid 等面板 alpha；
--                              预览随后隐藏 Animation 节点会截停播放停在 time0 透明态，须先采末帧）
--   AnimEnter/AnimReenter      入场动画（驱动皮肤根 CanvasGroup.alpha，prefab 初值 0；预览不播入场动画，直接采样末帧恢复可见）
local PREVIEW_END_SAMPLE_ANIMS = {
    "RightEnable",
    "LeftUiEnable",
    "AnimEnter",
    "AnimReenter",
}

-- ============================================================
-- 生命周期（裁剪主界面业务）
-- ============================================================

function XUiSkinPreviewV7P0:OnStart()
    -- 皮肤节点创建前先置全局状态（SkinNode:OnEnable 经 IsInGuide() 读）
    self.NewOpen = true
    self._IsClose = false
    self._IsPlayingEnterAnima = false
    self._IsInGuide = false -- 预览态无引导

    self:InitPanel()

    -- 初始隐藏皮肤节点：打开设置界面默认非界面页签（助理页 DefaultShowIndex=[0]），切到界面页签经事件显示
    self._SkinVisible = true
    self:SetSkinVisible(false)

    -- 皮肤热重载监听（同父类：注册在 OnStart/注销 OnDestroy，跨禁用期存活）
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    -- 皮肤预览节点显隐监听（设置界面页签切换派发，跨 UI 交互）
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SKIN_PREVIEW_VISIBLE, self.OnPreviewVisibleChanged, self)
end

function XUiSkinPreviewV7P0:OnEnable()
    -- 只刷主题，不播入场动画/不请求公告/不邀请/不设缓存
    if self.SkinNode then
        self.SkinNode:UpdateTheme(XMVCA.XMainUiSkin:ExGetCurMainUiSkinId())
    end
    -- 栈恢复（被上层 UI 盖住后重显）：皮肤根随整 UI 复活会重置 Timeline 采样终态，显示中须补采样
    if self._SkinVisible then
        self:_ResampleAnimsAfterShow()
    end
end

function XUiSkinPreviewV7P0:OnDisable()
    self.NewOpen = false
end

function XUiSkinPreviewV7P0:OnDestroy()
    self._IsClose = true
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_PREVIEW_VISIBLE, self.OnPreviewVisibleChanged, self)
end

-- ============================================================
-- InitPanel（只建皮肤节点）
-- ============================================================

function XUiSkinPreviewV7P0:InitPanel()
    self:_CreateSkinNode()
end

-- ============================================================
-- 皮肤整壳（覆写 _CreateSkinNode：建完隐藏非右侧组件；换肤重建后同样生效）
-- ============================================================

function XUiSkinPreviewV7P0:_CreateSkinNode()
    self.Super._CreateSkinNode(self)
    -- 预览固定主菜单态：RightMid:OnEnable 会按真身存档恢复二级展开态（MenuState type=Second + Terminal:Open +
    -- IsShowSubPanel=true），真身首开有 IsFirstOpenMainUi→ResetToMain 保护而预览没有，构建链上 UpdateRightMenu 已按
    -- 存档把 Terminal 开了，此处统一复位；只复位运行态不回写存档，真身的二级展开记忆不受预览影响。
    -- 放本覆写内（非 OnStart）使换肤整壳重建后同样复位
    if self.SkinNode then
        -- 大厅不承载看板角色：Other 会把角色模型加载进场景挂点（与主界面同一挂点=两份模型同屏），建完即关
        self.SkinNode.Other:SetSignBoardEnabled(false)
        self.SkinNode:GetSystem("MenuState"):ResetToMain()
        self.SkinNode:CloseTerminal()
        if self.SkinNode.RightMid then
            self.SkinNode.RightMid.IsShowSubPanel = false
        end
    end
    -- 动画末帧采样须先于 HideNonPreviewPanels：ForceSkip/Finish 都要求 Animation 节点 activeInHierarchy
    self:_SampleAnimsToEnd()
    self:HideNonPreviewPanels()
    -- 换肤整壳重建后保持当前显隐（父类 _CreateSkinNode 会 SetActiveEx(true)，隐藏态下重建须重新隐藏）
    if self._SkinVisible == false then
        self:SetSkinVisible(false)
    end
end

---采样入场/菜单动画到末帧（实测配方，须在 Animation 节点激活中调用）：
--- 1) 先硬停销毁在播 PlayableGraph：皮肤各 Timeline 的 AnimationTrack 共用皮肤根 Animator，
---    SkinNode:OnEnable 经 MenuState 启动的 RightEnable/LeftUiEnable 若带图采样会触发图所有权切换，
---    未被新图驱动的绑定被重置回 prefab 初值（实测 PanelRightTop/Mid alpha 归零）；
--- 2) 再 ForceSkip 直接求值末帧（未播放过的动画也生效）+ Finish 终止播放状态（同 XUiTransfiniteTower 跳动画先例）。
--- 采样写入的 alpha/显隐终态在组件上持久保留，跨 Animation 节点隐藏/皮肤 GO 显隐不重置
function XUiSkinPreviewV7P0:_SampleAnimsToEnd()
    local skinNode = self.SkinNode
    if not skinNode then
        return
    end
    for _, animName in ipairs(PREVIEW_END_SAMPLE_ANIMS) do
        local animTrans = skinNode:GetTimelineTransform(animName)
        if animTrans then
            animTrans:StopTimelineAnimation(true, false)
        end
    end
    for _, animName in ipairs(PREVIEW_END_SAMPLE_ANIMS) do
        skinNode:ForceSkipToEndAnimation(animName)
        skinNode:FinishAnimation(animName)
    end
end

---显示后补采样兜底：实测 SkinNode 框架复活链（Close→Open→OnEnable 全链）后 Timeline 采样的面板 alpha
---会被重置回 prefab 初值（具体重置环节随动效链路演变，收敛于显示后统一补采样最稳）；
---下一帧执行让复活链同帧/动画更新阶段的重置先落地再覆盖；Animation 节点常隐藏，临时激活采样后还原
function XUiSkinPreviewV7P0:_ResampleAnimsAfterShow()
    if self._IsClose or self._AnimResampleScheduled then
        return
    end
    self._AnimResampleScheduled = true
    XScheduleManager.ScheduleNextFrame(function()
        self._AnimResampleScheduled = false
        local skinNode = self.SkinNode
        if self._IsClose or not skinNode or not self._SkinVisible then
            return
        end
        local root = skinNode.Transform
        if XTool.UObjIsNil(root) then
            return
        end
        local animRoot = root:Find("Animation")
        if XTool.UObjIsNil(animRoot) then
            return
        end
        animRoot.gameObject:SetActiveEx(true)
        self:_SampleAnimsToEnd()
        animRoot.gameObject:SetActiveEx(false)
        -- 激活轨道驱动过的预览裁剪目标（PanelActive）在采样时被重新点亮，收尾补压一次
        self:HidePanelActive()
    end)
end

---隐藏皮肤 prefab 根下非右侧组件，只保留 PanelRightTop/PanelRightMid（预览只展示右侧组件）
---已注册进框架的根级面板必须走 node:Close() 同步 Lua 显隐状态：直接 SetActiveEx 会绕过框架状态机，
---导致节点 _IsNodeShow 仍为 true，UI 栈压入再恢复时 EnableChildNodes 照常派发生命周期，
---_CheckUIActive 检出 activeInHierarchy==false 误报（且不可见面板持续持有事件订阅/定时器）；
---无 Lua 节点的纯资源节点（BtnRole/ImageBlack/Dark 等）仍直接隐藏
function XUiSkinPreviewV7P0:HideNonPreviewPanels()
    local skinNode = self.SkinNode
    if not skinNode then
        return
    end
    local root = skinNode.Transform
    if XTool.UObjIsNil(root) then
        return
    end
    -- _ChildNodes 中 Transform 挂在皮肤根下且非白名单的面板（LeftTop/Other/PanelChat/CG 等）走框架 Close；
    -- 挂在白名单面板内部（如 PanelRightMid 下的 PanelRightMidSecond 上的 Terminal 等）不受影响
    local childNodes = skinNode._ChildNodes
    if childNodes then
        for _, node in ipairs(childNodes) do
            local nodeTransform = node.Transform
            if not XTool.UObjIsNil(nodeTransform)
                    and nodeTransform.parent == root
                    and not PREVIEW_KEEP_CHILD_SET[nodeTransform.gameObject.name] then
                node:Close()
            end
        end
    end
    -- 兜底隐藏无 Lua 节点的根级子物体（已被 Close 的重复 SetActiveEx 幂等无害）
    for i = 0, root.childCount - 1 do
        local child = root:GetChild(i)
        if not PREVIEW_KEEP_CHILD_SET[child.gameObject.name] then
            child.gameObject:SetActiveEx(false)
        end
    end
    self:HidePanelActive()
end

---预览不展示一级按钮区的活动入口容器：PanelActive 为纯资源容器（无 Lua 节点，Find 不到=prefab 已删该区，无需裁剪）；
---其下 BtnActivityEntry1~4 连带不可见，藏容器而不藏按钮，免得 RightMid 活动入口定时器按配置重新点亮按钮；
---RightEnable 等 Timeline 的激活轨道在播放/末帧采样时会把它重新点亮，每次采样收尾须补压（见 _ResampleAnimsAfterShow）
function XUiSkinPreviewV7P0:HidePanelActive()
    local skinNode = self.SkinNode
    if not skinNode then
        return
    end
    local panelActive = skinNode.Transform:Find("PanelRightMid/RightMid/PanelFirst/PanelActive")
    if panelActive then
        panelActive.gameObject:SetActiveEx(false)
    end
end

-- ============================================================
-- 皮肤节点显隐（设置界面页签切换跨 UI 交互）
-- ============================================================

---显示/隐藏皮肤节点（固定名 UiMainSkinNode，整个皮肤 prefab 实例）
---走框架 Open/Close 同步 Lua 显隐状态（原因同 HideNonPreviewPanels）：
---隐藏态被压栈恢复时框架按 _IsNodeShow 跳过生命周期派发，不再触发 _CheckUIActive 误报
---@param visible boolean
function XUiSkinPreviewV7P0:SetSkinVisible(visible)
    self._SkinVisible = visible
    local skinNode = self.SkinNode
    if not skinNode then
        return
    end
    if visible then
        skinNode:Open()
        -- 复活链会重置 Timeline 采样终态，显示后下一帧补采样
        self:_ResampleAnimsAfterShow()
    else
        skinNode:Close()
    end
end

---EVENT_MAINUI_SKIN_PREVIEW_VISIBLE 事件处理（设置界面页签切换派发）
---@param visible boolean
function XUiSkinPreviewV7P0:OnPreviewVisibleChanged(visible)
    self:SetSkinVisible(visible)
end

return XUiSkinPreviewV7P0
