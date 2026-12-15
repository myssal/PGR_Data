local Base = require("Skill/Common/XSkillBase")

---@class XSkill_7010101 : XSkillBase
local XSkill_7010101 = XDlcScriptManager.RegSkillScript(7010101, "XSkill_7010101", Base)

local FIRST_PHASE_SKILL_ATTACKS = {
    [7010106] = true,
    [7010160] = true,
    [7010109] = true,
    [7010161] = true,
    [7010110] = true,
}

local COMBO_TIMING_TYPE = 14

function XSkill_7010101:CheckInputValid(actionId)
    if not Base.CheckInputValid(self, actionId) then
        return false
    end

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not hasCurrentAction or not FIRST_PHASE_SKILL_ATTACKS[currentActionId] then
        return true
    end

    if self._proxy:CheckActionTiming(self._uuid, COMBO_TIMING_TYPE) then
        return true
    end

    return self._proxy:CheckNpcCurActionIsDone(self._uuid)
end

return XSkill_7010101
