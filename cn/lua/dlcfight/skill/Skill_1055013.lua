local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055013 : XSkillBase
local XSkill_1055013 = XDlcScriptManager.RegSkillScript(1055013, "XSkill_1055013", Base)

function XSkill_1055013:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    self._npcId1061 = 1061
    -- Attrib 51 must be full by default. Npc 1061 uses attrib 50 instead.
    self._attribType50 = 50
    self._attribType51 = 51
    self._invalidAttribValue = 0
    -- Ground only.
    -- Normal buff must have 1 stack.
    self._normalBuff = 105501103
    self._buffStackEqualOne = 1
end

function XSkill_1055013:IsAttribFull(attribType)
    attribType = attribType or self._attribType51
    local invalidAttribValue = self._invalidAttribValue
    local value = self._proxy:GetNpcAttribValue(self._uuid, attribType)
    local maxValue = self._proxy:GetNpcAttribMaxValue(self._uuid, attribType)
    if not value or not maxValue or maxValue <= invalidAttribValue then
        return false
    end

    return value >= maxValue
end

function XSkill_1055013:IsGroundStateMatched()
    return not self._proxy:CheckNpcOnAir(self._uuid)
end

function XSkill_1055013:IsBuffStackEqual(buffId, stackCount)
    local baseTimingId = self._baseTimingId
    buffId = buffId or self._normalBuff
    stackCount = stackCount or self._buffStackEqualOne
    local stacks = self._proxy:GetBuffStacks(self._uuid, buffId) or baseTimingId
    return stacks == stackCount
end

function XSkill_1055013:IsCasterNpc1061()
    if self.Template and self.Template.NpcId == self._npcId1061 then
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
    return npcId == self._npcId1061
end

function XSkill_1055013:GetRequiredAttribType()
    if self:IsCasterNpc1061() then
        return self._attribType50
    end

    return self._attribType51
end

function XSkill_1055013:CheckCastCondition(actionId)
    -- Step 1: run base cast checks first.
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055013 CheckCastCondition: Base.CheckCastCondition(actionId, 0) 未通过")
        return false
    end

    -- Step 2: required attrib must be full.
    if not self:IsAttribFull(self:GetRequiredAttribType()) then
        return false
    end

    -- Step 3: must be on ground.
    if not self:IsGroundStateMatched() then
        return false
    end

    -- Step 4: normal buff must have 1 stack.
    if not self:IsBuffStackEqual(self._normalBuff, self._buffStackEqualOne) then
        return false
    end

    -- Step 5: all conditions passed.
    return true
end

return XSkill_1055013
