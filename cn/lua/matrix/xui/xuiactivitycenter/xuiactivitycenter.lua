local XUiPanelActivityList = require("XUi/XUiActivityCenter/Comp/XUiPanelActivityList")

-- 组件 require
local XUiActivityGotoBtnComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityGotoBtnComponent")
local XUiActivityConditionComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityConditionComponent")
local XUiActivityRewardListComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityRewardListComponent")
local XUiActivityFuncBtnTaskComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityFuncBtnTaskComponent")
local XUiActivityFuncBtnShopComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityFuncBtnShopComponent")
local XUiActivityBgComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityBgComponent")
local XUiActivityHelpComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityHelpComponent")

-- NilStub：空操作单例，面板销毁或组件不存在时的安全兜底
local XUiActivityNilStub = require("XUi/XUiActivityCenter/Common/XUiActivityNilStub")

-- Entry 加载器（查登记表路径 → require；基类走固定地址）与模块枚举（内容层单一源）
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")
local XUiActivityEntryLoader = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryLoader")
local XUiActivityEntryBase = XUiActivityEntryLoader.GetBase()
local ContentLayer = XActivityCenterEnum.ContentLayer
local XUiActivityEntryFestivalBase = XUiActivityEntryLoader.GetFestivalBase()

-- 切换活动列表项时播放的面板级切换动画节点名（界面根节点下的 Animation/QieHuan）
local ACTIVITY_SWITCH_ANIMATION_NAME = "QieHuan"

-- 子 Prefab 加载缓存策略（A/B 对比开关，结论确定后收敛为单一策略）：
--   None  = 现状：切活动即销毁实例；Prefab 资源靠 XLoaderUtil 在面板存活期内按 url 缓存
--   Asset = 只缓存资源：面板销毁时保留模块加载器，已加载的 Prefab 跨面板常驻，实例仍每次重建
--   Go    = 缓存实例：切活动只隐藏不销毁，切回直接复用实例（省 Instantiate 与组件重建）
local LoadCacheMode = {
    None = 0,
    Asset = 1,
    Go = 2,
}

-- 对比实验期间默认沿用现状，避免未经数据验证就改变线上内存画像
local DEFAULT_LOAD_CACHE_MODE = LoadCacheMode.None
local SUB_PREFAB_LOADER_MODULE = "UiActivityCenter"

-- Entry 缓存档位（现状/对比开关）：0=不缓存（切走即 Release + 销毁子 Prefab）；
-- 正数=最多保留几个隐藏 Entry（超出按装入顺序驱逐最旧）；math.huge=本次面板存续期全留。
-- 缓存的 Entry 走 Close 隐藏、不 Release：省掉切回的 cls.New + 组件构建 + 子 Prefab 加载，
-- 代价是这些 Entry 的 Lua 表、GO/组件与贴图引用常驻到面板关闭。
-- 取 3：常见玩法是 3 个页签来回切，3 页签恰好被覆盖（实测切页签均值 131ms → 73ms）；
-- 内存代价实测可忽略（贴图零增量、Lua 稳态差 <200KB，峰值无抬升），见 README 第 16 条。
local DEFAULT_ENTRY_CACHE_LIMIT = 3

-- XLoaderUtil 自带按 url 的引用计数（LoadAsync 加一、Unload 减一，减到 0 才释放），
-- 这里只补两件事：Unload 推到下一帧（缓存命中时回调先于计数），以及记住每个 loader
-- 还有多少未释放请求，避免面板关闭时把别人还在用的 loader 一起清掉。
local prefabUnloadQueue = {}
local prefabLoaderUsers = {}
local prefabLoaderRetained = {}
local prefabLoadersPendingClear = {}
local prefabUnloadScheduled = false

local function ChangePrefabLoaderCount(map, loader, delta)
    local count = (map[loader] or 0) + delta
    if count > 0 then
        map[loader] = count
    else
        map[loader] = nil
    end
end

local function FlushPrefabUnloadQueue()
    prefabUnloadScheduled = false
    local queue = prefabUnloadQueue
    prefabUnloadQueue = {}
    for i = 1, #queue do
        local item = queue[i]
        if CS.XLoaderUtil.HasModuleLoader(SUB_PREFAB_LOADER_MODULE)
            and CS.XLoaderUtil.GetModuleLoader(SUB_PREFAB_LOADER_MODULE) == item.Loader then
            item.Loader:Unload(item.Path)
        end
    end
    for loader in pairs(prefabLoadersPendingClear) do
        if (prefabLoaderUsers[loader] or 0) <= 0 and (prefabLoaderRetained[loader] or 0) <= 0 then
            prefabLoadersPendingClear[loader] = nil
            if CS.XLoaderUtil.HasModuleLoader(SUB_PREFAB_LOADER_MODULE)
                and CS.XLoaderUtil.GetModuleLoader(SUB_PREFAB_LOADER_MODULE) == loader then
                CS.XLoaderUtil.ClearModuleLoader(SUB_PREFAB_LOADER_MODULE)
            end
        end
    end
end

local function QueuePrefabUnload(loader, path)
    prefabUnloadQueue[#prefabUnloadQueue + 1] = { Loader = loader, Path = path }
    if not prefabUnloadScheduled then
        prefabUnloadScheduled = true
        XScheduleManagerPro.ScheduleNextFrame(FlushPrefabUnloadQueue)
    end
end

local function ReleasePrefabRequest(request)
    if request.Released then return end
    request.Released = true
    local owner = request.Owner
    if owner then
        owner._PrefabRequests[request] = nil
        if owner._SubPrefabRequests[request.Id] == request then
            owner._SubPrefabRequests[request.Id] = nil
        end
    end
    request.Owner = nil
    request.OnLoaded = nil
    request.Anchor = nil
    if not request.Retained then
        ChangePrefabLoaderCount(prefabLoaderUsers, request.Loader, -1)
    end
    if request.Acquired then
        QueuePrefabUnload(request.Loader, request.Path)
    end
end

local function NewPrefabRequest(owner, loader, path, id, token, onLoaded)
    local request = { Owner = owner, Loader = loader, Path = path, Id = id, Token = token, OnLoaded = onLoaded }
    owner._PrefabRequests[request] = true
    ChangePrefabLoaderCount(prefabLoaderUsers, loader, 1)
    return request
end

local XUiActivityCenter = XLuaUiManager.Register(XLuaUi, "UiActivityCenter")

-- 加载缓存策略枚举：对比探针与外部显式清理按此传值
XUiActivityCenter.LoadCacheMode = LoadCacheMode

--region 初始化

function XUiActivityCenter:OnAwake()
    self:BindExitBtns(self.BtnBack, self.BtnMainUi)
    self._IsDisposed = false
    self._SelectToken = 0   -- SelectActivity 异步竞态防护：每次选中递增，回调据 token 判过期
end

---打开活动中心入口
---@param tabType number|nil 页签类型(1/2/3)，跳具体活动时可传 nil
---@param activityId number|nil 活动 id，传入则反查页签并跳转具体 Entry
---@param entryParams table|nil
function XUiActivityCenter:OnStart(tabType, activityId, entryParams)
    self:_InitComponents()

    self._CurSelectActivityId = nil
    self._CurEntry = nil
    self._CurEntryId = nil
    self._SubPrefabMap = {}
    self._PrefabRequests = {}
    self._SubPrefabRequests = {}
    -- Entry 创建失败的 activityId：失败后不再自动重试，避免切页签/数据刷新反复重建同一个坏 Entry（每次都报错）
    -- 用户主动点击该活动时清除标记，允许重试（重打 AB/修好预制体后不必重开面板）
    self._FailedEntryIds = {}
    self._IsFestivalMode = false
    self._FestivalEntry = nil
    self._CurFestivalId = nil
    self._CurTab = nil
    self._LoadCacheMode = DEFAULT_LOAD_CACHE_MODE
    self._EntryCacheLimit = DEFAULT_ENTRY_CACHE_LIMIT
    self._CachedEntries = {}      -- activityId → 隐藏的 Entry（未 Release）
    self._EntryCacheOrder = {}    -- 装入顺序（驱逐时取最旧）

    local targetTab
    local resumeState = self._ResumeState
    self._ResumeState = nil
    if XTool.IsNumberValid(activityId) then
        -- 显式 activityId 优先：反查页签，庆典行会反查到庆典页签
        local resolvedTabType = self._Control:GetTabTypeByActivityId(activityId)
        targetTab = resolvedTabType and self.ListPanel:GetTabByType(resolvedTabType) or nil
        if not targetTab then
            -- 目标活动已不在任何页签（完成隐藏/未开放）：落到初始（即最高优先级）页签
            targetTab = self.ListPanel:GetInitialTab()
            activityId = nil
        end
    elseif XTool.IsNumberValid(tabType) then
        targetTab = self.ListPanel:GetTabByType(tabType) or self.ListPanel:GetInitialTab()
    else
        --- 无显式目标：优先还原战斗前页签
        --- 显式 tabType / activityId 入口各自按其目标走
        if resumeState and XTool.IsNumberValid(resumeState.TabType) then
            targetTab = self.ListPanel:GetTabByType(resumeState.TabType)
            if targetTab and XTool.IsNumberValid(resumeState.ActivityId) then
                activityId = resumeState.ActivityId
            end
        end
        targetTab = targetTab or self.ListPanel:GetInitialTab()
    end

    self._CurActivityId = activityId
    self._InitialEntryParams = activityId and entryParams and { [activityId] = entryParams }
    if targetTab then
        self.ListPanel:SelectTab(targetTab, activityId)
    else
        self:ShowEmptyContent()
    end
    -- OnStart 时 Red GO 已就绪（OnEnable 时可能未实例化被 UObjIsNil 误判），补注册 tab 红点
    self.ListPanel:RefreshTabRedPoints()
end

function XUiActivityCenter:OnEnable()
    self:_StartTimer()
    self:_RefreshOnEvent()
    -- 必须在 _RefreshOnEvent 之后调用：RefreshTabRedPoints 会先更新页签按钮的显隐状态，
    -- 动画队列按 timeline.activeInHierarchy 筛选可见页签，前置调用会漏播或误播隐藏页签
    self.ListPanel:PlayTabEnableAnimations()
end

function XUiActivityCenter:OnDisable()
    self:_StopTimer()
end


---@return table|nil
function XUiActivityCenter:OnReleaseInst()
    if not self.ListPanel then return nil end
    return { TabType = self.ListPanel:GetCurTabType(), ActivityId = self._CurSelectActivityId }
end

---@param value table|nil OnReleaseInst 的返回值
function XUiActivityCenter:OnResume(value)
    self._ResumeState = value
end

function XUiActivityCenter:OnDestroy()
    self._IsDisposed = true
    self:_StopTimer()
    self:_InvalidatePendingPrefabRequests()

    -- Entry 已是 XUiNode child，挂 self._ChildNodes，由 XLuaUi:OnDestroyUi → DestroyChildNodes
    -- 与 XLuaUi:OnReleaseUi → ReleaseChildNodes 级联清理；这里只清理当前 Entry 引用
    -- 缓存里的隐藏 Entry 要在销毁子 Prefab GO 之前先 Release，否则它们的 Close/Release 会摸到已销毁节点
    self:_ClearEntryCache()
    self._CurEntry = nil
    self._CurEntryId = nil
    self._FestivalEntry = nil
    self._CurFestivalId = nil
    self._IsFestivalMode = false

    -- Destroy sub prefabs（独立 GO，非 XUiNode child）
    for id, go in pairs(self._SubPrefabMap) do
        if go then CS.UnityEngine.Object.Destroy(go) end
        if self._LoadCacheMode ~= LoadCacheMode.Asset then
            self:_ReleaseSubPrefabRequest(id)
        else
            local request = self._SubPrefabRequests and self._SubPrefabRequests[id]
            if request then
                -- Asset 档：请求不再算在用，资源留在 loader 里等显式 ClearLoadCache
                request.Retained = true
                request.Released = true
                request.Owner = nil
                request.OnLoaded = nil
                request.Anchor = nil
                self._PrefabRequests[request] = nil
                self._SubPrefabRequests[id] = nil
                ChangePrefabLoaderCount(prefabLoaderUsers, request.Loader, -1)
                ChangePrefabLoaderCount(prefabLoaderRetained, request.Loader, 1)
            end
        end
    end
    self._SubPrefabMap = {}

    -- 公开字段替换为 NilStub（面板销毁后直接访问也安全）
    -- 组件本身不再手动 Dispose：parent=self 已挂为 XLuaUi child，由 XLuaUi 父子链 ReleaseChildNodes 统一释放
    -- （XUiActivityComponentBase:Release 带防重入，避免双释放）
    for name, _ in pairs(self._Components) do
        self[name] = XUiActivityNilStub
    end
    self._Components = nil
    self._UpdateableComps = nil

    -- 释放异步子 Prefab 加载器模块（XLoaderUtil 模块加载器常驻，需显式清理避免资源积压）
    -- Asset 缓存模式例外：故意保留加载器，让已加载的 Prefab 资源跨面板常驻（下次开面板命中缓存）
    if self._LoadCacheMode ~= LoadCacheMode.Asset then
        local loader = CS.XLoaderUtil.HasModuleLoader(SUB_PREFAB_LOADER_MODULE)
            and CS.XLoaderUtil.GetModuleLoader(SUB_PREFAB_LOADER_MODULE)
        if loader then
            if (prefabLoaderUsers[loader] or 0) > 0 or (prefabLoaderRetained[loader] or 0) > 0 then
                prefabLoadersPendingClear[loader] = true
            else
                self:ClearLoadCache()
            end
        end
    end
end

--endregion

--region 事件

function XUiActivityCenter:OnGetEvents()
    return {
        XEventId.EVENT_ACTIVITY_INFO_UPDATE,
        XEventId.EVENT_ACTIVITY_ON_RESET,
        XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH,
    }
end

XUiActivityCenter.OnGetLuaEvents = XUiActivityCenter.OnGetEvents

function XUiActivityCenter:OnNotify(evt, ...)
    if evt == XEventId.EVENT_ACTIVITY_INFO_UPDATE
    or evt == XEventId.EVENT_ACTIVITY_ON_RESET
    or evt == XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH then
        self:_RefreshOnEvent()
    end
end

---数据事件/OnEnable 统一刷新入口：页签显隐/红点 → 当前页签刷新（列表或庆典页）
function XUiActivityCenter:_RefreshOnEvent()
    -- 事件驱动刷新前显式失效活动查询帧缓存：条件/完成态可能在同一帧内同步变化
    XMVCA.XActivityCenter:ExInvalidateActivityQueryCache()
    local autoSwitched = self.ListPanel:RefreshTabRedPoints()
    if autoSwitched then return end
    if self._CurTab then
        self._CurTab:Refresh(self)
    end
end

---判断活动是否在给定列表里（列表来自 Control:GetTabActivities）
---@param activities table activityConfig 列表
---@param activityId number|nil
---@return boolean
function XUiActivityCenter:_IsActivityInList(activities, activityId)
    if not XTool.IsNumberValid(activityId) then return false end
    for i = 1, #activities do
        if activities[i].Id == activityId then return true end
    end
    return false
end

---当前选中的活动是否仍在当前页签的可见列表里（被 CompleteShowType=2 隐藏后返回 false）
---@return boolean
function XUiActivityCenter:_IsCurSelectActivityVisible()
    local id = self._CurSelectActivityId
    if not XTool.IsNumberValid(id) then return false end

    local tabType = self.ListPanel:GetCurTabType()
    if not XTool.IsNumberValid(tabType) then return false end
    return self:_IsActivityInList(self._Control:GetTabActivities(tabType), id)
end

--endregion

----------public----------

--region 控制器访问

---获取本面板绑定的 XActivityCenterControl（XLuaUi:BindControl 已绑定，面板存活期间必有效）
---供 Entry 子类调用通用单表加载器（GetSubTableRow），避免 Entry 直接读 self.RootUi._Control 私有字段
---@return XActivityCenterControl
function XUiActivityCenter:GetControl()
    return self._Control
end

---活动中心统一红点入口：直接 delegate 到 Agency 红点树
---（旧实现里的 configRedPoint / entryRedPoint 分别计算已在 Agency 红点树 IsRed() 内部合并）
---@param activityId number
---@return boolean
function XUiActivityCenter:IsActivityRedPointShow(activityId)
    return XMVCA.XActivityCenter:ExIsActivityRedPointShow(activityId)
end

--endregion

--region 选中活动

---【公开-用户意图】用户在列表点击某个活动 → 切换选中
---职责：防抖（同选中态不重复处理）+ 委托 _EnsureSelected
---注意：仅供 UI 点击入口调用；内部/系统触发的自动定位一律走 _EnsureSelected，避免防抖误伤
---@param activityId number
---Entry 创建失败的活动 id 集合（读写统一走这里，避免散落索引时 nil 崩）
---@return table<number, boolean>
function XUiActivityCenter:_GetFailedEntryIds()
    if not self._FailedEntryIds then
        self._FailedEntryIds = {}
    end
    return self._FailedEntryIds
end

---@param activityId number
function XUiActivityCenter:SelectActivity(activityId)
    local failedIds = self:_GetFailedEntryIds()
    -- 用户主动点击 = 允许重试：清掉失败标记（重打 AB/修好预制体后不必重开面板）
    local wasFailed = failedIds[activityId]
    failedIds[activityId] = nil
    if activityId == self._CurSelectActivityId and not wasFailed then
        -- 同 id：不取消选中，强制重设选中态防 Btn 视觉 toggle（XUiButtonGroup 点击同按钮 toggle Normal）
        self.ListPanel:RefreshSelectState(activityId)
        return
    end
    self:_EnsureSelected(activityId)
end

---【内部-状态同步】确保 activityId 被完整地"选上"（列表选中态 + Entry 就绪 + 数据刷新）
---不管当前 _CurSelectActivityId 是不是同一个，都保证以下三件事到位：
---  1. 列表 UI 选中态与 activityId 一致
---  2. Entry 实体存在且就绪（同活动不重建；异活动异步加载并切换）
---  3. 组件/Entry 数据被刷新一次
---场景：首开面板、跳出去回来、页签自动切换、异步加载回调切回、外部跳转定位到某活动
---短路判定用 _CurEntryId 而非 _CurSelectActivityId：只有 Entry 实体已就绪时才敢跳过重建；
---_CurSelectActivityId 只表示"意图"（可能领先于实际就绪状态），用它做短路会漏掉未就绪的场景
---@param activityId number
function XUiActivityCenter:_EnsureSelected(activityId)
    -- 切页签/跳转/回到界面等自动选中也算"已查看"：原先只有点 Grid 才标已读，自动选中的活动红点/NEW 常亮
    self:_MarkActivityViewed(activityId)

    -- 已确认创建失败的活动：自动/刷新触发一律不再重试，只落选中态 + 空内容。
    -- 否则每次切页签/数据刷新都会重新加载并构造同一个坏 Entry，日志与开销都反复出现。
    if self:_GetFailedEntryIds()[activityId] then
        self._CurSelectActivityId = activityId
        self._SelectToken = (self._SelectToken or 0) + 1
        self:_InvalidatePendingPrefabRequests()
        self.ListPanel:RefreshSelectState(activityId)
        self:ShowEntryEmptyContent()
        return
    end

    -- 同活动 & Entry 已就绪：不重建，只补齐"选中态 + 数据刷新"
    -- （原第二个守卫的逻辑，扩展到"跳出去回来、autoSwitch 回选原活动"这些新场景）
    if activityId == self._CurEntryId then
        self._CurSelectActivityId = activityId
        self._SelectToken = (self._SelectToken or 0) + 1   -- 让进行中的过期加载回调作废
        self:_InvalidatePendingPrefabRequests()
        self.ListPanel:RefreshSelectState(activityId)
        self:_RefreshCurrent(true)
        return
    end

    -- 异活动 or Entry 尚未就绪：走完整的异步创建/切换流程
    self._CurSelectActivityId = activityId
    self._SelectToken = (self._SelectToken or 0) + 1
    self:_InvalidatePendingPrefabRequests()
    local token = self._SelectToken

    -- 选中态立即落一次，不等 Entry 异步就绪：Entry（子 Prefab）加载要一两帧以上，
    -- 期间旧行仍亮、新行不亮 = 点击像没反应；慢入口（签到/抽卡这类大 Prefab）尤其明显
    self.ListPanel:RefreshSelectState(activityId)

    -- Entry 缓存命中：同步复用隐藏实例，省掉 cls.New + 组件构建 + 子 Prefab 加载
    local cachedEntry = self:_TakeCachedEntry(activityId)
    if cachedEntry then
        self:_SwitchToEntry(cachedEntry, activityId)
        return
    end

    -- 保留旧 Entry 引用，待新 Entry 就绪后再切换（避免加载空窗）
    self:_CreateEntryAsync(activityId, token, function(entry)
        -- 过期/销毁：丢弃本次 Entry（其子 Prefab go 由 LoadSubPrefab 的 token 校验保证未实例化，不在此销毁）
        if self._IsDisposed or token ~= self._SelectToken then
            self:_ReleaseEntry(entry)
            return
        end

        if not entry then
            -- Entry 创建失败：旧 Entry 仍是有效内容，按缓存档位收起（切回可复用），只清右侧内容区
            self:_StashEntry(self._CurEntry, self._CurEntryId)
            self._CurEntry = nil
            self._CurEntryId = nil
            self:GetComp("Bg"):ClearFullScreenBg()
            -- 只清右侧内容区：左侧列表必须保留（否则列表项/选中态都不再刷新）
            self:ShowEntryEmptyContent()
            return
        end

        self:_SwitchToEntry(entry, activityId)
    end)
end

---把目标 Entry 亮出来，旧 Entry 按缓存档位收起或释放
---@param entry XUiActivityEntryBase 目标 Entry（新建完成或从缓存取回）
---@param activityId number
function XUiActivityCenter:_SwitchToEntry(entry, activityId)
    local oldEntry = self._CurEntry
    local oldId = self._CurEntryId
    self._CurEntry = nil
    self._CurEntryId = nil

    -- 切换：旧 Entry 先 Close 走 OnHideContent 反注册共享按钮，再按缓存档位收起（或 Release 级联清理）+ 清背景
    if oldId and oldId ~= activityId then
        self:_StashEntry(oldEntry, oldId)
    end
    self:GetComp("Bg"):ClearFullScreenBg()

    self._CurEntryId = activityId
    self._CurEntry = entry
    self:_RestoreRightContent()
    -- 内容层必须在这里兜底切一次：Entry 所在层可能仍是上一个活动/庆典模式留下的关闭态，
    -- 而 Entry 构造（cls.New → InitNode 见 GO 已激活即 Open）与 Show 都在本回调内发生，
    -- 父层没先亮就会出现「子节点 X 显示后 activeInHierarchy 依旧为 false」（_CheckUIActive 误报）
    self:_ActivateContentLayer(activityId)
    entry:Show()
    -- 跳过 ListPanel：切活动的列表变化（选中态/NEW 标）已由 RefreshSelectState/RefreshActivityTag 定点处理，
    -- 这里全量刷只会把可视列表行整体重设一遍（名称/图标/限时标签/红点换绑），点击时表现为整列闪一下
    self:_RefreshCurrent(true)

    -- 已读标记只影响红点/NEW 标，不改变活动数据：不做第二次全量刷新（上面刚刷过共享组件与 Entry，
    -- 列表侧只走定点刷新）。页签红点需重算（tab 聚合受本活动影响），NEW 标只刷当前这一个活动，
    -- 不做全列表重算
    local isNewActivityReadChanged = XMVCA.XActivityCenter:ExMarkNewActivityRead(activityId)
    if isNewActivityReadChanged then
        self.ListPanel:RefreshTabRedPoints()
        self.ListPanel:RefreshActivityTag(activityId)
    end

    -- 刷新列表选中态
    self.ListPanel:RefreshSelectState(activityId)
    -- 仅在“已有旧活动 -> 切到另一个活动”时播切换动效：
    -- 首开进界面走根 AnimEnable，切回同一活动不重复播；等新 Entry Show/Refresh 完再播，避免旧内容先闪再切换
    if oldId and oldId ~= activityId then
        self:PlayAnimation(ACTIVITY_SWITCH_ANIMATION_NAME)
    end
end

---标记活动已查看（首亮 + 配置红点 + 业务红点已读）并刷新该 Grid 的 NEW 标；红点 GO 由红点树重算直接驱动
---节点没亮就整段跳过：_EnsureSelected 在刷新/回到界面/切页签时反复进入，未亮时无需写存档
---（首亮与业务红点各自内部还有"已读过就不写"的守卫，重复进入不会反复 SaveData）
---@param activityId number
function XUiActivityCenter:_MarkActivityViewed(activityId)
    local agency = XMVCA.XActivityCenter
    if not agency:ExIsActivityRedPointShow(activityId) then
        return
    end
    agency:ExMarkActivityFirstRead(activityId)
    self.ListPanel:RefreshActivityTag(activityId)
end

function XUiActivityCenter:GetCurSelectActivityId()
    return self._CurSelectActivityId
end

--endregion

--region 守护机制

function XUiActivityCenter:_Guard()
    if self._IsDisposed or not self.GameObject or not self.GameObject.activeSelf then
        XLog.Error("XUiActivityCenter 面板已关闭或未激活，调用无效")
        return false
    end
    return true
end

---释放 Entry：Close（走 OnDisable → OnHideContent 反注册共享按钮 callback）+ Release 整体 xpcall 隔离——
---Entry 子树深处的业务错误不打断 Center 的切换流程；失败时补标 _IsReleased，
---EntryBase.Release 入口守卫据此短路，防关面板父链级联对半释放 Entry 二次 Release；错误带完整栈落 Error
---@param entry XUiActivityEntryBase|nil
function XUiActivityCenter:_ReleaseEntry(entry)
    if not entry then return end
    local ok, err = xpcall(function()
        entry:Close()
        entry:Release()
    end, debug.traceback)
    if not ok then
        entry._IsReleased = true
        XLog.Error("XUiActivityCenter 释放 Entry 异常:\n" .. tostring(err))
    end
end

--endregion

---公开接口：获取组件（含守护逻辑）
---面板销毁 → 返回 NilStub（合法兜底，Rule 5）
---组件名不存在 → XLog.Error + 返回 NilStub（暴露 bug，Rule 5）
---@param name string 组件名
---@return XUiActivityComponent|NilStub
function XUiActivityCenter:GetComp(name)
    if self._IsDisposed then return XUiActivityNilStub end
    local comp = self._Components[name]
    if not comp then
        XLog.Error("XUiActivityCenter:GetComp 组件不存在: " .. tostring(name))
        return XUiActivityNilStub
    end
    return comp
end

---私有：Add 风格创建组件，xpcall 防止创建报错导致面板整体崩溃
---同时将组件挂为公开字段 self[name]，方便 RootUi.Bg 直接访问
---parent 固定注入为 self（XLuaUi），组件作为 XUiNode child 由父子链统一管理生命周期
---创建失败 → XLog.Error + 存 NilStub（该组件功能静默失效，但面板整体不受影响）
---@param name string 组件名
---@param cls table 组件类
---@param needUpdate boolean 是否参与每帧心跳（true 才加入 _UpdateableComps，OnUpdate 才会被驱动；频率另由组件 SetUpdateInterval 控制）
---@param ui UnityEngine.Transform/GameObject/XUiObject 组件根节点（XUiObject 反射后即 Transform）
function XUiActivityCenter:_AddComp(name, cls, needUpdate, ui)
    local ok, comp = xpcall(cls.New, debug.traceback, ui, self)
    if not ok then
        XLog.Error("XUiActivityCenter:_AddComp 创建组件 '" .. name .. "' 失败: " .. tostring(comp))
        comp = XUiActivityNilStub
    end
    if comp.SetCompName then comp:SetCompName(name) end
    self._Components[name] = comp
    self[name] = comp        -- 公开字段，方便 RootUi.Bg / RootUi.Tag 直接访问
    if needUpdate and comp ~= XUiActivityNilStub then
        self._UpdateableComps[#self._UpdateableComps + 1] = comp
    end
end

--region RootUi 方法（SubPrefab + 空状态）

-- 子 Prefab
function XUiActivityCenter:_InvalidatePendingPrefabRequests()
    if not self._PrefabRequests then return end
    for request in pairs(self._PrefabRequests) do
        if not request.IsAttached then
            ReleasePrefabRequest(request)
        end
    end
end

function XUiActivityCenter:_ReleaseSubPrefabRequest(id)
    if not self._SubPrefabRequests then return end
    local request = self._SubPrefabRequests[id]
    if request then ReleasePrefabRequest(request) end
end

local function OnSubPrefabLoaded(request, asset)
    if request.Released then return end
    local owner = request.Owner
    local callback = request.OnLoaded
    local anchor = request.Anchor
    local id = request.Id
    if owner._IsDisposed or not anchor or request.Token ~= owner._SelectToken then
        ReleasePrefabRequest(request)
        callback(nil)
        return
    end
    if not asset then
        XLog.Error("XUiActivityCenter:LoadSubPrefab 加载失败, path=" .. request.Path)
        ReleasePrefabRequest(request)
        callback(nil)
        return
    end
    if not owner._SubPrefabMap[id] then
        owner:_ActivateContentLayer(id)
        if request.Released or owner._IsDisposed or request.Token ~= owner._SelectToken then
            ReleasePrefabRequest(request)
            callback(nil)
            return
        end
        local go = CS.UnityEngine.Object.Instantiate(asset, anchor.transform)
        if request.Released or owner._IsDisposed or request.Token ~= owner._SelectToken then
            CS.UnityEngine.Object.Destroy(go)
            ReleasePrefabRequest(request)
            callback(nil)
            return
        end
        go.name = "SubPrefab_" .. id .. "[" .. go.name .. "]"
        if request.PutAtBottom then go.transform:SetAsFirstSibling() end
        owner._SubPrefabMap[id] = go
        request.IsAttached = true
        owner._SubPrefabRequests[id] = request
    else
        ReleasePrefabRequest(request)
    end
    request.OnLoaded = nil
    request.Anchor = nil
    callback(owner._SubPrefabMap[id])
end

---加载子 Prefab（异步）：加载完成通过 onLoaded(go) 回调
---无路径/缓存命中/加载失败/面板已销毁/token 过期均回调 nil
---@param id number 活动 id（用作子 Prefab 缓存 key）
---@param prefabPath string Prefab 资源路径
---@param token number SelectActivity 竞态 token（Instantiate 前校验，过期不实例化）
---@param onLoaded fun(go:UnityEngine.GameObject|nil) 加载完成回调
---@param layer number|nil 内容层（Entry.GetContentLayer，取值见 XActivityCenterEnum.ContentLayer）：Content/nil=常规内容区 PanelLoadPrefab1；Popup=弹窗全屏层 PanelLoadPrefab；FullContent3=第三层 PanelFullContent3 根直挂；RightContent=右栏槽位 PanelComContent/PanelLoadPrefab
function XUiActivityCenter:LoadSubPrefab(id, prefabPath, token, onLoaded, layer)
    if not self:_Guard() then onLoaded(nil); return end
    if not prefabPath or prefabPath == "" then onLoaded(nil); return end

    -- 缓存命中：直接回调复用（go 已存在，无需 token 校验）
    -- Go 模式下切走的活动实例只是隐藏，复用前必须重新拉亮，否则 Entry 构造跑在未激活节点上
    local cachedGo = self._SubPrefabMap[id]
    if cachedGo then
        if not XTool.UObjIsNil(cachedGo) then
            cachedGo:SetActiveEx(true)
        end
        onLoaded(cachedGo)
        return
    end

    -- 挂载锚点：Popup=弹窗走全屏层 PanelLoadPrefab；FullContent3=第三层 PanelFullContent3 根直挂；
    -- RightContent=右栏槽位 PanelComContent/PanelLoadPrefab；Content/nil=常规走内容区 PanelLoadPrefab1
    -- 进入异步加载前解析并捕获，回调内复用同一引用判活（各锚点同随面板销毁，等价代表面板存活）
    local anchor
    local putAtBottom
    if layer == ContentLayer.Popup then
        anchor = self.PanelLoadPrefab
    elseif layer == ContentLayer.FullContent3 then
        anchor = self.PanelFullContent3
    elseif layer == ContentLayer.RightContent then
        anchor = self.PanelRightLoadPrefab
        -- 右栏槽位与共享件（PanelTitle/ComActivityReward/BtnGoto）同处 PanelComContent：
        -- 槽位节点须压到最底，否则 1002 这类 1300x960 大图会盖住通用按钮（观感回归）
        anchor.transform:SetAsFirstSibling()
    else
        anchor = self.PanelLoadPrefab1
        putAtBottom = true
    end

    -- XLoaderUtil 模块加载器：支持自动释放，OnDestroy 时 ClearModuleLoader 统一清理
    local loader = CS.XLoaderUtil.GetModuleLoader(SUB_PREFAB_LOADER_MODULE)
    self._PrefabRequests = self._PrefabRequests or {}
    self._SubPrefabRequests = self._SubPrefabRequests or {}
    local request = NewPrefabRequest(self, loader, prefabPath, id, token, onLoaded)
    request.Anchor = anchor
    request.PutAtBottom = putAtBottom
    loader:LoadAsync(prefabPath, function(asset)
        local ok, err = xpcall(OnSubPrefabLoaded, debug.traceback, request, asset)
        if not ok then
            local owner = request.Owner
            if owner and request.IsAttached then owner:_DestroySubPrefab(request.Id) end
            ReleasePrefabRequest(request)
            XLog.Error("XUiActivityCenter 子 Prefab 加载回调异常:\n" .. tostring(err))
        end
    end)
    request.Acquired = true
    -- Asset 档在同步回调里可能已经把请求转成保留态，这种不能再补一次 Unload
    if request.Released and not request.Retained then
        QueuePrefabUnload(request.Loader, request.Path)
    end
end

---按活动的内容层点亮 FullScreenBackground 下三层之一（其余两层关闭）
---Entry 挂在层容器下面（PanelLoadPrefab1/PanelLoadPrefab/PanelFullContent3），Entry 构造与 Show 前必须先把所在层拉亮，
---否则 Entry 及其内部 XUiNode 子树会在未激活父链上 Enable，框架 _CheckUIActive 报「显示后 activeInHierarchy 依旧为 false」
---@param activityId number
function XUiActivityCenter:_ActivateContentLayer(activityId)
    local cfg = XMVCA.XActivityCenter:GetActivityCfgById(activityId)
    if not cfg then return end
    -- layer 是类级静态契约（按主表 LoadLayer 解析），Entry 实例尚未创建时也能取到
    local layer = XUiActivityEntryBase.GetContentLayer(cfg)
    self.PanelFullContent2.gameObject:SetActiveEx(layer == ContentLayer.Popup)
    self.PanelFullContent.gameObject:SetActiveEx(layer == ContentLayer.Content or layer == ContentLayer.RightContent)
    -- PanelFullContent3 为美术侧新节点，未注册进主 prefab UiObject NameList 前反射字段为 nil（合法未绑定空态，跳过）；
    -- 注册落地后本行无条件生效，三层对称切换
    if self.PanelFullContent3 then
        self.PanelFullContent3.gameObject:SetActiveEx(layer == ContentLayer.FullContent3)
    end
    self:GetComp("Help"):Refresh(activityId)
end

---卸载（或按缓存策略隐藏）活动的子 Prefab
---Go 缓存模式下只隐藏实例并留在缓存里，切回时 LoadSubPrefab 直接命中复用；其余模式销毁并释放
---@param id number
function XUiActivityCenter:UnloadSubPrefab(id)
    local go = self._SubPrefabMap[id]
    if not go then return end
    if self._LoadCacheMode == LoadCacheMode.Go then
        if not XTool.UObjIsNil(go) then
            go:SetActiveEx(false)
        end
        return
    end
    CS.UnityEngine.Object.Destroy(go)
    self._SubPrefabMap[id] = nil
    self:_ReleaseSubPrefabRequest(id)
end

function XUiActivityCenter:GetSubPrefab(id)
    if not self:_Guard() then return nil end
    return self._SubPrefabMap[id]
end

---无条件销毁活动子 Prefab（Entry 缓存驱逐/清空用：缓存档自己管复用，不再叠加 LoadCacheMode 的隐藏复用）
---@param id number
function XUiActivityCenter:_DestroySubPrefab(id)
    local go = self._SubPrefabMap[id]
    self._SubPrefabMap[id] = nil
    if go and not XTool.UObjIsNil(go) then
        CS.UnityEngine.Object.Destroy(go)
    end
    self:_ReleaseSubPrefabRequest(id)
end

---切换 Entry 缓存档位（对比探针用；正常流程取 DEFAULT_ENTRY_CACHE_LIMIT）
---@param limit number 0=不缓存；正数=最多保留几个隐藏 Entry；math.huge=全留
function XUiActivityCenter:SetEntryCacheLimit(limit)
    self._EntryCacheLimit = limit
    self:_TrimEntryCache()
end

---切换子 Prefab 加载缓存策略（A/B 对比探针用；正常流程取 DEFAULT_LOAD_CACHE_MODE）
---@param mode number 取值见 XUiActivityCenter.LoadCacheMode
function XUiActivityCenter:SetLoadCacheMode(mode)
    self._LoadCacheMode = mode
end

---释放模块加载器里缓存的 Prefab 资源（Asset 缓存模式跨面板常驻，需要外部显式回收）
function XUiActivityCenter.ClearLoadCache()
    if not CS.XLoaderUtil.HasModuleLoader(SUB_PREFAB_LOADER_MODULE) then
        return
    end
    local loader = CS.XLoaderUtil.GetModuleLoader(SUB_PREFAB_LOADER_MODULE)
    if (prefabLoaderUsers[loader] or 0) > 0 then
        XLog.Warning("XUiActivityCenter 加载器仍有活动使用，跳过清理")
        return
    end
    for i = #prefabUnloadQueue, 1, -1 do
        if prefabUnloadQueue[i].Loader == loader then
            table.remove(prefabUnloadQueue, i)
        end
    end
    prefabLoaderUsers[loader] = nil
    prefabLoaderRetained[loader] = nil
    prefabLoadersPendingClear[loader] = nil
    CS.XLoaderUtil.ClearModuleLoader(SUB_PREFAB_LOADER_MODULE)
end

-- 空状态
---空状态：关闭 PanelRightContent；同时把当前 Entry Close 掉，让 Entry _StateFlag 与父链 active 状态对齐
---（否则 Entry 保持 Enable + 父链 activeInHierarchy=false，下次面板 OnEnable 触发 _CheckUIActive 会报错）
function XUiActivityCenter:ShowEmptyContent()
    if not self:_Guard() then return end
    self._SelectToken = (self._SelectToken or 0) + 1
    self:_InvalidatePendingPrefabRequests()
    if self._FestivalEntry then
        self:_ReleaseEntry(self._FestivalEntry)
        self._FestivalEntry = nil
    end
    if self._CurFestivalId then
        self:UnloadSubPrefab(self._CurFestivalId)
        self._CurFestivalId = nil
    end
    self._IsFestivalMode = false
    if self._CurEntry then
        self._CurEntry:Close()
    end
    self.PaneNothing.gameObject:SetActiveEx(true)
    self.PanelRightContent.gameObject:SetActiveEx(false)
    self.GroupCategoryTab.gameObject:SetActiveEx(true)
    self:_SetActivityTitle()
    self.ListPanel:SetListVisible(false)
    self:GetComp("Help"):Hide()
end

---Entry 级空态：右侧内容区显示空，但左侧页签/列表保持可见。
---不能用 ShowEmptyContent——那是"页签里没有任何活动"的全空态，会把 ScrollTitleTab/PanelRightContent 一并关掉，
---单个 Entry 创建失败时整列列表消失、选中态也不再刷新，表现为 gridlist 不正确
function XUiActivityCenter:ShowEntryEmptyContent()
    if not self:_Guard() then return end
    self.PaneNothing.gameObject:SetActiveEx(true)
    self.PanelRightContent.gameObject:SetActiveEx(true)
    self.ListPanel:SetListVisible(true)
    self:GetComp("Help"):Hide()
end

---与 ShowEmptyContent 对称：进入非空状态前把 PanelRightContent 那条链拉回 active
---（空状态之后再选活动时，仅靠 Entry:Show 无法唤醒被关掉的父节点）
function XUiActivityCenter:_RestoreRightContent()
    if not self:_Guard() then return end
    self.PaneNothing.gameObject:SetActiveEx(false)
    self.PanelRightContent.gameObject:SetActiveEx(true)
    self.ListPanel:SetListVisible(true)
end

--endregion

--region 内容模式（列表 / 庆典整页）

function XUiActivityCenter:_SetActivityTitle(text)
    self.TxtActivityTitle.text = text or ""
    self.PanelActivityTitle.gameObject:SetActiveEx(not string.IsNilOrEmpty(text))
end

---进入列表模式：显示二级列表与右侧共享区，释放庆典页
---@param tab table 页签实例
function XUiActivityCenter:EnterListMode(tab)
    self._IsFestivalMode = false
    self._CurTab = tab
    local cfg = XMVCA.XActivityCenter:GetTabCfgById(tab:GetTabType())
    self:_SetActivityTitle(cfg and cfg.TitleText)
    self.ListPanel:SetListVisible(true)
    self.PanelRightContent.gameObject:SetActiveEx(true)
    self.PanelFullContent.gameObject:SetActiveEx(true)
    self.PanelFullContent3.gameObject:SetActiveEx(false)

    if self._FestivalEntry then
        self:_ReleaseEntry(self._FestivalEntry)
        self._FestivalEntry = nil
    end
    if self._CurFestivalId then
        self:UnloadSubPrefab(self._CurFestivalId)
        self._CurFestivalId = nil
    end
end

---进入庆典整页模式：隐藏二级列表与右侧共享区，加载庆典 Prefab 到 PanelFullContent3
---@param cfg table|nil
function XUiActivityCenter:EnterFestivalMode(cfg)
    if not cfg then
        local firstVisible = self.ListPanel:GetFirstVisibleTab()
        if firstVisible then
            self.ListPanel:SelectTab(firstVisible)
        end
        return
    end

    self._IsFestivalMode = true
    self._CurTab = self.ListPanel:GetTabByType(XActivityCenterEnum.TabType.Festival)
    local oldFestivalId = self._CurFestivalId
    local oldActivityId = self._CurEntryId
    self._CurFestivalId = cfg.Id
    self:_SetActivityTitle()
    self.ListPanel:SetListVisible(false)
    self.PanelFullContent.gameObject:SetActiveEx(false)
    self.PanelFullContent2.gameObject:SetActiveEx(false)
    self.PanelFullContent3.gameObject:SetActiveEx(true)
    self.PaneNothing.gameObject:SetActiveEx(false)

    if self._CurEntry then
        self:_ReleaseEntry(self._CurEntry)
        self._CurEntry = nil
    end
    -- 庆典整页不需要列表 Entry：缓存一并清掉，别让隐藏 Entry 常驻到庆典结束
    self:_ClearEntryCache()
    self._CurEntryId = nil
    self._CurSelectActivityId = nil

    -- 庆典页自带全屏背景：清掉列表活动遗留的全屏底图，避免压在庆典页上
    self:GetComp("Bg"):ClearFullScreenBg()
    self:GetComp("RewardList"):Show(false)
    self.PanelRightContent.gameObject:SetActiveEx(false)
    -- 庆典页释放旧列表 Entry 后必须同步卸载其子 Prefab：
    -- 正常切换的卸载点在 _EnsureSelected（依赖 oldId=self._CurEntryId），庆典这里已提前置空，必须显式卸载
    if XTool.IsNumberValid(oldActivityId) then
        self:UnloadSubPrefab(oldActivityId)
    end
    if oldFestivalId and oldFestivalId ~= cfg.Id then
        self:UnloadSubPrefab(oldFestivalId)
    end

    self:_CreateFestivalEntryAsync(cfg)
end

---@param cfg table
function XUiActivityCenter:_CreateFestivalEntryAsync(cfg)
    self._SelectToken = (self._SelectToken or 0) + 1
    self:_InvalidatePendingPrefabRequests()
    local token = self._SelectToken

    if self._FestivalEntry then
        self:_ReleaseEntry(self._FestivalEntry)
        self._FestivalEntry = nil
    end

    self:_CreateEntryAsync(cfg.Id, token, function(entry)
        if self._IsDisposed or token ~= self._SelectToken then
            self:_ReleaseEntry(entry)
            return
        end
        self._FestivalEntry = entry
        if entry then
            entry:Show()
            entry:Refresh(cfg.Id)
        end
    end)
end

--endregion

--region 定时器驱动

---启动每帧定时器，驱动 Update 列表
---走 XScheduleManagerPro：键是 (handler, handlerObj)，不再为定时器建闭包、也不用记 id；
---interval=0 即每帧触发（注册帧不触发，下一帧起生效）
function XUiActivityCenter:_StartTimer()
    if XScheduleManagerPro.HasSchedule(self._OnTimerTick, self) then
        return
    end
    XScheduleManagerPro.ScheduleForever(self._OnTimerTick, self, 0, 0)
end

function XUiActivityCenter:_StopTimer()
    XScheduleManagerPro.UnSchedule(self._OnTimerTick, self)
end

---定时器回调：Pro 只把 handlerObj 传给 handler，dt 在回调内现取
function XUiActivityCenter:_OnTimerTick()
    self:_OnUpdate(CS.UnityEngine.Time.deltaTime)
end

---每帧心跳入口：驱动参与心跳的共享组件 + 下沉到当前 Entry（节流内聚在组件 TryUpdate）
---@param dt number 距上一帧的时间间隔（秒）
function XUiActivityCenter:_OnUpdate(dt)
    for _, comp in ipairs(self._UpdateableComps) do
        comp:TryUpdate(dt)
    end
    if self._CurEntry then
        self._CurEntry:OnUpdate(dt)
    end
    -- 庆典整页模式没有 _CurEntry，也不在列表 Entry 心跳链上；庆典 Entry 需要独立驱动，否则私有组件倒计时/OnUpdateExtra 永不跑
    if self._FestivalEntry then
        self._FestivalEntry:OnUpdate(dt)
    end
end

--endregion

--region 初始化

function XUiActivityCenter:_InitComponents()
    self._Components = {}
    self._UpdateableComps = {}   -- 参与每帧心跳的组件列表（_AddComp needUpdate=true 才加入）
    -- PanelFullContent3 美术节点存在但未注册进根 UiObject，按路径取（庆典整页挂载层）
    self.PanelFullContent3 = self.FullScreenBackground.transform:Find("PanelFullContent3")
    if not self.PanelFullContent3 then
        XLog.Error("XUiActivityCenter 主 prefab 缺少 PanelFullContent3 节点（庆典整页挂载层），庆典页将无法显示")
    end
    -- 右栏槽位 GO 同样存在但未注册进根 UiObject，按路径补取（右栏内容层锚点）
    self.PanelRightLoadPrefab = self.PanelRightContent.transform:Find("PanelComContent/PanelLoadPrefab")
    self:_AddComp("ListPanel", XUiPanelActivityList, false, self.Transform)
    self:_AddComp("GotoBtn", XUiActivityGotoBtnComponent, false, self.Transform)
    self:_AddComp("Condition", XUiActivityConditionComponent, false, self.ComActivityReward)
    self:_AddComp("RewardList", XUiActivityRewardListComponent, false, self.ComActivityReward)
    self._Components.RewardList:Open()
    self._Components.RewardList:Show(false)
    -- 共享标题/标签已下线（2026-10-29 方案 B：删除主 prefab 共享 PanelTitle 链，标题一律子 prefab 自带），
    -- 不再创建 Name/Tag 共享组件；需要标签的 Entry 自己 _AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    -- FuncBtnTask/Shop 的限时倒计时由组件自驱动 1s 定时器（StartCountDown/StopCountDown），不进心跳队列：
    -- 只有 TimeLimit 态且可见时才跑，空闲/隐藏态零开销（README 已知问题① 2026-10-29 修复方案）
    self:_AddComp("FuncBtnTask", XUiActivityFuncBtnTaskComponent, false, self.GroupFuncBtn)
    self:_AddComp("FuncBtnShop", XUiActivityFuncBtnShopComponent, false, self.GroupFuncBtn)
    self:_AddComp("Bg", XUiActivityBgComponent, false, self.Transform)
    self:_AddComp("Help", XUiActivityHelpComponent, false, self.Transform)
end

--endregion

--region Entry 管理

---按主表配置解析 Entry 类；不创建实例，供创建 Entry 和 Entry 红点静态查询复用
---@param cfg table 主表整行
---@return table Entry 类
---@return boolean 是否解析到配置的 Entry 子类（false=未配置 EntryClassName 或未登记，基类兜底）
function XUiActivityCenter:_GetEntryClassByConfig(cfg)
    local entryClassName = cfg.EntryClassName
    if string.IsNilOrEmpty(entryClassName) then
        -- 庆典行未配 EntryClassName：回退到庆典页基类（只显示预制体，不接交互）
        if cfg.TimeType == XActivityCenterEnum.TimeType.Festival then
            return XUiActivityEntryFestivalBase, true
        end
        return XUiActivityEntryBase, false
    end

    local entryCls = XUiActivityEntryLoader.GetEntryClass(entryClassName)
    if not entryCls then
        return XUiActivityEntryBase, false
    end
    return entryCls, true
end

---@param config table
---@return fun(config:table):number|nil
function XUiActivityCenter:GetActivityListTimeProvider(config)
    local cls = self:_GetEntryClassByConfig(config)
    return cls.GetListLeftTime
end

---异步创建 Entry：先同步解析 Entry 子类（不依赖 go），异步加载子 Prefab 后构造 Entry
---回收创建失败的 Entry：摘掉 cls.New 里已挂进 _ChildNodes 的半初始化节点并 Release，
---再销毁该活动的子 Prefab（含无 Prefab 时的占位 Anchor）。不回收的话失败实例会一直挂在内容层上，
---且面板关闭时还会再走一次 OnDisable/OnHideContent（半初始化字段为 nil，二次抛错）
---@param activityId number
---@param childCountBefore number 创建前的 _ChildNodes 长度
function XUiActivityCenter:_DiscardFailedEntry(activityId, childCountBefore)
    local childNodes = self._ChildNodes
    if childNodes then
        for i = #childNodes, childCountBefore + 1, -1 do
            local node = childNodes[i]
            self:RemoveChildNode(node)
            -- 半初始化节点 Release 里可能有别处未就绪的字段，逐个兜住：一个炸了也要把剩下的摘干净，
            -- 否则残留节点会在关面板时被 DisableChildNodes 再访问一次（半初始化字段 nil 二次报错）
            local ok, err = pcall(node.Release, node)
            if not ok then
                XLog.Error(string.format("[ActivityCenter] 回收失败 Entry 节点异常：node=%s, err=%s",
                    tostring(node and node.__cname), tostring(err)))
            end
        end
    end

    local go = self._SubPrefabMap[activityId]
    if go then
        self._SubPrefabMap[activityId] = nil
        if not XTool.UObjIsNil(go) then
            CS.UnityEngine.Object.Destroy(go)
        end
    end
    self:_ReleaseSubPrefabRequest(activityId)
end

---@param activityId number
---@param token number SelectActivity 竞态防护 token
---@param onCreated fun(entry:table|nil) Entry 创建完成回调（过期/失败回调 nil）
function XUiActivityCenter:_CreateEntryAsync(activityId, token, onCreated)
    local cfg = XMVCA.XActivityCenter:GetActivityCfgById(activityId)
    if not cfg then onCreated(nil); return end

    local cls, isCustomEntry = self:_GetEntryClassByConfig(cfg)
    local layer = cls.GetContentLayer(cfg)
    local prefabPath = cls.GetSubPrefabPath(cfg) or ""
    self:LoadSubPrefab(activityId, prefabPath, token, function(subPrefabGo)
        if self._IsDisposed or token ~= self._SelectToken then onCreated(nil); return end
        local anchorGo = subPrefabGo
        if not anchorGo then
            anchorGo = CS.UnityEngine.GameObject("EntryAnchor_" .. activityId)
            anchorGo.transform:SetParent(self.PanelEmptyContent.transform, false)
            self._SubPrefabMap[activityId] = anchorGo
        end
        -- Entry 构造（XUiNode:Ctor → BindParent → CallStart → OnStart → _InitComponents）里的业务错误
        -- （子 Prefab 节点缺失、字段 nil）是同步抛出的；本回调由 C# 加载泵直接驱动、没有 try-catch，
        -- 抛出去会掀断整条选中/刷新链，并把半初始化的 Entry 留在 _ChildNodes 上（关面板时再炸一次）。
        -- 统一 xpcall 兜住：回收半初始化节点 + 销毁该活动子 Prefab，按空内容降级。
        local childCountBefore = self._ChildNodes and #self._ChildNodes or 0
        local ok, entry = xpcall(cls.New, debug.traceback, anchorGo.transform, self, cfg, subPrefabGo,
            self._InitialEntryParams and self._InitialEntryParams[activityId])
        self._InitialEntryParams = nil
        if not ok then
            XLog.Error(string.format(
                "[ActivityCenter] Entry 创建失败，已回收该活动内容并降级为空：activityId=%s, cls=%s, err=%s",
                tostring(activityId), tostring(cfg and cfg.EntryClassName), tostring(entry)))
            self:_DiscardFailedEntry(activityId, childCountBefore)
            -- 记账：本次会话内不再自动重试该活动（切页签/刷新都不再重复加载坏预制体）
            self:_GetFailedEntryIds()[activityId] = true
            onCreated(nil)
            return
        end

        if subPrefabGo and isCustomEntry then
            subPrefabGo.name = entry.__cname
        end

        onCreated(entry)
    end, layer)
end

--region Entry 缓存

---收起一个 Entry：缓存档位内走 Close 保留实例，档位为 0 时按现状 Release + 卸载子 Prefab
---@param entry XUiActivityEntryBase|nil
---@param activityId number|nil
function XUiActivityCenter:_StashEntry(entry, activityId)
    if not entry then return end
    if self._EntryCacheLimit <= 0 or not XTool.IsNumberValid(activityId) then
        self:_ReleaseEntry(entry)
        if XTool.IsNumberValid(activityId) then
            self:UnloadSubPrefab(activityId)
        end
        return
    end
    -- Close 反注册共享按钮/停私有定时器，但实例及其子 Prefab 留在 _ChildNodes 与 _SubPrefabMap 里复用
    entry:Close()
    self._CachedEntries[activityId] = entry
    self._EntryCacheOrder[#self._EntryCacheOrder + 1] = activityId
    self:_TrimEntryCache()
end

---从缓存取出 Entry（命中后即从缓存移除，避免同时存在两份引用）
---@param activityId number
---@return XUiActivityEntryBase|nil
function XUiActivityCenter:_TakeCachedEntry(activityId)
    local entry = self._CachedEntries[activityId]
    if not entry then return nil end
    self._CachedEntries[activityId] = nil
    local index = table.indexof(self._EntryCacheOrder, activityId)
    if index then
        table.remove(self._EntryCacheOrder, index)
    end
    return entry
end

---按档位驱逐最旧的缓存 Entry（连同其子 Prefab 一起真正销毁）
function XUiActivityCenter:_TrimEntryCache()
    local limit = self._EntryCacheLimit or 0
    while #self._EntryCacheOrder > limit do
        local evictId = table.remove(self._EntryCacheOrder, 1)
        local evictEntry = self._CachedEntries[evictId]
        self._CachedEntries[evictId] = nil
        self:_ReleaseEntry(evictEntry)
        self:_DestroySubPrefab(evictId)
    end
end

---清空缓存（空态/庆典整页/面板销毁时调用：这些场景不需要保留列表 Entry）
function XUiActivityCenter:_ClearEntryCache()
    if not self._CachedEntries then return end
    for activityId, entry in pairs(self._CachedEntries) do
        self:_ReleaseEntry(entry)
        self:_DestroySubPrefab(activityId)
    end
    self._CachedEntries = {}
    self._EntryCacheOrder = {}
end

--endregion

--region 选中/刷新

function XUiActivityCenter:_SelectFirstActivity()
    local tab = self.ListPanel:GetCurTab()
    if not tab or not tab:HasSecondary() then return end

    local activities = tab:GetActivities(self._Control)
    if activities and #activities > 0 then
        local failedIds = self:_GetFailedEntryIds()
        -- 跳转目标只在仍可见且未失败时生效；否则退到首个"没失败过"的活动
        local targetId
        if self:_IsActivityInList(activities, self._CurActivityId) and not failedIds[self._CurActivityId] then
            targetId = self._CurActivityId
        end
        if not targetId then
            for i = 1, #activities do
                local id = activities[i].Id
                if not failedIds[id] then
                    targetId = id
                    break
                end
            end
        end
        self._CurActivityId = nil
        if targetId then
            -- 走 _EnsureSelected 而非 SelectActivity：自动定位场景不能被 SelectActivity 的用户防抖误伤
            -- （典型场景：跳出去回来 targetId==_CurSelectActivityId，SelectActivity 会 return 什么都不做）
            self:_EnsureSelected(targetId)
            return
        end
    end

    -- 列表为空，或列表里每个活动都创建失败过：落右侧空态，别拿坏活动反复重试；列表本身保留
    self._CurActivityId = nil
    self._CurSelectActivityId = nil
    -- 让尚未完成的异步 Entry 加载作废，避免页签清空后又被回调把已隐藏活动显示出来
    self._SelectToken = (self._SelectToken or 0) + 1
    self:_InvalidatePendingPrefabRequests()
    self:ShowEntryEmptyContent()
end

---刷界面唯一入口：刷共享组件 + 当前 Entry（私有组件）
---由数据事件（OnNotify）/ OnEnable / 切活动（SelectActivity）/ 子 Prefab 加载完成回调触发
---@param skipListPanel boolean|nil true=跳过 ListPanel（点击切活动只需换选中态，不该重刷整列列表项）
function XUiActivityCenter:_RefreshCurrent(skipListPanel)
    if self._IsDisposed then return end
    if self._IsFestivalMode then
        if self._FestivalEntry and self._CurFestivalId then
            local ok, err = xpcall(self._FestivalEntry.Refresh, debug.traceback, self._FestivalEntry, self._CurFestivalId)
            if not ok then XLog.Error("[ActivityCenter] festival entry refresh err: " .. tostring(err)) end
        end
        return
    end
    local id = self._CurSelectActivityId
    if not id then return end
    -- 异步加载期间 _CurEntryId 落后于选中 id：保持旧活动完整显示，
    -- 避免用新 id 刷旧节点/组件造成视觉错乱；切换回调会补刷
    if self._CurEntryId ~= id then return end
    -- 循环里调子组件与当前 Entry，逐个 xpcall：本方法会被 XLoaderUtil.Update（C# 泵无 try-catch）经加载回调调到，
    -- 一个组件崩了会中断泵内 foreach 导致回调不清理、每帧重崩并卡死全部异步加载
    local skipComp = skipListPanel and self.ListPanel or nil
    for _, comp in pairs(self._Components) do
        if comp ~= skipComp then
            local ok, err = xpcall(comp.Refresh, debug.traceback, comp, id)
            if not ok then XLog.Error("[ActivityCenter] comp:Refresh err: " .. tostring(err)) end
        end
    end
    if self._CurEntry then
        local ok, err = xpcall(self._CurEntry.Refresh, debug.traceback, self._CurEntry, id)
        if not ok then XLog.Error("[ActivityCenter] entry:Refresh err: " .. tostring(err)) end
    end
end

---列表模式刷新：选中活动可见性兜底，否则刷新当前内容
function XUiActivityCenter:_RefreshListMode()
    if not self:_IsCurSelectActivityVisible() then
        self.ListPanel:RefreshList()
        self:_SelectFirstActivity()
        return
    end
    self:_RefreshCurrent()
end

---庆典整页模式刷新：庆典结束/切换时重新走页签可见性；否则刷庆典页
function XUiActivityCenter:_RefreshFestivalMode()
    local cfg = self._Control:GetActiveFestival()
    if not cfg then
        self.ListPanel:RefreshTabRedPoints()
        return
    end
    if cfg.Id ~= self._CurFestivalId then
        self:EnterFestivalMode(cfg)
        return
    end
    self:_RefreshCurrent()
end

--endregion

return XUiActivityCenter
