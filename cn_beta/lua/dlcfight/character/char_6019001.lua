local Base = require("Common/XFightBase")
local ECharState = CS.StatusSyncFight.ECharState

---可操作队友附加脚本：业务归属取Controller，接管时点由角色策略选择。
local XCommanderAiTeammate = XDlcScriptManager.RegCharScript(6019001, "XCommanderAiTeammate", Base)

function XCommanderAiTeammate:ScriptInit(isGainControl)
    self._controlState = nil
    self._waiting = false
    self._resumePending = false
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillCastTimeEndBefore, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillEndBefore, self._uuid)
    self:RefreshControlState()
end

---换入打断前由关卡调用；旧技能通知即使同步到达也不能重新激活AI。
function XCommanderAiTeammate:PrepareManualControl()
    self._waiting = false
    self._resumePending = false
    self._controlState = ECharState.Control
end

function XCommanderAiTeammate:RefreshControlState()
    local state = self._proxy:GetNpcCharState(self._uuid)
    if state == self._controlState then return end
    self._controlState = state
    self._waiting = false
    self._resumePending = false
    if state ~= ECharState.Stay then return end
    local hasAction, skillId, releaseId, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    self._skillId, self._releaseId = skillId, releaseId
    self._actionId, self._castId = actionId, castId
    self._waiting = hasAction
    self._resumePending = not hasAction
end

function XCommanderAiTeammate:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.SwitchChar then
        self:RefreshControlState()
    else
        Base.HandleEvent(self, eventType, eventArgs)
    end
end

---角色可返回CastTimeEnd选择后摇前接管；默认等整次技能完成。
function XCommanderAiTeammate:GetHandoffPoint()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    local role = self._proxy:GetActorScriptObject(EScriptType.Npc, self._uuid, template.ScriptId)
    return role and role.GetCommanderAiHandoffPoint and role:GetCommanderAiHandoffPoint(self._skillId) or "SkillEnd"
end

function XCommanderAiTeammate:AcceptSkillBoundary(args, point)
    if not self._waiting or self._proxy:GetNpcCharState(self._uuid) ~= ECharState.Stay then return end
    if args.SkillId ~= self._skillId or args.SkillReleaseId ~= self._releaseId then return end
    if point ~= "SkillEnd" and self:GetHandoffPoint() ~= point then return end
    -- 回调只记录意图，下一安全更新点才允许新的AI决策。
    self._waiting = false
    self._resumePending = true
end

function XCommanderAiTeammate:OnSkillCastTimeEndBefore(npcUUID, skillId, args)
    self:AcceptSkillBoundary(args, "CastTimeEnd")
end

function XCommanderAiTeammate:OnSkillEndBefore(npcUUID, skillId, args)
    self:AcceptSkillBoundary(args, "SkillEnd")
end

function XCommanderAiTeammate:Update(dt)
    self:RefreshControlState()
    if self._controlState ~= ECharState.Stay then return end
    if self._waiting then
        local finished
        if self._skillId ~= 0 and self._releaseId > 0 then
            -- 续段间隙没有Action时继续等待同一次释放，不能提前交给AI。
            finished = not self._proxy:IsNpcSkillReleaseActive(self._uuid, self._skillId, self._releaseId)
        else
            -- 裸Action及无法恢复释放代次的快照，沿用动作身份判断。
            local hasAction, skillId, releaseId, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
            finished = not hasAction or skillId ~= self._skillId or releaseId ~= self._releaseId or
                actionId ~= self._actionId or castId ~= self._castId
        end
        if finished then
            self._waiting = false
            self._resumePending = true
        end
    end
    if self._resumePending then
        self._resumePending = false
        -- 仅撤销本脚本等待，策划树继续自行判断；不覆盖其他系统的暂停来源。
    end
end

---供策划树/Lua任务消费的等待结果，不控制整棵树的暂停计数。
function XCommanderAiTeammate:CanStartAiAction()
    return self._proxy:GetNpcCharState(self._uuid) == ECharState.Stay and
        not self._waiting and not self._resumePending
end

function XCommanderAiTeammate:Terminate()
    self._waiting = false
    self._resumePending = false
    Base.Terminate(self)
end

return XCommanderAiTeammate