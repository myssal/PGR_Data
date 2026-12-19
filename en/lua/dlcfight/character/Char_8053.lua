--v79
--------------------------------------------------------------------require文件--------------------------------------------------------------------
---@type XFightBase
local Base = require("Common/XFightBase")
local XFastBlackboard = require("Tools/Blackboard/XFastBlackboard")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8053 : XFightBase
---@field _combatPhaseBuffNextPollTime number
---@field _offlineThreatNextCheckTime number
---@field _offlineThreatBuffIds number[]
---@field _threatRefreshCallback fun()
---@field _combatTargetThreatRefreshTime number 无目标等待期间的本端仇恨补查节流时间。
---@field _bb XFastBlackboard|false
---@field _sequenceActionId number
---@field _sequenceActionCastId number
---@field _sequenceActionExit number
---@field _sequenceStateGuid number
---@field _nativeNormalSequenceStep number
---@field _nativeNormalSequenceProof number
---@field _sequenceReplayRequested boolean
---@field _deathBehaviorStopped boolean
---@field _mechanismParalysisImmune boolean
---@field _mechanismImmunityRebindPending boolean 换端Abort收尾后在首次Update重建独立Lua免疫。
---@field _blackBallActionTargetUUID number
---@field _blackBallCompleted boolean
---@field _blackBallDeadline number
---@field _blackBallEmitted boolean
---@field _blackBallFinalTargetUUID number
---@field _blackBallFlowActive boolean
---@field _blackBallTakeoverPending boolean
---@field _blackBallInterruptPending boolean
---@field _blackBallQteClosed boolean
---@field _blackBallQteTargetUUID number
---@field _blackBallQteMarkUUID number 本把光剑实际发出8053073的玩家，包含截止后才送达的点名。
---@field _blackBallLaserResumed boolean
---@field _breakFlowActive boolean
---@field _brokenDeadline number
---@field _brokenFlowActive boolean
---@field _brokenRecoveryApplied boolean
---@field _controlledAction table|false
---@field _cvBlackBallShown boolean
---@field _cvLaser1CastCount number
---@field _cvLaser1FollowupDeadline number
---@field _cvLaser1FollowupShown boolean
---@field _cvLaser1LastCastId number
---@field _cvSwordReactionShown boolean
---@field _cvBlackBallTransferPlayerUUID number
---@field _deferredReaction number
---@field _encounterTargetsInitialized boolean
---@field _hatchEpoch number
---@field _hatchFlowFinished boolean
---@field _hatchFlowStarted boolean
---@field _hatchFirstActionFinished boolean
---@field _hatchEndRequested boolean
---@field _hatchNpcUUID number
---@field _hatchRequested boolean
---@field _hatchSpawnRetryTime number
---@field _hpStage number
---@field _initialThreatTargets table
---@field _laserCallbackEpoch number
---@field _laserFlowActive boolean
---@field _leftTentacleDelay table|false
---@field _lianyuEndTime number
---@field _lianyuEpoch number
---@field _lianyuFinishEffectsApplied boolean
---@field _lianyuFlowActive boolean
---@field _lianyuMarkTime number
---@field _lianyuSpawned boolean
---@field _lianyuStartTime number
---@field _lianyuTimelineKill boolean
---@field _lightSwordBlackBallPending boolean
---@field _lightSwordReactionActive boolean
---@field _lightSwordSpawnDeadline number
---@field _lightSwordSpawnRetryAt number
---@field _lightSwordSpawnScheduled boolean
---@field _lightSwordSpawned boolean
---@field _lightSwordUUID number
---@field _odActivated boolean
---@field _openingDeadline number
---@field _openingFinished boolean
---@field _openingRequested boolean
---@field _openingStarted boolean
---@field _sideTentacleLeftUUID number
---@field _sideTentacleRightUUID number
---@field _sideTentacleLeftDead boolean 左触手死亡请求或死亡开始后永久停用，跨控制权同步。
---@field _sideTentacleRightDead boolean 右触手死亡请求或死亡开始后永久停用，跨控制权同步。
---@field _sideTentaclesHidden boolean
---@field _sideTentaclesRevealed boolean
---@field _sixTentacleActionDeadline number
---@field _summonedTentacleUUIDs table
---@field _summonedTentacleMaxHp1 number
---@field _summonedTentacleMaxHp2 number
---@field _summonedTentacleMaxHp3 number
---@field _summonedTentacleMaxHp4 number
---@field _summonedTentacleMaxHp5 number
---@field _summonedTentacleMaxHp6 number
---@field _summonedTentacleSettled1 boolean
---@field _summonedTentacleSettled2 boolean
---@field _summonedTentacleSettled3 boolean
---@field _summonedTentacleSettled4 boolean
---@field _summonedTentacleSettled5 boolean
---@field _summonedTentacleSettled6 boolean
---@field _taskDeadline number
---@field _threatRefreshPending boolean
local XChar8053 = XDlcScriptManager.RegCharScript(8053, "XChar8053", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local StateTreeTask = EWorldEvent.StateTreeTask
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local MissileCreate = EWorldEvent.MissileCreate
local NpcDamage = EWorldEvent.NpcDamage
local NpcCalcDamageAfter = EWorldEvent.NpcCalcDamageAfter
local NpcDie = EWorldEvent.NpcDie
local NpcGoingDie = EWorldEvent.NpcGoingDie
local NpcDying = EWorldEvent.NpcDying
local NpcWaitRevive = EWorldEvent.NpcWaitRevive
local NpcRevive = EWorldEvent.NpcRevive
local NpcLoadComplete = EWorldEvent.NpcLoadComplete
local NpcOverDriveFull = EWorldEvent.NpcOverDriveFull
local NpcEnterOverDrive = EWorldEvent.NpcEnterOverDrive
local NpcODBreakBefore = EWorldEvent.NpcODBreakBefore
local NpcODBreakAfter = EWorldEvent.NpcODBreakAfter
local NpcODExitBreakAfter = EWorldEvent.NpcODExitBreakAfter
local NpcBrokenAfter = EWorldEvent.NpcBrokenAfter
local FullChainHyperComputeEnd = EWorldEvent.FullChainHyperComputeEnd
local Paralysis = CS.StatusSyncFight.ENpcFlag.Paralysis
local RelinkPartStateChange = EWorldEvent.RelinkPartStateChange
local Camp1 = ENpcCampType.Camp1
local Running = EStateTreeRunStatus.Running
local Succeeded = EStateTreeRunStatus.Succeeded
local Failed = EStateTreeRunStatus.Failed
local Warning = XLog.Warning
local Camp2 = ENpcCampType.Camp2
local ToInt32 = CS.System.Convert.ToInt32
local Accumulate = ENpcOverDriveState.Accumulate
local OverDrive = ENpcOverDriveState.OverDrive
local Paralyzed = ENpcAction.Paralyzed
local RelinkSetAIActivate = EFightLuaEvent.RelinkSetAIActivate
local Break = ENpcOverDriveState.Break
local random = math.random
local tostring = tostring
local XVarDomain = XVarDomain
local pairs = pairs
local type = type
local sub = string.sub
local match = string.match
local tonumber = tonumber
local ipairs = ipairs
local ELuaEventTarget = ELuaEventTarget
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local OFFLINE_THREAT_CHECK_INTERVAL = 0.25
local OFFLINE_FORCE_THREAT_END_TYPE = CS.StatusSyncFight.EBuffEndType.RemoveByForceThreat
-- Magic表的MockingTarget：施放者是强仇目标，Buff挂在本体上。
local FORCE_THREAT_TAUNT_MAGICS = {
    [10525700] = true,
    [105283600] = true,
    [1054051800] = true,
    [805205500] = true,
}
local SYNC_VAR_TYPE = XFastBlackboard.ESyncVarType
local COUNTER_WARNING_MAGIC_ID = 1000507
local LEFT_TENTACLE_COUNTER_WARNING_ACTION_ID = 8054002
local HIGH_DMG_SKILL_WARNING_MAGIC_ID = 1000508
-- 扇形攻击与矩形激光；8053002/8053007当前帧事件共用同一套激光子弹。
local HIGH_DMG_SKILL_WARNING_ACTIONS = {
    [8053002] = true,
    [8053007] = true,
    [8053039] = true,
}
local FC_PARALYSIS_BUFF_ID = 1200028
local MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID = 8053088
local LIANYU_REQUEST_BUFF_ID = 8053045
local BREAK_QTE_HIT_TAGS = { EGameplayTag.Magic_RelinkDamage_HitType_Break }
local ULTRA_HIT_TAGS = { EGameplayTag.Magic_RelinkDamage_HitType_Ultra }
local HP_STAGE_LIANYU_PENDING = 2
local HP_STAGE_LIANYU_STARTED = 4
local LEFT_SIDE_TENTACLE_KIND = 8054000
local RIGHT_SIDE_TENTACLE_KIND = 8055000
local LEFT_SIDE_TENTACLE_PART = 8053001
local RIGHT_SIDE_TENTACLE_PART = 8053002
local SUMMONED_TENTACLE_PART_ID = 8054001
local SUMMONED_TENTACLE_REVEAL_ACTION_ID = 8054011
local TENTACLE_SEARCH_BLOCK_BUFF_ID = 8053023
local SEARCH_TARGET_PART_ID_MASK = 0xffffffff
local LEFT_SIDE_TENTACLE_BROKEN = 8054013
local RIGHT_SIDE_TENTACLE_BROKEN = 8054014
local LEFT_SIDE_TENTACLE_LOCK_BLOCK = 8054006
local RIGHT_SIDE_TENTACLE_LOCK_BLOCK = 8054007
local PART_STATE_ATTRIB = 4
local PART_STATE_BROKEN = 2
-- 免疫从首段激光1起手覆盖落剑、黑球及后续激光至8053019结束；8053006是机制内受击，不提前解除。
local BLACK_BALL_MECHANISM_ACTIONS = { [8053011] = true, [8053012] = true, [8053013] = true, [8053006] = true, [8053008] = true, [8053009] = true, [8053010] = true, [8053019] = true }
local BLACK_BALL_SKIP_TASKS = {
    ResolveBlackBallTarget = true,
    ConfirmLightSwordTarget = true,
    ConfirmPlayerTarget = true,
    BeginBlackBall805311 = true,
    BeginBlackBall805312 = true,
    BeginBlackBall805313 = true,
    EmitBlackBallMissiles = true,
}
local FC_PARALYSIS_ACTIVE_KEY = "FCParalysisActive"
local BREAK_FC_HOLD_KEY = "BreakFcHoldActive"
local OD_BREAK_ACTIVE_KEY = "ODBreakActive"
local OD_BREAK_HATCH_HANDOFF = 2
local OD_BREAK_EFFECTS_KEY = "ODBreakEffectsSent"
local OD_BREAK_LOCKS_KEY = "ODBreakOwnedLocks"
local OD_ATTRIB = ENpcAttrib.OverDrive
local OD_ENTRY_ACTION = 8053023
local OD_ENTRY_REQUEST_BUFF = 8053035
local OD_ACTIVE_BUFF = 8053036
local OD_ENTER_MAGIC = 1000464
local OD_ENTRY_CAST_TIME = 7
local COMBAT_PHASE_BUFF_POLL_INTERVAL = 0.25
local FIRST_OD_MECHANISM_ENDED_KEY = "FirstOdMechanismEnded"
local BLACKBOARD_KIND_INT = CS.StatusSyncFight.EBlackboardKind.Int
local BLACKBOARD_KIND_BOOL = CS.StatusSyncFight.EBlackboardKind.Bool
local SEQUENCE_KEYS = { "NormalSkillStep", "ODSkillStep" }
local NORMAL_SEQUENCE_KEEP_STEP_KEY = "NormalSequenceKeepStep"
-- 8053 状态树配套 Lua 服务层。
-- 状态树负责阶段选择、动作顺序和转移；本脚本只处理动态 UUID、动态目标和动作关键帧副作用。
-- 整体调用链：
-- 8053.json 中的 XLuaTask
--     -> EWorldEvent.StateTreeTask
--     -> StateTreeTask(npcUUID, contextId, eventName)
--     -> 本文件中对应的私有处理函数
--     -> SetStateTreeTaskContext(contextId, Running/Succeeded/Failed)
--     -> 状态树根据任务结果继续流转。
-- 重要约定：
-- 1. 本脚本不是第二套 AI，不在 Update 中选择技能；所有技能顺序均以 8053.json 为准。
-- 2. 普通 Boss 动作由状态树原生 Action Task 播放；只有释放者或目标依赖动态 UUID 时才交给 Lua。
-- 3. 会影响后续流程的标量和动态 UUID 通过 XFastBlackboard 同步；临时任务上下文在状态树重新进入叶节点时重建。
-- 4. 会阻塞状态树的 LuaTask 必须通过原始 contextId 回报终态，否则对应状态会永久停留在 Running。

-- 光剑（NpcId 8058）的固定出生位置和朝向。
-- 光剑 UUID 只能在 GenerateNpc 返回后得知，因此由 Lua 持有。

local LIGHT_SWORD_POS = { x = 32.22, y = 9.78, z = 42.9 }
local LIGHT_SWORD_ROTATION = { x = 0, y = 90, z = 0 }
-- 孵化人形（NpcId 8056）的固定出生位置和朝向。
-- 8053 只负责生成；生成完成后 8056 自己的状态树与 Char_8056 接管其全部行为。
local HATCH_POS = { x = 41.53, y = 9.86, z = 42.92 }
local HATCH_ROTATION = { x = 0, y = 90, z = 0 }
local HATCH_REPLAY_FIRST_ACTION_KEY = "HatchReplayFirstAction"
-- 炼狱六根触手（NpcId 8057）的朝向和六个固定出生点。
local TENTACLE_ROTATION = { x = 0, y = 180, z = 0 }
local TENTACLE_POSITIONS = {
    { x = 29.48, y = 8.749, z = 25.73 },
    { x = 40.6, y = 8.749, z = 21.46 },
    { x = 55.3, y = 8.749, z = 25.89 },
    { x = 28.45, y = 8.749, z = 61.48 },
    { x = 40.26, y = 8.749, z = 64.96 },
    { x = 55.43, y = 8.749, z = 60.58 },
}
-- 与90009表现脚本共用：每槽为提交序号、说话人NPC ID、运行时UUID、台词ID、触发时间（毫秒）。
-- 每颗独立清理其蓄力链；80531210保留自然生命周期，不主动销毁。
local BLACK_BALL_SHOT_DELAYS = { 0, 0.4, 0.8 }
local BLACK_BALL_SHOT_IDS = { 80531211, 80531212, 80531213 }
local BLACK_BALL_CHARGE_IDS = {
    { 80531201, 80531202 },
    { 80531208, 80531206, 80531215 },
    { 80531209, 80531207, 80531216 },
}
-- 8053090 打断黑球机制时需要一并销毁的黑球导弹模板。
-- 按模板清理可以同时覆盖 Lua 和动作关键帧生成的导弹；未生成的模板不会产生副作用。
-- 新黑球按首段→续飞段→伤害/爆炸段清理，避免销毁父弹时生成的死亡子弹残留。
local BLACK_BALL_INTERRUPT_MISSILE_IDS = {
    80531201,
    80531208,
    80531209,
    80531202,
    80531206,
    80531207,
    80531215,
    80531216,
    80531211,
    80531212,
    80531213,
    80531214,
    80531205,
    80531203,
}
-- ActionG010: 8053013 的 CastTime 为 3.26 秒，前后摇均为 0；按动作时间而非黑球4秒机制锁收回QTE。
local BLACK_BALL_QTE_CLOSE_ELAPSED = 3.26 - 2.5
local BLACK_BALL_QTE_READY_BUFF_ID = 8053092
-- 只监听三枚黑球最初出现的蓄力子弹；后续转化的子弹不重复创建连线。
-- 对应8053011第1秒、8053012第2.27秒和第5.27秒，按实际生成事件触发，不另起计时器。
local BLACK_BALL_LINK_SLOTS = {
    [80531201] = 1,
    [80531208] = 2,
    [80531209] = 3,
}
-- 8053 默认召唤物模板；8074/8083/8092/8101 通过继承后覆写对应字段。
XChar8053.LightSwordNpcId = 8058
XChar8053.HatchNpcId = 8056
XChar8053.SummonedTentacleNpcId = 8057
-- Lua 机制状态使用 NPC 域黑板同步。8074/8083/8092/8101 继承本类时会复用同一套 Key，
-- 但黑板数据按各自 NPC UUID 隔离，不会互相覆盖。
-- 状态树的 OpeningCompleted/ODBreakFlowLocked/NormalSkillStep/ODSkillStep 由状态树组件原生同步，
-- 不在这里重复注册。
XChar8053.SyncValueConfig = {
    _openingRequested = { 8053949, SYNC_VAR_TYPE.Boolean, false },
    _openingStarted = { 8053901, SYNC_VAR_TYPE.Boolean, false },
    _openingFinished = { 8053902, SYNC_VAR_TYPE.Boolean, false },
    _openingDeadline = { 8053903, SYNC_VAR_TYPE.Float, 0 },
    _sideTentacleLeftUUID = { 8053904, SYNC_VAR_TYPE.Integer, 0 },
    _sideTentacleRightUUID = { 8053905, SYNC_VAR_TYPE.Integer, 0 },
    _sideTentacleLeftDead = { 8053987, SYNC_VAR_TYPE.Boolean, false },
    _sideTentacleRightDead = { 8053988, SYNC_VAR_TYPE.Boolean, false },
    _lightSwordUUID = { 8053906, SYNC_VAR_TYPE.Integer, 0 },
    _hatchNpcUUID = { 8053907, SYNC_VAR_TYPE.Integer, 0 },
    _blackBallActionTargetUUID = { 8053908, SYNC_VAR_TYPE.Integer, 0 },
    _blackBallFinalTargetUUID = { 8053909, SYNC_VAR_TYPE.Integer, 0 },
    _lightSwordSpawnScheduled = { 8053910, SYNC_VAR_TYPE.Boolean, false },
    _lightSwordSpawned = { 8053911, SYNC_VAR_TYPE.Boolean, false },
    _lightSwordSpawnDeadline = { 8053913, SYNC_VAR_TYPE.Float, 0 },
    _hatchEpoch = { 8053914, SYNC_VAR_TYPE.Integer, 0 },
    _hatchFlowStarted = { 8053915, SYNC_VAR_TYPE.Boolean, false },
    _hatchFlowFinished = { 8053916, SYNC_VAR_TYPE.Boolean, false },
    _hatchFirstActionFinished = { 8053977, SYNC_VAR_TYPE.Boolean, false },
    _hatchEndRequested = { 8053978, SYNC_VAR_TYPE.Boolean, false },
    -- 8053021成功起手时生成8056；生成失败时按绝对时间重试，接管后保留已有UUID。
    _hatchSpawnRetryTime = { 8053964, SYNC_VAR_TYPE.Float, 0 },
    _blackBallEmitted = { 8053917, SYNC_VAR_TYPE.Boolean, false },
    _blackBallCompleted = { 8053918, SYNC_VAR_TYPE.Boolean, false },
    _blackBallDeadline = { 8053919, SYNC_VAR_TYPE.Float, 0 },
    _brokenDeadline = { 8053920, SYNC_VAR_TYPE.Float, 0 },
    _brokenRecoveryApplied = { 8053921, SYNC_VAR_TYPE.Boolean, false },
    _breakFlowActive = { 8053922, SYNC_VAR_TYPE.Boolean, false },
    _lianyuStartTime = { 8053923, SYNC_VAR_TYPE.Float, 0 },
    _lianyuEpoch = { 8053924, SYNC_VAR_TYPE.Integer, 0 },
    _lianyuMarkTime = { 8053925, SYNC_VAR_TYPE.Float, 0 },
    _lianyuEndTime = { 8053926, SYNC_VAR_TYPE.Float, 0 },
    _lianyuSpawned = { 8053927, SYNC_VAR_TYPE.Boolean, false },
    _lianyuTimelineKill = { 8053928, SYNC_VAR_TYPE.Boolean, false },
    _sideTentaclesHidden = { 8053929, SYNC_VAR_TYPE.Boolean, false },
    _sideTentaclesRevealed = { 8053930, SYNC_VAR_TYPE.Boolean, false },
    _lianyuFinishEffectsApplied = { 8053931, SYNC_VAR_TYPE.Boolean, false },
    _sixTentacleActionDeadline = { 8053932, SYNC_VAR_TYPE.Float, 0 },
    _lightSwordReactionActive = { 8053933, SYNC_VAR_TYPE.Boolean, false },
    _lightSwordBlackBallPending = { 8053934, SYNC_VAR_TYPE.Boolean, false },
    _taskDeadline = { 8053935, SYNC_VAR_TYPE.Float, 0 },
    _hpStage = { 8053936, SYNC_VAR_TYPE.Integer, 0 },
    _encounterTargetsInitialized = { 8053937, SYNC_VAR_TYPE.Boolean, false },
    _odActivated = { 8053938, SYNC_VAR_TYPE.Boolean, false },
    -- 1血只提出转阶段请求；已开始的机制必须在真实收尾节点放行，不能按短暂的Buff空档判断结束。
    _hatchRequested = { 8053950, SYNC_VAR_TYPE.Boolean, false },
    _laserFlowActive = { 8053951, SYNC_VAR_TYPE.Boolean, false },
    _lianyuFlowActive = { 8053952, SYNC_VAR_TYPE.Boolean, false },
    -- 机制期间的反应事件只发一次，先锁存，收尾后由状态树处理：0=无，1=Broken，2=OD Break。
    _deferredReaction = { 8053953, SYNC_VAR_TYPE.Integer, 0 },
    -- 点名转移使用独立的回调世代，不随首次落剑倒计时变化。
    _laserCallbackEpoch = { 8053954, SYNC_VAR_TYPE.Integer, 0 },
    -- Broken演出期间阻止其他机制；5秒收尾或被OD插入时清除，炼狱仍另查引擎真实破韧状态。
    _brokenFlowActive = { 8053955, SYNC_VAR_TYPE.Boolean, false },
    -- 仅在“黑球与光剑动态目标”子流程中为 true，用于限制 8053090 的中断范围。
    _blackBallFlowActive = { 8053956, SYNC_VAR_TYPE.Boolean, false },
    -- 8053090 到达后锁存一次中断请求，动作由8053093的瘫痪自然打断；状态树只完成机制清理。
    _blackBallInterruptPending = { 8053957, SYNC_VAR_TYPE.Boolean, false },
    _blackBallQteClosed = { 8053965, SYNC_VAR_TYPE.Boolean, false },
    _blackBallQteTargetUUID = { 8053966, SYNC_VAR_TYPE.Integer, 0 },
    _blackBallLaserResumed = { 8053967, SYNC_VAR_TYPE.Boolean, false },
    _blackBallQteMarkUUID = { 8053968, SYNC_VAR_TYPE.Integer, 0 },
    -- 与激光整链锁分开：从8053008成功起手持有，8053019真实退出时结束，换端不能重置。
    _mechanismParalysisImmune = { 8053958, SYNC_VAR_TYPE.Boolean, false },
    -- 技能起手语音按真实 CastId 去重；截止时间用战斗时间同步，换端后继续等待剩余的4秒。
    _cvLaser1CastCount = { 8053971, SYNC_VAR_TYPE.Integer, 0 },
    _cvLaser1LastCastId = { 8053972, SYNC_VAR_TYPE.Integer, -1 },
    _cvLaser1FollowupDeadline = { 8053973, SYNC_VAR_TYPE.Float, 0 },
    _cvLaser1FollowupShown = { 8053974, SYNC_VAR_TYPE.Boolean, false },
    _cvSwordReactionShown = { 8053975, SYNC_VAR_TYPE.Boolean, false },
    _cvBlackBallShown = { 8053976, SYNC_VAR_TYPE.Boolean, false },
    _cvBlackBallTransferPlayerUUID = { 8053979, SYNC_VAR_TYPE.Integer, 0 },
    _nativeNormalSequenceProof = { 8053970, SYNC_VAR_TYPE.Integer, 0 },
}
-- XFastBlackboard 不支持 Lua 数组，因此把固定上限的 UUID、最大血量和死亡结算拆成标量槽位同步。
local SUMMONED_TENTACLE_MAX_HP_FIELDS = {}
local SUMMONED_TENTACLE_SETTLED_FIELDS = {}
for i = 1, 6 do
    local maxHpField = "_summonedTentacleMaxHp" .. i
    local settledField = "_summonedTentacleSettled" .. i
    SUMMONED_TENTACLE_MAX_HP_FIELDS[i] = maxHpField
    SUMMONED_TENTACLE_SETTLED_FIELDS[i] = settledField
    XChar8053.SyncValueConfig[maxHpField] = { 8053980 + i, SYNC_VAR_TYPE.Integer, 0 }
    XChar8053.SyncValueConfig[settledField] = { 8053990 + i, SYNC_VAR_TYPE.Boolean, false }
    XChar8053.SyncValueConfig["_summonedTentacleUUID" .. i] = {
        8053938 + i,
        SYNC_VAR_TYPE.Integer,
        0,
    }
end
for i = 1, 4 do
    XChar8053.SyncValueConfig["_initialThreatTargetUUID" .. i] = {
        8053944 + i,
        SYNC_VAR_TYPE.Integer,
        0,
    }
end
-- 连线本身由AddLink原生同步；保存Id和已出现槽位，接管后仍能准确转移/清理，且不提前生成后续连线。
for i = 1, 3 do
    XChar8053.SyncValueConfig["_blackBallLinkId" .. i] = {
        8053957 + i,
        SYNC_VAR_TYPE.Integer,
        0,
    }
    XChar8053.SyncValueConfig["_blackBallLinkSpawned" .. i] = {
        8053960 + i,
        SYNC_VAR_TYPE.Boolean,
        false,
    }
end

local OPENING_SYNC_FIELDS = { "_openingRequested", "_openingStarted", "_openingFinished" }
local BLACK_BALL_INTERRUPT_BUFF_KINDS = { 8053013, 8053039, 8053040, 8053042, 8053074, 8053075 }
local HE_BAO_MIN_POINT_COUNT = 1 -- 每次HeBao先随机保底1个点位，其余点位各按10%概率筛选。

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
local _sixTentacleActors = {}
local _bossActorUUIDs = {}
local _summonedTentacleAIEvent = { NpcUUid = 0, IsActivated = false, LianyuBossUUID = 0 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XChar8053:Ctor(proxy)
    Base.Ctor(self, proxy)
    proxy:RegisterEvent(NpcCastActionBefore)
end

---初始化当前 8053 实例持有的运行时机制数据。
---所有 UUID 初始值使用 0 表示“尚未生成/尚未找到/已经失效”。
---参数 isGainControl 由基类传入；同步字段会优先从 NPC 黑板恢复，不再在接管时重置。
---@param isGainControl boolean
---@return nil
function XChar8053:ScriptInit(isGainControl)
    if self._breakMirrorRearm then
        self._breakMirrorRearm()
    end
    self._combatPhaseBuffNextPollTime = 0
    self._offlineThreatNextCheckTime = 0
    self._offlineThreatBuffIds = self._offlineThreatBuffIds or {}
    self._lightSwordSpawnRetryAt = 0
    self._mechanismImmunityRebindPending = isGainControl
    self._combatTargetThreatRefreshTime = 0
    self._deathBehaviorStopped = self._deathBehaviorStopped or false
    self._sequenceActionId = 0
    self._sequenceStateGuid = 0
    self._sequenceActionCastId = -1
    self._sequenceActionExit = 0
    self._nativeNormalSequenceStep = -1
    self._sequenceReplayRequested = false
    Base.ScriptInit(self, isGainControl)
    self:InitSyncValues()
    self._blackBallTakeoverPending = isGainControl and self._blackBallFlowActive and not self._blackBallLaserResumed and not self._blackBallInterruptPending
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:StopDeathBehaviors()
        return
    end
    if isGainControl and self._blackBallQteMarkUUID > 0 then
        -- 换端可能丢掉上一端尚未执行的撤权回调；同步点名仍有效时不动按钮。
        self:QueueInvalidBlackBallQteCleanup(self._blackBallQteMarkUUID)
    end
    if self._lianyuFlowActive then
        self:FindSideTentacles()
    end
    self:RefreshMechanismParalysisImmunity()
    if self._hatchFlowStarted and not self._hatchFlowFinished then
        -- 接管后补回孵化入口和锁1血保护，不能因Buff表现丢失退回普通技能组。
        if not self._proxy:CheckBuffByKind(self._uuid, 1000446) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000446, 1, 0, 0)
        end
        if not self._proxy:CheckBuffByKind(self._uuid, 8053044) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8053044, 1, 0, 0)
        end
    end
    -- 已同步且仍存在的连线不重复创建；只恢复本轮已经出现、但表现已丢失的槽位。
    if not self._blackBallTakeoverPending then
        for i = 1, 3 do
            self:CreateBlackBallLink(i)
        end
    end
    -- 8053033由状态树开场叶释放；仅9012002提出请求，不能在接管控制权时重新放动作。
    -- started/finished与NPC黑板同步，开场入口及动作叶都会核对，避免树恢复到Root或旧动作叶时重播。
    -- 开场总等待的绝对截止时间；在 8053033 开始播放时记录，确保 12 秒与动作并行计算。
    -- 场景中原本就存在的左右常驻触手，首次使用时通过 BuffKind 8054000/8055000 查找。
    -- 本轮触手炼狱动态生成的 8057 UUID 列表。
    self:RestoreSummonedTentacleUUIDs()
    self:PollSummonedTentacleDeaths()
    -- 光剑、孵化人形以及黑球当前动态目标。
    -- 原版 8053011/8053012/8053013 的动作目标始终是光剑；8053073 只会改变 8053013 起手时
    -- 三枚导弹的最终目标。两者必须分开保存，不能让点名提前改变动作朝向。
    -- 光剑只允许在第一次 8053008 起手后生成一次；原版不会在光剑死亡后重复生成。
    -- GenerateNpc 已经执行过的永久锁；即使光剑随后死亡，也绝不再次生成。
    -- 孵化按真实动作衔接：8053021完成后生成8056，8056009起手放行8053022，后者完成才死亡。
    -- 黑球第三段起手后仍需保持到原始 4 秒截止时间。
    -- Broken 的 5 秒恢复从事件触发时计算，不在动作链结束后重新计时。
    -- Break 活跃标记只在 8053036 完整结束后的 FinishBreak 清除。
    -- OD→Break 之间更早、更严格的技能门控由状态树黑板 ODBreakFlowLocked 负责。
    -- 触手炼狱的固定时间轴以 8053037 起手时刻为零点。
    -- 普通/OD 连招里的常驻触手拥有独立的原版恢复时间，不能只等待动作退出。
    self._leftTentacleDelay = false
    -- 由 Lua 替状态树控制的动作上下文；用于等待一个或多个动态 NPC 的动作真实退出。
    self._controlledAction = false
    -- 光剑落下会通过 8053012 强制打断 Boss 并播放 8053006。
    -- 该标记用于让黑球/激光动作原地等待受击动作结束，避免硬直期间连续推进多个节点。
    -- 落剑可能发生在两个状态叶交接之间；该锁跨叶保留“8053006结束后必须先进黑球”的决定。
    -- 通用延时任务的绝对截止战斗时间。同一时刻状态树只会激活一个使用该字段的延时叶。
    -- HP 阶段：0=等待初始化首帧，1=等待40%/10%，2=已触发40%，3=已触发10%。
    -- 原版会在首次获取到玩家后立刻查找常驻触手并添加 8054006/8054007；
    -- 不能等到 8053033 与 12 秒开场流程全部结束后才做。
    -- OD 满事件只允许首次添加一次 8053035。
    -- 记录已补充初始仇恨的玩家 UUID；同一个玩家实例只随机并添加一次。
    -- 玩家重生或中途加入后若产生新 UUID，会被后续扫描视为新目标并自动补加。
    self:RestoreInitialThreatTargets()
    self._proxy:SetNpcIgnoreObstacle(self._uuid, 11, true)
    -- 初始化先尝试一次；晚生成玩家由 NpcLoadComplete 事件补入。
    self:TryAddInitialThreatToPlayers()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---FC空间结束独立于Boss瘫痪Buff；机制免疫期间也补查仇恨，不要求玩家再次攻击。
---@param isForceEnd boolean
---@return nil
function XChar8053:OnFullChainHyperComputeEnd(isForceEnd)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    -- 空间结束事件可能早于状态树恢复Tick；本体仍暂停时也允许主控补查。
    if npc and npc.IsLocalControl then
        self:TryAddInitialThreatToPlayers()
        self:ScheduleThreatRefresh()
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8053:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
        if self._hatchFlowFinished then
            self:KillHatchSideTentacles()
            -- 转阶段收尾仍等服务器确认死亡后销毁，不把锁1血阶段提前视为死亡。
            self._proxy:DestroyNpcDelay(self._uuid)
        end
        return
    end
    if isPlayer then
        self:ScheduleThreatRefresh()
    else
        self:MarkSideTentacleDead(npcUUID)
        self:SettleSummonedTentacleDeath(npcUUID)
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8053:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---自身死亡立即停止战斗；本轮炼狱触手在死亡开始时结算，避免销毁后无法读取血量上限。
---@param npcUUID number
---@return nil
function XChar8053:OnNpcGoingDieEvent(npcUUID)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
    else
        self:MarkSideTentacleDead(npcUUID)
        self:SettleSummonedTentacleDeath(npcUUID)
    end
end

---@param npcUUID number
---@return nil
function XChar8053:OnNpcDyingEvent(npcUUID)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
    else
        self:MarkSideTentacleDead(npcUUID)
        self:SettleSummonedTentacleDeath(npcUUID)
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8053:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8053:OnNpcLoadCompleteEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---动作成功起手时启动原版中与动作并行的计时和副作用。
---这些逻辑不能放在动作结束后的状态树叶，否则每一环都会被动作时长整体后移。
---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
---@return nil
function XChar8053:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    local cvPlayerUUID = self._cvBlackBallTransferPlayerUUID or 0
    if skillId == 1054093 and isAbort ~= true and cvPlayerUUID > 0 and launcherId == cvPlayerUUID then
        self:SetSyncValue("_cvBlackBallTransferPlayerUUID", 0)
        self:PlayActionCv(102, 1054, launcherId)
    end
    if self._hatchFlowStarted and launcherId == self._hatchNpcUUID and skillId == 8056009 and isAbort ~= true then
        -- 只接收本体实际生成的人形，其他8056或其他动作不能放行本体收尾。
        self:SetSyncValue("_hatchEndRequested", true)
        return
    end
    if isAbort ~= true then
        self:MarkSequenceActionStarted(launcherId, skillId)
    end
    -- 兽形黄光由所属左触手实际出招；必须在非本体事件过滤前通知角色，不把本体兜底动作当弹刀。
    if isAbort ~= true and skillId == LEFT_TENTACLE_COUNTER_WARNING_ACTION_ID and launcherId == self._sideTentacleLeftUUID
        and not self._sideTentacleLeftDead and not self._deathBehaviorStopped and not self._hatchFlowStarted then
        local proxy = self._proxy
        local npc = proxy.Level:GetActor(self._uuid)
        if npc and npc.IsLocalControl and not proxy:IsNpcDead(self._uuid) then
            -- 优先使用触手动作的目标；位置型事件无目标时沿用该触手的战斗目标，不另选玩家。
            local targetUUID = targetId or 0
            if targetUUID <= 0 then
                targetUUID = proxy:GetFightTargetId(launcherId)
            end
            if proxy:IsPlayerNpc(targetUUID) and not proxy:IsNpcDead(targetUUID) then
                proxy:ApplyMagic(self._uuid, targetUUID, COUNTER_WARNING_MAGIC_ID, 1, 0, 1)
            end
        end
    end
    if launcherId ~= self._uuid or isAbort == true then
        return
    end

    -- 仅本体主控在指定技能起播时挂事件标记，由关卡音频播放器播赛利卡预警。
    if HIGH_DMG_SKILL_WARNING_ACTIONS[skillId] and not self._deathBehaviorStopped and not self._hatchFlowStarted then
        local proxy = self._proxy
        local npc = proxy.Level:GetActor(self._uuid)
        if npc and npc.IsLocalControl and not proxy:IsNpcDead(self._uuid) then
            proxy:ApplyMagic(self._uuid, self._uuid, HIGH_DMG_SKILL_WARNING_MAGIC_ID, 1, 0, 1)
        end
    end

    if self._mechanismParalysisImmune and not BLACK_BALL_MECHANISM_ACTIONS[skillId] then
        -- 真正起播非机制技能即结束免疫；准备叶、等待叶和机制内受击不算离开机制。
        self:SetSyncValue("_mechanismParalysisImmune", false)
    end
    self:RefreshMechanismParalysisImmunity()
    if skillId ~= 8053008 then
        self:PlayFirstActionCv(skillId)
    end

    -- 孵化期间只接受孵化动作的副作用，防止旧动作通知重新挂出攻击计时器。
    if self._hatchFlowStarted and skillId ~= 8053021 and skillId ~= 8053022 then
        return
    end

    if skillId == 8053033 then
        self:MarkOpeningActionStarted()
    elseif skillId == 8053008 then
        if not self:TryBeginLaserFlow() then
            return
        end
        -- 只记录首次起手的绝对截止时间；换端补播不重计时，也不依赖旧主端的Timer。
        if not self._lightSwordSpawnScheduled and not self._blackBallLaserResumed then
            if self._lightSwordSpawnDeadline <= 0 and not self._lightSwordSpawned then
                self:SetSyncValue("_lightSwordSpawnDeadline", self._proxy:GetFightTime() + 4)
            end
            self:SetSyncValue("_lightSwordSpawnScheduled", true)
        end
        -- 首段激光起手就给本体免疫，不等待4秒后的光剑生成或黑球目标解析。
        if not self._mechanismParalysisImmune then
            self:SetSyncValue("_mechanismParalysisImmune", true)
            self:RefreshMechanismParalysisImmunity()
        end
        -- 激光1的玩家效果与 8053008 同时开始。
        self:ApplyLaserPlayerEffects()
        self:ApplyLaserSwordVariant()
        -- 原版每次重新进入激光1的8053008时，都会给黑球最终目标添加8053079，
        -- 清除落剑点名与范围判定特效；首次8053008尚无目标时不执行。
        if self._proxy:CheckBuffByKind(self._uuid, 8053075) and self:ActorExists(self._blackBallFinalTargetUUID) and self._blackBallFinalTargetUUID ~= self._lightSwordUUID then
            self:ClearLightSwordTargetMarks(self._blackBallFinalTargetUUID)
        end
        self:PlayFirstActionCv(skillId)
    elseif skillId == 8053019 then
        -- 激光2的玩家效果与第一段 8053019 同时开始。
        self:ApplyLaserPlayerEffects()
    elseif skillId == 8053018 then
        self:ApplyLaserSwordVariant()
        -- 原JiGuangSkill2第二次调用先起手8053018、再把索引加到3，因此这些收尾Magic
        -- 与8053018起手同帧添加；状态树仍会等待8053018真实退出后才离开激光2。
        self:ApplyLaser2FinishEffects()
    elseif skillId == 8053010 then
        -- 换端若丢了蓄力时设置的激光分型，射击帧仍有且只有一种有效分型。
        if not self._proxy:CheckBuffByKind(self._uuid, 8053017) and not self._proxy:CheckBuffByKind(self._uuid, 8053018) then
            self:ApplyLaserSwordVariant()
        end
        -- 原JiGuangSkill1第三次调用先起手8053010、再把索引加到4，并立即添加8053040。
        if self._proxy:CheckBuffByKind(self._uuid, 8053042) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8053040, 1, 0, 0)
        end
    elseif skillId == 8053013 then
        -- 黑球第三段起手发出第一颗，保留原有的4秒机制锁定窗口。
        self:EmitBlackBallMissiles(nil)
    elseif skillId == 8053021 then
        self:StartHatchTimeline()
    elseif skillId == 8053037 then
        -- 只有实际放出炼狱动作才消费40%请求；入口暂缓或换端重选不算消费。
        if self._hpStage == HP_STAGE_LIANYU_PENDING then
            self:SetSyncValue("_hpStage", HP_STAGE_LIANYU_STARTED)
        end
        self:SetSyncValue("_lianyuFlowActive", true)
        self:FindSideTentacles()
        self:RefreshMechanismParalysisImmunity()
        -- 触手炼狱的所有关键节点均以 8053037 起手时刻为基准。
        local now = self._proxy:GetFightTime()
        self:SetSyncValue("_lianyuStartTime", now)
        self:SetSyncValue("_lianyuMarkTime", now + 31)
        self:SetSyncValue("_lianyuEndTime", now + 31.5)
        self:SetSyncValue("_lianyuSpawned", false)
        self:SetSyncValue("_lianyuTimelineKill", false)
        self:SetSyncValue("_sideTentaclesHidden", false)
        self:SetSyncValue("_sideTentaclesRevealed", false)
        self:SetSyncValue("_lianyuFinishEffectsApplied", false)
        -- 隐藏事件位于 8053037 的 T0。直接在动作成功起手时先执行一次，避免同帧关键帧事件
        -- 因监听时序未到而漏发；关键帧回调仍保留为第二次幂等兜底。
        self:HideSideTentacles(nil)
    elseif skillId == 8053036 then
        -- 原版退出 Break 时先施加 8053038，再播放 8053036。
        -- 此处只是动作起手，不能提前把 Break 标记清掉；状态树会在动作完整结束后调用 FinishBreak。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053038, 1, 0, 0)
    elseif skillId == 8053038 then
        -- 8053038 固定动作由状态树原生 CastAction Task 负责释放；Lua只承接动作起手后的动态副作用。
        -- 新一轮 epoch 在动作真正起手后再推进，避免状态树尝试释放失败时误清理当前炼狱对象。
        self:SetSyncValue("_lianyuEpoch", self._lianyuEpoch + 1)
        self:SetSyncValue("_lianyuTimelineKill", true)
        -- 常规情况已在 8053037 的 T31.5 关键帧让触手现身；若六触手提前全灭，
        -- 该关键帧不会发生，因此这里仍保留一次幂等兜底。
        self:RevealSideTentacles(nil)
        self:ApplyLianyuFinishEffects()
    end
end

---处理 Boss 本体的左右触手部位破坏事件。
---只结算首次进入已破坏态：先禁锁，再关闭部位、走触手死亡和本体反应。
---@param attackerUUID number
---@param targetNpcUUID number
---@param partId number
---@param oldState number
---@param newState number
---@param isLocal boolean
---@return nil
function XChar8053:OnRelinkPartStateChange(attackerUUID, targetNpcUUID, partId, oldState, newState, isLocal)
    if not isLocal or targetNpcUUID ~= self._uuid or newState ~= PART_STATE_BROKEN or oldState == PART_STATE_BROKEN then
        return
    end
    if partId ~= LEFT_SIDE_TENTACLE_PART and partId ~= RIGHT_SIDE_TENTACLE_PART then
        return
    end
    local isLeft = partId == LEFT_SIDE_TENTACLE_PART
    self._proxy:ApplyMagic(self._uuid, self._uuid, isLeft and LEFT_SIDE_TENTACLE_LOCK_BLOCK or RIGHT_SIDE_TENTACLE_LOCK_BLOCK, 1, 0, 0)
    self:FindSideTentacles()
    if isLeft then
        self._proxy:ApplyMagic(self._uuid, self._uuid, LEFT_SIDE_TENTACLE_BROKEN, 1, 0, 0)
        self:KillSideTentacle(self._sideTentacleLeftUUID)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, RIGHT_SIDE_TENTACLE_BROKEN, 1, 0, 0)
        self:KillSideTentacle(self._sideTentacleRightUUID)
    end
    self._proxy:SendUIEvent(partId, 3, attackerUUID)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80530001, 1, 0, 0)
    self:RepairSelfThreat()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80530002, 1, 0, 0)
end

---接收全局动作退出事件，并只消费当前 _controlledAction 关心的动作。
---这里不直接结束状态树任务：事件仅记录完成情况，实际终态由下一个 TickTask 统一回报。
---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort number
---@return nil
function XChar8053:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid and skillId == self._sequenceActionId and self._sequenceActionCastId >= 0
        and self._proxy:GetNpcSkillActionCastId(self._uuid, skillId) == self._sequenceActionCastId then
        self._sequenceActionExit = isAbort == true and -1 or 1
    end
    if launcherId == self._uuid and skillId == OD_ENTRY_ACTION and not self._proxy:IsNpcDead(self._uuid) then
        -- 换端强制Abort也执行FinalMagic，可能消耗准备标记，但并不代表5.5秒的真实OD帧已执行。
        local odState = self:GetOverDriveStateValue()
        if isAbort ~= true and odState == Accumulate and not self:HasHatchRequest() then
            self._proxy:ApplyMagic(self._uuid, self._uuid, OD_ENTER_MAGIC, 1, 0, 0)
            odState = self:GetOverDriveStateValue()
        end
        self:RefreshOdEntryRequest(odState)
    end
    if launcherId == self._uuid and skillId == 8053013 and isAbort ~= true then
        self:CloseBlackBallQteWindow()
    end
    if launcherId == self._uuid and skillId == 8053019 and isAbort ~= true then
        -- 正常播放结束才结算；换端产生的Abort不结束免疫，接管端仍重播中断动作。
        self:SetSyncValue("_mechanismParalysisImmune", false)
        self:RefreshMechanismParalysisImmunity()
    end
    if launcherId == self._uuid and skillId == 8053021 and isAbort ~= true and (self._hatchRequested or self._hatchFlowStarted) then
        if not self._hatchFlowStarted then
            self:StartHatchTimeline() -- 漏收起播事件时，以真实正常退出补齐孵化开始，不接受Abort。
        end
        if self._hatchFlowStarted then
            self:SetSyncValue("_hatchFirstActionFinished", true)
        end
    end
    -- 8053033只要已经退出就不再阻塞状态树。正常结束仍会通过FinalMagic 8053060正式放行；
    -- 被外部动作中断时也进入后续12秒总时长等待，避免永久卡在开场叶。
    if launcherId == self._uuid and skillId == 8053033 then
        self:SetSyncValue("_openingFinished", true)
    end

    if launcherId == self._uuid and skillId == 8053002 then
        if IsDebug then
            Warning("瘫痪中断成功")
        end
    end

    -- 8053006无论正常结束还是再次被打断，都必须解除等待；下一次Tick会转入黑球首节点。
    if launcherId == self._uuid and skillId == 8053006 then
        self:SetSyncValue("_lightSwordReactionActive", false)
        -- “逆刃”生效提示移到落剑受击动作正常结束时；换端或其他中断不提前播放。
        if isAbort ~= true and not self._cvSwordReactionShown then
            self:SetSyncValue("_cvSwordReactionShown", true)
            self:PlayActionCv(3)
        end
    end

    local action = self._controlledAction
    if not action or skillId ~= action.ActionId or action.StartPending then
        return
    end
    for i = 1, #action.Actors do
        if launcherId == action.Actors[i] then
            -- 这是落剑受击主动 Abort 当前机制动作产生的退出事件；当前叶已登记为等待 8053006，
            -- 不能再把这次旧动作退出写成新一轮动作的完成信号。
            if isAbort == true and action.InterruptedByLightSwordReaction then
                return
            end
            action.Finished[launcherId] = true
            action.Interrupted = action.Interrupted or isAbort == true
            return
        end
    end
end

---只屏蔽迟到的彩蛋终结伤害；10543801也被常规动作1054038使用，不能按MagicId一并清零。
---@param eventArgs AfterDamageCalcEventArgs
---@return nil
function XChar8053:AfterDamageCalc(eventArgs)
    if (self._blackBallLaserResumed or self._blackBallTakeoverPending) and eventArgs.Target == self._uuid and eventArgs.SkillActionId == 1054095 and eventArgs.Id == 10543801 then
        self._proxy:SetAfterDamageMagicContext(eventArgs.ContextId, 0, 0, 0)
        self._proxy:SetAfterDamageMagicContextBreak(eventArgs.ContextId, 0)
    end
end

---到1血时立即锁存请求；机制中延迟放行，普通战斗/Break沿用状态树原有的转阶段入口。
---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param physicalDamage number
---@param elementDamage number
---@param elementType number
---@param realDamage number
---@param isCritical boolean
---@param skillActionId number
---@param magicTags number
---@return nil
function XChar8053:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags)
    if targetId ~= self._uuid then
        return
    end
    self:UpdateHpStage()
    if self._proxy:GetNpcAttribValueOptimise(self._uuid, 0) == 1 then
        self:RequestHatch()
    end
    -- 破韧QTE特效按命中触发，不受受击动作的阶段限制。
    if GameplayTag.CSMatchAnyTag(magicTags, BREAK_QTE_HIT_TAGS) then
        self:ApplyBrokenEffectBuffs()
    end
    -- 只认大招受击判定，不按必杀伤害分类或动作ID放行。
    if GameplayTag.CSMatchAnyTag(magicTags, ULTRA_HIT_TAGS) then
        self:RequestTaggedHit()
    end
end

---只在正常选技或受击叶内接受；受击动作不消耗上一招的序号。
function XChar8053:RequestTaggedHit()
    local context = self:GetSequenceContext()
    local proxy, uuid = self._proxy, self._uuid
    if not context or not context.Tree.Blackboard:TryGetIndex("TaggedHitState")
        or self:HasHatchRequest() or self._laserFlowActive or self._lianyuFlowActive
        or self._brokenFlowActive or self._lightSwordReactionActive or self:IsOdBreakExclusive()
        or proxy:GetNpcInBrokenState(uuid) or proxy:CheckBuffByKind(uuid, FC_PARALYSIS_BUFF_ID)
        or proxy:CheckBuffByKind(uuid, 1000465) or proxy:CheckBuffByKind(uuid, 1000467) or proxy:CheckBuffByKind(uuid, 1000469) then
        return
    end
    for i = context.ActivePath.Count - 1, 0, -1 do
        -- 运行态的状态ID是字符串，不能直接与编辑器的数字GUID比较。
        local stateId = context.Tree.States[context.ActivePath[i]].Id
        if stateId == "805300014" or stateId == "805300015" or stateId == "805300102" or stateId == "805480000" or stateId == "805960010" then
            local state = context.Blackboard:GetInt("TaggedHitState")
            if state <= 0 and self:SetSequenceInt(context, "TaggedHitState", state == -1 and 2 or 1) then
                self._taggedHitDeadline = proxy:GetFightTime() + 0.2
            end
            return
        end
    end
end

---OD 首次充满时添加 8053035，作为状态树 OD 激活分支的条件与事件丢失兜底。
---免疫瘫痪由黑球机制单独持有，OD开启不再给普通OD技能组持续免疫。
---8053.json 的战斗选择器同时监听 NpcOverDriveFull，并立即响应式转入 8053023；
---Lua 这里只维护原版 Buff，不直接 Abort/CastAction，避免与状态树争抢动作控制权。
---@param targetUUID number
---@return nil
function XChar8053:OnNpcOverDriveFull(targetUUID)
    if targetUUID ~= self._uuid or self._odActivated or self:HasHatchRequest() then
        return
    end
    self:SetSyncValue("_odActivated", true)
    self._proxy:ApplyMagic(self._uuid, self._uuid, OD_ENTRY_REQUEST_BUFF, 1, 0, 0)
end

---机制运行中只记录反应请求，避免父事件打断后永远无法执行机制的最终解锁节点。
---@param targetUUID number
---@return nil
function XChar8053:OnNpcODBreakBefore(targetUUID)
    if targetUUID == self._uuid and not self._hatchFlowStarted and (self._laserFlowActive or self._lianyuFlowActive) then
        self:SetSyncValue("_deferredReaction", 2)
    end
end

---实际进入OD时添加白龙同款减伤，不在OD条充满时提前添加。
---@param targetUUID number
---@return nil
function XChar8053:OnNpcEnterOverDrive(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005552, 1, 0, 0)
end

---Break成立即关闭首次OD机制窗口，取消黑球/激光；本体Break动作仍由状态树处理。
---@param targetUUID number
---@return nil
function XChar8053:OnNpcODBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0)
    self:InterruptSideTentaclesForReaction()
    self:ApplyOdBreakFeedback()
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, FIRST_OD_MECHANISM_ENDED_KEY, true)
    end
    self:CleanupReactionMechanisms()
end

---@param launcherUUID number
---@param targetUUID number
---@param magicId number
---@return nil
function XChar8053:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    self:ApplyBrokenEffectBuffs()
    if self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000494, 1, 0, 0)
    self:InterruptSideTentaclesForReaction()
    if targetUUID == self._uuid and not self._hatchFlowStarted and (self._laserFlowActive or self._lianyuFlowActive) and self._deferredReaction ~= 2 then
        self:SetSyncValue("_deferredReaction", 1)
    end
end

---1000494移除时释放破韧强制锁定，与8005的破韧结束处理一致。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8053:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == 1000494 then
        self._proxy:CanceAllPlayerBreakResilienceLockTarget()
    end
end

---黑球实际出现时创建对应连线；蓄力球后续转化/消失不删线，统一保留到8053013发射或机制中断。
---@param missileUUID number
---@return nil
function XChar8053:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    if not self._blackBallFlowActive or not self._laserFlowActive or self._blackBallInterruptPending or self._blackBallEmitted or not self:CanRunLaserFlow() then
        return
    end
    local found, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local index = found and BLACK_BALL_LINK_SLOTS[templateId]
    if not index then
        return
    end
    -- MissileCreate回调只提供子弹UUID；读取实际Actor的Launcher，避免其他Boss同模板子弹触发本体连线。
    local exists, missile = self._proxy.Level:TryGetActor(missileUUID)
    if not exists or missile == nil or missile.Launcher == nil or missile.Launcher.UUID ~= self._uuid then
        return
    end
    self:SetSyncValue("_blackBallLinkSpawned" .. index, true)
    self:CreateBlackBallLink(index)
end

---处理依赖动态 UUID 的 Buff 联动。
---8053090：仅活动的黑球子阶段接受命中，由8053093瘫痪自然打断动作。
---8053073：只记录黑球最终导弹的点名转移目标，并在 0.7 秒后施加转移效果、移除光剑连线 Buff。
---8053015/8053028：把 Boss 收到的效果转发给当前光剑。
---8053026/8053037：把 Boss 阶段效果转发给左右常驻触手。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds number
---@param buffUUId number
---@return nil
function XChar8053:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == FC_PARALYSIS_BUFF_ID then
        self:InterruptSideTentaclesForReaction()
        local context = self:GetSequenceContext()
        if context and context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) == 1 then
            self:SetSequenceInt(context, BREAK_FC_HOLD_KEY, 1)
        end
    end
    if npcUUID == self._uuid and buffId == 9012002 then
        self:RequestOpeningAction()
    end
    -- 8053060 是 8053033 的 FinalMagic，也是关卡从 Show 进入 Battle 的正式信号。
    if npcUUID == self._uuid and buffId == 8053060 then
        self:SetSyncValue("_openingFinished", true)
    end

    if npcUUID == self._uuid and buffId == 8053090 then
        if self._blackBallLaserResumed or self._blackBallTakeoverPending or not self._blackBallFlowActive or self._blackBallInterruptPending
            or not self._laserFlowActive or not self:CanRunLaserFlow() then
            return
        end
        self:SetSyncValue("_blackBallInterruptPending", true)
        self:SetSyncValue("_blackBallFlowActive", false)
        self:SetSyncValue("_blackBallDeadline", 0)
        self:CloseBlackBallQteWindow()
        -- Buff 到达时立即清掉已生成导弹，避免状态树处理中断前黑球仍能命中玩家。
        self:ClearBlackBallLinks(true)
        for _, missileTemplateId in ipairs(BLACK_BALL_INTERRUPT_MISSILE_IDS) do
            self._proxy:RemoveCurrentNpcMissileByTemplateId(missileTemplateId)
        end
        -- 立即让已经排队的8053073延时回调失效；动作完全交给8053093瘫痪自然打断。
        self:SetSyncValue("_laserCallbackEpoch", self._laserCallbackEpoch + 1)
        -- 先锁存黑球中断并清理旧回调，再添加效果，避免8053093的嵌套事件早于中断标记。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053093, 1, 0, 0)
        return
    end

    if buffId == BLACK_BALL_QTE_READY_BUFF_ID then
        -- 1054收到8053073后自行开按钮。只处理本把光剑的点名，不能在Add回调里抢先移除、让角色随后又切到QTE技能组。
        if casterNpcUUID == npcUUID and (npcUUID == self._blackBallQteMarkUUID or npcUUID == self._blackBallQteTargetUUID) then
            self:QueueInvalidBlackBallQteCleanup(npcUUID)
        end
        return
    end

    if buffId == 8053091 then
        -- 1054093起手先在玩家自身施加8053091，命中8053090来自后续1054095。
        -- 只转发本轮点名玩家的请求；激光续播后光剑不能再被这个彩蛋请求击碎。
        if casterNpcUUID == npcUUID and npcUUID == self._blackBallQteTargetUUID and self._laserFlowActive
            and (self._blackBallFlowActive or not self._blackBallQteClosed) and not self._blackBallInterruptPending
            and not self._blackBallLaserResumed and self:CanRunLaserFlow() and self:NpcAlive(self._lightSwordUUID) then
            self._proxy:ApplyMagic(self._uuid, self._lightSwordUUID, 8053091, 1, 0, 0)
        end
        return
    end

    -- 原版光剑落下命中后会立刻打断 Boss 并播放 8053006。
    -- 若此时处于 Lua 托管的黑球/激光动作，则记录“等待受击动作结束”，不能在硬直中连续推进。
    -- 8053012 是 Char_8058 在落剑 T+1.9 秒时加给光剑自身的 Buff；这里只响应本脚本保存的
    -- 当前光剑 UUID，避免场上残留/重复 8058 的全局 Buff 事件连续打断 Boss。
    if buffId == 8053012 and npcUUID == self._lightSwordUUID and casterNpcUUID == npcUUID then
        -- 只响应尚在执行的这轮机制；迟到的落剑事件不能打断孵化，也不能重启已结束的黑球链。
        if self._blackBallLaserResumed or not self._laserFlowActive or not self:CanRunLaserFlow() then
            return
        end
        self:SetSyncValue("_lightSwordBlackBallPending", true)
        local action = self._controlledAction
        if action and action.ActionId ~= 8053006 then
            for i = 1, #action.Actors do
                if action.Actors[i] == self._uuid then
                    action.InterruptedByLightSwordReaction = true
                    break
                end
            end
        end
        self:SetSyncValue("_lightSwordReactionActive", true)
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionToTarget(self._uuid, 8053006, self:GetPlayerTarget())
    end

    if buffId == 8053073 then
        -- Boss动作的FinalMagic也会给自身加8053073；只有本把光剑给玩家的标记才可能触发1054自授按钮。
        if casterNpcUUID ~= self._lightSwordUUID or casterNpcUUID <= 0 or not self._proxy:IsPlayerNpc(npcUUID) then
            return
        end
        if self._blackBallQteMarkUUID ~= npcUUID then
            self:SetSyncValue("_blackBallQteMarkUUID", npcUUID)
        end
        if self._blackBallLaserResumed or self._blackBallInterruptPending or not self:CanRunLaserFlow() then
            self:QueueInvalidBlackBallQteCleanup(npcUUID)
            return
        end
        local transferTargetUUID = self:ResolveBlackBallTransferPlayer(npcUUID, casterNpcUUID)
        if not self:ActorExists(transferTargetUUID) then
            self:QueueInvalidBlackBallQteCleanup(npcUUID)
            return
        end
        local isNewTarget = self._blackBallFinalTargetUUID ~= transferTargetUUID
        self:SetSyncValue("_blackBallFinalTargetUUID", transferTargetUUID)
        if isNewTarget then
            local hasFormBuff = self._proxy:CheckBuffByKind(transferTargetUUID, 10540039)
            self:SetSyncValue("_cvBlackBallTransferPlayerUUID", hasFormBuff and transferTargetUUID or 0)
            if hasFormBuff then
                self:PlayActionCv(101, 1054, transferTargetUUID)
            end
        end
        self:RefreshBlackBallLinks()
        -- 原版把点名完成标记 8053075 施加给 Boss 自身，而不是被点名玩家。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053075, 1, 0, 0)
        self:TrackBlackBallQteTarget(transferTargetUUID)
        local epoch = self._laserCallbackEpoch
        self._proxy:AddTimerTask(0.7, function()
            if self._blackBallLaserResumed or epoch ~= self._laserCallbackEpoch or not self:CanRunLaserFlow() then
                return
            end
            -- 点名已回退或被更新时，旧回调不能再移除逆刃刚恢复的标记。
            if self._blackBallFinalTargetUUID ~= transferTargetUUID then
                return
            end
            if not self:NpcAlive(transferTargetUUID) or self._proxy:CheckNpcIsDisconnect(transferTargetUUID) then
                self:RefreshBlackBallFinalTarget()
                self:RefreshBlackBallLinks()
                return
            end
            self._proxy:ApplyMagic(self._uuid, transferTargetUUID, 8053078, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, transferTargetUUID, 8053080, 1, 0, 0)
            if self:ActorExists(self._lightSwordUUID) then
                self._proxy:RemoveBuff(self._lightSwordUUID, 8053077)
            end
        end)
    end
    if npcUUID ~= self._uuid then
        return
    end
    if (buffId == 8053015 or buffId == 8053028) and not self:CanRunLaserFlow() then
        return
    end
    if buffId == 8053015 and self:ActorExists(self._lightSwordUUID) then
        self._proxy:ApplyMagic(self._uuid, self._lightSwordUUID, 8053015, 1, 0, 0)
    elseif buffId == 8053028 and self:ActorExists(self._lightSwordUUID) then
        self._proxy:ApplyMagic(self._uuid, self._lightSwordUUID, 8053028, 1, 0, 0)
    elseif buffId == 8053026 or buffId == 8053037 then
        self:FindSideTentacles()
        do
            local leftUUID, rightUUID = self._sideTentacleLeftUUID, self._sideTentacleRightUUID
            local uuid = leftUUID
            if self:NpcAlive(uuid) and (buffId == 8053037 or not self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART)) then
                self._proxy:ApplyMagic(self._uuid, uuid, buffId, 1, 0, 0)
                if buffId == 8053026 and self:NpcAlive(uuid) then
                    self._proxy:ApplyMagic(self._uuid, uuid, 8053027, 1, 0, 0)
                end
            end
            uuid = rightUUID
            if self:NpcAlive(uuid) and (buffId == 8053037 or not self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART)) then
                self._proxy:ApplyMagic(self._uuid, uuid, buffId, 1, 0, 0)
                if buffId == 8053026 and self:NpcAlive(uuid) then
                    self._proxy:ApplyMagic(self._uuid, uuid, 8053027, 1, 0, 0)
                end
            end
        end
    end
end

---处理动画时间轴上的纯副作用事件。
---状态树负责动作顺序；本回调只在指定关键帧生成导弹、地刺和屏幕效果，不主动选择或衔接下一动作。
---事件含义：
---HeBao       泊松采样后随机保底1个点，其余点各按10%概率筛选，累计延迟生成80531501；
---TouHuan2/3  根据玩家人数投掷 80530312；
---DiCi2/3     根据玩家人数发射两类地刺；
---Pingmu      对全体玩家施加 8053057；
---PingmuShanBai 对全体玩家施加 8053058；
---XiaZa       对当前存活玩家发射 80530312，过滤死亡或已移除目标。
---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
---@return nil
function XChar8053:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end
    if self._hatchFlowStarted and skillActionId ~= 8053021 and skillActionId ~= 8053022 then
        return
    end
    local players = self._proxy:GetPlayerNpcList()
    if eventName == "HeBao" then
        local points = self._proxy:PoissonDiscPoints(28, 26, 6)
        local pointCount = #points / 2
        if pointCount < HE_BAO_MIN_POINT_COUNT then
            -- 采样不足时补成3个互距至少6米的候选点，不改变保底数量。
            local fallbackX = self._proxy:Random(0, 21)
            local fallbackZ = self._proxy:Random(0, 19)
            points[1], points[2] = fallbackX, fallbackZ
            points[3], points[4] = fallbackX + 6, fallbackZ
            points[5], points[6] = fallbackX, fallbackZ + 6
            pointCount = HE_BAO_MIN_POINT_COUNT
        end
        -- 只打乱保底位置：成对交换X/Z，不重复选点，也不破坏原采样间距。
        for pointIndex = 1, HE_BAO_MIN_POINT_COUNT do
            local firstIndex = pointIndex * 2 - 1
            local randomIndex = self._proxy:Random(pointIndex, pointCount) * 2 - 1
            points[firstIndex], points[randomIndex] = points[randomIndex], points[firstIndex]
            points[firstIndex + 1], points[randomIndex + 1] = points[randomIndex + 1], points[firstIndex + 1]
        end
        local delay = 0
        for i = 1, #points, 2 do
            if i <= HE_BAO_MIN_POINT_COUNT * 2 or random(10) == 1 then
                delay = delay + self._proxy:Random(10, 50) / 100
                local positionX, positionY, positionZ = points[i] + 26.32, 9.8, points[i + 1] + 29
                self._proxy:AddTimerTask(delay, function()
                    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) or self:HasHatchRequest() then
                        return
                    end
                    self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 80530113, 80531501, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
                end)
            end
        end
    elseif eventName == "TouHuan2" and #players >= 2 then
        -- 优先最低仇恨目标；该目标死亡或失效时，改投当前名单中的存活玩家。
        local target = self._proxy:GetMinThreatNpc(self._uuid)
        if not self:NpcAlive(target) then
            target = 0
            for i = 1, #players do
                if self:NpcAlive(players[i]) then
                    target = players[i]
                    break
                end
            end
        end
        if self:NpcAlive(target) then
            self._proxy:LaunchMissile(self._uuid, target, 80530114, 80530312, 1)
        end
    elseif eventName == "TouHuan3" then
        -- 每次关键帧按当前存活状态过滤，不向死亡或已移除的玩家发射。
        for i = 1, #players do
            if self:NpcAlive(players[i]) then
                self._proxy:LaunchMissile(self._uuid, players[i], 80530114, 80530312, 1)
            end
        end
    elseif eventName == "DiCi2" and #players == 2 then
        local target = self._proxy:GetMinThreatNpc(self._uuid)
        self._proxy:LaunchMissile(self._uuid, target, 80530114, 80530509, 1)
        self._proxy:LaunchMissile(self._uuid, target, 80530114, 80530510, 1)
    elseif eventName == "DiCi3" then
        for i = 1, #players do
            self._proxy:LaunchMissile(self._uuid, players[i], 80530114, 80530509, 1)
            self._proxy:LaunchMissile(self._uuid, players[i], 80530114, 80530510, 1)
        end
    elseif eventName == "Pingmu" then
        for i = 1, #players do
            self._proxy:ApplyMagic(self._uuid, players[i], 8053057, 1, 0, 0)
        end
    elseif eventName == "PingmuShanBai" then
        for i = 1, #players do
            self._proxy:ApplyMagic(self._uuid, players[i], 8053058, 1, 0, 0)
        end
    elseif eventName == "XiaZa" then
        for i = 1, #players do
            local target = players[i]
            if self:NpcAlive(target) then
                self._proxy:LaunchMissile(self._uuid, target, 80531204, 80530312, 1)
            end
        end
    elseif eventName == "ChuShouYinCang" then
        -- 8053037 的 T0 关键帧：左右常驻触手同步隐藏。
        self:HideSideTentacles(nil)
    elseif eventName == "ChuShouZhaoHuan" then
        -- 8053037 的 T2 关键帧：生成六触手并启动各自原版攻击时间轴。
        if not self._lianyuSpawned and not self._lianyuTimelineKill then
            self:SetSyncValue("_lianyuEpoch", self._lianyuEpoch + 1)
            local epoch = self._lianyuEpoch
            self:SpawnSixTentacles(nil)
            self:StartSixTentacleTimeline(epoch)
        end
    elseif eventName == "ChuShouBiaoJi" then
        self:MarkSixTentacles(nil)
    elseif eventName == "ChuShouSiWang" then
        -- 8053037 的 T31.5 关键帧：本体直接让存活的召唤触手走死亡流程，不依赖伤害判定；常驻触手同时现身。
        self:KillSummonedTentacles()
        self:RevealSideTentacles(nil)
    end
end

---8053.json 中全部 XLuaTask 的唯一分发入口。
---eventName 必须与状态树任务参数完全一致；handler 内部必须使用本次 contextId 回报状态。
---未知任务不能静默返回，否则状态树会永远停在 Running，因此统一记录日志并回报 Failed。
---@param npcUUID number
---@param contextId number
---@param eventName string
---@return nil
function XChar8053:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID == self._uuid and eventName == "ConsumeTaggedHit" then
        local context = self:GetSequenceContext()
        if context then
            local state = context.Blackboard:GetInt("TaggedHitState")
            if state > 0 then
                self:SetSequenceInt(context, "TaggedHitState", -state)
            end
            self:SetSequenceInt(context, "SequencePendingGroup", 0)
            self:SetSyncValue("_nativeNormalSequenceProof", 0)
        end
        self._taggedHitDeadline = nil
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    if npcUUID ~= self._uuid then
        return
    end
    if eventName == "EnterDeathState" then
        self:StopDeathBehaviors()
        self:SetTaskStatus(contextId, Running)
        return
    end
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        -- 旧叶退出不再推进序号、发Buff或启动机制。
        self:StopDeathBehaviors()
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    if self:HandleSequenceTask(contextId, eventName) then
        return
    end
    -- 恢复到旧黑球叶时只推进状态树，不重放动作、点名或子弹。收尾仍走既有激光入口。
    if (self._blackBallTakeoverPending or self._blackBallLaserResumed) and BLACK_BALL_SKIP_TASKS[eventName] then
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    -- EnterTask/TickTask 名称到实现的显式映射。
    -- 不使用动态拼接函数名，方便静态检查 8053.json 中的事件是否都有对应处理器。
    if eventName == "WaitOpeningRequested" then
        self:BeginOpeningWait(contextId)
    elseif eventName == "HoldAiAndEntranceSwitches" then
        self:SetTaskStatus(contextId, Running)
    elseif eventName == "PollOpeningRequested" then
        self:PollOpeningRequested(contextId)
    elseif eventName == "CheckOpeningActionOnce" then
        self:CheckOpeningActionOnce(contextId)
    elseif eventName == "WaitOpeningFinished" then
        self:BeginOpeningWait(contextId)
    elseif eventName == "PollOpeningFinished" then
        self:PollOpeningFinished(contextId)
    elseif eventName == "BeginOpeningDelay" then
        self:BeginOpeningDelay(contextId)
    elseif eventName == "PollDelay" then
        self:PollDelay(contextId)
    elseif eventName == "InitializeEncounter" then
        self:InitializeEncounter(contextId)
    elseif eventName == "CheckCombatTargetBeforeCast" then
        self:CheckCombatTargetBeforeCast(contextId)
    elseif eventName == "BeginCombatRestoreWait" then
        self:SetTaskStatus(contextId, Running)
    elseif eventName == "PollCombatRestoreTarget" then
        self:PollCombatRestoreTarget(contextId)
    elseif eventName == "BeginCombatTargetWait" then
        self:BeginCombatTargetWait(contextId)
    elseif eventName == "PollCombatTargetWait" then
        self:PollCombatTargetWait(contextId)
    elseif eventName == "BeginHatchRecovery" then
        self:BeginHatchRecovery(contextId)
    elseif eventName == "PollHatchRecovery" then
        self:PollHatchRecovery(contextId)
    elseif eventName == "BeginHatchDelay" then
        self:BeginHatchDelay(contextId)
    elseif eventName == "PollHatchTimeline" then
        self:PollHatchTimeline(contextId)
    elseif eventName == "CheckHatchFirstActionNeeded" then
        self:CheckHatchFirstActionNeeded(contextId)
    elseif eventName == "FinishHatch" then
        self:FinishHatch(contextId)
    elseif eventName == "BeginLightSwordDelay" then
        self:BeginLightSwordDelay(contextId)
    elseif eventName == "SpawnLightSword" then
        self:SpawnLightSword(contextId)
    elseif eventName == "ResolveBlackBallTarget" then
        self:ResolveBlackBallTarget(contextId)
    elseif eventName == "ConfirmLightSwordTarget" then
        self:ConfirmBlackBallTarget(contextId, true)
    elseif eventName == "ConfirmPlayerTarget" then
        self:ConfirmBlackBallTarget(contextId, false)
    elseif eventName == "BeginBlackBall805311" then
        self:BeginBlackBallAction(contextId, 8053011)
    elseif eventName == "BeginBlackBall805312" then
        self:BeginBlackBallAction(contextId, 8053012)
    elseif eventName == "BeginBlackBall805313" then
        self:BeginBlackBallAction(contextId, 8053013)
    elseif eventName == "BeginBoss805308" then
        self:BeginBossMechanismAction(contextId, 8053008)
    elseif eventName == "BeginBoss805309" then
        self:BeginBossMechanismAction(contextId, 8053009)
    elseif eventName == "BeginBoss805310" then
        self:BeginBossMechanismAction(contextId, 8053010)
    elseif eventName == "BeginBoss805318" then
        self:BeginBossMechanismAction(contextId, 8053018)
    elseif eventName == "BeginBoss805319" then
        self:BeginBossMechanismAction(contextId, 8053019)
    elseif eventName == "PollControlledAction" then
        self:PollControlledAction(contextId)
    elseif eventName == "CancelControlledAction" then
        self:CancelControlledAction(contextId)
    elseif eventName == "EmitBlackBallMissiles" then
        self:EmitBlackBallMissiles(contextId)
    elseif eventName == "FinishBlackBall" then
        self:FinishBlackBall(contextId)
    elseif eventName == "BlackBallInterruptByBuff" then
        self:SetTaskStatus(contextId, Succeeded)
    elseif eventName == "CompleteBlackBallInterrupt" then
        self:CompleteBlackBallInterrupt(contextId)
    elseif eventName == "PrepareLaser1Effects" then
        self:PrepareLaser1Effects(contextId)
    elseif eventName == "PrepareLaser2Effects" then
        self:PrepareLaser2Effects(contextId)
    elseif eventName == "FinishLaser1" then
        self:FinishLaser1(contextId)
    elseif eventName == "FinishLaser2" then
        self:FinishLaser2(contextId)
    elseif eventName == "CompleteLaserFlow" then
        self:CompleteMechanismFlow(contextId, "_laserFlowActive")
    elseif eventName == "FinishOdActivation" then
        self:FinishOdActivation(contextId)
    elseif eventName == "PrepareLaser1" then
        self:PrepareLaser1(contextId)
    elseif eventName == "BeginLianyuFlow" then
        self:BeginLianyuFlow(contextId)
    elseif eventName == "FinishFailedLianyuStart" then
        self:FinishFailedLianyuStart(contextId)
    elseif eventName == "PollLianyuEntryWait" then
        self:PollLianyuEntryWait(contextId)
    elseif eventName == "BeginLianyuRestore" then
        self:BeginLianyuRestore(contextId)
    elseif eventName == "PollLianyuRestore" then
        self:PollLianyuRestore(contextId)
    elseif eventName == "HideSideTentacles" then
        self:HideSideTentacles(contextId)
    elseif eventName == "RevealSideTentacles" then
        self:RevealSideTentacles(contextId)
    elseif eventName == "SpawnSixTentacles" then
        self:SpawnSixTentacles(contextId)
    elseif eventName == "MarkSixTentacles" then
        self:MarkSixTentacles(contextId)
    elseif eventName == "BeginSixTentacle805411" then
        self:BeginSixTentacleAction(contextId, SUMMONED_TENTACLE_REVEAL_ACTION_ID)
    elseif eventName == "BeginSixTentacle805401" then
        self:BeginSixTentacleAction(contextId, 8054001)
    elseif eventName == "PollSixTentacleAction" then
        self:PollSixTentacleAction(contextId)
    elseif eventName == "CheckAllTentaclesDead" then
        self:CheckAllTentaclesDead(contextId)
    elseif eventName == "BeginTentacleArmDelay" then
        self:BeginTentacleArmDelay(contextId)
    elseif eventName == "BeginTentacleLoopDelay" then
        self:BeginTentacleLoopDelay(contextId)
    elseif eventName == "CleanupLianyu" then
        self:CleanupLianyu(contextId)
    elseif eventName == "CompleteLianyuFlow" then
        self:CompleteMechanismFlow(contextId, "_lianyuFlowActive")
    elseif eventName == "BeginTentacle805401Fallback805305" then
        self:BeginTentacleSkillSlot(contextId, 8054001, true, 8053020)
    elseif eventName == "BeginTentacle805401Fallback805303" then
        self:BeginTentacleSkillSlot(contextId, 8054001, true, 8053020)
    elseif eventName == "BeginTentacle805402Fallback805303" then
        self:BeginTentacleSkillSlot(contextId, 8054002, false, 8053020)
    elseif eventName == "PollLeftTentacleAction" then
        self:PollLeftTentacleAction(contextId)
    elseif eventName == "CastRightTentacle805506" then
        self:CastSideTentacleSlaps(contextId, false, true)
    elseif eventName == "CastBothSideTentacles805401And805506" then
        self:CastSideTentacleSlaps(contextId, true, true)
    elseif eventName == "CheckDeferredOdBreak" then
        self:CheckDeferredReaction(contextId, 2)
    elseif eventName == "CheckDeferredBroken" then
        self:CheckDeferredReaction(contextId, 1)
    elseif eventName == "BeginFcParalysisWait" then
        self:BeginFcParalysisWait(contextId)
    elseif eventName == "PollFcParalysisWait" then
        self:PollFcParalysisWait(contextId)
    elseif eventName == "PollBreakRecovery" then
        self:PollBreakRecovery(contextId)
    elseif eventName == "ApplyBreakExitEffects" then
        self:ApplyBreakExitEffects(contextId)
    elseif eventName == "FinishBreakForBroken" then
        self:FinishBreak(contextId, true)
    elseif eventName == "ApplyBreakGameplayLocks" then
        self:ApplyBreakGameplayLocks(contextId)
    elseif eventName == "ApplyBreakStartEffects" then
        self:ApplyBreakStartEffects(contextId)
    elseif eventName == "HoldBreakState" then
        self:HoldBreakState(contextId)
    elseif eventName == "FinishBreak" then
        self:FinishBreak(contextId)
    elseif eventName == "BeginBrokenFlow" then
        self:BeginBrokenFlow(contextId)
    elseif eventName == "PollBrokenTimeline" then
        self:PollBrokenTimeline(contextId)
    elseif eventName == "BeginBrokenRecoveryDelay" then
        self:BeginBrokenRecoveryDelay(contextId)
    elseif eventName == "FinishBroken" then
        self:FinishBroken(contextId)
    elseif eventName == "InterruptBrokenForOd" then
        self:InterruptBrokenForOd(contextId)
    else
        if IsDebug then
            Warning("Char_8053 未处理状态树任务：" .. tostring(eventName))
        end
        self:SetTaskStatus(contextId, Failed)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---死亡后仅放行死亡确认及状态树任务，保留转阶段销毁与死亡叶等待。
---@param eventType number
---@param eventArgs userdata
---@return nil
function XChar8053:HandleEvent(eventType, eventArgs)
    if self._deathBehaviorStopped and eventType ~= StateTreeTask and eventType ~= NpcDie then
        return
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---Break动作在本机接管FC动画层；不移除1200028、不改Flag计数。
function XChar8053:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if isAbort or (skillActionId ~= 8053034 and skillActionId ~= 8053035)
        or launcherId ~= (self._uuid or self._proxy:GetSelfNpcId()) then
        return
    end
    local npc = self._proxy.Level:GetActor(launcherId)
    if not npc or npc.IsDead or npc.IsInThrow or not npc.FSMComponent:IsNpcParalyzed()
        or not self._proxy:CheckBuffByKind(launcherId, FC_PARALYSIS_BUFF_ID) then
        return
    end
    local flags = npc.Flags
    if flags[ENpcFlag.Paralysis] ~= 1 or flags[ENpcFlag.ForbidSkill] ~= 1 then
        return
    end
    -- 原生瘫痪只允许从ExitParalysis切技能；同一次施放紧接着覆盖为Break动画。
    npc.ParalysisComponent:ChangeParalysisState(CS.StatusSyncFight.EParalysisState.ExitParalysis)
    npc.FSMComponent.ActionFSM:Switch(CS.StatusSyncFight.ENpcAction.Skill)
end

---换端取消控制后事件订阅会被清空；在下一次Break镜像施放前恢复本机监听。
function XChar8053:ArmBreakMirrorCastListener()
    if self._breakMirrorRearm or self._deathBehaviorStopped then
        return
    end
    local proxy = self._proxy
    local npc = proxy.Level:GetActor(self._uuid)
    if not npc or npc.IsDead then
        return
    end
    local skills = npc.SkillActionComponent
    local handle = proxy.Handle
    local function rearm()
        self._breakMirrorRearm = nil
        for id = 8053034, 8053035 do
            local action = skills:GetSkillAction(id)
            if action and action.OnBeforeCast then
                action.OnBeforeCast = action.OnBeforeCast - rearm
            end
        end
        if proxy.Handle == handle and not npc.IsLocalControl then
            proxy:RegisterEvent(NpcCastActionBefore)
        end
    end
    self._breakMirrorRearm = rearm
    for id = 8053034, 8053035 do
        local action = skills:GetSkillAction(id)
        if action then
            local previous = action.OnBeforeCast
            action.OnBeforeCast = previous and previous + rearm or rearm
        end
    end
end

function XChar8053:CancelControl()
    self:ArmBreakMirrorCastListener()
    Base.CancelControl(self)
end

---释放本实例注册的同步黑板键，并执行基类清理。
---@return nil
function XChar8053:Terminate()
    if self._breakMirrorRearm then
        self._breakMirrorRearm()
    end
    self:ClearBlackBallLinks(true)
    if self._bb then
        self._bb:Terminate()
        self._bb = false
    end
    Base.Terminate(self)
end

---正常仇恨仍由出生和玩家生命周期事件补查；更新中只检查掉线残留。
---@param dt number
---@return nil
function XChar8053:Update(dt)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:StopDeathBehaviors()
        return
    end
    Base.Update(self, dt)
    self:RefreshDisconnectedThreat()
    if self._blackBallTakeoverPending then
        self:SkipBlackBallOnTakeover()
    end
    self:RefreshCombatPhaseBuffs()
    if self._mechanismParalysisImmune and not self._laserFlowActive then
        self:SetSyncValue("_mechanismParalysisImmune", false)
    end
    local rebindImmunity = self._mechanismImmunityRebindPending
    self._mechanismImmunityRebindPending = false
    self:RefreshMechanismParalysisImmunity(rebindImmunity)
    if rebindImmunity then
        self:FindSideTentacles()
        local leftUUID, rightUUID = self._sideTentacleLeftUUID, self._sideTentacleRightUUID
        if self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART) then
            if not self._proxy:CheckBuffByKind(self._uuid, LEFT_SIDE_TENTACLE_LOCK_BLOCK) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, LEFT_SIDE_TENTACLE_LOCK_BLOCK, 1, 0, 0)
            end
            self:KillSideTentacle(leftUUID)
        end
        if self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) then
            if not self._proxy:CheckBuffByKind(self._uuid, RIGHT_SIDE_TENTACLE_LOCK_BLOCK) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, RIGHT_SIDE_TENTACLE_LOCK_BLOCK, 1, 0, 0)
            end
            self:KillSideTentacle(rightUUID)
        end
    end
    if rebindImmunity and self._laserFlowActive and self:GetOverDriveStateValue() == OverDrive then
        -- 旧动作的Buff可能在接管时清掉；准备叶没有重跑时也要恢复仍在进行的激光机制锁。
        self:EnsureLaserFlowLocks()
    end
    if self._lightSwordSpawnDeadline > 0 then
        self:PollLightSwordSpawn()
    end
    self:RefreshBlackBallQteWindow()
    -- 只在黑球发射前检查已点名玩家，离线不依赖死亡事件；换端后同样读取同步目标。
    if self._laserFlowActive and not self._blackBallEmitted and not self._blackBallInterruptPending
        and self._blackBallFinalTargetUUID > 0 and self._blackBallFinalTargetUUID ~= self._lightSwordUUID and self:CanRunLaserFlow() then
        local previousTargetUUID = self._blackBallFinalTargetUUID
        if self:RefreshBlackBallFinalTarget() ~= previousTargetUUID then
            self:RefreshBlackBallLinks()
        end
    end
    if self._cvLaser1CastCount > 0 and not self._cvLaser1FollowupShown and self._cvLaser1FollowupDeadline > 0 and self._proxy:GetFightTime() >= self._cvLaser1FollowupDeadline then
        self:SetSyncValue("_cvLaser1FollowupShown", true)
        self:SetSyncValue("_cvLaser1FollowupDeadline", 0)
        self:PlayActionCv(2)
    end
    -- 原版 HP 阶段检测从初始化后的第一个 Update 就开始，且持续每帧检测，
    -- 不能依赖受伤事件，也不能延后到开场 12 秒结束。
    self:UpdateHpStage()
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, "LianyuReady", self:CanEnterLianyuFlow())
        if self._taggedHitDeadline and self._proxy:GetFightTime() >= self._taggedHitDeadline then
            self:SetSequenceInt(context, "TaggedHitState", 0)
            self._taggedHitDeadline = nil
        end
    end

    -- 玩家可能晚于 Boss 生成；一旦首次获取到玩家，就按原版时点完成触手查找和初始 Magic。
    if not self._encounterTargetsInitialized then
        local players = self._proxy:GetPlayerNpcList()
        if #players > 0 then
            self:FindSideTentacles()
            self._proxy:ApplyMagic(self._uuid, self._uuid, LEFT_SIDE_TENTACLE_LOCK_BLOCK, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, RIGHT_SIDE_TENTACLE_LOCK_BLOCK, 1, 0, 0)
            self:SetSyncValue("_encounterTargetsInitialized", true)
        end
    end

    -- 六触手被提前全部击杀时，立即结束当前 8053037，状态树转入 8053038 收尾。
    -- 先补结算换端期间错过的死亡事件，再让状态树进入清空UUID的收尾叶。
    self:PollSummonedTentacleDeaths()
    if self._lianyuSpawned and not self._lianyuTimelineKill and self:AreSixTentaclesAllDead() then
        self:SetSyncValue("_lianyuTimelineKill", true)
        self._proxy:AbortAction(self._uuid, true)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

---破韧成立和破韧QTE命中共用特效；仅由Boss主控施加。
---@return nil
function XChar8053:ApplyBrokenEffectBuffs()
    local proxy, uuid = self._proxy, self._uuid
    local boss = proxy.Level:GetActor(uuid)
    if boss and boss.IsLocalControl then
        proxy:ApplyMagic(uuid, uuid, 81120064, 1, 0, 1)
        proxy:ApplyMagic(uuid, uuid, 81120065, 1, 0, 1)
    end
end

---只清掉线玩家施加在本体上的嘲讽Buff，不移除同类的其他施放者实例。
---@param playerUUID number
---@return nil
function XChar8053:RemoveDisconnectedForceThreatBuffs(playerUUID)
    local exists, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not exists then
        return
    end
    local component = npc.BuffComponent
    local buffs = component:GetBuffTable():Copy()
    local buffIds = self._offlineThreatBuffIds
    for i = 0, buffs.Count - 1 do
        local buff = buffs[i]
        local template = buff.Template
        local caster = buff.Caster
        if template and FORCE_THREAT_TAUNT_MAGICS[template.Magic] and caster and caster.UUID == playerUUID then
            buffIds[#buffIds + 1] = buff.Id
        end
    end
    for i = #buffIds, 1, -1 do
        local buffId = buffIds[i]
        buffIds[i] = nil
        component:TryRemoveBuff(buffId, OFFLINE_FORCE_THREAT_END_TYPE)
    end
end

---主控换端后也会重新检查；已经被引擎移除的仇恨条目不补回。
---@return nil
function XChar8053:RefreshDisconnectedThreat()
    local proxy = self._proxy
    local now = proxy:GetFightTime()
    if now < self._offlineThreatNextCheckTime then
        return
    end
    self._offlineThreatNextCheckTime = now + OFFLINE_THREAT_CHECK_INTERVAL
    local bossUUID = self._uuid
    if not proxy:CheckThreatList(bossUUID) then
        return
    end
    local players = proxy:GetPlayerNpcList(true)
    for i = 1, #players do
        local playerUUID = players[i]
        if proxy:CheckNpcIsDisconnect(playerUUID) then
            if proxy:CheckNpcInThreatForceList(bossUUID, playerUUID) then
                self:RemoveDisconnectedForceThreatBuffs(playerUUID)
            end
            local threat = proxy:GetThreatValue(bossUUID, playerUUID)
            if threat > 1 then
                proxy:AddThreat(bossUUID, playerUUID, 0, 1 - threat)
            end
        end
    end
end
---死亡只清理本体持有的机制与回调，不走正常收尾、不抢播原生死亡动作。
---@return nil
function XChar8053:StopDeathBehaviors()
    if self._deathBehaviorStopped then
        return
    end
    self._deathBehaviorStopped = true
    self._blackBallTakeoverPending = false
    self:SetSyncValue("_mechanismParalysisImmune", false)
    self:RefreshMechanismParalysisImmunity()
    self._sequenceActionId = 0
    self._sequenceStateGuid = 0
    self._controlledAction = false
    self._leftTentacleDelay = false
    self:SetSyncValue("_laserCallbackEpoch", self._laserCallbackEpoch + 1)
    self:SetSyncValue("_lightSwordSpawnDeadline", 0)
    self:SetSyncValue("_lianyuEpoch", self._lianyuEpoch + 1)
    self:SetSyncValue("_lianyuTimelineKill", true)
    self:SetSyncValue("_laserFlowActive", false)
    self:SetSyncValue("_blackBallFlowActive", false)
    self:CloseBlackBallQteWindow()
    self:SetSyncValue("_lianyuFlowActive", false)
    self:SetSyncValue("_brokenFlowActive", false)
    self:SetSyncValue("_brokenDeadline", 0)
    self:SetSyncValue("_cvLaser1FollowupDeadline", 0)
    self:ClearBlackBallLinks(true)
    self._proxy:HideMechanismBar(5)
    self._proxy:CanceAllPlayerBreakResilienceLockTarget()
    -- 恢复树监听和Tick供死亡分支接管，不开启AI、不返回正常战斗。
    local npc = self._proxy.Level:GetActor(self._uuid)
    local tree = npc and npc.StateTreeComponent
    if npc and npc.IsLocalControl and tree and tree.IsPaused then
        tree:ResumeTree()
    end
end

---激光/黑球、孵化和炼狱期间维护本体免疫；炼狱同时覆盖左右常驻触手和本轮六根召唤触手。
---复用同步机制状态，换端或Buff丢失后只补缺失项，正常收尾及中断时移除。
---@param forceRebind boolean|nil 首次换端Update脱离旧动作Buff，之后只补缺失项。
---@return nil
function XChar8053:RefreshMechanismParalysisImmunity(forceRebind)
    local canMaintain = not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid)
    local lianyuActive = self._lianyuFlowActive and canMaintain
    local active = canMaintain and (self._mechanismParalysisImmune or lianyuActive or self._hatchFlowStarted and not self._hatchFlowFinished)
    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID)
    if active and forceRebind and hasBuff then
        self._proxy:RemoveBuff(self._uuid, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID)
        hasBuff = false
    end
    if active then
        if not hasBuff then
            self._proxy:ApplyMagic(self._uuid, self._uuid, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID, 1, 0, 0)
        end
    elseif hasBuff then
        self._proxy:RemoveBuff(self._uuid, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID)
    end
    if self:NpcAlive(self._sideTentacleLeftUUID) then
        self:RefreshTentacleParalysisImmunity(self._sideTentacleLeftUUID, lianyuActive, forceRebind)
    end
    if self:NpcAlive(self._sideTentacleRightUUID) then
        self:RefreshTentacleParalysisImmunity(self._sideTentacleRightUUID, lianyuActive, forceRebind)
    end
    -- 直接读取同步槽，接管时无需等待本端召唤列表重建，也不按难度NPC ID过滤。
    self:RefreshTentacleParalysisImmunity(self._summonedTentacleUUID1, lianyuActive, forceRebind)
    self:RefreshTentacleParalysisImmunity(self._summonedTentacleUUID2, lianyuActive, forceRebind)
    self:RefreshTentacleParalysisImmunity(self._summonedTentacleUUID3, lianyuActive, forceRebind)
    self:RefreshTentacleParalysisImmunity(self._summonedTentacleUUID4, lianyuActive, forceRebind)
    self:RefreshTentacleParalysisImmunity(self._summonedTentacleUUID5, lianyuActive, forceRebind)
    self:RefreshTentacleParalysisImmunity(self._summonedTentacleUUID6, lianyuActive, forceRebind)
end

---维护指定触手的炼狱免疫；左右触手与各难度召唤触手共用，目标死亡或机制结束后清除。
---@param npcUUID number
---@param active boolean
---@param forceRebind boolean|nil
---@return nil
function XChar8053:RefreshTentacleParalysisImmunity(npcUUID, active, forceRebind)
    if not self:ActorExists(npcUUID) then
        return
    end
    local hasBuff = self._proxy:CheckBuffByKind(npcUUID, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID)
    if active and forceRebind and hasBuff and not self._proxy:IsNpcDead(npcUUID) then
        self._proxy:RemoveBuff(npcUUID, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID)
        hasBuff = false
    end
    if active and not self._proxy:IsNpcDead(npcUUID) then
        if not hasBuff then
            self._proxy:ApplyMagic(self._uuid, npcUUID, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID, 1, 0, 0)
        end
    elseif hasBuff then
        self._proxy:RemoveBuff(npcUUID, MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID)
    end
end

---注册并恢复全部需要跨控制权切换保存的 Lua 标量。
---@return nil
function XChar8053:InitSyncValues()
    self._bb = XFastBlackboard.New(self._proxy, self._uuid, tostring(self._uuid), XVarDomain.Npc, true)
    for varName, config in pairs(XChar8053.SyncValueConfig) do
        self._bb:InitBBSyncVar(config[1], config[2], config[3])
        self[varName] = self._bb:GetSyncVarLocal(config[1])
    end
end

---统一修改本地字段并立即写入同步黑板。
---@param varName string
---@param value any
---@return nil
function XChar8053:SetSyncValue(varName, value)
    self[varName] = value
    local config = XChar8053.SyncValueConfig[varName]
    if config ~= nil and self._bb then
        self._bb:SetSyncVar(config[1], value)
    end
end

---按动作实例计数，仅播放指定首次/第二次起手的语音。
---@param skillId number
---@return nil
function XChar8053:PlayFirstActionCv(skillId)
    if skillId == 8053008 then
        if self._cvLaser1CastCount > 0 and not self._blackBallLaserResumed then
            -- 首段因换端补播不是黑球后的第二次激光。
            return
        end
        local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillId)
        if castId < 0 or castId == self._cvLaser1LastCastId then
            return
        end
        self:SetSyncValue("_cvLaser1LastCastId", castId)
        if self._cvLaser1CastCount >= 2 then
            return
        end
        local count = self._cvLaser1CastCount + 1
        self:SetSyncValue("_cvLaser1CastCount", count)
        if count == 1 then
            self:SetSyncValue("_cvLaser1FollowupDeadline", self._proxy:GetFightTime() + math.max(4, CS.XAudioManager.GetCvDurationMs(100023958, CS.XAudioManager.CvType) * 0.001 + 0.02))
            self:PlayActionCv(1)
        else
            self:PlayActionCv(5)
        end
    elseif skillId == 8053012 and not self._cvBlackBallShown then
        self:SetSyncValue("_cvBlackBallShown", true)
        self:PlayActionCv(4)
    end
end

---从六个同步槽恢复当前炼狱触手 UUID 列表。
---@return nil
function XChar8053:RestoreSummonedTentacleUUIDs()
    self._summonedTentacleUUIDs = self._summonedTentacleUUIDs or {}
    for key in pairs(self._summonedTentacleUUIDs) do
        self._summonedTentacleUUIDs[key] = nil
    end
    for i = 1, 6 do
        local uuid = self["_summonedTentacleUUID" .. i]
        if type(uuid) == "number" and uuid > 0 then
            self._summonedTentacleUUIDs[#self._summonedTentacleUUIDs + 1] = uuid
            if self:NpcAlive(uuid) then
                if self[SUMMONED_TENTACLE_MAX_HP_FIELDS[i]] <= 0 then
                    self:SetSyncValue(SUMMONED_TENTACLE_MAX_HP_FIELDS[i], self._proxy:GetNpcAttribMaxValueOptimise(uuid, 0))
                end
                self:BindSummonedTentacle(uuid)
            end
        end
    end
end

---清空本轮炼狱触手列表以及对应同步槽。
---@return nil
function XChar8053:ClearSummonedTentacleUUIDs()
    -- 清空归属前摘除残留免疫，避免最终解锁叶已找不到仍在场的召唤触手。
    for i = 1, #self._summonedTentacleUUIDs do
        self:RefreshTentacleParalysisImmunity(self._summonedTentacleUUIDs[i], false)
    end
    for key in pairs(self._summonedTentacleUUIDs) do
        self._summonedTentacleUUIDs[key] = nil
    end
    for i = 1, 6 do
        self:SetSyncValue("_summonedTentacleUUID" .. i, 0)
        self:SetSyncValue(SUMMONED_TENTACLE_MAX_HP_FIELDS[i], 0)
        self:SetSyncValue(SUMMONED_TENTACLE_SETTLED_FIELDS[i], false)
    end
end

---恢复已添加过初始仇恨的玩家集合，防止换端后重复叠加。
---@return nil
function XChar8053:RestoreInitialThreatTargets()
    self._initialThreatTargets = self._initialThreatTargets or {}
    for key in pairs(self._initialThreatTargets) do
        self._initialThreatTargets[key] = nil
    end
    for i = 1, 4 do
        local uuid = self["_initialThreatTargetUUID" .. i]
        if type(uuid) == "number" and uuid > 0 then
            self._initialThreatTargets[uuid] = true
        end
    end
end

---记录一个已经补充过初始仇恨的玩家 UUID。
---@param playerUUID number
---@return nil
function XChar8053:RememberInitialThreatTarget(playerUUID)
    self._initialThreatTargets[playerUUID] = true
    for i = 1, 4 do
        local varName = "_initialThreatTargetUUID" .. i
        if self[varName] == playerUUID then
            return
        end
        if self[varName] == 0 then
            self:SetSyncValue(varName, playerUUID)
            return
        end
    end
end

---注册本脚本实际消费的世界事件。
---StateTreeTask 是 XLuaTask 的入口；NpcExitAction 用于动态 NPC 动作完成判定；
---其余事件保留原 8053 的机制副作用，但不再负责挑选下一项技能。
---@return nil
function XChar8053:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 8053033 仅由自身获得 9012002 后的状态树入场分支启动；出生事件不再自动开启入场。
    self._proxy:RegisterEventByTarget(StateTreeTask, self._uuid)
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEvent(NpcCastActionBefore)
    self._proxy:RegisterEvent(NpcCastActionAfter)
    self._proxy:RegisterEvent(NpcExitAction)
    self._proxy:RegisterEvent(NpcAddBuff)
    self._proxy:RegisterEventByTarget(NpcRemoveBuff, self._uuid)
    self._proxy:RegisterEvent(MissileCreate)
    self._proxy:RegisterEvent(NpcDamage)
    self._proxy:RegisterEventByTarget(NpcCalcDamageAfter, self._uuid)
    self._proxy:RegisterEvent(NpcDie)
    self._proxy:RegisterEvent(NpcGoingDie)
    self._proxy:RegisterEvent(NpcDying)
    self._proxy:RegisterEvent(NpcWaitRevive)
    self._proxy:RegisterEvent(NpcRevive)
    self._proxy:RegisterEvent(NpcLoadComplete)
    self._proxy:RegisterEvent(NpcOverDriveFull)
    self._proxy:RegisterEventByTarget(NpcEnterOverDrive, self._uuid)
    self._proxy:RegisterEventByTarget(NpcODBreakBefore, self._uuid)
    self._proxy:RegisterEventByTarget(NpcODBreakAfter, self._uuid)
    self._proxy:RegisterEventByTarget(NpcODExitBreakAfter, self._uuid)
    self._proxy:RegisterEventByTarget(NpcBrokenAfter, self._uuid)
    self._proxy:RegisterEvent(FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(RelinkPartStateChange)
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
    self._proxy:SetNpcOverDriveActive(self._uuid, true)
end

---死亡事件回调可能先于引擎清仇恨；下一帧再检查一次所有仍可战斗的玩家。

---@return nil
function XChar8053:ScheduleThreatRefresh()
    if self._threatRefreshPending then
        return
    end
    if not self._threatRefreshCallback then
        self._threatRefreshCallback = function()
            self._threatRefreshPending = false
            if not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid) then
                self:TryAddInitialThreatToPlayers()
            end
        end
    end
    self._threatRefreshPending = true
    self._proxy:AddTimerTask(0.01, self._threatRefreshCallback)
end

---记录8053033出生演出的启动请求，并建立整段开场流程的绝对截止时间。
---实际动作由状态树原生技能节点释放，Lua只负责把9012002转换成状态树可轮询的门闩。

---@return nil
function XChar8053:RequestOpeningAction()
    self:RefreshOpeningRecord()
    if self._openingFinished or self._openingStarted or self._openingRequested then
        return
    end

    self:SetSyncValue("_openingRequested", true)
end

---8053033真正成功起手时记录开场起点。
---12秒开场总时长必须从动作起手开始，与8053033并行计算。
---@param elapsedTime number
---@return nil
function XChar8053:MarkOpeningActionStarted(elapsedTime)
    if not self._openingRequested then
        self:SetSyncValue("_openingRequested", true)
    end
    if not self._openingStarted then
        self:SetSyncValue("_openingStarted", true)
    end
    -- 已有截止时间绝不重置；接管时若只恢复了正在播放的动作，则从其已播时长还原原始起点。
    if self._openingDeadline <= 0 then
        self:SetSyncValue("_openingDeadline", self._proxy:GetFightTime() + 12 - (elapsedTime or 0))
    end
end

---首次入场给玩家随机初始仇恨；已处理玩家被清出仇恨列表后只补 1 点。
---死亡、断线及尚未生成的玩家不补；玩家生命周期事件会再次触发检查。
---@return nil
function XChar8053:TryAddInitialThreatToPlayers()
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        local playerUUID = players[i]
        if type(playerUUID) == "number" and playerUUID > 0 and self._proxy:CheckActorExist(playerUUID) and not self._proxy:IsNpcDead(playerUUID) and not self._proxy:CheckNpcIsDisconnect(playerUUID) then
            if self._proxy:CheckNpcInThreatList(self._uuid, playerUUID) then
                if self._initialThreatTargets[playerUUID] ~= true then
                    self:RememberInitialThreatTarget(playerUUID)
                end
            else
                local threat = self._initialThreatTargets[playerUUID] == true and 1 or self._proxy:Random(10, 15)
                self._proxy:AddThreat(self._uuid, playerUUID, 0, threat)
                if self._proxy:CheckNpcInThreatList(self._uuid, playerUUID) and self._initialThreatTargets[playerUUID] ~= true then
                    self:RememberInitialThreatTarget(playerUUID)
                end
            end
        end
    end
    -- 换端或新玩家上线时，也处理旧版本已同步的自仇恨。
    self:RepairSelfThreat()
end

---本体自伤会生成自仇恨；仇恨接口最低为1，不清其他玩家的仇恨。
---@return nil
function XChar8053:RepairSelfThreat()
    local proxy = self._proxy
    local uuid = self._uuid
    local selfThreat = proxy:GetThreatValue(uuid, uuid)
    if selfThreat == 0 then
        return
    end
    if selfThreat > 1 then
        proxy:AddThreat(uuid, uuid, 0, 1 - selfThreat)
    end
    if proxy:GetMaxThreatValueNpc(uuid) ~= uuid then
        return
    end
    -- 所有玩家都没有仇恨或只有1点时，给仇恨最高的在线存活玩家补到2点即可。
    local players = proxy:GetPlayerNpcList()
    local bestPlayer = 0
    local bestThreat = -1
    for i = 1, #players do
        local player = players[i]
        if self:NpcAlive(player) and not proxy:CheckNpcIsDisconnect(player) then
            local threat = proxy:GetThreatValue(uuid, player)
            if threat > bestThreat then
                bestPlayer = player
                bestThreat = threat
            end
        end
    end
    if bestPlayer ~= 0 and bestThreat < 2 then
        proxy:AddThreat(uuid, bestPlayer, 0, 2 - bestThreat)
    end
end

---向状态树回报 LuaTask 的运行状态。
---必须原样使用引擎本次回调传入的 contextId，不能缓存后挪给另一项任务使用。
---@param contextId number
---@param status EStateTreeRunStatus
---@return nil
function XChar8053:SetTaskStatus(contextId, status)
    self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
end

---判断一个动态 Actor UUID 当前是否有效且仍存在于场景中。
---这里只判断“存在”，不判断 NPC 是否已经进入死亡状态。
---@param uuid number
---@return boolean
function XChar8053:ActorExists(uuid)
    return type(uuid) == "number" and uuid > 0 and self._proxy:CheckActorExist(uuid)
end

---判断动态 NPC 是否同时满足“Actor 存在”和“尚未死亡”。
---左右常驻触手一经记录死亡就永久停用，不等待引擎切入死亡FSM，也不因换端重新启用。
---@param uuid number
---@return boolean
function XChar8053:NpcAlive(uuid)
    if uuid == self._sideTentacleLeftUUID and self._sideTentacleLeftDead or uuid == self._sideTentacleRightUUID and self._sideTentacleRightDead then
        return false
    end
    if not self:ActorExists(uuid) then
        return false
    end
    if self._proxy:IsNpcDead(uuid) then
        self:MarkSideTentacleDead(uuid)
        return false
    end
    return true
end

---为 Lua 控制的动作选择目标。
---与状态树筛选Npc目标保持候选顺序：最高仇恨值目标、本端玩家、最小仇恨目标。
---不存在、死亡、已离线或本体自身均跳过；都无效时返回0，由等待叶补查仇恨后重试。
---@return number
function XChar8053:GetPlayerTarget()
    local target = self._proxy:GetMaxThreatValueNpc(self._uuid)
    if target ~= self._uuid and self:NpcAlive(target) and not self._proxy:CheckNpcIsDisconnect(target) then
        return target
    end
    local localPlayerUUID = self._proxy:GetLocalPlayerNpcId()
    if self:NpcAlive(localPlayerUUID) and not self._proxy:CheckNpcIsDisconnect(localPlayerUUID) then
        return localPlayerUUID
    end
    local minThreatUUID = self._proxy:GetMinThreatNpc(self._uuid)
    if minThreatUUID ~= self._uuid and self:NpcAlive(minThreatUUID) and not self._proxy:CheckNpcIsDisconnect(minThreatUUID) then
        return minThreatUUID
    end
    return 0
end

---仅无目标等待时补查存活在线玩家；最多每0.5秒一次，不依赖玩家再次攻击触发仇恨。
---@return nil
function XChar8053:RefreshCombatTargetThreat()
    local now = self._proxy:GetFightTime()
    if now < self._combatTargetThreatRefreshTime then
        return
    end
    self._combatTargetThreatRefreshTime = now + 0.5
    self:TryAddInitialThreatToPlayers()
end

---解析8053073对应的真实玩家目标。
---动作FinalMagic会先把8053073施加给释放者，因此Buff事件中的npcUUID可能是Boss自身，不能直接作为点名目标。
---只接受当前光剑发给圈内存活玩家的完成事件；Boss收尾、其他光剑和已离圈目标均不能转移黑球。
---@param buffTargetUUID number
---@param casterNpcUUID number
---@return number
function XChar8053:ResolveBlackBallTransferPlayer(buffTargetUUID, casterNpcUUID)
    if casterNpcUUID ~= self._lightSwordUUID or not self:NpcAlive(self._lightSwordUUID) or not self:NpcAlive(buffTargetUUID)
        or self._proxy:CheckNpcIsDisconnect(buffTargetUUID) then
        return 0
    end
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        if players[i] == buffTargetUUID and self._proxy:CheckNpcDistance(self._lightSwordUUID, buffTargetUUID, 5)
            and self._proxy:CheckBuffByKind(buffTargetUUID, 8053070) and not self._proxy:CheckBuffByKind(buffTargetUUID, 8053071) then
            return buffTargetUUID
        end
    end
    return 0
end

---从当前场景 NPC 列表中定位左右常驻触手。
---左触手通过 BuffKind 8054000 识别，右触手通过 BuffKind 8055000 识别。
---已有缓存的存活触手直接复用；已死亡的一侧不再查找或重新绑定其他同身份NPC。

---@return nil
function XChar8053:FindSideTentacles()
    if (self._sideTentacleLeftDead or self:NpcAlive(self._sideTentacleLeftUUID)) and (self._sideTentacleRightDead or self:NpcAlive(self._sideTentacleRightUUID)) then
        return
    end
    local npcs = self._proxy:GetNpcList()
    for i = 1, #npcs do
        local uuid = npcs[i]
        if self:NpcAlive(uuid) then
            if not self._sideTentacleLeftDead and self._proxy:CheckBuffByKind(uuid, LEFT_SIDE_TENTACLE_KIND) then
                self:SetSyncValue("_sideTentacleLeftUUID", uuid)
            elseif not self._sideTentacleRightDead and self._proxy:CheckBuffByKind(uuid, RIGHT_SIDE_TENTACLE_KIND) then
                self:SetSyncValue("_sideTentacleRightUUID", uuid)
            end
        end
    end
end

---关闭Buff可能在接管时尚未同步；以实际的部位状态兜底，不把常驻Npc仍存活当成部位完好。
---@param partId number
---@return boolean
function XChar8053:IsSideTentaclePartBroken(partId)
    local buffKind = partId == LEFT_SIDE_TENTACLE_PART and LEFT_SIDE_TENTACLE_BROKEN or RIGHT_SIDE_TENTACLE_BROKEN
    return self._proxy:CheckBuffByKind(self._uuid, buffKind) or self._proxy:GetPartAttribValue(self._uuid, partId, PART_STATE_ATTRIB) == PART_STATE_BROKEN
end

---死亡开始时先锁存对应侧的停用标记，保留UUID用于过滤迟到事件和已有动作上下文。
---@param npcUUID number
---@return nil
function XChar8053:MarkSideTentacleDead(npcUUID)
    if npcUUID <= 0 then
        return
    end
    if npcUUID == self._sideTentacleLeftUUID and not self._sideTentacleLeftDead then
        self:SetSyncValue("_sideTentacleLeftDead", true)
    elseif npcUUID == self._sideTentacleRightUUID and not self._sideTentacleRightDead then
        self:SetSyncValue("_sideTentacleRightDead", true)
    end
end

---部位破坏时先停用常驻触手再请求死亡，防止死亡事件或远端确认前的嵌套行为继续调用触手。
---@param uuid number
---@return nil
function XChar8053:KillSideTentacle(uuid)
    if self:NpcAlive(uuid) then
        self:MarkSideTentacleDead(uuid)
        self._proxy:NpcDie(uuid, 0, uuid)
    end
end

---本体破韧/Break成立时立即停止两侧触手攻击，不等待本体的延后反应流程。
---触手受击动作不需要目标；强制打断并绕过释放条件，避免仇恨或动作优先级阻止播放。

---@return nil
function XChar8053:InterruptSideTentaclesForReaction()
    if not self:NpcAlive(self._uuid) then
        return
    end
    self:FindSideTentacles()
    local leftUUID = self._sideTentacleLeftUUID
    if self:NpcAlive(leftUUID) and not self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART) then
        -- 左触手：立即切换到8054006受击动作。
        self._proxy:AbortAction(leftUUID, true)
        if self:NpcAlive(leftUUID) then
            self._proxy:CastSkillActionNotCheck(leftUUID, 8054006, 0, 0)
        end
    end
    local rightUUID = self._sideTentacleRightUUID
    if self:NpcAlive(rightUUID) and not self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) then
        -- 右触手：立即切换到8055007受击动作。
        self._proxy:AbortAction(rightUUID, true)
        if self:NpcAlive(rightUUID) then
            self._proxy:CastSkillActionNotCheck(rightUUID, 8055007, 0, 0)
        end
    end
end

---启动一个基于绝对战斗时间的通用延时任务。
---EnterTask 调用本函数并回报 Running，后续 TickTask 必须调用 PollDelay。
---@param contextId number
---@param seconds number
---@return nil
function XChar8053:BeginDelay(contextId, seconds)
    self:SetSyncValue("_taskDeadline", self._proxy:GetFightTime() + seconds)
    self:SetTaskStatus(contextId, Running)
end

---轮询通用延时任务。
---到达截止时间后只回报 Succeeded；未到达时继续保持 Running。
---@param contextId number
---@return nil
function XChar8053:PollDelay(contextId)
    if self._taskDeadline > 0 and self._proxy:GetFightTime() >= self._taskDeadline then
        self:SetSyncValue("_taskDeadline", 0)
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    self:SetTaskStatus(contextId, Running)
end

---让一个或多个动态 NPC 同步执行同一个动作，并建立动作完成追踪上下文。
---这是“8053 状态树控制触手”的核心桥梁：树决定何时进入此叶，Lua 只负责用动态 UUID 下发动作。
---只有仍存活的释放者会进入 actors；若没有有效释放者或目标无效，任务立即 Failed。
---@param contextId number
---@param actorUUIDs number[]
---@param actionId number
---@param targetUUID number
---@param interruptedCompletes boolean|nil
---@return nil
function XChar8053:BeginControlledAction(contextId, actorUUIDs, actionId, targetUUID, interruptedCompletes)
    local actors = {}
    for i = 1, #actorUUIDs do
        local actorUUID = actorUUIDs[i]
        if self:NpcAlive(actorUUID) then
            actors[#actors + 1] = actorUUID
        end
    end
    if #actors == 0 or not self:ActorExists(targetUUID) then
        self:SetTaskStatus(contextId, Failed)
        return
    end

    self._controlledAction = {
        ContextId = contextId,
        ActionId = actionId,
        TargetUUID = targetUUID,
        Actors = actors,
        Finished = {},
        Interrupted = false,
        InterruptedCompletes = interruptedCompletes == true,
        -- 只有光剑落剑受击 8053006 会设置此标记；任务会等受击动作结束后以 Failed
        -- 回报状态树，由专用失败转移立即进入黑球，不再继续首次激光链。
        InterruptedByLightSwordReaction = false,
    }
    -- 落剑可能恰好发生在两个状态叶交接之间。此时不能Abort 8053006，也不能在硬直中抢放下一招；
    -- 先登记中断结果，等受击动作退出后由失败转移统一进入黑球。
    if self._lightSwordReactionActive then
        for i = 1, #actors do
            if actors[i] == self._uuid then
                self._controlledAction.InterruptedByLightSwordReaction = true
                self:SetTaskStatus(contextId, Running)
                return
            end
        end
    end
    -- 换端重建同一序号的Lua动作时重播；普通重复Enter仍只接管，不重复释放。
    if self._sequenceReplayRequested then
        self._sequenceReplayRequested = false
        local action = self._controlledAction
        self._controlledAction = false
        for i = 1, #actors do
            if self:NpcAlive(actors[i]) then
                self._proxy:AbortAction(actors[i], true)
            end
        end
        self._controlledAction = action
    end
    for i = 1, #actors do
        local actorUUID = actors[i]
        -- 同一个状态叶若被重复派发 EnterTask，Actor 此时可能已经在执行本次动作。
        -- 旧逻辑仍会先 Abort 再重新 Cast，像 8053019 这种长动作就会表现为连续释放两次；
        -- 同时 Abort 产生的退出事件还可能把新建的等待上下文提前标记为完成。
        -- 已经是目标动作时只接管并等待真实退出，不重复下发；切换到其他动作时仍保持原逻辑。
        if self:NpcAlive(actorUUID) and not self._proxy:CheckNpcCurrentAction(actorUUID, actionId) then
            self._proxy:AbortAction(actorUUID, true)
            if self:NpcAlive(actorUUID) then
                self._proxy:CastActionToTarget(actorUUID, actionId, targetUUID)
            end
        end
    end
    self:SetTaskStatus(contextId, Running)
end

---状态树离开当前动作叶时清理旧动作；保留非激光任务原有的上下文判断。
---@param contextId number
---@return nil
function XChar8053:CancelControlledAction(contextId)
    local action = self._controlledAction
    -- 引擎每次派发XLuaTask都给独立contextId；激光Exit总是清除当前叶的本地动作。
    if action and (action.BossLaser or action.ContextId == contextId) then
        self._controlledAction = false
    end
end

---轮询动态 NPC 动作是否全部完成。
---动作正常退出由 OnNpcExitActionEvent 写入 finished；释放者中途死亡/消失也视为该成员不再阻塞。
---激光起播前忽略旧动作退出；落剑 8053006 则等待受击结束后进入黑球。
---@param contextId number
---@return nil
function XChar8053:PollControlledAction(contextId)
    local action = self._controlledAction
    if not action then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    -- 光剑落下打断 Boss 时，状态树仍停留在当前动作叶，先等待 8053006 退出。
    if action.InterruptedByLightSwordReaction then
        if self._lightSwordReactionActive then
            self:SetTaskStatus(contextId, Running)
            return
        end
        -- 8053006 的 FinalMagic 已添加 8053013；Failed 专门路由到黑球首节点。
        local context = self:GetSequenceContext()
        if context then
            self:CommitSequence(context)
        end
        self._controlledAction = false
        self:SetTaskStatus(contextId, Failed)
        return
    end
    if action.StartPending then
        self:StartPendingBossLaser(contextId, action)
        return
    end

    for i = 1, #action.Actors do
        local actorUUID = action.Actors[i]
        if self:NpcAlive(actorUUID) and action.Finished[actorUUID] ~= true then
            self:SetTaskStatus(contextId, Running)
            return
        end
    end
    if action.Interrupted then
        local context = self:GetSequenceContext()
        if context then
            self:CommitSequence(context, true)
        end
    end
    self._controlledAction = false
    self:SetTaskStatus(contextId, action.Interrupted and not action.InterruptedCompletes and Failed or Succeeded)
end

---重新读取NPC同步黑板中的开场记录，而不只依赖ScriptInit时的本地副本。
---这些布尔值只会由false变true；换端初始化与同步到达先后不同时，不能把已知的true覆盖回false。
---@return nil
function XChar8053:RefreshOpeningRecord()
    for _, field in ipairs(OPENING_SYNC_FIELDS) do
        local config = XChar8053.SyncValueConfig[field]
        local found, value = self._proxy:TryGetBBBoolean(XVarDomain.Npc, self._uuid, config[1])
        if found and value then
            self[field] = true
        end
    end
    local found, deadline = self._proxy:TryGetBBFloat(XVarDomain.Npc, self._uuid, XChar8053.SyncValueConfig._openingDeadline[1])
    if found and deadline > 0 then
        self._openingDeadline = deadline
    end

    -- 动作已在播放时只接着等，不能再次Cast。8053060是短时Buff，仅作为已有同步记录之外的佐证。
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8053033) then
        local hasElapsed, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
        self:MarkOpeningActionStarted(hasElapsed and elapsed or 0)
    elseif not self._openingStarted and self._proxy:GetNpcSkillActionCastId(self._uuid, 8053033) > 0 then
        -- 同步记录尚未补齐时，也可用本动作的真实释放记录确认已播过；不为已退出的动作重建12秒计时。
        self:SetSyncValue("_openingRequested", true)
        self:SetSyncValue("_openingStarted", true)
    end
    if self._proxy:CheckBuffByKind(self._uuid, 8053060) and not self._openingFinished then
        self:SetSyncValue("_openingFinished", true)
    end
end

---等待节点的Enter只建立Running现场；分支判定留给Tick。
---Root启动/换端恢复会把Enter阶段的Failed直接当成整树进入失败，来不及执行OnStateFailed。
---@param contextId number
---@return nil
function XChar8053:BeginOpeningWait(contextId)
    self:SetTaskStatus(contextId, Running)
end

---等待入场Buff请求；已开始或已结束时由Tick走Failed分支，转去等待/收尾，绝不重新进入8053033。
---@param contextId number
---@return nil
function XChar8053:PollOpeningRequested(contextId)
    self:RefreshOpeningRecord()
    if self._proxy:CheckBuffByKind(self._uuid, 9012002) then
        self:RequestOpeningAction()
    end
    if self._openingStarted or self._openingFinished then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    self:SetTaskStatus(contextId, self._openingRequested and Succeeded or Running)
end

---8053033动作叶的首个任务：恢复快照可能直接进入本叶，绕过“等待出生事件”，因此还要再挡一次。
---必须放在原生CastAction任务之前，并参与转移；Failed会短路后续任务，避免先播动作再检查。
---@param contextId number
---@return nil
function XChar8053:CheckOpeningActionOnce(contextId)
    self:RefreshOpeningRecord()
    -- 状态树可能先于Lua的NpcAddBuff回调响应事件，动作叶需自行补记请求。
    if self._proxy:CheckBuffByKind(self._uuid, 9012002) then
        self:RequestOpeningAction()
    end
    local canStart = self._openingRequested and not self._openingStarted and not self._openingFinished
    self:SetTaskStatus(contextId, canStart and Succeeded or Failed)
end

---恢复开场流程：尚未开始则 Failed 返回出生事件等待；已经开始则等待；已经结束则 Succeeded 收尾。
---优先使用已收到的 8053060/动作退出标记；若任务进入时 8053060 尚在身上，也可立即完成。
---@param contextId number
---@return nil
function XChar8053:PollOpeningFinished(contextId)
    self:RefreshOpeningRecord()
    if not self._openingStarted and not self._openingFinished then
        -- 动作叶也可能因尚无出生请求而被守卫拒绝；此时没有动作/截止时间可等，必须回到请求门。
        -- 即使出生请求此刻已经到达，也交回状态树检查并释放8053033，不能在Lua中伪造起手或重置计时。
        self:SetTaskStatus(contextId, Failed)
        return
    end
    if self._openingStarted and not self._openingFinished and not self._proxy:CheckNpcCurrentAction(self._uuid, 8053033) then
        -- 换端期间可能错过NpcExitAction；动作已离场就按原有“自然结束/中断均放行”规则收尾。
        self:SetSyncValue("_openingFinished", true)
    end
    if self._openingFinished then
        self:SetTaskStatus(contextId, Succeeded)
        return
    end

    -- 8053033标准时长为10秒，开场总时长为12秒。超过总时长仍未收到动作退出或8053060时，
    -- 按结束兜底并以Succeeded进入收尾；Failed专用于“尚未起手”，不能让超时路径返回重播。
    if self._openingDeadline > 0 and self._proxy:GetFightTime() >= self._openingDeadline then
        if IsDebug then
            Warning("Char_8053等待8053033结束超时，按开场失败兜底继续流程")
        end
        self:SetSyncValue("_openingFinished", true)
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    self:SetTaskStatus(contextId, Running)
end

---开场等待结束后的单次确认任务。
---HP 阶段和常驻触手初始化已经按原版时点在 Update 中独立完成；这里不再重复施加 Magic。
---@param contextId number
---@return nil
function XChar8053:InitializeEncounter(contextId)
    -- 完成12秒流程后再次固化一次性标记；树黑板重建时仍由NPC黑板阻止重播，再走“完成开场”校正树。
    self:SetSyncValue("_openingFinished", true)
    self:SetTaskStatus(contextId, Succeeded)
end

---40%时锁存待启动炼狱，直至动作实际起播；OD/Break期间丢失Buff不会消耗请求。
---10%时仍沿用原规则取消未启动的炼狱；孵化请求不得被补回的炼狱标记抢占。

---@return nil
function XChar8053:UpdateHpStage()
    if self._hpStage == 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053055, 1, 0, 0)
        self:SetSyncValue("_hpStage", 1)
        return
    end
    local hp = self._proxy:GetNpcAttribValueOptimise(self._uuid, 0)
    local maxHp = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, 0)
    if maxHp <= 0 then
        return
    end
    local percent = hp / maxHp
    local stage = self._hpStage
    if stage == HP_STAGE_LIANYU_PENDING and self._lianyuStartTime > 0 then
        -- 兼容旧同步快照：旧版起播后仍记为2，不能误补已执行过的炼狱。
        self:SetSyncValue("_hpStage", HP_STAGE_LIANYU_STARTED)
        stage = HP_STAGE_LIANYU_STARTED
    end
    if stage ~= 3 and percent <= 0.1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053055, 1, 0, 0)
        self:SetSyncValue("_hpStage", 3)
        return
    end
    if stage == 1 and percent <= 0.4 then
        self:SetSyncValue("_hpStage", HP_STAGE_LIANYU_PENDING)
        stage = HP_STAGE_LIANYU_PENDING
    end
    if stage == HP_STAGE_LIANYU_PENDING and percent <= 0.4 and hp > 1 and not self._hatchRequested and not self._hatchFlowStarted
        and not self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) and not self._proxy:CheckBuffByKind(self._uuid, LIANYU_REQUEST_BUFF_ID) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, LIANYU_REQUEST_BUFF_ID, 1, 0, 0)
    end
end

---1血请求使用独立同步标记锁存；8053044只表示“当前机制已经收尾，可以进入孵化”。
---不能直接用8053044同时表达请求与放行，否则OD子链重选时会让孵化抢在落剑计时器之前执行。
---@return boolean
function XChar8053:HasHatchRequest()
    return self._hatchRequested or self._hatchFlowStarted or self._proxy:GetNpcAttribValueOptimise(self._uuid, 0) <= 1 or self._proxy:CheckBuffByKind(self._uuid, 8053044)
end

---黑球/激光仅属于第一次实际OD；1血仍允许已经开始的机制收尾，但Break退出OD后不续播。
---@return boolean
function XChar8053:CanRunLaserFlow()
    local context = self:GetSequenceContext()
    return context ~= nil and not context.Blackboard:GetBool(FIRST_OD_MECHANISM_ENDED_KEY) and self:GetOverDriveStateValue() == OverDrive
        and not self._hatchFlowStarted and not self._lianyuFlowActive and not self:IsOdBreakExclusive()
        and not self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) and (self._laserFlowActive or not self:HasHatchRequest())
end

---@return boolean
function XChar8053:TryBeginLaserFlow()
    if not self:CanRunLaserFlow() then
        if not self._hatchFlowStarted and self:HasHatchRequest() then
            self:RequestHatch()
        end
        return false
    end
    -- PrepareLaser1开始时就持有整条链的锁，覆盖准备叶、OD内嵌叶与落剑受击之间的空档。
    self:SetSyncValue("_laserFlowActive", true)
    self:EnsureLaserFlowLocks()
    return true
end

---补齐整套激光机制的锁：1000465锁OD变化；1000467仍允许削韧，只禁止触发破韧。
---@return nil
function XChar8053:EnsureLaserFlowLocks()
    local proxy, uuid = self._proxy, self._uuid
    if not proxy:CheckBuffByKind(uuid, 1000465) then
        proxy:ApplyMagic(uuid, uuid, 1000465, 1, 0, 0)
    end
    if not proxy:CheckBuffByKind(uuid, 1000467) then
        proxy:ApplyMagic(uuid, uuid, 1000467, 1, 0, 0)
    end
end

---@return nil
function XChar8053:RequestHatch()
    if self._hatchFlowStarted then
        return
    end
    self:SetSyncValue("_hatchRequested", true)
    if not self._proxy:CheckBuffByKind(self._uuid, 1000446) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000446, 1, 0, 0)
    end
    if not self._proxy:CheckBuffByKind(self._uuid, 1000467) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
    end
    -- 保留已启动炼狱的标记；未启动的血量机制则不能再排在孵化前面。
    if not self._lianyuFlowActive then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8053045, 0)
    end
    self:TryReleaseHatchRequest()
end

---@return nil
function XChar8053:TryReleaseHatchRequest()
    if not self._hatchRequested or self._hatchFlowStarted or self._laserFlowActive or self._lianyuFlowActive or self._deferredReaction == 2 then
        return
    end
    -- 炼狱收尾可能解除破韧锁，放行孵化时幂等补回原本的1血保护；激光收尾则直接保留该锁。
    if not self._proxy:CheckBuffByKind(self._uuid, 1000467) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
    end
    if not self._proxy:CheckBuffByKind(self._uuid, 8053044) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053044, 1, 0, 0)
    end
    -- Break中的孵化放行由循环叶判定；不强行中断当前Break动作。
end

---机制解锁后的单次分支判断：OD退出必须先接Break；普通Broken不能抢在已经放行的孵化前面。
---@param contextId number
---@param kind number
---@return nil
function XChar8053:CheckDeferredReaction(contextId, kind)
    local context = self:GetSequenceContext()
    if not context then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    local pending = not self._hatchFlowStarted and self._deferredReaction == kind and (kind == 2 or not self:HasHatchRequest())
    -- “无延后反应”是正常结果，不用Failed充当布尔分支，避免XLuaTask把正常收尾报成执行错误。
    local updated = self:SetSequenceInt(context, "DeferredReactionKind", pending and kind or 0)
    self:SetTaskStatus(contextId, updated and Succeeded or Failed)
end

---最终解锁叶先解除状态树互斥锁，再在同一次Enter中清除Lua活动标记并放行孵化。
---不能在上一个收尾叶就清活动标记，否则两叶之间到来的Break/Broken既无法过树锁，也无法被Lua锁存。
---@param contextId number
---@param activeField string
---@return nil
function XChar8053:CompleteMechanismFlow(contextId, activeField)
    local releaseLaserLocks = activeField == "_laserFlowActive" and self._laserFlowActive
    if activeField == "_laserFlowActive" then
        self._blackBallTakeoverPending = false
        self:SetSyncValue("_lightSwordSpawnDeadline", 0)
        self:SetSyncValue("_mechanismParalysisImmune", false)
        self:ClearBlackBallLinks(true)
        self:CloseBlackBallQteWindow()
        -- 无论激光链正常完成还是经中断出口收尾，都不能把黑球子阶段标记遗留到下一轮。
        self:SetSyncValue("_blackBallFlowActive", false)
        self:SetSyncValue("_blackBallInterruptPending", false)
        self:SetSyncValue("_blackBallDeadline", 0)
    end
    self:SetSyncValue(activeField, false)
    self:RefreshMechanismParalysisImmunity()
    if releaseLaserLocks then
        -- 只有实际开始过的激光机制才有权解锁；拒绝入口/重复Complete不能解除其他阶段的保护。
        -- 本任务位于8053018真实退出后的最终收尾叶，不在8053018起手或黑球结束时提前解除。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1, 0, 0)
        if not self._hatchRequested and not self._hatchFlowStarted then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1, 0, 0)
        end
        -- 已到1血时，破韧锁直接交给孵化保护接管，避免先解锁再补锁的空档。
    end
    self:TryReleaseHatchRequest()
    self:SetTaskStatus(contextId, Succeeded)
end

-- 以下函数是状态树中不同命名延时叶的 EnterTask。
-- 它们复用同一套 BeginDelay/PollDelay 实现，但保留独立事件名，方便编辑器里观察当前流程含义。

---等待开场开始后累计满 12 秒。
---8053033 与计时同时启动；动作结束后进入本叶时只等待剩余时间，而不是重新计算 12 秒。
---@param contextId number
---@return nil
function XChar8053:BeginOpeningDelay(contextId)
    self:RefreshOpeningRecord()
    -- 原始截止时间来自8053033起手。已明确结束但截止时间缺失时直接收尾，不能换端后再等12秒。
    if self._openingDeadline <= 0 then
        if self._openingFinished then
            self:SetSyncValue("_taskDeadline", 0)
            self:SetTaskStatus(contextId, Succeeded)
            return
        end
        self:SetSyncValue("_openingDeadline", self._proxy:GetFightTime() + 12)
    end
    self:SetSyncValue("_taskDeadline", self._openingDeadline)
    self:PollDelay(contextId)
end

---8053008 后等待 4 秒再生成光剑，消除旧脚本“先挂 Timer、随后立即检查 UUID”的竞态。
---@param contextId number
---@return nil
function XChar8053:BeginLightSwordDelay(contextId)
    -- 4 秒从 8053008 起手开始计算；进入本叶时只等待剩余时间。
    self:SetSyncValue("_taskDeadline", self._lightSwordSpawnDeadline)
    self:PollDelay(contextId)
end

---普通连招起手前再核对目标；失败会短路本叶后续本体、触手和序号任务。
---与动作任务的筛选候选一致，没有最高仇恨不再排斥本端玩家保底。
---@param contextId number
---@return nil
function XChar8053:CheckCombatTargetBeforeCast(contextId)
    local target = self:GetPlayerTarget()
    self:SetTaskStatus(contextId, self:NpcAlive(target) and Succeeded or Failed)
end

---换端专用等待叶的Tick；目标尚未同步、死亡或断线时保持当前恢复路径，不退回Root。
---该叶没有动作、触手副作用和序号写入任务；目标有效后才转到原技能的恢复动作叶。
---@param contextId number
---@param sequenceGroup number|nil
---@param sequenceStep number|nil
---@return nil
function XChar8053:PollCombatRestoreTarget(contextId, sequenceGroup, sequenceStep)
    local target = self:GetPlayerTarget()
    if target == 0 then
        self:RefreshCombatTargetThreat()
        target = self:GetPlayerTarget()
    end
    local ready = self:NpcAlive(target)
    if ready and sequenceGroup then
        local context = self:GetSequenceContext()
        ready = context and self:SetSequenceInt(context, SEQUENCE_KEYS[sequenceGroup], sequenceStep)
    end
    self:SetTaskStatus(contextId, ready and Succeeded or Running)
end

---普通连招因目标为空/失效而等待；不修改技能序号，也不退回开场。
---@param contextId number
---@return nil
function XChar8053:BeginCombatTargetWait(contextId)
    self:RefreshCombatTargetThreat()
    -- 给目标注册/复活数据留出刷新时间，避免释放失败后在同帧反复重选。
    self:BeginDelay(contextId, 0.5)
end

---@param contextId number
---@return nil
function XChar8053:PollCombatTargetWait(contextId)
    -- OD起手不需要目标；换端先恢复到无目标待机叶时，也能交回选择器启动待处理的OD。
    if self._odActivated and not self._breakFlowActive and not self:HasHatchRequest()
        and self:GetOverDriveStateValue() == Accumulate and self._proxy:CheckBuffByKind(self._uuid, OD_ENTRY_REQUEST_BUFF) then
        self:SetSyncValue("_taskDeadline", 0)
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    if self._proxy:GetFightTime() < self._taskDeadline then
        self:SetTaskStatus(contextId, Running)
        return
    end
    local target = self:GetPlayerTarget()
    if target == 0 then
        self:RefreshCombatTargetThreat()
        target = self:GetPlayerTarget()
    end
    if not self:NpcAlive(target) then
        self:SetTaskStatus(contextId, Running)
        return
    end
    self:SetSyncValue("_taskDeadline", 0)
    self:SetTaskStatus(contextId, Succeeded)
end

---孵化动作失败后先等待；只有8053021正常完成才允许进入人形等待叶。
---@param contextId number
---@return nil
function XChar8053:BeginHatchRecovery(contextId)
    self:BeginDelay(contextId, 0.5)
end

---@param contextId number
---@return nil
function XChar8053:PollHatchRecovery(contextId)
    if self._proxy:GetFightTime() < self._taskDeadline or self._proxy:CheckNpcCurrentAction(self._uuid, 8053021) then
        self:SetTaskStatus(contextId, Running)
        return
    end
    self:SetSyncValue("_taskDeadline", 0)
    local replay = not self._hatchFlowStarted or not self._hatchFirstActionFinished
    self:ReportHatchActionDecision(contextId, replay, replay and Failed or Succeeded)
end

---树恢复到孵化入口时，已经完成的8053021不能重播；尚未完成则继续重播该动作。
---@param contextId number
---@return nil
function XChar8053:CheckHatchFirstActionNeeded(contextId)
    local replay = not self._hatchFlowStarted or not self._hatchFirstActionFinished
    self:ReportHatchActionDecision(contextId, replay, replay and Succeeded or Failed)
end

---重播是正常分支，不用任务失败表示。旧版导出没有该黑板时保留原路由。
---@param contextId number
---@param replay boolean
---@param legacyStatus EStateTreeRunStatus
---@return nil
function XChar8053:ReportHatchActionDecision(contextId, replay, legacyStatus)
    local context = self:GetSequenceContext()
    local written = context and self:SetSequenceBool(context, HATCH_REPLAY_FIRST_ACTION_KEY, replay)
    self:SetTaskStatus(contextId, written and Succeeded or legacyStatus)
end

---8053021正常结束后进入待机，等待起手时已生成的8056播放8056009。
---@param contextId number
---@return nil
function XChar8053:BeginHatchDelay(contextId)
    -- 树可先看到技能结束；不要在Enter就和实际退出事件抢顺序。
    self:SetTaskStatus(contextId, Running)
end

---保持待机，直到本体生成的人形真正播放8056009，再让状态树释放8053022。
---@param contextId number
---@return nil
function XChar8053:PollHatchTimeline(contextId)
    if not self._hatchFlowStarted or not self._hatchFirstActionFinished then
        if self._proxy:CheckNpcCurrentAction(self._uuid, 8053021) then
            self:SetTaskStatus(contextId, Running)
        else
            self:ReportHatchActionDecision(contextId, true, Failed)
        end
        return
    end
    self:TrySpawnHatchNpc()
    if not self:ActorExists(self._hatchNpcUUID) then
        self:SetTaskStatus(contextId, Running)
        return
    end
    -- CastId在动作结束后仍保留；换端错过6009事件时也能恢复，不能只检查当前正在播放的动作。
    if not self._hatchEndRequested and self._proxy:GetNpcSkillActionCastId(self._hatchNpcUUID, 8056009) > 0 then
        self:SetSyncValue("_hatchEndRequested", true)
    end
    if self._hatchEndRequested then
        self:ReportHatchActionDecision(contextId, false, Succeeded)
    else
        self:SetTaskStatus(contextId, Running)
    end
end

---炼狱六触手一轮动作后的循环间隔。
---@param contextId number
---@return nil
function XChar8053:BeginTentacleLoopDelay(contextId)
    self:BeginDelay(contextId, 4)
end

---六触手生成后的 3 秒准备时间。
---@param contextId number
---@return nil
function XChar8053:BeginTentacleArmDelay(contextId)
    -- 原版六触手出生后 3 秒获得 8053025，并在约 5 秒后进入第二段攻击。
    -- 这里先等到炼狱时间轴的 31 秒标记点，随后由 Mark/Action 叶保持原节拍。
    self:SetSyncValue("_taskDeadline", self._lianyuMarkTime)
    self:PollDelay(contextId)
end

---Broken 动作链完成后的 5 秒恢复等待。
---@param contextId number
---@return nil
function XChar8053:BeginBrokenRecoveryDelay(contextId)
    -- 原版 Broken 恢复从事件触发当刻计时，动作链结束后只等剩余时间。
    self:SetSyncValue("_taskDeadline", self._brokenDeadline)
    self:PollDelay(contextId)
end

---8053021成功起手时生成8056；仅生成失败时每0.5秒补试，不重复生成已记录的实例。
---@return nil
function XChar8053:TrySpawnHatchNpc()
    if not self._hatchFlowStarted or self._hatchNpcUUID > 0 then
        return
    end
    local now = self._proxy:GetFightTime()
    if now < self._hatchSpawnRetryTime then
        return
    end
    self:SetSyncValue("_hatchSpawnRetryTime", now + 0.5)
    local npcUUID = self._proxy:GenerateNpcOptimise(self.HatchNpcId, Camp2, HATCH_POS.x, HATCH_POS.y, HATCH_POS.z, HATCH_ROTATION.x, HATCH_ROTATION.y, HATCH_ROTATION.z)
    if type(npcUUID) ~= "number" or npcUUID <= 0 then
        return
    end
    -- 正数UUID一经返回就记录，不能因当帧Actor尚未注册完成而重复生成。
    self:SetSyncValue("_hatchNpcUUID", npcUUID)
    self:SetSyncValue("_hatchSpawnRetryTime", 0)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:SetNpcFaceToPositionOptimise(players[i], HATCH_POS.x, HATCH_POS.y, HATCH_POS.z)
    end
end

---孵化时让残留的常驻左右触手走正常死亡流程；按同步UUID和身份标记识别，不处理炼狱召唤触手。
---直接请求死亡，不依赖免伤解除或伤害量；已死亡的触手保留原死亡表现与清理流程。
---@return nil
function XChar8053:KillHatchSideTentacles()
    local leftUUID, rightUUID = self._sideTentacleLeftUUID, self._sideTentacleRightUUID
    local npcs = self._proxy:GetNpcList()
    for i = 1, #npcs do
        local uuid = npcs[i]
        if self:NpcAlive(uuid) and (uuid == leftUUID or uuid == rightUUID or self._proxy:CheckBuffByKind(uuid, LEFT_SIDE_TENTACLE_KIND) or self._proxy:CheckBuffByKind(uuid, RIGHT_SIDE_TENTACLE_KIND)) then
            -- 以触手自身为死亡来源，避免本体先销毁后死亡上下文找不到击杀者。
            self:KillSideTentacle(uuid)
        end
    end
end

---仅由8053022正常完成后的收尾叶调用；先补触发左右触手死亡，再解除锁1血并自杀，死亡确认后再销毁本体。
---@param contextId number
---@return nil
function XChar8053:FinishHatch(contextId)
    if not self._hatchFlowStarted or not self._hatchFirstActionFinished or not self._hatchEndRequested then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    -- 正常收尾及换端后重复进入收尾都检查残留；不能因完成标记已同步而跳过清理。
    self:KillHatchSideTentacles()
    if self._hatchFlowFinished then
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    self:SetSyncValue("_hatchFlowFinished", true)
    self:RefreshMechanismParalysisImmunity()
    self:SetTaskStatus(contextId, Succeeded)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 1000446, 0)
    self._proxy:KillChildNpc(self._uuid, self._uuid)
end

---8053021起手后持有转阶段保护；本体保持可见，等待3022自带的消失特效和隐藏帧。
---@return nil
function XChar8053:StartHatchTimeline()
    if self._hatchFlowStarted or self._laserFlowActive or self._lianyuFlowActive then
        return
    end
    self:SetSyncValue("_hatchRequested", true)
    self:SetSyncValue("_hatchFlowStarted", true)
    self:ClearBlackBallLinks(true)
    self:SetSyncValue("_deferredReaction", 0)
    -- 孵化一旦开始就不再回普通AI。作废旧落剑/点名/六触手回调，不删除玩家正在处理的召唤物。
    self:SetSyncValue("_lightSwordSpawnDeadline", 0)
    self:SetSyncValue("_lianyuEpoch", self._lianyuEpoch + 1)
    self:SetSyncValue("_laserCallbackEpoch", self._laserCallbackEpoch + 1)
    self:SetSyncValue("_lianyuTimelineKill", true)
    self:SetSyncValue("_lightSwordReactionActive", false)
    self:SetSyncValue("_lightSwordBlackBallPending", false)
    self:SetSyncValue("_hatchFlowFinished", false)
    self:RefreshMechanismParalysisImmunity()
    self:SetSyncValue("_hatchEpoch", self._hatchEpoch + 1)
    -- 锁1血直到3022结束；两侧触手走正常死亡流程，本体不能在3021起手时提前隐藏。
    if not self._proxy:CheckBuffByKind(self._uuid, 1000446) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000446, 1, 0, 0)
    end
    self:FindSideTentacles()
    self:KillHatchSideTentacles()
    self:SetSyncValue("_hatchSpawnRetryTime", self._proxy:GetFightTime())
    self:TrySpawnHatchNpc()
end

---从同步截止时间恢复落剑；旧主端退出不会取消这份记录。
---@return nil
function XChar8053:PollLightSwordSpawn()
    local deadline = self._lightSwordSpawnDeadline
    if deadline <= 0 or self._lightSwordSpawned or not self._laserFlowActive then
        return
    end
    local now = self._proxy:GetFightTime()
    if now < deadline or now < self._lightSwordSpawnRetryAt or not self:CanRunLaserFlow() then
        return
    end
    local uuid = self._lightSwordUUID
    if uuid <= 0 then
        self._lightSwordSpawnRetryAt = now + 0.5
        uuid = self._proxy:GenerateNpcOptimise(self.LightSwordNpcId, Camp1, LIGHT_SWORD_POS.x, LIGHT_SWORD_POS.y, LIGHT_SWORD_POS.z, LIGHT_SWORD_ROTATION.x, LIGHT_SWORD_ROTATION.y, LIGHT_SWORD_ROTATION.z)
        if uuid <= 0 then
            return
        end
        self:SetSyncValue("_lightSwordUUID", uuid)
    end
    self:SetSyncValue("_lightSwordSpawned", true)
    self:SetSyncValue("_lightSwordSpawnDeadline", 0)
end

---兼容旧状态树的落剑确认节点。
---@param contextId number
---@return nil
function XChar8053:SpawnLightSword(contextId)
    self:PollLightSwordSpawn()
    self:SetTaskStatus(contextId, self:ActorExists(self._lightSwordUUID) and Succeeded or Failed)
end

---解析黑球流程的两个动态目标。
---动作目标固定为光剑；最终导弹目标默认也是光剑，只有收到 8053073 后才转移到玩家。
---这里的成功/失败表示“光剑 Actor 是否仍存在”，用于状态树显示明确分支。
---@param contextId number
---@return nil
function XChar8053:ResolveBlackBallTarget(contextId)
    if not self:TryBeginLaserFlow() then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    self:ClearBlackBallLinks(true)
    self:SetSyncValue("_blackBallFlowActive", true)
    -- 剑反应后的黑球入口兜底；正常流程已在首段激光起手设置，不重复添加。
    if not self._mechanismParalysisImmune then
        self:SetSyncValue("_mechanismParalysisImmune", true)
        self:RefreshMechanismParalysisImmunity()
    end
    self:SetSyncValue("_blackBallInterruptPending", false)
    self:SetSyncValue("_lightSwordBlackBallPending", false)
    self:SetSyncValue("_blackBallEmitted", false)
    self:SetSyncValue("_blackBallCompleted", false)
    self:SetSyncValue("_blackBallDeadline", 0)
    self:SetSyncValue("_blackBallActionTargetUUID", self._lightSwordUUID)
    -- 保留失效玩家UUID到统一回退入口，不能先覆盖为逆刃而漏掉可破坏状态恢复。
    self:RefreshBlackBallFinalTarget()
    -- 8058的半径5区域判定可能在8053006结束前就完成：8053073事件已经把玩家UUID写入
    -- _blackBallFinalTargetUUID，并同时给Boss添加8053075。此处不能把它重新覆盖成光剑。
    local hasTransferredTarget = self._proxy:CheckBuffByKind(self._uuid, 8053075) and self:ActorExists(self._blackBallFinalTargetUUID) and self._blackBallFinalTargetUUID ~= self._lightSwordUUID
    if not hasTransferredTarget then
        self:SetSyncValue("_blackBallFinalTargetUUID", self._lightSwordUUID)
    end
    if self:ActorExists(self._lightSwordUUID) then
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    -- 仅作为光剑 Actor 已经彻底不存在时的最终导弹兜底；动作本身仍不会改打玩家。
    self:SetSyncValue("_blackBallFinalTargetUUID", self:GetPlayerTarget())
    self:SetTaskStatus(contextId, Failed)
end

---确认当前黑球目标是否符合状态树可视分支的预期。
---requireLightSword=true 用于光剑分支；false 用于玩家分支。
---@param contextId number
---@param requireLightSword boolean
---@return nil
function XChar8053:ConfirmBlackBallTarget(contextId, requireLightSword)
    local isLightSword = self:ActorExists(self._lightSwordUUID) and self._blackBallActionTargetUUID == self._lightSwordUUID
    -- 玩家兜底分支只代表“没有可用光剑”；如果光剑仍存在，不能因为最终目标字段也是光剑
    -- 而把分支误判为有效玩家目标。
    local valid = requireLightSword and isLightSword or (not requireLightSword and not isLightSword and self:ActorExists(self._blackBallFinalTargetUUID))
    self:SetTaskStatus(contextId, valid and Succeeded or Failed)
end

---获取黑球三个动作的固定光剑目标。
---即使 8053073 已经点名玩家，也不能改变 8053011/8053012/8053013 的动作目标。
---@return number
function XChar8053:GetBlackBallActionTarget()
    if self:ActorExists(self._blackBallActionTargetUUID) then
        return self._blackBallActionTargetUUID
    end
    return 0
end

---刷新黑球导弹的最终目标。
---优先保留8053073记录的存活在线玩家；目标死亡或离线时回退光剑，不再向尸体发射。
---回退同时撤销Boss的8053075、重加逆刃8053012受击标记和8053077点名表现，由8058恢复逐层破坏。
---@param pendingShot boolean|nil 已发第一颗，但仍有待发黑球时允许恢复光剑受击标记。
---@return number
function XChar8053:RefreshBlackBallFinalTarget(pendingShot)
    local previousTargetUUID = self._blackBallFinalTargetUUID
    if self:NpcAlive(previousTargetUUID) and (previousTargetUUID == self._lightSwordUUID or not self._proxy:CheckNpcIsDisconnect(previousTargetUUID)) then
        return previousTargetUUID
    end
    if self:NpcAlive(self._lightSwordUUID) then
        self:SetSyncValue("_blackBallFinalTargetUUID", self._lightSwordUUID)
        if previousTargetUUID > 0 and previousTargetUUID ~= self._lightSwordUUID and self._laserFlowActive
            and (not self._blackBallEmitted or pendingShot) and not self._blackBallInterruptPending and self:CanRunLaserFlow() then
            -- 8053012由Boss重加时只恢复受击，不再触发8058自身落剑的8053006反应。
            -- 强制重加确保已有同种Buff时8058也能收到事件，不依赖跨NPC的Buff同步先后。
            self._proxy:RemoveBuff(self._uuid, 8053075)
            self._proxy:RemoveBuff(self._lightSwordUUID, 8053012)
            self._proxy:ApplyMagic(self._uuid, self._lightSwordUUID, 8053012, 1, 0, 0)
            self._proxy:RemoveBuff(self._lightSwordUUID, 8053077)
            self._proxy:ApplyMagic(self._uuid, self._lightSwordUUID, 8053077, 1, 0, 0)
        end
    else
        self:SetSyncValue("_blackBallFinalTargetUUID", self:GetPlayerTarget())
    end
    return self._blackBallFinalTargetUUID
end

---移除指定槽位的黑球连线。
---@param index number
---@param clearSpawned boolean
---@return nil
function XChar8053:ClearBlackBallLink(index, clearSpawned)
    local linkId = self["_blackBallLinkId" .. index]
    if type(linkId) == "number" and linkId > 0 then
        self._proxy:RemoveLink(self._uuid, linkId)
    end
    self:SetSyncValue("_blackBallLinkId" .. index, 0)
    if clearSpawned then
        self:SetSyncValue("_blackBallLinkSpawned" .. index, false)
    end
end

---转移目标时保留已出现槽位；中断或收尾时连同槽位一起清空。
---@param clearSpawned boolean
---@return nil
function XChar8053:ClearBlackBallLinks(clearSpawned)
    for i = 1, 3 do
        self:ClearBlackBallLink(i, clearSpawned)
    end
end

---仅为已经出现的黑球连线；目标读取当前最终目标，不改变8053011/12/13的动作朝向。
---@param index number
---@return nil
function XChar8053:CreateBlackBallLink(index)
    if not self._blackBallFlowActive or not self._laserFlowActive or self._blackBallInterruptPending or self._blackBallEmitted or not self["_blackBallLinkSpawned" .. index] or not self:CanRunLaserFlow() then
        return
    end
    local linkId = self["_blackBallLinkId" .. index]
    if type(linkId) == "number" and linkId > 0 and self._proxy:CheckLink(linkId) then
        return
    end
    local targetUUID = self:RefreshBlackBallFinalTarget()
    if not self:ActorExists(targetUUID) then
        return
    end
    -- 光剑端使用空挂点名绑定NPC渲染根节点；"Root"是命名挂点，未配置时连线终点会留在(0,0,0)。
    -- 玩家端仍绑定HitCase，保留8053073转移点名后的跟随表现。
    local targetJoint = targetUUID == self._lightSwordUUID and "" or "HitCase"
    linkId = self._proxy:AddLink(self._uuid, self._uuid, targetUUID, "Qiu" .. index, targetJoint, "FxRelinkLianxianDianming02", true)
    self:SetSyncValue("_blackBallLinkId" .. index, linkId or 0)
end

---8053073点名后立即转移：先全部删除旧线，再仅重建已出现的槽位。
---尚未出现的黑球不在此补生成；其生成事件会直接读取新的玩家目标。

---@return nil
function XChar8053:RefreshBlackBallLinks()
    if not self._blackBallFlowActive or self._blackBallEmitted or self._blackBallInterruptPending then
        return
    end
    self:ClearBlackBallLinks(false)
    for i = 1, 3 do
        self:CreateBlackBallLink(i)
    end
end

---由 8053 本体向动态黑球目标释放指定动作。
---因为目标不是状态树中的静态 Evaluator 结果，所以使用受控动作桥并等待真实动作退出。
---原HeiQiuSkill1在第一段8053011起手后立刻把索引从1加到2，因此机制条与8053077也在8053011起手出现。
---@param contextId number
---@param actionId number
---@return nil
function XChar8053:BeginBlackBallAction(contextId, actionId)
    if not self:TryBeginLaserFlow() then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    local targetUUID = self:GetBlackBallActionTarget()
    if actionId == 8053011 and self:ActorExists(self._lightSwordUUID) then
        self._proxy:ShowMechanismBar(5, 9, 0, 0, self._uuid, 0, true, true)
        self._proxy:ApplyMagic(self._uuid, self._lightSwordUUID, 8053077, 1, 0, 0)
    end
    _bossActorUUIDs[1] = self._uuid
    self:BeginControlledAction(contextId, _bossActorUUIDs, actionId, targetUUID, true)
end

---由 Lua 托管黑球/激光机制中的 Boss 动作。
---这些动作必须等待真实退出；若被光剑落剑打断，则先等待 8053006 结束再推进。
---@param contextId number
---@param actionId number
---@return nil
function XChar8053:BeginBossMechanismAction(contextId, actionId)
    -- 恢复期间Enter早于AfterControllerChanged的强制Abort。等到首个Tick再起播或接管动作。
    self._controlledAction = {
        ActionId = actionId,
        Actors = { self._uuid },
        Finished = {},
        BossLaser = true,
        StartPending = true,
        InterruptedCompletes = true,
        InterruptedByLightSwordReaction = self._lightSwordReactionActive or self._lightSwordBlackBallPending,
    }
    self:SetTaskStatus(contextId, Running)
end

---激光沿用有目标的释放方式；换端暂时拿不到目标时不误进落剑打断分支。
---@param contextId number
---@param action table
---@return nil
function XChar8053:StartPendingBossLaser(contextId, action)
    if self._blackBallTakeoverPending then
        self:SetTaskStatus(contextId, Running)
        return
    end
    if not self:TryBeginLaserFlow() then
        self._controlledAction = false
        self:SetTaskStatus(contextId, Failed)
        return
    end
    local proxy, uuid = self._proxy, self._uuid
    local actionId = action.ActionId
    if self._sequenceReplayRequested or not proxy:CheckNpcCurrentAction(uuid, actionId) then
        self._sequenceReplayRequested = false
        -- 在旧动作清理期间保留StartPending，避免其退出事件被记进本轮。
        proxy:AbortAction(uuid, true)
        if self._controlledAction ~= action or action.InterruptedByLightSwordReaction then
            self:SetTaskStatus(contextId, Running)
            return
        end
        action.StartPending = false
        local targetUUID = self:GetPlayerTarget()
        if targetUUID == 0 then
            self:RefreshCombatTargetThreat()
            targetUUID = self:GetPlayerTarget()
        end
        local started = targetUUID > 0 and proxy:CastActionToTarget(uuid, actionId, targetUUID)
        if not started and self._controlledAction == action and not action.InterruptedByLightSwordReaction then
            -- 固定机制激光可以原地释放，不依赖换端期间的目标同步。
            started = proxy:CastSkillActionNotCheck(uuid, actionId, 0, 0)
        end
        if not started then
            action.StartPending = true
        end
    else
        action.StartPending = false
        self:MarkSequenceActionStarted(uuid, actionId)
    end
    self:SetTaskStatus(contextId, Running)
end

---按当前光剑状态选择有缺口或全场的激光效果。
---@return nil
function XChar8053:ApplyLaserSwordVariant()
    local magicId = self:NpcAlive(self._lightSwordUUID) and 8053017 or 8053018
    self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1, 0, 0)
end

---对当前全部玩家补齐激光机制依赖的三个 Magic。
---@return nil
function XChar8053:ApplyLaserPlayerEffects()
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 8071010, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071012, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071013, 1, 0, 0)
    end
end

---激光链中间叶统一响应落剑打断。
---8053006仍在播放时保持Running；动作结束后回报Failed，由状态树失败转移进入黑球。
---@param contextId number
---@return boolean 是否已消费本次任务状态
function XChar8053:RoutePendingLightSwordReaction(contextId)
    if not self._lightSwordBlackBallPending then
        return false
    end
    self:SetTaskStatus(contextId, self._lightSwordReactionActive and Running or Failed)
    return true
end

---兼容状态树旧副作用叶：效果已经在动作起手时执行，本叶只回报完成。
---该任务只产生同步副作用，完成后立即回报 Succeeded，不负责激光动作的完成时机。
---@param contextId number
---@return nil
function XChar8053:PrepareLaser1Effects(contextId)
    if self:RoutePendingLightSwordReaction(contextId) then
        return
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---激光2沿用与激光1相同的玩家效果集合。
---单独保留函数名，是为了让 8053 状态树中的调试节点语义清晰。
---@param contextId number
---@return nil
function XChar8053:PrepareLaser2Effects(contextId)
    if self:RoutePendingLightSwordReaction(contextId) then
        return
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---保留激光2阶段标记的原版收尾时机；OD/破韧解锁单独延后到CompleteLaserFlow。
---@return nil
function XChar8053:ApplyLaser2FinishEffects()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053041, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053043, 1, 0, 0)
end

---发出一颗正式黑球；按派生顺序清对应槽位的指定残留，跳过需要自然消亡的配置。
---@param index number
---@param targetUUID number
---@return nil
function XChar8053:EmitBlackBallShot(index, targetUUID)
    local proxy = self._proxy
    for _, templateId in ipairs(BLACK_BALL_CHARGE_IDS[index]) do
        proxy:RemoveCurrentNpcMissileByTemplateId(templateId)
    end
    self:ClearBlackBallLink(index, true)
    local shotId = BLACK_BALL_SHOT_IDS[index]
    proxy:LaunchMissile(self._uuid, targetUUID, shotId, shotId, 1)
end

---8053079清掉落剑点名特效时，同时移除同一目标身上的8053072判定圈。
---@param targetUUID number
---@return nil
function XChar8053:ClearLightSwordTargetMarks(targetUUID)
    local proxy = self._proxy
    proxy:RemoveBuff(targetUUID, 8053072)
    proxy:ApplyMagic(self._uuid, targetUUID, 8053079, 1, 0, 0)
end

---8053013起手后在0、0.2、0.4秒发三颗；原有的4秒机制锁定仍从起手计算。
---@param contextId number
---@return nil
function XChar8053:EmitBlackBallMissiles(contextId)
    if self._blackBallTakeoverPending or self._blackBallLaserResumed then
        if contextId ~= nil then
            self:SetTaskStatus(contextId, Succeeded)
        end
        return
    end
    if not self._laserFlowActive or not self:CanRunLaserFlow() then
        if contextId ~= nil then
            self:SetTaskStatus(contextId, Failed)
        end
        return
    end
    if not self._blackBallEmitted then
        local targetUUID = self:RefreshBlackBallFinalTarget()
        if not self:ActorExists(targetUUID) then
            if contextId ~= nil then
                self:SetTaskStatus(contextId, Failed)
            end
            return
        end
        self:SetSyncValue("_blackBallEmitted", true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053074, 1, 0, 0)
        self:EmitBlackBallShot(1, targetUUID)
        self:ClearLightSwordTargetMarks(targetUUID)
        local epoch = self._laserCallbackEpoch
        for index = 2, #BLACK_BALL_SHOT_DELAYS do
            self._proxy:AddTimerTask(BLACK_BALL_SHOT_DELAYS[index], function()
                if epoch ~= self._laserCallbackEpoch or self._deathBehaviorStopped or self._blackBallTakeoverPending
                    or self._blackBallInterruptPending or self._blackBallLaserResumed or not self._blackBallFlowActive
                    or not self:CanRunLaserFlow() or not self._proxy:CheckNpcCurrentAction(self._uuid, 8053013) then
                    return
                end
                local previousTargetUUID = self._blackBallFinalTargetUUID
                local currentTargetUUID = self:RefreshBlackBallFinalTarget(true)
                if epoch ~= self._laserCallbackEpoch or not self:ActorExists(currentTargetUUID) then
                    return
                end
                self:EmitBlackBallShot(index, currentTargetUUID)
                if currentTargetUUID ~= previousTargetUUID then
                    self:ClearLightSwordTargetMarks(currentTargetUUID)
                end
            end)
        end
    end

    if not self._blackBallCompleted then
        self:SetSyncValue("_blackBallCompleted", true)
        -- 原版第三次调用HeiQiuSkill1时：CastActionToTarget(8053013)后索引立即变为4，
        -- 同一时刻添加8053014/8053042并开始4秒AI锁定，不等待8053013退出。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053014, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053042, 1, 0, 0)
        self:SetSyncValue("_blackBallDeadline", self._proxy:GetFightTime() + 4)
    end

    if contextId ~= nil then
        self:SetTaskStatus(contextId, Succeeded)
    end
end

---授权Buff由1054的原有点名回调添加；8053只记录已接受的玩家，不再重复发放或刷新8秒持续时间。
---@param targetUUID number
---@return nil
function XChar8053:TrackBlackBallQteTarget(targetUUID)
    self:RefreshBlackBallQteWindow()
    if self._blackBallQteClosed then
        self:QueueInvalidBlackBallQteCleanup(targetUUID)
        return
    end
    if self._blackBallQteTargetUUID == targetUUID then
        return
    end
    local template = self._proxy:GetNpcTemplate(targetUUID)
    if not template or template.Id ~= 1054 then
        return
    end
    self:RemoveBlackBallQteBuff()
    self:SetSyncValue("_blackBallQteTargetUUID", targetUUID)
end

---点名与角色自加Buff的通知可反序；等本次事件分发完再复核，既不漏撤迟到授权，也不撤有效按钮。
---@param targetUUID number
---@return nil
function XChar8053:QueueInvalidBlackBallQteCleanup(targetUUID)
    if not self._blackBallQteClosed and self._blackBallQteTargetUUID == targetUUID then
        return
    end
    self._proxy:AddTimerTask(0, function()
        if (self._blackBallQteClosed or self._blackBallQteTargetUUID ~= targetUUID) and self:ActorExists(targetUUID) and self._proxy:CheckBuffByKind(targetUUID, BLACK_BALL_QTE_READY_BUFF_ID) then
            self._proxy:RemoveBuff(targetUUID, BLACK_BALL_QTE_READY_BUFF_ID)
        end
    end)
end

---按实际动作进度撤掉新出手权限。换端即使重播8053013，也不会重新打开已关闭的窗口。
---@return nil
function XChar8053:RefreshBlackBallQteWindow()
    if self._blackBallQteClosed or not self._blackBallFlowActive or not self._proxy:CheckNpcCurrentAction(self._uuid, 8053013) then
        return
    end
    local hasElapsed, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if hasElapsed and elapsed >= BLACK_BALL_QTE_CLOSE_ELAPSED then
        self:CloseBlackBallQteWindow()
    end
end

---@return nil
function XChar8053:RemoveBlackBallQteBuff()
    local targetUUID = self._blackBallQteTargetUUID
    if self:ActorExists(targetUUID) then
        -- 按Kind请求目标端清除，不能因本端尚未收到跨端加Buff的同步而漏撤。
        self._proxy:RemoveBuff(targetUUID, BLACK_BALL_QTE_READY_BUFF_ID)
    end
end

---@return nil
function XChar8053:CloseBlackBallQteWindow()
    if not self._blackBallQteClosed then
        self:SetSyncValue("_blackBallQteClosed", true)
    end
    self:RemoveBlackBallQteBuff()
end

---结束黑球阶段：等待从8053013起手时开始计算的4秒锁定窗口。
---窗口结束后状态树直接进入完整激光1，不再回战斗选择器重新选择。
---@param contextId number
---@return nil
function XChar8053:FinishBlackBall(contextId)
    if self._blackBallTakeoverPending then
        self:SetTaskStatus(contextId, Running)
        return
    end
    if self._blackBallLaserResumed then
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    if self._lightSwordReactionActive or (self._blackBallDeadline > 0 and self._proxy:GetFightTime() < self._blackBallDeadline) then
        self:SetTaskStatus(contextId, Running)
        return
    end
    self:SetSyncValue("_blackBallLaserResumed", true)
    self:SetSyncValue("_blackBallFlowActive", false)
    self:CloseBlackBallQteWindow()
    self:ClearBlackBallLinks(true)
    self:SetTaskStatus(contextId, Succeeded)
end

---主控接管黑球期间时，跳过剩余动作和等待，保留原本的后续激光与机制锁。
---@return nil
function XChar8053:SkipBlackBallOnTakeover()
    if not self:CanRunLaserFlow() then
        return
    end
    local proxy, uuid = self._proxy, self._uuid
    local swordUUID = self._lightSwordUUID
    local targetUUID = self._blackBallFinalTargetUUID
    self:SetSyncValue("_blackBallLaserResumed", true)
    self:SetSyncValue("_blackBallFlowActive", false)
    self:SetSyncValue("_blackBallDeadline", 0)
    self:SetSyncValue("_blackBallCompleted", true)
    self:SetSyncValue("_blackBallActionTargetUUID", 0)
    self:SetSyncValue("_blackBallFinalTargetUUID", 0)
    self:SetSyncValue("_cvBlackBallTransferPlayerUUID", 0)
    self:SetSyncValue("_lightSwordSpawnDeadline", 0)
    self:SetSyncValue("_lightSwordReactionActive", false)
    self:SetSyncValue("_lightSwordBlackBallPending", false)
    self:SetSyncValue("_laserCallbackEpoch", self._laserCallbackEpoch + 1)
    self:CloseBlackBallQteWindow()
    self:ClearBlackBallLinks(true)
    proxy:HideMechanismBar(5)
    if targetUUID ~= swordUUID and self:ActorExists(targetUUID) then
        self:ClearLightSwordTargetMarks(targetUUID)
    end
    if self:ActorExists(swordUUID) then
        self:ClearLightSwordTargetMarks(swordUUID)
        local sword = proxy.Level:GetActor(swordUUID)
        if sword and sword.IsLocalControl then
            proxy:DestroyNpc(swordUUID)
        elseif self:NpcAlive(swordUUID) then
            -- 光剑还不在本端时，走它自身已支持的强制破碎和死亡流程。
            proxy:ApplyMagic(uuid, swordUUID, 8053091, 1, 0, 0)
        end
    end
    self:SetSyncValue("_lightSwordUUID", 0)
    for _, missileTemplateId in ipairs(BLACK_BALL_INTERRUPT_MISSILE_IDS) do
        proxy:RemoveCurrentNpcMissileByTemplateId(missileTemplateId)
    end
    proxy:RemoveBuffByKindAndCount(uuid, 8053074, 0)
    proxy:RemoveBuffByKindAndCount(uuid, 8053075, 0)
    proxy:RemoveBuffByKindAndCount(uuid, 8053019, 0)
    proxy:ApplyMagic(uuid, uuid, 8053014, 1, 0, 0)
    proxy:ApplyMagic(uuid, uuid, 8053018, 1, 0, 0)
    if not proxy:CheckBuffByKind(uuid, 8053042) then
        proxy:ApplyMagic(uuid, uuid, 8053042, 1, 0, 0)
    end
    if not proxy:CheckBuffByKind(uuid, 8053039) then
        -- 快照回退到选择器时，仍能选到后续激光而不是重开黑球。
        proxy:ApplyMagic(uuid, uuid, 8053039, 1, 0, 0)
    end
    self._blackBallTakeoverPending = false
end

---完成 8053090 触发的黑球中断清理。
---动作由8053093的瘫痪自然打断；不主动AbortAction，也不播放额外受击动作。
---本任务只清除黑球/激光选择标记和动态表现，
---随后交给既有 CompleteLaserFlow 统一解除 OD、破韧锁并处理延后的 Break/Broken/孵化请求。
---@param contextId number
---@return nil
function XChar8053:CompleteBlackBallInterrupt(contextId)
    self:ClearBlackBallLinks(true)
    self:SetSyncValue("_blackBallFlowActive", false)
    self:SetSyncValue("_blackBallInterruptPending", false)
    self:SetSyncValue("_blackBallDeadline", 0)
    self:SetSyncValue("_blackBallEmitted", false)
    self:SetSyncValue("_blackBallCompleted", false)
    self:SetSyncValue("_blackBallActionTargetUUID", 0)

    -- 清除黑球点名表现，避免跳过后续激光后仍残留连线或玩家点名特效。
    if self:ActorExists(self._lightSwordUUID) then
        self:ClearLightSwordTargetMarks(self._lightSwordUUID)
    end
    if self:ActorExists(self._blackBallFinalTargetUUID) then
        self:ClearLightSwordTargetMarks(self._blackBallFinalTargetUUID)
    end
    self:SetSyncValue("_blackBallFinalTargetUUID", 0)
    self._proxy:HideMechanismBar(5)

    -- 这些 Buff 分别负责重新选中黑球、激光1、激光2及黑球后的激光衔接；中断后必须全部移除。
    for _, buffKind in ipairs(BLACK_BALL_INTERRUPT_BUFF_KINDS) do
        self._proxy:RemoveBuffByKindAndCount(self._uuid, buffKind, 0)
    end

    -- 再扫一次，兜住中断事件与状态树抢占之间极短时间内才生成的导弹。
    for _, missileTemplateId in ipairs(BLACK_BALL_INTERRUPT_MISSILE_IDS) do
        self._proxy:RemoveCurrentNpcMissileByTemplateId(missileTemplateId)
    end

    self:SetTaskStatus(contextId, Succeeded)
end

---结束完整激光1（8053008→8053009→8053010）。
---8053040已经在8053010起手时添加；本节点只在8053010真实退出后推进到激光2。
---@param contextId number
---@return nil
function XChar8053:FinishLaser1(contextId)
    if self:RoutePendingLightSwordReaction(contextId) then
        return
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---结束完整激光2（8053019→8053018）。
---阶段标记已在8053018起手时收尾；真实退出后再交给CompleteLaserFlow解除OD/破韧锁。
---@param contextId number
---@return nil
function XChar8053:FinishLaser2(contextId)
    if self:RoutePendingLightSwordReaction(contextId) then
        return
    end
    -- 8053018真实退出后先让旧计时回调失效；活动标记保留到下一个最终解锁叶，覆盖叶切换空档。
    self:SetSyncValue("_lightSwordSpawnDeadline", 0)
    self:SetSyncValue("_laserCallbackEpoch", self._laserCallbackEpoch + 1)
    self:SetTaskStatus(contextId, Succeeded)
end

---动作任务也会把中断计作完成，只有引擎真的进入OD才结算；否则保留准备标记，由选择器重播。
---@param contextId number
---@return nil
function XChar8053:FinishOdActivation(contextId)
    local proxy = self._proxy
    local uuid = self._uuid
    local odState = self:GetOverDriveStateValue()
    if odState == Accumulate and not self:HasHatchRequest() and proxy:CheckNpcCurrentAction(uuid, OD_ENTRY_ACTION) then
        local found, elapsed = proxy:TryGetNpcCurrentActionElapsedTime(uuid)
        if found and elapsed >= OD_ENTRY_CAST_TIME then
            -- 已播到主动作完成，关键帧确实漏掉时才补引擎状态；不能把换端Abort当成成功。
            proxy:ApplyMagic(uuid, uuid, OD_ENTER_MAGIC, 1, 0, 0)
            odState = self:GetOverDriveStateValue()
        end
    end
    self:RefreshOdEntryRequest(odState)
    self:SetTaskStatus(contextId, Succeeded)
end

---同步请求和真实OD状态。换端丢失满值事件、进入标记或正式标记时，不依赖玩家再打一次。
---@param odState number
---@return nil
function XChar8053:RefreshOdEntryRequest(odState)
    local proxy = self._proxy
    local uuid = self._uuid
    if odState == OverDrive then
        if not proxy:CheckBuffByKind(uuid, OD_ACTIVE_BUFF) then
            proxy:ApplyMagic(uuid, uuid, OD_ACTIVE_BUFF, 1, 0, 0)
        end
        if proxy:CheckBuffByKind(uuid, OD_ENTRY_REQUEST_BUFF) then
            proxy:RemoveBuffByKindAndCount(uuid, OD_ENTRY_REQUEST_BUFF, 0)
        end
        return
    end
    if odState ~= Accumulate or self._breakFlowActive or self:HasHatchRequest() then
        return
    end
    if not self._odActivated then
        local maxOd = proxy:GetNpcAttribMaxValueOptimise(uuid, OD_ATTRIB)
        if maxOd <= 0 or proxy:GetNpcAttribValueOptimise(uuid, OD_ATTRIB) < maxOd then
            return
        end
        self:SetSyncValue("_odActivated", true)
    end
    -- FinalMagic在Abort时也会发出8053036；真实状态未提交时要撤掉它，不能当成OD。
    if proxy:CheckBuffByKind(uuid, OD_ACTIVE_BUFF) then
        proxy:RemoveBuffByKindAndCount(uuid, OD_ACTIVE_BUFF, 0)
    end
    if not proxy:CheckBuffByKind(uuid, OD_ENTRY_REQUEST_BUFF) then
        proxy:ApplyMagic(uuid, uuid, OD_ENTRY_REQUEST_BUFF, 1, 0, 0)
    end
end

---OD 固定连招进入内嵌激光1之前添加 8053039。
---该 Buff 同时保留原机制数据含义；动作顺序仍由当前 OD 子链显式推进。
---@param contextId number
---@return nil
function XChar8053:PrepareLaser1(contextId)
    local context = self:GetSequenceContext()
    if context and context.Blackboard:GetBool(FIRST_OD_MECHANISM_ENDED_KEY) then
        -- 后续OD仍保留原技能组，但序号4的机制准备叶直接跳到机制后的序号10。
        -- SequenceComplete只提交仍匹配旧序号的记录，不会把这里写入的10覆盖回5。
        self:SetSequenceInt(context, "ODSkillStep", 10)
        self:SetSequenceBool(context, "MechanismFlowLocked", false)
        self:SetTaskStatus(contextId, Succeeded)
        return
    end
    if not self:TryBeginLaserFlow() then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053039, 1, 0, 0)
    self:SetTaskStatus(contextId, Succeeded)
end

---代理返回C#枚举，XLua中可能是userdata而非Lua数字；统一转换后再与导出的数字枚举比较。
---直接把Accumulate枚举对象与数字0比较会误判，导致树已选中炼狱但Lua入口永远拒绝。

---@return number
function XChar8053:GetOverDriveStateValue()
    local state = self._proxy:GetNpcOverDriveState(self._uuid)
    if type(state) == "number" then
        return state
    end
    return ToInt32(state)
end

---炼狱请求不等于可以立刻执行；同时复核血量、引擎真实状态以及尚未收尾的流程。
---8053045只保留“本轮请求”，必须仍满足10%<HP<=40%，且处于常态才能启动。
---@return boolean
function XChar8053:CanEnterLianyuFlow()
    if self._lianyuStartTime > 0 or self._hpStage ~= HP_STAGE_LIANYU_PENDING then
        return false
    end
    if self:HasHatchRequest() or self._laserFlowActive or self._lianyuFlowActive or self:IsOdBreakExclusive() or self._brokenFlowActive or self._lightSwordReactionActive or self._lightSwordBlackBallPending or self._deferredReaction ~= 0 then
        return false
    end
    local hp = self._proxy:GetNpcAttribValueOptimise(self._uuid, 0)
    local maxHp = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, 0)
    if maxHp <= 0 or hp <= maxHp * 0.1 or hp > maxHp * 0.4 then
        return false
    end
    if self:GetOverDriveStateValue() ~= Accumulate or self._proxy:GetNpcInBrokenState(self._uuid)
        or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) or self._proxy:CheckNpcAction(self._uuid, Paralyzed) then
        return false
    end
    -- 旧OD/激光标记可能过期未清，不用它们判断真实阶段；只认当前流程和真实锁。
    local proxy, uuid = self._proxy, self._uuid
    if proxy:CheckBuffByKind(uuid, 1000465) or proxy:CheckBuffByKind(uuid, 1000467) or proxy:CheckBuffByKind(uuid, 1000469) then
        return false
    end
    return self._proxy:CheckBuffByKind(self._uuid, 8053045)
end

---状态树8053037之前的最后一道校验；普通拒绝不消耗炼狱请求，恢复常态后可重新选择。
---@param contextId number
---@return nil
function XChar8053:BeginLianyuFlow(contextId)
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, "LianyuReady", false)
    end
    if not context or not self:CanEnterLianyuFlow() then
        -- 已执行过的炼狱若残留旧8053045，先撤掉入口条件，再让暂缓叶返回战斗选择。
        if not self._lianyuFlowActive and (self._lianyuStartTime > 0 or self._hpStage == HP_STAGE_LIANYU_STARTED) then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, LIANYU_REQUEST_BUFF_ID, 0)
        end
        if not self._hatchFlowStarted and self:HasHatchRequest() then
            self:RequestHatch()
        end
        self:SetTaskStatus(contextId, Failed)
        return
    end
    self:SetSequenceBool(context, "MechanismFlowLocked", true)
    self:FindSideTentacles()
    self:SetSyncValue("_lianyuFlowActive", true)
    self:RefreshMechanismParalysisImmunity()
    self:SetTaskStatus(contextId, Succeeded)
end

---起播失败不结算为炼狱完成；释放本次入口的锁，让40%请求仍可重试。
---@param contextId number
function XChar8053:FinishFailedLianyuStart(contextId)
    if self._lianyuStartTime > 0 then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    self:InterruptLianyuFlow()
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, "MechanismFlowLocked", false)
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---入口被临时条件拒绝后等待；不能走“机制完成”反复清锁再重选同一个失败入口。
---条件真正放行，或需要转交OD/反应/孵化/普通战斗时才结束等待；持续阻塞时只回报Running。
---@param contextId number
---@return nil
function XChar8053:PollLianyuEntryWait(contextId)
    local canReselect = self:CanEnterLianyuFlow()
        or self:HasHatchRequest()
        or self._deferredReaction ~= 0
        or not self._proxy:CheckBuffByKind(self._uuid, 8053045)
        or self:GetOverDriveStateValue() ~= Accumulate
        or self._proxy:GetNpcInBrokenState(self._uuid)
        or self._proxy:CheckNpcAction(self._uuid, Paralyzed)
    if not canReselect then
        local hp = self._proxy:GetNpcAttribValueOptimise(self._uuid, 0)
        local maxHp = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, 0)
        canReselect = maxHp <= 0 or hp <= maxHp * 0.1 or hp > maxHp * 0.4
    end
    self:SetTaskStatus(contextId, canReselect and Succeeded or Running)
end

---换端恢复只停止旧时间轴并等待下一次Tick，隔离接管后的强制Abort；不重播召唤动作。
---@param contextId number
---@return nil
function XChar8053:BeginLianyuRestore(contextId)
    self:SetSyncValue("_lianyuEpoch", self._lianyuEpoch + 1)
    self:SetSyncValue("_lianyuTimelineKill", true)
    self:SetTaskStatus(contextId, Running)
end

---接管清理帧结束后杀死本轮召唤触手；状态树随后完整播放8053038，再沿原收尾流程解锁。
---@param contextId number
---@return nil
function XChar8053:PollLianyuRestore(contextId)
    if not self:GetSequenceContext() then
        self:SetTaskStatus(contextId, Running)
        return
    end
    self:KillSummonedTentacles()
    self:SetTaskStatus(contextId, Succeeded)
end

---让本轮仍存活的召唤触手走现有死亡及扣血结算；保留UUID到重现结束，避免漏算或重复结算。
---@return nil
function XChar8053:KillSummonedTentacles()
    self:SetSyncValue("_lianyuTimelineKill", true)
    for i = 1, #self._summonedTentacleUUIDs do
        local uuid = self._summonedTentacleUUIDs[i]
        if self:NpcAlive(uuid) then
            self:RestoreSummonedTentacleSearchBlock(uuid)
            self._proxy:NpcDie(uuid, 0, self._uuid)
        end
    end
    self:PollSummonedTentacleDeaths()
end

---让左右常驻触手分别播放隐藏动作 8054014/8055002。
---隐藏属于炼狱入场副作用，不等待动作退出；但必须确认动作已成功下发后，才能记录本轮隐藏完成。
---普通 CastAction 可能被触手正在执行的攻击动作拒绝，因此失败时会中断旧动作并使用不检查接口强制播放。
---@param contextId number
---@return nil
function XChar8053:HideSideTentacles(contextId)
    if self._sideTentaclesHidden then
        if contextId ~= nil then
            self:SetTaskStatus(contextId, Succeeded)
        end
        return
    end

    self:FindSideTentacles()

    local leftHidden = not self:NpcAlive(self._sideTentacleLeftUUID) or self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART) or self:CastHideAction(self._sideTentacleLeftUUID, 8054014)
    local rightHidden = not self:NpcAlive(self._sideTentacleRightUUID) or self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) or self:CastHideAction(self._sideTentacleRightUUID, 8055002)
    if leftHidden and rightHidden then
        self:SetSyncValue("_sideTentaclesHidden", true)
    end

    if contextId ~= nil then
        self:SetTaskStatus(contextId, Succeeded)
    end
end

---在 8053037 的 ChuShouSiWang 关键帧让左右常驻触手播放现身动作 8054015/8055003。
---同时对玩家施加 8053063；重新聚焦 Boss 和 8053024 仍保留到 8053038 起手时执行。
---@param contextId number
---@return nil
function XChar8053:RevealSideTentacles(contextId)
    if self._sideTentaclesRevealed then
        if contextId ~= nil then
            self:SetTaskStatus(contextId, Succeeded)
        end
        return
    end
    self:SetSyncValue("_sideTentaclesRevealed", true)
    self:FindSideTentacles()
    if self:NpcAlive(self._sideTentacleLeftUUID) and not self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART) then
        self._proxy:CastActionToTarget(self._sideTentacleLeftUUID, 8054015, self._uuid)
    end
    if self:NpcAlive(self._sideTentacleRightUUID) and not self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) then
        self._proxy:CastActionToTarget(self._sideTentacleRightUUID, 8055003, self._uuid)
    end
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 8053063, 1, 0, 0)
    end
    if contextId ~= nil then
        self:SetTaskStatus(contextId, Succeeded)
    end
end

---8053038 起手时执行原版炼狱收尾副作用：玩家重新聚焦 Boss，并给 Boss 添加 8053024。
---与 T31.5 的触手现身拆开，避免把这两项效果提前约 0.5 秒。

---@return nil
function XChar8053:ApplyLianyuFinishEffects()
    if self._lianyuFinishEffectsApplied then
        return
    end
    self:SetSyncValue("_lianyuFinishEffectsApplied", true)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:SetNpcFocusTarget(players[i], self._uuid)
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053024, 1, 0, 0)
end

---在六个固定点生成炼狱触手 8057，并把有效 UUID 保存到当前轮次列表。
---生成后向每根触手发送 RelinkSetAIActivate=false 和本体归属，关闭旧自主选技与固定5000扣血；
---从此由 8053 状态树通过 BeginSixTentacleAction 统一下发动作，避免两套 AI 抢占。
---@param contextId number
---@return nil
function XChar8053:SpawnSixTentacles(contextId)
    -- 换端恢复已终止本轮时间轴，晚到的召唤事件也不能重新生成触手。
    if self._lianyuTimelineKill then
        if contextId ~= nil then
            self:SetTaskStatus(contextId, Failed)
        end
        return
    end
    if self._lianyuSpawned then
        if contextId ~= nil then
            self:SetTaskStatus(contextId, #self._summonedTentacleUUIDs > 0 and Succeeded or Failed)
        end
        return
    end
    self:SetSyncValue("_lianyuSpawned", true)
    self:ClearSummonedTentacleUUIDs()
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 8053061, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 8053062, 1, 0, 0)
    end
    for i = 1, #TENTACLE_POSITIONS do
        local uuid = self._proxy:GenerateNpcOptimise(self.SummonedTentacleNpcId, Camp2, TENTACLE_POSITIONS[i].x, TENTACLE_POSITIONS[i].y, TENTACLE_POSITIONS[i].z, TENTACLE_ROTATION.x, TENTACLE_ROTATION.y, TENTACLE_ROTATION.z)
        if self:ActorExists(uuid) then
            self._summonedTentacleUUIDs[#self._summonedTentacleUUIDs + 1] = uuid
            local slot = #self._summonedTentacleUUIDs
            self:SetSyncValue("_summonedTentacleUUID" .. slot, uuid)
            self:SetSyncValue(SUMMONED_TENTACLE_MAX_HP_FIELDS[slot], self._proxy:GetNpcAttribMaxValueOptimise(uuid, 0))
            self:SetSyncValue(SUMMONED_TENTACLE_SETTLED_FIELDS[slot], false)
            self:BindSummonedTentacle(uuid)
        end
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053023, 1, 0, 0)
    self:FindSideTentacles()
    if self:NpcAlive(self._sideTentacleLeftUUID) then
        self._proxy:ApplyMagic(self._uuid, self._sideTentacleLeftUUID, 8053023, 1, 0, 0)
    end
    if self:NpcAlive(self._sideTentacleRightUUID) then
        self._proxy:ApplyMagic(self._uuid, self._sideTentacleRightUUID, 8053023, 1, 0, 0)
    end
    if contextId ~= nil then
        self:SetTaskStatus(contextId, #self._summonedTentacleUUIDs > 0 and Succeeded or Failed)
    end
end

---出生Buff早于部位索敌登记时可能漏记禁锁；只补缺失的一层，仍由8053023移除时解除。
---@param uuid number
---@return nil
function XChar8053:RestoreSummonedTentacleSearchBlock(uuid)
    local proxy = self._proxy
    local level = proxy.Level
    local exists, npc = level:TryGetActor(uuid)
    if not exists or not npc.IsLocalControl or not proxy:CheckBuffByKind(uuid, TENTACLE_SEARCH_BLOCK_BUFF_ID) then
        return
    end
    local manager = level.Fight.SearchTargetManager
    -- 读取索敌管理器持有的原目标，不缓存引用，也不借锁定列表的范围筛选判断禁锁。
    local targets = manager.BeSearchTargetList
    for index = 0, targets.Count - 1 do
        local target = targets[index]
        if target.BelongingUUID == uuid and target.UID & SEARCH_TARGET_PART_ID_MASK == SUMMONED_TENTACLE_PART_ID then
            if target.CanBeSearch then
                manager:BlockTargetSearchByNpcAndPartId(npc, SUMMONED_TENTACLE_PART_ID, true)
            end
            return
        end
    end
end

---复用原有AI通知传递本体归属；触手把归属同步到自身黑板，换端后不再走旧固定扣血。
---@param uuid number
---@return nil
function XChar8053:BindSummonedTentacle(uuid)
    self:RestoreSummonedTentacleSearchBlock(uuid)
    -- 生成及接管重新绑定时立即补免疫；后续Update只补缺失项，不重复叠加Buff。
    self:RefreshTentacleParalysisImmunity(uuid, self._lianyuFlowActive and not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid))
    -- 原有通知同步派发，接收者仅读取本次字段，不持有参数表；完成后可复用。
    _summonedTentacleAIEvent.NpcUUid = uuid
    _summonedTentacleAIEvent.IsActivated = false
    _summonedTentacleAIEvent.LianyuBossUUID = self._uuid
    self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, RelinkSetAIActivate, _summonedTentacleAIEvent)
end

---仅结算本轮召唤UUID，每根只结算一次；直接改当前生命绕过无敌，不改变最大血量。
---包括标记后和时间轴强杀的实际死亡；清空归属后不再处理触手，常驻左右触手不参与。
---@param npcUUID number
---@return nil
function XChar8053:SettleSummonedTentacleDeath(npcUUID)
    if self._deathBehaviorStopped or not self._lianyuFlowActive or not self._lianyuSpawned then
        return
    end
    for i = 1, #self._summonedTentacleUUIDs do
        if self._summonedTentacleUUIDs[i] == npcUUID then
            local settledField = SUMMONED_TENTACLE_SETTLED_FIELDS[i]
            if self[settledField] then
                return
            end
            local maxHpField = SUMMONED_TENTACLE_MAX_HP_FIELDS[i]
            local maxHp = self[maxHpField]
            if self:ActorExists(npcUUID) then
                local currentMaxHp = self._proxy:GetNpcAttribMaxValueOptimise(npcUUID, 0)
                if currentMaxHp > 0 then
                    maxHp = currentMaxHp
                end
            end
            if maxHp <= 0 then
                self:SetSyncValue(settledField, true)
                XLog.Error("Char_8053 炼狱触手最大血量无效，无法结算：" .. npcUUID)
                return
            end
            self:SetSyncValue(maxHpField, maxHp)
            -- 先锁存本槽，防止GoingDie/Dying/Die及同帧轮询重复扣血。
            self:SetSyncValue(settledField, true)
            local hp = self._proxy:GetNpcAttribValueOptimise(self._uuid, 0)
            if hp <= 0 or self._proxy:IsNpcDead(self._uuid) then
                return
            end
            local damage = maxHp
            if damage > hp - 1 then
                damage = hp - 1
            end
            if damage > 0 then
                self._proxy:ChangeAttribValue(self._uuid, 0, -damage, 0)
            end
            -- 属性修改不发普通受伤回调；补推进血量阶段，并保留炼狱收尾后的1血孵化。
            self:UpdateHpStage()
            if self._proxy:GetNpcAttribValueOptimise(self._uuid, 0) == 1 then
                self:RequestHatch()
            end
            return
        end
    end
end

---只在炼狱活动期间补查未结算槽；对象单纯销毁不视为死亡，避免清场白送扣血。
---@return nil
function XChar8053:PollSummonedTentacleDeaths()
    if not self._lianyuFlowActive or not self._lianyuSpawned then
        return
    end
    for i = 1, #self._summonedTentacleUUIDs do
        local uuid = self._summonedTentacleUUIDs[i]
        if not self[SUMMONED_TENTACLE_SETTLED_FIELDS[i]] and self:ActorExists(uuid)
            and (self._proxy:IsNpcDead(uuid) or self._proxy:GetNpcAttribValueOptimise(uuid, 0) <= 0) then
            self:SettleSummonedTentacleDeath(uuid)
        end
    end
end

---不绑定状态树 context 的六触手群体动作，用于还原 8053037 内部的原版并行时间轴。
---@param actionId number
---@return nil
function XChar8053:CastSixTentacleAction(actionId)
    local target = self:GetPlayerTarget()
    if not self:ActorExists(target) then
        return
    end
    for i = 1, #self._summonedTentacleUUIDs do
        local uuid = self._summonedTentacleUUIDs[i]
        if self:NpcAlive(uuid) then
            self._proxy:AbortAction(uuid, true)
            if actionId == SUMMONED_TENTACLE_REVEAL_ACTION_ID then
                self:RestoreSummonedTentacleSearchBlock(uuid)
            end
            self._proxy:CastActionToTarget(uuid, actionId, target)
        end
    end
end

---从六触手出生时刻恢复原 Char_8057 的节拍：3秒后8054011，5秒后进入8054001循环。
---@param epoch number
---@return nil
function XChar8053:StartSixTentacleTimeline(epoch)
    self._proxy:AddTimerTask(3, function()
        if epoch == self._lianyuEpoch and not self._lianyuTimelineKill then
            self:CastSixTentacleAction(SUMMONED_TENTACLE_REVEAL_ACTION_ID)
        end
    end)
    self._proxy:AddTimerTask(8, function()
        if epoch ~= self._lianyuEpoch or self._lianyuTimelineKill then
            return
        end
        local function castLoop()
            if epoch ~= self._lianyuEpoch or self._lianyuTimelineKill or self:AreSixTentaclesAllDead() then
                return
            end
            self:CastSixTentacleAction(8054001)
            local players = self._proxy:GetPlayerNpcList()
            local interval = #players == 1 and 6 or 8
            self._proxy:AddTimerTask(interval, castLoop)
        end
        castLoop()
    end)
end

---判断本轮六根炼狱触手是否全部死亡或不存在。
---@return boolean
function XChar8053:AreSixTentaclesAllDead()
    if not self._lianyuSpawned or #self._summonedTentacleUUIDs == 0 then
        return false
    end
    for i = 1, #self._summonedTentacleUUIDs do
        if self:NpcAlive(self._summonedTentacleUUIDs[i]) then
            return false
        end
    end
    return true
end

---对当前仍存活的六根炼狱触手施加 8054004 标记。
---这是一个群体副作用节点，不等待触手动作，因此处理完成后立即成功。
---@param contextId number
---@return nil
function XChar8053:MarkSixTentacles(contextId)
    for i = 1, #self._summonedTentacleUUIDs do
        local uuid = self._summonedTentacleUUIDs[i]
        if self:NpcAlive(uuid) then
            self._proxy:ApplyMagic(self._uuid, uuid, 8054004, 1, 0, 0)
        end
    end
    if contextId ~= nil then
        self:SetTaskStatus(contextId, Succeeded)
    end
end

---让当前存活的所有炼狱触手同步释放指定动作。
---实际完成由 PollControlledAction 等待所有参与触手的动作退出；当前树使用 8054011 和 8054001。
---@param contextId number
---@param actionId number
---@return nil
function XChar8053:BeginSixTentacleAction(contextId, actionId)
    local target = self:GetPlayerTarget()
    local actors = _sixTentacleActors
    for i = #actors, 1, -1 do
        actors[i] = nil
    end
    for i = 1, #self._summonedTentacleUUIDs do
        if self:NpcAlive(self._summonedTentacleUUIDs[i]) then
            actors[#actors + 1] = self._summonedTentacleUUIDs[i]
        end
    end
    if #actors == 0 or not self:ActorExists(target) then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    for i = 1, #actors do
        local uuid = actors[i]
        self._proxy:AbortAction(uuid, true)
        if actionId == SUMMONED_TENTACLE_REVEAL_ACTION_ID then
            self:RestoreSummonedTentacleSearchBlock(uuid)
        end
        self._proxy:CastActionToTarget(uuid, actionId, target)
    end
    local delay = actionId == SUMMONED_TENTACLE_REVEAL_ACTION_ID and 5 or 6
    self:SetSyncValue("_sixTentacleActionDeadline", self._proxy:GetFightTime() + delay)
    self:SetTaskStatus(contextId, Running)
end

---按原 8057 的 5/6 秒节拍等待六触手下一段，而不是等待动作退出后立刻推进。
---@param contextId number
---@return nil
function XChar8053:PollSixTentacleAction(contextId)
    if self._proxy:GetFightTime() >= self._sixTentacleActionDeadline then
        self:SetTaskStatus(contextId, Succeeded)
    else
        self:SetTaskStatus(contextId, Running)
    end
end

---检查六根炼狱触手是否已经全部死亡或不存在。
---全部结束回报 Succeeded，状态树转入 8053038；仍有存活回报 Failed，状态树回到下一轮触手攻击。
---@param contextId number
---@return nil
function XChar8053:CheckAllTentaclesDead(contextId)
    self:SetTaskStatus(contextId, (self._lianyuTimelineKill or self:AreSixTentaclesAllDead()) and Succeeded or Failed)
end

---清空本轮炼狱 UUID，并移除 Boss 的阶段 Buff 8053045。
---返回战斗选择器后，由于条件 Buff 已移除，不会再次立即进入同一炼狱分支。
---@param contextId number
---@return nil
function XChar8053:CleanupLianyu(contextId)
    self:PollSummonedTentacleDeaths()
    self:SetSyncValue("_lianyuEpoch", self._lianyuEpoch + 1)
    self:ClearSummonedTentacleUUIDs()
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8053045, 0)
    -- 活动标记由状态树紧接的最终解锁叶清除，保留收尾叶之间的事件锁存能力。
    self:SetTaskStatus(contextId, Succeeded)
end

---处理普通/OD 连招中的五个纯触手技能槽位。
---左部位可用时维持原左触手动作；指定槽位可让右触手同时释放 8055006。
---左部位不可用但右部位可用时，由右触手 8055006 完整替代该槽位。
---左右部位都不可用时，由 8053 本体释放状态树为该槽位指定的兜底动作。
---@param contextId number
---@param leftActionId number
---@param castRightWithLeft boolean|nil
---@param bossFallbackActionId number|nil
---@return nil
function XChar8053:BeginTentacleSkillSlot(contextId, leftActionId, castRightWithLeft, bossFallbackActionId)
    -- 每次进入槽位先清掉上一次可能因高优先级状态打断而遗留的本地等待数据。
    self._leftTentacleDelay = false
    self:FindSideTentacles()
    local target = self:GetPlayerTarget()
    if not self:ActorExists(target) then
        self:SetTaskStatus(contextId, Failed)
        return
    end

    local now = self._proxy:GetFightTime()
    local participants = {}
    if self:NpcAlive(self._sideTentacleLeftUUID) and not self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART) then
        self._proxy:CastActionToTarget(self._sideTentacleLeftUUID, leftActionId, target)
        participants[#participants + 1] = {
            Uuid = self._sideTentacleLeftUUID,
            ActionId = leftActionId,
            PartId = LEFT_SIDE_TENTACLE_PART,
            Deadline = now + (leftActionId == 8054001 and 7 or 4),
            SecondDeadline = 0,
        }
        if castRightWithLeft and self:NpcAlive(self._sideTentacleRightUUID) and not self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) then
            self._proxy:CastActionToTarget(self._sideTentacleRightUUID, 8055006, target)
            participants[#participants + 1] = {
                Uuid = self._sideTentacleRightUUID,
                ActionId = 8055006,
                PartId = RIGHT_SIDE_TENTACLE_PART,
                Deadline = now + 3,
                SecondDeadline = 0,
            }
        end
    elseif self:NpcAlive(self._sideTentacleRightUUID) and not self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) then
        self._proxy:CastActionToTarget(self._sideTentacleRightUUID, 8055006, target)
        participants[#participants + 1] = {
            Uuid = self._sideTentacleRightUUID,
            ActionId = 8055006,
            PartId = RIGHT_SIDE_TENTACLE_PART,
            Deadline = now + 3,
            SecondDeadline = 0,
        }
    elseif bossFallbackActionId ~= nil and self:NpcAlive(self._uuid) then
        self._proxy:CastActionToTarget(self._uuid, bossFallbackActionId, target)
        participants[#participants + 1] = {
            Uuid = self._uuid,
            ActionId = bossFallbackActionId,
            PartId = 0,
            Deadline = now + (bossFallbackActionId == 8053005 and 6.6 or 5),
            SecondDeadline = 0,
        }
    else
        self:SetTaskStatus(contextId, Failed)
        return
    end

    self._leftTentacleDelay = {
        Participants = participants,
    }
    self:SetTaskStatus(contextId, Running)
end

---等待纯触手槽位当前实际采用的动作恢复窗口。
---左8054001固定7秒；左8054002在4秒时检查倒地标记；右8055006为3秒；本体兜底使用动作表时长。
---触手在动作期间死亡、消失或对应部位被破坏后立即不再阻塞；全部参与者都不再阻塞时进入下一状态。
---@param contextId number
---@return nil
function XChar8053:PollLeftTentacleAction(contextId)
    local delay = self._leftTentacleDelay
    if not delay or delay.Participants == nil then
        self:SetTaskStatus(contextId, Failed)
        return
    end
    local now = self._proxy:GetFightTime()
    local hasPendingParticipant = false
    for i = 1, #delay.Participants do
        local participant = delay.Participants[i]
        local isBroken = participant.PartId ~= 0 and self:IsSideTentaclePartBroken(participant.PartId)
        if self:NpcAlive(participant.Uuid) and not isBroken then
            local deadline = participant.Deadline
            if participant.ActionId == 8054002 and now >= deadline and self._proxy:CheckBuffByKind(self._uuid, 8054001) then
                if participant.SecondDeadline <= 0 then
                    participant.SecondDeadline = now + 4
                end
                deadline = participant.SecondDeadline
            end
            if now < deadline then
                hasPendingParticipant = true
                break
            end
        end
    end

    if hasPendingParticipant then
        self:SetTaskStatus(contextId, Running)
        return
    end

    self._leftTentacleDelay = false
    self:SetTaskStatus(contextId, Succeeded)
end

---在 Boss 当前状态树技能起手时，并行让常驻触手朝 Boss 的仇恨目标拍打。
---此任务只负责同帧触发，不等待触手动作结束，也不会参与 Boss 技能节点的成功/失败判定。
---@param contextId number
---@param castLeft boolean
---@param castRight boolean
---@return nil
function XChar8053:CastSideTentacleSlaps(contextId, castLeft, castRight)
    self:FindSideTentacles()
    local target = self:GetPlayerTarget()
    if self:ActorExists(target) then
        if castLeft and self:NpcAlive(self._sideTentacleLeftUUID) and not self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART) then
            self._proxy:CastActionToTarget(self._sideTentacleLeftUUID, 8054001, target)
        end
        if castRight and self:NpcAlive(self._sideTentacleRightUUID) and not self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) then
            self._proxy:CastActionToTarget(self._sideTentacleRightUUID, 8055006, target)
        end
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---Break起手/持续期间独占；反馈阶段2表示已进入恢复动作，此时允许普通破韧。
---@return boolean
function XChar8053:IsOdBreakExclusive()
    local context = self:GetSequenceContext()
    if context and context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) == 2 then
        return false
    end
    if self._breakFlowActive or self:GetOverDriveStateValue() == Break then
        return true
    end
    return context and context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) ~= 0 or false
end

---按真实OD和Break持有阶段补缺失Buff；换端首帧恢复，后续每0.25秒校准，不重复播放反馈。
---@return nil
function XChar8053:RefreshCombatPhaseBuffs()
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local now = self._proxy:GetFightTime()
    if now < self._combatPhaseBuffNextPollTime then
        return
    end
    self._combatPhaseBuffNextPollTime = now + COMBAT_PHASE_BUFF_POLL_INTERVAL
    if self._proxy:CheckBuffByKind(self._uuid, 8005556) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005557, 1, 0, 0) -- 清除旧逻辑遗留的Break易伤。
    end
    local odState = self:GetOverDriveStateValue()
    local effects = context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY)
    if effects == 0 then
        self:RefreshOdEntryRequest(odState)
    end
    local breakHolding = (odState == Break or effects == 1) and effects ~= 2 and context.Blackboard:GetInt(OD_BREAK_ACTIVE_KEY) ~= OD_BREAK_HATCH_HANDOFF
        and not self._proxy:CheckNpcCurrentAction(self._uuid, 8053036)
    if breakHolding then
        if self._proxy:CheckBuffByKind(self._uuid, 8005552) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0)
        end
        self:ApplyBreakGameplayLocks(nil)
    else
        if odState == OverDrive then
            if not self._proxy:CheckBuffByKind(self._uuid, 8005552) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 8005552, 1, 0, 0)
            end
        elseif self._proxy:CheckBuffByKind(self._uuid, 8005552) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0)
        end
    end
end

---仅在真实Break成立或开始叶执行时发放一次；全体玩家反馈不依赖仇恨与本端角色。
---@return nil
function XChar8053:ApplyOdBreakFeedback()
    local context = self:GetSequenceContext()
    if not context or context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) ~= 0 then
        return
    end
    self:SetSequenceInt(context, OD_BREAK_EFFECTS_KEY, 1)
    self._proxy:RemoveBuff(self._uuid, 1000494)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053089, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005302, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005211, 1, 0, 0)
    local players = self._proxy:GetPlayerNpcList()
    local energyGiven = false
    for i = 1, #players do
        local player = players[i]
        if self:ActorExists(player) then
            self._proxy:ApplyMagic(self._uuid, player, 8005302, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, player, 8005201, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, player, 8005401, 1, 0, 0)
            if not energyGiven and self:NpcAlive(player) then
                self._proxy:AddTeamWorkEnergy(player, 50)
                energyGiven = true
            end
        end
    end
    self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005174, 1)
end

---退出表现只在恢复动作起播叶发放一次；被FC打断后重播该叶不重复发放。
---@param contextId number
---@return nil
function XChar8053:ApplyBreakExitEffects(contextId)
    self:ReleaseBreakGameplayLocks()
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceInt(context, BREAK_FC_HOLD_KEY, 0)
    end
    if context and context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) == 1 then
        self:SetSequenceInt(context, OD_BREAK_EFFECTS_KEY, 2)
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005176, 1)
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---Break起手已替换旧技能后才加锁，避免被旧动作Exit清理；同步记录本流程新持有的锁。
---@param contextId number|nil
---@return nil
function XChar8053:ApplyBreakGameplayLocks(contextId)
    local context = self:GetSequenceContext()
    if context then
        local mask = context.Blackboard:GetInt(OD_BREAK_LOCKS_KEY)
        if not self._proxy:CheckBuffByKind(self._uuid, 1000467) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
            if mask % 2 == 0 then
                mask = mask + 1
            end
        end
        if not self._proxy:CheckBuffByKind(self._uuid, 1000469) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000469, 1, 0, 0)
            if mask % 4 < 2 then
                mask = mask + 2
            end
        end
        if not self._proxy:CheckBuffByKind(self._uuid, 8005906) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8005906, 1, 0, 0)
            if mask < 4 then
                mask = mask + 4
            end
        end
        self:SetSequenceInt(context, OD_BREAK_LOCKS_KEY, mask)
    end
    if contextId then
        self:SetTaskStatus(contextId, Succeeded)
    end
end

---白龙同款恢复起手解锁；只释放Break自己添加的锁，孵化仍保留禁止破韧。
---@return nil
function XChar8053:ReleaseBreakGameplayLocks()
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local mask = context.Blackboard:GetInt(OD_BREAK_LOCKS_KEY)
    self:SetSequenceInt(context, OD_BREAK_LOCKS_KEY, 0)
    if mask % 2 == 1 and not self:HasHatchRequest() then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1, 0, 0)
    end
    if mask % 4 >= 2 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000470, 1, 0, 0)
    end
    if mask >= 4 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005907, 1, 0, 0)
    end
end

---FC/Break跳过8053038时补其清场效果，不强制播放动作或改变玩家FC镜头目标。
---@return nil
function XChar8053:InterruptLianyuFlow()
    if not self._lianyuFlowActive then
        return
    end
    local started = self._lianyuStartTime > 0
    self:SetSyncValue("_lianyuEpoch", self._lianyuEpoch + 1)
    self:SetSyncValue("_lianyuTimelineKill", true)
    self:SetSyncValue("_lianyuFlowActive", false)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, LIANYU_REQUEST_BUFF_ID, 0)
    for i = 1, #self._summonedTentacleUUIDs do
        local uuid = self._summonedTentacleUUIDs[i]
        if self:NpcAlive(uuid) then
            self._proxy:AbortAction(uuid, true)
        end
    end
    if started or self._sideTentaclesHidden then
        self:RevealSideTentacles(nil)
    end
    if started then
        local proxy = self._proxy
        local uuid = self._uuid
        if proxy:CheckBuffByKind(uuid, 8053005) then
            proxy:ApplyMagic(uuid, uuid, 8053006, 1, 0, 0)
        end
        if proxy:CheckBuffByKind(uuid, 8053049) then
            proxy:ApplyMagic(uuid, uuid, 8053050, 1, 0, 0)
        end
        if proxy:CheckBuffByKind(uuid, 8053023) then
            proxy:ApplyMagic(uuid, uuid, 8053024, 1, 0, 0)
        end
        if proxy:CheckBuffByKind(uuid, 8053033) then
            proxy:ApplyMagic(uuid, uuid, 8053094, 1, 0, 0)
        end
        if not self:HasHatchRequest() and proxy:CheckBuffByKind(uuid, 1000467) then
            local context = self:GetSequenceContext()
            if context and self:IsOdBreakExclusive() then
                -- 炼狱已经持锁时，Break初始化不会重复添加；把所有权交给Break的恢复动作。
                local mask = context.Blackboard:GetInt(OD_BREAK_LOCKS_KEY)
                if mask % 2 == 0 then
                    self:SetSequenceInt(context, OD_BREAK_LOCKS_KEY, mask + 1)
                end
            else
                -- 接管瞬间没有树上下文时先释放炼狱锁，让Break初始化按自身规则接手。
                proxy:ApplyMagic(uuid, uuid, 1000468, 1, 0, 0)
            end
        end
    end
    self:RefreshMechanismParalysisImmunity()
end

---高优先级Break/FC中断机制时作废旧计时器与黑球链，成对释放本脚本持有的机制锁。
---不改锁1血/孵化记录，也不杀死仍由玩家处理的六触手；停止其旧攻击并交回普通战斗。
---@return nil
function XChar8053:CleanupReactionMechanisms()
    self._blackBallTakeoverPending = false
    if self._laserFlowActive then
        self:CloseBlackBallQteWindow()
    end
    self:SetSyncValue("_mechanismParalysisImmune", false)
    self:EndBrokenTimeline()
    self:SetSyncValue("_laserCallbackEpoch", self._laserCallbackEpoch + 1)
    self:SetSyncValue("_lightSwordSpawnDeadline", 0)
    self._controlledAction = false
    self._leftTentacleDelay = false
    self:SetSyncValue("_lightSwordReactionActive", false)
    self:SetSyncValue("_lightSwordBlackBallPending", false)
    -- 待启动请求也必须清掉；不能只在_laserFlowActive=true时清理，否则Break后会重选激光。
    self:ClearBlackBallLinks(true)
    self:SetSyncValue("_blackBallFlowActive", false)
    self:SetSyncValue("_blackBallInterruptPending", false)
    self:SetSyncValue("_blackBallDeadline", 0)
    self:SetSyncValue("_blackBallEmitted", false)
    self:SetSyncValue("_blackBallCompleted", false)
    self:SetSyncValue("_blackBallActionTargetUUID", 0)
    if self:ActorExists(self._lightSwordUUID) then
        self:ClearLightSwordTargetMarks(self._lightSwordUUID)
    end
    if self:ActorExists(self._blackBallFinalTargetUUID) then
        self:ClearLightSwordTargetMarks(self._blackBallFinalTargetUUID)
    end
    self:SetSyncValue("_blackBallFinalTargetUUID", 0)
    for _, buffKind in ipairs(BLACK_BALL_INTERRUPT_BUFF_KINDS) do
        self._proxy:RemoveBuffByKindAndCount(self._uuid, buffKind, 0)
    end
    for _, missileId in ipairs(BLACK_BALL_INTERRUPT_MISSILE_IDS) do
        self._proxy:RemoveCurrentNpcMissileByTemplateId(missileId)
    end
    self._proxy:HideMechanismBar(5)
    if self._laserFlowActive then
        self:SetSyncValue("_laserFlowActive", false)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1, 0, 0)
        if not self._hatchRequested and not self._hatchFlowStarted then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1, 0, 0)
        end
    end
    if self._lianyuFlowActive then
        self:InterruptLianyuFlow()
    else
        self:RefreshMechanismParalysisImmunity()
    end
end

---Buff移除和原生瘫痪退出并非同一步；保留等待到Flag及FSM都已释放，避免收尾技能抢占动画。
---@return boolean
function XChar8053:IsFcParalysisPending()
    if self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return true
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    return npc ~= nil and (npc:CheckFlag(Paralysis) or npc.FSMComponent:IsNpcParalyzed())
end

---1200028真实存在时交给原生瘫痪组件；不重加Buff、不启动第二份FC倒计时。
---@param contextId number
---@return nil
function XChar8053:BeginFcParalysisWait(contextId)
    if not self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) or self:IsOdBreakExclusive() then
        -- Break与FC重叠时保留当前动作，不Abort、不重新进入原生瘫痪。
        self:PollFcParalysisWait(contextId)
        return
    end
    self:CleanupReactionMechanisms()
    local npc = self._proxy.Level:GetActor(self._uuid)
    local hasAction = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction and npc and not npc.IsInThrow and not self._proxy:IsNpcDead(self._uuid) then
        if npc.FSMComponent:IsNpcParalyzed() then
            npc.SkillActionComponent:Abort(true, false)
        else
            self._proxy:AbortAction(self._uuid, true)
        end
        if npc.FSMComponent:IsNpcParalyzed() then
            npc.ParalysisComponent:OnParalyzedEnter()
        end
    end
    self:PollFcParalysisWait(contextId)
end

---等待Buff实际移除，返回路径由状态树按仍在Break、恢复中或普通战斗选择。
---@param contextId number
---@return nil
function XChar8053:PollFcParalysisWait(contextId)
    local context = self:GetSequenceContext()
    if not context or self:IsFcParalysisPending() then
        self:SetTaskStatus(contextId, Running)
        return
    end
    -- FC节点已经接管，但Buff可能在Enter前就消失；同样收掉没来得及执行的炼狱退出。
    self:InterruptLianyuFlow()
    -- FC期间玩家/仇恨同步可能先后到达；立即补缺失项，并在下一帧再补查一次。
    self:TryAddInitialThreatToPlayers()
    self:ScheduleThreatRefresh()
    self:SetSequenceInt(context, FC_PARALYSIS_ACTIVE_KEY, 0)
    self:SetSequenceInt(context, BREAK_FC_HOLD_KEY, 0)
    if not self:IsOdBreakExclusive() then
        self:TryReleaseHatchRequest()
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---进入 OD Break 时施加 Boss 自身标记以及所有玩家的时停、碎屏、镜头效果。
---8053089保留原解除标记；机制清理也会主动移除8053088，使Break恢复可瘫痪。
---本函数不播放 8053034；动作由状态树下一叶负责，保证调试视图能够看到完整流转。
---@param contextId number|nil
---@return nil
function XChar8053:ApplyBreakStartEffects(contextId)
    self:ApplyOdBreakFeedback()
    self:CleanupReactionMechanisms()
    self:SetSyncValue("_deferredReaction", 0)
    self:SetSyncValue("_breakFlowActive", true)
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, FIRST_OD_MECHANISM_ENDED_KEY, true)
        self:SetSequenceInt(context, OD_BREAK_ACTIVE_KEY, 1)
        self:SetSequenceInt(context, FC_PARALYSIS_ACTIVE_KEY, 0)
        if self:IsFcParalysisPending() then
            self:SetSequenceInt(context, BREAK_FC_HOLD_KEY, 1)
        end
    end
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8053035, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8053036, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053037, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053051, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053089, 1, 0, 0)
    self:TryReleaseHatchRequest()
    if contextId then
        self:SetTaskStatus(contextId, Succeeded)
    end
end

---循环叶唯一的恢复入口：FC尚在播放时继续保持；1血孵化放行后，不再额外等原生Break计时。
---@param contextId number
function XChar8053:PollBreakRecovery(contextId)
    local context = self:GetSequenceContext()
    if not context then
        self:SetTaskStatus(contextId, Running)
        return
    end
    if self:IsFcParalysisPending() or self._proxy.Level:IsPerformScaleActive() then
        self:SetSequenceInt(context, BREAK_FC_HOLD_KEY, 1)
        self:SetSequenceBool(context, "BreakRecoveryReady", false)
    else
        local hatchReady = self._hatchRequested == true and self._proxy:CheckBuffByKind(self._uuid, 8053044)
        self:SetSequenceBool(context, "BreakRecoveryReady", self:GetOverDriveStateValue() == Accumulate or hatchReady)
    end
    self:SetTaskStatus(contextId, Running)
end

---旧Break保持任务兼容入口；当前恢复门闩由8053035循环叶上的PollBreakRecovery负责。
---@param contextId number
---@return nil
function XChar8053:HoldBreakState(contextId)
    self:SetTaskStatus(contextId, Running)
end

---8053036完整结束或恢复期间被真实破韧接管时，清理原Break阶段。
---正常结束由状态树解除流程锁；1血放行时由此处解除流程锁并直接交接孵化。
---@param contextId number
---@param interruptedForBroken boolean|nil 恢复动作被真实破韧接管时立即完成原Break收尾。
---@return nil
function XChar8053:FinishBreak(contextId, interruptedForBroken)
    local context = self:GetSequenceContext()
    local hatchReady = context ~= nil and self._hatchRequested == true and self._proxy:CheckBuffByKind(self._uuid, 8053044)
    -- 原生动作任务可能在IsDone时已成功，但8053036尚未OnExit；此时不得清流程锁。
    if not interruptedForBroken and (self:IsFcParalysisPending() or self._proxy.Level:IsPerformScaleActive() or self._proxy:CheckNpcCurrentAction(self._uuid, 8053036)
        or self:GetOverDriveStateValue() == Break and not hatchReady) then
        self:SetTaskStatus(contextId, Running)
        return
    end
    -- 完好的一侧照常播放恢复动作；已破坏的一侧整场保留断肢状态，不恢复部位血量。
    self:FindSideTentacles()
    if self:NpcAlive(self._sideTentacleLeftUUID) and not self:IsSideTentaclePartBroken(LEFT_SIDE_TENTACLE_PART) then
        self._proxy:CastAction(self._sideTentacleLeftUUID, 8054017)
    end
    if self:NpcAlive(self._sideTentacleRightUUID) and not self:IsSideTentaclePartBroken(RIGHT_SIDE_TENTACLE_PART) then
        self._proxy:CastAction(self._sideTentacleRightUUID, 8055005)
    end
    -- 一轮 OD→Break 已完整结束，此时才允许下一次真正的 OD 满事件重新建立 OD 激活标记。
    -- 不能在 OD 或 Break 中途清除，否则同一轮残留的 NpcOverDriveFull 会再次触发 8053023。
    self:SetSyncValue("_odActivated", false)
    self:SetSyncValue("_breakFlowActive", false)
    if context then
        -- Break接管前若还停在机制序号4-9，取消这段续播；不改常态技能序号。
        local step = context.Blackboard:GetInt("ODSkillStep")
        if step >= 4 and step < 10 then
            self:SetSequenceInt(context, "ODSkillStep", 10)
        end
        -- 在引擎仍是Break时也不能把Active写成0，否则根节点会把本轮当成还没播起手。
        self:SetSequenceInt(context, OD_BREAK_ACTIVE_KEY, hatchReady and OD_BREAK_HATCH_HANDOFF or 0)
        if hatchReady then
            self:SetSequenceBool(context, "ODBreakFlowLocked", false)
            self:SetSequenceBool(context, "ReactiveFlowLocked", false)
        end
        self:SetSequenceInt(context, OD_BREAK_EFFECTS_KEY, 0)
    end
    -- 兜住旧动作FinalMagic在Break入口清理后才生效的阶段标记，不让常态重选OD分支。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8053035, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8053036, 0)
    -- 8053038通常在恢复动作起手时移除此标记；漏发或晚到时不能继续挡住炼狱入口。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8053037, 0)
    self:UpdateHpStage()
    self:SetTaskStatus(contextId, Succeeded)
end

---Broken 流程进入时施加原脚本使用的 1000494。
---本叶沿用Lua时间线：立即8053040、2.05秒8053041、4秒8053042，5秒统一收尾。
---@param contextId number
---@return nil
function XChar8053:BeginBrokenFlow(contextId)
    self:SetSyncValue("_deferredReaction", 0)
    self:SetSyncValue("_brokenFlowActive", true)
    if not self._proxy:CheckBuffByKind(self._uuid, 1000494) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000494, 1, 0, 0)
    end
    self:SetSyncValue("_brokenDeadline", self._proxy:GetFightTime() + 5)
    self:SetSyncValue("_brokenRecoveryApplied", false)
    local deadline = self._brokenDeadline
    if self:NpcAlive(self._uuid) then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastSkillActionNotCheck(self._uuid, 8053040, 0, 0)
        self._proxy:AddTimerTask(2.05, function()
            if self._brokenFlowActive and self._brokenDeadline == deadline then
                self._proxy:CastSkillActionNotCheck(self._uuid, 8053041, 0, 0)
            end
        end)
        self._proxy:AddTimerTask(4, function()
            if self._brokenFlowActive and self._brokenDeadline == deadline then
                self._proxy:CastSkillActionNotCheck(self._uuid, 8053042, 0, 0)
            end
        end)
    end
    self._proxy:AddTimerTask(5, function()
        if self._brokenFlowActive and self._brokenDeadline == deadline and not self._brokenRecoveryApplied then
            self:SetSyncValue("_brokenRecoveryApplied", true)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8053068, 1, 0, 0)
        end
    end)
    self:SetTaskStatus(contextId, Running)
end

---等待 Broken 触发后原始5秒截止时间。
---@param contextId number
---@return nil
function XChar8053:PollBrokenTimeline(contextId)
    if self._proxy:GetFightTime() < self._brokenDeadline then
        self:SetTaskStatus(contextId, Running)
    else
        self:SetTaskStatus(contextId, Succeeded)
    end
end

---结束本轮破韧演出。先使旧定时器失效，再清理动作和QTE效果，避免之后覆盖OD或普通连招。
---只中断本轮8053040/8053041/8053042，不碰OD、Break或其他机制动作；不改引擎韧性数值。
---@return nil
function XChar8053:EndBrokenTimeline()
    self:SetSyncValue("_brokenDeadline", 0)
    self:SetSyncValue("_brokenFlowActive", false)
    if self._deferredReaction == 1 then
        self:SetSyncValue("_deferredReaction", 0)
    end
    if not self._brokenRecoveryApplied then
        self:SetSyncValue("_brokenRecoveryApplied", true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053068, 1, 0, 0)
    end
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8053040) or self._proxy:CheckNpcCurrentAction(self._uuid, 8053041) or self._proxy:CheckNpcCurrentAction(self._uuid, 8053042) then
        self._proxy:AbortAction(self._uuid, true)
    end
end

---Broken按原始5秒截止时间结束演出，不再额外等待引擎回满韧性或末段动作自行退出。
---引擎Broken状态仍保留供炼狱入口等机制校验，不把普通出招的恢复时间绑定到韧性恢复速度。
---@param contextId number
---@return nil
function XChar8053:FinishBroken(contextId)
    if self._proxy:GetFightTime() < self._brokenDeadline then
        self:SetTaskStatus(contextId, Running)
        return
    end
    self:EndBrokenTimeline()
    self:SetTaskStatus(contextId, Succeeded)
end

---状态树仅在Broken分支收到自身OD准备Buff时调用；不等待5秒，清理后由原生任务播放8053023。
---不清_odActivated/8053035，保留OD一次性门控；状态树负责解除反应锁并进入OD到Break流程锁。
---@param contextId number
---@return nil
function XChar8053:InterruptBrokenForOd(contextId)
    self:EndBrokenTimeline()
    self:SetTaskStatus(contextId, Succeeded)
end

---@param actorUUID number
---@param actionId number
---@return boolean
function XChar8053:CastHideAction(actorUUID, actionId)
    if not self:NpcAlive(actorUUID) then
        return false
    end
    if self._proxy:CheckNpcCurrentAction(actorUUID, actionId) then
        return true
    end
    if self._proxy:CastAction(actorUUID, actionId) then
        return true
    end

    self._proxy:AbortAction(actorUUID, true)
    if not self:NpcAlive(actorUUID) then
        return false
    end
    return self._proxy:CastSkillActionNotCheck(actorUUID, actionId, 0, 0)
end

---获取当前主控的状态树上下文；换端/暂停退出不结算技能序号。
---@return XStateTreeExecutionContext|nil
function XChar8053:GetSequenceContext()
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    local executor = npc and npc.StateTreeComponent and npc.StateTreeComponent.Executor
    if not npc or not npc.IsLocalControl or not executor or executor.IsPaused or self._proxy:IsNpcDead(self._uuid) then
        return nil
    end
    return executor.Context
end

---@param context XStateTreeExecutionContext
---@param key string
---@param value number
---@return boolean
function XChar8053:SetSequenceInt(context, key, value)
    return self:WriteSequenceBlackboard(context, key, BLACKBOARD_KIND_INT, value)
end

---@param context CS.StatusSyncFight.XStateTreeContext
---@param key string
---@param value boolean
---@return boolean
function XChar8053:SetSequenceBool(context, key, value)
    return self:WriteSequenceBlackboard(context, key, BLACKBOARD_KIND_BOOL, value)
end

---按运行树的类型槽写入，只在值变化时用全局键索引标脏，保留换端同步。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param key string
---@param kind CS.StatusSyncFight.EBlackboardKind
---@param value number|boolean
---@return boolean
function XChar8053:WriteSequenceBlackboard(context, key, kind, value)
    local tree = context.Tree
    local definition = tree and tree.Blackboard
    if not definition then
        return false
    end
    local foundKey, keyIndex = definition:TryGetIndex(key)
    if not foundKey then
        return false
    end
    local foundSlot, slot = definition:TryGetSlot(keyIndex, kind)
    if not foundSlot then
        return false
    end
    local values = kind == BLACKBOARD_KIND_INT and context.BlackboardInts or context.BlackboardBools
    if values[slot] ~= value then
        values[slot] = value
        context.DirtyBlackboardKeys:Add(keyIndex)
    end
    return true
end

---读取实际执行任务的状态，兼容原生动作与Lua激光/触手任务。
---@param context XStateTreeExecutionContext
---@param stateGuid string
---@param taskIndex number
---@return XStateTreeTaskData|nil
function XChar8053:GetSequenceTaskData(context, stateGuid, taskIndex)
    for i = context.ActivePath.Count - 1, 0, -1 do
        local stateIndex = context.ActivePath[i]
        if context.Tree.States[stateIndex].Id == stateGuid then
            local found, data = context.TaskData:TryGetValue(stateIndex * 4294967296 + taskIndex)
            return found and data or nil
        end
    end
    return nil
end

---状态树原生动作可能在实例消失时返回成功；只接受本次动作的正常退出或仍在播放的正常完成。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param stateGuid string
---@param taskIndex number
---@return number
function XChar8053:GetSequenceCompletion(context, stateGuid, taskIndex)
    if self._sequenceStateGuid ~= tonumber(stateGuid) then
        return Failed
    end
    local data = self:GetSequenceTaskData(context, stateGuid, taskIndex)
    local runtime = data and data.InstanceData
    if not runtime or not runtime.CastStarted then
        return Running
    end
    local sameCast = self._sequenceActionCastId == runtime.TrackedCastId
    if runtime.ActionInterrupted or sameCast and self._sequenceActionExit < 0 then
        return Failed
    end
    local status = data.CompletionStatus
    if status ~= CS.StatusSyncFight.EStateTreeRunStatus.Succeeded and status ~= Succeeded then
        return Running
    end
    if sameCast and self._sequenceActionExit == 1
        or self._proxy:CheckNpcCurrentAction(self._uuid, runtime.TrackedActionId) and runtime.TrackedCastId == self._proxy:GetNpcSkillActionCastId(self._uuid) then
        return Succeeded
    end
    return Failed
end

---正常完成逐段提交；战斗打断按树配置跳整招，兼容本帧已提交下一段的竞态。
---@param context XStateTreeExecutionContext
---@param combatInterrupt boolean|nil
function XChar8053:CommitSequence(context, combatInterrupt)
    local bb = context.Blackboard
    local normalProof = self._nativeNormalSequenceProof or 0
    if combatInterrupt and normalProof > 0 and bb:GetInt(SEQUENCE_KEYS[1]) == normalProof - 1 then
        -- 战斗打断只登记已起手的常态技能；下次进常态后由原生任务写序号。
        self:SetSyncValue("_nativeNormalSequenceProof", -normalProof)
    end
    local group = bb:GetInt("SequencePendingGroup")
    local key = SEQUENCE_KEYS[group]
    if not key then
        return
    end
    local current = bb:GetInt("SequencePendingCurrent")
    local nextIndex = bb:GetInt("SequencePendingNext")
    local actual = bb:GetInt(key)
    local started = bb:GetInt("SequencePendingStarted") == 1
    if combatInterrupt then
        local interruptNext = bb:GetInt("SequencePendingInterruptNext")
        if interruptNext >= 0 and (started and actual == current or actual == nextIndex) then
            self:SetSequenceInt(context, key, interruptNext)
        elseif started and actual == current then
            self:SetSequenceInt(context, key, nextIndex)
        end
    elseif started and actual == current then
        self:SetSequenceInt(context, key, nextIndex)
    end
    self:SetSequenceInt(context, "SequencePendingStarted", 0)
end

---@param launcherId number
---@param skillId number
function XChar8053:MarkSequenceActionStarted(launcherId, skillId)
    if self._sequenceStateGuid == 0 or self._sequenceStateGuid == nil then
        return
    end
    if launcherId ~= self._uuid and launcherId ~= self._sideTentacleLeftUUID and launcherId ~= self._sideTentacleRightUUID then
        return
    end
    if launcherId ~= self._uuid and not self:NpcAlive(launcherId) then
        return
    end
    if self._sequenceActionId ~= 0 and self._sequenceActionId ~= skillId then
        return
    end
    if self._sequenceActionId == 0 and (not self._controlledAction or self._controlledAction.ActionId ~= skillId) then
        return
    end
    local context = self:GetSequenceContext()
    if context then
        if self._sequenceActionId ~= 0 and launcherId == self._uuid then
            self._sequenceActionCastId = self._proxy:GetNpcSkillActionCastId(launcherId, skillId)
            self._sequenceActionExit = 0
        end
        if self._nativeNormalSequenceStep >= 0 then
            self:SetSyncValue("_nativeNormalSequenceProof", self._nativeNormalSequenceStep + 1)
        elseif context.Blackboard:GetInt("SequencePendingState") == self._sequenceStateGuid then
            self:SetSequenceInt(context, "SequencePendingStarted", 1)
        end
    end
end

---Lua只确认真实起手和战斗打断；本组序号由动作成功叶或常态重入的原生任务提交。
---@param contextId number
---@param eventName string
---@return nil
function XChar8053:HandleNativeNormalSequenceTask(contextId, eventName)
    local context = self:GetSequenceContext()
    if eventName == "SequenceNativeNormalProbe" then
        if not context then
            self:SetTaskStatus(contextId, Running)
            return
        end
        local step = context.Blackboard:GetInt(SEQUENCE_KEYS[1])
        local proof = self._nativeNormalSequenceProof or 0
        local advance = proof == -step - 1
        if not advance and proof ~= 0 and proof ~= step + 1 then
            self:SetSyncValue("_nativeNormalSequenceProof", 0)
        end
        -- 新树用黑板区分两个正常分支；旧树未导出时仍按原任务结果路由。
        if self:SetSequenceBool(context, NORMAL_SEQUENCE_KEEP_STEP_KEY, not advance) or advance then
            self:SetTaskStatus(contextId, Succeeded)
        else
            self:SetTaskStatus(contextId, Failed)
        end
        return
    end

    local beginStepText, beginStateText, actionIdText = match(eventName, "^SequenceNativeNormalBegin:(%d+):(%d+):(%d+)$")
    local replayStep, replayState, replayAction = match(eventName, "^SequenceNativeNormalReplayBegin:(%d+):(%d+):(%d+)$")
    beginStepText, beginStateText, actionIdText = beginStepText or replayStep, beginStateText or replayState, actionIdText or replayAction
    if beginStepText then
        local step = tonumber(beginStepText)
        local stateGuid = tonumber(beginStateText)
        local actionId = tonumber(actionIdText)
        -- 换端重建动态触手动作时保留原本的强制重播行为；不提交序号。
        self._sequenceReplayRequested = actionId == 0 and (replayState ~= nil or self._nativeNormalSequenceProof == step + 1) and self._sequenceStateGuid ~= stateGuid
        self._sequenceStateGuid = stateGuid
        self._sequenceActionId = actionId
        self._sequenceActionCastId = -1
        self._sequenceActionExit = 0
        self._nativeNormalSequenceStep = step
        self:SetSyncValue("_nativeNormalSequenceProof", 0)
        self:SetTaskStatus(contextId, actionId == 0 and Succeeded or Running)
        return
    else
        local stateText, taskIndexText = match(eventName, "^SequenceNativeNormalExit:(%d+):(%d+)$")
        if stateText and self._sequenceStateGuid == tonumber(stateText) then
            if context and self._sequenceActionId ~= 0 and self._nativeNormalSequenceStep >= 0 and self._nativeNormalSequenceProof >= 0 then
                local data = self:GetSequenceTaskData(context, stateText, tonumber(taskIndexText))
                if data and data.InstanceData and data.InstanceData.CastStarted then
                    self:SetSyncValue("_nativeNormalSequenceProof", self._nativeNormalSequenceStep + 1)
                end
            end
            self._sequenceStateGuid = 0
            self._sequenceActionId = 0
            self._nativeNormalSequenceStep = -1
        end
    end
    self:SetTaskStatus(contextId, Succeeded)
end

---同一个辅助状态事件承接完成/退出；退出只保留起播证据，绝不加序号。
---@param contextId number
---@param eventName string
---@return boolean
function XChar8053:HandleSequenceTask(contextId, eventName)
    if sub(eventName, 1, 8) ~= "Sequence" then
        return false
    end
    if sub(eventName, 1, 20) == "SequenceNativeNormal" then
        self:HandleNativeNormalSequenceTask(contextId, eventName)
        return true
    end
    local restoreGroup, restoreStep = match(eventName, "^SequenceRestoreCombat:(%d+):(%d+)$")
    if restoreGroup then
        self:PollCombatRestoreTarget(contextId, tonumber(restoreGroup), tonumber(restoreStep))
        return true
    end
    local context = self:GetSequenceContext()
    local verifyState, verifyTask = match(eventName, "^SequenceVerify:(%d+):(%d+)$")
    if verifyState then
        self:SetTaskStatus(contextId, context and self:GetSequenceCompletion(context, verifyState, tonumber(verifyTask)) or Running)
        return true
    end
    -- 换端恢复入口只等待；下一次Tick才放行，避开GainControl后的强制Abort收尾。
    -- 此处不触碰Pending记录或技能序号，原技能叶重入后仍按完成/战斗打断结算。
    if eventName == "SequenceRestoreWait" or eventName == "SequenceRestoreReady" then
        local status = eventName == "SequenceRestoreReady" and context and Succeeded or Running
        self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
        return true
    end
    if context then
        local group, state, current, nextValue, action, interruptNext = match(eventName, "^SequenceBegin:(%d+):(%d+):(%d+):([%dL]+):(%d+):?(%d*)$")
        local replayGroup, replayState, replayCurrent, replayNext, replayAction, replayInterruptNext = match(eventName, "^SequenceReplayBegin:(%d+):(%d+):(%d+):([%dL]+):(%d+):?(%d*)$")
        group, state, current = group or replayGroup, state or replayState, current or replayCurrent
        nextValue, action, interruptNext = nextValue or replayNext, action or replayAction, interruptNext or replayInterruptNext
        local completedState, completedIndex = match(eventName, "^SequenceComplete:(%d+):(%d+)$")
        local exitedState, exitedIndex = match(eventName, "^SequenceExit:(%d+):(%d+)$")
        if group then
            self._sequenceReplayRequested = tonumber(action) == 0 and self._sequenceStateGuid ~= tonumber(state) and (replayState ~= nil
                or (
                context.Blackboard:GetInt("SequencePendingGroup") == tonumber(group)
                and context.Blackboard:GetInt("SequencePendingCurrent") == tonumber(current)
                and context.Blackboard:GetInt(SEQUENCE_KEYS[tonumber(group)]) == tonumber(current)
                and context.Blackboard:GetInt("SequencePendingStarted") == 1))
            local nextIndex = nextValue == "L" and context.Blackboard:GetInt("OD2LoopStartIndex") or tonumber(nextValue)
            self:SetSequenceInt(context, "SequencePendingGroup", tonumber(group))
            self:SetSequenceInt(context, "SequencePendingCurrent", tonumber(current))
            self:SetSequenceInt(context, "SequencePendingNext", nextIndex)
            self:SetSequenceInt(context, "SequencePendingInterruptNext", interruptNext ~= "" and tonumber(interruptNext) or nextIndex)
            self:SetSequenceInt(context, "SequencePendingState", tonumber(state))
            self:SetSequenceInt(context, "SequencePendingStarted", 0)
            self._sequenceStateGuid = tonumber(state)
            self._sequenceActionId = tonumber(action)
            self._sequenceActionCastId = -1
            self._sequenceActionExit = 0
        elseif completedState then
            local data = self:GetSequenceTaskData(context, completedState, tonumber(completedIndex))
            local status = data and data.CompletionStatus
            local succeeded = status == CS.StatusSyncFight.EStateTreeRunStatus.Succeeded or status == Succeeded
            if self._sequenceActionId ~= 0 then
                succeeded = self:GetSequenceCompletion(context, completedState, tonumber(completedIndex)) == Succeeded
            end
            if succeeded and context.Blackboard:GetInt("SequencePendingState") == tonumber(completedState) then
                self:SetSequenceInt(context, "SequencePendingStarted", 1)
                self:CommitSequence(context)
            end
        elseif exitedState then
            local data = self:GetSequenceTaskData(context, exitedState, tonumber(exitedIndex))
            if self._sequenceActionId ~= 0 and data and data.InstanceData and data.InstanceData.CastStarted then
                self:SetSequenceInt(context, "SequencePendingStarted", 1)
            end
            self._sequenceStateGuid = 0
            self._sequenceActionId = 0
        elseif eventName == "SequenceInterrupt" then
            self:CommitSequence(context, true)
            if context.Blackboard:GetInt("SequencePendingGroup") ~= 0 then
                self:SetSequenceInt(context, "SequencePendingGroup", 0)
            end
            self._sequenceStateGuid = 0
            self._sequenceActionId = 0
            self._nativeNormalSequenceStep = -1
            self._sequenceReplayRequested = false
        end
    end
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
    return true
end

---只同步台词事件，由各客户端的90009表现脚本播放。
---@param actionId number
---@param speakerNpcId number|nil 默认使用赛丽卡的CV配置1202。
---@param speakerUUID number|nil 传入实际说话人的运行时UUID才播放3D语音。
function XChar8053:PlayActionCv(actionId, speakerNpcId, speakerUUID)
    -- 槽位协议须与对应关卡 Present 一致：8 槽、每槽 5 个整数。
    local proxy, channel = self._proxy, 8053800
    local sequence = (proxy:CheckLevelMemoryInt(channel) and proxy:GetLevelMemoryInt(channel) or 0) + 1
    local slotKey = channel + 1 + (sequence - 1) % 8 * 5
    if sequence > 8 then
        proxy:SetLevelMemoryInt(slotKey, 0) -- 先撤销旧槽位的提交标记。
    end
    proxy:SetLevelMemoryInt(slotKey + 1, speakerNpcId or 1202)
    proxy:SetLevelMemoryInt(slotKey + 2, speakerUUID or 0)
    proxy:SetLevelMemoryInt(slotKey + 3, actionId)
    proxy:SetLevelMemoryInt(slotKey + 4, math.floor(proxy:GetFightTime() * 1000))
    proxy:SetLevelMemoryInt(slotKey, sequence)
    proxy:SetLevelMemoryInt(channel, sequence)
end

return XChar8053
