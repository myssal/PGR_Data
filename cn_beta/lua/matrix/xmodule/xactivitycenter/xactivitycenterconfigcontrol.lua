---@type XActivityCenterControl 配置部分类
local XActivityCenterControl = XClassPartial("XActivityCenterControl")

function XActivityCenterControl:InitConfig()
    --初始化配置表
end

--region 通用单表加载器
-- 活动主表 SubTablePath 字段直接配完整 .tab 路径（如 Client/SignIn/Welfare.tab），
-- 本加载器按该路径动态注册并取整行原始数据喂给 Entry，不解析任何字段语义。
-- 字段语义（两级跳、signInId 等）归各 Entry 子类自己处理。

---按完整 .tab 路径取某主键的整行原始数据（不解析字段含义）
---@param path string 完整单表路径，如 "Client/SignIn/Welfare.tab"
---@param key number 该表主键值（Int 主键）
---@param tableDefinedName string C# 映射类名，如 "XTableWelfare"，由 Entry 提供
---@return table 整行原始 table；查不到返回 nil（引用类型缺失是合法 nil）
function XActivityCenterControl:GetSubTableRow(path, key, tableDefinedName)
    self:_EnsureSubTableRegistered(path, tableDefinedName)
    return self:GetConfigByPathAndIdKey(path, key, true) -- noTips=true，缺行交调用方判
end

---按完整 .tab 路径取整表（活动中心 control 自己注册读，避免读其他模块私有表触发 control ref 检查）
---@param path string 完整单表路径，如 "Share/Theatre6/Theatre6Reward.tab"
---@param tableDefinedName string C# 映射类名，如 "XTableTheatre6Reward"
---@return table 整表（空表返回 {}）
function XActivityCenterControl:GetSubTableAll(path, tableDefinedName)
    self:_EnsureSubTableRegistered(path, tableDefinedName)
    return self:GetAllConfigByPath(path) or {}
end

---运行时按 path 动态注册一张子表的读取参数（InitConfigByArgs 幂等，已注册则跳过）
---@param path string 完整单表路径
---@param tableDefinedName string C# 映射类名
---@param identifier string|nil 主键列名（默认 Id）
function XActivityCenterControl:_EnsureSubTableRegistered(path, tableDefinedName, identifier)
    self:InitConfigByArgs({
        [path] = {
            [1] = XConfigUtil.ReadType.Int,      -- 整型主键 → XTableManager.ReadByIntKey
            [2] = XTable[tableDefinedName],       -- C# 映射类
            [3] = identifier or "Id",             -- 主键列（非 Id 主键的表必须显式传，如 BossSingleGrade=LevelType）
            [4] = XConfigUtil.TabScope.Control,   -- 与 GetConfigByPathAndIdKey 的读取 scope 一致
        },
    })
end

---批量动态注册多张子表（一个功能需读多张表时用，循环调 _EnsureSubTableRegistered 单表注册；幂等）
---@param tables table[] 配置表定义列表，每项 {Path=完整.tab路径, TableDefinedName=C#映射类名, Identifier=主键列名(可选,默认Id)}
---@usage
---control:RegisterSubTables({
---    {Path = "Share/Theatre6/Theatre6Reward.tab", TableDefinedName = "XTableTheatre6Reward"},
---    {Path = "Share/Theatre6/Theatre6Activity.tab", TableDefinedName = "XTableTheatre6Activity"},
---})
function XActivityCenterControl:RegisterSubTables(tables)
    if not tables then return end
    for _, t in ipairs(tables) do
        if t.Path and t.TableDefinedName then
            self:_EnsureSubTableRegistered(t.Path, t.TableDefinedName, t.Identifier)
        end
    end
end

--endregion

return XActivityCenterControl
