local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055041 : XSkillBase
local XSkill_1055041 = XDlcScriptManager.RegSkillScript(1055041, "XSkill_1055041", Base)

local BaseTimingId = 0

-- 1055/1061强化4技能：保留公共释放检查，并要求角色处于地面。
function XSkill_1055041:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, BaseTimingId) then
        return false
    end

    return not self._proxy:CheckNpcOnAir(self._uuid)
end

return XSkill_1055041
