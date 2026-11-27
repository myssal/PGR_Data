---@class XUiActivityEntryLoader
---Entry 类加载器（对标 MVCA 的 XMVCACls）：先按登记表路径加载；登记表没有时按 Entry/Activity/<类名> 约定再试一次。
---基类是唯一例外：走固定地址直接 require，不查登记表也不走约定。
local XUiActivityEntryPath = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryPath")

local ENTRY_BASE_PATH = "XUi/XUiActivityCenter/Entry/XUiActivityEntryBase"
local FESTIVAL_ENTRY_BASE_PATH = "XUi/XUiActivityCenter/Entry/XUiActivityEntryFestivalBase"

---@type table<string, table> 已加载的 Entry 类缓存（className → class）
local _EntryClassCache = {}
---@type table<string, boolean> 失败标记：同一名字只报一次，避免列表每次刷新重复打日志
local _LoadFailedMark = {}
local _BaseClass
local _FestivalBaseClass

local XUiActivityEntryLoader = {}

---Entry 基类（固定地址，不查登记表）
---@return table
function XUiActivityEntryLoader.GetBase()
    if not _BaseClass then
        _BaseClass = require(ENTRY_BASE_PATH)
    end
    return _BaseClass
end

---庆典整页基类（固定地址，不查登记表）
---@return table
function XUiActivityEntryLoader.GetFestivalBase()
    if not _FestivalBaseClass then
        _FestivalBaseClass = require(FESTIVAL_ENTRY_BASE_PATH)
    end
    return _FestivalBaseClass
end

---按主表 EntryClassName 原字符串取 Entry 类：登记表路径 → 约定路径 → require → 缓存
---未登记且约定路径也加载失败时返回 nil，由调用方回落基类（失败只报一次）
---@param entryClassName string|nil
---@return table|nil Entry 类
function XUiActivityEntryLoader.GetEntryClass(entryClassName)
    if not entryClassName then
        return nil
    end
    local cachedCls = _EntryClassCache[entryClassName]
    if cachedCls then
        return cachedCls
    end
    if _LoadFailedMark[entryClassName] then
        return nil
    end

    local registeredPath = XUiActivityEntryPath.GetPath(entryClassName)
    local loadPath = registeredPath
    local sourceDesc = "登记表路径"
    if not loadPath then
        -- 登记表漏写：按 Activity 同名约定再试一次，省掉"新增活动忘登记"
        loadPath = XUiActivityEntryPath.GetConventionPath(entryClassName)
        sourceDesc = "Activity 约定路径（未登记，建议在 XUiActivityEntryPath.lua 补一行）"
    end

    -- 路径不可用/文件缺失/加载报错属开发期错误：兜住不掀断整条选中链，回退基类并由日志指明具体路径
    local ok, loaded = xpcall(require, debug.traceback, loadPath)
    if not ok then
        _LoadFailedMark[entryClassName] = true
        XLog.Error(string.format("[ActivityCenter] Entry 类加载失败，按基类降级: %s, %s=%s, err=%s",
                entryClassName, sourceDesc, loadPath, tostring(loaded)))
        return nil
    end
    _EntryClassCache[entryClassName] = loaded
    return loaded
end

---清缓存（热重载/调试用；F3 重载本文件即自然重建，业务代码无需调用）
function XUiActivityEntryLoader.ClearCache()
    _EntryClassCache = {}
    _LoadFailedMark = {}
end

return XUiActivityEntryLoader
