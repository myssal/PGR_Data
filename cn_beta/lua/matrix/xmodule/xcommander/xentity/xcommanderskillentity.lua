local XCommanderEntityBase = require("XModule/XCommander/XEntity/XCommanderEntityBase")
local XCommanderBonusSkillEntity = require("XModule/XCommander/XEntity/XCommanderBonusSkillEntity")

---@class XCommanderSkillEntity : XCommanderEntityBase
---@field private _OwnControl XCommanderControl
---@field private _Model XCommanderModel
local XCommanderSkillEntity = XClass(XCommanderEntityBase, "XCommanderSkillEntity")

---@param skillId number 普通技能id（主动技）
function XCommanderSkillEntity:OnInit(skillId)
    self._SkillId = skillId or 0
    ---@type XCommanderBonusSkillEntity[]
    self._BonusSkillEntitys = false

    self:_InitBonusSkills()
end

function XCommanderSkillEntity:IsNil()
    return not XTool.IsNumberValid(self._SkillId)
end

function XCommanderSkillEntity:GetSkillId()
    return self._SkillId
end

---@return string 技能名称
function XCommanderSkillEntity:GetName()
    if not self:IsNil() then
        return self._OwnControl:GetNameByIdFromCommanderSkill(self._SkillId)
    end

    return ""
end

---@return string 技能图标
function XCommanderSkillEntity:GetIcon()
    if not self:IsNil() then
        return self._OwnControl:GetIconByIdFromCommanderSkill(self._SkillId)
    end

    return ""
end

---@return string 技能展示图标
function XCommanderSkillEntity:GetCoreIcon()
    if not self:IsNil() then
        return self._OwnControl:GetCoreIconByIdFromCommanderSkill(self._SkillId)
    end

    return ""
end

---@return string[] 技能Tag列表
function XCommanderSkillEntity:GetTags()
    if not self:IsNil() then
        return self._OwnControl:GetTagsByIdFromCommanderSkill(self._SkillId)
    end

    return table.empty
end

---@return number 技能演示视频id
function XCommanderSkillEntity:GetVideoId()
    if not self:IsNil() then
        return self._OwnControl:GetVideoIdByIdFromCommanderSkill(self._SkillId)
    end

    return 0
end

---@return string 基础描述文本
function XCommanderSkillEntity:GetDesc()
    if not self:IsNil() then
        return self._OwnControl:GetDescByIdFromCommanderSkill(self._SkillId)
    end

    return ""
end

---@return boolean 主动技是否已满足解锁Condition
function XCommanderSkillEntity:IsUnlocked()
    return self._OwnControl:IsBaseSkillUnlocked(self._SkillId)
end

---@return string 主动技解锁Condition描述
function XCommanderSkillEntity:GetUnlockConditionDesc()
    return self._OwnControl:GetBaseSkillUnlockConditionDesc(self._SkillId)
end

---@return XCommanderBonusSkillEntity[] 下属的加成技列表（按阶级顺序）
function XCommanderSkillEntity:GetBonusSkillEntitys()
    return self._BonusSkillEntitys or table.empty
end

---@return number 已激活的加成技数量（加成阶级标签显示用，0时隐藏标签）
function XCommanderSkillEntity:GetActiveStage()
    local count = 0
    local entitys = self:GetBonusSkillEntitys()

    if not XTool.IsTableEmpty(entitys) then
        for _, entity in pairs(entitys) do
            if entity:IsUnlocked() then
                count = count + 1
            end
        end
    end

    return count
end

---@return XCommanderBonusSkillEntity 下一个等级目标的加成技（最低等级的未解锁加成技）
function XCommanderSkillEntity:GetNextTargetBonus()
    local entitys = self:GetBonusSkillEntitys()

    if not XTool.IsTableEmpty(entitys) then
        for _, entity in pairs(entitys) do
            if not entity:IsUnlocked() then
                return entity
            end
        end
    end

    return nil
end

function XCommanderSkillEntity:_InitBonusSkills()
    self._BonusSkillEntitys = {}

    if self:IsNil() then
        return
    end

    local bonusSkillIds = self._OwnControl:GetBonusSkillIdsByParentSkillId(self._SkillId)

    if not XTool.IsTableEmpty(bonusSkillIds) then
        for _, bonusSkillId in pairs(bonusSkillIds) do
            table.insert(self._BonusSkillEntitys, self:AddChildEntity(XCommanderBonusSkillEntity, bonusSkillId))
        end
    end
end

return XCommanderSkillEntity
