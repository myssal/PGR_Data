local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055040 : XSkillBase
local XSkill_1055040 = XDlcScriptManager.RegSkillScript(1055040, "XSkill_1055040", Base)

local BaseTimingId = 0

-- 1055/1061普通极限技：保留公共释放检查，并要求角色处于地面。
function XSkill_1055040:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, BaseTimingId) then
        return false
    end

    return not self._proxy:CheckNpcOnAir(self._uuid)
end

return XSkill_1055040
