--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local FightBase = require("Common/XFightBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar9910 : XFightBase
---@field _deathMagicTimer number|false
---@field _threatTargetUUID number 当前最高普通仇恨目标。
---@field _comboSkillCasting boolean
---@field _comboSkillHadProtector boolean
---@field _bornEffectPlayed boolean
---@field _warningTimerCallback function|false
local XChar9910 = XDlcScriptManager.RegCharScript(9910, "XChar9910", FightBase)
--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local ipairs = ipairs
local rad = math.rad
local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local Born = ENpcAction.Born
local Skill = ENpcAction.Skill
local Dying = ENpcAction.Dying
local Death = ENpcAction.Death
local Revive = ENpcAction.Revive
local Break = ENpcBreakStateCondition.Break
--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 9910独立怪物：复用9903技能，移除被动反击与嘲讽模块；保留大防反、机制盾和被弹刀逻辑。
local COUNTER_BLOCK_PRECISE_TAG = 133
local COUNTER_BLOCK_NORMAL_TAG = 134
local DEATH_MAGIC_DELAY = 1.9
local DEATH_MAGIC_ID = 9901369
local ACTION_ENABLE_BUFF_ID = 9012001
local ACTIVE_SKILL_ACTION_IDS = {
    9903001, 9903003, 9903004, 9903006,
    9903007, 9903008, 9903009, 9903010,
}
local COMBO_SKILL_ACTION_ID = 9903001
local TARGET_MAGIC_SKILL_ACTION_ID = 9903006
local SKILL_TARGET_MAGIC_ID = 9901349
local SHIELD_BREAK_MAGIC_ID = 9901338
local BREAK_GAUGE_DEDUCT_MAGIC_ID = 9901334
local BREAK_GAUGE_DEDUCT_VALUE = 937
local LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_VALUE = 225
local COUNTER_ACCEPT_RADIUS = 5
local BROKEN_ATTACKER_MAGIC_ID = 9901310
local BROKEN_SELF_MAGIC_ID = 9901310
local COUNTER_MISSILE_LAUNCH_ID = 9901126
local COUNTER_MISSILE_ID = 9901227
local LIGHT_COUNTER_MISSILE_ID = 9901232
local INITIAL_PLAYER_THREAT_VALUE = 1
local FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID = 9901351
local BORN_EFFECT_MAGIC_ID = 9901344
local LIGHT_COUNTER_MAGIC_IDS = {
    9901329,
    9901357,
}
local HEAVY_COUNTER_SHARED_MAGIC_IDS = {}
local INITIAL_MARKER_IDS = { 9901358, 9901359, 9901360 }
local SUSTAIN_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Sustain }
local LIGHT_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Light, COUNTER_BLOCK_NORMAL_TAG }
local HEAVY_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Heavy, COUNTER_BLOCK_PRECISE_TAG }
local INTERRUPT_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Interrupt }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XChar9910:Ctor(proxy)
    FightBase.Ctor(self, proxy)
    self._deathMagicTimer = false
    self._threatTargetUUID = 0
    self._comboSkillCasting = false
    self._comboSkillHadProtector = false
    self._bornEffectPlayed = false
    -- 预警回调只捕获当前实例，可以跨多次预警复用。
    self._warningTimerCallback = function()
        if self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 9901365, 1)
        end
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar9910:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    FightBase.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if not isPlayer then
        return
    end

    self:AddInitialPlayerThreat(npcUUID)
end

---@return nil
function XChar9910:OnFullChainHyperComputeEnd()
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
---@return nil
function XChar9910:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    FightBase.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillId ~= TARGET_MAGIC_SKILL_ACTION_ID then
        return
    end

    if targetId ~= nil and targetId ~= 0 then
        self._proxy:ApplyMagic(self._uuid, targetId, SKILL_TARGET_MAGIC_ID, 1)
    end
end

---@param casterUUID number
---@param npcUUID number
---@param buffTableId number
---@param buffKinds table<number, number>
---@param buffId number
---@return nil
function XChar9910:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    FightBase.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffId)

    if npcUUID ~= self._uuid then
        return
    end

    -- 每次获得预警标记，6秒后由自身施加后续效果。
    if buffTableId == 9901361 then
        self._proxy:AddBuff(self._uuid, 9901362)
        self._proxy:AddBuff(self._uuid, 9901363)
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
---@return nil
function XChar9910:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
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

---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag userdata
---@param counterTag userdata
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
---@return nil
function XChar9910:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    FightBase.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    if triggerNpcUUID ~= self._uuid then
        return
    end

    if not self:CanAcceptCounter(counterNpcUUID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end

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
        self:AddCounterTriggerMagic(counterNpcUUID, HEAVY_COUNTER_SHARED_MAGIC_IDS, true)
    end
end

---@param launcherId number
---@param targetId number
---@param value number
---@param totalValue number
---@return nil
function XChar9910:XNpcChangeProtectorArgs(launcherId, targetId, value, totalValue)
    FightBase.XNpcChangeProtectorArgs(self, launcherId, targetId, value, totalValue)

    if targetId ~= self._uuid then
        return
    end

    if not self._comboSkillCasting and not self._proxy:CheckNpcCurrentAction(self._uuid, COMBO_SKILL_ACTION_ID) then
        return
    end

    if totalValue > 0 then
        self._comboSkillCasting = true
        self._comboSkillHadProtector = true
        return
    end

    if self._comboSkillHadProtector and totalValue <= 0 then
        self:OnComboSkillShieldBreak()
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
---@return nil
function XChar9910:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    FightBase.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    if npcUUID == self._uuid then
        self._deathMagicTimer = 0
        self._threatTargetUUID = 0
        self:SyncFightTarget()
    end
end

---@param npcUUID number
---@param targetUUID number
---@param threat number
---@return nil
function XChar9910:OnNpcAddThreat(npcUUID, targetUUID, threat)
    FightBase.OnNpcAddThreat(self, npcUUID, targetUUID, threat)
    if npcUUID ~= self._uuid then
        return
    end

    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
    self:SyncFightTarget()
end

---@param npcUUID number
---@param targetUUID number
---@return nil
function XChar9910:OnNpcRemoveThreat(npcUUID, targetUUID)
    FightBase.OnNpcRemoveThreat(self, npcUUID, targetUUID)
    if npcUUID ~= self._uuid then
        return
    end

    -- 移除事件在列表修改后派发，直接跟随现有最高仇恨，不额外补选或抬高仇恨。
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
    self:SyncFightTarget()
end

---@param npcUUID number
---@return nil
function XChar9910:OnNpcClearThreatList(npcUUID)
    FightBase.OnNpcClearThreatList(self, npcUUID)
    if npcUUID ~= self._uuid then
        return
    end

    self._threatTargetUUID = 0
    self:SyncFightTarget()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@return nil
function XChar9910:Init()
    FightBase.Init(self)
    -- 兼容初始化前已经存在的触发标记。
    for _, markerId in ipairs(INITIAL_MARKER_IDS) do
        if self._proxy:CheckBuffByKind(self._uuid, markerId) then
            self:ApplyMarkerSelfMagics(markerId)
        end
    end
    -- 保留开局各玩家1点仇恨，不改变正常选敌和仇恨排序。
    for _, npcUUID in pairs(self._proxy:GetPlayerNpcList()) do
        self:AddInitialPlayerThreat(npcUUID)
    end
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
    self:SyncFightTarget()
end

---@param dt number
---@return nil
function XChar9910:Update(dt)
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

    self:UpdateComboSkillState()
end

---@param eventType number
---@param eventArgs userdata
---@return nil
function XChar9910:HandleEvent(eventType, eventArgs)
    FightBase.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function XChar9910:Terminate()
    FightBase.Terminate(self)
    if self._uuid and self._uuid ~= 0 and self._proxy:CheckNpc(self._uuid) then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:RemoveFightTarget(self._uuid)
    end
    self._threatTargetUUID = 0
    self._warningTimerCallback = false
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param npcUUID number
---@return nil
function XChar9910:AddInitialPlayerThreat(npcUUID)
    if not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(npcUUID) then
        return
    end

    self._proxy:AddThreat(self._uuid, npcUUID, 0, INITIAL_PLAYER_THREAT_VALUE)
end

---@return nil
function XChar9910:InitEventCallBackRegister()
    FightBase.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddThreat)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveThreat)
    self._proxy:RegisterEvent(EWorldEvent.NpcClearThreatList)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    -- Init和GainControl都会经过这里，同步已经存在的普通仇恨目标。
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
    self:SyncFightTarget()
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
end

---@return nil
function XChar9910:ResetComboSkillState()
    self._comboSkillCasting = false
    self._comboSkillHadProtector = false
end

---@return nil
function XChar9910:OnComboSkillShieldBreak()
    self._proxy:AddBuff(self._uuid, SHIELD_BREAK_MAGIC_ID)
    self:ResetComboSkillState()
end

---@param deductValue number|nil
---@return nil
function XChar9910:DeductBreakGauge(deductValue)
    local currentBreakGauge = self._proxy:GetNpcBreakGauge(self._uuid) or 0
    local resultBreakGauge = currentBreakGauge - (deductValue or BREAK_GAUGE_DEDUCT_VALUE)

    if resultBreakGauge <= 0 then
        self._proxy:SetNpcBreakGauge(self._uuid, 0, Break)
        return
    end

    self._proxy:SetNpcBreakGauge(self._uuid, resultBreakGauge, Break)
end

---@param targetNpcUUID number
---@param magicIds table<number, number>
---@return nil
function XChar9910:ApplyCounterMagics(targetNpcUUID, magicIds)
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
---@return nil
function XChar9910:AddCounterTriggerMagic(counterNpcUUID, magicIds, addExtraBreakGaugeMagic)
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
            self._proxy:AddBuff(self._uuid, BREAK_GAUGE_DEDUCT_MAGIC_ID)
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

---@param npcId number
---@return boolean
function XChar9910:IsTargetValid(npcId)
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

---@return nil
function XChar9910:UpdateBornEffect()
    if self._bornEffectPlayed then
        return
    end

    if not self._proxy:CheckNpcAction(self._uuid, Born) then
        return
    end

    self._bornEffectPlayed = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, BORN_EFFECT_MAGIC_ID, 1)
end

---@return nil
function XChar9910:UpdateActionSwitch()
    if self._proxy:CheckBuffByKind(self._uuid, ACTION_ENABLE_BUFF_ID) then
        return
    end

    self._proxy:NpcStopMove(self._uuid)
    -- 受击、出生、死亡与FC瘫痪不在这里强制改状态。
    if not self._proxy:CheckNpcAction(self._uuid, Skill) then
        return
    end

    for _, skillActionId in ipairs(ACTIVE_SKILL_ACTION_IDS) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId) then
            self:ResetComboSkillState()
            self._proxy:AbortAction(self._uuid, true)
            return
        end
    end
end

---@return boolean
function XChar9910:UpdateComboSkillState()
    if not self._proxy:CheckNpcCurrentAction(self._uuid, COMBO_SKILL_ACTION_ID) then
        if self._comboSkillCasting then
            self:ResetComboSkillState()
        end
        return false
    end

    if self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        self:ResetComboSkillState()
        return false
    end

    self._comboSkillCasting = true

    local protectorValue = self._proxy:GetNpcProtector(self._uuid)
    if protectorValue > 0 then
        self._comboSkillHadProtector = true
    end

    if self._comboSkillHadProtector and protectorValue <= 0 then
        self:OnComboSkillShieldBreak()
        return false
    end

    return true
end

---@param markerId number
---@return nil
function XChar9910:ApplyMarkerSelfMagics(markerId)
    if markerId == 9901358 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901354, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901355, 1)
    elseif markerId == 9901359 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901352, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901353, 1)
    elseif markerId == 9901360 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901352, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 9901354, 1)
    end
end

---@param counterNpcUUID number
---@return boolean
function XChar9910:CanAcceptCounter(counterNpcUUID)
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

---@return nil
function XChar9910:SyncFightTarget()
    local targetId = self._threatTargetUUID
    if not self:IsTargetValid(self._uuid) or not self:IsTargetValid(targetId) then
        targetId = 0
    end

    if self._proxy:GetFightTargetId(self._uuid) == targetId then
        return
    end

    -- 只维护战斗姿态目标，不改仇恨值、排序，不中断当前动作。
    if targetId == 0 then
        self._proxy:RemoveFightTarget(self._uuid)
    else
        self._proxy:SetFightTarget(self._uuid, targetId)
    end
end

return XChar9910
