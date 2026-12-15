-- XUiMainSkinNode：XUiNode 子类，主界面皮肤 base 主体。
-- 职责：生命周期 / InitPanel(PanelDefs 面板编排 + System 注册) / 主题 / OnGetLuaEvents+OnNotify 转发 / UpdateNotice+TryPlayCG 业务重载点。
-- 核心编排抽为可替换 System：self._Systems 注册表（Anim/MenuState/ScreenHide/RoleAction/RoleFacing/BoardEffect），经 RegisterSystem/GetSystem 访问，
-- 生命周期钩子统一 _ForEachSystem + xpcall 转发。CG 为子 XUiNode 由框架 EnableChildNodes 自动转发生命周期。
-- 新功能优先做成 System 注册进 SkinNode（继承 XUiMainSkinSystem 覆写钩子），实在无法编排再继承 XUiMainSkinNode 另起炉灶。
-- 调用方经 skinNode:GetSystem("Anim") / skinNode:GetSystem("MenuState") 访问，主体不留转发壳。
-- 全局游戏状态 / 入场动画编排 / 背景模糊 / 主界面事件分发归 UiMain（XLuaUi）持有；
-- 场景管理由 UiMain 子节点 XUiMainScene 自治，时钟/时间显示由 XUiMainClock 自治。
-- 由 XUiMain 通过 LoadPrefab 创建，ui = skinGo.transform，parent = XUiMain 实例。
-- 面板字段由基类 XUiNode.InitNode 经 XTool.InitUiObject 从 UiObject NameList 反射（XClass 构造链自动祖先在前调各级 Ctor，本类无需自定义 Ctor）；
-- 若新 prefab 缺失某节点，运行时崩——预期行为。
local XUiMainRightTop = require("XUi/XUiMain/Panels/XUiMainRightTop")
local XUiMainRightMid = require("XUi/XUiMain/Panels/XUiMainRightMid")
local XUiMainLeftTop = require("XUi/XUiMain/Panels/XUiMainLeftTop")
local XUiMainOther = require("XUi/XUiMain/Panels/XUiMainOther")
local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")
local XUiMainBtnMentor = require("XUi/XUiMain/Entries/XUiMainBtnMentor")
local XUiMainPanelChat = require("XUi/XUiMain/Entries/XUiMainPanelChat")
local XUiMainBtnMail = require("XUi/XUiMain/Entries/XUiMainBtnMail")
local XUiMainBtnNotice = require("XUi/XUiMain/Entries/XUiMainBtnNotice")
local XUiMainBtnTeam = require("XUi/XUiMain/Entries/XUiMainBtnTeam")
local XUiMainSkinAnim = require("XUi/XUiMain/Components/XUiMainSkinAnim")
local XUiMainSkinMenuState = require("XUi/XUiMain/Components/XUiMainSkinMenuState")
local XUiMainSkinScreenHide = require("XUi/XUiMain/Components/XUiMainSkinScreenHide")
local XUiMainSkinRoleAction = require("XUi/XUiMain/Components/XUiMainSkinRoleAction")
local XUiMainSkinBoardEffect = require("XUi/XUiMain/Components/XUiMainSkinBoardEffect")

-- 面板统一创建定义：Field=反射字段名，Build=节点解析+New（统一走 _SafeCreatePanel 保护，失败不中断后续面板创建）
local PanelDefs = {
    { Field = "RightTop",       Build = function(s) return XUiMainRightTop.New(s.Transform:Find("PanelRightTop"), s, s.Parent) end },
    { Field = "RightMid",       Build = function(s) return XUiMainRightMid.New(s.Transform:Find("PanelRightMid"), s, s.Parent) end },
    { Field = "LeftTop",        Build = function(s) return XUiMainLeftTop.New(s.Transform:Find("PanelLeftTop"), s, s.Parent) end },
    { Field = "Other",          Build = function(s) return XUiMainOther.New(s.Transform:Find("PanelOther"), s, s.Parent) end },
    -- PanelRightBottom 是皮肤壳根级节点，BtnOpen 图标等挂在它自带的 XUiTheme 上，需单独建面板才能走到 InitTheme/UpdateTheme
    { Field = "RightBottom",    Build = function(s) return XUiMainPanelBase.New(s.Transform:Find("PanelRightBottom"), s, s.Parent) end },
    -- PanelRightMidSecond 是 PanelRightMid 的子级（非根级），走 Ctor 反射字段而非 Transform:Find；末参把皮肤根显式传给面板，供其向下传依赖
    { Field = "Terminal",       Build = function(s) return require("XUi/XUiMain/Panels/XUiMainTerminal").New(s.PanelRightMidSecond, s, s.Parent, s) end },
    { Field = "BtnMentorEntry", Build = function(s) return XUiMainBtnMentor.New(s.PanelRightMidSecond, s, s.Parent) end },
    { Field = "PanelChat",      Build = function(s) return XUiMainPanelChat.New(s.Transform:Find("PanelLeftBottom"), s, s.Parent) end },
    { Field = "BtnMailEntry",   Build = function(s) return XUiMainBtnMail.New(s.PanelRightMidSecond, s, s.Parent) end },
    { Field = "BtnNoticeEntry", Build = function(s) return XUiMainBtnNotice.New(s.PanelRightMidSecond, s, s.Parent) end },
    { Field = "BtnTeamEntry",   Build = function(s) return XUiMainBtnTeam.New(s.PanelRightMidSecond, s, s.Parent) end },
}

---@class XUiMainSkinNode : XUiNode
local XUiMainSkinNode = XClass(XUiNode, "XUiMainSkinNode")

-- xpcall 共享错误 handler：tostring 错误对象供调用方拼日志，避免每调用新建闭包
local function _SafeCallHandler(e)
    return tostring(e)
end

-- ============================================================
-- System 注册表（Anim/MenuState 等可插拔编排单元）
-- ============================================================

-- 注册：New 后调。断言 system 非 nil（nil=配置/创建错误，error 暴露不静默，沿用 _AssertComponents 口径）
function XUiMainSkinNode:RegisterSystem(key, system)
    assert(system, "[SkinNode] RegisterSystem got nil: " .. tostring(key))
    self._Systems[key] = system
    table.insert(self._Systems, system)
    return system
end

function XUiMainSkinNode:GetSystem(key)
    return self._Systems[key]
end

-- 底层循环调子组件 xpcall，防一个崩了中断后续刷新链
-- xpcall 直接传参：fn(sys, ...)，sys 作首参(self)，... 透传；共享 _SafeCallHandler 避免每迭代新建闭包，label 仅出错时构造
function XUiMainSkinNode:_ForEachSystem(methodName, ...)
    for _, sys in ipairs(self._Systems) do
        local fn = sys[methodName]
        if fn then
            local ok, err = xpcall(fn, _SafeCallHandler, sys, ...)
            if not ok then
                XLog.Error("[SkinNode] safe call failed: " .. tostring(sys.__cname) .. ":" .. methodName .. " " .. err)
            end
        end
    end
end

-- ============================================================
-- InitPanel
-- ============================================================

function XUiMainSkinNode:InitPanel()
    -- System 先建（Anim 先于 MenuState，MenuState 依赖 Anim；注册顺序决定 _ForEachSystem 转发顺序）
    self._Systems = {}
    self:RegisterSystem("Anim", XUiMainSkinAnim.New(self))
    self:RegisterSystem("MenuState", XUiMainSkinMenuState.New(self, self:GetSystem("Anim")))
    -- ScreenHide 承接 RoleAction 决策后的全屏动作整屏隐藏/恢复执行；经 GetSystem("ScreenHide") 访问
    self:RegisterSystem("ScreenHide", XUiMainSkinScreenHide.New(self))
    -- RoleAction 角色表现编排（Favorability 三件套契约/Dark 补间打断表现/换模型特效）；经 GetSystem("RoleAction") 访问
    self:RegisterSystem("RoleAction", XUiMainSkinRoleAction.New(self))
    -- RoleFacing 看板角色朝向（事件驱动：菜单态切终端面向机位/离开复位）；经 GetSystem("RoleFacing") 访问
    self:RegisterSystem("RoleFacing", require("XUi/XUiMain/Components/XUiMainSkinRoleFacing").New(self))
    -- BoardEffect 看板预热小彩蛋特效（事件驱动，特效挂场景模型侧与皮肤 prefab 无关）；经 GetSystem("BoardEffect") 访问
    self:RegisterSystem("BoardEffect", XUiMainSkinBoardEffect.New(self))

    self.Panels = {}
    for _, def in ipairs(PanelDefs) do
        self[def.Field] = self:_SafeCreatePanel(def.Build, def.Field)
    end
    -- CG 为子 XUiNode，生命周期由框架 EnableChildNodes 自动转发（OnEnable/OnDisable 已含 VIDEO 事件订阅），仅建字段供 TryPlayCG 调 PlayCG
    self.CG = self:_SafeCreate(function() return require("XUi/XUiCharacterCG/XUiPanelCharacterCG").New(self.Transform:Find("PanelVideo"), self) end, "XUiPanelCharacterCG")

    -- 屏蔽合众战局：直接隐藏节点
    self.Transform:Find("PanelArenaOnline").gameObject:SetActiveEx(false)

    -- 依赖 System 断言：Anim/MenuState 必须创建成功，nil 即配置/创建错误，error 暴露不静默
    self:_AssertComponents()
end

-- 依赖 System 断言：Anim/MenuState 必须就绪；缺失即配置/创建错误，error 暴露不静默兜底
function XUiMainSkinNode:_AssertComponents()
    local anim = self:GetSystem("Anim")
    local menuState = self:GetSystem("MenuState")
    if anim and menuState then
        return
    end
    local missing = {}
    if not anim then table.insert(missing, "Anim") end
    if not menuState then table.insert(missing, "MenuState") end
    XLog.Error("[SkinNode] System 未创建: " .. table.concat(missing, "/"))
    error("[SkinNode] system missing: " .. table.concat(missing, "/"))
end

function XUiMainSkinNode:AddPanel(panel)
    table.insert(self.Panels, panel)
    return panel
end

-- 统一创建保护：xpcall 包住创建，失败记日志返回 nil（字段为 nil 由引用处显性暴露，不静默掩盖）；fn 以 self 作首参（Build 闭包靠参数取上下文）
function XUiMainSkinNode:_SafeCreate(fn, label)
    local result = nil
    local ok = xpcall(function() result = fn(self) end, function(e)
        XLog.Error("[SkinNode] safe create failed: " .. tostring(label) .. " " .. tostring(e))
    end)
    if not ok then
        return nil
    end
    return result
end

-- 面板创建成功才注册进 Panels（避免 nil 破坏 ipairs 遍历）
function XUiMainSkinNode:_SafeCreatePanel(fn, label)
    local existingChildren
    if label == "PanelChat" then
        existingChildren = {}
        for _, child in ipairs(self._ChildNodes) do
            existingChildren[child] = true
        end
    end
    local panel = self:_SafeCreate(fn, label)
    if not panel then
        if existingChildren then
            for index = #self._ChildNodes, 1, -1 do
                local child = self._ChildNodes[index]
                if not existingChildren[child] and child.__class == XUiMainPanelChat and child._ChatTextInitializationFailed then
                    table.remove(self._ChildNodes, index)
                    local ok, err = xpcall(child.Release, debug.traceback, child)
                    if not ok then
                        XLog.Error("[SkinNode] failed to release PanelChat: " .. tostring(err))
                    end
                end
            end
        end
        return nil
    end
    return self:AddPanel(panel)
end

-- 面板循环安全调用：target+method 形避免每调用新建闭包+预拼 label，复用 _SafeCallHandler
function XUiMainSkinNode:_SafeCallMethod(target, methodName, ...)
    local fn = target[methodName]
    if not fn then
        return true
    end
    local ok, err = xpcall(fn, _SafeCallHandler, target, ...)
    if not ok then
        XLog.Error("[SkinNode] safe call failed: " .. tostring(target.__cname) .. ":" .. methodName .. " " .. err)
    end
    return ok
end

-- 收起二级面板（Terminal）：主界面默认态与预览复位共用；包 xpcall 防 Close 报错中断调用方
function XUiMainSkinNode:CloseTerminal()
    return self:_SafeCallMethod(self.Terminal, "Close")
end

-- ============================================================
-- 生命周期
-- ============================================================

-- XUiNode 框架不转发 OnAwake（XUiNode.lua 无 OnAwakeUi/CallAwake），
-- 原 OnAwake 的事件注册/标志初始化并入 OnStart，保证 OnEnable 前已监听。
function XUiMainSkinNode:OnStart()
    self:InitPanel()

    -- 注销后重新登录 主界面默认不显示二级菜单
    if XLoginManager.IsFirstOpenMainUi() then
        self:GetSystem("MenuState"):ResetToMain()
    end

    -- 主界面打开默认主菜单态：收起二级面板（PanelRightMidSecond 初始 active 会被 XUiNode 自动 Open，需显式关闭）
    self:CloseTerminal()

    self:InitTheme()
end

---资源级全屏黑图（ImageBlack 不受根 alpha 控制），可见态下强制关闭
function XUiMainSkinNode:_ForceHideImageBlack()
    local imgBlack = self.Transform:Find("ImageBlack")
    if imgBlack ~= nil and not XTool.UObjIsNil(imgBlack) then
        imgBlack.gameObject:SetActiveEx(false)
    end
end

function XUiMainSkinNode:OnEnable()
    self._LifecycleTeardownDone = nil
    -- 界面实例可能被复用：上次强关时 ImageBlack/Dark 这类资源遮罩可能停在打开态，开界面即复位
    local imgBlack = self.Transform:Find("ImageBlack")
    if imgBlack ~= nil and not XTool.UObjIsNil(imgBlack) then
        imgBlack.gameObject:SetActiveEx(false)
    end
    -- 入场 Timeline 可能再次打开 ImageBlack：稍后再兜一次（仅当已回到可见态）
    XScheduleManager.ScheduleOnce(function()
        local rootCg = self.Transform:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
        local ra = self:GetSystem("RoleAction")
        if rootCg and rootCg.alpha > 0.9 and ra and not ra.IsInFullScreenCharacterAction then
            self:_ForceHideImageBlack()
        end
    end, 600)
    -- 入口缓存高频 System 引用，避免重复查表
    local anim = self:GetSystem("Anim")
    local menuState = self:GetSystem("MenuState")

    -- 引导中强制主菜单（全局状态由 UiMain:OnStart 判定后经 Parent 下发，先于 UpdateRightMenu）
    if self.Parent:IsInGuide() then
        menuState:ResetToMain()
    end

    -- 刷新二级菜单
    menuState:UpdateRightMenu()

    -- 先刷主题再载场景（场景由 XUiMainScene:OnEnable 加载），入场即见主题色
    self:UpdateTheme(XMVCA.XMainUiSkin:ExGetCurMainUiSkinId())

    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    -- 角色动作动画监听：契约注册 ui.PlayRoleActionUiDisableAnim/EnableAnim/BreakAnim，由 RoleAction 承接
    XMVCA.XFavorability:AddRoleActionUiAnimListener(self:GetSystem("RoleAction"))
    -- System 统一转发生命周期（RoleAction:OnEnable 订阅 EVENT_MAINUI_CHANGE_MODEL；MenuState:OnEnable 订阅 CHAT_*）
    self:_ForEachSystem("OnEnable")
    if not XLoginManager.IsFirstOpenMainUi() then
        anim:PlayEquipGuide(false)
    end
end

---换肤重建专用：只注销挂在本节点上的外部监听（不动 System，避免触发 Scene 的卸载逻辑）
function XUiMainSkinNode:UnregisterActionListeners()
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    XMVCA.XFavorability:RemoveRoleActionUiAnimListener(self:GetSystem("RoleAction"))
end

function XUiMainSkinNode:OnDisable()
    -- 幂等：换肤重建会显式调用一次 OnDisable，随后 Close/OnDestroyUi 还可能再进
    if self._LifecycleTeardownDone then
        return
    end
    self._LifecycleTeardownDone = true
    -- 先转 System 钩子（RoleAction/MenuState 等注销各自事件订阅），再注销主体事件
    self:_ForEachSystem("OnDisable")
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    XMVCA.XFavorability:RemoveRoleActionUiAnimListener(self:GetSystem("RoleAction"))
end

function XUiMainSkinNode:OnDestroy()
    self:_ForEachSystem("OnDestroy")
    for _, panel in ipairs(self.Panels) do
        self:_SafeCallMethod(panel, "OnDestroy")
    end
    -- 换肤重建（XUiMain:ReloadSkinNode）等路径会销毁 SkinNode 而不经过 OnDisable；不在这里补注销，
    -- 旧 RoleAction 会继续收到三件套事件（self.Node.Parent 已置 nil 而崩在 _RestoreRoleActionUi）
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.OnSkinSyncChange, self)
    XMVCA.XFavorability:RemoveRoleActionUiAnimListener(self:GetSystem("RoleAction"))
end

-- ============================================================
-- 事件
-- ============================================================

-- XUiNode 使用 OnGetLuaEvents（XUIEventBind 自动生命周期）处理 Lua 侧事件。
-- CS.XEventId 事件原由 XLuaUi C# UiProxy 桥接，此处暂放 OnGetLuaEvents；
-- 若运行时 CS 事件未抵达，需补 XEventManager 手动注册或 C# 桥。
function XUiMainSkinNode:OnGetLuaEvents()
    -- GUIDE_START→MenuState:OnShowMain；其余事件下沉各 System/面板自管
    return {
        XEventId.EVENT_GUIDE_START,
    }
end

function XUiMainSkinNode:OnNotify(evt, ...)
    if evt == XEventId.EVENT_GUIDE_START then
        self:GetSystem("MenuState"):OnShowMain()
    end

    -- System 事件转发（各 System 自管事件分发）
    self:_ForEachSystem("OnNotify", evt, ...)

    for _, panel in ipairs(self.Panels) do
        self:_SafeCallMethod(panel, "OnNotify", evt)
    end
end

-- ============================================================
-- 主题
-- ============================================================

-- 主题组键即配表下标（dict<int,string>，0 起、可跳号/留空），必须按键原样搬运；
-- 用 ipairs+[i-1] 会把键整体前移并丢掉最大键（旧 list 形态的写法，勿回退）
local function BuildThemeTemplate(themeData)
    if not themeData then
        return nil
    end
    local colors = {}
    for key, colorStr in pairs(themeData.Colors or table.empty) do
        colors[key] = XUiHelper.Hexcolor2Color(colorStr)
    end
    local backgrounds = {}
    for key, path in pairs(themeData.Backgrounds or table.empty) do
        backgrounds[key] = path
    end
    local effects = {}
    for key, path in pairs(themeData.Effects or table.empty) do
        effects[key] = path
    end
    return {
        Colors = colors,
        Backgrounds = backgrounds,
        Effects = effects,
    }
end

function XUiMainSkinNode:InitTheme()
    self:_ForEachSystem("OnInitTheme")
    for _, panel in ipairs(self.Panels) do
        self:_SafeCallMethod(panel, "InitTheme")
    end
end

---@param skinId number 当前装配/预览皮肤 Id（skin-keyed 取 ThemeData）
function XUiMainSkinNode:UpdateTheme(skinId)
    if not XTool.IsNumberValid(skinId) then
        return
    end
    -- dirty 守卫：同 skinId 不重复刷主题（重进主界面 OnEnable 与 _PlayReenterFlow 各调一次，第二次命中 no-op）
    if self._LastThemeSkinId == skinId then
        return
    end
    self._LastThemeSkinId = skinId
    local themeTemplate = BuildThemeTemplate(XMVCA.XMainUiSkin:ExGetThemeData(skinId))
    -- 皮肤 id 配表缺行（表不同步脏数据，错误日志已由源处 GetMainUiSkin 打出）或主题行缺失
    -- → 退默认皮肤主题：与 V7P0:GetCurSkinId 建 prefab 的兜底对称，防壳已兜默认皮而主题静默 missing
    if not themeTemplate then
        themeTemplate = BuildThemeTemplate(XMVCA.XMainUiSkin:ExGetThemeData(XMVCA.XMainUiSkin:ExGetDefaultSkinId()))
    end
    self:_ForEachSystem("OnUpdateTheme", themeTemplate)
    for _, panel in ipairs(self.Panels) do
        self:_SafeCallMethod(panel, "UpdateTheme", themeTemplate)
    end
end

function XUiMainSkinNode:OnSkinSyncChange(skinId)
    -- System 皮肤同步变更钩子（非主题相关响应）；主题刷新走 UpdateTheme 内的 OnUpdateTheme
    self:_ForEachSystem("OnSkinSyncChange", skinId)
    self:UpdateTheme(skinId)
end

---取特例皮肤特殊 Theme 配置（node 方便接口，特例 panel 经 RootUi.SkinNode:GetThemeExtra() 拿）
---@param skinId number? 不传则用 Parent:GetCurSkinId()（XUiMain 封装的装配皮肤）
---@return table|nil 无特殊配置返 nil（合法空态）
function XUiMainSkinNode:GetThemeExtra(skinId)
    return XMVCA.XMainUiSkin:ExGetThemeExtra(skinId or self.Parent:GetCurSkinId())
end

---按控件登记项反查它所在的 XUiTheme 与颜色组下标（供运行时动态建控件后补登记用；未登记返回 nil）
---@param graphic MaskableGraphic
---@return XUiTheme|nil, number|nil
function XUiMainSkinNode:FindThemeColorGroup(graphic)
    for _, panel in ipairs(self.Panels) do
        local theme = panel:GetUiTheme()
        if theme then
            for g = 0, theme.ThemeColors.Count - 1 do
                local items = theme.ThemeColors[g].ItemList
                for i = 0, items.Count - 1 do
                    if items[i] == graphic then
                        return theme, g
                    end
                end
            end
        end
    end
    return nil
end

-- ============================================================
-- 公告 / CG（业务重载点，子类可覆写）
-- ============================================================

--- 每次返回主界面检查是否需要弹出公告
function XUiMainSkinNode:UpdateNotice()
    if self:GetSystem("MenuState"):IsShowTerminal() or XLoginManager.IsFirstOpenMainUi()
            or self.InterceptNotice then
        return
    end
    XDataCenter.NoticeManager.RequestInGameNotice(function()
        if XLuaUiManager.GetTopUiName() == "UiMain" then
            XDataCenter.NoticeManager.AutoOpenInGameNotice()
        end
    end)
end

function XUiMainSkinNode:TryPlayCG(fashionId, id)
    local videoId = XMVCA.XFavorability:CheckCGBoardAct(id)

    if XTool.IsNumberValidEx(videoId) then
        self.CG:PlayCG(videoId)
    end
end

-- 视频播放器状态判断不放在皮肤层：归 XUiPanelCharacterCG:OnVideoPlay/OnVideoStop（面板自己持有播放器与播放延迟），
-- XUiMain:OnNotify 只做 C# → 面板的转交（详见其职责注释）
return XUiMainSkinNode
