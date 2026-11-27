local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055011 : XSkillBase
local XSkill_1055011 = XDlcScriptManager.RegSkillScript(1055011, "XSkill_1055011", Base)

function XSkill_1055011:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    self._dodgeEnergyAttrib = ENpcAttrib.DodgeEnergy
    -- 必须有摇杆输入
    self._stickExpectedHasInput = 1
    self._stickStateHasInput = 1
    self._stickInputThresholdSqr = 0.0001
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

function XSkill_1055011:IsStickStateMatched()
    local success, axis = self._proxy:TryGetQueryStickAxis()
    local hasInput = false
    if success and axis then
        local axisX = axis.x or 0
        local axisY = axis.y or 0
        hasInput = axisX * axisX + axisY * axisY > (self._stickInputThresholdSqr or 0.0001)
    end

    if (self._stickExpectedHasInput or 1) == (self._stickStateHasInput or 1) then
        return hasInput
    end

    return not hasInput
end

-- 普通前闪保持地面释放；空中仅允许从配置的普攻4/5或白球2来源动作切入。
function XSkill_1055011:IsGroundOrAirInterruptSourceMatched()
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

-- 前闪从前后闪切入时必须处于来源闪避动作的 timing14。
function XSkill_1055011:IsDodgeInterruptTimingMatched()
    for sourceActionId, _ in pairs(self._dodgeInterruptSourceActionIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
            return self._proxy:CheckActionTiming(self._uuid, self._dodgeInterruptActionTimingType)
        end
    end

    return true
end

function XSkill_1055011:CheckCastCondition(actionId)
    -- 第一步：先继承 Base 的通用释放检查
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055011 CheckCastCondition: Base.CheckCastCondition(actionId, 0) 未通过")
        return false
    end

    -- 普通闪避必须有剩余闪避能量；长按闪避由独立技能判断，不受此条件影响。
    if self._proxy:GetNpcAttribValue(self._uuid, self._dodgeEnergyAttrib) <= 0 then
        return false
    end

    -- 第二步：必须有摇杆输入
    if not self:IsStickStateMatched() then
        return false
    end

    -- 第三步：必须在地面，或处于指定普攻4/5或白球2来源动作的空中阶段
    if not self:IsGroundOrAirInterruptSourceMatched() then
        return false
    end

    -- 第四步：闪避打断闪避时检查14号时间轴
    if not self:IsDodgeInterruptTimingMatched() then
        return false
    end

    -- 第五步：以上条件都满足时，允许释放
    return true
end

return XSkill_1055011
