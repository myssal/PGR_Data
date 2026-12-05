-- UiMain：独立 XLuaUi，不继承 XUiMain。
-- 皮肤 9 节点面板编排（InitPanel / 面板遍历 / 主题 for / 菜单切换）由 XUiMainSkinNode 承担；
-- 全局游戏状态 / 入场动画编排 / 背景模糊 / 主界面事件分发归本层（XLuaUi）持有。
-- 电量功能由 XUiMainBattery（RightTop 子节点）自治，场景管理由 XUiMainScene（本层子节点）自治，时钟/时间显示由 XUiMainClock（本层子节点）自治。
-- 镜头切换由 XUiMainCamera（本层子节点）自治，摄像机切换经事件（EVENT_MAINUI_CAMERA_CHANGE）/通用接口 SetCamera 收口。
-- SwitchableScene（可切换场景动画）不在皮肤 9 节点内，由 UiMain 持有管理。
local XUiPanelSwitchableSceneAnim = require("XUi/XUiSwitchableScene/XUiPanelSwitchableSceneAnim")
local XUiMainScene = require("XUi/XUiMain/Nodes/XUiMainScene")
local XUiMainClock = require("XUi/XUiMain/Nodes/XUiMainClock")
local XUiMainCamera = require("XUi/XUiMain/Nodes/XUiMainCamera")

---@class XUiMain : XLuaUi
local XUiMain = XLuaUiManager.Register(XLuaUi, "UiMain")

-- 看板宿主身份：界面改版不改配表列（IsUseSelfUiAnims）与场景动画 prefab Animation 节点名，沿用 UiMain 身份
XUiMain.SignBoardUiName = XEnumConst.Favorability.XSignBoardUiName.UiMain

local DEFAULT_SKIN_ID = 35000001

-- 皮肤主体实例化 GO 固定名：Instantiate 默认名带 "(Clone)" 且随 PrefabUrl 变化，收敛为固定名（引用均经 SkinNode.Transform，无按名 Find 依赖）
local SKIN_NODE_GO_NAME = "UiMainSkinNode"

-- ============================================================
-- 生命周期
-- ============================================================

function XUiMain:OnStart()
    XDataCenter.FunctionEventManager.SetMainEventIsEnd(false)
    -- 全局状态（SkinNode 创建前先置：SkinNode:OnEnable 经 IsInGuide()/NewOpen 读）
    self.NewOpen = true
    self._IsClose = false
    self._IsPlayingEnterAnima = false
    self._IsInGuide = XDataCenter.GuideManager.CheckIsInGuide()

    self:InitPanel()
    self:InitBackgroundScreenCapture()

    -- 皮肤热重载监听（换壳判定在 V7P0 层，SkinNode 只管刷色）。
    -- 注册在 OnStart/注销在 OnDestroy 而非 OnEnable/OnDisable：设置界面等 Unique 栈 UI 会 Disable+隐藏下层主界面，
    -- 皮肤预览/应用事件恰在此刻派发，监听需跨禁用期存活（同 XUiMainOther 对 PHOTO_SYNC 事件的先例）
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    XEventManager.AddEventListener(XEventId.EVENT_FUNCTION_EVENT_END, self._TryOpenSpecialActionTutorial, self)

    -- 回到主界面就重置XInputSystem.operationType
    CS.XInputManager.SetCurInputMap(CS.XInputMapId.System)
end

function XUiMain:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_DLC_RECEIVE_INVITE, self.OnDlcReceiveInvite, self)
    XDataCenter.FunctionEventManager.SetMainEventIsEnd(false)
    XMVCA.XMainLine2:ClearCacheDatasUiFubenMainLineChapter()
    XLoginManager.ResetHearbeatInterval()
    XRedPointManager.AutoReleaseRedPointEvent()

    -- 场景由 XUiMainScene:OnEnable 加载（先于本层 OnEnable），此处播放入场动画
    self:PlayEnterAnim()

    self:SetCacheFight()
    self:SetScreenAdaptorCache()

    -- SetSceneAnimHandler 移到 XUiMainScene:OnUiSceneLoaded（场景异步加载后，OnEnable 时 UiSceneInfo 未设）
    XMVCA.XSwitchableScene:CheckShowGyroTip()

    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_ENABLE)

    -- 被盖住期间积压的换肤重建（OnSkinSyncChange 见根未激活时延后至此）：OnEnable 回调时 C# 已先 SetActive，
    -- 重建级联在可见层级执行；期间皮肤已切回原壳则跳过
    if self._PendingSkinReload then
        self._PendingSkinReload = nil
        if self:_IsSkinChanged() then
            self:ReloadSkinNode()
        end
    end
end

function XUiMain:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_DLC_RECEIVE_INVITE, self.OnDlcReceiveInvite, self)
    XDataCenter.FunctionEventManager.SetMainEventIsEnd(false)
    --界面重新打开
    self.NewOpen = false
    -- 场景引用/时钟由 XUiMainScene/XUiMainClock 子节点 OnDisable 释放
    if self.CloseMaskTimerId ~= nil then
        XLuaUiManager.SetMask(false)
        XScheduleManager.UnSchedule(self.CloseMaskTimerId)
        self.CloseMaskTimerId = nil
    end

    -- 防止ui动画被打断没人开启射线检测
    local safeArea = self.SafeAreaContentPane
    if not XTool.UObjIsNil(safeArea) then
        local cvgp = safeArea.transform:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
        if not XTool.UObjIsNil(cvgp) then
            cvgp.blocksRaycasts = true
        end
    end

    self:SwitchableSceneStop()

    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_DISABLE)
end

function XUiMain:OnDestroy()
    self._IsClose = true
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FUNCTION_EVENT_END, self._TryOpenSpecialActionTutorial, self)
    self:SwitchableSceneOnDestory()
end

function XUiMain:_TryOpenSpecialActionTutorial()
    local other = self.SkinNode.Other
    local signBoard = other.SignBoard
    if not signBoard or self._IsPlayingEnterAnima then
        return
    end

    local roleModel = signBoard.RoleModel
    local sceneId = XDataCenter.PhotographManager.GetCurSceneId()
    XMVCA.XFavorability:TryOpenSpecialActionTutorial(signBoard.DisplayCharacterId, roleModel.NowFashionId, sceneId)
end

-- ============================================================
-- InitPanel
-- ============================================================

function XUiMain:InitPanel()
    self:_CreateSkinNode()
    -- SwitchableScene 需在 SceneNode 之前创建（SceneNode:OnEnable 加载场景后立即播可切换场景动画）
    self.SwitchableScene = XUiPanelSwitchableSceneAnim.New(self)
    -- CameraNode 须在 SceneNode 之前创建：SceneNode 场景加载（同步 LoadUiScene）在 InitPanel 内完成并广播模型事件，先订阅后广播相机表才能重建
    self.CameraNode = XUiMainCamera.New(self.Transform, self, self)
    self.SceneNode = XUiMainScene.New(self.Transform, self, self)
    self.ClockNode = XUiMainClock.New(self.Transform, self, self)
end

-- 加载皮肤主体（InitPanel 初建与 ReloadSkinNode 热重载共用同一路径），并缓存 url 供热重载比对。
-- 皮肤 GO 生命周期归 SafeAreaContentPane 上的 XUiLoadPrefab 组件管理：不同 url 时组件自动 Release 旧实例（Destroy+引用计数）；
-- 同 url（SkinNodePath 特例皮肤复用同一 prefab）组件短路返回现有实例且不应用 visible，需显式控制节点显示。
function XUiMain:_CreateSkinNode()
    local skinId = self:GetCurSkinId()
    local prefabUrl = XMVCA.XMainUiSkin:ExGetPrefabUrl(skinId)
    local skinNodePath = XMVCA.XMainUiSkin:GetSkinNodePath(skinId)
    local skinGo = self.SafeAreaContentPane.transform:LoadPrefab(prefabUrl)
    skinGo.name = SKIN_NODE_GO_NAME
    skinGo:SetActiveEx(false)
    self:_ConnectSkinBlurBackgrounds(skinGo)
    self.SkinNode = require(skinNodePath).New(skinGo.transform, self)
    -- Open 期间同步派发菜单事件，监听者可能立即通过 UiMain 查询 SkinNode。
    self.SkinNode:Open()
    self._SkinPrefabUrl = prefabUrl
    self._SkinNodePath = skinNodePath
end

-- UiMainV7P0 根上的 XUIBlurBGController 只在自身 Awake 时 GetComponentsInChildren 收集一次底图，
-- 而皮肤 GO 是其后才 LoadPrefab 动态实例化的：底图 Awake 时 Controller 引用为空即自关（XUIBlurBackground.SetShow(false)），
-- 模糊链路断在动态加载时序上。此处把皮肤内底图回连进根 Controller 恢复链路
-- （AddBackground 幂等：Controller 已连时跳过，同 url 热重载复用 GO 不重复登记）
function XUiMain:_ConnectSkinBlurBackgrounds(skinGo)
    local ctrl = skinGo.transform:GetComponentInParent(typeof(CS.XUIBlurBGController))
    local bgs = skinGo.transform:GetComponentsInChildren(typeof(CS.XUIBlurBackground), true)
    for i = 0, bgs.Length - 1 do
        ctrl:AddBackground(bgs[i])
    end
end

-- ============================================================
-- 皮肤热重载
-- ============================================================

---当前皮肤与已装配壳是否不同（PrefabUrl/SkinNodePath 任一变化才需整壳重建，纯主题色皮肤由 SkinNode:OnSkinSyncChange 刷色）
---@param skinId number|nil 不传取当前装配/预览态（重显补重建时无事件参数，取最新值）
function XUiMain:_IsSkinChanged(skinId)
    skinId = skinId or self:GetCurSkinId()
    local prefabUrl = XMVCA.XMainUiSkin:ExGetPrefabUrl(skinId)
    local skinNodePath = XMVCA.XMainUiSkin:GetSkinNodePath(skinId)
    return prefabUrl ~= self._SkinPrefabUrl or skinNodePath ~= self._SkinNodePath
end

-- 皮肤同步变更（正式应用/设置界面预览共用事件）：纯主题色皮肤由 SkinNode:OnSkinSyncChange 刷色即可；
-- PrefabUrl/SkinNodePath 不同的皮肤（版式/特例子类）只刷色不换壳，需整壳重建（场景设置皮肤页预览/正式应用均受益）
function XUiMain:OnSkinSyncChange(skinId)
    if not self:_IsSkinChanged(skinId) then
        return
    end
    -- 延迟一帧：退出本事件分发后再注销旧 SkinNode 的事件监听（避免分发中移除），同帧多次变更合并为一次重建
    if self._SkinReloadScheduled then
        return
    end
    self._SkinReloadScheduled = true
    XScheduleManager.ScheduleNextFrame(function()
        self._SkinReloadScheduled = false
        if self._IsClose or not self.SkinNode then
            return
        end
        -- 主界面被 Unique 栈 UI Disable+隐藏（皮肤预览/应用事件恰在此刻派发）时，重建会使新皮肤节点在
        -- 不可见层级进 Start/Enable 态（_CheckUIActive 报 activeInHierarchy=false，C# Awake 晚于 Lua 初始化）；
        -- 记标志延后到 OnEnable 重显时重建，期间多次切换经标志合并、重建取最新皮肤
        if not self.GameObject.activeInHierarchy then
            self._PendingSkinReload = true
            return
        end
        self:ReloadSkinNode()
    end)
end

--- 皮肤主体整壳重建。Lua 侧收尾链需手动补齐框架不做的部分：
--- OnDestroyUi 不走 OnDisableUi（事件注销靠 Close）；UnBindParent 框架首用中途移除（防父级 OnEnable 复活死节点）。
--- 旧皮肤 GO 不手动 Destroy：不同 url 由 XUiLoadPrefab 组件在下次 LoadPrefab 时统一 Release；同 url GO 复用由新 SkinNode 重包。
function XUiMain:ReloadSkinNode()
    local old = self.SkinNode
    -- Close 走 Ui 级关闭，不保证触发 SkinNode 的 OnDisable；换肤重建曾因此漏注销角色动作三件套监听
    old:UnregisterActionListeners()
    old:Close()                            -- OnDisableUi：注销 SYNC_CHANGE/System/面板各自事件订阅
    self.SceneNode:ClearSceneReference()   -- 经 RootUi.SkinNode 引用旧 RightTop.Battery 释放场景粒子（须在换新实例前）
    old:UnBindParent()                     -- 从 _ChildNodes 移除
    old:OnDestroyUi()                      -- 输入绑定/缓存贴图/子节点 OnDestroy
    self.SkinNode = nil
    self:_CreateSkinNode()                 -- 新实例 GO active 自经 XUiNode 自动 Open→OnStart(InitPanel/InitTheme)→OnEnable(刷菜单态/主题/订阅)
    self.SceneNode:RebindSkinNode()        -- 场景侧跨节点回绑（Battery 场景根/看板重建，只在场景加载回调里做，重载后需补）
end

---当前装配皮肤 id（封装 ExGetCurMainUiSkinId；SkinNode 经 Parent:GetCurSkinId() 取）
---@return number
function XUiMain:GetCurSkinId()
    local skinId = XMVCA.XMainUiSkin:ExGetCurMainUiSkinId()
    -- 未装配(0)/无预览 = 合法空态，静默兜底默认皮肤
    if not XTool.IsNumberValid(skinId) then
        return DEFAULT_SKIN_ID
    end
    -- 服务端下发 id 在客户端配表缺行（表不同步）→ 兜底默认皮肤；
    -- 缺行经 ExGetMainUiSkinRow 会在源处打 ErrorTableDataNotFound，保留脏数据可见性
    if not XMVCA.XMainUiSkin:ExGetMainUiSkinRow(skinId) then
        return DEFAULT_SKIN_ID
    end
    return skinId
end

function XUiMain:IsInGuide()
    return self._IsInGuide
end

-- ============================================================
-- 背景模糊（入场即截一张主界面背景）
-- ============================================================

function XUiMain:InitBackgroundScreenCapture()
    if self._InitBackgroundScreenCapture then
        return
    end
    CS.XBlurHelper.GetBlurScreenCapture(CS.XUiManager.Instance.UiCamera,
        CS.XGraphicManager.RenderConst.Ui.PopupBackgroundBlurInfo, function(tex2D)
            CS.UnityEngine.Object.DestroyImmediate(tex2D);
        end, false);
    self._InitBackgroundScreenCapture = true
end

-- ============================================================
-- 入场动画编排
-- ============================================================

-- 入场动画 Timeline 在皮肤 prefab 的 Animation 节点下，经 SkinNode:PlayAnimation（XUiNode 侧）播放
function XUiMain:PlayEnterAnim()
    local anim
    if XLoginManager.IsFirstOpenMainUi() then
        anim = "AnimEnter"
    else
        anim = "AnimReenter"
    end
    XLuaUiManager.SetMask(true)
    self._IsPlayingEnterAnima = true
    self:PlayAnimOrSkip(anim, handler(self, self.OnEnterAnimFinished))
end

-- 入场动画完成回调（PlayAnimOrSkip 完成/缺失降级时触发）
function XUiMain:OnEnterAnimFinished()
    if self._IsClose then
        return
    end
    self._IsPlayingEnterAnima = false
    if XLoginManager.IsFirstOpenMainUi() then
        self:_PlayFirstOpenAnim()
    else
        self:_PlayReenterFlow()
    end
end

-- 首次进入衔接：AnimEnter2（完成/缺失降级后直接进收尾），随后相机切换 + 拦截公告
function XUiMain:_PlayFirstOpenAnim()
    self:PlayAnimOrSkip("AnimEnter2", handler(self, self._PlayReenterFlow))
    self.SkinNode:GetSystem("Anim"):PlayEquipGuide(true)
    XLoginManager.SetFirstOpenMainUi(false)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CAMERA_CHANGE, XUiMainCamera.CameraIndex.Main)
    --第一次进入界面，拦截公告请求
    self.SkinNode.InterceptNotice = true
    XEventManager.DispatchEvent(XEventId.EVENT_FIRST_ENTER_UI_MAIN)
end

-- 非首次进入收尾：关遮罩 + 邀请 + 公告 + 剩余主题
function XUiMain:_PlayReenterFlow()
    XLoginManager.SetStartGuide(true)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_ENABLE)
    XEventManager.DispatchEvent(XEventId.EVENT_CARD_REFRESH_WELFARE_BTN)
    self.CloseMaskTimerId = XScheduleManager.ScheduleNextFrame(function()
        XLuaUiManager.SetMask(false)
        self.CloseMaskTimerId = nil
        self:_TryOpenSpecialActionTutorial()
    end)
    --- 打开邀请界面
    self:OnDlcReceiveInvite()
    --发送公告请求
    self.SkinNode:UpdateNotice()
    --取消拦截公告
    self.SkinNode.InterceptNotice = false
    --动画播放完，再加载剩余主题（skin 未变则 dirty 命中 no-op）
    self.SkinNode:UpdateTheme(XMVCA.XMainUiSkin:ExGetCurMainUiSkinId())
end

-- 动画缺失（皮肤 Animation/ 下无该 PlayableDirector 节点）时直接走完成回调，避免入场动画缺失导致遮罩卡死（C# PlayAnimation 侧亦有降级，此为 Lua 显式检测兜底）
function XUiMain:PlayAnimOrSkip(animName, cb)
    local skinNode = self.SkinNode
    local animRoot = skinNode and skinNode.Transform and skinNode.Transform:Find("Animation")
    local animTrans = animRoot and animRoot:FindTransform(animName)
    if XTool.UObjIsNil(animTrans) then
        XLog.Error("[XUiMain] 入场动画缺失:" .. animName)
        if cb then cb() end
        return
    end
    skinNode:PlayAnimation(animName, cb)
end

-- Dlc新邀请界面
function XUiMain:OnDlcReceiveInvite()
    if not self._IsPlayingEnterAnima then
        XMVCA.XDlcRoom:CheckReceiveInvitation()
    end
end

-- ============================================================
-- 设置 / 缓存
-- ============================================================

function XUiMain:SetCacheFight()
    if not self.IsFirstSetFight then
        self.IsFirstSetFight = true
        XDataCenter.SetManager.SetAllyDamageByCache()
        XDataCenter.SetManager.SetAllyEffectByCache()
        XDataCenter.SetManager.SetOwnFontSizeByCache()
        XDataCenter.SetManager.SetDefaultFontSize()
        XDataCenter.SetManager.SetDefaultNumStyleByCache()
        XDataCenter.SetManager.InitFightCameraVibration()
        XDataCenter.SetManager.SetScreenOff()
    end
end

function XUiMain:SetScreenAdaptorCache()
    -- SafeAreaContentPane 在本层
    if XDataCenter.SetManager.IsAdaptorScreen() and not XTool.UObjIsNil(self.SafeAreaContentPane) then
        self.SafeAreaContentPane:UpdateSpecialScreenOff()
    end
end

-- ============================================================
-- 面板编排转发（子面板经 RootUi/UiMain/Parent=本层 访问）
-- ============================================================

-- 外部弹窗（DlcInvitation 等）经 GetTopLuaUi 查询主菜单态，对齐旧版 XUiMain 的查询接口
function XUiMain:IsShowMain()
    return self.SkinNode:GetSystem("MenuState"):IsShowMain()
end

function XUiMain:OnShowMain(playAnimation)
    self.SkinNode:GetSystem("MenuState"):OnShowMain(playAnimation)
end

function XUiMain:TryPlayCG(fashionId, id)
    self.SkinNode:TryPlayCG(fashionId, id)
end

-- 刷新角色之前（签名板经 RootUi 调用本钩子，故本层需持有该入口）：换角色前撤看板彩蛋特效，防特效挂在旧模型上
function XUiMain:OnRefreshRoleBefore()
    self.SkinNode:GetSystem("BoardEffect"):HideEffect()
end

-- 看板镜头动画实体（XSignBoardCamAnim*）在宿主 ui 上查 GetRoleModel 取角色模型（重绑角色轨道/开关角色阴影/昼夜节点），
-- 契约方法必须挂在宿主 UI 层；看板面板经 _SafeCreatePanel 创建失败时 Other 为 nil（合法空态，返回 nil 与无看板一致）
function XUiMain:GetRoleModel()
    local skinNode = self.SkinNode
    if not skinNode or not skinNode.Other then
        return nil
    end
    return skinNode.Other:GetRoleModel()
end

-- ============================================================
-- SwitchableScene 转发
-- ============================================================

function XUiMain:SwitchableScenePlay(sceneId, sceneTran)
    -- 平静/风云场景在大厅允许交互及超时回平静；主界面预览关闭陀螺仪并使用临时状态。
    local preview = XDataCenter.PhotographManager.IsInScenePreview()
    local options = {
        UsePreview = preview,
        DisableGyro = preview,
        AllowAutoReturn = not preview,
    }
    self.SwitchableScene:SetCalmStormOptions(options)
    if preview then
        self.SwitchableScene:SetMusicOptions({ ForbidSwitch = true, DontSaveData = true })
    end
    self.SwitchableScene:Play(sceneId, sceneTran)
end

function XUiMain:SwitchableSceneStop()
    self.SwitchableScene:Stop()
end

function XUiMain:SwitchableSceneOnDestory()
    self.SwitchableScene:OnDestory()
end

-- ============================================================
-- 事件
-- ============================================================

-- ⚠️ 临时做法（TODO 待重新设计，勿当最终方案）
--
-- 视频播放器状态由 C# XVideoPlayerBase 经 XGameEventManager.Notify 派发；只有 XLuaUi 在 OnGetEvents 里声明过的
-- 事件名才会桥接进 Lua（XUiLuaProxy.cs:33 取 Events；XUiNode 不实现 ILuaUi，声明挂不到 SkinNode 上）。
-- 皮肤化改造丢了旧版 UiMain 的这两条声明，导致 CG 的 OnVideoPlay/OnVideoStop 永不触发（黑模板不关、
-- _IsPlayPerform 卡 true），本单先按「根声明 + OnNotify 直调 CG 面板方法」把链路补回来。
--
-- ⚠️ 主要顾虑（换 SkinNode 时的风险，尚未验证）：
--   皮肤实现类由 stab 的 SkinNodePath 决定、**可插拔**（默认 XUiMainSkinNode，新皮肤填子类路径），
--   而 OnNotify 里是现取 `self.SkinNode.CG` 直调。将来更换/重建 SkinNode（ReloadSkinNode、换肤子类、
--   皮肤预览等）时，只要 CG 面板的创建时序、层级路径或生命周期发生变化，这里就可能取到 nil 或旧实例，
--   表现为「视频回调静默丢失」——且与本次总线转投方案相比，直调没有订阅态可查，排查更困难。
--
-- ⚠️ 无实际验证：
--   本单只在默认皮肤 XUiMainSkinNode 下跑过接口回归（A1 声明 / A2 转发 / A3 归属过滤 / B3 真实 notify 收尾），
--   **没有**在「换皮肤子类、换肤重建、CG 面板未创建/已销毁」等场景下验证过；合入前需按上述场景补测，
--   或改造为「C# 事件清单读配置 + 面板自订阅」后由订阅生命周期兜住。
function XUiMain:OnGetEvents()
    return {
        CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYING,
        CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYEND,
    }
end

---C# 视频播放器状态转交 CG 面板（临时直调，风险见上方 OnGetEvents 注释）
---@param evt string 事件名
---@param ... any C# 侧参数（XLua 展开为变长参数：播放器组件、是否备语中）
function XUiMain:OnNotify(evt, ...)
    local cg = self.SkinNode and self.SkinNode.CG
    if not cg then
        return
    end
    if evt == CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYING then
        cg:OnVideoPlay(select(1, ...))
    elseif evt == CS.XEventId.EVENT_VIDEO_PLAYER_STATUS_PLAYEND then
        cg:OnVideoStop(select(1, ...))
    end
end

return XUiMain
