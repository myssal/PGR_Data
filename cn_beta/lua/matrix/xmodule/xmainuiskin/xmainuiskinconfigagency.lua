---@type XMainUiSkinAgency 配置部分类
local XMainUiSkinAgency = XClassPartial("XMainUiSkinAgency")

local MAIN_UI_SKIN_PATH = "Share/PhotoMode/MainUiSkin.tab"
local MAIN_UI_SKIN_TABLE = "XTableMainUiSkin"

-- 皮肤详情子表（ThemeData + PrefabUrl），经 MainUiSkin.LinkMainUiSkin 外键链接
local MAIN_UI_SKIN_THEME_PATH = "Share/PhotoMode/MainUiSkinTheme.tab"
local MAIN_UI_SKIN_THEME_TABLE = "XTableMainUiSkinTheme"

-- 特例皮肤特殊 Theme 子表：表名由 MainUiSkin.ThemeExtraTable 字段指定（特例行填，空=无特殊 Theme），
-- 运行时按表名动态加载 Client/PhotoMode/ThemeExtra/<name>.tab（约定子文件夹），按 skin.StyleId 查行。
-- 方案 A：子类覆写 UpdateTheme 应用 + 通用读取接口（ExGetThemeExtra*）；stab 字段 SpecialColors/Backgrounds/Effects
local MAIN_UI_SKIN_THEME_EXTRA_DIR = "Client/PhotoMode/ThemeExtra/"
local MAIN_UI_SKIN_THEME_EXTRA_TABLE = "XTableMainUiSkinThemeExtra"

-- IsMainScene 字段（int flag）：1 = 主场景默认皮肤
local IS_MAIN_SCENE = 1
-- LinkBackground 字段哨兵：0 = 无关联背景
local NO_LINK_BACKGROUND = 0

--region 通用单表加载器（Agency scope）
--XAgency 基类提供 InitConfigByArgs / GetConfigByPathAndIdKey / GetAllConfigByPath，均固定 Agency scope；
--按完整 .tab 路径动态注册+取行+取整表的薄包装在此自实现。

---按完整 .tab 路径取某主键的整行原始数据（不解析字段含义）
---@param path string 完整单表路径，如 "Share/PhotoMode/MainUiSkin.tab"
---@param key number 该表 Int 主键值
---@param tableDefinedName string C# 映射类名，如 "XTableMainUiSkin"
---@return table|nil 整行原始 table；查不到返回 nil（引用类型缺失是合法 nil）
function XMainUiSkinAgency:GetSubTableRow(path, key, tableDefinedName)
    self:_EnsureSubTableRegistered(path, tableDefinedName)
    return self:GetConfigByPathAndIdKey(path, key, true) -- noTips=true，缺行交调用方判
end

---按完整 .tab 路径取整表
---@param path string 完整单表路径
---@param tableDefinedName string C# 映射类名
---@return table 整表（空表返回只读 table.empty）
function XMainUiSkinAgency:GetSubTableAll(path, tableDefinedName)
    self:_EnsureSubTableRegistered(path, tableDefinedName)
    return self:GetAllConfigByPath(path) or table.empty
end

---运行时按 path 动态注册一张子表的读取参数（InitConfigByArgs 幂等，已注册则跳过）
---@param path string 完整单表路径
---@param tableDefinedName string C# 映射类名
---@param primaryKey string 主键列名（MainUiSkin="Id", MainUiSkinTheme="StyleId"），缺省 "Id"
function XMainUiSkinAgency:_EnsureSubTableRegistered(path, tableDefinedName, primaryKey)
    self:InitConfigByArgs({
        [path] = {
            [1] = XConfigUtil.ReadType.Int,    -- 整型主键 → XTableManager.ReadByIntKey
            [2] = XTable[tableDefinedName],     -- C# 映射类
            [3] = primaryKey or "Id",           -- 主键列名（MainUiSkin=Id, MainUiSkinTheme=StyleId）
            [4] = XConfigUtil.TabScope.Agency,  -- 须含 Agency 位，否则 Agency scope Get 报作用域错误
        },
    })
end

--endregion

--region 皮肤配表查询

function XMainUiSkinAgency:InitConfig()
    self:_EnsureSubTableRegistered(MAIN_UI_SKIN_PATH, MAIN_UI_SKIN_TABLE, "Id")
    self:_EnsureSubTableRegistered(MAIN_UI_SKIN_THEME_PATH, MAIN_UI_SKIN_THEME_TABLE, "StyleId")
    self._DefaultSkinId = 0
    self._BackgroundToSkin = {}
    for _, config in pairs(self:GetSubTableAll(MAIN_UI_SKIN_PATH, MAIN_UI_SKIN_TABLE)) do
        if config.IsMainScene == IS_MAIN_SCENE then
            self._DefaultSkinId = config.Id
        end
        if config.LinkBackground ~= NO_LINK_BACKGROUND then
            self._BackgroundToSkin[config.LinkBackground] = config.Id
        end
    end
end

---取主表某 skinId 整行；缺失打 ErrorTableDataNotFound 后返 nil
---@param skinId number
---@return XTableMainUiSkin|nil
function XMainUiSkinAgency:GetMainUiSkin(skinId)
    local row = self:GetSubTableRow(MAIN_UI_SKIN_PATH, skinId, MAIN_UI_SKIN_TABLE)
    if not row then
        XLog.ErrorTableDataNotFound("XMainUiSkinAgency.GetMainUiSkin", "MainUiSkin", MAIN_UI_SKIN_PATH, "Id", skinId)
        return nil
    end
    return row
end

---@return number[]
function XMainUiSkinAgency:GetSkinList()
    local list = {}
    for skinId in pairs(self:GetSubTableAll(MAIN_UI_SKIN_PATH, MAIN_UI_SKIN_TABLE)) do
        list[#list + 1] = skinId
    end
    return #list > 0 and list or table.empty
end

---@return number
function XMainUiSkinAgency:GetDefaultSkinId()
    return self._DefaultSkinId
end

---按 skinId 的 LinkMainUiSkin 外键查详情子表，返回 ThemeData 三数组。
---@param skinId number
---@return table|nil
function XMainUiSkinAgency:GetThemeData(skinId)
    local skin = self:GetMainUiSkin(skinId)
    if not skin then return nil end
    local theme = self:GetSubTableRow(MAIN_UI_SKIN_THEME_PATH, skin.StyleId, MAIN_UI_SKIN_THEME_TABLE)
    if not theme then return nil end
    return {
        Colors = theme.Colors,
        Backgrounds = theme.Backgrounds,
        Effects = theme.Effects,
    }
end

---@param skinId number
---@return number
function XMainUiSkinAgency:GetLinkBackground(skinId)
    local skin = self:GetMainUiSkin(skinId)
    return skin and skin.LinkBackground or 0
end

---E1 皮肤页签"获取跳转"数据源：返 SkipId（0=无跳转）
---@param skinId number
---@return number
function XMainUiSkinAgency:GetSkipId(skinId)
    local skin = self:GetMainUiSkin(skinId)
    return skin and skin.SkipId or 0
end

---@param backgroundId number
---@return number
function XMainUiSkinAgency:GetSkinByBackground(backgroundId)
    return self._BackgroundToSkin[backgroundId] or 0
end

---@param skinId number
---@return string
function XMainUiSkinAgency:GetPrefabName(skinId)
    local skin = self:GetMainUiSkin(skinId)
    return skin and skin.Prefab or ""
end

---E1 grid 卖点标签：返 Tag（list:string，IReadOnlyList）
---@param skinId number
---@return string[]|table
function XMainUiSkinAgency:GetTags(skinId)
    local skin = self:GetMainUiSkin(skinId)
    return skin and skin.Tag or table.empty
end

---@param skinId number
---@return string
function XMainUiSkinAgency:GetPrefabUrl(skinId)
    local skin = self:GetMainUiSkin(skinId)
    if skin and skin.PrefabUrl and skin.PrefabUrl ~= "" then
        return skin.PrefabUrl
    end
    -- skinId 无效或 PrefabUrl 空 → 兜底 id=0 默认行 PrefabUrl
    local defaultSkin = self:GetSubTableRow(MAIN_UI_SKIN_PATH, 0, MAIN_UI_SKIN_TABLE)
    return (defaultSkin and defaultSkin.PrefabUrl) or ""
end

---@param skinId number
---@return string 皮肤处理类 require 路径（stab 显式填，默认 XUi/XUiMain/XUiMainSkinNode；新皮肤继承 XUiMainSkinNode 填子类路径）
function XMainUiSkinAgency:GetSkinNodePath(skinId)
    local skin = self:GetMainUiSkin(skinId)
    if skin and skin.SkinNodePath and skin.SkinNodePath ~= "" then
        return skin.SkinNodePath
    end
    -- 兜底 id=0 默认行 SkinNodePath
    local defaultSkin = self:GetSubTableRow(MAIN_UI_SKIN_PATH, 0, MAIN_UI_SKIN_TABLE)
    return (defaultSkin and defaultSkin.SkinNodePath) or ""
end

--endregion

--region 特例皮肤特殊 Theme 读取（方案 A：子类覆写 UpdateTheme 应用，接口通用）
-- 表名由 MainUiSkin.ThemeExtraTable 指定，运行时动态拼 path 加载；lazy 注册 _EnsureSubTableRegistered 幂等

---取特例皮肤特殊 Theme 整行；表名空=无特殊 Theme（合法空态返 nil）
---@param skinId number
---@return table|nil
function XMainUiSkinAgency:ExGetThemeExtra(skinId)
    local skin = self:GetMainUiSkin(skinId)
    if not skin then return nil end
    local tableName = skin.ThemeExtraTable
    if not tableName or tableName == "" then return nil end
    local path = MAIN_UI_SKIN_THEME_EXTRA_DIR .. tableName .. ".tab"
    self:_EnsureSubTableRegistered(path, MAIN_UI_SKIN_THEME_EXTRA_TABLE, "StyleId")
    return self:GetSubTableRow(path, skin.StyleId, MAIN_UI_SKIN_THEME_EXTRA_TABLE)
end

---取特例皮肤特殊 Theme 单字段；缺行/缺字段返 nil
---@param skinId number
---@param fieldKey string stab 列名
---@return any
function XMainUiSkinAgency:ExGetThemeExtraField(skinId, fieldKey)
    local extra = self:ExGetThemeExtra(skinId)
    if not extra then return nil end
    return extra[fieldKey]
end

---特例皮肤是否有特殊 Theme 配置（管理/调试用）
---@param skinId number
---@return boolean
function XMainUiSkinAgency:ExHasThemeExtra(skinId)
    return self:ExGetThemeExtra(skinId) ~= nil
end

--endregion

return XMainUiSkinAgency
