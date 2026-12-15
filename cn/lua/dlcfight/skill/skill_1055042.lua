local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055042 : XSkillBase
local XSkill_1055042 = XDlcScriptManager.RegSkillScript(1055042, "XSkill_1055042", Base)

local FlyingBladeBuff = 106101823
local RequiredFlyingBladeStacks = 1
local BaseTimingId = 0

-- 1061强化极限技：动作1055035必须在地面释放，并要求至少持有一把天赋树飞刃。
function XSkill_1055042:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, BaseTimingId) then
        return false
    end

    if self._proxy:CheckNpcOnAir(self._uuid) then
        return false
    end

    local flyingBladeStacks = self._proxy:GetBuffStacks(self._uuid, FlyingBladeBuff) or 0
    return flyingBladeStacks >= RequiredFlyingBladeStacks
end

return XSkill_1055042
