--v89
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XRelinkMonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8112 : XRelinkMonsterBase
---@field _breakMirrorRearm fun()|false 换端时仅挂到三段Break动作，首次镜像起播即拆除。
---@field _combatPhaseBuffNextPollTime number
---@field _offlineThreatNextCheckTime number
---@field _offlineThreatBuffIds number[]
---@field _mechanismImmunityRebindPending boolean 换端后首次非暂停Update重建独立Lua免疫。
---@field _birthArmorCheckPending boolean 接管后首个非暂停帧检查出生霸体。
---@field _threatRefreshCallback fun()
---@field PlayUUID number[]
---@field _counterEagleFeedbackPending boolean
---@field _counterHitFeedbackActionStarted boolean
---@field _counterHitFeedbackDelivered boolean
---@field _counterHitFeedbackTargetUUID number
---@field _deathBehaviorStopped boolean
---@field _openingAnimationPlayed boolean 记录实际起播过的8112051，换端时不重新入场。
---@field _defenseBarCastId number
---@field _defenseHongZhaCenterX number
---@field _defenseHongZhaCenterY number
---@field _defenseHongZhaCenterZ number
---@field _defenseHongZhaForwardX number
---@field _defenseHongZhaForwardZ number
---@field _defenseHongZhaNextIndex number
---@field _defenseHongZhaNextTime number
---@field _defenseMissileActive boolean
---@field _defenseMissileNextIndex number
---@field _defenseMissileNextTime number
---@field _defenseMissileTargetCount number
---@field _defenseStateTreeActive boolean
---@field _eagleCvFollowupDeadline number
---@field _defensePenaltyOwnedLocks number 8112015独立持有的禁止破韧/削韧锁，换端保留。
---@field _initialThreatTargetCount number
---@field _initialThreatTargetUUIDs table
---@field _initialThreatTargets table
---@field _laoYingBarCastId number -1未显示，非负值为已显示CastId，-2为换端后等待旧蓄力清理。
---@field _laoYingHongZhaPendingRound number
---@field _laoYingHongZhaRound number
---@field _laoYingLinkId number
---@field _laoYingLinkNextCheckTime number
---@field _laoYingLinkTargetUUID number
---@field _laoYingMissileRound number
---@field _laoYingPreviousFightTarget number
---@field _laoYingStateTreeActive boolean
---@field _laoYingTarget1 number
---@field _laoYingTarget2 number
---@field _laoYingTarget3 number
---@field _laoYingTargetRound number
---@field _laoYingTargetUUID number
---@field _newEagleActive boolean
---@field _newEagleDebugRoster boolean
---@field _newEagleFinishedLeg number
---@field _newEagleLeg number
---@field _newEagleLegTarget1 number
---@field _newEagleLegTarget2 number
---@field _newEagleLegTarget3 number
---@field _newEagleLink1 number
---@field _newEagleLink2 number
---@field _newEagleLink3 number
---@field _rank3SelfLink1 number|nil
---@field _rank3SelfLink2 number|nil
---@field _rank3SelfLink3 number|nil
---@field _rank3SelfLink4 number|nil
---@field _newEagleLinkMode1 number
---@field _newEagleLinkMode2 number
---@field _newEagleLinkMode3 number
---@field _newEagleLinkNextCheck number
---@field _newEagleLinksActive boolean
---@field _newEagleOpeningLinksFinished boolean
---@field _newEagleODSource number 独立于状态树保存本轮OD来源，树退出清表现时不清它。
---@field _newEagleHandoverPending boolean 接管时等待把重开请求发布给状态树。
---@field _handoverSkillTicket number NPC同步黑板：被打断的动作叶、组别及原序号。
---@field _pendingSkillTicket number 接管时冻结的记录，等待新树确认恢复。
---@field _leavingControl boolean 旧主端停树时不再结算技能或拆除新主端将接手的老鹰机制。
---@field _newEaglePreviewAdvancedLeg number
---@field _newEaglePreviousTarget number
---@field _newEagleRosterCheckTime number|false
---@field _newEagleRosterReady boolean
---@field _newEagleTarget1 number
---@field _newEagleTarget2 number
---@field _newEagleTarget3 number
---@field _newEagleTargetCount number
---@field _newEagleTargetUUID number
---@field _normalBrokenStateTreeActive boolean
---@field _odEnterBrokenLockOwned boolean
---@field _odEnterGaugeLockOwned boolean
---@field _odHongZhaLastTickTime false|number
---@field _odHongZhaNextTime number
---@field _odHongZhaTargetCount number
---@field _odHongZhaODCount number 实际OD进入次数，第二次点1人，后续沿用2人。
---@field _odHongZhaInOverDrive boolean 当前OD已计数，防止重入或换端重复累计。
---@field _odComboKey number
---@field _odComboTargetUUID number
---@field _odComboAimTargetUUID number
---@field _odComboAimPreviousUUID number
---@field _odComboAimLinkId number
---@field _odComboAimLinkUntil number
---@field _odComboAimActionId number
---@field _odComboAimActionStarted boolean
---@field _sequenceActionWatch table|false
---@field _sequenceExitedState table|false
---@field _recordedTargetStartAction XSkillAction|false
---@field _recordedTargetStartCastId number
---@field _recordedTargetStartPosition Vector3|false
---@field _recordedTargetMoveAction XSkillAction|false
---@field _recordedTargetMoveCastId number
---@field _recordedTargetMovePosition Vector3|false
---@field _recordedTargetMoveSnapToPosition boolean
---@field _recordedTargetMoveRemaining number
---@field _recordedTargetMoveCallback fun(deltaTime: number)|false
---@field _returnToCenterPending boolean 跨换端保存的回场请求。
---@field _returnToCenterCooldownUntil number|nil 下次可接受回场通知的战斗时间，旧实例热更未注册时为空。
---@field _returnToCenterNeedsPublish boolean 等状态树上下文可用后写入开关。
---@field _returnToCenterActive boolean 本端正在执行专用的8112036回场叶。
---@field _returnToCenterStarted boolean 专用回场动作已实际起播。
---@field _skill36PreviousTarget number
---@field _skill36TargetActive boolean
---@field _skill36TargetUUID number
---@field _stateTreeAiEnabled boolean
---@field _stateTreeHongZhaOwner number
---@field _threatRefreshPending boolean
---@field _wrestle2Active boolean
---@field _wrestle2RestorePending boolean 接管后等待原生角力快照确认。
---@field _wrestle2NativeExitDeadline number 原生角力退出确认时间。
---@field _wrestle2TryStateGuid number 本端角力前置动作叶，不随换端继承旧动作证明。
---@field _wrestle2TryCastId number 本端实际起播的CastId，-1表示尚未起播。
---@field _wrestle2TryEndedNormally boolean
---@field _wrestle2TryInterrupted boolean
---@field _nonTParryActive boolean
---@field _nonTParryFlowState number
---@field _nonTParrySuccessCount number
---@field _nonTParryMissile1UUID number
---@field _nonTParryMissile2UUID number
---@field _nonTParryMissile3UUID number
---@field _wrestle2ConfigId number
---@field _wrestle2OwnedLocks number
---@field _wrestle2RequestDeadline number
---@field _wrestle2RequestPauseOwned boolean
---@field _wrestle2RequestSerial number
---@field _wrestle2RequestTimerEpoch number
---@field _wrestle2RequestTimerId number
---@field _wrestle2ResultSettled boolean
---@field _wrestle2RewardTime number 角力奖励同步标记，防止重复扣OD或广播多人弹刀追加QTE。
---@field _wrestle2ReturnPending boolean
---@field _wrestle2Stage number
---@field _wrestle2TargetCollisionOwned boolean
---@field _wrestle2TargetHealthOwned boolean
---@field _wrestle2TargetUUID number
---@field _wrestleCamSet string|false
---@field _wrestleCamTarget number|false
---@field _wrestleCamDelayToken number 僵持镜头延迟任务代际，清理后旧回调失效。
---@field _wrestleCamDelayTarget number|false 正在等待切换僵持镜头的T位。
---@field _wrestleShakeLooping boolean
---@field _wrestleShakeTarget number|false
---@field _wrestleShakeMagic number|false 当前持续震屏Magic，区分僵持与惩罚。
---@field _hongZhaAngle number
---@field _hongZhaLaunchInterval number
---@field _hongZhaPointCount number
---@field _hongZhaPointInterval number
---@field _hongZhaStartDistance number
---@field _hongZhaTargetRandomOffsetMaxDistance number
---@field _hongZhaTargetRandomOffsetMinDistance number
---@field monsterSubSyncValueDic table
---@field monsterSubVarSyncKeyDicInitial table
local XChar8112 = XDlcScriptManager.RegCharScript(8112, "XChar8112", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local BLACKBOARD_KIND_INT = CS.StatusSyncFight.EBlackboardKind.Int
local BLACKBOARD_KIND_BOOL = CS.StatusSyncFight.EBlackboardKind.Bool
local EStateTreeRunStatus = EStateTreeRunStatus
local CSMatchAnyTag = GameplayTag.CSMatchAnyTag
local Error = XLog.Error
local EnterPerform = EWrestle2Stage.EnterPerform
local EnterDash = EWrestle2Stage.EnterDash
local Clash = EWrestle2Stage.Clash
local Punish = EWrestle2Stage.Punish
local EndPerform = EWrestle2Stage.EndPerform
local Success = EWrestle2Result.Success
local min = math.min
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcOverDriveFull = EWorldEvent.NpcOverDriveFull
local NpcEnterOverDrive = EWorldEvent.NpcEnterOverDrive
local NpcODBreakBefore = EWorldEvent.NpcODBreakBefore
local NpcODBreakAfter = EWorldEvent.NpcODBreakAfter
local Paralysis = CS.StatusSyncFight.ENpcFlag.Paralysis
local NpcBrokenAfter = EWorldEvent.NpcBrokenAfter
local NpcGoingDie = EWorldEvent.NpcGoingDie
local NpcDying = EWorldEvent.NpcDying
local Wrestle2Start = EWorldEvent.Wrestle2Start
local Wrestle2StageChanged = EWorldEvent.Wrestle2StageChanged
local Wrestle2Result = EWorldEvent.Wrestle2Result
local Wrestle2End = EWorldEvent.Wrestle2End
local NpcCounterSuccessBroadcast = EWorldEvent.NpcCounterSuccessBroadcast
local Wrestle2NonTParryStart = EWorldEvent.Wrestle2NonTParryStart
local Wrestle2NonTParryCountChanged = EWorldEvent.Wrestle2NonTParryCountChanged
local Wrestle2NonTParryEnd = EWorldEvent.Wrestle2NonTParryEnd
local NpcCounterSuccess = EWorldEvent.NpcCounterSuccess
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcBeforeTriggerCounter = EWorldEvent.NpcBeforeTriggerCounter
local NpcAfterTriggerCounter = EWorldEvent.NpcAfterTriggerCounter
local StateTreeTask = EWorldEvent.StateTreeTask
local NpcWaitRevive = EWorldEvent.NpcWaitRevive
local NpcLoadComplete = EWorldEvent.NpcLoadComplete
local Debug = XLog.Debug
local format = string.format
local sub = string.sub
local match = string.match
local Succeeded = EStateTreeRunStatus.Succeeded
local Running = EStateTreeRunStatus.Running
local Failed = EStateTreeRunStatus.Failed
local OverDrive = ENpcOverDriveState.OverDrive
local Accumulate = ENpcOverDriveState.Accumulate
local ToInt32 = CS.System.Convert.ToInt32
local Npc = XVarDomain.Npc
local floor = math.floor
local Break = ENpcOverDriveState.Break
local remove = table.remove
local rad = math.rad
local cos = math.cos
local sin = math.sin
local sqrt = math.sqrt
local Warning = XLog.Warning
local max = math.max
local ipairs = ipairs
local type = type
local tostring = tostring
local tonumber = tonumber
local pairs = pairs
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local COUNTER_WARNING_MAGIC_ID = 1000507
local HIGH_DMG_SKILL_WARNING_MAGIC_ID = 1000508
local HIGH_DMG_DEFENSE_START_ACTION_ID = 8112025
local HIGH_DMG_EAGLE_LINK_START_ACTION_ID = 8112028
-- 已核对实际子弹的弹刀标签，老鹰只在可弹刀分支起播时通知。
local COUNTER_WARNING_ACTIONS = {
    [8112001] = true,
    [8112003] = true,
    [8112005] = true,
    [8112007] = true,
    [8112030] = true,
    [8112031] = true,
    [8112034] = true,
    [8112041] = true,
}
local FC_PARALYSIS_BUFF_ID = 1200028
local MECHANISM_PARALYSIS_IMMUNITY_BUFF_ID = 8053088
local FC_PARALYSIS_ACTIVE_KEY = "FC瘫痪等待中"
local BREAK_FC_HOLD_KEY = "Break与FC保持中"
local OD_BREAK_EFFECTS_KEY = "Break反馈阶段"
local OD_BREAK_LOCKS_KEY = "Break自持锁"
local INITIAL_THREAT_TARGET_CAPACITY = 8
local LAO_YING_STATE_TREE_BUFF_ID = 81120007
local DEFENSE_MECHANISM_BAR_ID = 10
-- 防御机制条，与老鹰、8053的机制条独立配置。
local LAO_YING_MECHANISM_BAR_ID = 9
-- 老鹰机制条。
local LAO_YING_BAR_SUPPRESSED_CAST_ID = -2
-- 换端时屏蔽旧动作刷回机制条；新一轮重新起手后可以从满进度显示。
local COUNTER_ACCEPT_RADIUS = 5
-- 非仇恨目标：水平前方120度、半径5米。
local COUNTER_INTERRUPT_MAGIC_ID = 81120023
-- 可打断攻击被成功弹刀时通知状态树，不再区分轻重或格挡类型。
-- 沿用8056的角力Buff流程，镜头/震屏使用8112对应配置；只处理BossUUID为自身的角力。
-- T位成功拼刀后申请角力；Start确认后由角力系统负责动作，状态树独立等待真实End。
local WRESTLE2_CONFIG_ID = 3
local WRESTLE2_BOSS_CONTROLLER_CHANGED = EWrestle2AbortReason.BossControllerChanged
local WRESTLE2_T_ROLE_OFFLINE = EWrestle2AbortReason.TRoleOffline
local WRESTLE2_NATIVE_T_FLOW = EWrestle2FlowType.TWrestle
local WRESTLE2_TARGET_SYNC_KEY = 13139 -- 怪物子类同步键13拼接目标字段139，镜像端无需MonsterConfigMain初始化。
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
-- Wrestle2Config：8112角力动作与参数。
local WRESTLE2_REQUEST_CONFIRM_TIMEOUT = 1
local WRESTLE2_SUCCESS_OD_MAGIC = 8006105 -- 玩家角力成功：直接扣除BOSS 5000 OD。
local WRESTLE2_PUNISH_BUFF_MISSILES = {
    [81120047] = 81126801,
    [81120048] = 81126802,
}
local NON_T_PARRY_REQUIRED_COUNT = 2 -- 非T有效弹刀累计两次视同角力成功；原生UI初值在Start确认后按此门槛对齐。
local NON_T_PARRY_LOCK_COUNT = 3 -- 共用角力的OD、破韧、削韧保护，不锁血或添加T位镜头。
-- 静默拒绝或未收到Start时解除申请暂停。
local WRESTLE2_TANK_BUFF_KIND = 1000487
-- T位身份标记，沿用8005的准入规则。
local WRESTLE2_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_MultiInteract }
local HIT_TAGS = {
    BreakQte = { EGameplayTag.Magic_RelinkDamage_HitType_Break },
    Ultra = { EGameplayTag.Magic_RelinkDamage_HitType_Ultra },
}
local WRESTLE2_COUNTER_TAGS = {
    EGameplayTag.Missile_Parry_Counter_Heavy,
    EGameplayTag.Missile_Parry_Counter_Block_Precise,
    EGameplayTag.Missile_Parry_Counter_Block_Normal,
}
local WRESTLE2_STATE_TREE_KEY = "角力接管状态"
-- 0正常，1角力中，2结束待返回。
local WRESTLE2_LOCKS = {
    { 1000465, 1000466 }, -- 锁定/解除OD。
    { 1000467, 1000468 }, -- 禁止/恢复破韧（仍允许削韧）。
    { 1000469, 1000470 }, -- 锁定/解除削韧。
    { 8005906, 8005907 }, -- 禁止/恢复玩家大招打断BOSS。
    { 1000446, 1000447 }, -- BOSS锁1血/解除锁血。
    { 8005968, 8005969 }, -- 关闭/恢复叠加受击。
}
local WRESTLE2_CAMERA_SETS = {
    Enter = {
        81120037, -- 角力进入：相机偏移。
        81120038, -- 角力进入：相机旋转。
        81120039, -- 角力进入：相机FOV。
    },
    Dash = {
        81120034, -- 角力冲刺：相机偏移。
        81120035, -- 角力冲刺：相机旋转。
        81120036, -- 角力冲刺：相机FOV。
    },
    Clash = {
        81120057, -- 角力僵持：相机偏移。
        81120058, -- 角力僵持：相机旋转。
        81120059, -- 角力僵持：相机FOV。
    },
    Punish = {
        81120060, -- 角力惩罚：相机偏移。
        81120061, -- 角力惩罚：相机旋转。
        81120062, -- 角力惩罚：相机FOV。
    },
    Exit = {
        81120040, -- 角力结束表演：相机偏移。
        81120041, -- 角力结束表演：相机旋转。
        81120042, -- 角力结束表演：相机FOV。
    },
}
local WRESTLE2_CAMERA_CLASH_DELAY = 1 -- 首次僵持保留冲刺镜头1秒，惩罚返回立即切换。
local WRESTLE2_ENTRY_CAMERA_BUFFS = { 80560065, 80560066 }
local WRESTLE2_SHAKE_ENTER_MAGIC = 81120043
-- 进入接触瞬间震屏（原80560078）。
local WRESTLE2_SHAKE_DASH_MAGIC = 81120044
-- 冲刺瞬间震屏（原80560079）。
local WRESTLE2_SHAKE_LOOP_MAGIC = 81120045
-- 僵持阶段持续震屏。
local WRESTLE2_SHAKE_PUNISH_MAGIC = 81120063 -- 惩罚持续震屏，与僵持震/收尾震同Kind。
local WRESTLE2_SHAKE_STOP_MAGIC = 81120046
local SKILL36_ACTION_ID = 8112036
local SKILL47_ACTION_ID = 8112047
local RECORDED_TARGET_MOVE_RECORD_ID = 81123605
local RECORDED_TARGET_MOVE_SPEED = 120
local RECORDED_TARGET_MOVE_DURATION = 0.5
local SKILL_TARGET_LINKS = {
    [8112007] = {
        PREFIX = "_skill07Link",
        EFFECT = "FxRelinkLianxianDianming03",
        DURATION = 3,
        CLEAR_ON_EXIT = true,
        ID_KEY = "_skill07LinkId",
        TARGET_UUID_KEY = "_skill07LinkTargetUUID",
        END_TIME_KEY = "_skill07LinkEndTime",
        CAST_ID_KEY = "_skill07LinkCastId",
    },
    [8112034] = {
        PREFIX = "_skill34Link",
        EFFECT = "FxRelinkLianxianDianming03",
        DURATION = 2,
        CLEAR_ON_EXIT = true,
        ID_KEY = "_skill34LinkId",
        TARGET_UUID_KEY = "_skill34LinkTargetUUID",
        END_TIME_KEY = "_skill34LinkEndTime",
        CAST_ID_KEY = "_skill34LinkCastId",
    },
    [8112036] = {
        PREFIX = "_skill36Link",
        EFFECT = "FxRelinkLianxianDianming02",
        DURATION = 1,
        CLEAR_ON_EXIT = true,
        ID_KEY = "_skill36LinkId",
        TARGET_UUID_KEY = "_skill36LinkTargetUUID",
        END_TIME_KEY = "_skill36LinkEndTime",
        CAST_ID_KEY = "_skill36LinkCastId",
    },
    [8112047] = {
        EFFECT = "FxRelinkLianxianDianming02",
        DURATION = 1,
        CLEAR_ON_EXIT = true,
        ID_KEY = "_skill47LinkId",
        TARGET_UUID_KEY = "_skill47LinkTargetUUID",
        END_TIME_KEY = "_skill47LinkEndTime",
        CAST_ID_KEY = "_skill47LinkCastId",
    },
}
-- 新老鹰调试窗口使用的NPC黑板键；仅在调试开关打开时覆盖实际玩家名单。
local NEW_EAGLE_DEBUG_ENABLED = 811219901
local NEW_EAGLE_DEBUG_PLAYER2 = 811219902
local NEW_EAGLE_DEBUG_PLAYER3 = 811219903
local NEW_EAGLE_DEBUG_REQUEST = 811219904
local NEW_EAGLE_DEBUG_PLAYER1 = 811219905
local DEFENSE_MISSILE_ID = 81120001
-- 发射配置与子弹配置使用同一ID。
local DEFENSE_MISSILE_MAX_TARGET_COUNT = 3
-- 防御点名按进入时的存活人数确定次数，每人最多一次，跳过也计入轮次。
local DEFENSE_LAUNCHED_MISSILE_KEYS = { "_defenseLaunchedMissileUUID1", "_defenseLaunchedMissileUUID2", "_defenseLaunchedMissileUUID3" }
local DEFENSE_MISSILE_INTERVAL = 10
local DEFENSE_MISSILE_TARGET_CAPACITY = INITIAL_THREAT_TARGET_CAPACITY
local DEFENSE_THRESHOLD_BLACKBOARD_KEY = "防御机制韧性阈值"
local DEFENSE_THRESHOLD_ARMED_KEY = "本轮防御阈值已激活"
local DEFENSE_ENTERED_BLACKBOARD_KEY = "本轮常态已进入防御"
local DEFENSE_ACTIVE_KEY = "防御机制执行中"
local DEFENSE_TERMINAL_STAGE_KEY = "防御收尾阶段"
local DEFENSE_PENALTY_STAGE = 1
local DEFENSE_BROKEN_STAGE = 2
local DEFENSE_ACTION_STATES = {
    [8112025] = 811285010,
    [8112026] = 811285011,
    [8112015] = 811285015,
}
local MECHANISM_CAST_START_TIMEOUT = 1
local DEFENSE_PENALTY_STATES = {
    ["811285013"] = true, -- 超时惩罚父状态，包含等目标与8112015。
    ["811600751"] = true, -- 换端后等待旧动作清理，再重播8112015。
}
local NORMAL_STATE_BLACKBOARD_KEY = "常态开关"
-- 序号试验：当前序号仍由状态树选技；这里只提交起播时捕获的固定下一序号。
-- 待提交账目放在状态树黑板，换端不丢；动作实例证明和退出标记仅留在本端。
local SEQUENCE_KEYS = { "常态技能序号", "1次OD技能序号", "2次OD技能序号", "空手技能序号" }
local WRESTLE_TRY_52_STEP = -1
local WRESTLE_TRY_54_STEP = -2
local WRESTLE_TRY_FINISH_STEP = -3
local SEQUENCE_PENDING_GROUP = "SequencePendingGroup"
local SEQUENCE_PENDING_CURRENT = "SequencePendingCurrent"
local SEQUENCE_PENDING_NEXT = "SequencePendingNext"
local SEQUENCE_PENDING_INTERRUPT_NEXT = "SequencePendingInterruptNext"
local SEQUENCE_PENDING_STATE = "SequencePendingState"
local SEQUENCE_PENDING_STARTED = "SequencePendingStarted"
local SEQUENCE_PENDING_COMPLETED = "SequencePendingCompleted"
local SEQUENCE_REPLAY_STATE = "SequenceReplayState"
local PURSUIT_BACKSTEP_READY = "PursuitBackstepReady"
-- 当前NPC表的8113～8117仍挂8112脚本；按模板ID兼容，不要求直接修改导出表。
local DEFENSE_BREAK_GAUGE_THRESHOLDS = {
    [8112] = 4200,
    [8113] = 4600,
    [8114] = 5200,
    [8115] = 5700,
    [8116] = 6200,
    [8117] = 3200,
}
local DEFENSE_HONG_ZHA_CENTER_DISTANCE = 7
-- X型轰炸中心距进入防御时的BOSS正前方7米。
local OD_HONG_ZHA_INTERVAL = 10
-- 从进入OD常规技能组开始计时；进入OD动作和老鹰机制不计时。
local OD_HONG_ZHA_TARGET_OFFSET = 4
-- 点名时以玩家当前位置向任意方向固定偏移4米。
local LAO_YING_HONG_ZHA_CENTER_DISTANCE = 7
local STATE_TREE_HONG_ZHA_LINE_CAPACITY = 2
-- OD2最多两名玩家；老鹰每轮两条线组成X。
local HONG_ZHA_OWNER_OD = 1
local HONG_ZHA_OWNER_LAO_YING = 2
local INTERRUPT_COUNTER_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Interrupt }
local MONSTER_CONFIG_MAIN_LINK_FIELDS = { "Id", "TargetUUID", "EndTime", "CastId" }
local MONSTER_CONFIG_MAIN_VALUES_5 = { 8112034, 8112036 }
local MONSTER_CONFIG_MAIN_LINE_FIELDS = { "CenterX", "CenterY", "CenterZ", "DirX", "DirZ", "NextIndex", "NextTime" }
local INIT_NEW_EAGLE_DEBUG_DEFAULTS = {
    [NEW_EAGLE_DEBUG_ENABLED] = 0,
    [NEW_EAGLE_DEBUG_PLAYER2] = 0,
    [NEW_EAGLE_DEBUG_PLAYER3] = 0,
    [NEW_EAGLE_DEBUG_REQUEST] = 0,
    [NEW_EAGLE_DEBUG_PLAYER1] = 0,
}
local STOP_DEATH_BEHAVIORS_VALUES_7 = { "_newEagleActive", "_newEagleLinksActive", "_laoYingStateTreeActive", "_defenseStateTreeActive", "_normalBrokenStateTreeActive", "_skill36TargetActive", "_odEnterBrokenLockOwned", "_odEnterGaugeLockOwned" }

local EMPTY_PLAYER_LIST = {}

local NEW_EAGLE_SKIP_LEG_KEY = "NewEagleSkipLeg"
-- 老鹰0/4为既有边界读取；非常规旧同步值保留原键构造，常规槽位复用字符串。
local NEW_EAGLE_TARGET_KEYS = { [0] = "_newEagleTarget0", "_newEagleTarget1", "_newEagleTarget2", "_newEagleTarget3", "_newEagleTarget4" }
local NEW_EAGLE_LEG_TARGET_KEYS = { [0] = "_newEagleLegTarget0", "_newEagleLegTarget1", "_newEagleLegTarget2", "_newEagleLegTarget3", "_newEagleLegTarget4" }
local NEW_EAGLE_LINK_MODE_KEYS = { [0] = "_newEagleLinkMode0", "_newEagleLinkMode1", "_newEagleLinkMode2", "_newEagleLinkMode3", "_newEagleLinkMode4" }
local NEW_EAGLE_LINK_KEYS = { [0] = "_newEagleLink0", "_newEagleLink1", "_newEagleLink2", "_newEagleLink3", "_newEagleLink4" }
XChar8112.RANK3_SELF_LINK_KEYS = { "_rank3SelfLink1", "_rank3SelfLink2", "_rank3SelfLink3", "_rank3SelfLink4" }
XChar8112.PLAYER_ULT_STUN_IMMUNITY = 81120067 -- Magic ID与Buff Kind相同。
local HONG_ZHA_LINE_CENTER_X_KEYS = { "_stateTreeHongZhaLine1CenterX", "_stateTreeHongZhaLine2CenterX" }
local HONG_ZHA_LINE_CENTER_Y_KEYS = { "_stateTreeHongZhaLine1CenterY", "_stateTreeHongZhaLine2CenterY" }
local HONG_ZHA_LINE_CENTER_Z_KEYS = { "_stateTreeHongZhaLine1CenterZ", "_stateTreeHongZhaLine2CenterZ" }
local HONG_ZHA_LINE_DIR_X_KEYS = { "_stateTreeHongZhaLine1DirX", "_stateTreeHongZhaLine2DirX" }
local HONG_ZHA_LINE_DIR_Z_KEYS = { "_stateTreeHongZhaLine1DirZ", "_stateTreeHongZhaLine2DirZ" }
local HONG_ZHA_LINE_NEXT_TIME_KEYS = { "_stateTreeHongZhaLine1NextTime", "_stateTreeHongZhaLine2NextTime" }
local HONG_ZHA_LINE_NEXT_INDEX_KEYS = { "_stateTreeHongZhaLine1NextIndex", "_stateTreeHongZhaLine2NextIndex" }

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
local _laoYingPlayers = {}
local _laoYingSeen = {}
local _aliveRandomPlayers = {}
local _aliveRandomPresent = {}
local _eaglePresent = {}
local _eagleSurvivors = {}
local _eagleOldFrom = {}
local _eagleOldTo = {}
local _laoYingUsed = {}
local _laoYingCandidates = {}
local _defenseMissileCandidates = {}
local _eagleBuildSeen = {}
local _eagleBuildAlivePlayers = {}
local _eagleDebugPlayers = {}
local _odHongZhaPositionX = {}
local _odHongZhaPositionY = {}
local _odHongZhaPositionZ = {}
---@type fun(stage: number): string|nil
local WrestleCameraSetFromStage

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---镜像不跑Init；这里只订阅事件，不读取尚未绑定的宿主，也不启动AI。
---@param proxy XDlcCSharpFuncs
---@return nil
function XChar8112:Ctor(proxy)
    self._wrestleCamDelayToken = 0
    self._wrestleCamDelayTarget = false
    self._wrestleShakeMagic = false
    self._breakMirrorRearm = false
    proxy:RegisterEvent(NpcCastActionBefore)
    if XMain.IsClient then
        proxy:RegisterEvent(EWorldEvent.EnterLevel)
        proxy:RegisterEvent(NpcLoadComplete)
        proxy:RegisterEvent(EWorldEvent.MasterControllerChanged)
        proxy:RegisterEvent(Wrestle2End)
    end
end

---@param isGainControl boolean
---@return nil
function XChar8112:ScriptInit(isGainControl)
    self._leavingControl = false
    self._returnToCenterPending = false -- Base.ScriptInit再恢复NPC同步黑板上的请求。
    self._returnToCenterActive = false
    self._returnToCenterStarted = false
    self._returnToCenterNeedsPublish = true
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    self._wrestleCamDelayTarget = false
    if self._breakMirrorRearm then
        self._breakMirrorRearm()
    end
    self:StopRecordedTargetMove()
    self._combatPhaseBuffNextPollTime = 0
    self._offlineThreatNextCheckTime = 0
    self._offlineThreatBuffIds = self._offlineThreatBuffIds or {}
    self:ResetWrestle2TryProof()
    self._defenseActionWatch = nil
    Base.ScriptInit(self, isGainControl)
    if isGainControl then
        -- 接管时清旧线；重播起手时只恢复本次动作需要的线。
        self:ClearInterruptedSkillLinks(true)
        self:ReleaseODComboAim()
    end
    self._mechanismImmunityRebindPending = isGainControl
    self._birthArmorCheckPending = isGainControl
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:StopDeathBehaviors()
        return
    end
    self:TryApplyOpeningCameraProtection()
    self:ReserveRank3SelfLinks()
    self._newEagleHandoverPending = isGainControl and (self._newEagleODSource == 2 or self._newEagleActive
        or self._proxy:CheckNpcCurrentAction(self._uuid, 8112028) or self._proxy:CheckNpcCurrentAction(self._uuid, 8112029)
        or self._proxy:CheckNpcCurrentAction(self._uuid, 8112030) or self._proxy:CheckNpcCurrentAction(self._uuid, 8112031) or self._proxy:CheckNpcCurrentAction(self._uuid, 8112032))
    self._pendingSkillTicket = isGainControl and not self._newEagleHandoverPending and self._handoverSkillTicket or 0
    if isGainControl and IsDebug then
        Debug(format("[8112Handover] gain npc=%d eagle=%s source=%d skillTicket=%d", self._uuid, tostring(self._newEagleHandoverPending), self._newEagleODSource or 0, self._pendingSkillTicket))
    end
    if isGainControl and (self._proxy:CheckNpcCurrentAction(self._uuid, 8112029)
        or (self._newEagleActive or self._laoYingStateTreeActive) and self._laoYingBarCastId >= 0) then
        -- 已显示记录也能识别旧蓄力；先清条，不能被旧动作的逐帧补查刷回。
        self:SetHongZhaSyncValue("_laoYingBarCastId", LAO_YING_BAR_SUPPRESSED_CAST_ID)
        self._proxy:HideMechanismBar(LAO_YING_MECHANISM_BAR_ID)
    end
    self:RefreshMechanismParalysisImmunity()
    if self._nonTParryActive then
        self:EnsureNonTParryLocks()
    end
    self._sequenceActionWatch = false
    self._sequenceExitedState = false
    self:InitNewEagleDebug()
    self._counterEagleFeedbackPending = false
    self._counterHitFeedbackTargetUUID = 0
    self._counterHitFeedbackActionStarted = false
    self._counterHitFeedbackDelivered = false

    -- 保护/目标/阶段由黑板恢复；本端表现记录重建，不重播进入和冲刺的一次性震屏。
    self._wrestleCamSet = false
    self._wrestleCamTarget = false
    self._wrestleShakeLooping = false
    self._wrestleShakeTarget = false
    self._wrestleShakeMagic = false
    self._wrestle2RestorePending = self._wrestle2Active
    self._wrestle2NativeExitDeadline = 0
    if XMain.IsClient then
        self:ScheduleLocalWrestle2Cleanup()
    end
    self._wrestle2RequestTimerId = self._wrestle2RequestTimerId or 0
    self._wrestle2RequestTimerEpoch = self._wrestle2RequestTimerEpoch or 0
    if self._wrestle2Active or self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:ClearWrestle2Request()
    elseif self._wrestle2RequestDeadline > 0 then
        -- 接管只恢复剩余等待与超时，不重复向服务器发送申请。
        self:ArmWrestle2RequestTimeout()
    else
        self:ClearWrestle2Request()
    end
    self:SyncWrestle2StateTree()

    -- 8112 的选技权归状态树；XRelinkMonsterBase 旧 Lua AI 必须始终关闭，
    -- 否则它会每帧执行 CombatLogicSelectTarget，与状态树并行查找目标。
    self._stateTreeAiEnabled = false
    if self.isAiOpen ~= false then
        self:SetAiActive(false)
    end

    self.PlayUUID = self._proxy:GetPlayerNpcList() -- 当前玩家Npc列表
    -- 已处理玩家使用“数组 + 集合”保存：数组负责同步，集合负责快速防重。
    self._initialThreatTargets = self._initialThreatTargets or {}
    for key in pairs(self._initialThreatTargets) do
        self._initialThreatTargets[key] = nil
    end
    self._initialThreatTargetUUIDs = self._initialThreatTargetUUIDs or {}
    for key in pairs(self._initialThreatTargetUUIDs) do
        self._initialThreatTargetUUIDs[key] = nil
    end
    for i = 1, min(self._initialThreatTargetCount or 0, INITIAL_THREAT_TARGET_CAPACITY) do
        local playerUUID = self["_initialThreatTargetUUID" .. i]
        if type(playerUUID) == "number" and playerUUID > 0 then
            self._initialThreatTargetUUIDs[#self._initialThreatTargetUUIDs + 1] = playerUUID
            self._initialThreatTargets[playerUUID] = true
        end
    end

    self._hongZhaAngle = 0 -- 相对自身朝向偏转的角度，每次HongZha启动时随机
    self._hongZhaStartDistance = 20 -- A点到直线起始点B的距离（米）
    self._hongZhaPointInterval = 6 -- 相邻轰炸点间隔（米）
    self._hongZhaPointCount = 10 -- 包含B点在内的轰炸点数量
    self._hongZhaLaunchInterval = 0.2 -- 相邻子弹生成的时间间隔（秒）
    self._hongZhaTargetRandomOffsetMinDistance = 4 -- A点随机偏移的最小距离（米）
    self._hongZhaTargetRandomOffsetMaxDistance = 10 -- A点随机偏移的最大距离（米）

    -- AI 总开关默认关闭。只有 8112 状态树的“AI开关”被勾选后，
    -- EnableAI 任务才会开启 8112 的状态树配套 Lua，并从 Update 开始补发初始仇恨。
    if self._stateTreeAiEnabled then
        self:TryAddInitialThreatToPlayers()
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
function XChar8112:OnEnterLevel(npcUUID, isPlayer, isMasterPlayer, levelId)
    Base.OnEnterLevel(self, npcUUID, isPlayer, isMasterPlayer, levelId)
    if XMain.IsClient and npcUUID == self._proxy:GetLocalPlayerNpcId() then
        -- 镜像Boss不执行Update/Timer，进关事件直接清理本地玩家。
        self:ClearLocalWrestle2Residue()
        self:TryApplyOpeningCameraProtection()
    end
end

function XChar8112:OnMasterControllerChanged(levelId)
    Base.OnMasterControllerChanged(self, levelId)
    if XMain.IsClient then
        self:ClearLocalWrestle2Residue()
    end
end

---保留怪物基类Buff逻辑；FC到达时只撤销本脚本申请暂停与遗留弹刀请求。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8112:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == 81120051 and not self._leavingControl and not self._deathBehaviorStopped then
        local npc = self._proxy.Level:GetActor(self._uuid)
        if npc and npc.IsLocalControl and not self._returnToCenterPending then
            local cooldownUntil = self._returnToCenterCooldownUntil
            local now = self._proxy:GetFightTime()
            if cooldownUntil and now < cooldownUntil then
                -- 不续CD；清掉本次未接纳的通知，避免影响普通8112036的落点记录。
                self._proxy:RemoveBuffByKindAndCount(self._uuid, 81120051, 0)
            else
                -- 热更前已存在的实例可能尚无此同步字段；等新开局或接管注册后启用CD。
                if cooldownUntil then
                    local cooldownSeconds = 30
                    self:SetHongZhaSyncValue("_returnToCenterCooldownUntil", now + cooldownSeconds)
                end
                self:SetHongZhaSyncValue("_returnToCenterPending", true)
                self._returnToCenterNeedsPublish = true
                self:PublishReturnToCenter()
            end
        end
    end
    local missileId = WRESTLE2_PUNISH_BUFF_MISSILES[buffId]
    if missileId and casterNpcUUID == self._uuid and self._wrestle2Active then
        local targetUUID = self._wrestle2TargetUUID
        local boss = self._proxy.Level:GetActor(self._uuid)
        if boss and boss.IsLocalControl and self:Wrestle2ActorExists(targetUUID) then
            -- Buff接收者不影响瞄准；只由8112主控端朝本轮角力目标发射。
            if not self._proxy:LaunchMissile(self._uuid, targetUUID, missileId, missileId, 1) then
                Error("[8112] 角力惩罚Buff对应子弹发射失败，发射和子弹ID：" .. missileId)
            end
        end
    end
    if npcUUID == self._uuid and buffId == FC_PARALYSIS_BUFF_ID then
        self:ClearWrestle2Request()
        self._counterHitFeedbackTargetUUID = 0
        self._proxy:RemoveBuffByKindAndCount(self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 0)
        self:EnsureFcParalysisPlayback()
    end
end

---1000494实际移除时取消破韧强制锁定，正常结束和被Break/FC接管共用。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8112:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == 1000494 then
        self._proxy:CanceAllPlayerBreakResilienceLockTarget()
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
---@param rebootType number
---@param rebootId number
---@return nil
function XChar8112:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
        return
    end
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    self:RefreshNewEagleRoster(true, npcUUID)
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---@param npcUUID number
---@return nil
function XChar8112:OnNpcGoingDieEvent(npcUUID)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
        return
    end
    self:RefreshNewEagleRoster(true, npcUUID)
end

---@param npcUUID number
---@return nil
function XChar8112:OnNpcDyingEvent(npcUUID)
    if npcUUID == self._uuid then
        self:StopDeathBehaviors()
        return
    end
    self:RefreshNewEagleRoster(true, npcUUID)
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8112:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8112:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if isPlayer then
        self:ScheduleThreatRefresh()
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function XChar8112:OnNpcLoadCompleteEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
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

---@param npcUUID number
---@param contextId number
---@param eventName string
---@return nil
function XChar8112:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then
        return
    end
    if eventName == "EnterDeathState" then
        self:StopDeathBehaviors()
        -- 死亡叶保持Running，不触发完成重选或回到Root；死亡动作由引擎自身负责。
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        -- 中断旧状态时仍可能派发ExitTask；不再恢复目标、加Buff或启动新机制。
        self:StopDeathBehaviors()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if self:HandleSequenceTask(contextId, eventName) then
        return
    end
    if eventName == "ConsumeTaggedHit" then
        local context = self:GetSequenceContext()
        if context then
            local state = context.Blackboard:GetInt("TaggedHitState")
            if state > 0 then
                self:SetSequenceInt(context, "TaggedHitState", -state)
            end
        end
        self._taggedHitDeadline = nil
        self:HandleSequenceTask(contextId, "SequenceDiscard")
        return
    end
    if eventName == "BeginReturnToCenter" then
        self._returnToCenterActive = true
        self._returnToCenterStarted = false
        -- 回场不是技能序列的一招；后续破韧、弹刀等不能拿上一个动作的旧账目结算它。
        self:HandleSequenceTask(contextId, "SequenceDiscard")
        return
    elseif eventName == "CompleteReturnToCenter" then
        if not self._returnToCenterStarted and not self._leavingControl then
            -- 起播失败也只消费一次，不让置顶的回场分支挡住正常选技。
            self:ConsumeReturnToCenter()
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    elseif eventName == "ExitReturnToCenter" then
        if self._returnToCenterActive then
            self:StopRecordedTargetMove()
        end
        self._returnToCenterActive = false
        self._returnToCenterStarted = false
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    elseif eventName == "PollReturnToCenterReady" then
        -- 选技边界和换端都在首个Tick放行，不在快照还原时抢跑。
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if eventName == "BeginWrestle2Try52" or eventName == "BeginWrestle2Try54" then
        self:BeginWrestle2Try(contextId, eventName == "BeginWrestle2Try52" and 811490020 or 811490030)
        return
    end
    if eventName == "PollWrestle2Try" then
        self:PollWrestle2Try(contextId)
        return
    end
    if eventName == "ExitWrestle2Try" then
        -- 破韧/弹刀/FC可先切出旧叶，动作Abort通知不一定先到；记下本轮前置的后续入口。
        local context = self:GetSequenceContext()
        if context then
            local runtime = self:GetSequenceActionRuntime(context, self._wrestle2TryStateGuid, 1)
            if self._wrestle2TryCastId >= 0 or runtime and runtime.CastStarted then
                self:AdvanceWrestle2Try(context)
            end
        end
        self:ResetWrestle2TryProof()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if eventName == "FinishWrestle2TryChain" then
        self:FinishWrestle2TryChain(contextId)
        return
    end
    if eventName == "BeginNonTParryReaction52" or eventName == "BeginNonTParryReaction54" or eventName == "ExitNonTParryReaction"
        or eventName == "BeginNonTParryVictory" then
        local context = self:GetSequenceContext()
        if context then
            if eventName == "ExitNonTParryReaction" then
                self:SetSequenceInt(context, "NonTParryReactionAction", 0)
            else
                self:SetSequenceInt(context, SEQUENCE_KEYS[2], eventName == "BeginNonTParryReaction52" and WRESTLE_TRY_54_STEP or WRESTLE_TRY_FINISH_STEP)
                if eventName == "BeginNonTParryVictory" then
                    self:GrantWrestle2SuccessReward(true)
                end
            end
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if eventName == "Wrestle2TryRestoreWait" or eventName == "Wrestle2TryRestore52" or eventName == "Wrestle2TryRestore54" then
        -- 换端只恢复快照所在的尝试动作，不能把换端强制Abort当作正常打断。
        local context = eventName ~= "Wrestle2TryRestoreWait" and self:GetSequenceContext()
        if context then
            self:SetSequenceInt(context, SEQUENCE_KEYS[2], eventName == "Wrestle2TryRestore52" and WRESTLE_TRY_52_STEP or WRESTLE_TRY_54_STEP)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, context and Succeeded or Running)
        return
    end
    if eventName == "BeginDefenseAction25" or eventName == "BeginDefenseAction26" or eventName == "BeginDefenseAction15" then
        local actionId = tonumber(sub(eventName, -2)) + 8112000
        self._defenseActionWatch = { ActionId = actionId, StartDeadline = self._proxy:GetFightTime() + MECHANISM_CAST_START_TIMEOUT }
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    if eventName == "PollDefenseAction" then
        self:PollDefenseAction(contextId)
        return
    end
    if eventName == "ExitDefenseAction" then
        if self._defenseActionWatch and self._defenseActionWatch.ActionId == 8112015 and self:GetSequenceContext() then
            self:ReleaseDefensePenaltyLocks()
        end
        self._defenseActionWatch = nil
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if eventName == "BeginFcParalysisWait" or eventName == "ResumeFcParalysisAfterBroken" then
        self:BeginFcParalysisWait(contextId, eventName == "ResumeFcParalysisAfterBroken")
        return
    end
    if eventName == "PollFcParalysisWait" then
        self:PollFcParalysisWait(contextId)
        return
    end
    if eventName == "PollBreakRecovery" then
        self:PollBreakRecovery(contextId)
        return
    end
    if eventName == "BeginWrestle2StateTreeWait" then
        self:EndODHongZha()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    if eventName == "ExitWrestle2StateTreeWait" then
        local context = self:GetSequenceContext()
        if context then
            self:SetSequenceInt(context, "角力等待已进入", 0)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if eventName == "PollWrestle2StateTreeWait" then
        local ended = not self._wrestle2Active and self._wrestle2ReturnPending
        self._proxy:SetStateTreeTaskContextOptimise(contextId, ended and Succeeded or Running)
        return
    end
    if eventName == "ConsumeWrestle2CombatReturn" then
        self:ConsumeWrestle2CombatReturn(contextId)
        return
    end
    if self:HandleNewEagleTask(contextId, eventName) then
        return
    end
    if eventName == "ConsumeNormalCounterRequest" then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 0)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if eventName == "PrepareSkill36Target" then
        self:PrepareSkill36Target()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    elseif eventName == "FinishSkill36Target" then
        self:FinishSkill36Target()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "PrepareODSkillXHongZha" or eventName == "ClearODSkillXHongZhaPending" then
        -- 兼容尚未重新导出的旧状态树；正式OD连招不再生成X阵。
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    local comboKey, actionId = match(eventName, "^BeginODComboAim:(%d+):(%d+)$")
    if comboKey then
        self:BeginODComboAim(tonumber(comboKey), tonumber(actionId))
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    elseif eventName == "TickODComboAim" then
        self:RefreshODComboAim()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    elseif eventName == "ReleaseODComboAim" then
        self:ReleaseODComboAim()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "BeginOD1HongZha" then
        -- 第一次OD的10秒随机点名列阵仍然关闭。
        -- self:BeginODHongZha(1)
        self:BeginODHongZha(0)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end

    if eventName == "BeginOD2HongZha" then
        -- 第三次及以后也复用该状态树分支，只调整真正第二次OD的点名人数。
        local targetCount = self._odHongZhaODCount == 2 and 1 or 2
        self:BeginODHongZha(targetCount)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end

    if eventName == "TickODHongZha" then
        self:TickODHongZha()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end

    if eventName == "EndODHongZha" then
        self:EndODHongZha()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "PrepareLaoYingHongZhaSingle" then
        -- 三轮版本已在后跳前声明轮号；Buff单轮没有后跳，只在这里声明第1轮。
        if (self._laoYingHongZhaPendingRound or 0) == 0 then
            self:SetHongZhaSyncValue("_laoYingHongZhaPendingRound", 1)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "PrepareLaoYingHongZha1" or eventName == "PrepareLaoYingHongZha2" or eventName == "PrepareLaoYingHongZha3" then
        local round = eventName == "PrepareLaoYingHongZha1" and 1 or (eventName == "PrepareLaoYingHongZha2" and 2 or 3)
        self:SetHongZhaSyncValue("_laoYingHongZhaPendingRound", round)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "EndLaoYingHongZhaRound" then
        self:ClearLaoYingLink()
        self:StopStateTreeHongZha(HONG_ZHA_OWNER_LAO_YING)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "BeginDefenseMissiles" or eventName == "TickDefenseMissiles" then
        if eventName == "BeginDefenseMissiles" then
            self:BeginDefenseMissiles()
        end
        self:TickDefenseMissiles()
        -- 父状态侧任务不参与流转；持续Tick，子状态切换不会重建点名名单和X型阵。
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end

    if eventName == "EndDefenseMissiles" then
        local context = self:GetSequenceContext()
        -- 防御破韧叶先写入阶段2，再进入该任务；超时阶段1只停发，不销毁已发弹体。
        self:EndDefenseMissiles(context and context.Blackboard:GetInt(DEFENSE_TERMINAL_STAGE_KEY) == DEFENSE_BROKEN_STAGE)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "InitDefenseThreshold" then
        -- AI开启后先注入派生脚本阈值；当前韧性比较、本轮激活和一次性门槛都由树求值。
        -- 初始化时写入整数槽并标脏同步，不在Update里轮询。
        local level = self._proxy.Level
        local npc = level and level:GetActor(self._uuid)
        local component = npc and npc.StateTreeComponent
        local context = component and component.Executor and component.Executor.Context
        local initialized = context and self:SetSequenceInt(context, DEFENSE_THRESHOLD_BLACKBOARD_KEY, self:GetDefenseBreakGaugeThreshold())
        self._proxy:SetStateTreeTaskContextOptimise(contextId, initialized and Succeeded or Failed)
        return
    end

    if eventName == "ResetNormalDefenseThreshold" or eventName == "PollNormalDefenseThreshold" then
        local newRound = eventName == "ResetNormalDefenseThreshold"
        if self._returnToCenterNeedsPublish then
            self:PublishReturnToCenter()
        end
        local context = self:GetSequenceContext()
        if context and not newRound then
            if self._newEagleHandoverPending then
                self:PublishNewEagleRestart()
            elseif (self._pendingSkillTicket or 0) > 0 then
                self:RestoreSkillTicket(context)
            end
        end
        local updated = false
        if context and (newRound or context.Blackboard:GetBool(NORMAL_STATE_BLACKBOARD_KEY)) then
            updated = self:UpdateNormalDefenseThreshold(context, newRound)
        end
        -- 仅Break收尾采样并重置本轮；Root观察覆盖常态中的弹刀/破韧，OD期间不计入。
        local status = Running
        if newRound then
            status = updated and Succeeded or Failed
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
        return
    end

    if eventName == "PlayDefenseEntryCv" then
        -- 仅真实的防御入口播放；收尾或换端重进防御父状态不重播。
        self:PlayActionCv(12) -- 防御机制CV。
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "BeginDefenseStateTree" or eventName == "EndDefenseStateTree" then
        local active = eventName == "BeginDefenseStateTree"
        self._defenseStateTreeActive = active
        self:MonsterSubSetVarSyncValue("_defenseStateTreeActive", active)
        -- 父状态维护机制保护和清理；其重进不代表触发了新一轮防御。
        self:RefreshMechanismParalysisImmunity()
        if not active then
            -- 防御破韧只归8112027处理，不把残留标记带入普通破韧分支。
            self._proxy:HideMechanismBar(DEFENSE_MECHANISM_BAR_ID)
            self._proxy:RemoveBuff(self._uuid, 1000494)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "BeginNormalBroken" or eventName == "EndNormalBroken" then
        local active = eventName == "BeginNormalBroken"
        self._normalBrokenStateTreeActive = active
        self:MonsterSubSetVarSyncValue("_normalBrokenStateTreeActive", active)
        local context = self:GetSequenceContext()
        if context then
            self:SetSequenceInt(context, "普通破韧流程中", active and 1 or 0)
            if active and self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
                self:SetSequenceInt(context, FC_PARALYSIS_ACTIVE_KEY, 1)
            end
        end
        if active then
            if not self._proxy:CheckBuffByKind(self._uuid, 1000494) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1000494, 1, 0, 0)
            end
            -- 8054011本身是ShakeAllCamera，仅调用一次即可；本体QTE标记由事件和任务互相兜底。
            local playerUUID = self._proxy:GetLocalPlayerNpcId()
            if type(playerUUID) == "number" and playerUUID > 0 and self._proxy:CheckActorExist(playerUUID) then
                self._proxy:ApplyMagic(self._uuid, playerUUID, 8054011, 1, 0, 0)
            end
        else
            -- 结束/被Break接管后清掉请求标记，避免同一次破韧再次进入三段动作。
            self._proxy:RemoveBuff(self._uuid, 1000494)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "CommitOverDrive" then
        -- 8112011结束后确认进入OD；第一次接8112052→8112054，第二次只接老鹰首轮，再进正式组。
        if self:GetOverDriveStateValue() ~= OverDrive then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000464, 1, 0, 0)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "ApplyBreakStartEffects" then
        self:ApplyBreakStartEffects(contextId)
        return
    end

    if eventName == "ApplyBreakExitEffects" then
        self:SetCurOverDriveState(Base.OverDriveState.None)
        self:ReleaseBreakGameplayLocks()
        local context = self:GetSequenceContext()
        if context and context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) == 1 then
            self:SetSequenceInt(context, OD_BREAK_EFFECTS_KEY, 2)
            self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005176, 1)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "ApplyBreakGameplayLocks" then
        self:ApplyBreakGameplayLocks(contextId)
        return
    end

    if eventName == "BeginLaoYingStateTree" then
        self:EndODHongZha()
        if not self._laoYingStateTreeActive then
            self:SetHongZhaSyncValue("_laoYingBarCastId", -1)
            self:ResetLaoYingTargets()
            self:SetHongZhaSyncValue("_laoYingPreviousFightTarget", self._proxy:GetFightTargetId(self._uuid))
            self:BeginEagleCvTips()
        end
        -- 父机制进入时持有双锁，覆盖三轮后跳、老鹰动作、弹刀反应和轮间等待。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000465, 1, 0, 0) -- 锁定OD值。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0) -- 锁定韧性。
        self._laoYingStateTreeActive = true
        self:MonsterSubSetVarSyncValue("_laoYingStateTreeActive", true)
        self:RefreshMechanismParalysisImmunity()
        self._stateTreeAiEnabled = false
        -- 先接管旧Lua衔接，再打断常规动作；消费临时触发Buff，避免持续存在导致重复进入。
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, LAO_YING_STATE_TREE_BUFF_ID, 0)
        self:TryAddInitialThreatToPlayers()
        -- 父状态侧任务持续Running，退出时由ExitTask释放选技权，不参与子状态完成判定。
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end

    if eventName == "UpdateLaoYingStateTree" then
        local now = self._proxy:GetFightTime()
        self:EnsureLaoYingTarget()
        self:TickStateTreeHongZha(now, HONG_ZHA_OWNER_LAO_YING)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end

    if eventName == "PrepareLaoYingRound" then
        -- 每轮8112028开始前清除上一轮命中标记，避免旧Buff直接触发本轮8112032。
        -- 这里只做轮次清理；后跳、三轮顺序和8112032的释放条件仍由状态树负责。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 81120006, 0)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "WaitLaoYingTarget" then
        -- 每轮固定点名，不修改仇恨数值；无在场玩家时等待，目标离场时重新选取。
        local hasTarget = self:EnsureLaoYingTarget()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, hasTarget and Succeeded or Running)
        return
    end

    if eventName == "EndLaoYingStateTree" then
        self:ClearLaoYingLink()
        local wasActive = self._laoYingStateTreeActive
        self:StopStateTreeHongZha(HONG_ZHA_OWNER_LAO_YING)
        self:SetHongZhaSyncValue("_laoYingHongZhaRound", 0)
        self:SetHongZhaSyncValue("_laoYingHongZhaPendingRound", 0)
        -- 执行过程中再次收到的同类触发不排队，结束后等待下一次新增Buff。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, LAO_YING_STATE_TREE_BUFF_ID, 0)
        self._laoYingStateTreeActive = false
        self:MonsterSubSetVarSyncValue("_laoYingStateTreeActive", false)
        if not self._newEagleActive then
            self:SetHongZhaSyncValue("_eagleCvFollowupDeadline", 0)
        end
        self:RefreshMechanismParalysisImmunity()
        local previousTarget = self._laoYingPreviousFightTarget or 0
        if previousTarget > 0 and self._proxy:CheckActorExist(previousTarget) then
            self._proxy:SetFightTarget(self._uuid, previousTarget)
        end
        self:ResetLaoYingTargets()
        -- 仅离开整组机制时解锁；EndLaoYingHongZhaRound和弹刀换轮不释放。
        -- 父状态异常退出同样清理，避免双锁残留到后续战斗。
        if wasActive then
            self:ReleaseMechanismLock(1000465, 1000466)
            self:ReleaseMechanismLock(1000467, 1000468)
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "EnableAI" then
        self._stateTreeAiEnabled = true
        -- 不开启 XRelinkMonsterBase.isAiOpen；旧 Lua AI 与状态树不能同时拥有选技权。
        -- 在进入原战斗树之前先补一次仇恨，避免首个技能因暂无目标而失败。
        self:TryAddInitialThreatToPlayers()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    if eventName == "DisableAI" then
        self._stateTreeAiEnabled = false
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    if eventName == "BeginOpeningAnimationGate" then
        -- 换端的强制Abort在恢复状态树后发生；等到首次Tick再决定去播动作或收尾。
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    if eventName == "PollOpeningAnimationGate" then
        self:PollOpeningAnimationGate(contextId)
        return
    end
    if eventName == "RecordOpeningAnimationPlayed" then
        self:RecordOpeningAnimationPlayed()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end

    Error(format("8112 收到未知状态树任务: %s", tostring(eventName)))
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Failed)
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param isResume boolean
---@return nil
function XChar8112:OnWrestle2Start(bossUUID, tRoleUUID, wrestleId, isResume)
    if bossUUID ~= self._uuid or type(wrestleId) ~= "number" or wrestleId <= 0 or self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 先解除申请暂停，GetSequenceContext才能提交旧技能并发布角力接管门闩。
    self:ClearWrestle2Request()
    self:ClearNonTParry()
    if self._wrestle2Active and (not isResume or self._wrestle2ConfigId ~= wrestleId or self._wrestle2TargetUUID ~= tRoleUUID) then
        self:FinishWrestle2()
    end
    if not isResume then
        self:SetHongZhaSyncValue("_wrestle2RewardTime", 0)
        local context = self:GetSequenceContext()
        if context then
            self:CommitSequence(context)
        end
        self:SetHongZhaSyncValue("_wrestle2ResultSettled", false)
        self:SetHongZhaSyncValue("_wrestle2Stage", 0)
    end
    self._wrestle2RestorePending = false
    self._wrestle2NativeExitDeadline = 0
    self:SetHongZhaSyncValue("_wrestle2ConfigId", wrestleId)
    self:SetHongZhaSyncValue("_wrestle2TargetUUID", tRoleUUID or 0)
    self:SetHongZhaSyncValue("_wrestle2ReturnPending", false)
    self:SetHongZhaSyncValue("_wrestle2Active", true)
    -- 对照8005：T位正式进入角力时置空全部机制点；快照恢复不重新打开面板。
    self._proxy:EmptyBossMechanismPoints(self._uuid, NON_T_PARRY_REQUIRED_COUNT)
    self:ApplyWrestle2Locks()
    self:EnsureWrestle2TargetBuffs(isResume)
    self:SyncWrestle2StateTree()
end

---@param stage number
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param punishTierIndex number
---@param playerAdvantage number
---@param isResume boolean
---@return nil
function XChar8112:OnWrestle2StageChanged(stage, bossUUID, tRoleUUID, wrestleId, punishTierIndex, playerAdvantage, isResume)
    if bossUUID ~= self._uuid or wrestleId ~= self._wrestle2ConfigId or not self._wrestle2Active or self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    self:SetHongZhaSyncValue("_wrestle2Stage", stage)
    if stage == Punish and (not isResume or not self._proxy:CheckBuffByKind(self._uuid, 81120047)) then
        -- 进入角力惩罚阶段0.5秒后爆气；阶段已结束或自身死亡则不补发，换端快照仅补缺失效果。
        self._proxy:AddTimerTask(0.5, function()
            if self._wrestle2Active and self._wrestle2Stage == Punish and self._wrestle2ConfigId == wrestleId and not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid)
                and (not isResume or not self._proxy:CheckBuffByKind(self._uuid, 81120047)) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 81120047, 1, 0, 0)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 81120048, 1, 0, 0)
            end
        end)
    end
    if stage == EndPerform then
        -- 重连不会补发Result；结束表演本身也能确认玩家锁血已该解除。
        self:SetHongZhaSyncValue("_wrestle2ResultSettled", true)
        self:ReleaseWrestle2TargetHealth()
    end
    self:UpdateWrestle2CameraStage(stage, tRoleUUID, isResume)
    self:ApplyWrestle2Locks()
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@return nil
function XChar8112:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    if bossUUID ~= self._uuid or wrestleId ~= self._wrestle2ConfigId or not self._wrestle2Active then
        return
    end
    self:SetHongZhaSyncValue("_wrestle2ResultSettled", true)
    self:ReleaseWrestle2TargetHealth()
    if result == Success then
        self:GrantWrestle2SuccessReward(false)
    end
    -- 正式角力成功只结算扣OD；镜头、碰撞保护与BOSS锁仍保持到真实End。
    -- 80560036用于8056关闭水牢，8112没有水牢，不添加这个常驻关闭标记。
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@param abortReason number
---@return nil
function XChar8112:OnWrestle2End(bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    if XMain.IsClient then
        if bossUUID ~= self._proxy:GetSelfNpcId() then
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
    if bossUUID ~= self._uuid then
        return
    end
    if not self._wrestle2Active or wrestleId ~= self._wrestle2ConfigId or tRoleUUID ~= self._wrestle2TargetUUID then
        if not self._wrestle2Active and abortReason == WRESTLE2_BOSS_CONTROLLER_CHANGED then
            self:ClearInterruptedWrestle2Camera(tRoleUUID, true)
        end
        return
    end
    if abortReason == WRESTLE2_BOSS_CONTROLLER_CHANGED or abortReason == WRESTLE2_T_ROLE_OFFLINE then
        self:ClearInterruptedWrestle2Effects(tRoleUUID)
    end
    if result ~= Success then
        self:SetHongZhaSyncValue("_wrestle2RewardTime", -1)
    end
    self:FinishWrestle2()
    if not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid) then
        self:SetHongZhaSyncValue("_wrestle2ReturnPending", true)
        self:SyncWrestle2StateTree()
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
function XChar8112:OnNpcCounterSuccessBroadcast(triggerNpcUUID, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
    if triggerNpcUUID ~= self._uuid or not self._nonTParryActive or self._nonTParrySuccessCount >= NON_T_PARRY_REQUIRED_COUNT
        or self._nonTParryFlowState == 3 or self._wrestle2Active or self._wrestle2RequestDeadline > self._proxy:GetFightTime() then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if self._proxy:CheckBuffByKind(counterNpcUUID, 1000487) or not CSMatchAnyTag(triggerTag, WRESTLE2_TRIGGER_TAGS) or not CSMatchAnyTag(counterTag, WRESTLE2_COUNTER_TAGS) then
        return
    end
    local found, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not found or triggerMissileUUID <= 0 or not (actionId == 8112052 and triggerMissileTemplateId == 81125206
        or actionId == 8112054 and triggerMissileTemplateId == 81120405) then
        return
    end
    if triggerMissileUUID == self._nonTParryMissile1UUID or triggerMissileUUID == self._nonTParryMissile2UUID or triggerMissileUUID == self._nonTParryMissile3UUID then
        return
    end
    local context = self:GetSequenceContext()
    if not context or self._wrestle2TryStateGuid ~= (actionId == 8112052 and 811490020 or 811490030)
        or context.Blackboard:GetInt("NonTParryReactionAction") ~= 0 then
        return
    end
    -- 正值进普通受击，负值进Boss角力失败；保留动作ID供换端时重选。
    local reactionAction = self._nonTParrySuccessCount + 1 >= NON_T_PARRY_REQUIRED_COUNT and -actionId or actionId
    self:SetSequenceInt(context, "NonTParryReactionAction", reactionAction)
    -- 同一次出招只能承接一次受击，同一发子弹被多个玩家弹中也只扣一点。
    if self._nonTParrySuccessCount == 0 then
        self:SetHongZhaSyncValue("_nonTParryMissile1UUID", triggerMissileUUID)
    elseif self._nonTParrySuccessCount == 1 then
        self:SetHongZhaSyncValue("_nonTParryMissile2UUID", triggerMissileUUID)
    else
        self:SetHongZhaSyncValue("_nonTParryMissile3UUID", triggerMissileUUID)
    end
    self:CountNonTParrySuccess(counterNpcUUID)
end

---非T开始由服务器确认；首发前已发生的成功次数一并提交，重连只对齐不重复扣次数。
---@param bossUUID number
---@param wrestleId number
---@param triggerRoleUUID number
---@param isResume boolean
---@return nil
function XChar8112:OnWrestle2NonTParryStart(bossUUID, wrestleId, triggerRoleUUID, isResume)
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
    self:SetHongZhaSyncValue("_nonTParryFlowState", 2)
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
function XChar8112:OnWrestle2NonTParryCountChanged(count, isResume)
    if not self._nonTParryActive or self._nonTParryFlowState ~= 2 then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return
    end
    local accepted = NON_T_PARRY_REQUIRED_COUNT - count
    if accepted > self._nonTParrySuccessCount then
        self:SetHongZhaSyncValue("_nonTParrySuccessCount", accepted)
    elseif isResume and accepted < self._nonTParrySuccessCount then
        self._proxy:Wrestle2AddNonTParryCount(accepted - self._nonTParrySuccessCount)
    end
end

---主动清理不重复结算；T位抢占由T位Start承接，未达标的非T流程不跳过后续尝试。
---@return nil
function XChar8112:OnWrestle2NonTParryEnd()
    if self._nonTParryFlowState ~= 2 then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return
    end
    -- 此事件派发时FlowType仍为旧非T值；下一帧区分T位接手和非T流程单独结束。
    self:SetHongZhaSyncValue("_nonTParryFlowState", 3)
end

---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag number
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
---@return nil
function XChar8112:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    if triggerNpcUUID ~= self._uuid then
        return
    end
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) or self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end
    -- 老鹰Before跳转可能先结束当前段；用本次子弹保留After的原反馈归属。
    local isEagleCounter = self:IsEagleCounterActive() or triggerMissileTemplateId == 81123002
    self._counterEagleFeedbackPending = isEagleCounter
    if triggerNpcUUID == self._uuid and self._newEagleActive and (self._newEagleLeg or 0) > 0 and self:GetNewEagleAttackMode(self._newEagleLeg) == 2 then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
    end
    if isEagleCounter then
        return
    end
    if CSMatchAnyTag(triggerTag, WRESTLE2_TRIGGER_TAGS) then
        -- 角力独立处理，不套普通弹刀扇形限制；老鹰已在上方按原规则返回。
        if CSMatchAnyTag(counterTag, WRESTLE2_COUNTER_TAGS) and self._proxy:CheckBuffByKind(counterNpcUUID, WRESTLE2_TANK_BUFF_KIND) then
            self:RequestWrestle2(counterNpcUUID)
        end
        return
    end
    -- 普通弹刀请求不排队；老鹰和角力已在上方按各自规则处理。
    if CSMatchAnyTag(triggerTag, INTERRUPT_COUNTER_TRIGGER_TAGS) and self:IsNormalCounterPendingOrPlaying() then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end
    if not self:CanAcceptNormalCounter(counterNpcUUID) then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
    end
end

---普通弹刀成功统一走重弹刀反馈；可打断攻击等8112018实际起播再发反馈。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag number
---@return nil
function XChar8112:OnNpcAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) or self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return
    end
    if triggerNpcUUID ~= self._uuid then
        return
    end
    local isEagleCounter = self._counterEagleFeedbackPending or self:IsEagleCounterActive()
    self._counterEagleFeedbackPending = false
    if type(counterNpcUUID) ~= "number" or counterNpcUUID <= 0 or not self._proxy:CheckActorExist(counterNpcUUID) then
        return
    end
    local isMultiInteract = not isEagleCounter and CSMatchAnyTag(triggerTag, WRESTLE2_TRIGGER_TAGS)
    if not isEagleCounter and (self._wrestle2Active or isMultiInteract) then
        -- 角力入口不等待8112018，也不叠加普通弹刀的即时反馈；老鹰仍走自己的受击分支。
        self._counterHitFeedbackTargetUUID = 0
        -- self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560065, 1, 0, 0) -- 拉近镜头。
        -- self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560066, 1, 0, 0) -- 震屏。
        -- self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560067, 1, 0, 0) -- 顿帧。
        return
    end
    if isEagleCounter then
        -- 老鹰仍保留原受击动作和反馈归属。
        self._counterHitFeedbackTargetUUID = counterNpcUUID
        self:TryPlayCounterHitFeedback()
        return
    end

    if CSMatchAnyTag(triggerTag, INTERRUPT_COUNTER_TRIGGER_TAGS) then
        -- 防止重复成功通知在8112018期间重新添加已消费的81120023。
        if self:IsNormalCounterPendingOrPlaying() then
            return
        end
        -- 登记真实弹刀者，等受击动作起播后发送四种反馈。
        self._counterHitFeedbackTargetUUID = counterNpcUUID
        self._proxy:ApplyMagic(self._uuid, self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 1, 0, 0)
        self:TryPlayCounterHitFeedback()
    elseif not self._counterHitFeedbackDelivered then
        -- 不可打断的攻击保留原重弹刀即时反馈。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560065, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560066, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 80560067, 1, 0, 0)
    end
end

---防御期间只拦最终血量伤害，不覆写削韧倍率或使用硬免伤。
---@param eventArgs AfterDamageCalcEventArgs
---@return nil
function XChar8112:AfterDamageCalc(eventArgs)
    if eventArgs.Target ~= self._uuid then
        return
    end
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local stage = context.Blackboard:GetInt(DEFENSE_TERMINAL_STAGE_KEY)
    if stage == DEFENSE_BROKEN_STAGE then
        return -- 触发防御破韧的那一击不掉血，之后的攻击恢复扣血。
    end
    local protectLife = self._defenseStateTreeActive
    if not protectLife and stage == DEFENSE_PENALTY_STAGE then
        -- 惩罚在防御父状态之外；只在实际惩罚/换端重播路径上延续保护，避免旧标记影响普通战斗。
        for i = context.ActivePath.Count - 1, 0, -1 do
            local stateId = context.Tree.States[context.ActivePath[i]].Id
            if DEFENSE_PENALTY_STATES[stateId] then
                protectLife = true
                break
            end
        end
    end
    if protectLife then
        self._proxy:SetAfterDamageMagicContext(eventArgs.ContextId, 0, 0, eventArgs.FinalHackDamage)
    end
end

---普通与防御均接受真实破韧；状态树按当前防御分支决定动作，不由Lua选技。
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
---@return nil
function XChar8112:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid or self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    self:ApplyBrokenEffectBuffs()
    if self:IsOdBreakExclusive() then
        return
    end
    -- FC期间同样保留真实破韧的QTE标记；状态树播完破韧后再恢复仍有效的瘫痪。
    -- 状态树可在NpcBrokenBefore就进入普通破韧；先补Buff，不能被已接管动作的标记挡住。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000494, 1, 0, 0)
    if self._defenseStateTreeActive then
        -- 防御破韧即时停发、销毁已发跟随弹并移除机制条。
        self:EndDefenseMissiles(true)
        self._proxy:HideMechanismBar(DEFENSE_MECHANISM_BAR_ID)
        return
    end
    if self._normalBrokenStateTreeActive then
        return
    end
    -- 不调用Base.OnNpcBrokenAfter，避免基类再选一次受击动作。
end

---@param magicTags table
function XChar8112:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags)
    -- 破韧QTE特效按命中触发，不受受击动作的阶段限制。
    if targetId == self._uuid and CSMatchAnyTag(magicTags, HIT_TAGS.BreakQte) then
        self:ApplyBrokenEffectBuffs()
    end
    -- 只认大招受击判定，不按必杀伤害分类或动作ID放行。
    if targetId ~= self._uuid or not CSMatchAnyTag(magicTags, HIT_TAGS.Ultra) then
        return
    end
    local context = self:GetSequenceContext()
    local proxy, uuid = self._proxy, self._uuid
    if not context or not context.Tree.Blackboard:TryGetIndex("TaggedHitState")
        or self._defenseStateTreeActive or self._newEagleActive or self._laoYingStateTreeActive
        or self._wrestle2Active or self._normalBrokenStateTreeActive or self:IsOdBreakExclusive()
        or proxy:GetNpcInBrokenState(uuid) or proxy:CheckBuffByKind(uuid, FC_PARALYSIS_BUFF_ID)
        or proxy:CheckBuffByKind(uuid, 1000465) or proxy:CheckBuffByKind(uuid, 1000467) or proxy:CheckBuffByKind(uuid, 1000469) then
        return
    end
    for i = context.ActivePath.Count - 1, 0, -1 do
        -- 运行态的状态ID是字符串，不能直接与编辑器的数字GUID比较。
        local stateId = context.Tree.States[context.ActivePath[i]].Id
        if stateId == "811200003" or stateId == "811285082" or stateId == "811310000" or stateId == "811310057" or stateId == "811299003" or stateId == "811960010" then
            local state = context.Blackboard:GetInt("TaggedHitState")
            if state <= 0 and self:SetSequenceInt(context, "TaggedHitState", state == -1 and 2 or 1) then
                self._taggedHitDeadline = proxy:GetFightTime() + 0.2
            end
            return
        end
    end
end

---保留基类的OD元数据与特效，同时添加白龙同款OD减伤。
---@param targetUUID number
---@return nil
function XChar8112:OnNpcEnterOverDrive(targetUUID)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if targetUUID ~= self._uuid then
        return
    end
    if not self._odHongZhaInOverDrive then
        self:SetHongZhaSyncValue("_odHongZhaODCount", self._odHongZhaODCount + 1)
        self:SetHongZhaSyncValue("_odHongZhaInOverDrive", true)
    end
    Base.OnNpcEnterOverDrive(self, targetUUID)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005552, 1, 0, 0)
end

---大招起始事件只给本次施法者上免眩晕，不给整个连携名单发放。
---@param gameplayActive boolean|nil
---@param isInChain boolean|nil
---@param chainRemainTime number
---@param chainNpcList userdata
---@param chainLevel number
---@param curChainStartNpcId number|nil
---@return nil
function XChar8112:OnFullChainSkillStart(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainStartNpcId)
    local proxy = self._proxy
    if self._leavingControl or self._deathBehaviorStopped or not curChainStartNpcId
        or not proxy:CheckActorExist(curChainStartNpcId) or not proxy:IsPlayerNpc(curChainStartNpcId) then
        return
    end
    proxy:ApplyMagic(self._uuid, curChainStartNpcId, XChar8112.PLAYER_ULT_STUN_IMMUNITY, 1)
end

---按个人大招结束事件清理；配表的结束帧在打断时也执行。
---@param gameplayActive boolean|nil
---@param isInChain boolean|nil
---@param chainRemainTime number
---@param chainNpcList userdata
---@param chainLevel number
---@param curChainEndNpcId number|nil
---@return nil
function XChar8112:OnFullChainSkillEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainEndNpcId)
    local proxy = self._proxy
    if self._leavingControl or not curChainEndNpcId or not proxy:CheckActorExist(curChainEndNpcId) or not proxy:IsPlayerNpc(curChainEndNpcId) then
        return
    end
    proxy:RemoveBuff(curChainEndNpcId, XChar8112.PLAYER_ULT_STUN_IMMUNITY)
end

---覆盖基类的Break放技能入口；移除OD减伤并维护元数据，动作仍由状态树负责。
---@param targetUUID number
---@return nil
function XChar8112:OnNpcODBreakAfter(targetUUID)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if targetUUID ~= self._uuid then
        return
    end
    self:SetHongZhaSyncValue("_odHongZhaInOverDrive", false)
    if self._newEagleODSource == 2 then
        self:SetHongZhaSyncValue("_newEagleODSource", 0)
        self._newEagleHandoverPending = false
        local context = self:GetSequenceContext()
        if context then
            self:WriteCombatBlackboard(context, "NewEagleRestartPending", false, BLACKBOARD_KIND_BOOL)
        end
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0) -- 移除OD减伤。
    self:SetCurOverDriveState(Base.OverDriveState.BreakStart)
    self:ClearWrestle2Request()
    self:ApplyOdBreakFeedback()
end

---原生Break计时结束不等于恢复动作开始；起身及解锁统一由状态树的ApplyBreakExitEffects处理。
---@param targetUUID number
---@return nil
function XChar8112:OnNpcODExitBreakAfter(targetUUID)
    -- 不调用基类：旧流程会强制打断当前动作并尝试释放未配置的breakEndSkill。
end

---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
---@return nil
function XChar8112:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    -- 首次镜像没有_uuid；只有这三段动作需要镜像做本地表现交接，不能执行下方主控玩法。
    local isBreakAction = skillActionId >= 8112042 and skillActionId <= 8112044
    if not self._uuid and not isBreakAction then
        return
    end
    if launcherId ~= (self._uuid or self._proxy:GetSelfNpcId()) then
        return
    end
    local npc = self._proxy.Level:GetActor(launcherId)
    if not npc or self._deathBehaviorStopped or npc.IsDead then
        return
    end
    if isBreakAction and not isAbort then
        self:YieldFcAnimationToBreak(npc)
    end
    if not npc.IsLocalControl then
        return
    end
    if skillActionId == 8112011 and not isAbort then
        self:BeginOdEnterProtection()
    end
    if not isAbort then
        self:RestoreBirthArmorFlag()
        if skillActionId == 8112015 then
            self:EnsureDefensePenaltyLocks()
        else
            self:ReleaseDefensePenaltyLocks()
        end
    end
end

---8112028实际释放成功后才生成本轮X阵，不在后跳前、等待目标或释放失败时生成。
---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
---@return nil
function XChar8112:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if launcherId ~= self._uuid then
        return
    end

    local returnToCenter = skillActionId == SKILL36_ACTION_ID and self._returnToCenterActive
    if not isAbort then
        if skillActionId == SKILL36_ACTION_ID or skillActionId == SKILL47_ACTION_ID then
            self:CaptureRecordedTargetStartPosition(skillActionId)
        end
        if IsDebug and self._newEagleActive and self._newEagleLeg == 1 and (skillActionId == 8112019 or skillActionId == 8112028 or skillActionId == 8112029) then
            Debug(format("[8112Handover] eagle action started npc=%d action=%d target=%d", self._uuid, skillActionId, targetId or 0))
        end
        if skillActionId == 8112051 and self:GetSequenceContext() then
            self:RecordOpeningAnimationPlayed()
        end
        if returnToCenter then
            self._returnToCenterStarted = true
            self:ConsumeReturnToCenter()
        else
            self:MarkSequenceActionStarted(skillActionId)
        end
        if COUNTER_WARNING_ACTIONS[skillActionId] then
            self:NotifyCounterSkillWarning(targetId)
        end
        -- 防御和47技能起手通知；三重连线仅首段首次建串联前通知，补冲和后续段不重复。
        if skillActionId == HIGH_DMG_DEFENSE_START_ACTION_ID
            or skillActionId == SKILL47_ACTION_ID
            or skillActionId == HIGH_DMG_EAGLE_LINK_START_ACTION_ID and self._newEagleActive and self._newEagleLeg == 1 and not self._newEagleLinksActive and self._newEaglePreviewAdvancedLeg == 0 then
            local proxy = self._proxy
            local npc = proxy.Level:GetActor(self._uuid)
            if npc and npc.IsLocalControl then
                proxy:ApplyMagic(self._uuid, self._uuid, HIGH_DMG_SKILL_WARNING_MAGIC_ID, 1, 0, 1)
            end
        end
        local defenseWatch = self._defenseActionWatch
        if defenseWatch and defenseWatch.ActionId == skillActionId and self:GetSequenceContext() then
            defenseWatch.CastId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId)
            defenseWatch.ExitStatus = nil
        end
        if skillActionId == self._odComboAimActionId then
            self._odComboAimActionStarted = true
        end
        if skillActionId == 8112015 then
            self:EnsureDefensePenaltyLocks()
        else
            self:ReleaseDefensePenaltyLocks()
        end
    end
    if not isAbort and (skillActionId == 8112052 or skillActionId == 8112054) then
        -- 52到54共用一轮多人弹刀，初始化前判断，后续动作及换端重播不重复挂标记。
        if not self._nonTParryActive and not self._wrestle2Active then
            self:NotifyCounterSkillWarning(targetId)
        end
        local stateGuid = skillActionId == 8112052 and 811490020 or 811490030
        if self._wrestle2TryStateGuid == stateGuid and self:GetSequenceContext() then
            self._wrestle2TryCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId)
            self._wrestle2TryEndedNormally = false
            self._wrestle2TryInterrupted = false
        end
        self:BeginNonTParry(skillActionId == 8112054)
    end

    if skillActionId == 8112018 then
        if not self._counterHitFeedbackActionStarted then
            self._counterHitFeedbackDelivered = false
        end
        self._counterHitFeedbackActionStarted = true
        if IsDebug then
            Debug(format("[8112CounterFeedback] ActionStarted boss=%s pendingPlayer=%s action=8112018", tostring(self._uuid), tostring(self._counterHitFeedbackTargetUUID or 0)))
        end
        self:TryPlayCounterHitFeedback()
    elseif self._counterHitFeedbackActionStarted or self._counterHitFeedbackTargetUUID <= 0 then
        -- 已确认弹刀但受击尚未起播时保留玩家记录，不能被中间的普通动作起播清掉。
        -- 受击已起播后进入其他动作，才清理本次反馈状态。
        if self._counterHitFeedbackActionStarted then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 0)
        end
        self._counterHitFeedbackTargetUUID = 0
        self._counterHitFeedbackActionStarted = false
        self._counterHitFeedbackDelivered = false
    end

    -- 起播回调再次确认，覆盖强制衔接以及旧动作退出后重新获取临时锁的情况。
    if skillActionId == 8112011 then
        self:BeginOdEnterProtection()
    end

    if not isAbort and not returnToCenter and SKILL_TARGET_LINKS[skillActionId] then
        -- 动作事件的目标优先；部分动作事件只给0，此时沿用释放前选中的目标。
        local linkTarget = targetId
        if not linkTarget or linkTarget <= 0 then
            linkTarget = skillActionId == 8112036 and self._skill36TargetUUID or self._proxy:GetFightTargetId(self._uuid)
        end
        self:BeginSkillTargetLink(skillActionId, linkTarget)
    end

    if skillActionId == 8112028 and self._laoYingStateTreeActive then
        -- 首波和同轮追加都会重建连线；点名、未点名子弹和X阵按轮号保留/去重。
        self:EnsureLaoYingTarget()
        self:BeginLaoYingLink()
        self:LaunchLaoYingOtherPlayerMissiles()
        self:BeginLaoYingHongZha(self._laoYingHongZhaPendingRound)
    end
    self:HandleNewEagleActionLinks(skillActionId)

    if not isAbort then
        if skillActionId == 8112029 and self._laoYingBarCastId == LAO_YING_BAR_SUPPRESSED_CAST_ID then
            -- 确认是新一遍蓄力起手，允许重新显示满进度；不依赖换端前后的CastId是否相同。
            self:SetHongZhaSyncValue("_laoYingBarCastId", -1)
        end
        self:ShowActionMechanismBar(skillActionId)
    end
end

---监听Action退出事件
---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
---@return nil
function XChar8112:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if launcherId ~= self._uuid then
        return
    end
    if skillActionId == SKILL36_ACTION_ID or skillActionId == SKILL47_ACTION_ID then
        self:StopRecordedTargetMove()
    end
    if DEFENSE_ACTION_STATES[skillActionId] and self:GetSequenceContext() then
        local watch = self._defenseActionWatch
        if watch and watch.ActionId == skillActionId and watch.CastId and watch.CastId >= 0
            and watch.CastId == self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId) then
            watch.ExitStatus = isAbort and Failed or Succeeded
        end
        if skillActionId == 8112015 then
            self:ReleaseDefensePenaltyLocks()
        end
    end
    if skillActionId == 8112052 or skillActionId == 8112054 then
        local stateGuid = skillActionId == 8112052 and 811490020 or 811490030
        -- 换端强制Abort、旧端迟到退出和重播前旧同ID动作退出都不能结束非T流程或发布返回请求。
        if not self:GetSequenceContext() or self._wrestle2TryStateGuid ~= stateGuid or self._wrestle2TryCastId < 0
            or self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId) ~= self._wrestle2TryCastId then
            return
        end
        self._wrestle2TryEndedNormally = not isAbort
        self._wrestle2TryInterrupted = isAbort
    end
    local linkConfig = SKILL_TARGET_LINKS[skillActionId]
    if linkConfig and linkConfig.CLEAR_ON_EXIT then
        self:ClearSkillTargetLink(linkConfig)
    end
    local watch = self._sequenceActionWatch
    if watch and watch.ActionId == skillActionId and watch.Context == self:GetSequenceContext()
        and watch.CastId >= 0 and self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId) == watch.CastId then
        -- 动作被清空后底层可能同时给出ActionEnded；真实Abort仍不能按正常完成提交。
        watch.EndedNormally = not isAbort
        watch.WasInterrupted = isAbort
        if not isAbort then
            self:SetSequenceInt(watch.Context, SEQUENCE_PENDING_COMPLETED, 1)
        end
    end
    -- 52→54及整条尝试链退出统一由状态树结算；退出事件不提前解除双锁。

    if skillActionId == 8112018 then
        -- 正常结束和被其他动作打断都清理普通弹刀通知，不动老鹰轮次或角力标记。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 0)
        self._counterHitFeedbackTargetUUID = 0
        self._counterHitFeedbackActionStarted = false
        self._counterHitFeedbackDelivered = false
    end

    if skillActionId == 8112011 then
        self:EndOdEnterProtection()
    end

    -- 228/229正常衔接也可能携带IsAbort；不能因此提前删除下一段仍需要的连线。
    -- 真正弹刀由EndLaoYingHongZhaRound立即清理，其他中断由实际动作检查兜底。
    if skillActionId == 8112030 then
        self:ClearLaoYingLink()
    end
end

---处理技能Action关键帧事件
---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
---@return nil
function XChar8112:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if launcher ~= self._uuid then
        return
    end
    if keyFrameId == RECORDED_TARGET_MOVE_RECORD_ID
        and (skillActionId == SKILL36_ACTION_ID and eventName == "Skill36RecordedMove"
            or skillActionId == SKILL47_ACTION_ID and eventName == "Skill47RecordedMove") then
        self:BeginRecordedTargetMove(skillActionId)
        return
    end

    if (self._laoYingStateTreeActive or self._newEagleActive) and (eventName == "LaoYing1" or eventName == "LaoYing2" or eventName == "LaoYing3") then
        return -- 状态树已接管首波和同轮追加链；追加8112028后跳过8112029，不能被旧帧事件抢放。
    end

    if eventName == "LaoYing1" then
        self._proxy:CastAction(self._uuid, 8112029)
    elseif eventName == "LaoYing2" then
        self._proxy:CastAction(self._uuid, 8112030)
    elseif eventName == "LaoYing3" then
        self._proxy:CastAction(self._uuid, 8112031)
    end

    if not self._stateTreeAiEnabled then
        return
    end

    if eventName == "HongZha" then
        self:TryStartHongZha()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---死亡后仍处理死亡叶任务、角力清理和已发放的大招保护收尾。
---@param eventType number
---@param eventArgs userdata
---@return nil
function XChar8112:HandleEvent(eventType, eventArgs)
    if self._deathBehaviorStopped and eventType ~= StateTreeTask and eventType ~= EWorldEvent.EnterLevel and eventType ~= EWorldEvent.MasterControllerChanged
        and eventType ~= Wrestle2End and eventType ~= EWorldEvent.FullChainSkillEnd then
        return
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---关卡迟到的AI开启消息不得让已死亡的BOSS重新执行基础AI。
---@param eventType number
---@param eventArgs table
---@return nil
function XChar8112:HandleLuaEvent(eventType, eventArgs)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    Base.HandleLuaEvent(self, eventType, eventArgs)
end

---@param dt number
---@return nil
function XChar8112:Update(dt)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        self:StopDeathBehaviors()
        return
    end
    if dt == 0 then
        return
    end
    if self._birthArmorCheckPending then
        self._birthArmorCheckPending = false
        local npc = self._proxy.Level:GetActor(self._uuid)
        if npc and npc.IsLocalControl then
            self:RestoreBirthArmorFlag()
        end
    end
    if self._newEagleHandoverPending then
        self:PublishNewEagleRestart()
    elseif self._pendingSkillTicket > 0 then
        local context = self:GetSequenceContext()
        if context then
            self:RestoreSkillTicket(context)
        end
    end
    local rebindImmunity = self._mechanismImmunityRebindPending
    self._mechanismImmunityRebindPending = false
    self:RefreshMechanismParalysisImmunity(rebindImmunity)

    -- 基类只更新怪物基础信息/OD等组件；isAiOpen 固定为false，
    -- 因此不会进入旧 Lua AI 的目标选择和选技流程。
    if self.isAiOpen ~= false then
        self:SetAiActive(false)
    end
    Base.Update(self, dt)
    if self._taggedHitDeadline and self._proxy:GetFightTime() >= self._taggedHitDeadline then
        local context = self:GetSequenceContext()
        if context then
            self:SetSequenceInt(context, "TaggedHitState", 0)
            self._taggedHitDeadline = nil
        end
    end
    self:RefreshDisconnectedThreat()
    self:RefreshCombatPhaseBuffs()
    self:RefreshDefensePenaltyLocks()
    self:RefreshWrestle2TryLocks()
    self:PollNonTParryEnd()
    if self._wrestle2Active then
        self:PollWrestle2NativeExit()
    end
    if self._wrestle2Active or self._wrestle2ReturnPending then
        self:SyncWrestle2StateTree()
    end
    self:UpdateSkillTargetLinks()
    self:PollNewEagleDebugRequest()
    self:UpdateNewEagleLinks()
    self:TickEagleCvTips()

    -- 表现保底不依赖AI开关：老鹰机制本来就允许AI关闭时执行。
    self:UpdateMechanismPresentation()

    -- 仅状态树OD技能组的Begin/End持有启停权；Update与任务Tick共用计时和同帧去重。
    -- 放在旧Lua AI开关判断前，避免老鹰退出后本层开关尚未恢复时漏掉列阵推进。
    self:TickODHongZha()
end

---换端清理本端动作证明和角力镜头，保留同步的角力结算和机制状态。
---@return nil
function XChar8112:CancelControl()
    self._leavingControl = true
    self._birthArmorCheckPending = false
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
    self:StopRecordedTargetMove()
    self:ResetWrestle2TryProof()
    self:ClearInterruptedSkillLinks(false)
    self:ReleaseODComboAim()
    -- 清掉本端动作证明，不修改同步序号；旧端迟到Completed不能提交下一招。
    self._sequenceActionWatch = false
    Base.CancelControl(self)
end

---@return nil
function XChar8112:Terminate()
    self:ClearRank3SelfLinks()
    if XMain.IsClient then
        self:ClearInterruptedWrestle2Camera(self._proxy:GetLocalPlayerNpcId())
    end
    if self._breakMirrorRearm then
        self._breakMirrorRearm()
    end
    self:StopRecordedTargetMove()
    self:ReleaseODComboAim()
    self:ClearNonTParry()
    self:FinishWrestle2()
    self._proxy:UnregisterEvent(Wrestle2Start)
    self._proxy:UnregisterEvent(Wrestle2StageChanged)
    self._proxy:UnregisterEvent(Wrestle2Result)
    self._proxy:UnregisterEvent(Wrestle2End)
    self._proxy:UnregisterEvent(NpcCounterSuccessBroadcast)
    self._proxy:UnregisterEvent(Wrestle2NonTParryStart)
    self._proxy:UnregisterEvent(Wrestle2NonTParryCountChanged)
    self._proxy:UnregisterEvent(Wrestle2NonTParryEnd)
    for _, config in pairs(SKILL_TARGET_LINKS) do
        self:ClearSkillTargetLink(config)
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

---仅由Boss主控修复出生霸体效果丢失；不重复添加Buff，仍由原Buff负责清理。
---@return nil
function XChar8112:RestoreBirthArmorFlag()
    if self._leavingControl then
        return
    end
    local proxy, uuid = self._proxy, self._uuid
    if not proxy:CheckNpcFlagOptimise(uuid, 27) and proxy:CheckBuffByKind(uuid, 8053001) then
        proxy:ApplyMagic(uuid, uuid, 805300100, 1, 0, 1)
    end
end

---破韧成立和破韧QTE命中共用特效；仅由Boss主控施加。
---@return nil
function XChar8112:ApplyBrokenEffectBuffs()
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
function XChar8112:RemoveDisconnectedForceThreatBuffs(playerUUID)
    local exists, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not exists then
        return
    end
    local component = npc.BuffComponent
    local buffs = component:GetBuffTable():Copy()
    local buffIds = self._offlineThreatBuffIds
    -- 本脚本已接近Lua的主块局部变量上限，嘲讽Magic在此处判定。
    local forceThreatEndType = CS.StatusSyncFight.EBuffEndType.RemoveByForceThreat
    for i = 0, buffs.Count - 1 do
        local buff = buffs[i]
        local template = buff.Template
        local caster = buff.Caster
        if template and caster and caster.UUID == playerUUID then
            local magicId = template.Magic
            -- Magic表的MockingTarget，Buff在被嘲讽的本体上。
            if magicId == 10525700 or magicId == 105283600 or magicId == 1054051800 or magicId == 805205500 then
                buffIds[#buffIds + 1] = buff.Id
            end
        end
    end
    for i = #buffIds, 1, -1 do
        local buffId = buffIds[i]
        buffIds[i] = nil
        component:TryRemoveBuff(buffId, forceThreatEndType)
    end
end

---主控换端后也会重新检查；已经被引擎移除的仇恨条目不补回。
---@return nil
function XChar8112:RefreshDisconnectedThreat()
    local proxy = self._proxy
    local now = proxy:GetFightTime()
    local offlineThreatCheckInterval = 0.25
    if now < self._offlineThreatNextCheckTime then
        return
    end
    self._offlineThreatNextCheckTime = now + offlineThreatCheckInterval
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

---防御入口使用当前韧性的绝对值；难度派生脚本只覆盖此阈值。

---@return number
function XChar8112:GetDefenseBreakGaugeThreshold()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return DEFENSE_BREAK_GAUGE_THRESHOLDS[template and template.Id] or DEFENSE_BREAK_GAUGE_THRESHOLDS[8112]
end

---首轮沿用原入口；后续常态先观察韧性严格高于阈值，再允许状态树在阈值及以下进入防御。
---激活标记保存在状态树黑板，OD期间削韧不计入新一轮，换端也不重新采样。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param newRound boolean
---@return boolean
function XChar8112:UpdateNormalDefenseThreshold(context, newRound)
    local blackboard = context.Blackboard
    local threshold = blackboard:GetInt(DEFENSE_THRESHOLD_BLACKBOARD_KEY)
    if threshold <= 0 then
        return false
    end
    if not newRound and (blackboard:GetInt(DEFENSE_THRESHOLD_ARMED_KEY) ~= 0 or blackboard:GetBool(DEFENSE_ENTERED_BLACKBOARD_KEY)) then
        return true
    end
    local gauge = self._proxy:GetNpcBreakGauge(self._uuid)
    if newRound then
        return self:SetSequenceInt(context, DEFENSE_THRESHOLD_ARMED_KEY, gauge > threshold and 1 or 0)
    end
    if gauge > threshold then
        return self:SetSequenceInt(context, DEFENSE_THRESHOLD_ARMED_KEY, 1)
    end
    return true
end

---配置 8112 自身需要跨端保存的初始仇恨状态。
---XRelinkMonsterBase 会给这些 Key 自动添加子类同步前缀 13，并按当前 NPC UUID 隔离。
---@param isGainControl boolean
---@return nil
function XChar8112:MonsterConfigMain(isGainControl)
    Base.MonsterConfigMain(self, isGainControl)

    self.monsterSubVarSyncKeyDicInitial = {
        _initialThreatTargetCount = 1,
        _laoYingStateTreeActive = 11, -- 1～10已用于初始仇恨同步；独立机制的选技权随控制权恢复。
        _defenseStateTreeActive = 12,
        _normalBrokenStateTreeActive = 13,
        _defenseMissileActive = 14,
        _defenseMissileTargetCount = 15,
        _defenseMissileNextIndex = 16,
        _defenseMissileNextTime = 17,
        -- 18～25为防御点名名单；保存X型阵的固定位置和进度，换端后不重放。
        _defenseHongZhaNextIndex = 26,
        _defenseHongZhaNextTime = 27,
        _defenseHongZhaCenterX = 28,
        _defenseHongZhaCenterY = 29,
        _defenseHongZhaCenterZ = 30,
        _defenseHongZhaForwardX = 31,
        _defenseHongZhaForwardZ = 32,
        _odHongZhaTargetCount = 33,
        _odHongZhaNextTime = 34,
        _laoYingHongZhaRound = 35,
        -- 36～49保存两条线的中心、方向和逐点进度；50区分OD/老鹰队列。
        _stateTreeHongZhaOwner = 50,
        _laoYingHongZhaPendingRound = 51, -- 状态树声明本轮编号，等8112028实际开始后才生成X阵。
        _laoYingTarget1 = 67,
        _laoYingTarget2 = 68,
        _laoYingTarget3 = 69,
        _laoYingTargetRound = 70,
        _laoYingTargetUUID = 71,
        _laoYingMissileRound = 72,
        _laoYingPreviousFightTarget = 73,
        _laoYingLinkId = 74, -- 连线原生同步；保存ID用于换端后的准确清理。
        _laoYingLinkTargetUUID = 75,
        _defenseBarCastId = 76,
        _laoYingBarCastId = 77,
        _newEagleActive = 100,
        _newEagleRosterReady = 101,
        _newEagleTarget1 = 102,
        _newEagleTarget2 = 103,
        _newEagleTarget3 = 104,
        _newEagleTargetCount = 105,
        _newEagleLeg = 106,
        _newEagleTargetUUID = 107,
        _newEaglePreviousTarget = 108,
        _newEagleLink1 = 109,
        _newEagleLink2 = 110,
        _newEagleLink3 = 111,
        _newEagleLinksActive = 112,
        _newEagleOpeningLinksFinished = 113, -- 每轮首发攻击后不再重建整队串联线；换端时保留。
        _newEagleLinkMode1 = 115, -- 按攻击序位存连线：0不显示，1开场串联，2 BOSS直连。
        _newEagleLinkMode2 = 116, -- 与连线ID一起同步，已消费的线换端后不补回。
        _newEagleLinkMode3 = 117,
        _newEagleLegTarget1 = 118, -- 三个攻击段的目标与剩余玩家名单分开，减员不重置进度。
        _newEagleLegTarget2 = 119,
        _newEagleLegTarget3 = 120,
        _newEaglePreviewAdvancedLeg = 121, -- 已在攻击开始时交接预告的段数；追加冲锋不重复交接。
        _newEagleFinishedLeg = 122,
        _newEagleDebugRoster = 123,
        _skill36TargetActive = 132,
        _skill36TargetUUID = 133,
        _skill36PreviousTarget = 134,
        _odEnterBrokenLockOwned = 135, -- 8112011临时持有的破韧锁，换端后仍能准确解除。
        _odEnterGaugeLockOwned = 136, -- 8112011临时持有的削韧锁。
        _wrestle2Active = 137,
        _wrestle2ConfigId = 138,
        _wrestle2TargetUUID = 139,
        _wrestle2OwnedLocks = 140, -- 只释放角力新增/从已结束机制接手的锁。
        _wrestle2TargetHealthOwned = 141,
        _wrestle2TargetCollisionOwned = 142,
        _wrestle2ResultSettled = 143, -- 换端落在结束表演时不重新锁玩家血量。
        _wrestle2Stage = 144,
        _wrestle2ReturnPending = 145,
        _wrestle2RequestDeadline = 146,
        _wrestle2RequestSerial = 147,
        _wrestle2RequestPauseOwned = 148,
        _odHongZhaODCount = 149,
        _odHongZhaInOverDrive = 150,
        _wrestle2RewardTime = 151, -- 0未结算，非0已扣OD或取消；保留旧同步键兼容换端快照。
        _nonTParryActive = 152,
        _nonTParrySuccessCount = 153,
        _nonTParryMissile1UUID = 155,
        _nonTParryMissile2UUID = 156,
        _nonTParryMissile3UUID = 157,
        _nonTParryFlowState = 158, -- 0未申请，1等待确认，2非T流程中，3等待结束后的流程切换。
        _defensePenaltyOwnedLocks = 159,
        _eagleCvFollowupDeadline = 160,
        _skill07LinkId = 161,
        _skill07LinkTargetUUID = 162,
        _skill07LinkEndTime = 163,
        _skill07LinkCastId = 164,
        _odComboKey = 165,
        _odComboTargetUUID = 166,
        _odComboAimTargetUUID = 167,
        _odComboAimPreviousUUID = 168,
        _odComboAimLinkId = 169,
        _odComboAimLinkUntil = 170,
        _skill47LinkId = 171,
        _skill47LinkTargetUUID = 172,
        _skill47LinkEndTime = 173,
        _skill47LinkCastId = 174,
        _openingAnimationPlayed = 178, -- 175～177保留给防御导弹。
        _newEagleODSource = 179,
        _handoverSkillTicket = 180,
        _returnToCenterPending = 181,
        _returnToCenterCooldownUntil = 182,
    }
    self.monsterSubSyncValueDic = {
        _openingAnimationPlayed = { Base.SyncValueType.bool, false },
        _newEagleODSource = { Base.SyncValueType.int, 0 },
        _handoverSkillTicket = { Base.SyncValueType.int, 0 },
        _returnToCenterPending = { Base.SyncValueType.bool, false },
        _returnToCenterCooldownUntil = { Base.SyncValueType.float, 0 },
        _defensePenaltyOwnedLocks = { Base.SyncValueType.int, 0 },
        _eagleCvFollowupDeadline = { Base.SyncValueType.float, 0 },
        _initialThreatTargetCount = { Base.SyncValueType.int, 0 },
        _laoYingStateTreeActive = { Base.SyncValueType.bool, false },
        _defenseStateTreeActive = { Base.SyncValueType.bool, false },
        _normalBrokenStateTreeActive = { Base.SyncValueType.bool, false },
        _defenseMissileActive = { Base.SyncValueType.bool, false },
        _defenseMissileTargetCount = { Base.SyncValueType.int, 0 },
        _defenseMissileNextIndex = { Base.SyncValueType.int, 1 },
        _defenseMissileNextTime = { Base.SyncValueType.float, 0 },
        _defenseHongZhaNextIndex = { Base.SyncValueType.int, 0 },
        _defenseHongZhaNextTime = { Base.SyncValueType.float, 0 },
        _defenseHongZhaCenterX = { Base.SyncValueType.float, 0 },
        _defenseHongZhaCenterY = { Base.SyncValueType.float, 0 },
        _defenseHongZhaCenterZ = { Base.SyncValueType.float, 0 },
        _defenseHongZhaForwardX = { Base.SyncValueType.float, 0 },
        _defenseHongZhaForwardZ = { Base.SyncValueType.float, 0 },
        _odHongZhaTargetCount = { Base.SyncValueType.int, 0 },
        _odHongZhaNextTime = { Base.SyncValueType.float, 0 },
        _laoYingHongZhaRound = { Base.SyncValueType.int, 0 },
        _stateTreeHongZhaOwner = { Base.SyncValueType.int, 0 },
        _laoYingHongZhaPendingRound = { Base.SyncValueType.int, 0 },
        _skill07LinkId = { Base.SyncValueType.int, 0 },
        _skill07LinkTargetUUID = { Base.SyncValueType.int, 0 },
        _skill07LinkEndTime = { Base.SyncValueType.float, 0 },
        _skill07LinkCastId = { Base.SyncValueType.int, -1 },
        _odComboKey = { Base.SyncValueType.int, 0 },
        _odComboTargetUUID = { Base.SyncValueType.int, 0 },
        _odComboAimTargetUUID = { Base.SyncValueType.int, 0 },
        _odComboAimPreviousUUID = { Base.SyncValueType.int, 0 },
        _odComboAimLinkId = { Base.SyncValueType.int, 0 },
        _odComboAimLinkUntil = { Base.SyncValueType.float, 0 },
        _skill47LinkId = { Base.SyncValueType.int, 0 },
        _skill47LinkTargetUUID = { Base.SyncValueType.int, 0 },
        _skill47LinkEndTime = { Base.SyncValueType.float, 0 },
        _skill47LinkCastId = { Base.SyncValueType.int, -1 },
        _laoYingTarget1 = { Base.SyncValueType.int, 0 },
        _laoYingTarget2 = { Base.SyncValueType.int, 0 },
        _laoYingTarget3 = { Base.SyncValueType.int, 0 },
        _laoYingTargetRound = { Base.SyncValueType.int, 0 },
        _laoYingTargetUUID = { Base.SyncValueType.int, 0 },
        _laoYingMissileRound = { Base.SyncValueType.int, 0 },
        _laoYingPreviousFightTarget = { Base.SyncValueType.int, 0 },
        _laoYingLinkId = { Base.SyncValueType.int, 0 },
        _laoYingLinkTargetUUID = { Base.SyncValueType.int, 0 },
        _defenseBarCastId = { Base.SyncValueType.int, -1 },
        _laoYingBarCastId = { Base.SyncValueType.int, -1 },
        _newEagleActive = { Base.SyncValueType.bool, false },
        _newEagleRosterReady = { Base.SyncValueType.bool, false },
        _newEagleTarget1 = { Base.SyncValueType.int, 0 },
        _newEagleTarget2 = { Base.SyncValueType.int, 0 },
        _newEagleTarget3 = { Base.SyncValueType.int, 0 },
        _newEagleTargetCount = { Base.SyncValueType.int, 0 },
        _newEagleLeg = { Base.SyncValueType.int, 0 },
        _newEagleTargetUUID = { Base.SyncValueType.int, 0 },
        _newEaglePreviousTarget = { Base.SyncValueType.int, 0 },
        _newEagleLink1 = { Base.SyncValueType.int, 0 },
        _newEagleLink2 = { Base.SyncValueType.int, 0 },
        _newEagleLink3 = { Base.SyncValueType.int, 0 },
        _newEagleLinksActive = { Base.SyncValueType.bool, false },
        _newEagleOpeningLinksFinished = { Base.SyncValueType.bool, false },
        _newEagleLinkMode1 = { Base.SyncValueType.int, 0 },
        _newEagleLinkMode2 = { Base.SyncValueType.int, 0 },
        _newEagleLinkMode3 = { Base.SyncValueType.int, 0 },
        _newEagleLegTarget1 = { Base.SyncValueType.int, 0 },
        _newEagleLegTarget2 = { Base.SyncValueType.int, 0 },
        _newEagleLegTarget3 = { Base.SyncValueType.int, 0 },
        _newEaglePreviewAdvancedLeg = { Base.SyncValueType.int, 0 },
        _newEagleFinishedLeg = { Base.SyncValueType.int, 0 },
        _newEagleDebugRoster = { Base.SyncValueType.bool, false },
        _skill36TargetActive = { Base.SyncValueType.bool, false },
        _skill36TargetUUID = { Base.SyncValueType.int, 0 },
        _skill36PreviousTarget = { Base.SyncValueType.int, 0 },
        _odEnterBrokenLockOwned = { Base.SyncValueType.bool, false },
        _odEnterGaugeLockOwned = { Base.SyncValueType.bool, false },
        _wrestle2Active = { Base.SyncValueType.bool, false },
        _wrestle2ConfigId = { Base.SyncValueType.int, 0 },
        _wrestle2TargetUUID = { Base.SyncValueType.int, 0 },
        _wrestle2OwnedLocks = { Base.SyncValueType.int, 0 },
        _wrestle2TargetHealthOwned = { Base.SyncValueType.bool, false },
        _wrestle2TargetCollisionOwned = { Base.SyncValueType.bool, false },
        _wrestle2ResultSettled = { Base.SyncValueType.bool, false },
        _wrestle2Stage = { Base.SyncValueType.int, 0 },
        _wrestle2ReturnPending = { Base.SyncValueType.bool, false },
        _wrestle2RequestDeadline = { Base.SyncValueType.float, 0 },
        _wrestle2RequestSerial = { Base.SyncValueType.int, 0 },
        _wrestle2RequestPauseOwned = { Base.SyncValueType.bool, false },
        _odHongZhaODCount = { Base.SyncValueType.int, 0 },
        _odHongZhaInOverDrive = { Base.SyncValueType.bool, false },
        _wrestle2RewardTime = { Base.SyncValueType.float, 0 },
        _nonTParryActive = { Base.SyncValueType.bool, false },
        _nonTParrySuccessCount = { Base.SyncValueType.int, 0 },
        _nonTParryMissile1UUID = { Base.SyncValueType.int, 0 },
        _nonTParryMissile2UUID = { Base.SyncValueType.int, 0 },
        _nonTParryMissile3UUID = { Base.SyncValueType.int, 0 },
        _nonTParryFlowState = { Base.SyncValueType.int, 0 },
    }

    -- 独立于老鹰连线；同步ID和绝对结束时间，换端后只走剩余时间。
    local linkFields = MONSTER_CONFIG_MAIN_LINK_FIELDS
    for index, actionId in ipairs(MONSTER_CONFIG_MAIN_VALUES_5) do
        for fieldIndex, field in ipairs(linkFields) do
            local name = SKILL_TARGET_LINKS[actionId].PREFIX .. field
            self.monsterSubVarSyncKeyDicInitial[name] = 124 + (index - 1) * 4 + fieldIndex - 1
            self.monsterSubSyncValueDic[name] = {
                field == "EndTime" and Base.SyncValueType.float or Base.SyncValueType.int,
                field == "CastId" and -1 or 0,
            }
        end
    end

    for i = 1, INITIAL_THREAT_TARGET_CAPACITY do
        local varName = "_initialThreatTargetUUID" .. i
        self.monsterSubVarSyncKeyDicInitial[varName] = 2 + i
        self.monsterSubSyncValueDic[varName] = { Base.SyncValueType.int, 0 }
    end
    for i = 1, DEFENSE_MISSILE_TARGET_CAPACITY do
        local varName = "_defenseMissileTargetUUID" .. i
        self.monsterSubVarSyncKeyDicInitial[varName] = 17 + i
        self.monsterSubSyncValueDic[varName] = { Base.SyncValueType.int, 0 }
    end
    for i, varName in ipairs(DEFENSE_LAUNCHED_MISSILE_KEYS) do
        self.monsterSubVarSyncKeyDicInitial[varName] = 174 + i
        self.monsterSubSyncValueDic[varName] = { Base.SyncValueType.int, 0 }
    end
    -- 仅Rank3巴拉德注册，直进或重连时也能接收已有自连ID。
    if self._proxy:GetCurrentLevelId() == 9035 then
        for i, name in ipairs(XChar8112.RANK3_SELF_LINK_KEYS) do
            self.monsterSubVarSyncKeyDicInitial[name] = 182 + i
            self.monsterSubSyncValueDic[name] = { Base.SyncValueType.int, 0 }
        end
    end
    local lineFields = MONSTER_CONFIG_MAIN_LINE_FIELDS
    for i = 1, STATE_TREE_HONG_ZHA_LINE_CAPACITY do
        for fieldIndex, field in ipairs(lineFields) do
            local varName = "_stateTreeHongZhaLine" .. i .. field
            local firstKey = 36 + (i - 1) * #lineFields
            self.monsterSubVarSyncKeyDicInitial[varName] = firstKey + fieldIndex - 1
            self.monsterSubSyncValueDic[varName] = {
                field == "NextIndex" and Base.SyncValueType.int or Base.SyncValueType.float,
                0,
            }
        end
    end
end

---@return nil
function XChar8112:InitEventCallBackRegister()
    if XMain.IsClient then
        self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
        self._proxy:RegisterEvent(EWorldEvent.MasterControllerChanged)
    end
    Base.InitEventCallBackRegister(self) -- 注册怪物基类通用事件

    self._proxy:RegisterEvent(NpcCastActionBefore) -- 监听Npc释放Action前事件
    self._proxy:RegisterEvent(NpcCastActionAfter) -- 监听Npc释放Action后事件
    self._proxy:RegisterEvent(NpcExitAction) -- 监听Npc退出Action事件
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillStart) -- 玩家大招开始时给施法者免眩晕。
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillEnd) -- 个人大招结束即移除。
    self._proxy:RegisterEvent(NpcOverDriveFull) -- 监听Npc的OD值蓄满事件
    self._proxy:RegisterEvent(NpcEnterOverDrive) -- 实际进入OD时添加减伤。
    self._proxy:RegisterEvent(NpcODBreakBefore) -- 监听Npc进入OD Break前事件
    self._proxy:RegisterEvent(NpcODBreakAfter) -- Break成立时移除OD减伤并维护状态。
    self._proxy:RegisterEvent(NpcBrokenAfter) -- 监听Npc破韧后事件
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage) -- 受击Tag由当前战斗主控处理。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcRemoveBuff, self._uuid)
    self._proxy:RegisterEvent(NpcGoingDie) -- 自身开始死亡时立即停止机制表现
    self._proxy:RegisterEvent(NpcDying)
    self._proxy:RegisterEvent(Wrestle2Start) -- 角力开始：BOSS保护及T位玩家保护/标记。
    self._proxy:RegisterEvent(Wrestle2StageChanged) -- 按阶段切镜头、震屏。
    self._proxy:RegisterEvent(Wrestle2Result) -- 结算时解除T位玩家锁血。
    self._proxy:RegisterEvent(Wrestle2End) -- 正常/异常结束统一清理。
    self._proxy:RegisterEvent(NpcCounterSuccessBroadcast) -- 被弹刀方确认成功后，非T位按攻击段累计。
    self._proxy:RegisterEvent(Wrestle2NonTParryStart)
    self._proxy:RegisterEvent(Wrestle2NonTParryCountChanged)
    self._proxy:RegisterEvent(Wrestle2NonTParryEnd)

    self._proxy:RegisterEventByTarget(NpcCounterSuccess, self._uuid) -- 监听自身弹反成功事件
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid) -- 监听自身伤害计算前事件
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, self._uuid) -- 防御只免最终血量伤害。
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid) -- 监听自身Action关键帧事件
    self._proxy:RegisterEventByTarget(NpcBeforeTriggerCounter, self._uuid) -- 监听自身触发弹反前事件
    self._proxy:RegisterEventByTarget(NpcAfterTriggerCounter, self._uuid) -- 监听自身触发弹反后事件
    self._proxy:RegisterEventByTarget(StateTreeTask, self._uuid) -- 接收状态树 AI 总开关任务
    self._proxy:RegisterEvent(NpcWaitRevive)

    -- 8112 的 AI 总开关只由状态树黑板“AI开关”控制，
    -- 不再注册 RelinkSetAIActivate，避免其他 Lua 事件绕过手动勾选。
end

---每个客户端只给已完成本地资源加载的当前露西亚角色挂一次镜头屏蔽。
---@return nil
function XChar8112:TryApplyOpeningCameraProtection()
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

---死亡/等待复活事件与引擎清仇恨存在先后顺序；下一帧再补仍可战斗的玩家。

---@return nil
function XChar8112:ScheduleThreatRefresh()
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

---8112 状态树 XLuaTask 的统一入口。
---AI开启/AI关闭状态进入时会分别发送 EnableAI/DisableAI，
---只控制 8112 状态树配套的仇恨与机制 Lua；基类旧 AI 始终关闭。
---老鹰捉小鸡独立运行，Lua只负责目标和机制表现，动作与命中/未命中分支全部由状态树控制。
---首波8112031结束未命中时，状态树只追加一次8112028→8112030→8112031；追加仍未命中则结束本轮。
---命中标记81120006由状态树响应并释放8112032，Lua不直接切换下砸动作。
---仅从本端正在运行的状态树读取现场；镜像、暂停和死亡不提交序号。

---@return CS.StatusSyncFight.XStateTreeContext|nil
function XChar8112:GetSequenceContext()
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    local executor = npc and npc.StateTreeComponent and npc.StateTreeComponent.Executor
    if not npc or not npc.IsLocalControl or not executor or executor.IsPaused or self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return nil
    end
    return executor.Context
end

---只同步确实播放过的入场动作；等待叶未起播不消费首次入场。
---@return nil
function XChar8112:RecordOpeningAnimationPlayed()
    if not self._openingAnimationPlayed then
        self._openingAnimationPlayed = true
        self:MonsterSubSetVarSyncValue("_openingAnimationPlayed", true)
    end
end

---首次走原入场动作；接管已起播的入场则等待剩余表现，不重新释放动作的Timeline Buff。
---@param contextId number
---@return nil
function XChar8112:PollOpeningAnimationGate(contextId)
    local context = self:GetSequenceContext()
    if not context then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    local proxy, uuid = self._proxy, self._uuid
    local actionActive = proxy:CheckNpcCurrentAction(uuid, 8112051) and not proxy:CheckNpcCurActionIsDone(uuid)
    local timelineActive = proxy:CheckBuffByKind(uuid, 81120020)
    if actionActive or timelineActive then
        self:RecordOpeningAnimationPlayed()
        proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    local found, played = self:MonsterSubTryGetVarSyncValue("_openingAnimationPlayed")
    if self._openingAnimationPlayed or found and played or context.Blackboard:GetBool("入场动画已完成")
        or proxy:GetNpcSkillActionCastId(uuid, 8112051) > 0 then
        self:RecordOpeningAnimationPlayed()
        proxy:SetStateTreeTaskContextOptimise(contextId, Failed)
        return
    end
    proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
end

---@param context CS.StatusSyncFight.XStateTreeContext
---@param key string
---@param value number
---@return boolean
function XChar8112:SetSequenceInt(context, key, value)
    return self:WriteCombatBlackboard(context, key, value, BLACKBOARD_KIND_INT)
end

function XChar8112:WriteCombatBlackboard(context, key, value, kind)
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

---按真实激活路径定位任务，不依赖编辑器States顺序与运行时展开顺序相同。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param stateGuid number
---@param taskIndex number
---@return userdata|nil
function XChar8112:GetSequenceActionRuntime(context, stateGuid, taskIndex)
    for i = context.ActivePath.Count - 1, 0, -1 do
        local stateIndex = context.ActivePath[i]
        local state = context.Tree.States[stateIndex]
        if state.Id == tostring(stateGuid) then
            -- 与底层TaskRuntimeKey一致；此处的索引规模可由Lua数值精确表达。
            local found, data = context.TaskData:TryGetValue(stateIndex * 4294967296 + taskIndex)
            return found and data.InstanceData or nil
        end
    end
    return nil
end

---只认可本端这次防御动作的结束。动作被清空而没有正常结束证明时，按意外中断清理。
function XChar8112:PollDefenseAction(contextId)
    local context = self:GetSequenceContext()
    local watch = self._defenseActionWatch
    local status = Running
    if context and watch then
        local runtime = self:GetSequenceActionRuntime(context, DEFENSE_ACTION_STATES[watch.ActionId], 1)
        local nativeStatus = runtime and runtime.CompletionStatus
        if watch.ExitStatus == Failed or runtime and runtime.ActionInterrupted then
            status = Failed
        elseif watch.ExitStatus == Succeeded then
            status = Succeeded
        elseif nativeStatus == CS.StatusSyncFight.EStateTreeRunStatus.Failed or nativeStatus == Failed then
            status = Failed
        elseif runtime and runtime.CastStarted then
            local npc = self._proxy.Level:GetActor(self._uuid)
            local action = npc and npc.SkillActionComponent.CurrentSkillAction
            if not action or action.Id ~= watch.ActionId or action.CastId ~= runtime.TrackedCastId then
                -- 让原生动作任务先补一帧退出信息；空动作不能冒充防御自然超时。
                status = runtime.ActionEnded and Failed or Running
            elseif action.AbortCache then
                status = Failed
            elseif action.IsDone then
                status = Succeeded
            end
        elseif self._proxy:GetFightTime() >= watch.StartDeadline then
            status = Failed
        end
    end
    if status ~= Running and watch.ActionId == 8112015 then
        self:ReleaseDefensePenaltyLocks()
    end
    self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
end

---只认可本轮动作正常退出，或同一次释放仍在场且原生任务已正常完成。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param stateGuid number
---@param taskIndex number
---@return number
function XChar8112:GetSequenceCompletion(context, stateGuid, taskIndex)
    local watch = self._sequenceActionWatch
    if not watch or watch.StateGuid ~= stateGuid then
        return Failed
    end
    local runtime = self:GetSequenceActionRuntime(context, stateGuid, taskIndex)
    if not runtime then
        return Running
    end
    local sameCast = watch.CastId == runtime.TrackedCastId
    if runtime.ActionInterrupted or sameCast and watch.WasInterrupted then
        return Failed
    end
    local status = runtime.CompletionStatus
    if status == CS.StatusSyncFight.EStateTreeRunStatus.Failed or status == Failed then
        return Failed
    end
    if not runtime.CastStarted then
        return Running
    end
    if status ~= CS.StatusSyncFight.EStateTreeRunStatus.Succeeded and status ~= Succeeded then
        return Running
    end
    if sameCast and watch.EndedNormally
        or self._proxy:CheckNpcCurrentAction(self._uuid, runtime.TrackedActionId) and runtime.TrackedCastId == self._proxy:GetNpcSkillActionCastId(self._uuid) then
        return Succeeded
    end
    return Failed
end

---8112叶ID的后六位、组别和序号合并为一次NPC黑板写入，防止换端读到半条记录。
---@param stateGuid number
---@param group number
---@param current number
function XChar8112:SaveSkillTicket(stateGuid, group, current)
    if (self._pendingSkillTicket or 0) > 0 or self._newEagleHandoverPending then
        return
    end
    if stateGuid ~= 0 and (current < 0 or current >= 32) then
        return -- -1/-2属于前置机制，不是正式技能的序号。
    end
    local ticket = stateGuid ~= 0 and ((stateGuid - 811000000) * 4 + group - 1) * 32 + current or 0
    if ticket ~= self._handoverSkillTicket then
        self:SetHongZhaSyncValue("_handoverSkillTicket", ticket)
    end
end

---树快照缺失/落后一帧也要重放同一个动作叶，不能按默认常态或重新掷骰选技。
---@param context CS.StatusSyncFight.XStateTreeContext
function XChar8112:RestoreSkillTicket(context)
    local ticket = self._pendingSkillTicket
    if ticket <= 0 then
        return
    end
    if self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) or self._normalBrokenStateTreeActive or self._defenseStateTreeActive or self._wrestle2Active then
        self._pendingSkillTicket = 0
        self:SaveSkillTicket(0, 0, 0)
        self:SetSequenceInt(context, SEQUENCE_REPLAY_STATE, 0)
        return
    end
    local stateGuid = 811000000 + floor(ticket / 128)
    local replay = context.Blackboard:GetInt(SEQUENCE_REPLAY_STATE)
    if replay == -stateGuid then
        return
    end
    local group = floor(ticket / 32) % 4 + 1
    local current = ticket % 32
    self:WriteCombatBlackboard(context, "AI开关", true, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "入场动画开关", false, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "入场动画已完成", true, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, NORMAL_STATE_BLACKBOARD_KEY, group == 1 or group == 4, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "1次OD开关", group == 2, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "2次OD开关", group == 3, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "空手技能组开关", group == 4, BLACKBOARD_KIND_BOOL)
    if group == 4 then
        self:WriteCombatBlackboard(context, DEFENSE_ENTERED_BLACKBOARD_KEY, true, BLACKBOARD_KIND_BOOL)
    end
    if group == 2 or group == 3 or (self._odHongZhaODCount or 0) > 0 then
        self:WriteCombatBlackboard(context, "已经进入过OD", true, BLACKBOARD_KIND_BOOL)
    end
    self:SetSequenceInt(context, SEQUENCE_KEYS[group], current)
    self:SetSequenceInt(context, SEQUENCE_PENDING_GROUP, group)
    self:SetSequenceInt(context, SEQUENCE_PENDING_STATE, stateGuid)
    self:SetSequenceInt(context, SEQUENCE_PENDING_CURRENT, current)
    self:SetSequenceInt(context, SEQUENCE_PENDING_NEXT, current + 1)
    self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 0)
    self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 0)
    self:SetSequenceInt(context, SEQUENCE_REPLAY_STATE, -stateGuid)
end

---固定赋值，重复完成回调、恢复完成节点、弹刀补交都不会再次+1。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param expectedGroup number|nil
---@param combatInterrupt boolean|nil
---@return nil
function XChar8112:CommitSequence(context, expectedGroup, combatInterrupt)
    if (self._pendingSkillTicket or 0) > 0 then
        return
    end
    local bb = context.Blackboard
    local group = bb:GetInt(SEQUENCE_PENDING_GROUP)
    if not SEQUENCE_KEYS[group] or (expectedGroup and group ~= expectedGroup) then
        return
    end
    local current = bb:GetInt(SEQUENCE_PENDING_CURRENT)
    local nextIndex = bb:GetInt(SEQUENCE_PENDING_NEXT)
    local actual = bb:GetInt(SEQUENCE_KEYS[group])
    if combatInterrupt then
        self:SaveSkillTicket(0, 0, 0)
        local interruptNext = bb:GetInt(SEQUENCE_PENDING_INTERRUPT_NEXT)
        if interruptNext >= 0 and (bb:GetInt(SEQUENCE_PENDING_STARTED) == 1 and actual == current or actual == nextIndex) then
            self:SetSequenceInt(context, SEQUENCE_KEYS[group], interruptNext)
        end
        self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 0)
        self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 0)
        return
    end
    if nextIndex ~= current + 1 or actual ~= current or bb:GetInt(SEQUENCE_PENDING_STARTED) ~= 1 or bb:GetInt(SEQUENCE_PENDING_COMPLETED) ~= 1 then
        return
    end
    if self:SetSequenceInt(context, SEQUENCE_KEYS[group], nextIndex) then
        self:SaveSkillTicket(0, 0, 0)
        self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 0)
        self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 0)
        if IsDebug then
            Debug(format("[8112Sequence] Commit group=%d current=%d next=%d state=%d", group, current, nextIndex, bb:GetInt(SEQUENCE_PENDING_STATE)))
        end
    end
end

---起播只记账，不改当前序号；恢复同一动作时保留原账目。
---@param context CS.StatusSyncFight.XStateTreeContext
---@param group number
---@param stateGuid number
---@param continuation boolean
---@param actionId number
---@param interruptNext number|nil
---@return nil
function XChar8112:BeginSequence(context, group, stateGuid, continuation, actionId, interruptNext)
    if not SEQUENCE_KEYS[group] then
        return
    end
    self:ReleaseDefensePenaltyLocks()
    local bb = context.Blackboard
    local current = bb:GetInt(SEQUENCE_KEYS[group])
    if group == 4 and actionId == 8112034 and bb:GetInt(SEQUENCE_PENDING_GROUP) == group
        and (continuation or bb:GetInt(SEQUENCE_REPLAY_STATE) == stateGuid)
        and current == bb:GetInt(SEQUENCE_PENDING_NEXT) and current == bb:GetInt(SEQUENCE_PENDING_CURRENT) + 1 then
        -- 兼容旧快照第一段已提前提交：铁山靠及其追加段是一整招，恢复原账目后重播。
        current = bb:GetInt(SEQUENCE_PENDING_CURRENT)
        self:SetSequenceInt(context, SEQUENCE_KEYS[group], current)
    end
    local same = bb:GetInt(SEQUENCE_PENDING_GROUP) == group and bb:GetInt(SEQUENCE_PENDING_STATE) == stateGuid and self._sequenceExitedState ~= stateGuid
    if not same and not continuation then
        self:SetSequenceInt(context, SEQUENCE_PENDING_GROUP, group)
        self:SetSequenceInt(context, SEQUENCE_PENDING_CURRENT, current)
        self:SetSequenceInt(context, SEQUENCE_PENDING_NEXT, current + 1)
    elseif continuation and bb:GetInt(SEQUENCE_PENDING_GROUP) ~= group then
        -- 旧快照没有本招账目时也不能卡住；只捕获当前序号，不在追加动作起播时推进。
        self:SetSequenceInt(context, SEQUENCE_PENDING_GROUP, group)
        self:SetSequenceInt(context, SEQUENCE_PENDING_CURRENT, current)
        self:SetSequenceInt(context, SEQUENCE_PENDING_NEXT, current + 1)
    end
    -- 追加铁山靠仍共用同一招；正常逐段推进与整招打断出口分别保存。
    self:SaveSkillTicket(stateGuid, group, current)
    self:SetSequenceInt(context, SEQUENCE_PENDING_INTERRUPT_NEXT, interruptNext or bb:GetInt(SEQUENCE_PENDING_NEXT))
    self:SetSequenceInt(context, SEQUENCE_PENDING_STATE, stateGuid)
    self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 0)
    self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 0)
    self:SetSequenceInt(context, SEQUENCE_REPLAY_STATE, 0)
    self._sequenceExitedState = false
    -- 极窄窗口：快照已提交但尚未退出动作叶。允许重播，但不能再提交下一招。
    self._sequenceActionWatch = { Context = context, StateGuid = stateGuid, ActionId = actionId, CastId = -1,
        AlreadyCommitted = current ~= bb:GetInt(SEQUENCE_PENDING_CURRENT), EndedNormally = false, WasInterrupted = false }
end

---由动作实际起播回调补上证明；等待目标或释放失败都不会获得可提交资格。
---@param skillActionId number
---@return nil
function XChar8112:MarkSequenceActionStarted(skillActionId)
    local watch = self._sequenceActionWatch
    local context = self:GetSequenceContext()
    if not watch or watch.Context ~= context or watch.AlreadyCommitted or watch.ActionId ~= skillActionId then
        return
    end
    -- ForceAbort重播旧的同ID动作时，旧退出可能先于本次After回调；新起播清除旧中断证明。
    watch.EndedNormally = false
    watch.WasInterrupted = false
    watch.CastId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId)
    self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 0)
    -- 只认本叶的动作；弹刀、Break及老鹰起播不能误记为上一招。
    self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 1)
end

---同一个动作状态：Enter记账、Completed核验结果；Exit只记本端退出，不推进。
---@param contextId number
---@param eventName string
---@return boolean
function XChar8112:HandleSequenceTask(contextId, eventName)
    if sub(eventName, 1, 8) ~= "Sequence" then
        return false
    end
    if self._leavingControl then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return true
    end
    local context = self:GetSequenceContext()
    local verifyState, verifyTask = match(eventName, "^SequenceVerify:(%d+):(%d+)$")
    if verifyState then
        if (self._pendingSkillTicket or 0) > 0 or self._newEagleHandoverPending then
            self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
            return true
        end
        local stateGuid, taskIndex = tonumber(verifyState), tonumber(verifyTask)
        local status = context and self:GetSequenceCompletion(context, stateGuid, taskIndex) or Running
        if context and status == Failed then
            local bb = context.Blackboard
            local group = bb:GetInt(SEQUENCE_PENDING_GROUP)
            local runtime = self:GetSequenceActionRuntime(context, stateGuid, taskIndex)
            if group >= 2 and group <= 4 and bb:GetInt(SEQUENCE_PENDING_STATE) == stateGuid
                and runtime and runtime.CastStarted then
                -- 真实出招后的中断跳到整招出口；未起播和换端恢复不消费序号。
                self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 1)
                self:CommitSequence(context, group, true)
            end
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
        return true
    end
    local restoreState, restoreGroup, restoreIndex = match(eventName, "^SequenceRestoreReady:(%d+):(%d+):(%-?%d+)$")
    restoreState = restoreState or match(eventName, "^SequenceRestoreWait:(%d+)$") or match(eventName, "^SequenceRestoreReady:(%d+)$")
    if restoreState or eventName == "SequenceRestoreWait" or eventName == "SequenceRestoreReady" then
        local ready = sub(eventName, 1, 20) == "SequenceRestoreReady"
        if ready and self._newEagleHandoverPending then
            self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
            return true
        end
        if ready and context and restoreGroup then
            -- 有动作叶快照时，以实际命中的等待叶为准；NPC同步记录是缺快照时的后备，不覆盖更新的路径。
            local stateGuid, group, index = tonumber(restoreState), tonumber(restoreGroup), tonumber(restoreIndex)
            if index < 0 then
                local ticket = self._pendingSkillTicket or 0
                if ticket > 0 and 811000000 + floor(ticket / 128) == stateGuid then
                    index = ticket % 32
                else
                    index = context.Blackboard:GetInt(SEQUENCE_KEYS[group])
                end
            end
            self._pendingSkillTicket = ((stateGuid - 811000000) * 4 + group - 1) * 32 + index
        end
        if ready and context and (self._pendingSkillTicket or 0) > 0 then
            local wanted = 811000000 + floor(self._pendingSkillTicket / 128)
            self:RestoreSkillTicket(context)
            if wanted ~= tonumber(restoreState) or self._pendingSkillTicket == 0 then
                self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
                return true
            end
            self._pendingSkillTicket = 0
            if IsDebug then
                Debug(format("[8112Handover] replay npc=%d leaf=%d group=%d index=%d", self._uuid, wanted, context.Blackboard:GetInt(SEQUENCE_PENDING_GROUP), context.Blackboard:GetInt(SEQUENCE_PENDING_CURRENT)))
            end
        end
        if ready and context and restoreState then
            -- 只供返回原随机分支时绕过重新掷骰，原技能起播记账后立即清除。
            local stateGuid = tonumber(restoreState)
            local bb = context.Blackboard
            local key = SEQUENCE_KEYS[bb:GetInt(SEQUENCE_PENDING_GROUP)]
            local current = bb:GetInt(SEQUENCE_PENDING_CURRENT)
            local nextIndex = bb:GetInt(SEQUENCE_PENDING_NEXT)
            if key and bb:GetInt(SEQUENCE_PENDING_STATE) == stateGuid and bb:GetInt(key) == nextIndex and nextIndex == current + 1 then
                -- 快照仍在原动作叶，以该叶的原序号重播；兼容过去已提前提交的快照。
                self:SetSequenceInt(context, key, current)
            end
            self:SetSequenceInt(context, SEQUENCE_REPLAY_STATE, stateGuid)
            if self._openingAnimationPlayed then
                self:WriteCombatBlackboard(context, "入场动画已完成", true, BLACKBOARD_KIND_BOOL)
            end
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, ready and context and Succeeded or Running)
        return true
    end
    if context then
        local pursuitGroup, pursuitState = match(eventName, "^SequencePursuitBegin:(%d+):(%d+)$")
        local pursuitCompletedState = match(eventName, "^SequencePursuitComplete:(%d+)$")
        local group, stateGuid, actionId, interruptNext = match(eventName, "^SequenceBegin:(%d+):(%d+):(%d+):?(%d*)$")
        local continueGroup, continueState, continueAction = match(eventName, "^SequenceContinue:(%d+):(%d+):(%d+)$")
        local completedState, taskIndex = match(eventName, "^SequenceComplete:(%d+):(%d+)$")
        local exitState, exitTaskIndex = match(eventName, "^SequenceExit:(%d+):(%d+)$")
        local commitGroup = match(eventName, "^SequenceCommit:(%d+)$")
        if pursuitGroup then
            self:SetSequenceInt(context, PURSUIT_BACKSTEP_READY, 0)
            if pursuitGroup == "1" then
                self:BeginSequence(context, 1, tonumber(pursuitState), false, 8112019)
            else
                self:SaveSkillTicket(tonumber(pursuitState), 1, context.Blackboard:GetInt(SEQUENCE_KEYS[1]))
                self:SetSequenceInt(context, SEQUENCE_REPLAY_STATE, 0)
            end
        elseif eventName == "SequenceRangedFollowup" then
            self:SaveSkillTicket(811790087, 1, context.Blackboard:GetInt(SEQUENCE_KEYS[1]))
        elseif eventName == "SequenceRangedFinished" then
            self:SaveSkillTicket(0, 0, 0)
        elseif pursuitCompletedState then
            local runtime = self:GetSequenceActionRuntime(context, tonumber(pursuitCompletedState), 1)
            local watch = self._sequenceActionWatch
            if runtime and runtime.CastStarted and runtime.ActionEnded and not runtime.ActionInterrupted and not (watch and watch.WasInterrupted) then
                -- 后跳只开放下一段，技能序号等到8112007真正结束才提交。
                self:SetSequenceInt(context, PURSUIT_BACKSTEP_READY, 1)
            end
        elseif group then
            self:BeginSequence(context, tonumber(group), tonumber(stateGuid), false, tonumber(actionId), interruptNext ~= "" and tonumber(interruptNext) or nil)
        elseif continueGroup then
            self:BeginSequence(context, tonumber(continueGroup), tonumber(continueState), true, tonumber(continueAction))
        elseif completedState then
            local watch = self._sequenceActionWatch
            local stateGuid = tonumber(completedState)
            if watch and not watch.AlreadyCommitted and context.Blackboard:GetInt(SEQUENCE_PENDING_STATE) == stateGuid
                and self:GetSequenceCompletion(context, stateGuid, tonumber(taskIndex)) == Succeeded then
                self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 1)
                self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 1)
                self:CommitSequence(context)
            end
        elseif exitState then
            -- 辅助任务排在动作任务之前，Exit时动作实例尚未被清空。
            -- 即时弹刀或重试起播未及时送达After通知时，补齐证明，但这里绝不推进。
            local runtime = self:GetSequenceActionRuntime(context, exitState, tonumber(exitTaskIndex))
            local bb = context.Blackboard
            local pendingGroup = bb:GetInt(SEQUENCE_PENDING_GROUP)
            if runtime and runtime.CastStarted and SEQUENCE_KEYS[pendingGroup] and bb:GetInt(SEQUENCE_PENDING_STATE) == tonumber(exitState) and bb:GetInt(SEQUENCE_KEYS[pendingGroup]) == bb:GetInt(SEQUENCE_PENDING_CURRENT) then
                self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 1)
                local watch = self._sequenceActionWatch
                if runtime.ActionEnded and not runtime.ActionInterrupted and watch and not watch.WasInterrupted then
                    self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 1)
                end
            end
            self._sequenceExitedState = tonumber(exitState)
            self._sequenceActionWatch = false
        elseif commitGroup then
            local bb = context.Blackboard
            local pendingState = bb:GetInt(SEQUENCE_PENDING_STATE)
            local tackleState = pendingState == 811285090 or pendingState == 811295000 or pendingState == 811295018
            if tonumber(commitGroup) == 4 and tackleState and bb:GetInt(SEQUENCE_PENDING_STARTED) == 1 and bb:GetInt(SEQUENCE_PENDING_COMPLETED) == 0
                and bb:GetInt(SEQUENCE_KEYS[4]) == bb:GetInt(SEQUENCE_PENDING_CURRENT) then
                -- 真正起播后的普通打断仍结算整招；换端/等待起播的出口由树门槛挡住。
                self:CommitSequence(context, 4, true)
            else
                self:CommitSequence(context, tonumber(commitGroup))
            end
        elseif eventName == "SequenceInterrupt" or eventName == "SequenceCounterInterrupt" then
            self:ReleaseDefensePenaltyLocks()
            -- 完成回调可能已提交一段；按整招出口固定赋值，重复反应入口不会再次推进。
            self:CommitSequence(context, nil, true)
            self:SetSequenceInt(context, SEQUENCE_PENDING_GROUP, 0)
            self:SetSequenceInt(context, SEQUENCE_REPLAY_STATE, 0)
            local defenseStage = context.Blackboard:GetInt(DEFENSE_TERMINAL_STAGE_KEY)
            if context.Blackboard:GetBool(DEFENSE_ACTIVE_KEY) or defenseStage == DEFENSE_PENALTY_STAGE then
                -- 此处是普通战斗接管，不是防御专属破韧8112027；不能在恢复后重开旧防御。
                self:WriteCombatBlackboard(context, DEFENSE_ACTIVE_KEY, false, BLACKBOARD_KIND_BOOL)
                self:SetSequenceInt(context, DEFENSE_TERMINAL_STAGE_KEY, 0)
            end
            self._sequenceActionWatch = false
        elseif eventName == "SequenceDiscard" then
            self:SaveSkillTicket(0, 0, 0)
            self:SetSequenceInt(context, SEQUENCE_PENDING_GROUP, 0)
            self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 0)
            self:SetSequenceInt(context, SEQUENCE_PENDING_COMPLETED, 0)
            self:SetSequenceInt(context, SEQUENCE_REPLAY_STATE, 0)
            self._sequenceActionWatch = false
        end
    end
    -- 辅助任务始终Running才会保留Completed回调；三个完成节点负责路由，返回Succeeded。
    local status = match(eventName, "^SequenceCommit:") and Succeeded or Running
    self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
    return true
end

---8112028开始连线，8112030退出或本轮被打断时清理；只移除本机制持有的连线。
-- 新版老鹰与旧版使用独立运行数据；只复用玩家枚举和现有Buff/动作定义。
---@return nil
function XChar8112:InitNewEagleDebug()
    local defaults = INIT_NEW_EAGLE_DEBUG_DEFAULTS
    for key, value in pairs(defaults) do
        self._proxy:RegisterBBSync(Npc, self._uuid, key)
        local exists = self._proxy:TryGetBBInt(Npc, self._uuid, key)
        if not exists then
            self._proxy:SetBBInt(Npc, self._uuid, key, value)
        end
    end
end

---@param key number
---@return number
function XChar8112:GetNewEagleDebugInt(key)
    local exists, value = self._proxy:TryGetBBInt(Npc, self._uuid, key)
    return exists and value or 0
end

---@return nil
function XChar8112:PollNewEagleDebugRequest()
    if self:GetNewEagleDebugInt(NEW_EAGLE_DEBUG_REQUEST) == 0 then
        return
    end
    self._proxy:SetBBInt(Npc, self._uuid, NEW_EAGLE_DEBUG_REQUEST, 0)
    if not self._newEagleActive and not self._laoYingStateTreeActive and not self._proxy:IsNpcDead(self._uuid) then
        -- 仍由原Buff入口进入状态树，不在窗口/Lua里强行选动作。
        self._proxy:ApplyMagic(self._uuid, self._uuid, LAO_YING_STATE_TREE_BUFF_ID, 1, 0, 0)
    end
end

---@param useLiveRoster boolean|nil 换端重开时按实际在场玩家选人，不沿用调试固定名单。
---@return boolean
function XChar8112:BuildNewEagleRoster(useLiveRoster)
    if self._newEagleRosterReady then
        return true
    end
    local players = self:GetAliveRandomTargetPlayers()
    local debugRoster = not useLiveRoster and self:GetNewEagleDebugInt(NEW_EAGLE_DEBUG_ENABLED) ~= 0
    if debugRoster then
        local first = self:GetNewEagleDebugInt(NEW_EAGLE_DEBUG_PLAYER1)
        if first == 0 then
            first = players[1] or 0
        end
        local second = self:GetNewEagleDebugInt(NEW_EAGLE_DEBUG_PLAYER2)
        local third = self:GetNewEagleDebugInt(NEW_EAGLE_DEBUG_PLAYER3)
        if second == 0 and third ~= 0 then
            return false
        end
        players = _eagleDebugPlayers
        for key in pairs(players) do
            players[key] = nil
        end
        players[1] = first
        if second ~= 0 then
            players[#players + 1] = second
        end
        if third ~= 0 then
            players[#players + 1] = third
        end
    end

    local seen = _eagleBuildSeen
    for key in pairs(seen) do
        seen[key] = nil
    end
    for _, uuid in ipairs(players) do
        if type(uuid) ~= "number" or uuid <= 0 or uuid == self._uuid or seen[uuid] or not self._proxy:CheckActorExist(uuid) then
            return false -- 调试UUID无效时等待修正，不悄悄改为其他人数/目标。
        end
        seen[uuid] = true
    end
    -- 机制开局按当前存活人数建立首轮名单；调试名单也排除死亡/掉线目标。
    -- 名单发布后固定每段目标与1/2/1技能类型，死亡只能跳过，不能用其他玩家补位。
    local alivePlayers = _eagleBuildAlivePlayers
    for key in pairs(alivePlayers) do
        alivePlayers[key] = nil
    end
    for _, uuid in ipairs(players) do
        if self:IsAliveRandomTarget(uuid) then
            alivePlayers[#alivePlayers + 1] = uuid
        end
    end
    players = alivePlayers
    if #players == 0 then
        return false
    end
    -- 只保留第一轮1/2/1；开局洗牌一次，切段和追加冲锋不重新点名。
    for i = #players, 2, -1 do
        local j = self._proxy:Random(1, i)
        players[i], players[j] = players[j], players[i]
    end
    local count = min(3, #players)
    for i = 1, 3 do
        self:SetHongZhaSyncValue(NEW_EAGLE_TARGET_KEYS[i] or "_newEagleTarget" .. i, i <= count and players[i] or 0)
        self:SetHongZhaSyncValue(NEW_EAGLE_LEG_TARGET_KEYS[i] or "_newEagleLegTarget" .. i, players[(i - 1) % count + 1])
    end
    self:SetHongZhaSyncValue("_newEagleDebugRoster", debugRoster)
    self:SetHongZhaSyncValue("_newEagleTargetCount", count)
    self:SetHongZhaSyncValue("_newEagleRosterReady", true) -- 名单写完后才发布完成标记。
    return true
end

---死亡、销毁或掉线时只移除对应攻击槽，不重排或补齐三个攻击段。
---已开始的动作保持原目标，下一段准备时才选择目标；复活也不补回本轮已跳过的槽位。
---@param force boolean
---@param dyingNpcUUID number|nil 死亡阶段事件的目标，覆盖事件派发时IsNpcDead尚未更新的情况。
---@return nil
function XChar8112:RefreshNewEagleRoster(force, dyingNpcUUID)
    if not self._newEagleActive or not self._newEagleRosterReady then
        return
    end
    local now = self._proxy:GetFightTime()
    if not force and self._newEagleRosterCheckTime == now then
        return
    end
    self._newEagleRosterCheckTime = now
    local present = _eaglePresent
    for key in pairs(present) do
        present[key] = nil
    end
    for _, uuid in pairs(self._proxy:GetPlayerNpcList(true)) do
        present[uuid] = true
    end
    local count = self._newEagleTargetCount or 0
    local survivors = _eagleSurvivors
    for key in pairs(survivors) do
        survivors[key] = nil
    end
    for i = 1, count do
        local uuid = self[NEW_EAGLE_TARGET_KEYS[i] or "_newEagleTarget" .. i]
        -- 调试窗口允许普通NPC充当玩家；它们没有玩家控制器，以实体存在为准。
        local inLevel = present[uuid] or (self._newEagleDebugRoster and self._proxy:CheckActorExist(uuid) and not self._proxy:IsPlayerNpc(uuid))
        if uuid ~= dyingNpcUUID and inLevel and self:IsAliveRandomTarget(uuid) then
            survivors[#survivors + 1] = uuid
        end
    end
    if #survivors == count then
        return
    end

    local oldFrom, oldTo = _eagleOldFrom, _eagleOldTo
    for i = 1, 3 do
        oldFrom[i], oldTo[i] = self:GetNewEagleLinkEndpoints(i)
    end
    for i = 1, 3 do
        local key = NEW_EAGLE_LEG_TARGET_KEYS[i]
        local uuid = self[key] or 0
        local inLevel = present[uuid] or (self._newEagleDebugRoster and self._proxy:CheckActorExist(uuid) and not self._proxy:IsPlayerNpc(uuid))
        if uuid > 0 and (uuid == dyingNpcUUID or not inLevel or not self:IsAliveRandomTarget(uuid)) then
            self:SetHongZhaSyncValue(key, 0)
            if self._newEagleTargetUUID == uuid then
                self:SetHongZhaSyncValue("_newEagleTargetUUID", 0)
                local context = self:GetSequenceContext()
                if context then
                    self:SetSequenceInt(context, "NewEagleActionTarget", 0)
                end
                if self._proxy:GetFightTargetId(self._uuid) == uuid then
                    self._proxy:RemoveFightTarget(self._uuid)
                end
            end
        end
    end
    for i = 1, 3 do
        self:SetHongZhaSyncValue(NEW_EAGLE_TARGET_KEYS[i] or "_newEagleTarget" .. i, survivors[i] or 0)
    end
    self:SetHongZhaSyncValue("_newEagleTargetCount", #survivors)
    local leg = self._newEagleLeg or 0
    local nextLeg = 0
    if leg > 0 and (self._newEaglePreviewAdvancedLeg or 0) >= leg then
        for i = leg + 1, 3 do
            if (self[NEW_EAGLE_LEG_TARGET_KEYS[i]] or 0) > 0 then
                nextLeg = i
                break
            end
        end
    end
    for i = 1, 3 do
        local mode = self[NEW_EAGLE_LINK_MODE_KEYS[i]] or 0
        local from, to = self:GetNewEagleLinkEndpoints(i)
        if (self[NEW_EAGLE_LEG_TARGET_KEYS[i]] or 0) == 0 or i <= (self._newEaglePreviewAdvancedLeg or 0) then
            mode = 0
        elseif i == nextLeg then
            mode = 2 -- 下一名原定目标死亡时，预告直连顺延到下一存活槽位，技能类型不变。
        end
        if mode ~= (self[NEW_EAGLE_LINK_MODE_KEYS[i]] or 0) or from ~= oldFrom[i] or to ~= oldTo[i] then
            self:ClearNewEagleLink(i)
            self:SetHongZhaSyncValue(NEW_EAGLE_LINK_MODE_KEYS[i], mode)
        end
    end
    local anyActive = false
    for i = 1, 3 do
        if (self[NEW_EAGLE_LINK_MODE_KEYS[i] or "_newEagleLinkMode" .. i] or 0) > 0 then
            anyActive = true
        end
    end
    self:SetHongZhaSyncValue("_newEagleLinksActive", anyActive)
    self._newEagleLinkNextCheck = 0
end

---@param index number
---@return number, number
function XChar8112:GetNewEagleLinkEndpoints(index)
    local mode = self[NEW_EAGLE_LINK_MODE_KEYS[index] or "_newEagleLinkMode" .. index] or 0
    if mode == 0 then
        return 0, 0
    end
    local target = self[NEW_EAGLE_LEG_TARGET_KEYS[index]] or 0
    if target <= 0 then
        return 0, 0
    end
    local from = self._uuid
    if mode == 1 then
        -- 开场串联跨过死亡槽位，不再把线连到尸体；仍使用目标原序位对应的线型。
        for i = index - 1, 1, -1 do
            local previous = self[NEW_EAGLE_LEG_TARGET_KEYS[i]] or 0
            if previous > 0 then
                from = previous
                break
            end
        end
    end
    return from, target
end

---准备老鹰首轮的指定攻击段，不再切换到第二轮。
---@param leg number
---@return number 状态树任务运行状态。
function XChar8112:PrepareNewEagleLeg(leg)
    if not self._newEagleActive then
        return Running
    end
    self:RefreshNewEagleRoster(true)
    -- 整队退出且没有可用新名单时，继续走状态树现有失败收尾。
    local rosterEmpty = self._newEagleRosterReady and (self._newEagleTargetCount or 0) == 0
    if not self:BuildNewEagleRoster() then
        if rosterEmpty then
            self:SetHongZhaSyncValue("_newEagleRosterReady", true)
            return Failed
        end
        return Running
    end
    local legChanged = self._newEagleLeg ~= leg
    if legChanged then
        -- 当前段的直连已在上一段攻击开始时生成，切段不再删掉重建。
        for i = 1, leg - 1 do
            self:ClearNewEagleLink(i)
        end
        self:SetHongZhaSyncValue("_newEagleLeg", leg)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 81120006, 0)
    end
    local uuid = self[NEW_EAGLE_LEG_TARGET_KEYS[leg] or "_newEagleLegTarget" .. leg] or 0
    if not self:IsAliveRandomTarget(uuid) then
        self:SetHongZhaSyncValue("_newEagleTargetUUID", 0)
        self._proxy:RemoveFightTarget(self._uuid)
        return Failed -- 死亡槽位走本段收尾后继续检查下一段，不重排、不攻击尸体。
    end
    self:SetHongZhaSyncValue("_newEagleTargetUUID", uuid)
    if self._proxy:GetFightTargetId(self._uuid) ~= uuid then
        self._proxy:SetFightTarget(self._uuid, uuid)
    end
    if legChanged and leg > 1 and (self[NEW_EAGLE_LINK_MODE_KEYS[leg] or "_newEagleLinkMode" .. leg] or 0) ~= 2 then
        self:ClearNewEagleLink(leg)
        self:SetHongZhaSyncValue(NEW_EAGLE_LINK_MODE_KEYS[leg] or "_newEagleLinkMode" .. leg, 2)
        self:SetHongZhaSyncValue("_newEagleLinksActive", true)
        self._newEagleLinkNextCheck = 0
        self:UpdateNewEagleLinks()
    end
    return Succeeded
end

---模式1为可弹刀冲锋；模式2为不可弹刀攻击。参数为随机序位，不是玩家UUID。
---@param leg number
---@return number 首轮固定使用1/2/1模式。
function XChar8112:GetNewEagleAttackMode(leg)
    return leg == 2 and 2 or 1
end

---前关四条围墙坐标线可能残留坐标模式。切关出场时用同骨骼自连占住，立即移除会让正式连线再次取到它们。
---@return nil
function XChar8112:ReserveRank3SelfLinks()
    local proxy = self._proxy
    if proxy:GetCurrentLevelId() ~= 9035 or proxy:GetLevelEnterType() ~= 2 then
        return
    end
    local uuid = self._uuid
    local keys = XChar8112.RANK3_SELF_LINK_KEYS
    for i = 1, #keys do
        local key = keys[i]
        local id = self[key] or 0
        if id <= 0 or not proxy:CheckLink(id) then
            self:SetHongZhaSyncValue(key, proxy:AddLink(uuid, uuid, uuid, "HitCase", "HitCase", "FxRelinkLianxianDianming03", true))
        end
    end
end

---自连独立于技能连线，换端交给新主控，只在死亡或退场时释放。
---@return nil
function XChar8112:ClearRank3SelfLinks()
    if self._leavingControl then
        return
    end
    local keys = XChar8112.RANK3_SELF_LINK_KEYS
    for i = 1, #keys do
        local key = keys[i]
        local id = self[key] or 0
        if id > 0 then
            self._proxy:RemoveLink(self._uuid, id)
            self:SetHongZhaSyncValue(key, 0)
        end
    end
end

---只删除指定攻击序位的连线，保留尚未轮到的开场串联线。
---@param index number
---@return nil
function XChar8112:ClearNewEagleLink(index)
    if not index or index < 1 or index > 3 then
        return
    end
    self:SetHongZhaSyncValue(NEW_EAGLE_LINK_MODE_KEYS[index] or "_newEagleLinkMode" .. index, 0)
    local key = (NEW_EAGLE_LINK_KEYS[index] or "_newEagleLink" .. index)
    local id = self[key] or 0
    if id > 0 then
        self._proxy:RemoveLink(self._uuid, id)
    end
    self:SetHongZhaSyncValue(key, 0)
    local anyActive = false
    for i = 1, 3 do
        if (self[NEW_EAGLE_LINK_MODE_KEYS[i] or "_newEagleLinkMode" .. i] or 0) > 0 then
            anyActive = true
        end
    end
    self:SetHongZhaSyncValue("_newEagleLinksActive", anyActive)
end

---@return nil
function XChar8112:ClearNewEagleLinks()
    -- 换轮/退出整组机制才清空全部；普通出招和切段只能清对应序位。
    for i = 1, 3 do
        self:ClearNewEagleLink(i)
    end
end

---@return nil
function XChar8112:UpdateNewEagleLinks()
    if not self._newEagleActive then
        return
    end
    if self._proxy:IsNpcDead(self._uuid) then
        self:EndNewEagle()
        return
    end
    -- 即使当前没有任何连线，也必须持续检测退出，不能被表现开关挡住。
    self:RefreshNewEagleRoster()
    if not self._newEagleLinksActive then
        return
    end
    local now = self._proxy:GetFightTime()
    if now < (self._newEagleLinkNextCheck or 0) then
        return
    end
    self._newEagleLinkNextCheck = now + 0.2
    local count = self._newEagleTargetCount or 0
    if count <= 0 then
        return
    end
    for i = 1, 3 do
        local linkMode = self[NEW_EAGLE_LINK_MODE_KEYS[i] or "_newEagleLinkMode" .. i] or 0
        if linkMode > 0 then
            local mode = self:GetNewEagleAttackMode(i)
            local linkEffect = mode == 2 and "FxRelinkLianxianDianming02" or "FxRelinkLianxianDianming03"
            local from, to = self:GetNewEagleLinkEndpoints(i)
            local key = (NEW_EAGLE_LINK_KEYS[i] or "_newEagleLink" .. i)
            local id = self[key] or 0
            if from > 0 and to > 0 and self._proxy:CheckActorExist(from) and self._proxy:CheckActorExist(to) then
                if id <= 0 or not self._proxy:CheckLink(id) then
                    if id > 0 then
                        self._proxy:RemoveLink(self._uuid, id)
                    end
                    id = self._proxy:AddLink(self._uuid, from, to, "HitCase", "HitCase", linkEffect, true)
                    self:SetHongZhaSyncValue(key, id or 0)
                end
            elseif id > 0 then
                self._proxy:RemoveLink(self._uuid, id)
                self:SetHongZhaSyncValue(key, 0)
            end
        end
    end
end

---当前段开打时立即预告下一段；按段去重，追加冲锋/下砸/弹刀收尾不重复切线。

---@return nil
function XChar8112:AdvanceNewEaglePreview()
    local leg = self._newEagleLeg or 0
    if leg < 1 or leg > 3 or (self._newEaglePreviewAdvancedLeg or 0) >= leg then
        return
    end
    self:SetHongZhaSyncValue("_newEaglePreviewAdvancedLeg", leg)
    if leg == 1 then
        self:SetHongZhaSyncValue("_newEagleOpeningLinksFinished", true)
    end
    self:ClearNewEagleLink(leg)
    for i = leg + 1, 3 do
        if (self[NEW_EAGLE_LEG_TARGET_KEYS[i]] or 0) > 0 then
            self:ClearNewEagleLink(i)
            self:SetHongZhaSyncValue(NEW_EAGLE_LINK_MODE_KEYS[i], 2)
            self:SetHongZhaSyncValue("_newEagleLinksActive", true)
            break
        end
    end
    self._newEagleLinkNextCheck = 0
    self:UpdateNewEagleLinks()
end

---新老鹰连线只随实际动作开始切换，不改变状态树的技能顺序/等待时间。
---@param skillActionId number
---@return nil
function XChar8112:HandleNewEagleActionLinks(skillActionId)
    if not self._newEagleActive then
        return
    end
    self:RefreshNewEagleRoster(true)
    local leg = self._newEagleLeg
    local mode = self:GetNewEagleAttackMode(leg)
    if skillActionId == 8112030 or skillActionId == 8112032 or skillActionId == 8112018 or (mode == 2 and skillActionId == 8112024) then
        self:AdvanceNewEaglePreview()
    elseif ((mode == 1 and skillActionId == 8112028) or (mode == 2 and skillActionId == 8112022)) and (self._newEaglePreviewAdvancedLeg or 0) < leg then
        -- 首段生成整队串联；之后沿用提前预告的直连，不再等切段才换线。
        if leg == 1 and not self._newEagleLinksActive then
            for i = 1, 3 do
                local target = self[NEW_EAGLE_LEG_TARGET_KEYS[i]] or 0
                local repeated = false
                for j = 1, i - 1 do
                    if (self[NEW_EAGLE_LEG_TARGET_KEYS[j]] or 0) == target then
                        repeated = true
                        break
                    end
                end
                if target > 0 and not repeated then
                    self:SetHongZhaSyncValue(NEW_EAGLE_LINK_MODE_KEYS[i], 1)
                end
            end
            self:SetHongZhaSyncValue("_newEagleLinksActive", true)
            self._newEagleLinkNextCheck = 0
        elseif leg > 1 and (self[NEW_EAGLE_LINK_MODE_KEYS[leg] or "_newEagleLinkMode" .. leg] or 0) == 0 then
            self:SetHongZhaSyncValue(NEW_EAGLE_LINK_MODE_KEYS[leg] or "_newEagleLinkMode" .. leg, 2)
            self:SetHongZhaSyncValue("_newEagleLinksActive", true)
            self._newEagleLinkNextCheck = 0
        end
        self:UpdateNewEagleLinks()
    end
end

---@return nil
function XChar8112:BeginEagleCvTips()
    if (self._eagleCvFollowupDeadline or 0) ~= 0 then
        return
    end
    self:SetHongZhaSyncValue("_eagleCvFollowupDeadline", self._proxy:GetFightTime() + 6)
    self:PlayActionCv(10) -- 老鹰捉小鸡第1句CV。
end

---绝对时间随换端恢复；-1表示本轮续句已播，防止重入回调重复播放。
function XChar8112:TickEagleCvTips()
    local deadline = self._eagleCvFollowupDeadline or 0
    if deadline > 0 and (self._newEagleActive or self._laoYingStateTreeActive) and self._proxy:GetFightTime() >= deadline then
        self:SetHongZhaSyncValue("_eagleCvFollowupDeadline", -1)
        self:PlayActionCv(11) -- 老鹰捉小鸡第2句CV。
    end
end

---怪物主控向技能目标玩家挂通用弹刀预警标记，由关卡音频播放器选取角色语音。
---@param targetId number
---@return nil
function XChar8112:NotifyCounterSkillWarning(targetId)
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

---由90011的各端Present播放，不再附加旧语音Buff。
---@param actionId number
function XChar8112:PlayActionCv(actionId)
    -- 槽位协议须与对应关卡 Present 一致：8 槽、每槽 5 个整数。
    local proxy, channel = self._proxy, 8112800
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

---新开或换端重开一轮时统一清理旧名单、攻击段与连线。
---@return nil
function XChar8112:ResetNewEagleRoster()
    self:ClearNewEagleLinks()
    self:SetHongZhaSyncValue("_newEagleRosterReady", false)
    self:SetHongZhaSyncValue("_newEagleDebugRoster", false)
    self:SetHongZhaSyncValue("_newEagleTargetCount", 0)
    self:SetHongZhaSyncValue("_newEagleTargetUUID", 0)
    self:SetHongZhaSyncValue("_newEagleLeg", 0)
    self:SetHongZhaSyncValue("_newEagleLinksActive", false)
    self:SetHongZhaSyncValue("_newEagleOpeningLinksFinished", false)
    self:SetHongZhaSyncValue("_newEaglePreviewAdvancedLeg", 0)
    self:SetHongZhaSyncValue("_newEagleFinishedLeg", 0)
    for i = 1, 3 do
        self:SetHongZhaSyncValue(NEW_EAGLE_TARGET_KEYS[i] or "_newEagleTarget" .. i, 0)
        self:SetHongZhaSyncValue(NEW_EAGLE_LEG_TARGET_KEYS[i] or "_newEagleLegTarget" .. i, 0)
    end
    self._newEagleLinkNextCheck = 0
    self._newEagleRosterCheckTime = false
end

---@param isRestart boolean|nil 接管等待叶的首次Tick，已避开引擎强制打断的阶段。
---@return nil
function XChar8112:BeginNewEagle(isRestart)
    local context = self:GetSequenceContext()
    if context and not isRestart and self:IsInNewEagleRestartLeaf(context) then
        -- 恢复会先进入父状态，接管初始化留给等待叶的Tick，不在快照还原途中打断旧动作。
        return
    end
    if context and context.Blackboard:GetInt("老鹰捉小鸡OD来源") == 2 and self._newEagleODSource ~= 2 then
        self:SetHongZhaSyncValue("_newEagleODSource", 2)
    end
    self:SaveSkillTicket(0, 0, 0)
    if self._newEagleActive then
        return
    end
    self:SetHongZhaSyncValue("_laoYingBarCastId", -1)
    self:EndODHongZha()
    self:SetHongZhaSyncValue("_newEaglePreviousTarget", self._proxy:GetFightTargetId(self._uuid))
    self:ResetNewEagleRoster()
    self:SetHongZhaSyncValue("_newEagleActive", true)
    self:BeginEagleCvTips()
    self:RefreshMechanismParalysisImmunity()
    self._stateTreeAiEnabled = false
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000465, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
    if not isRestart then
        self._proxy:AbortAction(self._uuid, true)
    end
    self._proxy:RemoveBuffByKindAndCount(self._uuid, LAO_YING_STATE_TREE_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 81120006, 0)
end

---第二次OD的老鹰是正式技能组的前置；恢复时只校正选技开关，不重进OD或增加OD计数。
---@param context CS.StatusSyncFight.XStateTreeContext
---@return nil
function XChar8112:RestoreNewEagleSecondOD(context)
    self:WriteCombatBlackboard(context, "AI开关", true, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "入场动画开关", false, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "入场动画已完成", true, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "空手技能组开关", false, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, NORMAL_STATE_BLACKBOARD_KEY, false, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "1次OD开关", false, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "2次OD开关", true, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "已经进入过OD", true, BLACKBOARD_KIND_BOOL)
end

---接管等待是叶节点；同一端已有恢复叶时不重复发布重开请求。
---@param context CS.StatusSyncFight.XStateTreeContext
---@return boolean
function XChar8112:IsInNewEagleRestartLeaf(context)
    local path = context.ActivePath
    return path.Count > 0 and context.Tree.States[path[path.Count - 1]].Id == "811790521"
end

---快照丢失或落在机制入口附近时，给根节点补一次重开请求；已有恢复叶则不重复跳转。
---@return nil
function XChar8112:PublishNewEagleRestart()
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    if self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        self._newEagleHandoverPending = false
        self:WriteCombatBlackboard(context, "NewEagleRestartPending", false, BLACKBOARD_KIND_BOOL)
        return
    end
    if self:IsInNewEagleRestartLeaf(context) then
        return
    end
    -- 不在发布时消费；快照恢复或旧叶退出都可能覆盖黑板，只有新等待叶的Tick才确认接管。
    local secondOD = self._newEagleODSource == 2 or context.Blackboard:GetInt("老鹰捉小鸡OD来源") == 2
        or self._odHongZhaInOverDrive and self._odHongZhaODCount >= 2
    if secondOD then
        if self._newEagleODSource ~= 2 then
            self:SetHongZhaSyncValue("_newEagleODSource", 2)
        end
        self:RestoreNewEagleSecondOD(context)
        self:SetSequenceInt(context, "老鹰捉小鸡OD来源", 2)
        self:SetSequenceInt(context, "2次OD技能序号", -1)
    end
    self:WriteCombatBlackboard(context, "老鹰捉小鸡执行中", true, BLACKBOARD_KIND_BOOL)
    self:WriteCombatBlackboard(context, "NewEagleRestartPending", true, BLACKBOARD_KIND_BOOL)
end

---@return nil
function XChar8112:EndNewEagle()
    if self._leavingControl then
        return
    end
    local active = self._newEagleActive
    self:SetHongZhaSyncValue("_newEagleActive", false)
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceInt(context, "NewEagleActionTarget", 0)
    end
    if active and not self._laoYingStateTreeActive then
        self:SetHongZhaSyncValue("_eagleCvFollowupDeadline", 0)
    end
    self:RefreshMechanismParalysisImmunity()
    self:SetHongZhaSyncValue("_newEagleLinksActive", false)
    self:ClearNewEagleLinks()
    if not active then
        return
    end
    self._proxy:HideMechanismBar(LAO_YING_MECHANISM_BAR_ID)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 81120006, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, LAO_YING_STATE_TREE_BUFF_ID, 0)
    local target = self._newEaglePreviousTarget or 0
    local previousPresent = false
    for _, uuid in pairs(self._proxy:GetPlayerNpcList(true) or EMPTY_PLAYER_LIST) do
        if uuid == target then
            previousPresent = true
            break
        end
    end
    if not previousPresent then
        target = self._newEagleTargetUUID or 0
    end
    if self:IsAliveRandomTarget(target) then
        self._proxy:SetFightTarget(self._uuid, target)
    else
        self._proxy:RemoveFightTarget(self._uuid)
    end
    self:ReleaseMechanismLock(1000465, 1000466)
    self:ReleaseMechanismLock(1000467, 1000468)
end

---@param contextId number
---@param eventName string
---@return boolean
function XChar8112:HandleNewEagleTask(contextId, eventName)
    local status = Succeeded
    if eventName == "BeginNewEagle" then
        self:BeginNewEagle()
        status = Running
    elseif eventName == "TickNewEagle" then
        if not self._newEagleActive and not self._leavingControl then
            -- 父状态仍在执行，但Enter没有建立本端运行数据；让树重开，首段选人不能永远Running。
            self._newEagleHandoverPending = true
            self:PublishNewEagleRestart()
        else
            self:UpdateNewEagleLinks()
        end
        local target = self._newEagleTargetUUID or 0
        if self._newEagleActive and self:IsAliveRandomTarget(target) and self._proxy:GetFightTargetId(self._uuid) ~= target then
            self._proxy:SetFightTarget(self._uuid, target)
        end
        status = Running
    elseif eventName == "EndNewEagle" then
        self:EndNewEagle()
    elseif eventName == "EagleChargeRestoreWait" then
        -- 避开换端末尾的强制Abort，不在恢复Enter阶段选人或起播。
        status = Running
    elseif eventName == "EagleChargeRestoreReady" or eventName == "EagleChargeRestartReady" then
        local proxy = self._proxy
        local context = self:GetSequenceContext()
        if not context then
            status = Running
        else
            proxy:HideMechanismBar(LAO_YING_MECHANISM_BAR_ID)
            local oldTarget = self._newEagleTargetUUID or 0
            local wasActive = self._newEagleActive
            -- 旧主端退出状态时可能清掉机制标记；新端在Tick重新认领，不让首段因标记缺失一直等待。
            self:BeginNewEagle(true)
            -- 旧导出文件仍直返蓄力叶，只有新树确认返回首段才清空并重建名单。
            if eventName == "EagleChargeRestartReady" then
                -- 旧蓄力仍在新端当前动作槽时，不能被Update补画旧进度条。
                self:SetHongZhaSyncValue("_laoYingBarCastId", LAO_YING_BAR_SUPPRESSED_CAST_ID)
                if proxy:CheckNpcCurrentAction(self._uuid, 8112029) then
                    proxy:AbortAction(self._uuid, true)
                end
                self._newEagleHandoverPending = false
                self._pendingSkillTicket = 0
                self:SaveSkillTicket(0, 0, 0)
                self:WriteCombatBlackboard(context, "NewEagleRestartPending", false, BLACKBOARD_KIND_BOOL)
                if self._newEagleODSource == 2 or context.Blackboard:GetInt("老鹰捉小鸡OD来源") == 2 or self._odHongZhaInOverDrive and self._odHongZhaODCount >= 2 then
                    self:SetHongZhaSyncValue("_newEagleODSource", 2)
                    self:RestoreNewEagleSecondOD(context)
                    self:SetSequenceInt(context, "老鹰捉小鸡OD来源", 2)
                    self:SetSequenceInt(context, "2次OD技能序号", -1)
                end
                self:WriteCombatBlackboard(context, "老鹰捉小鸡执行中", true, BLACKBOARD_KIND_BOOL)
                if not proxy:CheckBuffByKind(self._uuid, 1000465) then
                    proxy:ApplyMagic(self._uuid, self._uuid, 1000465, 1, 0, 0)
                end
                if not proxy:CheckBuffByKind(self._uuid, 1000467) then
                    proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
                end
                if wasActive then
                    self:ResetNewEagleRoster()
                end
                -- 引擎换端时已发起打断，重播首个后跳也是ForceAbort。旧动作ID未清时不能卡在等待叶。
                if oldTarget > 0 and proxy:GetFightTargetId(self._uuid) == oldTarget then
                    proxy:RemoveFightTarget(self._uuid)
                end
                proxy:RemoveBuffByKindAndCount(self._uuid, 81120006, 0)
                self:SetSequenceInt(context, "NewEagleActionTarget", 0)
                if not self:BuildNewEagleRoster(true) then
                    -- 已按换端后的在场名单确认无人可打，首段按缺目标收尾，不无限等待。
                    self:SetHongZhaSyncValue("_newEagleRosterReady", true)
                end
                if IsDebug then
                    Debug(format("[8112Handover] eagle restart npc=%d source=%d targets=%d", self._uuid, self._newEagleODSource or 0, self._newEagleTargetCount or 0))
                end
            else
                self:SetHongZhaSyncValue("_laoYingBarCastId", -1)
            end
        end
    elseif eventName == "FinishNewEagleSecondOD" then
        local context = self:GetSequenceContext()
        if context then
            self:RestoreNewEagleSecondOD(context)
            self:WriteCombatBlackboard(context, "NewEagleRestartPending", false, BLACKBOARD_KIND_BOOL)
        end
        self._newEagleHandoverPending = false
        self:SetHongZhaSyncValue("_newEagleODSource", 0)
    elseif eventName == "NewEagleTarget1" or eventName == "NewEagleTarget2" or eventName == "NewEagleTarget3" then
        status = self:PrepareNewEagleLeg(tonumber(sub(eventName, -1)))
        if status ~= Running then
            local context = self:GetSequenceContext()
            -- 无有效目标是正常跳段；旧树缺少此键时保留原有失败收尾路径。
            if context and self:SetSequenceInt(context, NEW_EAGLE_SKIP_LEG_KEY, status == Failed and 1 or 0) then
                -- 技能读本机制刚校验的名单，而不是镜像同步/清理可能变更的FightTarget。
                self:SetSequenceInt(context, "NewEagleActionTarget", self._newEagleTargetUUID or 0)
                if IsDebug and eventName == "NewEagleTarget1" then
                    Debug(format("[8112Handover] eagle first target npc=%d target=%d skip=%s", self._uuid, self._newEagleTargetUUID or 0, tostring(status == Failed)))
                end
                status = Succeeded
            end
        end
    elseif eventName == "FinishNewEagleLeg" then
        self:RefreshNewEagleRoster(true)
        self:AdvanceNewEaglePreview() -- 开打前失败/打断也必须交接下一段预告。
        self:ClearNewEagleLink(self._newEagleLeg)
        self:SetHongZhaSyncValue("_newEagleFinishedLeg", self._newEagleLeg)
        if self._newEagleLeg == 1 then
            self:SetHongZhaSyncValue("_newEagleOpeningLinksFinished", true)
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 81120006, 0)
        self._proxy:HideMechanismBar(LAO_YING_MECHANISM_BAR_ID)
    else
        return false
    end
    self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
    return true
end

---@return nil
function XChar8112:ClearLaoYingLink()
    local linkId = self._laoYingLinkId or 0
    if linkId > 0 then
        self._proxy:RemoveLink(self._uuid, linkId)
        self:SetHongZhaSyncValue("_laoYingLinkId", 0)
    end
    if (self._laoYingLinkTargetUUID or 0) ~= 0 then
        self:SetHongZhaSyncValue("_laoYingLinkTargetUUID", 0)
    end
end

---@return nil
function XChar8112:BeginLaoYingLink()
    local targetUUID = self._laoYingTargetUUID or 0
    if not self._laoYingStateTreeActive or targetUUID <= 0 or not self._proxy:CheckActorExist(targetUUID) then
        self:ClearLaoYingLink()
        return
    end
    local linkId = self._laoYingLinkId or 0
    if linkId > 0 and self._laoYingLinkTargetUUID == targetUUID and self._proxy:CheckLink(linkId) then
        return
    end
    self:ClearLaoYingLink()
    linkId = self._proxy:AddLink(self._uuid, self._uuid, targetUUID, "HitCase", "HitCase", "FxJianTouLianXian01", true)
    self:SetHongZhaSyncValue("_laoYingLinkId", linkId or 0)
    self:SetHongZhaSyncValue("_laoYingLinkTargetUUID", targetUUID)
end

---动作事件即时显示，Update补漏；换端保留挂起状态，直到8112029重新起手。
---@param skillActionId number
---@return nil
function XChar8112:ShowActionMechanismBar(skillActionId)
    local varName, duration, mechanismBarId
    if skillActionId == 8112026 then
        varName, duration, mechanismBarId = "_defenseBarCastId", 24.9, DEFENSE_MECHANISM_BAR_ID
    elseif skillActionId == 8112029 then
        if self._laoYingBarCastId == LAO_YING_BAR_SUPPRESSED_CAST_ID then
            return
        end
        varName, duration, mechanismBarId = "_laoYingBarCastId", 5.9, LAO_YING_MECHANISM_BAR_ID
    else
        return
    end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId)
    if castId < 0 or self[varName] == castId then
        return
    end
    self._proxy:ShowMechanismBar(mechanismBarId, duration, 0, 0, self._uuid, 0, true, true)
    self:SetHongZhaSyncValue(varName, castId)
end

---@return nil
function XChar8112:UpdateMechanismPresentation()
    if self._proxy:CheckNpcCurrentAction(self._uuid, 8112026) then
        self:ShowActionMechanismBar(8112026)
    elseif self._proxy:CheckNpcCurrentAction(self._uuid, 8112029) then
        self:ShowActionMechanismBar(8112029)
    end

    local inLinkAction = self._laoYingStateTreeActive and (self._proxy:CheckNpcCurrentAction(self._uuid, 8112028) or self._proxy:CheckNpcCurrentAction(self._uuid, 8112029) or self._proxy:CheckNpcCurrentAction(self._uuid, 8112030))
    if not inLinkAction then
        self:ClearLaoYingLink()
        return
    end
    -- 目标尚未同步、创建失败/连线被清理时，在8112028～8112030内重试；结束后不再补建。
    local now = self._proxy:GetFightTime()
    if now >= (self._laoYingLinkNextCheckTime or 0) then
        self._laoYingLinkNextCheckTime = now + 0.2
        self:EnsureLaoYingTarget()
        self:BeginLaoYingLink()
    end
end

---保存三轮点名历史和本轮发射标记，控制权切换/动作重试不重抽、不重复发射。
---@return nil
function XChar8112:ResetLaoYingTargets()
    for round = 1, 3 do
        self:SetHongZhaSyncValue("_laoYingTarget" .. round, 0)
    end
    self:SetHongZhaSyncValue("_laoYingTargetRound", 0)
    self:SetHongZhaSyncValue("_laoYingTargetUUID", 0)
    self:SetHongZhaSyncValue("_laoYingMissileRound", 0)
    self:SetHongZhaSyncValue("_laoYingPreviousFightTarget", 0)
end

---@return number[], table<number, boolean>
function XChar8112:GetLaoYingPlayers()
    local players, seen = _laoYingPlayers, _laoYingSeen
    for key in pairs(players) do
        players[key] = nil
    end
    for key in pairs(seen) do
        seen[key] = nil
    end
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        -- 与防御点名一致：按仍在场的玩家NPC去重，不排除倒地但仍存在的玩家。
        if type(uuid) == "number" and uuid > 0 and not seen[uuid] and self._proxy:CheckActorExist(uuid) then
            seen[uuid] = true
            players[#players + 1] = uuid
        end
    end
    return players, seen
end

---随机点名统一只接受在场、存活且未掉线的目标；不影响轮内已固定的老鹰名单。
---@param uuid number
---@return boolean
function XChar8112:IsAliveRandomTarget(uuid)
    return type(uuid) == "number" and uuid > 0 and uuid ~= self._uuid and self._proxy:CheckActorExist(uuid) and not self._proxy:IsNpcDead(uuid) and not self._proxy:CheckNpcIsDisconnect(uuid)
end

---@return number[], table<number, boolean>
function XChar8112:GetAliveRandomTargetPlayers()
    local players, present = _aliveRandomPlayers, _aliveRandomPresent
    for key in pairs(players) do
        players[key] = nil
    end
    for key in pairs(present) do
        present[key] = nil
    end
    for _, uuid in ipairs(self:GetLaoYingPlayers()) do
        if self:IsAliveRandomTarget(uuid) then
            players[#players + 1] = uuid
            present[uuid] = true
        end
    end
    return players, present
end

---@return boolean
function XChar8112:EnsureLaoYingTarget()
    if not self._laoYingStateTreeActive then
        return false
    end
    local round = self._laoYingHongZhaPendingRound or 0
    if round < 1 or round > 3 then
        return false
    end
    local players, present = self:GetAliveRandomTargetPlayers()
    local target = self["_laoYingTarget" .. round] or 0
    if not present[target] then
        local used, candidates = _laoYingUsed, _laoYingCandidates
        for key in pairs(used) do
            used[key] = nil
        end
        for key in pairs(candidates) do
            candidates[key] = nil
        end
        for i = 1, round - 1 do
            used[self["_laoYingTarget" .. i] or 0] = true
        end
        for _, uuid in ipairs(players) do
            if not used[uuid] then
                candidates[#candidates + 1] = uuid
            end
        end
        -- 两人第三轮：都点过后排除上一轮的人，保证A/B/A；一人则继续点本人。
        if #candidates == 0 then
            local previous = self["_laoYingTarget" .. (round - 1)] or 0
            for _, uuid in ipairs(players) do
                if #players == 1 or uuid ~= previous then
                    candidates[#candidates + 1] = uuid
                end
            end
        end
        if #candidates == 0 then
            return false
        end
        target = candidates[self._proxy:Random(1, #candidates)]
        self:SetHongZhaSyncValue("_laoYingTarget" .. round, target)
    end
    if self._laoYingTargetRound ~= round then
        self:SetHongZhaSyncValue("_laoYingTargetRound", round)
    end
    if self._laoYingTargetUUID ~= target then
        self:SetHongZhaSyncValue("_laoYingTargetUUID", target)
    end
    -- 状态树的老鹰动作使用FightTarget求值器；常态/OD仍使用原仇恨求值器。
    if self._proxy:GetFightTargetId(self._uuid) ~= target then
        self._proxy:SetFightTarget(self._uuid, target)
    end
    return true
end

---@return nil
function XChar8112:LaunchLaoYingOtherPlayerMissiles()
    local round = self._laoYingTargetRound or 0
    if not self._laoYingStateTreeActive or round <= 0 or self._laoYingMissileRound == round then
        return
    end
    self:SetHongZhaSyncValue("_laoYingMissileRound", round)
    local players = self:GetLaoYingPlayers()
    for _, uuid in ipairs(players) do
        if uuid ~= self._laoYingTargetUUID then
            self._proxy:LaunchMissile(self._uuid, uuid, DEFENSE_MISSILE_ID, DEFENSE_MISSILE_ID, 1)
        end
    end
end

---只保存影响后续发射的字段；控制权恢复时沿用中心、方向、游标和时间，不重抽目标。
---@param varName string
---@param value any
---@return nil
function XChar8112:SetHongZhaSyncValue(varName, value)
    self[varName] = value
    self:MonsterSubSetVarSyncValue(varName, value)
end

---仅主控操作自己的状态树；旧端定时器不能恢复新端或外部暂停的树。
---@return CS.StatusSyncFight.XStateTreeComponent|nil
function XChar8112:GetWrestle2StateTree()
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        return nil
    end
    return npc.StateTreeComponent
end

---只记录真正由本次申请新增的暂停，不接管外部已暂停的状态树。
---@return nil
function XChar8112:PauseWrestle2RequestTree()
    local tree = self:GetWrestle2StateTree()
    if tree and tree:PauseTree() then
        self:SetHongZhaSyncValue("_wrestle2RequestPauseOwned", true)
    end
end

---Start、超时、死亡及卸载共用；只解除自己持有的申请暂停。

---@return nil
function XChar8112:ClearWrestle2Request()
    self._wrestle2RequestTimerEpoch = (self._wrestle2RequestTimerEpoch or 0) + 1
    if (self._wrestle2RequestTimerId or 0) > 0 then
        self._proxy:RemoveTimerTask(self._wrestle2RequestTimerId)
        self._wrestle2RequestTimerId = 0
    end
    self:SetHongZhaSyncValue("_wrestle2RequestDeadline", 0)
    if self._wrestle2RequestPauseOwned then
        local tree = self:GetWrestle2StateTree()
        if not tree or tree.IsPaused and not tree:ResumeTree() then
            -- 非主控或树尚未恢复时保留所有权，下一次接管再解除。
            return
        end
        self:SetHongZhaSyncValue("_wrestle2RequestPauseOwned", false)
    end
end

---每次申请只挂一个超时；独立捕获申请编号和本端代次，避免旧回调误清新请求。

---@return nil
function XChar8112:ArmWrestle2RequestTimeout()
    self._wrestle2RequestTimerEpoch = (self._wrestle2RequestTimerEpoch or 0) + 1
    if (self._wrestle2RequestTimerId or 0) > 0 then
        self._proxy:RemoveTimerTask(self._wrestle2RequestTimerId)
        self._wrestle2RequestTimerId = 0
    end
    if self._wrestle2Active then
        return
    end
    local deadline = self._wrestle2RequestDeadline
    local remaining = deadline - self._proxy:GetFightTime()
    if remaining <= 0 then
        self:ClearWrestle2Request()
        return
    end
    if not self:GetWrestle2StateTree() then
        return
    end
    self:PauseWrestle2RequestTree()
    local requestSerial = self._wrestle2RequestSerial
    local timerEpoch = self._wrestle2RequestTimerEpoch
    local timerId = self._proxy:AddTimerTask(remaining + 0.001, function()
        if timerEpoch ~= self._wrestle2RequestTimerEpoch or requestSerial ~= self._wrestle2RequestSerial or deadline ~= self._wrestle2RequestDeadline or self._wrestle2Active or not self:GetWrestle2StateTree() then
            return
        end
        -- 到期任务由代理自动移除，避免Clear再取消同一个任务。
        self._wrestle2RequestTimerId = 0
        self:ClearWrestle2Request()
    end)
    self._wrestle2RequestTimerId = timerId
    if timerId <= 0 then
        self:ClearWrestle2Request()
        Error("[8112Wrestle2] 申请确认定时器创建失败，已解除申请暂停。")
    end
end

---位置、T位和Tag已由Before验证；等待期间不推进技能，也不提前伪造角力Start。
---@param targetUUID number
---@return nil
function XChar8112:RequestWrestle2(targetUUID)
    if self._wrestle2Active or self._wrestle2ReturnPending or self._wrestle2RequestDeadline > self._proxy:GetFightTime() or not self:GetWrestle2StateTree() then
        return
    end
    self:SetHongZhaSyncValue("_wrestle2RequestSerial", self._wrestle2RequestSerial + 1)
    self:SetHongZhaSyncValue("_wrestle2RequestDeadline", self._proxy:GetFightTime() + WRESTLE2_REQUEST_CONFIRM_TIMEOUT)
    self._counterHitFeedbackTargetUUID = 0
    self:PauseWrestle2RequestTree()
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:Wrestle2Enter(self._uuid, targetUUID, WRESTLE2_CONFIG_ID)
    self:ArmWrestle2RequestTimeout()
end

---一次多人弹刀开始的非T原生流程结束，不等于正式角力已结算；仍继续本轮尝试链。
---@return nil
function XChar8112:PollNonTParryEnd()
    if self._nonTParryActive and self._nonTParryFlowState == 3 and not self._wrestle2Active and self._wrestle2RequestDeadline <= self._proxy:GetFightTime() and self._proxy:Wrestle2GetFlowType() ~= 1 then
        self:SetHongZhaSyncValue("_nonTParryFlowState", 0)
    end
end

---攻击链实际起播后初始化；换端重播同一链时保留已成功的次数。
---@return nil
function XChar8112:BeginNonTParry(isSecondTry)
    if self._nonTParryActive or self._wrestle2Active or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    self:SetHongZhaSyncValue("_wrestle2RewardTime", 0)
    -- 52遭受普通打断时先关旧UI和解锁；接54时仍保留本轮已确认的弹刀次数。
    local accepted = isSecondTry and self._nonTParrySuccessCount or 0
    self:SetHongZhaSyncValue("_nonTParrySuccessCount", accepted)
    self:SetHongZhaSyncValue("_nonTParryFlowState", 0)
    self:SetHongZhaSyncValue("_nonTParryMissile1UUID", 0)
    self:SetHongZhaSyncValue("_nonTParryMissile2UUID", 0)
    self:SetHongZhaSyncValue("_nonTParryMissile3UUID", 0)
    self:SetHongZhaSyncValue("_nonTParryActive", true)
    -- 8112052到8112054共用本轮2个机制点；第二次成功时走Boss角力失败演出，同一链重播不重新填满。
    self._proxy:SetBossMechanismPoints(self._uuid, true, NON_T_PARRY_REQUIRED_COUNT)
    if accepted > 0 then
        self._proxy:EmptyBossMechanismPoints(self._uuid, accepted)
    end
    self:EnsureNonTParryLocks()
end

---仅保存本端起播证明；换端重新释放原叶，非T次数与保护锁仍由已有同步变量承接。
---@return nil
function XChar8112:ResetWrestle2TryProof()
    self._wrestle2TryStateGuid = 0
    self._wrestle2TryCastId = -1
    self._wrestle2TryEndedNormally = false
    self._wrestle2TryInterrupted = false
    self._wrestle2TryStartDeadline = 0
end

---前置进度和正式技能序号共用黑板负值；反应叶退出后仍能选到正确的下一段。
function XChar8112:AdvanceWrestle2Try(context)
    local key = SEQUENCE_KEYS[2]
    local step = context.Blackboard:GetInt(key)
    if self._wrestle2TryStateGuid == 811490020 and step == WRESTLE_TRY_52_STEP then
        self:SetSequenceInt(context, key, WRESTLE_TRY_54_STEP)
    elseif self._wrestle2TryStateGuid == 811490030 and step == WRESTLE_TRY_54_STEP then
        self:SetSequenceInt(context, key, WRESTLE_TRY_FINISH_STEP)
    end
end

---@param contextId number
---@param stateGuid number
---@return nil
function XChar8112:BeginWrestle2Try(contextId, stateGuid)
    self:ResetWrestle2TryProof()
    self._wrestle2TryStateGuid = stateGuid
    self._wrestle2TryStartDeadline = self._proxy:GetFightTime() + MECHANISM_CAST_START_TIMEOUT
    if self:GetSequenceContext() then
        -- 在同叶的施放任务之前就保护OD和韧性；不能等AfterCast才上锁。
        self:EnsureNonTParryLocks()
    end
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
end

---C#找不到旧动作时也会报ActionEnded；必须额外确认本端CastId及真实动作完成/正常退出证明。
---@param contextId number
---@return nil
function XChar8112:PollWrestle2Try(contextId)
    local context = self:GetSequenceContext()
    if not context or self._wrestle2Active or self._wrestle2ReturnPending
        or self._wrestle2RequestDeadline > self._proxy:GetFightTime()
        or context.Blackboard:GetInt("NonTParryReactionAction") ~= 0 then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    local runtime = self:GetSequenceActionRuntime(context, self._wrestle2TryStateGuid, 1)
    local status = Running
    local nativeStatus = runtime and runtime.CompletionStatus
    if self._wrestle2TryInterrupted or runtime and (runtime.ActionInterrupted
        or nativeStatus == CS.StatusSyncFight.EStateTreeRunStatus.Failed or nativeStatus == Failed) then
        status = Failed
    elseif self._wrestle2TryEndedNormally then
        status = Succeeded
    elseif runtime and runtime.CastStarted then
        local npc = self._proxy.Level:GetActor(self._uuid)
        local action = npc and npc.SkillActionComponent.CurrentSkillAction
        local actionMatches = action and action.Id == runtime.TrackedActionId and action.CastId == runtime.TrackedCastId
        if not actionMatches then
            status = Failed
        elseif action.AbortCache then
            status = Failed
        elseif action.IsDone then
            status = Succeeded
        end
    elseif self._proxy:GetFightTime() >= self._wrestle2TryStartDeadline then
        status = Failed
    end
    if status ~= Running then
        self:AdvanceWrestle2Try(context)
    end
    self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
end

---54真实结束或角力结算返回后进入正式组；只释放本轮拥有的锁，不无条件移除其他机制Buff。
---@param contextId number
---@return nil
function XChar8112:FinishWrestle2TryChain(contextId)
    if not self:GetSequenceContext() or self._wrestle2Active or self._wrestle2RequestDeadline > self._proxy:GetFightTime() then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    local success = self._nonTParryActive and self._nonTParrySuccessCount >= NON_T_PARRY_REQUIRED_COUNT
    self:ClearNonTParry()
    if success then
        self:GrantWrestle2SuccessReward(true)
    end
    self:FinishWrestle2()
    self:ResetWrestle2TryProof()
    self:SyncWrestle2StateTree()
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
end

---沿用白龙攻击链保护；共用角力锁的所有权，T位接入时直接移交，不短暂解锁。
---@return nil
function XChar8112:EnsureNonTParryLocks()
    local mask = self._wrestle2OwnedLocks or 0
    for index = 1, NON_T_PARRY_LOCK_COUNT do
        local lockMagic = WRESTLE2_LOCKS[index][1]
        if not self._proxy:CheckBuffByKind(self._uuid, lockMagic) then
            local bit = 2 ^ (index - 1)
            if floor(mask / bit) % 2 == 0 then
                mask = mask + bit
            end
            self:SetHongZhaSyncValue("_wrestle2OwnedLocks", mask)
            self._proxy:ApplyMagic(self._uuid, self._uuid, lockMagic, 1, 0, 0)
        end
    end
end

---前置链外兜底清锁；留在原链或换端恢复叶时保留，真正角力仍移交原生流程清理。
function XChar8112:RefreshWrestle2TryLocks()
    if not self._nonTParryActive and (self._wrestle2OwnedLocks or 0) == 0 then
        return
    end
    if self._wrestle2Active or self._wrestle2ReturnPending
        or self._wrestle2RequestDeadline > self._proxy:GetFightTime() then
        return
    end
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local path = context.ActivePath
    local leaf = path.Count > 0 and context.Tree.States[path[path.Count - 1]].Id
    if leaf == "811490020" or leaf == "811490030" or leaf == "811610002" or leaf == "811610021"
        or leaf == "811999001" or leaf == "811999002" or leaf == "811999003" or leaf == "811610039" then
        self:EnsureNonTParryLocks()
        return
    end
    -- 普通受击/FC/破韧期间清掉旧尝试的保护，不制造“角力已结束，直接进正式组”。
    self:ClearNonTParry()
    self:FinishWrestle2()
end

---清非T流程但不释放共用锁；锁由角力结算清理或移交给T位Start。
---@return nil
function XChar8112:ClearNonTParry()
    local flowState = self._nonTParryFlowState or 0
    local context = self:GetSequenceContext()
    if context then
        self:SetSequenceInt(context, "NonTParryReactionAction", 0)
    end
    self:SetHongZhaSyncValue("_nonTParryActive", false)
    self:SetHongZhaSyncValue("_nonTParryFlowState", 0)
    if flowState == 2 and self._proxy:Wrestle2GetFlowType() == 2 then
        self._proxy:Wrestle2EndNonTParry()
    end
end

---本地成功计数先同步，再同步服务器非T UI次数；首发等待Start后扣除已累计的次数。
---@param counterNpcUUID number
---@return nil
function XChar8112:CountNonTParrySuccess(counterNpcUUID)
    local count = self._nonTParrySuccessCount + 1
    self:SetHongZhaSyncValue("_nonTParrySuccessCount", count)
    -- 成功广播已经按子弹UUID去重，每次确认成功只置空1点，并由主控同步全队UI。
    self._proxy:EmptyBossMechanismPoints(self._uuid, 1)
    if self._nonTParryFlowState == 0 then
        self:SetHongZhaSyncValue("_nonTParryFlowState", 1)
        self._proxy:Wrestle2EnterNonTParry(WRESTLE2_CONFIG_ID, self._uuid, counterNpcUUID)
    elseif self._nonTParryFlowState == 2 then
        self._proxy:Wrestle2AddNonTParryCount(-1)
    end
end

---只由BOSS主控结算一次；多人弹刀达标才向全队打开追加QTE，正式角力成功不发通知。
---@param notifyCounterQte boolean
---@return nil
function XChar8112:GrantWrestle2SuccessReward(notifyCounterQte)
    if self._wrestle2RewardTime ~= 0 then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    self:SetHongZhaSyncValue("_wrestle2RewardTime", -1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE2_SUCCESS_OD_MAGIC, 1, 0, 0)
    if notifyCounterQte then
        self._proxy:Wrestle2SetCounterQteButton(true, true, true)
    end
end

---@param uuid number
---@return boolean
function XChar8112:Wrestle2ActorExists(uuid)
    return type(uuid) == "number" and uuid > 0 and self._proxy:CheckActorExist(uuid)
end

---@param index number
---@return nil
function XChar8112:OwnWrestle2Lock(index)
    local mask = self._wrestle2OwnedLocks or 0
    local bit = 2 ^ (index - 1)
    if floor(mask / bit) % 2 == 0 then
        self:SetHongZhaSyncValue("_wrestle2OwnedLocks", mask + bit)
    end
end

---不抢占已有锁的所有权；角力结束不误删外部或其他机制原本持有的锁。
---@return nil
function XChar8112:ApplyWrestle2Locks()
    for index, magic in ipairs(WRESTLE2_LOCKS) do
        if not self._proxy:CheckBuffByKind(self._uuid, magic[1]) then
            self:OwnWrestle2Lock(index)
            self._proxy:ApplyMagic(self._uuid, self._uuid, magic[1], 1, 0, 0)
        end
    end
end

---老鹰/OD进入动作结束时，若角力仍需要同一把锁，将解锁责任交给角力。
---@param lockMagicId number
---@param unlockMagicId number
---@return nil
function XChar8112:ReleaseMechanismLock(lockMagicId, unlockMagicId)
    if self._deathBehaviorStopped then
        self._proxy:RemoveBuff(self._uuid, lockMagicId)
        return
    end
    if self._wrestle2Active or self._nonTParryActive then
        for index, magic in ipairs(WRESTLE2_LOCKS) do
            if magic[1] == lockMagicId then
                self:OwnWrestle2Lock(index)
                return
            end
        end
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, unlockMagicId, 1, 0, 0)
end

---所有玩家效果只施加给事件指定的T位，不用仇恨目标或本端玩家替代。
---@param isResume boolean
---@return nil
function XChar8112:EnsureWrestle2TargetBuffs(isResume)
    local targetUUID = self._wrestle2TargetUUID
    if not self:Wrestle2ActorExists(targetUUID) then
        return
    end
    if not isResume or not self._proxy:CheckBuffByKind(targetUUID, 80560084) then
        self._proxy:ApplyMagic(self._uuid, targetUUID, 80560084, 1, 0, 0) -- 角力目标玩家标记，按表自身持续时间结束。
    end
    if not self._wrestle2ResultSettled and not self._proxy:CheckBuffByKind(targetUUID, 8006115) then
        self:SetHongZhaSyncValue("_wrestle2TargetHealthOwned", true)
        self._proxy:ApplyMagic(self._uuid, targetUUID, 8006115, 1, 0, 0) -- 角力2.0玩家锁血；收到结果即解除。
    end
    if not self._proxy:CheckBuffByKind(targetUUID, 8005980) then
        self:SetHongZhaSyncValue("_wrestle2TargetCollisionOwned", true)
        self._proxy:ApplyMagic(self._uuid, targetUUID, 8005980, 1, 0, 0) -- 玩家忽略怪物碰撞；完整结束时解除。
    end
end

---@return nil
function XChar8112:ReleaseWrestle2TargetHealth()
    if not self._wrestle2TargetHealthOwned then
        return
    end
    self:SetHongZhaSyncValue("_wrestle2TargetHealthOwned", false)
    if self:Wrestle2ActorExists(self._wrestle2TargetUUID) then
        self._proxy:ApplyMagic(self._uuid, self._wrestle2TargetUUID, 8006116, 1, 0, 0) -- 解除本次添加的8006115玩家锁血。
    end
end

---@return nil
function XChar8112:DisableWrestle2Camera()
    self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
    self._wrestleCamDelayTarget = false
    local buffs = WRESTLE2_CAMERA_SETS[self._wrestleCamSet]
    local targetUUID = self._wrestleCamTarget
    self._wrestleCamSet = false
    self._wrestleCamTarget = false
    if buffs and self:Wrestle2ActorExists(targetUUID) then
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
function XChar8112:ClearInterruptedWrestle2Camera(targetUUID, onlyIfPresent)
    -- 即使T位已离场也先作废延迟任务，防止清理后重新挂回镜头。
    if self._wrestleCamDelayTarget == targetUUID then
        self._wrestleCamDelayToken = (self._wrestleCamDelayToken or 0) + 1
        self._wrestleCamDelayTarget = false
    end
    if not self:Wrestle2ActorExists(targetUUID) then
        return
    end
    local proxy = self._proxy
    local hasTarget, syncedTargetUUID = proxy:TryGetBBInt(Npc, proxy:GetSelfNpcId(), WRESTLE2_TARGET_SYNC_KEY)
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

---镜像端重连同样补查，但只处理本地玩家身上的角力残留。
function XChar8112:ScheduleLocalWrestle2Cleanup()
    self._proxy:AddTimerTask(WRESTLE2_NATIVE_EXIT_GRACE_TIME, function()
        self:ClearLocalWrestle2Residue()
    end)
end

---只释放角力隐藏的本地操作面板和输入；不触发角力结算或追击QTE。
function XChar8112:RestoreLocalWrestle2Hud(targetUUID, controllerAbort)
    local proxy = self._proxy
    if not XMain.IsClient or targetUUID ~= proxy:GetLocalPlayerNpcId() or not self:Wrestle2ActorExists(targetUUID) then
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

function XChar8112:ClearLocalWrestle2Residue()
    local proxy = self._proxy
    local targetUUID = proxy:GetLocalPlayerNpcId()
    if proxy:Wrestle2GetFlowType() == WRESTLE2_NATIVE_T_FLOW
        or not self:Wrestle2ActorExists(proxy:GetSelfNpcId()) or not self:Wrestle2ActorExists(targetUUID) then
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
end

function XChar8112:ClearInterruptedWrestle2Effects(targetUUID)
    self:ClearInterruptedWrestle2Camera(targetUUID)
    if self:Wrestle2ActorExists(targetUUID) then
        self._proxy:RemoveBuff(targetUUID, 80560084)
    end
    self._proxy:RemoveBuff(self._uuid, 81120047)
    self._proxy:RemoveBuff(self._uuid, 81120048)
end

---只有已经进入的T位角力才参与检查，不打断Try技能或非T连续弹刀。
function XChar8112:PollWrestle2NativeExit()
    if self._proxy:Wrestle2GetFlowType() == WRESTLE2_NATIVE_T_FLOW then
        self._wrestle2NativeExitDeadline = 0
        if self._wrestle2RestorePending then
            self._wrestle2RestorePending = false
            self:ApplyWrestle2Locks()
            self:EnsureWrestle2TargetBuffs(true)
            self:UpdateWrestle2CameraStage(self._wrestle2Stage, self._wrestle2TargetUUID, true)
        end
        return
    end
    local now = self._proxy:GetFightTime()
    if self._wrestle2NativeExitDeadline == 0 then
        self._wrestle2NativeExitDeadline = now + WRESTLE2_NATIVE_EXIT_GRACE_TIME
    elseif now >= self._wrestle2NativeExitDeadline then
        self:RestoreLocalWrestle2Hud(self._wrestle2TargetUUID, false)
        self:ClearInterruptedWrestle2Effects(self._wrestle2TargetUUID)
        self:SetHongZhaSyncValue("_wrestle2RewardTime", -1)
        self:FinishWrestle2()
        self:SetHongZhaSyncValue("_wrestle2ReturnPending", true)
    end
end

---@param setKey string|nil
---@param targetUUID number
---@return nil
function XChar8112:SwitchWrestle2CameraSet(setKey, targetUUID)
    local buffs = WRESTLE2_CAMERA_SETS[setKey]
    if not buffs or not self:Wrestle2ActorExists(targetUUID) then
        self:DisableWrestle2Camera()
        return
    end
    if self._wrestleCamSet ~= setKey or self._wrestleCamTarget ~= targetUUID then
        self:DisableWrestle2Camera()
    end
    -- 换端只补丢失的镜头Buff，不刷新已经存在的同组Buff。
    for _, buffId in ipairs(buffs) do
        if buffId and buffId > 0 and not self._proxy:CheckBuffByKind(targetUUID, buffId) then
            self._proxy:ApplyMagic(self._uuid, targetUUID, buffId, 1, 0, 0)
        end
    end
    self._wrestleCamSet = setKey
    self._wrestleCamTarget = targetUUID
end

---@param targetUUID number
---@param magicId number|false
---@return boolean
function XChar8112:PlayWrestle2Shake(targetUUID, magicId)
    if not magicId or magicId <= 0 or not self:Wrestle2ActorExists(targetUUID) then
        return false
    end
    self._proxy:ApplyMagic(self._uuid, targetUUID, magicId, 1, 0, 0)
    return true
end

---@return nil
function XChar8112:StopWrestle2Shake()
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
function XChar8112:DelaySwitchWrestle2ClashCamera(targetUUID)
    if not self:Wrestle2ActorExists(targetUUID) then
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

---快照恢复只对齐镜头和持续震屏，不重放接触、冲刺瞬间震屏。
---@param stage number
---@param tRoleUUID number
---@param isResume boolean
---@return nil
function XChar8112:UpdateWrestle2CameraStage(stage, tRoleUUID, isResume)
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

---正常End、异常Abort、死亡及卸载共用；不重置技能序号，也不恢复/启动AI。
---@return nil
function XChar8112:FinishWrestle2()
    self._wrestle2RestorePending = false
    self._wrestle2NativeExitDeadline = 0
    -- 正常结束、失败、Break打断、死亡和卸载均关闭机制点；旧镜像清理不能影响新主控。
    local npc = self._proxy.Level:GetActor(self._uuid)
    if npc and npc.IsLocalControl then
        self._proxy:SetBossMechanismPoints(self._uuid, false, 0)
    end
    self:ClearWrestle2Request()
    self:DisableWrestle2Camera()
    self:StopWrestle2Shake()
    self:ReleaseWrestle2TargetHealth()
    if self._wrestle2TargetCollisionOwned then
        self:SetHongZhaSyncValue("_wrestle2TargetCollisionOwned", false)
        if self:Wrestle2ActorExists(self._wrestle2TargetUUID) then
            self._proxy:ApplyMagic(self._uuid, self._wrestle2TargetUUID, 8005981, 1, 0, 0) -- 解除本次8005980碰撞保护。
        end
    end
    local mask = self._wrestle2OwnedLocks or 0
    local alive = not self._deathBehaviorStopped and self:Wrestle2ActorExists(self._uuid) and not self._proxy:IsNpcDead(self._uuid)
    local eagleActive = self._newEagleActive or self._laoYingStateTreeActive
    local odEnterActive = alive and self._proxy:CheckNpcCurrentAction(self._uuid, 8112011)
    for index, magic in ipairs(WRESTLE2_LOCKS) do
        if floor(mask / 2 ^ (index - 1)) % 2 == 1 then
            local retained = alive and ((index <= 2 and eagleActive) or (index == 2 and (odEnterActive or self._odEnterBrokenLockOwned)) or (index == 3 and (odEnterActive or self._odEnterGaugeLockOwned)))
            if retained then
                -- 角力先加锁、OD动作后开始时，OD原先没有Owned标记，需要交还解锁责任。
                if odEnterActive and index == 2 then
                    self:SetHongZhaSyncValue("_odEnterBrokenLockOwned", true)
                end
                if odEnterActive and index == 3 then
                    self:SetHongZhaSyncValue("_odEnterGaugeLockOwned", true)
                end
            elseif alive then
                self._proxy:ApplyMagic(self._uuid, self._uuid, magic[2], 1, 0, 0)
            elseif self:Wrestle2ActorExists(self._uuid) then
                self._proxy:RemoveBuff(self._uuid, magic[1]) -- 死亡时直接摘锁，不再施加解锁Buff。
            end
        end
    end
    self:SetHongZhaSyncValue("_wrestle2OwnedLocks", 0)
    self:SetHongZhaSyncValue("_wrestle2TargetUUID", 0)
    self:SetHongZhaSyncValue("_wrestle2ConfigId", 0)
    self:SetHongZhaSyncValue("_wrestle2Stage", 0)
    self:SetHongZhaSyncValue("_wrestle2ResultSettled", false)
    self:SetHongZhaSyncValue("_wrestle2Active", false)
    self:SetHongZhaSyncValue("_wrestle2ReturnPending", false)
end

function XChar8112:GetOverDriveStateValue()
    local state = self._proxy:GetNpcOverDriveState(self._uuid)
    return type(state) == "number" and state or ToInt32(state)
end

---Break起手/持续期间独占；反馈阶段2表示恢复动作已开始，允许普通破韧。
---@return boolean
function XChar8112:IsOdBreakExclusive()
    local context = self:GetSequenceContext()
    if context and context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) == 2 then
        return false
    end
    if self:GetOverDriveStateValue() == Break then
        return true
    end
    return context and context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) ~= 0 or false
end

---按真实OD和Break持有阶段补缺失Buff；换端首帧恢复，后续每0.25秒校准，不重复播放反馈。
---@return nil
function XChar8112:RefreshCombatPhaseBuffs()
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local now = self._proxy:GetFightTime()
    if now < self._combatPhaseBuffNextPollTime then
        return
    end
    local combatPhaseBuffPollInterval = 0.25
    self._combatPhaseBuffNextPollTime = now + combatPhaseBuffPollInterval
    if self._proxy:CheckBuffByKind(self._uuid, 8005556) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005557, 1, 0, 0) -- 清除旧逻辑遗留的Break易伤。
    end
    local odState = self:GetOverDriveStateValue()
    local effects = context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY)
    local breakHolding = (odState == Break or effects == 1) and effects ~= 2 and not self._proxy:CheckNpcCurrentAction(self._uuid, 8112044)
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

---白龙同款Break反馈：自身时停/OD移除表现、全体玩家碎屏与FOV、一次团队能量和开始子弹。
---@return nil
function XChar8112:ApplyOdBreakFeedback()
    local context = self:GetSequenceContext()
    if not context or context.Blackboard:GetInt(OD_BREAK_EFFECTS_KEY) ~= 0 then
        return
    end
    self:SetSequenceInt(context, OD_BREAK_EFFECTS_KEY, 1)
    self._proxy:RemoveBuff(self._uuid, 1000494)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 0)
    self._counterHitFeedbackTargetUUID = 0
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005553, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005302, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8005211, 1, 0, 0)
    local players = self._proxy:GetPlayerNpcList()
    local energyGiven = false
    for i = 1, #players do
        local player = players[i]
        if self._proxy:CheckActorExist(player) then
            self._proxy:ApplyMagic(self._uuid, player, 8005302, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, player, 8005201, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, player, 8005401, 1, 0, 0)
            if not energyGiven and not self._proxy:IsNpcDead(player) then
                self._proxy:AddTeamWorkEnergy(player, 50)
                energyGiven = true
            end
        end
    end
    self._proxy:LaunchMissile(self._uuid, self._uuid, 8005000, 8005174, 1)
end

---Break动作起播后才补锁，避免原OD进入/角力动作的Exit把新锁移除。
---@param contextId number|nil
---@return nil
function XChar8112:ApplyBreakGameplayLocks(contextId)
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
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
    end
end

---恢复动作起播解除本次Break持有的三个锁；不覆盖其他机制原先持有的保护。
---@return nil
function XChar8112:ReleaseBreakGameplayLocks()
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local mask = context.Blackboard:GetInt(OD_BREAK_LOCKS_KEY)
    self:SetSequenceInt(context, OD_BREAK_LOCKS_KEY, 0)
    if mask % 2 == 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1, 0, 0)
    end
    if mask % 4 >= 2 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000470, 1, 0, 0)
    end
    if mask >= 4 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8005907, 1, 0, 0)
    end
end

---已有的技能释放/镜像回放都在CastBefore之后播动画；只切本机动作状态，不发第二次技能或RPC。
---@param npc CS.StatusSyncFight.XNpc
function XChar8112:YieldFcAnimationToBreak(npc)
    local fsm = npc.FSMComponent
    if not fsm:IsNpcParalyzed() or npc.IsInThrow or not self._proxy:CheckBuffByKind(npc.UUID, FC_PARALYSIS_BUFF_ID) then
        return
    end
    local flags = npc.Flags
    if flags[ENpcFlag.Paralysis] ~= 1 or flags[ENpcFlag.ForbidSkill] ~= 1 then
        return
    end
    -- 只让出这一次由FC独占的动作层，不改Buff或Flag计数。死亡、投技和其他来源的禁止施法仍优先。
    -- 原生瘫痪只允许从ExitParalysis切技能；同一次施放紧接着覆盖为Break动画。
    npc.ParalysisComponent:ChangeParalysisState(CS.StatusSyncFight.EParalysisState.ExitParalysis)
    fsm.ActionFSM:Switch(CS.StatusSyncFight.ENpcAction.Skill)
end

---CancelControl返回后引擎清空世界事件。等下一次Break的BeforeCast再订阅，此时技能的世界事件尚未派发。
---@return nil
function XChar8112:ArmBreakMirrorCastListener()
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
        local callback = self._breakMirrorRearm
        if not callback then
            return
        end
        self._breakMirrorRearm = false
        for id = 8112042, 8112044 do
            local action = skills:GetSkillAction(id)
            if action and action.OnBeforeCast then
                action.OnBeforeCast = action.OnBeforeCast - callback
            end
        end
        -- 镜像脚本若已被卸载，不在已回池或复用的代理上订阅。
        if proxy.Handle == handle and not npc.IsLocalControl then
            proxy:RegisterEvent(NpcCastActionBefore)
        end
    end
    self._breakMirrorRearm = rearm
    for id = 8112042, 8112044 do
        local action = skills:GetSkillAction(id)
        if action then
            local previous = action.OnBeforeCast
            action.OnBeforeCast = previous and previous + rearm or rearm
        end
    end
end

---碎镜先移除瘫痪Buff，演出时停随后才解除；两者都结束后才能放行新动作。
---@return boolean
function XChar8112:IsFcParalysisPending()
    if self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return true
    end
    local level = self._proxy.Level
    if level:IsPerformScaleActive() then
        return true
    end
    local npc = level:GetActor(self._uuid)
    return npc ~= nil and (npc:CheckFlag(Paralysis) or npc.FSMComponent:IsNpcParalyzed())
end

---仅替换8112的本地FC表现；仍由原生瘫痪组件推进起手、循环和退出，不释放Break/破韧技能。
function XChar8112:PlayFcParalysisAnimation(npc)
    if not XMain.IsClient or not npc.FSMComponent:IsNpcParalyzed() then
        return
    end
    local paralysis = npc.ParalysisComponent
    local animator = npc.AnimatorComponent
    local animation
    -- 巴拉德控制器的循环状态实际拼作Lopping；默认起手在实战包里无法播放。
    if paralysis:IsCurrentState(EParalysisState.EnterParalysis) then
        animation = "Attack40"
    elseif paralysis:IsCurrentState(EParalysisState.EnterParalysisLooping) then
        animation = animator:HasState("EnterParalysisLopping") and "EnterParalysisLopping" or "Attack41"
    end
    if animation and animator.CurAnimation ~= animation and animator:HasState(animation) then
        animator:PlayAnimationInFixedTime(animation, 0)
    end
end

---独立FC叶持续确认技能已退出且原生动作状态确实进入瘫痪。
---若同帧在施放占用中不能立即Abort，下一次Tick继续；不重新施加Buff。
function XChar8112:EnsureFcParalysisPlayback()
    if self._deathBehaviorStopped or self._normalBrokenStateTreeActive or self:IsOdBreakExclusive()
        or not self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or npc.IsDead or npc.IsInThrow or not npc:CheckFlag(Paralysis) then
        return
    end
    if self._proxy:CheckNpcAction(self._uuid, ENpcAction.Perform)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Caught)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Revive) then
        return
    end
    local fsm = npc.FSMComponent
    local wasParalyzed = fsm:IsNpcParalyzed()
    local skills = npc.SkillActionComponent
    local hadAction = skills.CurrentSkillAction ~= nil
    if hadAction then
        if self._proxy:CheckNpcAction(self._uuid, ENpcAction.Skill) then
            self._proxy:AbortAction(self._uuid, true)
        else
            -- 原生AbortSkill在已切瘫痪/受击状态时不会清理仍挂着的技能。
            skills:Abort(true, false)
        end
        if skills.CurrentSkillAction then
            return
        end
    end
    local restartEnter = self._fcRestartEnterPending or (hadAction and wasParalyzed)
    self._fcRestartEnterPending = false
    if restartEnter then
        npc:ChangeParalysisState(CS.StatusSyncFight.EParalysisState.None)
    end
    if not fsm:IsNpcParalyzed() then
        fsm:DoParalyzed()
    elseif restartEnter then
        npc.ParalysisComponent:OnParalyzedEnter()
    end
    self:PlayFcParalysisAnimation(npc)
end

---FC仅接管动作，不重复施加瘫痪；中断旧弹刀/轰炸表现并保留真实角力结果等待。
---@param contextId number
---@param restartEnter boolean|nil 破韧结束回到FC时重播起始动画，不重加Buff或增加瘫痪Flag计数。
---@return nil
function XChar8112:BeginFcParalysisWait(contextId, restartEnter)
    if not self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) or self:IsOdBreakExclusive() then
        -- Break与FC重叠时保留当前动作，不Abort、不重新进入原生瘫痪。
        self:PollFcParalysisWait(contextId)
        return
    end
    self:ClearWrestle2Request()
    self._proxy:RemoveBuffByKindAndCount(self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 0)
    self._proxy:RemoveBuff(self._uuid, 1000494)
    self._counterEagleFeedbackPending = false
    self._counterHitFeedbackTargetUUID = 0
    self:EndODHongZha()
    self:EndDefenseMissiles()
    self._proxy:HideMechanismBar(DEFENSE_MECHANISM_BAR_ID)
    self._fcRestartEnterPending = restartEnter == true
    self:PollFcParalysisWait(contextId)
end

---Break抢占FC等待；没有Break时仍等瘫痪与演出时停都结束，再交还战斗。
---@param contextId number
---@return nil
function XChar8112:PollFcParalysisWait(contextId)
    local context = self:GetSequenceContext()
    if not context then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    -- OD事件早于引擎切换OD枚举；事件和实际OD任一先到，都交给已有的Break起手完成转移。
    -- 已接管的Break（包括恢复段）不能被当成新的起手。
    local blackboard = context.Blackboard
    local effects = blackboard:GetInt(OD_BREAK_EFFECTS_KEY)
    if effects ~= 2 and not blackboard:GetBool("OD后Break等待中") and (effects == 1 or self:GetOverDriveStateValue() == Break) then
        self._fcRestartEnterPending = false
        if effects == 0 then
            self:ApplyOdBreakFeedback()
        end
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
        return
    end
    self:EnsureFcParalysisPlayback()
    if self:IsFcParalysisPending() then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    self._fcRestartEnterPending = false
    self:SetSequenceInt(context, FC_PARALYSIS_ACTIVE_KEY, 0)
    self:SetSequenceInt(context, BREAK_FC_HOLD_KEY, 0)
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
end

---抽取原Break入口清理，供重叠等待补齐；不负责释放8112042，nil上下文不回报任务状态。
---@param contextId number|nil
---@return nil
function XChar8112:ApplyBreakStartEffects(contextId)
    self:ApplyOdBreakFeedback()
    self._fcRestartEnterPending = false
    local context = self:GetSequenceContext()
    if context then
        -- Break动作链接管FC等待；保留瘫痪Buff，但不再切回原生瘫痪动画。
        self:SetSequenceInt(context, FC_PARALYSIS_ACTIVE_KEY, 0)
        self:SetSequenceInt(context, BREAK_FC_HOLD_KEY, 0)
    end
    self._proxy:RemoveBuff(self._uuid, 1000494)
    self:OnMonsterExitOverDrive()
    self:SetCurOverDriveState(Base.OverDriveState.BreakStart)
    self:ClearWrestle2Request()
    if self._wrestle2Active or self._wrestle2OwnedLocks > 0 then
        self:FinishWrestle2()
    end
    self:SetHongZhaSyncValue("_wrestle2ReturnPending", false)
    if self._nonTParryActive then
        self:ClearNonTParry()
    end
    self:SyncWrestle2StateTree()
    if contextId then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
    end
end

---循环叶唯一的恢复入口：FC和原生Break都结束才播放8112044。
---@param contextId number
function XChar8112:PollBreakRecovery(contextId)
    local context = self:GetSequenceContext()
    if context then
        local ready = self:GetOverDriveStateValue() == Accumulate and not self:IsFcParalysisPending()
        self:WriteCombatBlackboard(context, "BreakRecoveryReady", ready, BLACKBOARD_KIND_BOOL)
    end
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
end

---同步接管门闩；只在角力/返回期间重试，兼容Start先于状态树启动及换端重建。
---@return boolean
function XChar8112:SyncWrestle2StateTree()
    local context = self:GetSequenceContext()
    if not context then
        return false
    end
    local value = self._wrestle2Active and 1 or self._wrestle2ReturnPending and 2 or 0
    if context.Blackboard:GetInt(WRESTLE2_STATE_TREE_KEY) == value then
        return true
    end
    return self:SetSequenceInt(context, WRESTLE2_STATE_TREE_KEY, value)
end

---回到当前阶段的正式选技；只消除OD前置哨兵，不重置已经执行的技能序号。
---@param contextId number
---@return nil
function XChar8112:ConsumeWrestle2CombatReturn(contextId)
    if self:IsOdBreakExclusive() or self._proxy:CheckBuffByKind(self._uuid, FC_PARALYSIS_BUFF_ID) then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Running)
        return
    end
    local context = self:GetSequenceContext()
    if not context then
        self._proxy:SetStateTreeTaskContextOptimise(contextId, Failed)
        return
    end
    if context.Blackboard:GetBool("1次OD开关") and context.Blackboard:GetInt("1次OD技能序号") < 0 then
        self:SetSequenceInt(context, "1次OD技能序号", 0)
    end
    if context.Blackboard:GetBool("2次OD开关") and context.Blackboard:GetInt("2次OD技能序号") < 0 then
        self:SetSequenceInt(context, "2次OD技能序号", 0)
    end
    self:SetSequenceInt(context, SEQUENCE_PENDING_GROUP, 0)
    self:SetSequenceInt(context, SEQUENCE_PENDING_STARTED, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, COUNTER_INTERRUPT_MAGIC_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, LAO_YING_STATE_TREE_BUFF_ID, 0)
    self._proxy:RemoveBuff(self._uuid, 1000494)
    self:SetHongZhaSyncValue("_wrestle2ReturnPending", false)
    self:SyncWrestle2StateTree()
    self._proxy:SetStateTreeTaskContextOptimise(contextId, Succeeded)
end

---停止尚未生成的点位；已经生成的子弹仍按原子弹配置结束。
---@param owner number|nil
---@return nil
function XChar8112:StopStateTreeHongZha(owner)
    if owner and self._stateTreeHongZhaOwner ~= owner then
        return
    end
    self:SetHongZhaSyncValue("_stateTreeHongZhaOwner", 0)
    for i = 1, STATE_TREE_HONG_ZHA_LINE_CAPACITY do
        self:SetHongZhaSyncValue(HONG_ZHA_LINE_NEXT_INDEX_KEYS[i], 0)
        self:SetHongZhaSyncValue(HONG_ZHA_LINE_NEXT_TIME_KEYS[i], 0)
    end
end

---@param index number
---@param centerX number
---@param centerY number
---@param centerZ number
---@param dirX number
---@param dirZ number
---@param now number
---@return nil
function XChar8112:StartStateTreeHongZhaLine(index, centerX, centerY, centerZ, dirX, dirZ, now)
    self:SetHongZhaSyncValue(HONG_ZHA_LINE_CENTER_X_KEYS[index], centerX)
    self:SetHongZhaSyncValue(HONG_ZHA_LINE_CENTER_Y_KEYS[index], centerY)
    self:SetHongZhaSyncValue(HONG_ZHA_LINE_CENTER_Z_KEYS[index], centerZ)
    self:SetHongZhaSyncValue(HONG_ZHA_LINE_DIR_X_KEYS[index], dirX)
    self:SetHongZhaSyncValue(HONG_ZHA_LINE_DIR_Z_KEYS[index], dirZ)
    self:SetHongZhaSyncValue(HONG_ZHA_LINE_NEXT_TIME_KEYS[index], now)
    self:SetHongZhaSyncValue(HONG_ZHA_LINE_NEXT_INDEX_KEYS[index], 1)
end

---由所属状态树的Tick推进，不用延迟回调，离开机制后不会遗留补发。
---@param now number
---@param owner number
---@return nil
function XChar8112:TickStateTreeHongZha(now, owner)
    if self._stateTreeHongZhaOwner ~= owner then
        return
    end
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:StopStateTreeHongZha(owner)
        return
    end
    self:TickHongZhaLines(now, 1, STATE_TREE_HONG_ZHA_LINE_CAPACITY)
end

---槽位1、2用于原点名/老鹰阵；3、4仅用于OD指定技能的X阵，互不覆盖。
---@param now number
---@param firstLine number
---@param lastLine number
---@return nil
function XChar8112:TickHongZhaLines(now, firstLine, lastLine)
    for i = firstLine, lastLine do
        local index = self[HONG_ZHA_LINE_NEXT_INDEX_KEYS[i]] or 0
        if index > 0 and index <= self._hongZhaPointCount and now >= (self[HONG_ZHA_LINE_NEXT_TIME_KEYS[i]] or 0) then
            local halfLength = self._hongZhaPointInterval * (self._hongZhaPointCount - 1) * 0.5
            local dirX, dirZ = self[HONG_ZHA_LINE_DIR_X_KEYS[i]], self[HONG_ZHA_LINE_DIR_Z_KEYS[i]]
            local positionX = self[HONG_ZHA_LINE_CENTER_X_KEYS[i]] - dirX * halfLength + dirX * self._hongZhaPointInterval * (index - 1)
            local positionY = self[HONG_ZHA_LINE_CENTER_Y_KEYS[i]]
            local positionZ = self[HONG_ZHA_LINE_CENTER_Z_KEYS[i]] - dirZ * halfLength + dirZ * self._hongZhaPointInterval * (index - 1)
            if self:LaunchHongZhaMissile(positionX, positionY, positionZ, true) then
                self:SetHongZhaSyncValue(HONG_ZHA_LINE_NEXT_INDEX_KEYS[i], index + 1)
            end
            -- 发射失败只重试当前点；卡帧后也不在一帧补齐整条线。
            self:SetHongZhaSyncValue(HONG_ZHA_LINE_NEXT_TIME_KEYS[i], now + self._hongZhaLaunchInterval)
        end
    end
end

---@param targetCount number
---@return nil
function XChar8112:BeginODHongZha(targetCount)
    if self._odHongZhaTargetCount == targetCount and (self._odHongZhaNextTime or 0) > 0 then
        return -- 同一OD技能组重选/换端不能重置10秒计时。
    end
    self._odHongZhaLastTickTime = false
    self:StopStateTreeHongZha()
    self:SetHongZhaSyncValue("_odHongZhaTargetCount", targetCount)
    self:SetHongZhaSyncValue("_odHongZhaNextTime", self._proxy:GetFightTime() + OD_HONG_ZHA_INTERVAL)
end

---@return nil
function XChar8112:EndODHongZha()
    self._odHongZhaLastTickTime = false
    self:SetHongZhaSyncValue("_odHongZhaTargetCount", 0)
    self:SetHongZhaSyncValue("_odHongZhaNextTime", 0)
    self:StopStateTreeHongZha(HONG_ZHA_OWNER_OD)
end

---@return nil
function XChar8112:TickODHongZha()
    local targetCount = self._odHongZhaTargetCount or 0
    if targetCount <= 0 and (self._odHongZhaNextTime or 0) <= 0 then
        return
    end
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:EndODHongZha()
        return
    end
    -- 启停以状态树OD技能组为准，不用组件瞬时OD枚举重复判定并永久清零。
    -- 机制/Break切换帧只暂停；真正离开OD组时由ExitTask调用EndODHongZha清理。
    if self._wrestle2Active or self._wrestle2ReturnPending or self._laoYingStateTreeActive or self._defenseStateTreeActive or self._normalBrokenStateTreeActive or self:GetOverDriveStateValue() == Break then
        return
    end
    local now = self._proxy:GetFightTime()
    if self._odHongZhaLastTickTime == now then
        return
    end
    self._odHongZhaLastTickTime = now
    if targetCount <= 0 then
        return -- 第一次OD不推进随机点名列阵。
    end
    self:TickStateTreeHongZha(now, HONG_ZHA_OWNER_OD)
    if now < (self._odHongZhaNextTime or 0) then
        return
    end
    local positionsX, positionsY, positionsZ = _odHongZhaPositionX, _odHongZhaPositionY, _odHongZhaPositionZ
    for key in pairs(positionsX) do
        positionsX[key], positionsY[key], positionsZ[key] = nil, nil, nil
    end
    for _, uuid in ipairs(self:GetAliveRandomTargetPlayers()) do
        local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(uuid)
        local index = #positionsX + 1
        positionsX[index], positionsY[index], positionsZ[index] = positionX, positionY, positionZ
    end
    -- 每次从当前存活名单无放回抽取；不足两人就按实际存活人数。
    local count = min(targetCount, #positionsX, STATE_TREE_HONG_ZHA_LINE_CAPACITY)
    if count == 0 then
        -- 玩家列表或位置尚未就绪时短间隔重试，不再空等10秒。
        local retryInterval = 0.5
        self:SetHongZhaSyncValue("_odHongZhaNextTime", now + retryInterval)
        return
    end
    self:SetHongZhaSyncValue("_odHongZhaNextTime", now + OD_HONG_ZHA_INTERVAL)
    self:StopStateTreeHongZha(HONG_ZHA_OWNER_OD)
    self:SetHongZhaSyncValue("_stateTreeHongZhaOwner", HONG_ZHA_OWNER_OD)
    for i = 1, count do
        local index = self._proxy:Random(1, #positionsX)
        local positionX, positionY, positionZ = remove(positionsX, index), remove(positionsY, index), remove(positionsZ, index)
        local centerX, centerY, centerZ = self:GetRandomOffsetPosition(positionX, positionY, positionZ, OD_HONG_ZHA_TARGET_OFFSET, OD_HONG_ZHA_TARGET_OFFSET)
        local angle = rad(self._proxy:Random(0, 359))
        self:StartStateTreeHongZhaLine(i, centerX, centerY, centerZ, cos(angle), sin(angle), now)
    end
    self:TickStateTreeHongZha(now, HONG_ZHA_OWNER_OD)
end

---后跳结束、8112028实际开始时取BOSS位置和朝向；同一轮动作重试不重复生成。
---@param round number
---@return nil
function XChar8112:BeginLaoYingHongZha(round)
    if not self._laoYingStateTreeActive or not round or round <= 0 or self._laoYingHongZhaRound == round then
        return
    end
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local frontX, _, frontZ = self._proxy:GetNpcOffsetPositionByFacingOptimise(self._uuid, 0, 0, 0, 1)
    local dx, dz = frontX - positionX, frontZ - positionZ
    local length = sqrt(dx * dx + dz * dz)
    if length <= 0 then
        return
    end
    dx, dz = dx / length, dz / length
    local centerX, centerY, centerZ = positionX + dx * LAO_YING_HONG_ZHA_CENTER_DISTANCE, positionY, positionZ + dz * LAO_YING_HONG_ZHA_CENTER_DISTANCE
    local now, diagonalScale = self._proxy:GetFightTime(), sqrt(0.5)
    self:StopStateTreeHongZha()
    self:SetHongZhaSyncValue("_laoYingHongZhaRound", round)
    self:SetHongZhaSyncValue("_stateTreeHongZhaOwner", HONG_ZHA_OWNER_LAO_YING)
    for i = 1, 2 do
        local side = i == 1 and -1 or 1
        self:StartStateTreeHongZhaLine(i, centerX, centerY, centerZ, (dx + side * dz) * diagonalScale, (dz - side * dx) * diagonalScale, now)
    end
    self:TickStateTreeHongZha(now, HONG_ZHA_OWNER_LAO_YING)
end

---同步本轮点名名单和游标；换端时由怪物基类恢复，不在ScriptInit重新排队。
---@param varName string
---@param value any
---@return nil
function XChar8112:SetDefenseMissileSyncValue(varName, value)
    self[varName] = value
    self:MonsterSubSetVarSyncValue(varName, value)
end

---进入防御按存活人数建立不重复的名单：单人一次、双人随机两次、三人三次。
---@return nil
function XChar8112:BeginDefenseMissiles()
    local context = self:GetSequenceContext()
    -- 父状态会在换端时重新Enter；惩罚/破韧已经停止的点名不能因此再次初始化。
    if self._defenseMissileActive or context and context.Blackboard:GetInt(DEFENSE_TERMINAL_STAGE_KEY) ~= 0 then
        return
    end

    for _, varName in ipairs(DEFENSE_LAUNCHED_MISSILE_KEYS) do
        self:SetDefenseMissileSyncValue(varName, 0)
    end
    local players = self:GetAliveRandomTargetPlayers()
    local playerCount = min(DEFENSE_MISSILE_MAX_TARGET_COUNT, #players)
    if playerCount == 2 then
        local first = self._proxy:Random(1, playerCount)
        players[1], players[2] = players[first], players[3 - first]
    end
    for i = 1, DEFENSE_MISSILE_TARGET_CAPACITY do
        local targetUUID = 0
        if i <= playerCount then
            targetUUID = players[i]
        end
        self:SetDefenseMissileSyncValue("_defenseMissileTargetUUID" .. i, targetUUID)
    end
    self:SetDefenseMissileSyncValue("_defenseMissileTargetCount", playerCount)
    self:SetDefenseMissileSyncValue("_defenseMissileNextIndex", 1)
    self:SetDefenseMissileSyncValue("_defenseMissileNextTime", self._proxy:GetFightTime())
    self:SetDefenseMissileSyncValue("_defenseMissileActive", true)
    self:BeginDefenseHongZha()
end

---由防御父状态的Tick驱动，点名间隔10秒；退出机制后不会遗留下一发。
---@return nil
function XChar8112:TickDefenseMissiles()
    if not self._defenseMissileActive then
        return
    end
    local context = self:GetSequenceContext()
    if context and context.Blackboard:GetInt(DEFENSE_TERMINAL_STAGE_KEY) ~= 0 then
        -- 黑板和脚本变量分开恢复，收尾阶段优先兜底停发，不能先补射再被子状态清理。
        self:EndDefenseMissiles()
        return
    end
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:EndDefenseMissiles()
        return
    end

    local now = self._proxy:GetFightTime()
    -- X型阵有独立的0.2秒节拍，不受逐玩家点名的10秒间隔或人数影响。
    self:TickDefenseHongZha(now)
    if now < (self._defenseMissileNextTime or 0) then
        return
    end

    local index = self._defenseMissileNextIndex or 1
    if index > (self._defenseMissileTargetCount or 0) then
        return
    end
    local players, present = self:GetAliveRandomTargetPlayers()
    local targetUUID = self["_defenseMissileTargetUUID" .. index] or 0
    local candidates = _defenseMissileCandidates
    for key in pairs(candidates) do
        candidates[key] = nil
    end
    local targetEligible = false
    for _, uuid in ipairs(players) do
        local used = false
        for previousIndex = 1, index - 1 do
            if uuid == self["_defenseMissileTargetUUID" .. previousIndex] then
                used = true
                break
            end
        end
        if not used then
            candidates[#candidates + 1] = uuid
            if uuid == targetUUID then
                targetEligible = true
            end
        end
    end
    if not present[targetUUID] or not targetEligible then
        -- 目标死亡/退出或已被提前点过时，改点尚未点过的存活角色。
        targetUUID = #candidates > 0 and candidates[self._proxy:Random(1, #candidates)] or 0
        self:SetDefenseMissileSyncValue("_defenseMissileTargetUUID" .. index, targetUUID)
    end
    if targetUUID == 0 then
        -- 没有未点过的存活玩家只跳过当前轮；下一轮到时重新检查，不重复点已发射目标。
        self:SetDefenseMissileSyncValue("_defenseMissileNextIndex", index + 1)
        self:SetDefenseMissileSyncValue("_defenseMissileNextTime", now + DEFENSE_MISSILE_INTERVAL)
        return
    end
    local launched, missileUUID = self._proxy:LaunchMissile(self._uuid, targetUUID, DEFENSE_MISSILE_ID, DEFENSE_MISSILE_ID, 1)
    if launched then
        self:SetDefenseMissileSyncValue(DEFENSE_LAUNCHED_MISSILE_KEYS[index], missileUUID)
        self:SetDefenseMissileSyncValue("_defenseMissileNextIndex", index + 1)
        -- 从本次实际发射计时，不因卡帧或换端在一帧补射多名玩家。
        self:SetDefenseMissileSyncValue("_defenseMissileNextTime", now + DEFENSE_MISSILE_INTERVAL)
    else
        -- 发射失败不消耗轮次；短间隔重试时仍先复查目标存活状态。
        local retryInterval = 0.5
        self:SetDefenseMissileSyncValue("_defenseMissileNextTime", now + retryInterval)
    end
end

---停止点名和X型阵；只有防御破韧才清掉本轮已发射的81120001。
---@param destroyLaunched boolean|nil
---@return nil
function XChar8112:EndDefenseMissiles(destroyLaunched)
    self:SetDefenseMissileSyncValue("_defenseMissileActive", false)
    self:SetDefenseMissileSyncValue("_defenseMissileTargetCount", 0)
    self:SetDefenseMissileSyncValue("_defenseMissileNextIndex", 1)
    self:SetDefenseMissileSyncValue("_defenseMissileNextTime", 0)
    self:SetDefenseMissileSyncValue("_defenseHongZhaNextIndex", 0)
    self:SetDefenseMissileSyncValue("_defenseHongZhaNextTime", 0)
    if destroyLaunched then
        for _, varName in ipairs(DEFENSE_LAUNCHED_MISSILE_KEYS) do
            local missileUUID = self[varName] or 0
            if missileUUID > 0 then
                self:SetDefenseMissileSyncValue(varName, 0)
                self._proxy:DestroyMissileByUUID(missileUUID)
            end
        end
    end
end

---进入防御时固定BOSS前方7米为中心；之后BOSS转身或移动都不改变本轮阵形。

---@return nil
function XChar8112:BeginDefenseHongZha()
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    local bossPositionX, bossPositionY, bossPositionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local frontPositionX, _, frontPositionZ = self._proxy:GetNpcOffsetPositionByFacingOptimise(self._uuid, 0, 0, 0, 1)

    local forwardX = frontPositionX - bossPositionX
    local forwardZ = frontPositionZ - bossPositionZ
    local length = sqrt(forwardX * forwardX + forwardZ * forwardZ)
    if length <= 0 then
        return
    end
    forwardX = forwardX / length
    forwardZ = forwardZ / length

    self:SetDefenseMissileSyncValue("_defenseHongZhaCenterX", bossPositionX + forwardX * DEFENSE_HONG_ZHA_CENTER_DISTANCE)
    self:SetDefenseMissileSyncValue("_defenseHongZhaCenterY", bossPositionY)
    self:SetDefenseMissileSyncValue("_defenseHongZhaCenterZ", bossPositionZ + forwardZ * DEFENSE_HONG_ZHA_CENTER_DISTANCE)
    self:SetDefenseMissileSyncValue("_defenseHongZhaForwardX", forwardX)
    self:SetDefenseMissileSyncValue("_defenseHongZhaForwardZ", forwardZ)
    self:SetDefenseMissileSyncValue("_defenseHongZhaNextTime", self._proxy:GetFightTime())
    self:SetDefenseMissileSyncValue("_defenseHongZhaNextIndex", 1)
end

---复用原线列的点距、数量、子弹；左右45度的两条线同时逐点推进，合成一个X。
---由状态树Tick驱动，不注册延迟回调；防御退出/破韧/惩罚后不再补发剩余点位。
---@param now number
---@return nil
function XChar8112:TickDefenseHongZha(now)
    local index = self._defenseHongZhaNextIndex or 0
    if not self._defenseMissileActive or not self._stateTreeAiEnabled or index <= 0 or index > self._hongZhaPointCount or now < (self._defenseHongZhaNextTime or 0) then
        return
    end

    local centerX, centerY, centerZ = self._defenseHongZhaCenterX, self._defenseHongZhaCenterY, self._defenseHongZhaCenterZ
    local forwardX = self._defenseHongZhaForwardX
    local forwardZ = self._defenseHongZhaForwardZ
    local diagonalScale = sqrt(0.5)
    for side = -1, 1, 2 do
        local dirX = (forwardX + side * forwardZ) * diagonalScale
        local dirZ = (forwardZ - side * forwardX) * diagonalScale
        local halfLength = self._hongZhaPointInterval * (self._hongZhaPointCount - 1) * 0.5
        local positionX = centerX - dirX * halfLength + dirX * self._hongZhaPointInterval * (index - 1)
        local positionZ = centerZ - dirZ * halfLength + dirZ * self._hongZhaPointInterval * (index - 1)
        self:LaunchHongZhaMissile(positionX, centerY, positionZ)
    end

    self:SetDefenseMissileSyncValue("_defenseHongZhaNextIndex", index + 1)
    self:SetDefenseMissileSyncValue("_defenseHongZhaNextTime", now + self._hongZhaLaunchInterval)
end

---同时更新 8112 本地字段与 XRelinkMonsterBase 子类同步黑板。
---@param varName string
---@param value number
---@return nil
function XChar8112:SetInitialThreatSyncValue(varName, value)
    self[varName] = value
    self:MonsterSubSetVarSyncValue(varName, value)
end

---把已添加初始仇恨的玩家 UUID 写入固定同步槽位。
---@return nil
function XChar8112:SyncInitialThreatTargets()
    self:SetInitialThreatSyncValue("_initialThreatTargetCount", #self._initialThreatTargetUUIDs)
    for i = 1, INITIAL_THREAT_TARGET_CAPACITY do
        self:SetInitialThreatSyncValue("_initialThreatTargetUUID" .. i, self._initialThreatTargetUUIDs[i] or 0)
    end
end

---记录一个已经成功进入 8112 仇恨列表的玩家。
---@param playerUUID number
---@return nil
function XChar8112:RememberInitialThreatTarget(playerUUID)
    if self._initialThreatTargets[playerUUID] == true then
        return
    end

    self._initialThreatTargets[playerUUID] = true
    if #self._initialThreatTargetUUIDs < INITIAL_THREAT_TARGET_CAPACITY then
        self._initialThreatTargetUUIDs[#self._initialThreatTargetUUIDs + 1] = playerUUID
        self:SyncInitialThreatTargets()
    end
end

---首次入场增加 10～15 随机仇恨；被清出列表的老目标只补 1 点。
---AddThreat 在 NPC 或玩家尚未完全就绪时可能静默失败，
---因此必须用 CheckNpcInThreatList 确认成功后才记录，失败时由后续玩家事件重试。
---@param playerUUID number
---@return boolean
function XChar8112:TryAddInitialThreatToPlayer(playerUUID)
    if type(playerUUID) ~= "number" or playerUUID <= 0 or not self._proxy:CheckActorExist(playerUUID) or self._proxy:IsNpcDead(playerUUID) or self._proxy:CheckNpcIsDisconnect(playerUUID) then
        return false
    end

    if self._proxy:CheckNpcInThreatList(self._uuid, playerUUID) then
        self:RememberInitialThreatTarget(playerUUID)
        return true
    end

    local initialThreatMin = 10
    local initialThreatMax = 15
    local threat = self._initialThreatTargets[playerUUID] == true and 1 or self._proxy:Random(initialThreatMin, initialThreatMax)
    self._proxy:AddThreat(self._uuid, playerUUID, 0, threat)

    if self._proxy:CheckNpcInThreatList(self._uuid, playerUUID) then
        self:RememberInitialThreatTarget(playerUUID)
        return true
    end
    return false
end

---为当前可战斗玩家补充缺失的仇恨：首次入场 10～15，列表清空后 1 点。
---初始化时玩家列表为空不会结束流程；晚生成玩家由 NpcLoadComplete 事件添加。
---已在列表的玩家不重复叠加；死亡或断线目标不重新拉入列表。

---@return nil
function XChar8112:TryAddInitialThreatToPlayers()
    if not self._stateTreeAiEnabled and not self._laoYingStateTreeActive then
        return
    end

    self.PlayUUID = self._proxy:GetPlayerNpcList()
    for i = 1, #self.PlayUUID do
        self:TryAddInitialThreatToPlayer(self.PlayUUID[i])
    end
end

---新旧老鹰沿用原弹刀规则，普通技能才执行位置校验和轻重差分。

---@return boolean
function XChar8112:IsEagleCounterActive()
    return self._newEagleActive or self._laoYingStateTreeActive
end

---@param counterNpcUUID number
---@return boolean
function XChar8112:CanAcceptNormalCounter(counterNpcUUID)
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

---普通弹刀不排队；现有通知Buff和当前动作覆盖换端后本地标记尚未恢复的情况。
---@return boolean
function XChar8112:IsNormalCounterPendingOrPlaying()
    if self._counterHitFeedbackTargetUUID > 0 or self._counterHitFeedbackActionStarted then
        return true
    end
    local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    return success and actionId == 8112018 or self._proxy:CheckBuffByKind(self._uuid, COUNTER_INTERRUPT_MAGIC_ID)
end

---8112018实际起播时给弹刀者加反馈；起播事件直接确认动作，不用CastId作发送前置。
---@return boolean
function XChar8112:TryPlayCounterHitFeedback()
    local targetUUID = self._counterHitFeedbackTargetUUID or 0
    if targetUUID <= 0 then
        return false
    end
    if not self._proxy:CheckActorExist(targetUUID) then
        self._counterHitFeedbackTargetUUID = 0
        return false
    end
    if not self._counterHitFeedbackActionStarted then
        -- 兼容状态树先起播、弹刀成功确认后到达，以及热加载时遗漏起播通知。
        local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if not success or actionId ~= 8112018 then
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
    self._proxy:ApplyMagic(self._uuid, targetUUID, 81120029, 1, 0, 0) -- 拉近镜头。
    self._proxy:ApplyMagic(self._uuid, targetUUID, 81120030, 1, 0, 0) -- 震屏。
    self._proxy:ApplyMagic(self._uuid, targetUUID, 81120031, 1, 0, 0) -- 顿帧。
    self._proxy:ApplyMagic(self._uuid, targetUUID, 81120032, 1, 0, 0) -- 旋转镜头。
    if IsDebug then
        Debug(format("[8112CounterFeedback] ApplyMagic boss=%s player=%s magic=81120029/81120030/81120031/81120032", tostring(self._uuid), tostring(targetUUID)))
    end
    return true
end

---8112036节点进入/重试时检查随机目标；死亡或掉线即换人，不改变仇恨值或抢放动作。

---@return nil
function XChar8112:PrepareSkill36Target()
    if not self._skill36TargetActive then
        self:SetHongZhaSyncValue("_skill36PreviousTarget", self._proxy:GetFightTargetId(self._uuid))
        self:SetHongZhaSyncValue("_skill36TargetUUID", 0)
        self:SetHongZhaSyncValue("_skill36TargetActive", true)
    end
    -- 动作已经开始后不再重新点名；换端也沿用本次释放的目标。
    if (self._skill36TargetUUID or 0) > 0 and self._proxy:CheckNpcCurrentAction(self._uuid, 8112036) then
        return
    end
    local players, present = self:GetAliveRandomTargetPlayers()
    local target = self._skill36TargetUUID or 0
    if not present[target] then
        target = #players > 0 and players[self._proxy:Random(1, #players)] or 0
        self:SetHongZhaSyncValue("_skill36TargetUUID", target)
    end
    if target > 0 then
        if self._proxy:GetFightTargetId(self._uuid) ~= target then
            self._proxy:SetFightTarget(self._uuid, target)
        end
    else
        self._proxy:RemoveFightTarget(self._uuid)
    end
end

---@return nil
function XChar8112:FinishSkill36Target()
    if not self._skill36TargetActive then
        return
    end
    -- 只还原本任务设置的FightTarget，不覆盖其他机制已经接管的目标。
    if self._proxy:GetFightTargetId(self._uuid) == (self._skill36TargetUUID or 0) then
        local previous = self._skill36PreviousTarget or 0
        if self:IsAliveRandomTarget(previous) then
            self._proxy:SetFightTarget(self._uuid, previous)
        else
            self._proxy:RemoveFightTarget(self._uuid)
        end
    end
    self:SetHongZhaSyncValue("_skill36TargetActive", false)
    self:SetHongZhaSyncValue("_skill36TargetUUID", 0)
    self:SetHongZhaSyncValue("_skill36PreviousTarget", 0)
end

---Buff收到时立即发布；暂停或换端尚无上下文时，由Root任务在恢复后补写。
---@return nil
function XChar8112:PublishReturnToCenter()
    if self._leavingControl then
        return
    end
    local context = self:GetSequenceContext()
    if context and self:WriteCombatBlackboard(context, "回到场中", self._returnToCenterPending, BLACKBOARD_KIND_BOOL) then
        self._returnToCenterNeedsPublish = false
    end
end

---消费回场开关并移除触发标记，不重置独立的回场冷却。
---@return nil
function XChar8112:ConsumeReturnToCenter()
    if not self._returnToCenterPending then
        return
    end
    self:SetHongZhaSyncValue("_returnToCenterPending", false)
    self._returnToCenterNeedsPublish = true
    self:PublishReturnToCenter()
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 81120051, 0)
end

---起手留存本次动作的实体目标落点；原生记录缺失时不重新索敌或追踪玩家。
---@param skillActionId number
---@return nil
function XChar8112:CaptureRecordedTargetStartPosition(skillActionId)
    local npc = self._proxy.Level:GetActor(self._uuid)
    local action = npc and npc.SkillActionComponent and npc.SkillActionComponent.CurrentSkillAction
    if not npc or not npc.IsLocalControl or not action or action.Id ~= skillActionId or action.AbortCache then
        return
    end
    local target = action.UnifiedTarget
    if target and target.TargetType ~= CS.StatusSyncFight.EUnifiedTargetType.Position and target.IsValid then
        self._recordedTargetStartAction = action
        self._recordedTargetStartCastId = action.CastId
        self._recordedTargetStartPosition = target.Position
    end
end

---8112036/8112047共用原1.12秒移动帧：定点取施放坐标，实体优先取81123605记录。
---@param skillActionId number
---@return nil
function XChar8112:BeginRecordedTargetMove(skillActionId)
    local npc = self._proxy.Level:GetActor(self._uuid)
    local action = npc and npc.SkillActionComponent and npc.SkillActionComponent.CurrentSkillAction
    if not npc or not npc.IsLocalControl or not action or action.Id ~= skillActionId or action.AbortCache then
        return
    end
    if self._recordedTargetMoveAction == action and self._recordedTargetMoveCastId == action.CastId then
        return
    end
    local target = action.UnifiedTarget
    local isPositionTarget = target ~= nil and target.TargetType == CS.StatusSyncFight.EUnifiedTargetType.Position
    local found, landingPosition
    if isPositionTarget then
        -- 引擎不为定点施放写入RecordTargetPos。
        landingPosition = target.Position
    else
        found, landingPosition = action:TryGetRecoverTargetPos(RECORDED_TARGET_MOVE_RECORD_ID)
        if not found then
            landingPosition = self._recordedTargetStartAction == action and self._recordedTargetStartCastId == action.CastId
                and self._recordedTargetStartPosition or false
        end
    end
    self:StopRecordedTargetMove()
    if not landingPosition then
        Warning(format("[8112RecordedTargetMove] 缺少落点，跳过本次移动。action=%d cast=%d", skillActionId, action.CastId))
        return
    end
    self._recordedTargetMoveAction = action
    self._recordedTargetMoveCastId = action.CastId
    self._recordedTargetMovePosition = landingPosition
    self._recordedTargetMoveSnapToPosition = isPositionTarget and skillActionId == SKILL36_ACTION_ID and self._returnToCenterActive
    self._recordedTargetMoveRemaining = RECORDED_TARGET_MOVE_DURATION
    if not self._recordedTargetMoveCallback then
        -- 回调只创建一次并由当前NPC持有，使用动作原生缩放后的delta以跟随时停和变速。
        self._recordedTargetMoveCallback = function(deltaTime)
            self:TickRecordedTargetMove(deltaTime)
        end
    end
    action:AddSkillFunc(self._recordedTargetMoveCallback)
end

---每帧将正向位移限制到剩余XZ距离，不再变更已选定的落点。
---@param deltaTime number
---@return nil
function XChar8112:TickRecordedTargetMove(deltaTime)
    local action = self._recordedTargetMoveAction
    if not action or action.CastId ~= self._recordedTargetMoveCastId or action.Id ~= SKILL36_ACTION_ID and action.Id ~= SKILL47_ACTION_ID or action.AbortCache
        or not action.Npc.IsLocalControl or self._deathBehaviorStopped or self._recordedTargetMoveRemaining <= 0 then
        self:StopRecordedTargetMove()
        return
    end
    if deltaTime <= 0 then
        return
    end
    local recordedPosition = self._recordedTargetMovePosition
    local npcPosition = action.Npc.Position
    local offsetX = recordedPosition.x - npcPosition.x
    local offsetZ = recordedPosition.z - npcPosition.z
    if self._recordedTargetMoveSnapToPosition and deltaTime >= self._recordedTargetMoveRemaining then
        -- 移动有碰撞；最后一帧校准高度和坐标，确保卡在边界时也能回到指定点。
        self._proxy:SetNpcPositionOptimise(self._uuid, recordedPosition.x, recordedPosition.y, recordedPosition.z, false)
        self:StopRecordedTargetMove()
        return
    end
    local distance = sqrt(offsetX * offsetX + offsetZ * offsetZ)
    if distance > 0.000001 then
        local moveDistance = min(RECORDED_TARGET_MOVE_SPEED * deltaTime, distance)
        self._proxy:MoveNpcOptimise(self._uuid, offsetX / distance * moveDistance, 0, offsetZ / distance * moveDistance)
    end
    self._recordedTargetMoveRemaining = self._recordedTargetMoveRemaining - deltaTime
end

---正常退出、打断、换端或死亡都解除回调，不让池化动作复用后继续移动。
---@return nil
function XChar8112:StopRecordedTargetMove()
    local action = self._recordedTargetMoveAction
    if action and action.CastId == self._recordedTargetMoveCastId and self._recordedTargetMoveCallback then
        action:RemoveSkillFunc(self._recordedTargetMoveCallback)
    end
    self._recordedTargetStartAction = false
    self._recordedTargetStartCastId = -1
    self._recordedTargetStartPosition = false
    self._recordedTargetMoveAction = false
    self._recordedTargetMoveCastId = -1
    self._recordedTargetMovePosition = false
    self._recordedTargetMoveSnapToPosition = false
    self._recordedTargetMoveRemaining = 0
    self._recordedTargetMoveCallback = self._recordedTargetMoveCallback or false
end

---@param comboKey number
---@param actionId number
---@return nil
function XChar8112:BeginODComboAim(comboKey, actionId)
    self:ReleaseODComboAim()
    local context = self:GetSequenceContext()
    local replayingOpening = context and context.Blackboard:GetInt(SEQUENCE_REPLAY_STATE) == comboKey
    if self._odComboKey ~= comboKey or actionId == 8112022 and not replayingOpening then
        self:SetHongZhaSyncValue("_odComboKey", comboKey)
        self:SetHongZhaSyncValue("_odComboTargetUUID", 0)
    end
    self._odComboAimActionId = actionId
    self:SetHongZhaSyncValue("_odComboAimPreviousUUID", self._proxy:GetFightTargetId(self._uuid))
    if actionId == 8112022 then
        -- 首段预告在状态树动作任务之前挂上；组合后续动作仍用同一目标。
        self:SetHongZhaSyncValue("_odComboAimLinkUntil", self._proxy:GetFightTime() + 3)
    end
    self:RefreshODComboAim()
end

---@return nil
function XChar8112:RefreshODComboAim()
    if self._odComboAimActionId == nil or self._odComboAimActionId == 0 then
        return
    end
    if self._odComboAimActionStarted and self._odComboAimLinkUntil <= 0 then
        return
    end
    local target = self._odComboTargetUUID
    local valid = self:IsAliveRandomTarget(target)
    if not self._odComboAimActionStarted then
        if not valid then
            local maxTarget = self._proxy:GetMaxThreatNpc(self._uuid)
            local minTarget = self._proxy:GetMinThreatNpc(self._uuid)
            local maxValid = self:IsAliveRandomTarget(maxTarget)
            local minValid = self:IsAliveRandomTarget(minTarget)
            if maxValid and minValid and maxTarget ~= minTarget then
                target = self._proxy:Random(1, 2) == 1 and maxTarget or minTarget
            elseif maxValid then
                target = maxTarget
            elseif minValid then
                target = minTarget
            else
                local players = self:GetAliveRandomTargetPlayers()
                target = players[1] or 0
            end
            valid = target > 0
            if target ~= self._odComboTargetUUID then
                self:SetHongZhaSyncValue("_odComboTargetUUID", target)
            end
        end
        local current = self._proxy:GetFightTargetId(self._uuid)
        if current ~= target then
            if valid then
                self._proxy:SetFightTarget(self._uuid, target)
            else
                self._proxy:RemoveFightTarget(self._uuid)
            end
        end
    end
    local id = self._odComboAimLinkId
    local show = valid and self._proxy:GetFightTime() < self._odComboAimLinkUntil
    if id > 0 and (not show or self._odComboAimTargetUUID ~= target or not self._proxy:CheckLink(id)) then
        self._proxy:RemoveLink(self._uuid, id)
        self:SetHongZhaSyncValue("_odComboAimLinkId", 0)
        id = 0
    end
    if self._odComboAimTargetUUID ~= target then
        self:SetHongZhaSyncValue("_odComboAimTargetUUID", target)
    end
    if show and id == 0 then
        id = self._proxy:AddLink(self._uuid, self._uuid, target, "HitCase", "HitCase", "FxRelinkLianxianDianming02", true)
        self:SetHongZhaSyncValue("_odComboAimLinkId", id or 0)
    end
end

---@return nil
function XChar8112:ReleaseODComboAim()
    local id = self._odComboAimLinkId or 0
    if id > 0 then
        self._proxy:RemoveLink(self._uuid, id)
    end
    local target = self._odComboAimTargetUUID or 0
    if (self._odComboAimActionId and self._odComboAimActionId > 0 or target > 0)
        and not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid) and self._proxy:GetFightTargetId(self._uuid) == target then
        local previous = self._odComboAimPreviousUUID or 0
        if self:IsAliveRandomTarget(previous) then
            self._proxy:SetFightTarget(self._uuid, previous)
        else
            self._proxy:RemoveFightTarget(self._uuid)
        end
    end
    self._odComboAimActionId = 0
    self._odComboAimActionStarted = false
    self:SetHongZhaSyncValue("_odComboAimTargetUUID", 0)
    self:SetHongZhaSyncValue("_odComboAimPreviousUUID", 0)
    self:SetHongZhaSyncValue("_odComboAimLinkId", 0)
    self:SetHongZhaSyncValue("_odComboAimLinkUntil", 0)
end

---@param config table
---@return nil
function XChar8112:ClearSkillTargetLink(config)
    local id = self[config.ID_KEY] or 0
    if id > 0 then
        self._proxy:RemoveLink(self._uuid, id)
    end
    self:SetHongZhaSyncValue(config.ID_KEY, 0)
    self:SetHongZhaSyncValue(config.TARGET_UUID_KEY, 0)
    self:SetHongZhaSyncValue(config.END_TIME_KEY, 0)
end

---@param resetCast boolean
---@return nil
function XChar8112:ClearInterruptedSkillLinks(resetCast)
    for _, config in pairs(SKILL_TARGET_LINKS) do
        if config.CLEAR_ON_EXIT then
            self:ClearSkillTargetLink(config)
            if resetCast then
                self:SetHongZhaSyncValue(config.CAST_ID_KEY, -1)
            end
        end
    end
end

---@param actionId number
---@param targetUUID number
---@return nil
function XChar8112:BeginSkillTargetLink(actionId, targetUUID)
    local config = SKILL_TARGET_LINKS[actionId]
    if not config then
        return
    end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid)
    if self[config.CAST_ID_KEY] == castId then
        return
    end
    self:ClearSkillTargetLink(config)
    self:SetHongZhaSyncValue(config.CAST_ID_KEY, castId)
    -- 使用动作成功事件携带的实际目标；不能重新随机，否则特效与技能可能指向不同玩家。
    if not targetUUID or targetUUID <= 0 or not self._proxy:CheckActorExist(targetUUID) then
        return
    end
    self:SetHongZhaSyncValue(config.TARGET_UUID_KEY, targetUUID)
    self:SetHongZhaSyncValue(config.END_TIME_KEY, self._proxy:GetFightTime() + config.DURATION)
    self:UpdateSkillTargetLinks()
end

---@return nil
function XChar8112:UpdateSkillTargetLinks()
    local now = self._proxy:GetFightTime()
    for actionId, config in pairs(SKILL_TARGET_LINKS) do
        local endTime = self[config.END_TIME_KEY] or 0
        if endTime > 0 then
            local target = self[config.TARGET_UUID_KEY] or 0
            local castEnded = config.CLEAR_ON_EXIT and (not self._proxy:CheckNpcCurrentAction(self._uuid, actionId) or self._proxy:GetNpcSkillActionCastId(self._uuid) ~= self[config.CAST_ID_KEY])
            if castEnded or now >= endTime or not self:IsAliveRandomTarget(target) then
                self:ClearSkillTargetLink(config)
            else
                local id = self[config.ID_KEY] or 0
                if id <= 0 or not self._proxy:CheckLink(id) then
                    if id > 0 then
                        self._proxy:RemoveLink(self._uuid, id)
                    end
                    id = self._proxy:AddLink(self._uuid, self._uuid, target, "HitCase", "HitCase", config.EFFECT, true)
                    self:SetHongZhaSyncValue(config.ID_KEY, id or 0)
                end
            end
        end
    end
end

---新旧老鹰和防御共用免疫：仅最后一个机制退出时移除，换端按已有同步标记补回。
---@param forceRebind boolean|nil 首次换端Update重建，之后不重复叠加。
---@return nil
function XChar8112:RefreshMechanismParalysisImmunity(forceRebind)
    local active = not self._deathBehaviorStopped and not self._proxy:IsNpcDead(self._uuid) and (self._newEagleActive or self._laoYingStateTreeActive or self._defenseStateTreeActive)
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

---只清理本BOSS的机制；不调用正常机制结束函数，避免死亡后恢复目标或施加解锁Buff。
---@return nil
function XChar8112:StopDeathBehaviors()
    if self._deathBehaviorStopped then
        return
    end
    self._deathBehaviorStopped = true
    self:ClearRank3SelfLinks()
    self._birthArmorCheckPending = false
    self._newEagleHandoverPending = false
    self:SetHongZhaSyncValue("_newEagleODSource", 0)
    self:StopRecordedTargetMove()
    self:ReleaseDefensePenaltyLocks()
    self:RefreshMechanismParalysisImmunity()
    self:ClearNonTParry()
    self:SetHongZhaSyncValue("_wrestle2RewardTime", -1)
    self._stateTreeAiEnabled = false
    if self.isAiOpen ~= false then
        self:SetAiActive(false)
    end
    self:FinishWrestle2()
    self:EndDefenseMissiles()
    self:EndODHongZha()
    self:ReleaseODComboAim()
    self:StopStateTreeHongZha()
    self:ClearNewEagleLinks()
    self:ClearLaoYingLink()
    for _, config in pairs(SKILL_TARGET_LINKS) do
        self:ClearSkillTargetLink(config)
    end
    for _, name in ipairs(STOP_DEATH_BEHAVIORS_VALUES_7) do
        self:SetHongZhaSyncValue(name, false)
    end
    self._counterEagleFeedbackPending = false
    self._counterHitFeedbackTargetUUID = 0
    self._counterHitFeedbackActionStarted = false
    self._counterHitFeedbackDelivered = false
    self._proxy:HideMechanismBar(DEFENSE_MECHANISM_BAR_ID)
    self._proxy:HideMechanismBar(LAO_YING_MECHANISM_BAR_ID)
    self._sequenceActionWatch = false
    self._sequenceExitedState = false
    self._proxy:CanceAllPlayerBreakResilienceLockTarget()
    -- 即便死在角力申请的暂停窗口，也恢复监听供独立死亡叶接管。
    local npc = self._proxy.Level:GetActor(self._uuid)
    local tree = npc and npc.StateTreeComponent
    if npc and npc.IsLocalControl and tree and tree.IsPaused then
        tree:ResumeTree()
    end
end

---防御超时惩罚禁止破韧并锁削韧；只记录本流程新添加的锁。
---@return nil
function XChar8112:EnsureDefensePenaltyLocks()
    local mask = self._defensePenaltyOwnedLocks or 0
    if not self._proxy:CheckBuffByKind(self._uuid, 1000467) then
        if mask % 2 == 0 then
            mask = mask + 1
        end
        self:SetHongZhaSyncValue("_defensePenaltyOwnedLocks", mask)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
    end
    if not self._proxy:CheckBuffByKind(self._uuid, 1000469) then
        if mask < 2 then
            mask = mask + 2
        end
        self:SetHongZhaSyncValue("_defensePenaltyOwnedLocks", mask)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000469, 1, 0, 0)
    end
end

---技能正常完成、被其他流程接管或回到正式技能时释放；不移除其他机制独立持有的锁。
---@return nil
function XChar8112:ReleaseDefensePenaltyLocks()
    local mask = self._defensePenaltyOwnedLocks or 0
    if mask == 0 then
        return
    end
    self:SetHongZhaSyncValue("_defensePenaltyOwnedLocks", 0)
    if mask % 2 == 1 then
        self:ReleaseMechanismLock(1000467, 1000468)
    end
    if mask >= 2 then
        self:ReleaseMechanismLock(1000469, 1000470)
    end
end

---只在8112015实际播放期间续锁；等目标、换端清理和意外中断都不能持锁。
---@return nil
function XChar8112:RefreshDefensePenaltyLocks()
    local context = self:GetSequenceContext()
    if not context then
        return
    end
    local watch = self._defenseActionWatch
    if watch and watch.ActionId == 8112015 and not watch.ExitStatus
        and self._proxy:CheckNpcCurrentAction(self._uuid, 8112015) then
        self:EnsureDefensePenaltyLocks()
    else
        self:ReleaseDefensePenaltyLocks()
    end
end

---两次OD进入共用8112011：仅获取当前未被其他机制持有的锁，不重置原有锁。
---@return nil
function XChar8112:BeginOdEnterProtection()
    if not self._proxy:CheckBuffByKind(self._uuid, 1000467) then
        self:SetHongZhaSyncValue("_odEnterBrokenLockOwned", true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1, 0, 0)
    end
    if not self._proxy:CheckBuffByKind(self._uuid, 1000469) then
        self:SetHongZhaSyncValue("_odEnterGaugeLockOwned", true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000469, 1, 0, 0)
    end
end

---正常结束或被其他流程中断都成对释放；已交接给老鹰的破韧锁由老鹰负责解除。
---@return nil
function XChar8112:EndOdEnterProtection()
    local releaseBroken = self._odEnterBrokenLockOwned
    local releaseGauge = self._odEnterGaugeLockOwned
    self:SetHongZhaSyncValue("_odEnterBrokenLockOwned", false)
    self:SetHongZhaSyncValue("_odEnterGaugeLockOwned", false)
    if releaseBroken and not self._newEagleActive and not self._laoYingStateTreeActive then
        self:ReleaseMechanismLock(1000467, 1000468)
    end
    if releaseGauge then
        self:ReleaseMechanismLock(1000469, 1000470)
    end
end

---取得B点、朝A点的方向和有效点数，调用方按相同公式逐点计算。
---@param npcUUID number
---@param pointAX number
---@param pointAZ number
---@param angleDegree number
---@param forwardDistance number
---@param interval number
---@param count number
---@return number, number, number, number, number, number
function XChar8112:GetHongZhaLineFromFrontToA(npcUUID, pointAX, pointAZ, angleDegree, forwardDistance, interval, count)
    if forwardDistance < 0 or interval <= 0 or count <= 0 then
        return 0, 0, 0, 0, 0, 0
    end
    local pointBX, pointBY, pointBZ = self._proxy:GetNpcOffsetPositionByFacingOptimise(npcUUID, 0, angleDegree, 0, forwardDistance)
    local offsetX = pointAX - pointBX
    local offsetZ = pointAZ - pointBZ
    local distance = sqrt(offsetX * offsetX + offsetZ * offsetZ)
    if distance <= 0 then
        return pointBX, pointBY, pointBZ, 0, 0, 1
    end
    return pointBX, pointBY, pointBZ, offsetX / distance, offsetZ / distance, count
end

---在指定位置生成轰炸子弹
---@param positionX number
---@param positionY number
---@param positionZ number
---@param fromStateTree boolean|nil
---@return boolean
function XChar8112:LaunchHongZhaMissile(positionX, positionY, positionZ, fromStateTree)
    if self._deathBehaviorStopped or self._proxy:IsNpcDead(self._uuid) then
        return false
    end
    -- AI 被中途关闭后，已经排队的延时回调也不再生成子弹。
    -- 状态树队列已由所属分支控制；老鹰机制允许在AI关闭时独立运行。
    if not fromStateTree and not self._stateTreeAiEnabled then
        return false
    end

    local launched = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 81121101, 81121100, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)

    if not fromStateTree then
        if IsDebug then
            Warning(format("(%.3f,%.3f,%.3f)", positionX, positionY, positionZ))
        end
    end
    return launched
end

---在XZ平面上，将目标点向随机方向偏移指定距离。
---@param originX number
---@param originY number
---@param originZ number
---@param minDistance number
---@param maxDistance number
---@return number, number, number
function XChar8112:GetRandomOffsetPosition(originX, originY, originZ, minDistance, maxDistance)
    minDistance = max(minDistance or 0, 0)
    maxDistance = max(maxDistance or 0, minDistance)
    if maxDistance <= 0 then
        return originX, originY, originZ
    end
    local randomAngle = rad(self._proxy:Random(0, 360))
    local offsetDistance = self._proxy:RandomFloat(minDistance, maxDistance)
    return originX + cos(randomAngle) * offsetDistance, originY, originZ + sin(randomAngle) * offsetDistance
end

---启动一次HongZha；每次技能帧事件触发都会独立执行

---@return nil
function XChar8112:TryStartHongZha()
    if not self._stateTreeAiEnabled then
        return
    end

    self._hongZhaAngle = self._proxy:Random(0, 360)

    self.PlayUUID = self._proxy:GetPlayerNpcList()
    local playerUUID = self.PlayUUID and self.PlayUUID[1]
    if not playerUUID or not self._proxy:CheckNpc(playerUUID) then
        return
    end

    local playerPositionX, playerPositionY, playerPositionZ = self._proxy:GetNpcPositionOptimise(playerUUID)

    local pointAX, _, pointAZ = self:GetRandomOffsetPosition(playerPositionX, playerPositionY, playerPositionZ, self._hongZhaTargetRandomOffsetMinDistance, self._hongZhaTargetRandomOffsetMaxDistance)
    local interval = self._hongZhaPointInterval
    local pointBX, pointBY, pointBZ, dirX, dirZ, pointCount = self:GetHongZhaLineFromFrontToA(playerUUID, pointAX, pointAZ, self._hongZhaAngle, self._hongZhaStartDistance, interval, self._hongZhaPointCount)

    -- B点立即生成子弹，后续回调各自捕获独立坐标，连续触发不会覆盖上一轮点位。
    for pointIndex = 0, pointCount - 1 do
        local i = pointIndex + 1
        local moveDistance = interval * pointIndex
        local launchX, launchY, launchZ = pointBX + dirX * moveDistance, pointBY, pointBZ + dirZ * moveDistance

        if i == 1 then
            self:LaunchHongZhaMissile(launchX, launchY, launchZ)
        else
            self._proxy:AddTimerTask(self._hongZhaLaunchInterval * (i - 1), function()
                self:LaunchHongZhaMissile(launchX, launchY, launchZ)
            end)
        end
    end
end

return XChar8112
