--v4
local Base = require("Common/XFightBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Break = ENpcBreakStateCondition.Break
local min = math.min
local max = math.max

-- 以GameplayTag.tab为准：自动生成枚举仍保留旧格挡路径。
local COUNTER_BLOCK_PRECISE_TAG = 133 -- Missile.Parry.Counter.Block.Precise
local COUNTER_BLOCK_NORMAL_TAG = 134 -- Missile.Parry.Counter.Block.Normal

---@class XChar9906 : FightBase
---@field _threatTargetUUID number 当前最高普通仇恨目标，仅随仇恨事件更新。
---@field _maxBreakGauge number|false 首次初始化缓存的最大韧性，false表示尚未读取。
---@field _counterBreakGaugeDeductPercent number 本次重弹刀扣韧百分比。
---@field _dashSkillTargetUUID number 本次冲刺的实际施法目标，0表示不再位移。
---@field _dashCachedEndPos table|false 本次冲刺的缓存终点，false表示尚未计算。
local XChar9906 = XDlcScriptManager.RegCharScript(9906, "XChar9906", Base)
local DEATH_MAGIC_DELAY = 1.25
local DEATH_MAGIC_ID = 9901369

-- 机制盾由技能0秒帧事件添加Buff 9903307：自身最大生命值10%；Lua仅检测破盾。
local SHIELD_SKILL_ACTION_ID = 9906008
local DASH_SKILL_ACTION_ID = 9906007
local DASH_SKILL_TARGET_BB_KEY = 990600701
local SKILL_TARGET_MAGIC_ID = 9901349
local MAGIC_TRIGGER_SKILL_ID = 9906004
local SHIELD_BREAK_MAGIC_ID = 9901338
local BREAK_GAUGE_DEDUCT_MAGIC_ID = 9901334
local HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT = 70
local LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT = 10
local SHIELD_BREAK_GAUGE_DEDUCT_PERCENT = 70
local COUNTER_ACCEPT_RADIUS = 5 -- 固定5m，不随模型缩放
local COUNTER_SKILL_BREAK_GAUGE_DEDUCT_PERCENTS = {
    [9906005] = 35,
}
local BROKEN_ATTACKER_MAGIC_ID = 9901310
local BROKEN_SELF_MAGIC_ID = 9901310
local COUNTER_MISSILE_LAUNCH_ID = 9901126
local COUNTER_MISSILE_ID = 9901227
local LIGHT_COUNTER_MISSILE_ID = 9901232
local COUNTER_SHARED_MAGIC_ID = 9901310
local INITIAL_PLAYER_THREAT_VALUE = 1
local COUNTER_INITIAL_VALUE = 0
local COUNTER_VALUE_THRESHOLD = 100
local COUNTER_VALUE_PER_HIT = 10
local COUNTER_VALUE_RESET_INTERVAL = 1.2
local COUNTER_TRIGGER_MAGIC_ID = 9901348
local THREAT_TRIGGER_SOURCE_MAGIC_ID = 105257
local THREAT_TARGET_MAGIC_ID = 9901349
local FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID = 9901351
local BORN_EFFECT_MAGIC_ID = 9901344
local SKILL_DASH_DELAY = 1.1
local SKILL_DASH_DURATION = 1.5
local SKILL_DASH_UPDATE_INTERVAL = 0.05
local SKILL_DASH_TARGET_OFFSET = 3
local SKILL_DASH_MIN_DISTANCE = 3
local SKILL_DASH_END_POS_SMOOTH_RATIO = 0.5
local CAST_TARGET_MAGIC_IDS = {
    9901327,
    9901328,
}
local LIGHT_COUNTER_MAGIC_IDS = {
    9901329,
    9901357,
}
local HEAVY_COUNTER_SHARED_MAGIC_IDS = {}

---@param proxy XDlcCSharpFuncs
function XChar9906:Ctor(proxy)
    Base.Ctor(self, proxy)
    self._maxBreakGauge = false
    self._deathMagicTimer = nil

    self._threatTargetUUID = 0
    self._dashSkillCasting = false
    self._dashSkillTargetUUID = 0
    self._dashSkillTimer = 0
    self._dashMoveTimer = 0
    self._dashUpdateTimer = 0
    self._dashCachedEndPos = false
    self._dashCachedMoveSpeed = 0
    self._shieldSkillCasting = false
    self._shieldSkillHadProtector = false
    self._lastShieldDamageAttacker = 0
    self._bornEffectPlayed = false
    self._counterInitialValue = COUNTER_INITIAL_VALUE
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueThreshold = COUNTER_VALUE_THRESHOLD
    self._counterValueResetTimer = 0
    self._counterBreakGaugeDeductPercent = HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT
    self._threatTargetMagicActive = false
    self._threatTargetMagicApplied = false
end

---@param isGainControl boolean 是否恢复控制权。
---@return nil
function XChar9906:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY)
    self:ResetSkillDashState(false)

    if isGainControl and self._proxy:CheckNpcCurrentAction(self._uuid, DASH_SKILL_ACTION_ID) and not self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        local hasTarget, targetUUID = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY)
        if hasTarget and self:_IsTargetValid(targetUUID) then
            self._dashSkillTargetUUID = targetUUID
            local hasElapsedTime, elapsedTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
            if hasElapsedTime then
                self._dashSkillCasting = true
                self._dashSkillTimer = max(elapsedTime, 0)
                self._dashMoveTimer = min(max(elapsedTime - SKILL_DASH_DELAY, 0), SKILL_DASH_DURATION)
            end
        else
            self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY, 0)
        end
    else
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY, 0)
    end
end

function XChar9906:Init()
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

function XChar9906:_AddInitialPlayerThreat(npcUUID)
    if not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(npcUUID) then
        return
    end

    self._proxy:AddThreat(self._uuid, npcUUID, 0, INITIAL_PLAYER_THREAT_VALUE)
end

---@return nil
function XChar9906:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- Init与GainControl共用此入口，每个脚本实例只读取一次最大韧性。
    if self._maxBreakGauge == false then
        self._maxBreakGauge = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, ENpcAttrib.BreakGauge)
    end
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcHurtProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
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
    XLog.Debug("[9906 ShieldBreakDebug] 护盾破裂调试事件注册完成, npcUUID=" .. tostring(self._uuid))
end

function XChar9906:_ResetCounterValue()
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueResetTimer = 0
end

function XChar9906:_AddCounterValue()
    self._counterCurrentValue = self._counterCurrentValue + COUNTER_VALUE_PER_HIT
    self._counterValueResetTimer = 0

    if self._counterCurrentValue < self._counterValueThreshold then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, COUNTER_TRIGGER_MAGIC_ID, 1)
    self:_ResetCounterValue()
end

---@param dt number
function XChar9906:_UpdateCounterValue(dt)
    if self._counterCurrentValue == self._counterInitialValue then
        return
    end

    self._counterValueResetTimer = self._counterValueResetTimer + dt
    if self._counterValueResetTimer >= COUNTER_VALUE_RESET_INTERVAL then
        self:_ResetCounterValue()
    end
end

---@param clearSavedTarget boolean|nil 是否清理重连用目标，默认清理；取消控制权时保留。
---@return nil
function XChar9906:ResetSkillDashState(clearSavedTarget)
    if clearSavedTarget ~= false and self._dashSkillTargetUUID ~= 0 then
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY, 0)
    end
    self._dashSkillTargetUUID = 0
    self._dashSkillCasting = false
    self._dashSkillTimer = 0
    self._dashMoveTimer = 0
    self._dashUpdateTimer = 0
    self._dashCachedEndPos = false
    self._dashCachedMoveSpeed = 0
end

function XChar9906:_ResetShieldSkillState()
    self._shieldSkillCasting = false
    self._shieldSkillHadProtector = false
end

---@return nil
function XChar9906:BreakShieldSkill()
    -- self._proxy:AbortAction(self._uuid, true)
    self._proxy:AddBuff(self._uuid, SHIELD_BREAK_MAGIC_ID)
    self:DeductBreakGauge(SHIELD_BREAK_GAUGE_DEDUCT_PERCENT)
    self:_ResetShieldSkillState()
end

---@param deductPercent number|nil 扣除缓存最大韧性的百分比，省略时使用当前重弹刀比例。
function XChar9906:DeductBreakGauge(deductPercent)
    local currentBreakGauge = self._proxy:GetNpcBreakGauge(self._uuid)
    local deductValue = self._maxBreakGauge * (deductPercent or self._counterBreakGaugeDeductPercent) // 100
    local resultBreakGauge = currentBreakGauge - deductValue

    if resultBreakGauge <= 0 then
        self._proxy:SetNpcBreakGaugeOptimise(self._uuid, 0, Break)
        return
    end

    self._proxy:SetNpcBreakGaugeOptimise(self._uuid, resultBreakGauge, Break)
end

---@param targetNpcUUID number
---@param magicIds table<number, number>
function XChar9906:_ApplyCounterMagics(targetNpcUUID, magicIds)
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
---@param breakGaugeDeductPercent number|nil
function XChar9906:AddCounterTriggerMagic(counterNpcUUID, magicIds, addExtraBreakGaugeMagic, breakGaugeDeductPercent)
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
            self._counterBreakGaugeDeductPercent = breakGaugeDeductPercent or HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT
            self._proxy:AddBuff(self._uuid, BREAK_GAUGE_DEDUCT_MAGIC_ID)
            self._counterBreakGaugeDeductPercent = HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT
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

---@param targetNpcUUID number
function XChar9906:_ApplyShieldBreakAttackerMagics(targetNpcUUID)
    XLog.Debug("[9906 ShieldBreakDebug] 尝试给破盾攻击者添加Magic, targetNpcUUID=" .. tostring(targetNpcUUID))

    if targetNpcUUID == self._uuid then
        XLog.Debug("[9906 ShieldBreakDebug] 目标是9906自身，取消添加Magic")
        return
    end

    if not self._proxy:CheckNpc(targetNpcUUID) then
        XLog.Debug("[9906 ShieldBreakDebug] 攻击者NPC无效，取消添加Magic")
        return
    end

    -- 破盾攻击者保留原有效果，不随弹刀共享列表调整。
    for _, magicId in ipairs({9901306, 9901337, 9901335}) do
        XLog.Debug("[9906 ShieldBreakDebug] 给攻击者添加Magic=" .. tostring(magicId))
        self._proxy:AddBuff(targetNpcUUID, magicId)
    end
end

---@param npcUUID number
---@return boolean
function XChar9906:_IsPlayerNpc(npcUUID)
    for _, playerNpcUUID in pairs(self._proxy:GetPlayerNpcList()) do
        if playerNpcUUID == npcUUID then
            return true
        end
    end

    return false
end

---@param skillId number
---@param targetNpcId number
function XChar9906:_AddCastTargetMagics(skillId, targetNpcId)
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

---@param npcId number
---@return boolean
function XChar9906:_IsTargetValid(npcId)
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
function XChar9906:SelectNearestPlayerThreatTarget(excludedNpcUUID)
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
function XChar9906:OnNpcAddThreat(npcUUID, targetUUID, threat)
    Base.OnNpcAddThreat(self, npcUUID, targetUUID, threat)

    if npcUUID ~= self._uuid then
        return
    end

    -- 仇恨值与排序已更新；只缓存目标ID，不扫描玩家或改变正常仇恨排序。
    self._threatTargetUUID = self._proxy:GetMaxThreatValueNpc(self._uuid)
end

---@param npcUUID number 仇恨列表所属Npc的UUID。
---@param targetUUID number 已从仇恨列表移除的目标UUID。
function XChar9906:OnNpcRemoveThreat(npcUUID, targetUUID)
    Base.OnNpcRemoveThreat(self, npcUUID, targetUUID)

    if npcUUID ~= self._uuid or self._threatTargetUUID == 0 or targetUUID ~= self._threatTargetUUID then
        return
    end

    -- 移除事件在列表修改后同步派发；用移除前缓存判断是否真正丢失当前目标。
    self:SelectNearestPlayerThreatTarget(targetUUID)
end

---@param npcUUID number 仇恨列表所属Npc的UUID。
function XChar9906:OnNpcClearThreatList(npcUUID)
    Base.OnNpcClearThreatList(self, npcUUID)

    if npcUUID ~= self._uuid or self._threatTargetUUID == 0 then
        return
    end

    self:SelectNearestPlayerThreatTarget(self._threatTargetUUID)
end

function XChar9906:_UpdateThreatTargetMagic()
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

function XChar9906:_UpdateBornEffect()
    if self._bornEffectPlayed then
        return
    end

    if not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Born) then
        return
    end

    self._bornEffectPlayed = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, BORN_EFFECT_MAGIC_ID, 1)
end

---@param selfPos UnityEngine.Vector3
---@param targetPos UnityEngine.Vector3
---@return UnityEngine.Vector3
function XChar9906:_CalcSkillDashEndPos(selfPos, targetPos)
    local deltaX = selfPos.x - targetPos.x
    local deltaZ = selfPos.z - targetPos.z
    local distance = math.sqrt(deltaX * deltaX + deltaZ * deltaZ)

    if distance <= 0.001 then
        return {
            x = selfPos.x,
            y = selfPos.y,
            z = selfPos.z,
        }
    end

    local ratio = SKILL_DASH_TARGET_OFFSET / distance
    return {
        x = targetPos.x + deltaX * ratio,
        y = selfPos.y,
        z = targetPos.z + deltaZ * ratio,
    }
end

---@param currentPos UnityEngine.Vector3
---@param targetPos UnityEngine.Vector3
---@param moveDistance number
---@return UnityEngine.Vector3
function XChar9906:_MoveTowardsPosition(currentPos, targetPos, moveDistance)
    local deltaX = targetPos.x - currentPos.x
    local deltaY = targetPos.y - currentPos.y
    local deltaZ = targetPos.z - currentPos.z
    local distance = math.sqrt(deltaX * deltaX + deltaY * deltaY + deltaZ * deltaZ)

    if distance <= 0.001 or moveDistance >= distance then
        return {
            x = targetPos.x,
            y = targetPos.y,
            z = targetPos.z,
        }
    end

    local ratio = moveDistance / distance
    return {
        x = currentPos.x + deltaX * ratio,
        y = currentPos.y + deltaY * ratio,
        z = currentPos.z + deltaZ * ratio,
    }
end

---@param fromPos UnityEngine.Vector3
---@param toPos UnityEngine.Vector3
---@param ratio number
---@return UnityEngine.Vector3
function XChar9906:_LerpPosition(fromPos, toPos, ratio)
    return {
        x = fromPos.x + (toPos.x - fromPos.x) * ratio,
        y = fromPos.y + (toPos.y - fromPos.y) * ratio,
        z = fromPos.z + (toPos.z - fromPos.z) * ratio,
    }
end

---@param dt number
---@return boolean
function XChar9906:UpdateSkillDash(dt)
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
        self._dashCachedEndPos = false
        self._dashCachedMoveSpeed = 0
    end

    self._dashSkillTimer = self._dashSkillTimer + dt
    if self._dashSkillTimer < SKILL_DASH_DELAY then
        return true
    end

    if self._dashMoveTimer >= SKILL_DASH_DURATION then
        return true
    end

    -- 位移只跟随本次施法目标；目标失效后不重新选仇恨目标。
    local targetNpcId = self._dashSkillTargetUUID
    if not self:_IsTargetValid(targetNpcId) then
        self._dashSkillTargetUUID = 0
        self._dashCachedEndPos = false
        self._dashCachedMoveSpeed = 0
        self._dashMoveTimer = SKILL_DASH_DURATION
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY, 0)
        self._proxy:NpcStopMove(self._uuid)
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
    if not self._dashCachedEndPos or self._dashUpdateTimer >= SKILL_DASH_UPDATE_INTERVAL then
        self._dashUpdateTimer = 0

        local rawDashEndPos = self:_CalcSkillDashEndPos(currentPos, targetPos)
        if self._dashCachedEndPos then
            self._dashCachedEndPos = self:_LerpPosition(self._dashCachedEndPos, rawDashEndPos, SKILL_DASH_END_POS_SMOOTH_RATIO)
        else
            self._dashCachedEndPos = rawDashEndPos
        end

        local remainTime = max(SKILL_DASH_DURATION - self._dashMoveTimer, SKILL_DASH_UPDATE_INTERVAL)
        local dashDistance = self._proxy:CalcNpcDistanceWitchPos(self._uuid, self._dashCachedEndPos.x, self._dashCachedEndPos.y, self._dashCachedEndPos.z)
        self._dashCachedMoveSpeed = dashDistance / remainTime
    end

    local moveDistance = self._dashCachedMoveSpeed * dt
    local nextPos = self:_MoveTowardsPosition(currentPos, self._dashCachedEndPos, moveDistance)
    self._proxy:SetNpcPosition(self._uuid, nextPos, false)

    self._dashMoveTimer = min(self._dashMoveTimer + dt, SKILL_DASH_DURATION)
    return true
end

---@return boolean
function XChar9906:_UpdateShieldSkill()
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
function XChar9906:Update(dt)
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

    if self:_UpdateShieldSkill() then
        return
    end

    if self:UpdateSkillDash(dt) then
        return
    end
end

function XChar9906:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XChar9906:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if not isPlayer then
        return
    end

    self:_AddInitialPlayerThreat(npcUUID)
end

function XChar9906:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID, 1)
end

function XChar9906:OnNpcActionStateChange(npcUUID, prevState, nextState)
    Base.OnNpcActionStateChange(self, npcUUID, prevState, nextState)

    if npcUUID ~= self._uuid or prevState == ENpcAction.BeHit or nextState ~= ENpcAction.BeHit then
        return
    end

    self:_AddCounterValue()
end

---@param skillId number 技能动作ID。
---@param launcherId number 施法者UUID。
---@param targetId number 本次实际施法目标UUID。
---@param targetSceneObjId number 目标场景物件ID。
---@param isAbort boolean 是否中止。
---@return nil
function XChar9906:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if skillId == DASH_SKILL_ACTION_ID then
        self:ResetSkillDashState()
        if not isAbort and self:_IsTargetValid(targetId) then
            self._dashSkillTargetUUID = targetId
            self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY, targetId)
            self._proxy:ApplyMagic(self._uuid, targetId, SKILL_TARGET_MAGIC_ID, 1)
        else
            self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, DASH_SKILL_TARGET_BB_KEY, 0)
        end
    end

    -- self:_AddCastTargetMagics(skillId, targetId)

    if skillId == SHIELD_SKILL_ACTION_ID then
        self:_ResetShieldSkillState()
    end
end

---@param skillActionId number 退出的技能动作ID。
---@param launcherId number 施法者UUID。
---@param targetId number 本次实际施法目标UUID。
---@param targetSceneObjId number 目标场景物件ID。
---@param isAbort boolean 是否中止。
---@return nil
function XChar9906:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    -- 退出事件派发前当前动作已清空；若其他回调已开始新一轮冲刺，不清理新目标。
    if launcherId == self._uuid and skillActionId == DASH_SKILL_ACTION_ID and not self._proxy:CheckNpcCurrentAction(self._uuid, DASH_SKILL_ACTION_ID) then
        self:ResetSkillDashState()
    end
end

-- 增益已由技能帧事件直接施加，暂时保留空接收入口，避免继承脚本调用失效。
---@param markerId number
function XChar9906:_ApplyMarkerSelfMagics(markerId)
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

function XChar9906:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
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

function XChar9906:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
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
function XChar9906:_CanAcceptCounter(counterNpcUU9906)
    if not self._proxy:CheckNpc(counterNpcUU9906) then
        return false
    end

    if counterNpcUU9906 == self._proxy:GetMaxThreatNpc(self._uuid) then
        return true
    end

    local selfPosition = self._proxy:GetNpcPosition(self._uuid)
    local counterPosition = self._proxy:GetNpcPosition(counterNpcUU9906)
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

function XChar9906:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    if triggerNpcUUID ~= self._uuid then
        return
    end

    if not self:_CanAcceptCounter(counterNpcUUID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end

    local success, counteredSkillActionId = self._proxy:GetMissileActionId(triggerMissileUUID)
    if not success or counteredSkillActionId == 0 then
        success, counteredSkillActionId = self._proxy:TryGetCurrentAction(triggerNpcUUID)
    end
    local breakGaugeDeductPercent = COUNTER_SKILL_BREAK_GAUGE_DEDUCT_PERCENTS[counteredSkillActionId] or HEAVY_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT

    local isSustain = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    local isLightCounter = GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Light, COUNTER_BLOCK_NORMAL_TAG })
    local isHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Heavy, COUNTER_BLOCK_PRECISE_TAG })
    local isInterrupt = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Interrupt })

    if isSustain or isLightCounter then
        self:AddCounterTriggerMagic(counterNpcUUID, LIGHT_COUNTER_MAGIC_IDS, false)
        -- Sustain保留原有弹刀表现，扣韧比例按玩家的弹刀或格挡类型选择。
        if isHeavyCounter and not isLightCounter then
            self:DeductBreakGauge(breakGaugeDeductPercent)
        else
            self:DeductBreakGauge(LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_PERCENT)
        end
        return
    end

    if isInterrupt and isHeavyCounter then
        self:AddCounterTriggerMagic(counterNpcUUID, HEAVY_COUNTER_SHARED_MAGIC_IDS, true, breakGaugeDeductPercent)
    end
end

function XChar9906:BeforeDamageCalc(eventArgs)
    Base.BeforeDamageCalc(self, eventArgs)

    if eventArgs.Target ~= self._uuid then
        return
    end

    XLog.Debug("[9906 ShieldBreakDebug] 收到伤害计算事件, launcher=" .. tostring(eventArgs.Launcher)
        .. ", target=" .. tostring(eventArgs.Target))

    if not self:_IsPlayerNpc(eventArgs.Launcher) then
        XLog.Debug("[9906 ShieldBreakDebug] 伤害来源不是玩家NPC，未缓存")
        return
    end

    self._lastShieldDamageAttacker = eventArgs.Launcher
    XLog.Debug("[9906 ShieldBreakDebug] 已缓存玩家攻击者=" .. tostring(self._lastShieldDamageAttacker))
end

function XChar9906:XNpcHurtProtectorArgs(launcherId, targetId, value, totalValue)
    Base.XNpcHurtProtectorArgs(self, launcherId, targetId, value, totalValue)

    if targetId ~= self._uuid then
        return
    end

    XLog.Debug("[9906 ShieldBreakDebug] 护盾受击, launcherId=" .. tostring(launcherId)
        .. ", value=" .. tostring(value)
        .. ", totalValue=" .. tostring(totalValue)
        .. ", cachedAttacker=" .. tostring(self._lastShieldDamageAttacker))

    if totalValue > 0 then
        return
    end

    XLog.Debug("[9906 ShieldBreakDebug] 护盾已归零，准备给缓存攻击者添加Magic")
    self:_ApplyShieldBreakAttackerMagics(self._lastShieldDamageAttacker)
    self._lastShieldDamageAttacker = 0
end

function XChar9906:XNpcChangeProtectorArgs(launcherId, targetId, value, totalValue)
    Base.XNpcChangeProtectorArgs(self, launcherId, targetId, value, totalValue)

    if targetId ~= self._uuid then
        return
    end

    XLog.Debug("[9906 ShieldBreakDebug] 护盾值变化, launcherId=" .. tostring(launcherId)
        .. ", value=" .. tostring(value)
        .. ", totalValue=" .. tostring(totalValue))

    if not self._shieldSkillCasting and not self._proxy:CheckNpcCurrentAction(self._uuid, SHIELD_SKILL_ACTION_ID) then
        XLog.Debug("[9906 ShieldBreakDebug] 当前不在护盾技能状态，跳过破盾处理")
        return
    end

    if totalValue > 0 then
        self._shieldSkillCasting = true
        self._shieldSkillHadProtector = true
        return
    end

    if self._shieldSkillHadProtector and totalValue <= 0 then
        XLog.Debug("[9906 ShieldBreakDebug] 确认护盾被击破")
        self:BreakShieldSkill()
    end
end

---@return nil
function XChar9906:CancelControl()
    Base.CancelControl(self)
    -- 只清理本地缓存，保留已同步目标供新控制端恢复。
    self:ResetSkillDashState(false)
end

---@return nil
function XChar9906:Terminate()
    Base.Terminate(self)
    self:ResetSkillDashState(false)
    if self._uuid and self._uuid ~= 0 and self._proxy:CheckNpc(self._uuid) then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:RemoveFightTarget(self._uuid)
    end
end

function XChar9906:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    if npcUUID == self._uuid then
        self._deathMagicTimer = 0
    end
end

return XChar9906
