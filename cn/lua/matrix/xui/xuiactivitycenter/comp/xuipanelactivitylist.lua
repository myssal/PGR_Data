local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")
local XUiGridActivity = require("XUi/XUiActivityCenter/Comp/XUiGridActivity")

-- 分区页签枚举：单一源在 XActivityCenterEnum
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")
local XActivityCenterTabBase = require("XUi/XUiActivityCenter/Tab/XActivityCenterTabBase")
local XActivityCenterTabFestival = require("XUi/XUiActivityCenter/Tab/XActivityCenterTabFestival")
local TabType = XActivityCenterEnum.TabType

-- 页签按钮节点名：prefab 固定 4 个按钮，属于结构层，不进配表
local TAB_BTN_NAME_BY_TYPE = {
    [TabType.Festival] = "BtnFestival",
    [TabType.TimeLimit] = "BtnTimeLimit",
    [TabType.Period] = "BtnPeriod",
    [TabType.Permanent] = "BtnNoTimeLimit",
}

-- 表缺失/漏配时的兜底顺序（与表驱动之前的硬编码顺序一致）
local DEFAULT_TAB_TYPE_ORDER = {
    TabType.Festival,
    TabType.TimeLimit,
    TabType.Period,
    TabType.Permanent,
}
-- 页签入场 Timeline 在页签按钮自身 UiObject 中的登记名（指向按钮下 Animation/Enable 的 PlayableDirector）
local TAB_ENABLE_ANIMATION_KEY = "AnimEnable"
-- 页签入场错帧间隔（毫秒）；间隔按上一次触发时刻重新计时
local TAB_ENABLE_ANIMATION_INTERVAL_MS = 50
-- 页签 CanvasGroup 仅供入场动画预隐藏使用，prefab 基线固定为可见
local TAB_VISIBLE_ALPHA = 1
local TAB_HIDDEN_ALPHA = 0

---用 CanvasGroup 预隐藏而非 SetActiveEx(false)，避免 VerticalLayoutGroup 逐个重排抖动；
---仅设 alpha=0 仍会响应射线点击，需同步关 interactable 与 blocksRaycasts
---@param canvasGroup UnityEngine.CanvasGroup
local function StageTabEnableAnimation(canvasGroup)
    if XTool.UObjIsNil(canvasGroup) then return end
    canvasGroup.alpha = TAB_HIDDEN_ALPHA
    canvasGroup.interactable = false
    canvasGroup.blocksRaycasts = false
end

---@param canvasGroup UnityEngine.CanvasGroup
local function RestoreTabEnableAnimationState(canvasGroup)
    if XTool.UObjIsNil(canvasGroup) then return end
    canvasGroup.alpha = TAB_VISIBLE_ALPHA
    canvasGroup.interactable = true
    canvasGroup.blocksRaycasts = true
end

---页签按钮的 RawImageList 由美术在 prefab 绑定；漏绑时按状态图标节点名 ^IconTab 补一份，调用方汇总告警一次
---之后图标统一走 XUiButton:SetRawImage（Normal/Press/Select/Disable 多状态一次全设），
---不在业务里逐张 RawImage 赋值；装饰底图 ImgDi 不入列表，否则会被图标覆盖
---注意：prefab 序列化出来的 List 从 Lua 直接 Add 会抛 InvalidCastException，
---只能新建一份 List 填好再整体赋回字段（实测有效）
---@param btn XUiComponent.XUiButton
---@return boolean isBridged 是否走了兜底
local function EnsureTabBtnRawImageList(btn)
    if btn.RawImageList.Count > 0 then
        return false
    end

    local list = CS.System.Collections.Generic.List(CS.UnityEngine.UI.RawImage)()
    local raws = btn.transform:GetComponentsInChildren(typeof(CS.UnityEngine.UI.RawImage), true)
    for i = 0, raws.Length - 1 do
        local raw = raws[i]
        if string.find(raw.gameObject.name, "^IconTab") then
            list:Add(raw)
        end
    end
    if list.Count == 0 then
        return false
    end
    btn.RawImageList = list
    return true
end

---按 ActivityCenterTab 表排出页签顺序；表缺失回退默认顺序，漏配的页签按默认顺序补到末尾
---@return number[] tabType 有序数组, boolean isFallback
local function ResolveTabTypeOrder()
    local orderCfgs = XMVCA.XActivityCenter:GetTabCfgsInOrder()
    if not orderCfgs or #orderCfgs == 0 then
        return DEFAULT_TAB_TYPE_ORDER, true
    end

    local order = {}
    local added = {}
    for _, cfg in ipairs(orderCfgs) do
        if TAB_BTN_NAME_BY_TYPE[cfg.Id] then
            order[#order + 1] = cfg.Id
            added[cfg.Id] = true
        else
            XLog.Warning("[ActivityCenter] ActivityCenterTab 配了不存在的页签 Id=" .. tostring(cfg.Id))
        end
    end

    for _, tabType in ipairs(DEFAULT_TAB_TYPE_ORDER) do
        if not added[tabType] then
            XLog.Warning("[ActivityCenter] ActivityCenterTab 缺少页签 Id=" .. tostring(tabType) .. "，按默认顺序补到末尾")
            order[#order + 1] = tabType
        end
    end
    return order, false
end

-- DynamicTable 事件类型（热重载安全：避免引用 XDynamicTableNormal.DYNAMIC_DELEGATE_EVENT）
local DYNAMIC_GRID_INIT = 100
local DYNAMIC_GRID_ATINDEX = 3
local DYNAMIC_GRID_TOUCHED = 2
local DYNAMIC_GRID_RELOAD_COMPLETED = 1

-- RectTransform:GetWorldCorners 固定写 4 个顶点
local RECT_CORNER_COUNT = 4

-- 遮挡判定容差（世界单位；Canvas 缩放下约 2px）：避免列表停在像素级边界时提示闪烁
local RED_HINT_EDGE_EPS = 0.01

---@class XUiPanelActivityList : XUiActivityComponentBase
---左侧活动列表面板：页签切换 + DynamicTable + Grid 管理
local XUiPanelActivityList = XClass(XUiActivityComponentBase, "XUiPanelActivityList")

function XUiPanelActivityList:Ctor(ui, parent)
    self._CurTab = nil
    self._ActivityList = {}
    self._TabRedPointKeys = {}
    self._TabIconCache = {}

    -- 初始化 DynamicTable（XUiHelper 工厂统一 New+SetProxy+SetDelegate，宿主与 Delegate 均为组件自身）
    self._DynamicTable = XUiHelper.DynamicTableNormal(self, self.ScrollTitleTab.gameObject, XUiGridActivity)
    -- C# 动态表只克隆不藏模板，GridActivity 模板常驻 PanelTitleBtnGroup 会裸显占位内容，创建后立即隐藏
    self._DynamicTable:GetGrid().gameObject:SetActiveEx(false)

    -- 红点遮挡提示：ListTopRed / ListBottomRed 已注册进主 prefab 根 UiObject（prefab 默认隐藏）
    -- 运行时加载的 AB 可能与当前工作副本不同步：键缺失时不抛错（Ctor 中途报错整个列表组件创建失败），
    -- 记为合法空态——单纯不显示遮挡提示，其余列表功能照常；ab-pack 独立验证用例会报出该缺失
    self._HasRedHint = self.ListTopRed ~= nil and self.ListBottomRed ~= nil
    self:_SetRedHintVisible(false, false)
    self:_RegisterScrollHintListener()

    local groupCatTrans = self.GroupCategoryTab.transform
    local panelTypeTab = groupCatTrans:Find("PanelTypeTab")
    local tabTypeOrder, isFallback = ResolveTabTypeOrder()
    if isFallback then
        XLog.Error("[ActivityCenter] ActivityCenterTab 表缺失或为空，页签回退默认顺序")
    end

    -- 按钮实例顺序必须与 _Tabs 一一对应；顺序完全由 ActivityCenterTab.Order 决定
    self._TabBtns = {}
    self._Tabs = {}
    local bridgedBtns = nil
    for i, tabType in ipairs(tabTypeOrder) do
        local btnTrans = panelTypeTab:Find(TAB_BTN_NAME_BY_TYPE[tabType])
        self._TabBtns[i] = btnTrans:GetComponent(typeof(CS.XUiComponent.XUiButton))
        if EnsureTabBtnRawImageList(self._TabBtns[i]) then
            bridgedBtns = bridgedBtns or {}
            bridgedBtns[#bridgedBtns + 1] = self._TabBtns[i].name
        end
        if tabType == TabType.Festival then
            -- 庆典页签无二级列表、选中进整页模式，其余页签共用一个基类实例
            self._Tabs[i] = XActivityCenterTabFestival.New(tabType)
        else
            self._Tabs[i] = XActivityCenterTabBase.New(tabType)
        end
    end
    if bridgedBtns then
        XLog.Error("[ActivityCenter] 页签按钮 RawImageList 未绑定（" .. table.concat(bridgedBtns, "/")
            .. "），代码按 IconTab 兜底，请美术在 prefab 绑定")
    end
    -- PanelTypeTab 的 VerticalLayoutGroup 按子节点顺序排版；按表顺序重排（美术改 prefab 顺序不影响）
    for i, btn in ipairs(self._TabBtns) do
        btn.transform:SetSiblingIndex(i - 1)
    end
    -- BtnActivityCalendar 走根 UiObject 反射（条目已存在）
    self._BtnActivityCalendar = self.BtnActivityCalendar

    self:_CacheTabEnableAnimations()
    self.GroupCategoryTab:Init(self._TabBtns, handler(self, self.OnSelectTab))
    XUiHelper.RegisterClickEvent(self, self._BtnActivityCalendar, self._OnBtnCalendarClick)
end

--region 页签入场错帧动画

---按 self._TabBtns（已按 ActivityCenterTab.Order 排序）缓存各页签的入场 Timeline 与 CanvasGroup（两数组同下标对应同一页签）
function XUiPanelActivityList:_CacheTabEnableAnimations()
    ---@type UnityEngine.GameObject[]
    local timelines = {}
    ---@type UnityEngine.CanvasGroup[]
    local canvasGroups = {}
    local uiObjectType = typeof(CS.UiObject)
    local canvasGroupType = typeof(CS.UnityEngine.CanvasGroup)
    for _, button in ipairs(self._TabBtns) do
        local uiObject = button:GetComponent(uiObjectType)
        ---@type UnityEngine.Playables.PlayableDirector|nil
        local director = nil
        if not XTool.UObjIsNil(uiObject) then
            director = uiObject:GetObject(TAB_ENABLE_ANIMATION_KEY, false)
        end
        local canvasGroup = button:GetComponent(canvasGroupType)
        if XTool.UObjIsNil(director) or XTool.UObjIsNil(director.playableAsset) then
            XLog.Warning("[ActivityCenter] 页签 UiObject 未登记入场 Timeline " .. TAB_ENABLE_ANIMATION_KEY .. ": " .. button.name)
        elseif XTool.UObjIsNil(canvasGroup) then
            XLog.Error("[ActivityCenter] 页签缺少 CanvasGroup，无法预隐藏，跳过入场动画: " .. button.name)
        else
            local index = #timelines + 1
            timelines[index] = director.gameObject
            canvasGroups[index] = canvasGroup
        end
    end
    self._TabEnableTimelines = timelines
    self._TabEnableCanvasGroups = canvasGroups
    ---@type number[] 待播页签在 _TabEnableTimelines 中的下标
    self._TabEnableAnimationQueue = {}
end

---按 Order 顺序错帧播放当前可见页签的入场动画
function XUiPanelActivityList:PlayTabEnableAnimations()
    self:_StopTabEnableAnimations()
    -- 懒初始化：Lua 热重载不重跑 Ctor，已有实例首次播放时补建缓存
    if not self._TabEnableTimelines then
        self:_CacheTabEnableAnimations()
    end
    local timelines = self._TabEnableTimelines
    local canvasGroups = self._TabEnableCanvasGroups
    local queue = self._TabEnableAnimationQueue
    for i = 1, #timelines do
        local timelineGo = timelines[i]
        if not XTool.UObjIsNil(timelineGo) and timelineGo.activeInHierarchy then
            StageTabEnableAnimation(canvasGroups[i])
            queue[#queue + 1] = i
        end
    end
    if #queue == 0 then return end

    self._NextTabEnableAnimationIndex = 1
    -- 延至下一帧起播，让 OnEnable 同帧的布局与预隐藏态先提交
    XScheduleManagerPro.ScheduleNextFrame(self._PlayNextTabEnableAnimation, self)
end

function XUiPanelActivityList:_PlayNextTabEnableAnimation()
    local timelines = self._TabEnableTimelines
    local canvasGroups = self._TabEnableCanvasGroups
    local queue = self._TabEnableAnimationQueue
    local nextIndex = self._NextTabEnableAnimationIndex
    local timelineToPlay
    while nextIndex <= #queue do
        local tabIndex = queue[nextIndex]
        nextIndex = nextIndex + 1
        RestoreTabEnableAnimationState(canvasGroups[tabIndex])
        local timelineGo = timelines[tabIndex]
        if not XTool.UObjIsNil(timelineGo) and timelineGo.activeInHierarchy then
            timelineToPlay = timelineGo
            break
        end
    end

    -- 在调用 PlayTimelineAnimation 之前推进队列状态，避免外部异常留下脏索引
    if nextIndex <= #queue then
        self._NextTabEnableAnimationIndex = nextIndex
        -- 链式单次定时从本次触发重新计时，避免周期定时掉帧追赶导致页签挤在一起播
        XScheduleManagerPro.ScheduleOnce(self._PlayNextTabEnableAnimation, self, TAB_ENABLE_ANIMATION_INTERVAL_MS)
    else
        table.clear(queue)
        self._NextTabEnableAnimationIndex = nil
    end
    if timelineToPlay then
        timelineToPlay:PlayTimelineAnimation()
    end
end

function XUiPanelActivityList:_StopTabEnableAnimations()
    local queue = self._TabEnableAnimationQueue
    if queue and #queue > 0 then
        -- 按对象清理而非按函数引用清理：避免错帧期间热重载导致旧函数回调无法 UnSchedule
        XScheduleManagerPro.UnScheduleAllByHandlerObject(self)
        table.clear(queue)
        self._NextTabEnableAnimationIndex = nil
    end

    -- 无论页签处于排队预隐藏还是动画播到一半被 OnDisable 打断，统一复原 CanvasGroup 基线态
    local canvasGroups = self._TabEnableCanvasGroups
    if not canvasGroups then return end
    for i = 1, #canvasGroups do
        RestoreTabEnableAnimationState(canvasGroups[i])
    end
end

--endregion

--region 页签切换

---页签按钮回调
---@param index number 1=庆典,2=推荐,3=循环,4=常驻
function XUiPanelActivityList:OnSelectTab(index)
    local tab = self._Tabs[index]
    if not tab or tab == self._CurTab then return end
    self:SelectTab(tab)
end

---按 TabType 取页签实例
---@param tabType number
---@return table|nil
function XUiPanelActivityList:GetTabByType(tabType)
    for _, tab in ipairs(self._Tabs) do
        if tab:GetTabType() == tabType then
            return tab
        end
    end
end

---取第一个可见页签（顺序：庆典/推荐/循环/常驻）
---@return table|nil
function XUiPanelActivityList:GetFirstVisibleTab()
    local control = self.Parent:GetControl()
    for _, tab in ipairs(self._Tabs) do
        if tab:IsVisible(control) then
            return tab
        end
    end
end

---初始页签：可见页签中 EnterPriority 最大的；同值取页签栏靠前的（全未配置即等价 GetFirstVisibleTab）
---显式配置的同值会告警（默认 0 同值属正常）；全不可见返回 nil，由调用方显示空态
---@return table|nil
function XUiPanelActivityList:GetInitialTab()
    local control = self.Parent:GetControl()
    local best, bestPriority
    for _, tab in ipairs(self._Tabs) do
        if tab:IsVisible(control) then
            local priority = control:GetTabEnterPriority(tab:GetTabType())
            ---priority越大优先级越高
            if not bestPriority or priority > bestPriority then
                best, bestPriority = tab, priority
            elseif priority == bestPriority and priority ~= 0 then
                XLog.Warning("[ActivityCenter] ActivityCenterTab EnterPriority 同值(" .. tostring(priority) .. ")：TabType="
                    .. tostring(best:GetTabType()) .. "/" .. tostring(tab:GetTabType()) .. "，取页签栏靠前的")
            end
        end
    end
    return best
end

---@return table|nil
function XUiPanelActivityList:GetCurTab()
    return self._CurTab
end

---切换页签（普通页签预加载活动列表；庆典页签由子类加载整页）
---@param tab table 页签实例
---@param activityId number|nil 显式跳转目标
function XUiPanelActivityList:SelectTab(tab, activityId)
    if type(tab) ~= "table" then
        XLog.Error("SelectTab 参数须为页签实例（panel._Tabs/GetTabByType），收到:" .. type(tab))
        return
    end
    self._CurTab = tab

    local control = self.Parent:GetControl()
    if tab:HasSecondary() then
        self._ActivityList = tab:GetActivities(control) or {}
        
        local focusIndex = self:_FocusActivityIndex(self._ActivityList, activityId)
        
        self:_ResetScrollToTop()
        self._DynamicTable:SetDataSource(self._ActivityList)
        self._DynamicTable:ReloadDataASync(focusIndex)
        -- 提示只在列表真的空了才立即收；非空时保留到 RELOAD_COMPLETED 一次性更新，
        -- 否则每次点页签都会先藏再显闪一下
        if #self._ActivityList == 0 then
            self:_SetRedHintVisible(false, false)
        end
    else
        self._ActivityList = {}
        -- 庆典页签无二级列表：列表区已隐藏，提示必须立即收
        self:_SetRedHintVisible(false, false)
    end

    tab:Select(self.Parent, activityId)
    self:_UpdateTabSelection()

    -- 数据事件只重算"当前页签"的红点，非当前页签可能滞后；切到目标页签时补刷本页签，
    -- 保证侧栏红点在用户看到这个页签时是最新的（父链含 root 一并更新）
    local tabRedKey = tab:GetRedPointKey(control)
    if tabRedKey then
        XMVCA.XActivityCenter:ForceRefreshNode(tabRedKey)
    end
end

---换数据源前把滚动位置归零：DynamicTable 重载时保留上一份数据的 ContentOffset，
---新列表会先按旧偏移渲染再回弹，表现为 PanelTitleBtnGroup 的 PosY 跳一下
function XUiPanelActivityList:_ResetScrollToTop()
    local imp = self._DynamicTable and self._DynamicTable.Imp
    if not imp or not imp.ScrRect then return end
    imp.ScrRect.verticalNormalizedPosition = 1
end

---@param activityList table<table>
function XUiPanelActivityList:_FocusActivityIndex(activityList, activityId)
    if not XTool.IsTableEmpty(activityList) then
        for i, v in pairs(activityList) do
            if v.Id == activityId then
                return i
            end
        end
    end
end

---获取当前页签类型
function XUiPanelActivityList:GetCurTabType()
    return self._CurTab and self._CurTab:GetTabType() or nil
end

---刷新页签可见性（页签自定义显隐；当前页签不可见时切到首个可见页签）
---可见集合没变时不再逐个刷按钮（SetActiveEx/图标/选中态），只处理"当前页签变了"的选中态；
---只有页签集合真变化（活动增删导致页签出现/消失）才做整轮显隐与图标刷新
---@return boolean autoSwitched 当前页签无效且已自动切换时为 true
function XUiPanelActivityList:_RefreshTabVisibility()
    local control = self.Parent:GetControl()
    local firstVisible
    local visibleBuf = self._TabVisibleBuf
    if not visibleBuf then
        visibleBuf = {}
        self._TabVisibleBuf = visibleBuf
    end

    local changed = false
    local curTabIndex
    for i, tab in ipairs(self._Tabs) do
        local visible = tab:IsVisible(control)
        if visibleBuf[i] ~= visible then
            changed = true
            visibleBuf[i] = visible
        end
        if visible and not firstVisible then
            firstVisible = tab
        end
        if tab == self._CurTab then
            curTabIndex = i
        end
    end

    local curTabVisible = curTabIndex ~= nil and visibleBuf[curTabIndex] == true
    if not changed and curTabVisible then
        -- 页签集合没变：只有当前页签换过时才重落选中态
        if self._LastSyncedTab ~= self._CurTab then
            self:_UpdateTabSelection()
        end
        return false
    end

    for i, tab in ipairs(self._Tabs) do
        local visible = visibleBuf[i]
        self._TabBtns[i].gameObject:SetActiveEx(visible)
        if visible and tab.GetIcon then
            local icon = tab:GetIcon()
            if not string.IsNilOrEmpty(icon) and self._TabIconCache[i] ~= icon then
                self._TabBtns[i]:SetRawImage(icon)
                self._TabIconCache[i] = icon
            end
        end
    end

    local autoSwitched = false
    if not curTabVisible then
        if firstVisible then
            self:SelectTab(firstVisible)
            autoSwitched = true
        else
            self._CurTab = nil
            self.Parent:ShowEmptyContent()
            autoSwitched = true
        end
    end

    self:_UpdateTabSelection()
    return autoSwitched
end

---更新页签按钮选中态：统一交给 C# XUiButtonGroup 落状态（单一状态源，含 CurSelectId 与 TempState）
---点击链路本来就走 group 的 SelectIndex；代码切页签/自动切页签若自己 SetButtonState，组内 CurSelectId 不更新，
---且组只认自己的选中索引 → 出现两套状态、点当前页签判断错、CancelSelect 取消错按钮等问题
---隐藏页签也一起收敛进 group 流程：页签被隐藏时残留的 Select 会在重新可见时与新选中页签同时高亮
function XUiPanelActivityList:_UpdateTabSelection()
    self._TabCount = self._TabCount or #self._Tabs
    self._LastSyncedTab = self._CurTab
    for i = 1, self._TabCount do
        if self._Tabs[i] == self._CurTab then
            -- 第二参 false：只落选中态，不回调 OnSelectTab（避免代码切页签又触发一次用户点击链）
            self.GroupCategoryTab:SelectIndex(self._TabBtns[i].GroupIndex, false)
            return
        end
    end
    self.GroupCategoryTab:CancelSelect()
end

---刷新页签红点（同时刷新页签可见性）
---普通页签注册 tab.<TabType>；庆典按钮注册当前庆典活动 id，复用活动红点机制
---@return boolean autoSwitched 当前页签无效且已自动切换时为 true
function XUiPanelActivityList:RefreshTabRedPoints()
    local agency = XMVCA.XActivityCenter
    agency:ExSyncTabRedPointOwnership()
    local autoSwitched = self:_RefreshTabVisibility()

    local control = self.Parent:GetControl()
    self._TabRedPointKeys = self._TabRedPointKeys or {}

    for i, tab in ipairs(self._Tabs) do
        local btn = self._TabBtns[i]
        -- 可见性复用 _RefreshTabVisibility 刚算好的缓存，避免再次走 IsTabHasActivities 查询
        -- （不用 activeSelf 作门：OnEnable 时节点可能未可见，跳过注册后永不注册）
        local key = self._TabVisibleBuf and self._TabVisibleBuf[i] and tab:GetRedPointKey(control) or nil
        local oldKey = self._TabRedPointKeys[i]

        local reddot = btn.ReddotObj
        if XTool.UObjIsNil(reddot) then
            local redTrans = btn.transform:Find("Red")
            reddot = redTrans and redTrans.gameObject or nil
        end

        if oldKey and oldKey ~= key and reddot and not XTool.UObjIsNil(reddot) then
            agency:UnregisterRedPointGO(oldKey, reddot)
            self._TabRedPointKeys[i] = nil
        end
        if key and self._TabRedPointKeys[i] ~= key and reddot and not XTool.UObjIsNil(reddot) then
            agency:RegisterRedPointGO(key, reddot)
            self._TabRedPointKeys[i] = key
        end
    end

    -- 只重算当前页签的红点：ForceRefreshNode 会沿父链把 root（主界面入口红点）一并更新；
    -- 全树 ForceRefresh 实测 57 节点/约 2.6ms 且多数为 0 变化。其它页签不在这里刷：
    -- 业务事件桥接会按节点定向刷新（父链同步），数据事件漏掉的延迟由"切到该页签时补刷"（SelectTab）兜住
    local curKey = self._CurTab and self._CurTab:GetRedPointKey(control)
    if curKey then
        agency:ForceRefreshNode(curKey)
    else
        -- 空态（无当前页签）：只重算脏节点，保证 root 大致正确且不付全树成本
        agency:Refresh(false)
    end
    -- 红点树刷新后列表项红点变化，同步重算遮挡提示
    self:_RefreshRedHint()
    return autoSwitched
end

--endregion

--region 活动列表（DynamicTable）

---动态列表回调（Proxy 模式：grid 已经是 XUiGridActivity 实例）
function XUiPanelActivityList:OnDynamicTableEvent(event, index, grid)
    local control = self.Parent:GetControl()
    if event == DYNAMIC_GRID_ATINDEX
    or event == DYNAMIC_GRID_INIT then
        local cfg = self._ActivityList[index]
        if not cfg then return end

        local isSelected = self.Parent:GetCurSelectActivityId() == cfg.Id
        grid:Refresh(cfg, isSelected, self.Parent)
    elseif event == DYNAMIC_GRID_TOUCHED then
        local cfg = self._ActivityList[index]
        if cfg then
            -- 点击 Grid 选中 = 查看活动：只清这一个活动的首亮（红点树按节点+父链重算，不涉全局）
            XMVCA.XActivityCenter:ExMarkActivityFirstRead(cfg.Id)
            -- 首亮只变了当前活动 → 只刷这一个 Grid 的 NEW 标，不做全列表重算
            self:RefreshActivityTag(cfg.Id)
            self.Parent:SelectActivity(cfg.Id)
        end
    elseif event == DYNAMIC_GRID_RELOAD_COMPLETED then
        -- 列表异步重载完成：DataGrid 已就位，重算两侧红点遮挡提示
        self:_RefreshRedHint()
    end
end

---刷新选中态（走 Grid 三态收敛函数与 Refresh 同口径：完成态置灰优先，不被选中态覆盖）
---整列重落已部署行：C# 按钮会在指针按下/移出时自行改写按钮态（TempState 快照还原，
---见 XUiGridActivity:SetActivityButtonState），只补"旧选中+新选中"两行会漏掉被自行写回 Select 的行；
---已部署行数即视口行数（约 8 行），整轮成本可忽略
---@param activityId number
function XUiPanelActivityList:RefreshSelectState(activityId)
    local control = self.Parent:GetControl()
    local grids = self._DynamicTable:GetGrids()
    for _, grid in pairs(grids or {}) do
        local cfg = grid and grid.Config
        if cfg then
            grid:SetActivityButtonState(control:IsCompletedActivity(cfg.Id), cfg.Id == activityId)
        end
    end
end

---只刷新指定活动的 NEW 标签（点击/已读后仅该活动状态变化，不做全列表重算）
---@param activityId number
function XUiPanelActivityList:RefreshActivityTag(activityId)
    local grids = self._DynamicTable:GetGrids()
    local agency = XMVCA.XActivityCenter
    for _, grid in pairs(grids or {}) do
        if grid and grid.Config and grid.Config.Id == activityId and grid.SetNewTagActive then
            grid:SetNewTagActive(agency:ExIsActivityFirstOnce(activityId))
            break
        end
    end
    -- NEW 标变化会影响"未露出的红点"，同步重算遮挡提示
    self:_RefreshRedHint()
end

---刷新所有 Grid 的 Tag(NEW 标签)：First(Once) 首亮→显示，反之隐藏
---全列表重算入口：仅在红点/NEW 数据可能整体变化时用（如面板级数据刷新）；
---单个活动已读请用 RefreshActivityTag(activityId)，避免 O(列表) 的无谓重算
---走 Grid:SetNewTagActive 而非 Btn:ShowTag：后者写死 TagObj（模板错指 TimeLimit），会误关限时标签
function XUiPanelActivityList:RefreshTagState()
    local grids = self._DynamicTable:GetGrids()
    local agency = XMVCA.XActivityCenter
    for _, grid in pairs(grids or {}) do
        if grid and grid.Config and grid.SetNewTagActive then
            grid:SetNewTagActive(agency:ExIsActivityFirstOnce(grid.Config.Id))
        end
    end
    -- NEW 标变化会影响"未露出的红点"，同步重算遮挡提示
    self:_RefreshRedHint()
end

---刷新列表数据（页签可见性由 _RefreshTabVisibility / RefreshTabRedPoints 单独驱动，RefreshList 只管数据）
---庆典页签没有二级列表，直接返回
---Id 序列未变（切活动/已读标记/事件重复刷新）不整表重载：列表项红点是 GO 直驱（红点树刷新自动更新），
---NEW 标/限时标签/完成态靠重刷已实例化 grid 覆盖；序列变化（活动增删/完成隐藏）才全量重建
function XUiPanelActivityList:RefreshList()
    local tab = self._CurTab
    if not tab or not tab:HasSecondary() then return end

    local activities = tab:GetActivities(self.Parent:GetControl()) or {}
    local isListChanged = self:_IsActivityListChanged(activities)
    self._ActivityList = activities

    if #activities == 0 then
        self.PaneNothing.gameObject:SetActiveEx(true)
        -- 表 GO 与在用格子一起关：格子是本组件的 XUiNode 子节点，只关 GO 会让它停在 Enable 挂在未激活父链下
        self._DynamicTable:SetActive(false)
        self:_SetRedHintVisible(false, false)
        return
    end

    self.PaneNothing.gameObject:SetActiveEx(false)
    self._DynamicTable:SetActive(true)

    if not isListChanged then
        self:_RefreshVisibleGrids()
        self:_RefreshRedHint()
        return
    end

    -- 列表数据变化：红点标记缓存失效（按新列表重建）
    self._RedFlagMapVersion = nil
    self._DynamicTable:SetDataSource(self._ActivityList)
    self._DynamicTable:ReloadDataASync()
end

---与当前列表比较 Id 序列是否变化（行内容为配表静态数据，Id 相同即视为未变）
---@param activities table activityConfig 列表
---@return boolean
function XUiPanelActivityList:_IsActivityListChanged(activities)
    local old = self._ActivityList
    if #old ~= #activities then
        return true
    end
    for i = 1, #activities do
        if old[i].Id ~= activities[i].Id then
            return true
        end
    end
    return false
end

---重刷已实例化 grid 的显示态（grid:Refresh 全量重算限时标签/完成态/NEW 标/选中态），
---不回收不重建 DynamicTable，成本 O(可视 grid 数)
function XUiPanelActivityList:_RefreshVisibleGrids()
    local grids = self._DynamicTable:GetGrids()
    if not grids then return end
    local parent = self.Parent
    local curSelectId = parent:GetCurSelectActivityId()
    for index, grid in pairs(grids) do
        local cfg = self._ActivityList[index]
        if grid and cfg then
            grid:Refresh(cfg, curSelectId == cfg.Id, parent)
        end
    end
end

--endregion

--region 红点遮挡提示（ListTopRed / ListBottomRed）

-- 滚动提示重算阈值（像素）：低于该变化视为同一次滚动，不重算
local SCROLL_HINT_EPS = 0.01

---注册列表滚动监听：滑动即重算两侧遮挡提示（Imp.ScrRect 与 _ResetScrollToTop 同源）
---内容比视口矮时 XScrollRectEx 的 onValueChanged 会每帧触发（实测循环页签约 280 次/秒），
---这里按滚动位置/内容尺寸/视口尺寸去重，未真变化直接跳过，避免每帧白算一遍几何与红点标记
function XUiPanelActivityList:_RegisterScrollHintListener()
    local imp = self._DynamicTable and self._DynamicTable.Imp
    if not imp or not imp.ScrRect or self._ScrollHintHandler then return end
    self._ScrollHintHandler = function()
        if not self:_IsScrollHintStateChanged() then return end
        self:_RefreshRedHint()
    end
    imp.ScrRect.onValueChanged:AddListener(self._ScrollHintHandler)
end

---滚动状态是否真变化（命中说明需要重算提示）
---@return boolean
function XUiPanelActivityList:_IsScrollHintStateChanged()
    local imp = self._DynamicTable and self._DynamicTable.Imp
    if not imp or not imp.ScrRect then return false end
    local content = imp.ScrRect.content
    local viewport = imp.ScrRect.viewport
    if XTool.UObjIsNil(content) or XTool.UObjIsNil(viewport) then return false end

    local pos = content.anchoredPosition
    local contentSize = content.rect.size
    local viewSize = viewport.rect.size
    local state = self._ScrollHintState
    if not state then
        state = {}
        self._ScrollHintState = state
    end

    local changed = state.x == nil
        or math.abs(state.x - pos.x) > SCROLL_HINT_EPS
        or math.abs(state.y - pos.y) > SCROLL_HINT_EPS
        or math.abs(state.cw - contentSize.x) > SCROLL_HINT_EPS
        or math.abs(state.ch - contentSize.y) > SCROLL_HINT_EPS
        or math.abs(state.vw - viewSize.x) > SCROLL_HINT_EPS
        or math.abs(state.vh - viewSize.y) > SCROLL_HINT_EPS
    if changed then
        state.x, state.y = pos.x, pos.y
        state.cw, state.ch = contentSize.x, contentSize.y
        state.vw, state.vh = viewSize.x, viewSize.y
    end
    return changed
end

function XUiPanelActivityList:_UnregisterScrollHintListener()
    local imp = self._DynamicTable and self._DynamicTable.Imp
    if imp and imp.ScrRect and self._ScrollHintHandler then
        imp.ScrRect.onValueChanged:RemoveListener(self._ScrollHintHandler)
    end
    self._ScrollHintHandler = nil
    -- 下次注册（OnEnable）时重新采样滚动状态
    self._ScrollHintState = nil
end

---@param showTop boolean
---@param showBottom boolean
function XUiPanelActivityList:_SetRedHintVisible(showTop, showBottom)
    if not self._HasRedHint then return end
    if self.ListTopRed.gameObject.activeSelf ~= showTop then
        self.ListTopRed.gameObject:SetActiveEx(showTop)
    end
    if self.ListBottomRed.gameObject.activeSelf ~= showBottom then
        self.ListBottomRed.gameObject:SetActiveEx(showBottom)
    end
end

---列表项是否有红点：普通红点（红点树缓存）或 NEW 首亮标
---按 Agency 数据版本缓存整表标记：滚动回调里只做 O(1) 查表，红点树有刷新（进度/首亮/迁移/定时）时版本变化再重算
---@param activityId number
---@return boolean
function XUiPanelActivityList:_HasActivityRed(activityId)
    local flags = self:_GetActivityRedFlagMap()
    local flag = flags[activityId]
    if flag ~= nil then
        return flag
    end
    -- 列表外活动（切换中/旧列表）：不落缓存，直接查，避免脏标记导致箭头错误
    local agency = XMVCA.XActivityCenter
    return agency:ExIsActivityRedPointShow(activityId) or agency:ExIsActivityFirstOnce(activityId)
end

---@return table<number, boolean>
function XUiPanelActivityList:_GetActivityRedFlagMap()
    local agency = XMVCA.XActivityCenter
    local version = agency:ExGetActivityDataVersion()
    if self._RedFlagMapVersion ~= version or not self._RedFlagMap then
        local flags = {}
        local list = self._ActivityList
        if list then
            for i = 1, #list do
                local id = list[i].Id
                flags[id] = agency:ExIsActivityRedPointShow(id) or agency:ExIsActivityFirstOnce(id)
            end
        end
        self._RedFlagMap = flags
        self._RedFlagMapVersion = version
    end
    return self._RedFlagMap
end

---@return UnityEngine.RectTransform|nil
function XUiPanelActivityList:_GetScrollViewport()
    local imp = self._DynamicTable and self._DynamicTable.Imp
    if not imp or not imp.ScrRect then return nil end
    return imp.ScrRect.viewport or imp.ScrRect.transform
end

---@return UnityEngine.Vector3[] 复用数组，避免滚动回调里频繁分配
function XUiPanelActivityList:_GetCornersBuffer()
    if not self._CornersBuffer then
        self._CornersBuffer = CS.System.Array.CreateInstance(typeof(CS.UnityEngine.Vector3), RECT_CORNER_COUNT)
    end
    return self._CornersBuffer
end

---@param trans UnityEngine.Transform
---@return number yMin, number yMax
function XUiPanelActivityList:_GetWorldYRange(trans)
    local corners = self:_GetCornersBuffer()
    trans:GetWorldCorners(corners)
    local yMin, yMax = math.huge, -math.huge
    for i = 0, RECT_CORNER_COUNT - 1 do
        local y = corners[i].y
        if y < yMin then yMin = y end
        if y > yMax then yMax = y end
    end
    return yMin, yMax
end

---刷新两侧红点遮挡提示：
---列表视口上方/下方仍有红点项（含 NEW 标）未完整露出 → 显示对应侧提示；该侧全部完整露出后隐藏
---DynamicTable 只实例化窗口内的 grid（AvailableViewCount 个），窗口外的项没有 Transform 可用：
---窗口内改用「数据索引 + 列表几何」推算各索引位置（步长取相邻两个已实例化 grid）；全部实例化时直接遍历 Transform 精确判定
function XUiPanelActivityList:_RefreshRedHint()
    local showTop, showBottom = false, false
    local list = self._ActivityList
    if list and #list > 0 and self.ScrollTitleTab.gameObject.activeSelf then
        local viewport = self:_GetScrollViewport()
        if viewport then
            local vpBottom, vpTop = self:_GetWorldYRange(viewport)
            showTop, showBottom = self:_CalcRedHintShow(list, vpBottom, vpTop)
        end
    end
    self:_SetRedHintVisible(showTop, showBottom)
end

---@param list table 当前页签活动配置列表
---@param vpBottom number
---@param vpTop number
---@return boolean showTop, boolean showBottom
function XUiPanelActivityList:_CalcRedHintShow(list, vpBottom, vpTop)
    local grids = self._DynamicTable and self._DynamicTable:GetGrids() or table.empty
    local refIndex, refTop, refBottom
    local gridCount = 0
    for index, grid in pairs(grids) do
        if grid and grid.Config then
            gridCount = gridCount + 1
            if not refIndex or index < refIndex then
                refIndex = index
                refBottom, refTop = self:_GetWorldYRange(grid.Transform)
            end
        end
    end
    -- 实例化窗口外还有列表项：用数据索引 + 几何推算；取不到步长（只有 1 个 grid）时退回逐 grid 判定
    if gridCount > 0 and gridCount < #list then
        local nextGrid = refIndex and grids[refIndex + 1]
        if nextGrid and nextGrid.Config then
            local nextBottom = self:_GetWorldYRange(nextGrid.Transform)
            local pitch = math.abs(refBottom - nextBottom)
            if pitch > 0 then
                return self:_CalcRedHintByIndex(list, vpBottom, vpTop, refIndex, refTop, refBottom, pitch)
            end
        end
    end
    return self:_CalcRedHintByGrids(list, vpBottom, vpTop)
end

---数据索引判定：列表 index 升序自上而下，索引 i 的顶边 = refTop - (i - refIndex) * pitch
---@return boolean showTop, boolean showBottom
function XUiPanelActivityList:_CalcRedHintByIndex(list, vpBottom, vpTop, refIndex, refTop, refBottom, pitch)
    local minRedIndex, maxRedIndex
    for i, cfg in ipairs(list) do
        if self:_HasActivityRed(cfg.Id) then
            if not minRedIndex or i < minRedIndex then
                minRedIndex = i
            end
            if not maxRedIndex or i > maxRedIndex then
                maxRedIndex = i
            end
        end
    end
    if not minRedIndex then
        return false, false
    end
    local itemHeight = refTop - refBottom
    local showTop = refTop - (minRedIndex - refIndex) * pitch > vpTop + RED_HINT_EDGE_EPS
    local showBottom = refTop - (maxRedIndex - refIndex) * pitch - itemHeight < vpBottom - RED_HINT_EDGE_EPS
    return showTop, showBottom
end

---逐 grid 精确判定（全部实例化时使用；部分露出也算被遮）
---@return boolean showTop, boolean showBottom
function XUiPanelActivityList:_CalcRedHintByGrids(list, vpBottom, vpTop)
    local showTop, showBottom = false, false
    for _, grid in pairs(self._DynamicTable:GetGrids() or table.empty) do
        local cfg = grid and grid.Config
        if cfg and self:_HasActivityRed(cfg.Id) then
            local itemBottom, itemTop = self:_GetWorldYRange(grid.Transform)
            if not showTop and itemTop > vpTop + RED_HINT_EDGE_EPS then
                showTop = true
            end
            if not showBottom and itemBottom < vpBottom - RED_HINT_EDGE_EPS then
                showBottom = true
            end
            if showTop and showBottom then
                break
            end
        end
    end
    return showTop, showBottom
end

--endregion

--region 日历

function XUiPanelActivityList:_OnBtnCalendarClick()
    XLuaUiManager.Open("UiActivityCalendar")
end

--endregion

---统一接口：刷新
function XUiPanelActivityList:Refresh(activityId)
    self:RefreshList()
end

---统一接口：显示空状态
function XUiPanelActivityList:ShowEmpty()
    self.PaneNothing.gameObject:SetActiveEx(true)
    -- 只关表 GO 会让在用格子停在 Enable，面板重 Enable 时框架 _CheckUIActive 误报
    self._DynamicTable:SetActive(false)
    self:_SetRedHintVisible(false, false)
end

---二级列表整块显隐
---@param isVisible boolean
function XUiPanelActivityList:SetListVisible(isVisible)
    if not self._DynamicTable then
        self.ScrollTitleTab.gameObject:SetActiveEx(isVisible)
        return
    end

    if isVisible then
        -- 宿主先亮：格子 Open 会走 _CheckUIActive，父链未激活同样误报
        self.ScrollTitleTab.gameObject:SetActiveEx(true)
        self._DynamicTable:SetActive(true)
    else
        self._DynamicTable:SetActive(false)
        self.ScrollTitleTab.gameObject:SetActiveEx(false)
    end
end

function XUiPanelActivityList:OnEnable()
    self:_RegisterScrollHintListener()
    self:_RefreshRedHint()
end

---面板禁用时注销所有页签红点 GO（避免 GO 销毁后 Agency 持悬挂引用）
function XUiPanelActivityList:OnDisable()
    self:_StopTabEnableAnimations()
    self:_UnregisterScrollHintListener()
    self:_SetRedHintVisible(false, false)

    local agency = XMVCA.XActivityCenter
    for i, key in pairs(self._TabRedPointKeys or table.empty) do
        local btn = self._TabBtns[i]
        local reddot = btn and btn.ReddotObj
        if XTool.UObjIsNil(reddot) then
            local redTrans = btn and btn.transform:Find("Red")
            reddot = redTrans and redTrans.gameObject or nil
        end
        if key and reddot and not XTool.UObjIsNil(reddot) then
            agency:UnregisterRedPointGO(key, reddot)
        end
    end
    self._TabRedPointKeys = {}
end

---统一接口：释放
function XUiPanelActivityList:OnDispose()
    self:_StopTabEnableAnimations()
    self._TabEnableTimelines = nil
    self._TabEnableCanvasGroups = nil
    self._TabEnableAnimationQueue = nil
    self:_UnregisterScrollHintListener()
    self._CornersBuffer = nil
    self._DynamicTable:RecycleAllTableGrid()
    self._DynamicTable = nil
end

return XUiPanelActivityList
