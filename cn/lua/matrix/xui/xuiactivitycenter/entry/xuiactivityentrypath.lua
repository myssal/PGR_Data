---@class XUiActivityEntryPath
---Entry 类路径登记表（对标 MVCA 的 ModuleId）：主表 EntryClassName 原字符串 → lua 文件路径。
---只登记"约定路径覆盖不到"的例外；普通活动不登记，加载器按 Entry/Activity/<类名> 自动命中。
---解析顺序：本表 → Entry/Activity/<类名> 约定 → 回落基类。
local XUiActivityEntryPath = {}

-- 约定目录：加载器对表里没有的名字按此拼接一次
local ENTRY_ACTIVITY_DIR = "XUi/XUiActivityCenter/Entry/Activity/"

---只放例外：非 Activity 目录（如庆典 Festival/）、或类名与文件名不同名（别名）
---key 必须与主表 EntryClassName 完全一致（不 strip 前缀、不改大小写），value 写完整路径
local _EntryPathMap = {
    -- Entry/Festival/：庆典整页 Entry，不在 Activity 目录，约定覆盖不到，必须显式登记
    XUiActivityEntryAnniversary7th = "XUi/XUiActivityCenter/Entry/Festival/XUiActivityEntryAnniversary7th",
}

---取登记路径（纯查表，不做文件系统探测）
---@param entryClassName string|nil 主表 EntryClassName 原字符串
---@return string|nil path 未登记返回 nil（交给 GetConventionPath 再试一次）
function XUiActivityEntryPath.GetPath(entryClassName)
    if not entryClassName then
        return nil
    end
    return _EntryPathMap[entryClassName]
end

---约定路径：Entry/Activity/<类名>，只在登记表没有时使用
---@param entryClassName string|nil 主表 EntryClassName 原字符串
---@return string|nil path 类名为空返回 nil
function XUiActivityEntryPath.GetConventionPath(entryClassName)
    if not entryClassName then
        return nil
    end
    return ENTRY_ACTIVITY_DIR .. entryClassName
end

return XUiActivityEntryPath
