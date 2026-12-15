local XCommanderEntityBase = require("XModule/XCommander/XEntity/XCommanderEntityBase")

---@class XCommanderModuleEntity : XCommanderEntityBase
---@field private _OwnControl XCommanderControl
---@field private _Model XCommanderModel
local XCommanderModuleEntity = XClass(XCommanderEntityBase, "XCommanderModuleEntity")

---@param versionId number 版本id
---@param moduleId number 属性模块id
function XCommanderModuleEntity:OnInit(versionId, moduleId)
    self._VersionId = versionId or 0
    self._ModuleId = moduleId or 0
    ---@type number 预览等级（点数分配界面未保存的调整，nil=与实际一致）
    self._PreviewLevel = nil
end

function XCommanderModuleEntity:IsNil()
    return not XTool.IsNumberValid(self._VersionId) or not XTool.IsNumberValid(self._ModuleId)
end

function XCommanderModuleEntity:GetVersionId()
    return self._VersionId
end

function XCommanderModuleEntity:GetModuleId()
    return self._ModuleId
end

---@return string 模块名称
function XCommanderModuleEntity:GetName()
    local config = self._OwnControl:GetModuleLevelConfig(self._VersionId, self._ModuleId, 0)

    return config and config.ModuleName or ""
end

---@return string 模块图标
function XCommanderModuleEntity:GetIcon()
    local config = self._OwnControl:GetModuleLevelConfig(self._VersionId, self._ModuleId, 0)

    return config and config.Icon or ""
end

---@return string 加点界面模块图标（未配置时回退模块图标）
function XCommanderModuleEntity:GetAssignIcon()
    local config = self._OwnControl:GetModuleLevelConfig(self._VersionId, self._ModuleId, 0)
    local icon = config and config.AssignIcon or ""

    if string.IsNilOrEmpty(icon) then
        icon = config and config.Icon or ""
    end

    return icon
end

---@return number 当前模块等级
function XCommanderModuleEntity:GetLevel()
    local peakData = self._Model:GetPeakData(self._VersionId)

    if peakData and not XTool.IsTableEmpty(peakData.ModuleLevels) then
        return peakData.ModuleLevels[self._ModuleId] or 0
    end

    return 0
end

---@return number 模块等级上限
function XCommanderModuleEntity:GetMaxLevel()
    return self._OwnControl:GetModuleMaxLevel(self._VersionId, self._ModuleId)
end

---@return number 提升到指定等级需要的点数（该级单级消耗）
function XCommanderModuleEntity:GetCostPointsByLevel(level)
    local config = self._OwnControl:GetModuleLevelConfig(self._VersionId, self._ModuleId, level)

    return config and config.CostPoints or 0
end

---@return number 提升到下一级需要的点数（已满级返回0）
function XCommanderModuleEntity:GetNextCostPoints()
    local level = self:GetLevel()

    if level >= self:GetMaxLevel() then
        return 0
    end

    return self:GetCostPointsByLevel(level + 1)
end

---@return number 从0级提升到目标等级的累计消耗点数
function XCommanderModuleEntity:GetTotalCostPoints(targetLevel)
    local cost = 0

    for level = 1, targetLevel do
        cost = cost + self:GetCostPointsByLevel(level)
    end

    return cost
end

---@return boolean 是否已满级
function XCommanderModuleEntity:IsMaxLevel()
    return self:GetLevel() >= self:GetMaxLevel()
end

-- region 预览加点（点数分配界面未保存的调整）

---@param level number|nil 预览等级，nil=清除预览
function XCommanderModuleEntity:SetPreviewLevel(level)
    self._PreviewLevel = level
end

---@return number 预览等级（无预览时返回实际等级）
function XCommanderModuleEntity:GetPreviewLevel()
    return self._PreviewLevel or self:GetLevel()
end

---@return boolean 是否存在未保存的调整
function XCommanderModuleEntity:HasPreviewChanged()
    return self._PreviewLevel ~= nil and self._PreviewLevel ~= self:GetLevel()
end

function XCommanderModuleEntity:ClearPreview()
    self._PreviewLevel = nil
end

-- endregion

-- region 技能外显

---@return boolean 指定等级是否为技能外显节点
function XCommanderModuleEntity:IsShowSkillLevel(level)
    local config = self._OwnControl:GetModuleLevelConfig(self._VersionId, self._ModuleId, level)

    return config ~= nil
            and self._OwnControl:GetShowSkillByIdFromCommanderModule(config.Id) > 0
            and not XTool.IsTableEmpty(config.AddSkillIds)
end

---@return CommanderModuleSkillShow[] 外显技能列表（同一技能只在首个外显等级展示）
---@param level number|nil 预览等级，nil时使用当前预览等级
function XCommanderModuleEntity:GetSkillShowList(level)
    local result = {}
    local levelMap = self._OwnControl:GetModuleLevelConfigMap(self._VersionId, self._ModuleId)

    if XTool.IsTableEmpty(levelMap) then
        return result
    end

    level = level or self:GetPreviewLevel()
    local actualLevel = self:GetLevel()
    local addedSkillMap = {}

    for configLevel = 0, self:GetMaxLevel() do
        local config = levelMap[configLevel]

        local showSkillCount = config and self._OwnControl:GetShowSkillByIdFromCommanderModule(config.Id) or 0

        if showSkillCount > 0 then
            local skillIds = self._OwnControl:GetAddSkillIdsByIdFromCommanderModule(config.Id)

            if not XTool.IsTableEmpty(skillIds) then
                for index = 1, math.min(showSkillCount, #skillIds) do
                    local skillId = skillIds[index]

                    if XTool.IsNumberValid(skillId) and not addedSkillMap[skillId] then
                        addedSkillMap[skillId] = true

                        local state = XEnumConst.Commander.BonusSkillState.Locked

                        if actualLevel >= configLevel then
                            state = XEnumConst.Commander.BonusSkillState.Unlocked
                        elseif level >= configLevel then
                            state = XEnumConst.Commander.BonusSkillState.Unlockable
                        end

                        table.insert(result, {
                            SkillId = skillId,
                            Name = self._OwnControl:GetNameByIdFromCommanderSkill(skillId),
                            Icon = self._OwnControl:GetIconByIdFromCommanderSkill(skillId),
                            Desc = self._OwnControl:GetDescByIdFromCommanderSkill(skillId),
                            UnlockLevel = configLevel,
                            State = state,
                        })
                    end
                end
            end
        end
    end

    return result
end

-- endregion

-- region 加成展示

---@return CommanderModuleBonusShow[] 指定等级的加成展示列表（含基础值与累计加值）
function XCommanderModuleEntity:GetBonusShowList(level)
    level = level or self:GetPreviewLevel()

    return self._OwnControl:GetModuleBonusShowList(self._VersionId, self._ModuleId, level)
end

-- endregion

return XCommanderModuleEntity

---@class CommanderModuleBonusShow 模块加成展示数据
---@field DisplayId number 养成展示表id（对应XTableCommanderModuleDisplay.Id）
---@field Name string 类别名称
---@field Icon string 展示图标
---@field Type number 展示类型 XEnumConst.Commander.ModuleDisplayType
---@field BaseValue number 基础值（0级配置）
---@field AddValue number 累计加值（1级至当前级）

---@class CommanderModuleSkillShow 模块技能外显数据
---@field SkillId number 技能id
---@field Name string 技能名称
---@field Icon string 技能图标
---@field Desc string 技能描述
---@field UnlockLevel number 外显解锁模块等级
---@field State number 三态 XEnumConst.Commander.BonusSkillState（Locked=未解锁，Unlockable=预览待激活，Unlocked=已激活）
