--v3
local Base = require("Common/XFightBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Break = ENpcBreakStateCondition.Break

-- 以GameplayTag.tab为准：自动生成枚举仍保留旧格挡路径。
local COUNTER_BLOCK_PRECISE_TAG = 133 -- Missile.Parry.Counter.Block.Precise
local COUNTER_BLOCK_NORMAL_TAG = 134 -- Missile.Parry.Counter.Block.Normal

---@class XChar9901 : FightBase
---@field _threatTargetUUID number 当前最高普通仇恨目标，仅随仇恨事件更新。
---@field _maxBreakGauge number|false 首次初始化缓存的最大韧性，false表示尚未读取。
local XChar9901 = XDlcScriptManager.RegCharScript(9901, "XChar9901", Base)
local DEATH_MAGIC_DELAY = 1.25
local DEATH_MAGIC_ID = 9901369

local SHIELD_SKILL_ACTION_ID = 9901008
local MAGIC_TRIGGER_SKILL_ID = 9901004
local BREAK_GAUGE_DEDUCT_MAGIC_ID = 9901334
local HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT = 70
local LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT = 10
local SHIELD_BREAK_GAUGE_DEDUCT_PERCENT = 70
local COUNTER_ACCEPT_RADIUS = 5 -- 固定5m，不随模型缩放
local BROKEN_ATTACKER_MAGIC_ID = 9901310
local BROKEN_SELF_MAGIC_ID = 9901310
local COUNTER_BEHIT_SKILL_ID = 9901010
local COUNTER_MISSILE_LAUNCH_ID = 9901126
local COUNTER_MISSILE_ID = 9901227
local LIGHT_COUNTER_MISSILE_ID = 9901232
local COUNTER_SHARED_MAGIC_ID = 9901310
local LIGHT_COUNTER_MAGIC_IDS = {
    9901329,
    9901357,
}
local HEAVY_COUNTER_SHARED_MAGIC_IDS = {}
local INITIAL_PLAYER_THREAT_VALUE = 1
local THREAT_DEBUG_INTERVAL = 1
local COUNTER_INITIAL_VALUE = 0
local COUNTER_VALUE_THRESHOLD = 100
local COUNTER_VALUE_PER_HIT = 10
local COUNTER_VALUE_RESET_INTERVAL = 1.2
local COUNTER_TRIGGER_MAGIC_ID = 9901348
local THREAT_TRIGGER_SOURCE_MAGIC_ID = 105257
local THREAT_TARGET_MAGIC_ID = 9901349
local FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID = 9901351
local BORN_EFFECT_MAGIC_IDS = {
    9901344,
}
local CAST_TARGET_MAGIC_IDS = {
    9901327,
    9901328,
}

---@param proxy XDlcCSharpFuncs
function XChar9901:Ctor(proxy)
    Base.Ctor(self, proxy)
    self._maxBreakGauge = false
    self._deathMagicTimer = nil

    self._threatTargetUUID = 0
    self._threatDebugTimer = 0
    self._shieldSkillCasting = false
    self._shieldSkillHadProtector = false
    self._bornEffectPlayed = false
    self._counterInitialValue = COUNTER_INITIAL_VALUE
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueThreshold = COUNTER_VALUE_THRESHOLD
    self._counterValueResetTimer = 0
    self._threatTargetMagicActive = false
    self._threatTargetMagicApplied = false
end

function XChar9901:Init()
    Base.Init(self)
    -- 增益已由技能帧事件直接施加，暂时关闭初始化时的标记补加。
    --[[
    -- 兼容初始化前已经存在的触发标记。
    for _, markerId in ipairs({ 9901358, 9901359, 9901360 }) do
        if self._proxy:CheckBuffByKind(self._uuid, markerId) then
            self:_ApplyMarkerSelfMagics(markerId)
        end
    end
    ]]
    -- 保留初始化时对已有玩家各增加1点仇恨；丢失目标时由仇恨事件即时补选。
    for _, npcUUID in pairs(self._proxy:GetPlayerNpcList()) do
        self:_AddInitialPlayerThreat(npcUUID)
    end
end

function XChar9901:_AddInitialPlayerThreat(npcUUID)
    if not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(npcUUID) then
        return
    end

    self._proxy:AddThreat(self._uuid, npcUUID, 0, INITIAL_PLAYER_THREAT_VALUE)
end

---@return nil
function XChar9901:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- Init与GainControl共用此入口，每个脚本实例只读取一次最大韧性。
    if self._maxBreakGauge == false then
        self._maxBreakGauge = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, ENpcAttrib.BreakGauge)
    end
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcActionStateChange)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddThreat)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveThreat)
    self._proxy:RegisterEvent(EWorldEvent.NpcClearThreatList)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
end

function XChar9901:_ResetCounterValue()
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueResetTimer = 0
end

function XChar9901:_AddCounterValue()
    self._counterCurrentValue = self._counterCurrentValue + COUNTER_VALUE_PER_HIT
    self._counterValueResetTimer = 0

    if self._counterCurrentValue < self._counterValueThreshold then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, COUNTER_TRIGGER_MAGIC_ID, 1)
    self:_ResetCounterValue()
end

---@param dt number
function XChar9901:_UpdateCounterValue(dt)
    if self._counterCurrentValue == self._counterInitialValue then
        return
    end

    self._counterValueResetTimer = self._counterValueResetTimer + dt
    if self._counterValueResetTimer >= COUNTER_VALUE_RESET_INTERVAL then
        self:_ResetCounterValue()
    end
end

function XChar9901:_ResetShieldSkillState()
    self._shieldSkillCasting = false
    self._shieldSkillHadProtector = false
end

---@return nil
function XChar9901:BreakShieldSkill()
    self._proxy:AbortAction(self._uuid, true)
    self:DeductBreakGauge(SHIELD_BREAK_GAUGE_DEDUCT_PERCENT)
    self:_ResetShieldSkillState()
end

function XChar9901:_HandleCounterBeHit()
    if not self._proxy:CheckNpcCurrentAction(self._uuid, MAGIC_TRIGGER_SKILL_ID) then
        return
    end

    -- 暂时关闭：9901004 被弹刀时中断当前技能
    -- self._proxy:AbortAction(self._uuid, true)
    -- self:_ResetShieldSkillState()

    -- 暂时关闭：被打断后强制切到 9901010
    -- if COUNTER_BEHIT_SKILL_ID > 0 then
    --     self._proxy:CastActionEx(self._uuid, COUNTER_BEHIT_SKILL_ID, 0, 999)
    -- end
end

---@param counterNpcUUID number
---@param magicIds table<number, number>
function XChar9901:_ApplyCounterMagics(targetNpcUUID, magicIds)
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
function XChar9901:AddCounterTriggerMagic(counterNpcUUID, magicIds, addExtraBreakGaugeMagic)
    if not self._proxy:CheckNpc(counterNpcUUID) then
        return
    end

    if self._proxy:CheckNpc(self._uuid) then
        if addExtraBreakGaugeMagic then
            -- 重弹刀：怪物立即顿帧，角色仍延后0.1秒。
            self._proxy:AddBuff(self._uuid, 9901310)
        end
        self:_ApplyCounterMagics(self._uuid, magicIds)
        if addExtraBreakGaugeMagic then
            self._proxy:AddBuff(self._uuid, BREAK_GAUGE_DEDUCT_MAGIC_ID)
        end
    end

    -- self._proxy:AddBuff(counterNpcUUID, COUNTER_SHARED_MAGIC_ID) -- 关闭弹刀公共顿帧9901310
    local missileId = addExtraBreakGaugeMagic and COUNTER_MISSILE_ID or LIGHT_COUNTER_MISSILE_ID
    self._proxy:LaunchMissile(counterNpcUUID, counterNpcUUID, COUNTER_MISSILE_LAUNCH_ID, missileId, 1)
    self:_ApplyCounterMagics(counterNpcUUID, magicIds)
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

---@param skillId number
---@param targetNpcId number
function XChar9901:_AddCastTargetMagics(skillId, targetNpcId)
    if skillId ~= MAGIC_TRIGGER_SKILL_ID then
        return
    end

    if not self:_IsTargetValid(targetNpcId) then
        return
    end

    for _, magicId in ipairs(CAST_TARGET_MAGIC_IDS) do
        self._proxy:AddBuff(targetNpcId, magicId)
    end
end

---@param deductPercent number|nil 扣除缓存最大韧性的百分比，省略时使用当前重弹刀比例。
function XChar9901:DeductBreakGauge(deductPercent)
    local currentBreakGauge = self._proxy:GetNpcBreakGauge(self._uuid)
    local deductValue = self._maxBreakGauge * (deductPercent or HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT) // 100
    local resultBreakGauge = currentBreakGauge - deductValue

    if resultBreakGauge <= 0 then
        self._proxy:SetNpcBreakGaugeOptimise(self._uuid, 0, Break)
        return
    end

    self._proxy:SetNpcBreakGaugeOptimise(self._uuid, resultBreakGauge, Break)
end

---@param npcId number
---@return boolean
function XChar9901:_IsTargetValid(npcId)
    if not npcId or npcId == 0 then
        return false
    end

    if not self._proxy:CheckNpc(npcId) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Dying, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Death, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Revive, -1) then
        return false
    end

    return true
end

---@param excludedNpcUUID number 已丢失的目标，不参与本次选择。
function XChar9901:SelectNearestPlayerThreatTarget(excludedNpcUUID)
    if not self:_IsTargetValid(self._uuid) then
        self._threatTargetUUID = 0
        return
    end

    local nearestTarget = 0
    local nearestDistance = math.huge
    local playerNpcList = self._proxy:GetPlayerNpcList()

    for _, npcId in pairs(playerNpcList) do
        if npcId ~= excludedNpcUUID and self:_IsTargetValid(npcId) then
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

---@param npcUUID number 仇恨列表所属Npc的UUID。
---@param targetUUID number 本次增加仇恨的目标UUID。
---@param threat number 本次增加的仇恨值。
function XChar9901:OnNpcAddThreat(npcUUID, targetUUID, threat)
    Base.OnNpcAddThreat(self, npcUUID, targetUUID, threat)

    if npcUUID ~= self._uuid then
        return
    end

    -- 仇恨值与排序已更新；只缓存目标ID，不扫描玩家或改变正常仇恨排序。
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
end

---@param npcUUID number 仇恨列表所属Npc的UUID。
---@param targetUUID number 已从仇恨列表移除的目标UUID。
function XChar9901:OnNpcRemoveThreat(npcUUID, targetUUID)
    Base.OnNpcRemoveThreat(self, npcUUID, targetUUID)

    if npcUUID ~= self._uuid or self._threatTargetUUID == 0 or targetUUID ~= self._threatTargetUUID then
        return
    end

    -- 移除事件在列表修改后同步派发；用移除前缓存判断是否真正丢失当前目标。
    self:SelectNearestPlayerThreatTarget(targetUUID)
end

---@param npcUUID number 仇恨列表所属Npc的UUID。
function XChar9901:OnNpcClearThreatList(npcUUID)
    Base.OnNpcClearThreatList(self, npcUUID)

    if npcUUID ~= self._uuid or self._threatTargetUUID == 0 then
        return
    end

    self:SelectNearestPlayerThreatTarget(self._threatTargetUUID)
end

function XChar9901:_UpdateThreatTargetMagic()
    local hasSourceMagic = self._proxy:CheckBuffByKind(self._uuid, THREAT_TRIGGER_SOURCE_MAGIC_ID)
    if not hasSourceMagic then
        self._threatTargetMagicActive = false
        self._threatTargetMagicApplied = false
        return
    end

    if not self._threatTargetMagicActive then
        self._threatTargetMagicActive = true
        self._threatTargetMagicApplied = false
    end

    if self._threatTargetMagicApplied then
        return
    end

    local targetNpcId = 0
    if self._proxy:CheckThreatList(self._uuid) then
        targetNpcId = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    end

    if not self:_IsTargetValid(targetNpcId) then
        return
    end

    -- self._proxy:ApplyMagic(self._uuid, targetNpcId, THREAT_TARGET_MAGIC_ID, 1) -- 禁用嘲讽连线特效
    self._threatTargetMagicApplied = true
end

function XChar9901:_UpdateBornEffect()
    if self._bornEffectPlayed then
        return
    end

    if not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Born) then
        return
    end

    self._bornEffectPlayed = true
    for _, magicId in ipairs(BORN_EFFECT_MAGIC_IDS) do
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end
end

---@return boolean
function XChar9901:_UpdateShieldSkill()
    if not self._proxy:CheckNpcCurrentAction(self._uuid, SHIELD_SKILL_ACTION_ID) then
        if self._shieldSkillCasting then
            self:_ResetShieldSkillState()
        end
        return false
    end

    if self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        self:_ResetShieldSkillState()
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

---@param dt number
function XChar9901:_UpdateThreatDebug(dt)
    self._threatDebugTimer = self._threatDebugTimer + dt
    if self._threatDebugTimer < THREAT_DEBUG_INTERVAL then
        return
    end
    self._threatDebugTimer = self._threatDebugTimer % THREAT_DEBUG_INTERVAL

    local targetUUID = 0
    local threatValue = 0
    if self._proxy:CheckThreatValueList(self._uuid) then
        targetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid) or 0
        if targetUUID ~= 0 then
            threatValue = self._proxy:GetThreatValue(self._uuid, targetUUID) or 0
        end
    end

    XLog.Debug("[9901 ThreatDebug] npcUUID=" .. tostring(self._uuid)
        .. ", maxThreatTargetUUID=" .. tostring(targetUUID)
        .. ", threatValue=" .. tostring(threatValue))
end

---@param dt number
function XChar9901:Update(dt)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if self._deathMagicTimer ~= nil then
        self._deathMagicTimer = self._deathMagicTimer + dt
        if self._deathMagicTimer >= DEATH_MAGIC_DELAY then
            self._deathMagicTimer = nil
            self._proxy:ApplyMagic(self._uuid, self._uuid, DEATH_MAGIC_ID, 1)
        end
    end

    self:_UpdateBornEffect()
    self:_UpdateCounterValue(dt)
    self:_UpdateThreatTargetMagic()
    self:_UpdateThreatDebug(dt)

    if self:_UpdateShieldSkill() then
        return
    end
end

function XChar9901:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XChar9901:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if not isPlayer then
        return
    end

    self:_AddInitialPlayerThreat(npcUUID)
end

function XChar9901:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID, 1)
end

function XChar9901:OnNpcActionStateChange(npcUUID, prevState, nextState)
    Base.OnNpcActionStateChange(self, npcUUID, prevState, nextState)

    if npcUUID ~= self._uuid or prevState == ENpcAction.BeHit or nextState ~= ENpcAction.BeHit then
        return
    end

    self:_AddCounterValue()
end

function XChar9901:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    -- 暂时关闭：施放 9901004 后给技能目标添加 Magic
    -- self:_AddCastTargetMagics(skillId, targetId)

    if skillId == SHIELD_SKILL_ACTION_ID then
        self:_ResetShieldSkillState()
    end
end

-- 增益已由技能帧事件直接施加，暂时保留空接收入口，避免继承脚本调用失效。
---@param markerId number
function XChar9901:_ApplyMarkerSelfMagics(markerId)
    --[[
    local firstMagic, secondMagic
    if markerId == 9901358 then
        firstMagic, secondMagic = 9901353
    elseif markerId == 9901359 then
        firstMagic, secondMagic = 9901352
    elseif markerId == 9901360 then
        firstMagic, secondMagic = 9901354, 9901355
    else
        return
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, firstMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, secondMagic, 1)
    ]]
end

function XChar9901:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffId)

    if npcUUID ~= self._uuid then
        return
    end

    -- 每次获得预警标记，6秒后由自身施加后续效果。
    if buffTableId == 9901361 then
        self._proxy:AddBuff(self._uuid, 9901362)
        self._proxy:AddBuff(self._uuid, 9901363)
        self._proxy:AddTimerTask(6, function()
            if self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 9901365, 1)
            end
        end)
    end

    if buffTableId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID and buffId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID then
        -- 暂时关闭标记转增益，保留破韧与其他 Buff 的事件处理。
        -- self:_ApplyMarkerSelfMagics(buffTableId)
        return
    end

    self:DeductBreakGauge()
end

function XChar9901:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNpcBrokenAfter(self, launcherUUID, targetUUID, magicId)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BROKEN_SELF_MAGIC_ID, 1)

    if not self:_IsTargetValid(launcherUUID) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, launcherUUID, BROKEN_ATTACKER_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, launcherUUID, 9901306, 1)
end

-- 非仇恨角色使用水平扇形判定；当前仇恨角色不受距离和角度限制。
function XChar9901:_CanAcceptCounter(counterNpcUU9901)
    if not self._proxy:CheckNpc(counterNpcUU9901) then
        return false
    end

    if counterNpcUU9901 == self._proxy:GetMaxThreatNpc(self._uuid) then
        return true
    end

    local selfPosition = self._proxy:GetNpcPosition(self._uuid)
    local counterPosition = self._proxy:GetNpcPosition(counterNpcUU9901)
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

    local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y)
    local forwardDot = dx * math.sin(yaw) + dz * math.cos(yaw)
    -- cos(60°) = 0.5；包含左右60°边界，容忍浮点舍入误差。
    return forwardDot >= math.sqrt(distanceSquared) * 0.5 - 0.000001
end

function XChar9901:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    if triggerNpcUUID ~= self._uuid then
        return
    end

    if not self:_CanAcceptCounter(counterNpcUUID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end

    local isSustain = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    local isLightCounter = GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Light, COUNTER_BLOCK_NORMAL_TAG })
    local isHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Heavy, COUNTER_BLOCK_PRECISE_TAG })
    local isInterrupt = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Interrupt })

    if isSustain or isLightCounter then
        self:AddCounterTriggerMagic(counterNpcUUID, LIGHT_COUNTER_MAGIC_IDS, false)
        -- Sustain保留原有弹刀表现，扣韧比例按玩家的弹刀或格挡类型选择。
        if isHeavyCounter and not isLightCounter then
            self:DeductBreakGauge(HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT)
        else
            self:DeductBreakGauge(LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT)
        end
        self:_HandleCounterBeHit()
        return
    end

    if isInterrupt and isHeavyCounter then
        self:AddCounterTriggerMagic(counterNpcUUID, HEAVY_COUNTER_SHARED_MAGIC_IDS, true)
        self:_HandleCounterBeHit()
        return
    end

    self:_HandleCounterBeHit()
end

function XChar9901:XNpcChangeProtectorArgs(launcherId, targetId, value, totalValue)
    Base.XNpcChangeProtectorArgs(self, launcherId, targetId, value, totalValue)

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

function XChar9901:Terminate()
    Base.Terminate(self)
    if self._uuid and self._uuid ~= 0 and self._proxy:CheckNpc(self._uuid) then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:RemoveFightTarget(self._uuid)
    end
end

function XChar9901:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    if npcUUID == self._uuid then
        self._deathMagicTimer = 0
    end
end

return XChar9901
