local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055029 : XSkillBase
local XSkill_1055029 = XDlcScriptManager.RegSkillScript(1055029, "XSkill_1055029", Base)

function XSkill_1055029:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0

    -- Normal branch: attack3/open-buff/attack3 phase branch -> attack4st.
    self._attack3Id = 1055003
    self._attack4OpenBuff = 105501107
    self._attack3Phase1Id = 1055034
    -- Offset branch: offset buff -> attack4st.
    self._attack3ToAttack4OffsetBuff = 105501119
    self._buffStackEqualOne = 1
    self._npcId1055 = 1055
    self._dodgeKeepAtkComboTalentBuff = 105501701
    -- Ground only.
    -- Timing for normal branch.
    self._requiredActionTimingType = 14
end

function XSkill_1055029:IsCurrentActionMatched(actionId)
    return self._proxy:CheckNpcCurrentAction(self._uuid, actionId)
end

function XSkill_1055029:IsBuffStackEqual(buffId, stackCount)
    local stacks = self._proxy:GetBuffStacks(self._uuid, buffId) or self._baseTimingId
    return stacks == stackCount
end

function XSkill_1055029:IsGroundStateMatched()
    -- 临时屏蔽普攻空中状态检测；恢复时改回下面的 CheckNpcOnAir 判断。
    return true
    -- return not self._proxy:CheckNpcOnAir(self._uuid)
end

function XSkill_1055029:IsActionTimingMatched()
    return self._proxy:CheckActionTiming(self._uuid, self._requiredActionTimingType)
end

function XSkill_1055029:HasAttackOffsetBuff()
    return self:IsBuffStackEqual(self._attack3ToAttack4OffsetBuff, self._buffStackEqualOne)
end

-- 对应天赋105501701：仅1055未解锁时禁止使用 offset Buff 续接普攻4派生。
function XSkill_1055029:IsCasterNpc1055()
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

function XSkill_1055029:HasDodgeKeepAtkComboTalent()
    return self._proxy:CheckBuffByKind(self._uuid, self._dodgeKeepAtkComboTalentBuff)
end

function XSkill_1055029:IsNormalBranchSourceMatched()
    if self:IsCurrentActionMatched(self._attack3Id) then
        return true
    end

    if self:IsCurrentActionMatched(self._attack3Phase1Id) then
        return true
    end

    if self:IsBuffStackEqual(self._attack4OpenBuff, self._buffStackEqualOne) then
        return true
    end

    return false
end

function XSkill_1055029:CheckNormalBranch()
    if not self:IsNormalBranchSourceMatched() then
        return false
    end

    return self:IsActionTimingMatched()
end

function XSkill_1055029:CheckOffsetBranch()
    if not self:HasAttackOffsetBuff() then
        return false
    end

    return true
end

function XSkill_1055029:CheckCastCondition(actionId)
    -- Step 1: run base cast checks first.
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055029 CheckCastCondition: Base.CheckCastCondition(actionId, 0) failed")
        return false
    end

    -- Step 2: must be on ground.
    if not self:IsGroundStateMatched() then
        return false
    end

    -- Step 3: attack3/open-window branch must pass timing14.
    if self:IsNormalBranchSourceMatched() then
        return self:CheckNormalBranch()
    end

    -- Step 4: 1055 needs talent 105501701 before the offset branch can continue the combo.
    if self:IsCasterNpc1055() and not self:HasDodgeKeepAtkComboTalent() then
        return false
    end

    -- Step 5: offset branch.
    return self:CheckOffsetBranch()
end

return XSkill_1055029
