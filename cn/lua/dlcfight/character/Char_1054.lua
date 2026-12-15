--v15
--------------------------------------------------------------------require文件--------------------------------------------------------------------

---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---首席指挥官角色脚本
---@class XCharR5Bianka1 : XRelinkCharBase
---@field _pendingForeSightCounterNpcUUID number|false 等待确认的见切弹刀对手
---@field _pendingForeSightCounterCastId number|false 弹刀发生时的见切施放标识
---@field _lastForeSightCounterCastId number|false 已结算收益的见切施放标识
---@field _dodgeGuardDamageHits table
---@field _heldGuardReleaseReady boolean
---@field _lightSwordPosition table|false
---@field _lightSwordPositionStorage table
---@field _preciseGuardConsumed boolean
---@field _lastDodgeGuardSuccessTime number|false
---@field _dodgeDefensePaidStart boolean
---@field _defenseStartSkipCost boolean
---@field _defenseStartHadEnergy boolean
---@field _dodgeDefenseStage number
---@field _dodgeDefensePendingReleaseStage number
---@field _curActionId number
---@field _lastDefenceActionId number
---@field _skill2ParryMissileUUID number|false
---@field _skipDefenseStartCost boolean
---@field _curAccelerateCount number
---@field _pendingDodgeGuardCounters table
---@field _dodgeGuardCounterHits table
---@field IsLastDefenseOnRight boolean
---@field _defenseActionId table
---@field _heldDefenseActionId table
---@field _actions table
---@field _magics table
---@field _removerMagics table
---@field _skillGroupIds table
---@field _needsSkillGroupRestore boolean 重获控制后首帧恢复技能组和剩余窗口
---@field _keyframeEvents table
---@field _missileTemplateIds table
---@field _missileLaunchIds table
---@field _dodgeHeld boolean
---@field _dodgeStickThresholdSqr number
---@field _dodgeStickCooldown number
---@field _dodgeStickCooldownTimer number
---@field _dodgeStickInputCacheDuration number
---@field _dodgeStickInputCacheTimer number
---@field _dodgeStickCachedDirection table|false
---@field _preciseGuardMissileUUID number|false
---@field _lastPreciseGuardCameraTime number|false
---@field _normalGuardMissileUUID number|false
---@field _clearingDodgeDefense boolean
---@field _dodgeGuardDamageEvent table|false
---@field _dodgeStickDirectionStorage table
---@field _wrestleTierBoss number|false 当前角力对手，false表示未处于僵持。
---@field _wrestleTierCurrent number|false 当前显示档位。
---@field _wrestleTierSoundCurrent number|false 当前已播放的音效档位，false表示已退出。
---@field _wrestleTierPending number|false 等待稳定后切换的档位。
---@field _wrestleTierWait number 待切换档位已稳定的时间。
---@field _wrestleTierEnding boolean 是否保留成功收尾的最后档位和火花。
---@field _wrestleStage number 当前角力2.0阶段。
---@field _excaliburTarget number|false 本次咖喱棒选中的敌人UUID
---@field _excaliburChaining boolean 是否正在切换咖喱棒接段
---@field _lightUltraPresentationActive boolean 本次光大招是否仍需收尾表现
---@field _ultSkillUiHidden boolean 是否持有本角色大招的UI及按键屏蔽
local XCharR5Bianka1 = XDlcScriptManager.RegCharScript(1054, "XCharR5Bianka1", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local assert = assert
local Npc = XVarDomain.Npc
local get_generic_method = xlua.get_generic_method
local XVarComponent = CS.StatusSyncFight.XVarComponent
local Int32 = CS.System.Int32
local max = math.max
local min = math.min
local floor = math.floor
local ipairs = ipairs
local Error = XLog.Error
local pairs = pairs
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local OnNpcBeHitBegin = EWorldEvent.OnNpcBeHitBegin
local NpcChangeDamageBeforeCalc = EWorldEvent.NpcChangeDamageBeforeCalc
local NpcWrestleReversal = EWorldEvent.NpcWrestleReversal
local NpcWrestlePursuit = EWorldEvent.NpcWrestlePursuit
local NpcChangeProtector = EWorldEvent.NpcChangeProtector
local LevelCreateNpc = EWorldEvent.LevelCreateNpc
local NpcCounterSuccessBroadcast = EWorldEvent.NpcCounterSuccessBroadcast
local OnMissileColliderNpc = EWorldEvent.OnMissileColliderNpc
local DodgeEnergy = ENpcAttrib.DodgeEnergy
local NpcDamage = EWorldEvent.NpcDamage
local Dodge = ENpcOperationKey.Dodge
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1
local Attack = ENpcOperationKey.Attack
local tostring = tostring
local Ball3 = ENpcOperationKey.Ball3
local Ball1 = ENpcOperationKey.Ball1
local Ball2 = ENpcOperationKey.Ball2
local CommonJoystick = EFightUiType.CommonJoystick
local CommonControl = EFightUiType.CommonControl
local Ball4 = ENpcOperationKey.Ball4
local Focus = ENpcOperationKey.Focus
local Jump = ENpcOperationKey.Jump
local Move = ENpcOperationKey.Move
local ExSkill = ENpcOperationKey.ExSkill
local TWrestle = EWrestle2FlowType.TWrestle

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local EMPTY_RECORDS = {}
local PRECISE_GUARD_COUNTER_TAGS = {
    EGameplayTag.Missile_Parry_Counter_Block_Precise,
}
local NORMAL_GUARD_COUNTER_TAGS = {
    EGameplayTag.Missile_Parry_Counter_Block_Normal,
}
local FORE_SIGHT_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Heavy }
local DODGE_GUARD_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Block_Precise, EGameplayTag.Missile_Parry_Counter_Block_Normal }
local WRESTLE_TIER_MAGICS = { 10540074, 10540075, 10540076 }
local WRESTLE_TIER_EXTRA_MAGICS = { 10540079, 10540080, 10540081 }
local WRESTLE_TIER_EXTRA_MAGICSB = { 10540083, 10540084, 10540085 }
local WRESTLE_TIER_ENTER_SOUND_MAGICS = { 10545126, 10545127, 10545128 }
local WRESTLE_TIER_EXIT_SOUND_MAGICS = { 10545129, 10545130, 10545131 }
local WRESTLE_TIER_EXIT_SOUND_DELAY = 0.2
local WRESTLE_SUCCESS_EXIT_SOUND_DELAY = 0.5
local WRESTLE_PARRY_MAGIC = 10540077
local WRESTLE_IMPACT_MAGIC = 10540078
local WRESTLE_SPARK_MAGIC = 10540082
local WRESTLE_SUCCESS_ACTION = 1054084
local WRESTLE_EFFECT_END_MAGIC = 10545101
local WRESTLE_TIER_STABLE_TIME = 0.3
local BLADE_DANCE_STATE_KEY = 10549988
local BLADE_DANCE_RESTORE_KEY = 10549989
local EXCALIBUR_ENTRY_SKILL_ID = 105496
local EXCALIBUR_START_SKILL_ID = 105493
local EXCALIBUR_TARGET_MARK = 8053056
local LIGHT_ULTRA_ACTION = 1054017
local LIGHT_ULTRA_PRESENTATION_BUFFS = { 10541701, 1054134, 10541706, 10541707, 10541708 }
local SKILL1_CV_MAGICS = { 10545112, 10545113 }
local NORMAL_ATTACK_CV_MAGICS = {
    10545119, -- CV 162132
    10545120, -- CV 162133
    10545121, -- CV 162134
    10545122, -- CV 162135
    10545123, -- CV 162136
    10545124, -- CV 162137
}

--------------------------------------------------------------------临时变量--------------------------------------------------------------------

---@type function
local DodgeGuardDamageKey

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XCharR5Bianka1:ScriptInit(isGainControl)
    self._needsSkillGroupRestore = isGainControl
    self._excaliburTarget = false
    self._excaliburChaining = false
    -- 字典先于父类就绪；同一实例重获控制不重复初始化或累加技能组前缀。
    if not self._actions then
        self:InitCharacterConfig()
    end
    self._proxy:RegisterBBSync(Npc, self._uuid, BLADE_DANCE_STATE_KEY)
    self._proxy:RegisterBBSync(Npc, self._uuid, BLADE_DANCE_RESTORE_KEY)
    self._proxy:SetBBBoolean(Npc, self._uuid, BLADE_DANCE_RESTORE_KEY, isGainControl)
    self:RecordBladeDanceState(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XCharR5Bianka1:InitCharacterConfig()
    -- 保存本轮光剑落点，光剑销毁后仍可完成前闪。
    self._lightSwordPosition = false
    self._lightUltraPresentationActive = false
    self._ultSkillUiHidden = false
    self._wrestleTierBoss = false
    self._wrestleTierCurrent = false
    self._wrestleTierSoundCurrent = false
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    self._wrestleTierEnding = false
    self._wrestleStage = EWrestle2Stage.None
    self.IsLastDefenseOnRight = false
    --- 两种防御Action的Id表
    self._defenseActionId = {
        Left = 1054046,
        Right = 1054047,
    }
    self._heldDefenseActionId = {
        Left = 1054019,
        Right = 1054020,
    }
    --- 上一次防御所用的ActionId
    self._lastDefenceActionId = self._defenseActionId.Right

    --耗血限制
    --- 当前actionId
    self._curActionId = 0

    self._curAccelerateCount = 0

    --- 角色action的Id表
    self._actions = {
        ---  三技能一段响指
        Skill31St = 1054005,

        --强化普攻

        PowerAttack1 = 1054006,

        PowerAttack2 = 1054007,

        PowerAttack3 = 1054008,

        PowerAttack4 = 1054009,

        PowerAttack5 = 1054010,
        FlashSword = 1054011,

        --登龙剑
        DragonSword = 1054012,
        --- 前闪避
        DodgeForward = 1054013,
        --- 2技能开始蓄力
        Skill2StartCharge = 1054015,
        --- 2技能蓄力(已废弃)
        Skill2Charge = 1054016,
        --  1技能1段
        Skill11St = 1054021,
        --  1技能2段
        Skill12Nd = 1054022,
        --  1技能3段
        Skill13Rd = 1054023,
        --- 2技能大回旋
        Skill2RoundSlash = 1054024,
        --- 见切
        ForeSightSlash = 1054025,
        --- 防御on
        DefenseOn = 1054026,
        --- 防御开始
        DefenseStart = 1054027,
        --- 防御循环
        DefenseLoop = 1054028,
        --- 防御循环回待机
        DefenseLoopToIdle = 1054029,
        --- QTE
        QteAttack = 1054034,
        --- 登龙剑右
        DragonSwordRight = 1054040,
        --- 见切强制
        ForeSightSlashEx = 1054041,
        --- 见切强制
        InGOuDodgeForward = 1054043,
        --- 极限技
        LimitSkill = 1054045,
        --- 咖喱棒前闪、举剑、持续举剑、下劈
        ExcaliburMove = 1054096,
        ExcaliburStart = 1054093,
        ExcaliburLoop = 1054094,
        ExcaliburEnd = 1054095,
    }

    --- 效果ID
    self._magics = {
        --- 落剑点名完成及咖喱棒临时普攻入口
        LightSwordTargetMark = 8053073,
        ExcaliburReady = 8053092,
        --- 剑舞状态标记
        BladeDanceStateMark = 10540001,
        --- 剑舞维持标记
        BladeDanceSustainMark = 10540003,
        --- 相杀相机位置偏移
        OffsetCameraPosEffect = 10542503,
        --- 相杀相机旋转偏移
        OffsetCameraRotEffect = 10542504,
        --- 防御标记
        DefenseMark = 10540006,
        --- 防御减伤
        DefenseDmgReduction = 10540020,
        --- 1054026全动作精防窗，1054027接续窗为0.2秒
        PreciseGuardStart = 10540059,
        PreciseGuardFollow = 10540061,
        --- 在普通防御25%基础上额外增加25个百分点
        PreciseGuardDmgReduction = 10541912,
        PreciseGuardDmgReductionEnd = 10541913,
        PreciseGuardDodgeEnergy = 10541914,
        NormalGuardDodgeEnergyCost = 10541917,
        PreciseGuardCamera = 10541903,
        NormalGuardKeyCheck = 10541915,
        --- 见切成功标记
        ForeSightSuccess = 10540022,
        --- 见切成功能量
        ForeSightEnergy = 10542507,
        --- 规避见切重复回能
        ForeSightBlockDupEnergy = 10542508,
        --- 进入角力相机位置偏移
        EnterWrestleCamPos = 10543003,
        --- 进入角力相机旋转偏移
        EnterWrestleCamRot = 10543005,
        --- 持有护盾常驻霸体
        ShieldSA = 10540025,
        --- 技能2格挡标记
        Skill2DefenseMark = 10540008,
        --- 技能2格挡FOV变动
        Skill2DefenseFOVChange = 10542410,
        --- 技能2规避重复添加GP能量
        Skill2DefenseBlockDupGuardPointEnergy = 10542411,
        --- 技能2GP能量
        Skill2DefenseGuardPointEnergy = 10542405,
        --- 闪避按下状态
        DodgeKeyDown = 10540018,
        --- 闪避抬起状态
        DodgeKeyUp = 10540019,
        --- 1技能变为1段
        SwitchToSkill1 = 10540017,
        --- 1技能变为2段
        SwitchToSkill2 = 10540015,
        --- 1技能变为3段
        SwitchToSkill3 = 10540016,
        --- 1技能结束
        Skill1End = 10542308,
        --- 空能标记
        HasEnergyMark = 10540027,
        --- 剑舞连砍伤害1
        BladeDanceSlash3DmgOne = 10540804,
        --- 剑舞连砍伤害2
        BladeDanceSlash3DmgTwo = 10540805,
        --- 一技能耗血
        SelfDamageSkill1Magic = 10540033,
        --- 二技能耗血
        SelfDamageSkill2Magic = 10540034,
        --- 自回血占位magic
        SelfHealMagic = 10540035,
        --- 登龙默认cd
        DragonSwordCd = 10540038,
        --- 三技能cd
        Skill3Cd = 10540048,
        --- 二技能cd
        Skill2Cd = 10542420,
        --- 一技能cd
        Skill1Cd = 10542312,
        --- 左侧镜头
        LeftCamera = 10540041,
        --- 右侧镜头
        RightCamera = 10540042,
        --- 二技能连段时间
        Skill2Time = 10542418,
        --- 删除二技能连段时间
        DeleteSkill2Time = 10542419,
        --- 技改二技能护盾
        Skill2Protector = 10542432,
        --- 技能三减伤
        Skill3DmgReduction = 10540507,
        --- 次元斩判定时间
        SlashTime1 = 10541904,
        --- 次元斩释放时间
        SlashTime2 = 10541905,
        --- 加速时间
        AccelerateTime = 10540609,
        --- 加速速率1
        AccelerateSpeed1 = 10540607,
        --- 加速速率2
        AccelerateSpeed2 = 10540611,
        --- 加速速率3
        AccelerateSpeed3 = 10540612,
        --- 加速广角1
        AccelerateFov1 = 10540613,
        --- 加速广角2
        AccelerateFov2 = 10540614,
        --- 加速广角3
        AccelerateFov3 = 10540615,
        --- 加速偏移
        AccelerateOffset = 10540616,
        --- 加速标记
        AccelerateMark = 10540617,
        --- 移除加速标记
        AccelerateRemoveMark = 10540618,
        --- 格挡成功松开按键检测
        DefenseKeyUP = 10541906,
        --- 取消buff
        FlashCancelBuff = 10540050,
        --- 删除取消buff
        DelFlashCancelBuff = 10540051,
        --- 隐身特效buff
        FlashHideEffectBuff = 10540052,
        --- 闪现特效buff1
        FlashEffectBuff = 10540053,
        --- 闪现残影特效buff
        FlashShadowEffectBuff = 10540054,
        --- 闪现特效buff2
        FlashEffectBuff2 = 10540055,
        --- 构中隐身特效buff
        FlashHideEffectBuff2 = 10540056,
        --- 删除蓄力特效buff
        DelXuliEffectBuff = 10542705,
        --- 强化普攻按钮特效
        ExAttackEffectBuff = 10540057,
        --- 删除普攻按钮特效
        DelExAttackEffectBuff = 10540058,
        --- 一闪判定
        FlashSword = 10540063,
        --- 一闪无敌
        FlashSwordWudi = 10541109,
    }

    --- 效果移除ID
    self._removerMagics = {
        --- 移除防御标记
        [10540006] = 10540007,
        [10540020] = 10540021,
        [10540022] = 10540023,
        [10543003] = 10543004,
        [10543005] = 10543006,
        --- 移除技能2格挡标记
        [10540008] = 10540009,
        --- 移除持有护盾常驻霸体
        [10540025] = 10540026,
        --- 移除空能标记
        [10540027] = 10540028,
    }

    --- 技能组ID
    self._skillGroupIds = {
        --- 普攻
        LightAttack = 1,
        --- 技能1-1
        LightSkill1_1 = 2,
        --- 技能1-2
        LightSkill1_2 = 22,
        --- 技能1-3
        LightSkill1_3 = 23,
        --- 技能2
        LightSkill2 = 3,
        --- 技能2派生
        LightSkill2_End = 31,
        --- 技能3
        LightSkill3 = 4,
        --- 登龙
        LightHelmBreaker = 13,
        --- 闪避/防御
        LightDodgeGuard = 5,
        --- 大招
        LightUltra = 6,
        --- 强化普攻
        LightExAttack = 7,
        --- 咖喱棒临时普攻；统一加前缀后为105480
        LightExcalibur = 80,
    }

    --- 帧事件
    self._keyframeEvents = {
        QETChargeToQTEAtk = "Jump105435",
    }

    --- 子弹模板ID
    self._missileTemplateIds = {
        --- 技能2弹刀子弹
        Skill2ParryMissile = 10542405,
    }

    --- 子弹发射ID
    self._missileLaunchIds = {
        --- 技能2弹刀子弹发射器
        Skill2ParryMissile = 10542405,
    }

    --- 技能2弹刀子弹UUID
    self._skill2ParryMissileUUID = false

    self._pendingForeSightCounterNpcUUID = false
    self._pendingForeSightCounterCastId = false
    self._lastForeSightCounterCastId = false

    -- 长按闪避进入防御后，持续推摇杆可按冷却重复触发闪避
    self._dodgeHeld = false
    self._dodgeStickThresholdSqr = 0.04
    self._dodgeStickCooldown = 0.45
    self._dodgeStickCooldownTimer = 0
    self._dodgeStickInputCacheDuration = 0.2
    self._dodgeStickInputCacheTimer = 0
    self._dodgeStickCachedDirection = false
    self._dodgeDefenseStage = 0
    self._dodgeDefensePendingReleaseStage = 0
    self._heldGuardReleaseReady = false

    self._preciseGuardMissileUUID = false
    self._preciseGuardConsumed = false
    self._lastDodgeGuardSuccessTime = false
    self._pendingDodgeGuardCounters = self._pendingDodgeGuardCounters or {}
    for key in pairs(self._pendingDodgeGuardCounters) do
        self._pendingDodgeGuardCounters[key] = nil
    end
    self._dodgeGuardCounterHits = self._dodgeGuardCounterHits or {}
    for key in pairs(self._dodgeGuardCounterHits) do
        self._dodgeGuardCounterHits[key] = nil
    end
    self._dodgeGuardDamageHits = self._dodgeGuardDamageHits or {}
    for key in pairs(self._dodgeGuardDamageHits) do
        self._dodgeGuardDamageHits[key] = nil
    end
    self._lastPreciseGuardCameraTime = false
    self._normalGuardMissileUUID = false
    self._clearingDodgeDefense = false
    self._dodgeDefensePaidStart = false
    self._skipDefenseStartCost = false
    self._defenseStartSkipCost = false

    self._Wrestle2QteTime = 2

    -- 技能组ID加前缀
    for k, v in pairs(self._skillGroupIds) do
        self._skillGroupIds[k] = 105400 + v
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param launcherNpcUuid number
---@param targetNpcUuid number
---@param skillId number
---@param tags table
function XCharR5Bianka1:OnSkillBeginBefore(launcherNpcUuid, targetNpcUuid, skillId, tags)
    Base.OnSkillBeginBefore(self, launcherNpcUuid, targetNpcUuid, skillId, tags)
    if launcherNpcUuid ~= self._uuid or skillId ~= EXCALIBUR_ENTRY_SKILL_ID and skillId ~= EXCALIBUR_START_SKILL_ID then
        return
    end

    self._excaliburTarget = false
    local targetUUID = self:FindExcaliburTarget()
    if targetUUID ~= 0 then
        self._excaliburTarget = targetUUID
        -- 技能Exec尚未开始；硬锁避免基础技能的索敌刷新选回其他敌人。
        self._proxy:SetHardLockToPart(self._uuid, targetUUID, 0)
        self._proxy:SetNpcFocusTarget(self._uuid, targetUUID)
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XCharR5Bianka1:OnLevelCreateNpc(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnLevelCreateNpc(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if not isPlayer then
        self:TryRecordLightSwordPosition(npcUUID)
    end
end

---@param npcUUID number
---@param attribId number
---@param delta number
function XCharR5Bianka1:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID == self._uuid and attribId == DodgeEnergy and self._magics then
        self:CheckDodgeDefenseEnergy()
    end
end

---@param launcherUUID number
---@param targetUUID number
---@param hitType number
function XCharR5Bianka1:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)
    if targetUUID == self._uuid and self:HasBuffOnSelf(self._magics.FlashSword) then
        self:ApplyMagicToSelf(self._magics.FlashSwordWudi, 1)
        self:CastActionWithAbortToTarget(self._actions.FlashSword, launcherUUID)
        self:FlashPerform(0)
    end
end

-- 碰撞在伤害Magic前通知。每次真实碰撞生成一份结算凭据，不按整个攻击动作去重。
---@param contextId number
---@param missileUUID number
---@param launcherId number
---@param targetId number
---@param result number
---@param hitType number
function XCharR5Bianka1:OnMissileColliderNpc(contextId, missileUUID, launcherId, targetId, result, hitType)
    Base.OnMissileColliderNpc(self, contextId, missileUUID, launcherId, targetId, result, hitType)
    if targetId ~= self._uuid or launcherId == self._uuid or not self:HasBuffOnSelf(self._magics.DefenseMark) or not self:CanTriggerDodgeGuard() then
        return
    end
    local found, actionId, castId = self._proxy:GetMissileActionId(missileUUID)
    if not found then
        return
    end
    for uuid, counterHit in pairs(self._dodgeGuardCounterHits or EMPTY_RECORDS) do
        if uuid ~= missileUUID and not counterHit.pendingDamage and not self._proxy:CheckActorExist(uuid) then
            self._dodgeGuardCounterHits[uuid] = nil
        end
    end
    self._dodgeGuardDamageHits = self._dodgeGuardDamageHits or {}
    local counter = self._dodgeGuardCounterHits and self._dodgeGuardCounterHits[missileUUID]
    local hit = { missileUUID = missileUUID }
    if counter and counter.pendingDamage then
        -- 弹刀后同一子弹的首次伤害通知归入已结算弹刀；下一次真实碰撞仍可格挡。
        hit.reacted = counter.reacted
        counter.pendingDamage = false
    end
    self._dodgeGuardDamageHits[DodgeGuardDamageKey(launcherId, actionId, castId)] = hit
end

---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param physicalDamage number
---@param elementDamage number
---@param elementType number
---@param realDamage number
---@param isCritical boolean
function XCharR5Bianka1:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical)

    if launcherId == self._uuid and targetId ~= self._uuid then
        self._proxy:ApplyMagic(self._uuid, targetId, 10540031, 1, 0, 0) --光比t易伤
    end

    if targetId ~= self._uuid then
        return
    end

    local curFocusTarget = self._proxy:GetNpcFocusTarget(self._uuid)

    -- 如果有格挡效果，则根据上一个格挡动作，播放与之相异的格挡动作（左 -> 右 -> 左 -> 右 ......）
    if launcherId ~= self._uuid and self:HasBuffOnSelf(self._magics.DefenseMark) and self:CanTriggerDodgeGuard() then
        self:ReactToDodgeGuardDamage(launcherId)
    end

    -- 技能2格挡释放
    if self:HasBuffOnSelf(self._magics.Skill2DefenseMark) then
        self:CastActionWithAbortToTarget(self._actions.Skill2RoundSlash, curFocusTarget)
        do
            local magic1, magic2, magic3 = self._magics.Skill2DefenseFOVChange, self._magics.Skill2DefenseGuardPointEnergy, self._magics.Skill2DefenseBlockDupGuardPointEnergy
            self:ApplyMagicToSelf(magic1, 1)
            self:ApplyMagicToSelf(magic2, 1)
            self:ApplyMagicToSelf(magic3, 1)
        end
        local teamList = self._proxy:GetPlayerNpcList()
        for _, uuid in ipairs(teamList) do
            if uuid ~= 0 and self._proxy:CheckNpc(uuid) and (not self._proxy:IsNpcDead(uuid)) then
                self._proxy:ApplyMagic(self._uuid, uuid, self._magics.Skill2Protector, 1, 0, 0)
            end
        end
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XCharR5Bianka1:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self:RestoreLightUltraPresentation()
        self._excaliburTarget = false
        self._excaliburChaining = false
        self:ClearWrestleEffects()
        self._proxy:SetBBBoolean(Npc, self._uuid, BLADE_DANCE_STATE_KEY, false)
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XCharR5Bianka1:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if casterNpcUUID == self._uuid and npcUUID == self._uuid and buffId == WRESTLE_EFFECT_END_MAGIC and self._proxy:CheckNpcCurrentAction(self._uuid, WRESTLE_SUCCESS_ACTION) then
        -- 沿用成功动作的10545101帧事件通知，不另写固定秒数计时。
        self:ClearWrestleEffects()
        return
    end
    if npcUUID == self._uuid and self._magics and buffId == self._magics.BladeDanceStateMark then
        self._proxy:SetBBBoolean(Npc, self._uuid, BLADE_DANCE_STATE_KEY, true)
    end
    if npcUUID ~= self._uuid or self._needsSkillGroupRestore or not self._magics then
        return
    end

    -- 登龙保留原表入口；仅FullChain天赋生效时不退出剑舞，返能资格随动作消费。
    if buffId == 10549941 then
        if self:HasBuffOnSelf(10549936) and self:HasDodgeChargeTalent(10549909) then
            self:ApplyMagicToSelf(10549942, 1)
        else
            self:ApplyMagicToSelf(10540002, 1)
        end
    end

    if buffId == 10549952 then
        -- 原表只把构中前闪的250消耗换成通知；普通闪避仍使用10540036。
        self:ApplyDodgeDefenseCost(false, true)
    end

    if buffId == self._magics.PreciseGuardStart or buffId == self._magics.PreciseGuardFollow then
        self:RefreshPreciseGuardWindow()
    end

    -- 旧格挡1秒帧事件发10541915：松手立即退出，按住则保留防御并开放后续松手退出。
    if buffId == self._magics.NormalGuardKeyCheck and self:IsInHeldDodgeDefenseAction() then
        self._heldGuardReleaseReady = true
        if self._proxy:IsKeyUp(Dodge) or not self._proxy:IsKeyHold(Dodge) then
            self:ClearNormalGuardMissile()
            self:RemoveBuffForSelf(self._magics.DefenseMark)
            self:ReleaseDodgeDefenseByStage(true)
        end
    end

    -- 只有自身被落剑点名后才开放咖喱棒入口，持续时间沿用8053092原表。
    if buffId == self._magics.LightSwordTargetMark then
        self:ApplyMagicToSelf(self._magics.ExcaliburReady, 1)
    elseif buffId == self._magics.ExcaliburReady then
        self._proxy:SetSkillGroup(self._uuid, Attack, self._skillGroupIds.LightExcalibur)
    end

    -- 进入剑舞状态
    if buffId == self._magics.BladeDanceStateMark then
        -- 咖喱棒入口有效时，剑舞切换不能抢回普攻组。
        if not self:HasBuffOnSelf(self._magics.ExcaliburReady) then
            self._proxy:SetSkillGroup(self._uuid, Attack, self._skillGroupIds.LightExAttack)
        end
        -- 3技能 替换为 登龙
        self._proxy:SetSkillGroup(self._uuid, Ball3, self._skillGroupIds.LightHelmBreaker)
        --self:ApplyMagicToSelf(self._magics.DragonSwordCd, 1)
        if self:HasBuffOnSelf(self._magics.HasEnergyMark) then
        end
    end

    if buffId == self._magics.HasEnergyMark then
        if self:HasBuffOnSelf(self._magics.BladeDanceStateMark) then
        end
    end

    -- 进入防御状态
    if buffId == self._magics.DefenseMark then
        --防御时，检查自身是否有剑舞连击标记，若有则重新添加
        if self:HasBuffOnSelf(self._magics.BladeDanceSustainMark) then
            self:ApplyMagicToSelf(self._magics.BladeDanceSustainMark, 1)
        end
        -- 防御减伤
        self:ApplyMagicToSelf(self._magics.DefenseDmgReduction, 1)
    end

    -- 切换1技能至第2段
    if buffId == self._magics.SwitchToSkill2 then
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._skillGroupIds.LightSkill1_2)
        self._proxy:StartButtonCountDown(self._uuid, Ball1, 4.5)
    end

    -- 切换1技能至第3段
    if buffId == self._magics.SwitchToSkill3 then --切换技能组
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._skillGroupIds.LightSkill1_3)
        self._proxy:StartButtonCountDown(self._uuid, Ball1, 4.5)
    end

    if buffId == self._magics.SwitchToSkill1 then --切换技能组
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._skillGroupIds.LightSkill1_1)
        self._proxy:ClearButtonCountDown(self._uuid, Ball1)
        self:ApplyMagicToSelf(self._magics.Skill1Cd, 1)
    end

    if buffId == self._magics.Skill2Time then
        --2技能第二段切换
        self._proxy:SetSkillGroup(self._uuid, Ball2, self._skillGroupIds.LightSkill2_End)
        self._proxy:StartButtonCountDown(self._uuid, Ball2, 0.9)
    end

    -- if buffId == 10540099 then
    --     self:ApplyMagicsToSelf({10549900,10549901,10549902,10549903,10549904,10549905,10549906,10549907,10549908,10549909,
    --     10549910,10549911,10549912,10549913,10549914,10549915,10549916,10549917,10549918,10549919,10549920}, 5)    
    -- end

end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XCharR5Bianka1:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid or self._needsSkillGroupRestore or not self._magics then
        return
    end

    if buffId == self._magics.PreciseGuardStart or buffId == self._magics.PreciseGuardFollow then
        local hasWindow = self:RefreshPreciseGuardWindow(buffId)
        -- 1054027精防自然结束后换普通盒；动作Final先清DefenseMark，不在退出时补发。
        if buffId == self._magics.PreciseGuardFollow and not hasWindow and not self._clearingDodgeDefense and self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseStart) and self:HasBuffOnSelf(self._magics.DefenseMark) then
            if self._dodgeDefensePaidStart or self:HasDodgeDefenseEnergy() then
                self:CreateNormalGuardMissile()
            else
                -- Kind索引此时尚未清理，直接结束普通防御，不再查询精防标记。
                self:RemoveBuffForSelf(self._magics.DefenseMark)
            end
        end
    end

    if buffId == self._magics.ExcaliburReady then
        local attackGroup = self:HasBuffOnSelf(self._magics.BladeDanceStateMark) and self._skillGroupIds.LightExAttack or self._skillGroupIds.LightAttack
        self._proxy:SetSkillGroup(self._uuid, Attack, attackGroup)
        -- 前闪可能在0.1秒瞬移前遇到标记超时；此时保留落点至前闪退出。
        if not self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.ExcaliburMove) then
            self._lightSwordPosition = false
        end
    end

    if buffId == self._magics.SlashTime2 then
        self._proxy:ClearButtonCountDown(self._uuid, Attack)
    end

    if (buffId == self._magics.SwitchToSkill2) and (not self:HasBuffOnSelf(self._magics.SwitchToSkill3)) then
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._skillGroupIds.LightSkill1_1)
        self._proxy:ClearButtonCountDown(self._uuid, Ball1)
        self:ApplyMagicToSelf(self._magics.Skill1Cd, 1)
    end

    if (buffId == self._magics.SwitchToSkill3) and (not self:HasBuffOnSelf(self._magics.SwitchToSkill1)) then
        --1技能第二段切换
        self._proxy:SetSkillGroup(self._uuid, Ball1, self._skillGroupIds.LightSkill1_1)
        self._proxy:ClearButtonCountDown(self._uuid, Ball1)
        self:ApplyMagicToSelf(self._magics.Skill1Cd, 1)
    end

    if buffId == self._magics.DeleteSkill2Time then
        --2技能第二段切换
        self._proxy:SetSkillGroup(self._uuid, Ball2, self._skillGroupIds.LightSkill2)
        self._proxy:ClearButtonCountDown(self._uuid, Ball2)
        self:ApplyMagicToSelf(self._magics.Skill2Cd, 1)
    end

    -- 退出防御状态
    if buffId == self._magics.DefenseMark then
        self:ClearNormalGuardMissile()
        -- 移除防御减伤
        self:RemoveBuffForSelf(self._magics.DefenseDmgReduction)
    end

    -- 退出剑舞状态
    if buffId == self._magics.BladeDanceStateMark then
        self._proxy:SetBBBoolean(Npc, self._uuid, BLADE_DANCE_STATE_KEY, false)
        -- 咖喱棒入口有效时，剑舞退出不能抢回普攻组。
        if not self:HasBuffOnSelf(self._magics.ExcaliburReady) then
            self._proxy:SetSkillGroup(self._uuid, Attack, self._skillGroupIds.LightAttack)
        end
        -- 3技能 替换为 响指
        self._proxy:SetSkillGroup(self._uuid, Ball3, self._skillGroupIds.LightSkill3)
        self:ApplyMagicToSelf(self._magics.Skill3Cd, 1)
    end

end

---@param SkillId number
---@param LauncherId number
---@param TargetId number
---@param TargetSceneObjId number
---@param IsAbort boolean
function XCharR5Bianka1:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    Base.OnNpcCastActionBeforeEvent(self, SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    if LauncherId ~= self._uuid then
        return
    end

    if SkillId == self._actions.DefenseOn then
        -- 构中前闪已付费；其他入口在动作After扣起手费用。
        self._defenseStartSkipCost = self._skipDefenseStartCost
        self._defenseStartHadEnergy = self:HasDodgeDefenseEnergy()
        self._dodgeDefensePaidStart = self._defenseStartSkipCost or self._defenseStartHadEnergy
        self._preciseGuardConsumed = false
        self._lastDodgeGuardSuccessTime = false
    elseif SkillId ~= self._actions.DefenseStart
        and SkillId ~= self._actions.DefenseLoop
        and SkillId ~= self._defenseActionId.Left
        and SkillId ~= self._defenseActionId.Right
        and SkillId ~= self._heldDefenseActionId.Left
        and SkillId ~= self._heldDefenseActionId.Right then
        self._dodgeDefensePaidStart = false
        self._defenseStartSkipCost = false
        self._defenseStartHadEnergy = false
    end

    if not (self:IsInDodgeDefense()) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DelXuliEffectBuff, 0, 0, 0)
    end

    -- if self._proxy:CheckBuffByKind(self._uuid, self._magics.Skill2Time) then
    --     --2技能可连段
    --     if SkillId ~= self._actions.Skill2Charge then
    --         self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DeleteSkill2Time, 0, 0, 0)
    --     end
    -- end

    if self._proxy:CheckBuffByKind(self._uuid, self._magics.FlashCancelBuff) then
        self:FlashPerform(0)
    end

    -- 闪避和见切施加剑舞持续标记
    if SkillId == self._actions.DodgeForward or SkillId == self._actions.ForeSightSlash then
        if self:HasBuffOnSelf(self._magics.BladeDanceSustainMark) then
            self:ApplyMagicToSelf(self._magics.BladeDanceSustainMark, 1)
        end
    end
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR5Bianka1:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    if skillId == self._actions.DefenseLoopToIdle then
        self:ClearDodgeDefenseProtection(true)
    end

    if skillId == self._actions.DefenseOn then
        if self._dodgeDefensePaidStart and not self._defenseStartSkipCost then
            self:ApplyDodgeDefenseCost(false)
        end
        self._defenseStartSkipCost = false
    end

    -- 记录当前actionId
    self._curActionId = skillId
    if skillId == LIGHT_ULTRA_ACTION then
        self._lightUltraPresentationActive = true
    end

    if skillId == self._actions.ForeSightSlash then
        -- 新一次见切不继承上次未获确认的弹刀资格。
        self._pendingForeSightCounterNpcUUID = false
        self._pendingForeSightCounterCastId = false
    end

    --[已废弃-待review] 极限技消耗已下沉基类XRelinkCharBase（Action表SkillType=60统一判定）
    -- 极限技启动后，消耗该角色本次使用资格，与1051保持一致
    --if skillId == self._actions.LimitSkill then
    --    self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 0)
    --end

    if skillId == self._actions.DefenseOn or skillId == self._defenseActionId.Left or skillId == self._defenseActionId.Right or skillId == self._heldDefenseActionId.Left or skillId == self._heldDefenseActionId.Right then
        self._dodgeDefenseStage = 1
        self._dodgeDefensePendingReleaseStage = 0
        self._heldGuardReleaseReady = false
    end

    -- 循环防御启用普通弹刀盒；新旧格挡按当前闪避输入同步判定。
    if skillId == self._actions.DefenseOn
        or skillId == self._actions.DefenseStart
        or skillId == self._actions.DefenseLoop
        or skillId == self._defenseActionId.Left
        or skillId == self._defenseActionId.Right
        or skillId == self._heldDefenseActionId.Left
        or skillId == self._heldDefenseActionId.Right then
        self:CheckDodgeDefenseEnergy()
    end
    if skillId == self._actions.DefenseLoop then
        self:CreateNormalGuardMissile()
    elseif skillId == self._defenseActionId.Left or skillId == self._defenseActionId.Right or skillId == self._heldDefenseActionId.Left or skillId == self._heldDefenseActionId.Right then
        self:UpdateDodgeDefenseActionGuard()
    end

    -- 技能2开始，生成子弹
    if skillId == self._actions.Skill2StartCharge then
        local isLaunchSuccess, missileUUID = self._proxy:LaunchMissile(self._uuid, self._uuid, self._missileLaunchIds.Skill2ParryMissile, self._missileTemplateIds.Skill2ParryMissile, 1)
        if isLaunchSuccess then
            self._skill2ParryMissileUUID = missileUUID
        end
    end
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR5Bianka1:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    if skillId == LIGHT_ULTRA_ACTION then
        self:RestoreLightUltraPresentation()
    end

    if not self._excaliburChaining and (skillId == self._actions.ExcaliburMove or skillId == self._actions.ExcaliburStart or skillId == self._actions.ExcaliburLoop or skillId == self._actions.ExcaliburEnd) then
        self._excaliburTarget = false
    end

    if skillId == WRESTLE_SUCCESS_ACTION and self._wrestleTierEnding then
        -- 成功动作提前结束时没有消散通知，退出当帧清理保留特效。
        self:ClearWrestleEffects()
    end

    -- 取消记录当前actionId
    self._curActionId = 0

    if skillId == self._actions.DefenseOn
        or skillId == self._actions.DefenseStart
        or skillId == self._actions.DefenseLoop
        or skillId == self._defenseActionId.Left
        or skillId == self._defenseActionId.Right
        or skillId == self._heldDefenseActionId.Left
        or skillId == self._heldDefenseActionId.Right then
        -- Final清理Magic可能被同帧数量限制拦住，直接清理并保留接段资格。
        self:ClearDodgeDefenseProtection(false)
        -- 包括1054026/1054027被提前取消，退出当帧恢复自然回能。
        self:ApplyMagicToSelf(10540044, 1)
    end

    if skillId == self._defenseActionId.Left or skillId == self._defenseActionId.Right or skillId == self._heldDefenseActionId.Left or skillId == self._heldDefenseActionId.Right then
        self._heldGuardReleaseReady = false
    end

    if skillId == self._defenseActionId.Left or skillId == self._defenseActionId.Right then
        -- 新格挡自然结束或被打断后，不把旧蓄力阶段带到下一动作。
        self._dodgeDefenseStage = 0
        self._dodgeDefensePendingReleaseStage = 0
    end

    -- 正常接举剑和提前取消都结束本次前闪，后续动作不再需要落点。
    if skillId == self._actions.ExcaliburMove then
        self._lightSwordPosition = false
    end

    -- -- 销毁技能2弹刀子弹
    -- if skillId == self._actions.Skill2Charge then
    --     if not not self._skill2ParryMissileUUID then
    --         self._proxy:DestroyMissileByUUID(self._skill2ParryMissileUUID)
    --         self._skill2ParryMissileUUID = false
    --     end
    -- end
end

---@param SourceUUID number
---@param AttackerUUID number
---@param Type number
---@param MissileTemplateId number
function XCharR5Bianka1:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if SourceUUID ~= self._uuid then
        return
    end

    -- 闪避成功时处于见切动作内
    if self._curActionId == self._actions.ForeSightSlash then
        -- 施加见切成功效果
        do
            local magic1, magic2 = self._magics.ForeSightSuccess, self._magics.ForeSightEnergy
            self:ApplyMagicToSelf(magic1, 1)
            self:ApplyMagicToSelf(magic2, 1)
        end
    end
end

---@param eventArgs BeforeDamageCalcEventArgs
function XCharR5Bianka1:BeforeDamageCalc(eventArgs)
    Base.BeforeDamageCalc(self, eventArgs)
    -- 防御判定只处理自身受到的伤害，不处理自身对外造成的伤害。
    if eventArgs.Target ~= self._uuid then
        return
    end
end

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XCharR5Bianka1:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end

    if eventName == "LightSkill1CV" then
        local magicId = SKILL1_CV_MAGICS[self._proxy:Random(1, #SKILL1_CV_MAGICS)]
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
        return
    end

    if eventName == "LightAtkCV" then
        local magicId = NORMAL_ATTACK_CV_MAGICS[self._proxy:Random(1, #NORMAL_ATTACK_CV_MAGICS)]
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
        return
    end

    if eventName == "ShanXian1" then
        if skillActionId ~= self._actions.ExcaliburMove or not self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.ExcaliburMove) then
            return
        end
        -- 错过生成事件时补查现存光剑，不覆盖已经保存的落点。
        if not self._lightSwordPosition then
            for _, npcUUID in ipairs(self._proxy:GetNpcList()) do
                if self:TryRecordLightSwordPosition(npcUUID) then
                    break
                end
            end
        end
        if self._lightSwordPosition then
            -- 不重置动作，继续执行前闪后续帧事件；没有落点时沿用原地释放。
            local position = self._lightSwordPosition
            self._proxy:SetNpcPositionOptimise(self._uuid, position.x, position.y, position.z, false)
        end
        return
    end

    local expectedAction, nextAction = 0, 0
    if eventName == "GaLiBang" then
        expectedAction, nextAction = self._actions.ExcaliburMove, self._actions.ExcaliburStart
    elseif eventName == "GaLiBang1" then
        expectedAction, nextAction = self._actions.ExcaliburStart, self._actions.ExcaliburLoop
    elseif eventName == "GaLiBang2" then
        expectedAction, nextAction = self._actions.ExcaliburLoop, self._actions.ExcaliburEnd
    end
    if expectedAction ~= 0 then
        -- 1054096退出时入口标记已被移除，接段仅校验事件所属动作与实际当前动作。
        if skillActionId == expectedAction and self._proxy:CheckNpcCurrentAction(self._uuid, expectedAction) then
            local targetUUID = 0
            if self._excaliburTarget then
                targetUUID = self._excaliburTarget
            end
            if targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
                targetUUID = self:FindExcaliburTarget()
                if targetUUID ~= 0 then
                    self._excaliburTarget = targetUUID
                else
                    self._excaliburTarget = false
                end
            end
            self._excaliburChaining = true
            if targetUUID ~= 0 then
                self:CastActionWithAbortToTarget(nextAction, targetUUID)
            else
                self:CastActionWithAbort(nextAction)
            end
            self._excaliburChaining = false
            if not self._proxy:CheckNpcCurrentAction(self._uuid, nextAction) then
                self._excaliburTarget = false
            end
        end
        return
    end

    local curFocusTarget = self._proxy:GetNpcFocusTarget(self._uuid)

    -- -- 技能2蓄力开始 -> 技能2蓄力
    -- if eventName == "Skill2XuliLoop" then
    --     self:CastActionWithAbort(self._actions.Skill2Charge)
    -- end

    -- -- 技能2蓄力 -> 技能2大回旋
    -- if eventName == "Skill2XuliEnd" then
    --     self:CastActionWithAbortToTarget(self._actions.Skill2RoundSlash, curFocusTarget)
    -- end

    if eventName == "TeamDmgReduction" then
        local teamList = self._proxy:GetPlayerNpcList()
        for _, uuid in ipairs(teamList) do
            if uuid ~= 0 and self._proxy:CheckNpc(uuid) and (not self._proxy:IsNpcDead(uuid)) then
                self._proxy:ApplyMagic(self._uuid, uuid, self._magics.Skill3DmgReduction, 1, 0, 0)
            end
        end
    end

    if eventName == "ShanbiXuliOnKey" then
        local isFrontDodge = skillActionId == self._actions.InGOuDodgeForward and self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.InGOuDodgeForward)
        if (isFrontDodge and self._proxy:IsKeyHold(Dodge)) or (not isFrontDodge and self._proxy:CheckBuffByKind(self._uuid, self._magics.DodgeKeyDown)) then
            self._skipDefenseStartCost = isFrontDodge
            self:CastActionWithAbortToTarget(self._actions.DefenseOn, curFocusTarget)
            self._skipDefenseStartCost = false
        end
    end

    if eventName == "ShanbiXuliOn" then
        self:CastActionWithAbortToTarget(self._actions.DefenseOn, curFocusTarget)
    end

    local isDodgeDefenseCharging = (self:IsInDodgeDefense() or self:IsInDodgeDefenseAction()) and self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId)

    if eventName == "ShanbiXuliInheritedFull" and isDodgeDefenseCharging and skillActionId == self._actions.DefenseOn
        and self._dodgeDefensePaidStart and (self:HasDodgeChargeTalent(10549906) or self:HasDodgeChargeTalent(10549912))
        and self:HasBuffOnSelf(10549929) then
        self._proxy:RemoveBuff(self._uuid, 10549929)
        self:UpgradeDodgeDefenseCharge(3)
    end

    if eventName == "ShanbiXuliLevel1" and isDodgeDefenseCharging then
        if self:IsInDodgeDefenseAction() and not self._proxy:IsKeyHold(Dodge) then
            if self._dodgeDefensePendingReleaseStage == 0 then
                self._dodgeDefensePendingReleaseStage = self._dodgeDefenseStage
            end
            self:ReleaseDodgeDefenseByStage(true)
        elseif self:HasBuffOnSelf(10540066) or self:HasBuffOnSelf(10549949) then
            self:UpgradeDodgeDefenseCharge(3)
        else
            self:UpgradeDodgeDefenseCharge(2)
        end
    end

    if eventName == "ShanbiXuliLevel2" and isDodgeDefenseCharging then
        self:UpgradeDodgeDefenseCharge(3)
    end
    -- 防御开始
    if eventName == "ShanbiXuliStart" then
        if skillActionId == self._actions.DefenseOn and self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseOn) then
            if self._dodgeDefensePaidStart then
                self:CastActionWithAbortToTarget(self._actions.DefenseStart, curFocusTarget)
            else
                self._dodgeDefenseStage = 0
                self._dodgeDefensePendingReleaseStage = 0
                self:CastActionWithAbort(self._actions.DefenseLoopToIdle)
            end
        end
    end

    if eventName == "ShanbiXuliLoop" then
        self:CastActionWithAbortToTarget(self._actions.DefenseLoop, curFocusTarget)
    end

    -- 新左右格挡的ReDeFense2事件：按住闪避接同侧旧格挡，松手则继续新动作。
    if eventName == "ReDeFense2" and (skillActionId == self._defenseActionId.Left or skillActionId == self._defenseActionId.Right) then
        if self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId) and not self._proxy:IsKeyUp(Dodge) and self._proxy:IsKeyHold(Dodge) and self:HasDodgeDefenseEnergy() then
            local side = skillActionId == self._defenseActionId.Left and "Left" or "Right"
            self._lastDefenceActionId = self._heldDefenseActionId[side]
            self:CastActionWithAbort(self._lastDefenceActionId)
        end
        return
    end

    if eventName == "ReDeFense1" and (skillActionId == self._heldDefenseActionId.Left or skillActionId == self._heldDefenseActionId.Right) and self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10541909, 1, 0, 0)
        if self._proxy:IsKeyHold(Dodge) then
            self._dodgeDefensePendingReleaseStage = 0
            self:CastActionWithAbortToTarget(self._actions.DefenseLoop, curFocusTarget)
        else
            self:ReleaseDodgeDefenseByStage(true)
        end
    end

    if eventName == "openUi" and skillActionId == LIGHT_ULTRA_ACTION and self._proxy:CheckNpcCurrentAction(self._uuid, LIGHT_ULTRA_ACTION) then -- 大招裁剪
        self._proxy:SetNpcDither(self._uuid, true)
    end
    if eventName == "closeUi" and skillActionId == LIGHT_ULTRA_ACTION and self._proxy:CheckNpcCurrentAction(self._uuid, LIGHT_ULTRA_ACTION) then
        self._lightUltraPresentationActive = true
        self._proxy:SetNpcDither(self._uuid, false)
    end

    if eventName == "UltSkillUiOff" and skillActionId == LIGHT_ULTRA_ACTION and self._proxy:CheckNpcCurrentAction(self._uuid, LIGHT_ULTRA_ACTION) then
        self._lightUltraPresentationActive = true
        self:ControlUltSkillUI(0)
    end

    if eventName == "FlashPerform" then
        self:FlashPerform(0)
    end

    --极限技UI开
    if eventName == "UltSkillUiOn" and skillActionId == LIGHT_ULTRA_ACTION and self._proxy:CheckNpcCurrentAction(self._uuid, LIGHT_ULTRA_ACTION) then
        self:ControlUltSkillUI(1)
    end

    if eventName == "CheckAccelerate" then
        if self._proxy:CheckBuffByKind(self._uuid, self._magics.AccelerateMark) then
            self:ApplyMagicToSelf(self._magics.AccelerateRemoveMark, 1)
            self:ControlAccelerateMagic()
        else
            self._curAccelerateCount = 0
        end
    end
end

---@param triggerNpcUUID number 被弹刀Npc UUID
---@param counterNpcUUID number 弹刀Npc UUID
---@param triggerTag CS.List<int> 被弹刀子弹标签
---@param counterTag CS.List<int> 弹刀子弹标签
function XCharR5Bianka1:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end

    -- 防御盒弹刀先保存发生时的资格，收到带子弹身份的成功广播后再结算。
    local isPreciseCounter = GameplayTag.CSMatchAnyTag(counterTag, PRECISE_GUARD_COUNTER_TAGS)
    local isNormalCounter = GameplayTag.CSMatchAnyTag(counterTag, NORMAL_GUARD_COUNTER_TAGS)
    if isPreciseCounter or isNormalCounter then
        local missileUUID
        if isPreciseCounter then
            missileUUID = self._preciseGuardMissileUUID
        else
            missileUUID = self._normalGuardMissileUUID
        end
        if missileUUID then
            self._pendingDodgeGuardCounters = self._pendingDodgeGuardCounters or {}
            -- 本地事件没有攻击子弹UUID，只保存资格；带身份的成功广播统一兑现。
            if not self._pendingDodgeGuardCounters[missileUUID] then
                self._pendingDodgeGuardCounters[missileUUID] = {
                    triggerNpcUUID = triggerNpcUUID,
                    precise = isPreciseCounter,
                    canGuard = self:CanTriggerDodgeGuard() and (isPreciseCounter and self:IsInPreciseGuardWindow() or isNormalCounter and self:HasBuffOnSelf(self._magics.DefenseMark) and (self:IsInDodgeDefenseAction() or self:IsInDodgeDefense())),
                }
            end
        end
        return
    end

    -- 本地通知只保存见切资格；保护、成功标记和回能均等待怪物确认。
    if self._curActionId == self._actions.ForeSightSlash then
        local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, self._actions.ForeSightSlash)
        if castId >= 0 and self._lastForeSightCounterCastId ~= castId and not self._pendingForeSightCounterCastId then
            self._pendingForeSightCounterNpcUUID = triggerNpcUUID
            self._pendingForeSightCounterCastId = castId
        end
    else
        -- 其他弹刀不能借用此前未获确认的见切资格。
        self._pendingForeSightCounterNpcUUID = false
        self._pendingForeSightCounterCastId = false
    end
end

---@param triggerNpcUUID number 被弹刀Npc UUID
---@param counterNpcUUID number 弹刀Npc UUID
---@param triggerTag CS.List<int> 被弹刀子弹标签
---@param counterTag CS.List<int> 弹刀子弹标签
function XCharR5Bianka1:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end

    local flowType = self._proxy:Wrestle2GetFlowType()
    if flowType == EWrestle2FlowType.NonTParry or flowType == TWrestle and triggerNpcUUID == self._wrestleTierBoss then
        -- 只在真实弹刀确认后播放，重复弹刀重新创建一秒表现，不改变原有收益。
        self._proxy:RemoveBuff(self._uuid, WRESTLE_PARRY_MAGIC)
        self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_PARRY_MAGIC, 1, 0, 0)
    end

    -- 防御盒的短时保护由已确认的成功广播去重后发放，避免重复添加。
    if not GameplayTag.CSMatchAnyTag(counterTag, DODGE_GUARD_COUNTER_TAGS) then
        -- 仅复用父类原有保护逻辑；调用时点已移到怪物确认后。
        Base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    end
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    local castId = self._pendingForeSightCounterCastId
    if not castId or self._pendingForeSightCounterNpcUUID ~= triggerNpcUUID or not GameplayTag.CSMatchAnyTag(counterTag, FORE_SIGHT_COUNTER_TAGS) then
        return
    end

    -- 先消费资格，防止重复确认或施加Magic触发重入时重复回能。
    self._pendingForeSightCounterNpcUUID = false
    self._pendingForeSightCounterCastId = false
    if self._proxy:IsNpcDead(self._uuid) or self._lastForeSightCounterCastId == castId or self._proxy:GetNpcSkillActionCastId(self._uuid, self._actions.ForeSightSlash) ~= castId then
        return
    end

    -- 不要求仍在见切动作中；确认晚到只发对应收益，不强制切回动作。
    self._lastForeSightCounterCastId = castId
    self:ApplyMagicToSelf(self._magics.ForeSightSuccess, 1)
    self:ApplyMagicToSelf(self._magics.ForeSightEnergy, 1)
end

---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerMissileUUID number
---@param triggerMissileTemplateId number
---@param counterMissileUUID number
---@param counterMissileTemplateId number
---@param triggerTag table
---@param counterTag table
function XCharR5Bianka1:OnNpcCounterSuccessBroadcast(triggerNpcUUID, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
    Base.OnNpcCounterSuccessBroadcast(self, triggerNpcUUID, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid or (counterMissileTemplateId ~= 10542503 and counterMissileTemplateId ~= 10542504) then
        return
    end
    local pending = self._pendingDodgeGuardCounters and self._pendingDodgeGuardCounters[counterMissileUUID]
    if not pending or pending.triggerNpcUUID ~= triggerNpcUUID then
        return
    end
    self._pendingDodgeGuardCounters[counterMissileUUID] = nil
    if self._proxy:IsNpcDead(self._uuid) or not (self:IsInDodgeDefenseAction() or self:IsInDodgeDefense()) then
        return
    end
    self._dodgeGuardCounterHits = self._dodgeGuardCounterHits or {}
    -- 相同攻击盒撞上重建的防御盒也只能成功一次；去重在父类效果/回能/派生之前。
    if self._dodgeGuardCounterHits[triggerMissileUUID] then
        return
    end
    local found, actionId, castId = self._proxy:GetMissileActionId(triggerMissileUUID)
    local key = found and DodgeGuardDamageKey(triggerNpcUUID, actionId, castId)
    local damageHit = key and self._dodgeGuardDamageHits and self._dodgeGuardDamageHits[key]
    if not found then
        -- 广播到达时子弹可能已销毁，仍可用先前碰撞记录的UUID关联伤害。
        for damageKey, previousHit in pairs(self._dodgeGuardDamageHits or EMPTY_RECORDS) do
            if previousHit.missileUUID == triggerMissileUUID then
                key, damageHit = damageKey, previousHit
                break
            end
        end
    end
    local hit = { damageKey = key, pendingDamage = true }
    if damageHit and damageHit.missileUUID == triggerMissileUUID then
        hit.reacted = damageHit.reacted
        hit.pendingDamage = false
    end
    self._dodgeGuardCounterHits[triggerMissileUUID] = hit
    -- 此广播由怪物接受弹刀后派发；短时保护只在去重通过后添加。
    Base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if pending.precise and not hit.reacted then
        self:PlayPreciseGuardCamera()
    end
    -- 使用弹刀发生时的精防资格；离开防御链的晚到广播不重新拉回格挡动作。
    if pending.canGuard and (self:IsInDodgeDefenseAction() or self:IsInDodgeDefense()) and not self._proxy:IsNpcDead(self._uuid) then
        self:ReactToDodgeGuard(pending.precise, hit)
    end
    if damageHit and damageHit.missileUUID == triggerMissileUUID then
        damageHit.reacted = hit.reacted
    end
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
function XCharR5Bianka1:OnNpcWrestleReversal(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestleReversal(self, launcherNpcUUID, targetNpcUUID)
    if self._uuid ~= targetNpcUUID then
        return
    end
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
function XCharR5Bianka1:OnNpcWrestlePursuit(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestlePursuit(self, launcherNpcUUID, targetNpcUUID)
    if self._uuid ~= targetNpcUUID then
        return
    end
end

---@param stage number
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param punishTierIndex number
---@param playerAdvantage number
---@param isResume boolean
function XCharR5Bianka1:OnWrestle2StageChanged(stage, bossUUID, tRoleUUID, wrestleId, punishTierIndex, playerAdvantage, isResume)
    Base.OnWrestle2StageChanged(self, stage, bossUUID, tRoleUUID, wrestleId, punishTierIndex, playerAdvantage, isResume)
    if tRoleUUID ~= self._uuid then
        return
    end
    local previousStage = self._wrestleStage
    if stage == EWrestle2Stage.Clash or stage == EWrestle2Stage.Punish then
        if self._wrestleTierBoss ~= bossUUID or isResume then
            if isResume then
                self._wrestleTierSoundCurrent = false
            end
            self:ClearWrestleEffects()
        end
        self._wrestleStage = stage
        self._wrestleTierBoss = bossUUID
        self:QueueWrestleTier(playerAdvantage, isResume)
        -- 当前引擎离开冲刺时已钉到对位终点；惩罚返回僵持和重连不重播碰撞。
        if stage == EWrestle2Stage.Clash and previousStage == EWrestle2Stage.EnterDash and not isResume then
            self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_IMPACT_MAGIC, 1, 0, 0)
        end
    else
        if (stage ~= EWrestle2Stage.EndPerform and stage ~= EWrestle2Stage.None) or bossUUID ~= self._wrestleTierBoss or not self:RetainWrestleTierForSuccess() then
            self:ClearWrestleEffects()
        end
        self._wrestleStage = stage
    end
end

---@param prevAdvantage number
---@param curAdvantage number
---@param roleActive table
---@param roleDeactive table
---@param bossActive table
---@param bossDeactive table
---@param bossUUID number
---@param tRoleUUID number
function XCharR5Bianka1:OnWrestle2ProgressEvent(prevAdvantage, curAdvantage, roleActive, roleDeactive, bossActive, bossDeactive, bossUUID, tRoleUUID)
    Base.OnWrestle2ProgressEvent(self, prevAdvantage, curAdvantage, roleActive, roleDeactive, bossActive, bossDeactive, bossUUID, tRoleUUID)
    if tRoleUUID == self._uuid and bossUUID == self._wrestleTierBoss and not self._wrestleTierEnding then
        self:QueueWrestleTier(curAdvantage)
    end
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
function XCharR5Bianka1:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    Base.OnWrestle2Result(self, bossUUID, tRoleUUID, wrestleId, result, failReason)
    if tRoleUUID == self._uuid and bossUUID == self._wrestleTierBoss then
        self:ExitWrestleTierSound(result)
    end
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@param abortReason number
function XCharR5Bianka1:OnWrestle2End(bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    if tRoleUUID == self._uuid then
        if result ~= EWrestle2Result.Success or not self:RetainWrestleTierForSuccess() then
            self:ExitWrestleTierSound(result)
            self:ClearWrestleEffects()
        end
    end
    Base.OnWrestle2End(self, bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
end

---@param LauncherId number
---@param TargetId number
---@param Value number
---@param TotalValue number
function XCharR5Bianka1:XNpcChangeProtectorArgs(LauncherId, TargetId, Value, TotalValue)
    Base.XNpcChangeProtectorArgs(self, LauncherId, TargetId, Value, TotalValue)
    if TargetId ~= self._uuid then
        return
    end
    -- -- 给盾且没霸体时，添加霸体
    -- if TotalValue > 0 and not self:HasBuffOnSelf(self._magics.ShieldSA) then
    --     self:ApplyMagicToSelf(self._magics.ShieldSA)
    -- end

    -- -- 没盾且有霸体时，移除霸体
    -- if TotalValue <= 0 and self:HasBuffOnSelf(self._magics.ShieldSA) then
    --     self:RemoveBuffForSelf(self._magics.ShieldSA)
    -- end
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XCharR5Bianka1:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    if not eventArgs or not eventArgs.ContextId or eventArgs.ContextId <= 0 then
        return
    end

    -- 剑舞连斩加伤：读取运行时UUID与同步能量标记，只修改本次伤害加成。
    local npcUUID = self._proxy:GetSelfNpcId()
    if eventArgs.Launcher ~= npcUUID or eventArgs.Target == npcUUID then
        return
    end
    if eventArgs.Id ~= 10540804 and eventArgs.Id ~= 10540805 then
        return
    end
    if self._proxy:CheckBuffByKind(npcUUID, 10540027) then
        self._proxy:ApplyMagic(npcUUID, npcUUID, 10540807, 1, eventArgs.ContextId, 1)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param eventType number
---@param eventArgs table
function XCharR5Bianka1:HandleEvent(eventType, eventArgs)
    local previousDamageEvent = self._dodgeGuardDamageEvent
    if eventType == NpcDamage then
        self._dodgeGuardDamageEvent = eventArgs
    end
    Base.HandleEvent(self, eventType, eventArgs)
    self._dodgeGuardDamageEvent = previousDamageEvent
end

function XCharR5Bianka1:CancelControl()
    self:RestoreLightUltraPresentation()
    self._excaliburTarget = false
    self._excaliburChaining = false
    self:RecordBladeDanceState(self._needsSkillGroupRestore)
    self._needsSkillGroupRestore = true
    self._proxy:SetBBBoolean(Npc, self._uuid, BLADE_DANCE_RESTORE_KEY, true)
    self:StopWrestleTierSounds()
    self:ClearWrestleEffects()
    self._pendingForeSightCounterNpcUUID = false
    self._pendingForeSightCounterCastId = false
    self._lastForeSightCounterCastId = false
    self._pendingDodgeGuardCounters = self._pendingDodgeGuardCounters or {}
    for key in pairs(self._pendingDodgeGuardCounters) do
        self._pendingDodgeGuardCounters[key] = nil
    end
    self._dodgeGuardCounterHits = self._dodgeGuardCounterHits or {}
    for key in pairs(self._dodgeGuardCounterHits) do
        self._dodgeGuardCounterHits[key] = nil
    end
    self._dodgeGuardDamageHits = self._dodgeGuardDamageHits or {}
    for key in pairs(self._dodgeGuardDamageHits) do
        self._dodgeGuardDamageHits[key] = nil
    end
    self._dodgeGuardDamageEvent = false
    Base.CancelControl(self)
end

function XCharR5Bianka1:Terminate()
    self:RestoreLightUltraPresentation()
    self._excaliburTarget = false
    self._excaliburChaining = false
    self:StopWrestleTierSounds()
    self:ClearWrestleEffects()
    self._pendingForeSightCounterNpcUUID = false
    self._pendingForeSightCounterCastId = false
    self._lastForeSightCounterCastId = false
    self._pendingDodgeGuardCounters = self._pendingDodgeGuardCounters or {}
    for key in pairs(self._pendingDodgeGuardCounters) do
        self._pendingDodgeGuardCounters[key] = nil
    end
    self._dodgeGuardCounterHits = self._dodgeGuardCounterHits or {}
    for key in pairs(self._dodgeGuardCounterHits) do
        self._dodgeGuardCounterHits[key] = nil
    end
    self._dodgeGuardDamageHits = self._dodgeGuardDamageHits or {}
    for key in pairs(self._dodgeGuardDamageHits) do
        self._dodgeGuardDamageHits[key] = nil
    end
    self._dodgeGuardDamageEvent = false
    Base.Terminate(self)
end

---@param dt number
function XCharR5Bianka1:Update(dt)
    if self._needsSkillGroupRestore then
        self:RestoreSkillGroupState()
        self._needsSkillGroupRestore = false
        self._proxy:SetBBBoolean(Npc, self._uuid, BLADE_DANCE_RESTORE_KEY, false)
    end
    Base.Update(self, dt)
    self:UpdateWrestleTier(dt)

    --检查闪避按键的按下与抬起状态，防御动作在松开后未自动回idle的保底方案
    if self._proxy:IsKeyDown(Dodge) then --闪避按键按下
        self:ApplyMagicToSelf(self._magics.DodgeKeyDown, 1)
        self._dodgeHeld = true
        self._dodgeDefensePendingReleaseStage = 0
    end

    if self._proxy:IsKeyUp(Dodge) then --闪避按键抬起
        self:ReleaseDodgeDefenseByStage()
        self:ApplyMagicToSelf(self._magics.DodgeKeyUp, 1)
        self._dodgeHeld = false
        self._dodgeStickInputCacheTimer = 0
        self._dodgeStickCachedDirection = false
    end

    self:UpdateDodgeDefenseActionGuard()
    self:UpdateDodgeDefenseRelease()
    self:UpdateHeldDodgeStick(dt)

    local curEnergy = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1)
    if curEnergy > 0 and not self:HasBuffOnSelf(self._magics.HasEnergyMark) then
        self:ApplyMagicToSelf(self._magics.HasEnergyMark, 1)
    end
    if curEnergy <= 0 and self:HasBuffOnSelf(self._magics.HasEnergyMark) then
        self:RemoveBuffForSelf(self._magics.HasEnergyMark)
    end

    self:CheckDragonSwordInput()
    self:UpdateCamera()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

---@return number
function XCharR5Bianka1:FindExcaliburTarget()
    local proxy = self._proxy
    local npcList = proxy:GetNpcList()
    for _, targetUUID in ipairs(npcList) do
        if proxy:CheckNpc(targetUUID) and not proxy:IsNpcDead(targetUUID) and not proxy:CompareNpcCamp(self._uuid, targetUUID) and proxy:CheckBuffByKind(targetUUID, EXCALIBUR_TARGET_MARK) then
            return targetUUID
        end
    end
    return 0
end

---@param buffId number
---@param operationKey number
---@param timeLead number 按钮提示相对Buff结束的提前量
function XCharR5Bianka1:RestoreButtonWindow(buffId, operationKey, timeLead)
    local proxy = self._proxy
    local remainTime = 0
    if buffId > 0 then
        local npc = proxy.Level:GetActor(self._uuid)
        local buffs = npc.BuffComponent:GetBuffTable():Copy()
        for index = 0, buffs.Count - 1 do
            local buff = buffs[index]
            if buff and not buff.IsEnd and buff.Template.Id == buffId and buff.Duration >= 0 then
                remainTime = max(remainTime, buff.Duration + buff.Delay - buff.ElapsedTime - timeLead)
            end
        end
    end
    if remainTime > 0 then
        proxy:StartButtonCountDown(self._uuid, operationKey, remainTime)
    else
        proxy:ClearButtonCountDown(self._uuid, operationKey)
    end
end

---@param restoreMissingMark boolean 是否在重获控制时保留被引擎清掉的形态
---@return boolean 是否处于剑舞形态
function XCharR5Bianka1:RecordBladeDanceState(restoreMissingMark)
    local proxy = self._proxy
    local isBladeDance = false
    if not proxy:IsNpcDead(self._uuid) then
        isBladeDance = proxy:CheckBuffByKind(self._uuid, self._magics.BladeDanceStateMark)
        if restoreMissingMark and not isBladeDance then
            local found, savedState = proxy:TryGetBBBoolean(Npc, self._uuid, BLADE_DANCE_STATE_KEY)
            isBladeDance = found and savedState
        end
    end
    proxy:SetBBBoolean(Npc, self._uuid, BLADE_DANCE_STATE_KEY, isBladeDance)
    return isBladeDance
end

function XCharR5Bianka1:RestoreSkillGroupState()
    local proxy = self._proxy
    local groups = self._skillGroupIds
    local magics = self._magics
    local isBladeDance = self:RecordBladeDanceState(true)
    if isBladeDance and not proxy:CheckBuffByKind(self._uuid, magics.BladeDanceStateMark) then
        -- 只补形态标记，不重放响指；无动作上下文，且恢复保护会跳过起手CD和护盾收益。
        proxy:ApplyMagic(self._uuid, self._uuid, magics.BladeDanceStateMark, 1, 0, 1)
    end
    -- 咖喱棒入口优先于剑舞，恢复时不刷新CD或重发收益。
    if proxy:CheckBuffByKind(self._uuid, magics.ExcaliburReady) then
        proxy:SetSkillGroup(self._uuid, Attack, groups.LightExcalibur)
    elseif isBladeDance then
        proxy:SetSkillGroup(self._uuid, Attack, groups.LightExAttack)
    else
        proxy:SetSkillGroup(self._uuid, Attack, groups.LightAttack)
    end
    if isBladeDance then
        proxy:SetSkillGroup(self._uuid, Ball3, groups.LightHelmBreaker)
    else
        proxy:SetSkillGroup(self._uuid, Ball3, groups.LightSkill3)
    end
    local skill1WindowId = 0
    if proxy:CheckBuffByKind(self._uuid, magics.SwitchToSkill3) then
        proxy:SetSkillGroup(self._uuid, Ball1, groups.LightSkill1_3)
        skill1WindowId = magics.SwitchToSkill3
    elseif proxy:CheckBuffByKind(self._uuid, magics.SwitchToSkill2) then
        proxy:SetSkillGroup(self._uuid, Ball1, groups.LightSkill1_2)
        skill1WindowId = magics.SwitchToSkill2
    else
        proxy:SetSkillGroup(self._uuid, Ball1, groups.LightSkill1_1)
    end
    if proxy:CheckBuffByKind(self._uuid, magics.Skill2Time) then
        proxy:SetSkillGroup(self._uuid, Ball2, groups.LightSkill2_End)
    else
        proxy:SetSkillGroup(self._uuid, Ball2, groups.LightSkill2)
    end
    proxy:SetSkillGroup(self._uuid, Dodge, groups.LightDodgeGuard)
    --proxy:SetSkillGroup(self._uuid, Ball4, groups.LightUltra)
    self:RestoreButtonWindow(skill1WindowId, Ball1, 0.05)
    self:RestoreButtonWindow(magics.Skill2Time, Ball2, 0)
    self:RestoreButtonWindow(magics.SlashTime2, Attack, 0)
end

function XCharR5Bianka1:RemoveWrestleTierBuffs()
    for _, kind in ipairs(WRESTLE_TIER_MAGICS) do
        self._proxy:RemoveBuff(self._uuid, kind)
    end
end

---@param result number|nil 不传表示普通退档，Success/Fail分别表示成功/失败结算。
function XCharR5Bianka1:ExitWrestleTierSound(result)
    local tier = self._wrestleTierSoundCurrent
    if not tier then
        return
    end
    local magicId = WRESTLE_TIER_EXIT_SOUND_MAGICS[tier]
    local delaySeconds = WRESTLE_TIER_EXIT_SOUND_DELAY
    if result == EWrestle2Result.Success then
        magicId = WRESTLE_TIER_EXIT_SOUND_MAGICS[3]
        delaySeconds = WRESTLE_SUCCESS_EXIT_SOUND_DELAY
    elseif result == EWrestle2Result.Fail then
        delaySeconds = 0
    end
    -- 结果、阶段和特效清理都可能退档，先失效音效状态避免重复播放。
    self._wrestleTierSoundCurrent = false
    if delaySeconds > 0 then
        -- 独立捕获本次退出Magic，切入新档不会覆盖待播放的旧档停止音效。
        self._proxy:AddTimerTask(delaySeconds, function()
            if self._proxy:CheckActorExist(self._uuid) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
            end
        end)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end
end

function XCharR5Bianka1:StopWrestleTierSounds()
    -- 代理随后取消全部计时器，立即停止三档，覆盖尚未到期的旧档停音任务。
    self._wrestleTierSoundCurrent = false
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_EXIT_SOUND_MAGICS[1], 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_EXIT_SOUND_MAGICS[2], 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_EXIT_SOUND_MAGICS[3], 1)
end

function XCharR5Bianka1:ClearWrestleEffects()
    self:ExitWrestleTierSound()
    self._wrestleTierBoss = false
    self._wrestleTierCurrent = false
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    self._wrestleTierEnding = false
    self._wrestleStage = EWrestle2Stage.None
    self:RemoveWrestleTierBuffs()
    self._proxy:RemoveBuff(self._uuid, WRESTLE_SPARK_MAGIC)
    self._proxy:RemoveBuff(self._uuid, WRESTLE_PARRY_MAGIC)
    self._proxy:RemoveBuff(self._uuid, WRESTLE_IMPACT_MAGIC)
end

---@return boolean
function XCharR5Bianka1:RetainWrestleTierForSuccess()
    if not self._wrestleTierCurrent or not self._proxy:CheckNpcCurrentAction(self._uuid, WRESTLE_SUCCESS_ACTION) then
        return false
    end
    self:ExitWrestleTierSound(EWrestle2Result.Success)
    -- 只保留现有Buff，不重播最后档位或常驻火花；10545101通知负责清理。
    self._wrestleTierEnding = true
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    return true
end

---@param tier number
---@param isResume boolean|nil 重连只恢复特效，不重播进入音效。
function XCharR5Bianka1:ApplyWrestleTier(tier, isResume)
    self:ExitWrestleTierSound()
    if not self._wrestleTierCurrent then
        -- 与七实的额外盾表现相同，首次选档添加；切档不重新播放。
        self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_SPARK_MAGIC, 1, 0, 0)
    end
    -- 主特效与A特效共用对应Kind，先清后加时一并移除旧档位。
    self:RemoveWrestleTierBuffs()
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_MAGICS[tier], 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_EXTRA_MAGICS[tier], 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_EXTRA_MAGICSB[tier], 1, 0, 0)
    self._wrestleTierCurrent = tier
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    if not isResume then
        self._wrestleTierSoundCurrent = tier
        self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_ENTER_SOUND_MAGICS[tier], 1)
    end
end

---@param advantage number
---@param isResume boolean|nil 重连首次选档时不重播音效。
function XCharR5Bianka1:QueueWrestleTier(advantage, isResume)
    local tier = 1
    if advantage >= 70 then
        tier = 3
    elseif advantage >= 40 then
        tier = 2
    end
    if not self._wrestleTierCurrent then
        self:ApplyWrestleTier(tier, isResume)
    elseif tier == self._wrestleTierCurrent then
        self._wrestleTierPending = false
        self._wrestleTierWait = 0
    elseif tier ~= self._wrestleTierPending then
        self._wrestleTierPending = tier
        self._wrestleTierWait = 0
    end
end

---@param dt number
function XCharR5Bianka1:UpdateWrestleTier(dt)
    if not self._wrestleTierBoss then
        return
    end
    if self._wrestleTierEnding then
        if self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckNpcCurrentAction(self._uuid, WRESTLE_SUCCESS_ACTION) then
            self:ClearWrestleEffects()
        end
        return
    end
    if self._proxy:IsNpcDead(self._uuid) or self._proxy:Wrestle2GetFlowType() ~= TWrestle then
        self:ClearWrestleEffects()
        return
    end
    if self._wrestleTierPending then
        self._wrestleTierWait = self._wrestleTierWait + max(dt, 0)
        if self._wrestleTierWait >= WRESTLE_TIER_STABLE_TIME then
            self:ApplyWrestleTier(self._wrestleTierPending)
        end
    end
end

function XCharR5Bianka1:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid) --注册伤害前事件
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid) --注册技能事件
    self._proxy:RegisterEventByTarget(OnNpcBeHitBegin, self._uuid) --注册伤害前事件
    -- 伤害修改事件
    self._proxy:RegisterEventByTarget(NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(NpcWrestleReversal)
    self._proxy:RegisterEvent(NpcWrestlePursuit)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2StageChanged)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2ProgressEvent)
    self._proxy:RegisterEvent(NpcChangeProtector)
    self._proxy:RegisterEvent(LevelCreateNpc)
    self._proxy:RegisterEvent(NpcCounterSuccessBroadcast)
    self._proxy:RegisterEvent(OnMissileColliderNpc)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, DodgeEnergy)
end
do
    -- 光暗比部位天赋：只读破坏通知，去重/待结算全部存角色自身，不写敌人Buff或黑板。
    local _settlement = { Energy = 2, Extreme = 6, ManagerId = 10549968 }
    local COUNT_KEY, KEY_BASE, MAX_SLOTS = -1054996999, -1054997000, 62499
    local _removeIntNote

    ---@param slot number
    ---@param field number
    ---@return number
    local function Key(slot, field)
        assert(slot > 0 and slot <= MAX_SLOTS and field >= 0 and field < 16, "光暗比部位结算同步通道超出预留范围")
        return KEY_BASE - slot * 16 - field
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param noteKey number
    ---@return number
    local function Read(proxy, owner, noteKey)
        local exists, value = proxy:TryGetBBInt(Npc, owner, noteKey)
        return exists and value or 0
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param noteKey number
    ---@param value number
    local function Write(proxy, owner, noteKey, value)
        proxy:RegisterBBSync(Npc, owner, noteKey)
        proxy:SetBBInt(Npc, owner, noteKey, value)
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param noteKey number
    local function Clear(proxy, owner, noteKey)
        local npc = proxy.Level:GetActor(owner)
        if not npc then
            return
        end
        if not _removeIntNote then
            _removeIntNote = get_generic_method(XVarComponent, "RemoveNote")(Int32)
        end
        _removeIntNote(npc.VarComponent, noteKey)
        proxy:UnregisterBBSync(Npc, owner, noteKey)
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@return boolean
    local function IsLocal(proxy, owner)
        local npc = proxy.Level:GetActor(owner)
        -- 只限制结算宿主，后续全队最高等级候选仍包含远端和后台角色。
        return npc and npc.IsLocalControl and proxy:IsPlayerNpc(owner) or false
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param channel number
    ---@return number
    local function TalentLevel(proxy, owner, channel)
        local template = proxy:GetNpcTemplate(owner)
        if not template then
            return 0
        end
        local id = 0
        if channel == _settlement.Extreme and template.Id == 1054 then
            id = 10549915
        elseif channel == _settlement.Energy and template.Id == 1054 then
            id = 10549916
        elseif channel == _settlement.Energy and template.Id == 1059 then
            id = 10599916
        end
        if id == 0 then
            return 0
        end
        local exists, level = proxy:TryQueryBuffLevel(owner, id)
        return exists and max(0, min(5, floor(level or 0))) or 0
    end

    -- 常驻入口按编队NPC的最小UUID固定；不随天赋等级、死亡或前后台切换改变。
    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@return number
    function _settlement.Coordinator(proxy, owner)
        local coordinator = 0
        for _, candidate in ipairs(proxy:GetPlayerNpcList(true)) do
            if proxy:CheckNpc(candidate) and proxy:CompareNpcCamp(owner, candidate) and (coordinator == 0 or candidate < coordinator) then
                coordinator = candidate
            end
        end
        return coordinator
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    function _settlement.Ensure(proxy, owner)
        if not IsLocal(proxy, owner) then
            return
        end
        local coordinator = _settlement.Coordinator(proxy, owner)
        if coordinator == 0 or proxy:CheckBuffByKind(coordinator, _settlement.ManagerId) then
            return
        end
        -- TryAddBuff的跨端请求由同一玩家NPC主控裁决；Limit=1，不使用本地先查后写当全队锁。
        local npc = proxy.Level:GetActor(coordinator)
        npc.BuffComponent:TryAddBuff(_settlement.ManagerId, 1, nil, npc)
    end

    -- 只由常驻入口的主控端读取等级并选人，队友无需按各端临时快照独立竞争。
    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param channel number
    ---@return number, number
    function _settlement.Select(proxy, owner, channel)
        local winner, best = 0, 0
        for _, candidate in ipairs(proxy:GetPlayerNpcList(true)) do
            if proxy:CheckNpc(candidate) and not proxy:IsNpcDead(candidate) and not proxy:CheckNpcIsDisconnect(candidate) and proxy:CompareNpcCamp(owner, candidate) then
                local level = TalentLevel(proxy, candidate, channel)
                if level > best or (level > 0 and level == best and (winner == 0 or candidate < winner)) then
                    winner, best = candidate, level
                end
            end
        end
        return winner, best
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param target number
    ---@param partId number
    ---@param create boolean
    ---@return number|nil
    local function FindSlot(proxy, owner, target, partId, create)
        local count, free = Read(proxy, owner, COUNT_KEY), 0
        for slot = 1, count do
            local recorded = Read(proxy, owner, Key(slot, 0))
            if recorded == target and Read(proxy, owner, Key(slot, 1)) == partId then
                return slot
            end
            if recorded == 0 and free == 0 then
                free = slot
            end
        end
        if not create then
            return nil
        end
        local slot = free ~= 0 and free or count + 1
        if slot > MAX_SLOTS then
            Error("[光暗比部位天赋] 自身结算记录已达到上限。")
            return nil
        end
        if slot > count then
            Write(proxy, owner, COUNT_KEY, slot)
        end
        Write(proxy, owner, Key(slot, 0), target)
        Write(proxy, owner, Key(slot, 1), partId)
        return slot
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param slot number
    ---@param channel number
    local function ResetChannel(proxy, owner, slot, channel)
        for field = channel, channel + 3 do
            Clear(proxy, owner, Key(slot, field))
        end
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param slot number
    ---@param channel number
    local function Execute(proxy, owner, slot, channel)
        if Read(proxy, owner, Key(slot, channel)) ~= 1 then
            return
        end
        local winner = Read(proxy, owner, Key(slot, channel + 1))
        local level = Read(proxy, owner, Key(slot, channel + 2))
        if winner <= 0 or level <= 0 then
            return
        end
        if not proxy:CheckNpc(winner) or proxy:IsNpcDead(winner) or proxy:CheckNpcIsDisconnect(winner) or TalentLevel(proxy, winner, channel) <= 0 then
            Write(proxy, owner, Key(slot, channel), 2)
            return
        end
        local template = proxy:GetNpcTemplate(winner)
        local buffId = channel == _settlement.Extreme and 10549955 or (template.Id == 1054 and 10549957 or 10599942)
        -- 先记录结算再跨端交接，重复事件/重入/控制权重获不能再发送同笔奖励。
        Write(proxy, owner, Key(slot, channel), 2)
        -- 独立瞬时执行Buff允许同帧不同部位各有一个实例；原生主Magic每实例只激活一次。
        -- 施加者与承载者都是获选角色，发射与回能在该角色主控端完成。
        proxy:ApplyMagic(winner, winner, buffId, level, 0, 0)
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param channel number
    ---@param target number
    ---@param partId number
    ---@param oldState number
    ---@param newState number
    function _settlement.OnPartState(proxy, owner, channel, target, partId, oldState, newState)
        if not IsLocal(proxy, owner) or _settlement.Coordinator(proxy, owner) ~= owner or not target or not partId then
            return
        end
        if newState ~= 2 then
            local slot = FindSlot(proxy, owner, target, partId, false)
            if slot then
                ResetChannel(proxy, owner, slot, channel)
            end
            return
        end
        if oldState == 2 or not proxy:CheckActorExist(target) or proxy:CompareNpcCamp(owner, target) then
            return
        end
        local slot = FindSlot(proxy, owner, target, partId, true)
        if not slot or Read(proxy, owner, Key(slot, channel)) > 0 then
            return
        end
        local winner, level = _settlement.Select(proxy, owner, channel)
        -- 选人快照与已消费状态只写入口玩家自身黑板，不依赖敌人状态保存去重。
        Write(proxy, owner, Key(slot, channel + 1), winner)
        Write(proxy, owner, Key(slot, channel + 2), level)
        Write(proxy, owner, Key(slot, channel), winner > 0 and 1 or 2)
        Execute(proxy, owner, slot, channel)
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param owner number
    ---@param channel number
    function _settlement.Update(proxy, owner, channel)
        if not IsLocal(proxy, owner) or _settlement.Coordinator(proxy, owner) ~= owner then
            return
        end
        for slot = 1, Read(proxy, owner, COUNT_KEY) do
            local target = Read(proxy, owner, Key(slot, 0))
            if target ~= 0 then
                if not proxy:CheckActorExist(target) then
                    for field = 0, 9 do
                        Clear(proxy, owner, Key(slot, field))
                    end
                else
                    Execute(proxy, owner, slot, channel)
                end
            end
        end
    end

    XCharR5Bianka1.XBiankaPartSettlement = _settlement
end

---只记录光剑8058，复制坐标以保留其生成时的落点。
---@param npcUUID number
---@return boolean
function XCharR5Bianka1:TryRecordLightSwordPosition(npcUUID)
    if not npcUUID or npcUUID <= 0 or not self._proxy:CheckActorExist(npcUUID) then
        return false
    end
    local template = self._proxy:GetNpcTemplate(npcUUID)
    if template == nil or template.Id ~= 8058 then
        return false
    end
    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(npcUUID)
    self._lightSwordPositionStorage = self._lightSwordPositionStorage or { x = 0, y = 0, z = 0 }
    local position = self._lightSwordPositionStorage
    position.x, position.y, position.z = positionX, positionY, positionZ
    self._lightSwordPosition = position
    return true
end

function XCharR5Bianka1:UpdateDodgeDefenseRelease()
    if self._dodgeDefenseStage == 0 or self._proxy:IsKeyHold(Dodge) then
        return
    end

    if self:IsInDodgeDefenseAction() then
        -- 新格挡自然播完；旧格挡收到10541915后才允许松手退出。
        if self:IsInHeldDodgeDefenseAction() then
            if self._dodgeDefensePendingReleaseStage == 0 then
                self._dodgeDefensePendingReleaseStage = self._dodgeDefenseStage
            end
            if self._heldGuardReleaseReady then
                self:ReleaseDodgeDefenseByStage(true)
            end
        end
        return
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseStart) or self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseLoop) then
        self:ReleaseDodgeDefenseByStage()
    end
end

---@param dt number
function XCharR5Bianka1:UpdateHeldDodgeStick(dt)
    self._dodgeStickCooldownTimer = self._dodgeStickCooldownTimer or 0
    self._dodgeStickCooldown = self._dodgeStickCooldown or 0.5
    self._dodgeStickThresholdSqr = self._dodgeStickThresholdSqr or 0.04
    self._dodgeStickInputCacheDuration = self._dodgeStickInputCacheDuration or 0.2
    self._dodgeStickInputCacheTimer = self._dodgeStickInputCacheTimer or 0

    if self._dodgeStickCooldownTimer > 0 then
        self._dodgeStickCooldownTimer = max(0, self._dodgeStickCooldownTimer - dt)
    end

    if self._dodgeStickInputCacheTimer > 0 then
        self._dodgeStickInputCacheTimer = max(0, self._dodgeStickInputCacheTimer - dt)
    end

    if not self._dodgeHeld then
        self._dodgeStickInputCacheTimer = 0
        self._dodgeStickCachedDirection = false
        return
    end

    local axisX, axisY = 0, 0
    local success, x, y = self._proxy:TryGetQueryStickAxisOptimise()
    if success then
        axisX, axisY = x, y
    end
    local hasStickInput = axisX * axisX + axisY * axisY >= self._dodgeStickThresholdSqr
    if hasStickInput then
        self._dodgeStickInputCacheTimer = self._dodgeStickInputCacheDuration
        self._dodgeStickDirectionStorage = self._dodgeStickDirectionStorage or { x = 0, z = 0 }
        local direction = self._dodgeStickDirectionStorage
        direction.x, direction.z = axisX, axisY
        self._dodgeStickCachedDirection = direction
    end

    if self._dodgeStickInputCacheTimer <= 0 or self._dodgeStickCooldownTimer > 0 or not self._dodgeStickCachedDirection then
        return
    end

    if not self:IsInDodgeDefense() and not self:IsInDodgeDefenseAction() then
        return
    end

    if not self:HasDodgeDefenseEnergy() then
        -- 本次防御继续维持；只禁止防御中拉摇杆派生前闪。
        self._dodgeStickInputCacheTimer = 0
        self._dodgeStickCachedDirection = false
        return
    end

    local actionId = self._actions.InGOuDodgeForward
    if not self._proxy:CheckNpcActionCondition(self._uuid, actionId) or not self._proxy:CheckNpcCanAbortCurrentAction(self._uuid, actionId, 0) then
        return
    end

    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local targetX = positionX + self._dodgeStickCachedDirection.x
    local targetZ = positionZ + self._dodgeStickCachedDirection.z
    local rotationX, rotationY, rotationZ = self._proxy:GetNpcRotationOptimise(self._uuid)
    self._proxy:LookAtPositionImmediatelyOptimise(self._uuid, targetX, positionY, targetZ)

    -- 旧动作退出早于CastBefore；先保存满蓄力资格，失败时撤回本次新增标记。
    local hadInheritance = self:HasBuffOnSelf(10549929)
    local saveFullCharge = (self._dodgeDefenseStage or 0) >= 3 and self:HasDodgeChargeTalent(10549906)
    if saveFullCharge and not hadInheritance then
        self:ApplyMagicToSelf(10549929, 1)
    end
    local castSucceeded = self._proxy:CastAction(self._uuid, actionId)
    if not castSucceeded then
        if saveFullCharge and not hadInheritance then
            self._proxy:RemoveBuff(self._uuid, 10549929)
        end
        self._proxy:SetNpcRotationOptimise(self._uuid, rotationX, rotationY, rotationZ)
        return
    end

    self:FlashPerform(1)
    self._dodgeStickCooldownTimer = self._dodgeStickCooldown
    self._dodgeStickInputCacheTimer = 0
    self._dodgeStickCachedDirection = false
end

---@return boolean
function XCharR5Bianka1:IsInDodgeDefense()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseOn) or self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseStart) or self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseLoop)
end

---@return boolean
function XCharR5Bianka1:IsInDodgeDefenseAction()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._defenseActionId.Left) or self._proxy:CheckNpcCurrentAction(self._uuid, self._defenseActionId.Right) or self:IsInHeldDodgeDefenseAction()
end

---@return boolean
function XCharR5Bianka1:IsInHeldDodgeDefenseAction()
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._heldDefenseActionId.Left) or self._proxy:CheckNpcCurrentAction(self._uuid, self._heldDefenseActionId.Right)
end

-- 清理防御自身的保护，不清空全局霸体状态；接段时保留本次已付费资格。
---@param resetState boolean
function XCharR5Bianka1:ClearDodgeDefenseProtection(resetState)
    if self._clearingDodgeDefense then
        return
    end
    self._clearingDodgeDefense = true
    if resetState then
        self._dodgeDefensePaidStart = false
        self._defenseStartSkipCost = false
        self._defenseStartHadEnergy = false
        self._dodgeDefenseStage = 0
        self._dodgeDefensePendingReleaseStage = 0
        self._heldGuardReleaseReady = false
        self._pendingDodgeGuardCounters = self._pendingDodgeGuardCounters or {}
        for key in pairs(self._pendingDodgeGuardCounters) do
            self._pendingDodgeGuardCounters[key] = nil
        end
        self._dodgeGuardCounterHits = self._dodgeGuardCounterHits or {}
        for key in pairs(self._dodgeGuardCounterHits) do
            self._dodgeGuardCounterHits[key] = nil
        end
        self._dodgeGuardDamageHits = self._dodgeGuardDamageHits or {}
        for key in pairs(self._dodgeGuardDamageHits) do
            self._dodgeGuardDamageHits[key] = nil
        end
    end

    self:ClearNormalGuardMissile()
    local missileUUID = self._preciseGuardMissileUUID
    self._preciseGuardMissileUUID = false
    if not not missileUUID and self._proxy:CheckActorExist(missileUUID) then
        self._proxy:DestroyMissileByUUID(missileUUID)
    end
    local defenseMark, damageReduction, preciseStart, preciseFollow, preciseReduction = self._magics.DefenseMark, self._magics.DefenseDmgReduction, self._magics.PreciseGuardStart, self._magics.PreciseGuardFollow, self._magics.PreciseGuardDmgReduction
    if self:HasBuffOnSelf(defenseMark) then
        self:RemoveBuffForSelf(defenseMark)
    end
    if self:HasBuffOnSelf(damageReduction) then
        self:RemoveBuffForSelf(damageReduction)
    end
    if self:HasBuffOnSelf(preciseStart) then
        self:RemoveBuffForSelf(preciseStart)
    end
    if self:HasBuffOnSelf(preciseFollow) then
        self:RemoveBuffForSelf(preciseFollow)
    end
    if self:HasBuffOnSelf(preciseReduction) then
        self:RemoveBuffForSelf(preciseReduction)
    end
    self._clearingDodgeDefense = false
end

-- 新旧格挡的普通防御随按键开关，不改变动作本身的松手退出时点。
function XCharR5Bianka1:UpdateDodgeDefenseActionGuard()
    if not self:IsInDodgeDefenseAction() then
        -- 不依赖1054029：直接回待机或其他动作也兜底清理防御残留。
        if not self:IsInDodgeDefense()
            and (not not self._normalGuardMissileUUID
                or not not self._preciseGuardMissileUUID
                or self._dodgeDefensePaidStart
                or self._dodgeDefenseStage ~= 0
                or self._dodgeDefensePendingReleaseStage ~= 0
                or self:HasBuffOnSelf(self._magics.DefenseMark)
                or self:HasBuffOnSelf(self._magics.DefenseDmgReduction)
                or self:HasBuffOnSelf(self._magics.PreciseGuardStart)
                or self:HasBuffOnSelf(self._magics.PreciseGuardFollow)
                or self:HasBuffOnSelf(self._magics.PreciseGuardDmgReduction)) then
            self:ClearDodgeDefenseProtection(true)
        end
        return
    end
    if not self:CanTriggerDodgeGuard() then
        self:ClearNormalGuardMissile()
        if self:HasBuffOnSelf(self._magics.DefenseMark) then
            self:RemoveBuffForSelf(self._magics.DefenseMark)
        end
        return
    end
    if not self:HasBuffOnSelf(self._magics.DefenseMark) then
        self:ApplyMagicToSelf(self._magics.DefenseMark, 1)
    end
    self:CreateNormalGuardMissile()
end

---@return boolean
function XCharR5Bianka1:IsInPreciseGuardWindow()
    return self:IsInDodgeDefense() and (self:HasBuffOnSelf(self._magics.PreciseGuardStart) or self:HasBuffOnSelf(self._magics.PreciseGuardFollow))
end

---@return boolean
function XCharR5Bianka1:CanTriggerDodgeGuard()
    -- 新格挡不继承起手付费资格，判定必须实时满足有能量且按住闪避。
    if self._proxy:CheckNpcCurrentAction(self._uuid, self._defenseActionId.Left) or self._proxy:CheckNpcCurrentAction(self._uuid, self._defenseActionId.Right) then
        return self:HasDodgeDefenseEnergy() and not self._proxy:IsKeyUp(Dodge) and self._proxy:IsKeyHold(Dodge)
    end
    if not (self:HasDodgeDefenseEnergy() or self._dodgeDefensePaidStart) then
        return false
    end
    if self:IsInDodgeDefenseAction() then
        -- 松手当帧优先于仍可能保留的Hold位，不依赖按下Buff的更新顺序。
        return not self._proxy:IsKeyUp(Dodge) and self._proxy:IsKeyHold(Dodge)
    end
    -- 1054026已经起手便保留判定，松手只影响后续蓄力，不取消本动作精防。
    return self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseOn) or self:HasBuffOnSelf(self._magics.DodgeKeyDown)
end

---@return boolean
function XCharR5Bianka1:HasDodgeDefenseEnergy()
    return self._proxy:GetNpcAttribValueOptimise(self._uuid, DodgeEnergy) > 0
end

-- 起手有能量的本次防御在扣空后仍维持判定；空能起手仍不获得防御资格。
function XCharR5Bianka1:CheckDodgeDefenseEnergy()
    -- 新格挡扣空能量当帧同步撤销普通弹刀盒、防御标记和减伤。
    if self._proxy:CheckNpcCurrentAction(self._uuid, self._defenseActionId.Left) or self._proxy:CheckNpcCurrentAction(self._uuid, self._defenseActionId.Right) then
        self:UpdateDodgeDefenseActionGuard()
        return
    end
    if self:HasDodgeDefenseEnergy() or not (self:IsInDodgeDefense() or self:IsInDodgeDefenseAction()) or self._dodgeDefensePaidStart then
        return
    end
    self:ClearNormalGuardMissile()
    self:RemoveBuffForSelf(self._magics.DefenseMark)
    self:RefreshPreciseGuardWindow()
end

function XCharR5Bianka1:CreateNormalGuardMissile()
    if not not self._normalGuardMissileUUID or not (self._dodgeDefensePaidStart or self:HasDodgeDefenseEnergy()) then
        return
    end
    local success, missileUUID = self._proxy:LaunchMissile(self._uuid, self._uuid, 10540000, 10542504, 1)
    if success then
        self._normalGuardMissileUUID = missileUUID
    end
end

function XCharR5Bianka1:ClearNormalGuardMissile()
    local missileUUID = self._normalGuardMissileUUID
    self._normalGuardMissileUUID = false
    if not not missileUUID and self._proxy:CheckActorExist(missileUUID) then
        self._proxy:DestroyMissileByUUID(missileUUID)
    end
end

-- 精防盒随窗口开启/关闭，不绑定到某一次受击或见切动作。
---@param removedBuffId number
---@return boolean
function XCharR5Bianka1:RefreshPreciseGuardWindow(removedBuffId)
    -- 移除回调发生在Kind索引清理前，不能把正在移除的标记继续算作窗口。
    local hasWindow = not self._clearingDodgeDefense
        and self:IsInDodgeDefense()
        and ((removedBuffId ~= self._magics.PreciseGuardStart and self:HasBuffOnSelf(self._magics.PreciseGuardStart)) or (removedBuffId ~= self._magics.PreciseGuardFollow and self:HasBuffOnSelf(self._magics.PreciseGuardFollow)))
        and (self._dodgeDefensePaidStart or self:HasDodgeDefenseEnergy())
    if hasWindow then
        self:ClearNormalGuardMissile()
        if not self:HasBuffOnSelf(self._magics.PreciseGuardDmgReduction) then
            self:ApplyMagicToSelf(self._magics.PreciseGuardDmgReduction, 1)
        end
        if not self._preciseGuardMissileUUID and not self._preciseGuardConsumed then
            local success, missileUUID = self._proxy:LaunchMissile(self._uuid, self._uuid, 10540000, 10542503, 1)
            if success then
                self._preciseGuardMissileUUID = missileUUID
            end
        end
    else
        if self:HasBuffOnSelf(self._magics.PreciseGuardDmgReduction) then
            self:RemoveBuffForSelf(self._magics.PreciseGuardDmgReduction)
        end
        local missileUUID = self._preciseGuardMissileUUID
        self._preciseGuardMissileUUID = false
        if not not missileUUID and self._proxy:CheckActorExist(missileUUID) then
            self._proxy:DestroyMissileByUUID(missileUUID)
        end
    end
    return hasWindow
end

-- 精防受击和Precise标签弹刀共用镜头入口，同帧只触发一次。
function XCharR5Bianka1:PlayPreciseGuardCamera()
    local now = self._proxy:GetFightTime()
    if self._lastPreciseGuardCameraTime == now then
        return
    end
    self._lastPreciseGuardCameraTime = now
    self:ApplyMagicToSelf(self._magics.PreciseGuardCamera, 1)
end

-- 有命中身份时逐次结算；无身份的旧入口只做同帧保底，不依赖动作切换成功。
---@param isPrecise boolean
---@param hit table
function XCharR5Bianka1:ReactToDodgeGuard(isPrecise, hit)
    local now = self._proxy:GetFightTime()
    if (hit and hit.reacted) or (not hit and self._lastDodgeGuardSuccessTime == now) then
        return
    end
    if not isPrecise and not (self._dodgeDefensePaidStart or self:HasDodgeDefenseEnergy()) then
        return
    end
    self._lastDodgeGuardSuccessTime = now
    if hit then
        hit.reacted = true
    end
    if isPrecise and not self._preciseGuardConsumed then
        self._preciseGuardConsumed = true
        if self:HasDodgeChargeTalent(10549911) or self:HasDodgeChargeTalent(10549913) then
            self:ApplyMagicToSelf(10549946, 1)
        end
        self:ApplyMagicToSelf(self._magics.PreciseGuardDodgeEnergy, 1)
        self:PlayPreciseGuardCamera()
    elseif not isPrecise then
        self:ApplyDodgeDefenseCost(true)
    end
    -- 满蓄力反击优先于受击格挡；本次防御的扣能/精防奖励仍按原规则结算。
    if (self._dodgeDefenseStage or 0) >= 3 and self:HasDodgeChargeTalent(10549908) then
        self._dodgeDefenseStage = 0
        self._dodgeDefensePendingReleaseStage = 0
        self:CastActionWithAbortToTarget(self._actions.Skill2RoundSlash, self._proxy:GetNpcFocusTarget(self._uuid))
        return
    end
    local nextSide = (self._lastDefenceActionId == self._defenseActionId.Left or self._lastDefenceActionId == self._heldDefenseActionId.Left) and "Right" or "Left"
    -- 受击统一先播新格挡，是否接旧格挡由新动作的ReDeFense2事件判断。
    self._lastDefenceActionId = self._defenseActionId[nextSide]
    if self:HasBuffOnSelf(self._magics.SlashTime1) then
        self:ApplyMagicToSelf(self._magics.SlashTime2, 1)
        self._proxy:StartButtonCountDown(self._uuid, Attack, 1)
    end
    self:ApplyMagicToSelf(10541918, 1)
    self:CastActionWithAbort(self._lastDefenceActionId)
end

---@param launcherId number
---@param actionId number
---@param castId number
---@return string
function DodgeGuardDamageKey(launcherId, actionId, castId)
    return tostring(launcherId) .. ":" .. tostring(actionId or 0) .. ":" .. tostring(castId or -1)
end

---@param launcherId number
function XCharR5Bianka1:ReactToDodgeGuardDamage(launcherId)
    local args = self._dodgeGuardDamageEvent
    local key = args and DodgeGuardDamageKey(launcherId, args.SkillActionId, args.SkillActionCastId)
    local hit = key and self._dodgeGuardDamageHits and self._dodgeGuardDamageHits[key]
    if not hit and args then
        -- 网络伤害通知可能没有本端碰撞，最多合并一份对应弹刀，不屏蔽整段多段攻击。
        for _, counter in pairs(self._dodgeGuardCounterHits or EMPTY_RECORDS) do
            if counter.pendingDamage and counter.damageKey == key then
                counter.pendingDamage = false
                hit = counter
                break
            end
        end
    end
    self:ReactToDodgeGuard(self:IsInPreciseGuardWindow(), hit)
end

-- 帧事件仅发阶段事件；持续刀光沿用原来的添加与退出清理，不在升阶时移除。
---@param buffId number
---@return boolean
function XCharR5Bianka1:HasDodgeChargeTalent(buffId)
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    return exists and (level or 0) > 0
end

-- 10549912仅降低构中前闪1054043的精力消耗，不先扣空再返还。
---@param isGuardSuccess boolean
---@param isFrontDodge boolean
function XCharR5Bianka1:ApplyDodgeDefenseCost(isGuardSuccess, isFrontDodge)
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, 10549912)
    level = min(max(level or 0, 0), 5)
    if isFrontDodge and not isGuardSuccess and exists and level > 0 then
        self:ApplyMagicToSelf(10549950, level)
    elseif not isGuardSuccess and not isFrontDodge then
        local hasTalent8, level8 = self._proxy:TryQueryBuffLevel(self._uuid, 10549908)
        level8 = min(max(level8 or 0, 0), 5)
        -- 只替换普通防御起手的200消耗，不影响普通闪避、构中前闪或格挡成功扣能。
        self:ApplyMagicToSelf(hasTalent8 and level8 > 0 and 10549932 or 10541916, hasTalent8 and level8 > 0 and level8 or 1)
    else
        self:ApplyMagicToSelf(isGuardSuccess and self._magics.NormalGuardDodgeEnergyCost or 1000545, 1)
    end
end

---@param stage number
function XCharR5Bianka1:UpgradeDodgeDefenseCharge(stage)
    if (self._dodgeDefenseStage or 0) >= stage then
        return
    end
    self._dodgeDefenseStage = stage
    if stage == 2 then
        do
            local magic1, magic2, magic3, magic4 = 10542702, 10542703, 10542707, 10542701
            self:ApplyMagicToSelf(magic1, 1)
            self:ApplyMagicToSelf(magic2, 1)
            self:ApplyMagicToSelf(magic3, 1)
            self:ApplyMagicToSelf(magic4, 1)
        end
    elseif stage == 3 then
        do
            local magic1, magic2, magic3, magic4, magic5 = 10542704, 10542708, 10542706, 10542703, 10542702
            self:ApplyMagicToSelf(magic1, 1)
            self:ApplyMagicToSelf(magic2, 1)
            self:ApplyMagicToSelf(magic3, 1)
            self:ApplyMagicToSelf(magic4, 1)
            self:ApplyMagicToSelf(magic5, 1)
        end
        -- 每次升入满蓄力都开放0.5秒窗口，包含闪避继承；重复三阶事件不刷新。
        if self:HasDodgeChargeTalent(10549907) then
            self:ApplyMagicToSelf(10549933, 1)
        end
    end
end

---@param forceRelease boolean
function XCharR5Bianka1:ReleaseDodgeDefenseByStage(forceRelease)
    local stage = self._dodgeDefensePendingReleaseStage or 0
    if stage == 0 then
        stage = self._dodgeDefenseStage or 0
    end
    if stage == 0 then
        return
    end

    if self:IsInDodgeDefenseAction() and not forceRelease then
        self._dodgeDefensePendingReleaseStage = stage
        if not self:IsInHeldDodgeDefenseAction() or not self._heldGuardReleaseReady then
            return
        end
        forceRelease = true
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseOn) then
        return
    end

    if not forceRelease and not self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseStart) and not self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.DefenseLoop) then
        self._dodgeDefenseStage = 0
        self._dodgeDefensePendingReleaseStage = 0
        return
    end

    local curFocusTarget = self._proxy:GetNpcFocusTarget(self._uuid)
    self._dodgeDefenseStage = 0
    self._dodgeDefensePendingReleaseStage = 0

    if stage == 1 then
        self:CastActionWithAbort(self._actions.DefenseLoopToIdle)
    elseif stage == 2 then
        self:CastActionWithAbortToTarget(self._actions.ForeSightSlash, curFocusTarget)
    else
        self:CastActionWithAbortToTarget(self._actions.Skill2RoundSlash, curFocusTarget)
    end
end

function XCharR5Bianka1:OnEnterJumpWeaponHide()
    self:ApplyMagicToSelf(10540029, 1)
end

function XCharR5Bianka1:OnExitJumpWeaponShow()
    -- 显示武器
    self:ApplyMagicToSelf(10540030, 1)
end

---@param SwitchType number
function XCharR5Bianka1:FlashPerform(SwitchType)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.DelFlashCancelBuff, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashEffectBuff, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashEffectBuff2, 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashShadowEffectBuff, 0, 0, 0)
    if SwitchType == 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashHideEffectBuff, 0, 0, 0)
    elseif SwitchType == 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.FlashHideEffectBuff2, 0, 0, 0)
    end
end

function XCharR5Bianka1:CheckDragonSwordInput()
    if self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.PowerAttack3) or self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.PowerAttack4) or self._proxy:CheckNpcCurrentAction(self._uuid, self._actions.PowerAttack5) then
    else
        if self._proxy:CheckBuffByKind(self._uuid, self._magics.AccelerateMark) then
            self:ApplyMagicToSelf(self._magics.AccelerateRemoveMark, 1)
        end
    end

    if self._proxy:CheckBuffByKind(self._uuid, self._magics.AccelerateTime) then
        if self._proxy:IsKeyDown(Attack) then
            self:ApplyMagicToSelf(self._magics.AccelerateMark, 1)
        end
    end
end

function XCharR5Bianka1:UpdateCamera()
    local locktaregetid, npcid = self._proxy:GetLockTarget() --转换新索敌目标为npcuuid
    if npcid == 0 and locktaregetid == 0 then
        return
    end
    local cameraAngle = self._proxy:GetCameraPosInfoOptimise(self._uuid, npcid)
    if cameraAngle <= 180 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.LeftCamera, 0, 0, 0)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._magics.RightCamera, 0, 0, 0)
    end
end

function XCharR5Bianka1:ControlAccelerateMagic()
    if self._curAccelerateCount == 0 then
        self._curAccelerateCount = self._curAccelerateCount + 1
    elseif self._curAccelerateCount == 1 then
        do
            local magic1, magic2, magic3 = self._magics.AccelerateOffset, self._magics.AccelerateFov1, self._magics.AccelerateSpeed1
            self:ApplyMagicToSelf(magic1, 1)
            self:ApplyMagicToSelf(magic2, 1)
            self:ApplyMagicToSelf(magic3, 1)
        end
        self._curAccelerateCount = self._curAccelerateCount + 1
    elseif self._curAccelerateCount == 2 then
        do
            local magic1, magic2, magic3 = self._magics.AccelerateOffset, self._magics.AccelerateFov2, self._magics.AccelerateSpeed2
            self:ApplyMagicToSelf(magic1, 1)
            self:ApplyMagicToSelf(magic2, 1)
            self:ApplyMagicToSelf(magic3, 1)
        end
        self._curAccelerateCount = self._curAccelerateCount + 1
    elseif self._curAccelerateCount == 3 then
        do
            local magic1, magic2, magic3 = self._magics.AccelerateOffset, self._magics.AccelerateFov3, self._magics.AccelerateSpeed3
            self:ApplyMagicToSelf(magic1, 1)
            self:ApplyMagicToSelf(magic2, 1)
            self:ApplyMagicToSelf(magic3, 1)
        end
        self._curAccelerateCount = self._curAccelerateCount
    end
end

---结束本次光大招拥有的表现，不强制恢复关卡或FC持有的场景隐藏。
---@return nil
function XCharR5Bianka1:RestoreLightUltraPresentation()
    if not self._lightUltraPresentationActive then
        return
    end
    self._lightUltraPresentationActive = false
    for _, buffKind in ipairs(LIGHT_ULTRA_PRESENTATION_BUFFS) do
        self._proxy:RemoveBuff(self._uuid, buffKind)
    end
    self._proxy:SetNpcDither(self._uuid, true)
    self:ControlUltSkillUI(1)
end

---@param SwitchType number
function XCharR5Bianka1:ControlUltSkillUI(SwitchType) --大招控制UI隐藏
    if SwitchType == 0 then
        if self._ultSkillUiHidden then
            return
        end
        self._ultSkillUiHidden = true
        self._proxy:SetNpcUiState(CommonJoystick, self._uuid, 3) --隐藏摇杆
        self._proxy:SetNpcUiState(CommonControl, self._uuid, 3) --隐藏右侧面板
        self._proxy:SetNpcButtonOpEnabled(Attack, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Dodge, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Ball1, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Ball2, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Ball3, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Ball4, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Focus, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Jump, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(Move, self._uuid, false)
        self._proxy:SetNpcButtonOpEnabled(ExSkill, self._uuid, false)
        self._proxy:SetNpcOperationUiState(CommonJoystick, Move, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, Dodge, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, Focus, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, ExSkill, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball1, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball2, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball3, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball4, self._uuid, 3)
        self._proxy:SetNpcOperationUiState(CommonControl, Attack, self._uuid, 3)
    elseif SwitchType == 1 then
        if not self._ultSkillUiHidden then
            return
        end
        self._ultSkillUiHidden = false
        self._proxy:SetNpcUiState(CommonJoystick, self._uuid, 1) --恢复摇杆的本角色权限
        self._proxy:SetNpcUiState(CommonControl, self._uuid, 1) --恢复右侧面板的本角色权限
        self._proxy:SetNpcButtonOpEnabled(Attack, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Dodge, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Ball1, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Ball2, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Ball3, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Ball4, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Focus, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Jump, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(Move, self._uuid, true)
        self._proxy:SetNpcButtonOpEnabled(ExSkill, self._uuid, true)
        self._proxy:SetNpcOperationUiState(CommonJoystick, Move, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, Dodge, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, Focus, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, ExSkill, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball1, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball2, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball3, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, Ball4, self._uuid, 1)
        self._proxy:SetNpcOperationUiState(CommonControl, Attack, self._uuid, 1)
    end
end

--- 施加一个效果，免写代理
--- @param launcherNpcUUID number @源UUID
--- @param targetNpcUUID number @目标UUID
--- @param magic number @效果ID
--- @param level number @效果等级
---@param launcherNpcUUID number
---@param targetNpcUUID number
---@param magic number
---@param level number
function XCharR5Bianka1:ApplyMagic(launcherNpcUUID, targetNpcUUID, magic, level)
    self._proxy:ApplyMagic(launcherNpcUUID, targetNpcUUID, magic, level, 0, 0)
end

--- 施加一个数组的效果
--- @param launcherNpcUUID number @源UUID
--- @param targetNpcUUID number @目标UUID
--- @param magics number[] @效果ID数组
--- @param level number @效果等级
---@param launcherNpcUUID number
---@param targetNpcUUID number
---@param magics number
---@param level number
function XCharR5Bianka1:ApplyMagics(launcherNpcUUID, targetNpcUUID, magics, level)
    for idx, magic in ipairs(magics) do
        self:ApplyMagic(launcherNpcUUID, targetNpcUUID, magic, level)
    end
end

--- 自己对自己施加一个效果
--- @param magic number @效果ID
--- @param level number @效果等级
---@param magic number
---@param level number
function XCharR5Bianka1:ApplyMagicToSelf(magic, level)
    self:ApplyMagic(self._uuid, self._uuid, magic, level)
end

--- 自己对自己施加一个数组的效果
--- @param magics number[] @效果ID数组
--- @param level number @效果等级
---@param magics number
---@param level number
function XCharR5Bianka1:ApplyMagicsToSelf(magics, level)
    self:ApplyMagics(self._uuid, self._uuid, magics, level)
end

--- 移除效果
--- @param launcherNpcUUID number @源UUID
--- @param targetNpcUUID number @目标UUID
--- @param magic number @效果ID
--- @return boolean @是否成功移除（如果失败，检查removerMagics配置）
---@param launcherNpcUUID number
---@param targetNpcUUID number
---@param magic number
---@return boolean
function XCharR5Bianka1:RemoveBuff(launcherNpcUUID, targetNpcUUID, magic)
    local removerMagic = self._removerMagics[magic]
    if removerMagic == nil then
        return false
    end
    self:ApplyMagic(launcherNpcUUID, targetNpcUUID, removerMagic, 1)
    return true
end

--- 为自己移除效果
--- @param magic number @效果ID
--- @return boolean @是否成功移除（如果失败，检查removerMagics配置）
---@param magic number
---@return boolean
function XCharR5Bianka1:RemoveBuffForSelf(magic)
    -- 防御专属永久Buff直接按Kind移除，绕过清理Magic的同帧Limit限制。
    if magic == self._magics.DefenseMark or magic == self._magics.DefenseDmgReduction or magic == self._magics.PreciseGuardStart or magic == self._magics.PreciseGuardFollow or magic == self._magics.PreciseGuardDmgReduction then
        self._proxy:RemoveBuff(self._uuid, magic)
        return true
    end
    return self:RemoveBuff(self._uuid, self._uuid, magic)
end

--- 检测自身是否持有效果
--- @param magicId number @效果ID
--- @return boolean @是否有效果
---@param magicId number
---@return boolean
function XCharR5Bianka1:HasBuffOnSelf(magicId)
    return self._proxy:CheckBuffByKind(self._uuid, magicId)
end

--- 打断当前技能并立即释放技能
--- @param actionId number @action独特ID
---@param actionId number
function XCharR5Bianka1:CastActionWithAbort(actionId)
    if actionId == self._actions.DefenseLoop and not (self._dodgeDefensePaidStart or self:HasDodgeDefenseEnergy()) then
        actionId = self._actions.DefenseLoopToIdle
        self._dodgeDefenseStage = 0
        self._dodgeDefensePendingReleaseStage = 0
    end
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastAction(self._uuid, actionId)
end

--- 打断当前技能，并立即向目标释放技能，带有目标有效性检查（不通过则采用无目标释放）
--- @param actionId number @action独特ID
--- @param target number @目标ID
---@param actionId number
---@param target number
function XCharR5Bianka1:CastActionWithAbortToTarget(actionId, target)
    if actionId == self._actions.DefenseLoop and not (self._dodgeDefensePaidStart or self:HasDodgeDefenseEnergy()) then
        actionId = self._actions.DefenseLoopToIdle
        self._dodgeDefenseStage = 0
        self._dodgeDefensePendingReleaseStage = 0
    end
    self._proxy:AbortAction(self._uuid, true)

    -- 检测目标有效性，随后决定对目标释放，还是直接释放
    if target ~= nil and self._proxy:CheckNpc(target) then
        self._proxy:CastActionToTarget(self._uuid, actionId, target)
    else
        self._proxy:CastAction(self._uuid, actionId)
    end
end

return XCharR5Bianka1
