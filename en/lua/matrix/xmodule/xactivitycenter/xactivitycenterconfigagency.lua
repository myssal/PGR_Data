---@type XActivityCenterAgency 配置部分类
local XActivityCenterAgency = XClassPartial("XActivityCenterAgency")

-- 配置表声明
local TableKey = {
    ActivityCenter = {
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Id",
        ReadFunc = XConfigUtil.ReadType.Int,
    },
    -- Tag 图标样式表：Id 即样式 id（1限时/2周期/3常驻/4新手），Icon 为资源全路径
    ActivityCenterTag = {
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Id",
        ReadFunc = XConfigUtil.ReadType.Int,
    },
    -- 全局参数表（Key 字符串主键 + Value 列）：EndingSoonDays 等模块级参数
    ActivityCenterConfig = {
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Key",
        ReadFunc = XConfigUtil.ReadType.String,
    },
    -- 页签展示表：Id = TabType（1推荐/2循环/3常驻/4庆典），Order 决定页签栏顺序，Icon 为图标全路径
    ActivityCenterTab = {
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Id",
        ReadFunc = XConfigUtil.ReadType.Int,
    },
}

-- 页签展示表排序比较器：Order 升序，同 Order 用 Id 兜底；提到模块级避免每次 sort 现建闭包
---@param a table ActivityCenterTab 行
---@param b table ActivityCenterTab 行
---@return boolean
local function CompareTabCfgOrder(a, b)
    local orderA = XTool.IsNumberValid(a.Order) and a.Order or a.Id
    local orderB = XTool.IsNumberValid(b.Order) and b.Order or b.Id
    if orderA ~= orderB then
        return orderA < orderB
    end
    return a.Id < b.Id
end

function XActivityCenterAgency:InitConfig()
    --初始化配置表
    -- InitConfigByTabKey 遍历 TableKey 全部条目按 Client/<parentPath>/<条目名>.tab 注册：
    -- 第一行即同时加载主表、ActivityCenterTag 与 ActivityCenterConfig（同目录 ActivityCenter/，无需二次调用）
    self:InitConfigByTabKey('ActivityCenter', TableKey)
    self._TabCfgOrderCache = nil  -- 页签展示表重载后顺序缓存作废
    self:_BuildActivityIdIndex()  -- 顺手建 desc 索引，跟配表加载绑死
    -- 配表重载（热更/rebuild）后活动集合可能变化：作废查询帧缓存，下次查询按新表重建
    self:ExInvalidateActivityQueryCache()
    -- 配表重载后缺模板告警需重新收集（修表后仍在原会话里运行时能再次告警）
    self._MissingCompleteConditionWarned = {}
    -- 红点树构建：按 desc 列表懒建活动节点（幂等，重复调用不重建已存在节点）
    -- _BuildRedPointTree 内部会自检 _RedPointTreeRoot，若未初始化则先调 _InitRedPointTree
    self:_BuildRedPointTree()
end

---获取主表整行数据
---@param id number
---@return table
function XActivityCenterAgency:GetActivityCfgById(id)
    return self:GetConfigByTabKeyAndIdKey(TableKey.ActivityCenter, id)
end

---获取 Tag 图标配置行（ActivityCenterTag 表，Id 即样式 id：1限时/2周期/3常驻/4新手）
---@param tagId number
---@return table|nil
function XActivityCenterAgency:GetTagCfgById(tagId)
    return self:GetConfigByTabKeyAndIdKey(TableKey.ActivityCenterTag, tagId)
end

---获取页签展示配置行（ActivityCenterTab 表，Id = TabType：1推荐/2循环/3常驻/4庆典）
---@param tabId number
---@return table|nil
function XActivityCenterAgency:GetTabCfgById(tabId)
    return self:GetConfigByTabKeyAndIdKey(TableKey.ActivityCenterTab, tabId)
end

---获取按 (Order, Id) 升序排好的页签配置行数组；表缺失返回只读空表
---缓存挂在 _TabCfgOrderCache，配表重建时由 InitConfig 置 nil 失效
---@return table[]
function XActivityCenterAgency:GetTabCfgsInOrder()
    local cache = self._TabCfgOrderCache
    if cache then
        return cache
    end

    local allCfgs = self:GetAllConfigByTabKey(TableKey.ActivityCenterTab)
    if not allCfgs then
        self._TabCfgOrderCache = table.empty
        return table.empty
    end

    local orderCfgs = {}
    for _, cfg in pairs(allCfgs) do
        orderCfgs[#orderCfgs + 1] = cfg
    end

    if #orderCfgs > 1 then
        table.sort(orderCfgs, CompareTabCfgOrder)
    end

    self._TabCfgOrderCache = orderCfgs
    return orderCfgs
end

---获取全部主表数据
---@return table
function XActivityCenterAgency:GetAllActivityCfgs()
    return self:GetAllConfigByTabKey(TableKey.ActivityCenter)
end

---获取 Config 表全局参数
---@param key string
---@return any
function XActivityCenterAgency:GetConfigValue(key)
    local cfg = self:GetConfigByTabKeyAndIdKey(TableKey.ActivityCenterConfig, key)
    return cfg and cfg.Value
end

---建 activityId desc 索引数组（配表衍生元数据，仅在 InitConfig / 配表 rebuild 时重建）
---长驻内存，遍历期不产生临时表。in-place 复用避免 GC。
---注意：这是全量配表 Id（含未开放/已结束），遍历者必须显式 ExCheckInTime 过滤生效状态
function XActivityCenterAgency:_BuildActivityIdIndex()
    local allCfgs = self:GetAllConfigByTabKey(TableKey.ActivityCenter)
    if not allCfgs then
        self._ActivityIdListDesc = self._ActivityIdListDesc or {}
        for i = #self._ActivityIdListDesc, 1, -1 do self._ActivityIdListDesc[i] = nil end
        return
    end

    local list = self._ActivityIdListDesc
    if not list then
        list = {}
        self._ActivityIdListDesc = list
    else
        for i = #list, 1, -1 do list[i] = nil end
    end

    local idx = 0
    for id in pairs(allCfgs) do
        idx = idx + 1
        list[idx] = id
    end

    table.sort(list, function(a, b)
        if type(a) ~= "number" or type(b) ~= "number" then return false end
        return a > b
    end)
end

---只读 desc 索引数组（不要外部修改；仅供红点树等内部遍历使用）
---@return number[]
function XActivityCenterAgency:GetActivityIdListDesc()
    return self._ActivityIdListDesc or table.empty
end

return XActivityCenterAgency