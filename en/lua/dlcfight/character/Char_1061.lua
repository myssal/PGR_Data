--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------

---@diagnostic disable: param-type-mismatch, unnecessary-if, undefined-field
---@type Char_R5LivBase
local Base = require("Character/Char_R5LivBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XCharR5LivH2 : Char_R5LivBase
---@field _isFullChainHyperComputeActive boolean
---@field _fullChainFlowerRouteIndex number
---@field _normalEnergyBuff number
---@field _normalDodgeEnergyAttrib number
---@field _dodgeButtonEffectEnergyAttrib number
---@field _exStageButtonEffectEnergy48Attrib number
---@field _exStageButtonEffectEnergy49Attrib number
---@field _exStageButtonEffectStep number
---@field _exStageDamageMagic number
---@field _applyNormalEnergyOnEnterEx boolean
---@field _circleSkillButtonEffectBuffs table
---@field _emptyDodgeEnergyButtonEffectBuff number
---@field _fullDodgeEnergyButtonEffectBuff number
---@field _exStageButtonEffectEnergyThreshold number
---@field _exStageButtonEffectBuffs table
---@field _teamHealBuff number
---@field _skill4ExTeamHealBuff number
---@field _flowerHealBuff number
---@field _flowerEnergyRecoverBuff number
---@field _flowerLaunchId number
---@field _flowerLaunchCount number
---@field _skill1ExtraFlowerTalentBuff number
---@field _skill1ExtraFlowerChancePerLevel number
---@field _skill1ExtraFlowerMaxTalentLevel number
---@field _circleAtk5FlowerTalentBuff number
---@field _circleAtk5FlowerChanceByTalentLevel table
---@field _flowerMisId number
---@field _flowerMisList table
---@field _flowerMaxDistanceToSelf number
---@field _flowerValidTeamMaxDistance number
---@field _flowerFrontAngleRange number
---@field _flowerTeamMinDistance number
---@field _flowerTeamMaxDistance number
---@field _flowerSelfNearMinDistance number
---@field _flowerSelfNearMaxDistance number
---@field _flowerSelfFarMinDistance number
---@field _flowerSelfFarMaxDistance number
---@field _flowerNavMeshCheckExtents table
---@field _flowerNavMeshRayHeightOffset number
---@field _flowerNavMeshWallInset number
---@field _flowerPositionRetryCount number
---@field _ordinaryFlowerRoute table
---@field _ordinaryFlowerPrimaryStartIndex number
---@field _ordinaryFlowerSecondaryStartIndex number
---@field _ordinaryFlowerNextStartIndex number
---@field _atk4ShootMisId number
---@field _atk5ShootMisLaunchId number
---@field _atk5ShootMisId number
---@field _atk5ShootBornForwardOffset number
---@field _atk5ShootBornHeightOffset number
---@field _atk5ShootDestinationForwardOffset number
---@field _white4MisId number
---@field _core2Damage2MisId number
---@field _core2DamageMagic1 number
---@field _core2DamageMagic2 number
---@field _skill4ExActionId number
---@field _skill4ExTalentMarkBuff number
---@field _skill4ExLockedUiFillMagic number
---@field _isSkill4ExSkGroupActive boolean
---@field _fullChainHyperComputeTalentBuff number
---@field _fullChainSceneCircleMisId number
---@field _fullChainFlowerCount number
---@field _sk1DamageNormalMisId number
---@field _sk1DamageExMisId number
---@field _fullChainFlowerRoute3P table
---@field _fullChainFlowerRoute2P table
---@field _fullChainFlowerRoute1P table
---@field _skillGroups table
---@field _flowerPositionList table
---@field _fullChainFlowerPositionList table
---@field _fullChainFlowerTeamList table
---@field _validFlowerTeamList table
local XCharR5LivH2 = XDlcScriptManager.RegCharScript(1061, "XCharR5LivH2", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local CustomEnergyGroup4 = ENpcAttrib.CustomEnergyGroup4
local DodgeEnergy = ENpcAttrib.DodgeEnergy
local CustomEnergyGroup3 = ENpcAttrib.CustomEnergyGroup3
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1
local CustomEnergyGroup2 = ENpcAttrib.CustomEnergyGroup2
local IsDebug = XMain.IsDebug
local Debug = XLog.Debug
local ipairs = ipairs
local pairs = pairs
local Error = XLog.Error
local min = math.min
local max = math.max
local floor = math.floor
local Ball4 = ENpcOperationKey.Ball4
local insert = table.insert
local sqrt = math.sqrt

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local MULTI_INTERACT_TAGS = { EGameplayTag.Missile_Parry_Trigger_MultiInteract }
local MULTI_PARRY_ACTION = 1055042
local SKILL4_EX_CHARGE_ATTRIB = CustomEnergyGroup4
local FULL_CHAIN_HYPER_COMPUTE_STATE = 3
local EX_BUTTON_EFFECT_STEP = {
    Inactive = 0,
    WaitEnergy48 = 1,
    WaitEnergy49 = 2,
    Core = 3,
}

--------------------------------------------------------------------临时变量--------------------------------------------------------------------

local _tempFlowerPos = { x = 0, y = 0, z = 0 }

-- EFullChainState.InHyperCompute

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

-- 初始化时在未解锁强化四技能的情况下，只填充其 UI 能量显示。
---@param isGainControl boolean
function XCharR5LivH2:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 710定点生花和FC选圈按同步状态恢复，不依赖恢复事件顺序，也不重放进场收益。
    local fullChainContext = self._proxy:GetFullChainContext()
    self._isFullChainHyperComputeActive = fullChainContext ~= nil
        and fullChainContext.CurFullChainState ~= nil
        and fullChainContext.CurFullChainState:GetHashCode() == FULL_CHAIN_HYPER_COMPUTE_STATE
        and self._proxy:CheckBuffByKind(self._uuid, self._fullChainHyperComputeTalentBuff)

    -- 未解锁强化4天赋时填满能量UI，但不提供强化4解锁资格。
    if not self._proxy:CheckBuffByKind(self._uuid, self._skill4ExTalentMarkBuff) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._skill4ExLockedUiFillMagic, 1, 0, 0)
    end

    -- 配置和默认技能组就绪后，恢复圈内、满闪避能量和二阶段按钮提示。
    self:SyncCircleSkillButtonEffects(self._proxy:CheckBuffByKind(self._uuid, self._circleEmpowerBuff))
    self:SyncDodgeEnergyButtonEffect()
    self:SyncEmptyDodgeEnergyButtonEffect()
    self:RestoreExStageButtonEffects()

    -- 初始化/重连时按已有天赋和满充能恢复强化4，避免等待不会再次触发的能量变化事件。
    self:TrySetSkill4SkGroupToEx()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

-- 被弹刀方同步确认多人强弹刀成功后，播放角力反馈后撤动作。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag table
function XCharR5LivH2:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end

    if not self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy) or not GameplayTag.CSMatchAnyTag(triggerTag, MULTI_INTERACT_TAGS) then
        return
    end

    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastAction(self._uuid, MULTI_PARRY_ACTION)
end

-- 保留属性51强化四监听，新增属性50闪避与属性48/49二阶段提示监听，不逐帧轮询。

-- 花子弹结束时移除运行记录，避免后续清理重复处理失效 UUID。
---@param MissileUUID number
function XCharR5LivH2:OnMissileDeadEvent(MissileUUID)
    Base.OnMissileDeadEvent(self, MissileUUID)

    if self._flowerMisList and self._flowerMisList[MissileUUID] then
        self._flowerMisList[MissileUUID] = nil
        if IsDebug then
            Debug("Char1061 flower missile dead UUID:", MissileUUID)
        end
    end
end

-- 属性51沿用强化四解锁；属性50同步闪避提示，属性48/49推进本轮二阶段提示。
---@param npcUUID number
---@param attribId number
---@param delta number
function XCharR5LivH2:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid then
        return
    end

    if attribId == SKILL4_EX_CHARGE_ATTRIB then
        self:TrySetSkill4SkGroupToEx()
    elseif attribId == self._dodgeButtonEffectEnergyAttrib then
        self:SyncDodgeEnergyButtonEffect()
    elseif attribId == self._normalDodgeEnergyAttrib then
        self:SyncEmptyDodgeEnergyButtonEffect()
    elseif attribId == self._exStageButtonEffectEnergy48Attrib or attribId == self._exStageButtonEffectEnergy49Attrib then
        self:SyncExStageButtonEffects()
    end
end

-- 强化四技能使用后立即恢复普通 Ball4，确保强化版本只能消费一次充能。
---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort boolean
function XCharR5LivH2:OnNpcCastActionAfterEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionAfterEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    if self._isSkill4ExSkGroupActive and self:IsSkill4ExUsed(SkillId) then
        self:SetSkill4SkGroupToNormal()
    end
end

-- 进入 FC 时按 710 天赋启用定点生花与50米场景圈选弹，并重置本轮生花路线。
---@param isResume boolean
function XCharR5LivH2:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    -- 710脚本负责领域进入收益；角色保存定点生花与场景圈选弹共用的领域状态。
    self._isFullChainHyperComputeActive = self._proxy:CheckBuffByKind(self._uuid, self._fullChainHyperComputeTalentBuff)
    self._fullChainFlowerRouteIndex = 1
end

-- FC 结束时关闭定点生花与50米选圈；已有场景圈仍按自身生命周期结束。
function XCharR5LivH2:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    -- 领域结束后立即回退普通生花，避免旧窗口或圈内Buff残留影响后续技能。
    self._isFullChainHyperComputeActive = false
    self._fullChainFlowerRouteIndex = 1
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XCharR5LivH2:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, SKILL4_EX_CHARGE_ATTRIB)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup3)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, DodgeEnergy)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup2)
end

-- 注入 1061 的花、普攻5子弹、白四、Core2、强化四技能与各操作键技能组配置。
function XCharR5LivH2:InitR5LivChildConfig()
    self._normalEnergyBuff = 105501311
    self._exStageDamageMagic = 105501154
    -- 进入二阶段时清空50号闪避能量，避免沿用一阶段的充能。
    self._applyNormalEnergyOnEnterEx = true
    -- 1061 一阶段普攻不设置强化提示；圈内技能和满能量闪避只根据各自条件显示。
    self._circleSkillButtonEffectBuffs = { 105501242, 105501243 }
    self._emptyDodgeEnergyButtonEffectBuff = 105501251
    self._normalDodgeEnergyAttrib = DodgeEnergy
    self._fullDodgeEnergyButtonEffectBuff = 105501244
    self._dodgeButtonEffectEnergyAttrib = CustomEnergyGroup3
    self._exStageButtonEffectEnergy48Attrib = CustomEnergyGroup1
    self._exStageButtonEffectEnergy49Attrib = CustomEnergyGroup2
    self._exStageButtonEffectEnergyThreshold = 100
    self._exStageButtonEffectBuffs = {
        [EX_BUTTON_EFFECT_STEP.WaitEnergy48] = { 105501248, 105501249 },
        [EX_BUTTON_EFFECT_STEP.WaitEnergy49] = { 105501247 },
        [EX_BUTTON_EFFECT_STEP.Core] = { 105501245, 105501246 },
    }
    -- 重获控制时保留本轮已推进步骤，首次恢复再结合已有特效和当前能量判断。
    self._exStageButtonEffectStep = self._exStageButtonEffectStep or EX_BUTTON_EFFECT_STEP.Inactive
    -- 普通四沿用 skill4Heal/106101027；强化四由 skill4HealEx 使用独立治疗 Magic。
    self._teamHealBuff = 106101027
    self._skill4ExTeamHealBuff = 106101042
    self._flowerHealBuff = 105501006
    -- 花治疗回能保持禁用；强化4解锁改由属性51变化事件处理。
    self._flowerEnergyRecoverBuff = 105501303
    self._flowerLaunchId = 105500705
    self._flowerLaunchCount = 2
    self._skill1ExtraFlowerTalentBuff = 106101702
    self._skill1ExtraFlowerChancePerLevel = 10
    self._skill1ExtraFlowerMaxTalentLevel = 5
    self._circleAtk5FlowerTalentBuff = 106101722
    self._circleAtk5FlowerChanceByTalentLevel = { 10, 20, 30, 40, 50 }
    self._flowerMisId = 105500705
    self._flowerMisList = {}
    self._flowerMaxDistanceToSelf = 50
    self._flowerValidTeamMaxDistance = 45
    self._flowerFrontAngleRange = 60
    self._flowerTeamMinDistance = 3
    self._flowerTeamMaxDistance = 5
    self._flowerSelfNearMinDistance = 5
    self._flowerSelfNearMaxDistance = 10
    self._flowerSelfFarMinDistance = 20
    self._flowerSelfFarMaxDistance = self._flowerMaxDistanceToSelf
    self._flowerNavMeshCheckExtents = { x = 50, y = 500, z = 50 }
    self._flowerNavMeshRayHeightOffset = 1
    self._flowerNavMeshWallInset = 1
    self._flowerPositionRetryCount = 12
    -- 普通生花使用独立六槽路线；两名有效队友时在两个 self 槽之间交替起步。
    self._ordinaryFlowerRoute = { "self", "teammate1", "teammate2", "self", "teammate2", "teammate1" }
    self._ordinaryFlowerPrimaryStartIndex = 1
    self._ordinaryFlowerSecondaryStartIndex = 4
    self._ordinaryFlowerNextStartIndex = self._ordinaryFlowerPrimaryStartIndex
    -- 1061的普攻4乱射沿用公共六个发射位，只覆盖为A段伤害子弹。
    self._atk4ShootMisId = 105500417
    self._atk5ShootMisLaunchId = 105500606
    self._atk5ShootMisId = 105500614
    self._atk5ShootBornForwardOffset = 0.5
    self._atk5ShootBornHeightOffset = 1
    self._atk5ShootDestinationForwardOffset = 6
    self._white4MisId = 105501920

    self._core2Damage2MisId = 105502116
    self._core2DamageMagic1 = 106101025
    self._core2DamageMagic2 = 106101026
    self._skill4ExActionId = 1055041
    self._skill4ExTalentMarkBuff = 106101701
    self._skill4ExLockedUiFillMagic = 106101801
    self._isSkill4ExSkGroupActive = false
    self._fullChainHyperComputeTalentBuff = 106101710
    self._fullChainSceneCircleMisId = 105500905
    self._isFullChainHyperComputeActive = false
    self._fullChainFlowerCount = 3
    -- skill1 伤害锚点流程在 Char_R5LivBase；1061 只注入普通/EX 伤害子弹 ID。
    self._sk1DamageNormalMisId = 105500724
    self._sk1DamageExMisId = 105500725
    -- FC生花路线游标：同一轮FC内跨技能继承，新一轮FC开始时重置。
    self._fullChainFlowerRouteIndex = 1
    self._fullChainFlowerRoute3P = { "self", "teammate1", "teammate2", "self", "teammate2", "teammate1" }
    self._fullChainFlowerRoute2P = { "self", "teammate1" }
    self._fullChainFlowerRoute1P = { "self" }

    self._skillGroups = {
        atk = 106101,
        skill1 = 106102,
        skill2 = 106103,
        skill2Ex1 = 106116,
        skill2Ex2 = 106113,
        skill3 = 106104,
        skill3_2 = 106115,
        skill4 = 106105,
        skill4Ex = 106118,
        dash = 106106,
        skill1Ex = 106107,
        core1 = 106108,
        core2 = 106109,
    }
end

-- 自身圈内和阶段标记同步按钮提示；强化四天赋仍立即按属性51检查解锁。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XCharR5LivH2:OnR5LivSelfAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end

    if buffId == self._circleEmpowerBuff then
        self:SyncCircleSkillButtonEffects(true)
    elseif buffId == self._normalBuff then
        self:SyncExStageButtonEffects(false)
    elseif buffId == self._exBuff or buffId == self._coreSkReadyBuff then
        self:SyncExStageButtonEffects(true)
    elseif buffId == self._skill4ExTalentMarkBuff then
        self:TrySetSkill4SkGroupToEx()
    end
end

-- 离圈无条件清理技能按钮提示，返回 false 让 Base 继续处理原有离圈逻辑。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return boolean
function XCharR5LivH2:OnR5LivRemoveBuffEventBeforeSelfGuard(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == self._circleEmpowerBuff then
        self:SyncCircleSkillButtonEffects(false)
    end
    -- 二阶段标记被核心就绪标记替换不清理提示，仅回到一阶段时重置。
    return false
end

-- 进入二阶段时施加形态增伤，保留强化四解锁状态。
function XCharR5LivH2:EnterExStage()
    Base.EnterExStage(self)

    -- 1061 进入二阶段时给自身施加形态二阶增伤，数值与持续时间由配置控制。
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._exStageDamageMagic, 1, 0, 0)
end

-- 处理 1061 专属帧事件：强化四治疗、普通/FC 生花，以及普攻5子弹和圈内额外生花。
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
---@return boolean
function XCharR5LivH2:HandleR5LivChildKeyframeEvent(eventName, skillActionId, keyFrameId, skillId)
    if eventName == "skill4HealEx" then
        self:ApplySkill4TeamHeal(self._skill4ExTeamHealBuff)
        return true
    end

    if eventName == "flowerTriggerSk1" then
        if self:IsFullChainSkillFlowerTrigger(skillActionId) then
            self:LaunchFullChainFlowerMis()
            return true
        end

        local flowerCount = self._flowerLaunchCount
        if self:IsSkill1ExtraFlowerTriggered() then
            flowerCount = flowerCount + 1
        end
        self:LaunchFlowerMisByCount(flowerCount)
        return true
    end

    if eventName == "flowerTriggerSk2" then
        if self:IsFullChainSkillFlowerTrigger(skillActionId) then
            self:LaunchFullChainFlowerMis()
            return true
        end

        self:LaunchFlowerMisByCount(self._flowerLaunchCount)
        return true
    end

    if eventName == "atk5Shoot" then
        self:LaunchAtk5ShootMis()
        self:TryLaunchCircleAtk5Flower(skillActionId)
        return
    end

    return false
end

-- 对应初始化/重获控制：恢复二阶段已推进的步骤，不能根据回落后的能量倒退。
function XCharR5LivH2:RestoreExStageButtonEffects()
    if not self:IsExStage() then
        self:SyncExStageButtonEffects(false)
        return
    end

    local step = self._exStageButtonEffectStep
    if step ~= EX_BUTTON_EFFECT_STEP.WaitEnergy48 and step ~= EX_BUTTON_EFFECT_STEP.WaitEnergy49 and step ~= EX_BUTTON_EFFECT_STEP.Core then
        step = EX_BUTTON_EFFECT_STEP.WaitEnergy48
        -- 首次恢复时以最高已持有提示为准，核心提示缺一项时仍恢复核心步骤。
        for candidate = EX_BUTTON_EFFECT_STEP.Core, EX_BUTTON_EFFECT_STEP.WaitEnergy48, -1 do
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
---@param isExStage boolean
function XCharR5LivH2:SyncExStageButtonEffects(isExStage)
    -- Base 初始化期间也可能产生 Buff 回调，配置完成后由 ScriptInit 统一恢复。
    if not self._exStageButtonEffectBuffs then
        return
    end

    local step = self._exStageButtonEffectStep or EX_BUTTON_EFFECT_STEP.Inactive
    if isExStage == false then
        step = EX_BUTTON_EFFECT_STEP.Inactive
    elseif isExStage == true and step == EX_BUTTON_EFFECT_STEP.Inactive then
        step = EX_BUTTON_EFFECT_STEP.WaitEnergy48
    end

    if step == EX_BUTTON_EFFECT_STEP.WaitEnergy48 then
        local value = self._proxy:GetNpcAttribValueOptimise(self._uuid, self._exStageButtonEffectEnergy48Attrib)
        if value >= self._exStageButtonEffectEnergyThreshold then
            step = EX_BUTTON_EFFECT_STEP.WaitEnergy49
        end
    end
    -- 长按普攻就绪后直接切换核心提示，并由下方互斥清理关闭二技能提示。
    if step == EX_BUTTON_EFFECT_STEP.WaitEnergy48 or step == EX_BUTTON_EFFECT_STEP.WaitEnergy49 then
        local value = self._proxy:GetNpcAttribValueOptimise(self._uuid, self._exStageButtonEffectEnergy49Attrib)
        if value >= self._exStageButtonEffectEnergyThreshold then
            step = EX_BUTTON_EFFECT_STEP.Core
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
                self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1, 0, 0)
            end
        end
    end
end

-- 对应圈内 Buff 获得、移除和初始化：同步技能1/2提示，不额外限制阶段。
---@param isActive boolean
function XCharR5LivH2:SyncCircleSkillButtonEffects(isActive)
    if not self._circleSkillButtonEffectBuffs then
        return
    end

    for _, buffId in ipairs(self._circleSkillButtonEffectBuffs) do
        local hasBuff = self._proxy:CheckBuffByKind(self._uuid, buffId)
        if isActive and not hasBuff then
            self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1, 0, 0)
        elseif not isActive and hasBuff then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

-- 对应属性 50 变化和初始化：满能量时补加闪避按钮特效，降为未满时清理。
function XCharR5LivH2:SyncDodgeEnergyButtonEffect()
    if not self._dodgeButtonEffectEnergyAttrib then
        return
    end

    local value = self._proxy:GetNpcAttribValueOptimise(self._uuid, self._dodgeButtonEffectEnergyAttrib)
    local maxValue = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, self._dodgeButtonEffectEnergyAttrib)
    local isFull = maxValue > 0 and value >= maxValue
    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, self._fullDodgeEnergyButtonEffectBuff)
    if isFull and not hasBuff then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._fullDodgeEnergyButtonEffectBuff, 1, 0, 0)
    elseif not isFull and hasBuff then
        self._proxy:RemoveBuff(self._uuid, self._fullDodgeEnergyButtonEffectBuff)
    end
end

-- 普通闪避能量变化和初始化：为0时显示禁用提示，恢复后移除；不影响长按释放条件。
function XCharR5LivH2:SyncEmptyDodgeEnergyButtonEffect()
    local value = self._proxy:GetNpcAttribValueOptimise(self._uuid, self._normalDodgeEnergyAttrib)
    local isEmpty = value == 0
    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, self._emptyDodgeEnergyButtonEffectBuff)
    if isEmpty and not hasBuff then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._emptyDodgeEnergyButtonEffectBuff, 1, 0, 0)
    elseif not isEmpty and hasBuff then
        self._proxy:RemoveBuff(self._uuid, self._emptyDodgeEnergyButtonEffectBuff)
    end
end

-- 1技能额外生花天赋：106101702每级提供10%概率，最高按5级/50%计算。
---@return boolean
function XCharR5LivH2:IsSkill1ExtraFlowerTriggered()
    local chancePercent = self:GetSkill1ExtraFlowerChancePercent()
    if chancePercent <= 0 then
        return false
    end

    local isTriggered = self._proxy:Random(1, 100) <= chancePercent

    return isTriggered
end

-- 1技能额外生花概率：未持有106101702或等级为0时返回0，等级最高按5级计算。
---@return number
function XCharR5LivH2:GetSkill1ExtraFlowerChancePercent()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._skill1ExtraFlowerTalentBuff)
    if not success or not talentLevel then
        return 0
    end

    talentLevel = min(max(talentLevel, 0), self._skill1ExtraFlowerMaxTalentLevel)
    if talentLevel <= 0 then
        return 0
    end

    return talentLevel * self._skill1ExtraFlowerChancePerLevel
end

-- 圈内普攻最后一段：持有722且当前在技能3场景圈内时，按722等级概率额外生成一朵普通花。
---@param skillActionId number
function XCharR5LivH2:TryLaunchCircleAtk5Flower(skillActionId)
    if skillActionId ~= self._atk5ShootId or not self._proxy:CheckBuffByKind(self._uuid, self._circleEmpowerBuff) then
        return
    end

    local chancePercent = self:GetCircleAtk5FlowerChancePercent()
    if chancePercent <= 0 or self._proxy:Random(1, 100) > chancePercent then
        return
    end

    self:LaunchFlowerMisByCount(1)
end

-- 722概率读取：等级1-5依次为10/20/30/40/50%，未持有或超出配置范围时不触发。
---@return number
function XCharR5LivH2:GetCircleAtk5FlowerChancePercent()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._circleAtk5FlowerTalentBuff)
    if not success or not talentLevel then
        return 0
    end

    talentLevel = floor(talentLevel)
    return self._circleAtk5FlowerChanceByTalentLevel[talentLevel] or 0
end

-- skill4Ex解锁检查：拥有天赋标记且属性51满时，把Ball4切到一次性的skill4Ex，不添加UI可用提示。
function XCharR5LivH2:TrySetSkill4SkGroupToEx()
    if self._isSkill4ExSkGroupActive then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, self._skill4ExTalentMarkBuff) then
        return
    end

    if not self:IsSkill4ExChargeFull() then
        return
    end

    self._proxy:SetSkillGroup(self._uuid, Ball4, self._skillGroups.skill4Ex)
    self._isSkill4ExSkGroupActive = true
end

-- skill4Ex充能检查：读取1061自身51号属性，只有当前值达到上限才允许解锁skill4Ex。
---@return boolean
function XCharR5LivH2:IsSkill4ExChargeFull()
    local value = self._proxy:GetNpcAttribValueOptimise(self._uuid, SKILL4_EX_CHARGE_ATTRIB)
    local maxValue = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, SKILL4_EX_CHARGE_ATTRIB)
    if not value or not maxValue or maxValue <= 0 then
        return false
    end

    return value >= maxValue
end

-- skill4Ex使用后恢复：把Ball4切回普通skill4，并清除强化四解锁状态。
function XCharR5LivH2:SetSkill4SkGroupToNormal()
    if not self._isSkill4ExSkGroupActive then
        return
    end

    self._proxy:SetSkillGroup(self._uuid, Ball4, self._skillGroups.skill4)
    self._isSkill4ExSkGroupActive = false
end

-- skill4Ex使用判定：当前只认固定actionId 1055041，避免依赖skill group last hit。
---@param skillId number
---@return boolean
function XCharR5LivH2:IsSkill4ExUsed(skillId)
    if not skillId then
        return false
    end

    return skillId == self._skill4ExActionId
end

-- 对应106101710：FC期间生成或重定位三技能圈时使用50米905，优先于1705尺寸天赋。
---@return number|nil
function XCharR5LivH2:GetR5LivSceneCircleMisId()
    if not self._isFullChainHyperComputeActive or not self._proxy:CheckBuffByKind(self._uuid, self._fullChainHyperComputeTalentBuff) then
        return nil
    end

    return self._fullChainSceneCircleMisId
end

-- FullChain领域生花触发检查：仅在领域活跃且当前确为1/2技能动作时定点生花。
---@param skillActionId number
---@return boolean
function XCharR5LivH2:IsFullChainSkillFlowerTrigger(skillActionId)
    if not self._isFullChainHyperComputeActive or not self._proxy:CheckBuffByKind(self._uuid, self._fullChainHyperComputeTalentBuff) then
        return false
    end

    return skillActionId == self._sk1Id or skillActionId == self._sk2Id
end

-- 普通flowerTrigger：按常规队友/自身范围规则生成花，并记录导弹UUID用于死亡清理。
---@param count number
function XCharR5LivH2:LaunchFlowerMisByCount(count)
    if not count or count <= 0 then
        return
    end

    local posList = self:BuildFlowerPositionList(count)
    for _, pos in ipairs(posList) do
        local suc, uuid = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._flowerLaunchId, self._flowerMisId, pos.x, pos.y, pos.z, pos.x, pos.y, pos.z, 1)
        if suc and uuid then
            self._flowerMisList[uuid] = true
            if IsDebug then
                Debug("Char1061 record flower missile UUID:", uuid, "launchId:", self._flowerLaunchId)
            end
        end
    end
end

-- FC flowerTrigger：按FC路线计算目标位置，直接在对应玩家位置生成花。
function XCharR5LivH2:LaunchFullChainFlowerMis()
    local posList = self:BuildFullChainFlowerPositionList()
    for _, pos in ipairs(posList) do
        local suc, uuid = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._flowerLaunchId, self._flowerMisId, pos.x, pos.y, pos.z, pos.x, pos.y, pos.z, 1)
        if suc and uuid then
            self._flowerMisList[uuid] = true
        end
    end
end

-- atk5Shoot帧事件：从1061前上方发射A段飞行导弹到前方落点。
function XCharR5LivH2:LaunchAtk5ShootMis()
    local bornX, bornY, bornZ = self._proxy:GetNpcOffsetPositionByFacingOptimise(self._uuid, 0, 0, 0, self._atk5ShootBornForwardOffset)
    local destinationX, destinationY, destinationZ = self._proxy:GetNpcOffsetPositionByFacingOptimise(self._uuid, 0, 0, 0, self._atk5ShootDestinationForwardOffset)
    self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._atk5ShootMisLaunchId, self._atk5ShootMisId, bornX, bornY + self._atk5ShootBornHeightOffset, bornZ, destinationX, destinationY, destinationZ, 1)
end

-- 普通生花位置：从 self 槽起步套用六槽路线；缺失队友槽生远花，有效目标落点失败仍回退自身近处。
---@param count number
---@return table
function XCharR5LivH2:BuildFlowerPositionList(count)
    self._flowerPositionList = self._flowerPositionList or {}
    local posList = self._flowerPositionList
    for index = #posList, 1, -1 do
        posList[index] = nil
    end
    local validTeamList = self:GetValidFlowerTeamList()
    local route = self._ordinaryFlowerRoute
    local routeLength = #route
    if routeLength <= 0 then
        return posList
    end

    local startIndex = self:GetOrdinaryFlowerRouteStartIndex(#validTeamList)
    for offset = 0, count - 1 do
        local routeIndex = ((startIndex + offset - 1) % routeLength) + 1
        local pos = self:GetOrdinaryFlowerPosByRouteSlot(route[routeIndex], validTeamList)
        if pos then
            insert(posList, pos)
        end
    end

    return posList
end

-- 普通生花起点：两名有效队友时交替从两个 self 槽出发，让默认两朵花轮流覆盖两名队友。
---@param teammateCount number
---@return number
function XCharR5LivH2:GetOrdinaryFlowerRouteStartIndex(teammateCount)
    if teammateCount < 2 then
        return self._ordinaryFlowerPrimaryStartIndex
    end

    local startIndex = self._ordinaryFlowerNextStartIndex
    if startIndex == self._ordinaryFlowerPrimaryStartIndex then
        self._ordinaryFlowerNextStartIndex = self._ordinaryFlowerSecondaryStartIndex
    else
        self._ordinaryFlowerNextStartIndex = self._ordinaryFlowerPrimaryStartIndex
    end

    return startIndex
end

-- 普通生花槽位：self 生近花，有效队友生队友花，缺失的队友槽生自身远花。
---@param routeSlot string
---@param teammateList table
---@return table|nil
function XCharR5LivH2:GetOrdinaryFlowerPosByRouteSlot(routeSlot, teammateList)
    if routeSlot == "self" then
        return self:GetFlowerPosAroundNpc(self._uuid, self._flowerSelfNearMinDistance, self._flowerSelfNearMaxDistance)
    end

    local teammateUuid = 0
    if routeSlot == "teammate1" then
        teammateUuid = teammateList[1] or 0
    elseif routeSlot == "teammate2" then
        teammateUuid = teammateList[2] or 0
    end

    if teammateUuid ~= 0 then
        return self:GetFlowerPosAroundNpc(teammateUuid, self._flowerTeamMinDistance, self._flowerTeamMaxDistance)
    end

    return self:GetFlowerPosAroundNpc(self._uuid, self._flowerSelfFarMinDistance, self._flowerSelfFarMaxDistance)
end

-- FC生花位置：按当前人数选择路线，每生成一朵推进游标，同一轮FC内下个技能继续。
---@return table
function XCharR5LivH2:BuildFullChainFlowerPositionList()
    self._fullChainFlowerPositionList = self._fullChainFlowerPositionList or {}
    local posList = self._fullChainFlowerPositionList
    for index = #posList, 1, -1 do
        posList[index] = nil
    end
    local selfX, selfY, selfZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local selfPos = { x = selfX, y = selfY, z = selfZ }

    local teammateList = self:GetValidFullChainTeammateList()
    local route = self:GetFullChainFlowerRoute(#teammateList)
    local routeLength = #route
    if routeLength <= 0 then
        return posList
    end

    for _ = 1, self._fullChainFlowerCount do
        local routeIndex = ((self._fullChainFlowerRouteIndex - 1) % routeLength) + 1
        local targetUuid = self:GetFullChainFlowerRouteTarget(route[routeIndex], teammateList)
        insert(posList, self:GetNpcPositionOrFallback(targetUuid, selfPos))
        self._fullChainFlowerRouteIndex = (routeIndex % routeLength) + 1
    end

    return posList
end

-- FC路线选择：3人用六格镜像路线，2人自己/队友交替，1人全部回到自己。
---@param teammateCount number
---@return table
function XCharR5LivH2:GetFullChainFlowerRoute(teammateCount)
    if teammateCount >= 2 then
        return self._fullChainFlowerRoute3P
    end

    if teammateCount == 1 then
        return self._fullChainFlowerRoute2P
    end

    return self._fullChainFlowerRoute1P
end

-- FC路线槽位解析：把self/teammate1/teammate2映射到有效玩家，缺失时回退到1061。
---@param routeSlot string
---@param teammateList table
---@return number
function XCharR5LivH2:GetFullChainFlowerRouteTarget(routeSlot, teammateList)
    if routeSlot == "teammate1" then
        return teammateList[1] or self._uuid
    end

    if routeSlot == "teammate2" then
        return teammateList[2] or self._uuid
    end

    return self._uuid
end

-- FC有效队友列表：不使用普通生花的45米距离限制，只过滤无效/死亡队友。
---@return table
function XCharR5LivH2:GetValidFullChainTeammateList()
    self._fullChainFlowerTeamList = self._fullChainFlowerTeamList or {}
    local validTeamList = self._fullChainFlowerTeamList
    for index = #validTeamList, 1, -1 do
        validTeamList[index] = nil
    end
    local teamList = self._proxy:GetPlayerNpcList()
    if not teamList then
        return validTeamList
    end

    for _, uuid in ipairs(teamList) do
        if uuid and uuid ~= 0 and uuid ~= self._uuid and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            insert(validTeamList, uuid)
        end
    end

    return validTeamList
end

-- FC目标位置：花直接生在目标当前位置；目标位置取不到时使用1061位置兜底。
---@param npcUUID number
---@param fallbackPos table
---@return table
function XCharR5LivH2:GetNpcPositionOrFallback(npcUUID, fallbackPos)
    if npcUUID and npcUUID ~= 0 then
        local x, y, z = self._proxy:GetNpcPositionOptimise(npcUUID)
        return { x = x, y = y, z = z }
    end
    return fallbackPos
end

-- 普通生花有效队友：只选择存活且距1061不超过45米的队友参与常规摆花。
---@return table
function XCharR5LivH2:GetValidFlowerTeamList()
    self._validFlowerTeamList = self._validFlowerTeamList or {}
    local validTeamList = self._validFlowerTeamList
    for index = #validTeamList, 1, -1 do
        validTeamList[index] = nil
    end
    local teamList = self._proxy:GetPlayerNpcList()
    local selfPositionX, _, selfPositionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    if not teamList then
        return validTeamList
    end

    for _, uuid in ipairs(teamList) do
        if uuid and uuid ~= 0 and uuid ~= self._uuid and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            local teamPositionX, _, teamPositionZ = self._proxy:GetNpcPositionOptimise(uuid)
            local dx = selfPositionX - teamPositionX
            local dz = selfPositionZ - teamPositionZ
            if dx * dx + dz * dz <= self._flowerValidTeamMaxDistance * self._flowerValidTeamMaxDistance then
                insert(validTeamList, uuid)
            end
        end
    end

    return validTeamList
end

-- 普通生花候选点：在目标前方120度扇区内随机取点，再修正到最近可行走面。
---@param npcUUID number
---@param minDistance number
---@param maxDistance number
---@return table|nil
function XCharR5LivH2:GetFlowerPosAroundNpc(npcUUID, minDistance, maxDistance)
    local retryCount = self._flowerPositionRetryCount or 1
    local targetUuid = npcUUID
    local minRadius = minDistance
    local maxRadius = maxDistance
    while true do
        for _ = 1, retryCount do
            local pos = self:GetRandomFrontSectorPos(targetUuid, minRadius, maxRadius)
            if pos then
                local navMeshPos = self:GetFlowerNavMeshPos(pos)
                if navMeshPos then
                    return navMeshPos
                end
            end
        end
        if targetUuid == self._uuid then
            break
        end
        targetUuid = self._uuid
        minRadius = self._flowerSelfNearMinDistance
        maxRadius = self._flowerSelfNearMaxDistance
    end
    local selfX, selfY, selfZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local selfPos = { x = selfX, y = selfY, z = selfZ }
    return self:GetFlowerNavMeshPos(selfPos) or selfPos
end

-- 普通生花随机点：按目标朝向、角度和距离生成单个候选位置。
---@param npcUUID number
---@param minDistance number
---@param maxDistance number
---@return table|nil
function XCharR5LivH2:GetRandomFrontSectorPos(npcUUID, minDistance, maxDistance)
    if not npcUUID or npcUUID == 0 then
        return nil
    end

    local angle = self._proxy:RandomFloat(-self._flowerFrontAngleRange, self._flowerFrontAngleRange)
    local minDistanceSq = minDistance * minDistance
    local maxDistanceSq = maxDistance * maxDistance
    local distance = sqrt(self._proxy:RandomFloat(minDistanceSq, maxDistanceSq))
    local x, y, z = self._proxy:GetNpcOffsetPositionByFacingOptimise(npcUUID, 0, angle, 0, distance)
    _tempFlowerPos.x, _tempFlowerPos.y, _tempFlowerPos.z = x, y, z
    return _tempFlowerPos
end

-- 普通生花可到达NavMesh修正：用丽芙到候选点的空气墙检测和50米检验范围查最近可到达点，返回点不再做丽芙50米二次裁剪。
---@param pos table
---@return table|nil
function XCharR5LivH2:GetFlowerNavMeshPos(pos)
    if not pos then
        return nil
    end

    local x, y, z = self._proxy:FindReachableNavMeshNearPointOptimise(self._uuid, pos.x, pos.y, pos.z, self._flowerNavMeshRayHeightOffset, self._flowerNavMeshWallInset, self._flowerNavMeshCheckExtents.x, self._flowerNavMeshCheckExtents.y,
        self._flowerNavMeshCheckExtents.z)

    if IsDebug then
        Debug("Char1061 flower navmesh adjust", "origin:", pos.x, pos.y, pos.z, "navmesh:", x, y, z)
    end
    -- 每个落点会保存在生花列表中，必须保留独立坐标快照。
    return { x = x, y = y, z = z }
end

return XCharR5LivH2
