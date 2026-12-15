--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Skill/Common/XSkillBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XSkill_105437 : XSkillBase
local XSkill_105437 = XDlcScriptManager.RegSkillScript(105437, "XSkill_105437", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
-- 剑舞普攻专用登龙入口；三技能仍使用原技能，不受零戒律值限制。
---@param actionId number 动作ID
---@param timingId number|nil 打断时机
---@param searchTargetId number|nil 明确指定的检查目标
---@return boolean 是否允许释放
function XSkill_105437:CheckCastCondition(actionId, timingId, searchTargetId)
    if self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1) > 0 then
        return false
    end
    return Base.CheckCastCondition(self, actionId, timingId, searchTargetId)
end

return XSkill_105437