local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055016 : XSkillBase
local XSkill_1055016 = XDlcScriptManager.RegSkillScript(1055016, "XSkill_1055016", Base)

function XSkill_1055016:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    self._attribType48 = 48
    self._requiredEnergy = 25
    self._blue1Id = 1055030
    self._blue2Id = 1055031
    self._requiredActionTimingType = 14
end

function XSkill_1055016:IsGroundStateMatched()
    return not self._proxy:CheckNpcOnAir(self._uuid)
end

function XSkill_1055016:IsAttribMatched()
    -- 白球1每段固定消耗25点属性48能量，释放前必须保证余额充足。
    local value = self._proxy:GetNpcAttribValue(self._uuid, self._attribType48) or 0
    return value >= self._requiredEnergy
end

function XSkill_1055016:IsCurrentBlue1Action()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._blue1Id)
end

function XSkill_1055016:IsCurrentBlue2Action()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._blue2Id)
end

function XSkill_1055016:IsActionTimingMatched()
    return self._proxy:CheckActionTiming(self._uuid, self._requiredActionTimingType)
end

function XSkill_1055016:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        return false
    end

    if not self:IsGroundStateMatched() then
        return false
    end

    if not self:IsAttribMatched() then
        return false
    end

    if not self:IsCurrentBlue1Action() and not self:IsCurrentBlue2Action() then
        return true
    end

    return self:IsActionTimingMatched()
end

return XSkill_1055016
