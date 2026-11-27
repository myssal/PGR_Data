---@class (partial) XCommanderControl
local XCommanderControl = XClassPartial("XCommanderControl")

local TableKey = {
    -- 属性表
    CommanderAttrib = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Id",
    },
    -- 属性展示表（Attribute主键 = CommanderAttrib的IntAttribNames/FloatAttribNames里的名字）
    CommanderAttribDisplay = {
        ReadFunc = XConfigUtil.ReadType.String,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Attribute",
    },
    -- 养成展示表（模块加成展示词条，Id主键 = CommanderModule的BonusDisplayIds里的id）
    CommanderModuleDisplay = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Id",
    },
    CommanderModule = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Id",
    },
    CommanderPeakLevel = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Id",
    },
    CommanderVersion = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "VersionId",
    },
    -- 技能表（普通技能+基础等级技能合并，Type字段区分）
    CommanderSkill = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Id",
    },
    -- 主动技解锁条件表
    CommanderBaseSkillUnlock = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Id",
    },
    -- 系统常量表
    CommanderConst = {
        ReadFunc = XConfigUtil.ReadType.String,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Key",
    },
}

-- 系统常量表key
local ConstKey = {
    FashionOpenConditionId = "FashionOpenConditionId", -- 开启自定义设计的ConditionId
    FashionTipLevelIds = "FashionTipLevelIds",         -- 需要进行形象判断的主线关卡id
    CommanderMaleNpcId = "CommanderMaleNpcId",         -- 男性指挥官NpcId
    CommanderFeMaleNpcId = "CommanderFemaleNpcId",     -- 女性指挥官NpcId
}

-- 加成技阶级角标贴图key前缀（按阶级逐行配置：BonusSkillStageIcon0/1/2/3...）
local BONUS_SKILL_STAGE_ICON_KEY_PREFIX = "BonusSkillStageIcon"

function XCommanderControl:InitConfig()
    self:InitConfigByTabKey("Commander", TableKey)
end

-- region 基础等级表 CommanderBaseLevel

---@return XTableCommanderBaseLevel
function XCommanderControl:GetCommanderBaseLevelConfigByLevel(Level, notips)
    return self:GetAgency():GetCommanderBaseLevelConfigByLevel(Level, notips)
end

---@return XTableCommanderBaseLevel[]
function XCommanderControl:GetCommanderBaseLevelConfigs()
    return self:GetAgency():GetCommanderBaseLevelConfigs()
end

---@return number
function XCommanderControl:GetUpConditionIdByLevelFromCommanderBaseLevel(Level)
    local config = self:GetCommanderBaseLevelConfigByLevel(Level)
    return config and config.UpConditionId or 0
end

---@return number 升至本级所需经验（增量口径：从上一级到本级）
function XCommanderControl:GetUpExpByLevelFromCommanderBaseLevel(Level)
    local config = self:GetCommanderBaseLevelConfigByLevel(Level)
    return config and config.UpExp or 0
end

---@return number
function XCommanderControl:GetAttrIdByLevelFromCommanderBaseLevel(Level)
    local config = self:GetCommanderBaseLevelConfigByLevel(Level)
    return config and config.AttrId or 0
end

---@return number[]
function XCommanderControl:GetUnlockSkillIdsByLevelFromCommanderBaseLevel(Level)
    local config = self:GetCommanderBaseLevelConfigByLevel(Level)
    return config and config.UnlockSkillIds or table.empty
end

-- endregion

-- region 默认形象表 CommanderDefaultFashion

---@return XTableCommanderDefaultFashion
function XCommanderControl:GetCommanderDefaultFashionConfigByGenderId(GenderId, notips)
    return self:GetAgency():GetCommanderDefaultFashionConfigByGenderId(GenderId, notips)
end

---@return number
function XCommanderControl:GetDefaultFashionIdByGenderIdFromCommanderDefaultFashion(GenderId)
    return self:GetAgency():GetDefaultFashionIdByGenderIdFromCommanderDefaultFashion(GenderId)
end

---@return number[]
function XCommanderControl:GetPartsByGenderIdFromCommanderDefaultFashion(GenderId)
    return self:GetAgency():GetPartsByGenderIdFromCommanderDefaultFashion(GenderId)
end

-- endregion

-- region 模块养成表 CommanderModule

---@return XTableCommanderModule
function XCommanderControl:GetCommanderModuleConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderModule, Id, notips)
end

---@return XTableCommanderModule[]
function XCommanderControl:GetCommanderModuleConfigs()
    return self:GetAllConfigByTabKey(TableKey.CommanderModule) or table.empty
end

---@return number
function XCommanderControl:GetVersionIdByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.VersionId or 0
end

---@return number
function XCommanderControl:GetModuleIdByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.ModuleId or 0
end

---@return string
function XCommanderControl:GetModuleNameByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.ModuleName or ""
end

---@return number
function XCommanderControl:GetLevelByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.Level or 0
end

---@return number
function XCommanderControl:GetCostPointsByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.CostPoints or 0
end

---@return number[]
function XCommanderControl:GetAddAttrIdsByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.AddAttrIds or table.empty
end

---@return number[]
function XCommanderControl:GetAddSkillIdsByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.AddSkillIds or table.empty
end

---@return boolean 是否外显该等级技能图标
function XCommanderControl:GetShowSkillByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.ShowSkill or false
end

---@return string 模块图标
function XCommanderControl:GetIconByIdFromCommanderModule(Id)
    local config = self:GetCommanderModuleConfigById(Id)
    return config and config.Icon or ""
end

-- endregion

-- region 巅峰等级表 CommanderPeakLevel

---@return XTableCommanderPeakLevel
function XCommanderControl:GetCommanderPeakLevelConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderPeakLevel, Id, notips)
end

---@return XTableCommanderPeakLevel[]
function XCommanderControl:GetCommanderPeakLevelConfigs()
    return self:GetAllConfigByTabKey(TableKey.CommanderPeakLevel) or table.empty
end

---@return number
function XCommanderControl:GetVersionIdByIdFromCommanderPeakLevel(Id)
    local config = self:GetCommanderPeakLevelConfigById(Id)
    return config and config.VersionId or 0
end

---@return number
function XCommanderControl:GetPeakLevelByIdFromCommanderPeakLevel(Id)
    local config = self:GetCommanderPeakLevelConfigById(Id)
    return config and config.PeakLevel or 0
end

---@return number
function XCommanderControl:GetUpExpByIdFromCommanderPeakLevel(Id)
    local config = self:GetCommanderPeakLevelConfigById(Id)
    return config and config.UpExp or 0
end

---@return number
function XCommanderControl:GetAddPointsByIdFromCommanderPeakLevel(Id)
    local config = self:GetCommanderPeakLevelConfigById(Id)
    return config and config.AddPoints or 0
end

-- endregion

-- region 版本管理表 CommanderVersion

---@return XTableCommanderVersion
function XCommanderControl:GetCommanderVersionConfigByVersionId(VersionId, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderVersion, VersionId, notips)
end

---@return XTableCommanderVersion[]
function XCommanderControl:GetCommanderVersionConfigs()
    return self:GetAllConfigByTabKey(TableKey.CommanderVersion) or table.empty
end

---@return number[]
function XCommanderControl:GetMainlineIdsByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.MainlineIds or table.empty
end

---@return number
function XCommanderControl:GetBaseToPeakRateByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.BaseToPeakRate or 0
end

---@return number
function XCommanderControl:GetPeakToSupplyRateByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.PeakToSupplyRate or 0
end

---@return number 巅峰解锁条件ConditionId（0=无条件）
function XCommanderControl:GetConditionByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.Condition or 0
end

---@return boolean
function XCommanderControl:GetHasHardModeByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.HasHardMode or false
end

---@return number
function XCommanderControl:GetSupplyThresholdByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.SupplyThreshold or 0
end

---@return number
function XCommanderControl:GetSupplyBoxTemplateIdByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.SupplyRewardId or 0
end

---@return string 章节LOGO
function XCommanderControl:GetChapterLogoByVersionIdFromCommanderVersion(VersionId)
    local config = self:GetCommanderVersionConfigByVersionId(VersionId)
    return config and config.ChapterLogo or ""
end

-- endregion

-- region 技能表 CommanderSkill（普通技能+基础等级技能合并，Type字段区分：1=普通技能 2=加成技）

---@return XTableCommanderSkill
function XCommanderControl:GetCommanderSkillConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderSkill, Id, notips)
end

---@return XTableCommanderSkill[]
function XCommanderControl:GetCommanderSkillConfigs()
    return self:GetAllConfigByTabKey(TableKey.CommanderSkill) or table.empty
end

---@return number 技能类型 XEnumConst.Commander.SkillType
function XCommanderControl:GetTypeByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.Type or 0
end

---@return string
function XCommanderControl:GetNameByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.Name or ""
end

---@return string[]
function XCommanderControl:GetTagsByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.Tags or table.empty
end

---@return string
function XCommanderControl:GetIconByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.Icon or ""
end

---@return string
function XCommanderControl:GetCoreIconByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.CoreIcon or ""
end

---@return number
function XCommanderControl:GetVideoIdByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.VideoId or 0
end

---@return string
function XCommanderControl:GetDescByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.Desc or ""
end

---@return number 所属普通技能id（加成技专用，普通技能为0）
function XCommanderControl:GetParentIdByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.ParentId or 0
end

---@return number[] 技能效果MagicId列表（加成技专用）
function XCommanderControl:GetMagicIdsByIdFromCommanderSkill(Id)
    local config = self:GetCommanderSkillConfigById(Id)
    return config and config.MagicIds or table.empty
end

-- endregion

-- region 主动技解锁条件表 CommanderBaseSkillUnlock

---@return XTableCommanderBaseSkillUnlock
function XCommanderControl:GetCommanderBaseSkillUnlockConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderBaseSkillUnlock, Id, notips)
end

-- endregion

-- region 属性表 CommanderAttrib

---@return XTableCommanderAttrib
function XCommanderControl:GetCommanderAttribConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderAttrib, Id, notips)
end

---@return XTableCommanderAttrib[]
function XCommanderControl:GetCommanderAttribConfigs()
    return self:GetAllConfigByTabKey(TableKey.CommanderAttrib) or table.empty
end

---@return string[] 整型属性名数组（名字对应CommanderAttribDisplay.Attribute）
function XCommanderControl:GetIntAttribNamesByIdFromCommanderAttrib(Id)
    local config = self:GetCommanderAttribConfigById(Id)
    return config and config.IntAttribNames or table.empty
end

---@return number[] 整型属性值数组（与IntAttribNames一一对应）
function XCommanderControl:GetIntAttribValuesByIdFromCommanderAttrib(Id)
    local config = self:GetCommanderAttribConfigById(Id)
    return config and config.IntAttribValues or table.empty
end

---@return string[] 浮点属性名数组（名字对应CommanderAttribDisplay.Attribute）
function XCommanderControl:GetFloatAttribNamesByIdFromCommanderAttrib(Id)
    local config = self:GetCommanderAttribConfigById(Id)
    return config and config.FloatAttribNames or table.empty
end

---@return number[] 浮点属性值数组（与FloatAttribNames一一对应）
function XCommanderControl:GetFloatAttribValuesByIdFromCommanderAttrib(Id)
    local config = self:GetCommanderAttribConfigById(Id)
    return config and config.FloatAttribValues or table.empty
end

-- endregion

-- region 属性展示表 CommanderAttribDisplay

---@return XTableCommanderAttribDisplay
function XCommanderControl:GetCommanderAttribDisplayConfigByAttribute(Attribute, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderAttribDisplay, Attribute, notips)
end

---@return XTableCommanderAttribDisplay[]
function XCommanderControl:GetCommanderAttribDisplayConfigs()
    return self:GetAllConfigByTabKey(TableKey.CommanderAttribDisplay) or table.empty
end

---@return string 属性展示名称
function XCommanderControl:GetNameByAttributeFromCommanderAttribDisplay(Attribute)
    local config = self:GetCommanderAttribDisplayConfigByAttribute(Attribute)
    return config and config.Name or ""
end

---@return string 属性展示图标
function XCommanderControl:GetIconByAttributeFromCommanderAttribDisplay(Attribute)
    local config = self:GetCommanderAttribDisplayConfigByAttribute(Attribute)
    return config and config.Icon or ""
end

-- endregion

-- region 养成展示表 CommanderModuleDisplay

---@return XTableCommanderModuleDisplay
function XCommanderControl:GetCommanderModuleDisplayConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderModuleDisplay, Id, notips)
end

---@return number 展示类型 XEnumConst.Commander.ModuleDisplayType（1=整数，2=百分比万分数）
function XCommanderControl:GetTypeByIdFromCommanderModuleDisplay(Id)
    local config = self:GetCommanderModuleDisplayConfigById(Id, true)
    return config and config.Type or XEnumConst.Commander.ModuleDisplayType.Int
end

---@return string 加成展示类别名称
function XCommanderControl:GetNameByIdFromCommanderModuleDisplay(Id)
    local config = self:GetCommanderModuleDisplayConfigById(Id, true)
    return config and config.Name or ""
end

---@return string 加成展示图标
function XCommanderControl:GetIconByIdFromCommanderModuleDisplay(Id)
    local config = self:GetCommanderModuleDisplayConfigById(Id, true)
    return config and config.Icon or ""
end

-- endregion

-- region 系统常量表 CommanderConst

---@return XTableCommanderConst
function XCommanderControl:GetCommanderConstConfigByKey(key, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.CommanderConst, key, notips)
end

---@return number 单值常量（Value按int解析）
function XCommanderControl:GetIntValueByKeyFromCommanderConst(key)
    local config = self:GetCommanderConstConfigByKey(key, true)

    return config and tonumber(config.Value) or 0
end

---@return number[] 列表常量（Value按 | 分隔解析）
function XCommanderControl:GetIntListByKeyFromCommanderConst(key)
    local config = self:GetCommanderConstConfigByKey(key, true)

    if not config or string.IsNilOrEmpty(config.Value) then
        return table.empty
    end

    local result = {}
    local strList = string.Split(config.Value, "|")

    for _, str in ipairs(strList) do
        local num = tonumber(str)

        if num then
            table.insert(result, num)
        end
    end

    return result
end

---@return string 单值字符串常量
function XCommanderControl:GetStrValueByKeyFromCommanderConst(key)
    local config = self:GetCommanderConstConfigByKey(key, true)

    return config and config.Value or ""
end

---@return number 开启形象自定义设计的ConditionId
function XCommanderControl:GetFashionOpenConditionId()
    return self:GetIntValueByKeyFromCommanderConst(ConstKey.FashionOpenConditionId)
end

---@return number 男性指挥官NpcId
function XCommanderControl:GetCommanderMaleNpcId()
    return self:GetIntValueByKeyFromCommanderConst(ConstKey.CommanderMaleNpcId)
end

---@return number 女性指挥官NpcId
function XCommanderControl:GetCommanderFeMaleNpcId()
    return self:GetIntValueByKeyFromCommanderConst(ConstKey.CommanderFeMaleNpcId)
end

---@return number[] 需要进行形象判断的主线关卡id数组
function XCommanderControl:GetFashionTipStageIds()
    return self:GetIntListByKeyFromCommanderConst(ConstKey.FashionTipLevelIds)
end

---@return string 加成技阶级角标贴图（Const表按阶级逐行配置，0阶起，未配置返回""）
function XCommanderControl:GetBonusSkillStageIcon(stage)
    if stage < 0 then
        return ""
    end

    return self:GetStrValueByKeyFromCommanderConst(BONUS_SKILL_STAGE_ICON_KEY_PREFIX .. stage)
end

-- endregion

return XCommanderControl
