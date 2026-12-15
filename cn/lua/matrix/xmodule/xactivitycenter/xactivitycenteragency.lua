local XTool = XTool

local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")
local TimeType = XActivityCenterEnum.TimeType
local TabType = XActivityCenterEnum.TabType

-- 红点 Refresh 定时间隔（秒）：限时态到期迁移检测 + dirty 节点重算
local REDPOINT_REFRESH_INTERVAL = 10

---@class XActivityCenterAgency : XAgency
---@field private _Model XActivityCenterModel
---活动中心 Agency 只负责配置表驱动的通用能力：活动开关、分区、时间、跳转和 RedPointLogic 通用红点 checker。
---业务自身红点（如任务可领、签到可领、商店可操作）由具体 Entry 子类实现，并在 UI 层与 RedPointLogic 结果做 or 聚合。
---禁止在 Agency 注册或直接驱动 UI GameObject，Agency 不持有红点节点引用。
local XActivityCenterAgency = XClass(XAgency, "XActivityCenterAgency", true)
--部分类require
XClassPartialRequire("XModule/XActivityCenter/XActivityCenterConfigAgency", "XActivityCenterAgency")
XClassPartialRequire("XModule/XActivityCenter/XActivityCenterRedPointAgency", "XActivityCenterAgency")
XClassPartialRequire("XModule/XActivityCenter/XActivityCenterRedPointTreeAgency", "XActivityCenterAgency")
-- 测试 mock partial（覆盖 Agency 的默认 false 方法，通过 ActivityCenterTestState 全局表控制）
--XClassPartialRequire("XModule/XActivityCenter/XActivityCenterTestAgency", "XActivityCenterAgency")
-- 测试 mock（XActivityCenterTestAgency）不在模块加载时自动合入：

-- 时间类型/页签/完成显示枚举统一在 XActivityCenterEnum（Agency/Control/XUi 组件共用同一份）
local CompleteShowType = XActivityCenterEnum.CompleteShowType

-- 结束红点默认阈值天数（ActivityCenterConfig.EndingSoonDays 缺省时的兜底）
local DEFAULT_ENDING_SOON_DAYS = 3

-- 列表排序比较器提到模块级：不捕获任何 upvalue，避免每次 table.sort 现场创建闭包对象
---@param a table 主表整行
---@param b table 主表整行
---@return boolean
local function CompareActivityBySortThenId(a, b)
    local sortA, sortB = a.Sort or 0, b.Sort or 0
    if sortA ~= sortB then
        return sortA < sortB
    end
    return a.Id < b.Id
end

---@param a table 主表整行
---@param b table 主表整行
---@return boolean
local function CompareActivityById(a, b)
    return a.Id < b.Id
end

---排序拼装：正表按 (Sort, Id) 升序（Sort 相同用 Id 兜底，避免 pairs 顺序不定导致抖动），
---完成置底组按 Id 升序（主表行序与 Id 升序一致）整组拼到正表末尾
---@param buckets table 收集桶 { tabLists, tailLists }
local function SortAndAssembleTabLists(buckets)
    for tabType, list in pairs(buckets.tabLists) do
        if #list > 1 then
            table.sort(list, CompareActivityBySortThenId)
        end
        local tail = buckets.tailLists[tabType]
        if tail then
            table.sort(tail, CompareActivityById)
            for i = 1, #tail do
                list[#list + 1] = tail[i]
            end
        end
    end
end

-- 活动归类映射：按整行配置判定（新手/常驻需要读 Completion/TST，不能只看 TimeType）

---按整行配置归类页签
---限时→推荐；周期→循环；常驻在 TemporaryShowTime 期内→推荐，否则常驻；
---新手 CompleteCondition 达成→常驻，否则推荐；庆典→庆典（页面型页签）
---@param cfg table 主表整行
---@return number TabType
function XActivityCenterAgency:ExGetTabTypeByCfg(cfg)
    if not cfg then return TabType.TimeLimit end

    local timeType = cfg.TimeType
    if timeType == TimeType.TimeLimit then
        return TabType.TimeLimit
    end
    if timeType == TimeType.Period then
        return TabType.Period
    end
    if timeType == TimeType.Permanent then
        if XTool.IsNumberValid(cfg.TemporaryShowTime)
                and XFunctionManager.CheckInTimeByTimeId(cfg.TemporaryShowTime, false) then
            return TabType.TimeLimit
        end
        return TabType.Permanent
    end
    if timeType == TimeType.Novice then
        if self:ExCheckIsClear(cfg.Id) then
            return TabType.Permanent
        end
        return TabType.TimeLimit
    end
    if timeType == TimeType.Festival then
        return TabType.Festival
    end
    return TabType.TimeLimit
end

function XActivityCenterAgency:OnInit()
    -- 同帧缓存容器必须先于 InitConfig 初始化：InitConfig 末尾会建红点树，
    -- 建树链 ExGetTabTypeByCfg → ExCheckIsClear 在配表加载期就会读写这些字段
    -- 查询缓存（帧内）：一次遍历同时产出 4 个页签列表 + 活动→页签反查索引 + 当前激活庆典行；
    -- 单次刷新链里多消费方重复调用同一批查询，只算一次；失效点见 ExInvalidateActivityQueryCache
    self._ActivityDataVersion = 0
    self._QueryCacheFrame = -1
    self._TabActivitiesCache = {}
    self._ActivityTabIndex = {}
    self._TabActivityTailBuffer = {} -- 置底组复用缓冲区（内部使用，每次重建 in-place 清空）
    self._ActiveFestivalCache = nil
    -- 完成态同帧缓存：分区归类/列表 Grid/红点树 IsRed/EndingSoon checker 同帧重复消费同一求值结果；
    -- 失效点见 ExInvalidateActivityQueryCache（数据事件/帧内状态模拟），跨帧由帧号自然过期
    self._IsClearCacheFrame = -1
    self._IsClearCache = {}

    self:InitConfig()

    -- 初始化成员变量（不高频 new，一次性初始化）
    self._EndingSoonDays = tonumber(self:GetConfigValue("EndingSoonDays")) or DEFAULT_ENDING_SOON_DAYS
    self._NewActivityReadKeyMap = {}
    self._NewActivityReadKeyPlayerId = XPlayer.Id

    -- 红点树：先建空壳 Root + 3 TabNode，再按 desc 列表懒建活动节点
    -- 顺序：_InitRedPointTree 必须在 _BuildRedPointTree 之前（后者依赖 _NodeByKey）
    -- _BuildRedPointTree 幂等：重复调用不会重建已存在节点，新增活动自动懒建
    self:_InitRedPointTree()
    self:_BuildRedPointTree()

    -- 红点定时驱动：10s 一次 Refresh(false)（仅 dirty 节点重算 + 限时到期迁移检测）
    -- 必须在树初始化之后启动，否则定时器回调读 _RedPointTreeRoot 为 nil 直接 return
    self:_StartRedPointTimer()
end

function XActivityCenterAgency:InitRpc()
    --注册服务器事件注册
    --XRpc.XXX or self:AddRpc
    -- 当前先监听各子模块 Notify 聚合
end

function XActivityCenterAgency:InitEvent()
    -- 登录会清空全局监听，但启动时建好的红点树和回调仍保留。
    for eventId, handler in pairs(self._RedEventHandlerMap or table.empty) do
        XEventManager.AddEventListener(eventId, handler, self)
    end
end

function XActivityCenterAgency:OnRelease()
    -- 先停定时器：防止回调在树释放中途触发读 nil _RedPointTreeRoot
    self:_StopRedPointTimer()
    self._NewActivityReadKeyMap = nil
    self._NewActivityReadKeyPlayerId = nil
    self._TabActivitiesCache = nil
    self._ActivityTabIndex = nil
    self._TabActivityTailBuffer = nil
    self._ActiveFestivalCache = nil
    self:_ReleaseRedPointTree()
end

--region 红点定时驱动

--- 启动红点 Refresh 定时器（10s 一次：失效节点回收 + dirty 节点重算 + 限时到期迁移检测）
--- 幂等：已启动则跳过。在 OnInit 末尾调（树初始化之后）
function XActivityCenterAgency:_StartRedPointTimer()
    if self._RedPointTimerId then return end
    -- ScheduleForever(interval_ms, delay_ms)：interval 用 XScheduleManager.SECOND 换算秒→毫秒
    -- 不缓存 closure 到 upvalue：self 捕获足够，且回调内 nil _RedPointTreeRoot 时 Refresh 自带 nil 守卫直接 return
    -- 巡检在最前：回收失效节点（RemoveChild 自动标脏 Tab/Root），紧随的 Refresh 重算聚合
    self._RedPointTimerId = XScheduleManager.ScheduleForever(function()
        -- 单遍巡检：回收列表门控不可见节点 + 收集待迁移，末尾 Refresh(false) 重算聚合
        self:_RunRedPointMaintenance()
    end, REDPOINT_REFRESH_INTERVAL * XScheduleManager.SECOND, 0)
end

--- 停止红点 Refresh 定时器。在 OnRelease 起始调（树释放之前）
function XActivityCenterAgency:_StopRedPointTimer()
    if self._RedPointTimerId then
        XScheduleManager.UnSchedule(self._RedPointTimerId)
        self._RedPointTimerId = nil
    end
end

--endregion

----------public start----------

--region 配置读取方法已移至 XActivityCenterConfigAgency（XClassPartial 合入本类）
-- 子表读取（按 SubTablePath/SubTableKey 取整行）已下沉到 XActivityCenterControl 通用单表加载器，
-- 由 Entry 经面板 Control 直接取行 + 自己做字段解析，Agency 不再认识子表语义。
--endregion

--region 时间标签格式化（从 Control 移入，Agency 不可引用 Control）

---获取活动剩余时间文本（委托 XTimeUtil）
---@param activityId number
---@return string
function XActivityCenterAgency:ExGetRunningTimeStr(activityId)
    local timeId = self:ExGetLimitedTimeTimeId(activityId)
    if not XTool.IsNumberValid(timeId) then return "" end
    return XTimeUtil.GetEndingSoonTextByTimeId(timeId)
end

--region 活动开关查询

---限时/新手/庆典活动 TemporaryShowTime 失效（未开始/已过期）→ 列表不可见（不进任何页签）
---列表可见性（ExGetTabActivities）、红点树建节点共用 IsActivityHidden（本口径 + OpenCondition 口径）
---@param cfg table 主表整行
---@return boolean
function XActivityCenterAgency:IsActivityHiddenByTemporaryShowTime(cfg)
    return (cfg.TimeType == TimeType.TimeLimit or cfg.TimeType == TimeType.Novice
            or cfg.TimeType == TimeType.Festival)
        and XTool.IsNumberValid(cfg.TemporaryShowTime)
        and not XFunctionManager.CheckInTimeByTimeId(cfg.TemporaryShowTime, false)
end

---OpenCondition 求值失败（Condition 行 id 判定为不通过）→ 列表不可见（不进任何页签）
---口径：未配置（0/空）不剔除；条件表无该模板不剔除（配表问题不该让活动凭空消失）；有模板且求值 false 才剔除
---注意与 ExCheckInTime 的区别：后者为兼容历史 TimeId 语义还有 CheckInTimeByTimeId 回落，本方法只认 Condition 模板
---@param cfg table 主表整行
---@return boolean
function XActivityCenterAgency:IsActivityHiddenByOpenCondition(cfg)
    if not cfg then return false end
    local conditionId = cfg.OpenCondition
    if not XTool.IsNumberValid(conditionId) then return false end
    if not XConditionManager.GetAllConditionTemplate()[conditionId] then return false end
    return not XConditionManager.CheckCondition(conditionId)
end

---活动是否应从列表里隐藏（列表查询/反查索引/红点树建节点与回收共用此单一口径）
---任一口径命中即隐藏：TemporaryShowTime 失效、OpenCondition 求值失败
---@param cfg table 主表整行
---@return boolean
function XActivityCenterAgency:IsActivityHidden(cfg)
    if not cfg then return false end
    return self:IsActivityHiddenByTemporaryShowTime(cfg) or self:IsActivityHiddenByOpenCondition(cfg)
end

---检查活动是否当前开放
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExCheckInTime(activityId)
    -- 配置读取走 Agency 的 _TabConfig，不走 Model 的 _ConfigUtil
    local config = self:GetActivityCfgById(activityId)
    if not config then return false end

    -- 限时/新手/庆典活动：TemporaryShowTime 失效 → 直接隐藏
    if self:IsActivityHiddenByTemporaryShowTime(config) then
        return false
    end

    -- OpenCondition：优先按 Condition 行 id 求值（现网配置形态），未命中再走历史 TimeId 语义
    if XTool.IsNumberValid(config.OpenCondition) then
        if XConditionManager.GetAllConditionTemplate()[config.OpenCondition] then
            local isConditionPass = XConditionManager.CheckCondition(config.OpenCondition)
            return isConditionPass
        end
        return XFunctionManager.CheckInTimeByTimeId(config.OpenCondition, true)
    end
    return true  -- 无开放条件则默认开放
end

---获取活动剩余时间（秒）（委托 XTimeUtil）
---@param activityId number
---@return number
function XActivityCenterAgency:ExGetActivityLeftTime(activityId)
    local timeId = self:ExGetLimitedTimeTimeId(activityId)
    if not XTool.IsNumberValid(timeId) then return 0 end
    return XTimeUtil.GetLeftTimeByTimeId(timeId)
end

---检查活动是否应该显示"限时"标签
---规则：TimeLimit/Novice 优先看 TemporaryShowTime 是否在周期内，没有则看 OpenCondition；Permanent 看 TemporaryShowTime
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExCheckHasTimeLimitTag(activityId)
    local config = self:GetActivityCfgById(activityId)
    if not config then return false end

    -- 限时/新手/庆典活动 → 优先检查 TemporaryShowTime，没有则看 OpenCondition
    if config.TimeType == TimeType.TimeLimit or config.TimeType == TimeType.Novice
            or config.TimeType == TimeType.Festival then
        if XTool.IsNumberValid(config.TemporaryShowTime) then
            return XFunctionManager.CheckInTimeByTimeId(config.TemporaryShowTime, false)
        end
        return XTool.IsNumberValid(config.OpenCondition)
    end

    -- 常驻活动在 TemporaryShowTime 周期内 → 显示限时标签
    if config.TimeType == TimeType.Permanent and XTool.IsNumberValid(config.TemporaryShowTime) then
        return XFunctionManager.CheckInTimeByTimeId(config.TemporaryShowTime, false)
    end

    return false
end

---检查活动是否应该显示列表项"限时"倒计时标签（剩余 ≤ EndingSoonDays 天才显示）
---资格由 ExCheckHasTimeLimitTag 判，资格通过后一律按剩余时间收口，不按 TimeType 分流：
---常驻活动在 TemporaryShowTime 展示期内会被 ExGetTabTypeByCfg 归到推荐页签当限时活动展示，
---同样要过阈值，否则展示期一开就挂满「65天」这类倒计时
---周期不参与：ExCheckHasTimeLimitTag 对 TimeType=2 恒 false，其 TemporaryShowTime 填的是子玩法窗口而非活动结束时间
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExCheckIsShowTimeLimitTag(activityId)
    if not self:ExCheckHasTimeLimitTag(activityId) then
        return false
    end

    local timeId = self:ExGetLimitedTimeTimeId(activityId)
    if not XTool.IsNumberValid(timeId) then return false end
    return XTimeUtil.CheckEndingSoon(XTimeUtil.GetLeftTimeByTimeId(timeId), self._EndingSoonDays)
end

---获取活动"限时"标签对应的 TimeId（用于计算剩余时间）
---TimeLimit/Novice → 优先 TemporaryShowTime，fallback OpenCondition；Permanent+TemporaryShowTime → TemporaryShowTime
---@param activityId number
---@return number|nil
function XActivityCenterAgency:ExGetLimitedTimeTimeId(activityId)
    local config = self:GetActivityCfgById(activityId)
    if not config then return nil end

    -- 限时/新手/庆典活动：优先用 TemporaryShowTime（限时展示时间），没有则 fallback OpenCondition
    if config.TimeType == TimeType.TimeLimit or config.TimeType == TimeType.Novice
            or config.TimeType == TimeType.Festival then
        if XTool.IsNumberValid(config.TemporaryShowTime) then
            return config.TemporaryShowTime
        end
        return config.OpenCondition
    end

    -- 常驻活动：TemporaryShowTime 在周期内才返回，否则 nil
    if config.TimeType == TimeType.Permanent and XTool.IsNumberValid(config.TemporaryShowTime) then
        if XFunctionManager.CheckInTimeByTimeId(config.TemporaryShowTime, false) then
            return config.TemporaryShowTime
        end
        return nil  -- TST 已过期，不需要倒计时
    end

    return nil
end

---获取活动开放时间 TimeId（主表 OpenTimeId 列迁移期口径）
---列已导出（字段存在，含 0=列在、行内未填）→ 原样返回，绝不回落 OpenCondition（现网该列填 Condition 行 id，当时间用恒错）
---列未导出（迁移期，表未加列）→ 兼容旧口径：仅限时族（TimeLimit/Novice/Festival）且未配 TemporaryShowTime 时
---返回 OpenCondition，其余（Permanent/Period、或 TST 有效）返回 nil
---@param config table 主表整行
---@return number|nil
function XActivityCenterAgency:GetOpenTimeIdByCfg(config)
    if not config then return nil end
    if config.OpenTimeId ~= nil then
        return config.OpenTimeId
    end
    local isLimitTimeFamily = config.TimeType == TimeType.TimeLimit
            or config.TimeType == TimeType.Novice
            or config.TimeType == TimeType.Festival
    if isLimitTimeFamily and not XTool.IsNumberValid(config.TemporaryShowTime) then
        return config.OpenCondition
    end
    return nil
end

---检查活动是否已完成（CompleteCondition 达成）
---同帧内多消费方共享同一份求值结果（失效时机与查询缓存一致，见 ExInvalidateActivityQueryCache）
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExCheckIsClear(activityId)
    local frame = CS.UnityEngine.Time.frameCount
    local cache = self._IsClearCache
    if self._IsClearCacheFrame ~= frame then
        self._IsClearCacheFrame = frame
        -- in-place 清空复用，避免每帧 new 表
        for key in pairs(cache) do
            cache[key] = nil
        end
    end
    local cached = cache[activityId]
    if cached ~= nil then
        return cached
    end

    local isClear = false
    local config = self:GetActivityCfgById(activityId)
    if config then
        local conditionId = config.CompleteCondition
        if XTool.IsNumberValid(conditionId) then
            if XConditionManager.GetAllConditionTemplate()[conditionId] then
                isClear = XConditionManager.CheckCondition(conditionId)
            else
                -- 条件模板缺失：沿用 CheckCondition 的缺省语义（DefaultRet=true，视为已完成），
                -- 但不去调它——缺模板时它每次会打 3 条带堆栈 Error（实测单次约 14ms），
                -- 而活动归类缓存每次重建都会对本活动求值一次，一次页签切换就是两次
                self:_WarnMissingCompleteCondition(activityId, conditionId)
                isClear = true
            end
        end
    end
    cache[activityId] = isClear
    return isClear
end

---CompleteCondition 缺模板只告警一次（同一活动不重复打日志，避免归类重建时刷屏/卡顿）
---@param activityId number
---@param conditionId number
function XActivityCenterAgency:_WarnMissingCompleteCondition(activityId, conditionId)
    local warned = self._MissingCompleteConditionWarned
    if not warned then
        warned = {}
        self._MissingCompleteConditionWarned = warned
    end
    if warned[activityId] then
        return
    end
    warned[activityId] = true
    XLog.Warning("XActivityCenter: 活动 " .. tostring(activityId) .. " 的 CompleteCondition="
        .. tostring(conditionId) .. " 在条件表中不存在，完成态按已完成处理；请检查配表")
end

---活动是否因"完成条件达成且配置为完成后隐藏"而不再显示入口
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExIsActivityHiddenByComplete(activityId)
    local config = self:GetActivityCfgById(activityId)
    if not config or config.CompleteShowType ~= CompleteShowType.Hide then
        return false
    end
    return self:ExCheckIsClear(activityId)
end

---获取当前激活的庆典行（TimeType=5 且 ExCheckInTime 通过，Sort 最小）
---庆典行必须配 TemporaryShowTime（TimeId），否则 ExCheckInTime 默认开放、入口常显；
---同一时间多个庆典只取 Sort 最小的一条并告警（当前不支持多入口）
---@return table|nil
function XActivityCenterAgency:ExGetActiveFestival()
    self:_EnsureActivityQueryCache()
    return self._ActiveFestivalCache
end

---获取指定分区的活动列表
---完成后显示类型（CompleteShowType）：1=完成置底仍可进入，2=完成隐藏入口；未配置保持原有表现
---@param tabType number 1=推荐(限时) 2=循环(周期) 3=常驻 4=庆典
---@return table activityConfig列表（帧内只读，调用方不得修改）
function XActivityCenterAgency:ExGetTabActivities(tabType)
    self:_EnsureActivityQueryCache()
    return self._TabActivitiesCache[tabType] or table.empty
end

---帧内查询缓存单次构建：一次遍历同时产出
---① 4 个页签列表（未完成按 Sort 升序、完成置底组按 Id 升序）
---② activityId → tabType 反查索引（归类互斥，O1 反查）
---③ 当前激活庆典行（TimeType=Festival 且 ExCheckInTime 通过，Sort 最小）
---原先每个页签查询各自遍历全量配表归类一遍（4 倍开销），本实现只归一次
function XActivityCenterAgency:_EnsureActivityQueryCache()
    local frame = CS.UnityEngine.Time.frameCount
    if self._QueryCacheFrame == frame then
        return
    end
    self._QueryCacheFrame = frame

    -- 正表每轮新建（对外返回，调用方可能跨帧持有旧表）；置底组与反查索引仅内部使用，复用缓冲区免每轮 new
    local buckets = {
        tabLists = {},      -- [tabType] = 正表（未完成 + 完成但不置底）
        tailLists = self:_TakeTabActivityTailBuffer(), -- [tabType] = 完成置底组（排序后拼到正表末尾）
        tabIndex = self:_TakeActivityTabIndexBuffer(), -- [activityId] = tabType
        festivalCount = 0,
        festivalCfg = nil,
    }
    for _, cfg in pairs(self:GetAllActivityCfgs() or table.empty) do
        self:_CollectTabActivity(cfg, buckets)
    end

    SortAndAssembleTabLists(buckets)

    if buckets.festivalCount > 1 then
        XLog.Warning("[ActivityCenter] 同时激活多个庆典，只取 Sort 最小的一条，id=" .. tostring(buckets.festivalCfg and buckets.festivalCfg.Id))
    end

    self._TabActivitiesCache = buckets.tabLists
    self._ActivityTabIndex = buckets.tabIndex
    self._ActiveFestivalCache = buckets.festivalCfg
end

---取置底组缓冲区（复用成员表，取用时 in-place 清空；仅内部使用，不对外暴露）
---@return table
function XActivityCenterAgency:_TakeTabActivityTailBuffer()
    local buffer = self._TabActivityTailBuffer
    if not buffer then
        buffer = {}
        self._TabActivityTailBuffer = buffer
    end
    for _, tail in pairs(buffer) do
        for i = #tail, 1, -1 do
            tail[i] = nil
        end
    end
    return buffer
end

---取反查索引缓冲区（复用成员表，取用时 in-place 清空）
---@return table
function XActivityCenterAgency:_TakeActivityTabIndexBuffer()
    local buffer = self._ActivityTabIndex
    if not buffer then
        buffer = {}
        self._ActivityTabIndex = buffer
    end
    for key in pairs(buffer) do
        buffer[key] = nil
    end
    return buffer
end

---单行归类收集（由 _EnsureActivityQueryCache 逐行调用，早退式分流）
---顺序：庆典候选统计 → 列表门控剔除（TST 失效/OpenCondition 失败） → 完成态求值 → Hide 剔除 / KeepAtEnd 进置底组 / 其余进正表
---@param cfg table 主表整行
---@param buckets table 收集桶 { tabLists, tailLists, tabIndex, festivalCount, festivalCfg }
function XActivityCenterAgency:_CollectTabActivity(cfg, buckets)
    local tabType = self:ExGetTabTypeByCfg(cfg)

    -- 庆典候选：TimeType=Festival 且当前开放（ExCheckInTime 含 TST/OpenCondition 判定）
    if tabType == TabType.Festival and self:ExCheckInTime(cfg.Id) then
        buckets.festivalCount = buckets.festivalCount + 1
        if not buckets.festivalCfg or (cfg.Sort or 0) < (buckets.festivalCfg.Sort or 0) then
            buckets.festivalCfg = cfg
        end
    end

    -- 列表门控不可见的活动（TST 失效 / OpenCondition 求值失败）：不进任何页签，也不进反查索引
    if self:IsActivityHidden(cfg) then
        return
    end

    -- 完成态只在 Hide/KeepAtEnd 两种显示类型下才求值（每行至多一次）
    local showType = cfg.CompleteShowType
    local isClear = false
    if showType == CompleteShowType.Hide or showType == CompleteShowType.KeepAtEnd then
        isClear = self:ExCheckIsClear(cfg.Id)
    end

    -- 完成条件达成且配置为完成即隐藏：不进任何页签
    if showType == CompleteShowType.Hide and isClear then
        return
    end

    local list = buckets.tabLists[tabType]
    if not list then
        list = {}
        buckets.tabLists[tabType] = list
    end
    buckets.tabIndex[cfg.Id] = tabType
    -- 列表归类可能晚于建树；只记归属偏差，不在查询途中迁移或触发红点回调。
    if not self._TabRedPointOwnershipDirty and self._NodeByKey then
        local node = self._NodeByKey[tostring(cfg.Id)]
        if node and node.Parent ~= self._TabNodeByType[tabType] then
            self._TabRedPointOwnershipDirty = true
        end
    end

    -- 完成置底：先进置底组，排序阶段统一拼到正表末尾
    if showType == CompleteShowType.KeepAtEnd and isClear then
        local tail = buckets.tailLists[tabType]
        if not tail then
            tail = {}
            buckets.tailLists[tabType] = tail
        end
        tail[#tail + 1] = cfg
        return
    end
    list[#list + 1] = cfg
end

--region 查询数据版本（供 UI 侧红点标记缓存失效）

---显式失效活动查询帧缓存：状态在帧内被同步改变（条件/完成/隐藏模拟、返回刷新）时由调用方主动调
---只作废版本标记：列表/反查索引/完成态缓存都在下次查询时重建（索引与置底组 in-place 复用，不额外分配）
function XActivityCenterAgency:ExInvalidateActivityQueryCache()
    self._QueryCacheFrame = -1
    self._IsClearCacheFrame = -1
end

---活动数据版本号：红点树刷新/节点刷新/页签迁移/首亮已读时递增
---UI 侧（列表红点遮挡提示）按版本缓存标记，版本变化才重算，避免滚动事件里反复查红点树
function XActivityCenterAgency:ExGetActivityDataVersion()
    return self._ActivityDataVersion or 0
end

function XActivityCenterAgency:_BumpActivityDataVersion()
    self._ActivityDataVersion = (self._ActivityDataVersion or 0) + 1
end

--endregion

--endregion

-- 任务/商店/核心奖励查询已移除（推模型）：业务红点和按钮状态由 Entry 在 OnRefreshExtra/OnRefreshExtraRedPoint 内
-- 直接调旧子模块原生方法取数，再推入 FuncBtnTask/FuncBtnShop。Agency 只保留配表通用红点 checker。

--region 跳转入口

---反查 activityId 所在页签（读帧内归类索引，O1）
---活动只属一个页签（归类互斥），索引在 _EnsureActivityQueryCache 计算列表时顺带建立；
---完成即隐藏（CompleteShowType=Hide）的活动不在任何页签，返回 nil
---@param activityId number
---@return number|nil tabType，活动不在任何可见页签返回 nil
function XActivityCenterAgency:ExGetTabTypeByActivityId(activityId)
    if not XTool.IsNumberValid(activityId) then return nil end
    self:_EnsureActivityQueryCache()
    return self._ActivityTabIndex[activityId]
end

---打开活动中心默认页签（限时页签 + 首个活动）
function XActivityCenterAgency:ExOpenActivityCenter()
    XLuaUiManager.Open("UiActivityCenter")
end

---活动中心总入口（主界面 BtnActivityBrief）是否显示：常驻开放
---只看功能号与服务端屏蔽开关，不看活动时间窗——入口原先最后一道时间门是旧简报表 ActivityBrief.TimeId，
---与活动中心本身无关，已解耦；活动有无只影响面板内列表与红点，不影响入口存在
---@return boolean
function XActivityCenterAgency:ExCheckEntryShow()
    if XUiManager.IsHideFunc then
        return false
    end
    return XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.ActivityBrief)
end

---打开活动中心并跳转指定活动 Entry（自动反查所在页签 + 选中 + 列表高亮）
---@param activityId number 活动 id
---@param entryParams table 目标活动首次打开时的参数
function XActivityCenterAgency:ExOpenActivityByActivityId(activityId, entryParams)
    if not XTool.IsNumberValid(activityId) then
        self:ExOpenActivityCenter()
        return
    end
    -- tabType 传 nil：OnStart 内部据 activityId 反查页签，确保列表/页签/Entry 三者一致
    XLuaUiManager.Open("UiActivityCenter", nil, activityId, entryParams)
end

function XActivityCenterAgency:ExOpenSignCardForRetroactiveGuide(packageId, playGuide)
    for _, cfg in pairs(self:GetAllActivityCfgs()) do
        if cfg.EntryClassName == "XUiActivityEntrySignCard" then
            local signCard = XSignInConfigs.GetSignCardConfig(tonumber(cfg.SubTableKey))
            if signCard and signCard.Param[2] == packageId then
                self:ExOpenActivityByActivityId(cfg.Id, { PlayRetroactiveGuide = playGuide })
                return
            end
        end
    end
end

---打开活动中心并跳转指定页签（选中该页签首个活动）
---@param tabType number 1=推荐(限时) 2=循环(周期) 3=常驻 4=庆典
function XActivityCenterAgency:ExOpenActivityByTab(tabType)
    if not XTool.IsNumberValid(tabType) then
        self:ExOpenActivityCenter()
        return
    end
    XLuaUiManager.Open("UiActivityCenter", tabType)
end

--- CustomParams[1] 配了活动 id 就跳该活动，没配则打开默认页签
---@param skipCfg XTableSkipFunctional
---@return boolean
function XActivityCenterAgency:ExOnSkip(skipCfg)
    local activityId = skipCfg and skipCfg.CustomParams and skipCfg.CustomParams[1]
    if XTool.IsNumberValid(activityId) then
        self:ExOpenActivityByActivityId(activityId)
    else
        self:ExOpenActivityCenter()
    end
    return true
end

--endregion

--region 红点查询

---检查配表 RedPointLogic 通用红点状态
---这里只处理策划配置的活动级 checker；Entry 自己的业务红点不放在 Agency，
---由 XUiActivityCenter:IsActivityRedPointShow 在 UI 层与本结果做 or 聚合。
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExCheckIsShowRedPoint(activityId)
    local config = self:GetActivityCfgById(activityId)
    if not config then return false end

    local logicResult = self:_CalcConfigRedPoint(config)
    return logicResult
end

--endregion

----------private----------

return XActivityCenterAgency
