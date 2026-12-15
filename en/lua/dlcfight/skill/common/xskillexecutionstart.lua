--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Skill/Common/XSkillBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XSkillExecutionStart : XSkillBase
---@field _startActionId integer 启动动作；配置无效时为0。
---@field _readyTargetId integer 预检选中的索敌目标UID。
---@field _startConfigValid boolean 是否为单动作、直结束处决配置。
local XSkillExecutionStart = XDlcScriptManager.RegSkillScript(11, "XSkillExecutionStart", Base)

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XSkillExecutionStart:Init()
    Base.Init(self)
    -- 一次只释放ActionList1中的第一个动作，不使用通用基类的逐动作释放流程。
    self._startActionId = self.Template.ActionList1[1] or 0
    -- 预检选出的目标仅保留到执行；执行前仍要确认它可用。
    self._readyTargetId = 0
    local template = self._proxy:GetSkillTemplate()
    local normal, directEnd = false, false
    for i = 0, template.Tags.Count - 1 do
        normal = normal or template.Tags[i] == EGameplayTag.Skill_Haru2_Type_PoiseBreakBoost
        directEnd = directEnd or template.Tags[i] == EGameplayTag.Skill_Haru2_Type_PoiseBreakBoostEnd
    end
    self._startConfigValid = self._startActionId ~= 0 and #self.Template.ActionList1 == 1 and directEnd and not normal
    if not self._startConfigValid then
        XLog.Error("处决启动技能需配置一个动作及PoiseBreakBoostEnd TAG，不能同时配置PoiseBreakBoost TAG，技能ID:", self.SkillId)
    end
end

--------------------------------------------------------------------ILuaFightSkillScript--------------------------------------------------------------------
---@return boolean
function XSkillExecutionStart:IsReady()
    self._readyTargetId = 0
    if not self._startConfigValid or not self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId) then
        return false
    end
    self._readyTargetId = self:FindExecutionTarget(0)
    return self._readyTargetId ~= 0
end

---执行前重新检查预检目标和索敌范围；实际目标由关卡监听动作提交事件记录。
function XSkillExecutionStart:Exec()
    local readyTargetId = self._readyTargetId
    self._readyTargetId = 0
    -- C#进入Exec前已将本技能放入输出轨；这里再检查轨道资格会触发同帧重复启动限制。
    if not self._startConfigValid then
        return
    end
    local targetId = self:FindExecutionTarget(readyTargetId)
    if targetId == 0 then
        return
    end
    local actionId = self._startActionId
    local action = self._proxy:GetSkillActionTemplate(actionId)
    local castSuccess = self._proxy:CastSkillActionToSearchTargetNotCheck(self._uuid, actionId, targetId, action.StartTime, action.EndTime)
    if not castSuccess then
        XLog.Error("处决动作释放失败，角色UUID:", self._uuid, "技能ID:", self.SkillId, "动作ID:", actionId, "索敌目标UID:", targetId)
    end
end

function XSkillExecutionStart:OnInputDisable()
    self._readyTargetId = 0
    Base.OnInputDisable(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---沿用角色当前索敌模式及技能的有摇杆、无摇杆配置。
---@return integer
function XSkillExecutionStart:GetStartSearchConfigId()
    if self._proxy:GetMoveNormalizedDist() > 1e-10 then
        return self.Template.SearchConfigId or 0
    end
    return self.Template.IsotropicSearchConfigId or 0
end

---通过专用破韧接口查询处决目标；指挥官资格由C#按实际技能TAG判定。
---@param preferredTargetId integer 执行时优先复核预检目标；0表示重新查询。
---@return integer
function XSkillExecutionStart:FindExecutionTarget(preferredTargetId)
    local actionId = self._startActionId
    local configId = self:GetStartSearchConfigId()
    local targetId = preferredTargetId
    -- 释放前仅复核预检目标；无目标或目标失效时重新查询。
    if targetId == 0 or not self._proxy:CheckPoiseBreakStartTarget(actionId, targetId, configId) then
        targetId = self._proxy:FindPoiseBreakStartTarget(actionId, configId)
    end
    if targetId == 0 or not self:CheckCastCondition(actionId, 0, targetId) then
        return 0
    end
    return targetId
end

return XSkillExecutionStart
