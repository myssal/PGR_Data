local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055043 : XSkillBase
local XSkill_1055043 = XDlcScriptManager.RegSkillScript(1055043, "XSkill_1055043", Base)

-- 1055/1061共用：保留通用释放检查，只额外限定在地面释放。
function XSkill_1055043:CheckCastCondition(actionId, timingId, searchTargetId)
    if not Base.CheckCastCondition(self, actionId, timingId or 0, searchTargetId) then
        return false
    end

    return not self._proxy:CheckNpcOnAir(self._uuid)
end

return XSkill_1055043
