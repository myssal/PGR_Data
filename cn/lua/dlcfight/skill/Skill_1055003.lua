local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055003 : XSkillBase
local XSkill_1055003 = XDlcScriptManager.RegSkillScript(1055003, "XSkill_1055003", Base)

function XSkill_1055003:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0

    -- Normal branch: attack2 -> attack3.
    self._attack2Id = 1055002
    -- Offset branch: offset buff -> attack3.
    self._attack2ToAttack3OffsetBuff = 105501118
    self._buffStackEqualOne = 1
    self._npcId1055 = 1055
    self._dodgeKeepAtkComboTalentBuff = 105501701
    -- Ground only.
    -- Timing for attack2.
    self._requiredActionTimingType = 14
end

function XSkill_1055003:IsAttack2ActionMatched()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._attack2Id)
end

function XSkill_1055003:IsGroundStateMatched()
    return not self._proxy:CheckNpcOnAir(self._uuid)
end

function XSkill_1055003:IsAttackTimingMatched()
    return self._proxy:CheckActionTiming(self._uuid, self._requiredActionTimingType)
end

function XSkill_1055003:HasAttackOffsetBuff()
    local stacks = self._proxy:GetBuffStacks(self._uuid, self._attack2ToAttack3OffsetBuff) or self._baseTimingId
    return stacks == self._buffStackEqualOne
end

-- 对应天赋105501701：仅1055未解锁时禁止使用 offset Buff 续接普攻3。
function XSkill_1055003:IsCasterNpc1055()
    if self.Template and self.Template.NpcId == self._npcId1055 then
        return true
    end

    if not self._proxy.GetNpcTemplate then
        return false
    end

    local npcTemplate = self._proxy:GetNpcTemplate(self._uuid)
    if not npcTemplate then
        return false
    end

    local npcId = npcTemplate.Id or npcTemplate.NpcId or npcTemplate.TemplateId
    return npcId == self._npcId1055
end

function XSkill_1055003:HasDodgeKeepAtkComboTalent()
    return self._proxy:CheckBuffByKind(self._uuid, self._dodgeKeepAtkComboTalentBuff)
end

function XSkill_1055003:CheckCastCondition(actionId)
    -- Step 1: run base cast checks first.
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055003 CheckCastCondition: Base.CheckCastCondition(actionId, 0) failed")
        return false
    end

    -- Step 2: must be on ground.
    if not self:IsGroundStateMatched() then
        -- print("Skill_1055003 CheckCastCondition: ground failed")
        return false
    end

    -- Step 3: normal attack2 branch needs timing14.
    if self:IsAttack2ActionMatched() then
        return self:IsAttackTimingMatched()
    end

    -- Step 4: 1055 needs talent 105501701 before the offset branch can continue the combo.
    if self:IsCasterNpc1055() and not self:HasDodgeKeepAtkComboTalent() then
        return false
    end

    -- Step 5: offset marker buff must exist.
    if not self:HasAttackOffsetBuff() then
        return false
    end

    -- Step 6: offset buff passed.
    return true
end

return XSkill_1055003
