local XCommanderEntityBase = require("XModule/XCommander/XEntity/XCommanderEntityBase")

---@class XCommanderBonusSkillEntity : XCommanderEntityBase
---@field private _OwnControl XCommanderControl
---@field private _Model XCommanderModel
local XCommanderBonusSkillEntity = XClass(XCommanderEntityBase, "XCommanderBonusSkillEntity")

---@param skillId number 基础等级技能id
function XCommanderBonusSkillEntity:OnInit(skillId)
    self._SkillId = skillId or 0
end

function XCommanderBonusSkillEntity:IsNil()
    return not XTool.IsNumberValid(self._SkillId)
end

function XCommanderBonusSkillEntity:GetSkillId()
    return self._SkillId
end

---@return string 技能名称
function XCommanderBonusSkillEntity:GetName()
    if not self:IsNil() then
        return self._OwnControl:GetNameByIdFromCommanderSkill(self._SkillId)
    end

    return ""
end

---@return string 技能图标
function XCommanderBonusSkillEntity:GetIcon()
    if not self:IsNil() then
        return self._OwnControl:GetIconByIdFromCommanderSkill(self._SkillId)
    end

    return ""
end

---@return string 基础描述文本
function XCommanderBonusSkillEntity:GetDesc()
    if not self:IsNil() then
        return self._OwnControl:GetDescByIdFromCommanderSkill(self._SkillId)
    end

    return ""
end

---@return number[] 技能效果MagicId列表
function XCommanderBonusSkillEntity:GetMagicIds()
    if not self:IsNil() then
        return self._OwnControl:GetMagicIdsByIdFromCommanderSkill(self._SkillId)
    end

    return table.empty
end

---@return number 所属普通技能id
function XCommanderBonusSkillEntity:GetParentSkillId()
    if not self:IsNil() then
        return self._OwnControl:GetParentIdByIdFromCommanderSkill(self._SkillId)
    end

    return 0
end

---@return number 解锁所需的基础等级
function XCommanderBonusSkillEntity:GetUnlockLevel()
    return self._OwnControl:GetBonusSkillUnlockLevel(self._SkillId)
end

---@return number 在所属主动技下的阶级序号（从1开始）
function XCommanderBonusSkillEntity:GetStage()
    return self._OwnControl:GetBonusSkillStage(self._SkillId)
end

---@return string 阶级角标贴图（Const表按阶级配置）
function XCommanderBonusSkillEntity:GetLevelIcon()
    return self._OwnControl:GetBonusSkillStageIcon(self:GetStage())
end

---@return boolean 是否已解锁
function XCommanderBonusSkillEntity:IsUnlocked()
    return self._Model:IsSkillUnlocked(self._SkillId)
end

---@return number 技能状态 XEnumConst.Commander.BonusSkillState
function XCommanderBonusSkillEntity:GetState()
    if self:IsUnlocked() then
        return XEnumConst.Commander.BonusSkillState.Unlocked
    end

    return XEnumConst.Commander.BonusSkillState.Locked
end

return XCommanderBonusSkillEntity
