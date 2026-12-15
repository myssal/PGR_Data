local Base = require("Skill/Common/XSkillBase")
local EGameplayTag = require("Enum/XGameplayTag")

---@class XSkillPoiseBreakStart : XSkillBase
local XSkillPoiseBreakStart = XDlcScriptManager.RegSkillScript(10, "XSkillPoiseBreakStart", Base)

function XSkillPoiseBreakStart:Init()
    Base.Init(self)
    -- 一次只释放ActionList1中的第一个动作，不使用通用基类的逐动作释放流程。
    self._startActionId = self.Template.ActionList1[1]
    -- 预检选出的目标仅保留到执行；执行前仍要确认它可用。
    self._readyTargetId = 0
    local template = self._proxy:GetSkillTemplate()
    local normal, directEnd = false, false
    for i = 0, template.Tags.Count - 1 do
        normal = normal or template.Tags[i] == EGameplayTag.Skill_Haru2_Type_PoiseBreakBoost
        directEnd = directEnd or template.Tags[i] == EGameplayTag.Skill_Haru2_Type_PoiseBreakBoostEnd
    end
    self._startConfigValid = self._startActionId ~= nil and #self.Template.ActionList1 == 1 and (normal or directEnd)
    if not self._startConfigValid or (normal and directEnd) then
        XLog.Error("破韧启动技能需配置一个启动动作和一种破韧启动TAG，技能ID:" .. self.SkillId)
    end
end

---沿用基类的有摇杆/无摇杆索敌配置；0由角色当前索敌模式处理。
function XSkillPoiseBreakStart:GetStartSearchConfigId()
    if self._proxy:GetMoveNormalizedDist() > 1e-10 then
        return self.Template.SearchConfigId or 0
    end
    return self.Template.IsotropicSearchConfigId or 0
end

---由输入流程预检，选择同时满足组条件、动作条件和索敌范围的目标。
function XSkillPoiseBreakStart:IsReady()
    self._readyTargetId = 0
    if not self._startConfigValid or not self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId) then
        return false
    end
    local targetId = self._proxy:FindPoiseBreakStartTarget(self._startActionId, self:GetStartSearchConfigId())
    if targetId == 0 or not self:CheckCastCondition(self._startActionId, 0, targetId) then
        return false
    end
    self._readyTargetId = targetId
    return true
end

---确认目标后走原指定目标释放接口，成功启动通知仍由动作生命周期触发。
function XSkillPoiseBreakStart:Exec()
    local targetId = self._readyTargetId
    self._readyTargetId = 0
    if not self._startConfigValid then return end
    local actionId = self._startActionId
    local configId = self:GetStartSearchConfigId()
    -- 预检结果仅用于本次执行；只复核这一个目标，失效时才重新寻找。
    if targetId == 0 or not self._proxy:CheckPoiseBreakStartTarget(actionId, targetId, configId) then
        targetId = self._proxy:FindPoiseBreakStartTarget(actionId, configId)
    end
    if targetId == 0 or not self:CheckCastCondition(actionId, 0, targetId) then return end
    local action = self._proxy:GetSkillActionTemplate(actionId)
    self._proxy:CastSkillActionToSearchTargetNotCheck(self._uuid, actionId, targetId, action.StartTime, action.EndTime)
end

function XSkillPoiseBreakStart:OnInputDisable()
    self._readyTargetId = 0
    Base.OnInputDisable(self)
end

return XSkillPoiseBreakStart