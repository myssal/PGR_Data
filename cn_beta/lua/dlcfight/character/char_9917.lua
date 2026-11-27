--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local FightBase = require("Common/XFightBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar9917 : XFightBase
---@field _deathMagicTimer number|false
---@field _threatTargetUUID number
---@field _dashSkillCasting boolean
---@field _dashSkillTimer number
---@field _dashMoveTimer number
---@field _dashUpdateTimer number
---@field _dashHasCachedEndPos boolean
---@field _dashCachedEndPos table<string, number>
---@field _dashRawEndPos table<string, number>
---@field _dashNextPos table<string, number>
---@field _dashCachedMoveSpeed number
---@field _shieldSkillCasting boolean
---@field _shieldSkillHadProtector boolean
---@field _bornEffectPlayed boolean
---@field _counterBreakGaugeDeductValue number
---@field _skillThreatTransferActionId number
---@field _skillThreatTransferTarget number
---@field _warningTimerCallback function
local XChar9917 = XDlcScriptManager.RegCharScript(9917, "XChar9917", FightBase)
--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local pairs = pairs
local ipairs = ipairs
local sqrt = math.sqrt
local min = math.min
local max = math.max
local rad = math.rad
local sin = math.sin
local cos = math.cos
local Born = ENpcAction.Born
local Dying = ENpcAction.Dying
local Death = ENpcAction.Death
local Revive = ENpcAction.Revive
--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 9917复用9904技能；不走群组Token、被动反击或嘲讽专用分支。
local COUNTER_BLOCK_PRECISE_TAG = 133
local COUNTER_BLOCK_NORMAL_TAG = 134
local DEATH_MAGIC_DELAY = 1.25
local DEATH_MAGIC_ID = 9901369
local DEFAULT_THREAT_RATIO = 100
local DEFAULT_THREAT_VALUE = 1000
local INITIAL_PLAYER_THREAT_VALUE = 1
local FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID = 9901351
local BORN_EFFECT_MAGIC_ID = 9901344
-- 机制盾由技能0秒帧事件添加Buff 9903307：自身最大生命值10%；Lua仅检测破盾。
local SHIELD_SKILL_ACTION_ID = 9904008
local DASH_SKILL_ACTION_ID = 9904007
local SKILL_TARGET_MAGIC_ID = 9901349
local BREAK_GAUGE_DEDUCT_MAGIC_ID = 9901334
local BREAK_GAUGE_RECOVER_MAGIC_ID = 9901366
local BREAK_GAUGE_DEDUCT_VALUE = 1875
local LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_VALUE = 225
local COUNTER_ACCEPT_RADIUS = 5 -- 固定5m，不随模型缩放
local COUNTER_SKILL_BREAK_GAUGE_DEDUCT_VALUES = {
    [9904004] = 1875,
    [9904005] = 937,
}
local BROKEN_ATTACKER_MAGIC_ID = 9901310
local BROKEN_SELF_MAGIC_ID = 9901310
local COUNTER_MISSILE_LAUNCH_ID = 9901126
local COUNTER_MISSILE_ID = 9901227
local LIGHT_COUNTER_MISSILE_ID = 9901232
local SHIELD_BREAK_MAGIC_ID = 9901338
local SKILL_DASH_DELAY = 1.1
local SKILL_DASH_DURATION = 1.5
local SKILL_DASH_UPDATE_INTERVAL = 0.05
local SKILL_DASH_TARGET_OFFSET = 3
local SKILL_DASH_MIN_DISTANCE = 3
local SKILL_DASH_END_POS_SMOOTH_RATIO = 0.5
local LIGHT_COUNTER_MAGIC_IDS = {
    9901329,
    9901357,
}
local HEAVY_COUNTER_SHARED_MAGIC_IDS = {}
local ACTION_ENABLE_BUFF_ID = 9012001
local INITIAL_MARKER_IDS = { 9901358, 9901359, 9901360 }
local ACTIVE_SKILL_ACTION_IDS = {
    [9904001] = true,
    [9904002] = true,
    [9904003] = true,
    [9904004] = true,
    [9904005] = true,
    [9904006] = true,
    [9904007] = true,
    [9904008] = true,
}
local SUSTAIN_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Sustain }
local LIGHT_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Light, COUNTER_BLOCK_NORMAL_TAG }
local HEAVY_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Heavy, COUNTER_BLOCK_PRECISE_TAG }
local INTERRUPT_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Interrupt }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XChar9917:Ctor(proxy)
    FightBase.Ctor(self, proxy)
    self._deathMagicTimer = false
    self._threatTargetUUID = 0
    self._dashSkillCasting = false
    self._dashSkillTimer = 0
    self._dashMoveTimer = 0
    self._dashUpdateTimer = 0
    self._dashHasCachedEndPos = false
    self._dashCachedEndPos = { x = 0, y = 0, z = 0 }
    self._dashRawEndPos = { x = 0, y = 0, z = 0 }
    self._dashNextPos = { x = 0, y = 0, z = 0 }
    self._dashCachedMoveSpeed = 0
    self._shieldSkillCasting = false
    self._shieldSkillHadProtector = false
    self._bornEffectPlayed = false
    self._counterBreakGaugeDeductValue = BREAK_GAUGE_DEDUCT_VALUE
    self._skillThreatTransferActionId = 0
    self._skillThreatTransferTarget = 0
    self._warningTimerCallback = function()
        if self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 9901365, 1)
        end
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number
---@param targetUUID number
---@param threat number
function XChar9917:OnNpcAddThreat(npcUUID, targetUUID, threat)
    FightBase.OnNpcAddThreat(self, npcUUID, targetUUID, threat)

    if npcUUID ~= self._uuid then
        return
    end

    -- 仇恨值与排序已更新；只缓存目标ID，不扫描玩家或改变正常仇恨排序。
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
end

---@param npcUUID number
---@param targetUUID number
function XChar9917:OnNpcRemoveThreat(npcUUID, targetUUID)
    FightBase.OnNpcRemoveThreat(self, npcUUID, targetUUID)

    if npcUUID ~= self._uuid or self._threatTargetUUID == 0 or targetUUID ~= self._threatTargetUUID then
        return
    end

    -- 移除事件在列表修改后同步派发；用移除前缓存判断是否真正丢失当前目标。
    self:SelectNearestPlayerThreatTarget(targetUUID)
end

---@param npcUUID number
function XChar9917:OnNpcClearThreatList(npcUUID)
    FightBase.OnNpcClearThreatList(self, npcUUID)

    if npcUUID ~= self._uuid or self._threatTargetUUID == 0 then
        return
    end

    self:SelectNearestPlayerThreatTarget(self._threatTargetUUID)
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XChar9917:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    FightBase.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if not isPlayer then
        return
    end

    self:AddInitialPlayerThreat(npcUUID)
end

function XChar9917:OnFullChainHyperComputeEnd()
    FightBase.OnFullChainHyperComputeEnd(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID, 1)
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XChar9917:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    FightBase.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if skillId == self._skillThreatTransferActionId then
        self._skillThreatTransferTarget = 0
        if not isAbort and self:IsTargetValid(targetId) then
            self._skillThreatTransferTarget = targetId
        end
    end

    -- 成功开始施放危险技能时立即清除技能前预警。
    if skillId == 9904004 or skillId == 9904008 then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 9901361, 0)
    end

    if skillId == DASH_SKILL_ACTION_ID and targetId ~= nil and targetId ~= 0 then
        self._proxy:ApplyMagic(self._uuid, targetId, SKILL_TARGET_MAGIC_ID, 1)
    end

    if skillId == SHIELD_SKILL_ACTION_ID then
        self:ResetShieldSkillState()
    end
end

---@param casterUUID number
---@param npcUUID number
---@param buffTableId number
---@param buffKinds table<number, number>
---@param buffId number
function XChar9917:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    FightBase.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffId)

    if npcUUID ~= self._uuid then
        return
    end

    -- 每次获得预警标记，6秒后由自身施加后续效果。
    if buffTableId == 9901361 then
        self._proxy:AddBuff(self._uuid, 9901363)
        self._proxy:AddBuff(self._uuid, 9901367)
        self._proxy:AddTimerTask(6, self._warningTimerCallback)
    end

    if buffTableId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID and buffId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID then
        -- 使用模板 ID 判定；自身其他 Buff 不触发，避免递归施加。
        self:ApplyMarkerSelfMagics(buffTableId)
        return
    end

    self:DeductBreakGauge()
end

---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar9917:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    FightBase.OnNpcBrokenAfter(self, launcherUUID, targetUUID, magicId)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BROKEN_SELF_MAGIC_ID, 1)

    if not self:IsTargetValid(launcherUUID) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, launcherUUID, BROKEN_ATTACKER_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, launcherUUID, 9901306, 1)
end

---@param targetUUID number
function XChar9917:OnNpcRecoverBrokenAfter(targetUUID)
    FightBase.OnNpcRecoverBrokenAfter(self, targetUUID)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:AddBuff(self._uuid, BREAK_GAUGE_RECOVER_MAGIC_ID)
end

---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table<number, number>
---@param counterTag table<number, number>
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
function XChar9917:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    FightBase.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    if triggerNpcUUID ~= self._uuid then
        return
    end

    if not self:CanAcceptCounter(counterNpcUUID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end

    local success, counteredSkillActionId = self._proxy:GetMissileActionId(triggerMissileUUID)
    if not success or counteredSkillActionId == 0 then
        success, counteredSkillActionId = self._proxy:TryGetCurrentAction(triggerNpcUUID)
    end
    local breakGaugeDeductValue = COUNTER_SKILL_BREAK_GAUGE_DEDUCT_VALUES[counteredSkillActionId]
        or BREAK_GAUGE_DEDUCT_VALUE

    local isSustain = GameplayTag.CSMatchAnyTag(triggerTag, SUSTAIN_TRIGGER_TAGS)
    local isLightCounter = GameplayTag.CSMatchAnyTag(counterTag, LIGHT_COUNTER_TAGS)
    local isHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag, HEAVY_COUNTER_TAGS)
    local isInterrupt = GameplayTag.CSMatchAnyTag(triggerTag, INTERRUPT_TRIGGER_TAGS)

    if isSustain or isLightCounter then
        self:AddCounterTriggerMagic(counterNpcUUID, LIGHT_COUNTER_MAGIC_IDS, false)
        self:DeductBreakGauge(LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_VALUE)
        return
    end

    if isInterrupt and isHeavyCounter then
        self:AddCounterTriggerMagic(counterNpcUUID, HEAVY_COUNTER_SHARED_MAGIC_IDS, true, breakGaugeDeductValue)
        return
    end
end

---@param launcherId number
---@param targetId number
---@param value number
---@param totalValue number
function XChar9917:XNpcChangeProtectorArgs(launcherId, targetId, value, totalValue)
    FightBase.XNpcChangeProtectorArgs(self, launcherId, targetId, value, totalValue)

    if targetId ~= self._uuid then
        return
    end

    if not self._shieldSkillCasting and not self._proxy:CheckNpcCurrentAction(self._uuid, SHIELD_SKILL_ACTION_ID) then
        return
    end

    if totalValue > 0 then
        self._shieldSkillCasting = true
        self._shieldSkillHadProtector = true
        return
    end

    if self._shieldSkillHadProtector and totalValue <= 0 then
        self:BreakShieldSkill()
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param reviveType number
---@param reviveId number
function XChar9917:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    FightBase.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    if npcUUID == self._uuid then
        self._deathMagicTimer = 0
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XChar9917:Init()
    FightBase.Init(self)
    -- 兼容初始化前已经存在的触发标记。
    for _, markerId in ipairs(INITIAL_MARKER_IDS) do
        if self._proxy:CheckBuffByKind(self._uuid, markerId) then
            self:ApplyMarkerSelfMagics(markerId)
        end
    end
    -- 保留初始化时对已有玩家各增加1点仇恨；丢失目标时由仇恨事件即时补选。
    for _, npcUUID in pairs(self._proxy:GetPlayerNpcList()) do
        self:AddInitialPlayerThreat(npcUUID)
    end
end

---@param dt number
function XChar9917:Update(dt)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if self._deathMagicTimer ~= false then
        self._deathMagicTimer = self._deathMagicTimer + dt
        if self._deathMagicTimer >= DEATH_MAGIC_DELAY then
            self._deathMagicTimer = false
            self._proxy:ApplyMagic(self._uuid, self._uuid, DEATH_MAGIC_ID, 1)
        end
    end

    self:UpdateBornEffect()
    self:UpdateActionSwitch()

    if self:UpdateShieldSkill() then
        return
    end

    if self:UpdateSkillDash(dt) then
        return
    end
end

---@param eventType number
---@param eventArgs userdata
function XChar9917:HandleEvent(eventType, eventArgs)
    FightBase.HandleEvent(self, eventType, eventArgs)
    if eventType == EWorldEvent.NpcSkillActionCastTimeEnd then
        self:FinishSkillThreatTransfer(eventArgs.LauncherNpcUUID, eventArgs.SkillActionId, eventArgs.IsAbort)
    end
end

function XChar9917:Terminate()
    FightBase.Terminate(self)
    if self._uuid and self._uuid ~= 0 and self._proxy:CheckNpc(self._uuid) then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:RemoveFightTarget(self._uuid)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param npcUUID number
function XChar9917:AddInitialPlayerThreat(npcUUID)
    if not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(npcUUID) then
        return
    end

    self._proxy:AddThreat(self._uuid, npcUUID, 0, INITIAL_PLAYER_THREAT_VALUE)
end

function XChar9917:InitEventCallBackRegister()
    FightBase.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionCastTimeEnd, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddThreat)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveThreat)
    self._proxy:RegisterEvent(EWorldEvent.NpcClearThreatList)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
end

function XChar9917:ResetSkillDashState()
    self._dashSkillCasting = false
    self._dashSkillTimer = 0
    self._dashMoveTimer = 0
    self._dashUpdateTimer = 0
    self._dashHasCachedEndPos = false
    self._dashCachedMoveSpeed = 0
end

function XChar9917:ResetShieldSkillState()
    self._shieldSkillCasting = false
    self._shieldSkillHadProtector = false
end

function XChar9917:BreakShieldSkill()
    self._proxy:AddBuff(self._uuid, SHIELD_BREAK_MAGIC_ID)
    self:DeductBreakGauge()
    self:ResetShieldSkillState()
end

---@param targetNpcUUID number
---@param magicIds table<number, number>
function XChar9917:ApplyCounterMagics(targetNpcUUID, magicIds)
    if not self._proxy:CheckNpc(targetNpcUUID) then
        return
    end

    for _, magicId in ipairs(magicIds) do
        self._proxy:AddBuff(targetNpcUUID, magicId)
    end
end

---@param counterNpcUUID number
---@param magicIds table<number, number>
---@param addExtraBreakGaugeMagic boolean
---@param breakGaugeDeductValue number|nil
function XChar9917:AddCounterTriggerMagic(counterNpcUUID, magicIds, addExtraBreakGaugeMagic, breakGaugeDeductValue)
    if not self._proxy:CheckNpc(counterNpcUUID) then
        return
    end

    if self._proxy:CheckNpc(self._uuid) then
        if addExtraBreakGaugeMagic then
            -- 重弹刀：怪物立即顿帧，角色仍延后0.1秒。
            self._proxy:AddBuff(self._uuid, 9901310)
        end
        self:ApplyCounterMagics(self._uuid, magicIds)
        if addExtraBreakGaugeMagic then
            self._counterBreakGaugeDeductValue = breakGaugeDeductValue or BREAK_GAUGE_DEDUCT_VALUE
            self._proxy:AddBuff(self._uuid, BREAK_GAUGE_DEDUCT_MAGIC_ID)
            self._counterBreakGaugeDeductValue = BREAK_GAUGE_DEDUCT_VALUE
        end
    end

    local missileId = addExtraBreakGaugeMagic and COUNTER_MISSILE_ID or LIGHT_COUNTER_MISSILE_ID
    self._proxy:LaunchMissile(counterNpcUUID, counterNpcUUID, COUNTER_MISSILE_LAUNCH_ID, missileId, 1)
    self:ApplyCounterMagics(counterNpcUUID, magicIds)
    if addExtraBreakGaugeMagic then
        -- 双方震屏与角色顿帧延后0.1秒，等待进入弹刀动作。
        self._proxy:AddTimerTask(0.1, function()
            if self._proxy:CheckNpc(self._uuid) then
                self._proxy:AddBuff(self._uuid, 9901357)
            end
            if self._proxy:CheckNpc(counterNpcUUID) then
                self._proxy:AddBuff(counterNpcUUID, 9901337)
                self._proxy:AddBuff(counterNpcUUID, 9901357)
            end
        end)
    end
end

---@param deductValue number|nil
function XChar9917:DeductBreakGauge(deductValue)
    local currentBreakGauge = self._proxy:GetNpcBreakGauge(self._uuid) or 0
    local resultBreakGauge = currentBreakGauge - (deductValue or self._counterBreakGaugeDeductValue)

    if resultBreakGauge <= 0 then
        self._proxy:SetNpcBreakGauge(self._uuid, 0, ENpcBreakStateCondition.Break)
        return
    end

    self._proxy:SetNpcBreakGauge(self._uuid, resultBreakGauge, ENpcBreakStateCondition.Break)
end

---@param npcId number
---@return boolean
function XChar9917:IsTargetValid(npcId)
    if not npcId or npcId == 0 then
        return false
    end

    if not self._proxy:CheckNpc(npcId) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, Dying, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, Death, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, Revive, -1) then
        return false
    end

    return true
end

---@param excludedNpcUUID number
function XChar9917:SelectNearestPlayerThreatTarget(excludedNpcUUID)
    if not self:IsTargetValid(self._uuid) then
        self._threatTargetUUID = 0
        return
    end

    local nearestTarget = 0
    local nearestDistance = math.huge
    local playerNpcList = self._proxy:GetPlayerNpcList()

    for _, npcId in pairs(playerNpcList) do
        if npcId ~= excludedNpcUUID and self:IsTargetValid(npcId) then
            local distance = self._proxy:CalcNpcDistance(self._uuid, npcId)
            if distance < nearestDistance then
                nearestDistance = distance
                nearestTarget = npcId
            end
        end
    end

    self._threatTargetUUID = nearestTarget
    if nearestTarget == 0 then
        self._proxy:RemoveFightTarget(self._uuid)
        return
    end

    -- 列表为空时接口直接补1点；仍有其他仇恨时，将最近玩家提升为最高普通仇恨。
    self._proxy:SetMaxThreatValueNpc(self._uuid, nearestTarget)
    self._proxy:SetFightTarget(self._uuid, nearestTarget)
end

function XChar9917:UpdateBornEffect()
    if self._bornEffectPlayed then
        return
    end

    if not self._proxy:CheckNpcAction(self._uuid, Born) then
        return
    end

    self._bornEffectPlayed = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, BORN_EFFECT_MAGIC_ID, 1)
end

---@return number
function XChar9917:GetCurrentTarget()
    local targetNpcId = 0

    if self._proxy:CheckThreatList(self._uuid) then
        targetNpcId = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    end

    if not self:IsTargetValid(targetNpcId) then
        return 0
    end

    self._proxy:SetFightTarget(self._uuid, targetNpcId)
    return targetNpcId
end

---@param selfPos UnityEngine.Vector3
---@param targetPos UnityEngine.Vector3
---@param result table<string, number>
function XChar9917:CalcSkillDashEndPos(selfPos, targetPos, result)
    local deltaX = selfPos.x - targetPos.x
    local deltaZ = selfPos.z - targetPos.z
    local distance = sqrt(deltaX * deltaX + deltaZ * deltaZ)
    if distance <= 0.001 then
        result.x = selfPos.x
        result.y = selfPos.y
        result.z = selfPos.z
        return
    end
    local ratio = SKILL_DASH_TARGET_OFFSET / distance
    result.x = targetPos.x + deltaX * ratio
    result.y = selfPos.y
    result.z = targetPos.z + deltaZ * ratio
end

---@param currentPos UnityEngine.Vector3
---@param targetPos table<string, number>
---@param moveDistance number
---@param result table<string, number>
function XChar9917:MoveTowardsPosition(currentPos, targetPos, moveDistance, result)
    local deltaX = targetPos.x - currentPos.x
    local deltaY = targetPos.y - currentPos.y
    local deltaZ = targetPos.z - currentPos.z
    local distance = sqrt(deltaX * deltaX + deltaY * deltaY + deltaZ * deltaZ)
    if distance <= 0.001 or moveDistance >= distance then
        result.x = targetPos.x
        result.y = targetPos.y
        result.z = targetPos.z
        return
    end
    local ratio = moveDistance / distance
    result.x = currentPos.x + deltaX * ratio
    result.y = currentPos.y + deltaY * ratio
    result.z = currentPos.z + deltaZ * ratio
end

---@param fromPos table<string, number>
---@param toPos table<string, number>
---@param ratio number
---@param result table<string, number>
function XChar9917:LerpPosition(fromPos, toPos, ratio, result)
    result.x = fromPos.x + (toPos.x - fromPos.x) * ratio
    result.y = fromPos.y + (toPos.y - fromPos.y) * ratio
    result.z = fromPos.z + (toPos.z - fromPos.z) * ratio
end

---@param dt number
---@return boolean
function XChar9917:UpdateSkillDash(dt)
    if not self._proxy:CheckNpcCurrentAction(self._uuid, DASH_SKILL_ACTION_ID)
        or self._proxy:CheckNpcCurActionIsDone(self._uuid)
    then
        self:ResetSkillDashState()
        return false
    end

    if not self._dashSkillCasting then
        self._dashSkillCasting = true
        self._dashSkillTimer = 0
        self._dashMoveTimer = 0
        self._dashUpdateTimer = 0
        self._dashHasCachedEndPos = false
        self._dashCachedMoveSpeed = 0
    end

    self._dashSkillTimer = self._dashSkillTimer + dt
    if self._dashSkillTimer < SKILL_DASH_DELAY then
        return true
    end

    if self._dashMoveTimer >= SKILL_DASH_DURATION then
        return true
    end

    local targetNpcId = self:GetCurrentTarget()
    if targetNpcId == 0 then
        return true
    end

    local currentPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(targetNpcId)
    self._proxy:NpcStopMove(self._uuid)
    self._proxy:SetNpcFaceToPosition(self._uuid, targetPos)

    if self._proxy:CalcNpcDistance(self._uuid, targetNpcId) <= SKILL_DASH_MIN_DISTANCE then
        self._dashCachedMoveSpeed = 0
        self._dashMoveTimer = min(self._dashMoveTimer + dt, SKILL_DASH_DURATION)
        return true
    end

    self._dashUpdateTimer = self._dashUpdateTimer + dt
    if not self._dashHasCachedEndPos or self._dashUpdateTimer >= SKILL_DASH_UPDATE_INTERVAL then
        self._dashUpdateTimer = 0

        self:CalcSkillDashEndPos(currentPos, targetPos, self._dashRawEndPos)
        if self._dashHasCachedEndPos then
            self:LerpPosition(self._dashCachedEndPos, self._dashRawEndPos, SKILL_DASH_END_POS_SMOOTH_RATIO, self._dashCachedEndPos)
        else
            self:LerpPosition(self._dashCachedEndPos, self._dashRawEndPos, 1, self._dashCachedEndPos)
            self._dashHasCachedEndPos = true
        end

        local remainTime = max(SKILL_DASH_DURATION - self._dashMoveTimer, SKILL_DASH_UPDATE_INTERVAL)
        local dashDistance = self._proxy:CalcNpcDistanceWitchPos(self._uuid, self._dashCachedEndPos.x, self._dashCachedEndPos.y, self._dashCachedEndPos.z)
        self._dashCachedMoveSpeed = dashDistance / remainTime
    end

    local moveDistance = self._dashCachedMoveSpeed * dt
    self:MoveTowardsPosition(currentPos, self._dashCachedEndPos, moveDistance, self._dashNextPos)
    self._proxy:SetNpcPosition(self._uuid, self._dashNextPos, false)

    self._dashMoveTimer = min(self._dashMoveTimer + dt, SKILL_DASH_DURATION)
    return true
end

---@return boolean
function XChar9917:UpdateShieldSkill()
    if not self._proxy:CheckNpcCurrentAction(self._uuid, SHIELD_SKILL_ACTION_ID) then
        if self._shieldSkillCasting then
            self:ResetShieldSkillState()
        end
        return false
    end

    if self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        self:ResetShieldSkillState()
        return false
    end

    self._shieldSkillCasting = true

    local protectorValue = self._proxy:GetNpcProtector(self._uuid)
    if protectorValue > 0 then
        self._shieldSkillHadProtector = true
    end

    if self._shieldSkillHadProtector and protectorValue <= 0 then
        self:BreakShieldSkill()
        return false
    end

    return true
end

---@param markerId number
function XChar9917:ApplyMarkerSelfMagics(markerId)
    if markerId == 9901358 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901353, 1)
    elseif markerId == 9901359 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901352, 1)
    elseif markerId == 9901360 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901354, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901355, 1)
    end
end

---@param counterNpcUUID number
---@return boolean
function XChar9917:CanAcceptCounter(counterNpcUUID)
    if not self._proxy:CheckNpc(counterNpcUUID) then
        return false
    end

    if counterNpcUUID == self._proxy:GetMaxThreatNpc(self._uuid) then
        return true
    end

    local selfPosition = self._proxy:GetNpcPosition(self._uuid)
    local counterPosition = self._proxy:GetNpcPosition(counterNpcUUID)
    local dx = counterPosition.x - selfPosition.x
    local dz = counterPosition.z - selfPosition.z
    local distanceSquared = dx * dx + dz * dz
    if distanceSquared > COUNTER_ACCEPT_RADIUS * COUNTER_ACCEPT_RADIUS then
        return false
    end
    -- 水平位置重合时视为处于扇形原点。
    if distanceSquared == 0 then
        return true
    end

    local yaw = rad(self._proxy:GetNpcRotation(self._uuid).y)
    local forwardDot = dx * sin(yaw) + dz * cos(yaw)
    -- cos(60°) = 0.5；包含左右60°边界，容忍浮点舍入误差。
    return forwardDot >= sqrt(distanceSquared) * 0.5 - 0.000001
end

---@param npcUUID number
---@param contextId number
---@param eventName string
function XChar9917:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then
        return
    end

    if eventName == "Begin9904002ThreatTransfer" then
        self._skillThreatTransferActionId = 9904002
        self._skillThreatTransferTarget = 0
    elseif eventName == "Begin9904007ThreatTransfer" then
        self._skillThreatTransferActionId = 9904007
        self._skillThreatTransferTarget = 0
    elseif eventName == "Clear9904002ThreatTransfer" or eventName == "Clear9904007ThreatTransfer" then
        self._skillThreatTransferActionId = 0
        self._skillThreatTransferTarget = 0
    else
        FightBase.StateTreeTask(self, npcUUID, contextId, eventName)
        return
    end

    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
end

---@param launcherId number
---@param skillActionId number
---@param isAbort boolean
function XChar9917:FinishSkillThreatTransfer(launcherId, skillActionId, isAbort)
    if launcherId ~= self._uuid or skillActionId ~= self._skillThreatTransferActionId then
        return
    end

    local targetId = self._skillThreatTransferTarget
    self._skillThreatTransferActionId = 0
    self._skillThreatTransferTarget = 0
    if isAbort or not self:IsTargetValid(targetId) then
        return
    end

    self._proxy:AddThreat(self._uuid, targetId, DEFAULT_THREAT_RATIO, DEFAULT_THREAT_VALUE)
    self._proxy:SetMaxThreatValueNpc(self._uuid, targetId)
    self._proxy:SetFightTarget(self._uuid, targetId)
    self._proxy:ApplyMagic(self._uuid, targetId, 9901368, 1)
end

function XChar9917:UpdateActionSwitch()
    if self._proxy:CheckBuffByKind(self._uuid, ACTION_ENABLE_BUFF_ID) then
        return
    end
    self._proxy:NpcStopMove(self._uuid)
    local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if success and ACTIVE_SKILL_ACTION_IDS[actionId] then
        self:ResetSkillDashState()
        self:ResetShieldSkillState()
        self._skillThreatTransferActionId = 0
        self._skillThreatTransferTarget = 0
        self._proxy:AbortAction(self._uuid, true)
    end
end

return XChar9917
