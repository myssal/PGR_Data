--v22
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Common/XFightBase")
require("Character/Common/XNpcFollowController")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local RelinkStateMachine = require("Tools/StateMachine/RelinkStateMachine")
local XFastBlackboard = require("Tools/Blackboard/XFastBlackboard")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---白龙
---@class XChar8005 : XFightBase
---@field _isDpsMechanismBarOpen boolean 是否开启过尚未主动关闭的DPS机制条。
---@field _isWrestleMechanismBarOpen boolean 是否开启过尚未主动关闭的角力机制条。
---@field _aggroUpdateInterval number
---@field _aggroUpdateTimer number
---@field _angleRectifyConds table
---@field _angleRectifyCostTable table
---@field _angleRectifySkills table
---@field _battleAreaHalfSize table
---@field _battlePosLimitX table
---@field _battlePosLimitZ table
---@field _battleSceneCenter table
---@field _bb XFastBlackboard
---@field _breakMagicId number
---@field _breakPhyDefDownMagic number
---@field _cancelImmuUltraAbortMagicId number
---@field _canSyncSkillCD boolean
---@field _comboCond518Index01 function
---@field _comboCond518Index02 function
---@field _comboCondInOD function
---@field _comboCondInSoftFury function
---@field _comboPos518BackJump function
---@field _comboPosSceneCenter function
---@field _comboTable table
---@field _comboTargetDefault function
---@field _counterSkills table
---@field _curActionTarget false|number
---@field _curAggroTarUUID false|number
---@field _curChaseStopDis number
---@field _curChasingTarUUID false|number
---@field _curDisToAggroTar number
---@field _curPickingTarUUID false|number
---@field _curRectifyIrritation number
---@field _curSkillSeq false|table
---@field _cvEventMagics table
---@field _cvMagics table
---@field _delayCallAddTable table
---@field _delayCallRemoveTable table
---@field _delayCallTable table
---@field _disRectifyConds table
---@field _disRectifyCostTable table
---@field _disRectifySkills table
---@field _enableDelayFeature boolean
---@field _enableQTEInteractFix boolean
---@field _enableSoftFury boolean
---@field _enterNormal function
---@field _enterOD function
---@field _enterODBreak function
---@field _enterODBreaking function
---@field _exitODBreaking function
---@field _fightSM RelinkStateMachine
---@field _fightSMTriggers table
---@field _forcedParryChainSeq table
---@field _gainControlActionPos false|table
---@field _gainControlActionToCast false|number
---@field _gainControlActionWaitSkillTarget boolean
---@field _gainControlUseRegularSkill boolean
---@field _heavyReflectSlomo number
---@field _immuUltraAbortMagicId number
---@field _inactiveToNormal function
---@field _intendSkillSeqs table
---@field _irritationSkills table
---@field _isBreaking boolean
---@field _isChasing boolean
---@field _isFullChainHyperComputeActive boolean
---@field _isGainControlFullyHandled boolean
---@field _isODBreakPending boolean
---@field _isUltraEndCameraReLocked boolean
---@field _isUltraEndCameraUnlocked boolean
---@field _isUltraEndExplodeCameraApplied boolean
---@field _isUltraEndLaserCameraApplied boolean
---@field _isUltraRayStart boolean
---@field _isWrestle2Active boolean
---@field _isWrestle2Interrupted boolean 本轮角力是否已因换端或异常结束而清理。
---@field _isWrestle2PunishLookAtActive boolean
---@field _lHandReflectParticle number
---@field _lightReflectSlomo number
---@field _lookAtIKMagic number
---@field _maxDelayCallCount number
---@field _maxRectifyIrritation number
---@field _minChaseStopDis number
---@field _multiParrySafeRadius number
---@field _multiQTESkills table
---@field _normalToOD function
---@field _odBreakEnterSkill number
---@field _odBreakExitSkill number
---@field _odBreakLoopSkill number
---@field _odBreakSkill number
---@field _odBreakStartToOdBreaking function
---@field _odMarkMagic number
---@field _odMarkRemoveMagic number
---@field _odToODBreakStart function
---@field _onFightSMStateChangedHandler function
---@field _pairedMissiles table
---@field _parryChainPreparedGroupId number|false
---@field _parryChainSkillTarget false|number
---@field _partBreakVulnerabilityParts table
---@field _partBrokenEffect table
---@field _partBrokenMess table
---@field _partBrokenPart table
---@field _partBrokenPartkBreakGauge table
---@field _partHideVersion table
---@field _partParalysis table
---@field _partRecoverEffectMagic table
---@field _partRecoverMagic table
---@field _partRecoverPerMagic table
---@field _powerfulSkills table
---@field _removeLookAtIKMagic number
---@field _rHandReflectParticle number
---@field _skillCdSyncInterval number
---@field _skillCdSyncTimer number
---@field _skillGroup table
---@field _skillInfos table
---@field _skillSeqLoopKeys table
---@field _skillTimer number
---@field _softFuryDeadRemoveMagics table
---@field _softFuryDropMissileId number
---@field _softFuryDropMissileLaunchId number
---@field _softFuryDropMissileOffset table
---@field _softFuryDropMissileRate table
---@field _softFuryDropMissileStartDelay number
---@field _softFuryDropMissileTimer number
---@field _softFuryMagics table
---@field _softFuryTime number
---@field _syncKeys table
---@field _syncVarConfig table
---@field _ultraBeginActionEndTime number
---@field _ultraBeginActionId number
---@field _ultraCameraModifyDelay number
---@field _ultraCameraRemoveMagics table
---@field _ultraDpsCheckHitEffectMinInterval number
---@field _ultraDpsCheckHitEffectTimer number
---@field _ultraDpsCheckProtectorMagic number
---@field _ultraEndActionId number
---@field _ultraEndCameraReLockPartId number
---@field _ultraEndCameraReLockTime number
---@field _ultraEndCameraUnlockTime number
---@field _ultraEndExplodeCameraMagic table
---@field _ultraEndExplodeCameraTime number
---@field _ultraEndLaserCameraMagic table
---@field _ultraEndLaserCameraTime number
---@field _ultraHitAngleConds table
---@field _ultraHitSkillSeqHeavy table
---@field _ultraHitSkillSeqLight table
---@field _ultraLoopActionEndTime number
---@field _ultraPoissonDiskHeight number
---@field _ultraPoissonDiskInterval number
---@field _ultraPoissonDiskPerCount number
---@field _ultraPoissonDiskPerInterval number
---@field _ultraPoissonDiskPerTimer number
---@field _ultraPoissonDiskPoints table|number[]
---@field _ultraPoissonDiskRadius number
---@field _ultraPoissonDiskTimer number
---@field _ultraPoissonDiskWidth number
---@field _ultraRayInterval number
---@field _ultraRayIntervalRange table
---@field _ultraRayIntervalTimer number
---@field _ultraRayLastNpcTime number
---@field _ultraRayMissileId number
---@field _ultraRayMissileLaunchId number
---@field _ultraRayPickPlayerPossibility number
---@field _ultraRayPosOffsetRange table
---@field _ultraRayRandomPosRange table
---@field _ultraRayStartTime number
---@field _ultraRayStopTime number
---@field _ultraRayTimer number
---@field _wrestle2EnterRequestIgnoreExitSkillId number
---@field _wrestle2EnterRequestPending boolean
---@field _wrestle2EnterRequestSerial number
---@field _wrestle2EnterRequestSkillId number
---@field _wrestle2EnterRequestTimeout number
---@field _wrestle2Id number
---@field _wrestle2NonTParryCount number
---@field _wrestle2RecoverPending boolean 是否等待玩法快照就绪后核对角力残留。
---@field _wrestle2SuccessFollowupRetryCount number
---@field _wrestle2SuccessFollowupScheduled boolean
---@field _wrestle2TargetReleased boolean
---@field _wrestle2TargetUUID false|number
---@field _wrestleCamSet false|string
---@field _wrestleCamDelayToken number
---@field _wrestleCamTarget false|number
---@field _wrestleSafeRadius number
---@field _wrestleShakeLooping boolean
---@field _wrestleShakeTarget false|number
---@field _wrestleShakeMagic false|number
---@field _wrestleSoundController boolean 是否已初始化战斗控制端逻辑。
---@field _wrestleSoundTerminated boolean
---@field _wrestleSoundActive boolean 本轮是否仍允许播放角力档位音效。
---@field _wrestleSoundInWindow boolean 是否处于Clash或Punish阶段。
---@field _wrestleSoundTier false|number
---@field _wrestleSoundPendingTier false|number
---@field _wrestleSoundSwitchTask false|number
---@field _wrestleSoundExitTask false|number
---@field _wrestleSoundExitMagic false|number
---@field _wrestleSoundRegisterTask false|number
---@field _wrestleSoundSwitchHandler false|fun(taskId: number)
---@field _wrestleSoundExitHandler false|fun(taskId: number)
---@field _wrestleSoundRegisterHandler false|fun(taskId: number)
---@field odBreakingToNormal function
---@field odBreakStartToNormal function
local XChar8005 = XDlcScriptManager.RegCharScript(8005, "XChar8005", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local EnterPerform = EWrestle2Stage.EnterPerform
local EnterDash = EWrestle2Stage.EnterDash
local Clash = EWrestle2Stage.Clash
local Punish = EWrestle2Stage.Punish
local EndPerform = EWrestle2Stage.EndPerform
local Npc = XVarDomain.Npc
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcActionStateChange = EWorldEvent.NpcActionStateChange
local NpcDamage = EWorldEvent.NpcDamage
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local NpcBrokenAfter = EWorldEvent.NpcBrokenAfter
local NpcEnterOverDrive = EWorldEvent.NpcEnterOverDrive
local NpcODBreakAfter = EWorldEvent.NpcODBreakAfter
local NpcODExitBreakAfter = EWorldEvent.NpcODExitBreakAfter
local NpcWrestleStart = EWorldEvent.NpcWrestleStart
local NpcWrestlePursuit = EWorldEvent.NpcWrestlePursuit
local NpcWrestleReversal = EWorldEvent.NpcWrestleReversal
local NpcMultiParryStart = EWorldEvent.NpcMultiParryStart
local NpcMultiParrySucceed = EWorldEvent.NpcMultiParrySucceed
local NpcMultiParryFail = EWorldEvent.NpcMultiParryFail
local NpcDodge = EWorldEvent.NpcDodge
local NpcDie = EWorldEvent.NpcDie
local MissileDead = EWorldEvent.MissileDead
local RelinkPartDamage = EWorldEvent.RelinkPartDamage
local RelinkPartStateChange = EWorldEvent.RelinkPartStateChange
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcBeforeTriggerCounter = EWorldEvent.NpcBeforeTriggerCounter
local NpcCounterSuccess = EWorldEvent.NpcCounterSuccess
local RelinkSetAIActivate = EFightLuaEvent.RelinkSetAIActivate
local RelinkAIBorn = EFightLuaEvent.RelinkAIBorn
local Wrestle2Start = EWorldEvent.Wrestle2Start
local Wrestle2StageChanged = EWorldEvent.Wrestle2StageChanged
local Wrestle2Result = EWorldEvent.Wrestle2Result
local Wrestle2BossEndPerformEnd = EWorldEvent.Wrestle2BossEndPerformEnd
local Wrestle2End = EWorldEvent.Wrestle2End
local Wrestle2CounterQte = EWorldEvent.Wrestle2CounterQte
local Wrestle2NonTParryStart = EWorldEvent.Wrestle2NonTParryStart
local Wrestle2NonTParryEnd = EWorldEvent.Wrestle2NonTParryEnd
local Wrestle2NonTParryCountChanged = EWorldEvent.Wrestle2NonTParryCountChanged
local Wrestle2CounterQteClick = EWorldEvent.Wrestle2CounterQteClick
local Wrestle2ActiveQte = EWorldEvent.Wrestle2ActiveQte
local Wrestle2ProgressEvent = EWorldEvent.Wrestle2ProgressEvent
local EnterFullChainHyperCompute = EWorldEvent.EnterFullChainHyperCompute
local FullChainHyperComputeEnd = EWorldEvent.FullChainHyperComputeEnd
local insert = table.insert
local unpack = table.unpack
local remove = table.remove
local huge = math.huge
local Death = ENpcAction.Death
local Revive = ENpcAction.Revive
local Dying = ENpcAction.Dying
local Idle = ENpcAction.Idle
local Skill = ENpcAction.Skill
local max = math.max
local sqrt = math.sqrt
local abs = math.abs
local Break = ENpcBreakStateCondition.Break
local rad = math.rad
local sin = math.sin
local cos = math.cos
local All = ELuaEventTarget.All
local RelinkCounterSuccess = EFightLuaEvent.RelinkCounterSuccess
local Debug = XLog.Debug
local Warning = XLog.Warning
local Success = EWrestle2Result.Success
local Fail = EWrestle2Result.Fail
local deg = math.deg
local acos = math.acos
local OverDrive = ENpcAttrib.OverDrive
local pairs = pairs
local ipairs = ipairs
local select = select
local type = type
local rawget = rawget
local IsDebug = XMain.IsDebug
local EnterLevel = EWorldEvent.EnterLevel
local LeaveLevel = EWorldEvent.LeaveLevel
local MasterControllerChanged = EWorldEvent.MasterControllerChanged
local LevelDestroyNpc = EWorldEvent.LevelDestroyNpc
local IsClient = XMain.IsClient

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local REMOVE_FURY_SLOW_MAGICS = { 8005326, 8005327 }
local REMOVE_FURY_MARK_MAGICS = { 1000498 }
local FURY_PROTECTED_ACTIONS = { 8005300, 8005301, 8005518, 8055519 }
local OD_PROTECTED_ACTIONS = { 8005298, 8005299, 8005300, 8005301, 8005505, 8005518, 8005519 }
local DPS_PROTECTED_ACTIONS = { 8005298, 8005299 }
local HEALTH_PROTECTED_ACTIONS = { 8005298, 8005299, 8005300 }
local PARRY_CHAIN_IRRITATION_SKILLS = { 8005036 }
local PARRY_CHAIN_COOLDOWN_SKILLS = { 8005534, 8005530, 8005531, 8005532 }
local PARRY_CHAIN_STAGE_COUNT = 3
local WRESTLE_TARGET_UNLOCK_MAGICS = { 8005466 }
local FURY_MARK_MAGICS = { 1000497 }
local WRESTLE_DASH_TARGET_MAGICS = { 8005460, 8005461 }
local WRESTLE_END_TARGET_MAGICS = { 8005467 }
local WRESTLE_START_MAGICS = { 8005959, 8005915 }
local WRESTLE_END_MAGICS = { 8005916 }
local PARRY_SUCCESS_MAGICS = { 8005555 }
local PART_HEAD_SKILLS = { 8005403, 8005458, 8005318 }
local PART_TAIL_SKILLS = { 8005308, 8005490, 8005459 }
local WRESTLE_STOP_MAGICS = { 8005967 }
local PART_EVENT_SKILLS = { 8005212, 8005213, 8005214, 8005215, 8005216, 8005217, 8005218, 8005219, 8005220 }
local NORMAL_BREAK_SKILLS = { 8005043, 8005044, 8005045, 8005046, 8005047, 8005048, 8005051, 8005051 }
local OD_BREAK_SKILLS = { 8005302, 8005201, 8005401 }
XChar8005.EInterpMode = {
    Linear = 0,
    EaseOutCubic = 1,
}
XChar8005.EFightState = {
    Inactive = 0,
    Normal = 1,
    OD = 2,
    ODBreakStart = 3,
    ODBreaking = 4,
}
XChar8005.ESyncVarType = {
    Boolean = 0,
    Integer = 1,
}
-- 按角力阶段挂对应镜头组，组间切换=摘旧组挂新组；仅T位本端可见（buff挂T位+生效类型3）
-- 每组三条：新设置相机广角 / 新修改摄像机偏移 / 新修改摄像机旋转
local WRESTLE_CAM_SETS = {
    Enter = { 8006310, 8006311, 8006312 }, -- 入场（EnterPerform）
    Dash = { 8006300, 8006301, 8006302 }, -- 冲刺（EnterDash）
    Clash = { 8006330, 8006331, 8006332 }, -- 僵持（Clash；惩罚播完切回僵持阶段时恢复本组）
    Punish = { 8006340, 8006341, 8006342 }, -- 惩罚（Punish，怪物惩罚叠加动画+角色惩罚技能期间）
    Exit = { 8006320, 8006321, 8006322 }, -- 退出收尾（EndPerform）
}
-- 僵持镜头组延迟触发秒数：仅首次进僵持（冲刺→僵持）延迟；惩罚结束回僵持立即切回；断线重连/换主控快照不恢复镜头。
local WRESTLE_CAM_CLASH_DELAY = 1
local WRESTLE_TARGET_SYNC_KEY = 8005036
local WRESTLE_ACTIVE_SYNC_KEY = 8005037
local WRESTLE_ROLE_EFFECT_KINDS = { 8006115, 8005980, 8006120, 8006127 }
local WRESTLE_BOSS_EFFECT_KINDS = { 8006117, 8006119, 8006122, 8006123, 8006125 }
-- 震屏为一次性magic（ShakeCamera类自带"目标本地玩家"过滤=仅T位本端生效），不需buff挂载
-- 8006353保留正常收尾震屏；异常恢复使用同Kind的零强度、零时长震屏清理。
local WRESTLE_SHAKE_ENTER_MAGIC = 8006350
-- enter接触瞬间强震（一次性）
local WRESTLE_SHAKE_DASH_MAGIC = 8006351
-- dash瞬间强震（一次性）
local WRESTLE_SHAKE_LOOP_MAGIC = 8006352
-- 持续角力长震（一次性长duration，kind独立）
local WRESTLE_SHAKE_LOOP_STOP_MAGIC = 8006353
local WRESTLE_SHAKE_PUNISH_MAGIC = 8006354
-- 惩罚阶段持续震（须与8006352同Kind：进惩罚直接替换僵持长震，回僵持再替换回来，收尾/异常清理复用8006353）
-- 按角色优势从弱到强排列；音效Cue和全端标记仍读取Magic配置，不在Lua写死Cue。
local WRESTLE_SOUND_ENTER_MAGICS = { 8006145, 8006144, 8006143 }
local WRESTLE_SOUND_EXIT_MAGICS = { 8006148, 8006147, 8006146 }
local WRESTLE_SOUND_STABLE_TIME = 300
local WRESTLE_SOUND_EXIT_DELAY = 200
local WRESTLE_SOUND_SUCCESS_DELAY = 500
local WRESTLE_SOUND_EVENTS = { Wrestle2Start, Wrestle2StageChanged, Wrestle2ProgressEvent, Wrestle2Result, Wrestle2End, NpcDie, LevelDestroyNpc, LeaveLevel, EnterLevel, MasterControllerChanged }

local MATCH_TAGS_1 = { EGameplayTag.Magic_RelinkDamage_HitType_MultiSupQte }
local MATCH_TAGS_2 = { EGameplayTag.Magic_RelinkDamage_HitType_MultiEndQte }
local MATCH_TAGS_3 = { EGameplayTag.Magic_RelinkDamage_HitType_Ultra }
local MATCH_TAGS_4 = { EGameplayTag.Magic_RelinkDamage_HitType_Break }
local MATCH_TAGS_5 = {
    EGameplayTag.Missile_Parry_Counter_Heavy,
    EGameplayTag.Missile_Parry_Counter_Block_Precise,
}
local MATCH_TAGS_6 = {
    EGameplayTag.Missile_Parry_Counter_Light,
    EGameplayTag.Missile_Parry_Counter_Block_Normal,
}
local MATCH_TAGS_7 = {
    EGameplayTag.Missile_Parry_Counter_Block_Normal,
}
local MATCH_TAGS_8 = { EGameplayTag.Missile_Parry_Trigger_MultiInteract }
local MATCH_TAGS_9 = { EGameplayTag.Missile_Parry_Trigger_Sustain }
local MATCH_TAGS_10 = { EGameplayTag.Missile_Parry_Trigger_Interrupt }

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
local _validIrritationSkills = {}
local _validSkillEleKeys = {}
local _rotRecEleKeys = {}
local _posRecEleKeys = {}
local _highPrioritySkillEleKeys = {}
local _resilienceProtectedActions = { 8005298, 8005299, 8005300, 8005301, 8005505, 8005518, 8005519 }
local _abortProtectedActions = { 8005298, 8005299, 8005300, 8005301, 8005505, 8005518, 8005519 }
local _comboBackJumpPosition = { x = 0, y = 0, z = 0 }
---@type fun(stage: number): string|nil
local WrestleCamSetFromStage

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XChar8005:Ctor(proxy)
    Base.Ctor(self, proxy)
    self._isDpsMechanismBarOpen = false
    self._isWrestleMechanismBarOpen = false
    self._wrestleSoundController = false
    self._wrestleSoundTerminated = false
    self._wrestleSoundActive = false
    self._wrestleSoundInWindow = false
    self._wrestleSoundTier = false
    self._wrestleSoundPendingTier = false
    self._wrestleSoundSwitchTask = false
    self._wrestleSoundExitTask = false
    self._wrestleSoundExitMagic = false
    self._wrestleSoundRegisterTask = false
    if XMain.IsClient then
        -- 镜像端不执行ScriptInit，但T位重连和换主控时也必须由白龙自己清理本端表现。
        -- 实例闭包仅创建一次；公共客户端定时器不依赖主控端Update或代理延迟任务。
        self._wrestleSoundSwitchHandler = function(taskId)
            if taskId ~= self._wrestleSoundSwitchTask or self._wrestleSoundTerminated then
                return
            end
            self._wrestleSoundSwitchTask = false
            if self._wrestleSoundActive and self._wrestleSoundInWindow and self._wrestleSoundPendingTier then
                self:ApplyWrestleTierSound(self._wrestleSoundPendingTier)
            end
        end
        self._wrestleSoundExitHandler = function(taskId)
            if taskId ~= self._wrestleSoundExitTask or self._wrestleSoundTerminated then
                return
            end
            self._wrestleSoundExitTask = false
            local magicId = self._wrestleSoundExitMagic
            self._wrestleSoundExitMagic = false
            self:PlayWrestleSoundMagic(magicId)
        end
        self._wrestleSoundRegisterHandler = function(taskId)
            if taskId ~= self._wrestleSoundRegisterTask or self._wrestleSoundTerminated then
                return
            end
            self._wrestleSoundRegisterTask = false
            if not self._wrestleSoundController then
                self:RegisterWrestleSoundEvents()
            end
        end
        self:RegisterWrestleSoundEvents()
    end
end

---@param isGainControl boolean
---@return nil
function XChar8005:ScriptInit(isGainControl)
    self._wrestleSoundController = true
    if XMain.IsClient and self._wrestleSoundRegisterTask then
        CS.XScheduleManager.UnSchedule(self._wrestleSoundRegisterTask)
        self._wrestleSoundRegisterTask = false
    end
    if IsClient then
        self:RegisterWrestleSoundEvents()
    end
    if isGainControl then
        self:ClearWrestleTierSound()
    end
    --- 非T位弹刀成功需求与机制豆数（1~3）；子类在Base.ScriptInit前覆盖。
    self._wrestle2NonTParryCount = self._wrestle2NonTParryCount or 3
    Base.ScriptInit(self, isGainControl)
    self._bb = XFastBlackboard.New(self._proxy, self._uuid, "光煌龙", Npc, true)

    --[角力镜头] 纯本端表现状态；换主控时保留已有跟踪，避免遗失镜头和持续震屏的清理目标。
    if not isGainControl then
        self._wrestleCamSet = false
        self._wrestleCamTarget = false
        self._wrestleShakeLooping = false
        self._wrestleShakeTarget = false
        self._wrestleShakeMagic = false
    end

    -- !! syncKeys与syncVarLocalVals必须最早被初始化
    --- 参与网络变量同步的变量键值
    self._syncKeys = {
        isAiActivated = 8005001,
        IsInQTEInteract = 8005002,
        battleLoopIdx = 8005003,
        curSeqIdx = 8005004,
        nextSeqIdx = 8005005,
        curSkillId = 8005006,
        curComboId = 8005007,
        fightStateId = 8005008,
        isFury = 8005009,
        curActionId = 8005010,
        parryChainSuccessCount = 8005011,
        parryChainFailCount = 8005012,
        parryChainCurrentSkillSuccess = 8005013,
        parryChainActive = 8005014,
        parryChainPunishState = 8005015, -- 0：无惩罚，1：等待释放，2：惩罚动作中
        normalLoopParryChainTriggered = 8005017,
        forceParryChainBeforeOD = 8005018,
        parryChainTarget43 = 8005020,
        parryChainTarget40 = 8005021,
        parryChainTarget41 = 8005022,
        parryChainTarget42 = 8005023,
        forcedParryChainResumeCurSeqIdx = 8005024,
        forcedParryChainResumeNextSeqIdx = 8005025,
        wrestle2ClashMissileUUID = 8005027,
        parryChainCompletedActionId = 8005028,
        wrestle2PunishPending = 8005029,
        wrestle2PunishMissileUUID = 8005030,
        wrestle2SuccessExitPending = 8005031,
        wrestle2SuccessActionFinished = 8005032,
        wrestle2SuccessFollowupPlaying = 8005033,
        part8001006NpcUUID = 8005034,
        part8001006NpcDestroyTime = 8005035,
        wrestle2TargetUUID = WRESTLE_TARGET_SYNC_KEY,
        wrestle2Active = WRESTLE_ACTIVE_SYNC_KEY,
    }

    self._syncVarConfig = {
        [8005001] = { XFastBlackboard.ESyncVarType.Boolean, true },
        [8005002] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005003] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005004] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005005] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005006] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005007] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005008] = { XFastBlackboard.ESyncVarType.Integer, XChar8005.EFightState.Inactive },
        [8005009] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005010] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005011] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005012] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005013] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005014] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005015] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005017] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005018] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005020] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005021] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005022] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005023] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005024] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005025] = { XFastBlackboard.ESyncVarType.Integer, 1 },
        [8005027] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005028] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005029] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005030] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005031] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005032] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005033] = { XFastBlackboard.ESyncVarType.Boolean, false },
        [8005034] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [8005035] = { XFastBlackboard.ESyncVarType.Float, 0 },
        [WRESTLE_TARGET_SYNC_KEY] = { XFastBlackboard.ESyncVarType.Integer, 0 },
        [WRESTLE_ACTIVE_SYNC_KEY] = { XFastBlackboard.ESyncVarType.Boolean, false },
    }

    self._partParalysis = {
        [8001001] = 8006012,
        [8001002] = 8006013,
        [8001003] = 8006014,
        [8001004] = 8006015,
        [8001006] = 8006016,
    }

    self._partBrokenPart = {
        [8001001] = 8006004,
        [8001002] = 8006004,
        [8001003] = 8006005,
        [8001004] = 8006006,
        [8001006] = 8006007,
    }

    self._partBrokenPartkBreakGauge = {
        [8001001] = 8006023,
        [8001003] = 8006024,
        [8001004] = 8006025,
        [8001006] = 8006026,
    }

    -- 易伤只统计头、双爪和尾部的当前破坏状态，不累计历史破坏次数。
    self._partBreakVulnerabilityParts = {
        [8001001] = true,
        [8001003] = true,
        [8001004] = true,
        [8001006] = true,
    }

    -- ODBreak结束起身时，用对应Magic恢复已破坏部位；MagicId由配置补充
    self._partRecoverMagic = {
        [8001001] = 8006018,
        [8001003] = 8006019,
        [8001004] = 8006020,
    }

    -- ODBreak结束起身时,取消部位遮罩
    self._partRecoverPerMagic = {
        [8001001] = 8006008,
        [8001003] = 8006009,
        [8001004] = 8006010,
    }

    -- ODBreak结束起身时，用对应Magic恢复已破坏部位特效；
    self._partRecoverEffectMagic = {
        [8001001] = 8006039,
        [8001003] = 8006040,
        [8001004] = 8006041,
    }

    self._partBrokenMess = {
        [8001001] = 8005230,
        [8001003] = 8005231,
        [8001004] = 8005232,
        [8001006] = 8005233,
    }

    self._partBrokenEffect = {
        [8001001] = 8006034,
        [8001003] = 8006035,
        [8001004] = 8006036,
        [8001006] = 8006037,
    }

    self._pairedMissiles = self._pairedMissiles or {}
    for key in pairs(self._pairedMissiles) do
        self._pairedMissiles[key] = nil
    end
    self._isFullChainHyperComputeActive = false

    for keyName, key in pairs(self._syncKeys) do
        self._bb:InitBBSyncVar(key, self._syncVarConfig[key][1], self._syncVarConfig[key][2])
    end

    self:InitAggroSystem()
    self:InitChasingSystem()
    self:InitCoreCombatSystem()
    self:InitDelayCallSystem()
    self:InitAudioSystem()

    -- 换主控保底内容
    --- 换主控流程是否处理完成
    self._isGainControlFullyHandled = true
    --- 换主控后需要立即释放的技能
    self._gainControlActionToCast = false
    --- 换主控后技能释放的目标位置
    self._gainControlActionPos = false
    --- 换主控后释放的Action是否要等待仇恨目标更新完成再释放
    self._gainControlActionWaitSkillTarget = false
    --- 是否采用标注技能释放途径（标准释放途径会触发冷却，并触发连招系统）
    self._gainControlUseRegularSkill = false

    -- 状态机
    self:InitFightStateMachine()

    if isGainControl then
        local stateId = self._bb:GetSyncVarLocal(self._syncKeys.fightStateId)
        self._fightSM:SyncState(stateId)

        -- 同步技能轴
        local battleLoopIdx = self._bb:GetSyncVarLocal(self._syncKeys.battleLoopIdx)
        if stateId == XChar8005.EFightState.Normal then
            if self._bb:GetSyncVarLocal(self._syncKeys.forceParryChainBeforeOD) then
                self._curSkillSeq = self._forcedParryChainSeq
            else
                self._curSkillSeq = self._intendSkillSeqs[battleLoopIdx][1]
            end
        end
        if stateId == XChar8005.EFightState.OD then
            self._curSkillSeq = self._intendSkillSeqs[battleLoopIdx][2]
        end

        -- 处理动作流程恢复
        self:GainControlActionRecoverHandler()

        -- 如果未激活，则立即激活
        if self._fightSM:GetCurStateId() == XChar8005.EFightState.Inactive then
            self._fightSM:ChangeState(XChar8005.EFightState.Normal)
        end
        -- 继续运行状态机
        self._fightSM:Enable()
    else
        -- 开始运行AI
        self._fightSM:Activate()
        self._fightSM:ChangeState(XChar8005.EFightState.Normal)
    end

    -- 初始化和换主控后，按已同步的部位状态校准易伤档位。
    self:RefreshPartBreakVulnerability()
    -- 换主控后沿用原销毁期限，已到期的断尾立即清理。
    self:UpdatePartBrokenNpc()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number
---@param isPlayer boolean
---@param isMasterPlayer boolean
---@param levelId number
---@return nil
function XChar8005:OnEnterLevel(npcUUID, isPlayer, isMasterPlayer, levelId)
    Base.OnEnterLevel(self, npcUUID, isPlayer, isMasterPlayer, levelId)
    if XMain.IsClient and npcUUID == self._proxy:GetLocalPlayerNpcId() and self._proxy:Wrestle2GetFlowType() ~= 1 then
        self:ClearWrestle2RoleEffects(npcUUID, true)
        self:ClearWrestle2BossEffects(true)
    end
end

---@param levelId number
---@return nil
function XChar8005:OnMasterControllerChanged(levelId)
    Base.OnMasterControllerChanged(self, levelId)
    if XMain.IsClient then
        self:ClearWrestle2RoleEffects(self._proxy:GetLocalPlayerNpcId(), true)
        self:ClearWrestle2BossEffects(true)
    end
end

---@param missileUuid number
---@return nil
function XChar8005:OnMissileDeadEvent(missileUuid)
    Base.OnMissileDeadEvent(self, missileUuid)

    if missileUuid == self._bb:GetSyncVarLocal(self._syncKeys.wrestle2ClashMissileUUID) then
        self._bb:SetSyncVar(self._syncKeys.wrestle2ClashMissileUUID, 0)
    end
    if missileUuid == self._bb:GetSyncVarLocal(self._syncKeys.wrestle2PunishMissileUUID) then
        self._bb:SetSyncVar(self._syncKeys.wrestle2PunishMissileUUID, 0)
    end

    local otherUuid = self._pairedMissiles[missileUuid]
    if not otherUuid then
        return
    end

    -- 必须先解除映射，防止销毁另一颗时递归
    self._pairedMissiles[missileUuid] = nil
    self._pairedMissiles[otherUuid] = nil
    self._proxy:DestroyMissileByUUID(otherUuid)
end

---@param isResume boolean
---@return nil
function XChar8005:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    self._isFullChainHyperComputeActive = true
end

---@return nil
function XChar8005:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)
    self._isFullChainHyperComputeActive = false
end

---@param attackerUUID number
---@param targetNpcUUID number
---@param partId number
---@param value number
---@return nil
function XChar8005:OnRelinkPartDamage(attackerUUID, targetNpcUUID, partId, value) end

---@param attackerUUID number
---@param targetNpcUUID number
---@param partId number
---@param oldState number
---@param newState number
---@param isLocal boolean
---@return nil
function XChar8005:OnRelinkPartStateChange(attackerUUID, targetNpcUUID, partId, oldState, newState, isLocal)
    if targetNpcUUID ~= self._uuid then
        return
    end
    if not isLocal then
        return
    end
    if self._partBreakVulnerabilityParts[partId] then
        self:RefreshPartBreakVulnerability()
    end
    -- 只处理进入破坏态，避免恢复Magic触发状态变化时再次播放破坏表现
    if newState ~= 2 then
        return
    end

    local paralysisMagic = self._partParalysis[partId]
    local brokenMagic = self._partBrokenPart[partId]
    local brokenEffect = self._partBrokenEffect[partId]
    if paralysisMagic == nil or brokenMagic == nil then
        return
    end

    local state = self._fightSM:GetCurStateId()
    if state == XChar8005.EFightState.Normal or state == XChar8005.EFightState.OD or state == XChar8005.EFightState.ODBreaking then
        -- 部位破坏发生0.1秒后再对自身和攻击者进行弱顿帧。
        self:ApplyPartBreakSlomo(attackerUUID, self._lightReflectSlomo)
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, brokenEffect, 1, 0, 0)
    self._partHideVersion = self._partHideVersion or {}
    local version = (self._partHideVersion[partId] or 0) + 1
    self._partHideVersion[partId] = version
    self._proxy:AddTimerTask(0.1, function()
        if not self._proxy:CheckNpc(self._uuid) then
            return
        end
        -- 只允许本轮破坏的回调执行，恢复或再次破坏后旧回调失效。
        if self._partHideVersion[partId] ~= version then
            return
        end
        -- 部位已恢复时，不再添加隐藏Buff。
        if self._proxy:GetPartAttribValue(self._uuid, partId, 4) ~= 2 then
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, brokenMagic, 1, 0, 0)
    end)
    self._proxy:AddTimerTask(0.2, function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006001, 1, 0, 0)
    end)
    self._proxy:AddTimerTask(0.1, function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._partBrokenPartkBreakGauge[partId], 1, 0, 0)
    end)
    self._proxy:SendUIEvent(partId, 3, attackerUUID)
    -- 8001006部位破坏0.15秒后，在当时的部位位置生成8013，并继承白龙当前朝向。
    if partId == 8001006 then
        local camp = self._proxy:GetNpcCamp(attackerUUID)
        self._proxy:AddTimerTask(0.1, function()
            if not self._proxy:CheckNpc(self._uuid) then
                return
            end

            local positionX, positionY, positionZ = self._proxy:GetNpcPartBonePositionOptimise(self._uuid, partId)
            local rotationX, rotationY, rotationZ = self._proxy:GetNpcRotationOptimise(self._uuid)
            local npcUUID = self._proxy:GenerateNpcOptimise(8013, camp, positionX, positionY, positionZ, rotationX, rotationY, rotationZ)
            if npcUUID == nil or npcUUID == 0 then
                return
            end

            -- 先同步期限再发布UUID；沿用DelayCall的战斗时间口径，不受白龙自身顿帧影响。
            self._bb:SetSyncVar(self._syncKeys.part8001006NpcDestroyTime, self._proxy:GetFightTime() + 5)
            self._bb:SetSyncVar(self._syncKeys.part8001006NpcUUID, npcUUID)
            self._proxy:ApplyMagic(self._uuid, npcUUID, 8006030, 1, 0, 0)
        end)
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005235, 1)
    else
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005234, 1)
    end

    if not self:CanPlayPartBreakAction() then
        return
    end
    if paralysisMagic == 8006014 or paralysisMagic == 8006015 then
        self._proxy:AddTimerTask(1.5, function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006141, 1, 0, 0)
    end)
    end

    if paralysisMagic == 8006012 then
        self._proxy:AddTimerTask(1.5, function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006141, 1, 0, 0)
    end)
    end

    if paralysisMagic == 8006016 then
        self._proxy:AddTimerTask(0.25, function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006140, 1, 0, 0)
    end)
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, paralysisMagic, 1, 0, 0) --释放动作magic
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
---@return nil
function XChar8005:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    -- 设立技能目标
    if targetId ~= nil and targetId ~= 0 then
        self._curActionTarget = targetId
    end
    -- 同步当前技能Id
    self._bb:SetSyncVar(self._syncKeys.curActionId, skillId)
    -- 刷新技能计时器
    self._skillTimer = 0

    -- 43号组的8005534是弹刀链起手演出；从这里标记本轮已触发并重置整条链的数据。
    -- 8005534自身没有弹刀判定，真正的三段判定仍是8005530/8005531/8005532。
    if skillId == 8005534 then
        self._bb:SetSyncVar(self._syncKeys.normalLoopParryChainTriggered, true)
        self:ResetParryChain()
    end
    local parryChainTargetId = targetId
    if (parryChainTargetId == nil or parryChainTargetId == 0) and (skillId == 8005534 or self:IsParryChainSkill(skillId)) then
        parryChainTargetId = self:GetSkillTarget()
    end
    self:RecordParryChainTarget(skillId, parryChainTargetId)
    if self:IsParryChainSkill(skillId) then
        self._bb:SetSyncVar(self._syncKeys.parryChainCurrentSkillSuccess, false)
        self._bb:SetSyncVar(self._syncKeys.parryChainCompletedActionId, 0)
    end

    -- OD吼锁韧性
    if skillId == 8005011 then
        self:LockGameplayState(false, true, true, true, false, false)
    end

    -- DPS检测开始
    if skillId == self._ultraBeginActionId then
        self:ApplyMagicsToAllPlayers(WRESTLE_TARGET_UNLOCK_MAGICS, 1) -- 临时镜头
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005961, 1, 0, 0) -- 开护盾部位
        self:LockGameplayState(true, true, true, true, true, false)
        -- DPS检测语音
        self:ApplyMagicsToAllPlayers({ self._cvMagics.DPSCheckStart }, 1)
    end

    -- DPS检测失败终结技
    if skillId == self._ultraEndActionId then
        self._isUltraEndCameraUnlocked = false
        self._isUltraEndCameraReLocked = false
        self._isUltraEndLaserCameraApplied = false
        self._isUltraEndExplodeCameraApplied = false

        -- 大招激光激活
        self._ultraRayTimer = 0
        self._isUltraRayStart = true
        self._ultraRayLastNpcTime = self._proxy:GetNpcTime(self._uuid)

        -- 狂爆技标记
        self:ApplyMagicsToSelf(FURY_MARK_MAGICS, 1)
    end

    -- 召唤浮游炮镜头
    if skillId == 8005041 then
        self:ApplyMagicsToAllPlayers(WRESTLE_DASH_TARGET_MAGICS, 1)
    end

    -- 全场喷火
    if skillId == 8005518 then
        self:LockGameplayState(true, true, true, true, false, false)

        -- 狂爆技标记
        self:ApplyMagicsToSelf(FURY_MARK_MAGICS, 1)
    end

    -- 软狂暴吼免疫打断
    if skillId == 8005013 then
        self:LockGameplayState(false, true, true, true, false, false)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000512, 1, 0, 0)
    end

    -- 入场动画
    if skillId == 8005315 then
        -- 入场语音
        self:ApplyMagicsToAllPlayers({ self._cvMagics.EnterScene }, 1)
    end

    -- 角力联弹触发攻击 锁状态
    if skillId == 8005505 then
        self:LockGameplayState(true, true, true, true, false, false)
    end

    -- 弹刀类技能触发预警事件，主要用于CV响应
    if self:Contain(self._counterSkills, skillId) then
        if targetId ~= nil and targetId ~= 0 then
            self._proxy:ApplyMagic(self._uuid, targetId, self._cvEventMagics.CastCounterSkill, 1, 0, 0)
        end
    end

    -- 常规高强类技能触发预警事件，主要用于CV响应
    if self:Contain(self._powerfulSkills, skillId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._cvEventMagics.CastHighDmgSkill, 1, 0, 0)
    end

    -- 角力联弹技能触发预警事件，主要用于CV响应
    if self:Contain(self._multiQTESkills, skillId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._cvEventMagics.CastMultiQTESkill, 1, 0, 0)
    end
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
---@return nil
function XChar8005:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if launcherId ~= self._uuid then
        return
    end

    -- 所有技能后确保移除头部IK
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._removeLookAtIKMagic, 1, 0, 0)
    -- 清除技能目标
    self._curActionTarget = false
    -- 清除当前ActionId
    self._bb:SetSyncVar(self._syncKeys.curActionId, 0)
    -- 重置技能计时器
    self._skillTimer = 0

    -- 普通动作退出作为兜底；只有8005528正常播完且仍待衔接时才记录完成。
    if skillId == 8005528 and not isAbort and self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessExitPending) then
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, true)
        self:TryCastWrestle2SuccessExitAction()
    end

    -- 角力成功后续动作退出时清除播放标记，并兜底恢复AI。
    if skillId == 8005539 and self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessFollowupPlaying) then
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessFollowupPlaying, false)
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
    end

    -- 三段弹刀链：打断后继续剩余段；正常结束未成功才累计失败。
    if self:IsParryChainSkill(skillId) then
        self:FinishParryChainSkill(skillId, isAbort)
    end

    -- 单次弹刀失败惩罚结束（含被打断），恢复后续技能轮和OD结算。
    if skillId == 8005538 and self._bb:GetSyncVarLocal(self._syncKeys.parryChainPunishState) == 2 then
        self._bb:SetSyncVar(self._syncKeys.parryChainPunishState, 0)
        self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
        self._bb:SetSyncVar(self._syncKeys.parryChainCurrentSkillSuccess, false)
    end

    -- OD吼解锁韧性
    if skillId == 8005011 then
        self:UnlockGameplayState(false, true, true, true, false, false)
    end

    -- DPS检测锁OD锁削韧
    if skillId == self._ultraEndActionId then
        self:UnlockGameplayState(true, true, true, true, true, false)
        -- 移除所有镜头
        self:ApplyMagicsToAllPlayers(self._ultraCameraRemoveMagics, 1)
        -- 移除狂爆技标记
        self:ApplyMagicsToSelf(REMOVE_FURY_MARK_MAGICS, 1)
    end

    -- 全场喷火结束
    if skillId == 8005301 then
        self:UnlockGameplayState(true, true, true, true, false, false)
        -- 移除狂爆技标记
        self:ApplyMagicsToSelf(REMOVE_FURY_MARK_MAGICS, 1)
    end

    -- Break开始 -> Break循环 触发器
    if skillId == 8005331 then
        self._fightSM:SetTrigger(self._fightSMTriggers.enterBreaking)
    end

    -- 软狂暴吼取消免疫打断
    if skillId == 8005013 then
        self:UnlockGameplayState(false, true, true, true, false, false)
    end

    -- 角力联弹触发攻击 解锁状态
    if skillId == 8005505 then
        self:UnlockGameplayState(true, true, true, true, false, false)
    end
end

--- 动作状态切换完成后同帧衔接，避免退出回调重入覆盖和计时器造成一帧空档。
---@param npcUUID number
---@param prevState number
---@param nextState number
---@return nil
function XChar8005:OnNpcActionStateChange(npcUUID, prevState, nextState)
    Base.OnNpcActionStateChange(self, npcUUID, prevState, nextState)
    if npcUUID ~= self._uuid or prevState ~= Skill or nextState ~= Idle then
        return
    end
    self:TryCastWrestle2SuccessExitAction(true)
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
---@param skillId number
---@param magicTags number
---@return nil
function XChar8005:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillId, magicTags)
    if targetId ~= self._uuid then
        return
    end
    -- DPS期间受击逻辑
    if self._proxy:CheckBuffByKind(self._uuid, 8005070) then
        -- 受击特效
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005112, 8005105, 0)

        -- 检测护盾值
        if self._proxy:GetNpcProtector(self._uuid) <= 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005082, 1, 0, 0)
            self:ApplyMagicsToAllPlayers(WRESTLE_END_TARGET_MAGICS, 1) -- 移除临时镜头
        end
    end

    -- ODBreak已经触发或正在进行时，不再响应伤害Magic携带的普通受击动作。
    -- 否则Magic_RelinkDamage_HitType_Break会调用CastBreakSkill，覆盖ODBreak进入动作8005331。
    local state = self._fightSM:GetCurStateId()
    if self._isODBreakPending or state == XChar8005.EFightState.ODBreakStart or state == XChar8005.EFightState.ODBreaking then
        return
    end

    -- 不可打断状态
    if self._proxy:CheckBuffByKind(self._uuid, self._immuUltraAbortMagicId) then
        return
    end

    -- 特殊受击(Fullchain终结Hit, 只会向后击退)
    if magicId == 12000108 or magicId == 12000112 or magicId == 12000113 then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 8005311)
        return
    end
    -- 特殊受击
    if GameplayTag.CSMatchAnyTag(magicTags, MATCH_TAGS_1) then
        self:CastUltraHitBySrcPos(launcherId, false)
        return
    end
    if GameplayTag.CSMatchAnyTag(magicTags, MATCH_TAGS_2) then
        self:CastUltraHitBySrcPos(launcherId, true)
        return
    end
    if GameplayTag.CSMatchAnyTag(magicTags, MATCH_TAGS_3) then
        self:CastUltraHitBySrcPos(launcherId, false)
        return
    end
    if GameplayTag.CSMatchAnyTag(magicTags, MATCH_TAGS_4) then
        self:CastBreakSkill(true)
        return
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8005:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end

    if buffId == 1052306 then
        self._proxy:ApplyMagic(self._uuid, casterNpcUUID, 1052255, 1, 0, 0)
    end
    if buffId == 1052307 then
        self._proxy:ApplyMagic(self._uuid, casterNpcUUID, 1052256, 1, 0, 0)
    end

    if buffId == 8006101 then
        self:LaunchBigHuoQiu(8005126)
    end

    if buffId == 8006102 then
        self:LaunchBigHuoQiu(8005127)
    end

    if buffId == 8006131 then
        if self._enableSoftFury and self._bb:GetSyncVarLocal(self._syncKeys.isFury) then
            self._proxy:SetBossMechanismPoints(self._uuid, false, 0)
        else
            self._proxy:SetBossMechanismPoints(self._uuid, true, self._wrestle2NonTParryCount)
        end
    end

    -- 角力停止逻辑
    if buffId == 1000454 then
        -- 停止角力
    end

    -- 重置韧性
    if buffId == 8005040 then
        self._proxy:SetNpcBreakGaugeOptimise(self._uuid, 2000, Break)
    end

    -- 破韧
    if buffId == self._breakMagicId then
        self._isBreaking = true
    end

    -- DPS实际测试开始
    if buffId == 8005070 then
        -- 加护盾值给自己
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._ultraDpsCheckProtectorMagic, 1, 0, 0)
        -- 时间条
        self._isDpsMechanismBarOpen = true
        self._proxy:ShowMechanismBar(3, 30, 0, 0, self._uuid, 0, true, true)
    end

    -- 看向目标
    if buffId == self._lookAtIKMagic then
        local curTarget = self:GetSkillTarget()
        if curTarget ~= nil then
            self._proxy:EnableNpcLookAt(self._uuid, curTarget, "HitCase")
        end
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8005:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end

    -- 决定DPS检测是否通过
    if buffId == 8005070 then
        if self._proxy:GetNpcProtector(self._uuid) <= 0 then
            -- 优先打断动作防止卡状态
            self._proxy:AbortAction(self._uuid, true)
            -- 移除所有子弹
            self._proxy:DestroyAllMissileDependOnLauncher(self._uuid)
            -- 解锁状态
            self:UnlockGameplayState(true, true, true, true, true, false)
            -- 扣除OD值, DPS检测成功通知
            self:ApplyMagicsToSelf(WRESTLE_START_MAGICS, 1)
            -- 强制关闭机制条
            self._isDpsMechanismBarOpen = false
            self._proxy:HideMechanismBar(3)
            -- 成功语音
            self:ApplyMagicsToAllPlayers({ self._cvMagics.DPSCheckSuccess }, 1)
        else
            self._proxy:AbortAction(self._uuid, true)
            -- 移除所有子弹
            self._proxy:DestroyAllMissileDependOnLauncher(self._uuid)
            self._proxy:CastActionToPositionOptimise(self._uuid, self._ultraEndActionId, self._battleSceneCenter.x, self._battleSceneCenter.y, self._battleSceneCenter.z)
            --  DPS检测失败通知
            self:ApplyMagicsToSelf(WRESTLE_END_MAGICS, 1)
            -- 由于循环走连招系统，这里要确保连招序号推进防止出bug
            self._bb:SetSyncVar(self._syncKeys.curComboId, 1)
            -- 强制关闭机制条
            self._isDpsMechanismBarOpen = false
            self._proxy:HideMechanismBar(3)
            -- 失败语音
            self:ApplyMagicsToAllPlayers({ self._cvMagics.DPSCheckFail }, 1)
        end
        -- 碎盾特效子弹
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005113, 8005106, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005958, 1, 0, 0) -- 关护盾部位
    end

    -- 破韧结束
    if buffId == self._breakMagicId then
        -- 取消硬锁
        self._proxy:CanceAllPlayerBreakResilienceLockTarget()
        self._isBreaking = false
    end

    -- 停止看向目标
    if buffId == self._lookAtIKMagic then
        self._proxy:DisableNpcLookAt(self._uuid)
    end

    -- 角力/多人弹刀移除锁状态
    if buffId == 8005967 then
        -- 解锁状态
        self:UnlockGameplayState(true, true, true, true, true, true)
        -- 移除减伤
        self:ApplyMagicsToSelf(PARRY_SUCCESS_MAGICS, 1)
    end
end

---@param launcherUUID number
---@param targetUUID number
---@param magicId number
---@return nil
function XChar8005:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    -- 确保是自身破韧
    if targetUUID ~= self._uuid then
        return
    end

    -- ODBreak优先级高于普通破韧，避免同帧普通破韧动作覆盖ODBreak进入动作。
    local state = self._fightSM:GetCurStateId()
    if self._isODBreakPending or state == XChar8005.EFightState.ODBreakStart or state == XChar8005.EFightState.ODBreaking then
        return
    end

    -- 确保可被打断，允许QTE
    if not self._proxy:CheckBuffByKind(self._uuid, self._immuUltraAbortMagicId) then
        -- 根据目标位置播破韧动作
        self:CastBreakSkill(false)
    end

    -- 破韧持续时间
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._breakMagicId, 1, 0, 0)
    -- 破韧易伤
    -- 玩家强制看向怪
end

---@param targetUUID number
---@return nil
function XChar8005:OnNpcEnterOverDrive(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    -- 添加标记效果
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._odMarkMagic, 1, 0, 0)
end

---@param targetUUID number
---@return nil
function XChar8005:OnNpcODBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    -- 先标记ODBreak优先，防止当前尚未结束的部位破坏回调在后面重新添加破坏动作Magic。
    self._isODBreakPending = true
    -- 打断已经开始播放的部位破坏动作。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8006033, 1, 0, 0)
    -- ODBreak事件已经确认成立，立即切换状态并播放8005331，不再等待下一帧处理Trigger。
    self._fightSM:ChangeState(XChar8005.EFightState.ODBreakStart)
end

---@param targetUUID number
---@return nil
function XChar8005:OnNpcODExitBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    self:RecoverAllBrokenParts()
    -- 状态机触发
    self._fightSM:SetTrigger(self._fightSMTriggers.exitBreak)
end

---@param eventArgs table
---@return nil
function XChar8005:BeforeDamageCalc(eventArgs)
    Base.BeforeDamageCalc(self, eventArgs)
    if self._uuid ~= eventArgs.Launcher or self._uuid == eventArgs.Target then
        return
    end

    -- 扫爪+拍地，扫爪卡肉
    if eventArgs.Id == 8005023 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005301, 1, 0, 0)
    end

    if eventArgs.Id == 8005030 then
        for k, playerId in ipairs(self._proxy:GetPlayerNpcList()) do
            if self:IsPlayerSup(playerId) then
                self._proxy:ApplyMagic(self._uuid, playerId, 8005908, 1, 0, 0)
            end
        end
    end
end

---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag number
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
---@return nil
function XChar8005:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    if triggerNpcUUID ~= self._uuid then
        return
    end
    local curActionId = self._bb:GetSyncVarLocal(self._syncKeys.curActionId)
    -- 普通反馈：Heavy、精准格挡为重反馈，Light、普通格挡为轻反馈。
    local isTargetHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag, MATCH_TAGS_5)
    local isTargetLightCounter = GameplayTag.CSMatchAnyTag(counterTag, MATCH_TAGS_6)
    -- 多人弹刀/角力准入独立于反馈强度，普通格挡也可进入，Light不可进入。
    local isMultiCounter = isTargetHeavyCounter or GameplayTag.CSMatchAnyTag(counterTag, MATCH_TAGS_7)
    local isMulti = GameplayTag.CSMatchAnyTag(triggerTag, MATCH_TAGS_8)
    -- 当前仇恨角色不限制位置；其余角色须处于水平前方120度、半径8米内。
    if type(counterNpcUUID) ~= "number" or counterNpcUUID <= 0 or not self._proxy:CheckNpc(counterNpcUUID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end
    if counterNpcUUID ~= self._proxy:GetMaxThreatNpc(self._uuid) then
        local positionX, _, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
        local counterPositionX, _, counterPositionZ = self._proxy:GetNpcPositionOptimise(counterNpcUUID)
        local dx, dz = counterPositionX - positionX, counterPositionZ - positionZ
        local distanceSquared = dx * dx + dz * dz
        local isInRange = distanceSquared <= 8 * 8 + 0.000001
        if isInRange and distanceSquared > 0 then
            local _, rotationY = self._proxy:GetNpcRotationOptimise(self._uuid)
            local yaw = rad(rotationY)
            local forwardDot = dx * sin(yaw) + dz * cos(yaw)
            isInRange = forwardDot >= sqrt(distanceSquared) * 0.5 - 0.000001
        end
        if not isInRange then
            self._proxy:SetTriggerCounterContextValue(contextId, false)
            return
        end
    end

    self._proxy:DispatchLuaEvent(All, RelinkCounterSuccess, { TriggerNpcUUid = triggerNpcUUID, NpcUUid = counterNpcUUID })

    -- MultiInteract优先处理，不受普通轻重反馈分支影响。
    if isMulti then
        if not isMultiCounter then
            return
        end
        if self:IsParryChainSkill(curActionId) then
            if not self._bb:GetSyncVarLocal(self._syncKeys.parryChainActive) then
                return
            end

            -- 同一技能可能有多个判定盒或重复回调，每个技能只记录一次成功拼刀
            local isFirstSuccess = self:RecordParryChainSuccess()
            if self:IsPlayerTank(counterNpcUUID) then
                -- T位拼刀先发起角力请求；收到OnWrestle2Start才算正式成功，否则超时改记失败一次。
                if isFirstSuccess and not self._wrestle2EnterRequestPending then
                    self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005013, 8005013, 1)
                    self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005012, 8005158, 1)
                    if triggerMissileTemplateId == 8005205 or triggerMissileTemplateId == 8005206 then
                        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006134, 1, 0, 0)
                    end
                    self:RequestParryChainWrestle2(counterNpcUUID, curActionId)
                end
            elseif isFirstSuccess then
                self._proxy:EmptyBossMechanismPoints(self._uuid, 1)
                -- 非T位拼刀成功：延迟打断当前动作并播放多人弹刀成功动作
                self:DelayCall("ForceCastActionToTarget", 0.1, 8005504, counterNpcUUID)
                -- 实际拼刀成功次数达到配置次数，显示反击QTE奖励按钮。
                local parrySuccessCount = self._bb:GetSyncVarLocal(self._syncKeys.parryChainSuccessCount)
                if parrySuccessCount >= self._wrestle2NonTParryCount then
                    -- 等待机制点置空动画播放，再通过代理关闭面板。
                    self._proxy:AddTimerTask(0.3, function()
                        self._proxy:SetBossMechanismPoints(self._uuid, false, 0)
                    end)
                    self:SyncParryChainCooldownToLeadSkill()
                    self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
                    self:UnlockParryChainResilience()
                    self:SkipRemainingParryChainSkills()
                    -- 显示反击QTE时扣除一半OD值（具体扣除量由Magic配置控制）
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 8006105, 1, 0, 0)
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 8006124, 1, 0, 0)
                    self._proxy:Wrestle2SetCounterQteButton(true, true, true)
                end
            end
        end
        return
    end

    local isSustain = GameplayTag.CSMatchAnyTag(triggerTag, MATCH_TAGS_9)
    local isInterrupt = GameplayTag.CSMatchAnyTag(triggerTag, MATCH_TAGS_10)

    -- 远程没有弹刀表现
    if not (isTargetHeavyCounter or isTargetLightCounter) then
        return
    end

    -- Sustain下四种盒子均为轻反馈；Interrupt下Light、普通格挡也为轻反馈。
    if isSustain or (isInterrupt and isTargetLightCounter) then
        -- 通用逻辑部分
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._lightReflectSlomo, 1, 0, 0) -- 弱顿帧（对自己）
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, self._lightReflectSlomo, 1, 0, 0) -- 弱顿帧（对目标）
        -- if triggerMissileTemplateId == 8005064 or triggerMissileTemplateId == 8005067 then
        --     self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005012, 8005012, 1)
        -- end
        self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005012, 8005263, 1)
        return
    end

    -- 打断拼刀(触发盒为interrupt)
    if isInterrupt and isTargetHeavyCounter then
        -- 根据子弹ID的定制化表现
        if triggerMissileTemplateId == 8005065 or triggerMissileTemplateId == 8005069 or triggerMissileTemplateId == 8005169 then
            -- 正面弹
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005317, 1, 0, 0) -- 自身缓速
            self:ApplyMagicsToTarget(counterNpcUUID, PART_HEAD_SKILLS, 1)
            self:ForceCastActionToTarget(8005504, self:GetSkillTarget())
            self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005000, 8005158, 1)
        elseif triggerMissileTemplateId == 8005063 or triggerMissileTemplateId == 8005066 then
            -- 左弹
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005307, 1, 0, 0) -- 强顿帧（对自己）
            self:ApplyMagicsToTarget(counterNpcUUID, PART_TAIL_SKILLS, 1)
            self:DelayCall("ForceCastActionToTarget", 0.3, 8005502, counterNpcUUID)
            self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005012, 8005012, 1)
            self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005012, 8005158, 1)
        elseif triggerMissileTemplateId == 8005062 or triggerMissileTemplateId == 8005068 or triggerMissileTemplateId == 8005180 then
            -- 右弹
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005307, 1, 0, 0) -- 强顿帧（对自己）
            self:ApplyMagicsToTarget(counterNpcUUID, PART_TAIL_SKILLS, 1)
            self:DelayCall("ForceCastActionToTarget", 0.3, 8005503, counterNpcUUID)
            self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005013, 8005013, 1)
            self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8005012, 8005158, 1)
        end
        return
    end
end

---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag number
---@return nil
function XChar8005:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
---@param succeed boolean
---@return nil
function XChar8005:OnNpcWrestleStart(launcherNpcUUID, targetNpcUUID, succeed)
    Base.OnNpcWrestleStart(self, launcherNpcUUID, targetNpcUUID, succeed)
    if launcherNpcUUID ~= self._uuid then
        return
    end

    -- 显示机制条
    self._isWrestleMechanismBarOpen = true
    self._proxy:ShowMechanismBar(4, 0, 0, 0, self._uuid, 0, false, true, targetNpcUUID)

    if not succeed then
        self:ExitQTEInteract()
        return
    end
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
---@return nil
function XChar8005:OnNpcWrestlePursuit(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestlePursuit(self, launcherNpcUUID, targetNpcUUID)
    if launcherNpcUUID ~= self._uuid then
        return
    end

    self:ExitQTEInteract()
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
---@return nil
function XChar8005:OnNpcWrestleReversal(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestleReversal(self, launcherNpcUUID, targetNpcUUID)
    if launcherNpcUUID ~= self._uuid then
        return
    end

    -- 角力1.0成功时扣除一半OD值（具体扣除量由Magic配置控制）
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8006105, 1, 0, 0)
    --self._proxy:Wrestle2SetCounterQteButton(true, true, true)
    self:ExitQTEInteract()
    -- 延迟通知赛利卡发出语音
    self._proxy:AddTimerTask(1.5, function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._cvEventMagics.MultiQTESuccess, 1, 0, 0)
    end)
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
---@param succeed boolean
---@return nil
function XChar8005:OnNpcMultiParryStart(launcherNpcUUID, targetNpcUUID, succeed)
    Base.OnNpcMultiParryStart(self, launcherNpcUUID, targetNpcUUID, succeed)
    if launcherNpcUUID ~= self._uuid then
        return
    end

    if not succeed then
        self:ExitQTEInteract()
    end
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
---@return nil
function XChar8005:OnNpcMultiParrySucceed(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcMultiParrySucceed(launcherNpcUUID, targetNpcUUID)
    if launcherNpcUUID ~= self._uuid then
        return
    end

    self:ExitQTEInteract()
    -- 延迟通知赛利卡发出语音
    self._proxy:AddTimerTask(1.5, function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._cvEventMagics.MultiQTESuccess, 1, 0, 0)
        if IsDebug then
            Debug("音频测试：联弹成功！")
        end
    end)
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
---@return nil
function XChar8005:OnNpcMultiParryFail(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcMultiParryFail(launcherNpcUUID, targetNpcUUID)
    if launcherNpcUUID ~= self._uuid then
        return
    end

    self:ExitQTEInteract()
end

--- 角力2.0开始：本怪参与时关闭AI，流程交由角力玩法(服务器)接管
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param isResume boolean
---@return nil
function XChar8005:OnWrestle2Start(bossUUID, tRoleUUID, wrestleId, isResume)
    Base.OnWrestle2Start(self, bossUUID, tRoleUUID, wrestleId, isResume)
    if bossUUID ~= self._uuid then
        return
    end
    -- 活动快照只恢复角力上下文，不作为换端失败的判据。
    self._isWrestle2Interrupted = false
    self._wrestle2RecoverPending = false
    self._bb:SetSyncVar(self._syncKeys.wrestle2TargetUUID, tRoleUUID)
    self._bb:SetSyncVar(self._syncKeys.wrestle2Active, true)
    self._proxy:EmptyBossMechanismPoints(self._uuid, self._wrestle2NonTParryCount)

    -- Start是服务器确认角力请求成功的唯一依据。
    self:ConfirmParryChainWrestle2Start()

    if not self._isWrestle2Active then
        -- 角力2.0期间锁OD、破韧、削韧、血量与叠加受击，并免疫大招打断。
        self:LockGameplayState(true, true, true, true, true, true)
    end
    self._isWrestle2Active = true
    self._bb:SetSyncVar(self._syncKeys.wrestle2PunishPending, false)
    self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, false)
    self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
    self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessFollowupPlaying, false)
    self._wrestle2SuccessFollowupScheduled = false
    self._wrestle2SuccessFollowupRetryCount = 0
    self._wrestle2TargetUUID = tRoleUUID
    self._wrestle2TargetReleased = false
    if tRoleUUID ~= nil and tRoleUUID ~= 0 and self._proxy:CheckNpc(tRoleUUID) then
        --self._proxy:ApplyMagic(self._uuid, tRoleUUID, 8006115, 1, 0, 0)
        -- 进入角力时忽略角力角色与其他Npc的整体碰撞。
        --self._proxy:ApplyMagic(self._uuid, tRoleUUID, 8005980, 1, 0, 0)
    end
    self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
end

--- 角力2.0阶段变化：分别维护Clash和Punish阶段子弹。
---@param stage number
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param punishTierIndex number
---@param playerAdvantage number
---@param isResume boolean
---@return nil
function XChar8005:OnWrestle2StageChanged(stage, bossUUID, tRoleUUID, wrestleId, punishTierIndex, playerAdvantage, isResume)
    Base.OnWrestle2StageChanged(self, stage, bossUUID, tRoleUUID, wrestleId, punishTierIndex, playerAdvantage, isResume)
    if bossUUID ~= self._uuid then
        return
    end
    if self._isWrestle2Interrupted then
        return
    end

    --[角力镜头] 断线重连/换主控后的快照(isResume)不恢复镜头表现：全表摘除镜头buff、清跟踪并作废未触发的僵持延迟任务。
    if isResume then
        self:DisableWrestleCamera()
        if tRoleUUID and tRoleUUID ~= 0 and self._proxy:CheckNpc(tRoleUUID) then
            for _, buffs in pairs(WRESTLE_CAM_SETS) do
                for _, buffId in ipairs(buffs) do
                    self._proxy:RemoveBuff(tRoleUUID, buffId)
                end
            end
        end
    else
        -- 正常阶段切换：首次进僵持延迟1s（保留冲刺镜头余韵）；当前挂着惩罚组时=惩罚结束回僵持，立即切回不延迟。
        local camSet = WrestleCamSetFromStage(stage)
        if camSet == "Clash" and self._wrestleCamSet ~= "Punish" then
            self:DelaySwitchWrestleClashCamera(tRoleUUID)
        elseif camSet then
            self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
            self:SwitchWrestleCameraSet(camSet, tRoleUUID)
        else
            self:DisableWrestleCamera()
        end
    end
    self:HandleWrestleCamShake(stage, tRoleUUID, isResume)

    -- Punish阶段开启目标看向；离开Punish阶段立即关闭。重连快照同样恢复当前状态。

    -- 离开对应阶段时立即销毁该阶段子弹。
    if stage ~= Clash then
        self:DestroyWrestle2ClashMissile()
    end
    if stage ~= Punish then
        self:DestroyWrestle2PunishMissile()
    end

    -- 重连快照只恢复上下文，不重复发射一次性子弹。
    if isResume then
        return
    end
    if tRoleUUID == nil or tRoleUUID == 0 or not self._proxy:CheckNpc(tRoleUUID) then
        return
    end

    if stage == Clash then
        self:DestroyWrestle2ClashMissile()
        local success, missileUUID = self._proxy:LaunchMissile(self._uuid, tRoleUUID, 8005241, 8005248, 1)
        if success and missileUUID ~= nil and missileUUID ~= 0 then
            self._bb:SetSyncVar(self._syncKeys.wrestle2ClashMissileUUID, missileUUID)
        end

    elseif stage == Punish then
        -- 进入角力2.0惩罚阶段时，白龙给自己添加阶段Buff。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006119, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, tRoleUUID, 8006127, 1, 0, 0)
        self:DestroyWrestle2PunishMissile()
        local success, missileUUID = self._proxy:LaunchMissile(self._uuid, tRoleUUID, 8005241, 8005262, 1)
        if success and missileUUID ~= nil and missileUUID ~= 0 then
            self._bb:SetSyncVar(self._syncKeys.wrestle2PunishMissileUUID, missileUUID)
        end
    elseif stage == EndPerform then
        self._proxy:ApplyMagic(self._uuid, tRoleUUID, 8006128, 1, 0, 0)
    end
end

--- 角力2.0结果：销毁Clash子弹，并解除对应T位目标的锁血。
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@return nil
function XChar8005:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    Base.OnWrestle2Result(self, bossUUID, tRoleUUID, wrestleId, result, failReason)
    if bossUUID ~= self._uuid or self._isWrestle2Interrupted then
        return
    end
    self:DestroyWrestle2ClashMissile()
    self:DestroyWrestle2PunishMissile()
    self:ReleaseWrestle2TargetMagic(tRoleUUID)
    if result == Success then
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, true)
        self:TryCastWrestle2SuccessExitAction()
        -- 角力成功扣除白龙一半OD值（具体扣除量由Magic配置控制）。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006105, 1, 0, 0)
        -- self._proxy:AddTimerTask(1, function()
        --     self._proxy:Wrestle2SetCounterQteButton(true, true, true)
        -- end)
    elseif result == Fail then
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, false)
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
        -- Result后仍有角力表演，此处仅记录；等End彻底结束后再进入惩罚流程。
        self._bb:SetSyncVar(self._syncKeys.wrestle2PunishPending, true)
    end
end

--- 角力2.0怪物结算动作正常播完后立即衔接成功后续动作，其他结算动作补充恢复AI。
---@param bossUUID number
---@param actionId number
---@param isBossLocalControl boolean
---@return nil
function XChar8005:OnWrestle2BossEndPerformEnd(bossUUID, actionId, isBossLocalControl)
    Base.OnWrestle2BossEndPerformEnd(self, bossUUID, actionId, isBossLocalControl)
    if bossUUID ~= self._uuid or not isBossLocalControl or self._isWrestle2Interrupted then
        return
    end
    if actionId == 8005528 and self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessExitPending) then
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, true)
        self:TryCastWrestle2SuccessExitAction()
        return
    end
    if self._bb:GetSyncVarLocal(self._syncKeys.isAiActivated) then
        return
    end
    if self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessExitPending) or self._wrestle2SuccessFollowupScheduled then
        return
    end

    -- 此事件仅在结算动作正常播完时触发，允许仍在EndPerform或玩法已结束后恢复AI。
    self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
end

--- 角力2.0结束（含异常打断）：恢复AI
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@param abortReason number
---@return nil
function XChar8005:OnWrestle2End(bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    Base.OnWrestle2End(self, bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    if bossUUID ~= self._uuid then
        return
    end
    if result == EWrestle2Result.Abort or self._isWrestle2Interrupted then
        self:RecoverInterruptedWrestle2(tRoleUUID)
        return
    end

    local shouldPunish = self._bb:GetSyncVarLocal(self._syncKeys.wrestle2PunishPending)
    local shouldPlaySuccessFollowup = result == Success and self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessExitPending)
    self._bb:SetSyncVar(self._syncKeys.wrestle2PunishPending, false)

    self:ClearWrestle2Runtime(tRoleUUID, false)

    if shouldPlaySuccessFollowup then
        -- 只补尝试尚未消费的衔接；若本地8005528还未退出，继续等待其正常完成通知。
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
        self:TryCastWrestle2SuccessExitAction()
    else
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, false)
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
    end

    if shouldPunish then
        self:BeginParryChainPunishment()
    end
end

---@param prevAdvantage number
---@param curAdvantage number
---@param roleActive boolean
---@param roleDeactive boolean
---@param bossActive boolean
---@param bossDeactive boolean
---@param bossUUID number
---@param tRoleUUID number
---@return nil
function XChar8005:OnWrestle2ProgressEvent(prevAdvantage, curAdvantage, roleActive, roleDeactive, bossActive, bossDeactive, bossUUID, tRoleUUID)
    if bossUUID ~= self._uuid then
        return
    end
end

---@param sourceUUID number
---@param attackerUUID number
---@param type number
---@param missileTemplateId number
---@return nil
function XChar8005:OnNpcDodge(sourceUUID, attackerUUID, type, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, type, missileTemplateId)
    if self._uuid ~= attackerUUID or not self._proxy:IsPlayerNpc(sourceUUID) then
        return
    end

    -- 添加免火盾
end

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
---@return nil
function XChar8005:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID ~= self._uuid then
        return
    end

    -- 死亡时如果在软狂暴，移除软狂暴相关状态
    if self._bb:GetSyncVarLocal(self._syncKeys.isFury) then
        self:ApplyMagicsToSelf(self._softFuryDeadRemoveMagics, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000513, 1, 0, 0)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function XChar8005:Update(dt)
    Base.Update(self, dt)

    -- 重连时已结束的玩法不会重发End；等全量快照应用后再清理，避免误伤正常联机入口。
    if self._wrestle2RecoverPending then
        self._wrestle2RecoverPending = false
        if XMain.IsClient and self._proxy:Wrestle2GetFlowType() ~= 1 and self._bb:GetSyncVarLocal(self._syncKeys.wrestle2Active) then
            self:RecoverInterruptedWrestle2(self._bb:GetSyncVarLocal(self._syncKeys.wrestle2TargetUUID))
        end
    end

    -- 退出事件前记录弹刀动作是否已完成，不受AI开关和目标丢失影响。
    self:UpdateParryChainSkillCompletion()

    -- 技能保底
    self:UpdateComboSkillSafeProtection()

    -- 断尾销毁独立于本地延迟任务和AI开关，换主控后继续检查同步期限。
    self:UpdatePartBrokenNpc()

    -- 延迟调用
    self:UpdateDelayCallSystem(dt)

    -- 同步是否启动AI
    if not self._bb:GetSyncVarLocal(self._syncKeys.isAiActivated) then
        return
    end

    -- 固定频率更新仇恨目标
    self:UpdateAggroSystem(dt)
    -- 换主控流程
    if not self._isGainControlFullyHandled then
        if not self._gainControlActionToCast then
            self._isGainControlFullyHandled = true
        else
            if not self._proxy:CheckNpcCurrentAction(self._uuid, self._gainControlActionToCast) then
                if self._gainControlActionPos then
                    self._proxy:CastActionToPositionOptimise(self._uuid, self._gainControlActionToCast, self._gainControlActionPos.x, self._gainControlActionPos.y, self._gainControlActionPos.z)
                elseif self._gainControlActionWaitSkillTarget then
                    if self:GetSkillTarget() == nil or self:GetSkillTarget() == 0 then
                        return
                    end
                    if self._gainControlUseRegularSkill then
                        self:CastRegularSkill(self._gainControlActionToCast)
                    else
                        self._proxy:CastActionToTarget(self._uuid, self._gainControlActionToCast, self:GetSkillTarget())
                    end
                else
                    self._proxy:CastAction(self._uuid, self._gainControlActionToCast)
                end
                return
            else
                self._isGainControlFullyHandled = true
            end
        end
    end

    -- 状态更新
    self._fightSM:Update(dt)

    -- 软狂暴设定
    if self._enableSoftFury then
        local fightTime = self._proxy:GetNpcTime(self._uuid)
        if not self._bb:GetSyncVarLocal(self._syncKeys.isFury) and fightTime > self._softFuryTime then
            local curStateId = self._fightSM:GetCurStateId()
            if curStateId == XChar8005.EFightState.Normal or curStateId == XChar8005.EFightState.OD then
                self._bb:SetSyncVar(self._syncKeys.isFury, true)
                -- 软狂暴技能轴没有蓝光拼刀机制，切轴时关闭已打开的机制点面板。
                self._proxy:SetBossMechanismPoints(self._uuid, false, 0)

                -- 增加烦躁值上限，不希望在狂暴期间放补位技能
                self._maxRectifyIrritation = 50
                -- 施加狂暴所需的效果
                self:ApplyMagicsToSelf(self._softFuryMagics, 1)
                -- 延迟开始放落雷
                self._softFuryDropMissileTimer = self._softFuryDropMissileStartDelay

                if curStateId == XChar8005.EFightState.OD then
                    self._curSkillSeq = self._intendSkillSeqs[3][2]

                    if self._proxy:CheckBuffByKind(self._uuid, self._odMarkMagic) then
                        -- OD状态且有OD技能标记，说明已经实际在OD状态内，直接从第二个技能开始进入OD技能列表
                        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 1)
                        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 2)
                    else
                        -- OD状态且没有实际OD标记，则为OD吼前，从第一个技能开始进OD技能列表
                        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
                        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
                    end
                    -- 刷新CD
                    self:RefreshSkillCD(false)
                else
                    self._curSkillSeq = self._intendSkillSeqs[3][1]
                    -- 技能索引刷新
                    self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
                    self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
                    -- 刷新CD
                    self:RefreshSkillCD(false)
                end
            end
        end
    end

    -- 角力/多人弹刀状态阻断后续逻辑
    if self._bb:GetSyncVarLocal(self._syncKeys.IsInQTEInteract) then
        return
    end

    -- 追逐逻辑
    self:UpdateChasingSystem(dt)

    -- 战斗核心逻辑
    self:UpdateCoreCombatSystem(dt)
end

---@param eventType number
---@param eventArgs table
---@return nil
function XChar8005:HandleEvent(eventType, eventArgs)
    self:HandleWrestleSoundEvent(eventType, eventArgs)
    -- 新增镜像监听只处理声音；已有进关、换主控和引擎自动订阅仍走原回调。
    if not self._wrestleSoundController and (eventType == Wrestle2Start or eventType == Wrestle2StageChanged or eventType == Wrestle2ProgressEvent or eventType == Wrestle2Result
        or eventType == Wrestle2End or eventType == NpcDie or eventType == LevelDestroyNpc or eventType == LeaveLevel) then
        return
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function XChar8005:CancelControl()
    if XMain.IsClient then
        -- 旧主控的监听随后会被框架注销，在丢失控制权前清理T位及白龙自身表现。
        self:ClearWrestle2RoleEffects(self._proxy:GetLocalPlayerNpcId(), true)
        self:ClearWrestle2BossEffects(true)
    end
    Base.CancelControl(self)
    self._wrestleSoundController = false
    if XMain.IsClient and not self._wrestleSoundTerminated then
        local fight = self._proxy.Level.Fight
        -- 主动撤退时会先失去主控。此时或正在离场时，不再为镜像端补挂音效监听。
        if fight.HasRequestedExit or fight.IsLeavingLevel then
            return
        end
        -- C#在CancelControl返回后注销所有监听，下一帧再补回纯表现监听。
        self._wrestleSoundRegisterTask = CS.XScheduleManager.ScheduleNextFrame(self._wrestleSoundRegisterHandler)
    end
end

---@return nil
function XChar8005:Terminate()
    self._wrestleSoundTerminated = true
    self:ClearWrestleTierSound()
    if XMain.IsClient and self._wrestleSoundRegisterTask then
        CS.XScheduleManager.UnSchedule(self._wrestleSoundRegisterTask)
        self._wrestleSoundRegisterTask = false
    end
    self._wrestleSoundSwitchHandler = false
    self._wrestleSoundExitHandler = false
    self._wrestleSoundRegisterHandler = false
    -- 镜像实例未初始化战斗状态机和黑板，框架已注销其事件和代理任务。
    if not self._bb then
        Base.Terminate(self)
        return
    end
    -- 终止时关闭本实例开启过的机制条，不依赖Buff移除或UI停止事件。
    if self._isDpsMechanismBarOpen then
        self._isDpsMechanismBarOpen = false
        self._proxy:HideMechanismBar(3)
    end
    if self._isWrestleMechanismBarOpen then
        self._isWrestleMechanismBarOpen = false
        self._proxy:HideMechanismBar(4)
    end

    --[角力镜头] 兜底清理镜头+震屏，防止脚本销毁时镜头buff残留、持续震屏不停。
    self:DisableWrestleCamera()
    self:StopWrestleCamShake()

    -- 追逐系统注销
    self._proxy:SetNpcStopFollow(self._uuid)

    -- 战斗状态机注销
    self._fightSM:Terminate()

    -- 事件解绑
    self._proxy:UnregisterEvent(NpcCastActionAfter)
    self._proxy:UnregisterEvent(NpcExitAction)
    self._proxy:UnregisterEvent(NpcActionStateChange)
    self._proxy:UnregisterEvent(NpcDamage)
    self._proxy:UnregisterEvent(NpcAddBuff)
    self._proxy:UnregisterEvent(NpcRemoveBuff)
    self._proxy:UnregisterEvent(NpcBrokenAfter)
    self._proxy:UnregisterEvent(NpcEnterOverDrive)
    self._proxy:UnregisterEvent(NpcODBreakAfter)
    self._proxy:UnregisterEvent(NpcODExitBreakAfter)
    self._proxy:UnregisterEvent(NpcWrestleStart)
    self._proxy:UnregisterEvent(NpcWrestlePursuit)
    self._proxy:UnregisterEvent(NpcWrestleReversal)
    self._proxy:UnregisterEvent(NpcMultiParryStart)
    self._proxy:UnregisterEvent(NpcMultiParrySucceed)
    self._proxy:UnregisterEvent(NpcMultiParryFail)
    self._proxy:UnregisterEvent(NpcDodge)
    self._proxy:UnregisterEvent(NpcDie)
    self._proxy:UnregisterEvent(Wrestle2Start)
    self._proxy:UnregisterEvent(Wrestle2StageChanged)
    self._proxy:UnregisterEvent(Wrestle2Result)
    self._proxy:UnregisterEvent(Wrestle2BossEndPerformEnd)
    self._proxy:UnregisterEvent(Wrestle2End)
    self._proxy:UnregisterEvent(Wrestle2CounterQte)
    self._proxy:UnregisterEvent(Wrestle2NonTParryStart)
    self._proxy:UnregisterEvent(Wrestle2NonTParryEnd)
    self._proxy:UnregisterEvent(Wrestle2NonTParryCountChanged)
    self._proxy:UnregisterEvent(Wrestle2CounterQteClick)
    self._proxy:UnregisterEvent(Wrestle2ActiveQte)
    self._proxy:UnregisterEvent(Wrestle2ProgressEvent)
    self._proxy:UnregisterEvent(EnterFullChainHyperCompute)
    self._proxy:UnregisterEvent(FullChainHyperComputeEnd)
    self._proxy:UnregisterEvent(MissileDead)
    -- 部位事件
    self._proxy:UnregisterEvent(RelinkPartDamage) -- 部位受伤
    self._proxy:UnregisterEvent(RelinkPartStateChange) -- 部位破坏

    -- 指定目标事件解绑
    self._proxy:UnregisterEventByTarget(NpcCalcDamageBefore, self._uuid)
    self._proxy:UnregisterEventByTarget(NpcBeforeTriggerCounter, self._uuid)
    self._proxy:UnregisterEventByTarget(NpcCounterSuccess, self._uuid)

    -- 解绑lua事件
    self._proxy:UnregisterLuaEvent(RelinkSetAIActivate)
    self._proxy:UnregisterLuaEvent(RelinkAIBorn)

    -- 注销所有同步变量
    self._bb:Terminate()

    Base.Terminate(self)
end

---@param eventType number
---@param eventArgs table
---@return nil
function XChar8005:HandleLuaEvent(eventType, eventArgs)
    -- 响应AI开启和停止
    if eventType == RelinkSetAIActivate then
        if eventArgs.NpcUUid == self._uuid then
            self._bb:SetSyncVar(self._syncKeys.isAiActivated, eventArgs.IsActivated)
        end
    end

    -- 相应AI出生
    if eventType == RelinkAIBorn then
        if eventArgs.NpcUUid ~= self._uuid then
            return
        end

        -- 播放入场动作
        self._proxy:CastAction(self._uuid, 8005315)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
--- 角力阶段 → 镜头组key（无镜头的阶段返回nil）
-- 僵持与惩罚独立成组：惩罚播完由C#状态机切回Clash阶段（连档惩罚直接重入Punish、分胜负进EndPerform），
-- 每次阶段切换都派发StageChanged事件，镜头随阶段映射自动切回僵持组，无需监听怪物动作结束。
---@param stage number
---@return string|nil
function WrestleCamSetFromStage(stage)
    if stage == EnterPerform then
        return "Enter"
    end
    if stage == EnterDash then
        return "Dash"
    end
    if stage == Clash then
        return "Clash"
    end
    if stage == Punish then
        return "Punish"
    end
    if stage == EndPerform then
        return "Exit"
    end
    return nil
end

--- 换主控后，对于特殊Action的一些恢复操作（包括状态解锁）
---@return nil
function XChar8005:GainControlActionRecoverHandler()
    local actionId = self._bb:GetSyncVarLocal(self._syncKeys.curActionId)
    local stateId = self._bb:GetSyncVarLocal(self._syncKeys.fightStateId)

    -- 本函数只在实际重获控制权时执行；仍在角力的换端交由失败清理，不等待可能漏掉的End。
    if self._bb:GetSyncVarLocal(self._syncKeys.wrestle2Active) then
        self:RecoverInterruptedWrestle2(self._bb:GetSyncVarLocal(self._syncKeys.wrestle2TargetUUID))
        return
    end
    if self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessFollowupPlaying) or actionId == 8005539 then
        -- 只剩奖励QTE或成功后续已播放时不重播动作，释放旧衔接标记即可恢复AI。
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, false)
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessFollowupPlaying, false)
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
    elseif self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessExitPending) then
        -- GainControl之后引擎还会Abort旧动作；在后置Abort完成后补一次尚未播放的成功衔接。
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
        self._wrestle2SuccessFollowupScheduled = true
        self._proxy:AddTimerTask(0, function()
            self._wrestle2SuccessFollowupScheduled = false
            if self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessExitPending) then
                self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, true)
                self:TryCastWrestle2SuccessExitAction(true)
            end
        end)
    end

    -- 换主控发生在41/42动作中时，恢复该段已经同步的专用目标。
    if actionId == 8005531 then
        self._parryChainSkillTarget = self._bb:GetSyncVarLocal(self._syncKeys.parryChainTarget41)
        self._parryChainPreparedGroupId = 41
    elseif actionId == 8005532 then
        self._parryChainSkillTarget = self._bb:GetSyncVarLocal(self._syncKeys.parryChainTarget42)
        self._parryChainPreparedGroupId = 42
    end

    -- 弹刀动作仍在播放时保留Id，使换主控后也能记录动作实际完成。
    if not self:IsParryChainSkill(actionId) or not self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
        self._bb:SetSyncVar(self._syncKeys.curActionId, 0)
    end

    -- 取消看向
    self._proxy:DisableNpcLookAt(self._uuid)

    -- Break恢复
    if stateId == XChar8005.EFightState.ODBreakStart then
        -- 切换状态到循环
        self._fightSM:SetTrigger(self._fightSMTriggers.enterBreaking)
        -- 恢复Breaking
        self._isGainControlFullyHandled = false
        self._gainControlActionToCast = self._odBreakLoopSkill
    end

    -- Breaking恢复
    if stateId == XChar8005.EFightState.ODBreaking then
        -- 恢复Breaking
        self._isGainControlFullyHandled = false
        self._gainControlActionToCast = self._odBreakLoopSkill
    end

    -- DPS检测进入动作 或 循环动作恢复
    if actionId == 8005298 or actionId == 8005299 then
        -- 直接进入DPS检测循环动作
        self._isGainControlFullyHandled = false
        self._gainControlActionToCast = 8005299
    end

    -- DPS检测惩罚动作恢复
    if actionId == 8005300 then
        -- 闪现到场中
        self._proxy:SetNpcPositionOptimise(self._uuid, self._battleSceneCenter.x, self._battleSceneCenter.y, self._battleSceneCenter.z, true)
        self._isGainControlFullyHandled = false
        self._gainControlActionToCast = 8005300
        self._gainControlActionPos = self._battleSceneCenter
        -- 移除所有缓速
        self:ApplyMagicsToSelf(REMOVE_FURY_SLOW_MAGICS, 1)
        -- 移除狂暴标记，会再加的
        self:ApplyMagicsToSelf(REMOVE_FURY_MARK_MAGICS, 1)
    end

    -- 弹刀链惩罚动作恢复
    local parryChainPunishState = self._bb:GetSyncVarLocal(self._syncKeys.parryChainPunishState)
    if actionId == 8005538 and parryChainPunishState == 2 then
        self._isGainControlFullyHandled = false
        self._gainControlActionToCast = 8005538
        self._gainControlActionWaitSkillTarget = true
    end

    -- 全场喷火恢复
    if (actionId == 8005518 or actionId == 8005519 or actionId == 8005301) and parryChainPunishState == 0 then
        self._isGainControlFullyHandled = false
        self._gainControlActionToCast = 8005518
        self._gainControlActionWaitSkillTarget = true
        self._gainControlUseRegularSkill = true
        if actionId == 8005301 then
            -- 移除狂暴标记，会再加的
            self:ApplyMagicsToSelf(REMOVE_FURY_MARK_MAGICS, 1)
        end
    end

    -- 角力联弹触发攻击恢复
    if actionId == 8005505 and not self._bb:GetSyncVarLocal(self._syncKeys.IsInQTEInteract) then
        self._isGainControlFullyHandled = false
        self._gainControlActionToCast = 8005505
        self._gainControlActionWaitSkillTarget = true
    end

    -- 角力/多人弹刀状态，强制解锁各种状态锁定
    if self._bb:GetSyncVarLocal(self._syncKeys.IsInQTEInteract) then
        self:ExitQTEInteract()
    end
end

---@return nil
function XChar8005:InitEventCallBackRegister()
    if XMain.IsClient then
        self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
        self._proxy:RegisterEvent(EWorldEvent.MasterControllerChanged)
    end
    -- 事件绑定
    self._proxy:RegisterEvent(NpcCastActionAfter)
    self._proxy:RegisterEvent(NpcExitAction)
    self._proxy:RegisterEvent(NpcActionStateChange)
    self._proxy:RegisterEvent(NpcDamage)
    self._proxy:RegisterEvent(NpcAddBuff)
    self._proxy:RegisterEvent(NpcRemoveBuff)
    self._proxy:RegisterEvent(NpcBrokenAfter)
    self._proxy:RegisterEvent(NpcEnterOverDrive)
    self._proxy:RegisterEvent(NpcODBreakAfter)
    self._proxy:RegisterEvent(NpcODExitBreakAfter)
    self._proxy:RegisterEvent(NpcWrestleStart)
    self._proxy:RegisterEvent(NpcWrestlePursuit)
    self._proxy:RegisterEvent(NpcWrestleReversal)
    self._proxy:RegisterEvent(NpcMultiParryStart)
    self._proxy:RegisterEvent(NpcMultiParrySucceed)
    self._proxy:RegisterEvent(NpcMultiParryFail)
    self._proxy:RegisterEvent(NpcDodge)
    self._proxy:RegisterEvent(NpcDie)
    self._proxy:RegisterEvent(MissileDead)
    -- 部位事件
    self._proxy:RegisterEvent(RelinkPartDamage) -- 部位受伤
    self._proxy:RegisterEvent(RelinkPartStateChange) -- 部位破坏

    -- 指定目标事件绑定
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid)
    self._proxy:RegisterEventByTarget(NpcBeforeTriggerCounter, self._uuid)
    self._proxy:RegisterEventByTarget(NpcCounterSuccess, self._uuid)

    -- 注册自定义lua事件
    self._proxy:RegisterLuaEvent(RelinkSetAIActivate)
    self._proxy:RegisterLuaEvent(RelinkAIBorn)

    -- 注册角力2.0完整事件组
    self._proxy:RegisterEvent(Wrestle2Start)
    self._proxy:RegisterEvent(Wrestle2StageChanged)
    self._proxy:RegisterEvent(Wrestle2Result)
    self._proxy:RegisterEvent(Wrestle2BossEndPerformEnd)
    self._proxy:RegisterEvent(Wrestle2End)
    self._proxy:RegisterEvent(Wrestle2CounterQte)
    self._proxy:RegisterEvent(Wrestle2NonTParryStart)
    self._proxy:RegisterEvent(Wrestle2NonTParryEnd)
    self._proxy:RegisterEvent(Wrestle2NonTParryCountChanged)
    self._proxy:RegisterEvent(Wrestle2CounterQteClick)
    self._proxy:RegisterEvent(Wrestle2ActiveQte)
    self._proxy:RegisterEvent(Wrestle2ProgressEvent)
    self._proxy:RegisterEvent(EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(FullChainHyperComputeEnd)
end

---@param launchId number
---@return any
function XChar8005:LaunchBigHuoQiu(launchId)
    local targetUUID = self:GetSkillTarget()
    if not targetUUID or targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) then
        return false
    end

    local distance = self._proxy:CalcNpcDistance(self._uuid, targetUUID)
    local isInAngle = self:CheckTargetInAngle(targetUUID, 20, 110)
    if distance > 6 and isInAngle then
        return self:LaunchPairedMissiles(targetUUID, 8005128, 1)
    end

    return self:LaunchPairedMissiles(targetUUID, launchId, 1)
end

---@param targetUuid number
---@param launchId number
---@param level number
---@return any
function XChar8005:LaunchPairedMissiles(targetUuid, launchId, level)
    level = level or 1

    local ok1, uuid1 = self._proxy:LaunchMissile(self._uuid, targetUuid, launchId, 8005201, level)

    if not ok1 or not uuid1 or uuid1 == 0 then
        return false
    end

    local ok2, uuid2 = self._proxy:LaunchMissile(self._uuid, targetUuid, launchId, 8005202, level)

    if not ok2 or not uuid2 or uuid2 == 0 then
        self._proxy:DestroyMissileByUUID(uuid1)
        return false
    end

    self._pairedMissiles[uuid1] = uuid2
    self._pairedMissiles[uuid2] = uuid1

    return true, uuid1, uuid2
end

---@return boolean
function XChar8005:CanPlayPartBreakAction()
    -- ODBreak事件可能在部位破坏回调内部同步触发；此时禁止回调末尾重新添加破坏动作Magic。
    if self._isODBreakPending then
        return false
    end

    if self._isFullChainHyperComputeActive then
        return false
    end

    if self._isWrestle2Active then
        return false
    end

    if self._bb:GetSyncVarLocal(self._syncKeys.IsInQTEInteract) then
        return false
    end
    local state = self._fightSM:GetCurStateId()
    if state == XChar8005.EFightState.ODBreakStart or state == XChar8005.EFightState.ODBreaking then
        return false
    end

    local curActionId = self._bb:GetSyncVarLocal(self._syncKeys.curActionId)
    if
        curActionId == 8005534
        or curActionId == 8005530
        or curActionId == 8005531
        or curActionId == 8005532
        or curActionId == 8005298
        or curActionId == 8005299
        or curActionId == 8005300
        or curActionId == 8005518
        or curActionId == 8005519
        or curActionId == 8005301
        or curActionId == 8005037
        or curActionId == 8005046
        or curActionId == 8005040
        or curActionId == 8005047
        or curActionId == 8005048
        or curActionId == 8005055
        or curActionId == 8005538
    then
        return false
    end
    return true
end

--- 部位破坏顿帧延迟回调；目标可能在延迟期间离场，因此分别校验。
---@param attackerUUID number
---@param magicId number
---@return nil
function XChar8005:ApplyPartBreakSlomo(attackerUUID, magicId)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1, 0, 0)
    if attackerUUID ~= nil and attackerUUID ~= 0 and self._proxy:CheckNpc(attackerUUID) then
        self._proxy:ApplyMagic(self._uuid, attackerUUID, magicId, 1, 0, 0)
    end
end

--- 按当前破坏部位数切换独立易伤Buff；旧档先清理，避免与自身重复叠加。
---@return nil
function XChar8005:RefreshPartBreakVulnerability()
    local brokenPartCount = 0
    for partId in pairs(self._partBreakVulnerabilityParts) do
        if self._proxy:GetPartAttribValue(self._uuid, partId, 4) == 2 then
            brokenPartCount = brokenPartCount + 1
        end
    end

    local hasBuff, buffLevel = self._proxy:TryQueryBuffLevel(self._uuid, 8006042)
    if hasBuff and buffLevel == brokenPartCount then
        return
    end

    if hasBuff then
        -- 清理Magic自身也是Limit=1的Buff，同帧多部位恢复会拦截后续清理；直接移除独立Kind。
        self._proxy:RemoveBuff(self._uuid, 8006042)
    end
    if brokenPartCount > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8006042, brokenPartCount, 0, 0)
    end
end

--- 按同步的绝对期限销毁断尾，不依赖换主控时会重置的DelayCall任务表。
---@return nil
function XChar8005:UpdatePartBrokenNpc()
    local npcUUID = self._bb:GetSyncVarLocal(self._syncKeys.part8001006NpcUUID)
    if npcUUID == nil or npcUUID == 0 then
        return
    end

    local destroyTime = self._bb:GetSyncVarLocal(self._syncKeys.part8001006NpcDestroyTime) or 0
    if self._proxy:GetFightTime() < destroyTime then
        return
    end
    self:DestroyPartBrokenNpc(npcUUID)
end

---@param npcUUID number
---@return nil
function XChar8005:DestroyPartBrokenNpc(npcUUID)
    if npcUUID == nil or npcUUID == 0 then
        return
    end

    if self._proxy:CheckNpc(npcUUID) then
        self._proxy:DestroyNpc(npcUUID)
    end
    if self._bb:GetSyncVarLocal(self._syncKeys.part8001006NpcUUID) == npcUUID then
        self._bb:SetSyncVar(self._syncKeys.part8001006NpcUUID, 0)
        self._bb:SetSyncVar(self._syncKeys.part8001006NpcDestroyTime, 0)
    end
end

---@return nil
function XChar8005:RecoverAllBrokenParts()
    local partStateAttrib = 4
    local brokenState = 2

    for partId, recoverMagicId in pairs(self._partRecoverMagic) do
        local partState = self._proxy:GetPartAttribValue(self._uuid, partId, partStateAttrib)
        if partState == brokenState and recoverMagicId ~= 0 then
            -- 在执行恢复Magic之前，使该部位此前安排的隐藏回调失效。
            self._partHideVersion = self._partHideVersion or {}
            self._partHideVersion[partId] = (self._partHideVersion[partId] or 0) + 1
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._partRecoverPerMagic[partId], 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, recoverMagicId, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, self._partRecoverEffectMagic[partId], 1, 0, 0)
        end
    end
    self:RefreshPartBreakVulnerability()
end

---@return nil
function XChar8005:UpdateComboSkillSafeProtection()
    local curActionId = self._bb:GetSyncVarLocal(self._syncKeys.curActionId)

    -- 角力2.0由玩法流程控制状态锁定；持续补锁韧性，并跳过按动作移除状态的普通保底。
    if self._isWrestle2Active then
        self:EnsureParryChainResilienceLocked()
        return
    end

    -- 角力和多人弹刀为程序控制的状态，必然存在进入和退出，不做保底处理
    if self._bb:GetSyncVarLocal(self._syncKeys.IsInQTEInteract) then
        return
    end

    -- 狂暴技magic保底
    self:ProtectComboSkill(curActionId, 1000497, 1000498, FURY_PROTECTED_ACTIONS, false)
    -- 锁OD保底
    self:ProtectComboSkill(curActionId, 1000465, 1000466, OD_PROTECTED_ACTIONS, false)
    local isParryChainActive = self._bb:GetSyncVarLocal(self._syncKeys.parryChainActive)
    if isParryChainActive then
        -- 43开始至整轮弹刀链结算前持续锁住破韧和削韧，包括动作衔接空档。
        self:EnsureParryChainResilienceLocked()
    else
        local resilienceProtectedActions = _resilienceProtectedActions
        resilienceProtectedActions[8], resilienceProtectedActions[9], resilienceProtectedActions[10] = self._odBreakEnterSkill, self._odBreakLoopSkill, self._odBreakExitSkill
        -- 锁破韧保底
        self:ProtectComboSkill(curActionId, 1000467, 1000468, resilienceProtectedActions, false)
        -- 锁削韧保底
        self:ProtectComboSkill(curActionId, 1000469, 1000470, resilienceProtectedActions, false)
    end
    -- 防打断保底
    local abortProtectedActions = _abortProtectedActions
    abortProtectedActions[8], abortProtectedActions[9], abortProtectedActions[10] = self._odBreakEnterSkill, self._odBreakLoopSkill, self._odBreakExitSkill
    self:ProtectComboSkill(curActionId, self._immuUltraAbortMagicId, self._cancelImmuUltraAbortMagicId, abortProtectedActions, false)
    -- DPS检测护盾保底
    self:ProtectComboSkill(curActionId, 8005070, 8005082, DPS_PROTECTED_ACTIONS, true)
    -- 锁血保底
    self:ProtectComboSkill(curActionId, 1000446, 1000447, HEALTH_PROTECTED_ACTIONS, false)
end

---@param curActionId number
---@param buffTemplateId number
---@param removeBuffTemplateId number
---@param actionIds number[]
---@param onlyCareRemove boolean
---@return nil
function XChar8005:ProtectComboSkill(curActionId, buffTemplateId, removeBuffTemplateId, actionIds, onlyCareRemove)
    local isInAnyAction = false

    -- 检测是否在任意一个连招action内
    for index, actionId in ipairs(actionIds) do
        if actionId == curActionId then
            isInAnyAction = true
            break
        end
    end

    -- 如果在任意连招内，则确保该效果存在，否则移除该效果
    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, buffTemplateId)
    if isInAnyAction then
        if not hasBuff and not onlyCareRemove then
            self._proxy:ApplyMagic(self._uuid, self._uuid, buffTemplateId, 1, 0, 0)
        end
    else
        if hasBuff then
            self._proxy:ApplyMagic(self._uuid, self._uuid, removeBuffTemplateId, 1, 0, 0)
        end
    end
end

--- 延迟调用函数：参数1：函数名，参数2：延迟，后续参数：函数参
---@vararg any
---@return nil
function XChar8005:DelayCall(...)
    -- 未启用延迟，则不予调用
    if not self._enableDelayFeature then
        return
    end

    -- 检测是否超过最大调用数量(添加表Count + 更新表Count)
    if (#self._delayCallTable + #self._delayCallAddTable) >= self._maxDelayCallCount then
        return
    end

    -- 合法性检测
    local paramCount = select("#", ...)
    if paramCount < 2 then
        return
    end

    -- 构建参数
    local func
    local delay = 0
    local funcParams = { self }
    for i = 1, paramCount do
        if i == 1 then
            local funcName = select(i, ...)
            if type(funcName) ~= "string" then
                return
            end
            func = self[funcName]
            if type(func) ~= "function" then
                return
            end
        elseif i == 2 then
            delay = select(i, ...)
            if type(delay) ~= "number" then
                return
            end
        else
            insert(funcParams, (select(i, ...)))
        end
    end

    -- 参数加入添加表
    insert(self._delayCallAddTable, { func, delay, funcParams })
end

--- 初始化：延迟调用系统
---@return nil
function XChar8005:InitDelayCallSystem()
    -- 延迟调用：可配置参数
    --- 是否启用延迟调用特性
    self._enableDelayFeature = true
    --- 延迟调用上限
    self._maxDelayCallCount = 5

    -- 延迟调用：这下面的变量别动
    --- 延迟调用添加表
    self._delayCallAddTable = self._delayCallAddTable or {}
    for key in pairs(self._delayCallAddTable) do
        self._delayCallAddTable[key] = nil
    end
    --- 延迟调用更新表
    self._delayCallTable = self._delayCallTable or {}
    for key in pairs(self._delayCallTable) do
        self._delayCallTable[key] = nil
    end
    --- 延迟调用移除表
    self._delayCallRemoveTable = self._delayCallRemoveTable or {}
    for key in pairs(self._delayCallRemoveTable) do
        self._delayCallRemoveTable[key] = nil
    end
end

--- 更新：延迟调用系统
---@param dt number
---@return nil
function XChar8005:UpdateDelayCallSystem(dt)
    -- 未启用延迟，则不予调用
    if not self._enableDelayFeature then
        return
    end

    -- 延迟调用添加
    for i = 1, #self._delayCallAddTable do
        insert(self._delayCallTable, self._delayCallAddTable[i])
    end
    -- 清空添加表
    for key in pairs(self._delayCallAddTable) do
        self._delayCallAddTable[key] = nil
    end

    -- 延迟调用更新
    for i = 1, #self._delayCallTable do
        self._delayCallTable[i][2] = self._delayCallTable[i][2] - dt

        if self._delayCallTable[i][2] <= 0 then
            -- 调用函数
            self._delayCallTable[i][1](unpack(self._delayCallTable[i][3]))
            -- 可移除
            insert(self._delayCallRemoveTable, i)
        end
    end

    -- 延迟调用移除(倒序)
    for i = #self._delayCallRemoveTable, 1, -1 do
        remove(self._delayCallTable, self._delayCallRemoveTable[i])
    end
    for key in pairs(self._delayCallRemoveTable) do
        self._delayCallRemoveTable[key] = nil
    end
end

--- 初始化：仇恨系统
---@return nil
function XChar8005:InitAggroSystem()
    --- 当前仇恨目标UUID
    self._curAggroTarUUID = false
    --- 仇恨目标更新频率
    self._aggroUpdateInterval = 0.25
    --- 仇恨目标更新计时器
    self._aggroUpdateTimer = 0
    --- 当前到仇恨目标的距离
    self._curDisToAggroTar = 0

    --- 当前点名目标UUID
    self._curPickingTarUUID = false
    --- 当前弹刀链技能的专用目标UUID（仅无T时的41/42使用）
    self._parryChainSkillTarget = false
    --- 已为哪个弹刀链技能组锁定过专用目标
    self._parryChainPreparedGroupId = false
end

--- 更新：仇恨系统
---@param dt number
---@return nil
function XChar8005:UpdateAggroSystem(dt)
    if self._aggroUpdateTimer >= self._aggroUpdateInterval then
        -- 如果有点名目标，则设置为点名目标，否则基于仇恨系统获取
        local targetNpc = nil
        if self._curPickingTarUUID then
            targetNpc = self._curPickingTarUUID
        else
            targetNpc = self._proxy:GetMaxThreatNpc(self._uuid)
        end

        -- 自伤Magic可能会把白龙自身写入通用仇恨列表。
        -- AI只允许玩家作为战斗目标，异常时回退到最近的存活玩家。
        local isValidTarget = targetNpc ~= nil
            and targetNpc ~= 0
            and targetNpc ~= self._uuid
            and self._proxy:IsPlayerNpc(targetNpc)
            and self._proxy:CheckNpc(targetNpc)
            and not self._proxy:IsNpcDead(targetNpc)
            and not self._proxy:CheckNpcIsDisconnect(targetNpc)
        if not isValidTarget then
            targetNpc = nil
            local nearestDistance = huge
            for _, player in ipairs(self._proxy:GetPlayerNpcList()) do
                if self._proxy:CheckNpc(player) and not self._proxy:IsNpcDead(player) and not self._proxy:CheckNpcIsDisconnect(player) then
                    local distance = self._proxy:CalcNpcDistance(self._uuid, player)
                    if distance < nearestDistance then
                        targetNpc = player
                        nearestDistance = distance
                    end
                end
            end
        end

        --设置为仇恨目标
        if targetNpc ~= nil and targetNpc ~= 0 then
            -- 如果和当前不同则替换
            if targetNpc ~= self._curAggroTarUUID then
                self._curAggroTarUUID = targetNpc

                -- 转仇恨，销毁玩家连线特效，创建连线特效给新仇恨目标（目前对于点名也使用这个效果，等点名效果制作完再替换）
                for i, player in ipairs(self._proxy:GetPlayerNpcList()) do
                    self._proxy:RemoveBuff(player, 8052119)
                end
                self._proxy:ApplyMagic(self._uuid, self._curAggroTarUUID, 8052119, 1, 0, 0)
            end
            -- 计算距离
            self._curDisToAggroTar = self._proxy:CalcNpcDistance(self._uuid, self._curAggroTarUUID)
        end

        -- 对于非仇恨列表的目标，强制拉入仇恨列表
        local players = self._proxy:GetPlayerNpcList()
        for i, player in ipairs(players) do
            if
                not self._proxy:CheckNpcInThreatList(self._uuid, player)
                and not self._proxy:CheckNpcIsDisconnect(player)
                and not self._proxy:CheckNpcFullActionState(player, Death, -1)
                and not self._proxy:CheckNpcFullActionState(player, Revive, -1)
                and not self._proxy:CheckNpcFullActionState(player, Dying, -1)
            then
                if self:IsPlayerTank(player) then
                    self._proxy:AddThreat(self._uuid, player, 0, 1000)
                else
                    self._proxy:AddThreat(self._uuid, player, 0, 100)
                end
            end
        end

        self._aggroUpdateTimer = 0
    end

    -- 点名目标消失处理
    if self._curPickingTarUUID then
        if not self._proxy:CheckNpc(self._curPickingTarUUID) or self._proxy:IsNpcDead(self._curPickingTarUUID) then
            self._curPickingTarUUID = false
        end
    end

    self._aggroUpdateTimer = self._aggroUpdateTimer + dt
end

--- 强制让距离最近的玩家成为仇恨目标，目前临时用作仇恨系统出问题的保底对策
---@return nil
function XChar8005:ForceSetNearestAlivePlayerAsAggroTarget()
    local curMinDisPlayer = 0
    local curMinDis = huge
    for i, player in ipairs(self._proxy:GetPlayerNpcList()) do
        local curDis = self._proxy:CalcNpcDistance(self._uuid, player)
        if (not self._proxy:IsNpcDead(player)) and curDis < curMinDis then
            curMinDisPlayer = player
            curMinDis = curDis
        end
    end

    if curMinDisPlayer ~= 0 then
        self._curAggroTarUUID = curMinDisPlayer
        -- 更新距离
        self._curDisToAggroTar = self._proxy:CalcNpcDistance(self._uuid, self._curAggroTarUUID)
    end
end

--- 获取当前技能目标，有点名选点名，没点名选仇恨
---@return number|nil
function XChar8005:GetSkillTarget()
    if self._parryChainSkillTarget and self._parryChainSkillTarget ~= 0 and self._proxy:CheckNpc(self._parryChainSkillTarget) and not self._proxy:IsNpcDead(self._parryChainSkillTarget) and not self._proxy:CheckNpcIsDisconnect(self._parryChainSkillTarget) then
        return self._parryChainSkillTarget
    end

    if not self._curPickingTarUUID then
        return self._curAggroTarUUID or nil
    else
        return self._curPickingTarUUID or nil
    end
end

--- 初始化：追逐系统
---@return nil
function XChar8005:InitChasingSystem()
    --- 最短的追逐停止距离
    self._minChaseStopDis = 8
    --- 当前追逐停止距离
    self._curChaseStopDis = 10
    --- 当前追逐目标UUID
    self._curChasingTarUUID = false
    --- 是否正在追逐
    self._isChasing = false

    -- 防止换端还在追逐，先执行一次停止
    self._proxy:SetNpcStopFollow(self._uuid)
end

--- 更新：追逐系统
---@param dt number
---@return nil
function XChar8005:UpdateChasingSystem(dt)
    -- 追逐未开始，不执行后续逻辑
    if not self._isChasing then
        return
    end

    -- 追逐停止的条件检测，为了方便debug停止原因，这里分开单独判断
    local isAggroTargetNull = self:GetSkillTarget() == nil or self:GetSkillTarget() == 0
    local isAggroTargetChange = self:GetSkillTarget() ~= self._curChasingTarUUID
    local isInStopDis = false
    if self._curChasingTarUUID and self._proxy:CheckNpc(self._curChasingTarUUID) then
        local curDisToChasingTarget = self._proxy:CalcNpcDistance(self._uuid, self._curChasingTarUUID)
        isInStopDis = curDisToChasingTarget <= self._curChaseStopDis
    end

    -- 追逐流程停止
    if isAggroTargetNull or isAggroTargetChange or isInStopDis then
        self._proxy:SetNpcStopFollow(self._uuid)
        self._proxy:DisableNpcLookAt(self._uuid)
        self._isChasing = false
        return
    end
end

--- 追逐仇恨目标
---@param stopDis number
---@return nil
function XChar8005:ChasingAggroTarget(stopDis)
    -- 仇恨目标是否为空
    if self:GetSkillTarget() == nil or self:GetSkillTarget() == 0 then
        return
    end

    -- 参数类型和是否为空的验证
    if stopDis == nil or type(stopDis) ~= "number" then
        return
    end

    -- 参数合法性验证以及修正
    if stopDis < self._minChaseStopDis then
        stopDis = self._minChaseStopDis
    end

    -- 如果还在追逐流程，则先停止追逐
    if self._isChasing then
        self._proxy:SetNpcStopFollow(self._uuid)
    end

    -- 开始追击
    self._curChaseStopDis = stopDis
    self._curChasingTarUUID = self:GetSkillTarget() or false
    self._isChasing = true
    self._proxy:SetNpcDirectlyFollow(self._uuid, self._curChaseStopDis, 0, false, false, false, 0, false, self._curChasingTarUUID, 45)

    -- 开始时看向追击目标
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._removeLookAtIKMagic, 1, 0, 0)
    self._proxy:DisableNpcLookAt(self._uuid)
    self._proxy:EnableNpcLookAt(self._uuid, self._curChasingTarUUID, "HitCase")
end

--- 初始化：核心战斗系统
---@return nil
function XChar8005:InitCoreCombatSystem()
    self:InitCoreCombatStateControlSystem()
    self:InitCoreCombatSkillCastSystem()
    self:InitCoreCombatInSkillSystem()
    self:InitCoreCombatRectifySystem()
    self:InitCoreCombatCoolDownSystem()

    self._ultraRayLastNpcTime = 0
end

--- 更新：核心战斗系统
---@param dt number
---@return nil
function XChar8005:UpdateCoreCombatSystem(dt)
    -- 特殊大招逻辑
    self:UltraRayUpdateLogic()

    -- 循环轴为nil或长度为0则不执行后续逻辑
    if self._intendSkillSeqs == nil or #self._intendSkillSeqs <= 0 then
        return
    end

    -- 技能CD更新
    self:UpdateCoreCombatCoolDownSystem(dt)

    -- 状态控制系统更新
    self:UpdateCoreCombatStateControlSystem(dt)

    -- Break状态，阻断后续逻辑，防止换端导致Break动作被中断
    local curStateId = self._fightSM:GetCurStateId()
    if curStateId == XChar8005.EFightState.ODBreakStart or curStateId == XChar8005.EFightState.ODBreaking then
        return
    end

    -- 弹刀链惩罚优先处理；等待有效目标和惩罚动作结束期间阻断普通技能轮
    if self:TryCastParryChainPunishment() then
        return
    end

    -- 技能目标不存在，则不允许后续技能筛选逻辑
    if self:GetSkillTarget() == nil or not self._proxy:CheckNpc(self:GetSkillTarget()) then
        return
    end

    -- 检测能否放技能，分情况，如果在技能中，则走连招逻辑，其他状态则直接阻断
    local internalCanCastCheck = self._proxy:CheckCanCastSkill(self._uuid)
    local isInAction = self._proxy:CheckNpcFullActionState(self._uuid, 3, -1)
    if not internalCanCastCheck or isInAction then
        if isInAction then
            self:UpdateCoreCombatInSkillSystem()
        end
        return
    end

    self:UpdateCoreCombatSkillCastSystem()
end

---@return nil
function XChar8005:InitCoreCombatStateControlSystem()
    --- ODBreak事件已触发、等待状态机进入ODBreak；用于阻止同帧部位破坏/普通破韧动作覆盖进入动作。
    self._isODBreakPending = false

    self._odBreakSkill = 8005524
    --- OD Break开始技能ID
    self._odBreakEnterSkill = 8005331
    --- OD Break循环技能ID
    self._odBreakLoopSkill = 8005332
    --- OD Break结束技能ID
    self._odBreakExitSkill = 8005333

    --- OD状态标记
    self._odMarkMagic = 8005911
    --- 移除OD状态标记
    self._odMarkRemoveMagic = 8005912

    --- 破韧技能表-重版（适配多方位破韧受击）
    self._ultraHitSkillSeqHeavy = {
        8005124, -- 前破
        8005128, -- 左破
        8005132, -- 右破
        8005136, -- 后破
    }
    --- 破韧技能表-轻版（适配多方位破韧受击）
    self._ultraHitSkillSeqLight = {
        8005311, -- 前破
        8005314, -- 左破
        8005313, -- 右破
        8005312, -- 后破
    }
    --- 破韧不同角度受击动作的触发角度条件
    self._ultraHitAngleConds = {
        { { -45, 45 } },
        { { -135, -45 } },
        { { 45, 135 } },
        { { -180, -135 }, { 135, 180 } },
    }

    --- 破韧状态的持续时间
    self._breakMagicId = 1000494
    --- 破韧时物理抗性降低的效果
    self._breakPhyDefDownMagic = 8005566
    --- 阻止玩家大招打断BOSS动作的标记buff
    self._immuUltraAbortMagicId = 8005906
    --- 移除：阻止玩家大招打断BOSS动作的标记buff
    self._cancelImmuUltraAbortMagicId = 8005907

    -- 软狂暴机制
    --- 是否启用软狂暴内容
    self._enableSoftFury = false
    --- 战斗时长多少秒后进入软狂暴状态
    self._softFuryTime = 330
    --- 软狂暴时施加给自身的效果表
    self._softFuryMagics = {}
    --- 软狂暴死亡时移除的效果表
    self._softFuryDeadRemoveMagics = {
        8005914,
    }
    --- 软狂暴点名子弹Id
    self._softFuryDropMissileId = 8005181
    --- 软狂暴点名子弹发射Id
    self._softFuryDropMissileLaunchId = 8005072
    --- 软狂暴点名子弹随机offset范围
    self._softFuryDropMissileOffset = { 0, 1.5 }
    --- 软狂暴点名子弹点名频率区间
    self._softFuryDropMissileRate = { 5, 7 }
    --- 软狂暴点名子弹计时器
    self._softFuryDropMissileTimer = 0
    --- 软狂暴点名子弹开始生成延迟
    self._softFuryDropMissileStartDelay = 10

    --- 当前Action释放目标
    self._curActionTarget = false

    --- 弹刀链T位角力请求是否正在等待OnWrestle2Start确认
    self._wrestle2EnterRequestPending = false
    --- 当前等待确认的弹刀技能ActionId
    self._wrestle2EnterRequestSkillId = 0
    --- 请求序号，用于作废旧的超时回调
    self._wrestle2EnterRequestSerial = 0
    --- 角力请求最长确认时间；超时未收到Start则视为当前弹刀失败一次
    self._wrestle2EnterRequestTimeout = 1
    --- 请求失败时若仍需Abort动作，用于忽略该次退出回调的重复结算
    self._wrestle2EnterRequestIgnoreExitSkillId = 0

    --- 当前角力2.0的T位目标；用于异常End时兜底解除目标Magic
    self._wrestle2TargetUUID = false
    --- 当前角力2.0目标是否已解除Magic
    self._wrestle2TargetReleased = true
    --- 当前是否处于角力2.0流程；用于状态保护和部位破坏动作屏蔽
    self._isWrestle2Active = false
    self._isWrestle2Interrupted = false
    self._wrestle2RecoverPending = true
    --- 角力成功后续动作是否已安排到下一帧释放
    self._wrestle2SuccessFollowupScheduled = false
    --- 角力成功后续动作释放失败时的重试次数
    self._wrestle2SuccessFollowupRetryCount = 0
    --- 角力2.0当前是否已开启Punish阶段看向IK
    self._isWrestle2PunishLookAtActive = false

    -- 角力/多人弹刀修正
    --- 角力2.0配置ID
    self._wrestle2Id = self._wrestle2Id or 800501
    --- 是否启用特殊交互（角力/多人弹刀）修正
    self._enableQTEInteractFix = true
    --- 角力修正半径范围
    self._wrestleSafeRadius = 16
    --- 多人弹刀修正半径范围
    self._multiParrySafeRadius = 19

    -- 一些通用的效果ID
    self._rHandReflectParticle = 8005003
    self._lHandReflectParticle = 8005002
    self._lightReflectSlomo = 8005004
    self._heavyReflectSlomo = 8005005
    self._lookAtIKMagic = 8005965
    self._removeLookAtIKMagic = 8005966

    -- 初始化韧性OD系统
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
    self._proxy:SetNpcOverDriveActive(self._uuid, true)
end

---@param dt number
---@return nil
function XChar8005:UpdateCoreCombatStateControlSystem(dt)
    -- 狂暴点名子弹逻辑
    local isFury = self._bb:GetSyncVarLocal(self._syncKeys.isFury)
    if isFury then
        -- Break期间不落雷
        if self._fightSM:GetCurStateId() == XChar8005.EFightState.ODBreakStart or self._fightSM:GetCurStateId() == XChar8005.EFightState.ODBreaking then
            return
        end

        if self._softFuryDropMissileTimer <= 0 and self:GetSkillTarget() ~= nil then
            -- 重置计时器
            self._softFuryDropMissileTimer = self._proxy:RandomFloat(self._softFuryDropMissileRate[1], self._softFuryDropMissileRate[2])

            -- 随机落点后发射
            for k, player in ipairs(self._proxy:GetPlayerNpcList()) do
                local targetX, targetY, targetZ = self._proxy:GetNpcPositionOptimise(player)
                local xOffset = self._proxy:Random(-100, 100) * self._softFuryDropMissileOffset[1] / 100
                local zOffset = self._proxy:Random(-100, 100) * self._softFuryDropMissileOffset[2] / 100
                targetX, targetY, targetZ = targetX + xOffset, targetY + 0.2, targetZ + zOffset
                self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._softFuryDropMissileLaunchId, self._softFuryDropMissileId, targetX, targetY, targetZ, targetX, targetY, targetZ, 1)
            end
        end
        self._softFuryDropMissileTimer = self._softFuryDropMissileTimer - dt
    end
end

--- 根据伤害来源角色位置，播放对应的破韧动作
---@param srcId number
---@param isHeavy boolean
---@return nil
function XChar8005:CastUltraHitBySrcPos(srcId, isHeavy)
    -- 异常情况排除，nil和空table的情况
    if self._ultraHitSkillSeqHeavy == nil or self._ultraHitSkillSeqLight == nil or #self._ultraHitSkillSeqHeavy <= 0 or #self._ultraHitSkillSeqLight <= 0 or self._ultraHitAngleConds == nil or #self._ultraHitAngleConds <= 0 then
        return
    end

    -- 来源不存在
    if not self._proxy:CheckNpc(srcId) then
        return
    end

    -- 默认用第一个
    local resultSkillIdx = 1

    -- 根据角度细化选择破韧技，选不到就用默认的
    if #self._ultraHitSkillSeqHeavy == #self._ultraHitAngleConds then
        for i = 1, #self._ultraHitAngleConds do
            if self:IsTarSatisfyAngleCond(srcId, self._ultraHitAngleConds[i]) then
                resultSkillIdx = i
            end
        end
    end

    local resultSkillId = self._ultraHitSkillSeqLight[resultSkillIdx]
    if isHeavy then
        resultSkillId = self._ultraHitSkillSeqHeavy[resultSkillIdx]
    end

    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastAction(self._uuid, resultSkillId)
end

---@param isQTE boolean
---@return nil
function XChar8005:CastBreakSkill(isQTE)
    self._proxy:AbortAction(self._uuid, true)
    if isQTE then
        self._proxy:CastAction(self._uuid, 8005522)
    else
        self._proxy:CastAction(self._uuid, 8005125)
    end
end

---@return nil
function XChar8005:InitCoreCombatSkillCastSystem()
    -- 战斗: 技能
    -- 关于修正：因为目前修正只考虑正向释放的攻击性技能，像例如吼叫或者背后攻击，是不会专门修正的
    -- 关于距离条件：格式为 { 最小距离，最大距离 }
    --- 存储技能信息，其中 [技能序号] = {CD, 转阶段是否重置CD, 是否允许修正, 距离条件, 角度条件, CD黑板键}
    self._skillInfos = {
        [8005011] = { -- OD吼
            huge,
            true,
            false,
            {},
            {},
            8005501,
        },
        [8005012] = { -- 入战吼
            huge,
            false,
            false,
            {},
            {},
            8005502,
        },
        [8005013] = { -- 入战吼·真
            huge,
            false,
            false,
            {},
            {},
            8005503,
        },
        [8005014] = {
            0,
            true,
            true,
            {},
            {},
            8005504,
        },
        [8005030] = { -- 二连小前咬
            0,
            true,
            true,
            { 8, 12 },
            { { -60, 60 } },
            8005505,
        },
        [8005031] = { -- 右扫爪+拍地板
            0,
            true,
            true,
            { 8, 12 },
            { { -60, 60 } },
            8005506,
        },
        [8005032] = { -- 黄圈右扫爪
            0,
            true,
            true,
            { 8, 14 },
            { { -90, 60 } },
            8005507,
        },
        [8005035] = { -- 黄圈左扫爪
            0,
            true,
            true,
            { 8, 14 },
            { { -60, 90 } },
            8005508,
        },
        [8005037] = { -- 黄圈左扫爪 + 起飞砸地（占位）
            0,
            true,
            true,
            { 4, 14 },
            { { -60, 90 } },
            8005509,
        },
        [8005033] = { -- 身后二连甩尾
            0,
            true,
            false,
            { 6, 12 },
            { { -180, -120 }, { 120, 180 } },
            8005510,
        },
        [8005034] = { -- 后撤开炮
            0,
            true,
            true,
            { 4, 14 },
            { { -60, 60 } },
            8005511,
        },
        [8005038] = { -- 左刺
            0,
            true,
            true,
            { 8, 18 },
            { { -55, 55 } },
            8005512,
        },
        [8005039] = { -- 左右刺
            0,
            true,
            true,
            { 8, 17.5 },
            { { -55, 55 } },
            8005513,
        },
        [8005036] = { -- 龙车
            0,
            true,
            true,
            { 6, 30 },
            { { -55, 55 } },
            8005514,
        },
        [8005040] = { -- 龙车+起飞砸地
            0,
            true,
            true,
            { 6, 12 },
            { { -55, 55 } },
            8005515,
        },
        [8005045] = { -- 龙车+起飞失败
            0,
            true,
            true,
            { 6, 12 },
            { { -55, 55 } },
            8005516,
        },
        [8005041] = { -- 浮游炮射击
            0,
            true,
            true,
            { 0, 20 },
            { { -55, 55 } },
            8005517,
        },
        [8005042] = { -- 小喷火
            0,
            true,
            true,
            { 8, 12 },
            { { -45, 45 } },
            8005518,
        },
        [8005043] = { -- 大喷火
            0,
            true,
            true,
            { 8, 25 },
            { { -55, 55 } },
            8005519,
        },
        [8005046] = { -- 蓄力跳砸
            0,
            true,
            true,
            { 14, 35 },
            { { -55, 55 } },
            8005520,
        },
        [8005047] = { -- 喷气起飞冲地
            0,
            true,
            true,
            { 6, 25 },
            { { -55, 55 } },
            8005521,
        },
        [8005048] = { -- 演出落地招 - 临时
            0,
            true,
            true,
            {},
            {},
            8005522,
        },
        [8005051] = { -- 横扫口爆
            0,
            true,
            true,
            { 7, 14 },
            { { -55, 55 } },
            8005523,
        },
        [8005055] = { -- 飞天轰炸
            huge,
            true,
            false,
            {},
            {},
            8005524,
        },
        [8005505] = { -- 多人弹刀技能
            160,
            false,
            true,
            { 7, 14 },
            { { -55, 55 } },
            8005525,
        },
        [8005514] = {
            0,
            true,
            true,
            { 14, 35 },
            { { -55, 55 } },
            8005526,
        },
        [8005296] = {
            0,
            true,
            true,
            { 4, 14 },
            { { -60, 60 } },
            8005527,
        },
        [8005298] = { -- DPS Check
            huge,
            true,
            false,
            {},
            {},
            8005528,
        },
        [8005299] = {
            0,
            true,
            true,
            {},
            {},
            8005529,
        },
        [8005300] = {
            0,
            true,
            true,
            {},
            {},
            8005530,
        },
        [8005315] = { -- 入场动作
            huge,
            false,
            false,
            {},
            {},
            8005531,
        },
        [8005518] = { -- 全场喷火
            huge,
            true,
            false,
            {},
            {},
            8005532,
        },
        [8005301] = {
            huge,
            true,
            false,
            {},
            {},
            8005533,
        },
        [8005321] = {
            0,
            true,
            true,
            { 4, 14 },
            { { -90, 60 } },
            8005534,
        },
        [8005322] = {
            0,
            true,
            true,
            { 14, 30 },
            { { -60, 60 } },
            8005535,
        },
        [8005323] = {
            0,
            true,
            true,
            { 6, 14 },
            { { -60, 90 } },
            8005536,
        },
        [8005324] = {
            0,
            true,
            true,
            { 6, 30 },
            { { -55, 55 } },
            8005537,
        },
        [8005325] = {
            0,
            true,
            true,
            { 8, 17.5 },
            { { -55, 55 } },
            8005538,
        },
        [8005326] = {
            0,
            true,
            true,
            { 0, 20 },
            { { -55, 55 } },
            8005539,
        },
        [8005525] = {
            0,
            true,
            true,
            { 7, 14 },
            { { -90, 60 } },
            8005540,
        },
        [8005530] = {
            160,
            true,
            true,
            { 8, 24 },
            { { -50, 120 } },
            8005541, --连续火球
        },
        [8005531] = {
            160,
            true,
            true,
            { 8, 25 },
            { { -55, 55 } },
            8005542, --认真吐火
        },
        [8005532] = {
            160,
            true,
            true,
            { 8, 14 },
            { { -55, 55 } },
            8005544, --认真下砸
        },
        [8005534] = {
            160,
            true,
            true,
            {},
            {},
            8005543, --认真龙吼
        },
        [8005538] = {
            0,
            true,
            true,
            { 8, 14 },
            { { -55, 55 } },
            8005545, --角力失败
        },
    }
    -- 每个技能组里存储多个技能，每个里面包含{技能索引, 释放权重, 优先级}
    -- 【释放权重】 在有多个技能可以释放时，权重决定选择哪个的概率高一些
    --- 技能并行群组
    self._skillGroup = {
        -- 1号轴普通阶段
        [1] = { { 8005011, 1, 1 } }, -- OD吼
        [2] = { { 8005012, 1, 1 } }, -- 入战吼
        [3] = { { 8005030, 1, 1 } }, -- 二连前咬
        [4] = { { 8005031, 1, 1 } }, -- 右扫爪+拍地板
        [5] = { { 8005032, 1, 1 } }, -- 黄圈右扫
        [6] = { { 8005033, 1, 1 } }, -- 身后二连甩尾
        [7] = { { 8005034, 1, 1 }, { 8005322, 1, 1 } }, -- 开炮（近距离后撤喷，远距离原地喷）
        [8] = { { 8005035, 1, 1 } }, -- 黄圈左扫
        [9] = { { 8005036, 1, 1 } }, -- 龙车
        [10] = { { 8005037, 1, 1 } }, -- 黄圈扫+砸地
        [11] = { { 8005038, 1, 1 } }, -- 左刺
        [12] = { { 8005039, 1, 1 } }, -- 左右刺
        [13] = { { 8005040, 1, 1 } }, -- 龙车+起飞砸地
        [14] = { { 8005041, 1, 1 } }, -- 浮游炮射击
        [15] = { { 8005042, 1, 1 } }, -- 小喷火
        [16] = { { 8005043, 1, 1 } }, -- 大喷火
        [17] = { { 8005046, 1, 1 } }, -- 蓄力跳砸
        [18] = { { 8005047, 1, 1 } }, -- 喷气起飞冲地
        [19] = { { 8005051, 1, 1 } }, -- 横扫口爆
        [20] = { { 8005055, 1, 1 } }, -- 飞天轰
        [21] = { { 8005505, 1, 1 } }, -- ！多人弹刀技能！
        [22] = { { 8005013, 1, 1 } }, -- 软狂暴吼
        [23] = { { 8005036, 1, 1 }, { 8005033, 1, 1 } }, -- 龙车(50%) or 二连前咬(50%)
        [24] = { { 8005032, 1, 1 }, { 8005035, 1, 1 } }, -- 黄圈左扫(50%) or 黄圈右扫(55%)
        [25] = { { 8005046, 1, 1 }, { 8005039, 3, 1 } }, -- 蓄力跳砸(25%) or 左右刺(75%)
        [26] = { { 8005514, 1, 1 } },
        [27] = { { 8005298, 1, 1 } }, -- DPS CHECK
        [28] = { { 8005296, 1, 1 } }, -- 小挥爪
        [29] = { { 8005048, 1, 1 } }, -- 演出落地招 - 临时
        [30] = { { 8005518, 1, 1 } }, -- 全场喷火
        [31] = { { 8005315, 1, 1 } }, -- 入场动作
        [32] = { { 8005301, 1, 1 } }, -- 临时喷火（直播素材）
        [33] = { { 8005321, 1, 1 } },
        [34] = { { 8005322, 1, 1 } }, -- 原地火球
        [35] = { { 8005323, 1, 1 } },
        [36] = { { 8005324, 1, 1 } }, -- 长前摇龙车
        [37] = { { 8005325, 1, 1 } },
        [38] = { { 8005326, 1, 1 } },
        [39] = { { 8005525, 1, 1 } },
        [40] = { { 8005530, 1, 1 } }, -- 新弹刀判定技能1
        [41] = { { 8005531, 1, 1 } }, -- 新弹刀判定技能2
        [42] = { { 8005532, 1, 1 } }, -- 新弹刀判定技能3
        [43] = { { 8005534, 1, 1 } }, -- 新弹刀链起手演出（无弹刀判定）
        [44] = { { 8005538, 1, 1 } }, -- 惩罚技能
    }
    -- 每个战斗循环里面细分为普通状态技能轴和OD状态技能轴，每个里面存储了技能组释放序列
    -- 格式为 { 技能组ID，点名概率 }
    --- 期望技能轴，按照顺序执行循环
    self._intendSkillSeqs = {
        [1] = {
            [1] = {
                { 9, 0 }, -- 龙车
                { 3, 0 }, -- 二连前咬
                { 24, 0 }, -- 黄圈左扫(50%) or 黄圈右扫(50%)
                { 28, 0 }, -- 小挥爪
                { 4, 0 }, -- 右扫爪+拍地板
                { 19, 0 }, -- 横扫扇形爆破
                { 11, 0 }, -- 左刺
                { 7, 0 }, --  吐火球
                { 43, 0 }, -- 新弹刀链起手演出
                { 40, 0 }, -- 新弹刀判定技能1
                { 41, 0 }, -- 新弹刀判定技能2
                { 42, 0 }, -- 新弹刀判定技能3
            },
            [2] = {
                { 1, 0 }, -- OD吼
                { 9, 0 }, -- 龙车
                { 12, 0 }, -- 左右刺
                { 30, 0 }, -- 全场三连喷火
                { 14, 0 }, -- 浮游炮射击
                { 16, 0 }, -- 大喷火
                { 28, 0 }, -- 小挥爪
                { 10, 0 }, -- 黄圈扫+砸地
                { 7, 0 }, --  吐火球
            },
        },
        [2] = {
            [1] = {
                { 3, 0 }, -- 二连前咬
                { 24, 0 }, -- 黄圈左扫(50%) or 黄圈右扫(50%)
                { 15, 0 }, -- 小喷火
                { 19, 0 }, -- 横扫扇形爆破
                { 12, 0 }, -- 左右刺
                { 28, 0 }, -- 小挥爪
                { 4, 0 }, -- 右扫爪+拍地板
                { 43, 0 }, -- 新弹刀链起手演出
                { 40, 0 }, -- 新弹刀判定技能1
                { 41, 0 }, -- 新弹刀判定技能2
                { 42, 0 }, -- 新弹刀判定技能3
            },
            [2] = {
                { 1, 0 }, -- OD吼
                { 16, 0 }, -- 大喷火
                { 27, 0 }, -- DPS检测
                { 4, 0 }, -- 右扫爪+拍地板
                { 10, 0 }, -- 黄圈扫+砸地
                { 14, 0 }, -- 浮游炮射击
                { 3, 0 }, -- 二连前咬
                { 7, 0 }, --  吐火球
                { 17, 0 }, -- 蓄力跳砸
                { 28, 0 }, -- 小挥爪
            },
        },
        [3] = {
            [1] = {
                { 22, 0 },
                { 9, 0 }, -- 龙车长连段
                { 30, 0 }, -- 全场三连喷火
                { 16, 0 }, -- 大喷火
                { 15, 0 }, -- 小喷火
                { 16, 0 }, -- 大喷火
                { 19, 0 }, -- 横扫扇形爆破
            },
            [2] = {
                { 1, 0 },
                { 22, 0 },
                { 30, 0 }, -- 全场三连喷火
                { 16, 0 }, -- 大喷火
                { 15, 0 }, -- 小喷火
                { 9, 0 }, -- 龙车长连段
                { 16, 0 }, -- 大喷火
                { 19, 0 }, --  横扫扇形爆破
            },
        },
    }
    --- 循环轴列表（不在该列表内的轴不会循环执行，例如软狂暴所使用的[3]号轴不在该表，则不会在正常战斗循环时出现）
    self._skillSeqLoopKeys = {
        [1] = 1,
        [2] = 2,
    }

    -- OD满但本轮普通轴尚未触发弹刀链时，临时切换到该完整链。
    -- 43只负责起手演出，实际弹刀判定与结果统计仍由40/41/42处理。
    self._forcedParryChainSeq = {
        { 43, 0 },
        { 40, 0 },
        { 41, 0 },
        { 42, 0 },
    }

    --- 当前技能轴
    self._curSkillSeq = false
    --- 技能计时器
    self._skillTimer = 0

    -- 战斗：烦躁技能（一定次数放不出技能后强制执行的技能）
    --- 最大烦躁值
    self._maxRectifyIrritation = 10
    --- 当前耐心值
    self._curRectifyIrritation = 0
    --- 角度修正的烦躁增长值表
    self._angleRectifyCostTable = {
        [1] = 2,
        [2] = 2,
        [3] = 2,
        [4] = 2,
        [5] = 2,
        [6] = 2,
        [7] = 2,
    }
    --- 距离修正的烦躁增长值表
    self._disRectifyCostTable = {
        [1] = 2,
        [2] = 2,
        [3] = 2,
    }
    -- 无视除了CD以外的所有技能条件强制释放一个，如果全在CD就随机选一个放
    -- 里面基本放的都是全方位可用的技能，并且强力技能居多
    -- 如果玩家拉修正太多，就会触发这些技能，因为这些技能本来就在轴里，所以会导致一些乱轴（惩罚机制）
    --- 烦躁后的技能ID表
    self._irritationSkills = {
        8005034,
        8005036,
        8005037,
    }

    --- 战斗中心
    self._battleSceneCenter = { x = 60, y = 2, z = 60 }
    --- 战斗安全范围X
    self._battlePosLimitX = { 30, 90 }
    --- 战斗安全范围Y
    self._battlePosLimitZ = { 30, 90 }
    --- 战斗场景大小
    self._battleAreaHalfSize = { x = 50, y = 0, z = 50 }

    -- 大招：随机激光（固定间隔刷出随机位置的激光）
    --- 大招激光频率随机间隔
    self._ultraRayIntervalRange = { 1, 1.2 }
    --- 大招激光频率
    self._ultraRayInterval = 0
    --- 大招激光频率计时器
    self._ultraRayIntervalTimer = 0
    --- 大招激光对于玩家的随机偏移
    self._ultraRayPosOffsetRange = { 12, 12 }
    --- 大招激光选择玩家为目标的概率（否则选择随机点）
    self._ultraRayPickPlayerPossibility = 0.9
    --- 大招激光随机点范围
    self._ultraRayRandomPosRange = { 40, 40 }
    --- 大招激光持续时间计时器
    self._ultraRayTimer = 0
    --- 大招激光开始延迟（从技能释放开始计算） 5.4
    self._ultraRayStartTime = 2.8
    --- 大招激光停止时间
    self._ultraRayStopTime = 10
    --- 是否在大招激光的流程中
    self._isUltraRayStart = false
    --- 大招激光子弹发射ID
    self._ultraRayMissileLaunchId = 8005072
    --- 大招激光子弹ID
    self._ultraRayMissileId = 8005072
    --- 是否中途拉过镜头了
    --- 中途拉镜延迟
    self._ultraCameraModifyDelay = 4

    -- 大招：群集激光（同时出现大量落雷激光，同时落地）
    --- 浮游炮泊松盘采样计时器
    self._ultraPoissonDiskTimer = 0
    --- 执行一次泊松盘采样的时间
    self._ultraPoissonDiskInterval = 4.5
    self._ultraPoissonDiskPerTimer = 0
    self._ultraPoissonDiskPerInterval = 0
    self._ultraPoissonDiskPerCount = 0
    self._ultraPoissonDiskPoints = {}
    self._ultraPoissonDiskWidth = 80
    self._ultraPoissonDiskHeight = 80
    self._ultraPoissonDiskRadius = 22

    -- DPS检测护盾受击频率控制
    --- DPS检测受击特效最小间隔
    self._ultraDpsCheckHitEffectMinInterval = 0.2
    --- DPS检测受击特效间隔计时器
    self._ultraDpsCheckHitEffectTimer = 0
    --- DPS检测护盾值magic
    self._ultraDpsCheckProtectorMagic = 8005551

    -- 弹刀技能列表
    self._counterSkills = {
        8005032,
        8005035,
        8005037,
        8005038,
        8005039,
        8005046,
    }
    -- 常规危险技能列表
    self._powerfulSkills = {
        8005041,
        8005043,
        8005051,
    }
    -- 角力联弹技能列表
    self._multiQTESkills = {
        8005505,
    }
end

--- 正式进入弹刀链惩罚等待流程；首次进入前添加惩罚准备Magic。
---@return nil
function XChar8005:BeginParryChainPunishment()
    self._proxy:SetBossMechanismPoints(self._uuid, false, 0)
    if self._bb:GetSyncVarLocal(self._syncKeys.parryChainPunishState) == 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005977, 1, 0, 0)
    end
    self._bb:SetSyncVar(self._syncKeys.parryChainPunishState, 1)
end

---@return boolean
function XChar8005:TryCastParryChainPunishment()
    local punishState = self._bb:GetSyncVarLocal(self._syncKeys.parryChainPunishState)
    if punishState == 0 then
        return false
    end

    if punishState == 1 then
        local targetId = self:GetSkillTarget()
        if targetId == nil or targetId == 0 or not self._proxy:CheckNpc(targetId) then
            return true
        end

        local canCastSkill = self._proxy:CheckCanCastSkill(self._uuid)
        local isInAction = self._proxy:CheckNpcFullActionState(self._uuid, 3, -1)
        if canCastSkill and not isInAction then
            -- 单次8005538作为失败惩罚，结束或被打断后由退出回调结算。
            self._bb:SetSyncVar(self._syncKeys.parryChainPunishState, 2)
            if not self._proxy:CastActionToTarget(self._uuid, 8005538, targetId) then
                -- 释放失败时保留待惩罚状态，下一次空闲时重试。
                self._bb:SetSyncVar(self._syncKeys.parryChainPunishState, 1)
            end
        end
    end

    return true
end

---@return nil
function XChar8005:UpdateCoreCombatSkillCastSystem()
    -- 如果正在追逐，则不执行技能判断
    if self._isChasing then
        return
    end

    if not self._curSkillSeq or #self._curSkillSeq <= 0 then
        return
    end

    -- 先取得当前技能组；弹刀链专用目标会在通用插入技能检查后再锁定。
    local nextSeqIdx = self._bb:GetSyncVarLocal(self._syncKeys.nextSeqIdx)
    local nextSeqInfo = self._curSkillSeq[nextSeqIdx]
    if nextSeqInfo == nil then
        return
    end
    local skillGroupIdx = nextSeqInfo[1]

    -- 自定义技能逻辑，如果筛选出了技能，则不执行后续的筛选逻辑
    if self:CustomSelectSkillLogic() then
        return
    end

    -- 烦躁技能
    if #self._irritationSkills >= 0 and self._curRectifyIrritation >= self._maxRectifyIrritation then
        local irritationSkills = self._irritationSkills
        if self:IsParryChainTargetGroup(skillGroupIdx) then
            -- 弹刀链修正照常累积烦躁，但触发烦躁技能时只使用龙车。
            irritationSkills = PARRY_CHAIN_IRRITATION_SKILLS
        end

        local validIrritationSkills = _validIrritationSkills
        for key in pairs(validIrritationSkills) do
            validIrritationSkills[key] = nil
        end
        local idx = 1
        for k, skillId in ipairs(irritationSkills) do
            local curCdTimer = 0
            if self._skillInfos[skillId][1] > 0 then
                curCdTimer = self._bb:GetSyncVarLocal(self._skillInfos[skillId][6])
            end
            if curCdTimer == nil then
                curCdTimer = 0
            end
            if curCdTimer <= 0 then
                validIrritationSkills[idx] = skillId
                idx = idx + 1
            end
        end

        if #validIrritationSkills == 0 then
            validIrritationSkills = irritationSkills
        end

        --math.randomseed(os.time())
        local randomSkillId = self:GetValueByListRandom(validIrritationSkills)

        -- 释放烦躁技能，重置烦躁值
        self._parryChainSkillTarget = false
        self._parryChainPreparedGroupId = false
        self:CastRegularSkill(randomSkillId)
        self._curRectifyIrritation = 0

        return
    end

    -- 确定弹刀链专用目标，确保角度、距离修正和最终释放使用同一目标。
    self:PrepareParryChainSkillTarget(skillGroupIdx)

    local validSkillEleKeys, validSkillEleIdx = _validSkillEleKeys, 1
    local rotRecEleTotalWeight, rotRecEleKeys, rotRecEleIdx = 0, _rotRecEleKeys, 1
    local posRecEleTotalWeight, posRecEleKeys, posRecEleIdx = 0, _posRecEleKeys, 1
    for key in pairs(validSkillEleKeys) do
        validSkillEleKeys[key] = nil
    end
    for key in pairs(rotRecEleKeys) do
        rotRecEleKeys[key] = nil
    end
    for key in pairs(posRecEleKeys) do
        posRecEleKeys[key] = nil
    end
    for key, skillGroupEle in ipairs(self._skillGroup[skillGroupIdx]) do
        local skillId, skillWeight = skillGroupEle[1], skillGroupEle[2]
        local intendSkillInfo = self._skillInfos[skillId]
        local cd = intendSkillInfo[1]
        local allowRectify = intendSkillInfo[3]
        local disCond = intendSkillInfo[4]
        local angleCond = intendSkillInfo[5]
        local syncKey = intendSkillInfo[6]
        -- CD检测，如果还在冷却就不管了

        local curCDTimer = 0
        if cd > 0 then
            curCDTimer = self._bb:GetSyncVarLocal(syncKey)
        end
        if curCDTimer == nil then
            curCDTimer = 0
        end
        if curCDTimer <= 0 then
            -- 角度检测，是否能释放当前技能(如果长度为0，则说明无视角度条件)
            local isSatisfyAngle = true
            if #angleCond ~= 0 then
                isSatisfyAngle = self:IsTarSatisfyAngleCond(self:GetSkillTarget(), angleCond)
            end

            -- 距离检测，是否能释放当前技能(如果长度为0，则说明无视距离条件)
            local isSatisfyDis = true
            if #disCond ~= 0 then
                local curDisToTar = self._proxy:CalcNpcDistance(self._uuid, self:GetSkillTarget())
                isSatisfyDis = curDisToTar >= disCond[1] and curDisToTar <= disCond[2]
            end
            if isSatisfyAngle then
                if isSatisfyDis then
                    validSkillEleKeys[validSkillEleIdx] = key
                    validSkillEleIdx = validSkillEleIdx + 1
                else
                    if allowRectify then
                        posRecEleKeys[posRecEleIdx] = key
                        posRecEleIdx = posRecEleIdx + 1
                        posRecEleTotalWeight = posRecEleTotalWeight + skillWeight
                    end
                end
            else
                if allowRectify then
                    rotRecEleKeys[rotRecEleIdx] = key
                    rotRecEleIdx = rotRecEleIdx + 1
                    rotRecEleTotalWeight = rotRecEleTotalWeight + skillWeight
                end
            end
        end
    end

    --math.randomseed(os.time())
    -- 获取0-1的随机数，设立公用的权重计数器，权重锚点
    local randomFloat = self._proxy:Random(1, 100) / 100
    local weightSum = 0
    local weightAnchor = 0

    -- 有可以释放的技能
    if #validSkillEleKeys > 0 then
        -- 提取其中优先级最高的列表
        local highPrioritySkillEleKeys = _highPrioritySkillEleKeys
        for key in pairs(highPrioritySkillEleKeys) do
            highPrioritySkillEleKeys[key] = nil
        end
        local curHighestPriority = -99999
        local curHighPrioritySkillEleKeyIdx = 1
        local highPriorityTotalWeight = 0
        for idx, key in ipairs(validSkillEleKeys) do
            local skillGroupEle = self._skillGroup[skillGroupIdx][key]
            if skillGroupEle[3] >= curHighestPriority then
                if skillGroupEle[3] > curHighestPriority then
                    for key in pairs(highPrioritySkillEleKeys) do
                        highPrioritySkillEleKeys[key] = nil
                    end
                    curHighestPriority = skillGroupEle[3]
                end
                highPrioritySkillEleKeys[curHighPrioritySkillEleKeyIdx] = key
                curHighPrioritySkillEleKeyIdx = curHighPrioritySkillEleKeyIdx + 1
                highPriorityTotalWeight = highPriorityTotalWeight + skillGroupEle[2]
            end
        end

        weightAnchor = randomFloat * highPriorityTotalWeight
        -- 遍历所有可释放技能
        for idx, key in ipairs(highPrioritySkillEleKeys) do
            local skillGroupEle = self._skillGroup[skillGroupIdx][key]
            -- 每次遍历更新权重计数器
            weightSum = weightSum + skillGroupEle[2]
            -- 当权重计数器超过锚点时，说明是目标技能，开始释放
            if weightSum >= weightAnchor then
                local skillId = skillGroupEle[1]

                -- 更新索引，释放技能，更新冷却
                self._bb:SetSyncVar(self._syncKeys.curSeqIdx, self._bb:GetSyncVarLocal(self._syncKeys.nextSeqIdx))
                self:CastRegularSkill(skillId)

                self:IncreNextSqrIdx(#self._curSkillSeq)
                -- 跳出循环
                break
            end
        end
        -- 返回，流程结束
        return
    end

    -- 有可以修正角度的技能
    if #rotRecEleKeys > 0 then
        -- 当前仅按目标方向修正朝向，不根据具体技能调整为背向或侧向。
        self:TryRectifyRot()
        return
    end
    if #posRecEleKeys > 0 then
        -- 类似上面按照权重选技能，这里用权重选一个技能来修正距离
        weightAnchor = randomFloat * posRecEleTotalWeight
        -- 遍历所有可释放技能
        for i = 1, #posRecEleKeys do
            local skillGroupEle = self._skillGroup[skillGroupIdx][i]
            -- 每次遍历更新权重计数器
            weightSum = weightSum + skillGroupEle[2]

            -- 当权重计数器超过锚点时，说明是目标技能，选择它的参数进行修正
            if weightSum >= weightAnchor then
                local intendSkillInfo = self._skillInfos[skillGroupEle[1]]
                local disCond = intendSkillInfo[4]

                -- 看看是不是距离过近，传参修正
                local curDisToTar = self._proxy:CalcNpcDistance(self._uuid, self:GetSkillTarget())
                local isTooClose = curDisToTar <= disCond[1]
                self:TryRectifyPos(isTooClose, curDisToTar, disCond[1], disCond[2])
            end
        end
        return
    end

    -- 剩下来的说明在CD里，没救了，啥都不放直接跳过这个技能
    self:IncreNextSqrIdx(#self._curSkillSeq)
end

--- 推进至下一个技能序号
---@param seqLength number
---@return nil
function XChar8005:IncreNextSqrIdx(seqLength)
    local newNextSeqIdx = self._bb:GetSyncVarLocal(self._syncKeys.nextSeqIdx) + 1
    if newNextSeqIdx > seqLength then
        newNextSeqIdx = 1
    end
    self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, newNextSeqIdx)

    -- 处理点名
    local pickPossibility = self._curSkillSeq[newNextSeqIdx][2]
    local isPick = (self._proxy:Random(0, 100) / 100) < pickPossibility
    if isPick then
        -- 对仇恨目标外随机点名
        local playerIds = self._proxy:GetPlayerNpcList()
        if #playerIds == 0 then
            self._curPickingTarUUID = false
        else
            self._curPickingTarUUID = self:GetValueByListRandom(playerIds) or false
        end
    else
        -- 取消点名
        self._curPickingTarUUID = false
    end
end

---@param skillId number
---@return boolean
function XChar8005:IsParryChainSkill(skillId)
    return skillId == 8005530 or skillId == 8005531 or skillId == 8005532
end

--- 自然结束也会通过Abort离开技能状态，不能仅凭退出事件的isAbort判定失败是否有效。
---@return nil
function XChar8005:UpdateParryChainSkillCompletion()
    if not self._bb:GetSyncVarLocal(self._syncKeys.parryChainActive) then
        return
    end

    local skillId = self._bb:GetSyncVarLocal(self._syncKeys.curActionId)
    if self:IsParryChainSkill(skillId) and self._bb:GetSyncVarLocal(self._syncKeys.parryChainCompletedActionId) ~= skillId and self._proxy:CheckNpcCurrentAction(self._uuid, skillId) and self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        self._bb:SetSyncVar(self._syncKeys.parryChainCompletedActionId, skillId)
    end
end

---@return nil
function XChar8005:EnsureParryChainResilienceLocked()
    if not self._proxy:CheckBuffByKind(self._uuid, 1000467) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
    end
    if not self._proxy:CheckBuffByKind(self._uuid, 1000469) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000469, 1, 0, 0)
    end
end

---@return nil
function XChar8005:UnlockParryChainResilience()
    self:UnlockGameplayState(false, true, true, false, false, false)
end

---@param skillGroupId number
---@return boolean
function XChar8005:IsParryChainTargetGroup(skillGroupId)
    return skillGroupId == 43 or skillGroupId == 40 or skillGroupId == 41 or skillGroupId == 42
end

---@param playerId number
---@return boolean
function XChar8005:IsAvailableParryChainTarget(playerId)
    return self._proxy:CheckNpc(playerId)
        and not self._proxy:IsNpcDead(playerId)
        and not self._proxy:CheckNpcIsDisconnect(playerId)
        and not self._proxy:CheckNpcFullActionState(playerId, Death, -1)
        and not self._proxy:CheckNpcFullActionState(playerId, Revive, -1)
        and not self._proxy:CheckNpcFullActionState(playerId, Dying, -1)
end

--- 场上存在存活、未断线且不处于死亡、濒死或复活状态的T位。
---@return boolean
function XChar8005:HasTankPlayer()
    for _, playerId in ipairs(self._proxy:GetPlayerNpcList()) do
        if self:IsAvailableParryChainTarget(playerId) and self:IsPlayerTank(playerId) then
            return true
        end
    end
    return false
end

--- 有可参与的T位时保留三段角力机会；无T位时按非T成功次数计算失败阈值。
---@return number
function XChar8005:GetParryChainFailThreshold()
    if self:HasTankPlayer() then
        return PARRY_CHAIN_STAGE_COUNT
    end
    return PARRY_CHAIN_STAGE_COUNT - self._wrestle2NonTParryCount + 1
end

---@param playerId number
---@return boolean
function XChar8005:IsParryChainTargetRecorded(playerId)
    return playerId == self._bb:GetSyncVarLocal(self._syncKeys.parryChainTarget43)
        or playerId == self._bb:GetSyncVarLocal(self._syncKeys.parryChainTarget40)
        or playerId == self._bb:GetSyncVarLocal(self._syncKeys.parryChainTarget41)
        or playerId == self._bb:GetSyncVarLocal(self._syncKeys.parryChainTarget42)
end

---@param requireUnrecorded boolean
---@return number|nil
function XChar8005:GetNearestAliveParryChainTarget(requireUnrecorded)
    local nearestTarget = nil
    local nearestDistance = huge

    for _, playerId in ipairs(self._proxy:GetPlayerNpcList()) do
        if self:IsAvailableParryChainTarget(playerId) and (not requireUnrecorded or not self:IsParryChainTargetRecorded(playerId)) then
            local distance = self._proxy:CalcNpcDistance(self._uuid, playerId)
            if distance < nearestDistance then
                nearestTarget = playerId
                nearestDistance = distance
            end
        end
    end

    return nearestTarget
end

---@param skillGroupId number
---@return nil
function XChar8005:PrepareParryChainSkillTarget(skillGroupId)
    if not self:IsParryChainTargetGroup(skillGroupId) then
        self._parryChainSkillTarget = false
        self._parryChainPreparedGroupId = false
        return
    end

    local shouldSelectNewTarget = (skillGroupId == 41 or skillGroupId == 42) and not self:HasTankPlayer()

    -- 43和40正常索敌；场上存在T位时，41和42也保持正常索敌。
    if not shouldSelectNewTarget then
        -- 已经为本段41/42锁定目标后，即使T位中途加入，也保持本段目标不变。
        if (skillGroupId == 41 or skillGroupId == 42) and self._parryChainPreparedGroupId == skillGroupId and self._parryChainSkillTarget and self:IsAvailableParryChainTarget(self._parryChainSkillTarget) then
            return
        end
        self._parryChainPreparedGroupId = skillGroupId
        self._parryChainSkillTarget = false
        return
    end

    -- 同一段在角度/距离修正期间保持目标不变。
    if
        self._parryChainPreparedGroupId == skillGroupId
        and self._parryChainSkillTarget
        and self._proxy:CheckNpc(self._parryChainSkillTarget)
        and not self._proxy:IsNpcDead(self._parryChainSkillTarget)
        and not self._proxy:CheckNpcIsDisconnect(self._parryChainSkillTarget)
    then
        return
    end

    self._parryChainPreparedGroupId = skillGroupId
    self._parryChainSkillTarget = false

    -- 无T时，41/42优先选择本轮尚未被弹刀链索敌过的最近玩家。
    -- 若所有存活玩家都已被索敌过，则回退为全部存活玩家中的最近者。
    self._parryChainSkillTarget = self:GetNearestAliveParryChainTarget(true) or false
    if not self._parryChainSkillTarget then
        self._parryChainSkillTarget = self:GetNearestAliveParryChainTarget(false) or false
    end
end

---@param skillId number
---@param targetId number
---@return nil
function XChar8005:RecordParryChainTarget(skillId, targetId)
    if targetId == nil or targetId == 0 then
        return
    end

    if skillId == 8005534 then
        self._bb:SetSyncVar(self._syncKeys.parryChainTarget43, targetId)
    elseif skillId == 8005530 then
        self._bb:SetSyncVar(self._syncKeys.parryChainTarget40, targetId)
    elseif skillId == 8005531 then
        self._bb:SetSyncVar(self._syncKeys.parryChainTarget41, targetId)
    elseif skillId == 8005532 then
        self._bb:SetSyncVar(self._syncKeys.parryChainTarget42, targetId)
    end
end

---@param skillGroupId number
---@return boolean
function XChar8005:IsParryChainGroup(skillGroupId)
    return skillGroupId == 40 or skillGroupId == 41 or skillGroupId == 42
end

--- 弹刀链任一方式结算后，四段共享40号技能的剩余CD，避免未释放的后续段单独出现。
---@return nil
function XChar8005:SyncParryChainCooldownToLeadSkill()
    local leadSkillInfo = self._skillInfos[8005530]
    if leadSkillInfo == nil then
        return
    end

    local remainCd = self._bb:GetSyncVarLocal(leadSkillInfo[6]) or 0
    remainCd = max(remainCd, 0)
    for _, skillId in ipairs(PARRY_CHAIN_COOLDOWN_SKILLS) do
        local skillInfo = self._skillInfos[skillId]
        if skillInfo ~= nil then
            self._bb:SetSyncVar(skillInfo[6], remainCd)
        end
    end
end

--- 跳过当前弹刀链中尚未释放的技能，保留后续技能原有的点名处理
---@return nil
function XChar8005:SkipRemainingParryChainSkills()
    if not self._curSkillSeq or #self._curSkillSeq <= 0 then
        return
    end

    local checkCount = 0
    while checkCount < #self._curSkillSeq do
        local nextSeqIdx = self._bb:GetSyncVarLocal(self._syncKeys.nextSeqIdx)
        local nextSeqInfo = self._curSkillSeq[nextSeqIdx]
        if nextSeqInfo == nil or not self:IsParryChainGroup(nextSeqInfo[1]) then
            break
        end

        self:IncreNextSqrIdx(#self._curSkillSeq)
        checkCount = checkCount + 1
    end
end

--- 发起弹刀链T位角力请求；只有收到OnWrestle2Start才按成功结束整条链。
---@param targetUUID number
---@param skillId number
---@return nil
function XChar8005:RequestParryChainWrestle2(targetUUID, skillId)
    self._wrestle2EnterRequestSerial = self._wrestle2EnterRequestSerial + 1
    local requestSerial = self._wrestle2EnterRequestSerial
    self._wrestle2EnterRequestPending = true
    self._wrestle2EnterRequestSkillId = skillId

    -- 等待服务器确认期间关闭AI，避免请求结果返回前技能轮先放出下一段。
    self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:Wrestle2Enter(self._uuid, targetUUID, self._wrestle2Id)

    self._proxy:AddTimerTask(self._wrestle2EnterRequestTimeout, function()
        self:HandleParryChainWrestle2RequestTimeout(requestSerial)
    end)
end

--- T位角力请求超时：撤销本次成功记录，按当前弹刀失败一次结算。
---@param requestSerial any
---@return nil
function XChar8005:HandleParryChainWrestle2RequestTimeout(requestSerial)
    if not self._wrestle2EnterRequestPending or requestSerial ~= self._wrestle2EnterRequestSerial or self._isWrestle2Active then
        return
    end

    local skillId = self._wrestle2EnterRequestSkillId
    self._wrestle2EnterRequestPending = false
    self._wrestle2EnterRequestSkillId = 0

    -- RecordParryChainSuccess已先记过一次；请求失败时将该次成功改记为失败。
    local successCount = max(self._bb:GetSyncVarLocal(self._syncKeys.parryChainSuccessCount) - 1, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainSuccessCount, successCount)
    self._bb:SetSyncVar(self._syncKeys.parryChainCurrentSkillSuccess, false)
    local failCount = self._bb:GetSyncVarLocal(self._syncKeys.parryChainFailCount) + 1
    self._bb:SetSyncVar(self._syncKeys.parryChainFailCount, failCount)

    -- 无论动作退出事件已经排队还是仍在动作中，都标记忽略该技能的下一次Exit，
    -- 避免请求超时已记失败后，延迟到达的退出回调再次累计失败。
    self._wrestle2EnterRequestIgnoreExitSkillId = skillId
    if skillId ~= 0 and self._proxy:CheckNpcCurrentAction(self._uuid, skillId) then
        self._proxy:AbortAction(self._uuid, true)
    end

    if failCount >= self:GetParryChainFailThreshold() then
        self:SyncParryChainCooldownToLeadSkill()
        self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
        self:BeginParryChainPunishment()
        self:UnlockParryChainResilience()
        self:SkipRemainingParryChainSkills()
    elseif skillId == 8005532 then
        -- 最后一段请求失败后没有后续段可继续，按原第三段结算规则处理。
        self:SyncParryChainCooldownToLeadSkill()
        self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
        if successCount < self._wrestle2NonTParryCount then
            self:BeginParryChainPunishment()
        end
        self:UnlockParryChainResilience()
    end

    self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
end

--- 收到角力Start确认后，才正式按T位拼刀成功结束弹刀链。
---@return nil
function XChar8005:ConfirmParryChainWrestle2Start()
    if not self._wrestle2EnterRequestPending then
        return
    end

    self._wrestle2EnterRequestPending = false
    self._wrestle2EnterRequestSkillId = 0
    self._wrestle2EnterRequestSerial = self._wrestle2EnterRequestSerial + 1
    self:SyncParryChainCooldownToLeadSkill()
    self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
    self:UnlockParryChainResilience()
    self:SkipRemainingParryChainSkills()
end

---@return nil
function XChar8005:ResetParryChain()
    self._wrestle2EnterRequestPending = false
    self._wrestle2EnterRequestSkillId = 0
    self._wrestle2EnterRequestIgnoreExitSkillId = 0
    self._wrestle2EnterRequestSerial = self._wrestle2EnterRequestSerial + 1
    self._parryChainSkillTarget = false
    self._parryChainPreparedGroupId = false
    self._bb:SetSyncVar(self._syncKeys.parryChainSuccessCount, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainFailCount, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainCompletedActionId, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainCurrentSkillSuccess, false)
    self._bb:SetSyncVar(self._syncKeys.parryChainTarget43, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainTarget40, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainTarget41, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainTarget42, 0)
    self._bb:SetSyncVar(self._syncKeys.parryChainActive, true)
    self._bb:SetSyncVar(self._syncKeys.parryChainPunishState, 0)
    self:EnsureParryChainResilienceLocked()
end

---@return any
function XChar8005:RecordParryChainSuccess()
    if not self._bb:GetSyncVarLocal(self._syncKeys.parryChainActive) or self._bb:GetSyncVarLocal(self._syncKeys.parryChainCurrentSkillSuccess) then
        return false
    end

    local successCount = self._bb:GetSyncVarLocal(self._syncKeys.parryChainSuccessCount) + 1
    self._bb:SetSyncVar(self._syncKeys.parryChainSuccessCount, successCount)
    self._bb:SetSyncVar(self._syncKeys.parryChainCurrentSkillSuccess, true)
    return true
end

---@param skillId number
---@param isAbort boolean
---@return nil
function XChar8005:FinishParryChainSkill(skillId, isAbort)
    -- T位角力请求等待期间，当前技能的Abort由请求流程负责结算。
    if self._wrestle2EnterRequestPending and self._wrestle2EnterRequestSkillId == skillId then
        return
    end
    if self._wrestle2EnterRequestIgnoreExitSkillId == skillId then
        self._wrestle2EnterRequestIgnoreExitSkillId = 0
        return
    end

    if not self._bb:GetSyncVarLocal(self._syncKeys.parryChainActive) then
        return
    end

    -- 自然结束可能收到isAbort=true；实际完成且未拼刀成功时仍累计失败。
    -- 未完成就被打断不计成功或失败，技能索引已在释放时推进，继续剩余弹刀段。
    local isCompleted = self._bb:GetSyncVarLocal(self._syncKeys.parryChainCompletedActionId) == skillId
    if (not isAbort or isCompleted) and not self._bb:GetSyncVarLocal(self._syncKeys.parryChainCurrentSkillSuccess) then
        local failCount = self._bb:GetSyncVarLocal(self._syncKeys.parryChainFailCount) + 1
        self._bb:SetSyncVar(self._syncKeys.parryChainFailCount, failCount)

        if failCount >= self:GetParryChainFailThreshold() then
            self:SyncParryChainCooldownToLeadSkill()
            self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
            self:BeginParryChainPunishment()
            self:UnlockParryChainResilience()
            self:SkipRemainingParryChainSkills()
            return
        end
    end

    if skillId == 8005532 then
        self:SyncParryChainCooldownToLeadSkill()
        self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
        -- 最后一段退出（含被打断）时，实际成功不足配置次数也触发惩罚。
        if self._bb:GetSyncVarLocal(self._syncKeys.parryChainSuccessCount) < self._wrestle2NonTParryCount then
            self:BeginParryChainPunishment()
        end
        self:UnlockParryChainResilience()
    end
end

--- 强制弹刀链结算后，恢复进入临时技能轴前的普通技能轴位置。
---@return any
function XChar8005:RestoreNormalSkillSeqAfterForcedParryChain()
    local battleLoopIdx = self._bb:GetSyncVarLocal(self._syncKeys.battleLoopIdx)
    local intendSeqInfo = self._intendSkillSeqs[battleLoopIdx]
    if intendSeqInfo == nil or intendSeqInfo[1] == nil or #intendSeqInfo[1] <= 0 then
        return false
    end

    self._curSkillSeq = intendSeqInfo[1]

    local curSeqIdx = self._bb:GetSyncVarLocal(self._syncKeys.forcedParryChainResumeCurSeqIdx)
    local nextSeqIdx = self._bb:GetSyncVarLocal(self._syncKeys.forcedParryChainResumeNextSeqIdx)
    if curSeqIdx < 0 or curSeqIdx > #self._curSkillSeq then
        curSeqIdx = 0
    end
    if nextSeqIdx < 1 or nextSeqIdx > #self._curSkillSeq then
        nextSeqIdx = 1
    end

    self._bb:SetSyncVar(self._syncKeys.curSeqIdx, curSeqIdx)
    self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, nextSeqIdx)
    self._parryChainSkillTarget = false
    self._parryChainPreparedGroupId = false
    return true
end

---@return boolean
function XChar8005:CustomSelectSkillLogic()
    local positionX, _, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)

    -- 防卡死角，被卡了且面向外侧就跳出来，根据玩家相对位置决定咋跳
    local isOutSideX = positionX <= self._battlePosLimitX[1] or positionX >= self._battlePosLimitX[2]
    local isOutSideZ = positionZ <= self._battlePosLimitZ[1] or positionZ >= self._battlePosLimitZ[2]
    local isFacingOutside = self:CheckPosInAngle(self._battleSceneCenter.x, self._battleSceneCenter.z, -75, 75)
    if (isOutSideX or isOutSideZ) and isFacingOutside then
        if not self._proxy:CheckNpc(self:GetSkillTarget()) then
            return false
        end

        local isFacingTarget = self:CheckTargetInAngle(self:GetSkillTarget(), -35, 35)
        local isInDis = self._proxy:CheckNpcDistance(self._uuid, self:GetSkillTarget(), 14)

        if isFacingTarget and isInDis then
            self._proxy:AbortAction(self._uuid, true)
            self:CastActionToTarget(8005014, self:GetSkillTarget())
            self._curRectifyIrritation = self._curRectifyIrritation + 2
            return true
        end
    end

    return false
end

--- 释放常规技能（常规流程释放的技能，破防，破OD，修正，连招等等均不算常规技能）
---@param skillId number
---@return nil
function XChar8005:CastRegularSkill(skillId)
    self:CastActionToTarget(skillId, self:GetSkillTarget())

    local syncKey = self._skillInfos[skillId][6]
    self._bb:SetSyncVar(syncKey, self._skillInfos[skillId][1])
    -- 刷新连招序号和当前释放的技能索引
    self._bb:SetSyncVar(self._syncKeys.curComboId, 0)
    self._bb:SetSyncVar(self._syncKeys.curSkillId, skillId)
end

---@return nil
function XChar8005:InitCoreCombatInSkillSystem()
    -- 连招系统
    self._comboCondInOD = function()
        local curStateId = self._fightSM:GetCurStateId()
        return curStateId ~= nil and curStateId == XChar8005.EFightState.OD
    end
    self._comboCond518Index01 = function()
        return self._proxy:CheckNpcPositionDistanceOptimise(self._uuid, self._battleSceneCenter.x, self._battleSceneCenter.y, self._battleSceneCenter.z, 10, true)
    end
    self._comboCond518Index02 = function()
        return not self._proxy:CheckNpcPositionDistanceOptimise(self._uuid, self._battleSceneCenter.x, self._battleSceneCenter.y, self._battleSceneCenter.z, 10, true)
    end
    self._comboCondInSoftFury = function()
        return self._bb:GetSyncVarLocal(self._syncKeys.isFury)
    end
    self._comboTargetDefault = function()
        return self:GetSkillTarget()
    end
    self._comboPosSceneCenter = function()
        return self._battleSceneCenter
    end

    self._comboPos518BackJump = function()
        local centerX, centerZ = self._battleSceneCenter.x, self._battleSceneCenter.z
        local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
        local moveX, moveZ = positionX - centerX, positionZ - centerZ
        local length = sqrt(moveX ^ 2 + moveZ ^ 2)
        moveX, moveZ = moveX / length, moveZ / length
        _comboBackJumpPosition.x = moveX * 3 + positionX
        _comboBackJumpPosition.y = positionY
        _comboBackJumpPosition.z = moveZ * 3 + positionZ
        return _comboBackJumpPosition
    end

    -- 如果前招式序号为0，则表示前招式为起手招
    self._comboTable = {
        -- 后撤开炮 -> 开炮 -> 开炮
        [8005034] = {
            [1] = {
                preComboIdx = 0,
                actionId = 8005034,
                catchInterval = { 2, 2.1 },
                beginTime = 1.03,
                endTime = 3.46,
                possibility = 1,
                disCondition = { 10, 35 },
                angleCondition = { { -75, 75 } },
                customCondition = self._comboCondInOD,
                actionTargetFunc = self._comboTargetDefault,
                actionPosFunc = nil,
            },
            [2] = {
                preComboIdx = 1,
                actionId = 8005034,
                catchInterval = { 2, 2.1 },
                beginTime = 1.03,
                endTime = 3.46,
                possibility = 1,
                disCondition = { 10, 35 },
                angleCondition = { { -75, 75 } },
                customCondition = self._comboCondInOD,
                actionTargetFunc = self._comboTargetDefault,
                actionPosFunc = nil,
            },
        },
        -- 龙车 -> 蓄力跳砸
        [8005036] = {
            [1] = {
                preComboIdx = 0,
                actionId = 8005046,
                catchInterval = { 2.16, 2.2 },
                beginTime = 0,
                endTime = 5,
                possibility = 1,
                disCondition = { 8, 40 },
                angleCondition = { { -120, 120 } },
                customCondition = self._comboCondInOD,
                actionTargetFunc = self._comboTargetDefault,
                actionPosFunc = nil,
            },
            [2] = {
                preComboIdx = 0,
                actionId = 8005036,
                catchInterval = { 2.15, 2.3 },
                beginTime = 0,
                endTime = 2.96,
                possibility = 1,
                disCondition = { 7, 40 },
                angleCondition = { { -150, 150 } },
                customCondition = self._comboCondInSoftFury,
                actionTargetFunc = self._comboTargetDefault,
                actionPosFunc = nil,
            },
            [3] = {
                preComboIdx = 2,
                actionId = 8005036,
                catchInterval = { 2.15, 2.3 },
                beginTime = 0,
                endTime = 2.96,
                possibility = 1,
                disCondition = { 7, 40 },
                angleCondition = { { -150, 150 } },
                customCondition = self._comboCondInSoftFury,
                actionTargetFunc = self._comboTargetDefault,
                actionPosFunc = nil,
            },
            [4] = {
                preComboIdx = 3,
                actionId = 8005046,
                catchInterval = { 2.15, 2.3 },
                beginTime = 0,
                endTime = 5,
                possibility = 1,
                disCondition = { 7, 40 },
                angleCondition = { { -150, 150 } },
                customCondition = self._comboCondInSoftFury,
                actionTargetFunc = self._comboTargetDefault,
                actionPosFunc = nil,
            },
        },

        -- DPS检测开始 -> DPS检测循环
        [8005298] = {
            [1] = {
                preComboIdx = 0,
                actionId = 8005299,
                catchInterval = { 2.7, 2.8 },
                beginTime = 0,
                endTime = huge,
                possibility = 1,
                disCondition = {},
                angleCondition = {},
                customCondition = nil,
                actionTargetFunc = nil,
                actionPosFunc = nil,
            },
        },
        -- 全场喷火完整修正连段
        [8005518] = {
            [1] = {
                preComboIdx = 0,
                actionId = 8005301,
                catchInterval = { 0, 0.5 },
                beginTime = 0,
                endTime = 17.566,
                possibility = 1,
                disCondition = {},
                angleCondition = {},
                customCondition = self._comboCond518Index01,
                actionTargetFunc = nil,
                actionPosFunc = self._comboPos518BackJump,
            },
            [2] = {
                preComboIdx = 0,
                actionId = 8005519,
                catchInterval = { 0, 0.5 },
                beginTime = 0,
                endTime = 2.96,
                possibility = 1,
                disCondition = {},
                angleCondition = {},
                customCondition = self._comboCond518Index02,
                actionTargetFunc = nil,
                actionPosFunc = self._comboPosSceneCenter,
            },
            [3] = {
                preComboIdx = 2,
                actionId = 8005301,
                catchInterval = { 2.16, 2.66 },
                beginTime = 0,
                endTime = 17.566,
                possibility = 1,
                disCondition = {},
                angleCondition = {},
                customCondition = nil,
                actionTargetFunc = nil,
                actionPosFunc = self._comboPos518BackJump,
            },
        },
    }

    --- DPS大招开始Action
    self._ultraBeginActionId = 8005298
    --- DPS大招开始Action结束时间
    self._ultraBeginActionEndTime = 2.7
    --- DPS大招循环Action结束时间
    self._ultraLoopActionEndTime = 30
    --- DPS大招结束Action
    self._ultraEndActionId = 8005300

    --- DPS大招内，相机是否解除锁定
    self._isUltraEndCameraUnlocked = false
    --- DPS大招内，相机解除锁定的时间点
    self._ultraEndCameraUnlockTime = 0
    --- DPS大招内，相机是否重新锁定
    self._isUltraEndCameraReLocked = false
    --- DPS大招内，相机重新锁定的时间点
    self._ultraEndCameraReLockTime = 7.5
    --- DPS大招后相机重新锁定的部位ID
    self._ultraEndCameraReLockPartId = 8001001
    --- DPS大招内，落地激光镜头是否已经应用
    self._isUltraEndLaserCameraApplied = false
    self._ultraEndLaserCameraTime = 0.2
    self._ultraEndLaserCameraMagic = { 8005462, 8005463 }
    --- DPS大招内，全场爆炸镜头是否已经应用
    self._isUltraEndExplodeCameraApplied = false
    self._ultraEndExplodeCameraTime = 7.6
    self._ultraEndExplodeCameraMagic = { 8005464, 8005465 }
    self._ultraCameraRemoveMagics = { 8005492, 8005493, 8005494, 8005495 }

    --- 全场火前置动作是否被打断
end

--- 更新：核心战斗系统 - 技能中系统
---@return nil
function XChar8005:UpdateCoreCombatInSkillSystem()
    -- 更新技能时间
    local isSuccess, t = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if isSuccess then
        self._skillTimer = t
    end

    -- 自定义技能中逻辑
    local isCustomLogicValid = self:CustomInSkillLogic()
    if isCustomLogicValid then
        return
    end

    -- 检测当前技能是否有连招
    local curSkillId = self._bb:GetSyncVarLocal(self._syncKeys.curSkillId)
    local hasCombo = rawget(self._comboTable, curSkillId) ~= nil
    -- 寻找合适的连招
    if hasCombo then
        local comboInfos = self._comboTable[curSkillId]
        for i = 1, #comboInfos do
            local info = comboInfos[i]

            if
                self._bb:GetSyncVarLocal(self._syncKeys.curComboId) == info.preComboIdx -- 连招序号检定
                and self._skillTimer >= info.catchInterval[1] -- 时间区间检定
                and self._skillTimer <= info.catchInterval[2]
            then
                -- 角度检定
                local isAngleSatisfy = true
                if #info.angleCondition ~= 0 then
                    isAngleSatisfy = self:IsTarSatisfyAngleCond(self:GetSkillTarget(), info.angleCondition)
                end

                -- 距离检定
                local isDisSatisfy = true
                if #info.disCondition ~= 0 then
                    local curDisToTar = self._proxy:CalcNpcDistance(self._uuid, self:GetSkillTarget())
                    isDisSatisfy = curDisToTar >= info.disCondition[1] and curDisToTar <= info.disCondition[2]
                end

                -- 自定义条件检定
                local isCustomSatisfy = true
                if info.customCondition ~= nil then
                    isCustomSatisfy = info.customCondition()
                end

                -- 随机数选取
                local randomFloat = self._proxy:Random(1, 100) / 100

                -- 同时满足，释放连招
                if isAngleSatisfy and isDisSatisfy and isCustomSatisfy and randomFloat <= info.possibility then
                    self._proxy:AbortAction(self._uuid, true)

                    if info.actionTargetFunc ~= nil then
                        local target = info.actionTargetFunc()
                        self._proxy:CastActionToTargetEx(self._uuid, info.actionId, target, info.beginTime, info.endTime)
                    elseif info.actionPosFunc ~= nil then
                        local pos = info.actionPosFunc()
                        self._proxy:CastActionToPositionExOptimise(self._uuid, info.actionId, pos.x, pos.y, pos.z, info.beginTime, info.endTime)
                    else
                        self._proxy:CastActionEx(self._uuid, info.actionId, info.beginTime, info.endTime)
                    end

                    self._bb:SetSyncVar(self._syncKeys.curComboId, i)
                    break
                end
            end
        end
    end

    -- 打断部分技能
    self:TryBreakSkill()
end

---@return boolean
function XChar8005:CustomInSkillLogic()
    if self._proxy:CheckNpcCurrentAction(self._uuid, self._ultraEndActionId) then
        -- 解锁，回到自由镜头
        if not self._isUltraEndCameraUnlocked and self._skillTimer >= self._ultraEndCameraUnlockTime then
            self._isUltraEndCameraUnlocked = true
        end

        -- 重新锁定
        if not self._isUltraEndCameraReLocked and self._skillTimer >= self._ultraEndCameraReLockTime then
            self._proxy:SetHardLockToPart(self._uuid, self._ultraEndCameraReLockPartId, 0)
            for k, playerId in ipairs(self._proxy:GetPlayerNpcList()) do
                self._proxy:SetNpcFocusTarget(playerId, self._uuid)
            end
            self._isUltraEndCameraReLocked = true
        end

        -- 激光镜头
        if not self._isUltraEndLaserCameraApplied and self._skillTimer >= self._ultraEndLaserCameraTime then
            self:ApplyMagicsToAllPlayers(self._ultraEndLaserCameraMagic, 1)
            self._isUltraEndLaserCameraApplied = true
        end

        -- 爆炸镜头
        if not self._isUltraEndExplodeCameraApplied and self._skillTimer >= self._ultraEndExplodeCameraTime then
            self:ApplyMagicsToAllPlayers(self._ultraEndExplodeCameraMagic, 1)
            self._isUltraEndExplodeCameraApplied = true
        end
    end

    -- 破韧开始(触发击倒) 衔接 破韧起身
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005125) and self._skillTimer >= 1.3 then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 8005127)
    end

    -- 破韧开始(QTE击倒) 衔接 破韧起身
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005522) and self._skillTimer >= 1.3 then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, 8005127)
    end
end

--- 尝试提前打断部分技能
---@return nil
function XChar8005:TryBreakSkill()
    -- 对白龙的一些修正技能进行提前打断，很多动作有些拖沓，验证过后可以让美术微调
    -- 打断大翻身
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005014) and self._skillTimer >= 1.567 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断小后跳
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005015) and self._skillTimer >= 1.4 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断小后跳
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005017) and self._skillTimer >= 0.6 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断小后撤
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005056) and self._skillTimer >= 0.867 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断右转45
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005003) and self._skillTimer >= 0.833 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断左转45
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005004) and self._skillTimer >= 0.833 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断右转90
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005005) and self._skillTimer >= 1.333 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断左转90
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005006) and self._skillTimer >= 1.333 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断右转135
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005007) and self._skillTimer >= 1.167 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断左转135
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005008) and self._skillTimer >= 1.167 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断后转180
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005009) and self._skillTimer >= 1.267 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断入战吼叫
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005013) and self._skillTimer >= 4 then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 打断OD吼叫
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8005011) and self._skillTimer >= 2.33 then
        self._proxy:AbortAction(self._uuid, true)
    end
end

---@return nil
function XChar8005:InitCoreCombatRectifySystem()
    -- 战斗: 角度和距离修正
    --- 修正角度的技能ID
    self._angleRectifySkills = {
        [1] = 8005003, -- 右45度
        [2] = 8005004, -- 左45度
        [3] = 8005005, -- 右90度
        [4] = 8005006, -- 左90度
        [5] = 8005007, -- 右135度
        [6] = 8005008, -- 左135度
        [7] = 8005009, -- 180度
    }
    --- 角度修正的区间（180度转特殊处理）
    self._angleRectifyConds = {
        [1] = { { 45, 50 } },
        [2] = { { -50, -45 } },
        [3] = { { 50, 105 } },
        [4] = { { -105, -50 } },
        [5] = { { 105, 150 } },
        [6] = { { -150, -105 } },
        [7] = { { 150, 180 }, { -180, -150 } },
    }
    --- 修正距离的技能
    self._disRectifySkills = {
        [1] = 8005015, -- 小后跳
        [2] = 8005056, -- 小后撤
        [3] = 8005017, -- 小前跳
    }
    --- 距离修正技能的修正距离（负数代表向前修正拉近距离，正数代表向后修正拉远距离）
    self._disRectifyConds = {
        [1] = 8,
        [2] = 4,
        [3] = -8,
    }
end

--- 尝试通过转向动作来转向目标
---@return nil
function XChar8005:TryRectifyRot()
    local arSkills = self._angleRectifySkills
    local arRanges = self._angleRectifyConds

    -- 修正技能或者修正范围为空，不允许修正
    if arSkills == nil or arRanges == nil then
        return
    end

    -- 修正技能或者修正范围任意长度为0，或者两者长度不相等，则不允许修正
    if #arSkills == 0 or #arRanges == 0 or #arSkills ~= #arRanges then
        return
    end

    -- 遍历所有修正技能，查找一个符合条件的，随后释放
    for i = 1, #self._angleRectifySkills do
        local isSatisfy = self:IsTarSatisfyAngleCond(self:GetSkillTarget(), arRanges[i], false)
        if isSatisfy then
            self:CastActionToTarget(arSkills[i], self:GetSkillTarget())

            -- 烦躁值增长
            local cost = self._angleRectifyCostTable[i]
            if cost == nil then
                cost = 0
            end
            self._curRectifyIrritation = self._curRectifyIrritation + cost
            break
        end
    end
end

--- 尝试通过位移动作来接近或远离目标
---@param isTooClose boolean
---@param curDis number
---@param disMin number
---@param disMax number
---@return nil
function XChar8005:TryRectifyPos(isTooClose, curDis, disMin, disMax)
    local drSkills = self._disRectifySkills
    local drLengths = self._disRectifyConds

    -- 修正技能或者修正范围为空，不允许修正
    if drSkills == nil or drLengths == nil then
        return
    end

    -- 修正技能或者修正范围任意长度为0，或者两者长度不相等，则不允许修正
    if #drSkills == 0 or #drLengths == 0 or #drSkills ~= #drLengths then
        return
    end

    -- 寻找修正长度绝对值最小的修正技能
    local drSkillIdx = -1
    local curMinAbsLength = huge
    for i = 1, #drSkills do
        local rectifyPredictDis = curDis + drLengths[i]
        local isPredictDisInRange = rectifyPredictDis >= disMin and rectifyPredictDis <= disMax
        local curAbsLength = abs(drLengths[i])
        if isPredictDisInRange and curAbsLength < curMinAbsLength then
            drSkillIdx = i
            curMinAbsLength = curAbsLength
        end
    end

    -- 如果有合适的直接释放
    if drSkillIdx > 0 then
        self:CastActionToTarget(drSkills[drSkillIdx], self:GetSkillTarget())

        -- 烦躁值增长
        local cost = self._disRectifyCostTable[drSkillIdx]
        if cost == nil then
            cost = 0
        end
        self._curRectifyIrritation = self._curRectifyIrritation + cost
        return
    end

    -- 如果没有合适的修正技能，直接走过去，目前只能前走
    if isTooClose then
        -- 距离过近，触发向后走？
    else
        -- 距离过远，走过去！
        -- 追逐停止距离 = 最小距离 +（最大距离 - 最小距离）* 0.6
        local stopDis = disMin + (disMax - disMin) * 0.6
        -- 开始追逐，停止追逐距离会被自动修正确保距离合法
        self:ChasingAggroTarget(stopDis)
    end
end

---@return nil
function XChar8005:InitCoreCombatCoolDownSystem()
    --- 每0.5秒给一次请求，CD不要高频的更新
    self._skillCdSyncInterval = 0.5
    self._skillCdSyncTimer = 0
    self._canSyncSkillCD = false

    for skillId, info in pairs(self._skillInfos) do
        local syncKey = info[6]
        local cd = info[1]

        if cd > 0 then
            self._bb:InitBBSyncVar(syncKey, XFastBlackboard.ESyncVarType.Float, 0)
        end
    end
end

--- 更新：核心战斗系统 - 技能冷却系统
---@param dt number
---@return nil
function XChar8005:UpdateCoreCombatCoolDownSystem(dt)
    if self._skillCdSyncTimer <= 0 then
        self._canSyncSkillCD = true
        self._skillCdSyncTimer = self._skillCdSyncInterval
    end
    self._skillCdSyncTimer = self._skillCdSyncTimer - dt

    for skillId, info in pairs(self._skillInfos) do
        local syncKey = info[6]
        local cd = info[1]

        if cd > 0 then
            local newTime = self._bb:GetSyncVarLocal(syncKey) - dt
            if self._canSyncSkillCD then
                self._bb:SetSyncVar(syncKey, newTime)
            else
                self._bb:SetSyncVarLocal(syncKey, newTime)
            end
        end
    end

    self._canSyncSkillCD = false
end

--- 根据重置规则，重置所有技能CD
---@param forceRefresh boolean
---@return nil
function XChar8005:RefreshSkillCD(forceRefresh)
    for skillId, info in pairs(self._skillInfos) do
        local syncKey = info[6]
        local cd = info[1]

        if cd > 0 then
            if forceRefresh or info[2] then
                self._bb:SetSyncVar(syncKey, 0)
            end
        end
    end
end

--- 各客户端独立监听音效事件；控制端已有的订阅由代理去重。
---@return nil
function XChar8005:RegisterWrestleSoundEvents()
    for _, eventType in ipairs(WRESTLE_SOUND_EVENTS) do
        self._proxy:RegisterEvent(eventType)
    end
end

--- 读取已配置的PlaySound Magic，在本端播放，避免各端ApplyMagic重复广播。
---@param magicId number
---@return nil
function XChar8005:PlayWrestleSoundMagic(magicId)
    local magic = CS.StatusSyncFight.XMagicManager.GetMagic(magicId)
    if not magic then
        XLog.Error("白龙角力音效Magic不存在：" .. magicId)
        return
    end
    local success, soundParams = magic:GetParams(1)
    if not success or not soundParams then
        XLog.Error("白龙角力音效Magic参数不存在：" .. magicId)
        return
    end
    if soundParams.v2 or self._wrestleSoundController then
        self._proxy:PlaySound(soundParams.v1, 1, self._proxy:GetSelfNpcId())
    end
end

---@return nil
function XChar8005:CancelWrestleSoundSwitch()
    if self._wrestleSoundSwitchTask then
        CS.XScheduleManager.UnSchedule(self._wrestleSoundSwitchTask)
        self._wrestleSoundSwitchTask = false
    end
    self._wrestleSoundPendingTier = false
end

--- 切档间隔大于退档延迟；长帧导致旧任务尚未执行时先补停，避免覆盖其Magic。
---@return nil
function XChar8005:FlushWrestleSoundExit()
    if self._wrestleSoundExitTask then
        CS.XScheduleManager.UnSchedule(self._wrestleSoundExitTask)
        self._wrestleSoundExitTask = false
        local magicId = self._wrestleSoundExitMagic
        self._wrestleSoundExitMagic = false
        self:PlayWrestleSoundMagic(magicId)
    end
end

---@param result number|nil 不传为普通退档，成功延迟0.5秒停强档，失败立即停止当前档。
---@return nil
function XChar8005:ExitWrestleTierSound(result)
    self:CancelWrestleSoundSwitch()
    local tier = self._wrestleSoundTier
    if not tier then
        return
    end
    self:FlushWrestleSoundExit()
    self._wrestleSoundTier = false
    local magicId = WRESTLE_SOUND_EXIT_MAGICS[tier]
    local delayMs = WRESTLE_SOUND_EXIT_DELAY
    if result == Success then
        -- 优势瞬间到100时强档可能尚未通过防抖；先停实际弱/中循环，不能只发强档停止。
        if tier ~= 3 then
            self:PlayWrestleSoundMagic(magicId)
        end
        magicId = WRESTLE_SOUND_EXIT_MAGICS[3]
        delayMs = WRESTLE_SOUND_SUCCESS_DELAY
    elseif result == Fail then
        delayMs = 0
    end
    if delayMs > 0 then
        self._wrestleSoundExitMagic = magicId
        self._wrestleSoundExitTask = CS.XScheduleManager.ScheduleOnce(self._wrestleSoundExitHandler, delayMs)
    else
        self:PlayWrestleSoundMagic(magicId)
    end
end

---@param tier number
---@return nil
function XChar8005:ApplyWrestleTierSound(tier)
    self:FlushWrestleSoundExit()
    self:ExitWrestleTierSound()
    self._wrestleSoundTier = tier
    self:PlayWrestleSoundMagic(WRESTLE_SOUND_ENTER_MAGICS[tier])
end

---@param advantage number 角色优势，40和70为中档、强档下限。
---@return nil
function XChar8005:QueueWrestleTierSound(advantage)
    local tier = 1
    if advantage >= 70 then
        tier = 3
    elseif advantage >= 40 then
        tier = 2
    end
    if not self._wrestleSoundTier then
        self:ApplyWrestleTierSound(tier)
    elseif tier == self._wrestleSoundTier then
        self:CancelWrestleSoundSwitch()
    elseif tier ~= self._wrestleSoundPendingTier then
        self:CancelWrestleSoundSwitch()
        self._wrestleSoundPendingTier = tier
        self._wrestleSoundSwitchTask = CS.XScheduleManager.ScheduleOnce(self._wrestleSoundSwitchHandler, WRESTLE_SOUND_STABLE_TIME)
    end
end

--- 取消旧任务；有本端角力音效状态或待清音效时发出全部停止Cue，重连快照可强制清理。
---@param forceStop boolean|nil 重连快照即使没有本端档位跟踪，也必须停止旧循环。
---@return nil
function XChar8005:ClearWrestleTierSound(forceStop)
    if not IsClient then
        return
    end
    -- 销毁时玩法上下文可能已释放，只读本端音效状态；空闲清理不播放带收尾声音的停止Cue。
    local shouldStopSound = forceStop == true or self._wrestleSoundActive or self._wrestleSoundTier ~= false or self._wrestleSoundExitTask ~= false
    self:CancelWrestleSoundSwitch()
    if self._wrestleSoundExitTask then
        CS.XScheduleManager.UnSchedule(self._wrestleSoundExitTask)
        self._wrestleSoundExitTask = false
    end
    self._wrestleSoundExitMagic = false
    self._wrestleSoundTier = false
    self._wrestleSoundActive = false
    self._wrestleSoundInWindow = false
    if shouldStopSound then
        for _, magicId in ipairs(WRESTLE_SOUND_EXIT_MAGICS) do
            self:PlayWrestleSoundMagic(magicId)
        end
    end
end

--- 纯声音镜像，不依赖黑板、角力入口、AI开关或角色脚本。
---@param eventType number
---@param args table
---@return nil
function XChar8005:HandleWrestleSoundEvent(eventType, args)
    if not IsClient or self._wrestleSoundTerminated then
        return
    end
    if eventType ~= Wrestle2Start and eventType ~= Wrestle2StageChanged and eventType ~= Wrestle2ProgressEvent and eventType ~= Wrestle2Result and eventType ~= Wrestle2End
        and eventType ~= NpcDie and eventType ~= LevelDestroyNpc and eventType ~= LeaveLevel then
        return
    end
    local bossUUID = self._proxy:GetSelfNpcId()
    if eventType == NpcDie or eventType == LevelDestroyNpc then
        if args.NpcId == bossUUID then
            self:ClearWrestleTierSound()
        end
        return
    end
    if eventType == LeaveLevel then
        if args.NpcUUID == bossUUID or args.NpcUUID == self._proxy:GetLocalPlayerNpcId() then
            self:ClearWrestleTierSound()
        end
        return
    end
    if args.BossUUID ~= bossUUID then
        return
    end
    if eventType == Wrestle2Start then
        self:ClearWrestleTierSound(args.IsResume)
        self._wrestleSoundActive = not args.IsResume
    elseif eventType == Wrestle2StageChanged then
        if args.IsResume then
            self:ClearWrestleTierSound(true)
        elseif self._wrestleSoundActive then
            self._wrestleSoundInWindow = args.Stage == Clash or args.Stage == Punish
            if self._wrestleSoundInWindow then
                self:QueueWrestleTierSound(args.PlayerAdvantage)
            elseif args.Stage == EndPerform then
                -- 结果通知负责停音；收尾阶段不切档，兼容结果和阶段快照的先后顺序。
                self:CancelWrestleSoundSwitch()
            else
                self:ExitWrestleTierSound()
            end
        end
    elseif eventType == Wrestle2ProgressEvent then
        if self._wrestleSoundActive and self._wrestleSoundInWindow then
            self:QueueWrestleTierSound(args.CurAdvantage)
        end
    elseif eventType == Wrestle2Result or eventType == Wrestle2End then
        if args.Result ~= Success and args.Result ~= Fail then
            self:ClearWrestleTierSound(true)
        elseif self._wrestleSoundActive then
            self._wrestleSoundActive = false
            self._wrestleSoundInWindow = false
            self:ExitWrestleTierSound(args.Result)
        end
    end
end

--- 初始化音效系统
---@return nil
function XChar8005:InitAudioSystem()
    -- 音效事件magics
    self._cvEventMagics = {
        CastMultiQTESkill = 1000505,
        MultiQTESuccess = 1000506,
        CastCounterSkill = 1000507,
        CastHighDmgSkill = 1000508,
    }

    self._cvMagics = {
        EnterScene = 8005751,
        DPSCheckStart = 8005752,
        DPSCheckSuccess = 8005753,
        DPSCheckFail = 8005754,
    }
end

---@return nil
function XChar8005:ExitQTEInteract()
    -- 锁状态延迟移除buff
    self:ApplyMagicsToSelf(WRESTLE_STOP_MAGICS, 1)
    -- 隐藏机制条
    self._isWrestleMechanismBarOpen = false
    self._proxy:HideMechanismBar(4)
    self._bb:SetSyncVar(self._syncKeys.IsInQTEInteract, false)
end

--- 白龙成功结算动作正常播完后强制衔接8005539，不等待角色或整个角力结束。
---@param castImmediately boolean|nil 仅动作状态切换完成或计时器执行时立即释放。
---@return nil
function XChar8005:TryCastWrestle2SuccessExitAction(castImmediately)
    if self._isWrestle2Interrupted then
        return
    end
    if not self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessExitPending) then
        return
    end
    if not self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessActionFinished) then
        return
    end
    if self._bb:GetSyncVarLocal(self._syncKeys.wrestle2SuccessFollowupPlaying) then
        return
    end
    if castImmediately then
        if not self._proxy:CheckNpc(self._uuid) then
            return
        end

        -- 此时旧动作的离开和Idle进入已完成，同帧释放不会再被外层状态切换覆盖。
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
        self._proxy:AbortAction(self._uuid, true)
        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessFollowupPlaying, true)
        local actionTemplate = self._proxy:GetSkillActionTemplate(8005539)
        local actionStartTime = actionTemplate and actionTemplate.StartTime or 0
        local actionEndTime = actionTemplate and actionTemplate.EndTime or 0
        local castSuccess = self._proxy:CastSkillActionNotCheck(self._uuid, 8005539, actionStartTime, actionEndTime)
        if castSuccess then
            self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, false)
            self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
            self._wrestle2SuccessFollowupRetryCount = 0
            -- 动作已成功进入后即可恢复AI；技能状态本身会阻止技能轮在8005539播放中抢占。
            -- 不再依赖8005539的Exit事件，避免该事件未回传时AI永久关闭。
            self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
            return
        end

        self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessFollowupPlaying, false)
        self._wrestle2SuccessFollowupRetryCount = self._wrestle2SuccessFollowupRetryCount + 1
        if self._wrestle2SuccessFollowupRetryCount >= 10 then
            XLog.Error("白龙角力2.0：8005539衔接连续释放失败，NpcUUID=" .. self._uuid)
            self._wrestle2SuccessFollowupRetryCount = 0
            self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, false)
            self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
            self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
            return
        end
    end

    if self._wrestle2SuccessFollowupScheduled then
        return
    end
    -- 退出通知仍在旧动作OnLeave内时先排队兜底；正常路径由状态切换完成事件同帧抢先衔接。
    -- 立即释放失败也复用此处排队，不重复建立任务。
    self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
    self._wrestle2SuccessFollowupScheduled = true
    self._proxy:AddTimerTask(0, function()
        self._wrestle2SuccessFollowupScheduled = false
        self:TryCastWrestle2SuccessExitAction(true)
    end)
end

--- 白龙在T位重连、换端及角力结束时自行清理效果；镜像端不依赖本地初始化字段。
---@param tRoleUUID number
---@param stopShake boolean 是否清除异常退出后的持续震屏。
---@return nil
function XChar8005:ClearWrestle2RoleEffects(tRoleUUID, stopShake)
    if tRoleUUID == 0 or not self._proxy:CheckNpc(tRoleUUID) then
        return
    end
    local bossUUID = self._proxy:GetSelfNpcId()
    local hasTarget, targetUUID = self._proxy:TryGetBBInt(Npc, bossUUID, WRESTLE_TARGET_SYNC_KEY)
    local hasEffects = hasTarget and targetUUID == tRoleUUID
    if not hasEffects then
        hasEffects = self._proxy:CheckBuffByKind(tRoleUUID, 8006120) or self._proxy:CheckBuffByKind(tRoleUUID, 8006127)
        if not hasEffects then
            for _, buffs in pairs(WRESTLE_CAM_SETS) do
                for _, kind in ipairs(buffs) do
                    if self._proxy:CheckBuffByKind(tRoleUUID, kind) then
                        hasEffects = true
                        break
                    end
                end
                if hasEffects then
                    break
                end
            end
        end
    end
    if not hasEffects then
        return
    end

    for _, kind in ipairs(WRESTLE_ROLE_EFFECT_KINDS) do
        self._proxy:RemoveBuff(tRoleUUID, kind)
    end
    for _, buffs in pairs(WRESTLE_CAM_SETS) do
        for _, kind in ipairs(buffs) do
            self._proxy:RemoveBuff(tRoleUUID, kind)
        end
    end
    if stopShake and XMain.IsClient and tRoleUUID == self._proxy:GetLocalPlayerNpcId() then
        local camera = CS.StatusSyncFight.XFightRLManager.Camera
        if camera ~= nil then
            -- 8006352为一次性长震而非Buff；同Kind、零强度零时长替换，避免恢复时再播一次收尾震。
            camera:Shake(1, 0, 0, 15, 0, 0, 0, 0, 0, 0)
        end
    end
end

--- 清理白龙自身角力表现；按Kind移除也会取消尚未激活的延迟特效，镜像端不依赖初始化字段。
---@param interrupted boolean 正常结束保留嘴里火球消散和右手破碎的短时表现。
---@return nil
function XChar8005:ClearWrestle2BossEffects(interrupted)
    if interrupted then
        self:ClearWrestleTierSound()
    end
    local bossUUID = self._proxy:GetSelfNpcId()
    for _, kind in ipairs(WRESTLE_BOSS_EFFECT_KINDS) do
        self._proxy:RemoveBuff(bossUUID, kind)
    end
    if interrupted then
        self._proxy:RemoveBuff(bossUUID, 8006124)
        self._proxy:RemoveBuff(bossUUID, 8006134)
    end
end

--- 正常End和异常恢复共用清理，保留同步目标供离线T位回来后补清理。
---@param tRoleUUID number
---@param interrupted boolean
---@return nil
function XChar8005:ClearWrestle2Runtime(tRoleUUID, interrupted)
    local targetUUID = tRoleUUID
    if not targetUUID or targetUUID == 0 then
        targetUUID = self._bb:GetSyncVarLocal(self._syncKeys.wrestle2TargetUUID)
    end
    self:DisableWrestleCamera()
    if interrupted then
        if self._isWrestle2Active or self._bb:GetSyncVarLocal(self._syncKeys.wrestle2Active) then
            -- 非本端T位先用短收尾震顶掉999秒长震；T位本端的换端/重连事件再直接清零。
            self:PlayWrestleCamShake(targetUUID, WRESTLE_SHAKE_LOOP_STOP_MAGIC)
        end
        self._wrestleShakeLooping = false
        self._wrestleShakeTarget = false
        self._wrestleShakeMagic = false
    else
        self:StopWrestleCamShake()
    end
    self:DestroyWrestle2ClashMissile()
    self:DestroyWrestle2PunishMissile()
    self:ClearWrestle2RoleEffects(targetUUID, interrupted)
    self:ClearWrestle2BossEffects(interrupted)
    if self._isWrestle2Active or self._bb:GetSyncVarLocal(self._syncKeys.wrestle2Active) then
        self:UnlockGameplayState(true, true, true, true, true, true)
    end
    self._bb:SetSyncVar(self._syncKeys.wrestle2Active, false)
    self._wrestle2TargetUUID = false
    self._wrestle2TargetReleased = true
    self._isWrestle2Active = false
    self._proxy:SetBossMechanismPoints(self._uuid, false, 0)
end

--- 换端和玩法Abort均按失败收尾；重复End只能补清理，不能再次打断已经恢复的普通技能。
---@param tRoleUUID number
---@return nil
function XChar8005:RecoverInterruptedWrestle2(tRoleUUID)
    local shouldAbort = not self._isWrestle2Interrupted and (self._isWrestle2Active or self._bb:GetSyncVarLocal(self._syncKeys.wrestle2Active))
    self._isWrestle2Interrupted = true
    self._wrestle2RecoverPending = false
    self._wrestle2EnterRequestPending = false
    self._wrestle2EnterRequestSkillId = 0
    self._wrestle2EnterRequestIgnoreExitSkillId = 0
    self._wrestle2EnterRequestSerial = self._wrestle2EnterRequestSerial + 1
    self._wrestle2SuccessFollowupScheduled = false
    self._wrestle2SuccessFollowupRetryCount = 0
    self._bb:SetSyncVar(self._syncKeys.wrestle2PunishPending, false)
    self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessExitPending, false)
    self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessActionFinished, false)
    self._bb:SetSyncVar(self._syncKeys.wrestle2SuccessFollowupPlaying, false)
    self._bb:SetSyncVar(self._syncKeys.parryChainActive, false)
    self:ClearWrestle2Runtime(tRoleUUID, true)
    if shouldAbort then
        self._proxy:AbortAction(self._uuid, true)
        -- 打断8005534时必跑帧可能重新添加8006122/8006123，必须在打断完成后再清理一次。
        self:ClearWrestle2BossEffects(true)
    end
    self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
end

--- 解除角力2.0期间施加给T位目标的Magic；正常Result与异常End共用，确保只发送一次。
---@param tRoleUUID number
---@return nil
function XChar8005:ReleaseWrestle2TargetMagic(tRoleUUID)
    if self._wrestle2TargetReleased then
        return
    end
    self._wrestle2TargetReleased = true

    local targetUUID = tRoleUUID
    if not targetUUID or targetUUID == 0 then
        targetUUID = self._wrestle2TargetUUID
    end
    if targetUUID and targetUUID ~= 0 and self._proxy:CheckNpc(targetUUID) then
        self._proxy:ApplyMagic(self._uuid, targetUUID, 8006116, 1, 0, 0)
    end
end

--- 清理角力Clash子弹，先清空记录，避免销毁回调重复处理。
---@return nil
function XChar8005:DestroyWrestle2ClashMissile()
    local missileUUID = self._bb:GetSyncVarLocal(self._syncKeys.wrestle2ClashMissileUUID)
    if missileUUID == nil or missileUUID == 0 then
        return
    end

    self._bb:SetSyncVar(self._syncKeys.wrestle2ClashMissileUUID, 0)
    self._proxy:DestroyMissileByUUID(missileUUID)
end

--- 控制角力2.0 Punish阶段的目标看向IK，避免重复添加进入/退出Magic。
---@param active boolean
---@return nil
function XChar8005:SetWrestle2PunishLookAt(active)
    if active then
        if self._isWrestle2PunishLookAtActive then
            return
        end
        self._isWrestle2PunishLookAtActive = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._lookAtIKMagic, 1, 0, 0)
        return
    end

    if not self._isWrestle2PunishLookAtActive then
        return
    end
    self._isWrestle2PunishLookAtActive = false
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._removeLookAtIKMagic, 1, 0, 0)
end

--- 清理角力Punish子弹，先清空记录，避免销毁回调重复处理。
---@return nil
function XChar8005:DestroyWrestle2PunishMissile()
    local missileUUID = self._bb:GetSyncVarLocal(self._syncKeys.wrestle2PunishMissileUUID)
    if missileUUID == nil or missileUUID == 0 then
        return
    end

    self._bb:SetSyncVar(self._syncKeys.wrestle2PunishMissileUUID, 0)
    self._proxy:DestroyMissileByUUID(missileUUID)
end

--- 摘除指定镜头组的全部buff（内部用，调用方保证target有效）。RemoveBuff参数为Kind。
---@param setKey string|false|nil
---@param targetUUID number
---@return nil
function XChar8005:RemoveWrestleCameraSetBuffs(setKey, targetUUID)
    local buffs = WRESTLE_CAM_SETS[setKey]
    if not buffs then
        return
    end
    for _, buffId in ipairs(buffs) do
        self._proxy:RemoveBuff(targetUUID, buffId)
    end
end

--- 切到指定镜头组：同组同目标不重挂，换组或换T位时先从原目标摘旧镜头。
---@param setKey string|false|nil
---@param tRoleUUID number
---@return nil
function XChar8005:SwitchWrestleCameraSet(setKey, tRoleUUID)
    local buffs = WRESTLE_CAM_SETS[setKey]
    if not buffs then
        return
    end
    local targetUUID = tRoleUUID
    if not targetUUID or targetUUID == 0 then
        targetUUID = self._wrestleCamTarget
    end
    if not targetUUID or targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) then
        self:DisableWrestleCamera()
        if IsDebug then
            Warning("[角力镜头Debug] 启用镜头组失败，目标无效，set=", setKey, "，target=", targetUUID)
        end
        return
    end
    if self._wrestleCamSet == setKey and self._wrestleCamTarget == targetUUID then
        return
    end
    self:DisableWrestleCamera()
    for _, buffId in ipairs(buffs) do
        self._proxy:ApplyMagic(self._uuid, targetUUID, buffId, 1, 0, 0)
    end
    self._wrestleCamTarget = targetUUID
    self._wrestleCamSet = setKey
    if IsDebug then
        Warning("[角力镜头Debug] 切换镜头组，set=", setKey, "，target=", targetUUID)
    end
end

--- 首次进僵持的镜头组延迟1s触发（惩罚结束回僵持不走这里）：调度时作废旧延迟任务，回调校验token，过期任务直接丢弃。
---@param tRoleUUID number
---@return nil
function XChar8005:DelaySwitchWrestleClashCamera(tRoleUUID)
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    local token = self._wrestleCamDelayToken
    self._proxy:AddTimerTask(WRESTLE_CAM_CLASH_DELAY, function()
        if self._wrestleCamDelayToken ~= token then
            return
        end
        self:SwitchWrestleCameraSet("Clash", tRoleUUID)
    end)
end

--- 关闭镜头：摘当前组+清状态，相机按buff淡出参数渐出。
---@return nil
function XChar8005:DisableWrestleCamera()
    -- 关闭/清理一律作废未触发的僵持延迟任务，防止旧任务在清理后误挂镜头。
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    local oldSet = self._wrestleCamSet
    local targetUUID = self._wrestleCamTarget
    if oldSet and targetUUID and targetUUID ~= 0 and self._proxy:CheckNpc(targetUUID) then
        self:RemoveWrestleCameraSetBuffs(oldSet, targetUUID)
    end
    self._wrestleCamSet = false
    self._wrestleCamTarget = false
    if oldSet then
        if IsDebug then
            Warning("[角力镜头Debug] 关闭镜头，原set=", oldSet)
        end
    end
end

--- 对T位放震屏magic（ShakeCamera类自带"目标本地玩家"过滤，仅T位本端生效）。
---@param tRoleUUID number
---@param magicId number
---@return any
function XChar8005:PlayWrestleCamShake(tRoleUUID, magicId)
    if not tRoleUUID or tRoleUUID == 0 or not self._proxy:CheckNpc(tRoleUUID) then
        if IsDebug then
            Warning("[角力镜头Debug] 震屏目标无效，magic=", magicId, "，target=", tRoleUUID)
        end
        return false
    end
    self._proxy:ApplyMagic(self._uuid, tRoleUUID, magicId, 1, 0, 0)
    if IsDebug then
        Warning("[角力镜头Debug] 震屏，magic=", magicId, "，target=", tRoleUUID)
    end
    return true
end

--- 离开僵持时以同Kind的正常收尾震屏替换持续震屏。
---@return nil
function XChar8005:StopWrestleCamShake()
    if not self._wrestleShakeLooping then
        return
    end
    self._wrestleShakeLooping = false
    self:PlayWrestleCamShake(self._wrestleShakeTarget, WRESTLE_SHAKE_LOOP_STOP_MAGIC)
    self._wrestleShakeTarget = false
    self._wrestleShakeMagic = false
    if IsDebug then
        Warning("[角力镜头Debug] 持续震屏停止")
    end
end

--- EnterPerform接触震、EnterDash冲刺震；Clash持续长震8006352、Punish惩罚震8006354，离开即停。
-- 僵持与惩罚震屏同Kind互切：直接播新震替换旧震，不经过8006353收尾震。
-- 断线重连/换主控快照(isResume)：任何震屏都不恢复，持续震屏残留直接清掉（不播收尾震）。
---@param stage number
---@param tRoleUUID number
---@param isResume boolean
---@return nil
function XChar8005:HandleWrestleCamShake(stage, tRoleUUID, isResume)
    if isResume then
        self:StopWrestleCamShake()
        return
    end
    if stage == EnterPerform then
        self:PlayWrestleCamShake(tRoleUUID, WRESTLE_SHAKE_ENTER_MAGIC)
    elseif stage == EnterDash then
        self:PlayWrestleCamShake(tRoleUUID, WRESTLE_SHAKE_DASH_MAGIC)
    end
    local inClashGroup = stage == Clash or stage == Punish
    if inClashGroup then
        local loopMagic = stage == Punish and WRESTLE_SHAKE_PUNISH_MAGIC or WRESTLE_SHAKE_LOOP_MAGIC
        if self._wrestleShakeLooping and self._wrestleShakeTarget ~= tRoleUUID then
            self:StopWrestleCamShake()
        end
        if (not self._wrestleShakeLooping or self._wrestleShakeMagic ~= loopMagic) and self:PlayWrestleCamShake(tRoleUUID, loopMagic) then
            self._wrestleShakeLooping = true
            self._wrestleShakeTarget = tRoleUUID
            self._wrestleShakeMagic = loopMagic
        end
    else
        self:StopWrestleCamShake()
    end
end

---@param targetX number
---@param targetZ number
---@param angleCond number[][]
---@return boolean
function XChar8005:IsPosSatisfyAngleCond(targetX, targetZ, angleCond)
    -- 如果条件为空则直接满足
    if #angleCond == 0 then
        return true
    end

    local isSatisfy = false
    -- 便利所有条件，只要满足任意一个角度条件就算成功
    for k, angleSet in ipairs(angleCond) do
        if #angleSet >= 2 then
            local from = angleSet[1]
            local to = angleSet[2]
            isSatisfy = isSatisfy or self:CheckPosInAngle(targetX, targetZ, from, to)
        end

        -- 满足条件直接跳出
        if isSatisfy then
            break
        end
    end

    return isSatisfy
end

--- 目标与自身夹角是否满足角度条件table（[角度条件table]为一个数组，其中每一个[角度条件]的结构为{[起始角度from]，[到达角度to]}的区间）
---@param targetUUID number
---@param angleCond number[][]
---@return boolean
function XChar8005:IsTarSatisfyAngleCond(targetUUID, angleCond)
    if not self._proxy:CheckNpc(targetUUID) then
        return false
    end

    local targetX, _, targetZ = self._proxy:GetNpcPositionOptimise(targetUUID)
    return self:IsPosSatisfyAngleCond(targetX, targetZ, angleCond)
end

--- 将一个数组的效果 由 自己 施加给 目标
---@param target number
---@param magicIds number[]
---@param level number
---@return nil
function XChar8005:ApplyMagicsToTarget(target, magicIds, level)
    for i, magicId in ipairs(magicIds) do
        self._proxy:ApplyMagic(self._uuid, target, magicId, level, 0, 0)
    end
end

--- 将一个数组的效果 由 自己 施加给 自己
---@param magicIds number[]
---@param level number
---@return nil
function XChar8005:ApplyMagicsToSelf(magicIds, level)
    self:ApplyMagicsToTarget(self._uuid, magicIds, level)
end

--- 给所有玩家添加效果
---@param magicIds number[]
---@param level number
---@return nil
function XChar8005:ApplyMagicsToAllPlayers(magicIds, level)
    for k, playerId in ipairs(self._proxy:GetPlayerNpcList()) do
        self:ApplyMagicsToTarget(playerId, magicIds, level)
    end
end

--- 检测玩家是否为坦克位
---@param playerId number
---@return boolean
function XChar8005:IsPlayerTank(playerId)
    return self._proxy:CheckBuffByKind(playerId, 1000487)
end

--- 检测玩家是否为输出位
---@param playerId number
---@return boolean
function XChar8005:IsPlayerCarry(playerId)
    return self._proxy:CheckBuffByKind(playerId, 1000486)
end

--- 检测玩家是否为奶/支援位
---@param playerId number
---@return boolean
function XChar8005:IsPlayerSup(playerId)
    return self._proxy:CheckBuffByKind(playerId, 1000488)
end

--- 朝目标释放技能
---@param actionId number
---@param targetUUID number
---@return nil
function XChar8005:CastActionToTarget(actionId, targetUUID)
    self._proxy:CastActionToTarget(self._uuid, actionId, targetUUID)
end

--- 强制打断当前技能后，朝目标释放技能
---@param actionId number
---@param targetUUID number
---@return nil
function XChar8005:ForceCastActionToTarget(actionId, targetUUID)
    self._proxy:AbortAction(self._uuid, true) -- 打断动作
    self:CastActionToTarget(actionId, targetUUID) -- 动作
end

--- 修正角力和多人弹刀的起始位置，该方案需要确保场景大小比角力所需空间要大，否则不给予正确修正
---@param isWrestle boolean
---@param targetUUID number
---@return nil
function XChar8005:CalcAndSetQTEInteractSafePoint(isWrestle, targetUUID)
    -- 禁用功能则不修正
    if not self._enableQTEInteractFix then
        return
    end

    -- 计算场景上下左右的值
    local left = self._battleSceneCenter.x - self._battleAreaHalfSize.x
    local right = self._battleSceneCenter.x + self._battleAreaHalfSize.x
    local top = self._battleSceneCenter.z + self._battleAreaHalfSize.z
    local bottom = self._battleSceneCenter.z - self._battleAreaHalfSize.z

    local safeRadius = self._wrestleSafeRadius
    if not isWrestle then
        safeRadius = self._multiParrySafeRadius
    end

    -- 检测当前位置是否处于安全范围内
    local myPositionX, _, myPositionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local isInsideHori = left + safeRadius <= myPositionX and right - safeRadius >= myPositionX
    local isInsideVert = top - safeRadius >= myPositionZ and bottom + safeRadius <= myPositionZ

    local safeX, safeZ = myPositionX, myPositionZ

    -- 安全直接返回
    if isInsideHori and isInsideVert then
        return
    end

    -- 不安全，计算挤压后的安全位置
    local leftDistance = myPositionX - left
    local rightDistance = right - myPositionX
    local topDistance = top - myPositionZ
    local bottomDistance = myPositionZ - bottom

    if leftDistance < safeRadius then
        safeX = left + safeRadius
    elseif rightDistance < safeRadius then
        safeX = right - safeRadius
    end

    if bottomDistance < safeRadius then
        safeZ = bottom + safeRadius
    elseif topDistance < safeRadius then
        safeZ = top - safeRadius
    end

    -- 计算目标位置并设置
    local directionX, directionZ = safeX - myPositionX, safeZ - myPositionZ
    local targetX, _, targetZ = self._proxy:GetNpcPositionOptimise(targetUUID)
    local targetSafeX, targetSafeZ = targetX + directionX, targetZ + directionZ
    self._proxy:SetNpcPositionOptimise(self._uuid, safeX, 1, safeZ, false)
    self._proxy:SetNpcPositionOptimise(targetUUID, targetSafeX, 1, targetSafeZ, false)
end

--- 检测table中是否拥有某元素
---@param tableToCheck table
---@param targetElement any
---@return boolean
function XChar8005:Contain(tableToCheck, targetElement)
    for k, v in pairs(tableToCheck) do
        if v == targetElement then
            return true
        end
    end
    return false
end

---锁定玩法相关的状态
---@param overDrive boolean
---@param tenaBreak boolean
---@param tenaChange boolean
---@param ultraHit boolean
---@param health boolean
---@param additionHit boolean
---@return nil
function XChar8005:LockGameplayState(overDrive, tenaBreak, tenaChange, ultraHit, health, additionHit)
    if overDrive then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000465, 1, 0, 0) -- 锁OD
    end
    if tenaBreak then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0) -- 锁破韧
    end
    if tenaChange then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000469, 1, 0, 0) -- 锁削韧
    end
    if ultraHit then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._immuUltraAbortMagicId, 1, 0, 0) -- 防被大招打断
    end
    if health then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000446, 1, 0, 0) -- 锁血
    end
    if additionHit then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005968, 1, 0, 0) -- 锁叠加受击
    end
end

---解锁玩法相关的状态
------@param additionHit boolean @解锁叠加受击
---@param overDrive boolean
---@param tenaBreak boolean
---@param tenaChange boolean
---@param ultraHit boolean
---@param health boolean
---@param additionHit boolean
---@return nil
function XChar8005:UnlockGameplayState(overDrive, tenaBreak, tenaChange, ultraHit, health, additionHit)
    if overDrive then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1, 0, 0) -- 解锁OD
    end
    if tenaBreak then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1, 0, 0) -- 解锁破韧
    end
    if tenaChange then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000470, 1, 0, 0) -- 解锁削韧
    end
    if ultraHit then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._cancelImmuUltraAbortMagicId, 1, 0, 0) -- 取消防被大招打断
    end
    if health then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000447, 1, 0, 0) -- 移除锁血
    end
    if additionHit then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005969, 1, 0, 0) -- 解锁叠加受击
    end
end

--- 将val的值限制在min和max之间，随后返回
---@param val number
---@param min number
---@param max number
---@return number
function XChar8005:Clamp(val, min, max)
    -- 任意参数不为数字类型，则直接返回原值
    if type(val) ~= "number" or type(min) ~= "number" or type(max) ~= "number" then
        return val
    end

    -- min 如果大于 max，则直接返回原值
    if min > max then
        return val
    end

    -- 限制值后返回
    if val < min then
        return min
    elseif val > max then
        return max
    else
        return val
    end
end

---@param targetX number
---@param targetZ number
---@param from number
---@param to number
---@return boolean
function XChar8005:CheckPosInAngle(targetX, targetZ, from, to)
    if from > to then
        return false
    end
    if abs(from) > 180 or abs(to) > 180 then
        return false
    end
    if to - from >= 360 then
        return true
    end
    local sourceX, _, sourceZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local _, yaw = self._proxy:GetNpcRotationOptimise(self._uuid)
    local radian = rad(-yaw)
    local cosine, sine = cos(radian), sin(radian)
    local forwardX, forwardZ = 0 * cosine - 1 * sine, 0 * sine + 1 * cosine
    local forwardLength = sqrt(forwardX ^ 2 + forwardZ ^ 2)
    forwardX, forwardZ = forwardX / forwardLength, forwardZ / forwardLength
    local rightRadian = rad(-90)
    local rightCosine, rightSine = cos(rightRadian), sin(rightRadian)
    local rightX, rightZ = forwardX * rightCosine - forwardZ * rightSine, forwardX * rightSine + forwardZ * rightCosine
    local rightLength = sqrt(rightX ^ 2 + rightZ ^ 2)
    rightX, rightZ = rightX / rightLength, rightZ / rightLength
    local directionX, directionZ = targetX - sourceX, targetZ - sourceZ
    local targetLength = sqrt(directionX ^ 2 + directionZ ^ 2)
    directionX, directionZ = directionX / targetLength, directionZ / targetLength
    local splitRange = from < 0 and to > 0
    local rangeCount = splitRange and 2 or 1
    for index = 1, rangeCount do
        local rangeFrom, rangeTo = from, to
        if splitRange then
            if index == 1 then
                rangeTo = 0
            else
                rangeFrom = 0
            end
        end
        local forwardDot = forwardX * directionX + forwardZ * directionZ
        local rightDot = rightX * directionX + rightZ * directionZ
        if rangeTo <= 0 and rightDot <= 0 or rangeFrom >= 0 and rightDot >= 0 then
            local absAngleMin, absAngleMax = abs(rangeFrom), abs(rangeTo)
            if rangeTo <= 0 then
                absAngleMin, absAngleMax = absAngleMax, absAngleMin
            end
            local angleBtw = deg(acos(forwardDot))
            if angleBtw >= absAngleMin and angleBtw <= absAngleMax then
                return true
            end
        end
    end
    return false
end

--- 计算目标是否在角度区间内（判断背后扇形时拆开判断，例如背后60度夹角，则调用两次，第一次-180 -150, 第二次150 180）
---@param targetUUID number
---@param from number
---@param to number
---@return boolean
function XChar8005:CheckTargetInAngle(targetUUID, from, to)
    local targetX, _, targetZ = self._proxy:GetNpcPositionOptimise(targetUUID)
    return self:CheckPosInAngle(targetX, targetZ, from, to)
end

--- 浮点数插值
---@param u number
---@param v number
---@param t number
---@param interpMode number
---@return number
function XChar8005:InterpFloat(u, v, t, interpMode)
    if interpMode == XChar8005.EInterpMode.EaseOutCubic then
        t = 1 - (1 - t) ^ 3
    end

    return u * (1 - t) + v * t
end

--- 大招激光更新逻辑
---@return nil
function XChar8005:UltraRayUpdateLogic()
    -- 逻辑阻断
    if not self._isUltraRayStart then
        return
    end

    -- 更新计时器
    local curNpcTime = self._proxy:GetNpcTime(self._uuid)
    local scaledDeltaTime = curNpcTime - self._ultraRayLastNpcTime
    self._ultraRayTimer = self._ultraRayTimer + scaledDeltaTime
    self._ultraRayLastNpcTime = curNpcTime

    -- 逻辑结束
    if self._ultraRayTimer >= self._ultraRayStopTime then
        self._isUltraRayStart = false
        return
    end

    -- 开始延迟
    if self._ultraRayTimer <= self._ultraRayStartTime then
        return
    end

    self._ultraRayIntervalTimer = self._ultraRayIntervalTimer - scaledDeltaTime
    -- 小于0则执行一次子弹逻辑
    if self._ultraRayIntervalTimer <= 0 then
        -- 确定是否对玩家释放，计算目标点
        local isCastToPlayer = self._proxy:Random(1, 100) < (self._ultraRayPickPlayerPossibility * 100)
        local isCastToPlayerSuccess = true
        local rndXOffset, rndZOffset = 0, 0
        local targetX, targetY, targetZ = 0, 0, 0
        if isCastToPlayer then
            local rndPlayerId = self:GetValueByListRandom(self._proxy:GetPlayerNpcList())
            -- 玩家不合法的话标记为释放失败，本次更改为对随机位置释放
            if rndPlayerId == nil or rndPlayerId == 0 or not self._proxy:CheckNpc(rndPlayerId) then
                isCastToPlayerSuccess = false
            else
                rndXOffset = self._proxy:Random(-100, 100) * self._ultraRayPosOffsetRange[1] / 100
                rndZOffset = self._proxy:Random(-100, 100) * self._ultraRayPosOffsetRange[2] / 100
                local playerX, _, playerZ = self._proxy:GetNpcPositionOptimise(rndPlayerId)
                targetX, targetY, targetZ = playerX + rndXOffset, self._battleSceneCenter.y + 0.2, playerZ + rndZOffset
            end
        end

        -- 朝随机位置，计算目标点
        if not isCastToPlayer or not isCastToPlayerSuccess then
            rndXOffset = self._proxy:Random(-100, 100) * self._ultraRayRandomPosRange[1] / 100
            rndZOffset = self._proxy:Random(-100, 100) * self._ultraRayRandomPosRange[2] / 100
            targetX, targetY, targetZ = self._battleSceneCenter.x + rndXOffset, self._battleSceneCenter.y + 0.2, self._battleSceneCenter.z + rndZOffset
        end

        -- 发射子弹
        self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._ultraRayMissileLaunchId, self._ultraRayMissileId, targetX, targetY, targetZ, targetX, targetY, targetZ, 1)

        -- 刷新计时器
        local rndIntervalVariant = self._proxy:Random(1, 100) / 100 * (self._ultraRayIntervalRange[2] - self._ultraRayIntervalRange[1])
        self._ultraRayIntervalTimer = self._ultraRayIntervalRange[1] + rndIntervalVariant
    end

    self._ultraPoissonDiskTimer = self._ultraPoissonDiskTimer - scaledDeltaTime
    if self._ultraPoissonDiskTimer <= 0 then
        local poissonDiskPoints = self._proxy:PoissonDiscPoints(self._ultraPoissonDiskWidth, self._ultraPoissonDiskHeight, self._ultraPoissonDiskRadius)
        -- 有效性检测
        local isValid = poissonDiskPoints ~= nil and #poissonDiskPoints > 0 and #poissonDiskPoints % 2 == 0

        if isValid then
            self._ultraPoissonDiskPerInterval = self._ultraPoissonDiskInterval / #poissonDiskPoints
            self._ultraPoissonDiskPerCount = 0
            self._ultraPoissonDiskPoints = poissonDiskPoints
        end

        -- 刷新计时器
        self._ultraPoissonDiskTimer = self._ultraPoissonDiskInterval
    end

    self._ultraPoissonDiskPerTimer = self._ultraPoissonDiskPerTimer - scaledDeltaTime
    if self._ultraPoissonDiskPerTimer <= 0 and self._ultraPoissonDiskPoints ~= nil then
        if self._ultraPoissonDiskPerCount < ((#self._ultraPoissonDiskPoints / 2) - 1) then
            local xFixedOffset = self._ultraPoissonDiskWidth / 2
            local zFixedOffset = self._ultraPoissonDiskHeight / 2
            local xIndex = self._ultraPoissonDiskPerCount * 2 + 1
            local zIndex = xIndex + 1

            local targetX = self._battleSceneCenter.x + self._ultraPoissonDiskPoints[xIndex] - xFixedOffset
            local targetY = self._battleSceneCenter.y + 0.2
            local targetZ = self._battleSceneCenter.z + self._ultraPoissonDiskPoints[zIndex] - zFixedOffset

            -- 发射子弹
            self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, self._ultraRayMissileLaunchId, self._ultraRayMissileId, targetX, targetY, targetZ, targetX, targetY, targetZ, 1)

            self._ultraPoissonDiskPerCount = self._ultraPoissonDiskPerCount + 1
            self._ultraPoissonDiskPerTimer = self._ultraPoissonDiskPerInterval
        end
    end
end

---@return nil
function XChar8005:InitFightStateMachine()
    self._fightSMTriggers = {
        activate = 0,
        enterBreak = 1,
        enterBreaking = 2,
        exitBreak = 3,
    }
    self._fightSM = RelinkStateMachine.New("白龙战斗状态机")

    self._enterNormal = function()
        self._isODBreakPending = false

        -- 每次进入一轮新的普通状态技能轴，都重新统计本轮是否触发过弹刀链。
        self._bb:SetSyncVar(self._syncKeys.normalLoopParryChainTriggered, false)
        self._bb:SetSyncVar(self._syncKeys.forceParryChainBeforeOD, false)

        if self._enableSoftFury and self._bb:GetSyncVarLocal(self._syncKeys.isFury) then
            self._curSkillSeq = self._intendSkillSeqs[3][1]
        else
            -- 重置技能轴
            local newBattleLoopIdx = self._bb:GetSyncVarLocal(self._syncKeys.battleLoopIdx) + 1
            if #self._skillSeqLoopKeys > 0 then
                if newBattleLoopIdx > #self._skillSeqLoopKeys then
                    newBattleLoopIdx = 1
                end
            else
                newBattleLoopIdx = 0
            end
            self._bb:SetSyncVar(self._syncKeys.battleLoopIdx, newBattleLoopIdx)

            -- 设立技能轴
            if newBattleLoopIdx > 0 then
                local key = self._skillSeqLoopKeys[newBattleLoopIdx]
                self._curSkillSeq = self._intendSkillSeqs[key][1]
            end
        end

        -- 技能索引刷新
        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
        -- 刷新CD
        self:RefreshSkillCD(false)
    end
    self._enterOD = function()
        if self._enableSoftFury and self._bb:GetSyncVarLocal(self._syncKeys.isFury) then
            self._curSkillSeq = self._intendSkillSeqs[3][2]
        else
            -- 设立技能轴
            local battleLoopIdx = self._bb:GetSyncVarLocal(self._syncKeys.battleLoopIdx)
            if battleLoopIdx > 0 then
                local key = self._skillSeqLoopKeys[battleLoopIdx]
                self._curSkillSeq = self._intendSkillSeqs[key][2]
            end
        end

        -- 技能索引刷新
        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)

        -- 刷新CD
        self:RefreshSkillCD(false)
    end
    self._enterODBreak = function()
        self._isODBreakPending = true

        -- 播放进入OD Break动作
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self._odBreakEnterSkill)

        -- 移除绑定强化特效
        self:ApplyMagicsToSelf(PART_EVENT_SKILLS, 1)
        -- 移除隐藏浮游炮的buff
        self:ApplyMagicsToSelf(NORMAL_BREAK_SKILLS, 1)
        -- 移除OD标记, 自身时停, 移除减伤, 添加易伤, OD结束特效
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._odMarkRemoveMagic, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005302, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005211, 1, 0, 0)
        -- 锁状态
        self:LockGameplayState(false, true, true, true, false, false)
        -- 时停, 碎屏特效，镜头拉近
        self:ApplyMagicsToAllPlayers(OD_BREAK_SKILLS, 1)

        -- 给玩家团队技能量
        local hasGiveEnergy = false
        for k, playerID in ipairs(self._proxy:GetPlayerNpcList()) do
            if not hasGiveEnergy and self._proxy:CheckNpc(playerID) and not self._proxy:IsNpcDead(playerID) then
                self._proxy:AddTeamWorkEnergy(playerID, 50) -- 给50能量
                hasGiveEnergy = true
            end
        end

        -- 超算开始特效(-> 子子弹超算持续特效)
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005174, 1)
    end
    self._enterODBreaking = function()
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, self._odBreakLoopSkill)
    end
    self._exitODBreaking = function()
        -- 退出OD Break状态
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, self._odBreakExitSkill, 0, 0)

        -- 解锁状态
        self:UnlockGameplayState(false, true, true, true, false, false)
        -- 移除易伤
        -- 超算结束特效
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005176, 1)
    end

    self._fightSM:AddState(XChar8005.EFightState.Inactive, "未激活", nil, nil, nil, huge)
    self._fightSM:AddState(XChar8005.EFightState.Normal, "常规", self._enterNormal, nil, nil, huge)
    self._fightSM:AddState(XChar8005.EFightState.OD, "OD", self._enterOD, nil, nil, huge)
    self._fightSM:AddState(XChar8005.EFightState.ODBreakStart, "ODBreak开始", self._enterODBreak, nil, nil, 1.733)
    self._fightSM:AddState(XChar8005.EFightState.ODBreaking, "ODBreak中", self._enterODBreaking, nil, self._exitODBreaking, huge)

    self._fightSM:AddTrigger(self._fightSMTriggers.activate)
    self._fightSM:AddTrigger(self._fightSMTriggers.enterBreak)
    self._fightSM:AddTrigger(self._fightSMTriggers.enterBreaking)
    self._fightSM:AddTrigger(self._fightSMTriggers.exitBreak)

    self._inactiveToNormal = function()
        return self._fightSM:CheckTrigger(self._fightSMTriggers.activate)
    end
    self._normalToOD = function()
        local isODFull = self._proxy:GetNpcAttribValueOptimise(self._uuid, OverDrive) >= self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, OverDrive)

        local isInQTEInteract = self._bb:GetSyncVarLocal(self._syncKeys.IsInQTEInteract)
        local isParryChainActive = self._bb:GetSyncVarLocal(self._syncKeys.parryChainActive)
        local parryChainPunishState = self._bb:GetSyncVarLocal(self._syncKeys.parryChainPunishState)
        local hasTriggeredParryChain = self._bb:GetSyncVarLocal(self._syncKeys.normalLoopParryChainTriggered)
        local isForcingParryChain = self._bb:GetSyncVarLocal(self._syncKeys.forceParryChainBeforeOD)

        -- 强制弹刀链已结算：OD仍满则进OD；反击扣OD后未满则恢复原普通技能轴。
        if isForcingParryChain and hasTriggeredParryChain and not isInQTEInteract and not isParryChainActive and parryChainPunishState == 0 then
            self._bb:SetSyncVar(self._syncKeys.forceParryChainBeforeOD, false)
            if isODFull then
                return true
            end

            self:RestoreNormalSkillSeqAfterForcedParryChain()
            return false
        end

        if not isODFull then
            return false
        end

        -- 弹刀链、角力或失败惩罚尚未结束时，不允许切OD，避免43起手后跳过40/41/42。
        if isInQTEInteract or isParryChainActive or parryChainPunishState ~= 0 then
            return false
        end

        if isForcingParryChain then
            -- 软狂暴切轴或换主控可能覆盖临时技能轴；43尚未开始时将其恢复回来。
            if self._curSkillSeq ~= self._forcedParryChainSeq then
                self._curSkillSeq = self._forcedParryChainSeq
                self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
                self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
                self:RefreshSkillCD(false)
            end
            return false
        end

        if hasTriggeredParryChain then
            return true
        end

        -- 本轮普通轴尚未触发43：先临时改为43->40->41->42，完整执行一次后再进OD。
        self._bb:SetSyncVar(self._syncKeys.forcedParryChainResumeCurSeqIdx, self._bb:GetSyncVarLocal(self._syncKeys.curSeqIdx))
        self._bb:SetSyncVar(self._syncKeys.forcedParryChainResumeNextSeqIdx, self._bb:GetSyncVarLocal(self._syncKeys.nextSeqIdx))
        self._bb:SetSyncVar(self._syncKeys.forceParryChainBeforeOD, true)
        self._curSkillSeq = self._forcedParryChainSeq
        self._bb:SetSyncVar(self._syncKeys.curSeqIdx, 0)
        self._bb:SetSyncVar(self._syncKeys.nextSeqIdx, 1)
        self:RefreshSkillCD(false)
        return false
    end
    self._odToODBreakStart = function()
        return self._fightSM:CheckTrigger(self._fightSMTriggers.enterBreak)
    end
    self._odBreakStartToOdBreaking = function()
        return self._fightSM:CheckTrigger(self._fightSMTriggers.enterBreaking)
    end
    self.odBreakStartToNormal = function()
        return self._fightSM:CheckTrigger(self._fightSMTriggers.exitBreak)
    end
    self.odBreakingToNormal = function()
        return self._fightSM:CheckTrigger(self._fightSMTriggers.exitBreak)
    end

    self._fightSM:AddTransition(XChar8005.EFightState.Inactive, XChar8005.EFightState.Normal, 0, self._inactiveToNormal, 0, 0)
    self._fightSM:AddTransition(XChar8005.EFightState.Normal, XChar8005.EFightState.OD, 0, self._normalToOD, 0, 0)
    self._fightSM:AddTransition(XChar8005.EFightState.OD, XChar8005.EFightState.ODBreakStart, 0, self._odToODBreakStart, 0, 0)
    self._fightSM:AddTransition(XChar8005.EFightState.ODBreakStart, XChar8005.EFightState.ODBreaking, 0, nil, 0, 0.9)
    self._fightSM:AddTransition(XChar8005.EFightState.ODBreakStart, XChar8005.EFightState.Normal, 1, self.odBreakStartToNormal, 0, 0)
    self._fightSM:AddTransition(XChar8005.EFightState.ODBreaking, XChar8005.EFightState.Normal, 0, self.odBreakingToNormal, 0, 0)

    self._onFightSMStateChangedHandler = function(previousStateId, nextStateId)
        -- 规避初始进入时候，首个stateId为nil导致报错的情况
        local previousState = nil
        if previousStateId ~= nil then
            previousState = self._fightSM:GetState(previousStateId)
        end
        local nextState = self._fightSM:GetState(nextStateId)

        -- 初始进入战斗状态时，给全场玩家加仇恨值(T+5000, 非T+1), 强制刷一遍CD
        if previousStateId == XChar8005.EFightState.Inactive and nextStateId == XChar8005.EFightState.Normal then
            local players = self._proxy:GetPlayerNpcList()
            for key, playerId in ipairs(players) do
                if self:IsPlayerTank(playerId) then
                    self._proxy:ApplyMagic(self._uuid, playerId, 8005352, 1, 0, 0)
                else
                    self._proxy:ApplyMagic(self._uuid, playerId, 8005351, 1, 0, 0)
                end
            end

            self:RefreshSkillCD(true)
        end

        -- ODBreak开始 转到 ODBreak结束，也调用一下退出的逻辑
        if previousStateId == XChar8005.EFightState.ODBreakStart and nextStateId == XChar8005.EFightState.Normal then
            -- 退出OD Break状态
            self._proxy:AbortAction(self._uuid, true)
            self._proxy:CastActionEx(self._uuid, self._odBreakExitSkill, 0, 0)

            -- 移除锁破韧
            self:UnlockGameplayState(false, true, true, true, false, false)
            -- 移除易伤
            -- 超算结束特效
            self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005176, 1)
        end

        self._bb:SetSyncVar(self._syncKeys.fightStateId, nextStateId)
    end
    self._fightSM:RegisterOnStateChanged(self._onFightSMStateChangedHandler)
end

return XChar8005
