local XUiActivityNilStub = require("XUi/XUiActivityCenter/Common/XUiActivityNilStub")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")
-- XUiNode 为框架全局变量（XUiNode.lua 无 return），直接引用，勿 local require（详见 XUiActivityComponentBase 注释）

---@class XUiActivityEntryBase : XUiNode
---Entry 是 XUiNode 子类：挂载到 Center.PanelEmptyContent 节点下（Entry 专用锚点，与子 Prefab 容器 PanelLoadPrefab/PanelLoadPrefab1 分离），复用 XUiNode 完整父子链生命周期。
---- 私有 Comp 通过 _AddComp 创建，parent=self（Entry），随 Entry Release 自动级联清理。
---- subPrefabGo 由 Center 异步加载传入；为 nil 时 Entry 走纯共享组件路线（基类不读 subPrefabGo 字段）。
local XUiActivityEntryBase = XClass(XUiNode, "XUiActivityEntryBase")

---XUiNode 已在 InitNode 末尾自动 Open→CallStart→OnStart，故所有初始化挪到 OnStart。
---@param config XTableActivityCenter 主表整行
---@param subPrefabGo UnityEngine.GameObject|nil 子 Prefab 实例（无 Prefab 活动为 nil）
---@param entryParams table|nil
function XUiActivityEntryBase:OnStart(config, subPrefabGo, entryParams)
    self.RootUi = self.Parent     -- XUiActivityCenter（与历史字段名兼容，业务代码继续用 RootUi）
    self.Config = config
    self.SubPrefabGo = subPrefabGo
    self._IsReleased = false
    self._Components = {}         -- Entry 私有组件 name → comp
    self._UpdateableComps = {}    -- 参与每帧心跳的私有组件列表

    -- Entry 的 XUiNode ui 参数就是 subPrefabGo（或无 Prefab 时的 EntryAnchor 空 GO），
    -- XUiNode:InitNode 已对 self 反射过 subPrefabGo 上的 UiObject，此处无需重复调用 InitUiClass

    -- 标题区默认文本：子 prefab 自带标题时统一填主表 Name/ShortDes（原共享 Name 组件 Refresh 逻辑的 Entry 侧平移）；
    -- 放在子类 _InitComponents 之前，子类可继续覆盖文本/显隐（艺术名图、隐藏标题等以子类为准）
    self:_ApplyTitleConfig()

    self:_InitComponents()        -- ① 创建 Entry 私有组件
    self:OnInitContent()          -- ② 驱动主面板共享区域
    self:_ResetFuncBtnState()     -- ③ 重置共享功能按钮默认状态
    self:OnInitFuncBtn()          -- ④ 子类驱动功能按钮
    self:OnInitExtra(entryParams) -- ⑤ 子类扩展
end

--region 生命周期（沿用 XUiNode 父子链）

---兼容旧调用：Show 转发到 XUiNode.Open
function XUiActivityEntryBase:Show()
    self:Open()
end

---兼容旧调用：Hide 转发到 XUiNode.Close
function XUiActivityEntryBase:Hide()
    self:Close()
end

---兼容旧调用：Dispose 转发到 XUiNode.Release。入口防重入：第二次 Dispose 进入 XUiNode.Release 时
---会 ipairs(self._ChildNodes) —— 此时 _ChildNodes 已 nil，会在抵达 OnRelease 的 _IsReleased 守卫前崩
function XUiActivityEntryBase:Dispose()
    if self._IsReleased then return end
    XUiNode.Release(self)
end

---Release 入口防重入：Center 切活动时直调 entry:Release()（XUiActivityCenter:193/200）已释放一次，
---但 XUiNode.Release 不从父 _ChildNodes 摘除自身，关面板时 XLuaUi 父链 ReleaseChildNodes 会再 Release 一次，
---二次进入 ReleaseChildNodes 的 ipairs(self._ChildNodes) 时 _ChildNodes 已 nil → 崩。守卫挡在最前。
function XUiActivityEntryBase:Release()
    if self._IsReleased then return end
    XUiNode.Release(self)
end

---Entry 在 Center 激活 PanelFullContent 之前创建（子 Prefab 加载回调内），父链不可见属本模块设计态；
---仅节点自身被关（activeSelf=false）才交回框架诊断
function XUiActivityEntryBase:_CheckUIActive()
    if self.GameObject.activeSelf then return end
    XUiNode._CheckUIActive(self)
end

---XUiNode 钩子：节点 Enable（Show/Open 后触发）
---注册要读的子表 + 子类内容初始化推数 + 播放入场动画
---缓存复用的 Entry 会走第二次 Open：Close 时 OnHideContent 已把共享按钮反注册，
---这里按 OnStart 的顺序把一次性交互初始化补一遍（OnInitContent → _ResetFuncBtnState → OnInitFuncBtn），
---否则切回的 Entry 点 Goto/任务/商店按钮没反应；且 _ResetFuncBtnState 不补会让共享按钮的默认显隐
---停在上一个活动的状态（SkipTo 有无不同时："前往"按钮消失、或留一个 skipId=0 点了没反应的死按钮），
---组件 Refresh 只改状态/红点，不纠正显隐。
---前提：这些钩子必须幂等（创建型初始化请挪到构造期的 _InitComponents 里）
function XUiActivityEntryBase:OnEnable()
    self:OnRegisterTables()
    if self._HasShownOnce then
        self:OnInitContent()
        self:_ResetFuncBtnState()
        self:OnInitFuncBtn()
    end
    self._HasShownOnce = true
    self:OnShowContent()
    self:_PlayEnableAnimation()
end

---入场动画名：默认 "Enable"；子类 override 可返回自定义动画名，返回空则不播放
---@return string|nil
function XUiActivityEntryBase:OnGetEnableAnimation()
    return "Enable"
end

---@param _config table
---@return number|nil
function XUiActivityEntryBase.GetListLeftTime(_config)
end

---先显式判断动画节点存在再播（prefab 无 Animation/<名> 时间线或未激活则静默跳过）；播放异步，不阻塞后续逻辑
function XUiActivityEntryBase:_PlayEnableAnimation()
    local animName = self:OnGetEnableAnimation()
    if string.IsNilOrEmpty(animName) then
        return
    end
    if not self:GetTimelineTransform(animName) then
        return
    end
    self:PlayAnimation(animName)
end

---XUiNode 钩子：节点 Disable（Hide/Close 后触发）
---子类内容隐藏清理
function XUiActivityEntryBase:OnDisable()
    self:OnHideContent()
end

---XUiNode 钩子：节点 Release（Center 调 entry:Release / 父链 ReleaseChildNodes 时触发）
---这里做 Entry 业务清理；私有 Comp 由 XUiNode.Release → ReleaseChildNodes 自动级联，无需手动遍历
function XUiActivityEntryBase:OnRelease()
    -- 防重入：不能用 IsValid —— XUiNode:Release 调本钩子前已置 _StateFlag = Release，IsValid 已返回 false
    if self._IsReleased then return end
    self._IsReleased = true

    -- 先把私有 Comp 字段替换为 NilStub：进入本函数时，私有 Comp 已被 XUiNode:Release 的 ReleaseChildNodes 释放，
    -- self.XxxComp 仍指向 GameObject=nil 的死对象。先挡掉，子类 OnDisposeExtra 才能安全访问。
    if self._Components then
        for name in pairs(self._Components) do
            self[name] = XUiActivityNilStub
        end
    end

    self:OnDisposeExtra()

    -- GameObject/Transform/Parent 由 XUiNode:Release 在本函数返回后置 nil。
    self._Components = nil
    self._UpdateableComps = nil

    self.RootUi = nil
    self.Config = nil
    self.SubPrefabGo = nil
end

--endregion

--region 虚方法（子类 override）

---子 Prefab 实际加载路径：类级静态方法，基类默认返回主表 Prefab 列。
---子类 override 改写来源（如签到类经 Welfare→SignIn 两级跳取 SignIn.PrefabPath）。
---必须静态：Entry 实例在子 Prefab 加载回调里才创建，晚于本方法调用，实例方法拿不到时机
---@param config table 主表整行
---@return string|nil prefab 资源路径，nil=无 Prefab
function XUiActivityEntryBase.GetSubPrefabPath(config)
    return config.Prefab
end

---内容层选择：类级静态（Entry 实例晚于锚点决策创建，时机约束同 GetSubPrefabPath）。
---直接读主表 LoadLayer 列（原列名 IsPopup，2026-10-29 改名；语义=内容层枚举，取值见 XActivityCenterEnum.ContentLayer）；
---0/空兼容旧布尔语义归一化为常规内容层，未知值报错后按常规内容层兜底，防配错静默挂错层
---@param config table 主表整行
---@return number 内容层（XActivityCenterEnum.ContentLayer）
function XUiActivityEntryBase.GetContentLayer(config)
    local ContentLayer = XActivityCenterEnum.ContentLayer
    local layer = config.LoadLayer
    if not layer or layer == ContentLayer.Content then
        return ContentLayer.Content
    end
    if layer ~= ContentLayer.Popup and layer ~= ContentLayer.FullContent3 and layer ~= ContentLayer.RightContent then
        XLog.Error("XUiActivityEntryBase.GetContentLayer 主表 LoadLayer 配了未知内容层: "
            .. tostring(layer) .. ", Id=" .. tostring(config and config.Id))
        return ContentLayer.Content
    end
    return layer
end

---初始化主面板共享区域（只做 RegisterClick 等初始化绑定，不驱动刷新）
function XUiActivityEntryBase:OnInitContent()
    self:GetCommonComp("GotoBtn"):RegisterClick(self, self._OnGotoClick)
end

---初始化功能按钮默认状态：共享按钮会被不同 Entry 复用，必须在每次 Entry 初始化时重置
function XUiActivityEntryBase:_ResetFuncBtnState()
    self:GetCommonComp("GotoBtn"):Show(XTool.IsNumberValid(self.Config.SkipTo))
    self:GetCommonComp("FuncBtnTask"):Show(false)
    self:GetCommonComp("FuncBtnShop"):Show(false)
end

---初始化功能按钮扩展：子类 override 设置任务/商店显隐与点击
function XUiActivityEntryBase:OnInitFuncBtn()
end

---标题区默认文本：子 prefab 根 UiObject 注册了 TxtActivityName/TxtActivityInfo 时，统一填主表字段
---（原 XUiActivityNameComponent:Refresh 的 TxtTitle/TxtInfo 赋值逻辑平移；无标题字段的活动为合法空态，跳过）
---注意：只赋值不改变节点显隐，显隐/名图策略由各子类 _InitComponents 或 prefab 决定
function XUiActivityEntryBase:_ApplyTitleConfig()
    local cfg = self.Config
    if not cfg then
        return
    end
    local nameText = self.TxtActivityName
    if not nameText then
        nameText = self:_FindLegacyTitleText("TxtActivityName")
    end
    if nameText then
        nameText.text = cfg.Name or ""
    end
    local infoText = self.TxtActivityInfo
    if not infoText then
        infoText = self:_FindLegacyTitleText("TxtActivityInfo")
    end
    if infoText then
        infoText.text = cfg.ShortDes or ""
    end
end

---旧子 prefab 尚未把标题节点注册进根 UiObject 时，按模块约定路径兜底取文本节点（只兜底文本，不接管显隐/名图）；
---子 prefab 补完 UiObject 注册后自动走反射，此兜底可随时删除
---@param nodeName string
---@return UnityEngine.UI.Text|nil
function XUiActivityEntryBase:_FindLegacyTitleText(nodeName)
    local root = self.SubPrefabGo and self.SubPrefabGo.transform
    if not root then
        return nil
    end
    local tr = root:Find("GridPlayer/PanelTitle2/" .. nodeName)
    if not tr then
        tr = root:Find("GridPlayer/PanelTitle/" .. nodeName)
    end
    if not tr then
        return nil
    end
    return tr:GetComponent(typeof(CS.UnityEngine.UI.Text))
end

---子类扩展：操作子 Prefab 绑定字段
function XUiActivityEntryBase:OnInitExtra()
end

---Entry 打开时注册要读的子表（OnEnable 时机，先于 OnShowContent/OnRefreshExtra）
---注意：每次 Open（切活动 / 重新进面板）都会触发，子类内的 RegisterSubTables 必须保证幂等
function XUiActivityEntryBase:OnRegisterTables()
end

---Entry 显示时子类扩展
function XUiActivityEntryBase:OnShowContent()
end

---Entry 隐藏时子类清理
function XUiActivityEntryBase:OnHideContent()
    -- 带 self 反注册：共享按钮的回调槽可能已经被下一个 Entry 接管，非持有者不得摘除
    self:GetCommonComp("GotoBtn"):UnregisterClick(self)
    self:GetCommonComp("FuncBtnTask"):UnregisterClick(self)
    self:GetCommonComp("FuncBtnShop"):UnregisterClick(self)
end

---Entry Release 时子类清理
---XUiNode:Release 会调用 XTool.ReleaseUiObjectIndex(self)，子类无需重复调用
function XUiActivityEntryBase:OnDisposeExtra()
end

---刷新子 Prefab 专属内容
function XUiActivityEntryBase:OnRefreshExtra()
end

---每帧心跳：由 Center._OnUpdate 驱动，下沉到参与心跳的 Entry 私有组件
---@param dt number 距上帧秒数
function XUiActivityEntryBase:OnUpdate(dt)
    if not self:IsValid() then return end
    for _, comp in ipairs(self._UpdateableComps) do
        comp:TryUpdate(dt)
    end
    self:OnUpdateExtra(dt)
end

---子类扩展：每帧自定义逻辑
function XUiActivityEntryBase:OnUpdateExtra(dt)
end

---红点刷新子类扩展
function XUiActivityEntryBase:OnRefreshExtraRedPoint()
end

---@deprecated 红点已迁移到 XActivityRedNode<Name>（在 Entry/RedNode 目录），本静态方法保留作过渡兼容占位。
---@param config table 主表整行
---@return boolean
function XUiActivityEntryBase.CheckEntryRedPoint(config)
    return false
end

---完成态刷新子类扩展
function XUiActivityEntryBase:OnRefreshExtraComplete()
end

---开放状态刷新子类扩展
function XUiActivityEntryBase:OnRefreshExtraOpenStatus()
end

--endregion

--region Entry 私有组件管理

---虚方法：子类在此调 _AddComp 创建 Entry 私有组件
function XUiActivityEntryBase:_InitComponents()
end

---Add 风格创建组件，xpcall 兜底，挂公开字段 self[name]
---parent=self（Entry 自身），私有 Comp 作为 XUiNode child 挂 Entry._ChildNodes，
---享受 XUiNode 完整生命周期，Entry Release 时自动级联清理
---@param name string 组件名（应避开 Center 8 个共享组件名）
---@param cls table 组件类
---@param needUpdate boolean 是否参与每帧心跳
---@param ui UnityEngine.Transform/GameObject/XUiObject 组件根节点
function XUiActivityEntryBase:_AddComp(name, cls, needUpdate, ui)
    local ok, comp = xpcall(cls.New, debug.traceback, ui, self)
    if not ok then
        XLog.Error("XUiActivityEntryBase:_AddComp 创建组件 '" .. name .. "' 失败: " .. tostring(comp))
        comp = XUiActivityNilStub
    end
    if comp.SetCompName then comp:SetCompName(name) end
    self._Components[name] = comp
    self[name] = comp
    if needUpdate and comp ~= XUiActivityNilStub then
        self._UpdateableComps[#self._UpdateableComps + 1] = comp
    end
end

---获取 Entry 私有组件
function XUiActivityEntryBase:GetComp(name)
    if not self:IsValid() then return XUiActivityNilStub end
    local comp = self._Components[name]
    if not comp then
        XLog.Error("XUiActivityEntryBase:GetComp 组件不存在: " .. tostring(name))
        return XUiActivityNilStub
    end
    return comp
end

---获取 Center 共享组件
function XUiActivityEntryBase:GetCommonComp(name)
    if not self:IsValid() or not self.RootUi then return XUiActivityNilStub end
    return self.RootUi:GetComp(name)
end

--endregion

--region 非虚方法（基类通用）

function XUiActivityEntryBase:_OnGotoClick()
    local config = self.Config
    local skipId = config and config.SkipTo or 0
    if skipId > 0 then
        XFunctionManager.SkipInterface(skipId)
    end
end

---刷界面：由 Center._RefreshCurrent 驱动
function XUiActivityEntryBase:Refresh(activityId)
    if not self:IsValid() then return end
    -- 循环里调子组件/子类实现，逐个 xpcall 兜底，防一个崩了中断后续刷新
    for _, comp in pairs(self._Components) do
        local ok, err = xpcall(comp.Refresh, debug.traceback, comp, activityId)
        if not ok then XLog.Error("[Entry:Refresh] comp:Refresh err: " .. tostring(err)) end
    end
    local ok, err = xpcall(self.OnRefreshExtra, debug.traceback, self)
    if not ok then XLog.Error("[Entry:Refresh] OnRefreshExtra err: " .. tostring(err)) end
    local ok2, err2 = xpcall(self.OnRefreshExtraRedPoint, debug.traceback, self)
    if not ok2 then XLog.Error("[Entry:Refresh] OnRefreshExtraRedPoint err: " .. tostring(err2)) end
end

--endregion

--region 公共接口

function XUiActivityEntryBase:IsTimeOpen()
    return XMVCA.XActivityCenter:ExCheckInTime(self.Config.Id)
end

function XUiActivityEntryBase:IsCompleted()
    return XMVCA.XActivityCenter:ExCheckIsClear(self.Config.Id)
end

function XUiActivityEntryBase:GetTimeType()
    return self.Config.TimeType
end

--endregion

return XUiActivityEntryBase
