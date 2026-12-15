--v11
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Skill/Common/XSkillBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XSkillExecutionStart : XSkillBase
---@field _startActionId integer 原始启动动作；配置无效时为0。
---@field _readyTargetId integer 预检选中的索敌目标UID。
---@field _startConfigValid boolean 是否为单动作、直结束处决配置。
---@field _executionActive boolean 当前是否持有普通刀表现会话。
---@field _executionChangingAction boolean 正在内部换段；旧动作退出不结束会话。
---@field _executionCharacter XCharSir|false 提供更新入口的指挥官实例。
---@field _executionRuntimeSkill StatusSyncFight.XSkill|false 正式Skill111实例。
---@field _executionSkillCastId integer 本次正式技能批次。
---@field _executionTargetId integer 本次冻结的索敌部位UID。
---@field _executionTargetNpcUUID integer 本次冻结的怪物实体UUID。
---@field _executionActionId integer 当前表现动作ID。
---@field _executionActionCastId integer 当前表现动作批次。
---@field _executionStageTime number 当前阶段已运行秒数。
---@field _executionTotalTime number 整条表现已运行秒数。
---@field _executionHeadPartId integer 空中表现头部部位；0使用原索敌点。
---@field _executionHeadOffsetY number 头部上方偏移。
---@field _executionJumpStartX number 起跳开始坐标X。
---@field _executionJumpStartY number 起跳开始坐标Y。
---@field _executionJumpStartZ number 起跳开始坐标Z。
---@field _executionMove table<string, number> MoveNpc同步传值使用的复用Vector3。
local XSkillExecutionStart = XDlcScriptManager.RegSkillScript(11, "XSkillExecutionStart", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local min = math.min
local max = math.max

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local NORMAL_KNIFE_SKILL_ID = 7000111
local QUICK_KNIFE_ACTION_ID = 7000150
local AIR_APPROACH_ACTION_ID = 7000151
local AIR_JUMP_ACTION_ID = 7000152
local AIR_PRESS_ACTION_ID = 7000153
local AIR_FALL_ACTION_ID = 7000154
local AIR_LAND_ACTION_ID = 7000155
local AIR_FINISH_ACTION_ID = 7000156
local EXECUTION_TIMEOUT = 8
local FALL_TIMEOUT = 3
local JUMP_START_TIME = 0.2
local JUMP_END_TIME = 0.5
local HEAD_POSITION_TOLERANCE_SQUARED = 4

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XSkillExecutionStart:Init()
    Base.Init(self)
    self._startActionId = self.Template.ActionList1[1] or 0
    self._readyTargetId = 0
    self._executionMove = { x = 0, y = 0, z = 0 }
    self._executionActive = false
    self._executionChangingAction = false
    self._executionCharacter = false
    self._executionRuntimeSkill = false
    self._executionSkillCastId = 0
    self._executionTargetId = 0
    self._executionTargetNpcUUID = 0
    self._executionActionId = 0
    self._executionActionCastId = 0
    self._executionStageTime = 0
    self._executionTotalTime = 0
    self._executionHeadPartId = 0
    self._executionHeadOffsetY = 1
    self._executionJumpStartX = 0
    self._executionJumpStartY = 0
    self._executionJumpStartZ = 0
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
    if self.SkillId == NORMAL_KNIFE_SKILL_ID then
        self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
        self._proxy:RegisterEventByTarget(EWorldEvent.NpcExitAction, self._uuid)
    end
end

---@param eventType integer
---@param eventArgs userdata
function XSkillExecutionStart:HandleEvent(eventType, eventArgs)
    if self._executionActive then
        if eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent then
            if eventArgs.LauncherUUID == self._uuid and eventArgs.SkillId == self.SkillId
                and eventArgs.SkillActionId == self._executionActionId and eventArgs.SkillActionCastId == self._executionActionCastId then
                self:OnExecutionFrame(eventArgs.EventName)
            end
            return
        elseif eventType == EWorldEvent.NpcExitAction and eventArgs.LauncherId == self._uuid
            and eventArgs.SkillActionId == self._executionActionId and not self._executionChangingAction then
            self:FinishExecution(false)
        end
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

function XSkillExecutionStart:CancelControl()
    self:FinishExecution(false)
    Base.CancelControl(self)
end

function XSkillExecutionStart:Terminate()
    self:FinishExecution(false)
    Base.Terminate(self)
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

---全部进入判定仍使用原动作；仅正式执行时读取怪物并选择一次表现。
---@return boolean
function XSkillExecutionStart:Exec()
    local readyTargetId = self._readyTargetId
    self._readyTargetId = 0
    self:FinishExecution(false)
    local npc = self._proxy.Level:GetActor(self._uuid)
    local exists, runtimeSkill = npc.SkillComponentNew:TryGetSkill(self.SkillId)
    local skillCastId = self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId)
    if not self._startConfigValid then
        if exists then
            self:ReleaseExecutionOutput(runtimeSkill, skillCastId)
        end
        return false
    end
    local targetId = self:FindExecutionTarget(readyTargetId)
    if targetId == 0 then
        if exists then
            self:ReleaseExecutionOutput(runtimeSkill, skillCastId)
        end
        return false
    end
    local actionId = self._startActionId
    if self.SkillId == NORMAL_KNIFE_SKILL_ID and exists then
        local characterTemplate = self._proxy:GetNpcTemplate(self._uuid)
        local character = self._proxy:GetActorScriptObject(EScriptType.Npc, self._uuid, characterTemplate.ScriptId)
        if character and character.CanUseMonsterKnifeExecutionPresentation and character:CanUseMonsterKnifeExecutionPresentation() then
            local targetNpcUUID = self:GetExecutionTargetNpcUUID(targetId)
            local monster = self:GetExecutionMonsterScript(targetNpcUUID)
            if monster and monster.SelectKnifeExecutionAction then
                actionId = monster:SelectKnifeExecutionAction(self._proxy, targetNpcUUID)
            end
            if actionId ~= self._startActionId and self:CheckExecutionActionsLoaded(npc, actionId) then
                self._executionActive = true
                self._executionCharacter = character
                self._executionRuntimeSkill = runtimeSkill
                self._executionSkillCastId = skillCastId
                self._executionTargetId = targetId
                self._executionTargetNpcUUID = targetNpcUUID
                self._executionTotalTime = 0
                self._executionHeadPartId = 0
                self._executionHeadOffsetY = 1
                if monster and monster.GetKnifeExecutionAirAnchor then
                    self._executionHeadPartId, self._executionHeadOffsetY = monster:GetKnifeExecutionAirAnchor()
                end
                character:StartKnifeExecutionPresentation(self, skillCastId)
                return self:CastExecutionStage(actionId)
            end
            actionId = self._startActionId
        end
    end
    local action = self._proxy:GetSkillActionTemplate(actionId)
    local castSuccess = self._proxy:CastSkillActionToSearchTargetNotCheck(self._uuid, actionId, targetId, action.StartTime, action.EndTime)
    if not castSuccess then
        XLog.Error("处决动作释放失败，角色UUID:", self._uuid, "技能ID:", self.SkillId, "动作ID:", actionId, "索敌目标UID:", targetId)
        if exists then
            self:ReleaseExecutionOutput(runtimeSkill, skillCastId)
        end
    end
    return castSuccess
end

function XSkillExecutionStart:OnInputDisable()
    self._readyTargetId = 0
    Base.OnInputDisable(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return integer
function XSkillExecutionStart:GetStartSearchConfigId()
    if self._proxy:GetMoveNormalizedDist() > 1e-10 then
        return self.Template.SearchConfigId or 0
    end
    return self.Template.IsotropicSearchConfigId or 0
end

---@param preferredTargetId integer
---@return integer
function XSkillExecutionStart:FindExecutionTarget(preferredTargetId)
    local actionId = self._startActionId
    local configId = self:GetStartSearchConfigId()
    local targetId = preferredTargetId
    if targetId == 0 or not self._proxy:CheckPoiseBreakStartTarget(actionId, targetId, configId) then
        targetId = self._proxy:FindPoiseBreakStartTarget(actionId, configId)
    end
    if targetId == 0 then
        return 0
    end
    if not self:CheckCastCondition(actionId, 0, targetId) then
        return 0
    end
    return targetId
end

---搜索目标是池内克隆，只提取实体UUID后立即释放，不跨帧保存对象。
---@param targetId integer
---@return integer
function XSkillExecutionStart:GetExecutionTargetNpcUUID(targetId)
    local npc = self._proxy.Level:GetActor(self._uuid)
    local found, target = npc.Fight.SearchTargetManager:TryGetSearchTargetById(self._proxy:GetCurrentLevelId(), targetId)
    if not found or not target then
        return 0
    end
    local targetNpcUUID = target.IsValid and target.BelongingUUID or 0
    target:Dispose()
    return targetNpcUUID
end

---@param targetNpcUUID integer
---@return XHaru20MonsterBase|false
function XSkillExecutionStart:GetExecutionMonsterScript(targetNpcUUID)
    if targetNpcUUID == 0 then
        return false
    end
    local template = self._proxy:GetNpcTemplate(targetNpcUUID)
    if not template or template.ScriptId == 0 then
        return false
    end
    return self._proxy:GetActorScriptObject(EScriptType.Npc, targetNpcUUID, template.ScriptId) or false
end

---编辑源未导出或预加载未同步时，起手前回退原普通刀，避免半途缺动作。
---@param npc StatusSyncFight.XNpc
---@param actionId integer
---@return boolean
function XSkillExecutionStart:CheckExecutionActionsLoaded(npc, actionId)
    local firstId = actionId
    local lastId = actionId == AIR_APPROACH_ACTION_ID and AIR_FINISH_ACTION_ID or actionId
    for id = firstId, lastId do
        if not self._proxy:GetSkillActionTemplate(id) or not npc.SkillActionComponent:GetSkillAction(id) then
            XLog.Error("普通刀表现配置或预加载缺失，回退7000111，角色UUID:", self._uuid, "动作ID:", id)
            return false
        end
    end
    return true
end

---过渡发生在原动作主体结束前；内部Abort仅清动作资源，保留正式Skill批次。
---@param actionId integer
---@return boolean
function XSkillExecutionStart:CastExecutionStage(actionId)
    if not self._executionActive then
        return false
    end
    if self:GetExecutionTargetNpcUUID(self._executionTargetId) ~= self._executionTargetNpcUUID
        or self._proxy:IsNpcDead(self._executionTargetNpcUUID) then
        self:FinishExecution(false)
        return false
    end
    local action = self._proxy:GetSkillActionTemplate(actionId)
    self._executionChangingAction = true
    self._executionActionId = actionId
    self._executionActionCastId = 0
    self._executionStageTime = 0
    if actionId == AIR_JUMP_ACTION_ID or actionId == AIR_PRESS_ACTION_ID then
        self._proxy:SetNpcGravity(self._uuid, 0, 0)
    else
        self._proxy:SetNpcGravity(self._uuid, -50, -15)
    end
    if actionId == AIR_JUMP_ACTION_ID then
        local position = self._proxy:GetNpcPosition(self._uuid)
        self._executionJumpStartX = position.x
        self._executionJumpStartY = position.y
        self._executionJumpStartZ = position.z
    end
    local success = self._proxy:CastSkillActionToSearchTargetNotCheck(self._uuid, actionId, self._executionTargetId, action.StartTime, action.EndTime)
    self._executionChangingAction = false
    if not success then
        XLog.Error("普通刀表现续段失败，角色UUID:", self._uuid, "动作ID:", actionId, "目标UID:", self._executionTargetId)
        self:FinishExecution(false)
        return false
    end
    if self._executionActive then
        self._executionActionCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    end
    return success
end

---@param eventName string
function XSkillExecutionStart:OnExecutionFrame(eventName)
    local actionId = self._executionActionId
    if actionId == AIR_APPROACH_ACTION_ID and eventName == "KnifeExecutionJump" then
        self:CastExecutionStage(AIR_JUMP_ACTION_ID)
    elseif actionId == AIR_JUMP_ACTION_ID and eventName == "KnifeExecutionPress" then
        self:MoveExecutionToHead(1)
        local x, y, z = self:GetExecutionHeadPosition()
        local position = self._proxy:GetNpcPosition(self._uuid)
        local dx, dy, dz = x - position.x, y - position.y, z - position.z
        if dx * dx + dy * dy + dz * dz > HEAD_POSITION_TOLERANCE_SQUARED then
            XLog.Error("普通刀空中处决无法到达头部位置，中止并解锁，角色UUID:", self._uuid, "怪物UUID:", self._executionTargetNpcUUID)
            self:FinishExecution(false)
            return
        end
        self:CastExecutionStage(AIR_PRESS_ACTION_ID)
    elseif actionId == AIR_PRESS_ACTION_ID and eventName == "KnifeExecutionFall" then
        self:CastExecutionStage(AIR_FALL_ACTION_ID)
    elseif actionId == AIR_LAND_ACTION_ID and eventName == "KnifeExecutionFinish" then
        self:CastExecutionStage(AIR_FINISH_ACTION_ID)
    elseif (actionId == QUICK_KNIFE_ACTION_ID or actionId == AIR_FINISH_ACTION_ID) and eventName == "KnifeExecutionEnd" then
        self:FinishExecution(true)
    end
end

---头部位置按冻结实体读取，原索敌点仅作为无专用头部部位时的默认锚点。
---@return number, number, number
function XSkillExecutionStart:GetExecutionHeadPosition()
    if self._executionHeadPartId ~= 0 then
        local position = self._proxy:GetNpcPartBonePosition(self._executionTargetNpcUUID, self._executionHeadPartId)
        return position.x, position.y + self._executionHeadOffsetY, position.z
    end
    local position = self._proxy:GetSearchTargetPosition(self._executionTargetId)
    return position.x, position.y + self._executionHeadOffsetY, position.z
end

---在踏步动画上升窗口补齐头部位置；MoveNpc经角色控制器处理场景阻挡，续段RPC同步位置。
---@param progress number 0到1的升空进度。
function XSkillExecutionStart:MoveExecutionToHead(progress)
    local x, y, z = self:GetExecutionHeadPosition()
    local position = self._proxy:GetNpcPosition(self._uuid)
    local move = self._executionMove
    move.x = self._executionJumpStartX + (x - self._executionJumpStartX) * progress - position.x
    move.y = self._executionJumpStartY + (y - self._executionJumpStartY) * progress - position.y
    move.z = self._executionJumpStartZ + (z - self._executionJumpStartZ) * progress - position.z
    self._proxy:MoveNpc(self._uuid, move)
end

---由角色Update驱动；技能代理自身没有自动Update或定时器调度。
---@param dt number
function XSkillExecutionStart:UpdateExecution(dt)
    if not self._executionActive or self._executionChangingAction then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(self._uuid) then
        self:FinishExecution(false)
        return
    end
    local found, skillId, skillCastId, actionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not found or skillId ~= self.SkillId or skillCastId ~= self._executionSkillCastId
        or actionId ~= self._executionActionId or actionCastId ~= self._executionActionCastId then
        self:FinishExecution(false)
        return
    end
    local hasTime, elapsedTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not hasTime then
        self:FinishExecution(false)
        return
    end
    local actionDelta = max(0, elapsedTime - self._executionStageTime)
    self._executionStageTime = elapsedTime
    self._executionTotalTime = self._executionTotalTime + actionDelta
    if self._executionTotalTime > EXECUTION_TIMEOUT then
        XLog.Error("普通刀表现超时，中止并解锁，角色UUID:", self._uuid, "动作ID:", actionId)
        self:FinishExecution(false)
        return
    end
    if actionId ~= QUICK_KNIFE_ACTION_ID and actionId ~= AIR_FINISH_ACTION_ID then
        if not self._proxy:CheckNpc(self._executionTargetNpcUUID) or self._proxy:IsNpcDead(self._executionTargetNpcUUID) then
            self:FinishExecution(false)
            return
        end
    end
    -- 动作时缓或顿帧时不推进位置、落地衔接及保护计时。
    if actionDelta <= 0 then
        return
    end
    if actionId == AIR_JUMP_ACTION_ID and self._executionStageTime >= JUMP_START_TIME then
        local progress = min(1, max(0, (self._executionStageTime - JUMP_START_TIME) / (JUMP_END_TIME - JUMP_START_TIME)))
        self:MoveExecutionToHead(progress)
    elseif actionId == AIR_FALL_ACTION_ID then
        if not self._proxy:CheckNpcOnAir(self._uuid) then
            self:CastExecutionStage(AIR_LAND_ACTION_ID)
        elseif self._executionStageTime > FALL_TIMEOUT then
            XLog.Error("普通刀空中处决下落超时，中止并解锁，角色UUID:", self._uuid)
            self:FinishExecution(false)
        end
    end
end

---正常结算只撤下会话，保留最终动画和原后摇；真正中断才释放本次正式输出。
---@param completed boolean
function XSkillExecutionStart:FinishExecution(completed)
    if not self._executionActive then
        return
    end
    local character = self._executionCharacter
    local runtimeSkill = self._executionRuntimeSkill
    local skillCastId = self._executionSkillCastId
    local actionId = self._executionActionId
    local actionCastId = self._executionActionCastId
    self._executionActive = false
    self._executionChangingAction = false
    self._executionCharacter = false
    self._executionRuntimeSkill = false
    self._executionSkillCastId = 0
    self._executionTargetId = 0
    self._executionTargetNpcUUID = 0
    self._executionActionId = 0
    self._executionActionCastId = 0
    self._executionStageTime = 0
    self._executionTotalTime = 0
    if character then
        character:StopKnifeExecutionPresentation(self, skillCastId)
    end
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:SetNpcGravity(self._uuid, -50, -15)
        if not completed and self._proxy:CheckNpcCurrentAction(self._uuid, actionId)
            and self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) == actionCastId
            and self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId) == skillCastId then
            self._proxy:AbortAction(self._uuid, true)
        end
    end
    if not completed then
        self:ReleaseExecutionOutput(runtimeSkill, skillCastId)
    end
end

---@param runtimeSkill StatusSyncFight.XSkill|false
---@param skillCastId integer
function XSkillExecutionStart:ReleaseExecutionOutput(runtimeSkill, skillCastId)
    if not runtimeSkill or skillCastId <= 0 or not self._proxy:CheckNpc(self._uuid) or self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId) ~= skillCastId then
        return
    end
    local enumerator = runtimeSkill.OutputFragmentCollection:GetEnumerator()
    while self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId) == skillCastId and enumerator:MoveNext() do
        enumerator.Current:OnOwnerEnd()
    end
    enumerator:Dispose()
end

return XSkillExecutionStart
