local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055031 : XSkillBase
local XSkill_1055031 = XDlcScriptManager.RegSkillScript(1055031, "XSkill_1055031", Base)

function XSkill_1055031:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    -- Current action must be blue ball 1.
    self._blue1Id = 1055030
    -- Ground only.
    -- Required action timing type inside 1055030.
    self._requiredActionTimingType = 14
end

function XSkill_1055031:IsCurrentActionMatched()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._blue1Id)
end

function XSkill_1055031:IsGroundStateMatched()
    return not self._proxy:CheckNpcOnAir(self._uuid)
end

function XSkill_1055031:IsActionTimingMatched()
    return self._proxy:CheckActionTiming(self._uuid, self._requiredActionTimingType)
end

function XSkill_1055031:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        return false
    end

    if not self:IsCurrentActionMatched() then
        return false
    end

    if not self:IsGroundStateMatched() then
        return false
    end

    if not self:IsActionTimingMatched() then
        return false
    end

    return true
end

return XSkill_1055031
