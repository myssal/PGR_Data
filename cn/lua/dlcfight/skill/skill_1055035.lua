local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055035 : XSkillBase
local XSkill_1055035 = XDlcScriptManager.RegSkillScript(1055035, "XSkill_1055035", Base)

local EnhancedLimitTalentBuff = 106101721
local FlyingBladeBuff = 106101823
local RequiredFlyingBladeStacks = 1
local BaseTimingId = 0

-- 1061强化极限技：必须在地面释放，且需持有强化极限技天赋与至少一把愿刃。
function XSkill_1055035:CheckCastCondition(actionId)
    if not Base.CheckCastCondition(self, actionId, BaseTimingId) then
        return false
    end

    if self._proxy:CheckNpcOnAir(self._uuid) then
        return false
    end

    if not self._proxy:CheckBuffByKind(self._uuid, EnhancedLimitTalentBuff) then
        return false
    end

    local flyingBladeStacks = self._proxy:GetBuffStacks(self._uuid, FlyingBladeBuff) or 0
    return flyingBladeStacks >= RequiredFlyingBladeStacks
end

return XSkill_1055035
