local Base = require("Skill/Common/XSkillBase")

---@class XSkill_7013802 : XSkillBase
local XSkill_7013802 = XDlcScriptManager.RegSkillScript(7013802, "XSkill_7013802", Base)

function XSkill_7013802:GetCommanderLevel()
    if self._proxy:GetCurrentLevelId() ~= 70102 then return nil end
    return self._proxy:GetLevelScriptObject(EScriptType.LevelPresent, 70102)
end

function XSkill_7013802:IsReady()
    local level = self:GetCommanderLevel()
    if level and level:IsChaosLevelSkillManaged() then return false end
    return Base.IsReady(self)
end

function XSkill_7013802:OnInputEvent(eventArgs)
    local level = self:GetCommanderLevel()
    if level and level:IsChaosLevelSkillManaged() then
        self.MainInputCache = nil
        return
    end
    return Base.OnInputEvent(self, eventArgs)
end

function XSkill_7013802:Exec()
    local level = self:GetCommanderLevel()
    if not level or not level:IsChaosLevelSkillManaged() then return Base.Exec(self) end
    self.MainInputCache = nil
    local context = level:GetChaosLevelSkillDispatch(self._uuid)
    if not context or context.Accepted or not self._proxy:CheckNpc(context.TargetUUID) or
        self._proxy:IsNpcDead(context.TargetUUID) or not self._proxy:CheckCanCastSkill(self._uuid) then return end
    local actionId = self.Template.ActionList1[1]
    if not actionId then return end
    local npc = self._proxy.Level and self._proxy.Level:GetActor(self._uuid)
    local target = self._proxy.Level and self._proxy.Level:GetActor(context.TargetUUID)
    local runtimeAction = npc and npc.SkillActionComponent and npc.SkillActionComponent:GetSkillAction(actionId)
    if not runtimeAction or not target or not runtimeAction:CheckCondition(target) then return end
    local action = self._proxy:GetSkillActionTemplate(actionId)
    if not action then return end
    -- 从 Skill 上下文放完整动作，保留 SubscribeSkill；不重新索敌覆盖固定沧龙。
    context.Accepted = self._proxy:CastSkillActionToNpcNotCheck(self._uuid, actionId,
        context.TargetUUID, action.StartTime, action.EndTime)
end

---@param actionId number
---@return boolean
function XSkill_7013802:CheckCastCondition(actionId)
    local level = self:GetCommanderLevel()
    if level and level:IsChaosLevelSkillManaged() then return false end
    if not self.InputActive or not self._proxy:CheckActorExist(self._uuid) then
        return false
    end
    if not self:CanRunPlayerInput() or not self:CheckInputValid(actionId) then
        return false
    end
    if not self._proxy:CheckNpcActionCondition(self._uuid, actionId) then
        return false
    end

    -- 只跳过当前动作的打断优先级/时间窗检查，保留死亡、禁施法、受击和空中限制。
    -- 继承基类 IsReady/Exec：先通过自己的输出轨，再沿用动作释放与旧动作退出流程。
    return self._proxy:CheckCanCastSkill(self._uuid)
end

return XSkill_7013802
