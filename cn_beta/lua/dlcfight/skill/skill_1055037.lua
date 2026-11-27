local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055037 : XSkillBase
local XSkill_1055037 = XDlcScriptManager.RegSkillScript(1055037, "XSkill_1055037", Base)

function XSkill_1055037:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    self._airInterruptSourceActionIds = {
        [1055004] = true,
        [1055029] = true,
        [1055005] = true,
        [1055006] = true,
        [1055025] = true,
        [1055026] = true,
    }
end

-- 1055037保持地面释放；空中仅允许从配置的普攻4/5来源动作切入。
function XSkill_1055037:IsGroundOrAirInterruptSourceMatched()
    if not self._proxy:CheckNpcOnAir(self._uuid) then
        return true
    end

    for sourceActionId, _ in pairs(self._airInterruptSourceActionIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
            return true
        end
    end

    return false
end

function XSkill_1055037:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        return false
    end

    return self:IsGroundOrAirInterruptSourceMatched()
end

return XSkill_1055037
