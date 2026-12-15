local XCommanderSkillEntity = require("XModule/XCommander/XEntity/XCommanderSkillEntity")
local XCommanderVersionEntity = require("XModule/XCommander/XEntity/XCommanderVersionEntity")

---@class (partial) XCommanderControl : XEntityControl
---@field private _Model XCommanderModel
local XCommanderControl = XClass(XEntityControl, "XCommanderControl", true)

XClassPartialRequire("XModule/XCommander/Config/XCommanderControlConfig", "XCommanderControl")

function XCommanderControl:OnInit()
    -- 初始化内部变量
    self:InitConfig()

    ---@type XCommanderSkillEntity[] 主动技实体列表（配置驱动，全局共享）
    self._SkillEntitys = false
    ---@type table<number, XCommanderVersionEntity> 版本巅峰实体 [versionId] = entity
    self._VersionEntitys = false
    ---@type table<number, XCommanderSkillEntity> [skillId] = entity
    self._SkillEntityMap = false
end

function XCommanderControl:AddAgencyEvent()
    -- control在生命周期启动的时候需要对Agency及对外的Agency进行注册
end

function XCommanderControl:RemoveAgencyEvent()

end

function XCommanderControl:OnRelease()
    self._SkillEntitys = false
    self._VersionEntitys = false
    self._SkillEntityMap = false
    self._Model:SetNpcUniverseType(nil)
end

-- region 数据

---@return boolean 指挥官数据是否已拉取
function XCommanderControl:IsDataValid()
    return self._Model:IsDataValid()
end

-- endregion

-- region 基础等级

---@return number 基础等级
function XCommanderControl:GetBaseLevel()
    return self._Model:GetBaseLevel()
end

---@return number 基础经验（累计口径）
function XCommanderControl:GetBaseExp()
    return self._Model:GetBaseExp()
end

---@return boolean 基础等级是否已满级
function XCommanderControl:IsBaseLevelMax()
    return self._Model:GetBaseLevel() >= self:GetMaxBaseLevel()
end

---@return number, number 基础经验进度：当前级已累积经验, 升至下一级所需经验（满级返回 0,0）
function XCommanderControl:GetBaseExpProgress()
    if self:IsBaseLevelMax() then
        return 0, 0
    end

    local level = self._Model:GetBaseLevel()
    -- 基础等级表 UpExp 为增量口径（升至本级 = 从上一级到本级所需），累计求和得总经验
    local curExp = self._Model:GetBaseExp() - self:GetBaseLevelTotalExp(level)
    local needExp = self:GetUpExpByLevelFromCommanderBaseLevel(level + 1)

    return math.max(curExp, 0), math.max(needExp, 0)
end

---@return number 基础等级上限（配置表中的最大等级）
function XCommanderControl:GetMaxBaseLevel()
    if not self._MaxBaseLevel then
        self._MaxBaseLevel = 0

        local configs = self:GetCommanderBaseLevelConfigs()

        if not XTool.IsTableEmpty(configs) then
            for level, _ in pairs(configs) do
                if level > self._MaxBaseLevel then
                    self._MaxBaseLevel = level
                end
            end
        end
    end

    return self._MaxBaseLevel
end

---@return number 达到指定基础等级所需的累计经验（增量累计求和）
function XCommanderControl:GetBaseLevelTotalExp(level)
    local map = self:_GetBaseLevelTotalExpMap()

    return map[level] or 0
end

---@return number[] 基础等级累计经验缓存 [level] = 达到该级所需的总经验
function XCommanderControl:_GetBaseLevelTotalExpMap()
    if not self._BaseLevelTotalExpMap then
        self._BaseLevelTotalExpMap = {}

        local total = 0
        local maxLevel = self:GetMaxBaseLevel()

        -- 1级为初始等级
        self._BaseLevelTotalExpMap[1] = 0

        for level = 2, maxLevel do
            total = total + self:GetUpExpByLevelFromCommanderBaseLevel(level)
            self._BaseLevelTotalExpMap[level] = total
        end
    end

    return self._BaseLevelTotalExpMap
end

---@return CommanderBaseAttrShow[] 基础属性展示列表（以属性展示表为展示清单，属性值 = 指挥官基础Npc属性 + 基础等级属性 + 当前版本巅峰属性；展示表没配的属性不展示）
function XCommanderControl:GetBaseAttrShowList()
    local result = {}
    local sortedConfigs = self:_GetSortedAttribDisplayConfigs()

    if XTool.IsTableEmpty(sortedConfigs) then
        return result
    end

    local npcId = self:GetCommanderNpcId()

    -- 当前基础等级的累计属性（1~当前级每级AttrId属性累加）
    local levelAttribs = self:_GetLevelAccumulateAttribs(self._Model:GetBaseLevel())
    local peakAttribs = self:_GetPeakAccumulateAttribs(self._Model:GetCurVersionId())

    for _, config in ipairs(sortedConfigs) do
        local attribute = config.Attribute
        local value = (levelAttribs[attribute] or 0) + (peakAttribs[attribute] or 0)

        -- 指挥官基础Npc属性
        if XTool.IsNumberValid(npcId) then
            value = value + XMVCA.XDlcWorld:GetDlcBaseAttribValue(npcId, XDlcNpcAttribType[attribute])
        end

        table.insert(result, self:_BuildAttribShow(config, value))
    end

    return result
end

---@return table<string, number> 按当前等级累加计算的等级属性表（1~当前级每级AttrId属性累加；浮点属性为小数口径，累加后乘10000转为万分数取整）
function XCommanderControl:_GetLevelAccumulateAttribs(level)
    local intAttribs = {}
    local floatAttribs = {}

    for l = 1, level do
        local attrId = self:GetAttrIdByLevelFromCommanderBaseLevel(l)
        self:_AccumulateAttribConfig(intAttribs, floatAttribs, attrId)
    end

    for name, value in pairs(floatAttribs) do
        intAttribs[name] = (intAttribs[name] or 0) + XMath.ToMinInt(value * 10000)
    end

    return intAttribs
end

---@return table<string, number> 当前版本所有巅峰模块按实际等级累计的属性表
function XCommanderControl:_GetPeakAccumulateAttribs(versionId)
    local intAttribs = {}
    local floatAttribs = {}
    local versionEntity = self:GetVersionEntity(versionId)

    if not versionEntity then
        return intAttribs
    end

    for _, moduleEntity in ipairs(versionEntity:GetModuleEntitys()) do
        local levelMap = self:GetModuleLevelConfigMap(versionId, moduleEntity:GetModuleId())

        for configLevel = 0, moduleEntity:GetLevel() do
            local config = levelMap[configLevel]

            if config and not XTool.IsTableEmpty(config.AddAttrIds) then
                for _, attrId in ipairs(config.AddAttrIds) do
                    self:_AccumulateAttribConfig(intAttribs, floatAttribs, attrId)
                end
            end
        end
    end

    for name, value in pairs(floatAttribs) do
        intAttribs[name] = (intAttribs[name] or 0) + XMath.ToMinInt(value * 10000)
    end

    return intAttribs
end

---按CommanderAttrib配置累加一组属性，浮点值先保留小数，统一在汇总完成后转换为万分数
function XCommanderControl:_AccumulateAttribConfig(intAttribs, floatAttribs, attrId)
    local attribConfig = XTool.IsNumberValid(attrId) and self:GetCommanderAttribConfigById(attrId) or nil

    if not attribConfig then
        return
    end

    if not XTool.IsTableEmpty(attribConfig.IntAttribNames) then
        for i, name in ipairs(attribConfig.IntAttribNames) do
            intAttribs[name] = (intAttribs[name] or 0) + (attribConfig.IntAttribValues[i] or 0)
        end
    end

    if not XTool.IsTableEmpty(attribConfig.FloatAttribNames) then
        for i, name in ipairs(attribConfig.FloatAttribNames) do
            floatAttribs[name] = (floatAttribs[name] or 0) + (attribConfig.FloatAttribValues[i] or 0)
        end
    end
end

-- endregion

-- region Npc属性

---@return number 指挥官NpcId（由当前形象CharacterId经Character模块按UniverseType映射）
function XCommanderControl:GetCommanderNpcId()
    local characterId = XMVCA.XBigWorldCommanderDIY:GetCurrentCommandantId()

    return XMVCA.XBigWorldCharacter:GetCharacterNpcId(characterId, self._Model:GetNpcUniverseType())
end

---@return table<string, boolean> 浮点属性名集合（来自全部CommanderAttrib配置的FloatAttribNames，浮点属性按百分比万分数展示）
function XCommanderControl:_GetFloatAttribNameSet()
    if not self._FloatAttribNameSet then
        self._FloatAttribNameSet = {}

        local configs = self:GetCommanderAttribConfigs()

        if not XTool.IsTableEmpty(configs) then
            for _, config in pairs(configs) do
                if not XTool.IsTableEmpty(config.FloatAttribNames) then
                    for _, name in ipairs(config.FloatAttribNames) do
                        self._FloatAttribNameSet[name] = true
                    end
                end
            end
        end
    end

    return self._FloatAttribNameSet
end

---@return XTableCommanderAttribDisplay[] 属性展示表配置列表（按XDlcNpcAttribType枚举值升序，无对应枚举的排最后再按属性名排序）
function XCommanderControl:_GetSortedAttribDisplayConfigs()
    local sortedConfigs = {}
    local displayConfigs = self:GetCommanderAttribDisplayConfigs()

    if not XTool.IsTableEmpty(displayConfigs) then
        for _, config in pairs(displayConfigs) do
            table.insert(sortedConfigs, config)
        end

        table.sort(sortedConfigs, function(a, b)
            local idA = XDlcNpcAttribType[a.Attribute] or math.huge
            local idB = XDlcNpcAttribType[b.Attribute] or math.huge

            if idA ~= idB then
                return idA < idB
            end

            return a.Attribute < b.Attribute
        end)
    end

    return sortedConfigs
end

---@return CommanderBaseAttrShow 组装一条属性展示数据（浮点属性按百分比万分数展示，整数属性原样显示）
function XCommanderControl:_BuildAttribShow(config, value)
    local attribute = config.Attribute
    local displayType = self:_GetFloatAttribNameSet()[attribute] and XEnumConst.Commander.ModuleDisplayType.Percent or XEnumConst.Commander.ModuleDisplayType.Int

    return {
        Attribute = attribute,
        Name = config.Name or "",
        Icon = config.Icon or "",
        Type = displayType,
        Value = value or 0,
    }
end

-- endregion

-- region 模块养成

---@return table<number, table<number, XTableCommanderModule>> 按版本与模块分组的模块配置缓存[versionId][moduleId][level]
function XCommanderControl:_GetModuleConfigGroup()
    if not self._ModuleConfigGroup then
        self._ModuleConfigGroup = {}

        local configs = self:GetCommanderModuleConfigs()

        if not XTool.IsTableEmpty(configs) then
            for _, config in pairs(configs) do
                local versionGroup = self._ModuleConfigGroup[config.VersionId]

                if not versionGroup then
                    versionGroup = {}
                    self._ModuleConfigGroup[config.VersionId] = versionGroup
                end

                local moduleGroup = versionGroup[config.ModuleId]

                if not moduleGroup then
                    moduleGroup = {}
                    versionGroup[config.ModuleId] = moduleGroup
                end

                moduleGroup[config.Level] = config
            end
        end
    end

    return self._ModuleConfigGroup
end

---@return number[] 指定版本的模块id列表（升序）
function XCommanderControl:GetModuleIdsByVersionId(versionId)
    local group = self:_GetModuleConfigGroup()[versionId]
    local result = {}

    if not XTool.IsTableEmpty(group) then
        for moduleId, _ in pairs(group) do
            table.insert(result, moduleId)
        end

        table.sort(result)
    end

    return result
end

---@return table<number, XTableCommanderModule> 指定版本模块的等级配置表 [level] = config
function XCommanderControl:GetModuleLevelConfigMap(versionId, moduleId)
    local group = self:_GetModuleConfigGroup()[versionId]

    return group and group[moduleId] or table.empty
end

---@return XTableCommanderModule 指定版本模块某级的配置
function XCommanderControl:GetModuleLevelConfig(versionId, moduleId, level)
    return self:GetModuleLevelConfigMap(versionId, moduleId)[level]
end

---@return number 指定版本模块的等级上限
function XCommanderControl:GetModuleMaxLevel(versionId, moduleId)
    local levelMap = self:GetModuleLevelConfigMap(versionId, moduleId)
    local maxLevel = 0

    if not XTool.IsTableEmpty(levelMap) then
        for level, _ in pairs(levelMap) do
            if level > maxLevel then
                maxLevel = level
            end
        end
    end

    return maxLevel
end

---@return CommanderModuleBonusShow[] 指定等级的模块加成展示列表（0级为基础值，其余等级累加为加值；数据来自BonusDisplayIds/BonusValues展示通道，与真实属性AddAttrIds独立）
function XCommanderControl:GetModuleBonusShowList(versionId, moduleId, level)
    local result = {}
    local levelMap = self:GetModuleLevelConfigMap(versionId, moduleId)

    if XTool.IsTableEmpty(levelMap) then
        return result
    end

    local aggregate = {}
    local order = {}

    for configLevel = 0, self:GetModuleMaxLevel(versionId, moduleId) do
        local config = levelMap[configLevel]
        local isBase = configLevel == 0

        -- 0级计入基础值，1级起至当前等级计入累计加值，超出当前等级的配置不计入
        if config and (isBase or configLevel <= level) and not XTool.IsTableEmpty(config.BonusDisplayIds) then
            for i, displayId in ipairs(config.BonusDisplayIds) do
                if XTool.IsNumberValid(displayId) then
                    -- BonusValues与BonusDisplayIds一一对应，百分比类型的值本身即为万分数口径（与养成展示表类型相关）
                    local value = config.BonusValues and config.BonusValues[i] or 0
                    local showType = self:GetTypeByIdFromCommanderModuleDisplay(displayId)

                    self:_CollectModuleBonusShow(aggregate, order, displayId, showType, value, isBase)
                end
            end
        end
    end

    for _, displayId in ipairs(order) do
        local item = aggregate[displayId]

        table.insert(result, {
            DisplayId = displayId,
            Name = self:GetNameByIdFromCommanderModuleDisplay(displayId),
            Icon = self:GetIconByIdFromCommanderModuleDisplay(displayId),
            Type = item.Type,
            BaseValue = item.BaseValue,
            AddValue = item.AddValue,
        })
    end

    return result
end

---@return CommanderModuleBonusShow[] 当前版本所有模块按DisplayId合并的加成展示列表
function XCommanderControl:GetVersionModuleBonusShowList(versionId)
    local result = {}
    local versionEntity = self:GetVersionEntity(versionId)

    if not versionEntity then
        return result
    end

    local aggregate = {}
    local order = {}

    for _, moduleEntity in ipairs(versionEntity:GetModuleEntitys()) do
        local showList = moduleEntity:GetBonusShowList(moduleEntity:GetLevel())

        for _, show in ipairs(showList) do
            local item = aggregate[show.DisplayId]

            if not item then
                item = {
                    DisplayId = show.DisplayId,
                    Name = show.Name,
                    Icon = show.Icon,
                    Type = show.Type,
                    BaseValue = 0,
                    AddValue = 0,
                }
                aggregate[show.DisplayId] = item
                table.insert(order, show.DisplayId)
            end

            item.BaseValue = item.BaseValue + show.BaseValue
            item.AddValue = item.AddValue + show.AddValue
        end
    end

    for _, displayId in ipairs(order) do
        table.insert(result, aggregate[displayId])
    end

    return result
end

---聚合一条展示值到加成展示缓存（同展示id累加，order记录首次出现顺序；isBase=true计入基础值，否则计入累计加值）
function XCommanderControl:_CollectModuleBonusShow(aggregate, order, displayId, showType, value, isBase)
    local item = aggregate[displayId]

    if not item then
        item = { Type = showType, BaseValue = 0, AddValue = 0 }
        aggregate[displayId] = item
        table.insert(order, displayId)
    end

    if isBase then
        item.BaseValue = item.BaseValue + value
    else
        item.AddValue = item.AddValue + value
    end
end

-- endregion

-- region 技能

---@return XCommanderSkillEntity[] 主动技实体列表
function XCommanderControl:GetSkillEntitys()
    if not self._SkillEntitys then
        self._SkillEntitys = {}
        self._SkillEntityMap = {}

        local skillIds = self:GetSkillIds()

        if not XTool.IsTableEmpty(skillIds) then
            for _, skillId in ipairs(skillIds) do
                local entity = self:AddEntity(XCommanderSkillEntity, skillId)

                table.insert(self._SkillEntitys, entity)
                self._SkillEntityMap[skillId] = entity
            end
        end
    end

    return self._SkillEntitys
end

---@return XCommanderSkillEntity
function XCommanderControl:GetSkillEntityById(skillId)
    self:GetSkillEntitys()

    return self._SkillEntityMap and self._SkillEntityMap[skillId] or nil
end

---@return number[] 全部主动技id列表（升序，按Type过滤只取普通技能）
function XCommanderControl:GetSkillIds()
    if not self._SkillIds then
        self._SkillIds = {}

        local configs = self:GetCommanderSkillConfigs()

        if not XTool.IsTableEmpty(configs) then
            for id, config in pairs(configs) do
                if config.Type == XEnumConst.Commander.SkillType.Normal then
                    table.insert(self._SkillIds, id)
                end
            end

            table.sort(self._SkillIds)
        end
    end

    return self._SkillIds
end

---@return number[] 指定主动技下属的加成技id列表（按id升序，即阶级顺序）
function XCommanderControl:GetBonusSkillIdsByParentSkillId(parentSkillId)
    if not self._BonusSkillGroup then
        self._BonusSkillGroup = {}

        local configs = self:GetCommanderSkillConfigs()

        if not XTool.IsTableEmpty(configs) then
            for id, config in pairs(configs) do
                if config.Type == XEnumConst.Commander.SkillType.Bonus and XTool.IsNumberValid(config.ParentId) then
                    if not self._BonusSkillGroup[config.ParentId] then
                        self._BonusSkillGroup[config.ParentId] = {}
                    end

                    table.insert(self._BonusSkillGroup[config.ParentId], id)
                end
            end

            for _, ids in pairs(self._BonusSkillGroup) do
                table.sort(ids)
            end
        end
    end

    return self._BonusSkillGroup[parentSkillId] or table.empty
end

---@return number 加成技解锁所需的基础等级（遍历基础等级表的解锁技能反查）
function XCommanderControl:GetBonusSkillUnlockLevel(bonusSkillId)
    local map = self:_GetBonusSkillUnlockLevelMap()

    return map[bonusSkillId] or 0
end

---@return number 加成技在所属主动技下的阶级序号（从1开始）
function XCommanderControl:GetBonusSkillStage(bonusSkillId)
    local parentId = self:GetParentIdByIdFromCommanderSkill(bonusSkillId)

    if XTool.IsNumberValid(parentId) then
        local ids = self:GetBonusSkillIdsByParentSkillId(parentId)

        for stage, id in ipairs(ids) do
            if id == bonusSkillId then
                return stage
            end
        end
    end

    return 0
end

---@return table<number, number> 加成技id -> 解锁所需基础等级
function XCommanderControl:_GetBonusSkillUnlockLevelMap()
    if not self._BonusSkillUnlockLevelMap then
        self._BonusSkillUnlockLevelMap = {}

        local configs = self:GetCommanderBaseLevelConfigs()

        if not XTool.IsTableEmpty(configs) then
            for level, config in pairs(configs) do
                if not XTool.IsTableEmpty(config.UnlockSkillIds) then
                    for _, skillId in ipairs(config.UnlockSkillIds) do
                        self._BonusSkillUnlockLevelMap[skillId] = level
                    end
                end
            end
        end
    end

    return self._BonusSkillUnlockLevelMap
end

---@return boolean 主动技是否已由服务端解锁
function XCommanderControl:IsBaseSkillUnlocked(skillId)
    return self._Model:IsSkillUnlocked(skillId)
end

---@return string 主动技解锁Condition描述
function XCommanderControl:GetBaseSkillUnlockConditionDesc(skillId)
    local config = self:GetCommanderBaseSkillUnlockConfigById(skillId, true)
    if not config or not XTool.IsNumberValid(config.Condition) then
        return ""
    end
    return XConditionManager.GetConditionDescById(config.Condition) or ""
end

---@return boolean 是否存在可解锁的加成技
function XCommanderControl:HasUnlockableBonusSkill()
    return self:GetAgency():HasUnlockableBonusSkill()
end

---解锁加成技
---@param skillId number 基础等级技能id
function XCommanderControl:RequestUnlockSkill(skillId)
    self:GetAgency():RequestCommanderUnlockSkill(skillId)
end

-- endregion

-- region 巅峰（版本）

---@return XCommanderVersionEntity 指定版本的巅峰实体
function XCommanderControl:GetVersionEntity(versionId)
    if not XTool.IsNumberValid(versionId) then
        return nil
    end

    if not self._VersionEntitys then
        self._VersionEntitys = {}
    end

    local entity = self._VersionEntitys[versionId]

    if not entity then
        entity = self:AddEntity(XCommanderVersionEntity, versionId)
        self._VersionEntitys[versionId] = entity
    end

    return entity
end

---@return XCommanderVersionEntity 当前版本的巅峰实体
function XCommanderControl:GetCurVersionEntity()
    return self:GetVersionEntity(self._Model:GetCurVersionId())
end

---@return boolean 当前版本是否存在未使用的巅峰点
function XCommanderControl:HasRemainPeakPoints()
    return self:GetAgency():HasRemainPeakPoints()
end

---@return number[] 全部已配置的版本id列表（升序）
function XCommanderControl:GetVersionIds()
    if not self._VersionIds then
        self._VersionIds = {}

        local configs = self:GetCommanderVersionConfigs()

        if not XTool.IsTableEmpty(configs) then
            for versionId, _ in pairs(configs) do
                table.insert(self._VersionIds, versionId)
            end

            table.sort(self._VersionIds)
        end
    end

    return self._VersionIds
end

---@return table<number, table> 巅峰等级配置缓存[versionId] = { MaxLevel, LevelMap = {[peakLevel] = config} }
function XCommanderControl:_GetPeakLevelGroup()
    if not self._PeakLevelGroup then
        self._PeakLevelGroup = {}

        local configs = self:GetCommanderPeakLevelConfigs()

        if not XTool.IsTableEmpty(configs) then
            for _, config in pairs(configs) do
                local group = self._PeakLevelGroup[config.VersionId]

                if not group then
                    group = { MaxLevel = 0, LevelMap = {} }
                    self._PeakLevelGroup[config.VersionId] = group
                end

                group.LevelMap[config.PeakLevel] = config

                if config.PeakLevel > group.MaxLevel then
                    group.MaxLevel = config.PeakLevel
                end
            end
        end
    end

    return self._PeakLevelGroup
end

---@return number 指定版本的巅峰等级上限
function XCommanderControl:GetMaxPeakLevelByVersionId(versionId)
    local group = self:_GetPeakLevelGroup()[versionId]

    return group and group.MaxLevel or 0
end

---@return number 升到指定巅峰等级所需的经验（该级单级所需）
function XCommanderControl:GetPeakLevelUpExp(versionId, peakLevel)
    local group = self:_GetPeakLevelGroup()[versionId]
    local config = group and group.LevelMap[peakLevel]

    return config and config.UpExp or 0
end

---@return number 达到指定巅峰等级所需的累计经验
function XCommanderControl:GetPeakTotalExpByLevel(versionId, peakLevel)
    local total = 0

    for level = 1, peakLevel do
        total = total + self:GetPeakLevelUpExp(versionId, level)
    end

    return total
end

-- endregion

-- region 形象

---@return boolean 形象功能是否开启（FunctionalOpen 10521）
function XCommanderControl:IsFashionOpen()
    return XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.CommanderFashion)
end

---打开主线形象自定义界面
---@param callback function|nil DIY界面关闭（销毁）后的回调
function XCommanderControl:OpenFashionUi(callback)
    XMVCA.XBigWorldUI:OpenWithCloseCallback("UiMainLineBWDIY", callback)
end

-- endregion

-- region 展示格式化

---@return string 属性展示数值文本（整数直接显示，百分比类型按万分数显示为 x%）
function XCommanderControl:FormatAttrShowValue(displayType, value)
    if displayType == XEnumConst.Commander.ModuleDisplayType.Percent then
        return string.format("%s%%", value / 100)
    end

    return tostring(value)
end

---@param displayType number 展示类型 XEnumConst.Commander.ModuleDisplayType
---@param resultValue number 结果值
---@param changeValue number|nil 相对当前已保存数值的增减值（0或nil时不染色）
---@return string 结果值文本（增加时整体绿色，减少时整体红色，无增减时仅显示结果值）
function XCommanderControl:GetModuleBonusShowValueText(displayType, resultValue, changeValue)
    local resultText = self:FormatAttrShowValue(displayType, resultValue)

    if XTool.IsNumberValid(changeValue) then
        local textKey = changeValue > 0 and "CommanderAttrResultIncreaseFormat" or "CommanderAttrResultDecreaseFormat"
        return XUiHelper.GetText(textKey, resultText)
    end

    return resultText
end

-- endregion

return XCommanderControl

---@class CommanderBaseAttrShow 基础属性展示数据
---@field Attribute string 属性名（对应XTableCommanderAttribDisplay.Attribute）
---@field Name string 展示名称
---@field Icon string 展示图标
---@field Type number 展示类型 XEnumConst.Commander.ModuleDisplayType
---@field Value number 属性数值（浮点属性已转为万分数）
