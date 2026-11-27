local Base = require("Skill/Common/XSkillBase")

---@class XSkill_7010168 : XSkillBase
local XSkill_7010168 = XDlcScriptManager.RegSkillScript(7010168, "XSkill_7010168", Base)

local DERIVATION_SOURCE_ACTIONS = {
    [7010122] = true,
    [7010123] = true,
    [7010125] = true,
    [7010163] = true,
    [7010128] = true,
    [7010164] = true,
}

local COMBO_TIMING_TYPE = 14

function XSkill_7010168:CheckCastCondition(actionId)
    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasCurrentAction and DERIVATION_SOURCE_ACTIONS[currentActionId] then
        if not self._proxy:CheckActionTiming(self._uuid, COMBO_TIMING_TYPE) then
            return false
        end

        return Base.CheckCastCondition(self, actionId, COMBO_TIMING_TYPE)
    end

    return Base.CheckCastCondition(self, actionId)
end

return XSkill_7010168