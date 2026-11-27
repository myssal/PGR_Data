local Base = require("Skill/Common/XSkillPoiseBreakStart")

---@class XSkill_1055028 : XSkillPoiseBreakStart
local XSkill_1055028 = XDlcScriptManager.RegSkillScript(1055028, "XSkill_1055028", Base)

-- 1055/1061沿用破韧启动的目标筛选和释放前复核，同时保留地面限制。
function XSkill_1055028:CheckCastCondition(actionId, timingId, searchTargetId)
    if not Base.CheckCastCondition(self, actionId, timingId or 0, searchTargetId) then
        return false
    end

    return not self._proxy:CheckNpcOnAir(self._uuid)
end

return XSkill_1055028
