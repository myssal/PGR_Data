local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055012 : XSkillBase
local XSkill_1055012 = XDlcScriptManager.RegSkillScript(1055012, "XSkill_1055012", Base)

function XSkill_1055012:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    self._dodgeEnergyAttrib = ENpcAttrib.DodgeEnergy
    self._airInterruptSourceActionIds = {
        [1055004] = true,
        [1055029] = true,
        [1055005] = true,
        [1055006] = true,
        [1055025] = true,
        [1055026] = true,
        [1055017] = true,
    }
    self._dodgeInterruptSourceActionIds = {
        [1055011] = true,
        [1055012] = true,
    }
    self._dodgeInterruptActionTimingType = 14
end

-- 普通后闪保持地面释放；空中仅允许从配置的普攻4/5或白球2来源动作切入。
function XSkill_1055012:IsGroundOrAirInterruptSourceMatched()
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

-- 后闪从前后闪切入时必须处于来源闪避动作的 timing14。
function XSkill_1055012:IsDodgeInterruptTimingMatched()
    for sourceActionId, _ in pairs(self._dodgeInterruptSourceActionIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
            return self._proxy:CheckActionTiming(self._uuid, self._dodgeInterruptActionTimingType)
        end
    end

    return true
end

function XSkill_1055012:CheckCastCondition(actionId)
    -- 第一步：先继承 Base 的通用释放检查
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055012 CheckCastCondition: Base.CheckCastCondition(actionId, 0) 未通过")
        return false
    end

    -- 普通闪避必须有剩余闪避能量；长按闪避由独立技能判断，不受此条件影响。
    if self._proxy:GetNpcAttribValue(self._uuid, self._dodgeEnergyAttrib) <= 0 then
        return false
    end

    -- 第二步：必须在地面，或处于指定普攻4/5或白球2来源动作的空中阶段
    if not self:IsGroundOrAirInterruptSourceMatched() then
        return false
    end

    -- 第三步：闪避打断闪避时检查14号时间轴
    if not self:IsDodgeInterruptTimingMatched() then
        return false
    end

    -- 第四步：以上条件都满足时，允许释放
    return true
end

return XSkill_1055012
