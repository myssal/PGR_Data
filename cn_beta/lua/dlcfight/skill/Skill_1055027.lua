local Base = require("Skill/Common/XSkillBase")

---@class XSkill_1055027 : XSkillBase
local XSkill_1055027 = XDlcScriptManager.RegSkillScript(1055027, "XSkill_1055027", Base)

function XSkill_1055027:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._baseTimingId = 0
    self._temporarilyDisabled = false
    -- 只能在空中释放，1 表示空中
    self._airOnlyState = 1
    self._airStateValue = 1
    -- 技能中派生下落攻击时，必须处于 11 号时间轴窗口
    self._requiredActionTimingType = 11
end

function XSkill_1055027:IsAirStateMatched()
    if self._airOnlyState == self._airStateValue then
        return self._proxy:CheckNpcOnAir(self._uuid)
    end

    return false
end

function XSkill_1055027:IsSkillStateMatched()
    return self._proxy:CheckNpcFullActionState(self._uuid, ENpcAction.Skill)
end

function XSkill_1055027:IsActionTimingMatched()
    return self._proxy:CheckActionTiming(self._uuid, self._requiredActionTimingType)
end

function XSkill_1055027:CheckCastCondition(actionId)
    -- 下落攻击临时开关：设为 true 时禁用；false 时走原空中释放条件。
    if self._temporarilyDisabled then
        return false
    end

    -- 第一步：先继承 Base 的通用释放检查
    if not Base.CheckCastCondition(self, actionId, self._baseTimingId) then
        -- print("Skill_1055027 CheckCastCondition: Base.CheckCastCondition(actionId, 0) 未通过")
        return false
    end

    -- 第二步：如果当前已经处于技能状态，必须同时满足空中状态和 11 号时间轴窗口。
    if self:IsSkillStateMatched() then
        return self:IsAirStateMatched() and self:IsActionTimingMatched()
    end

    -- 第三步：非技能状态下保持原空中释放条件。
    return self:IsAirStateMatched()
end

return XSkill_1055027
