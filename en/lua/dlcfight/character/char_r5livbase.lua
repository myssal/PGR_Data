--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------

---@diagnostic disable: param-type-mismatch, unnecessary-if, undefined-field
---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---R5 丽芙公共战斗脚本基类。
---1055/1061 只在子类中覆盖差异配置和少量专属帧事件，Core2、治疗和场景圈等公共流程集中在这里。
---@class Char_R5LivBase : XRelinkCharBase
---@field _frontDodgeId number
---@field _backDodgeId number
---@field _atk4Id number
---@field _atk4stId number
---@field _atk5ShootId number
---@field _white2Id number
---@field _sk1Id number
---@field _sk2Id number
---@field _sk3Id number
---@field _ultimateActionId number
---@field _airInterruptSourceActionIds table
---@field _airInterruptTargetActionIds table
---@field _phase1CoreSkId number
---@field _core1Id number
---@field _core2Id number
---@field _coreFollowUpBBKey number
---@field _pursue1Id number
---@field _pursue2Id number
---@field _whiteCombo4SkIds table
---@field _phase1CoreCamBuffLeftA number
---@field _phase1CoreCamBuffLeftB number
---@field _phase1CoreCamBuffRightA number
---@field _phase1CoreCamBuffRightB number
---@field _atk4ChargeCamBuffL1a number
---@field _atk4ChargeCamBuffL1b number
---@field _atk4ChargeCamBuffL2a number
---@field _atk4ChargeCamBuffL2b number
---@field _atk4ChargeCamBuffRightA number
---@field _atk4ChargeCamBuffRightB number
---@field _chargeCamClearMagic number
---@field _sk2Ex1LeftCamBuff number
---@field _normalBuff number
---@field _dodgeSuccessBuff number
---@field _dodgeAtk4OpenMagic number
---@field _airInterruptAfterimageBuff number
---@field _airInterruptDisappearEffectBuff number
---@field _airInterruptHideSelfBuff number
---@field _airInterruptAppearEffectBuff number
---@field _sk3AltBuff number
---@field _sk3AltCountdownSeconds number
---@field _skill3HealTalentBuff number
---@field _skill3HealTalentMaxLevel number
---@field _skill3TalentHealMagic number
---@field _skill3TalentHealEffectMagic number
---@field _teamHealBuff number
---@field _teamHealEffectBuff number
---@field _limitRebornEffectMagicIds table
---@field _limitRevivedTargets table<number, boolean>
---@field _core2MarkBuff number
---@field _core2VulnBuff number
---@field _core2HiddenMarkBuff number
---@field _coreSkReadyBuff number
---@field _coreSkChargeAttrib number
---@field _exBuff number
---@field _sk2Ex2WindowBuff number
---@field _exEnergyBuff number
---@field _clearExEnergyMagic number
---@field _core2DamageMagic1 number
---@field _core2DamageMagic2 number
---@field _circleEmpowerBuff number
---@field _sceneCircleRelocateTalentBuff number
---@field _sceneCircleSizeTalentBuff number
---@field _sceneCircleSizeTalentMaxLevel number
---@field _sceneCircleHealAmpTalentBuff number
---@field _sceneCircleHealAmpBuff number
---@field _sceneCircleOffenseTalentBuff number
---@field _sceneCircleOffenseTalentMaxLevel number
---@field _sceneCircleCritRateUpBuff number
---@field _sceneCircleWeakSuperArmorBuff number
---@field _sceneCircleOffenseBasicAttackSkillIds table
---@field _atk4ShootLaunchIds table
---@field _atk4ShootCount number
---@field _atk4ShootMisId number
---@field _atk4ShootEnergyMagic number
---@field _atk4ShootMinInterval number
---@field _atk4ShootMaxInterval number
---@field _white3LaunchId number
---@field _white3MisId number
---@field _white4LaunchId number
---@field _white4MisId number
---@field _scenePositionMisLaunchId number
---@field _scenePositionMisId number
---@field _sceneCircleMisLaunchId number
---@field _sceneCircleMisId number
---@field _sceneCircleSizeTalentMisIds table
---@field _core2Damage2LaunchId number
---@field _core2Damage2MisId number
---@field _sk1DamageAnchorMisId number
---@field _sk1DamageMisLaunchId number
---@field _sk1DamageMisHeightOffset number
---@field _sceneInputTimingId number
---@field _sceneInputKeys table
---@field _white3MisInfo table
---@field _scenePositionMisUuid number|false
---@field _sceneCircleMisList table
---@field _sceneCircleTalentRelocateUsed boolean
---@field _linkEffectFxName1 string
---@field _linkEffectFxName2 string
---@field _linkEffectSelfJoint string
---@field _linkEffectTargetJoint string
---@field _lastEndedSkId number|false
---@field _applyNormalEnergyOnEnterEx boolean
---@field _sk1DamageAnchorMisUuid number|false
---@field _sk1DamageAnchorPos table|false
---@field _sk1DamageAnchorStorage table
---@field _sceneCircleRemoveList table
---@field _core2DamagedTargets table
---@field _linkEffectLinkId1 number
---@field _linkEffectLinkId2 number
local CharR5LivBase = XClass(Base, "Char_R5LivBase")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local Ball1 = ENpcOperationKey.Ball1
local Ball2 = ENpcOperationKey.Ball2
local Ball3 = ENpcOperationKey.Ball3
local pairs = pairs
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcDamage = EWorldEvent.NpcDamage
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local MissileCreate = EWorldEvent.MissileCreate
local MissileDead = EWorldEvent.MissileDead
local MissileHit = EWorldEvent.MissileHit
local NpcChangeDamageBeforeCalc = EWorldEvent.NpcChangeDamageBeforeCalc
local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local Attack = ENpcOperationKey.Attack
local ipairs = ipairs
local Dying = ENpcAction.Dying
local Revive = ENpcAction.Revive
local Death = ENpcAction.Death
local insert = table.insert
local min = math.min
local max = math.max
local Enemy = ENpcTargetType.Enemy
local Ball4 = ENpcOperationKey.Ball4
local Dodge = ENpcOperationKey.Dodge

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local POISE_BREAK_ACTION_ID = 1055028
local GROUND_RAY_DISTANCE = 200
local LIMIT_ACTION_ID = 1055040
local LIMIT_HEAL_MAGIC_ID = 105501048

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

-- 初始化两名丽芙共用的动作、Buff、子弹和运行状态，再由子类补齐差异配置并挂载默认技能组。
---@param isGainControl boolean
function CharR5LivBase:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 公共动作与技能
    self._frontDodgeId = 1055011
    self._backDodgeId = 1055012
    self._atk4Id = 1055004
    self._atk4stId = 1055029
    self._atk5ShootId = 1055006
    self._white2Id = 1055017
    self._sk1Id = 1055007
    self._sk2Id = 1055008
    self._sk3Id = 1055009
    self._ultimateActionId = 1055036
    self._airInterruptSourceActionIds = {
        [self._atk4Id] = true,
        [self._atk4stId] = true,
        [1055005] = true,
        [self._atk5ShootId] = true,
        [1055025] = true,
        [1055026] = true,
        [self._white2Id] = true,
    }
    self._airInterruptTargetActionIds = {
        [self._frontDodgeId] = true,
        [self._backDodgeId] = true,
        [self._sk1Id] = true,
        [self._sk2Id] = true,
        [self._sk3Id] = true,
        [1055037] = true,
    }
    self._phase1CoreSkId = 1055013
    self._core1Id = 1055020
    self._core2Id = 1055021
    self._coreFollowUpBBKey = 1055001
    self._pursue1Id = 1055038
    self._pursue2Id = 1055039
    self._whiteCombo4SkIds = { 1055016, 1055017, 1055018, 1055019 }

    -- 公共 Buff、Magic、伤害与属性
    self._phase1CoreCamBuffLeftA = 105501410
    self._phase1CoreCamBuffLeftB = 105501411
    self._phase1CoreCamBuffRightA = 105501412
    self._phase1CoreCamBuffRightB = 105501413
    self._atk4ChargeCamBuffL1a = 105501444
    self._atk4ChargeCamBuffL1b = 105501445
    self._atk4ChargeCamBuffL2a = 105501446
    self._atk4ChargeCamBuffL2b = 105501447
    self._atk4ChargeCamBuffRightA = 105501456
    self._atk4ChargeCamBuffRightB = 105501457
    self._chargeCamClearMagic = 105501448
    self._sk2Ex1LeftCamBuff = 105501469
    self._normalBuff = 105501103
    self._dodgeSuccessBuff = 105501106
    self._dodgeAtk4OpenMagic = 105501107
    self._airInterruptAfterimageBuff = 105501226
    self._airInterruptDisappearEffectBuff = 105501215
    self._airInterruptHideSelfBuff = 105501227
    self._airInterruptAppearEffectBuff = 105501216
    self._sk3AltBuff = 105501112
    self._sk3AltCountdownSeconds = 20
    -- 1055/1061 共用三技能天赋：sk3TalentHeal 帧事件按天赋等级触发全队治疗。
    self._skill3HealTalentBuff = 106101706
    self._skill3HealTalentMaxLevel = 5
    self._skill3TalentHealMagic = 106101842
    self._skill3TalentHealEffectMagic = 106101843
    self._teamHealBuff = 105501027
    self._teamHealEffectBuff = 105501222
    self._limitRebornEffectMagicIds = { 1000477, 1000478 }
    self._limitRevivedTargets = {}
    self._core2MarkBuff = 105501108
    self._core2VulnBuff = 105501109
    self._core2HiddenMarkBuff = 105501207
    self._coreSkReadyBuff = 105501104
    self._coreSkChargeAttrib = 49
    self._exBuff = 105501115
    self._sk2Ex2WindowBuff = 105501139
    self._exEnergyBuff = 105501310
    self._clearExEnergyMagic = 105501337
    self._core2DamageMagic1 = 105501025
    self._core2DamageMagic2 = 105501026
    -- 三技能场景圈周期性给圈内自身添加的强化 Buff；持有时强化多个技能效果（skill1 伤害选弹等）。
    self._circleEmpowerBuff = 105501101
    self._sceneCircleRelocateTalentBuff = 106101704
    self._sceneCircleSizeTalentBuff = 106101705
    self._sceneCircleSizeTalentMaxLevel = 5
    self._sceneCircleHealAmpTalentBuff = 106101707
    self._sceneCircleHealAmpBuff = 106101803
    self._sceneCircleOffenseTalentBuff = 106101708
    self._sceneCircleOffenseTalentMaxLevel = 5
    self._sceneCircleCritRateUpBuff = 106101805
    self._sceneCircleWeakSuperArmorBuff = 106101806
    self._sceneCircleOffenseBasicAttackSkillIds = {
        [1055001] = true,
        [1055002] = true,
        [1055003] = true,
        [1055004] = true,
        [1055005] = true,
        [1055006] = true,
        [1055029] = true,
    }

    -- 普攻4乱射由单次帧事件启动；十个发射位每轮随机抽取六个，1055默认使用B段伤害子弹。
    self._atk4ShootLaunchIds = {
        105500405,
        105500406,
        105500407,
        105500408,
        105500409,
        105500410,
        105500411,
        105500412,
        105500413,
        105500414,
    }
    self._atk4ShootCount = 6
    self._atk4ShootMisId = 105500418
    self._atk4ShootEnergyMagic = 105501314
    self._atk4ShootMinInterval = 0.04
    self._atk4ShootMaxInterval = 0.08

    -- 白球、场景圈、Core2 与一技能伤害使用的子弹
    self._white3LaunchId = 105501802
    self._white3MisId = 105501802
    self._white4LaunchId = 105501912
    self._white4MisId = 105501912
    self._scenePositionMisLaunchId = 105500901
    self._scenePositionMisId = 105500902
    self._sceneCircleMisLaunchId = 105500901
    self._sceneCircleMisId = 105500901
    self._sceneCircleSizeTalentMisIds = {
        105500906,
        105500907,
        105500908,
        105500909,
        105500910,
    }
    self._core2Damage2LaunchId = 105502114
    self._core2Damage2MisId = 105502114
    -- skill1 伤害锚点子弹与发射配置；普通/EX 伤害子弹 ID 由子类注入。
    self._sk1DamageAnchorMisId = 105500721
    self._sk1DamageMisLaunchId = 105500707
    self._sk1DamageMisHeightOffset = 3

    -- 一、二技能前摇期间重建场景圈所需的输入时机
    self._sceneInputTimingId = 13
    self._sceneInputKeys = { Ball1, Ball2, Ball3 }

    -- 跨帧保存的子弹、连线、动作和场景圈状态
    self._white3MisInfo = self._white3MisInfo or {}
    for key in pairs(self._white3MisInfo) do
        self._white3MisInfo[key] = nil
    end
    self._scenePositionMisUuid = false
    self._sceneCircleMisList = self._sceneCircleMisList or {}
    for key in pairs(self._sceneCircleMisList) do
        self._sceneCircleMisList[key] = nil
    end
    self._sceneCircleTalentRelocateUsed = false
    self._linkEffectFxName1 = "FxR5LifuTongyongEle021"
    self._linkEffectFxName2 = "FxR5LifuTongyongEle022"
    self._linkEffectSelfJoint = "WeaponCase3"
    self._linkEffectTargetJoint = "HitCase"
    self._lastEndedSkId = false
    self._applyNormalEnergyOnEnterEx = false
    self._sk1DamageAnchorMisUuid = false
    self._sk1DamageAnchorPos = false

    -- 子类在这里注入差异配置，例如 skillGroup、1061 伤害 ID、1055 飞刃参数等。
    if self.InitR5LivChildConfig then
        self:InitR5LivChildConfig()
    end

    -- 根据已恢复的阶段和同步核心进度重建按键，不重放变身或能量收益。
    self._proxy:RegisterBBSync(1, self._uuid, self._coreFollowUpBBKey)
    self:RestoreR5LivSkillGroups()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

-- 自身获得 Buff 时先分发给子类，再维护三技能派生窗口与二阶段二技能的技能组。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function CharR5LivBase:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid then
        return
    end

    if self.OnR5LivSelfAddBuffEvent then
        self:OnR5LivSelfAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    end

    if buffId == self._sk3AltBuff then
        self._proxy:SetSkillGroup(self._uuid, Ball3, self._skillGroups.skill3_2)
        self._proxy:StartButtonCountDown(self._uuid, Ball3, self._sk3AltCountdownSeconds)
    end

    if buffId == self._sk2Ex2WindowBuff and self:IsExStage() then
        self._proxy:SetSkillGroup(self._uuid, Ball2, self._skillGroups.skill2Ex2)
    end
end

-- 场景圈周期命中自身时结算圈内治疗和暴击增幅天赋。
---@param missileUUID number
---@param targetNpcUUID number
---@param launcherNpcUUID number
function CharR5LivBase:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)

    if launcherNpcUUID ~= self._uuid or targetNpcUUID ~= self._uuid then
        return
    end

    if not self._sceneCircleMisList or not self._sceneCircleMisList[missileUUID] then
        return
    end

    self:TryAddSceneCircleHealAmpBuffFromSceneCircleHit()
end

-- Buff 移除先交给子类处理特殊对象，再维护离圈重定位和限时技能组的回退。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function CharR5LivBase:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if self.OnR5LivRemoveBuffEventBeforeSelfGuard and self:OnR5LivRemoveBuffEventBeforeSelfGuard(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId) then
        return
    end

    if npcUUID ~= self._uuid then
        return
    end

    -- 对应空闪或空中破韧的隐藏结束：恢复角色显示时补播出现特效。
    if buffId == self._airInterruptHideSelfBuff then
        self._proxy:AddBuff(self._uuid, self._airInterruptAppearEffectBuff)
    end

    self:TryRelocateSceneCircleOnCircleEmpowerBuffRemoved(buffId)

    if buffId == self._sk3AltBuff then
        self._proxy:SetSkillGroup(self._uuid, Ball3, self._skillGroups.skill3)
        self._proxy:ClearButtonCountDown(self._uuid, Ball3)
    end

    if buffId == self._sk2Ex2WindowBuff and self:IsExStage() then
        self._proxy:SetSkillGroup(self._uuid, Ball2, self._skillGroups.skill2Ex1)
    end
end

-- 将任意 NPC 的死亡事件分发给子类，用于清除飞刃等由角色脚本持有的对象记录。
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function CharR5LivBase:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)

    if self.OnR5LivNpcDieEvent then
        self:OnR5LivNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    end
end

-- 自身动作结束时记录衔接来源，清理普攻弱霸体，并结束本轮 Core2 目标收集。
---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function CharR5LivBase:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    self._lastEndedSkId = skillId

    -- 两帧之间被打断时，也不能把本次复活目标带到下次极限技。
    if skillId == LIMIT_ACTION_ID then
        for uuid in pairs(self._limitRevivedTargets) do
            self._limitRevivedTargets[uuid] = nil
        end
    end

    self:TryRemoveSceneCircleWeakSuperArmorOnBasicAttackEnd(skillId)

    if skillId == self._core2Id then
        self._core2DamagedTargets = self._core2DamagedTargets or {}
        for key in pairs(self._core2DamagedTargets) do
            self._core2DamagedTargets[key] = nil
        end
        return
    end
end

-- 自身造成伤害时分发子类事件，并完成 Core2 的目标记录、标记消耗和易伤层数结算。
---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param physicalDamage number
---@param elementDamage number
---@param elementType number
---@param realDamage number
---@param isCritical boolean
function CharR5LivBase:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical)
    if launcherId ~= self._uuid then
        return
    end

    if self.OnR5LivDamageBySelf then
        self:OnR5LivDamageBySelf(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical)
    end

    if magicId == self._core2DamageMagic2 then
        if targetId and targetId ~= 0 then
            self._proxy:RemoveBuff(targetId, self._core2HiddenMarkBuff)
        end
    end

    if magicId == self._core2DamageMagic1 then
        self._core2DamagedTargets = self._core2DamagedTargets or {}
        self._core2DamagedTargets[targetId] = true
        return
    end

    if magicId == self._core2DamageMagic2 then
        local stacks = self._proxy:GetBuffStacks(targetId, self._core2MarkBuff) or 0
        if stacks > 0 then
            if stacks < 1 then
                stacks = 1
            elseif stacks > 10 then
                stacks = 10
            end

            self._proxy:ApplyMagic(self._uuid, targetId, self._core2VulnBuff, stacks, 0, 0)
            self._proxy:RemoveBuff(targetId, self._core2MarkBuff)
        end
        return
    end
end

-- 统一承接角色帧事件：子类事件优先，随后处理场景圈、镜头、白球、治疗和 Core2 公共流程。
---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function CharR5LivBase:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end

    -- 子类优先处理自己的专属帧事件；返回 true 表示本帧事件已消费，base 不再继续匹配。
    if self.HandleR5LivChildKeyframeEvent and self:HandleR5LivChildKeyframeEvent(eventName, skillActionId, keyFrameId, skillId) then
        return
    end

    -- 创建场景时完整替换旧定位点和旧圈；主动换位只搬迁现有场景。
    if eventName == "createScenePosition" then
        if IsDebug then
            Warning("R5 Liv frame event: createScenePosition")
        end
        self:ClearScenePositionMisAndCircles()
        self:LaunchScenePositionMis()
        self:LaunchSceneCircle()
        self._sceneCircleTalentRelocateUsed = false
        return
    end

    if eventName == "changeScenePosition" then
        self:RelocateSceneCircleToSelf()
        return
    end

    -- skill1 伤害锚点：1055/1061 共用流程，普通/EX 伤害子弹 ID 由子类注入。
    if eventName == "skill1DamageManager" then
        self:LaunchSk1DamageMisAtAnchor()
        return
    end

    if eventName == "jumpToPursue2" then
        local target = self._proxy:GetLockTarget()
        if target == 0 then
            target = self._uuid
        end
        self._proxy:CastActionToSearchTarget(self._uuid, self._pursue2Id, target)
        return
    end

    if eventName == "clearCamera" then
        self:ClearChargeCamBuffs()
        return
    end

    if eventName == "atk4Shoot" then
        self:LaunchAtk4ShootMissiles()
        return
    end

    if eventName == "atk4CameraManager" then
        self:ApplyAtk4CamManagerChargeBuffs()
        return
    end

    if eventName == "skill2Ex1CameraManager" then
        local lockTargetId = self._proxy:GetLockTarget()
        if not lockTargetId or lockTargetId == 0 then
            self._proxy:AddBuff(self._uuid, self._sk2Ex1LeftCamBuff)
            return
        end

        local camAngle = self._proxy:GetCameraPosInfoBySearchTargetOptimise(self._uuid, lockTargetId)
        if camAngle and camAngle < 180 then
            self._proxy:AddBuff(self._uuid, self._sk2Ex1LeftCamBuff)
        end
        return
    end

    if eventName == "changeToNormal" then
        self:EnterNormalStage()
        return
    end

    if eventName == "changeToEx" then
        self:EnterExStage()
        return
    end

    if eventName == "limitReborn" then
        if IsDebug then
            Warning("[R5LimitHeal] limitReborn caster=", launcher, " action=", skillActionId)
        end
        self:RebornDeadTeammatesByLimit()
        return
    elseif eventName == "limitHeal" then
        self:ApplyLimitTeamHeal()
        return
    end

    if eventName == "sk3TalentHeal" then
        self:ApplySkill3TalentTeamHeal()
        return
    end

    if eventName == "skill4Heal" then
        self:ApplySkill4TeamHeal(self._teamHealBuff)
        return
    end

    if eventName == "white3Effect" then
        -- 白三生成后保存可靠落点；即使后续子弹位置不可查，白四仍能在原位置接续效果。
        self._white3MisInfo = self._white3MisInfo or {}
        local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
        local suc, missileUuid = self._proxy:LaunchMissile(self._uuid, self._uuid, self._white3LaunchId, self._white3MisId, 1)
        if suc and missileUuid then
            local success, x, y, z = self._proxy:TryGetMissilePositionByUUIDOptimise(missileUuid)
            if success then
                positionX, positionY, positionZ = x, y, z
            end
            self._white3MisInfo[missileUuid] = { x = positionX, y = positionY, z = positionZ }
        end
        return
    end

    if eventName == "white4Effect" then
        -- 白四逐个复用白三落点，并把已结算的白三子弹移出战场和缓存。
        if self._white3MisInfo then
            for missileUuid, pos in pairs(self._white3MisInfo) do
                self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._white4LaunchId, self._white4MisId, pos.x, pos.y, pos.z, pos.x, pos.y, pos.z, 1)

                self._proxy:SetMissilePositionOptimise(missileUuid, 999, 999, 999)
                self._white3MisInfo[missileUuid] = nil
            end
        end
        return
    end

    if eventName == "linkEffect" then
        -- 连线只对当前有效锁定目标生效，避免生成悬空表现。
        local _, targetNpcUuid = self._proxy:GetLockTarget()
        if not targetNpcUuid or targetNpcUuid == 0 or not self._proxy:CheckNpc(targetNpcUuid) then
            return
        end

        -- 下落攻击优先连接到当前锁定部位；普通锁定没有部位挂点时仍回退敌人 HitCase。
        local targetJoint = self._proxy:GetNpcLockPartBoneName(self._uuid)
        if not targetJoint or targetJoint == "" then
            targetJoint = self._linkEffectTargetJoint
        end
        self._linkEffectLinkId1 = self._proxy:AddLink(self._uuid, self._uuid, targetNpcUuid, self._linkEffectSelfJoint, targetJoint, self._linkEffectFxName1, true)
        self._linkEffectLinkId2 = self._proxy:AddLink(self._uuid, self._uuid, targetNpcUuid, self._linkEffectSelfJoint, targetJoint, self._linkEffectFxName2, true)
        return
    end

    if eventName == "core2Attack" then
        -- Core2 第二段只追击第一段实际命中过且仍存活的目标，结算后清空本轮名单。
        if not self._core2DamagedTargets then
            return
        end

        for recordTargetId, _ in pairs(self._core2DamagedTargets) do
            if recordTargetId and recordTargetId ~= 0 and self._proxy:CheckNpc(recordTargetId) and (not self._proxy:IsNpcDead(recordTargetId)) then
                local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(recordTargetId)
                self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._core2Damage2LaunchId, self._core2Damage2MisId, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
            end
        end
        if self._core2DamagedTargets then
            for key, _ in pairs(self._core2DamagedTargets) do
                self._core2DamagedTargets[key] = nil
            end
        end
        return
    end
end

-- 动作开始后维护一技能锚点、核心技连段，以及白球连段结束后的核心就绪状态。
---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort boolean
function CharR5LivBase:OnNpcCastActionAfterEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionAfterEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    -- skill1 开始时清掉上一轮伤害锚点，避免误用旧位置。
    if SkillId == self._sk1Id then
        self:ClearSk1DamageAnchorRecord()
    end

    if SkillId == self._phase1CoreSkId then
        self:ApplyPhase1CoreCamManagerBuffs()
        if self.OnR5LivPhase1CoreSkAfter then
            self:OnR5LivPhase1CoreSkAfter(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
        end
    end

    if SkillId == self._core1Id then
        -- 核心1后的核心2入口需要跨重连保存，不能只依赖当前按键挂载。
        self._proxy:SetBBInt(1, self._uuid, self._coreFollowUpBBKey, 1)
        self._proxy:SetSkillGroup(self._uuid, Attack, self._skillGroups.core2)
        return
    end

    if SkillId == self._core2Id then
        self._proxy:SetBBInt(1, self._uuid, self._coreFollowUpBBKey, 0)
        self._proxy:SetSkillGroup(self._uuid, Attack, self._skillGroups.atk)
        return
    end

    if self._whiteCombo4SkIds and self._whiteCombo4SkIds[1] then
        for _, id in ipairs(self._whiteCombo4SkIds) do
            if SkillId == id then
                local cur = self._proxy:GetNpcAttribValueOptimise(self._uuid, self._coreSkChargeAttrib)
                local maxValue = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, self._coreSkChargeAttrib)
                if cur == maxValue then
                    local readyStacks = self._proxy:GetBuffStacks(self._uuid, self._coreSkReadyBuff) or 0
                    if readyStacks <= 0 then
                        self._proxy:ApplyMagic(self._uuid, self._uuid, self._coreSkReadyBuff, 1, 0, 0)
                    end
                end
                break
            end
        end
    end
end

-- 新动作开始前处理终结技与破韧技贴地、空中打断残影、圈内普攻弱霸体，并兜底清除被打断的普攻4镜头。
---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort boolean
function CharR5LivBase:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    self:TrySnapToGroundBeforeAction(SkillId)
    self:TryAddAirAttackInterruptAfterimageBuff(SkillId)

    if self:IsAtk4Sk(self._lastEndedSkId) and not self:IsAtk4Sk(SkillId) and not self:ShouldSkipAtk4CamClearOnNextSk(SkillId) then
        self:ClearChargeCamBuffs()
    end

    self:TryApplySceneCircleWeakSuperArmorOnBasicAttack(SkillId)
end

-- 对应 skill1DamageManager：锚点子弹生成时记录位置（1055/1061 共用）。
---@param missileUUID number
function CharR5LivBase:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    self:TryRecordSk1DamageAnchorMisPos(missileUUID)
end

-- 子弹销毁时清理对应缓存；定位点丢失还会连带清掉已无依附对象的场景圈。
---@param MissileUUID number
function CharR5LivBase:OnMissileDeadEvent(MissileUUID)
    -- 锚点子弹死亡只清 UUID，保留已记录位置供 skill1DamageManager 使用。
    if MissileUUID == self._sk1DamageAnchorMisUuid then
        self._sk1DamageAnchorMisUuid = false
    end

    -- 定位点子弹死亡时，圈圈也失去依附目标，需要一起清掉。
    if MissileUUID == self._scenePositionMisUuid then
        self._scenePositionMisUuid = false
        self:ClearSceneCircleMis()
        return
    end

    -- 圈圈子弹可能自然结束；这里只维护记录表，避免后续重复销毁。
    if self._sceneCircleMisList and self._sceneCircleMisList[MissileUUID] then
        self._sceneCircleMisList[MissileUUID] = nil
        return
    end

    if self._white3MisInfo and self._white3MisInfo[MissileUUID] then
        self._white3MisInfo[MissileUUID] = nil
    end
end

-- 两名丽芙极限闪避成功后保留闪反资格；普通状态额外开放普攻4派生。
---@param SourceUUID number
---@param AttackerUUID number
---@param Type number
---@param MissileTemplateId number
function CharR5LivBase:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if SourceUUID ~= self._uuid or Type ~= 1 then
        return
    end

    if IsDebug then
        Warning("R5 Liv dodge success, add dodge success buff")
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._dodgeSuccessBuff, 1, 0, 0)

    -- 普通状态直接接普攻4，不依赖已有连段或续连天赋；强化状态沿用闪反。
    if self._proxy:CheckBuffByKind(self._uuid, self._normalBuff) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._dodgeAtk4OpenMagic, 1, 0, 0)
    end
end

---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param value number
---@param skillId number
function CharR5LivBase:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillId)
    -- 此回调的 value 是引擎结算的治疗量，不等于血条实际增加量（可能溢出）。
    if IsDebug and magicId == LIMIT_HEAL_MAGIC_ID and launcherId == self._uuid then
        Warning("[R5LimitHeal] result target=", targetId, " magic=", magicId, " value=", value)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

-- 每帧监听一、二技能前摇中的新按键，用同一套流程重建三技能场景圈。
---@param dt number
function CharR5LivBase:Update(dt)
    Base.Update(self, dt)
    self:TryCreateScenePositionBySkillInput()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function CharR5LivBase:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid)
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEvent(NpcDamage)
    self._proxy:RegisterEvent(NpcCastActionAfter)
    self._proxy:RegisterEvent(NpcExitAction)
    self._proxy:RegisterEvent(MissileCreate)
    self._proxy:RegisterEvent(MissileDead)
    self._proxy:RegisterEvent(MissileHit)
    self._proxy:RegisterEventByTarget(NpcChangeDamageBeforeCalc, self._uuid)
end

-- 终结技和破韧技在空中起手时贴地；找地失败则在原位继续，只有破韧技在瞬移前播放空闪特效。
---@param skillId number
function CharR5LivBase:TrySnapToGroundBeforeAction(skillId)
    local isPoiseBreak = skillId == POISE_BREAK_ACTION_ID
    if (not isPoiseBreak and skillId ~= self._ultimateActionId) or not self._proxy:CheckNpcOnAir(self._uuid) then
        return
    end

    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local success, groundX, groundY, groundZ = self._proxy:FixGroundPosByNpcOptimise(positionX, positionY, positionZ, positionX, positionY, positionZ, self._uuid, GROUND_RAY_DISTANCE, false)
    if not success then
        return
    end

    if isPoiseBreak then
        self:PlayAirInterruptEffects()
    end
    self._proxy:SetNpcPositionOptimise(self._uuid, groundX, groundY, groundZ, false)
    self._proxy:TeleportResetNpcOnGround(self._uuid)
end

-- 对应 limitReborn：在复活帧立即救起队友并播放复活表现，不在此处施加治疗 Magic。
function CharR5LivBase:RebornDeadTeammatesByLimit()
    local teamList = self._proxy:GetPlayerNpcList()
    for _, uuid in ipairs(teamList) do
        if uuid ~= self._uuid and self._proxy:CheckNpc(uuid)
            and (self._proxy:CheckNpcFullActionState(uuid, Dying, -1)
                or self._proxy:CheckNpcFullActionState(uuid, Revive, -1)
                or self._proxy:CheckNpcFullActionState(uuid, Death, -1)) then
            self._limitRevivedTargets[uuid] = true
            self._proxy:ReviveNpc(self._uuid, uuid)
            for _, magicId in ipairs(self._limitRebornEffectMagicIds) do
                self._proxy:ApplyMagic(self._uuid, uuid, magicId, 1, 0, 0)
            end
        end
    end
end

-- 对应 limitHeal：治疗当前存活队员（含自己），即使远端状态尚未同步，也要包含本次已发起复活的队友。
function CharR5LivBase:ApplyLimitTeamHeal()
    local teamList = self._proxy:GetPlayerNpcList()
    if IsDebug then
        Warning("[R5LimitHeal] limitHeal caster=", self._uuid, " teamCount=", #teamList)
    end
    for _, uuid in ipairs(teamList) do
        if self._proxy:CheckNpc(uuid) and (self._limitRevivedTargets[uuid] or not self._proxy:IsNpcDead(uuid)) then
            if IsDebug then
                local hp = self._proxy:GetNpcAttribValueOptimise(uuid, ENpcAttrib.Life)
                local maxHp = self._proxy:GetNpcAttribMaxValueOptimise(uuid, ENpcAttrib.Life)
                Warning("[R5LimitHeal] apply target=", uuid, " magic=", LIMIT_HEAL_MAGIC_ID, " hp=", hp, "/", maxHp)
            end
            self._proxy:ApplyMagic(self._uuid, uuid, LIMIT_HEAL_MAGIC_ID, 1)
        elseif IsDebug then
            Warning("[R5LimitHeal] skip target=", uuid, " (missing or dead)")
        end
    end
end

-- 对应 sk3TalentHeal：按共享天赋等级治疗全队存活角色（包括自己），并播放独立治疗特效。
function CharR5LivBase:ApplySkill3TalentTeamHeal()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._skill3HealTalentBuff)
    if not success or not talentLevel or talentLevel <= 0 then
        return
    end

    talentLevel = min(talentLevel, self._skill3HealTalentMaxLevel)
    local teamList = self._proxy:GetPlayerNpcList()
    if not teamList then
        return
    end

    for _, uuid in ipairs(teamList) do
        if uuid and uuid ~= 0 and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            self._proxy:ApplyMagic(self._uuid, uuid, self._skill3TalentHealMagic, talentLevel, 0, 0)
            self._proxy:ApplyMagic(self._uuid, uuid, self._skill3TalentHealEffectMagic, 1, 0, 0)
        end
    end
end

-- 对应 skill4Heal/skill4HealEx：使用调用方指定的治疗 Magic 覆盖所有有效队员，并补充治疗表现。
---@param teamHealMagic number
function CharR5LivBase:ApplySkill4TeamHeal(teamHealMagic)
    if not teamHealMagic then
        return
    end

    local teamList = self._proxy:GetPlayerNpcList()
    for _, uuid in ipairs(teamList) do
        if uuid ~= 0 and self._proxy:CheckNpc(uuid) and (not self._proxy:IsNpcDead(uuid)) then
            self._proxy:ApplyMagic(self._uuid, uuid, teamHealMagic, 1, 0, 0)
            self._proxy:AddBuff(uuid, self._teamHealEffectBuff)
        end
    end
end

---@param skillId number
---@return boolean
function CharR5LivBase:IsDodgeSk(skillId)
    return skillId == self._frontDodgeId or skillId == self._backDodgeId
end

-- 对应 atk4 镜头兜底：识别普攻4/普攻4派生，供动作打断后的清镜头判断使用。
---@param skillId number
---@return boolean
function CharR5LivBase:IsAtk4Sk(skillId)
    return skillId == self._atk4Id or skillId == self._atk4stId
end

-- 对应普攻4/5与白球2空中打断：从指定空中来源切入共享目标动作时添加残影、消失与隐藏表现 Buff，不处理角色贴地。
---@param skillId number
function CharR5LivBase:TryAddAirAttackInterruptAfterimageBuff(skillId)
    if not self:IsAirInterruptTargetAction(skillId) or not self:IsAirInterruptSourceAction(self._lastEndedSkId) or not self._proxy:CheckNpcOnAir(self._uuid) then
        return
    end

    self:PlayAirInterruptEffects()
end

-- 空中打断和空中破韧共用残影、消失和短暂隐藏；隐藏结束时再播放出现特效。
function CharR5LivBase:PlayAirInterruptEffects()
    self._proxy:AddBuff(self._uuid, self._airInterruptAfterimageBuff)
    self._proxy:AddBuff(self._uuid, self._airInterruptDisappearEffectBuff)
    self._proxy:AddBuff(self._uuid, self._airInterruptHideSelfBuff)
end

-- 对应普攻4/5与白球2空中打断：统一识别普攻4、普通/EX普攻5及白球2来源动作。
---@param skillId number
---@return boolean|nil
function CharR5LivBase:IsAirInterruptSourceAction(skillId)
    return skillId and self._airInterruptSourceActionIds[skillId] == true
end

-- 对应空中动作打断：统一识别共享闪避、1-3技能及1055037目标动作。
---@param skillId number
---@return boolean|nil
function CharR5LivBase:IsAirInterruptTargetAction(skillId)
    return skillId and self._airInterruptTargetActionIds[skillId] == true
end

-- 对应天赋106101707/106101708：场景圈效果子弹按周期命中自身时叠加治疗增幅，并同步触发暴击增幅。
function CharR5LivBase:TryAddSceneCircleHealAmpBuffFromSceneCircleHit()
    local hasHealAmpTalent = self._proxy:CheckBuffByKind(self._uuid, self._sceneCircleHealAmpTalentBuff)

    if not hasHealAmpTalent then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, self._sceneCircleHealAmpBuff, 1, 0, 0)

    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._sceneCircleOffenseTalentBuff)
    if not success or not talentLevel or talentLevel <= 0 then
        return
    end

    talentLevel = min(talentLevel, self._sceneCircleOffenseTalentMaxLevel)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._sceneCircleCritRateUpBuff, talentLevel, 0, 0)
end

-- 对应天赋106101708：满级且仍在圈内时，普攻开始获得弱霸体。
---@param skillId number
function CharR5LivBase:TryApplySceneCircleWeakSuperArmorOnBasicAttack(skillId)
    if not self._sceneCircleOffenseBasicAttackSkillIds[skillId] then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, self._circleEmpowerBuff) then
        return
    end

    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._sceneCircleOffenseTalentBuff)
    if not success or not talentLevel or talentLevel < self._sceneCircleOffenseTalentMaxLevel then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, self._sceneCircleWeakSuperArmorBuff, 1, 0, 0)
end

-- 对应天赋106101708：由该天赋施加的普攻弱霸体仅覆盖当前普攻动作，动作结束时立即清理。
---@param skillId number
function CharR5LivBase:TryRemoveSceneCircleWeakSuperArmorOnBasicAttackEnd(skillId)
    if not self._sceneCircleOffenseBasicAttackSkillIds[skillId] then
        return
    end

    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._sceneCircleWeakSuperArmorBuff, 0)
end

-- 一、二技能前摇的 timing13 内按下任意球键时，复用 createScenePosition 流程重建场景圈。
function CharR5LivBase:TryCreateScenePositionBySkillInput()
    local isSourceAction = self:IsSceneInputSourceAction()
    local isInputDown = self:IsSceneInputKeyDown()
    if not isSourceAction then
        return
    end

    if not self._proxy:CheckActionTiming(self._uuid, self._sceneInputTimingId) then
        return
    end

    if not isInputDown then
        return
    end

    self:ClearScenePositionMisAndCircles()
    self:LaunchScenePositionMis()
    self:LaunchSceneCircle()
    self._sceneCircleTalentRelocateUsed = false
end

-- 只允许一、二技能前摇响应按键生圈，避免其它动作误触发。
---@return boolean
function CharR5LivBase:IsSceneInputSourceAction()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._sk1Id) or self._proxy:CheckNpcCurrentAction(self._uuid, self._sk2Id)
end

-- 只认本帧新按下的球键，持续按住原技能键不会重复生圈。
---@return boolean, number|nil
function CharR5LivBase:IsSceneInputKeyDown()
    if not self._sceneInputKeys then
        return false
    end

    for _, key in ipairs(self._sceneInputKeys) do
        if self._proxy:IsKeyDown(key) then
            return true, key
        end
    end

    return false, nil
end

-- 对应 createScenePosition/changeScenePosition：清理当前场景圈圈，避免旧圈继续跟随或重复生效。
function CharR5LivBase:ClearSceneCircleMis()
    -- 先复制 UUID，避免销毁回调在遍历期间修改记录表。
    if not self._sceneCircleMisList then
        return
    end

    self._sceneCircleRemoveList = self._sceneCircleRemoveList or {}
    local missileUuids = self._sceneCircleRemoveList
    for index = #missileUuids, 1, -1 do
        missileUuids[index] = nil
    end
    for missileUuid, _ in pairs(self._sceneCircleMisList) do
        insert(missileUuids, missileUuid)
    end

    for _, missileUuid in ipairs(missileUuids) do
        self._proxy:DestroyMissileByUUID(missileUuid)
        self._sceneCircleMisList[missileUuid] = nil
    end
end

-- 对应 createScenePosition：完整重建场景定位点和圈圈前，先清掉旧定位点与旧圈。
function CharR5LivBase:ClearScenePositionMisAndCircles()
    self:ClearSceneCircleMis()

    if self._scenePositionMisUuid then
        self._proxy:DestroyMissileByUUID(self._scenePositionMisUuid)
        self._scenePositionMisUuid = false
    end
end

-- 对应 createScenePosition/changeScenePosition：在丽芙脚底生成场景定位子弹，作为圈圈生成锚点。
---@return boolean
function CharR5LivBase:LaunchScenePositionMis()
    -- 定位点始终生成在角色脚底，不再区分 1061 一二阶段的前方偏移。
    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local success, missileUuid = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._scenePositionMisLaunchId, self._scenePositionMisId, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
    if success and missileUuid then
        self._scenePositionMisUuid = missileUuid
        return true
    end

    return false
end

-- 对应 changeScenePosition：优先移动已有场景定位点到丽芙脚底，丢失时补建定位点。
---@return boolean
function CharR5LivBase:MoveOrLaunchScenePositionMisToSelf()
    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)

    if self._scenePositionMisUuid then
        self._proxy:SetMissilePositionOptimise(self._scenePositionMisUuid, positionX, positionY, positionZ)
        return true
    end

    return self:LaunchScenePositionMis()
end

-- 对应 changeScenePosition：清旧效果圈后移动定位子弹，并在新定位点重发效果圈。
---@return boolean
function CharR5LivBase:RelocateSceneCircleToSelf()
    self:ClearSceneCircleMis()
    if not self:MoveOrLaunchScenePositionMisToSelf() then
        return false
    end

    self:LaunchSceneCircle()
    return true
end

-- 对应 createScenePosition/changeScenePosition：在当前定位点位置生成场景效果圈并记录 UUID。
function CharR5LivBase:LaunchSceneCircle()
    if not self._scenePositionMisUuid then
        return
    end

    local positionX, positionY, positionZ = 0, 0, 0
    local positionValid = false
    local success, x, y, z = self._proxy:TryGetMissilePositionByUUIDOptimise(self._scenePositionMisUuid)
    if success then
        positionX, positionY, positionZ = x, y, z
        positionValid = true
    end
    if not positionValid then
        return
    end
    local missileId = self:GetSceneCircleMisId()
    local success, missileUuid = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._sceneCircleMisLaunchId, missileId, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
    if success and missileUuid then
        self._sceneCircleMisList[missileUuid] = true
    end
end

-- 对应天赋106101705：按等级选择普通场景圈的 1.1-1.5 倍效果子弹；未持有时保持原圈。
---@return number
function CharR5LivBase:GetSceneCircleMisId()
    -- 子类可在共享尺寸天赋之前覆盖场景圈子弹；例如1055的711在FC期间固定使用50米圈。
    if self.GetR5LivSceneCircleMisId then
        local childMissileId = self:GetR5LivSceneCircleMisId()
        if childMissileId then
            return childMissileId
        end
    end

    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._sceneCircleSizeTalentBuff)
    if success and talentLevel then
        talentLevel = min(max(talentLevel, 0), self._sceneCircleSizeTalentMaxLevel)
        if talentLevel > 0 then
            return self._sceneCircleSizeTalentMisIds[talentLevel]
        end
    end

    return self._sceneCircleMisId
end

-- 对应天赋106101704：存活期间首次离圈复用 skill3-2 重定位，倒地导致的标记到期不计离圈。
---@param buffId integer
---@param buffId number
function CharR5LivBase:TryRelocateSceneCircleOnCircleEmpowerBuffRemoved(buffId)
    if buffId ~= self._circleEmpowerBuff then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, self._sceneCircleRelocateTalentBuff) then
        return
    end

    if self._sceneCircleTalentRelocateUsed or not self:HasActiveSceneCircleMis() then
        return
    end

    -- 仅拦截重定位，不影响按钮提示清理及其他 Buff 的移除处理。
    if self._proxy:IsNpcDead(self._uuid) then
        return
    end

    self._sceneCircleTalentRelocateUsed = true
    self:RelocateSceneCircleToSelf()
end

-- 服务天赋106101704：确认当前仍有有效场景效果圈，排除圈已清理后的 Buff 移除。
---@return boolean
function CharR5LivBase:HasActiveSceneCircleMis()
    if not self._sceneCircleMisList then
        return false
    end

    for _, isActive in pairs(self._sceneCircleMisList) do
        if isActive then
            return true
        end
    end

    return false
end

-- 对应 clearCamera：清理蓄力/预览镜头 Buff，避免切技能后残留镜头表现。
function CharR5LivBase:ClearChargeCamBuffs()
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._chargeCamClearMagic, 1, 0, 0)
end

-- 对应 atk4 镜头兜底：atk4 正常衔接普攻5时保留镜头，子类可扩展其它豁免。
---@param skillId number
---@return boolean
function CharR5LivBase:ShouldSkipAtk4CamClearOnNextSk(skillId)
    return skillId == self._atk5ShootId
end

-- 对应 atk4Shoot：随机抽取六个发射位并按随机间隔发射，每轮独立记录是否已结算回能。
function CharR5LivBase:LaunchAtk4ShootMissiles()
    local launchIds = {}
    for index, launchId in ipairs(self._atk4ShootLaunchIds) do
        launchIds[index] = launchId
    end

    for index = #launchIds, 2, -1 do
        local randomIndex = self._proxy:Random(1, index)
        launchIds[index], launchIds[randomIndex] = launchIds[randomIndex], launchIds[index]
    end

    local shootCount = min(self._atk4ShootCount, #launchIds)
    local index = 1
    local hasAppliedEnergy = false
    local function LaunchNextMissile()
        if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
            return
        end
        local launchId = launchIds[index]
        if not launchId then
            return
        end
        local searchTargetId = self:ResolveAtk4ShootSearchTarget()
        if not searchTargetId then
            return
        end
        local success = self._proxy:LaunchMissileToSearchTarget(self._uuid, searchTargetId, launchId, self._atk4ShootMisId, 1)
        if success and not hasAppliedEnergy then
            hasAppliedEnergy = true
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._atk4ShootEnergyMagic, 1, 0, 0)
        end
        index = index + 1
        if index > shootCount or not launchIds[index] then
            return
        end
        local delay = self._proxy:RandomFloat(self._atk4ShootMinInterval, self._atk4ShootMaxInterval)
        self._proxy:AddTimerTask(delay, LaunchNextMissile)
    end
    LaunchNextMissile()
end

-- 对应 atk4Shoot：优先复用锁定部位；无有效锁定时搜索敌人并建立软锁，返回搜索目标UID。
---@return number|nil
function CharR5LivBase:ResolveAtk4ShootSearchTarget()
    local lockTargetId, targetUuid = self._proxy:GetLockTarget()
    if lockTargetId and lockTargetId ~= 0 and self:IsValidAtk4ShootTarget(targetUuid) then
        return lockTargetId
    end

    local searchTargetId = self._proxy:GetFirstSearchTarget(self._uuid, Enemy)
    if not searchTargetId or searchTargetId == 0 then
        return nil
    end

    self._proxy:SetSoftLock(self._uuid, searchTargetId)
    local fallbackSearchTargetId, fallbackTargetUuid = self._proxy:GetLockTarget()
    if fallbackSearchTargetId and fallbackSearchTargetId ~= 0 and self:IsValidAtk4ShootTarget(fallbackTargetUuid) then
        return fallbackSearchTargetId
    end

    return nil
end

-- 对应 atk4Shoot：只接受有效、存活、非自身且敌对的NPC目标。
---@param targetUuid number
---@return boolean|nil
function CharR5LivBase:IsValidAtk4ShootTarget(targetUuid)
    return targetUuid and targetUuid ~= 0 and targetUuid ~= self._uuid and self._proxy:CheckNpc(targetUuid) and not self._proxy:IsNpcDead(targetUuid) and not self._proxy:CompareNpcCamp(self._uuid, targetUuid)
end

-- 对应 atk4CameraManager：按锁定索敌部位在镜头左右侧给 atk4 添加对应镜头表现 Buff。
function CharR5LivBase:ApplyAtk4CamManagerChargeBuffs()
    local lockTargetId = self._proxy:GetLockTarget()
    if not lockTargetId or lockTargetId == 0 then
        self._proxy:AddBuff(self._uuid, self._atk4ChargeCamBuffL2a)
        self._proxy:AddBuff(self._uuid, self._atk4ChargeCamBuffL2b)
        return
    end

    local camAngle = self._proxy:GetCameraPosInfoBySearchTargetOptimise(self._uuid, lockTargetId)
    if camAngle and camAngle < 185 then
        self._proxy:AddBuff(self._uuid, self._atk4ChargeCamBuffL2a)
        self._proxy:AddBuff(self._uuid, self._atk4ChargeCamBuffL2b)
    else
        self._proxy:AddBuff(self._uuid, self._atk4ChargeCamBuffRightA)
        self._proxy:AddBuff(self._uuid, self._atk4ChargeCamBuffRightB)
    end
end

-- 对应 phase1Core：按锁定索敌部位在镜头左右侧给 phase1Core 添加对应镜头表现 Buff。
function CharR5LivBase:ApplyPhase1CoreCamManagerBuffs()
    local lockTargetId = self._proxy:GetLockTarget()
    if not lockTargetId or lockTargetId == 0 then
        self._proxy:AddBuff(self._uuid, self._phase1CoreCamBuffLeftA)
        self._proxy:AddBuff(self._uuid, self._phase1CoreCamBuffLeftB)
        return
    end

    local camAngle = self._proxy:GetCameraPosInfoBySearchTargetOptimise(self._uuid, lockTargetId)
    if camAngle and camAngle < 180 then
        self._proxy:AddBuff(self._uuid, self._phase1CoreCamBuffRightA)
        self._proxy:AddBuff(self._uuid, self._phase1CoreCamBuffRightB)
    else
        self._proxy:AddBuff(self._uuid, self._phase1CoreCamBuffLeftA)
        self._proxy:AddBuff(self._uuid, self._phase1CoreCamBuffLeftB)
    end
end

-- 对应 skill1DamageManager：记录 105500721 锚点子弹生成位置，供普通/EX 伤害子弹复用。
---@param missileUuid number
function CharR5LivBase:TryRecordSk1DamageAnchorMisPos(missileUuid)
    if not missileUuid or not self._sk1DamageAnchorMisId then
        return
    end

    local ok, templateId = self._proxy:MissileUUIDToTemplateId(missileUuid)
    if not ok or templateId ~= self._sk1DamageAnchorMisId then
        return
    end

    local positionX, positionY, positionZ = 0, 0, 0
    local positionValid = false
    local success, x, y, z = self._proxy:TryGetMissilePositionByUUIDOptimise(missileUuid)
    if success then
        positionX, positionY, positionZ = x, y, z
        positionValid = true
    end
    if not positionValid then
        return
    end
    self._sk1DamageAnchorMisUuid = missileUuid
    self._sk1DamageAnchorStorage = self._sk1DamageAnchorStorage or { x = 0, y = 0, z = 0 }
    local anchorPos = self._sk1DamageAnchorStorage
    anchorPos.x, anchorPos.y, anchorPos.z = positionX, positionY, positionZ
    self._sk1DamageAnchorPos = anchorPos
end

-- 对应 skill1DamageManager：按圈内强化 Buff 状态在锚点位置上方生成普通或 EX 伤害子弹。
function CharR5LivBase:LaunchSk1DamageMisAtAnchor()
    local pos = self._sk1DamageAnchorPos
    if not pos then
        self:ClearSk1DamageAnchorRecord()
        return
    end

    local misId = self:GetSk1DamageMisIdByCircleEmpowerBuff()
    if not misId then
        self:ClearSk1DamageAnchorRecord()
        return
    end

    local damageY = pos.y + self._sk1DamageMisHeightOffset
    self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._sk1DamageMisLaunchId, misId, pos.x, damageY, pos.z, pos.x, damageY, pos.z, 1)
    self:ClearSk1DamageAnchorRecord()
end

-- 对应 skill1DamageManager：有圈内强化 Buff 时选择 EX 伤害子弹，否则选择普通伤害子弹；子弹 ID 由子类注入。
---@return number
function CharR5LivBase:GetSk1DamageMisIdByCircleEmpowerBuff()
    local stacks = self._proxy:GetBuffStacks(self._uuid, self._circleEmpowerBuff) or 0
    if stacks > 0 then
        return self._sk1DamageExMisId
    end

    return self._sk1DamageNormalMisId
end

-- 对应 skill1DamageManager：清理本轮锚点，避免下一次 skill1 误用旧位置。
function CharR5LivBase:ClearSk1DamageAnchorRecord()
    self._sk1DamageAnchorMisUuid = false
    self._sk1DamageAnchorPos = false
end

-- 初始化/重连时只重建技能组：阶段由Buff决定，核心2待释放进度由同步黑板决定。
function CharR5LivBase:RestoreR5LivSkillGroups()
    local attackGroup = self._skillGroups.atk
    local skill1Group = self._skillGroups.skill1
    local skill2Group = self._skillGroups.skill2
    local skill3Group = self._skillGroups.skill3

    if self:IsExStage() then
        local hasProgress, coreFollowUp = self._proxy:TryGetBBInt(1, self._uuid, self._coreFollowUpBBKey)
        -- 旧快照缺少进度时不补发收益；仍在核心1动作中则恢复其下一段入口。
        if not hasProgress then
            coreFollowUp = 0
        end
        if self._proxy:CheckNpcCurrentAction(self._uuid, self._core1Id) then
            coreFollowUp = 1
        end
        self._proxy:SetBBInt(1, self._uuid, self._coreFollowUpBBKey, coreFollowUp)
        attackGroup = coreFollowUp == 1 and self._skillGroups.core2 or self._skillGroups.core1
        skill1Group = self._skillGroups.skill1Ex
        skill2Group = self._proxy:CheckBuffByKind(self._uuid, self._sk2Ex2WindowBuff) and self._skillGroups.skill2Ex2 or self._skillGroups.skill2Ex1
    else
        self._proxy:SetBBInt(1, self._uuid, self._coreFollowUpBBKey, 0)
    end

    if self._proxy:CheckBuffByKind(self._uuid, self._sk3AltBuff) then
        skill3Group = self._skillGroups.skill3_2
    end

    self._proxy:SetSkillGroup(self._uuid, Attack, attackGroup)
    self._proxy:SetSkillGroup(self._uuid, Ball1, skill1Group)
    self._proxy:SetSkillGroup(self._uuid, Ball2, skill2Group)
    self._proxy:SetSkillGroup(self._uuid, Ball3, skill3Group)
    self._proxy:SetSkillGroup(self._uuid, Ball4, self._skillGroups.skill4)
    self._proxy:SetSkillGroup(self._uuid, Dodge, self._skillGroups.dash)
end

-- 服务二阶段判断：检测 exBuff 或核心就绪 Buff，供二阶段技能组切换逻辑使用。
---@return boolean
function CharR5LivBase:IsExStage()
    local exStacks = self._proxy:GetBuffStacks(self._uuid, self._exBuff) or 0
    if exStacks > 0 then
        return true
    end

    local coreReadyStacks = self._proxy:GetBuffStacks(self._uuid, self._coreSkReadyBuff) or 0
    return coreReadyStacks > 0
end

-- 对应 changeToEx：进入二阶段，补能量 Buff，并切换 Ball1/Ball2/Attack 到 EX 和核心技能组。
function CharR5LivBase:EnterExStage()
    self._proxy:SetBBInt(1, self._uuid, self._coreFollowUpBBKey, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._exBuff, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._exEnergyBuff, 1, 0, 0)
    if self._applyNormalEnergyOnEnterEx and self._normalEnergyBuff then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._normalEnergyBuff, 1, 0, 0)
    end

    self._proxy:SetSkillGroup(self._uuid, Ball1, self._skillGroups.skill1Ex)
    self._proxy:SetSkillGroup(self._uuid, Ball2, self._skillGroups.skill2Ex1)
    self._proxy:SetSkillGroup(self._uuid, Attack, self._skillGroups.core1)
end

-- 对应 changeToNormal：回到一阶段，清空流影值并恢复基础 Ball1/Ball2/Attack 技能组。
function CharR5LivBase:EnterNormalStage()
    self._proxy:SetBBInt(1, self._uuid, self._coreFollowUpBBKey, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._normalBuff, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._normalEnergyBuff, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._clearExEnergyMagic, 1, 0, 0)

    self._proxy:SetSkillGroup(self._uuid, Ball1, self._skillGroups.skill1)
    self._proxy:SetSkillGroup(self._uuid, Ball2, self._skillGroups.skill2)
    self._proxy:SetSkillGroup(self._uuid, Attack, self._skillGroups.atk)
end

return CharR5LivBase
