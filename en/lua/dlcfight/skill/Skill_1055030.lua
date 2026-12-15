local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055030 : XSkillBase
local XSkill_1055030 = XDlcScriptManager.RegSkillScript(1055030, "XSkill_1055030", Base)

function XSkill_1055030:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    -- Ground only.
end

function XSkill_1055030:IsGroundStateMatched()
    return not self._proxy:CheckNpcOnAir(self._uuid)
end

function XSkill_1055030:CheckCastCondition(actionId)
    -- Keep the shared cast checks, then only require ground state.
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        return false
    end

    if not self:IsGroundStateMatched() then
        return false
    end

    return true
end

return XSkill_1055030
