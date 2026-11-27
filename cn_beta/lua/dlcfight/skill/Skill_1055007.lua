local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055007 : XSkillBase
local XSkill_1055007 = XDlcScriptManager.RegSkillScript(1055007, "XSkill_1055007", Base)

function XSkill_1055007:ScriptInit(isGainControl)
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
    self._timing14InterruptSourceActionIds = {
        [1055008] = true,
    }
    self._timing11InterruptSourceActionIds = {
        [1055011] = true,
        [1055012] = true,
    }
    self._skillChainActionTimingType = 14
    self._dodgeInterruptActionTimingType = 11
end

-- 1技能保持地面释放；空中仅允许从配置的普攻4/5来源动作切入。
function XSkill_1055007:IsGroundOrAirInterruptSourceMatched()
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

function XSkill_1055007:IsActionTimingMatched(actionTimingType)
    return self._proxy:CheckActionTiming(self._uuid, actionTimingType)
end

-- 1技能从2技能切入检查 timing14，从前后闪切入检查 timing11。
function XSkill_1055007:IsInterruptSourceTimingMatched()
    for sourceActionId, _ in pairs(self._timing14InterruptSourceActionIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
            return self:IsActionTimingMatched(self._skillChainActionTimingType)
        end
    end

    for sourceActionId, _ in pairs(self._timing11InterruptSourceActionIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then
            return self:IsActionTimingMatched(self._dodgeInterruptActionTimingType)
        end
    end

    return true
end

function XSkill_1055007:CheckCastCondition(actionId)
    -- 第一步：先继承 Base 的通用释放检查
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055007 CheckCastCondition: Base.CheckCastCondition(actionId, 0) 未通过")
        return false
    end

    -- 第二步：必须在地面，或处于指定普攻4/5来源动作的空中阶段
    if not self:IsGroundOrAirInterruptSourceMatched() then
        return false
    end

    -- 第三步：从2技能切入检查14号时间轴，从前后闪切入检查11号时间轴
    if not self:IsInterruptSourceTimingMatched() then
        return false
    end

    -- 第四步：以上条件都满足时，允许释放
    return true
end

return XSkill_1055007
