---@type XActivityCenterAgency 红点树部分类（真三层树 Root/Tab/Activity/子 + dirty 后序 DFS + GameObject 注册）
local XRedNodeBase = require("XRedPoint/XRedNodeBase")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")

local XActivityCenterAgency = XClassPartial("XActivityCenterAgency")

-- RedNode 类反射根路径（懒建时按 EntryClassName 反射取子类，未配/加载失败退回 Base）
local RED_NODE_ROOT = "XUi/XUiActivityCenter/Entry/RedNode/"
local RED_NODE_BASE_NAME = "XActivityRedNodeBase"
local ENTRY_CLASS_PREFIX = "XUiActivityEntry"

--- require 一个 RedNode 模块（失败返回 nil，退回策略由调用方决定）
---@param className string
---@return table|nil
local function RequireRedNodeClass(className)
    local ok, cls = xpcall(require, debug.traceback, RED_NODE_ROOT .. className)
    if ok and cls then return cls end
    return nil
end

--region 树初始化

--- Agency OnInit 尾部调用：建虚拟 Root + 4 个 TabNode（推荐/循环/常驻/庆典），不预建 ActivityNode（懒建）
--- 幂等：若已初始化则跳过（避免重复调用覆盖已建树）
function XActivityCenterAgency:_InitRedPointTree()
    if self._RedPointTreeRoot then return end
    self._RedPointTreeRoot = XRedNodeBase.New("root")
    -- Root._CalculateRedPoint = 子节点(TabNode)任一亮（内联 override, 同 TabNode）
    function self._RedPointTreeRoot:_CalculateRedPoint()
        for _, child in pairs(self.Children) do
            if child:IsRed() then return true end
        end
        return false
    end
    self._NodeByKey = { ["root"] = self._RedPointTreeRoot }
    self._TabNodeByType = {} -- [tabType] = TabNode（免每次 "tab."..n 拼接）
    self._RedNodeClsCache = {} -- [EntryClassName] = class(避免每次 require)
    -- 配置红点事件桥接状态：_RedEventNodeMap[eventId]={ [nodeKey]=true }，_RedEventHandlerMap[eventId]=注册闭包（注销需同一引用）
    self._RedEventNodeMap = {}
    self._RedEventHandlerMap = {}
    -- 按页签枚举建 TabNode（数量/取值由 TabTypeList 单点定义）
    for _, tabType in ipairs(XActivityCenterEnum.TabTypeList) do
        local tabNode = XRedNodeBase.New("tab." .. tabType)
        -- TabNode._CalculateRedPoint = 子节点任一亮（内联 override，不另建子类）
        function tabNode:_CalculateRedPoint()
            for _, child in pairs(self.Children) do
                if child:IsRed() then return true end
            end
            return false
        end
        self._RedPointTreeRoot:AddChild(tabNode)
        self._NodeByKey[tabNode.Key] = tabNode
        self._TabNodeByType[tabType] = tabNode
    end
end

--- InitConfig 末尾调：按 desc 列表懒建活动节点 + 子节点
function XActivityCenterAgency:_BuildRedPointTree()
    if not self._RedPointTreeRoot then self:_InitRedPointTree() end
    local list = self:GetActivityIdListDesc()
    if not list then return end
    for i = 1, #list do
        local id = list[i]
        if not self._NodeByKey[tostring(id)] then
            self:_EnsureActivityNode(id)
        end
    end
end

--- 按 EntryClassName 反射 RedNode 类；未配/加载失败退回 Base
--- 缓存到 self._RedNodeClsCache 避免重复 require
---@param entryClassName string|nil
---@return table|nil RedNode 类
function XActivityCenterAgency:_GetRedNodeClsByEntryName(entryClassName)
    local cache = self._RedNodeClsCache
    if not cache then
        -- Agency 热重载可能丢缓存，容错重建
        cache = {}
        self._RedNodeClsCache = cache
    end

    local key = string.IsNilOrEmpty(entryClassName) and RED_NODE_BASE_NAME or entryClassName
    local cached = cache[key]
    if cached then return cached end

    -- 默认走 Base
    local baseCls = RequireRedNodeClass(RED_NODE_BASE_NAME)
    if not baseCls then
        XLog.Error("[RedNodeTree] load Base failed")
        return nil
    end

    if string.IsNilOrEmpty(entryClassName) then
        cache[key] = baseCls
        return baseCls
    end

    -- 例：XUiActivityEntryTheatre6 → XActivityRedNodeTheatre6
    local suffix = entryClassName
    if string.sub(entryClassName, 1, #ENTRY_CLASS_PREFIX) == ENTRY_CLASS_PREFIX then
        suffix = string.sub(entryClassName, #ENTRY_CLASS_PREFIX + 1)
    end
    local cls = RequireRedNodeClass("XActivityRedNode" .. suffix)
    if cls then
        cache[key] = cls
        return cls
    end

    -- 未配 RedNode 是正常情况（活动无业务红点），静默退回 Base
    cache[key] = baseCls
    return baseCls
end

--- 懒建/取 ActivityNode 实例（含子节点 OnInitChildren）
--- 前置：activityId 对应的 config 已存在（否则返回 nil）
---@param activityId number
---@return table|nil XActivityRedNodeBase 实例
function XActivityCenterAgency:_EnsureActivityNode(activityId)
    local key = tostring(activityId)
    local existing = self._NodeByKey[key]
    if existing then return existing end

    local cfg = self:GetActivityCfgById(activityId)
    if not cfg then return nil end

    -- 列表门控不可见的活动（TST 失效/OpenCondition 失败）不建节点：节点会参与 Tab/Root 聚合，
    -- 而它不在任何列表里（首亮唯一清除入口是手点列表条目）→ 幽灵红点常亮点不掉
    if self:IsActivityHidden(cfg) then return nil end

    -- 反射/构造/建子节点/事件桥接整链 xpcall：外部业务代码（require/OnInitChildren/GetSubEvents）抛错不拖垮建树
    local ok, node = xpcall(self._CreateActivityNode, debug.traceback, self, cfg, key)
    if not ok or not node then
        XLog.Error("[RedNodeTree] new node failed id=" .. tostring(activityId) .. " err=" .. tostring(node))
        return nil
    end
    return node
end

--- 按复合 key 取节点，活动级/子节点缺失时补建所属活动节点并立即重算
--- 建树只在 Agency 初始化/重载配表时跑一次：当时 OpenCondition 未满足（如回归数据未下发）的活动不会建节点，
--- 之后活动出现在列表里也没有别处补建，Grid 红点 GO 注册落空 → 复用 Grid 残留上一个活动的显隐
---@param compositeKey string tostring(activityId) 或 "<id>.<childKey>"
---@return table|nil
function XActivityCenterAgency:_GetOrEnsureNodeByKey(compositeKey)
    local nodes = self._NodeByKey
    if not nodes then return nil end
    local node = nodes[compositeKey]
    if node then return node end

    local activityId = tonumber(string.match(compositeKey, "^(%d+)"))
    if not activityId or nodes[tostring(activityId)] then return nil end
    if not self:_EnsureActivityNode(activityId) then return nil end
    -- 新建节点 _LastRed 默认 false 且 dirty，不重算就注册 GO 会先被错误隐藏直到 10s 巡检
    self:ForceRefreshActivity(activityId)
    return nodes[compositeKey]
end

--- 建活动节点：反射子类 → New → 挂对应 TabNode → 建子节点 → 桥接条件事件
---@param cfg table 主表整行
---@param key string tostring(activityId)
---@return table|nil 新节点（失败 nil）
function XActivityCenterAgency:_CreateActivityNode(cfg, key)
    -- 反射取 RedNode 子类（ArenaNew/Theatre6/WelfareSignIn），未配退回 Base
    local NodeCls = self:_GetRedNodeClsByEntryName(cfg.EntryClassName)
    if not NodeCls then return nil end

    local node = NodeCls.New(cfg)
    -- 归一化 Key 为 tostring(activityId)（与 _NodeByKey 复合 string key 一致）
    -- XActivityRedNodeBase:Ctor 设 Key=config.Id (number), 此处覆盖为 string
    node.Key = key

    -- 挂到对应 TabNode
    local tabType = self:ExGetTabTypeByCfg(cfg)
    local tabNode = self._TabNodeByType and self._TabNodeByType[tabType]
    if not tabNode then
        XLog.Warning("[RedNodeTree] 无对应页签节点 tabType=" .. tostring(tabType) .. " id=" .. tostring(cfg.Id))
        return nil
    end
    tabNode:AddChild(node)
    self._NodeByKey[key] = node

    -- 建子节点（OnInitChildren 声明；无子节点时返回 table.empty，可直接遍历）
    local childDefs = node:OnInitChildren()
    for _, def in ipairs(childDefs) do
        self:_BuildChildNode(node, def)
    end

    -- 事件桥接条件模块是外部业务代码（require/GetSubEvents 都可能抛错），单独 xpcall 防拖垮建树链
    local okBind, bindErr = xpcall(self._BindNodeRedPointEvents, debug.traceback, self, node)
    if not okBind then
        XLog.Error("[RedNodeTree] bind red point events failed id=" .. tostring(cfg.Id) .. " err=" .. tostring(bindErr))
    end
    return node
end

--- 按定义建子节点挂父下（XRedNodeBase 通用节点 + RPCondition/RPCustomCheck/First）
--- 契约：parent 必须是 XActivityRedNodeBase（有 .Config）；闭包捕获 parent.Config，parent.Config=nil 会崩（#5）
---@param parent table XActivityRedNodeBase 实例
---@param def table { Key=, RPCondition=, RPCustomCheck=, FirstCheckTimeType= }
function XActivityCenterAgency:_BuildChildNode(parent, def)
    local childKey = parent.Key .. "." .. def.Key
    local child = XRedNodeBase.New(childKey)
    child.RPCondition = def.RPCondition
    child.RPCustomCheck = def.RPCustomCheck
    child.FirstCheckTimeType = def.FirstCheckTimeType
    child.FirstKey = parent.FirstKey .. "_" .. tostring(def.Key)
    -- 子节点 _CalculateRedPoint: RPCondition or RPCustomCheck or First（内联 override）
    function child:_CalculateRedPoint()
        if self.RPCondition then
            if XRedPointManager.CheckConditions(self.RPCondition) then return true end
        end
        if self.RPCustomCheck and self.RPCustomCheck(parent.Config) then return true end
        if self.FirstCheckTimeType then
            local agency = XMVCA.XActivityCenter
            if not agency:IsActivityHidden(parent.Config) then
                if agency:_CheckFirst(parent.Config, self.FirstCheckTimeType, self.FirstKey) then return true end
            end
        end
        return false
    end
    parent:AddChild(child)
    self._NodeByKey[childKey] = child
end

--- 摘 + Release + 清索引（活动结束 / 手动 GM）
---@param activityId number
function XActivityCenterAgency:_DisposeActivityNode(activityId)
    local key = tostring(activityId)
    local node = self._NodeByKey and self._NodeByKey[key]
    if not node then return end
    self:_UnbindNodeRedPointEvents(node)
    if node.Parent then
        node.Parent:RemoveChild(key)
    end
    self:_ReleaseSubtreeIndex(node)
    node:Release()
end

--- 10s 巡检（单遍）：回收列表门控不可见节点 + 收集限时→常驻待迁移，末尾 Refresh(false) 重算聚合
--- 原先巡检/Refresh/迁移检测三连遍历对同一批活动重复做时间窗查询，此处合并为一次遍历；
--- 遍历 _NodeByKey 而非全量 desc 列表：未建节点的活动无需处理，也免去 tostring 分配
function XActivityCenterAgency:_RunRedPointMaintenance()
    local nodes = self._NodeByKey
    if not nodes then return end

    local invisibleIds, transitionIds = {}, {}
    for key, node in pairs(nodes) do
        -- 只处理活动级节点：Key 为纯数字字符串（tab.N / root / "<id>.<child>" 的 tonumber 为 nil）
        local activityId = tonumber(key)
        local cfg = activityId and node.Config
        if cfg then
            if self:IsActivityHidden(cfg) then
                invisibleIds[#invisibleIds + 1] = activityId
            elseif self:_IsTabTransitionDue(node, cfg) then
                transitionIds[#transitionIds + 1] = activityId
            end
        end
    end

    -- 先收集后改：_DisposeActivityNode/_ApplyTabTransition 会改 _NodeByKey 与父节点 Children，pairs 遍历中不可直接改
    for i = 1, #invisibleIds do
        self:_DisposeActivityNode(invisibleIds[i])
    end
    for i = 1, #transitionIds do
        local node = self._NodeByKey and self._NodeByKey[tostring(transitionIds[i])]
        if node then
            self:_ApplyTabTransition(node)
        end
    end

    -- 回收/迁移已标脏 Tab/Root，此处统一重算聚合
    self:Refresh(false)
end

--- 10s 巡检子项（兼容入口）：只回收列表门控不可见节点。定时器走 _RunRedPointMaintenance 单遍版本
function XActivityCenterAgency:_CheckInvisibleActivityNodes()
    if not self._NodeByKey then return end
    local invisibleIds = {}
    for key, node in pairs(self._NodeByKey) do
        -- 只处理活动级节点：Key 为纯数字字符串（tab.N / root / "<id>.<child>" 的 tonumber 为 nil）
        local activityId = tonumber(key)
        if activityId and node.Config and self:IsActivityHidden(node.Config) then
            invisibleIds[#invisibleIds + 1] = activityId
        end
    end
    for i = 1, #invisibleIds do
        self:_DisposeActivityNode(invisibleIds[i])
    end
end

--- 递归清 _NodeByKey 索引（子树）
---@param node table
function XActivityCenterAgency:_ReleaseSubtreeIndex(node)
    if not self._NodeByKey then return end
    self._NodeByKey[node.Key] = nil
    for _, child in pairs(node.Children) do
        self:_ReleaseSubtreeIndex(child)
    end
end

--- Agency OnRelease 尾部调用：释放整棵树
function XActivityCenterAgency:_ReleaseRedPointTree()
    if self._RedPointTreeRoot then
        self._RedPointTreeRoot:Release()
        self._RedPointTreeRoot = nil
    end
    -- 事件桥接监听随树整体注销（节点级解绑只走单活动回收路径）
    if self._RedEventHandlerMap then
        for eventId, handler in pairs(self._RedEventHandlerMap) do
            XEventManager.RemoveEventListener(eventId, handler, self)
        end
    end
    self._RedEventNodeMap = nil
    self._RedEventHandlerMap = nil
    self._NodeByKey = nil
    self._TabNodeByType = nil
    self._RedNodeClsCache = nil
end

--endregion

--region 配置红点事件桥接

-- 旧红点系统在 XRedPointEvent 注册时收集条件声明的 GetSubEvents 并订阅、事件触发自动重算；
-- 树这边由 Agency 建节点时统一桥接：主表 RedPointLogic(条件名)绑活动节点、OnInitChildren 声明的 RPCondition 绑子节点，
-- 事件触发即 ForceRefreshNode 目标节点（标脏+重算+父链含 root）。条件未声明事件则桥接空转，红点只能靠 ForceRefresh 兜底。

---递归收集条件声明的事件 id（含 GetSubConditions 链，语义对齐 XRedPointConditionGroup）
---@param conditionKey string XRedPointConditions 条件名
---@return table { [eventId] = true }（可能为空表：条件未声明任何事件）
function XActivityCenterAgency:_CollectConditionEventIds(conditionKey)
    local eventIds = {}
    local visitedKeys = { [conditionKey] = true }
    self:_CollectConditionEventIdsInternal(conditionKey, eventIds, visitedKeys)
    return eventIds
end

---@param conditionKey string
---@param eventIds table 收集目标（按 eventId 去重）
---@param visitedKeys table 已访问条件（防 GetSubConditions 环导致建树死循环）
function XActivityCenterAgency:_CollectConditionEventIdsInternal(conditionKey, eventIds, visitedKeys)
    local module = XRedPointConditions.GetModule(conditionKey)
    if not module then
        return
    end

    if module.GetSubEvents then
        local ok, events = xpcall(module.GetSubEvents, debug.traceback)
        if ok and events then
            for i = 1, #events do
                local eventId = events[i] and events[i].EventId
                if eventId then
                    eventIds[eventId] = true
                end
            end
        elseif not ok then
            XLog.Error("[RedPointTree] GetSubEvents 报错 condition=" .. tostring(conditionKey) .. ": " .. tostring(events))
        end
    end

    if module.GetSubConditions then
        local ok, subConditionKeys = xpcall(module.GetSubConditions, debug.traceback)
        if ok and subConditionKeys then
            for i = 1, #subConditionKeys do
                local subKey = subConditionKeys[i]
                if subKey and not visitedKeys[subKey] and XRedPointConditions.Conditions[subKey] then
                    visitedKeys[subKey] = true
                    self:_CollectConditionEventIdsInternal(subKey, eventIds, visitedKeys)
                end
            end
        elseif not ok then
            XLog.Error("[RedPointTree] GetSubConditions 报错 condition=" .. tostring(conditionKey) .. ": " .. tostring(subConditionKeys))
        end
    end
end

---绑定条件声明的事件到目标节点 key
---@param conditionKey string
---@param nodeKey string 复合 key（活动节点 tostring(id) 或子节点 "<id>.<childKey>"）
function XActivityCenterAgency:_BindConditionEventsToNode(conditionKey, nodeKey)
    local eventIds = self:_CollectConditionEventIds(conditionKey)
    if next(eventIds) == nil then
        -- 桥接空转：数据变化只能靠各业务 ForceRefresh 兜底（Editor 提示补 GetSubEvents 声明）
        if XMain.IsEditorDebug then
            XLog.Warning("[RedPointTree] 条件未声明 GetSubEvents，事件桥接不生效: " .. tostring(conditionKey) .. " -> " .. tostring(nodeKey))
        end
        return
    end

    local eventNodeMap = self._RedEventNodeMap
    for eventId in pairs(eventIds) do
        local nodeKeys = eventNodeMap[eventId]
        if not nodeKeys then
            nodeKeys = {}
            eventNodeMap[eventId] = nodeKeys
            self:_RegisterRedPointEventListener(eventId)
        end
        nodeKeys[nodeKey] = true
    end
end

---注册一个事件监听（同一 eventId 只注册一次；零参闭包注入 eventId，注销用 _RedEventHandlerMap 存的同一引用）
---@param eventId string
function XActivityCenterAgency:_RegisterRedPointEventListener(eventId)
    local handler = function()
        self:_OnRedPointEventBridge(eventId)
    end
    self._RedEventHandlerMap[eventId] = handler
    XEventManager.AddEventListener(eventId, handler, self)
end

---事件桥接回调：触发事件 → 关心该事件的节点逐个 ForceRefreshNode
---事件参数不参与过滤：条件检测永远用配表 RedPointParam1，事件 args 与其无关，宁可多一次 O(子树+深度) 重算也不漏算
function XActivityCenterAgency:_OnRedPointEventBridge(eventId)
    local nodeKeys = self._RedEventNodeMap and self._RedEventNodeMap[eventId]
    if not nodeKeys then
        return
    end
    for nodeKey in pairs(nodeKeys) do
        self:ForceRefreshNode(nodeKey)
    end
end

---建节点时绑定配置红点事件：主表 RedPointLogic(条件名)绑活动节点、子节点声明的 RPCondition 列表绑子节点
---@param node table XActivityRedNodeBase 实例
function XActivityCenterAgency:_BindNodeRedPointEvents(node)
    local config = node.Config
    local logic = config and config.RedPointLogic
    if not string.IsNilOrEmpty(logic)
            and logic ~= XActivityCenterEnum.RedPointLogic.None then
        if logic == XActivityCenterEnum.RedPointLogic.TaskGroup then
            self:_BindConditionEventsToNode(XRedPointConditions.Types.CONDITION_TASK_LIMIT_TYPE, node.Key)
        elseif XRedPointConditions.Conditions[logic] then
            self:_BindConditionEventsToNode(logic, node.Key)
        end
    end

    local simpleConditions = self:_GetSimplyRedPointConditions(config)
    for i = 1, #simpleConditions do
        local key = simpleConditions[i]
        if key and XRedPointConditions.Conditions[key] then
            local ok, err = xpcall(self._BindConditionEventsToNode, debug.traceback, self, key, node.Key)
            if not ok then
                XLog.Error("[RedPointTree] SimplyRedPointConditions 事件绑定报错 condition=" .. key .. " activity=" .. tostring(config.Id) .. ": " .. tostring(err))
            end
        end
    end

    for _, child in pairs(node.Children) do
        local conditionKeys = child.RPCondition
        if conditionKeys then
            for i = 1, #conditionKeys do
                self:_BindConditionEventsToNode(conditionKeys[i], child.Key)
            end
        end
    end
end

---节点回收时解绑其事件桥接（含子节点：nodeKey 等于本节点 key 或以 node.Key .. "." 为前缀）
---@param node table
function XActivityCenterAgency:_UnbindNodeRedPointEvents(node)
    local eventNodeMap = self._RedEventNodeMap
    if not eventNodeMap then
        return
    end

    local prefix = node.Key .. "."
    local emptyEventIds = {}
    for eventId, nodeKeys in pairs(eventNodeMap) do
        local removed = false
        for nodeKey in pairs(nodeKeys) do
            if nodeKey == node.Key or string.sub(nodeKey, 1, #prefix) == prefix then
                nodeKeys[nodeKey] = nil
                removed = true
            end
        end
        if removed and next(nodeKeys) == nil then
            emptyEventIds[#emptyEventIds + 1] = eventId
        end
    end
    for i = 1, #emptyEventIds do
        self:_UnregisterRedPointEventListener(emptyEventIds[i])
    end
end

---注销一个事件监听并清两侧映射
---@param eventId string
function XActivityCenterAgency:_UnregisterRedPointEventListener(eventId)
    local handler = self._RedEventHandlerMap[eventId]
    if handler then
        XEventManager.RemoveEventListener(eventId, handler, self)
        self._RedEventHandlerMap[eventId] = nil
    end
    self._RedEventNodeMap[eventId] = nil
end

--endregion

--region 查询（O1 读缓存）

--- 查询单活动红点（读 _LastRed 缓存）。列表不显示的活动不建节点，直接 false（且摘除已建节点）
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExIsActivityRedPointShow(activityId)
    if not XTool.IsNumberValid(activityId) then return false end
    local cfg = self:GetActivityCfgById(activityId)
    if not cfg then return false end
    -- 列表不显示（TST 失效/OpenCondition 失败）→ 不参与红点聚合，顺带回收已建节点
    if self:IsActivityHidden(cfg) then
        self:_DisposeActivityNode(activityId)
        return false
    end
    local node = self:_GetOrEnsureNodeByKey(tostring(activityId))
    if not node then return false end
    return node:IsRed()
end

--- 查询某分区页签红点（TabNode.IsRed O1）
---@param tabType number 1=限时 2=周期 3=常驻
---@return boolean
function XActivityCenterAgency:ExIsTabRedPointShow(tabType)
    if not XTool.IsNumberValid(tabType) then return false end
    local tabNode = self._TabNodeByType and self._TabNodeByType[tabType]
    return tabNode and tabNode:IsRed() or false
end

--- 查询整个活动中心红点（Root.IsRed O1）
---@return boolean
function XActivityCenterAgency:ExIsRootRedPointShow()
    return self._RedPointTreeRoot and self._RedPointTreeRoot:IsRed() or false
end

--endregion

--region 驱动（Refresh + ForceRefresh）

--- 后序 DFS 重算 dirty 节点（先子后父，子算完父 _CalculateRedPoint 读子 _LastRed）
---@param node table
---@return boolean 是否有节点红点值发生变化
function XActivityCenterAgency:RefreshNode(node)
    if not node or not node._Dirty then return false end
    local changed = false
    for _, child in pairs(node.Children) do
        if self:RefreshNode(child) then
            changed = true
        end
    end
    local newRed = node:_CalculateRedPoint()
    if newRed ~= node._LastRed then
        node._LastRed = newRed
        node:_ApplyToGameObjects()
        changed = true
    end
    node._Dirty = false
    return changed
end

--- Refresh 入口：force=true 全树标 dirty + RefreshNode(Root) 后序 DFS 重算；false 仅 dirty 节点
---@param force boolean|nil
function XActivityCenterAgency:Refresh(force)
    if not self._RedPointTreeRoot then return end
    if force then
        -- SetDirty 只向上传播，force 需向下设所有节点 dirty（遍历 _NodeByKey 扁平索引）
        if self._NodeByKey then
            for _, node in pairs(self._NodeByKey) do
                node._Dirty = true
            end
        end
    end
    local changed = self:RefreshNode(self._RedPointTreeRoot)
    self:_CleanupDestroyedGOs()
    -- 版本号只在红点值真变化时递增：UI 侧按版本缓存的红点标记不做无效失效
    if changed then
        self:_BumpActivityDataVersion()
    end
end

--- 全树重算（= Refresh(true)）
function XActivityCenterAgency:ForceRefresh()
    self:Refresh(true)
end

--- 单节点 + 子树 + 父链重算（O(子树+树深度)）
---@param compositeKey string
function XActivityCenterAgency:ForceRefreshNode(compositeKey)
    local node = self._NodeByKey and self._NodeByKey[compositeKey]
    if not node then return end
    -- SetDirty 只向上传播；子节点不标脏会被 RefreshNode 的 dirty 早退跳过，
    -- 子节点 _LastRed 永远停在旧值（如任务领完后 FuncBtnTask 仍亮，父节点读子缓存跟着常亮）
    self:_MarkSubtreeDirty(node)
    node:SetDirty() -- 向上传播父链 dirty
    local changed = self:RefreshSubtree(node)
    -- 向上重算父链（子已算完，父 _CalculateRedPoint 读子 _LastRed）
    local p = node.Parent
    while p and p._Dirty do
        local newRed = p:_CalculateRedPoint()
        if newRed ~= p._LastRed then
            p._LastRed = newRed
            p:_ApplyToGameObjects()
            changed = true
        end
        p._Dirty = false
        p = p.Parent
    end
    -- 不做全量 GO 销毁清理：本路径被事件桥接高频调用，O(N) 扫描代价高；
    -- 已销毁 GO 的移除交给 10s Refresh 兜底（_ApplyToGameObjects 对 nil go 已有守卫）
    if changed then
        self:_BumpActivityDataVersion()
    end
end

--- 子树后序 DFS 重算（委派 RefreshNode；保留入口 dirty 早退优化：clean 节点⟹子树 clean）
---@param node table
---@return boolean 是否有节点红点值发生变化
function XActivityCenterAgency:RefreshSubtree(node)
    return self:RefreshNode(node)
end

---向下标脏整棵子树（不含父链）
---@param node table
function XActivityCenterAgency:_MarkSubtreeDirty(node)
    node._Dirty = true
    for _, child in pairs(node.Children) do
        self:_MarkSubtreeDirty(child)
    end
end

--- 语义糖 = ForceRefreshNode(tostring(activityId))
---@param activityId number
function XActivityCenterAgency:ForceRefreshActivity(activityId)
    self:ForceRefreshNode(tostring(activityId))
end

--endregion

--region GameObject 注册

--- 注册 UI GameObject 到节点（_LastRed 变化时 SetActiveEx）；立即应用一次当前缓存值
--- go 类型契约：须具备 .gameObject 字段（XUiObject/Transform）；raw GameObject 不支持，传入崩在源头（#5）
--- 时序契约：此处取 node._LastRed 缓存；若节点 dirty，下一帧 Refresh 会重算纠正。隐藏方向安全（避免红点闪烁）
---@param compositeKey string
---@param go userdata XUiObject 或 Transform（须有 .gameObject）
---@return boolean 是否已挂到节点（false 时 GO 已被隐藏，调用方不应记为已注册，以便后续重试）
function XActivityCenterAgency:RegisterRedPointGO(compositeKey, go)
    if not go then return false end
    local node = self:_GetOrEnsureNodeByKey(compositeKey)
    if not node then
        -- 无节点驱动的 GO 必须显式隐藏：复用 Grid 否则保留上一个活动的红点显隐
        if not XTool.UObjIsNil(go) then
            go.gameObject:SetActiveEx(false)
        end
        XLog.Warning("[RedPointTree] RegisterRedPointGO 节点不存在: " .. tostring(compositeKey))
        return false
    end
    node:RegisterGameObject(go)
    node:_ApplyToGameObjects()
    return true
end

--- 注销（面板 OnDisable/OnDestroy 主动调，防悬挂）
---@param compositeKey string
---@param go userdata
function XActivityCenterAgency:UnregisterRedPointGO(compositeKey, go)
    local node = self._NodeByKey and self._NodeByKey[compositeKey]
    if not node then return end
    node:UnregisterGameObject(go)
end

---每次 Refresh 末尾扫所有持有 GO 的节点, 移除已销毁 go（Unity 销毁后 C# 对象变 null）
--- inner 委派 XRedNodeBase:RemoveDestroyedGameObjects（与 _ApplyToGameObjects 同源，避免逻辑漂移）
--- #_GameObjects>0 守门：无 GO 节点零成本，仅持有 GO 的节点付 inner 代价
function XActivityCenterAgency:_CleanupDestroyedGOs()
    if not self._NodeByKey then return end
    for _, node in pairs(self._NodeByKey) do
        if node._GameObjects and #node._GameObjects > 0 then
            node:RemoveDestroyedGameObjects()
        end
    end
end

--endregion

--region 节点迁移（限时→常驻等）

--- 摘节点挂到新父（不 Release, 子树保留）
---@param compositeKey string
---@param newParentKey string
function XActivityCenterAgency:MoveNode(compositeKey, newParentKey)
    local node = self._NodeByKey and self._NodeByKey[compositeKey]
    local newParent = self._NodeByKey and self._NodeByKey[newParentKey]
    if not node or not newParent then
        XLog.Warning("[RedPointTree] MoveNode 找不到节点: " .. tostring(compositeKey) .. " -> " .. tostring(newParentKey))
        return
    end
    local oldParent = node.Parent
    if oldParent then
        oldParent:RemoveChild(node.Key) -- 不 Release, 子树保留
    end
    newParent:AddChild(node)
end

--- 语义糖 = MoveNode(tostring(activityId), "tab."..newTabType)
---@param activityId number
---@param newTabType number
function XActivityCenterAgency:ExMoveActivityToTab(activityId, newTabType)
    self:MoveNode(tostring(activityId), "tab." .. newTabType)
end

--endregion

--region GM 调试

---GM 调试：打印红点树完整结构（Root→Tab→Activity→子节点），含 red/dirty/GO 数
function XActivityCenterAgency:ExPrintRedPointTree()
    self:InitConfig()
    if not self._RedPointTreeRoot then
        XLog.Debug("[RedPointTree] tree=nil")
        return
    end
    self:Refresh(true)
    XLog.Debug("[RedPointTree] ===== begin =====")
    local function printNode(node, depth)
        if not node then return end
        local indent = string.rep("  ", depth)
        local goCount = node._GameObjects and #node._GameObjects or 0
        local dirtyMark = node._Dirty and " dirty" or ""
        XLog.Debug(string.format("%s[%s] red=%s go=%d%s", indent, tostring(node.Key), tostring(node._LastRed), goCount, dirtyMark))
        local childKeys = {}
        for k in pairs(node.Children or {}) do childKeys[#childKeys + 1] = k end
        table.sort(childKeys)
        for _, k in ipairs(childKeys) do
            printNode(node.Children[k], depth + 1)
        end
    end
    printNode(self._RedPointTreeRoot, 0)
    XLog.Debug("[RedPointTree] ===== end =====")
end

--endregion

return XActivityCenterAgency
