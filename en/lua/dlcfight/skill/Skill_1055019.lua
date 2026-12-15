local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055019 : XSkillBase
local XSkill_1055019 = XDlcScriptManager.RegSkillScript(1055019, "XSkill_1055019", Base)

function XSkill_1055019:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    -- 当前必须正在释放 whiteCombo4 的第 3 段
    self._whiteCombo4SkillIds = { 1055016, 1055017, 1055018, 1055019 }
    self._requiredWhiteComboIndex = 3
    -- 只能在地面释放
    -- 检查当前动作里的技能时间类型 = 14
    self._requiredActionTimingType = 14
    -- 属性 48 的当前值必须大于等于 25
    self._attribType48 = 48
    self._requiredEnergy = 25
end

function XSkill_1055019:IsCurrentActionMatched()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._whiteCombo4SkillIds[self._requiredWhiteComboIndex])
end

function XSkill_1055019:IsGroundStateMatched()
    return not self._proxy:CheckNpcOnAir(self._uuid)
end

function XSkill_1055019:IsActionTimingMatched()
    return self._proxy:CheckActionTiming(self._uuid, self._requiredActionTimingType)
end

function XSkill_1055019:IsAttribMatched()
    -- 白球4释放前检查本段25点属性48能量消耗是否充足。
    local value = self._proxy:GetNpcAttribValue(self._uuid, self._attribType48) or 0
    return value >= self._requiredEnergy
end

function XSkill_1055019:CheckCastCondition(actionId)
    -- 第一步：先继承 Base 的通用释放检查
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055019 CheckCastCondition: Base.CheckCastCondition(actionId, 0) 未通过")
        return false
    end

    -- 第二步：当前动作必须是 1055018
    if not self:IsCurrentActionMatched() then
        return false
    end

    -- 第三步：必须在地面
    if not self:IsGroundStateMatched() then
        return false
    end

    -- 第四步：当前动作必须处在技能时间类型 14 内
    if not self:IsActionTimingMatched() then
        return false
    end

    -- 第五步：属性 48 的当前值必须大于等于 25
    if not self:IsAttribMatched() then
        return false
    end

    -- 第六步：以上条件都满足时，允许释放
    return true
end

return XSkill_1055019
