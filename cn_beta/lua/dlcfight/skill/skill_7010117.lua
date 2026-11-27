local Base = require("Skill/Common/XSkillBase")

---@class XSkill_7010117 : XSkillBase
local XSkill_7010117 = XDlcScriptManager.RegSkillScript(7010117, "XSkill_7010117", Base)

local TRANSFORM_SKILL_ACTIONS = {
    [7010122] = true,
    [7010123] = true,
    [7010125] = true,
    [7010163] = true,
    [7010128] = true,
    [7010164] = true,
    [7010131] = true,
    [7010165] = true,
    [7010137] = true,
    [7010167] = true,
    [7010142] = true,
    [7010166] = true,
    [7010134] = true,
    [7010135] = true,
}

local COMBO_TIMING_TYPE = 14

function XSkill_7010117:CheckInputValid(actionId)
    if not Base.CheckInputValid(self, actionId) then
        return false
    end

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not hasCurrentAction then
        return true
    end

    if TRANSFORM_SKILL_ACTIONS[currentActionId] then
        return self._proxy:CheckActionTiming(self._uuid, COMBO_TIMING_TYPE)
            or self._proxy:CheckNpcCurActionIsDone(self._uuid)
    end

    return not self._proxy:CheckActionTiming(self._uuid, COMBO_TIMING_TYPE)
end

return XSkill_7010117