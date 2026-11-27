local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055010 : XSkillBase
local XSkill_1055010 = XDlcScriptManager.RegSkillScript(1055010, "XSkill_1055010", Base)

local BaseTimingId = 0

-- 1055/1061普通4技能：保留公共释放检查，并要求角色处于地面。
function XSkill_1055010:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, BaseTimingId) then
        return false
    end

    return not self._proxy:CheckNpcOnAir(self._uuid)
end

return XSkill_1055010
