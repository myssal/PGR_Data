local Base = require("Skill/Common/XSkillBase")

---@class XSkill_7010135 : XSkillBase
local XSkill_7010135 = XDlcScriptManager.RegSkillScript(7010135, "XSkill_7010135", Base)

local COMBO_TIMING_TYPE = 14
local DERIVATION_SOURCE_ACTIONS = {
    [7010131] = true,
    [7010165] = true,
}

function XSkill_7010135:CheckCastCondition(actionId)
    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasCurrentAction and DERIVATION_SOURCE_ACTIONS[currentActionId] then
        if not self._proxy:CheckActionTiming(self._uuid, COMBO_TIMING_TYPE) then
            return false
        end

        return Base.CheckCastCondition(self, actionId, COMBO_TIMING_TYPE)
    end

    return Base.CheckCastCondition(self, actionId)
end

return XSkill_7010135