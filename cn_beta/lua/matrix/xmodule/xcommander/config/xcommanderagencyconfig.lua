---@class (partial) XCommanderAgency : XAgency
local XCommanderAgency = XClassPartial("XCommanderAgency")

-- Agency侧使用的配置表声明
local TableKey = {
    -- 指挥官基础等级表（Level主键，配置各级经验、属性及解锁技能）
    CommanderBaseLevel = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Level",
    },
    -- 指挥官默认形象表（GenderId主键，配置各性别默认涂装和部位）
    CommanderDefaultFashion = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "GenderId",
    },
    -- 指挥官道具表（Id主键，配置道具名称、图标及描述）
    CommanderItem = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Id",
    },
}

---初始化Agency侧配置表
function XCommanderAgency:InitConfig()
    self:InitConfigByTabKey("Commander", TableKey)
end

-- region 基础等级表 CommanderBaseLevel

---按等级读取基础等级配置
---@param Level number 基础等级
---@param notips boolean|nil 是否屏蔽配置缺失提示
---@return XTableCommanderBaseLevel|nil 对应等级配置，未配置时返回nil
function XCommanderAgency:GetCommanderBaseLevelConfigByLevel(Level, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderBaseLevel, Level, notips)
end

---读取全部基础等级配置
---@return XTableCommanderBaseLevel[] 基础等级配置表，key为等级
function XCommanderAgency:GetCommanderBaseLevelConfigs()
    return self:GetAllConfigByTabKey(TableKey.CommanderBaseLevel) or table.empty
end

-- endregion

-- region 默认形象表 CommanderDefaultFashion

---按性别读取默认形象配置
---@param GenderId number 性别Id
---@param notips boolean|nil 是否屏蔽配置缺失提示
---@return XTableCommanderDefaultFashion|nil 对应性别的默认形象配置
function XCommanderAgency:GetCommanderDefaultFashionConfigByGenderId(GenderId, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderDefaultFashion, GenderId, notips)
end

---读取指定性别的默认涂装Id
---@param GenderId number 性别Id
---@return number 默认涂装Id，未配置时返回0
function XCommanderAgency:GetDefaultFashionIdByGenderIdFromCommanderDefaultFashion(GenderId)
    local config = self:GetCommanderDefaultFashionConfigByGenderId(GenderId)
    return config and config.DefaultFashionId or 0
end

---读取指定性别的默认部位列表
---@param GenderId number 性别Id
---@return number[] 默认部位Id列表
function XCommanderAgency:GetPartsByGenderIdFromCommanderDefaultFashion(GenderId)
    local config = self:GetCommanderDefaultFashionConfigByGenderId(GenderId)
    return config and config.Parts or table.empty
end

-- endregion

-- region 指挥官道具表 CommanderItem

---按Id读取指挥官道具配置
---@param Id number 指挥官道具Id
---@param notips boolean|nil 是否屏蔽配置缺失提示
---@return XTableCommanderItem|nil 对应Id的指挥官道具配置
function XCommanderAgency:GetCommanderItemConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderItem, Id, notips)
end

-- endregion
