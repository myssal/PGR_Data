--v86
--------------------------------------------------------------------require文件--------------------------------------------------------------------
---@type XFightBase
local Base = require("Common/XFightBase")
local XFastBlackboard = require("Tools/Blackboard/XFastBlackboard")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8056 : XFightBase
---@field _combatPhaseBuffNextPollTime number
---@field _offlineThreatNextCheckTime number
---@field _teamWipeActive boolean
---@field _teamWipePauseOwned boolean
---@field _teamWipeNextCheckTime number
---@field _offlineThreatBuffIds number[]
---@field _mechanismImmunityRebindPending boolean 换端后首次Update重建独立Lua免疫。
---@field _bb XFastBlackboard|false
---@field _sequenceActionId number
---@field _sequenceActionCastId number
---@field _sequenceActionExit number
---@field _sequenceStateGuid number
---@field _deathBehaviorStopped boolean
---@field _counterHitFeedbackActionStarted boolean
---@field _counterHitFeedbackDelivered boolean
---@field _counterHitFeedbackTargetUUID number
---@field _deadFightActiveStartTime number
---@field _deadFightFieldNextPollTime number
---@field _deadFightWallCloseDeadline number
---@field _deadFightWallCloseMissileUUID number
---@field _deadFightWaitingWrestle boolean
---@field _deadFightWrestleFailed boolean
---@field _deadFightTimeoutDeathExempt boolean
---@field _deadFightEffectMissileUUID number
---@field _deadFightForceThreatTargetUUID number
---@field _deadFightForceThreatBuffUUID number
---@field _deadFightEpoch number
---@field _deadFightFailureLaserTeleportPending boolean
---@field _deadFightFailureLaserTeleportDeadline number
---@field _deadFightGaugeLocked boolean
---@field _deadFightPrisonDestroyed boolean
---@field _deadFightPrisonUUID number
---@field _deadFightRetiringPrisonUUID number
---@field _deadFightRetiringPrisonDeadline number
---@field _deadFightSelectReady boolean
---@field _deadFightTargetActionStartTime number
---@field _deadFightTargetCvShown boolean
---@field _deadFightTargetDeathFallbackTriggered boolean
---@field _deadFightTargetDeathPenaltyPending boolean
---@field _deadFightTargetUUID number
---@field _deadFightTaskDeadline number
---@field _deadFightTentacle1UUID number
---@field _deadFightTentacle2UUID number
---@field _deadFightWallClosed boolean
---@field _deadFightWallMissileUUID number
---@field _deadFightWarningCvShown boolean
---@field _initialThreatTargets table
---@field _laserGaugeLocked boolean
---@field _openingBirthDeadline number
---@field _openingBirthFinished boolean
---@field _openingCannotSearchApplied boolean
---@field _threatRefreshPending boolean
---@field _wrestle2Active boolean
---@field _nonTParryActive boolean
---@field _nonTParryFlowState number
---@field _nonTParrySuccessCount number
---@field _nonTParrySuccessMask number
---@field _wrestle2CounterDeadline number
---@field _wrestle2DeferredGaugeUnlock boolean
---@field _wrestle2Epoch number
---@field _wrestle2OwnedLocks number
---@field _wrestle2ResultSettled boolean
---@field _wrestle2RewardTime number 角力奖励同步标记，防止重复扣OD或广播多人弹刀追加QTE。
---@field _wrestle2ReturnOD2Pending boolean
---@field _wrestle2ReturnNextPollTime number
---@field _wrestle2NativeExitDeadline number
---@field _wrestle2RestorePending boolean 接管后等待原生角力快照确认。
---@field _wrestle2StateTreeWaiting boolean
---@field _wrestle2TargetCollisionOwned boolean
---@field _wrestle2TargetHealthOwned boolean
---@field _wrestle2TargetUUID number
---@field _wrestle2TreePauseOwned boolean
---@field _wrestleCamSet string|false
---@field _wrestleCamTarget number|false
---@field _wrestleCamDelayToken number 僵持镜头延迟任务代际，清理后旧回调失效。
---@field _wrestleCamDelayTarget number|false 正在等待切换僵持镜头的T位。
---@field _wrestleShakeLooping boolean
---@field _wrestleShakeTarget number|false
---@field _wrestleShakeMagic number|false 当前持续震屏Magic，区分僵持与惩罚。
local XChar8056 = XDlcScriptManager.RegCharScript(8056, "XChar8056", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local EnterPerform = EWrestle2Stage.EnterPerform
local EnterDash = EWrestle2Stage.EnterDash
local Clash = EWrestle2Stage.Clash
local Punish = EWrestle2Stage.Punish
local EndPerform = EWrestle2Stage.EndPerform
local Npc = XVarDomain.Npc
local Warning = XLog.Warning
local Wrestle2Start = EWorldEvent.Wrestle2Start
local Wrestle2StageChanged = EWorldEvent.Wrestle2StageChanged
local Wrestle2Result = EWorldEvent.Wrestle2Result
local Wrestle2End = EWorldEvent.Wrestle2End
local NpcCounterSuccessBroadcast = EWorldEvent.NpcCounterSuccessBroadcast
local Wrestle2NonTParryStart = EWorldEvent.Wrestle2NonTParryStart
local Wrestle2NonTParryCountChanged = EWorldEvent.Wrestle2NonTParryCountChanged
local Wrestle2NonTParryEnd = EWorldEvent.Wrestle2NonTParryEnd
local NpcAddBuff = EWorldEvent.NpcAddBuff
local Paralysis = CS.StatusSyncFight.ENpcFlag.Paralysis
local NpcCounterSuccess = EWorldEvent.NpcCounterSuccess
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcDamage = EWorldEvent.NpcDamage
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcDying = EWorldEvent.NpcDying
local NpcGoingDie = EWorldEvent.NpcGoingDie
local NpcDie = EWorldEvent.NpcDie
local NpcWaitRescue = EWorldEvent.NpcWaitRescue
local NpcWaitRevive = EWorldEvent.NpcWaitRevive
local NpcRevive = EWorldEvent.NpcRevive
local NpcLoadComplete = EWorldEvent.NpcLoadComplete
local NpcOverDriveFull = EWorldEvent.NpcOverDriveFull
local NpcEnterOverDrive = EWorldEvent.NpcEnterOverDrive
local NpcODBreakBefore = EWorldEvent.NpcODBreakBefore
local NpcODBreakAfter = EWorldEvent.NpcODBreakAfter
local NpcODExitBreakAfter = EWorldEvent.NpcODExitBreakAfter
local NpcBrokenAfter = EWorldEvent.NpcBrokenAfter
local NpcBeforeTriggerCounter = EWorldEvent.NpcBeforeTriggerCounter
local NpcAfterTriggerCounter = EWorldEvent.NpcAfterTriggerCounter
local StateTreeTask = EWorldEvent.StateTreeTask
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local RelinkSetAIActivate = EFightLuaEvent.RelinkSetAIActivate
local XWrestle2StartEventArgs = CS.StatusSyncFight.XWrestle2StartEventArgs
local ByTarget = CS.StatusSyncFight.EWorldEventScope.ByTarget
local Running = EStateTreeRunStatus.Running
local Succeeded = EStateTreeRunStatus.Succeeded
local XWrestle2EndEventArgs = CS.StatusSyncFight.XWrestle2EndEventArgs
local Fail = CS.StatusSyncFight.EWrestle2Result.Fail
local WRESTLE2_T_ROLE_OFFLINE = EWrestle2AbortReason.TRoleOffline
local WRESTLE2_BOSS_CONTROLLER_CHANGED = EWrestle2AbortReason.BossControllerChanged
local floor = math.floor
local Success = EWrestle2Result.Success
local Debug = XLog.Debug
local format = string.format
local Break = ENpcOverDriveState.Break
local Accumulate = ENpcOverDriveState.Accumulate
local ToInt32 = CS.System.Convert.ToInt32
local OverDrive = ENpcOverDriveState.OverDrive
local Camp1 = ENpcCampType.Camp1
local Failed = EStateTreeRunStatus.Failed
local Camp2 = ENpcCampType.Camp2
local max = math.max
local min = math.min
local tostring = tostring
local pairs = pairs
local type = type
local sub = string.sub
local match = string.match
local ipairs = ipairs
local tonumber = tonumber
local IsDebug = XMain.IsDebug
local rad = math.rad
local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local OFFLINE_THREAT_CHECK_INTERVAL = 0.25
local TEAM_WIPE_CHECK_INTERVAL = 0.25
local OFFLINE_FORCE_THREAT_END_TYPE = CS.StatusSyncFight.EBuffEndType.RemoveByForceThreat
-- Magic表的MockingTarget：施放者是强仇目标，Buff挂在本体上。
local FORCE_THREAT_TAUNT_MAGICS = {
    [10525700] = true,
    [105283600] = true,
    [1054051800] = true,
    [805205500] = true,
}
local COUNTER_WARNING_MAGIC_ID = 1000507
local HIGH_DMG_SKILL_WARNING_MAGIC_ID = 1000508
-- 绽放刀阵及钢铁→月环连招；整组只在8056022首段通知，后续循环和释放段不重复挂标记。
local HIGH_DMG_SKILL_WARNING_ACTIONS = {
    [8056007] = true,
    [8056022] = true,
}
-- 已核对实际子弹的弹刀标签；8056001为旧版单动作多人弹刀。
local COUNTER_WARNING_ACTIONS = {
    [8056001] = true,
    [8056012] = true,
    [8056013] = true,
    [8056015] = true,
    [8056017] = true,
}
local SEQUENCE_KEYS = { "NormalSkillIndex", "OD1SkillIndex", "OD2SkillIndex", "ODSecondSkillIndex", "ODThirdSkillIndex", "PenaltySkillIndex" }
-- 与8056状态树中的四处8056022–8056027对应：首段序号、整组结束后的序号。
local STEEL_MOON_SEQUENCE_RANGES = {
    [2] = { [2] = 8 },
    [5] = { [2] = 8, [9] = 15 },
    [6] = { [1] = 7 },
}
local OPENING_BIRTH_DELAY_SECONDS = 6
local OPENING_CANNOT_SEARCH_DELAY_SECONDS = 0.1
local OPENING_CANNOT_SEARCH_MAGIC_ID = 8053023
local OPENING_COMPLETED_STATE_TREE_KEY = "OpeningCompleted"
local FIRST_NORMAL_SKILL_ACTION_ID = 8056012
local FIRST_NORMAL_SKILL_STATE_GUID = 805600110
local BGM_SWITCH_MARK_MAGIC_ID = 80562901
local DEAD_FIGHT_FORCE_THREAT_BUFF_ID = 80560082
local DEAD_FIGHT_FORCE_THREAT_MAGIC_ID = -533926392
local WRESTLE_PUNISH_BUFF_MISSILES = {
    [80560086] = 80566801,
    [80560087] = 80566802,
}
local DEAD_FIGHT_THREAT_BONUS = 99999
local MAX_THREAT_VALUE = 2147483647

local BLACKBOARD_KIND_INT = CS.StatusSyncFight.EBlackboardKind.Int
local BLACKBOARD_KIND_BOOL = CS.StatusSyncFight.EBlackboardKind.Bool
local SYNC_VAR_TYPE = XFastBlackboard.ESyncVarType
-- 普通弹刀受击沿用8112的起播确认逻辑，使用8056自身四种反馈；只发给成功弹刀者。
local COUNTER_HIT_ACTION_ID = 8056020
local NORMAL_COUNTER_REQUEST_KEY = "普通弹刀打断请求"
local OD_BREAK_REQUEST_KEY = "Break已成立"
local OD_BREAK_ACTIVE_KEY = "Break流程中"
local OD_BREAK_LOCKS_KEY = "BreakOwnedLocks"
local DEAD_FIGHT_PENALTY_READY_KEY = "DeadFightPenaltyReady"
local RAGE_LASER_PHASE = 5
local DEAD_FIGHT_FAILURE_LASER_PHASE = 7
local COMBAT_PHASE_BUFF_POLL_INTERVAL = 0.25
local FC_PARALYSIS_BUFF_ID = 1200028
local BREAK_QTE_HIT_TAGS = { EGameplayTag.Magic_RelinkDamage_HitType_Break }
local ULTRA_HIT_TAGS = { EGameplayTag.Magic_RelinkDamage_HitType_Ultra }
local MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID = 8053088
local FC_PARALYSIS_ACTIVE_KEY = "FC瘫痪等待中"
local BREAK_FC_HOLD_KEY = "Break与FC保持中"
local COUNTER_ACCEPT_RADIUS = 5
-- 共用8112已有的轻弹刀表现：优先级0镜头，不叠加顿帧或旋转镜头。
local LIGHT_COUNTER_CAMERA_MAGIC_ID = 81120024
local LIGHT_COUNTER_SHAKE_DOWN_MAGIC_ID = 81120025
local LIGHT_COUNTER_SHAKE_FORWARD_MAGIC_ID = 81120026
local LIGHT_COUNTER_SHAKE_BY_ACTION = {
    [8056017] = LIGHT_COUNTER_SHAKE_DOWN_MAGIC_ID, -- 流转末段地裂/落地。
}
-- 轻弹刀/普通格挡只给轻反馈，不申请弹刀受击；重弹刀/精准格挡使用重反馈。
local LIGHT_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Light, EGameplayTag.Missile_Parry_Counter_Block_Normal }
local HEAVY_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Heavy, EGameplayTag.Missile_Parry_Counter_Block_Precise }
local INTERRUPT_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Interrupt }
-- 仅通过MultiInteract子弹Tag识别角力，不按动作Id绑定；使用8056已有角力配置。
local WRESTLE2_CONFIG_ID = 2
local WRESTLE2_FAIL_ACTION_ID = 8056005 -- Wrestle2Config 2的BossFailActionID。
local WRESTLE2_COUNTER_CONFIRM_TIMEOUT = 1
local WRESTLE2_NATIVE_EXIT_GRACE_TIME = 1
local WRESTLE2_PLAYER_UI_SYNC_KEY = 1000550 -- 与玩家脚本的角力UI黑板键一致，不是Buff ID。
local WRESTLE2_HIDDEN_UI_TYPES = {
    EFightUiType.CommonJoystick, EFightUiType.CommonControl, EFightUiType.CommonTargetInfo,
    EFightUiType.CommonTip, EFightUiType.CommonRollNumber, EFightUiType.CommonBuff,
    EFightUiType.CommonLockTarget, EFightUiType.CommonMenu, EFightUiType.CommonEnergy,
    EFightUiType.RelinkGameplay, EFightUiType.RelinkChat, EFightUiType.RelinkRoulette,
    EFightUiType.RelinkTips, EFightUiType.RelinkMechanicInfo,
}
local WRESTLE2_HIDDEN_CONTROL_KEYS = {
    ENpcOperationKey.Attack, ENpcOperationKey.Dodge, ENpcOperationKey.Focus, ENpcOperationKey.ExSkill,
    ENpcOperationKey.Ball1, ENpcOperationKey.Ball2, ENpcOperationKey.Ball3, ENpcOperationKey.Ball4,
}
local WRESTLE2_NATIVE_T_FLOW = 1
local WRESTLE2_SUCCESS_OD_MAGIC = 8006105 -- 玩家角力成功：直接扣除BOSS 5000 OD。
local NON_T_PARRY_REQUIRED_COUNT = 2 -- 非T有效弹刀累计两次视同角力成功；原生UI初值在Start确认后按此门槛对齐。
local NON_T_PARRY_STATE_TREE_KEY = "非T弹刀链执行中"
local NON_T_PARRY_LOCK_COUNT = 3 -- 共用角力的OD、破韧、削韧保护，不锁血或添加T位镜头。
local LASER_GAUGE_LOCK_COUNT = 3 -- 激光持有OD、破韧、削韧锁。
local WRESTLE2_LOCKS = {
    { 1000465, 1000466 }, -- OD
    { 1000467, 1000468 }, -- 破韧
    { 1000469, 1000470 }, -- 削韧
    { 8005906, 8005907 }, -- 大招打断
    { 1000446, 1000447 }, -- 血量
    { 8005968, 8005969 }, -- 叠加受击
}
-- 五阶段镜头全部加给角力T位玩家，false槽位不调用。
local WRESTLE2_CAMERA_SETS = {
    Enter = {
        80560072, -- 角力进入：相机偏移。
        80560073, -- 角力进入：相机旋转。
        80560074, -- 角力进入：相机FOV。
    },
    Dash = {
        80560069, -- 角力冲刺：相机偏移。
        80560070, -- 角力冲刺：相机旋转。
        80560071, -- 角力冲刺：相机FOV。
    },
    Clash = {
        80560088, -- 角力僵持：相机偏移。
        80560089, -- 角力僵持：相机旋转。
        80560090, -- 角力僵持：相机FOV。
    },
    Punish = {
        80560091, -- 角力惩罚：相机偏移。
        80560092, -- 角力惩罚：相机旋转。
        80560093, -- 角力惩罚：相机FOV。
    },
    Exit = {
        80560075, -- 角力结束表演：相机偏移。
        80560076, -- 角力结束表演：相机旋转。
        80560077, -- 角力结束表演：相机FOV。
    },
}
local WRESTLE2_CAMERA_CLASH_DELAY = 1 -- 首次僵持保留冲刺镜头1秒，惩罚返回立即切换。
local WRESTLE2_ENTRY_CAMERA_BUFFS = { 80560065, 80560066 }
local WRESTLE2_SHAKE_ENTER_MAGIC = 80560078
-- 进入接触瞬间震屏
local WRESTLE2_SHAKE_DASH_MAGIC = 80560079
-- 冲刺瞬间震屏
local WRESTLE2_SHAKE_LOOP_MAGIC = 80560080
-- 僵持阶段持续震屏。
local WRESTLE2_SHAKE_PUNISH_MAGIC = 80560094 -- 惩罚持续震屏，与僵持震/收尾震同Kind。
local WRESTLE2_SHAKE_STOP_MAGIC = 80560081
--[[
    8056状态树配套Lua脚本

    职责划分：
    1. 状态树负责阶段选择、动作顺序以及成功/失败分流。
    2. 本脚本负责状态树不便持有的动态数据，例如召唤物UUID、导弹UUID、玩家列表和延时回调。
    3. 状态树中的XLuaTask通过StateTreeTask入口调用下方处理函数；处理函数必须使用原contextId回报状态。

    死斗主流程：
    8056030准备位移 -> 8056031 -> 8056037生成水牢 -> 8056038预警及范围选人
    -> 落地爆炸时选人并生成水墙/触手 -> 8056039 -> 15秒解锁 -> 18秒申请收墙 -> 20秒申请清场。
    角力尚未结束时保留水牢，真实End后再收墙；成功Result立即解除，延长期间失败招式击杀不追加激光惩罚。
    若范围内没有存活且在线的玩家，则状态树改走失败惩罚激光。
]]

-- 死斗机制条固定ID；显示和隐藏必须使用同一个ID。
local DEAD_FIGHT_MECHANISM_BAR_ID = 7
-- 供关卡表现脚本读取；玩家键是生效标记，结束时先清该键。
local DEAD_FIGHT_LOCK_BOSS_MEMORY_KEY = 8056981
local DEAD_FIGHT_LOCK_PLAYER_MEMORY_KEY = 8056982
local DEAD_FIGHT_LOCK_TENTACLE_1_MEMORY_KEY = 8056983
local DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_1_MEMORY_KEY = 8056984
local DEAD_FIGHT_LOCK_TENTACLE_2_MEMORY_KEY = 8056985
local DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_2_MEMORY_KEY = 8056986
-- 以动态水牢Npc（8072）为圆心的选人半径，而不是以Boss或80563806特效为圆心。
local DEAD_FIGHT_SELECT_RADIUS = 10
-- 各阶段延时均从对应Lua任务或落地爆炸建立场地时计算，单位为秒。
local DEAD_FIGHT_PREPARE_MOVE_DELAY = 1
local DEAD_FIGHT_PRISON_ACTIVATE_DELAY = 1
local DEAD_FIGHT_PRISON_PULSE_DELAY = 2
local DEAD_FIGHT_PRISON_FINISH_DELAY = 4
-- 80560032落地爆炸建立场地后的独立生命周期节点。
local DEAD_FIGHT_PRISON_DESTROY_TIME = 2
local DEAD_FIGHT_TENTACLE_BAR_DURATION = 15
local DEAD_FIGHT_WALL_CLOSE_TIME = 21
local DEAD_FIGHT_RESULT_TIME = 23
local DEAD_FIGHT_WALL_CLOSE_DURATION = DEAD_FIGHT_RESULT_TIME - DEAD_FIGHT_WALL_CLOSE_TIME
local DEAD_FIGHT_END_EXPLOSION_LEAD_TIME = 0.5
local DEAD_FIGHT_END_EXPLOSION_LAUNCH_ID = 80530118
local DEAD_FIGHT_END_EXPLOSION_MISSILE_ID = 80720002
local PLAYER_ULT_JAIL_BUFF_ID = 8072011 -- 水牢免疫，Magic ID与Buff Kind相同。
local PLAYER_JAIL_IMMUNE_ACTION_ID = 1055035 -- 此动作没有个人大招起止帧，单独监听动作事件。
-- 玩家倒地不一定派发最终NpcDie事件，因此水牢期间同时按该间隔主动检查目标死亡状态。
local DEAD_FIGHT_TARGET_DEATH_POLL_INTERVAL = 0.1
-- 8056出生后给每个玩家添加一次随机初始仇恨；玩家晚生成时持续低频补查。
local INITIAL_THREAT_MIN = 10
local INITIAL_THREAT_MAX = 15
local INITIAL_THREAT_TARGET_CAPACITY = 8
-- Boss完成8056030准备动作后的死斗中央落点与朝向。
local DEAD_FIGHT_CENTER_POS = { x = 38.27, y = 9.86, z = 42.97 }
local DEAD_FIGHT_CENTER_ROTATION = { x = 0, y = 90, z = 0 }
-- 中央水牢Npc（NpcId 8072）的生成位置与朝向；选人距离以它为圆心计算。
local DEAD_FIGHT_PRISON_POS = { x = 40.87, y = 9.86, z = 43.03 }
local DEAD_FIGHT_PRISON_ROTATION = { x = 0, y = 180, z = 0 }
-- 未被水牢选中的玩家传送落点；最近两人分别使用两处，其余玩家交替使用。
-- 这两个坐标是玩家位置，不是触手生成位置。
local DEAD_FIGHT_OUTSIDE_POSITIONS = {
    { x = 40.7, y = 9.86, z = 26.89 },
    { x = 41.02, y = 9.86, z = 59.21 },
}
-- 两只场外触手Npc（NpcId 8071）的实际生成位置。
local DEAD_FIGHT_TENTACLE_POSITIONS = {
    { x = 41.65, y = 8.86, z = 22.88 },
    { x = 41.17, y = 8.6, z = 63.79 },
}
-- 两只触手分别面向场地内侧。
local DEAD_FIGHT_TENTACLE_ROTATIONS = {
    { x = 0, y = 0, z = 0 },
    { x = 0, y = 180, z = 0 },
}
-- 死斗失败激光和OD3后狂暴激光共用的Boss定位点。
local DEAD_FIGHT_FAILURE_LASER_POS = { x = 24.46, y = 9.77, z = 43 }
local DEAD_FIGHT_FAILURE_LASER_ROTATION = { x = 0, y = 90, z = 0 }
-- 默认形态的死斗场外触手；继承脚本可覆盖为各自配套的触手NpcId。
XChar8056.DeadFightTentacleNpcId = 8071
-- 玩家数 -> 死斗场外触手生成数量。
-- 当前数值保持修改前的单人测试行为；需要改人数规则时只修改此表。
-- 生成数量最终会受 DEAD_FIGHT_TENTACLE_POSITIONS 可用坐标数量限制，当前最多2只。
-- 如需恢复原正式规则，可改为：[1]=0、[2]=1、[3]=2、[4]=2。
XChar8056.DeadFightTentacleCountByPlayerCount = {
    [1] = 0,
    [2] = 1,
    [3] = 2,
    [4] = 2,
}
-- 8056 的机制运行态全部使用 NPC 域同步黑板保存。
-- 动态对象 UUID、绝对截止时间和防重入标记都必须在控制权切换后恢复，
-- 否则接管端会把正在进行的死斗误判为尚未开始，或重复生成/清理机制对象。
XChar8056.SyncValueConfig = {
    -- 从出生初始化时计6秒；同步绝对截止时间，换端不重新计时。
    _openingBirthDeadline = { 8056960, SYNC_VAR_TYPE.Float, 0 },
    -- 从出生待机覆盖诞生三段；正常结束才置true，换端中断保留免疫。
    _openingBirthFinished = { 8056964, SYNC_VAR_TYPE.Boolean, false },
    -- 出生后0.1秒只添加一次无法被锁定标记；换端不能重新计时或重复添加。
    _openingCannotSearchApplied = { 8056965, SYNC_VAR_TYPE.Boolean, false },
    _deadFightEpoch = { 8056902, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightPrisonUUID = { 8056903, SYNC_VAR_TYPE.Integer, 0 },
    -- 失败退场会先摘除主UUID但实体仍存活4秒，免疫必须跟随其真正消失。
    _deadFightRetiringPrisonUUID = { 8056961, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightRetiringPrisonDeadline = { 8056962, SYNC_VAR_TYPE.Float, 0 },
    _deadFightTargetUUID = { 8056904, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightForceThreatTargetUUID = { 8056966, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightForceThreatBuffUUID = { 8056967, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightEffectMissileUUID = { 8056905, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightWallMissileUUID = { 8056906, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightTentacle1UUID = { 8056907, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightTentacle2UUID = { 8056908, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightSelectReady = { 8056909, SYNC_VAR_TYPE.Boolean, false },
    _deadFightActiveStartTime = { 8056910, SYNC_VAR_TYPE.Float, 0 },
    -- 原开始时间不变；收墙截止时间和等待/击杀豁免必须随换端恢复。
    _deadFightWallCloseDeadline = { 8056968, SYNC_VAR_TYPE.Float, 0 },
    _deadFightWaitingWrestle = { 8056969, SYNC_VAR_TYPE.Boolean, false },
    _deadFightWrestleFailed = { 8056970, SYNC_VAR_TYPE.Boolean, false },
    _deadFightTimeoutDeathExempt = { 8056971, SYNC_VAR_TYPE.Boolean, false },
    _deadFightWallCloseMissileUUID = { 8056972, SYNC_VAR_TYPE.Integer, 0 },
    _deadFightTargetActionStartTime = { 8056911, SYNC_VAR_TYPE.Float, 0 },
    _deadFightPrisonDestroyed = { 8056912, SYNC_VAR_TYPE.Boolean, false },
    _deadFightWallClosed = { 8056914, SYNC_VAR_TYPE.Boolean, false },
    _deadFightTargetDeathFallbackTriggered = { 8056915, SYNC_VAR_TYPE.Boolean, false },
    -- 玩家死亡只排队，当前动作结束后才发送80560021；换端保留未执行请求。
    _deadFightTargetDeathPenaltyPending = { 8056963, SYNC_VAR_TYPE.Boolean, false },
    _deadFightFailureLaserTeleportPending = { 8056916, SYNC_VAR_TYPE.Boolean, false },
    _deadFightFailureLaserTeleportDeadline = { 8056973, SYNC_VAR_TYPE.Float, 0 },
    _deadFightTaskDeadline = { 8056917, SYNC_VAR_TYPE.Float, 0 },
    _laserGaugeLocked = { 8056928, SYNC_VAR_TYPE.Boolean, false },
    _deadFightWarningCvShown = { 8056929, SYNC_VAR_TYPE.Boolean, false },
    _deadFightTargetCvShown = { 8056930, SYNC_VAR_TYPE.Boolean, false },
    _steelWarningMissileUUID = { 8056974, SYNC_VAR_TYPE.Integer, 0 },
    _moonWarningMissileUUID = { 8056975, SYNC_VAR_TYPE.Integer, 0 },
    _wrestle2Active = { 8056931, SYNC_VAR_TYPE.Boolean, false },
    _wrestle2TargetUUID = { 8056932, SYNC_VAR_TYPE.Integer, 0 },
    _wrestle2OwnedLocks = { 8056933, SYNC_VAR_TYPE.Integer, 0 },
    _wrestle2TargetHealthOwned = { 8056934, SYNC_VAR_TYPE.Boolean, false },
    _wrestle2TargetCollisionOwned = { 8056935, SYNC_VAR_TYPE.Boolean, false },
    _wrestle2TreePauseOwned = { 8056936, SYNC_VAR_TYPE.Boolean, false },
    _wrestle2CounterDeadline = { 8056937, SYNC_VAR_TYPE.Float, 0 },
    _wrestle2Epoch = { 8056938, SYNC_VAR_TYPE.Integer, 0 },
    _wrestle2DeferredGaugeUnlock = { 8056939, SYNC_VAR_TYPE.Boolean, false },
    _deadFightGaugeLocked = { 8056940, SYNC_VAR_TYPE.Boolean, false },
    _wrestle2ReturnOD2Pending = { 8056941, SYNC_VAR_TYPE.Boolean, false },
    _wrestle2ResultSettled = { 8056942, SYNC_VAR_TYPE.Boolean, false },
    _wrestle2RewardTime = { 8056943, SYNC_VAR_TYPE.Float, 0 }, -- 0未结算，非0已扣OD或取消；保留旧同步键兼容换端快照。
    _nonTParryActive = { 8056944, SYNC_VAR_TYPE.Boolean, false },
    _nonTParrySuccessCount = { 8056945, SYNC_VAR_TYPE.Integer, 0 },
    _nonTParrySuccessMask = { 8056947, SYNC_VAR_TYPE.Integer, 0 },
    _nonTParryFlowState = { 8056948, SYNC_VAR_TYPE.Integer, 0 }, -- 0未申请，1等待确认，2非T流程中，3等待结束后的流程切换。
}
-- 记录已添加过初始仇恨的玩家UUID，避免Update重复叠加，也避免控制权切换后重复添加。
for i = 1, INITIAL_THREAT_TARGET_CAPACITY do
    XChar8056.SyncValueConfig["_initialThreatTargetUUID" .. i] = {
        8056919 + i,
        SYNC_VAR_TYPE.Integer,
        0,
    }
end
-- 状态树XLuaTask的EventName到Lua处理函数映射。
-- JSON中的EnterTask/TickTask名称必须与此处键名完全一致，否则统一入口会回报Failed。

local ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_1 = { EGameplayTag.Missile_Parry_Trigger_MultiInteract }
local ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_2 = {
    EGameplayTag.Missile_Parry_Counter_Heavy,
    EGameplayTag.Missile_Parry_Counter_Block_Precise,
    EGameplayTag.Missile_Parry_Counter_Block_Normal,
}
local ON_NPC_SKILL_ACTION_KEYFRAME_SEND_EVENT_VALUES_3 = { 1, 3, 5, 7 }
local ON_NPC_SKILL_ACTION_KEYFRAME_SEND_EVENT_VALUES_4 = { x = 36, y = 9.86, z = 43 }

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
---@type table<string, function>
local STATE_TREE_TASK_HANDLERS
---@type fun(stage: number): string|nil
local WrestleCameraSetFromStage

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---镜像端也需要接收本端玩家重连和主控切换后的角力清理事件。
---@param proxy XDlcCSharpFuncs
---@return nil
function XChar8056:Ctor(proxy)
    self._wrestleCamDelayToken = 0
    self._wrestleCamDelayTarget = false
    self._wrestleShakeMagic = false
    Base.Ctor(self, proxy)
    proxy:RegisterEvent(NpcCastActionBefore)
    if XMain.IsClient then
        proxy:RegisterEvent(EWorldEvent.EnterLevel)
        proxy:RegisterEvent(NpcLoadComplete)
        proxy:RegisterEvent(EWorldEvent.MasterControllerChanged)
        proxy:RegisterEvent(Wrestle2End)
    end
end

---初始化脚本持有的动态机制对象和Lua任务计时状态。
---这些UUID由运行时GenerateNpc/LaunchMissile返回，不能写入状态树静态配置。
---@param isGainControl boolean
---@return nil
function XChar8056:ScriptInit(isGainControl)
    if self._breakMirrorRearm then
        self._breakMirrorRearm()
    end
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    self._wrestleCamDelayTarget = false
    self._combatPhaseBuffNextPollTime = 0
    self._offlineThreatNextCheckTime = 0
    self._offlineThreatBuffIds = self._offlineThreatBuffIds or {}
    self._teamWipeActive = false
    self._teamWipePauseOwned = false
    self._teamWipeNextCheckTime = 0
    self._mechanismImmunityRebindPending = isGainControl
    self._deadFightFieldNextPollTime = 0
    self._wrestle2NativeExitDeadline = 0
    self._wrestle2ReturnNextPollTime = 0
    self._deathBehaviorStopped = self._deathBehaviorStopped or false
    self._sequenceActionId = 0
    self._sequenceStateGuid = 0
    self._sequenceActionCastId = -1
    self._sequenceActionExit = 0
    Base.ScriptInit(self, isGainControl)
    -- 短暂表现状态不参与机制同步；接管时可由实际动作确认起播，不猜测弹刀者。
    self._counterHitFeedbackTargetUUID = 0
    self._counterHitFeedbackActionStarted = false
    self._counterHitFeedbackDelivered = false
    if IsDebug then
        Warning("Char_8056脚本初始化，NpcUUID=" .. tostring(self._uuid) .. "，GainControl=" .. tostring(isGainControl))
    end
    self:InitSyncValues()
    self._wrestle2RestorePending = self._wrestle2Active
    if XMain.IsClient then
        self:ScheduleLocalWrestle2Cleanup()
    end
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:StopDeathBehaviors()
        return
    end
    self:TryApplyOpeningCameraProtection()
    self:RefreshMechanismParalysisImmunity()
    if isGainControl and (self._deadFightGaugeLocked or self._deadFightActiveStartTime > 0 or self._deadFightRetiringPrisonUUID > 0) then
        -- 旧端可能已按15秒规则解锁；正在运行的水牢仍然持锁。
        self:EnsureDeadFightGaugeLocks()
    end
    if isGainControl then
        -- 原生换端会强制打断旧动作；由有权修改Buff的新主控解除旧激光的锁。
        self:EndLaserGaugeLock()
    end
    if self._openingBirthDeadline <= 0 then
        self:SetSyncValue("_openingBirthDeadline", self._proxy:GetFightTime() + OPENING_BIRTH_DELAY_SECONDS)
    end
    if not self._openingCannotSearchApplied then
        -- 使用同一出生时刻恢复剩余时间；旧控制端的Timer由框架在CancelControl时清理。
        local remaining = max(0, self._openingBirthDeadline - OPENING_BIRTH_DELAY_SECONDS + OPENING_CANNOT_SEARCH_DELAY_SECONDS - self._proxy:GetFightTime())
        self._proxy:AddTimerTask(remaining, function()
            if not self._bb or self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) or self._openingCannotSearchApplied then
                return
            end
            if not self._proxy:CheckBuffByKind(self._uuid, OPENING_CANNOT_SEARCH_MAGIC_ID) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, OPENING_CANNOT_SEARCH_MAGIC_ID, 1, 0, 0)
            end
            self:SetSyncValue("_openingCannotSearchApplied", true)
        end)
    end
    self:SyncNonTParryStateTree()
    if self._nonTParryActive then
        self:EnsureNonTParryLocks()
    end
    -- 接管后由Update核对原生流程；旧快照不能单独触发角力等待叶。
    self._wrestle2StateTreeWaiting = false
    if self._wrestle2Active or self._wrestle2CounterDeadline > 0 or self._wrestle2TreePauseOwned or self._wrestle2ReturnOD2Pending then
        self._proxy:AddTimerTask(0, function()
            if not self._bb then
                return
            end
            if self._wrestle2Active then
                self:PollWrestle2NativeExit()
            elseif self._wrestle2CounterDeadline > 0 then
                self:ArmWrestle2CounterTimeout()
            else
                self:ResumeWrestle2StateTree()
            end
        end)
    end
    self:RestoreInitialThreatTargets()
    -- 出生当帧先尝试一次；晚生成玩家由 NpcLoadComplete 事件补入。
    self:TryAddInitialThreatToPlayers()

    -- 新控制端递增代次，使旧控制端尚未触发的本地Timer全部失效。
    if isGainControl then
        -- 接管会打断旧动作；先清旧预警，再让状态树按原序号重播。
        self:ClearSteelMoonWarningMissiles()
        self:SetSyncValue("_deadFightEpoch", (self._deadFightEpoch or 0) + 1)
        if self._deadFightActiveStartTime > 0 then
            -- 只让本轮场外触手走死亡流程，水牢本身继续结算。
            self:KillNpcIfExists(self._deadFightTentacle1UUID)
            self:KillNpcIfExists(self._deadFightTentacle2UUID)
        end
        -- 接管前已死亡/销毁的触手不会补发死亡事件，按同步UUID清除遗留攻击倒计时。
        self:RefreshDeadFightTentacleBar(0)
    end

    -- 接管依据同步的绝对开始时间、角力等待及收尾截止时间继续检查，不重新计时或重播收尾。
    -- 新出生实例的开始时间为0，不会执行旧场地生命周期。
    if isGainControl and self._deadFightActiveStartTime > 0 and self._deadFightTargetUUID > 0 and not self._deadFightTargetDeathFallbackTriggered then
        self:PublishDeadFightForceLock(self._deadFightTargetUUID)
        self:StartDeadFightFieldLifecycle()
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---玩家个人大招开始时，只给本次施法者加水牢Buff。
---@param gameplayActive boolean|nil
---@param isInChain boolean|nil
---@param chainRemainTime number
---@param chainNpcList userdata
---@param chainLevel number
---@param curChainStartNpcId number|nil
---@return nil
function XChar8056:OnFullChainSkillStart(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainStartNpcId)
    self:SetPlayerJailImmunity(curChainStartNpcId, true)
end

---个人大招结束时只清理该施法者，不等待整轮连携结束。
---@param gameplayActive boolean|nil
---@param isInChain boolean|nil
---@param chainRemainTime number
---@param chainNpcList userdata
---@param chainLevel number
---@param curChainEndNpcId number|nil
---@return nil
function XChar8056:OnFullChainSkillEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainEndNpcId)
    self:SetPlayerJailImmunity(curChainEndNpcId, false)
end

function XChar8056:OnEnterLevel(npcUUID, isPlayer, isMasterPlayer, levelId)
    Base.OnEnterLevel(self, npcUUID, isPlayer, isMasterPlayer, levelId)
    if XMain.IsClient and npcUUID == self._proxy:GetLocalPlayerNpcId() then
        -- 镜像Boss不执行Update/Timer，进关事件直接清理本地玩家。
        self:ClearLocalWrestle2Residue()
        self:TryApplyOpeningCameraProtection()
    end
end

function XChar8056:OnMasterControllerChanged(levelId)
    Base.OnMasterControllerChanged(self, levelId)
    if XMain.IsClient then
        self:ClearLocalWrestle2Residue()
    end
end

---MultiInteract的T位拼刀先暂停树，清除同帧普通弹刀候选，再请求角力。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag number
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
---@return nil
function XChar8056:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    if triggerNpcUUID ~= self._uuid then
        return
    end
    if self._proxy:IsNpcDead(self._uuid) or self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end
    -- MultiInteract继续使用角力/非T连续弹刀规则，普通弹刀才检查仇恨及空间范围。
    if not GameplayTag.CSMatchAnyTag(triggerTag, ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_1) then
        -- 已排队或正在受击时拒绝重复普通弹刀，不广播第二次成功，也不影响角力计数。
        if GameplayTag.CSMatchAnyTag(triggerTag, INTERRUPT_COUNTER_TAGS) and GameplayTag.CSMatchAnyTag(counterTag, HEAVY_COUNTER_TAGS) and self:IsNormalCounterPendingOrPlaying() then
            self._proxy:SetTriggerCounterContextValue(contextId, false)
            return
        end
        if not self:CanAcceptNormalCounter(counterNpcUUID) then
            self._proxy:SetTriggerCounterContextValue(contextId, false)
        end
        return
    end
    -- 水牢三段角力子弹只接受本轮选中的玩家；先拒绝场外请求，再判断正式角力或多人弹刀。
    if (self._deadFightActiveStartTime > 0 or self._deadFightTargetDeathPenaltyPending)
        and (triggerMissileTemplateId == 80566405 or triggerMissileTemplateId == 80566504 or triggerMissileTemplateId == 80560102)
        and (counterNpcUUID ~= self._deadFightTargetUUID or self._proxy:IsNpcDead(counterNpcUUID) or self._proxy:CheckNpcIsDisconnect(counterNpcUUID)) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end
    if self._wrestle2Active or self._wrestle2CounterDeadline > self._proxy:GetFightTime() then
        return
    end
    if
        not self:ActorExists(counterNpcUUID)
        or not self._proxy:CheckBuffByKind(counterNpcUUID, 1000487)
        or not GameplayTag.CSMatchAnyTag(triggerTag, ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_1)
        or not GameplayTag.CSMatchAnyTag(counterTag, ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_2)
    then
        return
    end
    self:SetSyncValue("_wrestle2Epoch", (self._wrestle2Epoch or 0) + 1)
    self:SetSyncValue("_wrestle2CounterDeadline", self._proxy:GetFightTime() + WRESTLE2_COUNTER_CONFIRM_TIMEOUT)
    self:PauseWrestle2StateTree()
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:Wrestle2Enter(self._uuid, counterNpcUUID, WRESTLE2_CONFIG_ID)
    self:ArmWrestle2CounterTimeout()
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param isResume boolean
---@return nil
function XChar8056:OnWrestle2Start(bossUUID, tRoleUUID, wrestleId, isResume)
    if bossUUID ~= self._uuid or wrestleId ~= WRESTLE2_CONFIG_ID then
        return
    end
    if self:IsOdBreakExclusive() then
        self:ResumeWrestle2StateTree()
        return
    end
    if not isResume then
        self:SetSyncValue("_deadFightWrestleFailed", false)
        self:DisableWrestle2Camera()
        self:StopWrestle2Shake()
        self:SetSyncValue("_wrestle2RewardTime", 0)
        self:SetSyncValue("_wrestle2ResultSettled", false)
    end
    self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
    self:ClearNonTParry()
    self:SetSyncValue("_wrestle2Epoch", (self._wrestle2Epoch or 0) + 1)
    self:SetSyncValue("_wrestle2CounterDeadline", 0)
    self:SetSyncValue("_wrestle2Active", true)
    self._wrestle2NativeExitDeadline = 0
    self._wrestle2RestorePending = false
    self:SetSyncValue("_wrestle2TargetUUID", tRoleUUID or 0)
    -- 较晚进入角力时必须同帧暂停已开始的收墙，不能等下一次0.1秒检查。
    self:TickDeadFightField(true)
    -- 对照8005：T位正式进入角力时置空全部机制点；快照恢复不重新打开面板。
    self._proxy:EmptyBossMechanismPoints(self._uuid, NON_T_PARRY_REQUIRED_COUNT)
    self:ApplyWrestle2Locks()
    if self:ActorExists(tRoleUUID) then
        -- 角力开始时给T位目标玩家添加80560084标记；换端恢复只补缺失标记，不重复刷新已有标记。
        if not isResume or not self._proxy:CheckBuffByKind(tRoleUUID, 80560084) then
            self._proxy:ApplyMagic(self._uuid, tRoleUUID, 80560084, 1, 0, 0)
        end
        if not self._wrestle2ResultSettled and not self._proxy:CheckBuffByKind(tRoleUUID, 8006115) then
            self._proxy:ApplyMagic(self._uuid, tRoleUUID, 8006115, 1, 0, 0)
            self:SetSyncValue("_wrestle2TargetHealthOwned", true)
        end
        if not self._proxy:CheckBuffByKind(tRoleUUID, 8005980) then
            self._proxy:ApplyMagic(self._uuid, tRoleUUID, 8005980, 1, 0, 0)
            self:SetSyncValue("_wrestle2TargetCollisionOwned", true)
        end
    end
    -- Start可能早于接管端StartTree；有限补送，不重播角力动作或一次性表现。
    self:TryEnterWrestle2StateTree()
end

---@param stage number
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param punishTierIndex number
---@param playerAdvantage number
---@param isResume boolean
---@return nil
function XChar8056:OnWrestle2StageChanged(stage, bossUUID, tRoleUUID, wrestleId, punishTierIndex, playerAdvantage, isResume)
    if bossUUID ~= self._uuid or wrestleId ~= WRESTLE2_CONFIG_ID then
        return
    end
    if not self._wrestle2Active then
        return
    end
    if stage == EndPerform then
        self:SetSyncValue("_wrestle2ResultSettled", true)
        self:ReleaseWrestle2TargetHealth()
    end
    if stage == Punish then
        -- 角力惩罚特效1：Boss武器特效；恢复时只补缺失Buff。
        if not isResume or not self._proxy:CheckBuffByKind(self._uuid, 80560085) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 80560085, 1, 0, 0)
        end
        if self:ActorExists(tRoleUUID) then
            -- 角力惩罚特效2：给角力目标玩家添加受击特效；出现时机由Buff配置控制。
            if not isResume or not self._proxy:CheckBuffByKind(tRoleUUID, 80560086) then
                self._proxy:ApplyMagic(self._uuid, tRoleUUID, 80560086, 1, 0, 0)
            end
            -- 角力惩罚特效3：给自身添加爆炸特效；出现时机由Buff配置控制。
            if not isResume or not self._proxy:CheckBuffByKind(self._uuid, 80560087) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 80560087, 1, 0, 0)
            end
        end
    end
    self:UpdateWrestle2CameraStage(stage, tRoleUUID, isResume)
    self:TryEnterWrestle2StateTree()
    -- 不发射白龙专用喷火/僵持子弹；阶段动作由Wrestle2Config的8056配置负责。
    self:ApplyWrestle2Locks()
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@return nil
function XChar8056:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    if bossUUID ~= self._uuid or wrestleId ~= WRESTLE2_CONFIG_ID then
        return
    end
    if not self._wrestle2Active then
        return
    end
    self:SetSyncValue("_wrestle2ResultSettled", true)
    if self._deadFightActiveStartTime > 0 and tRoleUUID == self._deadFightTargetUUID then
        self:SetSyncValue("_deadFightWrestleFailed", result == Fail)
    end
    self:ReleaseWrestle2TargetHealth()
    -- Success以玩家为准：玩家角力成功即Boss失败，立即关闭本轮水牢、机制条并杀死召唤触手。
    if result == Success then
        self:ApplyWrestle2PlayerVictory(false)
    end
    -- Result后仍有成功/失败表演，必须等End再恢复树；不插入白龙追击。
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@param abortReason number
---@return nil
function XChar8056:OnWrestle2End(bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    if XMain.IsClient then
        if bossUUID ~= self._proxy:GetSelfNpcId() or wrestleId ~= WRESTLE2_CONFIG_ID then
            return
        end
        if result ~= Success then
            self:RestoreLocalWrestle2Hud(tRoleUUID, abortReason == WRESTLE2_BOSS_CONTROLLER_CHANGED)
        end
        -- 镜像监听End仅为了恢复本地T位UI；锁和机制结算仍归Boss主控。
        local boss = self._proxy.Level:GetActor(bossUUID)
        if not boss or not boss.IsLocalControl then
            return
        end
    end
    if bossUUID ~= self._uuid or wrestleId ~= WRESTLE2_CONFIG_ID then
        return
    end
    if not self._wrestle2Active or tRoleUUID ~= self._wrestle2TargetUUID then
        if not self._wrestle2Active and abortReason == WRESTLE2_BOSS_CONTROLLER_CHANGED then
            self:ClearInterruptedWrestle2Camera(tRoleUUID, true)
        end
        return
    end
    if result ~= Success then
        self:SetSyncValue("_wrestle2RewardTime", -1)
    end
    local aborted = result ~= Success and result ~= Fail
    if aborted then
        self:ClearInterruptedWrestle2Effects(tRoleUUID)
    end
    local offlineTargetUUID = aborted and abortReason == WRESTLE2_T_ROLE_OFFLINE and tRoleUUID or 0
    self:CompleteWrestle2Exit(aborted, true, offlineTargetUUID)
end

---伤害事件先于死亡事件，只有延长期间角力失败招式的致死一击才取消额外水牢惩罚。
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
---@param magicTags table
---@param customValue table
---@param partId number
---@return nil
function XChar8056:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    -- 破韧QTE特效按命中触发，不受受击动作的阶段限制。
    if targetId == self._uuid and GameplayTag.CSMatchAnyTag(magicTags, BREAK_QTE_HIT_TAGS) then
        self:ApplyBrokenEffectBuffs()
    end
    -- 只认大招受击判定，不按必杀伤害分类或动作ID放行。
    if targetId == self._uuid and GameplayTag.CSMatchAnyTag(magicTags, ULTRA_HIT_TAGS) then
        self:RequestTaggedHit()
    end
    if launcherId ~= self._uuid or targetId ~= self._deadFightTargetUUID or skillActionId ~= WRESTLE2_FAIL_ACTION_ID or not self._deadFightWrestleFailed or not self._deadFightWaitingWrestle then
        return
    end
    if self._deadFightActiveStartTime > 0 and self._proxy:GetFightTime() >= self._deadFightActiveStartTime + DEAD_FIGHT_RESULT_TIME and self._proxy:GetNpcAttribValueOptimise(targetId, 0) <= 0 then
        self:SetSyncValue("_deadFightTimeoutDeathExempt", true)
    end
end

---受击不结算钢铁月环或其他技能序号；水牢、角力及激光仍由原机制独占。
function XChar8056:RequestTaggedHit()
    local context = self:GetSequenceContext()
    local proxy, uuid = self._proxy, self._uuid
    if not context or not context.Tree.Blackboard:TryGetIndex("TaggedHitState")
        or self._deadFightGaugeLocked or self._laserGaugeLocked or self._wrestle2Active or self:IsOdBreakExclusive()
        or proxy:GetNpcInBrokenState(uuid) or proxy:CheckBuffByKind(uuid, FC_PARALYSIS_BUFF_ID)
        or proxy:CheckBuffByKind(uuid, 1000465) or proxy:CheckBuffByKind(uuid, 1000467) or proxy:CheckBuffByKind(uuid, 1000469) then
        return
    end
    for i = context.ActivePath.Count - 1, 0, -1 do
        -- 运行态的状态ID是字符串，不能直接与编辑器的数字GUID比较。
        local stateId = context.Tree.States[context.ActivePath[i]].Id
        if stateId == "805600100" or stateId == "805600101" or stateId == "805600102" or stateId == "805600202" or stateId == "805695033" or stateId == "805960020" then
            local state = context.Blackboard:GetInt("TaggedHitState")
            if state <= 0 and self:SetSequenceInt(context, "TaggedHitState", state == -1 and 2 or 1) then
                self._taggedHitDeadline = proxy:GetFightTime() + 0.2
            end
            return
        end
    end
end

---使用怪物接受后的唯一成功广播；T位、轻弹刀和其他NPC不进入非T计数。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerMissileUUID number
---@param triggerMissileTemplateId number
---@param counterMissileUUID number
---@param counterMissileTemplateId number
---@param triggerTag table
---@param counterTag table
---@return nil
function XChar8056:OnNpcCounterSuccessBroadcast(triggerNpcUUID, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
    if triggerNpcUUID ~= self._uuid or not self._nonTParryActive or self._nonTParrySuccessCount >= NON_T_PARRY_REQUIRED_COUNT
        or self._nonTParryFlowState == 3 or self._wrestle2Active or self._wrestle2CounterDeadline > self._proxy:GetFightTime() then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if self._proxy:CheckBuffByKind(counterNpcUUID, 1000487) or not GameplayTag.CSMatchAnyTag(triggerTag, ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_1) or not GameplayTag.CSMatchAnyTag(counterTag, ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_2) then
        return
    end
    local found, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not found or not (actionId == 8056064 and triggerMissileTemplateId == 80566405
        or actionId == 8056065 and triggerMissileTemplateId == 80566504
        or actionId == 8056066 and triggerMissileTemplateId == 80560102) then
        return
    end
    local context = self:GetSequenceContext()
    local bit = 2 ^ (actionId - 8056064)
    local mask = self._nonTParrySuccessMask
    if not context or self._sequenceActionId ~= actionId or floor(mask / bit) % 2 == 1
        or context.Blackboard:GetInt("NonTParryReactionAction") ~= 0 then
        return
    end
    -- 正值进普通受击，负值进Boss角力失败；保留动作ID供换端时重选。
    local reactionAction = self._nonTParrySuccessCount + 1 >= NON_T_PARRY_REQUIRED_COUNT and -actionId or actionId
    self:SetSequenceInt(context, "NonTParryReactionAction", reactionAction)
    self:SetSyncValue("_nonTParrySuccessMask", mask + bit)
    self:CountNonTParrySuccess(counterNpcUUID)
end

---非T开始由服务器确认；首发前已发生的成功次数一并提交，重连只对齐不重复扣次数。
---@param bossUUID number
---@param wrestleId number
---@param triggerRoleUUID number
---@param isResume boolean
---@return nil
function XChar8056:OnWrestle2NonTParryStart(bossUUID, wrestleId, triggerRoleUUID, isResume)
    if bossUUID ~= self._uuid or wrestleId ~= WRESTLE2_CONFIG_ID then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return
    end
    if not self._nonTParryActive then
        if self._proxy:Wrestle2GetFlowType() == 2 then
            self._proxy:Wrestle2EndNonTParry()
        end
        return
    end
    self:SetSyncValue("_nonTParryFlowState", 2)
    if not isResume then
        -- 原生剩余次数来自配置表；首轮确认后一次扣除门槛差值及申请期间已成功的次数。
        -- 只读配置，不单改导出的tab；Start恢复时由CountChanged(isResume)补差，避免重复扣点。
        local found, config = CS.StatusSyncFight.XGameplayRelinkConfig.TryGetWrestle2Template(wrestleId)
        if found then
            local delta = NON_T_PARRY_REQUIRED_COUNT - config.NonTParryCountInitValue - self._nonTParrySuccessCount
            if delta ~= 0 then
                self._proxy:Wrestle2AddNonTParryCount(delta)
            end
        end
    end
end

---本地计数与服务器剩余次数对齐；接管前已确认但未同步到玩法的计数只补差值。
---@param count number
---@param isResume boolean
---@return nil
function XChar8056:OnWrestle2NonTParryCountChanged(count, isResume)
    if not self._nonTParryActive or self._nonTParryFlowState ~= 2 then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return
    end
    local accepted = NON_T_PARRY_REQUIRED_COUNT - count
    if accepted > self._nonTParrySuccessCount then
        self:SetSyncValue("_nonTParrySuccessCount", accepted)
    elseif isResume and accepted < self._nonTParrySuccessCount then
        self._proxy:Wrestle2AddNonTParryCount(accepted - self._nonTParrySuccessCount)
    end
end

---主动清理不重复结算；T位抢占由T位Start承接，外部结束才按失败返回。
---@return nil
function XChar8056:OnWrestle2NonTParryEnd()
    if self._nonTParryFlowState ~= 2 then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return
    end
    -- 此事件派发时FlowType仍为旧非T值；下一帧读取切换后的类型，避免把T位抢占结算为失败。
    self:SetSyncValue("_nonTParryFlowState", 3)
end

---常态首招起播时补齐BGM标记；弹刀受击派发反馈，非T攻击链仅在实际起播时初始化。
---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
---@return nil
function XChar8056:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if skillId == PLAYER_JAIL_IMMUNE_ACTION_ID then
        if not isAbort then
            self:SetPlayerJailImmunity(launcherId, true)
        end
        return
    end
    if isAbort ~= true then
        self:MarkSequenceActionStarted(launcherId, skillId)
    end
    if launcherId ~= self._uuid or isAbort == true then
        return
    end

    if skillId >= 8056041 and skillId <= 8056043 then
        self:BeginLaserGaugeLock()
    elseif skillId == 8056030 or skillId == 8056031 then
        -- 水牢准备也复用这两段闪现，仅在激光阶段起播时补锁。
        local context = self:GetSequenceContext()
        if context then
            local phase = context.Blackboard:GetInt("CombatPhase")
            if phase == RAGE_LASER_PHASE or phase == DEAD_FIGHT_FAILURE_LASER_PHASE then
                self:BeginLaserGaugeLock()
            else
                self:EndLaserGaugeLock()
            end
        end
    else
        -- 激光流程被其他状态抢占时，首个非激光动作兜底清掉旧锁。
        self:EndLaserGaugeLock()
    end

    if COUNTER_WARNING_ACTIONS[skillId] then
        self:NotifyCounterSkillWarning(targetId)
    end

    -- 高威胁提示挂给Boss自身，不绑定目标角色；关卡统一使用赛利卡语音及独立冷却。
    if HIGH_DMG_SKILL_WARNING_ACTIONS[skillId] then
        local proxy = self._proxy
        local npc = proxy.Level:GetActor(self._uuid)
        if npc and npc.IsLocalControl and not proxy:IsNpcDead(self._uuid) then
            proxy:ApplyMagic(self._uuid, self._uuid, HIGH_DMG_SKILL_WARNING_MAGIC_ID, 1, 0, 1)
        end
    end

    if skillId == 8056039 then
        self:ApplyDeadFightNearestForceThreat()
    end

    -- 8056010帧事件的切换BGM标记可能丢失；仅在常态首招成功起播时补加，已有时不叠加。
    if skillId == FIRST_NORMAL_SKILL_ACTION_ID and self._sequenceStateGuid == FIRST_NORMAL_SKILL_STATE_GUID and not self._proxy:CheckBuffByKind(self._uuid, BGM_SWITCH_MARK_MAGIC_ID) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, BGM_SWITCH_MARK_MAGIC_ID, 1, 0, 0)
    end

    if skillId == COUNTER_HIT_ACTION_ID then
        if not self._counterHitFeedbackActionStarted then
            self._counterHitFeedbackDelivered = false
        end
        self._counterHitFeedbackActionStarted = true
        self:TryPlayCounterHitFeedback()
    elseif self._counterHitFeedbackActionStarted or self._counterHitFeedbackTargetUUID <= 0 then
        -- 已确认弹刀但受击尚未起播时保留玩家记录，不能被中间的普通动作起播清掉。
        -- 受击已起播后进入其他动作，才清理本次反馈状态。
        if self._counterHitFeedbackActionStarted then
            self:SetNormalCounterRequest(false)
        end
        self._counterHitFeedbackTargetUUID = 0
        self._counterHitFeedbackActionStarted = false
        self._counterHitFeedbackDelivered = false
    end

    if skillId == 8056064 then
        -- 新多人弹刀链只在首次进入时通知，后续65/66及换端重播不重复挂标记。
        if not self._nonTParryActive and not self._wrestle2Active then
            self:NotifyCounterSkillWarning(targetId)
        end
        self:BeginNonTParry()
    elseif self._nonTParryActive and skillId ~= 8056065 and skillId ~= 8056066 and skillId ~= COUNTER_HIT_ACTION_ID and skillId ~= 8056004
        and not self._wrestle2Active and self._wrestle2CounterDeadline <= self._proxy:GetFightTime() then
        self:FinishNonTParry(false)
    end

    if skillId == 8056038 and not self._deadFightWarningCvShown then
        self:SetSyncValue("_deadFightWarningCvShown", true)
        self:PlayActionCv(6)
    elseif skillId == 8056039 and not self._deadFightTargetCvShown then
        self:SetSyncValue("_deadFightTargetCvShown", true)
        self:RefreshDeadFightTentacleBar(0)
        -- 单人不播触手提示；多人也只在本轮仍有触手时播报，跳过后换端不补播。
        if #self._proxy:GetPlayerNpcList() > 1 and (self._deadFightTentacle1UUID > 0 or self._deadFightTentacle2UUID > 0) then
            self:PlayActionCv(7)
        end
    end
end

---只在怪物接受弹刀后的通知中记录真实弹刀者；不使用动作目标或仇恨目标。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag number
---@return nil
function XChar8056:OnNpcAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if triggerNpcUUID ~= self._uuid or self._proxy:IsNpcDead(self._uuid) or self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return
    end
    if type(counterNpcUUID) ~= "number" or counterNpcUUID <= 0 or not self._proxy:CheckActorExist(counterNpcUUID) then
        return
    end

    local isMultiInteract = GameplayTag.CSMatchAnyTag(triggerTag, ON_NPC_BEFORE_TRIGGER_COUNTER_VALUES_1)
    if isMultiInteract or self._wrestle2Active or (self._wrestle2CounterDeadline or 0) > self._proxy:GetFightTime() then
        -- 角力由角力系统承接，不等待普通8056020，也不叠加普通弹刀的即时反馈。
        self._counterHitFeedbackTargetUUID = 0
        -- self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560065, 1, 0, 0) -- 拉近镜头。
        -- self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560066, 1, 0, 0) -- 震屏。
        -- self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560067, 1, 0, 0) -- 顿帧。
        return
    end
    if GameplayTag.CSMatchAnyTag(counterTag, LIGHT_COUNTER_TAGS) then
        local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        local shakeMagicId = success and LIGHT_COUNTER_SHAKE_BY_ACTION[actionId] or LIGHT_COUNTER_SHAKE_FORWARD_MAGIC_ID
        -- 不登记受击反馈目标，不申请打断，不改变技能序号。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, LIGHT_COUNTER_CAMERA_MAGIC_ID, 1, 0, 0) -- 低优先级0镜头。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, shakeMagicId, 1, 0, 0) -- 冲刺/穿刺前方震屏，流转落地向下震屏。
        return
    end
    if not GameplayTag.CSMatchAnyTag(counterTag, HEAVY_COUNTER_TAGS) then
        return
    end
    if GameplayTag.CSMatchAnyTag(triggerTag, INTERRUPT_COUNTER_TAGS) then
        -- Before之外的重复/延迟通知同样不排队，不能把已消费请求重新置位。
        if self:IsNormalCounterPendingOrPlaying() then
            return
        end
        -- 重弹刀/精准格挡在After确认成功后才通知状态树；受击动作不依赖仇恨玩家仍存活。
        self._counterHitFeedbackTargetUUID = counterNpcUUID
        self:SetNormalCounterRequest(true)
        self:TryPlayCounterHitFeedback()
    else
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560065, 1, 0, 0) -- 不进入受击动作的重弹刀：镜头。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560066, 1, 0, 0) -- 震屏。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560067, 1, 0, 0) -- 顿帧。
    end
end

---受击动作结束/中断后清除残留请求和表现状态，下一次新攻击可正常弹刀。
---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort number
---@return nil
function XChar8056:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if skillId == PLAYER_JAIL_IMMUNE_ACTION_ID then
        self:SetPlayerJailImmunity(launcherId, false)
        return
    end
    if launcherId == self._uuid and isAbort == true and skillId >= 8056022 and skillId <= 8056027 then
        self:ClearSteelMoonWarningMissiles()
    end
    if launcherId == self._uuid and skillId == self._sequenceActionId and self._sequenceActionCastId >= 0
        and self._proxy:GetNpcSkillActionCastId(self._uuid, skillId) == self._sequenceActionCastId then
        self._sequenceActionExit = isAbort == true and -1 or 1
    end
    if launcherId == self._uuid and skillId == 8056039 then
        self:ApplyDeadFightNearestForceThreat()
    end
    if launcherId == self._uuid and skillId == 8056066 and self._nonTParryActive and self._wrestle2CounterDeadline <= self._proxy:GetFightTime() then
        local context = self:GetSequenceContext()
        if context and context.Blackboard:GetInt("NonTParryReactionAction") == 0 then
            self:FinishNonTParry(isAbort ~= true and self._nonTParrySuccessCount >= NON_T_PARRY_REQUIRED_COUNT)
        end
    end
    if launcherId == self._uuid and skillId == COUNTER_HIT_ACTION_ID then
        self:SetNormalCounterRequest(false)
        self._counterHitFeedbackTargetUUID = 0
        self._counterHitFeedbackActionStarted = false
        self._counterHitFeedbackDelivered = false
    end
    if launcherId == self._uuid and isAbort ~= true and self._deadFightTargetDeathPenaltyPending then
        -- OnExit内CurrentSkillAction可能还未清除；只接受本次实际退出的动作，拒绝旧动作迟到通知。
        local hasAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
        if not hasAction or currentActionId == skillId then
            self:TryStartDeadFightDeathPenalty(true)
        end
    end
end

---只登记自身由帧事件发射的两枚预警弹；正常换段保留，任一段中断统一清除。
function XChar8056:OnMissileCreateEvent(missileUUID)
    local proxy = self._proxy
    local found, templateId = proxy:MissileUUIDToTemplateId(missileUUID)
    if not found or (templateId ~= 80562301 and templateId ~= 80562302) then
        return
    end
    local exists, missile = proxy.Level:TryGetActor(missileUUID)
    local owner = exists and missile and missile.Launcher
    if not owner or owner.UUID ~= self._uuid or not owner.IsLocalControl then
        return
    end
    local key = templateId == 80562301 and "_steelWarningMissileUUID" or "_moonWarningMissileUUID"
    local previousUUID = self[key] or 0
    self:SetSyncValue(key, missileUUID)
    if previousUUID > 0 and previousUUID ~= missileUUID and proxy:CheckActorExist(previousUUID) then
        proxy:DestroyMissileByUUID(previousUUID)
    end
end

function XChar8056:ClearSteelMoonWarningMissiles()
    local proxy = self._proxy
    local npc = proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return
    end
    local steelUUID = self._steelWarningMissileUUID or 0
    local moonUUID = self._moonWarningMissileUUID or 0
    if steelUUID > 0 then
        self:SetSyncValue("_steelWarningMissileUUID", 0)
        if proxy:CheckActorExist(steelUUID) then
            proxy:DestroyMissileByUUID(steelUUID)
        end
    end
    if moonUUID > 0 then
        self:SetSyncValue("_moonWarningMissileUUID", 0)
        if proxy:CheckActorExist(moonUUID) then
            proxy:DestroyMissileByUUID(moonUUID)
        end
    end
end

---处理本体施加的角力惩罚Buff和强仇标记，以及本体收到的FC瘫痪。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8056:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if casterNpcUUID == self._uuid then
        if buffId == DEAD_FIGHT_FORCE_THREAT_BUFF_ID and self._deadFightActiveStartTime > 0 then
            -- 8056039起播和结束可能选到不同玩家，以最后一次实际添加成功的Buff实例为准。
            self:SetSyncValue("_deadFightForceThreatTargetUUID", npcUUID)
            self:SetSyncValue("_deadFightForceThreatBuffUUID", buffUUId)
        end
        local missileId = WRESTLE_PUNISH_BUFF_MISSILES[buffId]
        if missileId and self._wrestle2Active then
            local targetUUID = self._wrestle2TargetUUID
            local boss = self._proxy.Level:GetActor(self._uuid)
            if boss and boss.IsLocalControl and self:ActorExists(targetUUID) then
                -- Buff接收者不影响瞄准；只由8056主控端朝本轮角力目标发射。
                if not self._proxy:LaunchMissile(self._uuid, targetUUID, missileId, missileId, 1) then
                    XLog.Error("[8056] 角力惩罚Buff对应子弹发射失败，发射和子弹ID：" .. missileId)
                end
            end
        end
    end
    if npcUUID ~= self._uuid or buffId ~= FC_PARALYSIS_BUFF_ID then
        return
    end
    self:SkipInterruptedSteelMoon(self:GetSequenceContext())
    self:SetNormalCounterRequest(false)
    self._counterHitFeedbackTargetUUID = 0
    self:SetSyncValue("_wrestle2CounterDeadline", 0)
    self:ResumeWrestle2StateTree()
end

---OD充满时给Boss添加80560007标记，不在事件回调里强行打断当前动作。
---状态树在当前动作自然结束后读取该标记，并根据ODEnterCount切入首次OD或OD3。
---@param targetUUID number
---@return nil
function XChar8056:OnNpcOverDriveFull(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560007, 1, 0, 0)
end

---实际进入OD时添加白龙同款减伤，不在OD条充满时提前添加。
---@param targetUUID number
---@return nil
function XChar8056:OnNpcEnterOverDrive(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005552, 1, 0, 0)
end

---Break成立即发放全体反馈；状态树从根节点接管动作，不依赖当前攻击分支。
---@param targetUUID number
---@return nil
function XChar8056:OnNpcODBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:SkipInterruptedSteelMoon(self:GetSequenceContext())
    self:ApplyOdBreakEnterEffects()
    -- Tag确认可能暂时暂停整棵树；先撤销旧返回请求，再恢复本脚本持有的暂停。
    self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
    self:SetSyncValue("_wrestle2CounterDeadline", 0)
    self:ResumeWrestle2StateTree()
end

---确认破韧时施加特效；原QTE标记和阶段判定保留，不添加易伤。
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
---@return nil
function XChar8056:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if targetUUID == self._uuid then
        self:SkipInterruptedSteelMoon(self:GetSequenceContext())
        self:ApplyBrokenEffectBuffs()
    end
    if targetUUID ~= self._uuid or self._wrestle2Active or self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return
    end
    self:SetNormalCounterRequest(false)
    self._counterHitFeedbackTargetUUID = 0
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000494, 1, 0, 0) -- 让范围内玩家获得破韧QTE按钮。
end

---最终死亡事件。部分玩家倒地流程不会走到这里，因此下方还监听濒死、等待救援和等待复活。
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8056:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
        return
    end
    self:RefreshDeadFightTentacleBar(npcUUID)
    self:TriggerDeadFightTargetDeathFallback(npcUUID, "NpcDie")
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---复活后延后一帧补仇恨，同时补查其他可用玩家。
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8056:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8056:OnNpcLoadCompleteEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    local proxy = self._proxy
    local bossUUID = proxy:GetSelfNpcId()
    if npcUUID == bossUUID or npcUUID == proxy:GetLocalPlayerNpcId() then
        self:TryApplyOpeningCameraProtection()
    end
    -- 该事件也在镜像端订阅；原有仇恨补发仍只由Boss主控执行。
    local boss = proxy.Level:GetActor(bossUUID)
    if isPlayer and boss and boss.IsLocalControl then
        self:ScheduleThreatRefresh()
    end
end

---玩家进入濒死阶段时立即按水牢失败处理。
---@param npcUUID number
---@return nil
function XChar8056:OnNpcDyingEvent(npcUUID)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
        return
    end
    -- 濒死通知早于死亡FSM切换，按通知UUID摘除触手，不等待IsNpcDead或最终死亡事件。
    self:RefreshDeadFightTentacleBar(npcUUID)
    self:TriggerDeadFightTargetDeathFallback(npcUUID, "NpcDying")
end

---@param npcUUID number
---@return nil
function XChar8056:OnNpcGoingDieEvent(npcUUID)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
        return
    end
    -- 开始死亡表现就视为退出攻击机制，不等死亡动画结束后的NpcDie事件。
    self:RefreshDeadFightTentacleBar(npcUUID)
end

---多人战斗中玩家倒地等待队友救援时立即按水牢失败处理。
---@param npcUUID number
---@return nil
function XChar8056:OnNpcWaitRescueEvent(npcUUID)
    self:TriggerDeadFightTargetDeathFallback(npcUUID, "NpcWaitRescue")
end

---玩家无法继续战斗、进入等待复活阶段时立即按水牢失败处理。
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8056:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    self:TriggerDeadFightTargetDeathFallback(npcUUID, "NpcWaitReboot")
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---处理Boss动作时间轴发送的机制关键帧。
---LuoYu：在1/3/5/7秒各生成一轮落雨；ShanXian：把Boss瞬移到固定演出位置。
---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
---@return nil
function XChar8056:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    -- 只消费当前Boss自己的关键帧，避免同名事件由其他Npc触发本机制。
    if launcher ~= self._uuid then
        return
    end

    if eventName == "LuoYu" then
        for _, delay in ipairs(ON_NPC_SKILL_ACTION_KEYFRAME_SEND_EVENT_VALUES_3) do
            self._proxy:AddTimerTask(delay, function()
                self:LaunchRainWave()
            end)
        end
        return
    end

    if eventName == "ShanXian" and self._deadFightFailureLaserTeleportPending then
        -- 惩罚/狂暴激光优先在动作闪现帧落到场边；1秒Timer随后会因标记清除而安全退出。
        self:MoveToDeadFightFailureLaserPosition()
        self:SetSyncValue("_deadFightFailureLaserTeleportPending", false)
        return
    end

    if eventName == "ShanXian" then
        self._proxy:SetNpcPositionOptimise(self._uuid, ON_NPC_SKILL_ACTION_KEYFRAME_SEND_EVENT_VALUES_4.x, ON_NPC_SKILL_ACTION_KEYFRAME_SEND_EVENT_VALUES_4.y, ON_NPC_SKILL_ACTION_KEYFRAME_SEND_EVENT_VALUES_4.z, false)
    end
end

---状态树XLuaTask统一入口。
---调用链：状态树任务事件 -> 本函数按eventName查表 -> 处理函数 -> SetStateTreeTaskContext回报结果。
---@param npcUUID number
---@param contextId number
---@param eventName string
---@return nil
function XChar8056:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID == self._uuid and eventName == "ConsumeTaggedHit" then
        local context = self:GetSequenceContext()
        if context then
            local state = context.Blackboard:GetInt("TaggedHitState")
            if state > 0 then
                self:SetSequenceInt(context, "TaggedHitState", -state)
            end
            self:SetSequenceInt(context, "SequencePendingGroup", 0)
        end
        self._taggedHitDeadline = nil
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return
    end
    -- StateTreeTask是Npc定向事件；再次校验UUID，防止其他实例的任务串入本脚本。
    if npcUUID ~= self._uuid then
        return
    end
    if eventName == "EnterDeathState" then
        self:StopDeathBehaviors()
        self:SetStateTreeTaskStatus(contextId, Running)
        return
    end
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:StopDeathBehaviors()
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return
    end
    if self:HandleSequenceTask(contextId, eventName) then
        return
    end

    -- 高频Tick任务不逐帧打印日志，避免测试时刷屏；一次性Enter任务仍保留可追踪日志。
    local isPoll = eventName == "PollOpeningBirthDelay" or eventName == "PollDeadFightTaskDelay" or eventName == "PollWrestle2StateTreeWait"
        or eventName == "PollDeadFightTarget" or eventName == "PollDeadFightResult" or eventName == "FinishDeadFightFailure" or eventName == "PollFcParalysisWait" or eventName == "PollBreakRecovery"
    if not isPoll then
        if IsDebug then
            Warning("Char_8056执行状态树任务：" .. tostring(eventName) .. "，ContextId=" .. tostring(contextId))
        end
    end

    local handler = STATE_TREE_TASK_HANDLERS[eventName]
    if handler then
        handler(self, contextId)
        return
    end

    -- 未配置处理器时必须显式Failed，静默return会让状态树永久卡在Running。
    if IsDebug then
        Warning("Char_8056未实现的状态树任务：" .. tostring(eventName))
    end
    self:SetStateTreeTaskStatus(contextId, Failed)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---死亡后仍处理死亡叶任务、角力清理和已发放的大招Buff收尾。
---@param eventType number
---@param eventArgs userdata
---@return nil
function XChar8056:HandleEvent(eventType, eventArgs)
    if self._deathBehaviorStopped and eventType ~= StateTreeTask and eventType ~= EWorldEvent.EnterLevel and eventType ~= EWorldEvent.MasterControllerChanged
        and eventType ~= Wrestle2End and eventType ~= EWorldEvent.FullChainSkillEnd
        and not (eventType == NpcExitAction and eventArgs.SkillActionId == PLAYER_JAIL_IMMUNE_ACTION_ID) then
        return
    end
    if (eventType == NpcGoingDie or eventType == NpcDie or eventType == NpcWaitRescue or eventType == NpcWaitRevive) and eventArgs.IsPlayer then
        -- GoingDie 早于死亡状态写入；按事件中的死亡玩家判定，不等下一帧选招。
        self:RefreshTeamWipePause(eventArgs.NpcId)
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---@param dt number
---@return nil
function XChar8056:Update(dt)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:StopDeathBehaviors()
        return
    end
    Base.Update(self, dt)
    local now = self._proxy:GetFightTime()
    if now >= self._teamWipeNextCheckTime then
        self._teamWipeNextCheckTime = now + TEAM_WIPE_CHECK_INTERVAL
        self:RefreshTeamWipePause(0)
    end
    if self._teamWipeActive then
        return
    end
    if self._taggedHitDeadline and self._proxy:GetFightTime() >= self._taggedHitDeadline then
        local context = self:GetSequenceContext()
        if context then
            self:SetSequenceInt(context, "TaggedHitState", 0)
            self._taggedHitDeadline = nil
        end
    end
    self:RefreshDisconnectedThreat()
    self:RefreshCombatPhaseBuffs()
    if self._deadFightFailureLaserTeleportPending and self._proxy:GetFightTime() >= self._deadFightFailureLaserTeleportDeadline then
        self:MoveToDeadFightFailureLaserPosition()
        self:SetSyncValue("_deadFightFailureLaserTeleportPending", false)
    end
    local rebindImmunity = self._mechanismImmunityRebindPending
    self._mechanismImmunityRebindPending = false
    self:RefreshMechanismParalysisImmunity(rebindImmunity)
    if dt > 0 and self._deadFightTargetDeathPenaltyPending then
        self:TryStartDeadFightDeathPenalty(false)
    end
    if dt > 0 and (self._nonTParryActive or self._wrestle2ReturnOD2Pending) then
        self:PollNonTParryEnd()
        self:SyncNonTParryStateTree()
    end
    if dt > 0 and self._wrestle2Active then
        self:PollWrestle2NativeExit()
    end
    if dt > 0 and self._wrestle2ReturnOD2Pending then
        self:TryReturnWrestle2OD2()
    end
    if dt > 0 and self._deadFightActiveStartTime > 0 then
        self:TickDeadFightField(false)
    end
end

---旧主控在失去角力事件监听之前清镜头，不改动同步的角力结算状态。
---@return nil
function XChar8056:CancelControl()
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    self._wrestleCamDelayTarget = false
    if self._wrestle2Active then
        self:RestoreLocalWrestle2Hud(self._wrestle2TargetUUID, false)
        self:ClearInterruptedWrestle2Camera(self._wrestle2TargetUUID)
    end
    if XMain.IsClient then
        local localPlayerUUID = self._proxy:GetLocalPlayerNpcId()
        if not self._wrestle2Active or localPlayerUUID ~= self._wrestle2TargetUUID then
            self:ClearInterruptedWrestle2Camera(localPlayerUUID)
        end
    end
    self:ArmBreakMirrorCastListener()
    Base.CancelControl(self)
end

---Break动作在本机接管FC动画层；不移除1200028、不改Flag计数。
function XChar8056:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if isAbort or (skillActionId ~= 8056052 and skillActionId ~= 8056053)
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
function XChar8056:ArmBreakMirrorCastListener()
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
        for id = 8056052, 8056053 do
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
    for id = 8056052, 8056053 do
        local action = skills:GetSkillAction(id)
        if action then
            local previous = action.OnBeforeCast
            action.OnBeforeCast = previous and previous + rearm or rearm
        end
    end
end

---释放本实例的同步黑板，并执行基类清理。
---@return nil
function XChar8056:Terminate()
    if self._breakMirrorRearm then
        self._breakMirrorRearm()
    end
    if XMain.IsClient then
        self:ClearInterruptedWrestle2Camera(self._proxy:GetLocalPlayerNpcId())
    end
    self:ClearNonTParry()
    self._counterHitFeedbackTargetUUID = 0
    self._counterHitFeedbackActionStarted = false
    self._counterHitFeedbackDelivered = false
    self:FinishWrestle2(false)
    self:ReleaseDeadFightGaugeLock()
    self._proxy:UnregisterEvent(Wrestle2Start)
    self._proxy:UnregisterEvent(Wrestle2StageChanged)
    self._proxy:UnregisterEvent(Wrestle2Result)
    self._proxy:UnregisterEvent(Wrestle2End)
    self._proxy:UnregisterEvent(NpcCounterSuccessBroadcast)
    self._proxy:UnregisterEvent(Wrestle2NonTParryStart)
    self._proxy:UnregisterEvent(Wrestle2NonTParryCountChanged)
    self._proxy:UnregisterEvent(Wrestle2NonTParryEnd)
    if self._bb then
        self._bb:Terminate()
        self._bb = false
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

---大招和指定动作共用水牢免疫；只修改事件中的施法玩家。
---@param playerUUID number|nil
---@param enabled boolean
---@return nil
function XChar8056:SetPlayerJailImmunity(playerUUID, enabled)
    local proxy = self._proxy
    if not playerUUID or not proxy:CheckActorExist(playerUUID) or not proxy:IsPlayerNpc(playerUUID) then
        return
    end
    if enabled then
        proxy:ApplyMagic(self._uuid, playerUUID, PLAYER_ULT_JAIL_BUFF_ID, 1)
    else
        proxy:RemoveBuff(playerUUID, PLAYER_ULT_JAIL_BUFF_ID)
    end
end

---仅当已有上场玩家且全部死亡时暂停战斗树；空名单不触发全灭，复活后只归还本逻辑持有的暂停。
---@param dyingPlayerUUID number 本次死亡事件的玩家，定时补查时传0。
---@return nil
function XChar8056:RefreshTeamWipePause(dyingPlayerUUID)
    local proxy = self._proxy
    local boss = proxy.Level:GetActor(self._uuid)
    if not boss or not boss.IsLocalControl then
        return
    end

    local players = proxy:GetPlayerNpcList()
    local allDead = #players > 0 or self._teamWipeActive
    for i = 1, #players do
        local playerUUID = players[i]
        if playerUUID ~= dyingPlayerUUID and not proxy:IsNpcDead(playerUUID) then
            allDead = false
            break
        end
    end
    self._teamWipeActive = allDead

    local tree = boss.StateTreeComponent
    if allDead then
        if tree and tree:PauseTree() then
            self._teamWipePauseOwned = true
        end
    elseif self._teamWipePauseOwned then
        local ai = boss.AIComponent
        if tree and tree.IsPaused and not self._wrestle2TreePauseOwned and (not ai or ai.ShouldRunFightStateTree) then
            tree:ResumeTree()
        end
        self._teamWipePauseOwned = false
    end
end

---破韧成立和破韧QTE命中共用特效；仅由Boss主控施加。
---@return nil
function XChar8056:ApplyBrokenEffectBuffs()
    local proxy, uuid = self._proxy, self._uuid
    local boss = proxy.Level:GetActor(uuid)
    if boss and boss.IsLocalControl then
        proxy:ApplyMagic(uuid, uuid, 81120064, 1, 0, 1)
        proxy:ApplyMagic(uuid, uuid, 81120065, 1, 0, 1)
    end
end

---水牢Buff由玩家端移除时，默认Magic不会回到Boss端清理强仇。
---只补删已确认属于该玩家的实例；实例ID与其他目标重号时不调用按ID删除接口。
---@param playerNpc StatusSyncFight.XNpc
---@param buffId number
---@return nil
function XChar8056:RemoveRemoteWaterPrisonThreatEntry(playerNpc, buffId)
    local exists, boss = self._proxy.Level:TryGetActor(self._uuid)
    if not exists then
        return
    end
    local threatComponent = boss.ThreatComponent
    local forceList = threatComponent.ForceList
    local playerUUID = playerNpc.UUID
    local matched = false
    for i = 0, forceList.Count - 1 do
        local entry = forceList[i]
        if entry.BuffId == buffId then
            if entry.UUID ~= playerUUID then
                return
            end
            matched = true
        end
    end
    if matched then
        threatComponent:RemoveForceThreat(buffId, playerNpc, DEAD_FIGHT_FORCE_THREAT_MAGIC_ID)
    end
end

---按施放者及配置筛选强仇Buff，先记实例ID再移除，防止回调改变Buff表。
---@param ownerUUID number
---@param casterUUID number
---@param waterPrison boolean
---@return nil
function XChar8056:RemoveDisconnectedForceThreatBuffs(ownerUUID, casterUUID, waterPrison)
    local exists, npc = self._proxy.Level:TryGetActor(ownerUUID)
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
        if template and caster and caster.UUID == casterUUID
            and (waterPrison and template.Id == DEAD_FIGHT_FORCE_THREAT_BUFF_ID or not waterPrison and FORCE_THREAT_TAUNT_MAGICS[template.Magic]) then
            buffIds[#buffIds + 1] = buff.Id
        end
    end
    for i = #buffIds, 1, -1 do
        local buffId = buffIds[i]
        buffIds[i] = nil
        component:TryRemoveBuff(buffId, OFFLINE_FORCE_THREAT_END_TYPE)
        if waterPrison and XMain.IsClient and not npc.IsLocalControl then
            self:RemoveRemoteWaterPrisonThreatEntry(npc, buffId)
        end
    end
end

---主控换端后也会重新检查；已经被引擎移除的仇恨条目不补回。
---@return nil
function XChar8056:RefreshDisconnectedThreat()
    local proxy = self._proxy
    local now = proxy:GetFightTime()
    if now < self._offlineThreatNextCheckTime then
        return
    end
    self._offlineThreatNextCheckTime = now + OFFLINE_THREAT_CHECK_INTERVAL
    local bossUUID = self._uuid
    local players = proxy:GetPlayerNpcList(true)
    for i = 1, #players do
        local playerUUID = players[i]
        if proxy:CheckNpcIsDisconnect(playerUUID) then
            if proxy:CheckNpcInThreatForceList(bossUUID, playerUUID) then
                self:RemoveDisconnectedForceThreatBuffs(bossUUID, playerUUID, false)
            end
            -- 水牢强仇挂在玩家身上，不属于本体的嘲讽Buff，也可能尚未写入强仇表。
            if proxy:CheckBuffByKind(playerUUID, DEAD_FIGHT_FORCE_THREAT_BUFF_ID) then
                self:RemoveDisconnectedForceThreatBuffs(playerUUID, bossUUID, true)
            end
            local threat = proxy:GetThreatValue(bossUUID, playerUUID)
            if threat > 1 then
                proxy:AddThreat(bossUUID, playerUUID, 0, 1 - threat)
            end
        end
    end
end
---死亡清理幂等；取消机制时钟、水牢与反馈，不安排角力后的返场动作。
---@return nil
function XChar8056:StopDeathBehaviors()
    if self._deathBehaviorStopped then
        return
    end
    self._deathBehaviorStopped = true
    self:ClearSteelMoonWarningMissiles()
    self:SetSyncValue("_deadFightTargetDeathPenaltyPending", false)
    self:RefreshMechanismParalysisImmunity()
    self._sequenceActionId = 0
    self._sequenceStateGuid = 0
    self._counterHitFeedbackTargetUUID = 0
    self._counterHitFeedbackActionStarted = false
    self._counterHitFeedbackDelivered = false
    self:SetSyncValue("_deadFightEpoch", self._deadFightEpoch + 1)
    self:SetSyncValue("_deadFightFailureLaserTeleportPending", false)
    self:SetSyncValue("_deadFightActiveStartTime", 0)
    self:SetSyncValue("_deadFightTargetUUID", 0)
    self:SetSyncValue("_deadFightWallCloseDeadline", 0)
    self:SetSyncValue("_deadFightWaitingWrestle", false)
    self:SetSyncValue("_deadFightWrestleFailed", false)
    self:SetSyncValue("_deadFightTimeoutDeathExempt", false)
    self._deadFightFieldNextPollTime = 0
    self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
    self:ClearNonTParry()
    self:SetSyncValue("_wrestle2RewardTime", -1)
    self:FinishWrestle2(false)
    self:CleanupDeadFightObjects(false, false)
    self:ReleaseDeadFightGaugeLock()
    self:EndLaserGaugeLock()
    self._proxy:CanceAllPlayerBreakResilienceLockTarget()
    -- 不使用ResumeWrestle2StateTree，避免清理函数顺带返回OD2。
    local npc = self._proxy.Level:GetActor(self._uuid)
    local tree = npc and npc.StateTreeComponent
    if npc and npc.IsLocalControl and tree and tree.IsPaused then
        tree:ResumeTree()
    end
    self:SetSyncValue("_wrestle2TreePauseOwned", false)
end

---免疫覆盖出生待机、诞生三段及水牢中央实体/水墙/失败退场；换端按同步状态只补缺失Buff。
---@param forceRebind boolean|nil 首次换端Update重建，避免沿用旧动作或模拟Buff记录。
---@return nil
function XChar8056:RefreshMechanismParalysisImmunity(forceRebind)
    local active = false
    if not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid) then
        -- 换端丢失旧4秒Timer时，仍按原退场截止时间销毁，不重新延长水牢或免疫时间。
        if self._deadFightRetiringPrisonUUID > 0 and self._deadFightRetiringPrisonDeadline > 0 and self._proxy:GetFightTime() >= self._deadFightRetiringPrisonDeadline then
            local retiringUUID = self._deadFightRetiringPrisonUUID
            self:SetSyncValue("_deadFightRetiringPrisonUUID", 0)
            self:SetSyncValue("_deadFightRetiringPrisonDeadline", 0)
            self:DestroyNpcIfExists(retiringUUID)
            self:ReleaseDeadFightGaugeLock()
        end
        local prisonUUID = self._deadFightPrisonUUID
        local retiringUUID = self._deadFightRetiringPrisonUUID
        local wallUUID = self._deadFightWallMissileUUID
        active = not self._openingBirthFinished or self._deadFightActiveStartTime > 0 and not self._deadFightTargetDeathFallbackTriggered
            or prisonUUID > 0 and self._proxy:CheckActorExist(prisonUUID) and not self._proxy:IsNpcDead(prisonUUID)
            or retiringUUID > 0 and self._proxy:CheckActorExist(retiringUUID) and not self._proxy:IsNpcDead(retiringUUID)
            or wallUUID > 0 and self._proxy:CheckActorExist(wallUUID)
    end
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
end

---@param stage number
---@return string|nil
function WrestleCameraSetFromStage(stage)
    if stage == EnterPerform then
        return "Enter"
    elseif stage == EnterDash then
        return "Dash"
    elseif stage == Clash then
        return "Clash"
    elseif stage == Punish then
        return "Punish"
    elseif stage == EndPerform then
        return "Exit"
    end
    return nil
end

---注册并恢复所有需要跨控制权切换保留的机制变量。
---@return nil
function XChar8056:InitSyncValues()
    self._bb = XFastBlackboard.New(self._proxy, self._uuid, tostring(self._uuid), Npc, true)
    for varName, config in pairs(XChar8056.SyncValueConfig) do
        self._bb:InitBBSyncVar(config[1], config[2], config[3])
        self[varName] = self._bb:GetSyncVarLocal(config[1])
    end
end

---统一更新本地字段并立即写入 NPC 同步黑板。
---@param varName string
---@param value any
---@return nil
function XChar8056:SetSyncValue(varName, value)
    self[varName] = value
    local config = XChar8056.SyncValueConfig[varName]
    if config ~= nil and self._bb then
        self._bb:SetSyncVar(config[1], value)
    end
end

---激光从准备段起锁OD、破韧和削韧；中间换段或狂暴循环不释放。
---@return nil
function XChar8056:BeginLaserGaugeLock()
    if not self._laserGaugeLocked then
        self:SetSyncValue("_laserGaugeLocked", true)
    end
    for index = 1, LASER_GAUGE_LOCK_COUNT do
        local lockMagic = WRESTLE2_LOCKS[index][1]
        if not self._proxy:CheckBuffByKind(self._uuid, lockMagic) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, lockMagic, 1, 0, 0)
        end
    end
end

---水牢准备、实战和退场共同持有OD、破韧和削韧三把锁。
---@return nil
function XChar8056:EnsureDeadFightGaugeLocks()
    if not self._deadFightGaugeLocked then
        self:SetSyncValue("_deadFightGaugeLocked", true)
    end
    for index = 1, NON_T_PARRY_LOCK_COUNT do
        local lockMagic = WRESTLE2_LOCKS[index][1]
        if not self._proxy:CheckBuffByKind(self._uuid, lockMagic) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, lockMagic, 1, 0, 0)
        end
    end
end

---水牢、激光、角力共用同种Buff；若已进入Break，移交韧性锁给Break收尾。
---@param index number
---@return nil
function XChar8056:ReleaseSharedGaugeLock(index)
    local magic = WRESTLE2_LOCKS[index]
    if self._deathBehaviorStopped then
        self._proxy:RemoveBuff(self._uuid, magic[1])
        return
    end
    if self._deadFightGaugeLocked or index <= LASER_GAUGE_LOCK_COUNT and self._laserGaugeLocked then
        return
    end
    if index >= 2 and self:IsOdBreakExclusive() then
        local context = self:GetSequenceContext()
        if context then
            local bit = 2 ^ (index - 2)
            local mask = context.Blackboard:GetInt(OD_BREAK_LOCKS_KEY)
            if floor(mask / bit) % 2 == 0 then
                self:SetSequenceInt(context, OD_BREAK_LOCKS_KEY, mask + bit)
            end
            return
        end
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, magic[2], 1, 0, 0)
end

---@return nil
function XChar8056:ReleaseDeadFightGaugeLock()
    if not self._deadFightGaugeLocked then
        return
    end
    self:SetSyncValue("_deadFightGaugeLocked", false)
    if not self._deathBehaviorStopped and (self._wrestle2Active or self._nonTParryActive) then
        local mask = self._wrestle2OwnedLocks
        for index = 1, NON_T_PARRY_LOCK_COUNT do
            local bit = 2 ^ (index - 1)
            if floor(mask / bit) % 2 == 0 then
                mask = mask + bit
            end
        end
        self:SetSyncValue("_wrestle2OwnedLocks", mask)
        return
    end
    for index = 1, NON_T_PARRY_LOCK_COUNT do
        self:ReleaseSharedGaugeLock(index)
    end
end

---释放激光持有权；水牢、角力或Break仍需要的锁继续保留。
---@return nil
function XChar8056:EndLaserGaugeLock()
    if not self._laserGaugeLocked then
        return
    end
    self:SetSyncValue("_laserGaugeLocked", false)
    if self._wrestle2Active or self._nonTParryActive then
        self:SetSyncValue("_wrestle2DeferredGaugeUnlock", true)
        return
    end
    for index = 1, LASER_GAUGE_LOCK_COUNT do
        self:ReleaseSharedGaugeLock(index)
    end
end

---从同步黑板恢复已添加初始仇恨的玩家集合。
---@return nil
function XChar8056:RestoreInitialThreatTargets()
    self._initialThreatTargets = self._initialThreatTargets or {}
    for key in pairs(self._initialThreatTargets) do
        self._initialThreatTargets[key] = nil
    end
    for i = 1, INITIAL_THREAT_TARGET_CAPACITY do
        local playerUUID = self["_initialThreatTargetUUID" .. i]
        if type(playerUUID) == "number" and playerUUID > 0 then
            self._initialThreatTargets[playerUUID] = true
        end
    end
end

---把已处理的玩家UUID写入第一个空闲同步槽位。
---@param playerUUID number
---@return nil
function XChar8056:RememberInitialThreatTarget(playerUUID)
    self._initialThreatTargets[playerUUID] = true
    for i = 1, INITIAL_THREAT_TARGET_CAPACITY do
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

---首次入场增加10～15随机仇恨；被清出列表的老目标只补 1 点。
---这里只调用AddThreat：已有仇恨不会被覆盖，也不会强制设置为最高仇恨目标。
---@param playerUUID number
---@return boolean 是否已经位于仇恨列表中
function XChar8056:TryAddThreatToPlayer(playerUUID)
    if type(playerUUID) ~= "number" or playerUUID <= 0 or not self._proxy:CheckActorExist(playerUUID) or self._proxy:IsNpcDead(playerUUID) or self._proxy:CheckNpcIsDisconnect(playerUUID) then
        return false
    end

    if self._proxy:CheckNpcInThreatList(self._uuid, playerUUID) then
        if self._initialThreatTargets[playerUUID] ~= true then
            self:RememberInitialThreatTarget(playerUUID)
        end
        return true
    end

    local threat = self._initialThreatTargets[playerUUID] == true and 1 or self._proxy:Random(INITIAL_THREAT_MIN, INITIAL_THREAT_MAX)
    self._proxy:AddThreat(self._uuid, playerUUID, 0, threat)

    -- AddThreat在8056尚未取得本地控制权时会静默失效。
    -- 只有确认玩家真正进入仇恨列表后才记录；后续玩家事件可再补加。
    if self._proxy:CheckNpcInThreatList(self._uuid, playerUUID) then
        if self._initialThreatTargets[playerUUID] ~= true then
            self:RememberInitialThreatTarget(playerUUID)
        end
        return true
    end
    return false
end

---扫描当前可用玩家；引擎清除旧目标仇恨后只补 1 点。
---@return nil
function XChar8056:TryAddInitialThreatToPlayers()
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self:TryAddThreatToPlayer(players[i])
    end
end

---注册状态树Lua任务、动作关键帧、OD/Break及原8056脚本依赖的战斗事件。
---@return nil
function XChar8056:InitEventCallBackRegister()
    if XMain.IsClient then
        self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
        self._proxy:RegisterEvent(EWorldEvent.MasterControllerChanged)
    end
    Base.InitEventCallBackRegister(self)

    -- 保留8056原脚本依赖的战斗事件订阅；具体AI动作由状态树消费。
    self._proxy:RegisterEvent(NpcAddBuff)
    self._proxy:RegisterEventByTarget(NpcCounterSuccess, self._uuid)
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid)
    self._proxy:RegisterEvent(NpcDamage)
    self._proxy:RegisterEvent(NpcCastActionBefore)
    self._proxy:RegisterEvent(NpcCastActionAfter)
    self._proxy:RegisterEvent(NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillStart)
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillEnd)
    -- 玩家倒地可能依次进入濒死、等待救援、等待复活或最终死亡；任一阶段都应终止水牢。
    self._proxy:RegisterEvent(NpcDying)
    -- 同时接收本体与召唤触手的死亡起始事件，及时关闭触手攻击倒计时。
    self._proxy:RegisterEvent(NpcGoingDie)
    self._proxy:RegisterEvent(NpcDie)
    self._proxy:RegisterEvent(NpcWaitRescue)
    self._proxy:RegisterEvent(NpcWaitRevive)
    self._proxy:RegisterEvent(NpcRevive)

    -- 状态树会消费OD、破韧和Break阶段；Lua只负责补充标记及同步副作用。
    self._proxy:RegisterEvent(NpcOverDriveFull)
    self._proxy:RegisterEvent(NpcEnterOverDrive)
    self._proxy:RegisterEvent(NpcODBreakBefore)
    self._proxy:RegisterEvent(NpcODBreakAfter)
    self._proxy:RegisterEvent(NpcODExitBreakAfter)
    self._proxy:RegisterEvent(NpcBrokenAfter)

    self._proxy:RegisterEventByTarget(NpcBeforeTriggerCounter, self._uuid)
    self._proxy:RegisterEventByTarget(NpcAfterTriggerCounter, self._uuid)
    self._proxy:RegisterEvent(Wrestle2Start)
    self._proxy:RegisterEvent(Wrestle2StageChanged)
    self._proxy:RegisterEvent(Wrestle2Result)
    self._proxy:RegisterEvent(Wrestle2End)
    self._proxy:RegisterEvent(NpcCounterSuccessBroadcast)
    self._proxy:RegisterEvent(Wrestle2NonTParryStart)
    self._proxy:RegisterEvent(Wrestle2NonTParryCountChanged)
    self._proxy:RegisterEvent(Wrestle2NonTParryEnd)

    -- StateTreeTask属于Npc定向事件，必须监听当前8056实例，否则XLuaTask不会回调到本脚本。
    self._proxy:RegisterEventByTarget(StateTreeTask, self._uuid)
    -- 动作关键帧目前处理LuoYu（落雨）和ShanXian（闪现）两个事件名。
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)

    self:RegisterLuaEvent(RelinkSetAIActivate)
    -- 初始化时启用韧性条和OD条；机制中的锁条通过成对Magic控制。
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
    self._proxy:SetNpcOverDriveActive(self._uuid, true)
end

---使用已有公开组件接口暂停/恢复，保留激活路径、黑板和任务数据；不修改AIEnabled。

---@return CS.StatusSyncFight.XStateTreeComponent|nil
function XChar8056:GetWrestle2StateTree()
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    return npc and npc.StateTreeComponent
end

---@return nil
function XChar8056:PauseWrestle2StateTree()
    local tree = self:GetWrestle2StateTree()
    if tree and tree:PauseTree() then
        self:SetSyncValue("_wrestle2TreePauseOwned", true)
    end
end

---@return nil
function XChar8056:ResumeWrestle2StateTree()
    if self._wrestle2TreePauseOwned then
        local tree = self:GetWrestle2StateTree()
        if self._teamWipeActive then
            -- 全灭期间角力收尾不能重新开树；由全灭暂停接手原有的暂停。
            if tree and tree.IsPaused then
                self._teamWipePauseOwned = true
            end
            self:SetSyncValue("_wrestle2TreePauseOwned", false)
            return
        end
        if tree and tree.IsPaused and not tree:ResumeTree() then
            -- 非主控收到End时不能恢复；保留所有权，接管后再处理。
            return
        end
        self:SetSyncValue("_wrestle2TreePauseOwned", false)
    end
    self:TryReturnWrestle2OD2()
end

---Start确认后恢复Tag确认期的短暂停，并定向进入树内角力等待节点。
---补送与全局Start使用不同scope；等待节点没有攻击任务，不干扰角力系统的动作。
---@param retryCount number
---@return nil
function XChar8056:TryEnterWrestle2StateTree(retryCount)
    if not self._wrestle2Active or not self._bb or self._wrestle2RestorePending then
        return
    end
    if self:IsOdBreakExclusive() then
        self:ResumeWrestle2StateTree()
        return
    end
    if self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        self:ResumeWrestle2StateTree()
        return
    end
    self:ResumeWrestle2StateTree()
    local tree = self:GetWrestle2StateTree()
    if tree and tree.IsRunning and tree.Executor and not self._wrestle2StateTreeWaiting then
        local args = XWrestle2StartEventArgs()
        args.BossUUID = self._uuid
        args.TRoleUUID = self._wrestle2TargetUUID
        args.WrestleId = WRESTLE2_CONFIG_ID
        args.IsResume = true
        tree.Executor:SendEvent(args, ByTarget)
    end
    retryCount = retryCount or 0
    if not self._wrestle2StateTreeWaiting and retryCount < 3 then
        local epoch = self._wrestle2Epoch
        self._proxy:AddTimerTask(0, function()
            if self._bb and epoch == self._wrestle2Epoch then
                self:TryEnterWrestle2StateTree(retryCount + 1)
            end
        end)
    end
end

---@param contextId number
---@return nil
function XChar8056:BeginWrestle2StateTreeWait(contextId)
    self:SetNormalCounterRequest(false)
    self._counterHitFeedbackTargetUUID = 0
    self._wrestle2StateTreeWaiting = true
    self:SetStateTreeTaskStatus(contextId, Running)
end

---@param contextId number
---@return nil
function XChar8056:PollWrestle2StateTreeWait(contextId)
    -- Result后仍在角力表演中；只由End完成清理后才允许返回。
    local ended = not self._wrestle2Active and self._wrestle2ReturnOD2Pending
    self:SetStateTreeTaskStatus(contextId, ended and Succeeded or Running)
end

---@param contextId number
---@return nil
function XChar8056:ExitWrestle2StateTreeWait(contextId)
    self._wrestle2StateTreeWaiting = false
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---T位角力已退出才清理角力所有权；水牢正常结算继续按独立时间轴推进。
---@param aborted boolean
---@param confirmedEndEvent boolean
---@param offlineTargetUUID number|nil 原生角力已确认掉线的玩家UUID
---@return nil
function XChar8056:CompleteWrestle2Exit(aborted, confirmedEndEvent, offlineTargetUUID)
    -- 必须在清除角力状态前判断，以免延长中的水牢被误算成已经到期。
    self:TryFailDeadFightOnTargetUnavailable(offlineTargetUUID)
    self:SetSyncValue("_wrestle2ReturnOD2Pending", true)
    self:FinishWrestle2(false)
    if aborted and self._deadFightActiveStartTime > 0 then
        self:EndDeadFightField(false)
    else
        self:TickDeadFightField(true)
    end
    self:TryStartDeadFightDeathPenalty(confirmedEndEvent)
    self:ResumeWrestle2StateTree()
end

---换端漏掉End时，仅在原生T位流程已持续退出后补做清理；不伪造胜负或结束仍在进行的角力。
---@return nil
function XChar8056:PollWrestle2NativeExit()
    if self._proxy:Wrestle2GetFlowType() == WRESTLE2_NATIVE_T_FLOW then
        self._wrestle2NativeExitDeadline = 0
        if self._wrestle2RestorePending then
            self._wrestle2RestorePending = false
            self:TryEnterWrestle2StateTree()
        end
        return
    end
    local now = self._proxy:GetFightTime()
    if self._wrestle2NativeExitDeadline == 0 then
        self._wrestle2NativeExitDeadline = now + WRESTLE2_NATIVE_EXIT_GRACE_TIME
    elseif now >= self._wrestle2NativeExitDeadline then
        self:RestoreLocalWrestle2Hud(self._wrestle2TargetUUID, false)
        self:ClearInterruptedWrestle2Effects(self._wrestle2TargetUUID)
        self:SetSyncValue("_wrestle2RewardTime", -1)
        self:CompleteWrestle2Exit(false, false)
    end
end

---End清理完成后向树定向补送结束事件；成功和失败均返回第4技能。
---只消费Lua自身的pending请求，原全局End不直接过渡，避免清理顺序和重复事件冲突。
---@return nil
function XChar8056:TryReturnWrestle2OD2()
    if not self._wrestle2ReturnOD2Pending or self._wrestle2Active or not self._bb then
        return
    end
    if self._deadFightTargetDeathPenaltyPending or self._laserGaugeLocked then
        -- 水牢失败优先，迟到角力End不能再把惩罚阶段改回OD2。
        self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
        self:SyncNonTParryStateTree()
        return
    end
    if self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        -- FC期间保留角力结束请求，瘫痪结束后才允许恢复OD2。
        return
    end
    if self:IsOdBreakExclusive() then
        -- 成功扣OD已触发Break时，不能再由延迟End把瘫痪流程顶回OD2。
        self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
        self:SyncNonTParryStateTree()
        return
    end
    local tree = self:GetWrestle2StateTree()
    if not tree or not tree.IsRunning or not tree.Executor then
        return
    end
    local now = self._proxy:GetFightTime()
    if now < self._wrestle2ReturnNextPollTime then
        return
    end
    -- 保留请求直到树消费，换端恢复/过渡期间拒收时由Update限频补发。
    self._wrestle2ReturnNextPollTime = now + DEAD_FIGHT_TARGET_DEATH_POLL_INTERVAL
    local args = XWrestle2EndEventArgs()
    args.BossUUID = self._uuid
    args.WrestleId = WRESTLE2_CONFIG_ID
    args.Result = Fail
    tree.Executor:SendEvent(args, ByTarget)
end

---返回叶子已重设CombatPhase/OD2SkillIndex，消费一次请求后再由树进入第4技能。
---@param contextId number
---@return nil
function XChar8056:ConsumeWrestle2OD2Return(contextId)
    self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
    self:SyncNonTParryStateTree()
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---接口可能静默拒绝Tag请求；仅未收到Start时恢复原任务，不永久关AI或重复申请角力。

---@return nil
function XChar8056:ArmWrestle2CounterTimeout()
    if self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        self:SetSyncValue("_wrestle2CounterDeadline", 0)
        self:ResumeWrestle2StateTree()
        return
    end
    if self._wrestle2Active then
        return
    end
    local epoch = self._wrestle2Epoch
    local remaining = self._wrestle2CounterDeadline - self._proxy:GetFightTime()
    if remaining <= 0 then
        self:SetSyncValue("_wrestle2CounterDeadline", 0)
        self:ResumeWrestle2StateTree()
        return
    end
    self:PauseWrestle2StateTree()
    self._proxy:AddTimerTask(remaining, function()
        if not self._bb or self._wrestle2Active or epoch ~= self._wrestle2Epoch then
            return
        end
        self:SetSyncValue("_wrestle2CounterDeadline", 0)
        self:ResumeWrestle2StateTree()
    end)
end

---同步普通弹刀过渡门闩；接管端树晚启动时由Update补写，成功返回前继续屏蔽旧事件。
---@return nil
function XChar8056:SyncNonTParryStateTree()
    local npc = self._proxy.Level:GetActor(self._uuid)
    local executor = npc and npc.StateTreeComponent and npc.StateTreeComponent.Executor
    if not npc or not npc.IsLocalControl or not executor or not executor.Context then
        return
    end
    local context = executor.Context
    local blackboard = context.Blackboard
    local active = self._nonTParryActive or self._wrestle2ReturnOD2Pending
    if blackboard:GetBool(NON_T_PARRY_STATE_TREE_KEY) == active then
        return
    end
    self:SetSequenceBool(context, NON_T_PARRY_STATE_TREE_KEY, active)
end

---原生结束后的类型已切换；T位接手时保留锁，普通结束才按失败返回。
---@return nil
function XChar8056:PollNonTParryEnd()
    if self._nonTParryActive and self._nonTParryFlowState == 3 and not self._wrestle2Active and self._wrestle2CounterDeadline <= self._proxy:GetFightTime() and self._proxy:Wrestle2GetFlowType() ~= 1 then
        -- 原生非T界面退出不代表出招链结束；仍从当前刀接着播。
        self:SetSyncValue("_nonTParryFlowState", 0)
    end
end

---攻击链实际起播后初始化；换端重播同一链时保留已成功的次数。
---@return nil
function XChar8056:BeginNonTParry()
    if self._nonTParryActive or self._wrestle2Active or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    self:SetSyncValue("_wrestle2RewardTime", 0)
    self:SetSyncValue("_nonTParrySuccessCount", 0)
    self:SetSyncValue("_nonTParryFlowState", 0)
    self:SetSyncValue("_nonTParrySuccessMask", 0)
    self:SetSyncValue("_nonTParryActive", true)
    -- 本轮攻击链显示2个实心点；每次有效成功置空1点，重播同一链不重置已扣点数。
    self._proxy:SetBossMechanismPoints(self._uuid, true, NON_T_PARRY_REQUIRED_COUNT)
    self:EnsureNonTParryLocks()
    self:SyncNonTParryStateTree()
end

---沿用白龙攻击链保护；共用角力锁的所有权，T位接入时直接移交，不短暂解锁。
---@return nil
function XChar8056:EnsureNonTParryLocks()
    local mask = self._wrestle2OwnedLocks or 0
    for index = 1, NON_T_PARRY_LOCK_COUNT do
        local lockMagic = WRESTLE2_LOCKS[index][1]
        if not self._proxy:CheckBuffByKind(self._uuid, lockMagic) then
            local bit = 2 ^ (index - 1)
            if floor(mask / bit) % 2 == 0 then
                mask = mask + bit
            end
            self:SetSyncValue("_wrestle2OwnedLocks", mask)
            self._proxy:ApplyMagic(self._uuid, self._uuid, lockMagic, 1, 0, 0)
        end
    end
end

---清非T流程但不释放共用锁；锁由角力结算清理或移交给T位Start。
---@return nil
function XChar8056:ClearNonTParry()
    local flowState = self._nonTParryFlowState or 0
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceInt(context, "NonTParryReactionAction", 0)
    end
    self:SetSyncValue("_nonTParryActive", false)
    self:SetSyncValue("_nonTParryFlowState", 0)
    if flowState == 2 and self._proxy:Wrestle2GetFlowType() == 2 then
        self._proxy:Wrestle2EndNonTParry()
    end
end

---成功与失败共用原角力结束后的返回；成功奖励一次，失败不加新惩罚技能。
---@param success boolean
---@param deferReturn boolean|nil 状态树受击叶完成回调中只做结算，返回交给树。
---@return nil
function XChar8056:FinishNonTParry(success, deferReturn)
    if not self._nonTParryActive then
        return
    end
    self:SetSyncValue("_wrestle2ReturnOD2Pending", true)
    self:ClearNonTParry()
    if success then
        self:ApplyWrestle2PlayerVictory(true)
    end
    self:FinishWrestle2(not deferReturn)
    self:SyncNonTParryStateTree()
end

---本地成功计数先同步，再同步服务器非T UI次数；首发等待Start后扣除已累计的次数。
---@param counterNpcUUID number
---@return nil
function XChar8056:CountNonTParrySuccess(counterNpcUUID)
    local count = self._nonTParrySuccessCount + 1
    self:SetSyncValue("_nonTParrySuccessCount", count)
    -- 成功广播已经按技能去重，每次确认成功只置空1点，并由主控同步全队UI。
    self._proxy:EmptyBossMechanismPoints(self._uuid, 1)
    if self._nonTParryFlowState == 0 then
        self:SetSyncValue("_nonTParryFlowState", 1)
        self._proxy:Wrestle2EnterNonTParry(WRESTLE2_CONFIG_ID, self._uuid, counterNpcUUID)
    elseif self._nonTParryFlowState == 2 then
        self._proxy:Wrestle2AddNonTParryCount(-1)
    end
end

---正式角力玩家胜出和非T打满两次共用Boss结算；仅非T广播追加QTE。
---@param notifyCounterQte boolean
---@return nil
function XChar8056:ApplyWrestle2PlayerVictory(notifyCounterQte)
    self:GrantWrestle2SuccessReward(notifyCounterQte)
    self:CloseDeadFightWallOnWrestleSuccess()
end

---只由BOSS主控结算一次；多人弹刀达标才向全队打开追加QTE，正式角力成功不发通知。
---@param notifyCounterQte boolean
---@return nil
function XChar8056:GrantWrestle2SuccessReward(notifyCounterQte)
    if self._wrestle2RewardTime ~= 0 then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    self:SetSyncValue("_wrestle2RewardTime", -1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE2_SUCCESS_OD_MAGIC, 1, 0, 0)
    if notifyCounterQte then
        self._proxy:Wrestle2SetCounterQteButton(true, true, true)
    end
end

---只记录本次新添加的锁；原有机制或外部已持有的锁不会在角力结束时被误删。
---@return nil
function XChar8056:ApplyWrestle2Locks()
    local mask = self._wrestle2OwnedLocks or 0
    for index, magic in ipairs(WRESTLE2_LOCKS) do
        if not self._proxy:CheckBuffByKind(self._uuid, magic[1]) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, magic[1], 1, 0, 0)
            local bit = 2 ^ (index - 1)
            if floor(mask / bit) % 2 == 0 then
                mask = mask + bit
            end
        end
    end
    self:SetSyncValue("_wrestle2OwnedLocks", mask)
end

---@return nil
function XChar8056:ReleaseWrestle2TargetHealth()
    if not self._wrestle2TargetHealthOwned then
        return
    end
    self:SetSyncValue("_wrestle2TargetHealthOwned", false)
    if self:ActorExists(self._wrestle2TargetUUID) then
        self._proxy:ApplyMagic(self._uuid, self._wrestle2TargetUUID, 8006116, 1, 0, 0)
    end
end

---摘除当前镜头组；RemoveBuff按Kind移除，镜头buff Kind需与对应的新buff ID一致。
---@return nil
function XChar8056:DisableWrestle2Camera()
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    self._wrestleCamDelayTarget = false
    local buffs = WRESTLE2_CAMERA_SETS[self._wrestleCamSet]
    local targetUUID = self._wrestleCamTarget
    -- 先清本地记录，使正常End、异常End和Terminate重复清理时不会再次摘除。
    self._wrestleCamSet = false
    self._wrestleCamTarget = false
    if buffs and self:ActorExists(targetUUID) then
        for _, buffId in ipairs(buffs) do
            if buffId and buffId > 0 then
                self._proxy:RemoveBuff(targetUUID, buffId)
            end
        end
    end
end

---换端不用依赖旧端的阶段缓存，按角力目标清除所有可能残留的镜头。
---@param targetUUID number
---@param onlyIfPresent boolean|nil 仅发现残留镜头Buff时清理。
---@return nil
function XChar8056:ClearInterruptedWrestle2Camera(targetUUID, onlyIfPresent)
    -- 即使T位已离场也先作废延迟任务，防止清理后重新挂回镜头。
    if self._wrestleCamDelayTarget == targetUUID then
        self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
        self._wrestleCamDelayTarget = false
    end
    if not self:ActorExists(targetUUID) then
        return
    end
    local proxy = self._proxy
    local targetKey = XChar8056.SyncValueConfig._wrestle2TargetUUID[1]
    local hasTarget, syncedTargetUUID = proxy:TryGetBBInt(Npc, proxy:GetSelfNpcId(), targetKey)
    local hasEffects = hasTarget and syncedTargetUUID == targetUUID or self._wrestleCamTarget == targetUUID or self._wrestleShakeTarget == targetUUID
    local removed = false
    for _, buffs in pairs(WRESTLE2_CAMERA_SETS) do
        for _, buffKind in ipairs(buffs) do
            if buffKind and buffKind > 0 and proxy:CheckBuffByKind(targetUUID, buffKind) then
                hasEffects = true
                proxy:RemoveBuff(targetUUID, buffKind)
                removed = true
            end
        end
    end
    for _, buffKind in ipairs(WRESTLE2_ENTRY_CAMERA_BUFFS) do
        if proxy:CheckBuffByKind(targetUUID, buffKind) then
            hasEffects = true
            proxy:RemoveBuff(targetUUID, buffKind)
            removed = true
        end
    end
    if onlyIfPresent and not removed then
        return
    end
    if self._wrestleCamTarget == targetUUID then
        self._wrestleCamSet = false
        self._wrestleCamTarget = false
    end
    if self._wrestleShakeTarget == targetUUID then
        self._wrestleShakeLooping = false
        self._wrestleShakeTarget = false
        self._wrestleShakeMagic = false
    end
    -- 异常清理用同Kind的零强度零时长震屏，不播放正常收尾反馈。
    if hasEffects and XMain.IsClient and targetUUID == proxy:GetLocalPlayerNpcId() then
        local camera = CS.StatusSyncFight.XFightRLManager.Camera
        if camera ~= nil then
            camera:Shake(1, 0, 0, 15, 0, 0, 0, 0, 0, 0)
        end
    end
end

---重连的本地玩家可能没有收到End；原生T位仍在时绝不清理。
function XChar8056:ScheduleLocalWrestle2Cleanup()
    self._proxy:AddTimerTask(WRESTLE2_NATIVE_EXIT_GRACE_TIME, function()
        self:ClearLocalWrestle2Residue()
    end)
end

---只释放角力隐藏的本地操作面板和输入；不触发角力结算或追击QTE。
function XChar8056:RestoreLocalWrestle2Hud(targetUUID, controllerAbort)
    local proxy = self._proxy
    if not XMain.IsClient or targetUUID ~= proxy:GetLocalPlayerNpcId() or not self:ActorExists(targetUUID) then
        return
    end
    if not controllerAbort then
        local found, hidden = proxy:TryGetBBBoolean(Npc, targetUUID, WRESTLE2_PLAYER_UI_SYNC_KEY)
        if not found or not hidden then
            return
        end
    end
    for _, uiType in ipairs(WRESTLE2_HIDDEN_UI_TYPES) do
        proxy:SetLevelUiState(uiType, targetUUID, 1)
    end
    for _, key in ipairs(WRESTLE2_HIDDEN_CONTROL_KEYS) do
        proxy:SetLevelButtonOpEnabled(key, targetUUID, true)
        proxy:SetLevelOperationUiState(EFightUiType.CommonControl, key, targetUUID, 1)
    end
    proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump, targetUUID, true)
    proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move, targetUUID, true)
    proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick, ENpcOperationKey.Move, targetUUID, 1)
    proxy:SetBBBoolean(Npc, targetUUID, WRESTLE2_PLAYER_UI_SYNC_KEY, false)
end

function XChar8056:ClearLocalWrestle2Residue()
    local proxy = self._proxy
    local targetUUID = proxy:GetLocalPlayerNpcId()
    if proxy:Wrestle2GetFlowType() == WRESTLE2_NATIVE_T_FLOW
        or not self:ActorExists(proxy:GetSelfNpcId()) or not self:ActorExists(targetUUID) then
        return
    end
    self:RestoreLocalWrestle2Hud(targetUUID, false)
    -- 角力标记仅持续1秒，掉线归来可能已经消失，但两种保护Buff是永久的。
    local hasProtection = proxy:CheckBuffByKind(targetUUID, 8006115) or proxy:CheckBuffByKind(targetUUID, 8005980)
    self:ClearInterruptedWrestle2Camera(targetUUID, not hasProtection)
    if hasProtection then
        proxy:RemoveBuff(targetUUID, 8006115)
        proxy:RemoveBuff(targetUUID, 8005980)
    end
    proxy:RemoveBuff(targetUUID, 80560084)
    proxy:RemoveBuff(targetUUID, 80560086)
end

---玩法清理保留角力持锁归属，通用保护由FinishWrestle2按归属释放。
function XChar8056:ClearInterruptedWrestle2Effects(targetUUID)
    self:ClearInterruptedWrestle2Camera(targetUUID)
    if self:ActorExists(targetUUID) then
        self._proxy:RemoveBuff(targetUUID, 80560084)
        self._proxy:RemoveBuff(targetUUID, 80560086)
    end
    self._proxy:RemoveBuff(self._uuid, 80560085)
    self._proxy:RemoveBuff(self._uuid, 80560087)
end

---同组同T位不重挂；换阶段或换T位时先摘旧组，再给新目标添加整组镜头。
---@param setKey string|nil
---@param targetUUID number
---@return nil
function XChar8056:SwitchWrestle2CameraSet(setKey, targetUUID)
    local buffs = WRESTLE2_CAMERA_SETS[setKey]
    if not buffs or not self:ActorExists(targetUUID) then
        self:DisableWrestle2Camera()
        return
    end
    if self._wrestleCamSet == setKey and self._wrestleCamTarget == targetUUID then
        return
    end
    self:DisableWrestle2Camera()
    for _, buffId in ipairs(buffs) do
        if buffId and buffId > 0 then
            self._proxy:ApplyMagic(self._uuid, targetUUID, buffId, 1, 0, 0)
        end
    end
    self._wrestleCamSet = setKey
    self._wrestleCamTarget = targetUUID
end

---震屏是一次性Magic，沿用8005的目标本地玩家过滤，不作为普通buff卸载。
---@param targetUUID number
---@param magicId number|false
---@return boolean
function XChar8056:PlayWrestle2Shake(targetUUID, magicId)
    if not magicId or magicId <= 0 or not self:ActorExists(targetUUID) then
        return false
    end
    self._proxy:ApplyMagic(self._uuid, targetUUID, magicId, 1, 0, 0)
    return true
end

---离开持续震屏阶段时播放同Kind收尾震；僵持与惩罚互切直接替换，不插入收尾震。
---@return nil
function XChar8056:StopWrestle2Shake()
    if not self._wrestleShakeLooping then
        return
    end
    local targetUUID = self._wrestleShakeTarget
    self._wrestleShakeLooping = false
    self._wrestleShakeTarget = false
    self._wrestleShakeMagic = false
    self:PlayWrestle2Shake(targetUUID, WRESTLE2_SHAKE_STOP_MAGIC)
end

---首次僵持延迟切镜头；同目标等待中不重新计时，阶段切换或清理使旧回调失效。
---@param targetUUID number
---@return nil
function XChar8056:DelaySwitchWrestle2ClashCamera(targetUUID)
    if not self:ActorExists(targetUUID) then
        self:DisableWrestle2Camera()
        return
    end
    if self._wrestleCamDelayTarget == targetUUID then
        return
    end
    if self._wrestleCamTarget ~= targetUUID then
        self:DisableWrestle2Camera()
    end
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    self._wrestleCamDelayTarget = targetUUID
    local token = self._wrestleCamDelayToken
    -- 每次调度独立捕获token和T位，复用闭包会覆盖旧任务尚未结束的上下文。
    local timerId = self._proxy:AddTimerTask(WRESTLE2_CAMERA_CLASH_DELAY, function()
        if self._wrestleCamDelayToken ~= token or self._wrestleCamDelayTarget ~= targetUUID or not self._wrestle2Active or self._wrestle2TargetUUID ~= targetUUID then
            return
        end
        self:SwitchWrestle2CameraSet("Clash", targetUUID)
    end)
    if timerId <= 0 then
        -- 当前运行端不支持Timer时立即对齐，避免一直停留在冲刺镜头。
        self:SwitchWrestle2CameraSet("Clash", targetUUID)
    end
end

---换端快照恢复当前镜头和持续震屏，但不重播进入接触、冲刺两个瞬时震屏。
---@param stage number
---@param tRoleUUID number
---@param isResume boolean
---@return nil
function XChar8056:UpdateWrestle2CameraStage(stage, tRoleUUID, isResume)
    local targetUUID = tRoleUUID
    if not targetUUID or targetUUID == 0 then
        targetUUID = self._wrestle2TargetUUID
    end
    local setKey = WrestleCameraSetFromStage(stage)
    local sameTarget = self._wrestleCamTarget == targetUUID
    if setKey == "Clash" and not isResume and not (sameTarget and (self._wrestleCamSet == "Punish" or self._wrestleCamSet == "Clash")) then
        self:DelaySwitchWrestle2ClashCamera(targetUUID)
    else
        -- 惩罚返回僵持立即切换；快照恢复也不重新等待1秒。
        self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
        self._wrestleCamDelayTarget = false
        self:SwitchWrestle2CameraSet(setKey, targetUUID)
    end
    if not isResume then
        if stage == EnterPerform then
            self:PlayWrestle2Shake(targetUUID, WRESTLE2_SHAKE_ENTER_MAGIC)
        elseif stage == EnterDash then
            self:PlayWrestle2Shake(targetUUID, WRESTLE2_SHAKE_DASH_MAGIC)
        end
    end
    -- 持续震屏按阶段即时切换，不跟随首次僵持镜头延迟；同Kind的新长震直接替换旧长震。
    local loopMagic = 0
    if stage == Clash then
        loopMagic = WRESTLE2_SHAKE_LOOP_MAGIC
    elseif stage == Punish and WRESTLE2_SHAKE_PUNISH_MAGIC then
        loopMagic = WRESTLE2_SHAKE_PUNISH_MAGIC
    end
    if loopMagic > 0 then
        if self._wrestleShakeLooping and self._wrestleShakeTarget ~= targetUUID then
            self:StopWrestle2Shake()
        end
        if (not self._wrestleShakeLooping or self._wrestleShakeMagic ~= loopMagic) and self:PlayWrestle2Shake(targetUUID, loopMagic) then
            self._wrestleShakeLooping = true
            self._wrestleShakeTarget = targetUUID
            self._wrestleShakeMagic = loopMagic
        end
    else
        self:StopWrestle2Shake()
    end
end

---正常End、异常Abort及脚本卸载共用；清理幂等，且不解除死斗/激光仍持有的双锁。
---@param resumeTree boolean
---@return nil
function XChar8056:FinishWrestle2(resumeTree)
    self._wrestle2RestorePending = false
    -- 正常结束、失败、Break打断、死亡和卸载均关闭机制点；旧镜像清理不能影响新主控。
    local npc = self._proxy.Level:GetActor(self._uuid)
    if npc and npc.IsLocalControl then
        self._proxy:SetBossMechanismPoints(self._uuid, false, 0)
    end
    -- Result之后仍保留结束表演镜头，直到真实End；异常退出和脚本卸载也从这里清理。
    self:DisableWrestle2Camera()
    self:StopWrestle2Shake()
    self._wrestle2NativeExitDeadline = 0
    self._wrestle2ReturnNextPollTime = 0
    if not self._bb then
        return
    end
    self:SetSyncValue("_wrestle2Epoch", (self._wrestle2Epoch or 0) + 1)
    self:SetSyncValue("_wrestle2CounterDeadline", 0)
    self:ReleaseWrestle2TargetHealth()
    if self._wrestle2TargetCollisionOwned then
        self:SetSyncValue("_wrestle2TargetCollisionOwned", false)
        if self:ActorExists(self._wrestle2TargetUUID) then
            self._proxy:ApplyMagic(self._uuid, self._wrestle2TargetUUID, 8005981, 1, 0, 0)
        end
    end
    local mask = self._wrestle2OwnedLocks or 0
    for index, magic in ipairs(WRESTLE2_LOCKS) do
        local owned = floor(mask / 2 ^ (index - 1)) % 2 == 1
        if index <= LASER_GAUGE_LOCK_COUNT then
            owned = owned or self._wrestle2DeferredGaugeUnlock
        end
        if owned then
            if index <= NON_T_PARRY_LOCK_COUNT then
                self:ReleaseSharedGaugeLock(index)
            elseif self._deathBehaviorStopped then
                self._proxy:RemoveBuff(self._uuid, magic[1])
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, magic[2], 1, 0, 0)
            end
        end
    end
    self:SetSyncValue("_wrestle2OwnedLocks", 0)
    self:SetSyncValue("_wrestle2DeferredGaugeUnlock", false)
    self:SetSyncValue("_wrestle2TargetUUID", 0)
    self:SetSyncValue("_wrestle2Active", false)
    if resumeTree then
        self:ResumeWrestle2StateTree()
    end
end

---普通弹刀：仇恨目标直接接受，非仇恨目标须在前方120度、5米内。
---@param counterNpcUUID number
---@return boolean
function XChar8056:CanAcceptNormalCounter(counterNpcUUID)
    if type(counterNpcUUID) ~= "number" or counterNpcUUID <= 0 or not self._proxy:CheckNpc(counterNpcUUID) or self._proxy:IsNpcDead(counterNpcUUID) then
        return false
    end
    if counterNpcUUID == self._proxy:GetMaxThreatNpc(self._uuid) then
        return true
    end
    local positionX, _, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local counterPositionX, _, counterPositionZ = self._proxy:GetNpcPositionOptimise(counterNpcUUID)
    local dx, dz = counterPositionX - positionX, counterPositionZ - positionZ
    local distanceSquared = dx * dx + dz * dz
    if distanceSquared > COUNTER_ACCEPT_RADIUS * COUNTER_ACCEPT_RADIUS then
        return false
    end
    if distanceSquared == 0 then
        return true
    end
    local _, rotationY = self._proxy:GetNpcRotationOptimise(self._uuid)
    local yaw = rad(rotationY)
    local forwardDot = dx * sin(yaw) + dz * cos(yaw)
    return forwardDot >= sqrt(distanceSquared) * 0.5 - 0.000001
end

---普通弹刀不排队；当前动作查询同时覆盖换端后尚未恢复的本地表现标记。
---@return boolean
function XChar8056:IsNormalCounterPendingOrPlaying()
    if self._counterHitFeedbackTargetUUID > 0 or self._counterHitFeedbackActionStarted then
        return true
    end
    local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if success and actionId == COUNTER_HIT_ACTION_ID then
        return true
    end
    local context = self:GetSequenceContext()
    return context and context.Blackboard:GetBool(NORMAL_COUNTER_REQUEST_KEY) or false
end

---使用已有泛型黑板写入方法，普通弹刀通知只在After成功分支设置。
---@param requested boolean
---@return nil
function XChar8056:SetNormalCounterRequest(requested)
    local context = self:GetSequenceContext()
    if context and context.Blackboard:GetBool(NORMAL_COUNTER_REQUEST_KEY) ~= requested then
        self:SetSequenceBool(context, NORMAL_COUNTER_REQUEST_KEY, requested)
    end
end

---进入弹刀受击时消费一次请求，避免反复重入。
---@param contextId number
---@return nil
function XChar8056:ConsumeNormalCounterRequest(contextId)
    self:SetNormalCounterRequest(false)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---成功确认与起播事件可能以任意顺序到达；两者齐备后每次受击只发送一组。
---@return boolean
function XChar8056:TryPlayCounterHitFeedback()
    local targetUUID = self._counterHitFeedbackTargetUUID or 0
    if targetUUID <= 0 then
        return false
    end
    if not self._proxy:CheckActorExist(targetUUID) or self._proxy:IsNpcDead(self._uuid) then
        self._counterHitFeedbackTargetUUID = 0
        return false
    end
    if not self._counterHitFeedbackActionStarted then
        local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if not success or actionId ~= COUNTER_HIT_ACTION_ID then
            return false
        end
        self._counterHitFeedbackActionStarted = true
        self._counterHitFeedbackDelivered = false
    end
    self._counterHitFeedbackTargetUUID = 0
    if self._counterHitFeedbackDelivered then
        return true
    end
    self._counterHitFeedbackDelivered = true
    self._proxy:ApplyMagic(self._uuid, targetUUID, 80560065, 1, 0, 0) -- 弹刀拉近镜头：调整相机位置偏移。
    self._proxy:ApplyMagic(self._uuid, targetUUID, 80560066, 1, 0, 0) -- 弹刀震屏：播放相机震动。
    self._proxy:ApplyMagic(self._uuid, targetUUID, 80560067, 1, 0, 0) -- 弹刀顿帧：短暂调整时间缩放。
    self._proxy:ApplyMagic(self._uuid, targetUUID, 80560068, 1, 0, 0) -- 弹刀旋转镜头：调整相机旋转角度。
    if IsDebug then
        Debug(format("[8056CounterFeedback] ApplyMagic boss=%s player=%s magic=80560065/80560066/80560067/80560068", tostring(self._uuid), tostring(targetUUID)))
    end
    return true
end

---统一回报当前Lua任务的同步执行结果。
---contextId由状态树运行时创建，必须原样传回，否则XLuaTask会一直停留在Running。
---@param contextId number
---@param status number
---@return nil
function XChar8056:SetStateTreeTaskStatus(contextId, status)
    self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
end

---记录通用死斗延时的绝对截止时间，并先把当前XLuaTask置为Running。
---同一时刻只允许一个使用_deadFightTaskDeadline的状态树延时任务处于活动状态。
---@param contextId number
---@param delay number
---@return nil
function XChar8056:StartDeadFightTaskDelay(contextId, delay)
    self:SetSyncValue("_deadFightTaskDeadline", self._proxy:GetFightTime() + delay)
    self:SetStateTreeTaskStatus(contextId, Running)
end

---轮询通用死斗延时：到点回报Succeeded，未到点继续回报Running。
---@param contextId number
---@return nil
function XChar8056:PollDeadFightTaskDelay(contextId)
    if self._deadFightTaskDeadline > 0 and self._proxy:GetFightTime() >= self._deadFightTaskDeadline then
        self:SetSyncValue("_deadFightTaskDeadline", 0)
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return
    end

    self:SetStateTreeTaskStatus(contextId, Running)
end

---兼容状态树原等待入口；后跳8056044结束后立即完成，直接进入8056064起始的角力链。
---@param contextId number
---@return nil
function XChar8056:BeginPrisonChainDelay(contextId)
    self:SetSyncValue("_deadFightTaskDeadline", 0)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---出生后保持待机6秒；截止时间在初始化时建立，进入等待叶不会重置。
---@param contextId number
---@return nil
function XChar8056:BeginOpeningBirthDelay(contextId)
    if self._openingBirthDeadline <= 0 then
        self:SetSyncValue("_openingBirthDeadline", self._proxy:GetFightTime() + OPENING_BIRTH_DELAY_SECONDS)
    end
    self:PollOpeningBirthDelay(contextId)
end

---已完成过诞生时恢复状态树标记，等待叶会直接转回进攻，不再选择诞生动作。
---@param contextId number
---@return nil
function XChar8056:PollOpeningBirthDelay(contextId)
    if self._openingBirthFinished then
        local context = self:GetSequenceContext()
        local ready = context and self:SetSequenceBool(context, OPENING_COMPLETED_STATE_TREE_KEY, true)
        self:SetStateTreeTaskStatus(contextId, ready and Succeeded or Running)
        return
    end
    self:SetStateTreeTaskStatus(contextId, self._proxy:GetFightTime() >= self._openingBirthDeadline and Succeeded or Running)
end

---诞生三段播放完成后，执行原吸收流程的收尾效果。
---@param contextId number
---@return nil
function XChar8056:ApplyOpeningFinalEffectsToAllPlayers(contextId)
    -- 原8056029吸收收尾：清幻影、解限制，并恢复玩家镜头；迁到诞生三段结束后执行。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560002, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560004, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560005, 1, 0, 0)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 80560039, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 80560006, 1, 0, 0)
    end
    -- 收尾效果做完才同步完成，避免最后一个诞生动作刚结束时接管而跳过解限制。
    self:SetSyncValue("_openingBirthFinished", true)
    self:RefreshMechanismParalysisImmunity()
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---判断动态Npc是否仍然存在。
---所有延时回调在访问召唤物前都应先调用该函数，避免操作已清场的旧UUID。
---@param uuid number
---@return boolean
function XChar8056:ActorExists(uuid)
    return type(uuid) == "number" and uuid > 0 and self._proxy:CheckActorExist(uuid)
end

---直接销毁机制Npc，不触发正常死亡表现；主要用于水牢等纯机制对象。
---@param uuid number
---@return nil
function XChar8056:DestroyNpcIfExists(uuid)
    if self:ActorExists(uuid) then
        self._proxy:DestroyNpc(uuid)
    end
end

---让机制Npc走正常死亡流程；触手需要保留死亡表现，因此不使用DestroyNpc。
---@param uuid number
---@return nil
function XChar8056:KillNpcIfExists(uuid)
    if self:ActorExists(uuid) and not self._proxy:IsNpcDead(uuid) then
        self._proxy:NpcDie(uuid, 0, 0)
    end
end

---水牢触手共用机制条7；最后一只退出时立即关闭，仍有存活触手则保留原倒计时。
---仅清除本轮触手的同步UUID，不解除水牢、双锁或改变后续技能流程。
---@param dyingNpcUUID number 死亡中的触手UUID；传0时检查对象是否已死亡或销毁。
---@return nil
function XChar8056:RefreshDeadFightTentacleBar(dyingNpcUUID)
    local tentacle1 = self._deadFightTentacle1UUID
    local tentacle2 = self._deadFightTentacle2UUID
    if dyingNpcUUID > 0 and dyingNpcUUID ~= tentacle1 and dyingNpcUUID ~= tentacle2 then
        return
    end

    if tentacle1 > 0 and (tentacle1 == dyingNpcUUID or not self:ActorExists(tentacle1) or self._proxy:IsNpcDead(tentacle1)) then
        self:SetSyncValue("_deadFightTentacle1UUID", 0)
    end
    if tentacle2 > 0 and (tentacle2 == dyingNpcUUID or not self:ActorExists(tentacle2) or self._proxy:IsNpcDead(tentacle2)) then
        self:SetSyncValue("_deadFightTentacle2UUID", 0)
    end
    if self._deadFightTentacle1UUID == 0 and self._deadFightTentacle2UUID == 0 then
        -- Hide会同步所有玩家，并从UI机制条列表移除本条，不清除其他机制提示。
        self._proxy:HideMechanismBar(DEAD_FIGHT_MECHANISM_BAR_ID)
    end
end

---销毁死斗爆炸特效子弹和水墙导弹并把UUID清零，允许重复调用而不会重复销毁。
---@return nil
function XChar8056:DestroyDeadFightWallMissile()
    local closeMissileUUID = self._deadFightWallCloseMissileUUID
    self:SetSyncValue("_deadFightWallCloseMissileUUID", 0)
    if closeMissileUUID > 0 then
        self._proxy:DestroyMissileByUUID(closeMissileUUID)
    end
    local effectMissileUUID = tonumber(self._deadFightEffectMissileUUID) or 0
    if effectMissileUUID > 0 then
        self._proxy:DestroyMissileByUUID(effectMissileUUID)
    end
    self:SetSyncValue("_deadFightEffectMissileUUID", 0)

    local missileUUID = tonumber(self._deadFightWallMissileUUID) or 0
    if missileUUID > 0 then
        self._proxy:DestroyMissileByUUID(missileUUID)
    end
    self:SetSyncValue("_deadFightWallMissileUUID", 0)
    self:RefreshMechanismParalysisImmunity()
end

---玩家角力成功时立即结束水牢，不再等待原18/20秒时间轴，也不保留目标死亡判定。
---@return nil
function XChar8056:CloseDeadFightWallOnWrestleSuccess()
    -- 统一出口先结束判定窗口、摘除同步UUID，重复结果事件不会再次清场。
    if self._deadFightActiveStartTime <= 0 or self:TryFailDeadFightOnTargetUnavailable() then
        return
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560036, 1, 0, 0)
    self:EndDeadFightField(false)
end

---清空当前死斗持有的机制条、水墙、水牢和触手，但不修改状态树CombatPhase。
---进入新死斗、失败分支和实际到期清场都会复用该函数。
---@param delayPrisonDestroy boolean
---@param delayTentacleDestroy boolean
---@return nil
function XChar8056:CleanupDeadFightObjects(delayPrisonDestroy, delayTentacleDestroy)
    self:PublishDeadFightForceLock(0)
    self._proxy:RemoveBuff(self._uuid, 80560043)
    self._proxy:RemoveBuff(self._uuid, 80560018)
    self:SetSyncValue("_deadFightForceThreatTargetUUID", 0)
    self:SetSyncValue("_deadFightForceThreatBuffUUID", 0)
    -- Hide接口按机制条ID关闭，不依赖ShowMechanismBar的返回值。
    self._proxy:HideMechanismBar(DEAD_FIGHT_MECHANISM_BAR_ID)
    self:DestroyDeadFightWallMissile()
    self:DestroyNpcIfExists(self._deadFightRetiringPrisonUUID)
    self:SetSyncValue("_deadFightRetiringPrisonUUID", 0)
    self:SetSyncValue("_deadFightRetiringPrisonDeadline", 0)

    -- 先摘除成员变量，再处理局部UUID，避免后续回调把旧对象误认为当前对象。
    local prisonUUID = self._deadFightPrisonUUID
    self:SetSyncValue("_deadFightPrisonUUID", 0)
    if delayPrisonDestroy and self:ActorExists(prisonUUID) then
        self:SetSyncValue("_deadFightRetiringPrisonUUID", prisonUUID)
        self:SetSyncValue("_deadFightRetiringPrisonDeadline", self._proxy:GetFightTime() + 4)
        self._proxy:ApplyMagic(self._uuid, prisonUUID, 8072004, 1, 0, 0)
        self._proxy:AddTimerTask(4, function()
            self:DestroyNpcIfExists(prisonUUID)
            if self._deadFightRetiringPrisonUUID == prisonUUID then
                self:SetSyncValue("_deadFightRetiringPrisonUUID", 0)
                self:SetSyncValue("_deadFightRetiringPrisonDeadline", 0)
                self:ReleaseDeadFightGaugeLock()
            end
            self:RefreshMechanismParalysisImmunity()
        end)
    else
        self:DestroyNpcIfExists(prisonUUID)
    end
    self:RefreshMechanismParalysisImmunity()

    -- 触手使用NpcDie保留死亡流程；延迟清场时Timer只捕获本轮局部UUID。
    local tentacle1 = self._deadFightTentacle1UUID
    local tentacle2 = self._deadFightTentacle2UUID
    self:SetSyncValue("_deadFightTentacle1UUID", 0)
    self:SetSyncValue("_deadFightTentacle2UUID", 0)
    if delayTentacleDestroy then
        self._proxy:AddTimerTask(2, function()
            self:KillNpcIfExists(tentacle1)
            self:KillNpcIfExists(tentacle2)
        end)
    else
        self:KillNpcIfExists(tentacle1)
        self:KillNpcIfExists(tentacle2)
    end
end

---把水牢内外的对应目标发布给各端表现脚本；接管时场外触手已清退，不再分配。
---@param targetUUID number
---@param outsidePlayer1 number|nil
---@param outsidePlayer2 number|nil
---@return nil
function XChar8056:PublishDeadFightForceLock(targetUUID, outsidePlayer1, outsidePlayer2)
    local proxy = self._proxy
    if targetUUID > 0 then
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_BOSS_MEMORY_KEY, self._uuid)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_TENTACLE_1_MEMORY_KEY, outsidePlayer1 and outsidePlayer1 > 0 and self._deadFightTentacle1UUID or 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_TENTACLE_2_MEMORY_KEY, outsidePlayer2 and outsidePlayer2 > 0 and self._deadFightTentacle2UUID or 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_1_MEMORY_KEY, outsidePlayer1 or 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_2_MEMORY_KEY, outsidePlayer2 or 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_PLAYER_MEMORY_KEY, targetUUID)
        if IsDebug then
            Debug(format("[8056DeadFightLock] 已发布水牢目标%d，千子%d。", targetUUID, self._uuid))
        end
    elseif proxy:CheckLevelMemoryInt(DEAD_FIGHT_LOCK_BOSS_MEMORY_KEY) and proxy:GetLevelMemoryInt(DEAD_FIGHT_LOCK_BOSS_MEMORY_KEY) == self._uuid then
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_PLAYER_MEMORY_KEY, 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_1_MEMORY_KEY, 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_2_MEMORY_KEY, 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_TENTACLE_1_MEMORY_KEY, 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_TENTACLE_2_MEMORY_KEY, 0)
        proxy:SetLevelMemoryInt(DEAD_FIGHT_LOCK_BOSS_MEMORY_KEY, 0)
    end
end

---开始新一轮死斗前，使旧Timer失效、清除遗留动态对象并重置本轮状态。
---@return nil
function XChar8056:ResetDeadFightRuntime()
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, DEAD_FIGHT_PENALTY_READY_KEY, false)
    end
    self:SetSyncValue("_deadFightEpoch", (self._deadFightEpoch or 0) + 1)
    self:CleanupDeadFightObjects(false, false)
    self:SetSyncValue("_deadFightTargetUUID", 0)
    self:SetSyncValue("_deadFightSelectReady", false)
    self:SetSyncValue("_deadFightActiveStartTime", 0)
    self._deadFightFieldNextPollTime = 0
    self:SetSyncValue("_deadFightWallCloseDeadline", 0)
    self:SetSyncValue("_deadFightWaitingWrestle", false)
    self:SetSyncValue("_deadFightWrestleFailed", false)
    self:SetSyncValue("_deadFightTimeoutDeathExempt", false)
    self:SetSyncValue("_deadFightTargetActionStartTime", 0)
    self:SetSyncValue("_deadFightPrisonDestroyed", false)
    self:SetSyncValue("_deadFightWallClosed", false)
    self:SetSyncValue("_deadFightTargetDeathFallbackTriggered", false)
    self:SetSyncValue("_deadFightTargetDeathPenaltyPending", false)
    self:SetSyncValue("_deadFightFailureLaserTeleportPending", false)
    self:SetSyncValue("_deadFightFailureLaserTeleportDeadline", 0)
    self:SetSyncValue("_deadFightTaskDeadline", 0)
end

---只检查留在水牢内的本轮目标；场外玩家或后来获得普通仇恨的玩家掉线不结算水牢。
---@param offlineTargetUUID number|nil 原生角力已确认掉线的玩家UUID
---@return boolean
function XChar8056:TryFailDeadFightOnTargetUnavailable(offlineTargetUUID)
    local targetUUID = self._deadFightTargetUUID
    if self._deadFightActiveStartTime <= 0 or targetUUID <= 0 or self._deadFightTargetDeathFallbackTriggered then
        return false
    end
    if targetUUID == offlineTargetUUID or self._proxy:CheckNpcIsDisconnect(targetUUID) then
        self:TriggerDeadFightTargetDeathFallback(targetUUID, "TargetDisconnect", true)
        return true
    end
    if not self._deadFightTimeoutDeathExempt and not self:ActorExists(targetUUID) then
        self:TriggerDeadFightTargetDeathFallback(targetUUID, "TargetMissing")
        return true
    end
    return false
end

---水牢持续期间，被选中的玩家死亡或掉线时立即清场；惩罚激光沿用原有动作衔接。
---@param npcUUID number
---@param source string
---@param disconnected boolean|nil 掉线不走超时角力致死豁免
---@return nil
function XChar8056:TriggerDeadFightTargetDeathFallback(npcUUID, source, disconnected)
    if self._deadFightTargetDeathFallbackTriggered or self._deadFightTimeoutDeathExempt and not disconnected or self._deadFightActiveStartTime <= 0 or npcUUID ~= self._deadFightTargetUUID then
        return
    end
    local now = self._proxy:GetFightTime()
    local wrestleBusy = self._wrestle2Active or self._wrestle2CounterDeadline > now or self._nonTParryActive and self._nonTParryFlowState ~= 0
    if not wrestleBusy and (self._deadFightWallCloseDeadline > 0 and now >= self._deadFightWallCloseDeadline
        or not self._deadFightWaitingWrestle and not self._deadFightWallClosed and now >= self._deadFightActiveStartTime + DEAD_FIGHT_RESULT_TIME) then
        -- 实际截止时间已到且不再被角力占用，不把结束后的目标失效算作水牢失败。
        self:EndDeadFightField(true)
        return
    end
    self:SetSyncValue("_deadFightTargetDeathFallbackTriggered", true)
    self:SetSyncValue("_deadFightTargetDeathPenaltyPending", true)
    if IsDebug then
        Warning("死斗水牢目标失效，清场后等待当前动作结束再进入惩罚分支。Target=" .. tostring(npcUUID) .. "，Source=" .. source)
    end
    -- 统一结束本轮时间轴并使旧回调失效，避免惩罚开始后再次清场或改变Boss状态。
    self:EndDeadFightField(false)

    -- 80560044仅清掉水牢表现；80560021是树内抢占条件，不能在动作尚未结束时发送。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560044, 1, 0, 0)
    self:TryStartDeadFightDeathPenalty(false)
end

---正常动作退出时立即发布惩罚请求；缺失退出事件时仅在无当前技能且不被Break/FC/角力占用时补发。
---@param actionFinished boolean
---@return nil
function XChar8056:TryStartDeadFightDeathPenalty(actionFinished)
    if not self._deadFightTargetDeathPenaltyPending or self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if self._wrestle2Active or self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return
    end
    if not actionFinished and self._proxy:TryGetCurrentAction(self._uuid) then
        return
    end
    local context = self:GetSequenceContext()
    if not context or context.Blackboard:GetBool(DEAD_FIGHT_PENALTY_READY_KEY) then
        return
    end
    -- 发布持久黑板请求，直到惩罚入口确认才消费；换端丢Buff也不能丢失失败分支。
    self:SetSequenceBool(context, DEAD_FIGHT_PENALTY_READY_KEY, true)
    self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
    self:SyncNonTParryStateTree()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560021, 1, 0, 0)
end

---每个客户端只给已完成本地资源加载的当前露西亚角色挂一次镜头屏蔽。
---@return nil
function XChar8056:TryApplyOpeningCameraProtection()
    if not XMain.IsClient or self._deathBehaviorStopped then
        return
    end
    local proxy = self._proxy
    local playerUUID = proxy:GetLocalPlayerNpcId()
    if playerUUID <= 0 then
        return
    end
    local player = proxy.Level:GetActor(playerUUID)
    local model = player and player.RLNpc
    if not player or not player.IsLocalControl or not model or not model.LoadCompleted then
        return
    end
    local template = proxy:GetNpcTemplate(playerUUID)
    if template and (template.Id == 1051 or template.Id == 1056) and not proxy:CheckBuffByKind(playerUUID, 80560096) then
        proxy:ApplyMagic(proxy:GetSelfNpcId(), playerUUID, 80560096, 1)
    end
end

---死亡事件可能先于引擎清仇恨；下一帧检查仍可战斗的玩家。

---@return nil
function XChar8056:ScheduleThreatRefresh()
    if self._threatRefreshPending then
        return
    end
    self._threatRefreshPending = true
    self._proxy:AddTimerTask(0.01, function()
        self._threatRefreshPending = false
        if not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid) then
            self:TryAddInitialThreatToPlayers()
        end
    end)
end

---统一按0.1秒检查场地与目标，不再逐次创建闭包或递归注册Timer。
---@param forcePoll boolean|nil
---@return nil
function XChar8056:TickDeadFightField(forcePoll)
    local startTime = self._deadFightActiveStartTime
    if startTime <= 0 or self._deathBehaviorStopped then
        return
    end
    local now = self._proxy:GetFightTime()
    if not forcePoll and now < self._deadFightFieldNextPollTime then
        return
    end
    self._deadFightFieldNextPollTime = now + DEAD_FIGHT_TARGET_DEATH_POLL_INTERVAL
    self:EnsureDeadFightGaugeLocks()
    local targetUUID = self._deadFightTargetUUID
    if targetUUID <= 0 then
        self:EndDeadFightField(false)
        return
    end
    if self:TryFailDeadFightOnTargetUnavailable() then
        return
    end
    if not self._deadFightTimeoutDeathExempt and self._proxy:IsNpcDead(targetUUID) then
        self:TriggerDeadFightTargetDeathFallback(targetUUID, "IsNpcDeadPoll")
        return
    end
    if self._deadFightTentacle1UUID > 0 or self._deadFightTentacle2UUID > 0 then
        self:RefreshDeadFightTentacleBar(0)
    end
    local elapsed = now - startTime
    if not self._deadFightPrisonDestroyed and elapsed >= DEAD_FIGHT_PRISON_DESTROY_TIME then
        local prisonUUID = self._deadFightPrisonUUID
        self:SetSyncValue("_deadFightPrisonUUID", 0)
        self:SetSyncValue("_deadFightPrisonDestroyed", true)
        self:DestroyNpcIfExists(prisonUUID)
    end
    local wrestleBusy = self._wrestle2Active or self._wrestle2CounterDeadline > now or self._nonTParryActive and self._nonTParryFlowState ~= 0
    if elapsed >= DEAD_FIGHT_WALL_CLOSE_TIME and wrestleBusy then
        self:SetSyncValue("_deadFightWaitingWrestle", true)
        if self._deadFightWallCloseDeadline > 0 then
            -- 在收尾开始后才进入角力时，撤销尚未结束的收尾，水牢继续保持。
            self:SetSyncValue("_deadFightWallCloseDeadline", 0)
            self:SetSyncValue("_deadFightWallClosed", false)
            local closeMissileUUID = self._deadFightWallCloseMissileUUID
            self:SetSyncValue("_deadFightWallCloseMissileUUID", 0)
            if closeMissileUUID > 0 then
                self._proxy:DestroyMissileByUUID(closeMissileUUID)
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 80560012, 1, 0, 0)
        end
        return
    end
    if elapsed >= DEAD_FIGHT_WALL_CLOSE_TIME and not self._deadFightWallClosed then
        if elapsed >= DEAD_FIGHT_RESULT_TIME and not self._deadFightWaitingWrestle then
            -- 无角力且原截止时间已过，直接正常清场，不重新补一轮两秒收尾。
            self:EndDeadFightField(true)
            return
        end
        self:BeginDeadFightWallClose(now)
    end
    local closeDeadline = self._deadFightWallCloseDeadline
    if closeDeadline <= 0 then
        return
    end
    if now >= closeDeadline then
        self:EndDeadFightField(true)
    elseif self._deadFightWallCloseMissileUUID == 0 and now >= closeDeadline - DEAD_FIGHT_END_EXPLOSION_LEAD_TIME then
        -- 不再发射预警，直接在原来的时点播放水墙中心的爆炸。
        local found, x, y, z = self._proxy:TryGetMissilePositionByUUIDOptimise(self._deadFightWallMissileUUID)
        if not found then
            x, y, z = DEAD_FIGHT_PRISON_POS.x, DEAD_FIGHT_PRISON_POS.y, DEAD_FIGHT_PRISON_POS.z
        end
        local _, explosionUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, DEAD_FIGHT_END_EXPLOSION_LAUNCH_ID, DEAD_FIGHT_END_EXPLOSION_MISSILE_ID, x, y, z, x, y, z, 1)
        self:SetSyncValue("_deadFightWallCloseMissileUUID", explosionUUID or 0)
    end
end

---正常水牢收尾保留两秒结算窗口，爆炸由场地轮询按结算截止时间触发。
---@param now number
---@return nil
function XChar8056:BeginDeadFightWallClose(now)
    if self._deadFightActiveStartTime <= 0 or self._deadFightWallClosed then
        return
    end
    self:SetSyncValue("_deadFightWallClosed", true)
    self:SetSyncValue("_deadFightWallCloseDeadline", max(self._deadFightActiveStartTime + DEAD_FIGHT_RESULT_TIME, now + DEAD_FIGHT_WALL_CLOSE_DURATION))
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560013, 1, 0, 0)
end

---成功、正常到期、死亡失败或异常中止共用清理；先结束判定窗口，再销毁对象，避免死亡回调反向进入激光。
---@param delayTentacleDestroy boolean
---@return nil
function XChar8056:EndDeadFightField(delayTentacleDestroy)
    if self._deadFightActiveStartTime <= 0 then
        return
    end
    self:SetSyncValue("_deadFightEpoch", self._deadFightEpoch + 1)
    self:SetSyncValue("_deadFightActiveStartTime", 0)
    self:SetSyncValue("_deadFightTargetUUID", 0)
    self:SetSyncValue("_deadFightWallCloseDeadline", 0)
    self:SetSyncValue("_deadFightWaitingWrestle", false)
    self:SetSyncValue("_deadFightWrestleFailed", false)
    self:SetSyncValue("_deadFightTimeoutDeathExempt", false)
    self._deadFightFieldNextPollTime = 0
    if not self._deadFightWallClosed then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560013, 1, 0, 0)
    end
    self:SetSyncValue("_deadFightWallClosed", true)
    self:CleanupDeadFightObjects(false, delayTentacleDestroy)
    self:ReleaseDeadFightGaugeLock()
end

---真实中断水牢时使准备Timer失效；主控切换不调用此出口。
---@return nil
function XChar8056:InterruptDeadFightField()
    if not self._deadFightGaugeLocked then
        return
    end
    if self._deadFightActiveStartTime > 0 then
        self:EndDeadFightField(false)
    else
        self:SetSyncValue("_deadFightEpoch", self._deadFightEpoch + 1)
        self:CleanupDeadFightObjects(false, false)
        self:ReleaseDeadFightGaugeLock()
    end
end

---Buff移除和原生瘫痪退出并非同一步；保留等待到Flag及FSM都已释放，避免收尾技能抢占动画。
---@return boolean
function XChar8056:IsFcParalysisPending()
    if self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return true
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    return npc ~= nil and (npc:CheckFlag(Paralysis) or npc.FSMComponent:IsNpcParalyzed())
end

---不另放瘫痪技能、不重复添加1200028，由原生ParalysisComponent接管动画。
---若状态树已抢放技能，停止该技能并恢复被覆盖的原生瘫痪表现；投技保持底层延迟规则。
---@param contextId number
---@return nil
function XChar8056:BeginFcParalysisWait(contextId)
    if not self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) or self:IsOdBreakExclusive() then
        -- Break与FC重叠时保留当前动作，不Abort、不重新进入原生瘫痪。
        self:PollFcParalysisWait(contextId)
        return
    end
    self:InterruptDeadFightField()
    self:SetNormalCounterRequest(false)
    self._counterHitFeedbackTargetUUID = 0
    local npc = self._proxy.Level:GetActor(self._uuid)
    local hasAction = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction and npc and not npc.IsInThrow and not self._proxy:IsNpcDead(self._uuid) then
        if npc.FSMComponent:IsNpcParalyzed() then
            -- 原生FSM已瘫痪时AbortAction会直接返回；只清理越过释放检查的残留技能，不切走瘫痪状态。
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

---只等待真实Buff移除，不自行倒计时、扣OD或触发FC；结束后恢复当前阶段及已排队的角力流程。
---@param contextId number
---@return nil
function XChar8056:PollFcParalysisWait(contextId)
    local context = self:GetSequenceContext()
    if not context or self:IsFcParalysisPending() then
        self:SetStateTreeTaskStatus(contextId, Running)
        return
    end
    self:SetSequenceBool(context, FC_PARALYSIS_ACTIVE_KEY, false)
    self:SetSequenceBool(context, BREAK_FC_HOLD_KEY, false)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
    if self._wrestle2Active then
        self:TryEnterWrestle2StateTree()
    elseif self._wrestle2ReturnOD2Pending then
        self:TryReturnWrestle2OD2()
    end
end

function XChar8056:GetOverDriveStateValue()
    local state = self._proxy:GetNpcOverDriveState(self._uuid)
    return type(state) == "number" and state or ToInt32(state)
end

---覆盖Break成立到持续结束之间的间隙；8056054恢复动作期间允许普通破韧。
---@return boolean
function XChar8056:IsOdBreakExclusive()
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8056054) then
        return false
    end
    if self:GetOverDriveStateValue() == Break then
        return true
    end
    local context = self:GetSequenceContext()
    return context and (context.Blackboard:GetBool(OD_BREAK_REQUEST_KEY) or context.Blackboard:GetBool(OD_BREAK_ACTIVE_KEY)) or false
end

---按真实OD和Break持有阶段补缺失Buff；换端首帧恢复，后续每0.25秒校准，不重复播放反馈。
---@return nil
function XChar8056:RefreshCombatPhaseBuffs()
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
    local blackboard = context.Blackboard
    local breakHolding = (odState == Break or blackboard:GetBool(OD_BREAK_REQUEST_KEY) or blackboard:GetBool(OD_BREAK_ACTIVE_KEY)) and not self._proxy:CheckNpcCurrentAction(self._uuid, 8056054)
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

---白龙Break同款：锁破韧、锁削韧、锁必杀打断；只记录本次新增的锁，换端补缺失项。
---@param contextId number|nil
---@return nil
function XChar8056:ApplyBreakGameplayLocks(contextId)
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
        self:SetStateTreeTaskStatus(contextId, Succeeded)
    end
end

---恢复动作起播时只释放Break自身持有的锁，保留水牢、激光或角力仍持有的韧性锁。
---@return nil
function XChar8056:ReleaseBreakGameplayLocks()
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local mask = context.Blackboard:GetInt(OD_BREAK_LOCKS_KEY)
    self:SetSequenceInt(context, OD_BREAK_LOCKS_KEY, 0)
    if mask % 2 == 1 and not self._deadFightGaugeLocked and not self._laserGaugeLocked and not self._wrestle2Active then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1, 0, 0)
    end
    if mask % 4 >= 2 and not self._deadFightGaugeLocked and not self._laserGaugeLocked and not self._wrestle2Active then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000470, 1, 0, 0)
    end
    if mask >= 4 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005907, 1, 0, 0)
    end
end

---全体上场玩家各收到一组反馈；同步请求位防止换端重播、任务重试重复发放。
---GetPlayerNpcList遍历关卡所有玩家控制器，不只取本端/仇恨目标，也不按存活状态过滤。
---@return nil
function XChar8056:ApplyOdBreakEnterEffects()
    local context = self:GetSequenceContext()
    if context then
        if context.Blackboard:GetBool(OD_BREAK_REQUEST_KEY) then
            return
        end
        self:SetSequenceBool(context, OD_BREAK_REQUEST_KEY, true)
    end
    -- 事件可能发生在Tag确认暂停期间，此时取不到任务Context；用阶段标记衔接恢复后的首次任务。
    if self._proxy:CheckBuffByKind(self._uuid, 80560009) then
        return
    end
    self:SetNormalCounterRequest(false)
    self._counterHitFeedbackTargetUUID = 0
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560009, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0) -- 移除OD减伤。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005302, 1, 0, 0) -- 白龙同款Boss短暂停顿。
    if IsDebug then
        Warning("Break开始")
    end
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        local player = players[i]
        self._proxy:ApplyMagic(self._uuid, player, 8005302, 1, 0, 0) -- 全员短暂停顿。
        self._proxy:ApplyMagic(self._uuid, player, 8005201, 1, 0, 0) -- 全员Break碎屏。
        self._proxy:ApplyMagic(self._uuid, player, 8005401, 1, 0, 0) -- 全员FOV拉近，仅添加一次。
    end
    self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005174, 1) -- 白龙Break开始/循环超算表现，无伤害。
end

---只负责一次性效果及机制清理，8056052由同叶的无目标动作任务唯一负责。
---@param contextId number|nil
---@return nil
function XChar8056:BeginOdBreak(contextId)
    self:ApplyOdBreakEnterEffects()
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, FC_PARALYSIS_ACTIVE_KEY, false)
        self:SetSequenceBool(context, BREAK_FC_HOLD_KEY, false)
    end
    self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
    if self._nonTParryActive then
        self:ClearNonTParry()
    end
    if self._wrestle2Active or self._wrestle2OwnedLocks > 0 then
        -- Break已经成立，结束脚本持有的角力保护/镜头；迟到的End不再申请返回OD2。
        self:FinishWrestle2(false)
    end
    self:InterruptDeadFightField()
    self:SyncNonTParryStateTree()
    if contextId then
        self:SetStateTreeTaskStatus(contextId, Succeeded)
    end
end

---循环叶唯一的恢复入口：FC和原生Break都结束才播放8056054。
---@param contextId number
function XChar8056:PollBreakRecovery(contextId)
    local context = self:GetSequenceContext()
    if context then
        local ready = self:GetOverDriveStateValue() == Accumulate
            and not self:IsFcParalysisPending() and not self._proxy.Level:IsPerformScaleActive()
        self:SetSequenceBool(context, "BreakRecoveryReady", ready)
    end
    self:SetStateTreeTaskStatus(contextId, Running)
end

---收到NpcODExitBreakAfter并播放Break结束动作时，补充原脚本退出标记80560010。
---@param contextId number
---@return nil
function XChar8056:ApplyOdBreakExitEffects(contextId)
    self:ReleaseBreakGameplayLocks()
    if self._proxy:CheckBuffByKind(self._uuid, 80560009) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560010, 1, 0, 0)
        self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005176, 1) -- 白龙Break结束超算表现。
    end
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---8056030之后开始死斗准备：清理旧运行态，添加死斗标记并锁定OD条与韧性条。
---水牢实际清场才释放锁定，触手机制条的15秒不影响锁定。
---@param contextId number
---@return nil
function XChar8056:BeginDeadFightPrepare(contextId)
    if IsDebug then
        Warning("死斗位移")
    end
    self:ResetDeadFightRuntime()
    self:EnsureDeadFightGaugeLocks()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560019, 1, 0, 0)
    self:StartDeadFightTaskDelay(contextId, DEAD_FIGHT_PREPARE_MOVE_DELAY)
end

---8056030准备演出满1秒后，将Boss强制移动并转向死斗中央。
---位置来自DEAD_FIGHT_CENTER_POS，与中央水牢的生成位置不是同一组坐标。
---@param contextId number
---@return nil
function XChar8056:FinishDeadFightPrepare(contextId)
    self._proxy:SetNpcPositionOptimise(self._uuid, DEAD_FIGHT_CENTER_POS.x, DEAD_FIGHT_CENTER_POS.y, DEAD_FIGHT_CENTER_POS.z, true)
    self._proxy:SetNpcRotationOptimise(self._uuid, DEAD_FIGHT_CENTER_ROTATION.x, DEAD_FIGHT_CENTER_ROTATION.y, DEAD_FIGHT_CENTER_ROTATION.z)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---8056037开始时生成中央水牢Npc 8072，并安排1秒后的死斗激活标记80560016。
---正式水墙效果留到80560032落地爆炸时施加；80560082强仇在8056039起播和结束时重新选人施加。
---生成成功后立即回报Succeeded，因此不会阻断8056037到8056038的连续动作。
---@param contextId number
---@return nil
function XChar8056:CreateDeadFightPrison(contextId)
    -- 已落地/已选人或中央实体仍存在时只恢复流程，不销毁再生成水牢。
    if self._deadFightSelectReady or self:ActorExists(self._deadFightPrisonUUID) then
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return
    end
    self:DestroyNpcIfExists(self._deadFightPrisonUUID)
    self:SetSyncValue("_deadFightPrisonUUID", self._proxy:GenerateNpcOptimise(8072, Camp1, DEAD_FIGHT_PRISON_POS.x, DEAD_FIGHT_PRISON_POS.y, DEAD_FIGHT_PRISON_POS.z, DEAD_FIGHT_PRISON_ROTATION.x, DEAD_FIGHT_PRISON_ROTATION.y, DEAD_FIGHT_PRISON_ROTATION.z))

    if not self:ActorExists(self._deadFightPrisonUUID) then
        self:RefreshMechanismParalysisImmunity()
        self:SetStateTreeTaskStatus(contextId, Failed)
        return
    end

    self:RefreshMechanismParalysisImmunity()

    -- Timer同时校验死斗代次和水牢存活，防止清场后旧回调重新施加效果。
    local epoch = self._deadFightEpoch
    local prisonUUID = self._deadFightPrisonUUID
    self._proxy:AddTimerTask(DEAD_FIGHT_PRISON_ACTIVATE_DELAY, function()
        if epoch ~= self._deadFightEpoch or not self:ActorExists(prisonUUID) then
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560016, 1, 0, 0)
    end)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---兼容状态树显式调用：确认水牢仍存在后立即添加死斗开始标记80560016。
---当前创建函数自身也安排了延时激活，因此重复施加应由Magic配置保证幂等。
---@param contextId number
---@return nil
function XChar8056:ActivateDeadFightPrison(contextId)
    if not self:ActorExists(self._deadFightPrisonUUID) then
        self:SetStateTreeTaskStatus(contextId, Failed)
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560016, 1, 0, 0)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---8056038开始时为水牢和所有玩家布置预警，并启动2秒/6秒两个阶段回调。
---2秒：水牢施加8072001；6秒：落地爆炸、范围选人和水墙/触手同步建立。
---@param contextId number
---@return nil
function XChar8056:ArmDeadFightPrison(contextId)
    -- 落地已结算时不重启预警，也不因中央8072已退场而误报失败。
    if self._deadFightSelectReady then
        self:SetStateTreeTaskStatus(contextId, Running)
        return
    end
    local prisonUUID = self._deadFightPrisonUUID
    if not self:ActorExists(prisonUUID) then
        self:SetStateTreeTaskStatus(contextId, Failed)
        return
    end

    -- 水牢自身的预警/机制效果。
    self._proxy:ApplyMagic(self._uuid, prisonUUID, 80560030, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, prisonUUID, 80560031, 1, 0, 0)

    -- 强制玩家朝向Boss，并同步原脚本的两种玩家预警效果。
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        local player = players[i]
        self._proxy:SetNpcFaceToSearchTarget(player, self._uuid)
        self._proxy:ApplyMagic(self._uuid, player, 80560033, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, player, 80560034, 1, 0, 0)
    end

    local epoch = self._deadFightEpoch
    self:SetSyncValue("_deadFightSelectReady", false)

    -- 两个Timer是动作演出期间的兜底时序；任何旧代次回调都不能操作新一轮水牢。
    self._proxy:AddTimerTask(DEAD_FIGHT_PRISON_PULSE_DELAY, function()
        if epoch ~= self._deadFightEpoch or not self:ActorExists(prisonUUID) then
            return
        end
        self._proxy:ApplyMagic(self._uuid, prisonUUID, 8072001, 1, 0, 0)
    end)
    self._proxy:AddTimerTask(DEAD_FIGHT_PRISON_PULSE_DELAY + DEAD_FIGHT_PRISON_FINISH_DELAY, function()
        if epoch ~= self._deadFightEpoch or not self:ActorExists(prisonUUID) then
            return
        end
        self:ResolveDeadFightPrisonImpact()
    end)
    self:SetStateTreeTaskStatus(contextId, Running)
end

---状态树分段任务：预警开始2秒后显示水牢分摊圈8072001。
---随后使用通用延时等待4秒，让8056038动作内的总准备时间达到约6秒。
---@param contextId number
---@return nil
function XChar8056:PulseDeadFightPrison(contextId)
    if not self:ActorExists(self._deadFightPrisonUUID) then
        self:SetStateTreeTaskStatus(contextId, Failed)
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._deadFightPrisonUUID, 8072001, 1, 0, 0)
    self:StartDeadFightTaskDelay(contextId, DEAD_FIGHT_PRISON_FINISH_DELAY)
end

---兼容状态树分段入口：落地爆炸时同步结算范围选人和场地效果。
---与8056038的6秒Timer复用同一入口，防止重复生成水墙或重置场地计时。
---@param contextId number
---@return nil
function XChar8056:FinishArmDeadFightPrison(contextId)
    if not self._deadFightSelectReady and not self:ActorExists(self._deadFightPrisonUUID) then
        self:SetStateTreeTaskStatus(contextId, Failed)
        return
    end

    self:ResolveDeadFightPrisonImpact()
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---8056039起播和结束时分别按当前距离选取最近玩家，施加80560082强仇。
---不复用落地选人结果；过滤死亡及断线玩家，距离相同时按UUID取较小者。
---@return nil
function XChar8056:ApplyDeadFightNearestForceThreat()
    -- 换端或动作退出通知迟到时，已清场的水牢不能重新给后续技能写强仇目标。
    if self._deadFightActiveStartTime <= 0 then
        return
    end
    local proxy = self._proxy
    local uuid = self._uuid
    local players = proxy:GetPlayerNpcList()
    local nearestUUID, nearestDistance = 0, 0
    for i = 1, #players do
        local playerUUID = players[i]
        if self:ActorExists(playerUUID) and not proxy:IsNpcDead(playerUUID) and not proxy:CheckNpcIsDisconnect(playerUUID) then
            local distance = proxy:GetNpcDistance(uuid, playerUUID, false)
            if nearestUUID == 0 or distance < nearestDistance or distance == nearestDistance and playerUUID < nearestUUID then
                nearestUUID, nearestDistance = playerUUID, distance
            end
        end
    end
    if nearestUUID > 0 then
        proxy:ApplyMagic(uuid, nearestUUID, DEAD_FIGHT_FORCE_THREAT_BUFF_ID, 1, 0, 0)
    end
end

---每个死斗技能释放前，为8056039最后施加80560082的有效目标补一次普通仇恨。
---原Buff到期或死斗清场后停止，不重加Buff、不续时，也不重新按距离选人。
---@return nil
function XChar8056:AddDeadFightTargetThreat()
    local targetUUID = self._deadFightForceThreatTargetUUID
    local buffUUID = self._deadFightForceThreatBuffUUID
    if targetUUID <= 0 or buffUUID <= 0 or self._deadFightTargetDeathFallbackTriggered then
        return
    end
    local proxy = self._proxy
    if not self:ActorExists(targetUUID) or proxy:IsNpcDead(targetUUID) or proxy:CheckNpcIsDisconnect(targetUUID) then
        return
    end
    local uuid = self._uuid
    local targetNpc = proxy.Level:GetActor(targetUUID)
    local found, buff = targetNpc.BuffComponent:GetBuffTable():TryGetValue(buffUUID)
    if not found or buff.IsEnd or not buff.IsActivated then
        return
    end
    local maxThreatTarget = proxy:GetMaxThreatValueNpc(uuid)
    local maxThreatValue = maxThreatTarget > 0 and proxy:GetThreatValue(uuid, maxThreatTarget) or 0
    local targetThreatValue = proxy:GetThreatValue(uuid, targetUUID)
    local value = min(MAX_THREAT_VALUE, maxThreatValue + DEAD_FIGHT_THREAT_BONUS) - targetThreatValue
    if value > 0 then
        -- 关闭普通一仇换位后的额外加值，按本次计算的差额添加，避免二次加值溢出。
        local npc = proxy.Level:GetActor(uuid)
        npc.ThreatComponent:AddThreat(targetNpc, 0, value, false, true)
    end
end

---80560032落地爆炸时完成一次性选人和场地建立；不等待8056038动作结束。
---@return nil
function XChar8056:ResolveDeadFightPrisonImpact()
    local prisonUUID = self._deadFightPrisonUUID
    if self._deadFightSelectReady or not self:ActorExists(prisonUUID) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, prisonUUID, 80560032, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560029, 1, 0, 0)
    local targetUUID = self:SelectDeadFightTarget()
    self:SetSyncValue("_deadFightTargetUUID", targetUUID)
    self:SetSyncValue("_deadFightSelectReady", true)
    -- 无有效目标时也移出全部玩家，随后由状态树的失败出口进入惩罚。
    local padPlayer1, padPlayer2, sparePlayer = self:MoveOtherPlayersOutside(targetUUID)
    if targetUUID > 0 then
        self:CreateDeadFightField(prisonUUID, padPlayer1, padPlayer2, sparePlayer)
    end
end

---取得水牢10米范围内存活、未掉线且距离中心最近的玩家。
---距离相同时按UUID排序，保证多端对同一批候选玩家得到稳定结果；无人符合时返回0。
---@return number
function XChar8056:SelectDeadFightTarget()
    local prisonUUID = self._deadFightPrisonUUID
    if not self:ActorExists(prisonUUID) then
        return 0
    end
    local proxy = self._proxy
    local players = proxy:GetPlayerNpcList()
    local selectedUUID, selectedDistance = 0, 0
    for i = 1, #players do
        local player = players[i]
        -- 范围检测以动态水牢为中心，不能改用 Boss 或特效导弹的位置。
        if self:ActorExists(player) and not proxy:IsNpcDead(player) and not proxy:CheckNpcIsDisconnect(player) and proxy:CheckNpcDistance(prisonUUID, player, DEAD_FIGHT_SELECT_RADIUS) then
            local distance = proxy:GetNpcDistance(prisonUUID, player, false)
            if selectedUUID == 0 or distance < selectedDistance or distance == selectedDistance and player < selectedUUID then
                selectedUUID, selectedDistance = player, distance
            end
        end
    end
    return selectedUUID
end

---把未被水牢选中的玩家传送到场外两处固定落点。
---最近者对应第一处，次近者对应第二处，其余交替落点；被选中者留在水牢内。
---死亡、掉线角色也移出；传送只设置位置，不重置当前动作；目标为0时移出全部角色。
---@param targetUUID number
---@return number padPlayer1
---@return number padPlayer2
---@return number sparePlayer
function XChar8056:MoveOtherPlayersOutside(targetUUID)
    local proxy = self._proxy
    local prisonUUID = self._deadFightPrisonUUID
    local players = proxy:GetPlayerNpcList()
    local firstUUID, firstDistance, secondUUID, secondDistance = 0, 0, 0, 0
    for i = 1, #players do
        local player = players[i]
        if player ~= targetUUID and self:ActorExists(player) then
            local distance = proxy:GetNpcDistance(prisonUUID, player, false)
            if firstUUID == 0 or distance < firstDistance or distance == firstDistance and player < firstUUID then
                secondUUID, secondDistance = firstUUID, firstDistance
                firstUUID, firstDistance = player, distance
            elseif secondUUID == 0 or distance < secondDistance or distance == secondDistance and player < secondUUID then
                secondUUID, secondDistance = player, distance
            end
        end
    end
    local padPlayer1, padPlayer2, sparePlayer = 0, 0, 0
    if firstUUID ~= 0 then
        local position = DEAD_FIGHT_OUTSIDE_POSITIONS[1]
        local alive = not proxy:IsNpcDead(firstUUID)
        proxy:SetNpcPositionOptimise(firstUUID, position.x, position.y, position.z, false)
        if alive and not proxy:CheckNpcIsDisconnect(firstUUID) then
            padPlayer1 = firstUUID
        end
    end
    if secondUUID ~= 0 then
        local position = DEAD_FIGHT_OUTSIDE_POSITIONS[2]
        local alive = not proxy:IsNpcDead(secondUUID)
        proxy:SetNpcPositionOptimise(secondUUID, position.x, position.y, position.z, false)
        if alive and not proxy:CheckNpcIsDisconnect(secondUUID) then
            padPlayer2 = secondUUID
        end
    end
    -- 不限制为两名玩家：无目标或人数更多时，剩余角色也必须移出水牢。
    local outsidePositionIndex = 1
    for i = 1, #players do
        local player = players[i]
        if player ~= targetUUID and player ~= firstUUID and player ~= secondUUID and self:ActorExists(player) then
            local position = DEAD_FIGHT_OUTSIDE_POSITIONS[outsidePositionIndex]
            local alive = not proxy:IsNpcDead(player)
            proxy:SetNpcPositionOptimise(player, position.x, position.y, position.z, false)
            if alive and not proxy:CheckNpcIsDisconnect(player) then
                if outsidePositionIndex == 1 and padPlayer1 == 0 then
                    padPlayer1 = player
                elseif outsidePositionIndex == 2 and padPlayer2 == 0 then
                    padPlayer2 = player
                elseif sparePlayer == 0 then
                    sparePlayer = player
                end
            end
            outsidePositionIndex = 3 - outsidePositionIndex
        end
    end
    return padPlayer1, padPlayer2, sparePlayer
end

---等待落地回调的选人结果；不重新选人、传送或生成场地，动作任务仍负责8056038完成。
---圈内无存活且在线目标时回报Failed；场地提前建立后目标死亡时，仍等待当前8056038结束再走失败出口。
---@param contextId number
---@return boolean
function XChar8056:PollDeadFightTarget(contextId)
    -- 落地效果尚未完成时持续Running；这里没有额外10秒选人超时。
    if not self._deadFightSelectReady then
        if not self:ActorExists(self._deadFightPrisonUUID) then
            self:SetStateTreeTaskStatus(contextId, Failed)
            return true
        end
        self:SetStateTreeTaskStatus(contextId, Running)
        return false
    end

    if self._deadFightTargetDeathFallbackTriggered then
        if self._proxy:CheckNpcCurrentAction(self._uuid, 8056038) then
            self:SetStateTreeTaskStatus(contextId, Running)
            return false
        end
        self:SetStateTreeTaskStatus(contextId, Failed)
        return true
    end

    local targetUUID = self._deadFightTargetUUID
    if targetUUID > 0 and self:ActorExists(targetUUID) then
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return true
    end

    self:SetStateTreeTaskStatus(contextId, Failed)
    return true
end

---在指定位置生成一只场外触手Npc，并补齐原脚本的激活效果。
---生成后立即施加8057002，2秒后再施加8053025和8053006。
---@param position table
---@param rotation table
---@return number tentacleUUID 生成失败返回0
function XChar8056:SpawnDeadFightTentacle(position, rotation)
    local tentacleUUID = self._proxy:GenerateNpcOptimise(self.DeadFightTentacleNpcId, Camp2, position.x, position.y, position.z, rotation.x, rotation.y, rotation.z)
    if not self:ActorExists(tentacleUUID) then
        return 0
    end

    self._proxy:ApplyMagic(self._uuid, tentacleUUID, 8057002, 1, 0, 0)
    -- 延时效果只允许作用于本轮仍存活的触手。
    local epoch = self._deadFightEpoch
    self._proxy:AddTimerTask(2, function()
        if epoch ~= self._deadFightEpoch or not self:ActorExists(tentacleUUID) or self._proxy:IsNpcDead(tentacleUUID) or (tentacleUUID ~= self._deadFightTentacle1UUID and tentacleUUID ~= self._deadFightTentacle2UUID) then
            return
        end
        self._proxy:ApplyMagic(self._uuid, tentacleUUID, 8053025, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, tentacleUUID, 8053006, 1, 0, 0)
    end)
    return tentacleUUID
end

---按 DeadFightTentacleCountByPlayerCount 配置的“玩家数 -> 触手数”显示15秒机制条并生成触手。
---配置数量为0或未配置当前人数时不生成；数量超过坐标数时自动截断。

---@return nil
function XChar8056:SpawnDeadFightTentacles()
    local playerCount = #self._proxy:GetPlayerNpcList()
    local configuredCount = self.DeadFightTentacleCountByPlayerCount[playerCount] or 0
    local tentacleCount = max(0, min(floor(tonumber(configuredCount) or 0), #DEAD_FIGHT_TENTACLE_POSITIONS))
    if tentacleCount <= 0 then
        -- 单人或不生成触手的配置不保留旧轮次的触手倒计时。
        self._proxy:HideMechanismBar(DEAD_FIGHT_MECHANISM_BAR_ID)
        return
    end

    -- 参数含义：机制条ID、15秒当前值、目标值、优先级、归属Boss、属性类型、反向、自动关闭。
    self._proxy:ShowMechanismBar(DEAD_FIGHT_MECHANISM_BAR_ID, DEAD_FIGHT_TENTACLE_BAR_DURATION, 0, 0, self._uuid, 0, true, true)
    for i = 1, #DEAD_FIGHT_TENTACLE_POSITIONS do
        local varName = "_deadFightTentacle" .. i .. "UUID"
        local tentacleUUID = 0
        if i <= tentacleCount then
            tentacleUUID = self:SpawnDeadFightTentacle(DEAD_FIGHT_TENTACLE_POSITIONS[i], DEAD_FIGHT_TENTACLE_ROTATIONS[i])
        end
        self:SetSyncValue(varName, tentacleUUID)
    end
    -- 生成全部失败时不留下只有倒计时、没有实际攻击者的提示。
    self:RefreshDeadFightTentacleBar(0)
end

---向落地回调已经选中的玩家释放8056039；场地已在80560032爆炸时建立，不再重复生成。
---@param contextId number
---@return nil
function XChar8056:CastDeadFightTargetAction(contextId)
    -- 水牢已成功解除或自然结算时，不把清掉的目标UUID误判为进入失败路线。
    if self._deadFightSelectReady and self._deadFightActiveStartTime <= 0 and not self._deadFightTargetDeathFallbackTriggered then
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return
    end
    local targetUUID = self._deadFightTargetUUID
    if targetUUID <= 0 or not self:ActorExists(targetUUID) or self._deadFightActiveStartTime <= 0 then
        self:SetStateTreeTaskStatus(contextId, Failed)
        return
    end

    -- 8056039必须紧接8056038判定结果，因此先终止可能残留的动作再向动态目标释放。
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastActionToTarget(self._uuid, 8056039, targetUUID)
    self:SetSyncValue("_deadFightTargetActionStartTime", self._proxy:GetFightTime())
    self:SetStateTreeTaskStatus(contextId, Running)
end

---落地选人成功后立即创建爆炸子弹、水墙、触手和机制条；同步开始时间用于换端防重复。
---2/15秒节点和21/23秒正常收尾从本次落地建立时计算；角力占用时延后收尾，与8056039动作计时分开。
---@param prisonUUID number
---@param padPlayer1 number
---@param padPlayer2 number
---@param sparePlayer number
---@return nil
function XChar8056:CreateDeadFightField(prisonUUID, padPlayer1, padPlayer2, sparePlayer)
    if self._deadFightActiveStartTime > 0 then
        return
    end
    self:SetSyncValue("_deadFightActiveStartTime", self._proxy:GetFightTime())
    self:SetSyncValue("_deadFightPrisonDestroyed", false)
    self:EnsureDeadFightGaugeLocks()
    self:SetSyncValue("_deadFightWallClosed", false)
    -- 无月环预警标记与死斗场地同步，不再等8056039起播。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80562501, 1, 0, 0)
    -- 80563806是后续爆炸/演出导弹，不参与前面的10米范围选人。
    local _, effectMissileUUID = self._proxy:LaunchMissile(self._uuid, prisonUUID, 80531204, 80563806, 1)
    self:SetSyncValue("_deadFightEffectMissileUUID", effectMissileUUID or 0)
    -- 80560018标记成功路线；其余Magic启动水牢收束和死斗场效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560018, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, prisonUUID, 8072004, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560012, 1, 0, 0)

    -- 80720001返回的第二个值为水墙导弹UUID，必须保存以便实际结算或失败分支销毁。
    local _, wallMissileUUID = self._proxy:LaunchMissile(self._uuid, prisonUUID, 80531204, 80720001, 1)
    self:SetSyncValue("_deadFightWallMissileUUID", wallMissileUUID or 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560043, 1, 0, 0)
    self:SpawnDeadFightTentacles()
    -- 两处传送落点各自离同侧触手最近；用实际分配的落点，避免主端读到远端传送前的坐标。
    local outsidePlayer1, outsidePlayer2 = 0, 0
    if self._deadFightTentacle1UUID > 0 and self._deadFightTentacle2UUID > 0 then
        outsidePlayer1 = padPlayer1 > 0 and padPlayer1 or sparePlayer
        outsidePlayer2 = padPlayer2 > 0 and padPlayer2 or sparePlayer
    elseif self._deadFightTentacle1UUID > 0 then
        outsidePlayer1 = padPlayer1 > 0 and padPlayer1 or padPlayer2
    elseif self._deadFightTentacle2UUID > 0 then
        outsidePlayer2 = padPlayer2 > 0 and padPlayer2 or padPlayer1
    end
    self:PublishDeadFightForceLock(self._deadFightTargetUUID, outsidePlayer1, outsidePlayer2)

    -- 后续场地计时独立运行，不阻塞8056038结束或死斗后OD2技能组。
    self:StartDeadFightFieldLifecycle()
end

---等待8056039实际播放结束，再允许状态树切入死斗后OD2技能组。
---与Break动作相同，使用0.2秒起播保护窗防止CheckNpcAction过早返回false。
---@param contextId number
---@return nil
function XChar8056:PollDeadFightTargetAction(contextId)
    -- 若8056039期间目标死亡，必须让本叶子走Failed出口；否则动作被打断会被误判为成功路线。
    if self._deadFightTargetDeathFallbackTriggered then
        -- 不因目标死亡立刻完成失败任务，否则树仍会提前退出动作叶并播放传送。
        if self._proxy:CheckNpcCurrentAction(self._uuid, 8056039) then
            self:SetStateTreeTaskStatus(contextId, Running)
            return
        end
        self:SetStateTreeTaskStatus(contextId, Failed)
        return
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 8056039) then
        self:SetStateTreeTaskStatus(contextId, Running)
        return
    end

    if self._proxy:GetFightTime() - self._deadFightTargetActionStartTime < 0.2 then
        self:SetStateTreeTaskStatus(contextId, Running)
        return
    end

    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---落地后立即启动统一检查；换端只恢复原绝对时间，不重播收尾子弹或重置截止时间。
---@return nil
function XChar8056:StartDeadFightFieldLifecycle()
    self._deadFightFieldNextPollTime = 0
    self:TickDeadFightField(true)
end

---兼容外部PollDeadFightResult任务，统一使用场地检查结果，不另维护一套18/20秒时序。
---@param contextId number
---@return boolean
function XChar8056:PollDeadFightResult(contextId)
    self:TickDeadFightField(true)
    if self._deadFightTargetDeathFallbackTriggered then
        self:SetStateTreeTaskStatus(contextId, Failed)
        return true
    end
    if self._deadFightActiveStartTime <= 0 then
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return true
    end
    self:SetStateTreeTaskStatus(contextId, Running)
    return false
end

---8056039结束后添加场地建立标记80560020；CombatPhase保持死斗阶段，后跳结束后才进入OD2角力链。
---这里只完成建立标记；OD/韧性解锁、机制条关闭以及触手清场仍由独立生命周期处理。
---@param contextId number
---@return nil
function XChar8056:CompleteDeadFightSuccess(contextId)
    -- 不提前改阶段，避免换端恢复后父状态的CombatPhase条件失效；场地生命周期仍独立运行。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560020, 1, 0, 0)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---完成死斗失败分支的即时清场，并添加80560021开启惩罚激光。
---若选人前就失败，则水牢保留4秒退场效果；已选人后的失败则直接处理当前场地对象。
---@param contextId number
---@return nil
function XChar8056:CompleteDeadFightFailure(contextId)
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceBool(context, DEAD_FIGHT_PENALTY_READY_KEY, false)
    end
    self:SetSyncValue("_wrestle2ReturnOD2Pending", false)
    if self._nonTParryActive then
        self:ClearNonTParry()
    end
    if not self._wrestle2Active and self._wrestle2OwnedLocks > 0 then
        self:FinishWrestle2(false)
    end
    self:ResumeWrestle2StateTree()
    local hadTarget = self._deadFightTargetUUID > 0
    self:SetSyncValue("_deadFightTargetDeathPenaltyPending", false)
    -- 关闭水墙阶段；若还在播放水牢退场，等实体真正消失再释放死斗锁。
    if not self._deadFightWallClosed then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560013, 1, 0, 0)
        self:SetSyncValue("_deadFightWallClosed", true)
    end

    if self._deadFightActiveStartTime > 0 then
        self:EndDeadFightField(false)
    else
        self:CleanupDeadFightObjects(not hadTarget, false)
        if self._deadFightRetiringPrisonUUID <= 0 then
            self:ReleaseDeadFightGaugeLock()
        end
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560021, 1, 0, 0)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---把Boss移动到原8056惩罚激光使用的场边点位，并同步设置Y轴90度朝向。
---@return nil
function XChar8056:MoveToDeadFightFailureLaserPosition()
    self._proxy:SetNpcPositionOptimise(self._uuid, DEAD_FIGHT_FAILURE_LASER_POS.x, DEAD_FIGHT_FAILURE_LASER_POS.y, DEAD_FIGHT_FAILURE_LASER_POS.z, true)
    self._proxy:SetNpcRotationOptimise(self._uuid, DEAD_FIGHT_FAILURE_LASER_ROTATION.x, DEAD_FIGHT_FAILURE_LASER_ROTATION.y, DEAD_FIGHT_FAILURE_LASER_ROTATION.z)
end

---惩罚激光首段8056030开始时，等待动作闪现关键帧；若关键帧未触发，则1秒Timer负责兜底位移。
---位置与旋转严格复用原8056 JiGangSkill1：{24.46, 9.77, 43}、Y轴90度。
---@param contextId number
---@return nil
function XChar8056:BeginDeadFightFailureLaser(contextId)
    self:BeginLaserGaugeLock()
    if self._deadFightFailureLaserTeleportDeadline <= 0 then
        -- 用同步绝对截止时间接续位移；换端不会丢Timer，也不会从头再等一秒。
        self:SetSyncValue("_deadFightFailureLaserTeleportDeadline", self._proxy:GetFightTime() + 1)
        self:SetSyncValue("_deadFightFailureLaserTeleportPending", true)
    end
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---惩罚激光进入实际激光段8056041时，给当前所有玩家施加三种机制效果。
---该Lua任务与8056041同步启动，但不参与动作叶子的完成判定。
---@param contextId number
---@return nil
function XChar8056:ApplyDeadFightFailureLaserPlayerEffects(contextId)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 8071010, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071012, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071013, 1, 0, 0)
    end
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---OD3结束后的狂暴激光首段8056030：永久循环开始前锁定OD条和韧性条。
---首轮复用惩罚激光的一秒延迟位移；后续循环只重复8056041/8056042/8056043，不再闪现。
---@param contextId number
---@return nil
function XChar8056:BeginRageLaser(contextId)
    self:BeginLaserGaugeLock()

    local epoch = self._deadFightEpoch
    self:SetSyncValue("_deadFightFailureLaserTeleportPending", true)
    self._proxy:AddTimerTask(1, function()
        if epoch ~= self._deadFightEpoch or not self._deadFightFailureLaserTeleportPending then
            return
        end
        self:MoveToDeadFightFailureLaserPosition()
        self:SetSyncValue("_deadFightFailureLaserTeleportPending", false)
    end)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---每轮狂暴激光从8056041开始时，重新给所有当前玩家施加三种激光机制效果。
---放在8056041叶子而不是首次闪现叶子，确保每次8056043回环后都能刷新。
---@param contextId number
---@return nil
function XChar8056:ApplyRageLaserPlayerEffects(contextId)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 8071010, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071012, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071013, 1, 0, 0)
    end
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---惩罚激光8056043实际退出后释放OD及韧性锁，并清空动态目标UUID。
---原生动作任务的IsDone可早于OnExit；必须等当前技能引用清除后再完成收尾。
---状态树会先进入“OD2惩罚分支”；80560020延后到该分支最后一段8056027结束后再添加。
---@param contextId number
---@return nil
function XChar8056:FinishDeadFightFailure(contextId)
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8056043) then
        self:SetStateTreeTaskStatus(contextId, Running)
        return
    end
    self:EndLaserGaugeLock()
    self:SetSyncValue("_deadFightTargetUUID", 0)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---OD2惩罚分支最后一段8056027播放完毕后，添加80560020并允许状态树回到原死斗后OD2技能组。
---@param contextId number
---@return nil
function XChar8056:FinishDeadFightPenaltyBranch(contextId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560020, 1, 0, 0)
    self:SetStateTreeTaskStatus(contextId, Succeeded)
end

---生成一轮落雨机制导弹：场地内随机散布，并额外对每名存活玩家当前位置发射一枚。
---随机点由PoissonDiscPoints生成，随后平移到当前战斗场地坐标系。

---@return nil
function XChar8056:LaunchRainWave()
    if self._wrestle2Active then
        return
    end
    local points = self._proxy:PoissonDiscPoints(28, 26, 11)
    for index = 1, #points, 2 do
        local positionX, positionY, positionZ = points[index] + 26.32, 9.8, points[index + 1] + 29
        self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 80530115, 80564012, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
    end

    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        local playerUUID = players[i]
        -- 每轮实际发射时重新过滤，避免1/3/5/7秒等待期间死亡的玩家仍被点名。
        if self:ActorExists(playerUUID) and not self._proxy:IsNpcDead(playerUUID) then
            self._proxy:LaunchMissile(self._uuid, playerUUID, 80531204, 80564012, 1)
        end
    end
end

-- 类方法已全部定义后再建立分发表，确保冷加载时每个表项都有函数引用。
STATE_TREE_TASK_HANDLERS = {
    BeginOpeningBirthDelay = XChar8056.BeginOpeningBirthDelay,
    PollOpeningBirthDelay = XChar8056.PollOpeningBirthDelay,
    ConsumeNormalCounterRequest = XChar8056.ConsumeNormalCounterRequest,
    BeginWrestle2StateTreeWait = XChar8056.BeginWrestle2StateTreeWait,
    PollWrestle2StateTreeWait = XChar8056.PollWrestle2StateTreeWait,
    ExitWrestle2StateTreeWait = XChar8056.ExitWrestle2StateTreeWait,
    ConsumeWrestle2OD2Return = XChar8056.ConsumeWrestle2OD2Return,
    BeginPrisonChainDelay = XChar8056.BeginPrisonChainDelay,
    ApplyOpeningFinalEffectsToAllPlayers = XChar8056.ApplyOpeningFinalEffectsToAllPlayers,
    BeginOdBreak = XChar8056.BeginOdBreak,
    BeginFcParalysisWait = XChar8056.BeginFcParalysisWait,
    PollFcParalysisWait = XChar8056.PollFcParalysisWait,
    PollBreakRecovery = XChar8056.PollBreakRecovery,
    ApplyOdBreakExitEffects = XChar8056.ApplyOdBreakExitEffects,
    ApplyBreakGameplayLocks = XChar8056.ApplyBreakGameplayLocks,
    BeginDeadFightPrepare = XChar8056.BeginDeadFightPrepare,
    PollDeadFightTaskDelay = XChar8056.PollDeadFightTaskDelay,
    FinishDeadFightPrepare = XChar8056.FinishDeadFightPrepare,
    CreateDeadFightPrison = XChar8056.CreateDeadFightPrison,
    ActivateDeadFightPrison = XChar8056.ActivateDeadFightPrison,
    ArmDeadFightPrison = XChar8056.ArmDeadFightPrison,
    PulseDeadFightPrison = XChar8056.PulseDeadFightPrison,
    FinishArmDeadFightPrison = XChar8056.FinishArmDeadFightPrison,
    PollDeadFightTarget = XChar8056.PollDeadFightTarget,
    CastDeadFightTargetAction = XChar8056.CastDeadFightTargetAction,
    PollDeadFightTargetAction = XChar8056.PollDeadFightTargetAction,
    PollDeadFightResult = XChar8056.PollDeadFightResult,
    CompleteDeadFightSuccess = XChar8056.CompleteDeadFightSuccess,
    CompleteDeadFightFailure = XChar8056.CompleteDeadFightFailure,
    BeginDeadFightFailureLaser = XChar8056.BeginDeadFightFailureLaser,
    ApplyDeadFightFailureLaserPlayerEffects = XChar8056.ApplyDeadFightFailureLaserPlayerEffects,
    BeginRageLaser = XChar8056.BeginRageLaser,
    ApplyRageLaserPlayerEffects = XChar8056.ApplyRageLaserPlayerEffects,
    FinishDeadFightFailure = XChar8056.FinishDeadFightFailure,
    FinishDeadFightPenaltyBranch = XChar8056.FinishDeadFightPenaltyBranch,
}

---获取当前主控的状态树上下文；换端/暂停退出不结算技能序号。
---@return XStateTreeExecutionContext|nil
function XChar8056:GetSequenceContext()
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
function XChar8056:SetSequenceInt(context, key, value)
    return self:WriteSequenceBlackboard(context, key, BLACKBOARD_KIND_INT, value)
end

---@param context CS.StatusSyncFight.XStateTreeContext
---@param key string
---@param value boolean
---@return boolean
function XChar8056:SetSequenceBool(context, key, value)
    return self:WriteSequenceBlackboard(context, key, BLACKBOARD_KIND_BOOL, value)
end

---按运行树的类型槽写入，只在值变化时用全局键索引标脏，保留换端同步。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param key string
---@param kind CS.StatusSyncFight.EBlackboardKind
---@param value number|boolean
---@return boolean
function XChar8056:WriteSequenceBlackboard(context, key, kind, value)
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

---战斗打断时整组跳过。段间已提交下一段、但下一次Cast尚未确认时同样生效。
---@param context XStateTreeExecutionContext|nil
---@return boolean
function XChar8056:SkipInterruptedSteelMoon(context)
    if not context then
        return false
    end
    local bb = context.Blackboard
    local group = bb:GetInt("SequencePendingGroup")
    local ranges = STEEL_MOON_SEQUENCE_RANGES[group]
    if not ranges then
        return false
    end
    local pending = bb:GetInt("SequencePendingCurrent")
    local key = SEQUENCE_KEYS[group]
    local actual = bb:GetInt(key)
    for first, after in pairs(ranges) do
        if pending >= first and pending < after and actual < after
            and (actual == pending or actual == pending + 1)
            and self:SetSequenceInt(context, key, after) then
            self:SetSequenceInt(context, "SequencePendingStarted", 0)
            self:SetSequenceInt(context, "SequencePendingGroup", 0)
            self:ClearSteelMoonWarningMissiles()
            return true
        end
    end
    return false
end

---正常完成逐段提交；战斗打断按树配置跳整招，兼容本帧已提交下一段的竞态。
---@param context XStateTreeExecutionContext
---@param combatInterrupt boolean|nil
function XChar8056:CommitSequence(context, combatInterrupt)
    if combatInterrupt and self:SkipInterruptedSteelMoon(context) then
        return
    end
    local bb = context.Blackboard
    local group = bb:GetInt("SequencePendingGroup")
    local key = SEQUENCE_KEYS[group]
    if key then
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
    end
    self:SetSequenceInt(context, "SequencePendingStarted", 0)
end

---@param launcherId number
---@param skillId number
function XChar8056:MarkSequenceActionStarted(launcherId, skillId)
    if self._sequenceStateGuid == 0 or self._sequenceStateGuid == nil then
        return
    end
    if launcherId ~= self._uuid then
        return
    end
    if self._sequenceActionId ~= 0 and self._sequenceActionId ~= skillId then
        return
    end
    local context = self:GetSequenceContext()
    if context and context.Blackboard:GetInt("SequencePendingState") == self._sequenceStateGuid then
        self._sequenceActionCastId = self._proxy:GetNpcSkillActionCastId(launcherId, skillId)
        self._sequenceActionExit = 0
        self:SetSequenceInt(context, "SequencePendingStarted", 1)
    end
end

---确认同一次动作自然结束或进入后摇；动作因换端消失不算完成。
---@param contextId number
---@param eventName string
---@return boolean
function XChar8056:HandleSequenceTask(contextId, eventName)
    if sub(eventName, 1, 8) ~= "Sequence" then
        return false
    end
    local context = self:GetSequenceContext()
    if eventName == "SequenceNonTParryVictory" then
        if context then
            self:SetSequenceInt(context, SEQUENCE_KEYS[3], 3)
            self:SetSequenceInt(context, "SequencePendingGroup", 0)
            self:SetSequenceInt(context, "SequencePendingStarted", 0)
            self:ApplyWrestle2PlayerVictory(true)
        end
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return true
    end
    local reaction = match(eventName, "^SequenceNonTParryReaction:(%d+)$")
    if reaction then
        if context then
            self:SetSequenceInt(context, SEQUENCE_KEYS[3], tonumber(reaction) - 8056063)
            self:SetSequenceInt(context, "SequencePendingGroup", 0)
            self:SetSequenceInt(context, "SequencePendingStarted", 0)
        end
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return true
    end
    if eventName == "SequenceNonTParryReactionExit" or eventName == "SequenceNonTParryReactionFinish" then
        if context then
            if eventName == "SequenceNonTParryReactionFinish" and not self._deadFightTargetDeathPenaltyPending and not self:IsOdBreakExclusive()
                and not self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
                self:FinishNonTParry(self._nonTParrySuccessCount >= NON_T_PARRY_REQUIRED_COUNT, true)
            else
                self:SetSequenceInt(context, "NonTParryReactionAction", 0)
            end
        end
        self:SetStateTreeTaskStatus(contextId, Succeeded)
        return true
    end
    local verifyState = match(eventName, "^SequenceVerify:(%d+):%d+$")
    if verifyState then
        local status = Running
        if context then
            local stateGuid = tonumber(verifyState)
            local bb = context.Blackboard
            if self._sequenceStateGuid ~= stateGuid then
                status = Failed
            elseif bb:GetInt("SequencePendingState") == stateGuid and bb:GetInt("NonTParryReactionAction") == 0 then
                local proxy, npcUUID = self._proxy, self._uuid
                local castStartedHere = self._sequenceActionCastId >= 0
                local sameCast = castStartedHere
                    and proxy:CheckNpcCurrentAction(npcUUID, self._sequenceActionId)
                    and proxy:GetNpcSkillActionCastId(npcUUID) == self._sequenceActionCastId
                local steelOpening = self._sequenceActionId == 8056022
                local lostSteelCast = steelOpening and castStartedHere and not sameCast and self._sequenceActionExit == 0
                if self._sequenceActionExit < 0 or lostSteelCast and proxy:TryGetCurrentAction(npcUUID) then
                    if steelOpening and self:SkipInterruptedSteelMoon(context) then
                        -- 本端真实起播后被战斗打断，先写整组出口，不能按旧序号再播钢铁起手。
                        status = Succeeded
                    else
                        status = Failed
                    end
                elseif self._sequenceActionExit == 1 or sameCast and proxy:CheckNpcCurActionIsDone(npcUUID)
                    or lostSteelCast then
                    -- 先提交序号，再让同叶的原生动作任务参与完成判定。
                    -- 8056022只有0.73秒；本端已确认起播但退出通知漏收时，也不能回到起手。
                    -- 换端重播前CastId已重置，旧端退出不能走此保底。
                    if steelOpening and castStartedHere then
                        self:SetSequenceInt(context, "SequencePendingStarted", 1)
                    end
                    self:CommitSequence(context)
                    if self._sequenceActionId == 8056066 then
                        -- Verify先于动作Exit时也只在最后一招真的完成后结算。
                        self:FinishNonTParry(self._nonTParrySuccessCount >= NON_T_PARRY_REQUIRED_COUNT, true)
                    end
                    status = Succeeded
                end
            end
        end
        self:SetStateTreeTaskStatus(contextId, status)
        return true
    end
    local restoreGroup, restoreStep = match(eventName, "^SequenceRestoreReady:(%d+):(%d+)$")
    if restoreGroup then
        -- 等换端的强制Abort结束，按快照里的原动作叶还原序号，避免旧版本已写入下一段。
        local ready = context and self:SetSequenceInt(context, SEQUENCE_KEYS[tonumber(restoreGroup)], tonumber(restoreStep))
        if ready then
            -- 已在战斗技能叶接管，开场不应在技能完成重新选状态时参与选择。
            self:SetSequenceBool(context, OPENING_COMPLETED_STATE_TREE_KEY, true)
            if not self._openingBirthFinished then
                self:SetSyncValue("_openingBirthFinished", true)
                self:RefreshMechanismParalysisImmunity()
            end
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, ready and Succeeded or Running)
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
        local exitedState = match(eventName, "^SequenceExit:(%d+):%d+$")
        if group then
            if group == "3" then
                -- 此任务位于施放动作之前，先补普通仇恨，再让下一个任务读取攻击目标。
                self:AddDeadFightTargetThreat()
            end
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
        elseif exitedState and self._sequenceStateGuid == tonumber(exitedState) then
            self._sequenceStateGuid = 0
            self._sequenceActionId = 0
        elseif eventName == "SequenceInterrupt" then
            self:CommitSequence(context, true)
            self:SetSequenceInt(context, "SequencePendingGroup", 0)
            self._sequenceStateGuid = 0
            self._sequenceActionId = 0
            -- 中断收尾是一次性任务；若一直Running，参与完成判定的弹刀状态就无法在受击播完后退出。
            self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
            return true
        end
    end
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
    return true
end

---怪物主控向技能目标玩家挂通用弹刀预警标记，由关卡音频播放器选取角色语音。
---@param targetId number
---@return nil
function XChar8056:NotifyCounterSkillWarning(targetId)
    local proxy = self._proxy
    local npc = proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 位置型动作没有事件目标时，沿用出招前已选中的战斗目标，不另选玩家。
    local targetUUID = targetId or 0
    if targetUUID <= 0 then
        targetUUID = proxy:GetFightTargetId(self._uuid)
    end
    if not proxy:IsPlayerNpc(targetUUID) or proxy:IsNpcDead(targetUUID) then
        return
    end
    proxy:ApplyMagic(self._uuid, targetUUID, COUNTER_WARNING_MAGIC_ID, 1, 0, 1)
end

---由90009的各端Present播放，不再附加旧语音Buff。
---@param actionId number
function XChar8056:PlayActionCv(actionId)
    -- 槽位协议须与对应关卡 Present 一致：8 槽、每槽 5 个整数。
    local proxy, channel = self._proxy, 8056800
    local sequence = (proxy:CheckLevelMemoryInt(channel) and proxy:GetLevelMemoryInt(channel) or 0) + 1
    local slotKey = channel + 1 + (sequence - 1) % 8 * 5
    if sequence > 8 then
        proxy:SetLevelMemoryInt(slotKey, 0) -- 先撤销旧槽位的提交标记。
    end
    proxy:SetLevelMemoryInt(slotKey + 1, 1202)
    proxy:SetLevelMemoryInt(slotKey + 2, 0)
    proxy:SetLevelMemoryInt(slotKey + 3, actionId)
    proxy:SetLevelMemoryInt(slotKey + 4, math.floor(proxy:GetFightTime() * 1000))
    proxy:SetLevelMemoryInt(slotKey, sequence)
    proxy:SetLevelMemoryInt(channel, sequence)
end

return XChar8056
