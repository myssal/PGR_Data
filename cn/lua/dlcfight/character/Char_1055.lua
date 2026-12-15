---@diagnostic disable: param-type-mismatch, unnecessary-if, undefined-field
---@type Char_R5LivBase
local Base = require("Character/Char_R5LivBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local MultiParryAction = 1055042

---@class XCharR5LivH : Char_R5LivBase
local XCharR5LivH = XDlcScriptManager.RegCharScript(1055, "XCharR5LivH", Base)

-- 飞刃沿用种花的 1 米射线抬高及墙内退距；局部探测容差小于抬高量，能识别导航未命中时的原值。
local BLADE_PROBE_HEIGHT = 1
local BLADE_WALL_INSET = 1
local BLADE_SURFACE_TOLERANCE = 0.5

local ExButtonEffectStep = {
    Inactive = 0,
    WaitEnergy48 = 1,
    WaitEnergy49 = 2,
    Core = 3,
}

-- 默认技能组初始化完成后，同步圈内、闪避和二阶段按钮特效。
function XCharR5LivH:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:RestoreFlyingBladeNpcRecords(isGainControl)
    self:PrintFlyingBladeRebootDebug("ScriptInit", "diagnostic=v1 isGainControl=" .. tostring(isGainControl))
    self:SyncCircleSkillButtonEffects(self._proxy:CheckBuffByKind(self._uuid, self._circleEmpowerBuff))
    self:SyncDodgeEnergyButtonEffect()
    self:SyncEmptyDodgeEnergyButtonEffect()
    self:RestoreExStageButtonEffects()
end

-- 被弹刀方同步确认多人强弹刀成功后，播放角力反馈后撤动作。
function XCharR5LivH:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end

    if not self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy)
        or not GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_MultiInteract }) then
        return
    end

    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastAction(self._uuid, MultiParryAction)
end

-- 注入 1055 的蓄力、飞刃、导电、按钮特效与各操作键技能组配置。
function XCharR5LivH:InitR5LivChildConfig()
    self._circleSkillButtonEffectBuffs = { 105501233, 105501234 }
    self._circleAttackButtonEffectBuff = 105501236
    self._circleAttackButtonEffectMinBladeCount = 2
    self._emptyDodgeEnergyButtonEffectBuff = 105501252
    self._normalDodgeEnergyAttrib = ENpcAttrib.DodgeEnergy
    self._fullDodgeEnergyButtonEffectBuff = 105501235
    self._dodgeButtonEffectEnergyAttrib = ENpcAttrib.CustomEnergyGroup4
    self._exStageButtonEffectEnergy48Attrib = ENpcAttrib.CustomEnergyGroup1
    self._exStageButtonEffectEnergy49Attrib = ENpcAttrib.CustomEnergyGroup2
    self._exStageButtonEffectEnergyThreshold = 100
    self._exStageButtonEffectBuffs = {
        [ExButtonEffectStep.WaitEnergy48] = { 105501240, 105501241 },
        [ExButtonEffectStep.WaitEnergy49] = { 105501239 },
        [ExButtonEffectStep.Core] = { 105501237, 105501238 },
    }
    -- 重新获得控制权时保留本轮已经达到的提示步骤。
    self._exStageButtonEffectStep = self._exStageButtonEffectStep or ExButtonEffectStep.Inactive

    self._atk5ChargeId = 1055005
    self._atk5ExChargeId = 1055025
    self._atk5ExShootId = 1055026
    self._atk1ToAtk2OffsetBuff = 105501117
    self._atk2ToAtk3OffsetBuff = 105501118
    self._atk3ToAtk4OffsetBuff = 105501119
    self._skillToAtk4OpenBuff = 105501107
    self._offsetBuffIds = {
        self._atk1ToAtk2OffsetBuff,
        self._atk2ToAtk3OffsetBuff,
        self._atk3ToAtk4OffsetBuff,
    }
    self._maxChargeLv = 2
    self._atk5ChargeLv1Buff = 105501102
    self._atk5ChargeLv2Buff = 105501111
    self._atk5ChargeEffectBuff0 = 105501212
    self._atk5ChargeEffectBuff1 = 105501201
    self._atk5ChargeEffectBuff2 = 105501202
    self._atk5ChargeLvUpEffectBuff1 = 105501213
    self._atk5ChargeLvUpEffectBuff2 = 105501214
    -- 普攻5蓄力镜头暂未接入运行逻辑，仅保留配表 ID 备查。
    -- self._atk5ChargeCamBuffL0a = 105501440
    -- self._atk5ChargeCamBuffL0b = 105501441
    -- self._atk5ChargeCamBuffL1a = 105501442
    -- self._atk5ChargeCamBuffL1b = 105501443
    -- self._atk5ChargeCamBuffL2a = 105501425
    -- self._atk5ChargeCamBuffL2b = 105501426
    -- self._atk5ChargeCamBuffRightA = 105501460
    -- self._atk5ChargeCamBuffRightB = 105501461
    -- skill1 伤害锚点流程在 Char_R5LivBase；1055 只注入普通/EX 伤害子弹 ID。
    self._sk1DamageNormalMisId = 105500722
    self._sk1DamageExMisId = 105500723
    self._atk5ChargeShakeMagicLv1 = 105501607
    self._atk5ChargeShakeMagicLv2 = 105501608
    self._atk5ChargeExtraShakeMagicLv1 = 105501635
    self._atk5ChargeExtraShakeMagicLv2 = 105501636
    self._isClearingChargeState = false
    self._atk5ExShootLaunchId = 105500602
    self._atk5ExShootMisLv0 = 105500602
    self._atk5ExShootMisLv1 = 105500603
    self._atk5ExShootMisLv2 = 105500604

    self._storedChargeLv1Buff = 105501121
    self._storedChargeLv2Buff = 105501122
    self._conductLvBuffs = { 105501133, 105501134, 105501135, 105501136 }
    self._atk5ChargeFlyingBladeBuff1 = 105501219
    self._atk5ChargeFlyingBladeBuff2 = 105501220
    self._phase2DamageBuffByFlyingBlade = 105501120
    self._normalEnergyBuff = 105501328
    self._debugAddBuffId = 105501327
    self._applyNormalEnergyOnEnterEx = true

    self._flyingBladeNpcId = 1062
    self._flyingBladeNpcMinRandomRadius = 10
    self._flyingBladeNpcRandomRadius = 20
    self._flyingBladeNpcSpawnCandidateCount = 12
    self._flyingBladeNpcMinSpawnDistance = 4
    self._flyingBladeEnergyAddBuff = 105501325
    self._flyingBladeEnergySubBuff = 105501326
    self._flyingBladeEnergyAttrib = 50
    self._flyingBladeNpcMaxCount = 4
    -- 同步四个生成顺序槽位，控制权切换后仍能找到原有飞刃。
    self._flyingBladeNpcBBKeys = { 10550001, 10550002, 10550003, 10550004 }
    self._flyingBladeDurationBuff = 106201009
    self._flyingBladeOverflowTalentBuff = 105501719
    self._flyingBladeOverflowMisLaunchId = 105509904
    self._flyingBladeOverflowMisId = 105509909
    self._flyingBladeOverflowMaxTalentLevel = 5
    self._skill1ExExtraFlyingBladeTalentBuff = 105501722
    self._skill1ExExtraFlyingBladeActionIds = {
        [1055016] = true,
        [1055017] = true,
        [1055018] = true,
        [1055019] = true,
    }
    self._skill1ExExtraFlyingBladeChancePerTalentLevel = 10
    self._skill1ExExtraFlyingBladeMaxTalentLevel = 5
    self._flyingBladeNpcList = {}
    self._flyingBladeNpcQueue = {}
    self._fullChainTalentBuff = 105501710
    self._fullChainSceneCircleTalentBuff = 105501710
    self._fullChainSceneCircleMisId = 105500905
    self._isFullChainHyperComputeActive = false

    self._linkEffectFlyingBladeJoint = "Bip001"

    self._skillGroups = {
        atk = 105501,
        skill1 = 105502,
        skill2 = 105503,
        skill2Ex1 = 105517,
        skill2Ex2 = 105513,
        skill3 = 105504,
        skill3_2 = 105515,
        skill4 = 105505,
        dash = 105506,
        skill1Ex = 105507,
        core1 = 105508,
        core2 = 105509,
    }
end

-- 额外监听受击动作及按钮相关能量，维护飞刃消耗和按钮特效。
function XCharR5LivH:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcActionStateChange)
    -- 事件注册早于 ScriptInit，直接使用枚举，避免读取尚未初始化的子类配置。
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup4)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.DodgeEnergy)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup1)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup2)
end

-- 重启飞刃诊断：记录原始事件到达和 Base 分发返回，不在角色层改写事件路由。
function XCharR5LivH:HandleEvent(eventType, eventArgs)
    local isRebootDebugEvent = eventArgs.NpcId == self._uuid
        and (eventType == EWorldEvent.NpcWaitRevive
            or eventType == EWorldEvent.NpcRevive
            or eventType == EWorldEvent.NpcDie)
    if isRebootDebugEvent then
        self:PrintFlyingBladeRebootDebug("HandleEvent.enter", string.format(
            "event=%s npc=%s ReviveType=%s ReviveId=%s legacyWaitReboot=%s",
            tostring(eventType), tostring(eventArgs.NpcId), tostring(eventArgs.ReviveType),
            tostring(eventArgs.ReviveId), tostring(EWorldEvent.NpcWaitReboot)))
    end

    Base.HandleEvent(self, eventType, eventArgs)

    if isRebootDebugEvent then
        self:PrintFlyingBladeRebootDebug("HandleEvent.return", "event=" .. tostring(eventType))
    end
end

function XCharR5LivH:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid then
        return
    end

    if attribId == self._dodgeButtonEffectEnergyAttrib then
        self:SyncDodgeEnergyButtonEffect()
    elseif attribId == self._normalDodgeEnergyAttrib then
        self:SyncEmptyDodgeEnergyButtonEffect()
    elseif attribId == self._exStageButtonEffectEnergy48Attrib
        or attribId == self._exStageButtonEffectEnergy49Attrib then
        self:SyncExStageButtonEffects()
    end
end

-- 1055 进入中断状态时清空蓄力；切入受击动作时消耗最早生成的一把飞刃。
function XCharR5LivH:OnNpcActionStateChange(npcUUID, prevState, nextState)
    Base.OnNpcActionStateChange(self, npcUUID, prevState, nextState)

    if npcUUID ~= self._uuid then
        return
    end

    if nextState == ENpcAction.Dying or nextState == ENpcAction.Revive
        or nextState == ENpcAction.Death or prevState == ENpcAction.Revive then
        self:PrintFlyingBladeRebootDebug("ActionStateChange", string.format(
            "prev=%s next=%s Dying=%s Revive=%s Death=%s", tostring(prevState), tostring(nextState),
            tostring(ENpcAction.Dying), tostring(ENpcAction.Revive), tostring(ENpcAction.Death)))
    end

    -- 首次进入受击、濒死、死亡或复活状态时清空蓄力；中断状态之间切换不重复清理。
    local wasInterrupted = prevState == ENpcAction.BeHit or prevState == ENpcAction.Dying
        or prevState == ENpcAction.Death or prevState == ENpcAction.Revive
    local isInterrupted = nextState == ENpcAction.BeHit or nextState == ENpcAction.Dying
        or nextState == ENpcAction.Death or nextState == ENpcAction.Revive
    if isInterrupted and not wasInterrupted then
        self:ClearChargeState()
    end

    if nextState ~= ENpcAction.BeHit then
        return
    end

    self:RemoveOneFlyingBladeOnEnterBeHit()
end

-- 1055 进入重启等待流程时清理全部飞刃，不等待 NpcDie 或重启完成。
function XCharR5LivH:OnSelfWaitReviveEvent()
    self:PrintFlyingBladeRebootDebug("OnSelfWaitRevive.enter")
    Base.OnSelfWaitReviveEvent(self)
    self:PrintFlyingBladeRebootDebug("OnSelfWaitRevive.baseReturned")

    self:RemoveAllFlyingBladesForPhase1Core()
    self:PrintFlyingBladeRebootDebug("OnSelfWaitRevive.cleanupReturned")
end

-- 进入 FC 时开启 710 场景圈选弹状态；首次进入且持有 710 时补满四把飞刃。
function XCharR5LivH:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    -- 710的三技能场景圈需要持续读取FC窗口；是否拥有710在选弹时单独判断。
    self._isFullChainHyperComputeActive = true

    -- 对应105501710：角色侧只复用飞刃生成/记录流程补足飞刃；CD与二阶段能量由Buff脚本处理。
    if isResume or not self._proxy:CheckBuffByKind(self._uuid, self._fullChainTalentBuff) then
        return
    end

    for _ = 1, self._flyingBladeNpcMaxCount do
        self:GenerateFlyingBladeNpcInRandomRange()
    end
end

-- FC 结束后关闭 710 的特殊场景圈选弹，已生成的场景圈仍按自身生命周期结束。
function XCharR5LivH:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._isFullChainHyperComputeActive = false
end

-- 自身动作开始后刷新闪避衔接，发射时消费蓄力，进入蓄力动作时转换飞刃储能。
function XCharR5LivH:OnNpcCastActionAfterEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionAfterEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    if self:IsDodgeSk(SkillId) then
        self:RefreshExistingOffsetBuffs()
    end

    if SkillId == self._atk5ShootId then
        self:ClearChargeState()
        return
    end

    if SkillId == self._atk5ChargeId or SkillId == self._atk5ExChargeId then
        self:OnR5LivChargeSkStarted(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    end
end

-- 蓄力被非发射动作打断时清空状态，并记录普攻4按键来源供长按分支校验。
function XCharR5LivH:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    if self._pendingAtk5AutoShootSourceId and SkillId ~= self._pendingAtk5AutoShootSourceId then
        self._pendingAtk5AutoShootActionId = nil
        self._pendingAtk5AutoShootSourceId = nil
    end

    if self:IsAtk5ChargeSk(self._lastEndedSkId) and not self:ShouldKeepChargeStateOnNextSk(SkillId) then
        self:ClearChargeState()
    end

    if SkillId == self._atk4Id or SkillId == self._atk4stId then
        self._AtkButtonCheck = self._proxy:GetSkillGroupLastHitId(self._uuid, self._skillGroups.atk)
    end
end

-- 对应105501710：FC期间持有710时，三技能场景效果圈固定替换为50米905，优先于106101705尺寸圈。
function XCharR5LivH:GetR5LivSceneCircleMisId()
    if not self._isFullChainHyperComputeActive then
        return nil
    end

    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._fullChainSceneCircleTalentBuff)
    if success and talentLevel and talentLevel > 0 then
        return self._fullChainSceneCircleMisId
    end

    return nil
end

-- 对应 1055 普攻 offset 衔接：闪避后刷新已有 offset Buff，使位移衔接效果继续生效。
function XCharR5LivH:RefreshExistingOffsetBuffs()
    if not self._offsetBuffIds then
        return
    end

    for _, buffId in ipairs(self._offsetBuffIds) do
        local stacks = self._proxy:GetBuffStacks(self._uuid, buffId) or 0
        if stacks > 0 then
            self._proxy:AddBuff(self._uuid, buffId)
        end
    end
end

-- 处理 1055 专属帧事件：蓄力输入、飞刃生成/清理，以及三类导电结算。
function XCharR5LivH:HandleR5LivChildKeyframeEvent(eventName, skillActionId, keyFrameId, skillId)
    -- 普攻4分流到普通/EX 蓄力，松开按键或蓄满时进入对应发射动作。
    if eventName == "atk4LongPressCheck" then
        if self._proxy:IsKeyHold(ENpcOperationKey.Attack) and self._proxy:GetSkillGroupLastHitId(self._uuid, self._skillGroups.atk) == self._AtkButtonCheck then
            self:CastAtk5ActionWithTargetFallback(self._atk5ShootId)
        end
        return true
    end

    if eventName == "atk4ExLongPressCheck" then
        if self._proxy:IsKeyHold(ENpcOperationKey.Attack) and self._proxy:GetSkillGroupLastHitId(self._uuid, self._skillGroups.atk) == self._AtkButtonCheck then
            self:CastAtk5ActionWithTargetFallback(self._atk5ExChargeId)
        end
        return true
    end

    if eventName == "atk5Loop" then
        self:AddChargeLv(1)
        if self:TryExecutePendingAtk5AutoShoot() then
            return true
        end
        -- 二级蓄力已自动进入发射时，不再用循环蓄力覆盖发射动作。
        if not self._pendingAtk5AutoShootActionId
            and self._proxy:CheckNpcCurrentAction(self._uuid, self._atk5ChargeId) then
            self:CastAtk5ActionWithTargetFallback(self._atk5ChargeId)
        end
        return true
    end

    if eventName == "atk5LongPressCheck" then
        -- 非零时间帧处理入场储能满蓄，避开动作开始回调的占用区。
        if self:TryExecutePendingAtk5AutoShoot() then
            return true
        end
        if not self._proxy:IsKeyHold(ENpcOperationKey.Attack) then
            self:CastAtk5ActionWithTargetFallback(self._atk5ShootId)
            self:ClearChargeState()
        end
        return true
    end

    if eventName == "atk5ExLongPressCheck" then
        if self:TryExecutePendingAtk5AutoShoot() then
            return true
        end
        if not self._proxy:IsKeyHold(ENpcOperationKey.Attack) then
            self:CastAtk5ActionWithTargetFallback(self._atk5ExShootId)
        end
        return true
    end

    if eventName == "atk5ExShoot" then
        self:ClearChargeState()
        return true
    end

    -- 飞刃生成受四把上限和天赋概率约束；进入二阶段时按 722 满级效果决定是否保留。
    if eventName == "bladeTrigger" then
        self:GenerateFlyingBladeNpcInRandomRange()
        return true
    end

    if eventName == "bladeTriggerEx" then
        self:TryGenerateSkill1ExExtraFlyingBlade(skillActionId)
        return true
    end

    -- 蓄力导电只取最近两把并储存蓄力；技能/核心导电使用全部飞刃结算层级或增伤。
    if eventName == "conductCharge" then
        self:AddLinksFromNearestFlyingBladesToSelf()
        return true
    end

    if eventName == "conductCore" then
        local conductCount = self:AddCoreLinksFromAllFlyingBladesToSelf()
        if conductCount > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._phase2DamageBuffByFlyingBlade, conductCount)
        end
        return true
    end

    if eventName == "cleanBlade" then
        if not self:ShouldPreserveFlyingBladesOnEnterEx() then
            self:RemoveAllFlyingBladesForPhase1Core()
        end
        return true
    end

    if eventName == "conductSkill" then
        local conductCount = self:AddLinksFromAllFlyingBladesToSelf()
        self:AddConductLvByFlyingBladeCount(conductCount)
        return true
    end

    return false
end

-- 自身圈内 Buff 同步技能和普攻特效；阶段标记维护二阶段提示的启动、延续和清理。
function XCharR5LivH:OnR5LivSelfAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end

    if buffId == self._circleEmpowerBuff then
        self:SyncCircleSkillButtonEffects(true)
    elseif buffId == self._skillToAtk4OpenBuff then
        self:SyncCircleAttackButtonEffect(self._proxy:CheckBuffByKind(self._uuid, self._circleEmpowerBuff))
    elseif buffId == self._normalBuff then
        self:SyncExStageButtonEffects(false)
    elseif buffId == self._exBuff or buffId == self._coreSkReadyBuff then
        self:SyncExStageButtonEffects(true)
    end
end

-- 圈内标记移除先清理按钮特效；飞刃持续时间和 EX 蓄力表现仍按原流程处理。
---@param casterNpcUUID integer
---@param npcUUID integer
---@param buffId integer
---@param buffKinds table<integer, integer>
---@param buffUUId integer
---@return boolean
function XCharR5LivH:OnR5LivRemoveBuffEventBeforeSelfGuard(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == self._circleEmpowerBuff then
        self:SyncCircleSkillButtonEffects(false)
        return false
    end

    if npcUUID == self._uuid and buffId == self._flyingBladeDurationBuff then
        self:RemoveAllFlyingBladesForDurationTimeout()
        return true
    end

    if npcUUID ~= self._uuid
        or self._isClearingChargeState
        or not self._proxy:CheckNpcCurrentAction(self._uuid, self._atk5ExChargeId) then
        return false
    end

    local chargeLv = self:GetCurrentChargeLv()
    if buffId == self._atk5ChargeEffectBuff0 and chargeLv == 0 then
        self:AddChargeLv(1)
    elseif buffId == self._atk5ChargeEffectBuff1 and chargeLv == 1 then
        self:AddChargeLv(1)
        -- EX自然蓄力升到二级：等级写入完成后直接发射，不再等待二级表现到期。
        self:TryExecutePendingAtk5AutoShoot()
    elseif buffId == self._atk5ChargeEffectBuff2 and chargeLv == 2 then
        self:TriggerAtk5ExJumpToShoot()
    end
    return false
end

-- 对应飞刃死亡：NPC 死亡时清掉飞刃记录，避免后续导电引用失效对象。
function XCharR5LivH:OnR5LivNpcDieEvent(npcUUID)
    self:RemoveFlyingBladeRecord(npcUUID)
end

-- 对应 atk5/atk5Ex 蓄力开始：把飞刃导电储能转成真实蓄力；EX 零级从零级表现开始计时。
function XCharR5LivH:OnR5LivChargeSkStarted(skillId)
    self:ConsumeStoredChargeLv()
    if skillId == self._atk5ExChargeId and self:GetCurrentChargeLv() == 0 then
        self._proxy:AddBuff(self._uuid, self._atk5ChargeEffectBuff0)
    end
end

-- 预留 1055 蓄力升阶表现扩展；当前飞刃蓄力表现未启用。
function XCharR5LivH:OnR5LivChargeLvChanged(oldLv, chargeLv, reachLv1, reachLv2)
end

-- 对应清蓄力状态：同步清理 1055 专属飞刃蓄力表现 Buff。
function XCharR5LivH:OnR5LivClearChargeStateExtra()
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeFlyingBladeBuff1)
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeFlyingBladeBuff2)
end

-----------------1055 专属逻辑-----------------

-- 对应重启清刃排查：统一记录入口、角色 UUID 和记录数，不修改飞刃状态。
function XCharR5LivH:PrintFlyingBladeRebootDebug(stage, detail)
    XLog.Warning(string.format("[1055BladeReboot] stage=%s self=%s recorded=%s listReady=%s %s",
        tostring(stage), tostring(self._uuid), tostring(self:GetRecordedFlyingBladeCountForDebug()),
        tostring(self._flyingBladeNpcList ~= nil), tostring(detail or "")))
end

-- 对应初始化/重获控制：恢复二阶段已推进的步骤，不能根据回落后的能量倒退。
function XCharR5LivH:RestoreExStageButtonEffects()
    if not self:IsExStage() then
        self:SyncExStageButtonEffects(false)
        return
    end

    local step = self._exStageButtonEffectStep
    if step ~= ExButtonEffectStep.WaitEnergy48
        and step ~= ExButtonEffectStep.WaitEnergy49
        and step ~= ExButtonEffectStep.Core then
        step = ExButtonEffectStep.WaitEnergy48
        -- 首次恢复时以最高已持有提示为准，核心提示缺一项时仍恢复核心步骤。
        for candidate = ExButtonEffectStep.Core, ExButtonEffectStep.WaitEnergy48, -1 do
            local hasEffect = false
            for _, buffId in ipairs(self._exStageButtonEffectBuffs[candidate]) do
                if self._proxy:CheckBuffByKind(self._uuid, buffId) then
                    hasEffect = true
                    break
                end
            end
            if hasEffect then
                step = candidate
                break
            end
        end
        self._exStageButtonEffectStep = step
    end

    self:SyncExStageButtonEffects(true)
end

-- 对应二阶段标记与属性 48/49 变化：提示互斥且只前进，回到一阶段才重置。
function XCharR5LivH:SyncExStageButtonEffects(isExStage)
    -- Base 初始化期间也可能产生 Buff 回调，配置完成后由 ScriptInit 统一恢复。
    if not self._exStageButtonEffectBuffs then
        return
    end

    local step = self._exStageButtonEffectStep or ExButtonEffectStep.Inactive
    if isExStage == false then
        step = ExButtonEffectStep.Inactive
    elseif isExStage == true and step == ExButtonEffectStep.Inactive then
        step = ExButtonEffectStep.WaitEnergy48
    end

    if step == ExButtonEffectStep.WaitEnergy48 then
        local value = self._proxy:GetNpcAttribValue(self._uuid, self._exStageButtonEffectEnergy48Attrib)
        if value >= self._exStageButtonEffectEnergyThreshold then
            step = ExButtonEffectStep.WaitEnergy49
        end
    end
    -- 长按普攻就绪后直接切换核心提示，并由下方互斥清理关闭二技能提示。
    if step == ExButtonEffectStep.WaitEnergy48
        or step == ExButtonEffectStep.WaitEnergy49 then
        local value = self._proxy:GetNpcAttribValue(self._uuid, self._exStageButtonEffectEnergy49Attrib)
        if value >= self._exStageButtonEffectEnergyThreshold then
            step = ExButtonEffectStep.Core
        end
    end
    self._exStageButtonEffectStep = step

    -- 先清掉所有非当前步骤资源，再补齐目标资源，避免切换时残留上一组特效。
    for candidate, buffIds in pairs(self._exStageButtonEffectBuffs) do
        if candidate ~= step then
            for _, buffId in ipairs(buffIds) do
                if self._proxy:CheckBuffByKind(self._uuid, buffId) then
                    self._proxy:RemoveBuff(self._uuid, buffId)
                end
            end
        end
    end
    local targetBuffs = self._exStageButtonEffectBuffs[step]
    if targetBuffs then
        for _, buffId in ipairs(targetBuffs) do
            if not self._proxy:CheckBuffByKind(self._uuid, buffId) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
            end
        end
    end
end

-- 对应圈内强化 Buff 获得、移除和初始化：同步技能和普攻按钮特效，不依赖角色阶段。
function XCharR5LivH:SyncCircleSkillButtonEffects(isActive)
    for _, buffId in ipairs(self._circleSkillButtonEffectBuffs) do
        local hasBuff = self._proxy:CheckBuffByKind(self._uuid, buffId)
        if isActive and not hasBuff then
            self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
        elseif not isActive and hasBuff then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
    self:SyncCircleAttackButtonEffect(isActive)
end

-- 对应进出圈、飞刃增减和技能1/2衔接普攻4窗口：offset 不触发强化提示，已触发后保留至特效 Buff 自身到期。
function XCharR5LivH:SyncCircleAttackButtonEffect(isInCircle)
    local bladeCount = 0
    if isInCircle and self._flyingBladeNpcList then
        -- 只读统计，避免调用会清理记录的 GetFlyingBladeCount 导致同步重入。
        for uuid, _ in pairs(self._flyingBladeNpcList) do
            if uuid and uuid ~= 0 and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
                bladeCount = bladeCount + 1
                if bladeCount >= self._circleAttackButtonEffectMinBladeCount then
                    break
                end
            end
        end
    end

    local isActive = isInCircle and bladeCount >= self._circleAttackButtonEffectMinBladeCount
    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, self._circleAttackButtonEffectBuff)
    if not isActive then
        if hasBuff then
            self._proxy:RemoveBuff(self._uuid, self._circleAttackButtonEffectBuff)
        end
        return
    end

    -- 已触发后不刷新持续时间，也不因衔接窗口消失而提前移除。
    if hasBuff then
        return
    end

    local hasAtk4Window = self._proxy:CheckBuffByKind(self._uuid, self._skillToAtk4OpenBuff)
    if not hasAtk4Window then
        return
    end

    -- 衔接窗口可能仍在普攻4动作中保留，只提示下一段普攻4，避免当前动作误触发。
    if self._proxy:CheckNpcCurrentAction(self._uuid, self._atk4Id)
        or self._proxy:CheckNpcCurrentAction(self._uuid, self._atk4stId) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, self._circleAttackButtonEffectBuff, 1)
end

-- 对应属性 51 变化和初始化：满能量时补加闪避按钮特效，降为未满时清理。
function XCharR5LivH:SyncDodgeEnergyButtonEffect()
    local value = self._proxy:GetNpcAttribValue(self._uuid, self._dodgeButtonEffectEnergyAttrib)
    local maxValue = self._proxy:GetNpcAttribMaxValue(self._uuid, self._dodgeButtonEffectEnergyAttrib)
    local isFull = maxValue > 0 and value >= maxValue
    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, self._fullDodgeEnergyButtonEffectBuff)
    if isFull and not hasBuff then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._fullDodgeEnergyButtonEffectBuff, 1)
    elseif not isFull and hasBuff then
        self._proxy:RemoveBuff(self._uuid, self._fullDodgeEnergyButtonEffectBuff)
    end
end

-- 普通闪避能量变化和初始化：为0时显示禁用提示，恢复后移除；不影响长按释放条件。
function XCharR5LivH:SyncEmptyDodgeEnergyButtonEffect()
    local value = self._proxy:GetNpcAttribValue(self._uuid, self._normalDodgeEnergyAttrib)
    local isEmpty = value == 0
    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, self._emptyDodgeEnergyButtonEffectBuff)
    if isEmpty and not hasBuff then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._emptyDodgeEnergyButtonEffectBuff, 1)
    elseif not isEmpty and hasBuff then
        self._proxy:RemoveBuff(self._uuid, self._emptyDodgeEnergyButtonEffectBuff)
    end
end

-- 对应 atk5/atk5Ex 蓄力动作切换：识别需要兜底清理的蓄力动作。
function XCharR5LivH:IsAtk5ChargeSk(skillId)
    return skillId == self._atk5ChargeId or skillId == self._atk5ExChargeId
end

-- 对应 atk5/atk5Ex 蓄力动作切换：只有进入发射动作时保留当前蓄力状态。
function XCharR5LivH:ShouldKeepChargeStateOnNextSk(skillId)
    return skillId == self._atk5ShootId or skillId == self._atk5ExShootId
end

-- 满二级自动发射：仅由非零时间帧或自然升阶完成入口调用，避免动作开始回调中重入。
-- 返回是否已尝试发射；调用方本次不再重复松键发射或循环蓄力。
function XCharR5LivH:TryExecutePendingAtk5AutoShoot()
    local shootActionId = self._pendingAtk5AutoShootActionId
    if not shootActionId then
        return false
    end

    local sourceActionId = self._pendingAtk5AutoShootSourceId
    self._pendingAtk5AutoShootActionId = nil
    self._pendingAtk5AutoShootSourceId = nil
    if not sourceActionId
        or not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId)
        or self:GetCurrentChargeLv() < self._maxChargeLv then
        return false
    end

    self:CastAtk5ActionWithTargetFallback(shootActionId)
    return true
end

-- 对应 atk4/atk5 蓄力衔接：仅沿用有效存活目标；目标死亡、失效或目标释放失败时按当前朝向释放。
function XCharR5LivH:CastAtk5ActionWithTargetFallback(actionId)
    local target, targetUuid = self._proxy:GetLockTarget()
    if target and target ~= 0 and targetUuid and targetUuid ~= 0 and targetUuid ~= self._uuid
        and self._proxy:CheckNpc(targetUuid) and not self._proxy:IsNpcDead(targetUuid) then
        if self._proxy:CastActionToSearchTarget(self._uuid, actionId, target) then
            return true
        end
    end

    return self._proxy:CastAction(self._uuid, actionId)
end

-- EX 蓄力主动跳转或二级表现超时时，按同一套目标兜底进入发射。
function XCharR5LivH:TriggerAtk5ExJumpToShoot()
    self:CastAtk5ActionWithTargetFallback(self._atk5ExShootId)
end

-- 飞刃记录保存在角色同步黑板；新脚本实例取得控制权时恢复 UUID 和受击消耗顺序。
function XCharR5LivH:RestoreFlyingBladeNpcRecords(isGainControl)
    for _, key in ipairs(self._flyingBladeNpcBBKeys) do
        self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, key)
        if isGainControl then
            local hasBlade, uuid = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, key)
            if hasBlade and uuid and uuid ~= 0 and not self._flyingBladeNpcList[uuid] then
                self._flyingBladeNpcList[uuid] = true
                table.insert(self._flyingBladeNpcQueue, uuid)
            end
        end
    end

    if not isGainControl then
        return
    end

    -- 先恢复完整列表再剔除失效记录；恢复本身不重复增加飞刃能量或刷新组计时。
    self:GetFlyingBladeCount()
    if not self._proxy:CheckBuffByKind(self._uuid, self._flyingBladeDurationBuff) then
        -- 离线期间组计时已结束时，补清理错过 Buff 移除事件的残留飞刃。
        self:RemoveAllFlyingBladesForDurationTimeout()
    end
    self:SyncFlyingBladeNpcRecords()
end

-- 生成、死亡或主动消耗后同步完整队列，空槽写零，避免重连恢复已移除的飞刃。
function XCharR5LivH:SyncFlyingBladeNpcRecords()
    for index, key in ipairs(self._flyingBladeNpcBBKeys) do
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, key, self._flyingBladeNpcQueue[index] or 0)
    end
end

-- 对应 bladeTrigger：未满时生成飞刃；满飞刃时刷新组持续 Buff，并由719发射浮游炮。
function XCharR5LivH:GenerateFlyingBladeNpcInRandomRange()
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    if not selfPos then
        return
    end

    local flyingBladeCount = self:GetFlyingBladeCount()
    if flyingBladeCount >= self._flyingBladeNpcMaxCount then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._flyingBladeDurationBuff, 1)
        self:LaunchFlyingBladeOverflowMissile()
        return
    end

    local pos = self:GetFlyingBladeSpawnPosition(selfPos)
    if not pos then
        return
    end
    local camp = self._proxy:GetNpcCamp(self._uuid)
    local rotation = self._proxy:GetNpcRotation(self._uuid)
    -- 1062 必须作为 1055 的逻辑子 NPC 生成，后续 KillChildNpc 才能通过父子关系校验。
    local uuid = self._proxy:GenerateNpcForParent(self._uuid, self._flyingBladeNpcId, camp, pos, rotation, false)
    if uuid and uuid ~= 0 then
        self._flyingBladeNpcList[uuid] = true
        table.insert(self._flyingBladeNpcQueue, uuid)
        self:SyncFlyingBladeNpcRecords()
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._flyingBladeEnergyAddBuff, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._flyingBladeDurationBuff, 1)
        self:PrintFlyingBladeEnergyDebug("FlyingBladeAdd_EnergyAdd", uuid, self._flyingBladeEnergyAddBuff)
        self:SyncCircleAttackButtonEffect(self._proxy:CheckBuffByKind(self._uuid, self._circleEmpowerBuff))
    end
end

-- 对应105501722：二阶段一技能1055016-1055019的bladeTriggerEx按天赋等级概率尝试生成一把飞刃。
function XCharR5LivH:TryGenerateSkill1ExExtraFlyingBlade(skillActionId)
    if not self._skill1ExExtraFlyingBladeActionIds[skillActionId] then
        return
    end

    local chancePercent = self:GetSkill1ExExtraFlyingBladeChancePercent()
    if chancePercent <= 0 then
        return
    end

    local roll = self._proxy:Random(1, 100)
    if roll > chancePercent then
        return
    end

    self:GenerateFlyingBladeNpcInRandomRange()
end

-- 105501722概率读取：每级增加10%，仅支持配置的1-5级，因此额外飞刃概率为10%-50%。
function XCharR5LivH:GetSkill1ExExtraFlyingBladeChancePercent()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._skill1ExExtraFlyingBladeTalentBuff)
    if not success or not talentLevel then
        return 0
    end

    talentLevel = math.min(math.max(math.floor(talentLevel), 0), self._skill1ExExtraFlyingBladeMaxTalentLevel)
    return talentLevel * self._skill1ExExtraFlyingBladeChancePerTalentLevel
end

-- 105501722满级：进入二阶段的cleanBlade不消耗现有飞刃；其他飞刃移除链路保持原样。
function XCharR5LivH:ShouldPreserveFlyingBladesOnEnterEx()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._skill1ExExtraFlyingBladeTalentBuff)
    if not success or not talentLevel then
        return false
    end

    return math.floor(talentLevel) >= self._skill1ExExtraFlyingBladeMaxTalentLevel
end

-- 对应105501719：飞刃已满时，向当前锁定敌人或自动搜索到的敌人发射浮游炮。
function XCharR5LivH:LaunchFlyingBladeOverflowMissile()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._flyingBladeOverflowTalentBuff)
    talentLevel = math.min(math.max(math.floor(talentLevel or 0), 0), self._flyingBladeOverflowMaxTalentLevel)
    if not success or talentLevel <= 0 then
        return
    end

    local _, lockTargetUuid = self._proxy:GetLockTarget(self._uuid)
    local targetUuid = lockTargetUuid
    local isLockTargetValid = self:IsValidFlyingBladeOverflowTarget(targetUuid)
    if not isLockTargetValid then
        local searchTargetId = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
        if searchTargetId and searchTargetId ~= 0 then
            self._proxy:SetSoftLock(self._uuid, searchTargetId)
        end

        local _, fallbackTargetUuid = self._proxy:GetLockTarget(self._uuid)
        targetUuid = fallbackTargetUuid
    end

    if not self:IsValidFlyingBladeOverflowTarget(targetUuid) then
        return
    end

    self._proxy:LaunchMissile(self._uuid, targetUuid, self._flyingBladeOverflowMisLaunchId,
        self._flyingBladeOverflowMisId, talentLevel)
end

-- 105501719浮游炮仅攻击有效、存活且敌对的非1055目标。
function XCharR5LivH:IsValidFlyingBladeOverflowTarget(targetUuid)
    return targetUuid
        and targetUuid ~= 0
        and targetUuid ~= self._uuid
        and self._proxy:CheckNpc(targetUuid)
        and not self._proxy:IsNpcDead(targetUuid)
        and not self._proxy:CompareNpcCamp(self._uuid, targetUuid)
end

-- 对应 bladeTrigger：只用已修正的场内落点比较刀间距；没有已有飞刃时取首个有效点。
function XCharR5LivH:GetFlyingBladeSpawnPosition(selfPos)
    local bestPos = nil
    local bestNearestDistSq = -1
    local bestQualifiedPos = nil
    local bestQualifiedDistSq = -1
    local minDistance = self._flyingBladeNpcMinSpawnDistance or 0
    local minDistanceSq = minDistance * minDistance
    local candidateCount = self._flyingBladeNpcSpawnCandidateCount or 1
    for _ = 1, candidateCount do
        local candidatePos = self:GetRandomFlyingBladeSpawnPosition(selfPos)
        if candidatePos then
            local nearestDistSq, hasValidBlade = self:GetNearestFlyingBladeDistanceSq(candidatePos)
            if not hasValidBlade then
                return candidatePos
            end
            if nearestDistSq >= minDistanceSq and nearestDistSq > bestQualifiedDistSq then
                bestQualifiedDistSq = nearestDistSq
                bestQualifiedPos = candidatePos
            end
            if nearestDistSq > bestNearestDistSq then
                bestNearestDistSq = nearestDistSq
                bestPos = candidatePos
            end
        end
    end
    if bestPos then
        return bestQualifiedPos or bestPos
    end

    -- 候选全失效时，只回退到丽芙脚下。即使本关缺导航，也只接受脚边实际命中的地面。
    local probeY = selfPos.y + BLADE_PROBE_HEIGHT
    local found, distance = self._proxy:GetGroundDistOptimise(selfPos.x, probeY, selfPos.z, BLADE_PROBE_HEIGHT + BLADE_SURFACE_TOLERANCE)
    if found and distance > 0 then
        return { x = selfPos.x, y = probeY - distance, z = selfPos.z }
    end
    -- 丽芙在空中时，尝试脚下附近的导航地面；仍无法确认就不生成。
    return self:TryGetFlyingBladeGroundPos(selfPos, selfPos.x, selfPos.z, BLADE_SURFACE_TOLERANCE)
end

-- 对应 bladeTrigger：保留 10～20 米环形随机分布，候选先按种花方式收回空气墙内并投到导航面。
function XCharR5LivH:GetRandomFlyingBladeSpawnPosition(selfPos)
    local angle = self._proxy:RandomFloat(0, 6.283185307179586)
    local minRadius = self._flyingBladeNpcMinRandomRadius or 0
    local maxRadius = self._flyingBladeNpcRandomRadius or minRadius
    local radiusSq = self._proxy:RandomFloat(minRadius * minRadius, maxRadius * maxRadius)
    local radius = math.sqrt(radiusSq)
    return self:TryGetFlyingBladeGroundPos(selfPos, selfPos.x + math.cos(angle) * radius, selfPos.z + math.sin(angle) * radius, maxRadius)
end

-- 导航查询失败会原样返回。抬高复查点，只有投回同层导航面且下方有对应实体地面才生成飞刃。
function XCharR5LivH:TryGetFlyingBladeGroundPos(selfPos, x, z, extentXZ)
    local maxRadius = self._flyingBladeNpcRandomRadius
    local navX, navY, navZ = self._proxy:FindReachableNavMeshNearPointOptimise(self._uuid, x, selfPos.y, z, BLADE_PROBE_HEIGHT, BLADE_WALL_INSET, extentXZ, maxRadius, extentXZ)
    local checkX, checkY, checkZ = self._proxy:FindNavMeshNearPointOptimise(navX, navY + BLADE_PROBE_HEIGHT, navZ, BLADE_SURFACE_TOLERANCE, BLADE_PROBE_HEIGHT + BLADE_SURFACE_TOLERANCE, BLADE_SURFACE_TOLERANCE)
    if math.abs(checkY - navY) > BLADE_SURFACE_TOLERANCE or (checkX - selfPos.x) ^ 2 + (checkZ - selfPos.z) ^ 2 > extentXZ * extentXZ then
        return nil
    end

    -- 射线至少从角色所在高度上方开始；若先碰到另一层地面，不把刀埋到那一层下面。
    local probeY = math.max(selfPos.y, checkY) + BLADE_PROBE_HEIGHT
    local found, distance = self._proxy:GetGroundDistOptimise(checkX, probeY, checkZ, probeY - checkY + BLADE_SURFACE_TOLERANCE)
    if found and distance > 0 and math.abs(probeY - distance - checkY) <= BLADE_SURFACE_TOLERANCE then
        return { x = checkX, y = probeY - distance, z = checkZ }
    end
    return nil
end

-- 对应 bladeTrigger：计算候选点到最近有效飞刃的距离，用于分散飞刃生成。
function XCharR5LivH:GetNearestFlyingBladeDistanceSq(pos)
    if not self._flyingBladeNpcList then
        return 0, false
    end

    local nearestDistSq = nil
    for uuid, _ in pairs(self._flyingBladeNpcList) do
        if not uuid or uuid == 0 or not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then
            self:RemoveFlyingBladeRecord(uuid)
        else
            local bladePos = self._proxy:GetNpcPosition(uuid)
            if not bladePos then
                self:RemoveFlyingBladeRecord(uuid)
            else
                local distSq = (bladePos.x - pos.x) ^ 2 + (bladePos.y - pos.y) ^ 2 + (bladePos.z - pos.z) ^ 2
                if not nearestDistSq or distSq < nearestDistSq then
                    nearestDistSq = distSq
                end
            end
        end
    end

    if not nearestDistSq then
        return 0, false
    end

    return nearestDistSq, true
end

-- 对应飞刃死亡/清理：移除记录、同步队列和能量，并刷新圈内普攻按钮特效。
function XCharR5LivH:RemoveFlyingBladeRecord(uuid)
    if not self._flyingBladeNpcList or not uuid or not self._flyingBladeNpcList[uuid] then
        return
    end

    self._flyingBladeNpcList[uuid] = nil
    self:RemoveFlyingBladeFromQueue(uuid)
    self:SyncFlyingBladeNpcRecords()
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._flyingBladeEnergySubBuff, 1)
    self:PrintFlyingBladeEnergyDebug("FlyingBladeRemove_EnergySub", uuid, self._flyingBladeEnergySubBuff)
    self:SyncCircleAttackButtonEffect(self._proxy:CheckBuffByKind(self._uuid, self._circleEmpowerBuff))
end

-- 对应 cleanBlade/phase1Core 和进入重启：清理全部有效飞刃，并打印清理请求与记录结果。
function XCharR5LivH:RemoveAllFlyingBladesForPhase1Core()
    self:PrintFlyingBladeRebootDebug("ClearAll.enter")
    if not self._flyingBladeNpcList then
        self:PrintFlyingBladeRebootDebug("ClearAll.skip", "missing blade list")
        return
    end

    local bladeUuids = {}
    for uuid, _ in pairs(self._flyingBladeNpcList) do
        table.insert(bladeUuids, uuid)
    end

    for _, uuid in ipairs(bladeUuids) do
        if uuid and uuid ~= 0 and self._flyingBladeNpcList[uuid] then
            local exists = self._proxy:CheckNpc(uuid)
            local isDead = exists and self._proxy:IsNpcDead(uuid)
            self:PrintFlyingBladeRebootDebug("ClearAll.blade", string.format(
                "blade=%s exists=%s dead=%s", tostring(uuid), tostring(exists), tostring(isDead)))
            if exists and not isDead then
                self:PrintFlyingBladeRebootDebug("ClearAll.killRequest", "blade=" .. tostring(uuid))
                self._proxy:KillChildNpc(self._uuid, uuid)
                -- KillChildNpc 无返回值；联机返回只表示请求调用结束，不代表飞刃已死亡。
                self:PrintFlyingBladeRebootDebug("ClearAll.killReturned", "blade=" .. tostring(uuid))
                self:RemoveFlyingBladeRecord(uuid)
            else
                self:RemoveFlyingBladeRecord(uuid)
            end
        end
    end
    self:PrintFlyingBladeRebootDebug("ClearAll.return")
end

-- 对应 1055 飞刃组持续时间：组计时 Buff 到期时移除当前所有有效飞刃。
function XCharR5LivH:RemoveAllFlyingBladesForDurationTimeout()
    self:RemoveAllFlyingBladesForPhase1Core()
end

-- 对应飞刃调试日志：只统计已记录飞刃数量，不清理状态，避免调试输出改变逻辑。
function XCharR5LivH:GetRecordedFlyingBladeCountForDebug()
    if not self._flyingBladeNpcList then
        return 0
    end

    local count = 0
    for _ in pairs(self._flyingBladeNpcList) do
        count = count + 1
    end

    return count
end

-- 飞刃能量调试入口当前关闭，保留调用点以便需要时恢复日志。
function XCharR5LivH:PrintFlyingBladeEnergyDebug(reason, uuid, magicId)
end

-- 实际进入受击动作时消耗队列中最早生成的有效飞刃。
function XCharR5LivH:RemoveOneFlyingBladeOnEnterBeHit()
    local oldestUuid = self:GetOldestFlyingBladeUuid()
    if not oldestUuid then
        return
    end

    self._proxy:KillChildNpc(self._uuid, oldestUuid)
    self:RemoveFlyingBladeRecord(oldestUuid)
end

-- 判断飞刃是否仍由本角色持有，供死亡和清理事件去重。
function XCharR5LivH:IsFlyingBladeRecorded(uuid)
    return self._flyingBladeNpcList and uuid and self._flyingBladeNpcList[uuid] == true
end

-- 对应 bladeTrigger：统计当前有效飞刃数量，并顺手清掉失效记录。
function XCharR5LivH:GetFlyingBladeCount()
    if not self._flyingBladeNpcList then
        return 0
    end

    local count = 0
    for uuid, _ in pairs(self._flyingBladeNpcList) do
        if not uuid or uuid == 0 or not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then
            self:RemoveFlyingBladeRecord(uuid)
        else
            count = count + 1
        end
    end

    return count
end

-- 对应 bladeTrigger：从生成队列里取最早的有效飞刃，用于超上限移除。
function XCharR5LivH:GetOldestFlyingBladeUuid()
    if not self._flyingBladeNpcQueue then
        return nil
    end

    while #self._flyingBladeNpcQueue > 0 do
        local uuid = self._flyingBladeNpcQueue[1]
        if not uuid or not self._flyingBladeNpcList[uuid] then
            table.remove(self._flyingBladeNpcQueue, 1)
            self:SyncFlyingBladeNpcRecords()
        elseif not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then
            self:RemoveFlyingBladeRecord(uuid)
        else
            return uuid
        end
    end

    return nil
end

-- 对应飞刃死亡/清理：保持飞刃队列和记录表一致。
function XCharR5LivH:RemoveFlyingBladeFromQueue(uuid)
    if not self._flyingBladeNpcQueue or not uuid then
        return
    end

    for index = #self._flyingBladeNpcQueue, 1, -1 do
        if self._flyingBladeNpcQueue[index] == uuid then
            table.remove(self._flyingBladeNpcQueue, index)
        end
    end
end

-- 对应 conductCharge：选最近两个有效飞刃连到丽芙，并把导电结果转成储存蓄力。
function XCharR5LivH:AddLinksFromNearestFlyingBladesToSelf()
    if not self._flyingBladeNpcList then
        return
    end

    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    if not selfPos then
        return
    end

    local bladeData = {}
    for uuid, _ in pairs(self._flyingBladeNpcList) do
        if not uuid or uuid == 0 or not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then
            self:RemoveFlyingBladeRecord(uuid)
        else
            local bladePos = self._proxy:GetNpcPosition(uuid)
            if not bladePos then
                self:RemoveFlyingBladeRecord(uuid)
            else
                local distSq = (bladePos.x - selfPos.x) ^ 2 + (bladePos.y - selfPos.y) ^ 2
                    + (bladePos.z - selfPos.z) ^ 2
                table.insert(bladeData, { uuid = uuid, dist = distSq })
            end
        end
    end

    table.sort(bladeData, function(a, b)
        return a.dist < b.dist
    end)

    local linkCount = math.min(#bladeData, 2)
    for i = 1, linkCount do
        local uuid = bladeData[i].uuid
        self:AddLinkFromFlyingBladeToSelf(uuid)
        self:AddStoredChargeLv(1)
    end
end

-- 对应 conductSkill：把全部有效飞刃连到丽芙，并返回参与导电的飞刃数量。
function XCharR5LivH:AddLinksFromAllFlyingBladesToSelf()
    if not self._flyingBladeNpcList then
        return 0
    end

    local conductCount = 0
    for uuid, _ in pairs(self._flyingBladeNpcList) do
        if not uuid or uuid == 0 or not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then
            self:RemoveFlyingBladeRecord(uuid)
        else
            self:AddLinkFromFlyingBladeToSelf(uuid)
            conductCount = conductCount + 1
        end
    end

    return conductCount
end

-- 对应 conductCore：把全部有效飞刃用核心技能连线表现连到丽芙，并返回飞刃数量。
function XCharR5LivH:AddCoreLinksFromAllFlyingBladesToSelf()
    if not self._flyingBladeNpcList then
        return 0
    end

    local conductCount = 0
    for uuid, _ in pairs(self._flyingBladeNpcList) do
        if not uuid or uuid == 0 or not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then
            self:RemoveFlyingBladeRecord(uuid)
        else
            self:AddCoreLinkFromFlyingBladeToSelf(uuid)
            conductCount = conductCount + 1
        end
    end

    return conductCount
end

-- 对应 conductSkill：按导电飞刃数量添加对应层级的导电标记 Buff。
function XCharR5LivH:AddConductLvByFlyingBladeCount(count)
    if not count or count <= 0 or not self._conductLvBuffs then
        return
    end

    local lv = math.min(count, #self._conductLvBuffs)
    self._proxy:AddBuff(self._uuid, self._conductLvBuffs[lv])
end

-- 对应 conductCharge/conductSkill：给单个飞刃到丽芙添加普通导电连线表现。
function XCharR5LivH:AddLinkFromFlyingBladeToSelf(uuid)
    self._proxy:AddLink(self._uuid, uuid, self._uuid, self._linkEffectFlyingBladeJoint,
        self._linkEffectSelfJoint, self._linkEffectFxName1, true)
    self._proxy:AddLink(self._uuid, uuid, self._uuid, self._linkEffectFlyingBladeJoint,
        self._linkEffectSelfJoint, self._linkEffectFxName2, true)
end

-- 对应 conductCore：给单个飞刃到丽芙添加核心技能导电连线表现。
function XCharR5LivH:AddCoreLinkFromFlyingBladeToSelf(uuid)
    self._proxy:AddLink(self._uuid, uuid, self._uuid, self._linkEffectFlyingBladeJoint,
        self._linkEffectSelfJoint, self._linkEffectFxName1, true)
    self._proxy:AddLink(self._uuid, uuid, self._uuid, self._linkEffectFlyingBladeJoint,
        self._linkEffectSelfJoint, self._linkEffectFxName2, true)
end

-- 储存蓄力只由互斥 Buff 表示；异常同时存在时优先按二级处理。
function XCharR5LivH:GetStoredChargeLv()
    local lv2Stacks = self._proxy:GetBuffStacks(self._uuid, self._storedChargeLv2Buff) or 0
    if lv2Stacks > 0 then
        return 2
    end

    local lv1Stacks = self._proxy:GetBuffStacks(self._uuid, self._storedChargeLv1Buff) or 0
    if lv1Stacks > 0 then
        return 1
    end

    return 0
end

-- 对应 conductCharge：把飞刃导电结果累加为储存蓄力 Buff。
function XCharR5LivH:AddStoredChargeLv(count)
    local currentLv = self:GetStoredChargeLv()
    local targetLv = math.min(currentLv + (count or 0), self._maxChargeLv)
    if targetLv <= currentLv then
        return
    end

    if targetLv == 1 then
        self._proxy:AddBuff(self._uuid, self._storedChargeLv1Buff)
        return
    end

    if targetLv == 2 then
        self._proxy:AddBuff(self._uuid, self._storedChargeLv2Buff)
    end
end

-- 对应蓄力开始后的储能转换：清理已消耗的储存蓄力 Buff。
function XCharR5LivH:ClearStoredChargeLv()
    self._proxy:RemoveBuff(self._uuid, self._storedChargeLv1Buff)
    self._proxy:RemoveBuff(self._uuid, self._storedChargeLv2Buff)
end

-- 对应 atk5/atk5Ex 蓄力开始：把飞刃储存蓄力转成真实蓄力等级。
function XCharR5LivH:ConsumeStoredChargeLv()
    local storedLv = self:GetStoredChargeLv()
    if storedLv <= 0 then
        return
    end

    self:AddChargeLv(storedLv)
    self:ClearStoredChargeLv()
end

-- 从蓄力 Buff 读取当前等级；异常同时存在时优先按二级处理。
function XCharR5LivH:GetCurrentChargeLv()
    local lv2Stacks = self._proxy:GetBuffStacks(self._uuid, self._atk5ChargeLv2Buff) or 0
    if lv2Stacks > 0 then
        return 2
    end

    local lv1Stacks = self._proxy:GetBuffStacks(self._uuid, self._atk5ChargeLv1Buff) or 0
    if lv1Stacks > 0 then
        return 1
    end

    return 0
end

-- 普通蓄力由 atk5Loop、EX 蓄力由等级表现 Buff 到期触发：提升等级并播放升级 Buff、震屏和特效。
function XCharR5LivH:AddChargeLv(count)
    self._chargeLv = self._chargeLv or 0

    local oldLv = self._chargeLv
    self._chargeLv = math.min(self._chargeLv + (count or 0), self._maxChargeLv)
    if oldLv == self._chargeLv then
        return
    end

    local reachLv1 = (oldLv < 1 and self._chargeLv >= 1)
    local reachLv2 = (oldLv < 2 and self._chargeLv >= 2)

    self:OnR5LivChargeLvChanged(oldLv, self._chargeLv, reachLv1, reachLv2)

    if reachLv1 then
        self._proxy:AddBuff(self._uuid, self._atk5ChargeLv1Buff)
    end
    if reachLv2 then
        self._proxy:RemoveBuff(self._uuid, self._atk5ChargeLv1Buff)
        self._proxy:AddBuff(self._uuid, self._atk5ChargeLv2Buff)
    end

    if reachLv1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._atk5ChargeShakeMagicLv1, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._atk5ChargeExtraShakeMagicLv1, 1)
    end
    if reachLv2 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._atk5ChargeShakeMagicLv2, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._atk5ChargeExtraShakeMagicLv2, 1)
    end

    -- 0->2 时只播 2 级升级表现。
    if reachLv2 then
        self._proxy:AddBuff(self._uuid, self._atk5ChargeLvUpEffectBuff2)
    elseif reachLv1 then
        self._proxy:AddBuff(self._uuid, self._atk5ChargeLvUpEffectBuff1)
    end

    -- 蓄力镜头逻辑暂不在 AddChargeLv 中开启，只保留等级特效。
    if self._chargeLv == 1 then
        self._proxy:AddBuff(self._uuid, self._atk5ChargeEffectBuff1)
    elseif self._chargeLv == 2 then
        self._proxy:AddBuff(self._uuid, self._atk5ChargeEffectBuff2)
    end

    -- 二级达标先排队；入场满蓄由后续非零时间帧释放，自然满蓄由升阶调用方立即处理。
    if reachLv2 then
        local sourceActionId, shootActionId
        if self._proxy:CheckNpcCurrentAction(self._uuid, self._atk5ExChargeId) then
            sourceActionId, shootActionId = self._atk5ExChargeId, self._atk5ExShootId
        elseif self._proxy:CheckNpcCurrentAction(self._uuid, self._atk5ChargeId) then
            sourceActionId, shootActionId = self._atk5ChargeId, self._atk5ShootId
        end
        if shootActionId then
            self._pendingAtk5AutoShootSourceId = sourceActionId
            self._pendingAtk5AutoShootActionId = shootActionId
        end
    end
end

-- 对应 atk5/atk5Ex 发射、受击中断或非发射动作打断：重置真实蓄力等级、Buff 和特效。
function XCharR5LivH:ClearChargeState()
    self._pendingAtk5AutoShootActionId = nil
    self._pendingAtk5AutoShootSourceId = nil
    self._isClearingChargeState = true
    self._chargeLv = 0
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeLv1Buff)
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeLv2Buff)
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeEffectBuff0)
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeEffectBuff1)
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeEffectBuff2)
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeLvUpEffectBuff1)
    self._proxy:RemoveBuff(self._uuid, self._atk5ChargeLvUpEffectBuff2)

    self:OnR5LivClearChargeStateExtra()
    self._isClearingChargeState = false
end

return XCharR5LivH
