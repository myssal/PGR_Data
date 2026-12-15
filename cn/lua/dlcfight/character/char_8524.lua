--v34
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8524 : XHaru20MonsterBase
---@field _armorActive boolean
---@field _bornEffectPlayed boolean
---@field _breakFeedbackCallbacks table<number, fun()> 本怪物实例待执行的延迟表现。
---@field _breakFeedbackDueTimeMs table<number, integer> 延迟表现的到期毫秒数。
---@field _breakFeedbackNextId integer 已分配的延迟表现编号。
---@field _breakFeedbackFirstId integer 尚需检查的最小编号。
---@field _breakFeedbackClockMs integer 按Update累加的毫秒时间。
---@field _deathPresentationEndTime number|false 正式死亡后的表现触发时间，false表示无待执行表现。
---@field _deathPresentationHidden boolean 本轮死亡是否已隐藏模型并播放特效。
---@field _commanderDeathRewardCaptured boolean
---@field _commanderDeathRewardCommanderUUID number
---@field _commanderDeathRewardColor number
---@field _commanderDeathRewardSerial number
---@field _commanderDeathRewardPaid boolean
---@field _commanderRewardInterruptedRuns table
---@field _commanderRewardRunSerial table
---@field _dodgeActive boolean
---@field _guardActive boolean
---@field _guardPlayerLockUUID number
---@field _guardPlayerLockEnd number
---@field _guardPlayerDodgeLockEnd number
---@field _skillCdBattleTimer number
---@field _skillCdNoteTimers table
---@field _skillCdNoteValues table
---@field _skillCdNpcNotesInitialized boolean
---@field _skillCdCandidates number[]
---@field _skillCdAvailable number[]
---@field _skillCdDuplicateActionWarned table
---@field _skillCdObservedActionId number|false
---@field _skillCdObservedCastId number|false
---@field _threeStateEpoch number
---@field _threeStateDead boolean
---@field _threeStateRunEpoch table
---@field _pendingThreeStateBreak boolean
---@field _threeStateBreakContext table
---@field _threeStateHitEventArgs table
---@field _threeStateRewardSourceUUID number
---@field _firstBallColor integer|false
---@field _threeStateStateTreeCleaning boolean
---@field _threeStateExitRequested boolean
---@field _threeStateTerminated boolean
---@field _lowHpBuffApplied boolean
---@field _runtimeInitialized boolean
local XChar8524 = XDlcScriptManager.RegCharScript(8524, "XChar8524", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient
local floor = math.floor
local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local Error = XLog.Error
local pairs = pairs
local tostring = tostring
local tonumber = tonumber
local ipairs = ipairs
local BeHit = ENpcAction.BeHit
local ENpcOperationKey = ENpcOperationKey
local max = math.max

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local YELLOW_BREAK_RED_PARRY_TAGS = { EGameplayTag.Missile_Parry_Counter_Light_CommanderRed }
local PARRY_COUNTER_TAGS = { EGameplayTag.Missile_Parry_Counter_Heavy, EGameplayTag.Missile_Parry_Counter_Medium, EGameplayTag.Missile_Parry_Counter_Light, EGameplayTag.Missile_Parry_Counter_Light_CommanderRed }
local PARRY_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Interrupt, EGameplayTag.Missile_Parry_Trigger_Sustain }
-- 三状态各用独立Kind，退出清对应Buff。
local GUARD_ARMOR_BUFF_ID = 8510900
local GUARD_IMMUNITY_BUFF_ID = 8510901
local GUARD_INVINCIBLE_BUFF_ID = 8510902
local DODGE_ARMOR_BUFF_ID = 8510903
local DODGE_IMMUNITY_BUFF_ID = 8510904
local ARMOR_ARMOR_BUFF_ID = 8510905
-- 三色破防特效由 Buff 配置管理：红、蓝、黄。
-- 表现CD挂攻击者，时长由Buff表配置。
local THREE_STATE_BREAK_FEEDBACK_CD_BUFF_ID = 8500981 -- 破防CD：无标记慢版并挂标记，有标记快版。
local BREAK_PRESENTATION_SUPPRESS_BUFF_ID = 7100717 -- 攻击者持有时，破防/破韧只播放特效子弹。
local SLOW_THREE_STATE_BREAK_MAGIC_IDS = { 8500974, 8500975, 8500976 } -- 慢版破防：仅攻击者的镜头表现。
local SLOW_THREE_STATE_BREAK_PAUSE_MAGIC_ID = 8500977 -- 慢版破防：攻击者和怪物双方顿帧。
local FAST_THREE_STATE_BREAK_MAGIC_IDS = { 8500970, 8500972 } -- 快版破防：仅攻击者的镜头表现。
local FAST_THREE_STATE_BREAK_PAUSE_MAGIC_ID = 8500973 -- 快版破防：攻击者和怪物双方顿帧。
local NORMAL_BREAK_FEEDBACK_CD_BUFF_ID = 8500982 -- 破韧CD：无标记慢版并挂标记，有标记快版。
-- 慢版：首次或CD结束后使用。
local SLOW_RED_BREAK_MISSILE_ID = 8500017 -- 慢版红格挡破防特效子弹。
local SLOW_RED_BREAK_MISSILE_DELAY_SECONDS = 0 -- 慢版红格挡破防子弹延迟，秒。
local SLOW_BLUE_BREAK_MISSILE_ID = 8500018 -- 慢版蓝闪避破防特效子弹。
local SLOW_BLUE_BREAK_MISSILE_DELAY_SECONDS = 0 -- 慢版蓝闪避破防子弹延迟，秒。
local SLOW_YELLOW_BREAK_MISSILE_ID = 8500019 -- 慢版黄霸体破防特效子弹。
local SLOW_YELLOW_BREAK_MISSILE_DELAY_SECONDS = 0 -- 慢版黄霸体破防子弹延迟，秒。
local RED_GUARD_BREAK_MISSILE_ID = 8500013 -- 红格挡盾碎子弹，与红色破防子弹共用延迟及位置。
local SLOW_NORMAL_BREAK_CAMERA_MAGIC_IDS = { 8500997, 8500994, 8500993 } -- 慢版普通破韧：攻击者效果列表。
local SLOW_NORMAL_BREAK_PAUSE_MAGIC_ID = 8500999 -- 慢版普通破韧：双方顿帧。
local SLOW_NORMAL_BREAK_MISSILE_1_DELAY_SECONDS = 0 -- 慢版破韧子弹1延迟，秒。
local SLOW_NORMAL_BREAK_MISSILE_2_DELAY_SECONDS = 0.40 -- 慢版破韧子弹2延迟，秒。
local SLOW_NORMAL_BREAK_MISSILE_3_DELAY_SECONDS = 0.43 -- 慢版破韧子弹3延迟，秒。
-- 快版：CD期间使用。
local FAST_RED_BREAK_MISSILE_ID = 8500017 -- 快版红格挡破防特效子弹。
local FAST_RED_BREAK_MISSILE_DELAY_SECONDS = 0 -- 快版红格挡破防子弹延迟，秒。
local FAST_BLUE_BREAK_MISSILE_ID = 8500018 -- 快版蓝闪避破防特效子弹。
local FAST_BLUE_BREAK_MISSILE_DELAY_SECONDS = 0 -- 快版蓝闪避破防子弹延迟，秒。
local FAST_YELLOW_BREAK_MISSILE_ID = 8500019 -- 快版黄霸体破防特效子弹。
local FAST_YELLOW_BREAK_MISSILE_DELAY_SECONDS = 0 -- 快版黄霸体破防子弹延迟，秒。
local FAST_DODGE_BREAK_EFFECT_BUFF_ID = 8500524 -- 快版蓝闪避破防烟。
local FAST_NORMAL_BREAK_CAMERA_MAGIC_IDS = { 8500987, 8500984, 8500983 } -- 快版普通破韧：攻击者效果列表。
local FAST_NORMAL_BREAK_PAUSE_MAGIC_ID = 8500989 -- 快版普通破韧：双方顿帧。
local FAST_NORMAL_BREAK_MISSILE_1_ID = 8500007 -- 快版普通破韧：第1颗特效子弹。
local FAST_NORMAL_BREAK_MISSILE_2_ID = 8500008 -- 快版普通破韧：第2颗特效子弹。
local FAST_NORMAL_BREAK_MISSILE_3_ID = 8500009 -- 快版普通破韧：第3颗特效子弹。
local FAST_NORMAL_BREAK_MISSILE_1_DELAY_SECONDS = 0 -- 快版破韧子弹1延迟，秒。
local FAST_NORMAL_BREAK_MISSILE_2_DELAY_SECONDS = 0.2 -- 快版破韧子弹2延迟，秒。
local FAST_NORMAL_BREAK_MISSILE_3_DELAY_SECONDS = 0.23 -- 快版破韧子弹3延迟，秒。
local SKILL_CD_ATTACK_COMMAND_NOTE_KEY = 99001
local SKILL_CD_MANAGED_TYPES = {
    ["近距离技能"] = true,
    ["远距离技能"] = true,
    ["必杀"] = true,
}

-- 技能CD通过Note供状态树读取。
local NORMAL_SKILL_CD_CONFIG = {

    [1] = { SkillType = "近距离技能", StateName = "钢管舞", ActionId = 8504001, StateGuid = 850400110, BattleCD = 11.0, SwitchName = "近战1", NoteKey = 99101, SkillCd = 21.0, SkillStrength = 0},
    [2] = { SkillType = "近距离技能", StateName = "喷泉-选取远目标", ActionId = 8504003, StateGuid = 850400108, BattleCD = 11.0, SwitchName = "近战2", NoteKey = 99102, SkillCd = 13.0, SkillStrength = 1},
    [3] = { SkillType = "近距离技能", StateName = "坐锤冲锋-选取远目标", ActionId = 8504002, StateGuid = 850400111, BattleCD = 11.0, SwitchName = "远程2", NoteKey = 99103, SkillCd = 11.0, SkillStrength = 1},
    [4] = { SkillType = "近距离技能", StateName = "单手剑三连", ActionId = 8504005, StateGuid = 850400017, BattleCD = 11.0, SwitchName = "近战3", NoteKey = 99104, SkillCd = 21.0, SkillStrength = 1},
    [5] = { SkillType = "近距离技能", StateName = "冲刺二连-切目标", ActionId = 8504007, StateGuid = 850400018, BattleCD = 11.0, SwitchName = "近战4", NoteKey = 99105, SkillCd = 13.0, SkillStrength = 0},
    [6] = { SkillType = "近距离技能", StateName = "剑气三连", ActionId = 8504006, StateGuid = 850400019, BattleCD = 13.0, SwitchName = "近战5", NoteKey = 99106, SkillCd = 21.0, SkillStrength = 0},
    [7] = { SkillType = "远距离技能", StateName = "喷泉", ActionId = 8504003, StateGuid = 850400107, BattleCD = 11.0, SwitchName = "远程1", NoteKey = 99107, SkillCd = 18.0, SkillStrength = 1},
    [8] = { SkillType = "远距离技能", StateName = "剑气三连", ActionId = 8504006, StateGuid = 850400020, BattleCD = 13.0, SwitchName = "远程3", NoteKey = 99108, SkillCd = 21.0, SkillStrength = 0},
    [9] = { SkillType = "远距离技能", StateName = "坐锤冲锋", ActionId = 8504002, StateGuid = 850400112, BattleCD = 11.0, SwitchName = "远程4", NoteKey = 99109, SkillCd = 11.0, SkillStrength = 0},
    [10] = { SkillType = "远距离技能", StateName = "冲刺二连", ActionId = 8504007, StateGuid = 850400022, BattleCD = 11.0, SwitchName = "远程5", NoteKey = 99110, SkillCd = 13.0, SkillStrength = 0},
    [11] = { SkillType = "必杀", StateName = "全力一击", ActionId = 8504004, StateGuid = 850400106, BattleCD = 13.0, SwitchName = "必杀1", NoteKey = 99111, SkillCd = 33.0, SkillStrength = 0},
    [12] = { SkillType = "必杀", StateName = "水球", ActionId = 8504008, StateGuid = 850400024, BattleCD = 13.0, SwitchName = "必杀2", NoteKey = 99112, SkillCd = 21.0, SkillStrength = 1},
}
local TARGET_MAGIC_SKILL_ACTION_ID = 8504006
local SKILL_TARGET_MAGIC_ID = 8500349
local FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID = 8500351
local BORN_EFFECT_MAGIC_ID = 8500344
local DEATH_PRESENTATION_DELAY = 1.5 -- 死亡后隐藏与特效延迟，秒。
local DEATH_EFFECT_BUFF_ID = 8500506 -- 死亡特效，延迟隐藏时重播。
local THREE_STATE_ATTACK_READY_BUFF_ID = 8500010
local THREE_STATE_HIT_EVENT = 851099030 -- 通用命中和反击事件。
local THREE_STATE_BREAK_BUFF_ID = 8500080
local PARRY_REACTION_BUFF_ID = 8500102
local NORMAL_YELLOW_PARRY_MISSILE_ID = 0 -- 普通黄光弹刀检测弹。
local THREE_STATE_IN_USE_BUFF_ID = 8500091 -- 正在使用三状态，由起手动作施加。
local GUARD_BREAK_BUFF_ID = 8500029
local DODGE_BREAK_BUFF_ID = 8500059
local ARMOR_BREAK_EXIT_BUFF_ID = 8500089
local GUARD_TAKEOVER_BUFF_ID = 8500000
local GUARD_RED_TRIGGER_MISSILE_ID = 8500212 -- Blockend遗留Trigger，排除玩家弹刀入口。
local GUARD_BLOCK_BUFF_ID = 8500001
local GUARD_BODY_EFFECT_BUFF_ID = 8500003
local GUARD_RED_LIGHT_BUFF_ID = 8500015
local COMMANDER_NPC_ID = 7000
local COMMANDER_FEMALE_NPC_ID = 7101 -- 女指挥官，与7000同规则。
local COMMANDER_PT_BUFF_KIND = 7000215
local COMMANDER_BREAK_REWARD_BUFF_ID = 8500907
local COMMANDER_KILL_REWARD_BUFF_ID = 8500908
local COMMANDER_UT_HIT_REASON = "commander UT hit"
local COMMANDER_PT_HIT_REASON = "commander PT hit"
local GUARD_RED_ATTACK_DETECT_MISSILE_ID = 8500001
local GUARD_RED_ATTACK_TAG = EGameplayTag.Missile_Haru2_Commander_RedAttack
local GUARD_RED_ATTACK_BREAK_MAGIC_ID = 7100145

-- 红蓝阶段由Buff计时，状态树读结束信号。
local THREE_STATE_RESULT_NOTE = 99015 -- 红蓝结束信号：0未结束，1结束。
local GUARD_COUNTER_ACTION_ID = 8500003 -- 红格挡弹反动作，保留帧事件。
local GUARD_PLAYER_PARRY_ACTION_ID = 7000087
local GUARD_PLAYER_LOCK_DURATION = 1.5
local GUARD_PLAYER_DODGE_LOCK_DURATION = 0.8
local GUARD_PLAYER_LOCK_COUNT_NOTE_KEY = 851099901
local GUARD_PLAYER_LOCK_TARGET_NOTE_KEY = 851099902
local GUARD_PLAYER_LOCK_END_NOTE_KEY = 851099903
local GUARD_PLAYER_DODGE_LOCK_NOTE_KEY = 851099904
-- 弹反输入锁只写Monster来源，解除时不清角色已有的Npc来源限制。
local GUARD_PLAYER_LOCK_KEYS = {
    DodgeActionIds = { 7000061, 7000042, 7000063 },
    ENpcOperationKey.Attack, ENpcOperationKey.Jump, ENpcOperationKey.ExSkill, ENpcOperationKey.Red, ENpcOperationKey.Yellow, ENpcOperationKey.Blue, ENpcOperationKey.Focus,
    ENpcOperationKey.Item1, ENpcOperationKey.Item2, ENpcOperationKey.Item3, ENpcOperationKey.Item4, ENpcOperationKey.Interact, ENpcOperationKey.Spear,
    ENpcOperationKey.Ball1, ENpcOperationKey.Ball2, ENpcOperationKey.Ball3, ENpcOperationKey.Ball4, ENpcOperationKey.Ball5, ENpcOperationKey.Ball6,
    ENpcOperationKey.Ball7, ENpcOperationKey.Ball8, ENpcOperationKey.Ball9, ENpcOperationKey.Ball10, ENpcOperationKey.Ball11, ENpcOperationKey.Ball12,
    ENpcOperationKey.MoveForward, ENpcOperationKey.MoveBack, ENpcOperationKey.MoveLeft, ENpcOperationKey.MoveRight, ENpcOperationKey.Move, ENpcOperationKey.SwitchSprint, ENpcOperationKey.SwitchWalk,
    ENpcOperationKey.SwitchNpc1, ENpcOperationKey.SwitchNpc2, ENpcOperationKey.SwitchNpc3, ENpcOperationKey.SwitchNpc4, ENpcOperationKey.SwitchNpc5, ENpcOperationKey.SwitchNpc6,
    ENpcOperationKey.ComboAttack, ENpcOperationKey.Haru2BreakPursuitStartSkill, ENpcOperationKey.Haru2PowerTimeStartSkill, ENpcOperationKey.SpecialSkill1, ENpcOperationKey.PartLockRoulette,
}
local BALL_COLOR_RED = 1
local BALL_STATE_ACTIVE = 2
local BALL_STATE_HIGHLIGHT = 3
local THREE_STATE_BALL_SLOT = 1
local THREE_STATE_BALL_COLOR_NOTE = 99020 -- 第1球颜色：红1、蓝2、黄3、无球0。
local THREE_STATE_BALL_INACTIVE = 1
local THREE_STATE_BALL_GRAY = 4
local THREE_STATE_BALL_GRAY_BUFF = 8500624
local COMMANDER_STUN_BUFF = 7100539
local DODGE_TAKEOVER_BUFF_ID = 8500030
local DODGE_LOOP_ACTION_ID = 8500031
local DODGE_BODY_EFFECT_BUFF_ID = 8500033
local DODGE_BLUE_LIGHT_BUFF_ID = 8500046
local DODGE_WINDOW_MARK_BUFF_ID = 8500010
local DODGE_BLUE_ATTACK_DETECT_MISSILE_ID = 8500002
local DODGE_BLUE_ATTACK_TAG = EGameplayTag.Missile_Haru2_Commander_BlueAttack
local DODGE_BLUE_ATTACK_MAGIC_BY_MISSILE_ID = {
    [700001001] = 7100146,
    [700001002] = 7100147,
    [700001003] = 7100147,
    [700001004] = 7100147,
    [700001005] = 7100147,
    [700001007] = 7100147,
    [700012601] = 7100147,
}
local BALL_COLOR_BLUE = 2 -- 蓝球颜色编号。
local ARMOR_TAKEOVER_BUFF_ID = 8500060 -- 黄霸体主Buff。
local ARMOR_START_ACTION_ID = 8500060 -- 黄霸体起手动作，由树播放。
local ARMOR_LOOP_BUFF_ID = 8500061 -- 黄状态附属效果，退出清理。
local ARMOR_BODY_EFFECT_BUFF_ID = 8500063 -- 黄状态身体描边。
local ARMOR_STATE_BUFF_ID = 8500064 -- 黄状态霸体，退出清理。
local ARMOR_MODEL_SCALE_BUFF_ID = 8500067 -- 黄状态模型缩放，退出清理。
local ARMOR_WINDOW_MARK_BUFF_ID = 8500010 -- 三状态攻击许可。
local GUARD_EXIT_CLEANUP_BUFF_ID = 8500011 -- 红格挡正常退出，覆盖主Buff和攻击许可。
local DODGE_EXIT_CLEANUP_BUFF_ID = 8500012 -- 蓝闪避正常退出，覆盖主Buff和攻击许可。
local ARMOR_EXIT_CLEANUP_BUFF_ID = 8500013 -- 黄霸体正常退出，覆盖主Buff和攻击许可。
local ARMOR_ACTION_CLEANUP_BUFF_ID = 8500702 -- 覆盖黄球技能霸体8500700/8500701。
local BALL_COLOR_YELLOW = 3
local LOW_HP_BUFF_ID = 1000534
local LOW_HP_BUFF_RATE = 0.3
local ARMOR_BREAK_MISSILE_ID = 700007301
local GUARD_HIT_MARK_BUFF_ID = 8500018 -- 格挡受击标记，由000脚本施加。
local THREE_STATE_FX_CONFIG = {
    guard_hit = { Owner = BALL_COLOR_RED, BuffId = 8500522 }, -- 格挡受击特效，位置和大小由Buff表配置。
    guard_shield = { Owner = BALL_COLOR_RED, BuffId = 8500521 }, -- 格挡护盾
    dodge_hit_large = { Owner = BALL_COLOR_BLUE, BuffId = 8500524 }, -- 闪避受击大
    dodge_hit_small = { Owner = BALL_COLOR_BLUE, BuffId = 8500525 }, -- 闪避受击小
}
local SIGNAL_BALL_BUFF_RULES = {
    { BuffId = 8500611, Colors = { BALL_COLOR_RED, BALL_COLOR_BLUE, BALL_COLOR_YELLOW } },
    { BuffId = 8500612, Colors = { BALL_COLOR_RED, BALL_COLOR_BLUE } },
    { BuffId = 8500613, Colors = { BALL_COLOR_BLUE, BALL_COLOR_YELLOW } },
    { BuffId = 8500614, Colors = { BALL_COLOR_RED, BALL_COLOR_YELLOW } },
    { BuffId = GUARD_TAKEOVER_BUFF_ID, Colors = { BALL_COLOR_RED } },
    { BuffId = DODGE_TAKEOVER_BUFF_ID, Colors = { BALL_COLOR_BLUE } },
    { BuffId = ARMOR_TAKEOVER_BUFF_ID, Colors = { BALL_COLOR_YELLOW } },
    { BuffId = 8500621, Colors = { BALL_COLOR_RED } },
    { BuffId = 8500622, Colors = { BALL_COLOR_BLUE } },
    { BuffId = 8500623, Colors = { BALL_COLOR_YELLOW } },
}
local GUARD_RED_ATTACK_TAGS = { GUARD_RED_ATTACK_TAG }
local DODGE_BLUE_ATTACK_TAGS = { DODGE_BLUE_ATTACK_TAG }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XChar8524:ScriptInit(isGainControl)
    -- 重新初始化先清旧状态，再调用基类。
    if self._runtimeInitialized then
        self:ResetThreeStateLifecycleForRestart("script reinitialized")
    end
    Base.ScriptInit(self)
end

function XChar8524:OnAwake()
    Base.OnAwake(self)
    self:InitRuntimeValue()
    self._lowHpBuffApplied = false
    self._runtimeInitialized = true
end

function XChar8524:OnConfig()
    Base.OnConfig(self)
    self.moduleConfigs.OverDriveModule.Enabled = false -- 关闭OD系统及血条下方OD条，保留普通破韧。
    self.moduleConfigs.MonsterBlockStateModule.Enabled = true -- 000开始/结束时增删1000528，基类转发格挡状态事件。
    self.moduleConfigs.MonsterDodgeStateModule.Enabled = true -- 030开始/结束时增删1000527，基类转发闪避状态事件。
    -- 弹刀沿用公共Tag，专属限制在OnBeforeParry。
    self.moduleConfigs.CounterModule.CounterTags = PARRY_COUNTER_TAGS
    self.moduleConfigs.CounterModule.TriggerTags = PARRY_TRIGGER_TAGS
end

function XChar8524:OnInit()
    Base.OnInit(self)
    -- 基类订阅公共事件，此处注册专属事件。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.MissileEnterMissileTrigger)
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcGoingDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self:RegisterLuaEvent(THREE_STATE_HIT_EVENT)
    -- 从Note恢复指挥官操作锁。
    self._guardPlayerLockUUID = self._proxy:GetNpcNoteInt(self._uuid, GUARD_PLAYER_LOCK_TARGET_NOTE_KEY)
    self._guardPlayerLockEnd = self._proxy:GetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_END_NOTE_KEY)
    self._guardPlayerDodgeLockEnd = self._proxy:GetNpcNoteFloat(self._uuid, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY)
    self:UpdateGuardPlayerLock()
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        local buffId = self:ThreeStateIdsByColor(color)
        if self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self:EnsureQueuedThreeStateBall(color)
        end
    end
    self:PublishFirstBallColor()
    self:EnsureSkillCdNpcNotes()
end

---@param dt number
function XChar8524:OnFirstUpdate(dt)
    Base.OnFirstUpdate(self, dt)
    -- 首帧开启弱点并播放出生效果。
    self._proxy:PartConfigGroupOperateNpcOptimise(self._uuid, 1, 1)
    self:UpdateBornEffect()
end

---@param dt number
function XChar8524:OnUpdate(dt)
    self:UpdateGuardPlayerLock()
    if not self._proxy:CheckNpc(self._uuid) then
        self:ClearBreakFeedbackTimers()
        return
    end
    if self._proxy:IsNpcDead(self._uuid) then
        self:ClearBreakFeedbackTimers()
        if not self._threeStateDead then
            self:ReleaseGuardPlayerLock()
            self:CaptureCommanderDeathReward(0)
            self:ClearThreeStateFx()
            self._threeStateDead = true
            self:ResetThreeStateResult()
            if self:IsThreeStateModuleRunning() then
                self:FinishGuardTakeover("npc died")
                self:FinishDodgeTakeover("npc died")
                self:FinishArmorTakeover("npc died")
            end
            self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_IN_USE_BUFF_ID, 0)
        end
        self:UpdateDeathPresentation()
        return
    end
    self:UpdateBornEffect()
    self:UpdateLowHpBuff()
    self:UpdateSkillCdActionStart()
    self:UpdateSkillCdNpcNoteTimers(dt)
    self:PrepareThreeStateFromSignalBuff()
    self:PollThreeStateExitBuffs()
    self:UpdateThreeStateBeHitCleanup()
end

function XChar8524:OnTerminate()
    self:ClearBreakFeedbackTimers()
    self._deathPresentationEndTime = false
    self:ReleaseGuardPlayerLock()
    self:ClearThreeStateFx()
    self._threeStateTerminated = true
    -- 销毁仅清状态，不发奖励。
    self:FinishGuardTakeover("Char terminated")
    self:FinishDodgeTakeover("Char terminated")
    self:FinishArmorTakeover("Char terminated")
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param casterUUID number
---@param npcUUID number
---@param buffTableId number
---@param buffKinds number
---@param buffId number
function XChar8524:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    -- 539可能先于013退出；清球前保存实际来源，沿用原有奖励字段。
    if npcUUID == self._uuid and buffTableId == COMMANDER_STUN_BUFF and self._armorActive and self:IsThreeStateColorInUse(BALL_COLOR_YELLOW)
        and casterUUID ~= 0 and casterUUID ~= self._uuid and self._proxy:CheckNpc(casterUUID)
        and not self._proxy:CompareNpcCamp(self._uuid, casterUUID) then
        self._threeStateRewardSourceUUID = casterUUID
    end
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    if npcUUID ~= self._uuid then
        return
    end

    if buffTableId == GUARD_HIT_MARK_BUFF_ID then
        if self._guardActive then
            self:PlayThreeStateFx("guard_hit")
        end
    elseif buffTableId == GUARD_TAKEOVER_BUFF_ID then
        self:EnsureQueuedThreeStateBall(BALL_COLOR_RED)
    elseif buffTableId == DODGE_TAKEOVER_BUFF_ID then
        self:EnsureQueuedThreeStateBall(BALL_COLOR_BLUE)
    elseif buffTableId == ARMOR_TAKEOVER_BUFF_ID then
        self:EnsureQueuedThreeStateBall(BALL_COLOR_YELLOW)
    elseif buffTableId == GUARD_BREAK_BUFF_ID then
        self:ResolveThreeStateBreak(BALL_COLOR_RED, casterUUID)
    elseif buffTableId == DODGE_BREAK_BUFF_ID then
        self:ResolveThreeStateBreak(BALL_COLOR_BLUE, casterUUID)
    elseif buffTableId == ARMOR_BREAK_EXIT_BUFF_ID then
        self:ResolveThreeStateBreak(BALL_COLOR_YELLOW, casterUUID)
    elseif buffTableId == THREE_STATE_BALL_GRAY_BUFF then
        local ball = self._proxy:GetBallSlotContext(THREE_STATE_BALL_SLOT, self._uuid)
        if ball.State == THREE_STATE_BALL_INACTIVE then
            self._proxy:SetBallSlotState(THREE_STATE_BALL_GRAY, THREE_STATE_BALL_SLOT, self._uuid)
        end
    elseif buffTableId == GUARD_EXIT_CLEANUP_BUFF_ID or buffTableId == DODGE_EXIT_CLEANUP_BUFF_ID
        or buffTableId == ARMOR_EXIT_CLEANUP_BUFF_ID then
        self:ExitThreeStateByStateTreeCleanup("natural exit buff", buffTableId)
    end
end

---@param triggerMissileUUID number
---@param triggerLauncherUUID number
---@param targetMissileUUID number
---@param targetLauncherUUID number
function XChar8524:OnMissileEnterMissile(triggerMissileUUID, triggerLauncherUUID, targetMissileUUID, targetLauncherUUID)
    Base.OnMissileEnterMissile(self, triggerMissileUUID, triggerLauncherUUID, targetMissileUUID, targetLauncherUUID)

    local selfMissileUUID, enemyMissileUUID, enemyNpcUUID, detectorTemplateId
    local redDetectorUUID = self._proxy:GetNpcNoteInt(self._uuid, 851099016)
    local blueDetectorUUID = self._proxy:GetNpcNoteInt(self._uuid, 851099017)
    if self._guardActive and redDetectorUUID ~= 0 then
        if triggerLauncherUUID == self._uuid and triggerMissileUUID == redDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = triggerMissileUUID, targetMissileUUID, targetLauncherUUID
        elseif targetLauncherUUID == self._uuid and targetMissileUUID == redDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = targetMissileUUID, triggerMissileUUID, triggerLauncherUUID
        end
        if selfMissileUUID then
            detectorTemplateId = GUARD_RED_ATTACK_DETECT_MISSILE_ID
        end
    end
    if not selfMissileUUID and self._dodgeActive and blueDetectorUUID ~= 0 then
        if triggerLauncherUUID == self._uuid and triggerMissileUUID == blueDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = triggerMissileUUID, targetMissileUUID, targetLauncherUUID
        elseif targetLauncherUUID == self._uuid and targetMissileUUID == blueDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = targetMissileUUID, triggerMissileUUID, triggerLauncherUUID
        end
        if selfMissileUUID then
            detectorTemplateId = DODGE_BLUE_ATTACK_DETECT_MISSILE_ID
        end
    end
    if not selfMissileUUID or selfMissileUUID == 0 or enemyMissileUUID == nil or enemyMissileUUID == 0 then
        return
    end
    if enemyNpcUUID == nil or enemyNpcUUID == 0 or enemyNpcUUID == self._uuid or self._proxy:CompareNpcCamp(self._uuid, enemyNpcUUID) then
        return
    end

    local ownSuccess, ownTemplateId = self._proxy:MissileUUIDToTemplateId(selfMissileUUID)
    local enemySuccess, enemyTemplateId = self._proxy:MissileUUIDToTemplateId(enemyMissileUUID)
    if not ownSuccess or ownTemplateId ~= detectorTemplateId or not enemySuccess then
        return
    end
    local ownTags = self._proxy:GetMissileTemplateTags(ownTemplateId)
    local enemyTags = self._proxy:GetMissileTemplateTags(enemyTemplateId)
    local reason = "MissileEnterMissile"
    if IsDebug then
        reason = "MissileEnterMissile enemyTemplate=" .. tostring(enemyTemplateId) .. "; detector=" .. tostring(selfMissileUUID) .. "; enemyMissile=" .. tostring(enemyMissileUUID)
    end

    if detectorTemplateId == DODGE_BLUE_ATTACK_DETECT_MISSILE_ID then
        -- 蓝攻破防要求本轮8500002与BlueAttack对撞。
        if self:IsDodgeBlueAttackTag(ownTags) and self:IsDodgeBlueAttackTag(enemyTags) then
            self:OnDodgeBlueAttackDetectTriggered(reason, enemyNpcUUID, enemyTemplateId)
        end
        return
    end

    if not self:IsGuardRedAttackTag(ownTags) then
        return
    end
    if IsDebug then
        Warning("[8524][GuardTakeover] " .. tostring("detector collision: " .. reason .. "; red detector"))
    end
    if self:IsGuardRedAttackTag(enemyTags) then
        self:OnGuardRedAttackDetectTriggered(reason, enemyNpcUUID)
    else
        self:DispatchThreeStateHit("RedCounter", enemyNpcUUID)
    end
end

---@param missileUUID number
---@param targetUUID number
---@param launcherUUID number
function XChar8524:OnMissileHitEvent(missileUUID, targetUUID, launcherUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetUUID, launcherUUID)
    if targetUUID ~= self._uuid or not self:IsThreeStateModuleRunning() or not self:IsCommanderNpc(launcherUUID)
        or self._proxy:IsNpcDead(launcherUUID) or self._proxy:CompareNpcCamp(self._uuid, launcherUUID) then
        return
    end
    self._threeStateRewardSourceUUID = launcherUUID
    -- 精格命中黄霸体时走特殊破防。
    if self._armorActive then
        local found, missileId = self._proxy:MissileUUIDToTemplateId(missileUUID)
        if found and self:TryBreakArmorByMissile(launcherUUID, missileId) then
            return
        end
    end
    if self:TryBreakThreeStateByCommanderHit(launcherUUID) then
        return
    end
    -- 格挡无敌时仍处理命中反馈。
    if self._guardActive and self._proxy:CheckBuffByKind(self._uuid, GUARD_INVINCIBLE_BUFF_ID) then
        self:DispatchThreeStateHit("Hit", launcherUUID)
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType CS.StatusSyncFight.ENpcDeathType
---@param deathId number
---@param rebootType number
---@param rebootId number
function XChar8524:OnNpcGoingDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcGoingDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid and not self._threeStateTerminated then
        -- 死亡清理前记球，正式死亡时结算。
        self:CaptureCommanderDeathReward(killerUUID)
        self:ClearThreeStateFx()
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType CS.StatusSyncFight.ENpcDeathType
---@param deathId number
---@param rebootType number
---@param rebootId number
function XChar8524:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID ~= self._uuid or self._threeStateTerminated then
        return
    end
    self:ClearBreakFeedbackTimers()
    if IsClient then
        -- 清旧死亡特效，1.5秒后重播。
        if self._deathPresentationEndTime == false and not self._deathPresentationHidden and deathType ~= CS.StatusSyncFight.ENpcDeathType.Struggle then
            self._deathPresentationEndTime = self._proxy:GetFightTime() + DEATH_PRESENTATION_DELAY
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, DEATH_EFFECT_BUFF_ID, 0)
    end
    self:CaptureCommanderDeathReward(killerUUID)
    self:ClearThreeStateFx()
    if not self._commanderDeathRewardPaid then
        -- 先标记已结算，防止重复发奖。
        self._commanderDeathRewardPaid = true
        local commanderUUID = self._commanderDeathRewardCommanderUUID
        local color = self._commanderDeathRewardColor
        local serial = self._commanderDeathRewardSerial
        if color ~= 0 and self:IsCommanderNpc(commanderUUID) and self._commanderRewardInterruptedRuns[color] ~= serial then
            -- 死亡补发本轮破球3000PT，不重复。
            self._commanderRewardInterruptedRuns[color] = serial
            self:ApplyCommanderPtReward(commanderUUID, 3, "used ball interrupted by death")
        end
        if self:IsCommanderNpc(commanderUUID) then
            self:ApplyCommanderPtReward(commanderUUID, 1, "npc died")
        end
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XChar8524:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self._deathPresentationEndTime = false
        if self._deathPresentationHidden then
            self._deathPresentationHidden = false
            self._proxy:SetRLNpcActive(self._uuid, true)
        end
        self:ClearThreeStateFx()
        for key in pairs(self._commanderRewardRunSerial) do
            self._commanderRewardRunSerial[key] = nil
        end
        for key in pairs(self._commanderRewardInterruptedRuns) do
            self._commanderRewardInterruptedRuns[key] = nil
        end
        self._commanderDeathRewardCaptured = false
        self._commanderDeathRewardCommanderUUID = 0
        self._commanderDeathRewardColor = 0
        self._commanderDeathRewardSerial = 0
        self._commanderDeathRewardPaid = false
        self:ResetThreeStateLifecycleForRestart("self revived")
        self._threeStateDead = false
    end
end

---@param launcherUUID number
---@param targetUUID number
---@param hitType number
function XChar8524:OnHitBegin(launcherUUID, targetUUID, hitType)
    -- 普通受击仅记录有效攻击来源；红蓝受击通知由基类专用状态回调处理。
    if launcherUUID == 0 or launcherUUID == self._uuid
        or not self._proxy:CheckNpc(launcherUUID) or self._proxy:CompareNpcCamp(self._uuid, launcherUUID) then
        return
    end
    if self:IsThreeStateModuleRunning() then
        self._threeStateRewardSourceUUID = launcherUUID
    end
end

---@param launcherUUID number
---@param targetUUID number
---@param hitType number
function XChar8524:OnMonsterBlockStateHitBegin(launcherUUID, targetUUID, hitType)
    -- 基类按受击当刻的1000528标记筛选，无需再次判断_guardActive。
    if launcherUUID == 0 or launcherUUID == self._uuid
        or not self._proxy:CheckNpc(launcherUUID) or self._proxy:CompareNpcCamp(self._uuid, launcherUUID) then
        return
    end
    self:DispatchThreeStateHit("Hit", launcherUUID)
end

---@param launcherUUID number
---@param targetUUID number
---@param hitType number
function XChar8524:OnMonsterDodgeStateHitBegin(launcherUUID, targetUUID, hitType)
    -- 两类标记同时存在时由格挡回调统一发送，保持一次受击只通知一次。
    if self:GetModule("MonsterBlockStateModule"):IsStateActiveAtCurrentEvent() then
        return
    end
    if launcherUUID == 0 or launcherUUID == self._uuid
        or not self._proxy:CheckNpc(launcherUUID) or self._proxy:CompareNpcCamp(self._uuid, launcherUUID) then
        return
    end
    self:DispatchThreeStateHit("Hit", launcherUUID)
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XChar8524:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    self:OnSkillCdActionStarted(skillId, launcherId)

    if launcherId ~= self._uuid or skillId ~= TARGET_MAGIC_SKILL_ACTION_ID then
        return
    end

    if targetId ~= nil and targetId ~= 0 then
        self._proxy:ApplyMagic(self._uuid, targetId, SKILL_TARGET_MAGIC_ID, 1, 0, 0)
    end
end

function XChar8524:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID, 1, 0, 0)
end

---@param reason string
---@param enemyNpcUUID number
function XChar8524:OnGuardRedAttackDetectTriggered(reason, enemyNpcUUID)
    self:RequestThreeStateBreak(BALL_COLOR_RED, enemyNpcUUID, GUARD_RED_ATTACK_BREAK_MAGIC_ID, "red attack", true)
end

---@param reason string
---@param enemyNpcUUID number
---@param enemyMissileTemplateId number
function XChar8524:OnDodgeBlueAttackDetectTriggered(reason, enemyNpcUUID, enemyMissileTemplateId)
    local magicId = DODGE_BLUE_ATTACK_MAGIC_BY_MISSILE_ID[enemyMissileTemplateId] or 0
    self:RequestThreeStateBreak(BALL_COLOR_BLUE, enemyNpcUUID, magicId, "blue attack", true)
end

---@param operation string
---@param launcherUUID integer
function XChar8524:DispatchThreeStateHit(operation, launcherUUID)
    local args = self._threeStateHitEventArgs
    args.Target = self._uuid
    args.Launcher = launcherUUID
    args.Operation = operation
    self._proxy:DispatchLuaEvent(ELuaEventTarget.Buff, THREE_STATE_HIT_EVENT, args)
end

---@param actionId number
---@param launcherId number
function XChar8524:OnSkillCdActionStarted(actionId, launcherId)
    if launcherId ~= self._uuid or not self._skillCdNpcNotesInitialized then
        return
    end
    local success, _, _, currentActionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not success or currentActionId ~= actionId or castId < 0 then
        return
    end
    if self._skillCdObservedActionId == actionId and self._skillCdObservedCastId == castId then
        return
    end
    self._skillCdObservedActionId = actionId
    self._skillCdObservedCastId = castId
    local skillIndex = self:ResolveSkillCdIndexByAction(actionId)
    if skillIndex then
        self:StartSkillCdByIndex(skillIndex)
    end
end

---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8524:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 破韧前读取实际攻击者的表现抑制标记，避免后续清理改变本次结果。
    local skipPresentationBuffs = launcherUUID ~= 0 and launcherUUID ~= self._uuid and self._proxy:CheckNpc(launcherUUID) and self._proxy:GetBuffStacks(launcherUUID, BREAK_PRESENTATION_SUPPRESS_BUFF_ID) > 0
    -- 破韧查8500982，与破防CD独立。
    local useFastFeedback = self:SelectFastBreakFeedback(launcherUUID, NORMAL_BREAK_FEEDBACK_CD_BUFF_ID)
    -- 先清三状态，再由基类处理破韧。
    self:ClearThreeStateTakeoverBuffsForForcedState("NpcBrokenBefore", launcherUUID)
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)
    self:ApplyBreakHitFeedback(launcherUUID, useFastFeedback, skipPresentationBuffs)
end

---@param context XHaru20ParryContext
---@return boolean
function XChar8524:OnBeforeParry(context)
    -- 排除Blockend遗留Trigger，避免弹刀方向混淆。
    if context.TriggerMissileTemplateId == GUARD_RED_TRIGGER_MISSILE_ID then
        return false
    end
    return Base.OnBeforeParry(self, context)
end

---@param context XHaru20ParryContext
function XChar8524:OnAfterParry(context)
    if context.CounterMissileTemplateId == ARMOR_BREAK_MISSILE_ID then
        self:BreakArmorTakeover(context.CounterNpcUUID)
    elseif GameplayTag.MatchAnyTag(context.CounterTags, YELLOW_BREAK_RED_PARRY_TAGS) then
        -- 先判断当前状态，再清球。
        if self:IsThreeStateModuleRunning() then
            for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
                if self:RequestThreeStateBreak(color, context.CounterNpcUUID, 0, "parry success confirmed", true) then
                    break
                end
            end
        elseif (NORMAL_YELLOW_PARRY_MISSILE_ID == 0 or context.TriggerMissileTemplateId == NORMAL_YELLOW_PARRY_MISSILE_ID) and not self._proxy:CheckBuffByKind(self._uuid, THREE_STATE_BREAK_BUFF_ID) then
            self._proxy:AddBuff(self._uuid, PARRY_REACTION_BUFF_ID)
        end
    end
    -- 7000190/7000191是Magic，不触发新增Buff事件；调试时记录父类反馈期间的资源净增量。
    local logParryReward = IsDebug and GameplayTag.MatchAnyTag(context.CounterTags, YELLOW_BREAK_RED_PARRY_TAGS) and self._proxy:CheckNpc(context.CounterNpcUUID)
    local utBefore = 0
    local redBefore = 0
    if logParryReward then
        utBefore = self._proxy:GetNpcAttribValueOptimise(context.CounterNpcUUID, 48)
        redBefore = self._proxy:GetNpcAttribValueOptimise(context.CounterNpcUUID, 49)
    end
    -- 保留专属破球判定；回能和7100149反馈伤害统一调用父类，避免重复结算。
    Base.OnAfterParry(self, context)
    if logParryReward and self._proxy:CheckNpc(context.CounterNpcUUID) then
        local utAfter = self._proxy:GetNpcAttribValueOptimise(context.CounterNpcUUID, 48)
        local redAfter = self._proxy:GetNpcAttribValueOptimise(context.CounterNpcUUID, 49)
        if utAfter > utBefore then
            Warning("[8524][RedParryReward] 7000191回能阶段：UT原始值增加=" .. tostring(utAfter - utBefore) .. "；角色UUID=" .. tostring(context.CounterNpcUUID))
        end
        if redAfter > redBefore then
            Warning("[8524][RedParryReward] 7000190回能阶段：红球能量增加=" .. tostring(redAfter - redBefore) .. "；角色UUID=" .. tostring(context.CounterNpcUUID))
        end
    end
end

---@param npcUUID number
---@param contextId number
---@param eventName string
function XChar8524:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then
        return
    end
    if eventName == "NoTargetStopMove" then
        self._proxy:NpcStopMove(self._uuid)
    elseif eventName == "MobsRedEnter" then
        self:EnsureQueuedThreeStateBall(BALL_COLOR_RED)
        self:EnterGuardTakeover()
    elseif eventName == "MobsBlueEnter" then
        self:EnsureQueuedThreeStateBall(BALL_COLOR_BLUE)
        self:EnterDodgeTakeover()
    elseif eventName == "MobsYellowEnter" then
        self:EnsureQueuedThreeStateBall(BALL_COLOR_YELLOW)
        self:EnterArmorTakeover()
    elseif eventName == "MobsRedEnd" then
        self:CompleteThreeStateFromTree(BALL_COLOR_RED)
    elseif eventName == "MobsBlueEnd" then
        self:CompleteThreeStateFromTree(BALL_COLOR_BLUE)
    elseif eventName == "MobsYellowEnd" then
        self:CompleteThreeStateFromTree(BALL_COLOR_YELLOW)
    else
        Base.StateTreeTask(self, npcUUID, contextId, eventName)
        return
    end
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
end

---@param eventType integer
---@param eventArgs table
function XChar8524:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
    if eventType == THREE_STATE_HIT_EVENT and eventArgs.Target == self._uuid and eventArgs.Operation == "RedCounterReady" and self._guardActive then
        eventArgs.Played = self:PlayGuardCounterFeedback(eventArgs.Launcher)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number
function XChar8524:Update(dt)
    Base.Update(self, dt)
    if not self._threeStateTerminated and self._proxy:CheckNpc(self._uuid) then
        self:PublishFirstBallColor()
    end
    self:UpdateBreakFeedbackTimers(dt)
end

function XChar8524:CancelControl()
    -- 失控清本轮状态，超算Buff自行到期。
    self:ResetThreeStateLifecycleForRestart("control cancelled")
    Base.CancelControl(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XChar8524:PublishFirstBallColor()
    -- 球上下文会复用，只读取不缓存。
    local ball = self._proxy:GetBallSlotContext(THREE_STATE_BALL_SLOT, self._uuid)
    local color = ball.Color
    if self._firstBallColor ~= color then
        self._firstBallColor = color
        self._proxy:SetNpcNoteInt(self._uuid, THREE_STATE_BALL_COLOR_NOTE, color)
    end
end

---@param color integer
---@return boolean
function XChar8524:IsThreeStateColorInUse(color)
    if not self._proxy:CheckBuffByKind(self._uuid, THREE_STATE_IN_USE_BUFF_ID) then
        return false
    end
    local ball = self._proxy:GetBallSlotContext(THREE_STATE_BALL_SLOT, self._uuid)
    return ball.Color == color and (ball.State == BALL_STATE_ACTIVE or ball.State == BALL_STATE_HIGHLIGHT)
end

---@param color integer
function XChar8524:CompleteThreeStateFromTree(color)
    if self._threeStateExitRequested or self._pendingThreeStateBreak or self._threeStateStateTreeCleaning or not self:IsThreeStateColorRunning(color) then
        return
    end
    if self:IsThreeStateColorInUse(color) then
        self:CaptureThreeStateExitAction(color)
        local _, exitId = self:ThreeStateIdsByColor(color)
        self._threeStateExitRequested = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, exitId, 1)
        self._threeStateExitRequested = false
    else
        -- 未起手退出时保留待用Buff和球。
        self:ExitThreeStateColor(color, "state tree exit before usage")
    end
end

---@param color integer
function XChar8524:DeleteThreeStateBall(color)
    local uuid = self._uuid
    if not self._proxy:CheckNpc(uuid) then
        return
    end
    local ball = self._proxy:GetBallSlotContext(THREE_STATE_BALL_SLOT, uuid)
    if ball.Color == color and (ball.State == BALL_STATE_ACTIVE or ball.State == BALL_STATE_HIGHLIGHT) then
        self._proxy:DeleteBall(THREE_STATE_BALL_SLOT, uuid)
        self:PublishFirstBallColor()
    end
end

---@return boolean
function XChar8524:IsThreeStateModuleRunning()
    return self._guardActive == true or self._dodgeActive == true or self._armorActive == true
end

---@param color number
function XChar8524:ConsumeSignalBallBuffs(color)
    -- 只消费当前色，其余转存主Buff后清组合信号。
    for _, rule in ipairs(SIGNAL_BALL_BUFF_RULES) do
        for _, ruleColor in ipairs(rule.Colors) do
            if ruleColor == color then
                if self:HasBuffByKindOrId(rule.BuffId) then
                    for _, pendingColor in ipairs(rule.Colors) do
                        if pendingColor ~= color then
                            local pendingBuff = self:ThreeStateIdsByColor(pendingColor)
                            if not self:HasBuffByKindOrId(pendingBuff) then
                                self._proxy:ApplyMagic(self._uuid, self._uuid, pendingBuff, 1)
                            end
                        end
                    end
                    self._proxy:RemoveBuffByKindAndCount(self._uuid, rule.BuffId, 0)
                end
                break
            end
        end
    end
end

function XChar8524:InitRuntimeValue()
    if self._breakFeedbackCallbacks then
        self:ClearBreakFeedbackTimers()
    else
        self._breakFeedbackCallbacks = {}
        self._breakFeedbackDueTimeMs = {}
        self._breakFeedbackNextId = 0
        self._breakFeedbackFirstId = 1
    end
    self._breakFeedbackClockMs = 0
    self._deathPresentationEndTime = false
    self._deathPresentationHidden = false
    self._guardPlayerLockUUID = 0
    self._guardPlayerLockEnd = 0
    self._guardPlayerDodgeLockEnd = 0
    self._pendingThreeStateBreak = false
    self._threeStateHitEventArgs = { Target = 0, Launcher = 0, Operation = "" }
    self._threeStateBreakContext = { Color = 0, Launcher = 0, Magic = 0, Reason = "", ExitColor = 0, ActionId = 0, CastId = -1, Epoch = 0 }
    self._threeStateEpoch = 0
    self._threeStateRunEpoch = {}
    self._threeStateStateTreeCleaning = false
    self._threeStateExitRequested = false
    self._threeStateTerminated = false
    self._threeStateDead = false
    self._threeStateRewardSourceUUID = 0
    self._firstBallColor = false
    self._commanderRewardRunSerial = {}
    self._commanderRewardInterruptedRuns = {}
    self._commanderDeathRewardCaptured = false
    self._commanderDeathRewardCommanderUUID = 0
    self._commanderDeathRewardColor = 0
    self._commanderDeathRewardSerial = 0
    self._commanderDeathRewardPaid = false
    self._bornEffectPlayed = false
    self._guardActive = false
    self._dodgeActive = false
    self._armorActive = false
    self:ResetSkillCdRuntime()
end

function XChar8524:ResetSkillCdRuntime()
    self._skillCdNoteValues = {}
    self._skillCdNoteTimers = {}
    self._skillCdBattleTimer = 0
    self._skillCdNpcNotesInitialized = false
    self._skillCdCandidates = {}
    self._skillCdAvailable = {}
    self._skillCdDuplicateActionWarned = {}
    self._skillCdObservedActionId = false
    self._skillCdObservedCastId = false
end

---@param buffId number
---@return boolean
function XChar8524:HasBuffByKindOrId(buffId)
    return self._proxy:GetBuffStacks(self._uuid, buffId) > 0 or self._proxy:GetBuffCountByKind(self._uuid, buffId) > 0
end

---@param config table
---@return boolean
function XChar8524:IsSkillCdManagedConfig(config)
    return config ~= nil and SKILL_CD_MANAGED_TYPES[config.SkillType] == true and config.NoteKey ~= nil
end

---@param key number
---@param value number
function XChar8524:SetSkillCdNpcNote(key, value)
    -- CD Note仅在变化或初始化时写回。
    if self._skillCdNoteValues[key] ~= value then
        self._skillCdNoteValues[key] = value
        self._proxy:SetNpcNoteInt(self._uuid, key, value)
    end
end

function XChar8524:EnsureSkillCdNpcNotes()
    if not self._skillCdNpcNotesInitialized then
        self._skillCdNpcNotesInitialized = true
        self:ApplyEffectiveSkillMask()
    end
end

---@param reason string
function XChar8524:ResetThreeStateLifecycleForRestart(reason)
    self:ClearBreakFeedbackTimers()
    self:ReleaseGuardPlayerLock()
    self:ClearThreeStateFx()
    self._pendingThreeStateBreak = false
    local previousCleaning = self._threeStateStateTreeCleaning
    self._threeStateStateTreeCleaning = true
    local red = self._guardActive or self._proxy:CheckBuffByKind(self._uuid, GUARD_ARMOR_BUFF_ID) or self._proxy:CheckBuffByKind(self._uuid, GUARD_IMMUNITY_BUFF_ID) or self._proxy:CheckBuffByKind(self._uuid, GUARD_INVINCIBLE_BUFF_ID)
    local blue = self._dodgeActive or self._proxy:CheckBuffByKind(self._uuid, DODGE_ARMOR_BUFF_ID) or self._proxy:CheckBuffByKind(self._uuid, DODGE_IMMUNITY_BUFF_ID)
    local yellow = self._armorActive or self._proxy:CheckBuffByKind(self._uuid, ARMOR_ARMOR_BUFF_ID)
    local hadState = red or blue or yellow
    if hadState then
        self._threeStateEpoch = self._threeStateEpoch + 1
    end
    self:ResetThreeStateResult()
    if red then
        self._guardActive = true
        self:FinishGuardTakeover(reason)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_TAKEOVER_BUFF_ID, 0)
    end
    if blue then
        self._dodgeActive = true
        self:FinishDodgeTakeover(reason)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_TAKEOVER_BUFF_ID, 0)
    end
    if yellow then
        self._armorActive = true
        self:FinishArmorTakeover(reason)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_TAKEOVER_BUFF_ID, 0)
    end
    self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_IN_USE_BUFF_ID, 0)
    if hadState then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_ATTACK_READY_BUFF_ID, 0)
        self:StopExitedThreeStateAction()
    end
    for key in pairs(self._threeStateRunEpoch) do
        self._threeStateRunEpoch[key] = nil
    end
    self._threeStateRewardSourceUUID = 0
    self._threeStateBreakContext.ExitColor = 0
    self._threeStateStateTreeCleaning = previousCleaning
end

---@param reason string
---@param launcherUUID integer|nil
function XChar8524:ClearThreeStateTakeoverBuffsForForcedState(reason, launcherUUID)
    local sourceUUID = launcherUUID or self._threeStateRewardSourceUUID
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        if self:RequestThreeStateBreak(color, sourceUUID, 0, reason) then
            return
        end
    end
end

---@param reason string
---@param exitBuffId number
function XChar8524:ExitThreeStateByStateTreeCleanup(reason, exitBuffId)
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        local _, expected = self:ThreeStateIdsByColor(color)
        if exitBuffId == expected then
            if color == BALL_COLOR_YELLOW and self._proxy:CheckBuffByKind(self._uuid, COMMANDER_STUN_BUFF) then
                -- 013抢先退出时，先按眩晕打断结算；091和本轮奖励防重由原函数检查。
                self:ApplyCommanderInterruptionReward(color, self._threeStateRewardSourceUUID)
            end
            self:ExitThreeStateColor(color, reason)
            return
        end
    end
end

---@param actionId number
---@return number|nil
function XChar8524:ResolveSkillCdIndexByAction(actionId)
    local candidates = self._skillCdCandidates
    for index = #candidates, 1, -1 do
        candidates[index] = nil
    end
    for index, config in ipairs(NORMAL_SKILL_CD_CONFIG) do
        if self:IsSkillCdManagedConfig(config) and tonumber(config.ActionId) == tonumber(actionId) then
            candidates[#candidates + 1] = index
        end
    end
    if #candidates == 0 then
        return nil
    end
    if #candidates == 1 then
        return candidates[1]
    end
    if self:IsThreeStateModuleRunning() then
        return nil
    end
    local available = self._skillCdAvailable
    for index = #available, 1, -1 do
        available[index] = nil
    end
    for _, index in ipairs(candidates) do
        local config = NORMAL_SKILL_CD_CONFIG[index]
        if self._proxy:GetNpcNoteInt(self._uuid, config.NoteKey) ~= 0 then
            available[#available + 1] = index
        end
    end
    if #available == 1 then
        return available[1]
    end
    local targetId = 0
    local target = self._proxy:GetMaxThreatValueNpc(self._uuid)
    do
        targetId = tonumber(target) or 0
    end
    local distance = nil
    if targetId ~= 0 then
        local dist = self._proxy:GetNpcDistance(self._uuid, targetId, true)
        do
            distance = tonumber(dist)
        end
    end
    if distance ~= nil then
        local preferredType = distance >= 7 and "远距离技能" or "近距离技能"
        local pool = (#available > 0) and available or candidates
        for _, index in ipairs(pool) do
            if NORMAL_SKILL_CD_CONFIG[index].SkillType == preferredType then
                return index
            end
        end
    end
    if not self._skillCdDuplicateActionWarned[actionId] then
        self._skillCdDuplicateActionWarned[actionId] = true
        if IsDebug then
            Warning("[8524][SkillCd] " .. tostring("动作") .. " " .. tostring(actionId) .. " " .. tostring("对应多个技能节点，未能完全区分，默认使用技能序号") .. " " .. tostring(candidates[1]))
        end
    end
    return candidates[1]
end

---@param skillIndex number
function XChar8524:StartSkillCdByIndex(skillIndex)
    local config = NORMAL_SKILL_CD_CONFIG[skillIndex]
    if not self:IsSkillCdManagedConfig(config) or self._skillCdNoteTimers[skillIndex] ~= nil then
        return
    end
    local cd = config.SkillCd
    if cd > 0 then
        self._skillCdNoteTimers[skillIndex] = cd
    end
    self._skillCdBattleTimer = max(0, config.BattleCD)
    self:ApplyEffectiveSkillMask()
    if IsDebug then
        Warning("[8524][SkillCd] 技能进入CD：序号=" .. tostring(skillIndex) .. "; action=" .. tostring(config.ActionId) .. "; skillcd=" .. tostring(cd) .. "; BattleCD=" .. tostring(config.BattleCD))
    end
end

function XChar8524:UpdateSkillCdActionStart()
    -- 事件处理CD，轮询补漏新CastId。
    if not self._skillCdNpcNotesInitialized then
        return
    end
    local success, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if success and (self._skillCdObservedActionId ~= actionId or self._skillCdObservedCastId ~= castId) then
        self:OnSkillCdActionStarted(actionId, self._uuid)
    end
end

---@param dt number
function XChar8524:UpdateSkillCdNpcNoteTimers(dt)
    if not self._skillCdNpcNotesInitialized then
        return
    end
    for index, remain in pairs(self._skillCdNoteTimers) do
        remain = (tonumber(remain) or 0) - dt
        if remain <= 0 then
            self._skillCdNoteTimers[index] = nil
        else
            self._skillCdNoteTimers[index] = remain
        end
    end
    if (self._skillCdBattleTimer or 0) > 0 then
        self._skillCdBattleTimer = max(0, self._skillCdBattleTimer - dt)
    end
    self:ApplyEffectiveSkillMask()
end

function XChar8524:EnterGuardTakeover()
    if self._guardActive then
        return
    end
    self._guardActive = true
    self:ResetThreeStateRun(BALL_COLOR_RED)
end

---@param reason string
function XChar8524:ClearGuardRuntimeEffects(reason)
    self:ClearThreeStateFx(BALL_COLOR_RED)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_BLOCK_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_BODY_EFFECT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_RED_LIGHT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_ARMOR_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_IMMUNITY_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_INVINCIBLE_BUFF_ID, 0)
    if IsDebug then
        Warning("[8524][GuardTakeover] " .. tostring("clear guard runtime effects: " .. tostring(reason)))
    end
end

---@param tag table
function XChar8524:IsGuardRedAttackTag(tag)
    return GameplayTag.CSMatchAnyTag(tag, GUARD_RED_ATTACK_TAGS)
end

---@param tag table
function XChar8524:IsDodgeBlueAttackTag(tag)
    return GameplayTag.CSMatchAnyTag(tag, DODGE_BLUE_ATTACK_TAGS)
end

---@param enemyNpcUUID number
---@param magicId number
---@param reason string
function XChar8524:TryApplyMagicFromEnemyToSelf(enemyNpcUUID, magicId, reason)
    enemyNpcUUID = tonumber(enemyNpcUUID) or 0
    magicId = tonumber(magicId) or 0
    if enemyNpcUUID == 0 or enemyNpcUUID == self._uuid or magicId == 0 then
        return
    end

    self._proxy:ApplyMagic(enemyNpcUUID, self._uuid, magicId, 1, 0, 0)
end

function XChar8524:IsNpcInBeHitState()
    -- 检测受击、处决和瘫痪等强制状态。
    -- 强制受击只清091对应激活球；眩晕独立清黄。
    local result = self._proxy:CheckNpcAction(self._uuid, BeHit) or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Caught) or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Paralyzed)
    return result == true
end

function XChar8524:UpdateThreeStateBeHitCleanup()
    if self:IsNpcInBeHitState() then
        self:ClearThreeStateTakeoverBuffsForForcedState("npc entered forced interruption action")
    end
end

---@param reason string
---@param consume boolean|nil
function XChar8524:FinishGuardTakeover(reason, consume)
    self._guardActive = false
    if consume ~= false then
        self:DeleteThreeStateBall(BALL_COLOR_RED)
        self:ConsumeSignalBallBuffs(BALL_COLOR_RED)
    end
    self:ClearGuardRuntimeEffects("guard finished: " .. reason)
end

function XChar8524:EnterDodgeTakeover()
    if self._dodgeActive then
        return
    end
    self._dodgeActive = true
    self:ResetThreeStateRun(BALL_COLOR_BLUE)
end

---@param reason string
---@param consume boolean|nil
function XChar8524:FinishDodgeTakeover(reason, consume)
    if consume ~= false then
        self:DeleteThreeStateBall(BALL_COLOR_BLUE)
        self:ConsumeSignalBallBuffs(BALL_COLOR_BLUE)
    end
    self:ClearThreeStateFx(BALL_COLOR_BLUE)
    if not self._dodgeActive then
        return
    end

    self._dodgeActive = false

    -- 继续清动作、描边和提示Buff。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_LOOP_ACTION_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BODY_EFFECT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BLUE_LIGHT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_WINDOW_MARK_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_ARMOR_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_IMMUNITY_BUFF_ID, 0)

    if IsDebug then
        Warning("[8524][DodgeTakeover] " .. tostring("takeover finished: " .. tostring(reason)))
    end
end

function XChar8524:EnterArmorTakeover()
    if self._armorActive then
        return
    end
    self._armorActive = true
    self:ResetThreeStateRun(BALL_COLOR_YELLOW)
end

---@param reason string
---@param consume boolean|nil
function XChar8524:FinishArmorTakeover(reason, consume)
    if consume ~= false then
        self:DeleteThreeStateBall(BALL_COLOR_YELLOW)
        self:ConsumeSignalBallBuffs(BALL_COLOR_YELLOW)
    end
    self:ClearThreeStateFx(BALL_COLOR_YELLOW)
    if not self._armorActive then
        return
    end

    self._armorActive = false

    self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_LOOP_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_BODY_EFFECT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_MODEL_SCALE_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_STATE_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_WINDOW_MARK_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_ARMOR_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500078, 0)

    if IsDebug then
        Warning("[8524][ArmorTakeover] " .. tostring("takeover finished: " .. tostring(reason)))
    end
end

function XChar8524:UpdateBornEffect()
    if self._bornEffectPlayed then
        return
    end

    if not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Born) then
        return
    end

    self._bornEffectPlayed = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, BORN_EFFECT_MAGIC_ID, 1, 0, 0)
end

function XChar8524:UpdateDeathPresentation()
    local endTime = self._deathPresentationEndTime
    if endTime == false or self._threeStateTerminated or self._proxy:GetFightTime() < endTime then
        return
    end
    -- 先关闭计时，防止重复隐藏和播特效。
    self._deathPresentationEndTime = false
    self._deathPresentationHidden = true
    self._proxy:SetRLNpcActive(self._uuid, false)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DEATH_EFFECT_BUFF_ID, 1)
end

---@param npcUUID number
---@return boolean
function XChar8524:IsCommanderNpc(npcUUID)
    if npcUUID == 0 or not self._proxy:CheckNpc(npcUUID) or not self._proxy:IsPlayerNpc(npcUUID) then
        return false
    end
    local template = self._proxy:GetNpcTemplate(npcUUID)
    return template ~= nil and (template.Id == COMMANDER_NPC_ID or template.Id == COMMANDER_FEMALE_NPC_ID)
end

---@param launcherUUID integer
---@return boolean
function XChar8524:TryBreakThreeStateByCommanderHit(launcherUUID)
    local reason = COMMANDER_PT_HIT_REASON
    if not self._proxy:CheckBuffByKind(launcherUUID, COMMANDER_PT_BUFF_KIND) then
        local active, _, _, actionId = self._proxy:TryGetNpcSkillLifecycle(launcherUUID)
        if not active or actionId < 7000103 or actionId > 7000105 then
            return false
        end
        reason = COMMANDER_UT_HIT_REASON
    end

    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        if self._threeStateRunEpoch[color] == self._threeStateEpoch
            and self:RequestThreeStateBreak(color, launcherUUID, 0, reason, true) then
            return true
        end
    end
    return false
end

---@param launcherUUID number
---@param missileId number
function XChar8524:TryBreakArmorByMissile(launcherUUID, missileId)
    if missileId ~= ARMOR_BREAK_MISSILE_ID then
        return false
    end
    return self:BreakArmorTakeover(launcherUUID)
end

---@param launcherUUID number
---@return boolean
function XChar8524:BreakArmorTakeover(launcherUUID)
    return self:RequestThreeStateBreak(BALL_COLOR_YELLOW, launcherUUID, 0, "armor break missile", true)
end

---@param color integer
---@param launcherUUID integer
---@param magicId integer
---@param reason string
---@param useBreakAction boolean|nil 是否播放统一破防动作
---@return boolean
function XChar8524:RequestThreeStateBreak(color, launcherUUID, magicId, reason, useBreakAction)
    if self._pendingThreeStateBreak or self._threeStateExitRequested or self._threeStateStateTreeCleaning
        or not self:IsThreeStateColorRunning(color) or not self:IsThreeStateColorInUse(color)
        or self._threeStateDead or self._threeStateTerminated or self._commanderDeathRewardCaptured then
        return false
    end
    local context = self._threeStateBreakContext
    context.Color = color
    context.Launcher = launcherUUID
    context.Magic = magicId
    context.Reason = reason
    self._pendingThreeStateBreak = true
    self:CaptureThreeStateExitAction(color)
    if useBreakAction then
        -- 080等级表示球色，添加事件同步清理。
        self._proxy:ApplyMagic(self._uuid, self._uuid, THREE_STATE_BREAK_BUFF_ID, color)
    end
    -- 080未清理时，补加当前色清理Buff。
    if self:IsThreeStateColorRunning(color) then
        local buffId = color == BALL_COLOR_RED and GUARD_BREAK_BUFF_ID
            or (color == BALL_COLOR_BLUE and DODGE_BREAK_BUFF_ID or ARMOR_BREAK_EXIT_BUFF_ID)
        self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
    end
    self._pendingThreeStateBreak = false
    return not self:IsThreeStateColorRunning(color)
end

---@param color integer
---@param casterUUID integer|nil
function XChar8524:ResolveThreeStateBreak(color, casterUUID)
    local context = self._threeStateBreakContext
    local ownBreak = self._pendingThreeStateBreak and context.Color == color
    local launcherUUID = ownBreak and context.Launcher or casterUUID or 0
    local reason = ownBreak and context.Reason or "break buff"
    local magicId = ownBreak and context.Magic or 0
    if self._threeStateStateTreeCleaning or not self:IsThreeStateColorRunning(color) or not self:IsThreeStateColorInUse(color) then
        return
    end
    -- 有效破防查攻击者8500981，不刷新已有CD。
    local attackerUUID = launcherUUID
    if attackerUUID == 0 or attackerUUID == self._uuid then
        attackerUUID = self._threeStateRewardSourceUUID
    end
    -- 清球前读取实际攻击者标记；有7100717时只保留本色特效子弹。
    local skipPresentationBuffs = attackerUUID ~= 0 and attackerUUID ~= self._uuid and self._proxy:CheckNpc(attackerUUID) and self._proxy:GetBuffStacks(attackerUUID, BREAK_PRESENTATION_SUPPRESS_BUFF_ID) > 0
    local useFastFeedback = false
    local playExtraFeedback = reason ~= COMMANDER_UT_HIT_REASON and reason ~= COMMANDER_PT_HIT_REASON
    if playExtraFeedback then
        useFastFeedback = self:SelectFastBreakFeedback(attackerUUID, THREE_STATE_BREAK_FEEDBACK_CD_BUFF_ID)
    end
    self:ApplyCommanderInterruptionReward(color, launcherUUID)
    self:ExitThreeStateColor(color, reason, true)
    if skipPresentationBuffs then
        self:PlayThreeStateBreakEffect(color, useFastFeedback)
    else
        self:PlayThreeStateInterruptionFeedback(color, launcherUUID, reason, useFastFeedback)
        if playExtraFeedback then
            self:PlayThreeStateBreakAdditionalFeedback(attackerUUID, useFastFeedback)
        end
    end
    if magicId ~= 0 and launcherUUID ~= 0 and self._proxy:CheckNpc(launcherUUID) then
        self:TryApplyMagicFromEnemyToSelf(launcherUUID, magicId, reason)
    end
end

--#region 三状态弹反与被打断表现（集中管理）
-- 此区只管表现，判定和奖励走原流程。
-- 破防动作由树播放，指挥官精格由角色处理。

---@param attackerUUID integer 实际攻击者。
---@param useFastFeedback boolean true快版，false慢版。
function XChar8524:PlayThreeStateBreakAdditionalFeedback(attackerUUID, useFastFeedback)
    local proxy = self._proxy
    local magicIds = SLOW_THREE_STATE_BREAK_MAGIC_IDS
    local pauseMagicId = SLOW_THREE_STATE_BREAK_PAUSE_MAGIC_ID
    if useFastFeedback then
        magicIds = FAST_THREE_STATE_BREAK_MAGIC_IDS
        pauseMagicId = FAST_THREE_STATE_BREAK_PAUSE_MAGIC_ID
    end
    if attackerUUID ~= 0 and attackerUUID ~= self._uuid and proxy:CheckNpc(attackerUUID) and not proxy:IsNpcDead(attackerUUID) then
        for _, magicId in ipairs(magicIds) do
            proxy:ApplyMagic(self._uuid, attackerUUID, magicId, 1, 0, 1)
        end
        -- 攻击者镜头表现和顿帧。
        proxy:ApplyMagic(self._uuid, attackerUUID, pauseMagicId, 1, 0, 1)
    end
    -- 怪物自身顿帧，不依赖攻击者仍然存在；UT/PT由调用入口排除。
    proxy:ApplyMagic(self._uuid, self._uuid, pauseMagicId, 1, 0, 1)
end

---@param targetUUID integer 弹反目标指挥官
---@return boolean 弹反动作是否成功启动
function XChar8524:PlayGuardCounterFeedback(targetUUID)
    -- 红格挡弹反播8500003，并锁定指挥官硬直。
    self._proxy:AbortAction(self._uuid, true)
    if not self._guardActive or self._threeStateDead or self._threeStateTerminated then
        return false
    end
    local ball = self._proxy:GetBallSlotContext(THREE_STATE_BALL_SLOT, self._uuid)
    if ball.Color ~= BALL_COLOR_RED or ball.State ~= BALL_STATE_ACTIVE
        or not self._proxy:CheckBuffByKind(self._uuid, GUARD_TAKEOVER_BUFF_ID)
        or self._proxy:CheckNpcAction(self._uuid, BeHit) then
        return false
    end
    local played = self._proxy:CastActionToTarget(self._uuid, GUARD_COUNTER_ACTION_ID, targetUUID)
    if played then
        self:NotifyGuardParryCommander(targetUUID)
    end
    return played
end

---@param color integer 被打断的本轮球色
---@param launcherUUID integer 触发本次打断的来源NPC
---@param reason string 原破球流程记录的触发原因
---@param useFastFeedback boolean true使用快版，false使用慢版。
function XChar8524:PlayThreeStateInterruptionFeedback(color, launcherUUID, reason, useFastFeedback)
    if reason == "red attack" then
        -- 红攻破红：红色破防和护盾碎。
        self:PlayThreeStateColorBreakFeedback(BALL_COLOR_RED, useFastFeedback)
    elseif reason == "blue attack" then
        -- 蓝攻破蓝：蓝色破防和闪避烟。
        self:PlayThreeStateColorBreakFeedback(BALL_COLOR_BLUE, useFastFeedback)
    elseif reason == "armor break missile" then
        -- 700007301精格破黄，角色反馈自行处理。
        self:PlayThreeStateColorBreakFeedback(BALL_COLOR_YELLOW, useFastFeedback)
    elseif reason == "parry success confirmed" then
        -- 红球弹刀播本色破防。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    elseif reason == COMMANDER_UT_HIT_REASON then
        -- UT破球：本色特效，无额外顿帧。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    elseif reason == COMMANDER_PT_HIT_REASON then
        -- PT破球：本色特效，无额外顿帧。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    elseif reason == "NpcBrokenBefore" then
        -- 破韧清球播本色特效，破韧反馈单独播放。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    elseif color == BALL_COLOR_YELLOW and self._proxy:CheckBuffByKind(self._uuid, COMMANDER_STUN_BUFF) then
        -- 7100539眩晕清黄，动作由树播放。
        self:PlayThreeStateColorBreakFeedback(BALL_COLOR_YELLOW, useFastFeedback)
    elseif reason == "npc entered forced interruption action" and self._proxy:CheckNpcAction(self._uuid, ENpcAction.Caught) then
        -- 处决清球播本色特效，不覆盖处决动作。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    elseif reason == "npc entered forced interruption action" and self._proxy:CheckNpcAction(self._uuid, ENpcAction.Paralyzed) then
        -- 瘫痪清球播本色特效，不覆盖动作。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    elseif reason == "npc entered forced interruption action" then
        -- 硬直清球播本色特效，不覆盖受击动作。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    else
        -- 外部清理Buff按当前球色播放。
        self:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    end
end

---@param color integer 被打断的本轮球色
---@param useFastFeedback boolean true使用快版，false使用慢版。
function XChar8524:PlayThreeStateColorBreakFeedback(color, useFastFeedback)
    self:PlayThreeStateBreakEffect(color, useFastFeedback)
    if color == BALL_COLOR_BLUE then
        self:PlayThreeStateFx("dodge_hit_large", useFastFeedback)
    end
end



---@param targetUUID number
function XChar8524:NotifyGuardParryCommander(targetUUID)
    if not IsClient or targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) or not self._proxy:IsPlayerNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
        return
    end
    local played = self._proxy:CastSkillActionToNpcNotCheck(targetUUID, GUARD_PLAYER_PARRY_ACTION_ID, self._uuid, 0, GUARD_PLAYER_LOCK_DURATION)
    if not played then
        Error("[8524][GuardTakeover] Attack98播放失败；目标UUID=" .. tostring(targetUUID) .. "; actionId=" .. tostring(GUARD_PLAYER_PARRY_ACTION_ID))
        return
    end
    -- 切动作会同步回调，宿主退出后不加新锁。
    if self._threeStateTerminated or self._threeStateDead or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if self._guardPlayerLockUUID ~= targetUUID then
        self:ReleaseGuardPlayerLock()
        self._guardPlayerLockUUID = targetUUID
        local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_COUNT_NOTE_KEY))
        self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_COUNT_NOTE_KEY, count + 1)
        if count == 0 then
            for _, key in ipairs(GUARD_PLAYER_LOCK_KEYS) do
                self._proxy:SetMonsterButtonOpEnabled(key, targetUUID, false)
            end
        end
    end
    -- 重复命中延长本宿主锁，闪避开放后可重新加锁。
    if self._guardPlayerDodgeLockEnd == 0 then
        local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY))
        self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY, count + 1)
        if count == 0 then
            self._proxy:SetMonsterButtonOpEnabled(ENpcOperationKey.Dodge, targetUUID, false)
        end
    end
    local now = self._proxy:GetFightTime()
    self._guardPlayerLockEnd = now + GUARD_PLAYER_LOCK_DURATION
    self._guardPlayerDodgeLockEnd = now + GUARD_PLAYER_DODGE_LOCK_DURATION
    self._proxy:SetNpcNoteInt(self._uuid, GUARD_PLAYER_LOCK_TARGET_NOTE_KEY, targetUUID)
    self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_END_NOTE_KEY, self._guardPlayerLockEnd)
    self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY, self._guardPlayerDodgeLockEnd)
end



---@param feedbackNpcUUID number 造成此次普通破韧的攻击者
---@param useFastFeedback boolean true使用快版，false使用慢版。
---@param skipPresentationBuffs boolean 攻击者有7100717时跳过双方表现Buff，仅发射子弹。
function XChar8524:ApplyBreakHitFeedback(feedbackNpcUUID, useFastFeedback, skipPresentationBuffs)
    -- 破韧快慢版由8500982决定，延迟子弹固定本次参数。
    local cameraMagicIds = SLOW_NORMAL_BREAK_CAMERA_MAGIC_IDS
    local pauseMagicId = SLOW_NORMAL_BREAK_PAUSE_MAGIC_ID
    local missile1Id = 8500007
    local missile2Id = 8500008
    local missile3Id = 8500009
    local missile1Delay = SLOW_NORMAL_BREAK_MISSILE_1_DELAY_SECONDS
    local missile2Delay = SLOW_NORMAL_BREAK_MISSILE_2_DELAY_SECONDS
    local missile3Delay = SLOW_NORMAL_BREAK_MISSILE_3_DELAY_SECONDS
    if useFastFeedback then
        cameraMagicIds = FAST_NORMAL_BREAK_CAMERA_MAGIC_IDS
        pauseMagicId = FAST_NORMAL_BREAK_PAUSE_MAGIC_ID
        missile1Id = FAST_NORMAL_BREAK_MISSILE_1_ID
        missile2Id = FAST_NORMAL_BREAK_MISSILE_2_ID
        missile3Id = FAST_NORMAL_BREAK_MISSILE_3_ID
        missile1Delay = FAST_NORMAL_BREAK_MISSILE_1_DELAY_SECONDS
        missile2Delay = FAST_NORMAL_BREAK_MISSILE_2_DELAY_SECONDS
        missile3Delay = FAST_NORMAL_BREAK_MISSILE_3_DELAY_SECONDS
    end
    if not skipPresentationBuffs then
        -- 列表效果施加给有效破韧攻击者。
        if feedbackNpcUUID ~= 0 and self._proxy:CheckNpc(feedbackNpcUUID) and not self._proxy:IsNpcDead(feedbackNpcUUID) then
            for _, magicId in ipairs(cameraMagicIds) do
                self._proxy:ApplyMagic(self._uuid, feedbackNpcUUID, magicId, 0, 0, 0)
            end
            -- 攻击者顿帧。
            self._proxy:ApplyMagic(self._uuid, feedbackNpcUUID, pauseMagicId, 0, 0, 0)
        end
        -- 怪物顿帧，不依赖攻击者存在。
        self._proxy:ApplyMagic(self._uuid, self._uuid, pauseMagicId, 0, 0, 0)
    end
    -- 破韧子弹按8500003的HitCase定位，保留原子弹和延迟，等级1。
    self:LaunchBreakFeedbackMissile(missile1Id, missile1Delay)
    self:LaunchBreakFeedbackMissile(missile2Id, missile2Delay)
    self:LaunchBreakFeedbackMissile(missile3Id, missile3Delay)
end

---@param missileId integer
---@param delaySeconds number
---@param positionX number|nil 传坐标时固定出生位置；不传时使用8500003的骨骼和偏移配置。
---@param positionY number|nil
---@param positionZ number|nil
---@param companionMissileId integer|nil 同时发射的附属特效子弹，红格挡使用8500013。
function XChar8524:LaunchBreakFeedbackMissile(missileId, delaySeconds, positionX, positionY, positionZ, companionMissileId)
    if delaySeconds <= 0 then
        if positionX == nil then
            self._proxy:LaunchMissile(self._uuid, self._uuid, 8500003, missileId, 1)
            if companionMissileId then
                self._proxy:LaunchMissile(self._uuid, self._uuid, 8500003, companionMissileId, 1)
            end
        else
            self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 8500003, missileId, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
            if companionMissileId then
                self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 8500003, companionMissileId, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
            end
        end
        return
    end
    local timerId = self._breakFeedbackNextId + 1
    self._breakFeedbackNextId = timerId
    self._breakFeedbackDueTimeMs[timerId] = self._breakFeedbackClockMs + floor(delaySeconds * 1000)
    -- 闭包保留本次子弹、出生位置及附属子弹，各次发射独立保存。
    self._breakFeedbackCallbacks[timerId] = function()
        if self._threeStateTerminated or self._threeStateDead or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
            return
        end
        if positionX == nil then
            self._proxy:LaunchMissile(self._uuid, self._uuid, 8500003, missileId, 1)
            if companionMissileId then
                self._proxy:LaunchMissile(self._uuid, self._uuid, 8500003, companionMissileId, 1)
            end
        else
            self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 8500003, missileId, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
            if companionMissileId then
                self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 8500003, companionMissileId, positionX, positionY, positionZ, positionX, positionY, positionZ, 1)
            end
        end
    end
end

---@param dt number
function XChar8524:UpdateBreakFeedbackTimers(dt)
    -- 沿用原计时器每次Update的毫秒累加口径，不使用墙钟时间。
    self._breakFeedbackClockMs = self._breakFeedbackClockMs + floor(dt * 1000)
    local firstId = self._breakFeedbackFirstId
    local lastId = self._breakFeedbackNextId
    if firstId > lastId then
        return
    end
    local callbacks = self._breakFeedbackCallbacks
    local dueTimeMs = self._breakFeedbackDueTimeMs
    local clockMs = self._breakFeedbackClockMs
    -- 固定本轮上限，执行期间新增的任务留到下一次Update。
    for timerId = firstId, lastId do
        if timerId < self._breakFeedbackFirstId then
            return
        end
        local callback = callbacks[timerId]
        if callback and clockMs >= dueTimeMs[timerId] then
            if self._threeStateTerminated or self._threeStateDead or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
                self:ClearBreakFeedbackTimers()
                return
            end
            -- 先移除再执行，回调内的死亡、失控或清理不会重复处理当前任务。
            callbacks[timerId] = nil
            dueTimeMs[timerId] = nil
            callback()
        end
    end
    while self._breakFeedbackFirstId <= self._breakFeedbackNextId and not callbacks[self._breakFeedbackFirstId] do
        self._breakFeedbackFirstId = self._breakFeedbackFirstId + 1
    end
end

function XChar8524:ClearBreakFeedbackTimers()
    local callbacks = self._breakFeedbackCallbacks
    local dueTimeMs = self._breakFeedbackDueTimeMs
    for timerId in pairs(callbacks) do
        callbacks[timerId] = nil
        dueTimeMs[timerId] = nil
    end
    -- 不复用编号，清理后新增的任务不会与本轮旧任务混在一起。
    self._breakFeedbackFirstId = self._breakFeedbackNextId + 1
end

---@param color integer 三状态原颜色：1红、2蓝、3黄
---@param useFastFeedback boolean true使用快版，false使用慢版。
function XChar8524:PlayThreeStateBreakEffect(color, useFastFeedback)
    if not IsClient then
        return
    end
    local missileId = SLOW_RED_BREAK_MISSILE_ID
    local delaySeconds = SLOW_RED_BREAK_MISSILE_DELAY_SECONDS
    if color == BALL_COLOR_BLUE then
        missileId = SLOW_BLUE_BREAK_MISSILE_ID
        delaySeconds = SLOW_BLUE_BREAK_MISSILE_DELAY_SECONDS
    elseif color == BALL_COLOR_YELLOW then
        missileId = SLOW_YELLOW_BREAK_MISSILE_ID
        delaySeconds = SLOW_YELLOW_BREAK_MISSILE_DELAY_SECONDS
    end
    if useFastFeedback then
        if color == BALL_COLOR_RED then
            missileId = FAST_RED_BREAK_MISSILE_ID
            delaySeconds = FAST_RED_BREAK_MISSILE_DELAY_SECONDS
        elseif color == BALL_COLOR_BLUE then
            missileId = FAST_BLUE_BREAK_MISSILE_ID
            delaySeconds = FAST_BLUE_BREAK_MISSILE_DELAY_SECONDS
        else
            missileId = FAST_YELLOW_BREAK_MISSILE_ID
            delaySeconds = FAST_YELLOW_BREAK_MISSILE_DELAY_SECONDS
        end
    end
    -- 三状态退出按8500003定位，延迟发射时读取骨骼和偏移；红盾碎同帧发射。
    if color == BALL_COLOR_RED then
        self:LaunchBreakFeedbackMissile(missileId, delaySeconds, nil, nil, nil, RED_GUARD_BREAK_MISSILE_ID)
    else
        self:LaunchBreakFeedbackMissile(missileId, delaySeconds)
    end
end

---@param key string
---@param useFastFeedback boolean true使用快版，false使用慢版。
function XChar8524:PlayThreeStateFx(key, useFastFeedback)
    if not IsClient or self._threeStateTerminated or self._threeStateDead then
        return false
    end
    local config = THREE_STATE_FX_CONFIG[key]
    if config == nil or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return false
    end
    local buffId = config.BuffId
    if useFastFeedback then
        if key == "dodge_hit_large" then
            buffId = FAST_DODGE_BREAK_EFFECT_BUFF_ID
        end
    end
    -- 普通受击用原配置，破防用当次快慢版。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1, 0, 0)
    return true
end

---@param color number|nil
function XChar8524:ClearThreeStateFx(color)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    for _, config in pairs(THREE_STATE_FX_CONFIG) do
        if color == nil or config.Owner == color then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, config.BuffId, 0)
        end
    end
    -- 清理两版附属特效，相同ID只清一次。
    if (color == nil or color == BALL_COLOR_BLUE) and FAST_DODGE_BREAK_EFFECT_BUFF_ID ~= THREE_STATE_FX_CONFIG.dodge_hit_large.BuffId then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, FAST_DODGE_BREAK_EFFECT_BUFF_ID, 0)
    end
end

--#endregion

---@param commanderUUID number
---@param level number 1为击杀5000PT，3为破球3000PT。
---@param reason string
---@return boolean 是否已提交奖励效果。
function XChar8524:ApplyCommanderPtReward(commanderUUID, level, reason)
    -- 非指挥官或无来源时静默跳过奖励。
    if not self:IsCommanderNpc(commanderUUID) then
        return false
    end
    if self._proxy:IsNpcDead(commanderUUID) then
        Error("[8524][SignalBall] PT奖励未提交；目标UUID=" .. tostring(commanderUUID) .. "; 原因=" .. reason)
        return false
    end
    if level == 3 then
        -- 每次有效破球记录一层3000PT收益，由指挥官身上的Buff判断PT状态并发奖。
        self._proxy:ApplyMagic(commanderUUID, commanderUUID, COMMANDER_BREAK_REWARD_BUFF_ID, 1)
    else
        -- 每次击杀记录一层5000PT收益，与破球收益独立缓存。
        self._proxy:ApplyMagic(commanderUUID, commanderUUID, COMMANDER_KILL_REWARD_BUFF_ID, 1)
    end
    return true
end

---@param color integer
---@param launcherUUID integer
function XChar8524:ApplyCommanderInterruptionReward(color, launcherUUID)
    if self._threeStateTerminated or self._commanderDeathRewardPaid
        or not self:IsThreeStateColorRunning(color) or not self:IsThreeStateColorInUse(color)
        or self._threeStateRunEpoch[color] ~= self._threeStateEpoch then
        return
    end
    local serial = self._commanderRewardRunSerial[color] or 0
    if self._commanderRewardInterruptedRuns[color] == serial then
        return
    end
    local commanderUUID = launcherUUID
    if commanderUUID == 0 or commanderUUID == self._uuid then
        commanderUUID = self._threeStateRewardSourceUUID
    end
    -- 奖励只给实际指挥官来源。
    if not self:IsCommanderNpc(commanderUUID) then
        return
    end
    self._commanderRewardInterruptedRuns[color] = serial
    self:ApplyCommanderPtReward(commanderUUID, 3, "three-state interrupted")
end

---@param killerUUID integer
function XChar8524:CaptureCommanderDeathReward(killerUUID)
    if self:IsCommanderNpc(killerUUID) then
        self._commanderDeathRewardCommanderUUID = killerUUID
    end
    if not self._commanderDeathRewardCaptured then
        self._commanderDeathRewardCaptured = true
        -- 清理前记录使用中球，留待死亡结算。
        for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
            if self:IsThreeStateColorRunning(color) and self:IsThreeStateColorInUse(color) then
                self._commanderDeathRewardColor = color
                self._commanderDeathRewardSerial = self._commanderRewardRunSerial[color] or 0
                break
            end
        end
    end
end

---@param color number
function XChar8524:ResetThreeStateRun(color)
    self._proxy:SetNpcNoteInt(self._uuid, THREE_STATE_RESULT_NOTE, 0)
    self._commanderRewardRunSerial[color] = (self._commanderRewardRunSerial[color] or 0) + 1
    self._threeStateRunEpoch[color] = self._threeStateEpoch
    self._threeStateRewardSourceUUID = 0
end

function XChar8524:PollThreeStateExitBuffs()
    if self._guardActive and self:HasBuffByKindOrId(GUARD_EXIT_CLEANUP_BUFF_ID) then
        self:ExitThreeStateByStateTreeCleanup("existing 011", GUARD_EXIT_CLEANUP_BUFF_ID)
    end
    if self._dodgeActive and self:HasBuffByKindOrId(DODGE_EXIT_CLEANUP_BUFF_ID) then
        self:ExitThreeStateByStateTreeCleanup("existing 012", DODGE_EXIT_CLEANUP_BUFF_ID)
    end
    if self._armorActive and self:HasBuffByKindOrId(ARMOR_EXIT_CLEANUP_BUFF_ID) then
        self:ExitThreeStateByStateTreeCleanup("existing 013", ARMOR_EXIT_CLEANUP_BUFF_ID)
    end
end

function XChar8524:ApplyEffectiveSkillMask()
    if not self._skillCdNpcNotesInitialized then
        return
    end
    for index, config in ipairs(NORMAL_SKILL_CD_CONFIG) do
        -- 仅带NoteKey的普通技能写回CD。
        if self:IsSkillCdManagedConfig(config) then
            self:SetSkillCdNpcNote(config.NoteKey, self._skillCdNoteTimers[index] and 0 or 1)
        end
    end
    self:SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, self._skillCdBattleTimer <= 0 and 1 or 0)
end

function XChar8524:PrepareThreeStateFromSignalBuff()
    if self._threeStateDead or self._threeStateTerminated or self._threeStateStateTreeCleaning or self:IsThreeStateModuleRunning() then
        return
    end
    if self:IsNpcInBeHitState() or self._proxy:CheckBuffByKind(self._uuid, THREE_STATE_BREAK_BUFF_ID) then
        return
    end
    local uuid = self._uuid
    if self._proxy:CheckBuffByKind(uuid, GUARD_TAKEOVER_BUFF_ID) or self._proxy:CheckBuffByKind(uuid, DODGE_TAKEOVER_BUFF_ID)
        or self._proxy:CheckBuffByKind(uuid, ARMOR_TAKEOVER_BUFF_ID) or self._proxy:CheckBuffByKind(uuid, THREE_STATE_BALL_GRAY_BUFF)
        or self._proxy:CheckBuffByKind(uuid, COMMANDER_STUN_BUFF) then
        return
    end
    -- 只处理外部加球，不自动轮转。
    local queuedBall = self._proxy:GetBallSlotContext(THREE_STATE_BALL_SLOT, uuid)
    local queuedColor = queuedBall.Color
    if queuedBall.Index ~= 0 and queuedColor >= BALL_COLOR_RED and queuedColor <= BALL_COLOR_YELLOW then
        self._proxy:ApplyMagic(uuid, uuid, self:ThreeStateIdsByColor(queuedColor), 1)
        return
    end
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        for _, rule in ipairs(SIGNAL_BALL_BUFF_RULES) do
            for _, requestedColor in ipairs(rule.Colors) do
                if requestedColor == color and self._proxy:CheckBuffByKind(uuid, rule.BuffId) then
                    self._proxy:ApplyMagic(uuid, uuid, self:ThreeStateIdsByColor(color), 1)
                    return
                end
            end
        end
    end
end

function XChar8524:ResetThreeStateResult()
    -- 状态树按破防和退出Buff跳转。
    self._proxy:SetNpcNoteInt(self._uuid, THREE_STATE_RESULT_NOTE, 0)
end

---@param color number
function XChar8524:ThreeStateIdsByColor(color)
    if color == BALL_COLOR_RED then
        return GUARD_TAKEOVER_BUFF_ID, GUARD_EXIT_CLEANUP_BUFF_ID
    end
    if color == BALL_COLOR_BLUE then
        return DODGE_TAKEOVER_BUFF_ID, DODGE_EXIT_CLEANUP_BUFF_ID
    end
    return ARMOR_TAKEOVER_BUFF_ID, ARMOR_EXIT_CLEANUP_BUFF_ID
end

---@param color number
function XChar8524:IsThreeStateColorRunning(color)
    if color == BALL_COLOR_RED then
        return self._guardActive == true
    end
    if color == BALL_COLOR_BLUE then
        return self._dodgeActive == true
    end
    return self._armorActive == true
end

---@param color number
---@param reason string
---@param consume boolean|nil
function XChar8524:FinishThreeStateColor(color, reason, consume)
    if color == BALL_COLOR_RED then
        self:FinishGuardTakeover(reason, consume)
    elseif color == BALL_COLOR_BLUE then
        self:FinishDodgeTakeover(reason, consume)
    else
        self:FinishArmorTakeover(reason, consume)
    end
end

---@param color number
function XChar8524:CaptureThreeStateExitAction(color)
    local context = self._threeStateBreakContext
    local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    local hasLife, _, _, lifeActionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    context.ExitColor = color
    context.Epoch = self._threeStateEpoch
    context.ActionId = hasAction and actionId or 0
    context.CastId = hasAction and hasLife and lifeActionId == actionId and castId >= 0 and castId or -1
end

---@param color number
---@param reason string
---@param covered boolean|nil
function XChar8524:ExitThreeStateColor(color, reason, covered)
    if self._threeStateStateTreeCleaning or not self:IsThreeStateColorRunning(color) then
        return
    end
    -- 先记录本轮，避免同步回调误清新动作。
    local epoch = self._threeStateEpoch
    local started = self:IsThreeStateColorInUse(color) and self._threeStateRunEpoch[color] == epoch
    local context = self._threeStateBreakContext
    if context.ExitColor ~= color or context.Epoch ~= epoch then
        self:CaptureThreeStateExitAction(color)
    end
    local actionId = context.ActionId
    local castId = context.CastId >= 0 and context.CastId or nil
    self._threeStateStateTreeCleaning = true
    self:ResetThreeStateResult()
    if started and color == BALL_COLOR_YELLOW then
        -- 黄球退出立即用8500702覆盖技能霸体。
        self._proxy:ApplyMagic(self._uuid, self._uuid, ARMOR_ACTION_CLEANUP_BUFF_ID, 1)
    end
    if covered and started then
        self:DeleteThreeStateBall(color)
        self:ConsumeSignalBallBuffs(color)
    else
        self:FinishThreeStateColor(color, reason, started)
        if not started then
            local ball = self._proxy:GetBallSlotContext(THREE_STATE_BALL_SLOT, self._uuid)
            if ball.Color == color and (ball.State == BALL_STATE_ACTIVE or ball.State == BALL_STATE_HIGHLIGHT) then
                self._proxy:SetBallSlotState(THREE_STATE_BALL_INACTIVE, THREE_STATE_BALL_SLOT, self._uuid)
            end
        end
    end
    if not covered then
        if started then
            local buffId = self:ThreeStateIdsByColor(color)
            self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_ATTACK_READY_BUFF_ID, 0)
    end
    self:StopExitedThreeStateAction(epoch, actionId, castId)
    if color == BALL_COLOR_RED then
        self._guardActive = false
    elseif color == BALL_COLOR_BLUE then
        self._dodgeActive = false
    else
        self._armorActive = false
    end
    if started and epoch == self._threeStateEpoch then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_IN_USE_BUFF_ID, 0)
    end
    context.ExitColor = 0
    self._threeStateStateTreeCleaning = false
end

---@param expectedEpoch number|nil
---@param expectedActionId number|nil
---@param expectedCastId number|nil
---@return boolean
function XChar8524:StopExitedThreeStateAction(expectedEpoch, expectedActionId, expectedCastId)
    if expectedEpoch and expectedEpoch ~= self._threeStateEpoch then
        return true
    end
    if self:IsNpcInBeHitState() or not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Skill) then
        return true
    end
    if expectedActionId then
        local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if expectedActionId == 0 or not hasAction or actionId ~= expectedActionId then
            return true
        end
    end
    if expectedCastId then
        local hasLife, _, _, _, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        if not hasLife or castId ~= expectedCastId then
            return true
        end
    end
    self._proxy:AbortAction(self._uuid, true)
    return true
end

function XChar8524:UpdateGuardPlayerLock()
    local targetUUID = self._guardPlayerLockUUID
    if targetUUID == 0 then
        return
    end
    local now = self._proxy:GetFightTime()
    if not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) or now >= self._guardPlayerLockEnd then
        self:ReleaseGuardPlayerLock()
    elseif self._guardPlayerDodgeLockEnd ~= 0 and now >= self._guardPlayerDodgeLockEnd then
        self:ReleaseGuardPlayerDodgeLock()
    end
end

---@param targetUUID number
function XChar8524:OpenGuardPlayerDodgeActionWindow(targetUUID)
    local flagKey = GUARD_PLAYER_DODGE_LOCK_NOTE_KEY + #GUARD_PLAYER_LOCK_KEYS.DodgeActionIds + 1
    if self._proxy:GetNpcNoteInt(targetUUID, flagKey) ~= 0 then
        return
    end
    local hasParryAction, _, antiPriority = self._proxy:TryGetActionPriority(targetUUID, GUARD_PLAYER_PARRY_ACTION_ID)
    if not hasParryAction then
        Error("[8524][GuardTakeover] 无法读取Attack98抗打断优先级；目标UUID=" .. tostring(targetUUID))
        return
    end
    self._proxy:SetNpcNoteInt(targetUUID, flagKey, 1)
    for index, actionId in ipairs(GUARD_PLAYER_LOCK_KEYS.DodgeActionIds) do
        local hasAction, priority = self._proxy:TryGetActionPriority(targetUUID, actionId)
        if hasAction then
            self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY + index, priority)
            self._proxy:SetActionPriority(targetUUID, actionId, max(priority, antiPriority + 1))
        else
            Error("[8524][GuardTakeover] 玩家缺少闪避组动作；目标UUID=" .. tostring(targetUUID) .. "; actionId=" .. tostring(actionId))
        end
    end
end

---@param targetUUID number
function XChar8524:RestoreGuardPlayerDodgeActionPriority(targetUUID)
    local flagKey = GUARD_PLAYER_DODGE_LOCK_NOTE_KEY + #GUARD_PLAYER_LOCK_KEYS.DodgeActionIds + 1
    if self._proxy:GetNpcNoteInt(targetUUID, flagKey) == 0 then
        return
    end
    for index, actionId in ipairs(GUARD_PLAYER_LOCK_KEYS.DodgeActionIds) do
        local noteKey = GUARD_PLAYER_DODGE_LOCK_NOTE_KEY + index
        self._proxy:SetActionPriority(targetUUID, actionId, self._proxy:GetNpcNoteInt(targetUUID, noteKey))
        self._proxy:SetNpcNoteInt(targetUUID, noteKey, 0)
    end
    self._proxy:SetNpcNoteInt(targetUUID, flagKey, 0)
end

function XChar8524:ReleaseGuardPlayerDodgeLock()
    if self._guardPlayerDodgeLockEnd == 0 then
        return
    end
    local targetUUID = self._guardPlayerLockUUID
    self._guardPlayerDodgeLockEnd = 0
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY, 0)
    end
    if not self._proxy:CheckNpc(targetUUID) then
        return
    end
    local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY) - 1)
    self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_DODGE_LOCK_NOTE_KEY, count)
    if count == 0 then
        if not self._proxy:IsNpcDead(targetUUID) then
            self:OpenGuardPlayerDodgeActionWindow(targetUUID)
        end
        self._proxy:SetMonsterButtonOpEnabled(ENpcOperationKey.Dodge, targetUUID, true)
        if IsDebug then
            Warning("[8524][GuardTakeover] 玩家闪避锁释放，并开放Attack98闪避打断；目标UUID=" .. tostring(targetUUID))
        end
    end
end

function XChar8524:ReleaseGuardPlayerLock()
    local targetUUID = self._guardPlayerLockUUID
    if targetUUID == 0 then
        return
    end
    self:ReleaseGuardPlayerDodgeLock()
    self._guardPlayerLockUUID = 0
    self._guardPlayerLockEnd = 0
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:SetNpcNoteInt(self._uuid, GUARD_PLAYER_LOCK_TARGET_NOTE_KEY, 0)
        self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_END_NOTE_KEY, 0)
    end
    if not self._proxy:CheckNpc(targetUUID) then
        return
    end
    local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_COUNT_NOTE_KEY) - 1)
    self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_COUNT_NOTE_KEY, count)
    if count == 0 then
        self:RestoreGuardPlayerDodgeActionPriority(targetUUID)
        for _, key in ipairs(GUARD_PLAYER_LOCK_KEYS) do
            self._proxy:SetMonsterButtonOpEnabled(key, targetUUID, true)
        end
    end
end

---@param color integer
function XChar8524:EnsureQueuedThreeStateBall(color)
    -- 球按到达顺序保留，同色不重复添加。
    for index = 1, 3 do
        local ball = self._proxy:GetBallSlotContext(index, self._uuid)
        if ball.Color == color then
            return
        end
        if ball.Index == 0 then
            break
        end
    end
    self._proxy:AddBall(color, 1, self._uuid)
    self:PublishFirstBallColor()
end

function XChar8524:UpdateLowHpBuff()

    if self._lowHpBuffApplied then

        return

    end

    if self._proxy:IsNpcDead(self._uuid) then

        return

    end

    local hpRate = self._proxy:GetNpcAttribRate(self._uuid, ENpcAttrib.Life) or 1

    if hpRate > LOW_HP_BUFF_RATE then

        return

    end

    if self._proxy:GetBuffCountByKind(self._uuid, LOW_HP_BUFF_ID) <= 0 then

        self._proxy:AddBuff(self._uuid, LOW_HP_BUFF_ID)

    end

    self._lowHpBuffApplied = true

end

---@param attackerUUID integer 实际触发破防或破韧的攻击者。
---@param cooldownBuffId integer 对应表现的计时标记Buff。
---@return boolean 已有标记使用快版，无标记使用慢版并施加标记。
function XChar8524:SelectFastBreakFeedback(attackerUUID, cooldownBuffId)
    local proxy = self._proxy
    if attackerUUID == 0 or attackerUUID == self._uuid or not proxy:CheckNpc(attackerUUID) or proxy:IsNpcDead(attackerUUID) then
        return false
    end
    if proxy:CheckBuffByKind(attackerUUID, cooldownBuffId) then
        return true
    end
    -- 无标记走慢版并挂CD，有标记不刷新。
    proxy:ApplyMagic(self._uuid, attackerUUID, cooldownBuffId, 1, 0, 1)
    return false
end

return XChar8524
