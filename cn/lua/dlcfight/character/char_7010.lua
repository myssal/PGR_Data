-- ============================================================================
-- 基础定义：加载 Haru2 角色基类并注册 7010 角色脚本。
-- ============================================================================

---Haru2 角色公共基类。
---@type XHaru2CharBase
local Base = require("Gameplay/Haru2Fight/XHaru2CharBase") -- 加载角色公共生命周期和事件处理能力。

---7010 角色脚本类。
---@class XChar7010 : XHaru2CharBase
---@field _haru2SuperQteTriggered boolean 是否已成功进入本次 Super QTE 的 Prepare 阶段。
---@field _heavyAttackChainState number 当前重击按键连段状态。
---@field _heavyAttackPendingAction number|nil 已确定分支但尚未成功释放的动作 ID。
---@field _heavyAttackPendingSourceAction number|nil 已缓存动作对应的来源动作 ID。
---@field _heavyAttackTransitionSourceAction number|nil 当前主动衔接预计退出的来源动作 ID。
---@field _heavyAttackLastCastBlockReason string|nil 上一次已输出日志的重击动作释放阻塞原因。
---@field _heavyAttackStartEnergy number|nil 本次 7010112 释放前记录的重击能量，仅用于诊断日志，不参与连段分支。
---@field _heavyAttackEnergyRecoveryLastNpcTime number|nil 本次蓄力链上次读取的自身缩放时间。
---@field _heavyAttackEnergyRecoveryElapsed number 本次蓄力链尚未满 0.1 秒的回能累计时间。
---@field _dodgeChargeChainState number 当前长按闪避自动蓄力阶段。
---@field _dodgeChargeStageStartNpcTime number|nil 当前长按闪避阶段开始时的自身缩放时间。
---@field _dodgeChargePendingAction number|nil 已确定但尚未成功释放的长按闪避后续动作。
---@field _dodgeChargePendingSourceAction number|nil 长按闪避待释放动作对应的来源动作。
---@field _dodgeChargeTransitionSourceAction number|nil 当前长按闪避主动衔接预计退出的来源动作。
---@field _dodgeChargeLastCastBlockReason string|nil 上一次已输出日志的长按闪避动作释放阻塞原因。
---@field _dodgeChargeStartCastBlockReason string|nil 上一次已输出日志的长按闪避起手释放阻塞原因。
---@field _suppressDodgeChargeSwitchScreenEffects boolean 是否拦截换人后奖励重击链重新添加的屏幕效果 Buff。
---@field _dodgeChargeSwitchScreenEffectSuppressionVersion number 当前屏幕效果拦截轮次，用于使旧延迟回调失效。
---@field _extremeDodgeCounterRequested boolean 是否已记录本次成功闪避后的普攻派生输入。
---@field _extremeDodgeCounterAction number|nil 当前成功闪避准备释放的二阶段派生动作 ID。
---@field _extremeDodgeCounterSourceAction number|nil 触发本次成功闪避的原闪避动作 ID。
---@field _extremeDodgeCounterLastCastBlockReason string|nil 上一次已输出日志的成功闪避派生释放阻塞原因。
---@field _recentExtremeDodgeSourceAction number|nil 最近一次成功启动的闪避动作 ID，用于弥补 NpcDodge 事件到达时当前动作已切帧的情况。
---@field _recentExtremeDodgeSourceExpireNpcTime number|nil 最近一次闪避动作来源缓存的失效时间，按自身缩放时间判断。
---@field _phaseBuffSyncPending boolean 是否需要持续等待阶段 Buff 实际状态匹配最近添加目标。
---@field _lastLoggedHeavyEnergy number 上一次已输出变化日志的重击能量值。
---@field _lastLoggedTransformHeavyEnergy number 上一次已输出变化日志的属性48能量值。
---@field _portraitHeavyEnergyAttr number|nil 当前已同步到 Haru2 头像的重击能量属性，避免重复调用切换接口。
---@field _lastRequestedSkillGroupByKey table<number, number>|nil 上次请求写入各操作键的技能组，仅用于输出切组日志。
---@field _normalBall1CastingActionId number|nil 当前一阶段技能1切组状态跟踪的起手动作 ID。
---@field _normalBall1CastTimingEntered boolean 当前一阶段技能1切组状态是否已经进入过 14 号轴。
---@field _airStatusSourceAction number|nil 当前空中状态对应的来源动作 ID。
local XChar7010 = XDlcScriptManager.RegCharScript(7010, "XChar7010", Base) -- 用角色配置 ID 7010 注册脚本类。

-- ============================================================================
-- 技能与动作常量：集中记录本脚本直接判断或释放的 ID。
-- ============================================================================

local HEAVY_ATTACK_INPUT_KEY = ENpcOperationKey.Attack -- 重击连段读取的玩家操作键。
local HEAVY_ENERGY_ATTR = ENpcAttrib.HeavyEnergy -- 重击状态日志读取的当前重击能量属性。
local TRANSFORM_HEAVY_ENERGY_ATTR = ENpcAttrib.CustomEnergyGroup1 -- 二阶段真重击读取的属性48能量。
local TRANSFORM_HEAVY_ENERGY_RESET_MAGIC = 7010067 -- 角色初始化时抵消属性表赋予的48初始125，使二阶段真重击从0开始积累。
local EX_SKILL_OPERATION_KEY = ENpcOperationKey.ExSkill -- 必杀和超必杀共用的 ExSkill 操作键。
local NORMAL_SUPER_SKILL_GROUP = 701017 -- 普通必杀技能组。
local FULL_CHAIN_SUPER_SKILL_GROUP = 701020 -- PT 满评分 FullChain 期间替换的超必杀技能组。
local FULL_CHAIN_PT_RANK = 5 -- PT 评分达到 5 时切换为超必杀技能组。
local FULL_CHAIN_END_EVENT = "ActiveFullChainEndSkill" -- FullChain 帧事件触发终结技释放。
local FULL_CHAIN_END_ACTION = 7010306 -- 神威 FullChain 终结技动作。
local HEAVY_ATTACK_FIRST_HOLD_TIME = 1.2 -- 7010112 持续按住满 1.2 秒后进入 7010111。
local HEAVY_ATTACK_SECOND_HOLD_TIME = 1.2 -- 7010111 持续按住满 1.2 秒后进入 7010115。
local HEAVY_ATTACK_FINAL_HOLD_TIME = 6.1 -- 7010115 持续按住满 6.1 秒后必然请求 7010116。
local HEAVY_ATTACK_ENERGY_RECOVERY_INTERVAL = 0.1 -- P1 蓄力按自身缩放时间每满 0.1 秒回能一次。
local HEAVY_ATTACK_ENERGY_RECOVERY_MAGIC = 7010902 -- P1 蓄力每次回能固定施加的 +6 HeavyEnergy Magic。
local HEAVY_ATTACK_RELEASE_ENERGY_FIRST_THRESHOLD = 100 -- 松手时当前 HeavyEnergy 小于该值进入 7010113。
local HEAVY_ATTACK_RELEASE_ENERGY_SECOND_THRESHOLD = 200 -- 松手时当前 HeavyEnergy 小于该值进入 7010114。
local HEAVY_ATTACK_RELEASE_ENERGY_FINAL_THRESHOLD = 300 -- 松手时当前 HeavyEnergy 大于等于该值进入 7010116。
local HEAVY_ATTACK_START_ACTION = 7010112 -- 任意 HeavyEnergy 下唯一允许由长按普攻进入的重击起始动作。
local HEAVY_ATTACK_FIRST_RELEASE_ACTION = 7010113 -- 三个蓄力动作松手且当前 HeavyEnergy 小于 100 时的收尾动作。
local HEAVY_ATTACK_FIRST_HOLD_ACTION = 7010111 -- 7010112 持续按住满 1.2 秒后进入的第二段蓄力动作。
local HEAVY_ATTACK_SECOND_RELEASE_ACTION = 7010114 -- 三个蓄力动作松手且当前 HeavyEnergy 为 100 至不足 200 时的收尾动作。
local HEAVY_ATTACK_SECOND_HOLD_ACTION = 7010115 -- 7010111 持续按住满 1.2 秒后进入的第三段蓄力动作。
local HEAVY_ATTACK_THIRD_RELEASE_ACTION = 7010126 -- 三个蓄力动作松手且当前 HeavyEnergy 为 200 至不足 300 时的收尾动作。
local HEAVY_ATTACK_FINAL_RELEASE_ACTION = 7010116 -- 三个蓄力动作松手且当前 HeavyEnergy 大于等于 300，或 7010115 持续按住满 6.1 秒时的最终动作。
local DODGE_CHARGE_FIRST_HOLD_TIME = 1.2 -- 7010152 实际启动满 1.2 秒后自动进入 7010153。
local DODGE_CHARGE_SECOND_HOLD_TIME = 1.2 -- 7010153 实际启动满 1.2 秒后自动进入 7010154。
local DODGE_CHARGE_FINAL_HOLD_TIME = 2.7 -- 7010154 实际启动满 2.7 秒后自动进入 7010158。
local DODGE_CHARGE_START_HOLD_THRESHOLD = 0.3 -- 奖励重击起手仍要求当前这次闪避物理长按至少达到 0.3 秒。
local DODGE_CHARGE_START_ACTION = 7010152 -- 长按闪避奖励重击第一段蓄力动作。
local DODGE_CHARGE_FIRST_HOLD_ACTION = 7010153 -- 长按闪避奖励重击第二段蓄力动作。
local DODGE_CHARGE_SECOND_HOLD_ACTION = 7010154 -- 长按闪避奖励重击第三段蓄力动作。
local DODGE_CHARGE_FINAL_RELEASE_ACTION = 7010158 -- 长按闪避奖励重击自动释放的最终动作。
local DODGE_INPUT_KEY = ENpcOperationKey.Dodge -- 长按闪避奖励重击读取的玩家操作键。
local DODGE_CHARGE_SWITCH_SCREEN_EFFECT_REMOVE_DELAY = 0.5 -- 奖励重击换人后延迟清理屏幕效果 Buff 的时长。
local DODGE_CHARGE_SWITCH_SCREEN_EFFECT_BUFFS = { -- 奖励重击链在换人后需要清理和拦截的屏幕效果 Buff。
    [7010806] = true,
    [7010807] = true,
}
local ALLY_SUPER_QTE_TRIGGERED_DODGE_FINAL_ENABLED = false -- 临时停用“队友带 SuperQTE 事件动作命中后请求跳到 7010158”的跨角色分支；保留列表与 helper 便于后续恢复。
local EXTREME_DODGE_INVINCIBLE_MAGIC = 7010860 -- 复刻 7009 极限闪避额外无敌的 A103 自有 Magic。
local EXTREME_DODGE_EFFECT_MAGIC = 7010861 -- 复刻 7009 极限闪避闪避特效的 A103 自有 Magic。
local EXTREME_DODGE_SCENE_DARKEN_MAGIC = 7010862 -- 复刻 7009 极限闪避场景压暗的 A103 自有 Magic。
local EXTREME_DODGE_TIMESCALE_MAGIC = 7010863 -- 复刻 7009 极限闪避停顿的 A103 自有 Magic。
local EXTREME_DODGE_CAMERA_ROTATE_MAGIC = 7010864 -- 复刻 7009 极限闪避镜头旋转的 A103 自有 Magic。
local EXTREME_DODGE_PT_REWARD_MAGIC = 7010865 -- 极限闪避成功时追加的 A103 自有 PT 奖励 Magic。
local EXTREME_DODGE_CAMERA_NEAR_OFFSET_MAGIC = 7010866 -- 复刻 7009 极限闪避近距离镜头偏移的 A103 自有 Magic。
local EXTREME_DODGE_CAMERA_FOV_MAGIC = 7010867 -- 复刻 7009 极限闪避 FOV 拉大的 A103 自有 Magic。
local EXTREME_DODGE_CAMERA_FAR_OFFSET_MAGIC = 7010868 -- 复刻 7009 极限闪避远距离镜头偏移的 A103 自有 Magic。
local EXTREME_DODGE_NORMAL_RED_BALL_REWARD_MAGIC = 7010016 -- 一阶段极限闪避成功时复用现有红球 +1。
local EXTREME_DODGE_NORMAL_BLUE_BALL_REWARD_MAGIC = 7010022 -- 一阶段极限闪避成功时复用现有蓝球 +1。
local EXTREME_DODGE_TRANSFORM_RED_BALL_REWARD_MAGIC = 7010034 -- 二阶段极限闪避成功时复用现有红球 +1。
local EXTREME_DODGE_TRANSFORM_BLUE_BALL_REWARD_MAGIC = 7010040 -- 二阶段极限闪避成功时复用现有蓝球 +1。
local EXTREME_DODGE_GROUND_COUNTER_ACTION = 7010140 -- 二阶段地面成功闪避后按攻击触发的旧闪避派生动作。
local EXTREME_DODGE_AIR_COUNTER_ACTION = 7010141 -- 二阶段空中成功闪避后按攻击触发的旧闪避派生动作。
local EXTREME_DODGE_SOURCE_ACTION_CACHE_DURATION = 1.0 -- 最近闪避动作来源缓存的保留时长；只用于跨过 NpcDodge 与动作切帧的时序差。
local EXTREME_DODGE_CAMERA_NEAR_HEIGHT_DIFF_LIMIT = 2 -- 与 7009 同口径：高差绝对值不超过 2 米时进入近距离镜头分流判断。
local EXTREME_DODGE_CAMERA_NEAR_DISTANCE_LIMIT = 10 -- 与 7009 同口径：距离不超过 10 米时进入近距离镜头分流判断。
local CAMERA_QUADRANT_FIRST_BUFF = 7010835 -- 镜头第一象限判定 Buff。
local CAMERA_QUADRANT_SECOND_BUFF = 7010836 -- 镜头第二象限判定 Buff。
local CAMERA_QUADRANT_THIRD_BUFF = 7010837 -- 镜头第三象限判定 Buff。
local CAMERA_QUADRANT_FOURTH_BUFF = 7010838 -- 镜头第四象限判定 Buff。
local DETERMINE_CAMERA_QUADRANT_EVENT = "DetermineTheQuadrant" -- 仅在该关键帧事件到达时按当前镜头方位写入象限判定 Buff。
local RESET_CAMERA_EVENT = "ResetCamera" -- 关键帧请求先复位为默认战斗相机，再继续执行后续镜头效果。
local CAMERA_QUADRANT_BUFFS = { -- 镜头四象限判定 Buff 列表，顺序与象限编号一致。
    CAMERA_QUADRANT_FIRST_BUFF,
    CAMERA_QUADRANT_SECOND_BUFF,
    CAMERA_QUADRANT_THIRD_BUFF,
    CAMERA_QUADRANT_FOURTH_BUFF,
} -- 结束镜头四象限 Buff 列表。
local ALLY_SUPER_QTE_TRIGGER_ACTIONS = { -- 临时按当前已知队友运行表里实际带 Haru2SuperQte 事件的动作 ID 维护跨角色奖励重击终结触发入口；当前没有全角色通用识别接口。
    [7008018] = true, -- 7008 当前运行表中带 SuperQTE 事件的一阶段重击动作。
    [7008026] = true, -- 7008 当前运行表中带 SuperQTE 事件的二阶段重击动作。
    [7008048] = true, -- 7008 当前运行表中同样带 SuperQTE 事件的 8 消动作；上一轮遗漏了这条实际触发动作。
    [7009019] = true, -- 7009 当前运行表中带 SuperQTE 事件的一阶段重击动作。
    [7009032] = true, -- 7009 当前运行表中带 SuperQTE 事件的二阶段重击动作。
} -- 结束临时队友 SuperQTE 动作映射。
local SNAP_TO_GROUND_ACTIONS = { -- 释放前需要将 7010 修正到可容纳角色的地面位置的动作集合。
    [7010101] = true, -- 一阶段普攻第一段在空中释放前贴地。
    [7010106] = true, -- 一阶段技能1第一段三消动作在空中释放前贴地。
    [7010160] = true, -- 一阶段技能1第一段一消动作在空中释放前贴地。
    [7010109] = true, -- 一阶段技能1第二段三消动作在空中释放前贴地。
    [7010161] = true, -- 一阶段技能1第二段一消动作在空中释放前贴地。
    [7010112] = true, -- 一阶段重击起始动作在空中释放前贴地。
    [7010152] = true, -- 长按闪避奖励重击第一段蓄力动作在空中释放前贴地。
    [7010110] = true, -- 一阶段技能2在空中释放前贴地。
    [7010136] = true, -- 二阶段转阶段动作在空中释放前贴地。
    [7010201] = true, -- 第一段空中动作释放前贴地。
    [7010202] = true, -- 第二段空中动作释放前贴地。
    [7010302] = true, -- 指定技能动作释放前贴地。
    [7010901] = true, -- 指定技能动作释放前贴地。
    [7010801] = true, -- 指定技能动作释放前贴地。
    [7010149] = true, -- 指定技能动作释放前贴地。
    [7010150] = true, -- 指定技能动作释放前贴地。
} -- 结束贴地动作集合。
local SNAP_TO_GROUND_EX_SKILL_ACTIONS = { -- 必杀/超必杀的贴地动作集合，贴地时改为写入取消残影 Buff。
    [7010201] = true, -- 普通必杀第一段贴地时添加取消残影。
    [7010202] = true, -- 普通必杀第二段贴地时添加取消残影。
    [7010302] = true, -- 超必杀贴地时添加取消残影。
} -- 结束必杀/超必杀贴地动作集合。
local SNAP_TO_GROUND_NO_BUFF_ACTIONS = { -- 只执行贴地、不额外写入贴地 Buff 的动作集合。
    [7010101] = true, -- 普攻第一段贴地时不添加 7010842。
    [7010112] = true, -- 重击起始动作贴地时不添加 7010842。
    [7010152] = true, -- 长按闪避奖励重击第一段蓄力动作贴地时不添加 7010842。
    [7010110] = true, -- 技能2 自身已有残影表现，贴地时不再额外添加 7010842。
} -- 结束只贴地不加 Buff 的动作集合。
local GROUND_FIX_RAY_MAX_DISTANCE = 200 -- 技能闪现贴地时允许向下修正的最大距离，覆盖登场技常见的高低差。
local SNAP_TO_GROUND_NORMAL_BUFF_MAGIC = 7010842 -- 非必杀/超必杀贴地时通过 Magic 添加残影 Buff。
local SNAP_TO_GROUND_EX_SKILL_BUFF_MAGIC = 7010841 -- 必杀/超必杀贴地时通过 Magic 添加取消残影 Buff。
local DECIDE_MISSILE_BY_HEIGHT_EVENT = "DecideMissileByHeight" -- 在 0.35 秒关键帧发送、用于决定后续子弹类型的 Lua 事件名。
local MISSILE_HORIZONTAL_BUFF_KIND = 7010856 -- 高度差不足时添加的横飞子弹判定 Buff Kind。
local MISSILE_DIAGONAL_BUFF_KIND = 7010857 -- 目标低于自身至少 2 米时添加的斜飞子弹判定 Buff Kind。
local MISSILE_DIAGONAL_HEIGHT_THRESHOLD = 2 -- 触发斜飞子弹所需的最小目标向下高度差，单位为米。
local HEIGHT_DECISION_ON_CAST_ACTIONS = { -- 没有高度事件关键帧、但成功启动后仍需写入子弹高度判定 Buff 的动作集合。
    [7010164] = true, -- 二阶段强化蓝球动作，复用 7010128 的目标高度判定。
} -- 结束动作成功启动后的高度判定集合。
local TRANSFORM_HEAVY_ATTACK_ACTIONS = { -- 二阶段真重击动作集合。
    [7010138] = true, -- 空中真重击。
    [7010139] = true, -- 地面真重击。
} -- 结束二阶段真重击动作集合。
local PT_ACTIVE_STATES = { -- 已启动 PT 状态集合；真重击保持二阶段和 PT 评分奖励共用。
    [EHaru2PTState.SuperCombo] = true,
    [EHaru2PTState.TeamAtkPrepare] = true,
    [EHaru2PTState.TeamAtkExec] = true,
    [EHaru2PTState.FullChain] = true,
} -- 结束已启动 PT 状态集合。
local PT_RATE_MAGIC_BY_ACTION = { -- 动作实际成功启动后、仅 PT 内写入的独立评分 Magic。
    [7010116] = 7010977, -- 一阶段真重击。
    [7010138] = 7010977, -- 二阶段空中真重击。
    [7010139] = 7010977, -- 二阶段地面真重击。
    [7010902] = 7010978, -- PT 合击主控。
    --[7010903] = 7010978, -- PT 合击队友。
    [7010904] = 7010979, -- PT 超 COMBO 第一段。
    [7010905] = 7010994, -- PT 超 COMBO 第二段。
    [7010906] = 7010995, -- PT 超 COMBO 第三段。
    [7010907] = 7010996, -- PT 超 COMBO 第四段。
} -- 结束 PT 评分动作映射。

local HEAVY_CHAIN_STATE_IDLE = 0 -- 当前不处于重击按键连段。
local HEAVY_CHAIN_STATE_WAIT_FIRST_INPUT = 1 -- 等待 7010112 阶段的松手或持续长按输入。
local HEAVY_CHAIN_STATE_WAIT_SECOND_INPUT = 2 -- 等待 7010111 阶段的松手或持续长按输入。
local HEAVY_CHAIN_STATE_WAIT_FINAL_RELEASE = 3 -- 等待 7010115 阶段的松手输入。
local DODGE_CHARGE_STATE_IDLE = 0 -- 当前不处于长按闪避自动蓄力链。
local DODGE_CHARGE_STATE_WAIT_FIRST_TRANSITION = 1 -- 等待 7010152 自动进入 7010153。
local DODGE_CHARGE_STATE_WAIT_SECOND_TRANSITION = 2 -- 等待 7010153 自动进入 7010154。
local DODGE_CHARGE_STATE_WAIT_FINAL_RELEASE = 3 -- 等待 7010154 自动进入 7010158。


local TRANSFORM_SKILL_GROUP_BUFF = 7010001 -- 存在该阶段 Buff 时切换为替换技能组。
local TRANSFORM_SKILL_GROUP_MAGIC = 7010001 -- PT 成功进入二阶段时施加、用于添加阶段 Buff 的标准 Magic。
local NORMAL_SKILL_GROUP_MAGIC = 7010002 -- 非 PT 真重击成功启动后施加、用于恢复一阶段 Buff 的标准 Magic。
local NORMAL_DODGE_SWITCH_BUFF = 7010003 -- 一阶段闪避强化条件 Buff，同时要求存在 7010002 才切换为强化闪避组。
local TRANSFORM_BLUE_BALL_WINDOW_BUFF = 7010006 -- 二阶段强化蓝球窗口 Buff，角色实际落地时需要移除。
local ULTIMATE_UI_BLOCK_BUFF = 7010007 -- 必杀技关键帧持续期间存在时，屏蔽 Haru2 全部战斗 UI 与输入。
local NORMAL_SKILL_GROUP_BUFF = 7010002 -- 存在该阶段 Buff 时恢复为普通技能组。
local COMBINATION_CAMERA_BUFF = 1000703 -- 角色初始化时添加，用于处理合击镜头相关逻辑。
local PT_SCORE_LOCK_LISTENER_MAGIC = 7008008 -- 角色初始化时添加，用于监听 PT 状态及超必杀并维护锁评分 Buff。
local INIT_LOCK_HP_MAGIC = 7010870 -- 角色初始化时添加的锁1血 Magic，落到 A103 自有 Buff 后转成 NpcState 43。
local NORMAL_SKILL_BALL_INIT_MAGIC = 7010012 -- 初始化及一阶段切换确认后将层 1、类型 1 的技能球数量设置为 8。
local NORMAL_SKILL_BALL_BLUE_INIT_MAGIC = 7010013 -- 初始化及一阶段切换确认后将层 1、类型 2 的技能球数量绝对设置为 8。
local TRANSFORM_SKILL_BALL_INIT_MAGIC = 7010030 -- 初始化及二阶段切换确认后将层 2、类型 1 的技能球数量设置为 8。
local TRANSFORM_SKILL_BALL_BLUE_INIT_MAGIC = 7010031 -- 初始化及二阶段切换确认后将层 2、类型 2 的技能球数量设置为 8。
local NORMAL_SKILL_BALL_RECOVERY_BUFF = 7010028 -- 一阶段每 6 秒恢复 1 颗层 1、类型 1 技能球的 Buff。
local NORMAL_SKILL_BALL_BLUE_RECOVERY_BUFF = 7010029 -- 一阶段每 6 秒恢复 1 颗层 1、类型 2 技能球的 Buff。
local TRANSFORM_SKILL_BALL_RECOVERY_BUFF = 7010046 -- 二阶段每 6 秒恢复 1 颗层 2、类型 1 技能球的 Buff。
local TRANSFORM_SKILL_BALL_BLUE_RECOVERY_BUFF = 7010047 -- 二阶段每 6 秒恢复 1 颗层 2、类型 2 技能球的 Buff。
local NORMAL_SKILL_BALL_RECOVERY_BUFFS = { -- 一阶段保留红、蓝技能球自动恢复 Buff。
    [NORMAL_SKILL_BALL_RECOVERY_BUFF] = true,
    [NORMAL_SKILL_BALL_BLUE_RECOVERY_BUFF] = true,
} -- 结束一阶段技能球自动恢复 Buff 集合。
local TRANSFORM_SKILL_BALL_RECOVERY_BUFFS = { -- 二阶段需要保留的层 2 红、蓝技能球自动恢复 Buff。
    [TRANSFORM_SKILL_BALL_RECOVERY_BUFF] = true,
    [TRANSFORM_SKILL_BALL_BLUE_RECOVERY_BUFF] = true,
} -- 结束二阶段技能球自动恢复 Buff 集合。
local ALL_SKILL_BALL_RECOVERY_BUFFS = { -- 用于阶段切换时统一清理或补加的一、二阶段红、蓝球自动恢复 Buff。
    NORMAL_SKILL_BALL_RECOVERY_BUFF,
    NORMAL_SKILL_BALL_BLUE_RECOVERY_BUFF,
    TRANSFORM_SKILL_BALL_RECOVERY_BUFF,
    TRANSFORM_SKILL_BALL_BLUE_RECOVERY_BUFF,
} -- 结束全部技能球自动恢复 Buff 集合。

local NORMAL_ATTACK_SKILL_GROUP = 701001 -- 一阶段默认普攻技能组。
local NORMAL_ATTACK_FULL_HEAVY_SKILL_GROUP = 701002 -- 一阶段 137 号能量满 300 后切换的普攻技能组。
local NORMAL_DODGE_SKILL_GROUP = 701003 -- 一阶段默认闪避技能组。
local NORMAL_DODGE_ENHANCED_SKILL_GROUP = 701004 -- 一阶段满足 7010003+7010002 时切换的闪避技能组。
local NORMAL_BALL1_SKILL_GROUP = 701005 -- 一阶段默认技能1技能组。
local NORMAL_BALL1_CASTING_SKILL_GROUP = 701006 -- 一阶段技能1起手 7010106/7010160 释放期间切换的技能组。
local NORMAL_BALL2_SKILL_GROUP = 701007 -- 一阶段默认技能2技能组。
local NORMAL_BALL1_CAST_TIMING_TYPE = 14 -- 一阶段技能1起手进入 701006 后，以脱离 14 号轴作为回切 701005 的时机。

local TRANSFORM_ATTACK_SKILL_GROUP = 701009 -- 二阶段默认普攻技能组。
local TRANSFORM_ATTACK_WINDOW_SKILL_GROUP = 701010 -- 二阶段持有 7010070 时切换的普攻技能组。
local TRANSFORM_ATTACK_FULL_ENERGY_SKILL_GROUP = 701011 -- 二阶段 48 号能量满值时切换的普攻技能组。
local TRANSFORM_BALL1_SKILL_GROUP = 701012 -- 二阶段默认技能1技能组。
local TRANSFORM_BALL1_STEP2_SKILL_GROUP = 701013 -- 二阶段持有 7010071 时切换的技能1技能组。
local TRANSFORM_BALL1_STEP3_SKILL_GROUP = 701014 -- 二阶段持有 7010072 时切换的技能1技能组。
local TRANSFORM_BALL2_SKILL_GROUP = 701015 -- 二阶段默认技能2技能组。
local TRANSFORM_BALL2_ENHANCED_SKILL_GROUP = 701016 -- 二阶段持有 7010006 时切换的技能2技能组。

local TRANSFORM_ATTACK_WINDOW_BUFF = 7010070 -- 二阶段普攻窗口 Buff，存在时切换到 701010。
local TRANSFORM_BALL1_STEP2_BUFF = 7010071 -- 二阶段技能1第一层进阶 Buff，存在时切换到 701013。
local TRANSFORM_BALL1_STEP3_BUFF = 7010072 -- 二阶段技能1第二层进阶 Buff，存在时切换到 701014。
local CONDITIONAL_SKILL_GROUP_TRIGGER_BUFFS = { -- 会在获得或移除时立即触发条件技能组刷新的 Buff 集合。
    [NORMAL_DODGE_SWITCH_BUFF] = true, -- 一阶段闪避强化条件 Buff。
    [TRANSFORM_BLUE_BALL_WINDOW_BUFF] = true, -- 二阶段技能2强化窗口 Buff。
    [TRANSFORM_ATTACK_WINDOW_BUFF] = true, -- 二阶段普攻窗口 Buff。
    [TRANSFORM_BALL1_STEP2_BUFF] = true, -- 二阶段技能1第一层进阶 Buff。
    [TRANSFORM_BALL1_STEP3_BUFF] = true, -- 二阶段技能1第二层进阶 Buff。
} -- 结束条件技能组触发 Buff 集合。

local NORMAL_BALL1_CAST_ACTIONS = { -- 一阶段技能1起手释放期间需要切换到 701006 的动作集合。
    [7010106] = true, -- 一阶段技能1第一段三消动作。
    [7010160] = true, -- 一阶段技能1第一段一消动作。
} -- 结束一阶段技能1起手动作集合。

local HEAVY_ATTACK_ACTION_MAP = { -- 汇总全部重击动作，供中断清理统一识别。
    [HEAVY_ATTACK_START_ACTION] = true, -- 标记 7010112 属于重击组合。
    [HEAVY_ATTACK_FIRST_RELEASE_ACTION] = true, -- 标记 7010113 属于重击组合。
    [HEAVY_ATTACK_FIRST_HOLD_ACTION] = true, -- 标记 7010111 属于重击组合。
    [HEAVY_ATTACK_SECOND_RELEASE_ACTION] = true, -- 标记 7010114 属于重击组合。
    [HEAVY_ATTACK_SECOND_HOLD_ACTION] = true, -- 标记 7010115 属于重击组合。
    [HEAVY_ATTACK_THIRD_RELEASE_ACTION] = true, -- 标记 7010126 属于重击组合。
    [HEAVY_ATTACK_FINAL_RELEASE_ACTION] = true, -- 标记 7010116 属于 7010115 的松手或持续按住满 5.0 秒收尾动作。
} -- 结束重击动作映射定义。
local NON_SUPER_QTE_RELEASE_ACTION_MAP = { -- 三个一阶段松手释放技不是真正重击，不允许推进 Super QTE。
    [HEAVY_ATTACK_FIRST_RELEASE_ACTION] = true, -- 7010113 不触发或推进 Super QTE。
    [HEAVY_ATTACK_SECOND_RELEASE_ACTION] = true, -- 7010114 不触发或推进 Super QTE。
    [HEAVY_ATTACK_THIRD_RELEASE_ACTION] = true, -- 7010126 不触发或推进 Super QTE。
} -- 结束非真正重击释放技映射定义。
local HEAVY_ATTACK_CHARGE_ACTION_MAP = { -- 仅三段蓄力动作可持续保留 P1 回能 Buff。
    [HEAVY_ATTACK_START_ACTION] = true,
    [HEAVY_ATTACK_FIRST_HOLD_ACTION] = true,
    [HEAVY_ATTACK_SECOND_HOLD_ACTION] = true,
} -- 结束蓄力动作映射定义。
local DODGE_CHARGE_ACTION_MAP = { -- 汇总长按闪避奖励重击的全部动作，供自动衔接和中断清理统一识别。
    [DODGE_CHARGE_START_ACTION] = true,
    [DODGE_CHARGE_FIRST_HOLD_ACTION] = true,
    [DODGE_CHARGE_SECOND_HOLD_ACTION] = true,
    [DODGE_CHARGE_FINAL_RELEASE_ACTION] = true,
} -- 结束长按闪避奖励重击动作映射。
local DODGE_CHARGE_HOLD_ACTION_MAP = { -- 仅前三段自动蓄力动作允许持续获得 137 重击能量。
    [DODGE_CHARGE_START_ACTION] = true,
    [DODGE_CHARGE_FIRST_HOLD_ACTION] = true,
    [DODGE_CHARGE_SECOND_HOLD_ACTION] = true,
} -- 结束长按闪避奖励重击蓄力动作映射。
local EXTREME_DODGE_SOURCE_ACTION_MAP = { -- 当前可触发二阶段成功闪避派生的原闪避动作集合。
    [7010145] = true, -- 空中闪避成功后衔接空中派生。
    [7010146] = true, -- 地面前闪成功后衔接地面派生。
    [7010147] = true, -- 地面后闪成功后衔接地面派生。
} -- 结束二阶段成功闪避来源动作映射。

-- ============================================================================
-- Super QTE 常量：动作帧事件名和调试日志配置。
-- ============================================================================

local SUPER_QTE_EVENT_PREPARE = "Haru2SuperQtePrepare" -- 通知 Lua 进入 Super QTE 预备状态。
local SUPER_QTE_EVENT_ACTIVATE = "Haru2SuperQteActivate" -- 通知 Lua 将 Super QTE 推进到激活状态。
local SUPER_QTE_EVENT_COUNT_DOWN = "Haru2SuperQteCountDown" -- 通知 Lua 将 Super QTE 推进到倒计时状态。
local ENABLE_SUPER_QTE_LOG = true -- 控制本角色是否输出 Super QTE 调试日志。
local SUPER_QTE_LOG_PREFIX = "[7010][Q]" -- 为 Super QTE 日志添加简短且统一的固定前缀。
local ENABLE_SKILL_GROUP_LOG = true -- 控制本角色是否输出技能组切换调试日志。
local SKILL_GROUP_LOG_PREFIX = "[7010][SG]" -- 为技能组切换日志添加简短且统一的固定前缀。
local ENABLE_HEAVY_ATTACK_LOG = true -- 控制本角色是否输出重击连段状态调试日志。
local HEAVY_ATTACK_LOG_PREFIX = "[7010][H]" -- 为重击连段日志添加简短且统一的固定前缀。
local OPERATION_KEY_NAME_BY_ID = { -- 技能组切换日志中使用的操作键名称映射。
    [ENpcOperationKey.Attack] = "Attack",
    [ENpcOperationKey.Ball1] = "Ball1",
    [ENpcOperationKey.Ball2] = "Ball2",
    [ENpcOperationKey.Dodge] = "Dodge",
    [ENpcOperationKey.ExSkill] = "ExSkill",
} -- 结束操作键名称映射。

-- ============================================================================
-- 生命周期：初始化角色状态、注册事件并执行每帧更新。
-- ============================================================================

---初始化 7010 角色脚本状态。
---@param isGainControl boolean 是否在初始化时获得角色控制权。
function XChar7010:ScriptInit(isGainControl) -- 角色脚本初始化入口。
    Base.ScriptInit(self, isGainControl) -- 先执行基类初始化，保留 Haru2 公共状态和行为。

    self._haru2SuperQteTriggered = false -- 初始化时标记本次 Super QTE 尚未进入 Prepare。
    self._heavyAttackChainState = HEAVY_CHAIN_STATE_IDLE -- 初始化时重击按键连段处于空闲状态。
    self._heavyAttackPendingAction = nil -- 初始化时没有等待释放的重击动作。
    self._heavyAttackPendingSourceAction = nil -- 初始化时没有等待释放动作对应的来源动作。
    self._heavyAttackTransitionSourceAction = nil -- 初始化时没有主动衔接导致的来源动作退出。
    self._heavyAttackLastCastBlockReason = nil -- 初始化时没有需要抑制重复输出的动作释放阻塞日志。
    self._heavyAttackStartEnergy = nil -- 初始化时没有记录本次 7010112 释放前的重击能量。
    self._heavyAttackEnergyRecoveryLastNpcTime = nil -- 初始化时尚未开始本次蓄力链的自身缩放时间计时。
    self._heavyAttackEnergyRecoveryElapsed = 0 -- 初始化时没有未满 0.1 秒的蓄力回能累计时间。
    self._dodgeChargeChainState = DODGE_CHARGE_STATE_IDLE -- 初始化时不处于长按闪避自动蓄力链。
    self._dodgeChargeStageStartNpcTime = nil -- 初始化时没有长按闪避阶段的自身时间基准。
    self._dodgeChargePendingAction = nil -- 初始化时没有等待释放的长按闪避后续动作。
    self._dodgeChargePendingSourceAction = nil -- 初始化时没有长按闪避待释放动作的来源动作。
    self._dodgeChargeTransitionSourceAction = nil -- 初始化时没有长按闪避主动衔接导致的来源动作退出。
    self._dodgeChargeLastCastBlockReason = nil -- 初始化时没有需要抑制重复输出的长按闪避阻塞日志。
    self._dodgeChargeStartCastBlockReason = nil -- 初始化时没有需要抑制重复输出的长按闪避起手阻塞日志。
    self._suppressDodgeChargeSwitchScreenEffects = false -- 初始化时不拦截奖励重击的屏幕效果 Buff。
    self._dodgeChargeSwitchScreenEffectSuppressionVersion = 0 -- 初始化时没有待执行的屏幕效果清理回调。
    self._extremeDodgeCounterRequested = false -- 初始化时没有成功闪避后的派生输入请求。
    self._extremeDodgeCounterAction = nil -- 初始化时没有等待释放的成功闪避派生动作。
    self._extremeDodgeCounterSourceAction = nil -- 初始化时没有触发成功闪避派生的来源闪避动作。
    self._extremeDodgeCounterLastCastBlockReason = nil -- 初始化时没有需要抑制重复输出的成功闪避派生阻塞日志。
    self._recentExtremeDodgeSourceAction = nil -- 初始化时没有最近启动的闪避动作来源缓存。
    self._recentExtremeDodgeSourceExpireNpcTime = nil -- 初始化时没有最近闪避动作来源的失效时间。
    self._phaseBuffSyncPending = false -- 初始化时没有等待阶段 Buff 实际状态匹配目标阶段的同步。
    self._pendingExpectedPhaseSkillBallResourceStage = nil -- 初始化时没有等待实际生效确认的目标阶段。
    self._lastConfirmedPhaseSkillBallResourceStage = nil -- 初始化时尚未确认资源重置去重所需的实际阶段状态。
    self._lastLoggedHeavyEnergy = self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR) or 0 -- 记录初始化时的重击能量，避免首次 Update 无变化也输出日志。
    self._lastLoggedTransformHeavyEnergy = self._proxy:GetNpcAttribValue(self._uuid, TRANSFORM_HEAVY_ENERGY_ATTR) or 0 -- 记录初始化时的属性48能量，避免首次 Update 无变化也输出日志。
    self._portraitHeavyEnergyAttr = nil -- 初始化时尚未向头像同步当前阶段对应的重击能量属性。
    self._lastRequestedSkillGroupByKey = {} -- 初始化技能组请求记录，仅用于识别日志中的目标组变化。
    self._normalBall1CastingActionId = nil -- 初始化时没有正在跟踪的一阶段技能1起手动作。
    self._normalBall1CastTimingEntered = false -- 初始化时一阶段技能1切组状态尚未进入 14 号轴。
    XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, string.format("属性48初始化值:%s", tostring(self._lastLoggedTransformHeavyEnergy))) -- 输出角色初始化时读取到的属性48当前值，不参与任何资源或技能逻辑。
    self._proxy:ApplyMagic(self._uuid, self._uuid, TRANSFORM_HEAVY_ENERGY_RESET_MAGIC, 1) -- 角色初始化时一次性抵消属性表的48初始值，保证二阶段真重击必须后续积攒。
    self._airStatusSourceAction = nil -- 初始化时没有正在维持空中状态的来源动作。
    self._isUltimateUiBlocked = false -- 初始化时未由必杀技屏蔽 Haru2 全部战斗 UI。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_SKILL_BALL_INIT_MAGIC, 1) -- 角色初始化时一次性将一阶段红技能球设为 8。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_SKILL_BALL_BLUE_INIT_MAGIC, 1) -- 角色初始化时一次性将一阶段蓝技能球设为满 8。
    self._proxy:ApplyMagic(self._uuid, self._uuid, TRANSFORM_SKILL_BALL_INIT_MAGIC, 1) -- 角色初始化时一次性将二阶段红技能球设为 8。
    self._proxy:ApplyMagic(self._uuid, self._uuid, TRANSFORM_SKILL_BALL_BLUE_INIT_MAGIC, 1) -- 角色初始化时一次性将二阶段蓝技能球设为 8。

    self._proxy:ApplyMagic(self._uuid, self._uuid, COMBINATION_CAMERA_BUFF, 1) -- 通过 Magic 添加合击镜头处理 Buff，不参与阶段切换或技能球逻辑。
    self._proxy:ApplyMagic(self._uuid, self._uuid, INIT_LOCK_HP_MAGIC, 1) -- 角色初始化时直接挂上锁1血效果，沿用 7008 的初始化 ApplyMagic 口径。
    if self._proxy:IsPlayerNpc(self._uuid) then -- 不再按主控过滤，改为仅玩家角色本体添加锁评分监听，避免 FullChain 表演 NPC 也挂上该监听。
        self._proxy:ApplyMagic(self._uuid, self._uuid, PT_SCORE_LOCK_LISTENER_MAGIC, 1) -- 供后续 PT 状态与超必杀事件维护锁定状态。
    end -- 结束玩家角色本体锁评分监听 Buff 添加判断。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_SKILL_GROUP_BUFF, 1) -- 通过 Magic 添加普通阶段 Buff，作为 7010 的默认技能组状态。
    self:RefreshTransformSkillGroups() -- 按角色初始化时已经存在的阶段 Buff 同步三个操作键的技能组。
    self:InitializePhaseSkillBallResourceStage() -- 记录初始化时实际已生效的阶段，避免将初始化资源设置误判为阶段切换重置。
end -- 结束角色脚本初始化。

---注册 7010 需要接收的世界事件。
function XChar7010:InitEventCallBackRegister() -- 角色事件注册入口。
    Base.InitEventCallBackRegister(self) -- 先注册基类所需的公共事件。

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid) -- 只接收本角色发出的技能动作关键帧事件。
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction) -- 接收动作退出事件，用于处理重击中断后的状态清理。
    self._proxy:RegisterEvent(EWorldEvent.NpcDie) -- 接收自身死亡事件，用于兜底清理 P1 蓄力回能 Buff。
    self._proxy:RegisterEvent(EWorldEvent.NpcJumpStateChange) -- 接收跳跃状态切入落地阶段事件，用于清理二阶段强化蓝球窗口 Buff。
    self._proxy:RegisterEvent(EWorldEvent.NpcActionStateChange) -- 接收动作切入受击事件，用于清理空中受击时失效的二阶段强化蓝球窗口 Buff。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter) -- 接收动作成功启动事件，用于建立重击输入阶段和处理高度子弹判定。
    self._proxy:RegisterEvent(EWorldEvent.KeyOperation) -- 接收攻击键按下和松手事件，避免单帧松手边沿在 Update 前丢失。
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge) -- 接收闪避结果事件，用于识别二阶段成功闪避并打开旧闪避派生入口。
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) -- 接收阶段 Buff 添加事件，用于切换三个操作键的技能组。
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff) -- 接收阶段 Buff 移除事件，用于恢复三个操作键的技能组。
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar) -- 接收换人完成事件，用于清理 A103 下场后不能保留的奖励蓄力标记。
end -- 结束角色事件注册。

---移除仅能在一阶段使用的奖励蓄力标记。
function XChar7010:RemoveNormalDodgeSwitchBuff()
    if self._proxy:CheckBuffByKind(self._uuid, NORMAL_DODGE_SWITCH_BUFF) then
        self._proxy:RemoveBuff(self._uuid, NORMAL_DODGE_SWITCH_BUFF)
    end
end

---停止当前奖励重击换人后的屏幕效果拦截。
---@param keepScheduledRemoval boolean|nil 是否保留已经排队的延迟删除。
function XChar7010:ClearDodgeChargeSwitchScreenEffectSuppression(keepScheduledRemoval)
    self._suppressDodgeChargeSwitchScreenEffects = false
    if not keepScheduledRemoval then
        self._dodgeChargeSwitchScreenEffectSuppressionVersion = self._dodgeChargeSwitchScreenEffectSuppressionVersion + 1
    end
end

---在奖励重击换人后延迟清理屏幕效果，并拦截后续蓄力段重新添加。
function XChar7010:ScheduleDodgeChargeSwitchScreenEffectRemoval()
    for buffKind in pairs(DODGE_CHARGE_SWITCH_SCREEN_EFFECT_BUFFS) do
        if self._proxy:CheckBuffByKind(self._uuid, buffKind) then
            self._suppressDodgeChargeSwitchScreenEffects = true
            self._dodgeChargeSwitchScreenEffectSuppressionVersion = self._dodgeChargeSwitchScreenEffectSuppressionVersion + 1
            local suppressionVersion = self._dodgeChargeSwitchScreenEffectSuppressionVersion
            self._proxy:AddTimerTask(DODGE_CHARGE_SWITCH_SCREEN_EFFECT_REMOVE_DELAY, function()
                if suppressionVersion ~= self._dodgeChargeSwitchScreenEffectSuppressionVersion then
                    return
                end

                for delayedBuffKind in pairs(DODGE_CHARGE_SWITCH_SCREEN_EFFECT_BUFFS) do
                    if self._proxy:CheckBuffByKind(self._uuid, delayedBuffKind) then
                        self._proxy:RemoveBuff(self._uuid, delayedBuffKind)
                    end
                end
            end)
            return
        end
    end
end

---在 7010 实际切入跳跃落地阶段时清理二阶段强化蓝球窗口 Buff。
---@param npcUUID number 跳跃状态改变的角色 UUID。
---@param prevState number 旧跳跃状态（ENpcJumpState）。
---@param nextState number 新跳跃状态（ENpcJumpState）。
function XChar7010:OnNpcJumpStateChange(npcUUID, prevState, nextState) -- 跳跃状态改变事件入口。
    Base.OnNpcJumpStateChange(self, npcUUID, prevState, nextState) -- 保留基类公共跳跃状态处理。

    if npcUUID ~= self._uuid then -- 如果发生跳跃状态改变的不是 7010 自身。
        return -- 其他角色落地不能移除 7010 的强化蓝球窗口 Buff。
    end -- 结束角色 UUID 过滤。

    if nextState ~= ENpcJumpState.IdleJumpToStand and nextState ~= ENpcJumpState.MoveJumpToStand then -- 仅处理实际切入静止或移动跳跃的落地阶段。
        return -- 普通空中状态变化、起跳和其他跳跃状态不清理该 Buff。
    end -- 结束实际落地状态过滤。

    if self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_BLUE_BALL_WINDOW_BUFF) then -- 只有角色实际持有强化蓝球窗口 Buff 时。
        self._proxy:RemoveBuff(self._uuid, TRANSFORM_BLUE_BALL_WINDOW_BUFF) -- 按 Buff Kind 移除落地后失效的强化蓝球窗口。
        self:RefreshConditionalSkillGroups() -- 强化蓝球窗口落地即失效，技能2技能组需要在同帧还原到 701015。
    end -- 结束强化蓝球窗口 Buff 清理。
end -- 结束跳跃落地状态处理。

---在 7010 空中实际进入受击后清理二阶段强化蓝球窗口 Buff。
---@param npcUUID number 动作状态改变的角色 UUID。
---@param prevState number 旧动作状态（ENpcAction）。
---@param nextState number 新动作状态（ENpcAction）。
function XChar7010:OnNpcActionStateChange(npcUUID, prevState, nextState) -- 动作状态改变事件入口。
    Base.OnNpcActionStateChange(self, npcUUID, prevState, nextState) -- 保留基类公共动作状态处理。

    if npcUUID ~= self._uuid or nextState ~= ENpcAction.BeHit then -- 仅处理 7010 自身实际切入受击动作。
        return -- 其他角色及非受击状态切换不影响强化蓝球窗口。
    end -- 结束角色与受击状态过滤。

    self._proxy:AddTimerTask(0, function() -- 等待受击 Logic FSM 完成空中状态切换。
        if not self._proxy:CheckNpcOnAir(self._uuid) then
            return
        end

        if self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_BLUE_BALL_WINDOW_BUFF) then
            self._proxy:RemoveBuff(self._uuid, TRANSFORM_BLUE_BALL_WINDOW_BUFF)
            self:RefreshConditionalSkillGroups()
        end
    end)
end -- 结束空中受击状态处理。

---在 7010 死亡时重置重击输入状态和 P1 蓄力回能计时。
---@param npcUUID number 死亡角色 UUID。
function XChar7010:OnNpcDieEvent(npcUUID) -- 角色死亡事件入口。
    if npcUUID ~= self._uuid then -- 如果死亡角色不是 7010 自身。
        return -- 其他角色死亡不影响本角色蓄力状态。
    end -- 结束角色 UUID 过滤。

    self:ResetHeavyAttackInputChain() -- 死亡立即清理普通重击蓄力链和共用回能计时。
    self:ResetExtremeDodgeCounterState() -- 死亡立即清理二阶段成功闪避派生请求，禁止复活后误补放旧动作。
    self:ClearDodgeChargeSwitchScreenEffectSuppression() -- 死亡结束本轮奖励重击链，并取消旧延迟清理。
    self._heavyAttackTransitionSourceAction = nil -- 清除死亡时可能残留的主动衔接来源动作。
    self:ResetDodgeChargeChain() -- 死亡立即清理长按闪避自动蓄力链和共用回能计时。
    self._dodgeChargeTransitionSourceAction = nil -- 清除死亡时可能残留的长按闪避主动衔接来源动作。
end -- 结束角色死亡处理。

---在 A103 换人下场后清理不能跨角色保留的奖励蓄力标记。
function XChar7010:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    Base.OnSwitchChar(self, outNpcUUID, inNpcUUID, keyId, switchContext)

    if outNpcUUID == self._uuid then
        self:RemoveNormalDodgeSwitchBuff()
        self:ScheduleDodgeChargeSwitchScreenEffectRemoval()
    end
end

---处理 7010 自身获得阶段 Buff 后的技能组及技能球恢复同步。
---@param casterNpcUUID number 添加 Buff 的角色 UUID。
---@param npcUUID number 获得 Buff 的角色 UUID。
---@param buffTableId number 当前 Buff 的模板 ID；XFightBase 桥接自事件的 BuffTableId。
---@param buffKinds table 当前 Buff 的 Kind 列表。
---@param buffUUID number 当前 Buff 的运行实例 ID；XFightBase 桥接自事件的 BuffId。
function XChar7010:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID) -- Buff 添加事件入口。
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID) -- 按基类约定传递模板 ID、Kind 列表和运行实例 ID。

    if npcUUID ~= self._uuid then -- 如果 Buff 不是添加给 7010 自身。
        return -- 其他角色的阶段变化不能切换 7010 的操作键或恢复 Buff。
    end -- 结束 Buff 目标过滤。

    if self._suppressDodgeChargeSwitchScreenEffects and DODGE_CHARGE_SWITCH_SCREEN_EFFECT_BUFFS[buffTableId] then
        self._proxy:RemoveBuff(self._uuid, buffTableId)
        return
    end

    if buffTableId == ULTIMATE_UI_BLOCK_BUFF then -- 如果本角色收到了必杀技屏蔽 UI Buff。
        self:StartUltimateUiBlock() -- 仅在 7010007 实际添加后立即屏蔽 UI。
        return -- 必杀技 UI Buff 不参与阶段技能组同步。
    end -- 结束必杀技 UI Buff 添加处理。

    if buffTableId ~= TRANSFORM_SKILL_GROUP_BUFF and buffTableId ~= NORMAL_SKILL_GROUP_BUFF then -- 只处理 7010001/7010002 两个阶段 Buff 模板。
        if CONDITIONAL_SKILL_GROUP_TRIGGER_BUFFS[buffTableId] then -- 其他会即时改变技能组的 Buff 直接刷新条件技能组。
            self:RefreshConditionalSkillGroups() -- 让闪避、二阶段普攻、技能1、技能2技能组在 Buff 生效帧立即切换。
        end -- 结束条件技能组 Buff 判断。
        return -- 无关 Buff 不触发阶段或技能球恢复同步。
    end -- 结束阶段 Buff 模板过滤。

    if buffTableId == TRANSFORM_SKILL_GROUP_BUFF then -- 二阶段实际生效时。
        self:RemoveNormalDodgeSwitchBuff() -- 奖励蓄力标记只允许在一阶段保留。
    end

    self._pendingExpectedPhaseSkillBallResourceStage = buffTableId == TRANSFORM_SKILL_GROUP_BUFF -- 仅阶段 Buff 添加事件记录最近一次等待实际生效的目标阶段。
    self._phaseBuffSyncPending = true -- 保留待确认状态，直到实际 Buff 阶段匹配目标阶段。
    self:RefreshTransformSkillGroups() -- 先按本事件时刻可见的实际阶段 Buff 状态同步，不提前重置资源。
end -- 结束 Buff 添加事件处理。

---处理 7010 自身移除阶段 Buff 后的技能组及技能球恢复同步。
---@param casterNpcUUID number 添加该 Buff 的角色 UUID。
---@param npcUUID number 移除 Buff 的角色 UUID。
---@param buffTableId number 当前 Buff 的模板 ID；XFightBase 桥接自事件的 BuffTableId。
---@param buffKinds table 当前 Buff 的 Kind 列表。
---@param buffUUID number 当前 Buff 的运行实例 ID；XFightBase 桥接自事件的 BuffId。
function XChar7010:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID) -- Buff 移除事件入口。
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID) -- 按基类约定传递模板 ID、Kind 列表和运行实例 ID。

    if npcUUID ~= self._uuid then -- 如果 Buff 不是从 7010 自身移除。
        return -- 其他角色的阶段变化不能切换 7010 的操作键或恢复 Buff。
    end -- 结束 Buff 目标过滤。


    if buffTableId == ULTIMATE_UI_BLOCK_BUFF then -- 如果本角色的必杀技屏蔽 UI Buff 被移除。
        self:EndUltimateUiBlock() -- 按实际 Buff 移除时刻恢复 UI 与输入。
        return -- 必杀技 UI Buff 不参与阶段技能组同步。
    end -- 结束必杀技 UI Buff 移除处理。

    if buffTableId ~= TRANSFORM_SKILL_GROUP_BUFF and buffTableId ~= NORMAL_SKILL_GROUP_BUFF then -- 只处理 7010001/7010002 两个阶段 Buff 模板。
        if CONDITIONAL_SKILL_GROUP_TRIGGER_BUFFS[buffTableId] then -- 其他会即时改变技能组的 Buff 直接刷新条件技能组。
            self:RefreshConditionalSkillGroups() -- 让闪避、二阶段普攻、技能1、技能2技能组在 Buff 消失帧立即还原。
        end -- 结束条件技能组 Buff 判断。
        return -- 无关 Buff 不触发阶段或技能球恢复同步。
    end -- 结束阶段 Buff 模板过滤。

    self:RefreshTransformSkillGroups() -- 仅按本事件时刻可见的实际阶段 Buff 状态同步技能组和恢复 Buff，不覆盖添加事件等待的目标阶段。
end -- 结束 Buff 移除事件处理。

---按当前阶段 Buff 切换自身技能球自动恢复 Buff：一阶段、二阶段均保留红、蓝球。
---@param isTransformSkillGroupActive boolean 当前是否存在二阶段 Buff。
---@param isNormalSkillGroupActive boolean 当前是否存在一阶段 Buff。
function XChar7010:RefreshSkillBallRecoveryBuff(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 技能球自动恢复 Buff 刷新入口。
    local desiredRecoveryBuffs = nil -- 默认在两个阶段 Buff 都不存在的过渡状态下不保留恢复 Buff。
    if isTransformSkillGroupActive then -- 二阶段 Buff 存在时保留二阶段红、蓝球每 2 秒恢复。
        desiredRecoveryBuffs = TRANSFORM_SKILL_BALL_RECOVERY_BUFFS -- 跨阶段 137 旧系统已废止，不再切换 1 秒加速恢复 Buff。
    elseif isNormalSkillGroupActive then -- 仅一阶段 Buff 存在时保留一阶段红、蓝球恢复。
        desiredRecoveryBuffs = NORMAL_SKILL_BALL_RECOVERY_BUFFS -- 一阶段恢复层 1、类型 1 红技能球和类型 2 蓝技能球。
    end -- 结束当前阶段恢复 Buff 选择。

    for _, recoveryBuff in ipairs(ALL_SKILL_BALL_RECOVERY_BUFFS) do -- 逐一核对一、二阶段红、蓝球恢复 Buff。
        local shouldKeep = desiredRecoveryBuffs and desiredRecoveryBuffs[recoveryBuff] -- 仅当前阶段允许的恢复 Buff 应保留。
        local hasRecoveryBuff = self._proxy:CheckBuffByKind(self._uuid, recoveryBuff) -- 查询角色是否实际持有当前恢复 Buff。
        if shouldKeep and not hasRecoveryBuff then -- 当前阶段需要但尚未持有时。
            self._proxy:ApplyMagic(self._uuid, self._uuid, recoveryBuff, 1) -- 通过 Magic 补加当前阶段允许的技能球自动恢复 Buff。
        elseif not shouldKeep and hasRecoveryBuff then -- 非当前阶段或无有效阶段时仍持有。
            self._proxy:RemoveBuff(self._uuid, recoveryBuff) -- 清除另一阶段或过渡态遗留的恢复 Buff。
        end -- 结束单个恢复 Buff 的同步。
    end -- 结束全部技能球自动恢复 Buff 同步。
end -- 结束技能球自动恢复 Buff 刷新。
---根据已读取的阶段 Buff 状态返回资源重置去重使用的阶段标记。
---@param isTransformSkillGroupActive boolean 当前是否存在二阶段 Buff。
---@param isNormalSkillGroupActive boolean 当前是否存在一阶段 Buff。
---@return boolean|nil 二阶段为 true，一阶段为 false，无有效阶段时为 nil。
function XChar7010:GetPhaseSkillBallResourceStage(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 阶段资源状态转换入口。
    if isTransformSkillGroupActive then -- 二阶段 Buff 存在时优先视为二阶段资源状态。
        return true -- 以 true 表示二阶段。
    end -- 结束二阶段资源状态判断。

    if isNormalSkillGroupActive then -- 仅一阶段 Buff 存在时视为一阶段资源状态。
        return false -- 以 false 表示一阶段，区别于无有效阶段的 nil。
    end -- 结束一阶段资源状态判断。

    return nil -- 两个阶段 Buff 均不存在的过渡态不触发资源重置。
end -- 结束阶段资源状态转换。

---记录角色初始化时已实际生效的阶段，避免首次 Buff 同步重复重置初始化资源。
function XChar7010:InitializePhaseSkillBallResourceStage() -- 初始化阶段资源去重状态入口。
    local isTransformSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) -- 查询初始化时实际存在的二阶段 Buff。
    local isNormalSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, NORMAL_SKILL_GROUP_BUFF) -- 查询初始化时实际存在的一阶段 Buff。
    self._lastConfirmedPhaseSkillBallResourceStage = self:GetPhaseSkillBallResourceStage(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 仅记录实际阶段，不再次施加初始化 Magic。
end -- 结束初始化阶段资源去重状态。

---在阶段 Buff 事件的下一帧确认实际阶段切换后，按阶段重置一次对应的技能球资源。
---@param isTransformSkillGroupActive boolean 当前是否存在二阶段 Buff。
---@param isNormalSkillGroupActive boolean 当前是否存在一阶段 Buff。
function XChar7010:ResetPhaseSkillBallResourcesAfterConfirmedSwitch(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 阶段切换后资源重置入口。
    local currentStage = self:GetPhaseSkillBallResourceStage(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 以同一次阶段 Buff 查询结果作为资源重置门禁。
    if currentStage == nil then -- 两个阶段 Buff 均未实际存在时。
        return -- 过渡态不记录、不重置，等待下一次确认到有效阶段。
    end -- 结束无有效阶段判断。

    if self._lastConfirmedPhaseSkillBallResourceStage == nil then -- 初始化时尚未读取到有效阶段时。
        self._lastConfirmedPhaseSkillBallResourceStage = currentStage -- 首次确认只建立去重基线。
        return -- 初始化后的首次有效阶段不重复执行 ScriptInit 已完成的资源设置。
    end -- 结束首次有效阶段判断。

    if self._lastConfirmedPhaseSkillBallResourceStage == currentStage then -- 实际确认的阶段没有改变时。
        return -- 同阶段重复 Buff 事件或每次刷新均不重置资源。
    end -- 结束阶段未改变判断。

    self._lastConfirmedPhaseSkillBallResourceStage = currentStage -- 先记录已确认的新阶段，避免同帧后续同步重复重置。
    if currentStage then -- 已确认切换到二阶段时。
        self._proxy:ApplyMagic(self._uuid, self._uuid, TRANSFORM_SKILL_BALL_INIT_MAGIC, 1) -- 将层 2、类型 1 技能球重置为 8。
        self._proxy:ApplyMagic(self._uuid, self._uuid, TRANSFORM_SKILL_BALL_BLUE_INIT_MAGIC, 1) -- 将层 2、类型 2 技能球重置为 8。
        self._proxy:SetChargeSkillBallLayer(self._uuid, 2) -- 二阶段确认切换后将技能按钮和外环读取层切换到层 2。
        return -- 二阶段资源重置完成后不进入一阶段分支。
    end -- 结束二阶段资源重置。

    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_SKILL_BALL_INIT_MAGIC, 1) -- 将层 1、类型 1 技能球重置为 8。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_SKILL_BALL_BLUE_INIT_MAGIC, 1) -- 将层 1、类型 2 技能球重置为 8。
    self._proxy:SetChargeSkillBallLayer(self._uuid, 1) -- 一阶段确认切换后将技能按钮和外环读取层切换到层 1。
end -- 结束阶段切换后资源重置。

---按当前实际阶段 Buff 状态同步 Haru2 头像读取的重击能量属性。
---@param isTransformSkillGroupActive boolean 当前是否存在二阶段 Buff。
---@param isNormalSkillGroupActive boolean 当前是否存在一阶段 Buff。
function XChar7010:RefreshPortraitHeavyEnergyAttribute(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 头像重击能量属性同步入口。
    local desiredHeavyEnergyAttr = nil -- 过渡态不切头像来源，避免在阶段 Buff 交替帧抖动。
    if isTransformSkillGroupActive then -- 二阶段 Buff 实际存在时。
        desiredHeavyEnergyAttr = TRANSFORM_HEAVY_ENERGY_ATTR -- 头像切到属性48，显示二阶段真重击能量。
    elseif isNormalSkillGroupActive then -- 一阶段 Buff 实际存在时。
        desiredHeavyEnergyAttr = HEAVY_ENERGY_ATTR -- 切回一阶段时取消二阶段头像来源，恢复默认137重击能量。
    end -- 结束头像重击能量属性目标判断。

    if desiredHeavyEnergyAttr == nil or desiredHeavyEnergyAttr == self._portraitHeavyEnergyAttr then -- 过渡态或目标属性未变化时。
        return -- 不在无有效阶段时抖动头像来源，也避免每帧重复调用相同接口。
    end -- 结束头像重击能量属性重复切换判断。

    self._proxy:SetHaru2PortraitHeavyEnergyAttribute(self._uuid, desiredHeavyEnergyAttr) -- 按当前实际阶段切换头像读取的重击能量属性。
    self._portraitHeavyEnergyAttr = desiredHeavyEnergyAttr -- 记录本次已同步的头像重击能量属性，供后续去重。
end -- 结束头像重击能量属性同步。

---按 7010001/7010002 的实际存在状态刷新三个操作键绑定的技能组。
---@param shouldResetPhaseSkillBalls boolean|nil 是否在本次已确认的阶段同步后重置一次资源。
function XChar7010:RefreshTransformSkillGroups(shouldResetPhaseSkillBalls) -- 阶段技能组刷新入口。
    local isTransformSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) -- 7010001 存在时使用替换组；两 Buff 互斥时其余情况均使用普通组。
    local isNormalSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, NORMAL_SKILL_GROUP_BUFF) -- 7010002 存在时允许保留一阶段红、蓝技能球自动恢复 Buff。
    self:RefreshSkillBallRecoveryBuff(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 每次阶段状态同步时切换恢复 Buff，保持恢复与资源重置相互独立。
    self:RefreshPortraitHeavyEnergyAttribute(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 头像重击能量来源与阶段 Buff 实际状态保持一致。
    if shouldResetPhaseSkillBalls then -- 仅阶段 Buff 事件后的下一帧确认同步允许重置资源。
        self:ResetPhaseSkillBallResourcesAfterConfirmedSwitch(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 按确认后的实际阶段和去重标记执行一次资源重置。
    end -- 结束阶段资源重置时机判断。
    self:RefreshConditionalSkillGroups(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 阶段与阶段内条件技能组统一在同一入口刷新。
end -- 结束阶段技能组刷新。

---返回技能组日志使用的操作键名。
---@param operationKey number 目标操作键。
---@return string 技能组日志使用的操作键名。
function XChar7010:GetSkillGroupOperationKeyName(operationKey) -- 操作键名称查询入口。
    return OPERATION_KEY_NAME_BY_ID[operationKey] or tostring(operationKey) -- 优先输出固定名称；未知键回退到原始数值。
end -- 结束操作键名称查询。

---输出一次技能组切换日志。
---@param operationKey number 发生切换的操作键。
---@param previousSkillGroupId number|nil 切换前技能组 ID。
---@param nextSkillGroupId number 目标技能组 ID。
---@param reason string|nil 本次切换原因。
function XChar7010:LogSkillGroupChange(operationKey, previousSkillGroupId, nextSkillGroupId, reason) -- 技能组切换日志入口。
    if not ENABLE_SKILL_GROUP_LOG then -- 如果技能组日志开关已关闭。
        return -- 不输出任何技能组调试信息。
    end -- 结束技能组日志开关判断。

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid) -- 读取切组时刻的当前动作，便于和输入、Buff 时机对照。
    local message = string.format(
        "操作键=%s(%s)|技能组=%s→%s|原因=%s|动作=%s|有动作=%s",
        self:GetSkillGroupOperationKeyName(operationKey),
        tostring(operationKey),
        tostring(previousSkillGroupId),
        tostring(nextSkillGroupId),
        tostring(reason),
        tostring(currentActionId),
        tostring(hasCurrentAction)
    ) -- 拼出本次切组的统一日志消息。
    XLog.Debug(SKILL_GROUP_LOG_PREFIX, message) -- 使用固定前缀输出技能组切换快照。
end -- 结束技能组切换日志。

---每帧将目标技能组同步到运行时；运行时可能在角色切换或输入栈变化时独立重置操作键，不能只依赖 Lua 缓存跳过写入。
---@param operationKey number 目标操作键。
---@param skillGroupId number 目标技能组 ID。
---@param reason string|nil 本次技能组切换原因。
function XChar7010:SetSkillGroupIfChanged(operationKey, skillGroupId, reason) -- 操作键技能组写入去重入口。
    local previousSkillGroupId = self._lastRequestedSkillGroupByKey[operationKey] -- 读取上次请求目标，仅用于压缩日志。
    self._proxy:SetSkillGroup(self._uuid, operationKey, skillGroupId) -- 每帧同步目标组；运行时已是同组时会自行忽略，不让 Lua 缓存阻断重置后的回写。
    self._lastRequestedSkillGroupByKey[operationKey] = skillGroupId -- 记录本次请求目标，供下一次日志比较。
    if previousSkillGroupId ~= skillGroupId then -- 仅目标组发生变化时输出日志，避免逐帧刷屏。
        self:LogSkillGroupChange(operationKey, previousSkillGroupId, skillGroupId, reason) -- 输出本次请求的技能组变化。
    end -- 结束技能组日志去重。
end -- 结束操作键技能组写入去重。

---记录一阶段技能1起手动作已经开始，立即切入 701006，并等待后续脱离 14 号轴时回切。
---@param skillActionId number 当前实际成功启动的一阶段技能1起手动作 ID。
function XChar7010:StartNormalBall1CastingSkillGroup(skillActionId) -- 一阶段技能1起手切组状态启动入口。
    self._normalBall1CastingActionId = skillActionId -- 记录本次一阶段技能1起手动作，避免其他动作误复用当前切组状态。
    self._normalBall1CastTimingEntered = self._proxy:CheckActionTiming(self._uuid, NORMAL_BALL1_CAST_TIMING_TYPE) -- 兼容动作启动帧已经处于 14 号轴的情况。
end -- 结束一阶段技能1起手切组状态启动。

---清理一阶段技能1起手切组状态。
function XChar7010:StopNormalBall1CastingSkillGroup() -- 一阶段技能1起手切组状态清理入口。
    self._normalBall1CastingActionId = nil -- 清除当前正在跟踪的一阶段技能1起手动作。
    self._normalBall1CastTimingEntered = false -- 同步清除本次动作是否进入过 14 号轴的标记。
end -- 结束一阶段技能1起手切组状态清理。

---判断当前动作是否仍处于一阶段技能1起手切组有效期：动作已启动，且尚未在进入过 14 号轴后脱离该轴。
---@param currentActionId number|nil 当前动作 ID。
---@return boolean 是否仍需保持一阶段技能1切组 701006。
function XChar7010:IsNormalBall1CastingAction(currentActionId) -- 一阶段技能1起手动作判断入口。
    if currentActionId == nil or currentActionId ~= self._normalBall1CastingActionId or NORMAL_BALL1_CAST_ACTIONS[currentActionId] ~= true then -- 仅当前正在跟踪的 7010106/7010160 才能保留一阶段技能1切组状态。
        self:StopNormalBall1CastingSkillGroup() -- 动作被其他动作替换、自然结束或当前未处于指定起手动作时，立即回到默认技能组链。
        return false -- 不在指定动作上时保持或回退到默认技能组 701005。
    end -- 结束一阶段技能1起手动作范围判断。

    if self._proxy:CheckActionTiming(self._uuid, NORMAL_BALL1_CAST_TIMING_TYPE) then -- 当前仍处于 14 号轴内时。
        self._normalBall1CastTimingEntered = true -- 标记本次动作已经进入过 14 号轴，后续离开该轴即可触发回切。
        return true -- 保持一阶段技能1切组 701006。
    end -- 结束 14 号轴内判断。

    if self._normalBall1CastTimingEntered then -- 已经进入过 14 号轴且当前不在 14 号轴内时。
        self:StopNormalBall1CastingSkillGroup() -- 视为本次动作已经脱离 14 号轴，立即结束一阶段技能1切组状态。
        return false -- 让 Ball1 在本帧立刻回到默认技能组 701005。
    end -- 结束已脱离 14 号轴判断。

    return true -- 动作已启动但尚未进入 14 号轴前，仍需保持 701006。
end -- 结束一阶段技能1起手动作判断。

---读取当前属性48是否已经达到满值，用于二阶段普攻 701011 的最高优先级切组。
---@return boolean 是否达到当前属性48上限。
function XChar7010:IsTransformHeavyEnergyFull() -- 属性48满值判断入口。
    local currentTransformHeavyEnergy = self._proxy:GetNpcAttribValue(self._uuid, TRANSFORM_HEAVY_ENERGY_ATTR) or 0 -- 读取当前属性48值。
    local maxTransformHeavyEnergy = self._proxy:GetNpcAttribMaxValue(self._uuid, TRANSFORM_HEAVY_ENERGY_ATTR) or 0 -- 读取当前属性48上限。
    return maxTransformHeavyEnergy > 0 and currentTransformHeavyEnergy >= maxTransformHeavyEnergy -- 仅有效上限下按当前值达到上限视为满值。
end -- 结束属性48满值判断。

---根据当前阶段、Buff、动作和能量刷新 7010 的 Attack/Dodge/Ball1/Ball2 技能组。
---@param isTransformSkillGroupActive boolean|nil 当前是否持有 7010001。
---@param isNormalSkillGroupActive boolean|nil 当前是否持有 7010002。
function XChar7010:RefreshConditionalSkillGroups(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 条件技能组刷新入口。
    if isTransformSkillGroupActive == nil then -- 允许调用方复用当前已读取的阶段状态，未传入时再现场读取。
        isTransformSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) -- 7010001 存在时进入二阶段组链。
    end -- 结束二阶段状态读取。
    if isNormalSkillGroupActive == nil then -- 允许调用方复用当前已读取的阶段状态，未传入时再现场读取。
        isNormalSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, NORMAL_SKILL_GROUP_BUFF) -- 7010002 存在时进入一阶段组链。
    end -- 结束一阶段状态读取。

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid) -- 读取当前动作，用于一阶段技能1释放期间的 Ball1 切组。
    if not hasCurrentAction then -- 当前没有有效动作时。
        currentActionId = nil -- 统一转成 nil，避免后续动作判断误命中旧值。
    end -- 结束当前动作有效性判断。

    local desiredAttackSkillGroup = NORMAL_ATTACK_SKILL_GROUP -- 默认按一阶段普攻基础组初始化。
    local desiredBall1SkillGroup = NORMAL_BALL1_SKILL_GROUP -- 默认按一阶段技能1基础组初始化。
    local desiredBall2SkillGroup = NORMAL_BALL2_SKILL_GROUP -- 默认按一阶段技能2基础组初始化。

    if isTransformSkillGroupActive then -- 7010001 优先级最高，进入二阶段后 Attack/Ball1/Ball2 一律先切到二阶段链。
        desiredAttackSkillGroup = TRANSFORM_ATTACK_SKILL_GROUP -- 二阶段普攻默认组 701009。
        if self:IsTransformHeavyEnergyFull() then -- 48 号能量满值时，701011 的优先级高于 7010070 对应的 701010。
            desiredAttackSkillGroup = TRANSFORM_ATTACK_FULL_ENERGY_SKILL_GROUP -- 满 48 时切到 701011。
        elseif self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_ATTACK_WINDOW_BUFF) then -- 非满 48 时，存在 7010070 切到 701010。
            desiredAttackSkillGroup = TRANSFORM_ATTACK_WINDOW_SKILL_GROUP -- 二阶段普攻窗口组 701010。
        end -- 结束二阶段普攻条件切组判断。

        desiredBall1SkillGroup = TRANSFORM_BALL1_SKILL_GROUP -- 二阶段技能1默认组 701012。
        if self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_BALL1_STEP3_BUFF) then -- 7010072 的优先级高于 7010071。
            desiredBall1SkillGroup = TRANSFORM_BALL1_STEP3_SKILL_GROUP -- 存在 7010072 时切到 701014。
        elseif self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_BALL1_STEP2_BUFF) then -- 仅存在 7010071 时切到 701013。
            desiredBall1SkillGroup = TRANSFORM_BALL1_STEP2_SKILL_GROUP -- 二阶段技能1进阶组 701013。
        end -- 结束二阶段技能1条件切组判断。

        desiredBall2SkillGroup = self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_BLUE_BALL_WINDOW_BUFF) and TRANSFORM_BALL2_ENHANCED_SKILL_GROUP or TRANSFORM_BALL2_SKILL_GROUP -- 7010006 存在时切到 701016，落地或 Buff 消失立刻回 701015。
    elseif isNormalSkillGroupActive then -- 7010002 次高优先级，进入一阶段后 Attack/Ball1/Ball2 先切到一阶段链。
        if (self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR) or 0) >= HEAVY_ATTACK_RELEASE_ENERGY_FINAL_THRESHOLD then -- 137 号能量大于等于 300 时切到一阶段普攻强化组。
            desiredAttackSkillGroup = NORMAL_ATTACK_FULL_HEAVY_SKILL_GROUP -- 一阶段普攻强化组 701002。
        end -- 结束一阶段普攻条件切组判断。

        if self:IsNormalBall1CastingAction(currentActionId) then -- 仅 7010106/7010160 释放期间将 Ball1 切到 701006。
            desiredBall1SkillGroup = NORMAL_BALL1_CASTING_SKILL_GROUP -- 一阶段技能1释放期间切组。
        end -- 结束一阶段技能1条件切组判断。
    end -- 结束阶段优先级判断。

    self:SetSkillGroupIfChanged(ENpcOperationKey.Attack, desiredAttackSkillGroup, "RefreshConditionalSkillGroups:Attack") -- 统一写入当前阶段与条件综合后的 Attack 技能组。
    self:SetSkillGroupIfChanged(ENpcOperationKey.Ball1, desiredBall1SkillGroup, "RefreshConditionalSkillGroups:Ball1") -- 统一写入当前阶段与条件综合后的 Ball1 技能组。
    self:SetSkillGroupIfChanged(ENpcOperationKey.Ball2, desiredBall2SkillGroup, "RefreshConditionalSkillGroups:Ball2") -- 统一写入当前阶段与条件综合后的 Ball2 技能组。

    local desiredDodgeSkillGroup = NORMAL_DODGE_SKILL_GROUP -- 闪避链当前只有一阶段条件切组，默认回退到 701003。
    if isNormalSkillGroupActive and self._proxy:CheckBuffByKind(self._uuid, NORMAL_DODGE_SWITCH_BUFF) then -- 同时满足 7010002 与 7010003 时切到强化闪避组。
        desiredDodgeSkillGroup = NORMAL_DODGE_ENHANCED_SKILL_GROUP -- 一阶段强化闪避组 701004。
    end -- 结束闪避条件切组判断。
    self:SetSkillGroupIfChanged(ENpcOperationKey.Dodge, desiredDodgeSkillGroup, "RefreshConditionalSkillGroups:Dodge") -- 闪避键单独按 Buff 条件维护。
end -- 结束条件技能组刷新。

---在阶段 Buff 事件后持续读取实际状态，直到匹配最近一次添加事件的目标阶段。
---@return boolean 本帧是否已经完成阶段相关技能组刷新。
function XChar7010:UpdatePendingPhaseBuffSync() -- 阶段 Buff 延迟同步入口。
    if not self._phaseBuffSyncPending then -- 没有阶段 Buff 添加事件等待实际状态确认时。
        return false -- 不额外查询 Buff 或改动技能组。
    end -- 结束待同步标记判断。

    local expectedStage = self._pendingExpectedPhaseSkillBallResourceStage -- 读取最近一次阶段 Buff 添加事件记录的目标阶段。
    local isTransformSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) -- 读取当前实际存在的二阶段 Buff。
    local isNormalSkillGroupActive = self._proxy:CheckBuffByKind(self._uuid, NORMAL_SKILL_GROUP_BUFF) -- 读取当前实际存在的一阶段 Buff。
    local currentStage = self:GetPhaseSkillBallResourceStage(isTransformSkillGroupActive, isNormalSkillGroupActive) -- 将当前实际 Buff 状态转换为可与目标比较的阶段标记。
    if currentStage == nil or currentStage ~= expectedStage then -- 尚处于无有效阶段过渡态，或实际状态尚未提交到最近一次添加目标阶段时。
        self:RefreshTransformSkillGroups() -- 允许同步当前实际技能组和恢复 Buff，但绝不提前重置资源或切换球层。
        return true -- 本帧已经完成一次阶段相关刷新，不必在 Update 内重复刷新条件技能组。
    end -- 结束实际阶段未匹配判断。

    self._phaseBuffSyncPending = false -- 仅在实际阶段匹配最近添加目标后消费待确认标记。
    self._pendingExpectedPhaseSkillBallResourceStage = nil -- 已完成确认后清除目标，避免后续同阶段重复触发。
    self:RefreshTransformSkillGroups(true) -- 以已确认的实际阶段同步恢复 Buff，并按去重状态重置资源和切换球层。
    return true -- 本帧已经完成一次阶段相关刷新，不必在 Update 内重复刷新条件技能组。
end -- 结束阶段 Buff 延迟同步。

---二阶段不再继承 P1 HeavyEnergy，也不维护跨阶段衰减或加速球恢复。

---执行 7010 的每帧逻辑。
---@param dt number 当前帧与上一帧之间的时间间隔。
function XChar7010:Update(dt) -- 角色脚本每帧更新入口。
    Base.Update(self, dt) -- 先执行基类每帧逻辑，保留 Haru2 公共更新行为。

    local hasUpdatedPhaseSkillGroups = self:UpdatePendingPhaseBuffSync() -- 仅在阶段 Buff 添加事件后持续复核实际状态，直到匹配最近目标阶段。
    if not hasUpdatedPhaseSkillGroups then -- 仅在本帧尚未完成阶段相关刷新时。
        self:RefreshConditionalSkillGroups() -- 每帧根据当前阶段、Buff、动作和能量刷新 Attack/Dodge/Ball1/Ball2 技能组。
    end -- 结束本帧阶段相关刷新去重判断。
    self:UpdateHeavyEnergyChangeLog() -- 每帧仅在重击能量实际变化时输出变化日志。
    self:UpdateTransformHeavyEnergyChangeLog() -- 每帧仅在属性48实际变化时输出变化日志。
    self:UpdateHeavyAttackInputChain() -- 每帧根据重击动作和按键状态推进分支连段。
    self:UpdateDodgeChargeChain() -- 每帧忽略闪避键松手并自动推进长按闪避奖励重击。
    self:UpdateExtremeDodgeCounter() -- 每帧在成功闪避窗口内根据攻击键输入尝试旧闪避派生。
    self:UpdateChargeEnergyRecovery() -- 仅在两条三段蓄力链实际播放时按自身缩放时间累计并回能。
end -- 结束本帧更新。

---在 7010007 实际添加后开始屏蔽 Haru2 全部战斗 UI 与输入。
function XChar7010:StartUltimateUiBlock() -- 必杀技 UI 屏蔽启动入口。
    self._isUltimateUiBlocked = true -- 仅由 7010007 的实际添加事件进入屏蔽状态。
    self:ControlSkillExUI(true) -- 通过基类按当前角色 UUID 申请公共 UI 与输入屏蔽控制权；新接口无需每帧重申。
end -- 结束必杀技 UI 屏蔽启动。

---在 7010007 实际移除后恢复 Haru2 全部战斗 UI 与输入。
function XChar7010:EndUltimateUiBlock() -- 必杀技 UI 屏蔽清理入口。
    if not self._isUltimateUiBlocked then -- 当前并未由必杀技屏蔽 UI 时。
        return -- 不重复设置 UI 或输入开关。
    end -- 结束 UI 已恢复判断。

    self._isUltimateUiBlocked = false -- 记录本次必杀技 UI 屏蔽已结束。
    self:ControlSkillExUI(false) -- 通过基类释放当前角色持有的公共 UI 与输入控制权。
end -- 结束必杀技 UI 屏蔽清理。

---检测重击能量变化并输出一次中文日志，不参与技能判定。
function XChar7010:UpdateHeavyEnergyChangeLog() -- 重击能量变化日志更新入口。
    local currentHeavyEnergy = self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR) or 0 -- 读取当前帧的实际重击能量值。
    if currentHeavyEnergy == self._lastLoggedHeavyEnergy then -- 如果本帧重击能量与上次输出时一致。
        return -- 数值没有变化时不输出日志，避免每帧刷屏。
    end -- 结束重击能量变化判断。

    XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, string.format("重击能量变化:%s→%s", tostring(self._lastLoggedHeavyEnergy), tostring(currentHeavyEnergy))) -- 输出本次重击能量的旧值和新值。
    self._lastLoggedHeavyEnergy = currentHeavyEnergy -- 保存本次已输出的新值，作为下次变化检测的旧值。
end -- 结束重击能量变化日志更新。

---检测属性48能量变化并输出一次中文日志，不参与技能判定。
function XChar7010:UpdateTransformHeavyEnergyChangeLog() -- 属性48能量变化日志更新入口。
    local currentTransformHeavyEnergy = self._proxy:GetNpcAttribValue(self._uuid, TRANSFORM_HEAVY_ENERGY_ATTR) or 0 -- 读取当前帧的实际属性48能量值。
    if currentTransformHeavyEnergy == self._lastLoggedTransformHeavyEnergy then -- 如果本帧属性48能量与上次输出时一致。
        return -- 数值没有变化时不输出日志，避免每帧刷屏。
    end -- 结束属性48能量变化判断。

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid) -- 读取变化发生帧的实际动作，便于定位写入来源。
    XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, string.format("属性48能量变化:%s→%s|动作=%s|有动作=%s", tostring(self._lastLoggedTransformHeavyEnergy), tostring(currentTransformHeavyEnergy), tostring(currentActionId), tostring(hasCurrentAction))) -- 输出本次属性48能量的旧值、新值和动作。
    self._lastLoggedTransformHeavyEnergy = currentTransformHeavyEnergy -- 保存本次已输出的新值，作为下次变化检测的旧值。
end -- 结束属性48能量变化日志更新。

---清空本次蓄力链的自身缩放时间回能计时，不保留跨链累计。
function XChar7010:ResetChargeEnergyRecoveryTimer() -- 共用蓄力回能计时重置入口。
    self._heavyAttackEnergyRecoveryLastNpcTime = nil -- 清除上次读取的自身缩放时间，防止下一次进入时倒灌。
    self._heavyAttackEnergyRecoveryElapsed = 0 -- 清除未满 0.1 秒的累计时间，禁止跨蓄力链补发。
end -- 结束共用蓄力回能计时重置。

---仅在普通重击或长按闪避的三段实际蓄力动作中按自身缩放时间离散回能。
function XChar7010:UpdateChargeEnergyRecovery() -- 共用蓄力回能每帧更新入口。
    if self._proxy:IsNpcBackState(self._uuid) then -- 真正进入后台后无法继续维持蓄力或回能。
        self:ResetChargeEnergyRecoveryTimer() -- 后台后不能保留累计时间。
        return -- 非蓄力链不读取时间或施加回能 Magic。
    end -- 结束蓄力链状态判断。

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid) -- 读取当前实际播放的动作，避免仅按预期阶段回能。
    if not hasCurrentAction or (not HEAVY_ATTACK_CHARGE_ACTION_MAP[currentActionId] and not DODGE_CHARGE_HOLD_ACTION_MAP[currentActionId]) then -- 当前不是任一三段蓄力动作时。
        self:ResetChargeEnergyRecoveryTimer() -- 动作离开蓄力链后立即清零，禁止延迟补发。
        return -- 非蓄力动作不累计或施加回能。
    end -- 结束实际蓄力动作判断。

    local currentNpcTime = self._proxy:GetNpcTime(self._uuid) -- 使用角色自身已缩放时间，顿帧时该时间不推进。
    if self._heavyAttackEnergyRecoveryLastNpcTime == nil then -- 本次蓄力链首次检测到实际蓄力动作时。
        self._heavyAttackEnergyRecoveryLastNpcTime = currentNpcTime -- 只建立时间基准，不能按角色已有时间倒灌回能。
        return -- 首帧不施加回能 Magic。
    end -- 结束首次进入蓄力动作判断。

    local elapsed = currentNpcTime - self._heavyAttackEnergyRecoveryLastNpcTime -- 仅累计自身缩放时间差，缓慢或加速时与动作同速。
    if elapsed < 0 then -- 自身时间异常回退时。
        self._heavyAttackEnergyRecoveryLastNpcTime = currentNpcTime -- 重建基准，避免错误补发。
        return -- 本帧不累计或施加回能。
    end -- 结束自身时间回退判断。

    self._heavyAttackEnergyRecoveryLastNpcTime = currentNpcTime -- 即使顿帧差值为 0 也保持当前时间基准。
    self._heavyAttackEnergyRecoveryElapsed = self._heavyAttackEnergyRecoveryElapsed + elapsed -- 保留顿帧前未满 0.1 秒的累计时间。
    local recoveryCount = math.floor((self._heavyAttackEnergyRecoveryElapsed + 0.000001) / HEAVY_ATTACK_ENERGY_RECOVERY_INTERVAL) -- 按 0.1 秒离散计算本帧应补齐的回能次数，并容忍浮点误差。
    if recoveryCount <= 0 then -- 尚未累计满一个离散回能周期时。
        return -- 不施加 Magic，等待后续自身时间推进。
    end -- 结束离散回能周期判断。

    self._heavyAttackEnergyRecoveryElapsed = math.max(0, self._heavyAttackEnergyRecoveryElapsed - recoveryCount * HEAVY_ATTACK_ENERGY_RECOVERY_INTERVAL) -- 保留不足一个周期的余量，防止低帧率漏发或浮点误差产生负余量。
    for _ = 1, recoveryCount do -- 逐个补齐本帧跨过的 0.1 秒周期。
        self._proxy:ApplyMagic(self._uuid, self._uuid, HEAVY_ATTACK_ENERGY_RECOVERY_MAGIC, 1) -- 普通施加 7010902，每次固定增加 6 HeavyEnergy。
    end -- 结束离散回能 Magic 补齐。
end -- 结束共用蓄力回能每帧更新。

---进入由关键帧事件开启的空中状态，并记录负责恢复该状态的来源动作。
---@param skillActionId number 发送 ChangeAirStatus 事件的动作 ID。
function XChar7010:EnterAirStatus(skillActionId) -- 空中状态进入入口。
    self._airStatusSourceAction = skillActionId -- 记录当前空中状态必须等待的 EndAirStatus 来源动作。
    self._proxy:SetNpcGravity(self._uuid, 0, 0) -- 将跳跃重力和自由落体重力都设为 0，使角色保持空中状态。
end -- 结束空中状态进入。

---结束关键帧空中状态并恢复角色默认重力。
function XChar7010:EndAirStatus() -- 空中状态结束入口。
    self._proxy:SetNpcGravity(self._uuid, -50, -15) -- 将跳跃重力恢复为 -50，并将自由落体重力恢复为 -15。
    self._airStatusSourceAction = nil -- 无论由关键帧还是动作退出恢复，都清除空中状态来源动作。
end -- 结束空中状态结束处理。

---保留基类输入事件处理；重击松手改由 Update 中的 IsKeyUp 边沿轮询。
---@param keyId number 当前输入事件对应的操作键。
---@param isDown boolean 当前输入事件是否为按下。
function XChar7010:OnKeyOperation(keyId, isDown) -- 玩家输入事件入口。
    Base.OnKeyOperation(self, keyId, isDown) -- 保留基类可能存在的公共输入处理。

    if keyId ~= HEAVY_ATTACK_INPUT_KEY or not isDown then -- 仅在攻击键再次按下时记录成功闪避后的旧派生输入。
        return -- 其他输入仍交由现有逻辑处理。
    end -- 结束攻击键按下过滤。

    if not self._extremeDodgeCounterAction or not self._extremeDodgeCounterSourceAction then -- 当前没有打开成功闪避后的旧派生窗口时。
        return -- 攻击键按下不额外记录请求。
    end -- 结束旧派生窗口存在性判断。

    self._extremeDodgeCounterRequested = true -- 记录玩家已经在本次成功闪避窗口里再次按下攻击键。
    self._extremeDodgeCounterLastCastBlockReason = nil -- 新的一次按键请求允许重新记录首个阻塞原因。
    --[[
    self:TryCastExtremeDodgeCounterAction() -- 在按下攻击键的同一帧先尝试一次普通动作接口。
    ]] -- 先保留原调用位置，当前按需求临时停用成功闪避后的 Lua 反击释放，后续继续迭代。
end -- 结束玩家输入事件处理。

---重置二阶段成功闪避后的旧派生窗口状态。
function XChar7010:ResetExtremeDodgeCounterState() -- 成功闪避旧派生状态重置入口。
    self._extremeDodgeCounterRequested = false -- 清除本次窗口里是否已再次按下攻击键的记录。
    self._extremeDodgeCounterAction = nil -- 清除当前准备释放的旧闪避派生动作。
    self._extremeDodgeCounterSourceAction = nil -- 清除打开本次窗口的来源闪避动作。
    self._extremeDodgeCounterLastCastBlockReason = nil -- 清除阻塞日志去重标记。
end -- 结束成功闪避旧派生状态重置。

---记录最近一次启动的闪避动作来源，供 NpcDodge 事件跨过动作切帧时序差使用。
---@param actionId number 最近成功启动的闪避动作 ID。
function XChar7010:MarkRecentExtremeDodgeSourceAction(actionId) -- 最近闪避动作来源缓存写入口。
    self._recentExtremeDodgeSourceAction = actionId -- 记录当前最近成功启动的闪避动作来源。
    self._recentExtremeDodgeSourceExpireNpcTime = self._proxy:GetNpcTime(self._uuid) + EXTREME_DODGE_SOURCE_ACTION_CACHE_DURATION -- 只保留一小段自身缩放时间，避免跨太久误判到无关事件。
end -- 结束最近闪避动作来源缓存写入。

---读取仍在有效期内的最近闪避动作来源；超时后立即清空，避免后续误用。
---@return number|nil actionId 最近可用的闪避动作来源。
function XChar7010:GetRecentExtremeDodgeSourceAction() -- 最近闪避动作来源缓存读取入口。
    if not self._recentExtremeDodgeSourceAction then -- 当前没有缓存的闪避动作来源时。
        return nil -- 无可用来源。
    end -- 结束最近来源存在性判断。

    local currentNpcTime = self._proxy:GetNpcTime(self._uuid) -- 读取当前自身缩放时间，保证顿帧时与动作时序一致。
    if self._recentExtremeDodgeSourceExpireNpcTime and currentNpcTime > self._recentExtremeDodgeSourceExpireNpcTime then -- 缓存已经过期时。
        self._recentExtremeDodgeSourceAction = nil -- 立即清空过期来源，避免被后续无关事件误用。
        self._recentExtremeDodgeSourceExpireNpcTime = nil -- 同步清空失效时间。
        return nil -- 过期来源不再可用。
    end -- 结束最近来源过期判断。

    return self._recentExtremeDodgeSourceAction -- 返回仍在有效期内的最近闪避动作来源。
end -- 结束最近闪避动作来源缓存读取。

---根据当前成功闪避来源动作决定旧闪避派生动作。
---@param currentActionId number 当前正在播放的闪避动作 ID。
---@return number|nil 当前来源动作对应的旧闪避派生动作 ID。
function XChar7010:GetExtremeDodgeCounterAction(currentActionId) -- 成功闪避旧派生动作查询入口。
    if currentActionId == 7010145 then -- 空中闪避成功后。
        return EXTREME_DODGE_AIR_COUNTER_ACTION -- 派生空中旧闪避反击 7010141。
    end -- 结束空中闪避来源判断。

    if currentActionId == 7010146 or currentActionId == 7010147 then -- 地面前闪或后闪成功后。
        return EXTREME_DODGE_GROUND_COUNTER_ACTION -- 派生地面旧闪避反击 7010140。
    end -- 结束地面闪避来源判断。

    return nil -- 其他动作不是当前接入的成功闪避来源。
end -- 结束成功闪避旧派生动作查询。

---在成功闪避窗口内持续按普通动作裁决尝试旧闪避派生。
---@return boolean 当前调用中是否成功提交旧闪避派生动作。
function XChar7010:TryCastExtremeDodgeCounterAction() -- 成功闪避旧派生动作请求入口。
    if not self._extremeDodgeCounterRequested then -- 当前窗口里还没有收到“再次按下攻击键”的输入时。
        return false -- 不主动请求旧闪避派生动作。
    end -- 结束是否已记录攻击输入判断。

    local actionId = self._extremeDodgeCounterAction -- 读取本次窗口允许派生的目标动作。
    local sourceActionId = self._extremeDodgeCounterSourceAction -- 读取打开本次窗口的成功闪避来源动作。
    if not actionId or not sourceActionId then -- 窗口状态不完整时。
        self:ResetExtremeDodgeCounterState() -- 立即清空异常状态，避免跨动作残留。
        return false -- 不继续请求动作。
    end -- 结束窗口状态完整性判断。

    if not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then -- 成功闪避来源动作已离开时。
        self:ResetExtremeDodgeCounterState() -- 旧派生窗口只在来源闪避动作仍有效时成立。
        return false -- 禁止从无关动作补放旧闪避派生。
    end -- 结束来源闪避动作有效性判断。

    --[[
    local success = self._proxy:CastAction(self._uuid, actionId) -- 仍使用普通动作接口，保留当前动作条件和打断裁决。
    if not success then -- 本帧尚未进入允许旧派生的动作裁决窗口时。
        if self._extremeDodgeCounterLastCastBlockReason == nil then -- 每次按键请求只记录一次首个阻塞原因。
            self._extremeDodgeCounterLastCastBlockReason = "成功闪避旧派生被上层裁决拒绝" -- 标记本次窗口已输出过阻塞诊断。
            XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, string.format("成功闪避派生受阻|来源=%s|目标=%s", tostring(sourceActionId), tostring(actionId))) -- 记录当前来源动作与目标动作，便于实机核对窗口时机。
        end -- 结束阻塞日志去重判断。
        return false -- 只要来源动作仍有效，就继续等待后续帧重试。
    end -- 结束旧闪避派生动作释放失败判断。

    self:ResetExtremeDodgeCounterState() -- 动作已成功提交后立即关闭本次成功闪避窗口。
    return true -- 本次调用已成功提交旧闪避派生动作。
    ]] -- 当前按需求保留原释放代码，但暂时停用 Lua 直接释放反击技能。

    return false -- 临时停用成功闪避后的 Lua 反击释放，待后续迭代重新接回。
end -- 结束成功闪避旧派生动作请求。

---在成功闪避窗口有效期间维护旧闪避派生输入和动作重试。
function XChar7010:UpdateExtremeDodgeCounter() -- 成功闪避旧派生每帧更新入口。
    if self._proxy:IsNpcBackState(self._uuid) then -- 真正进入后台后不允许保留前台成功闪避窗口。
        self:ResetExtremeDodgeCounterState() -- 后台立即清理，避免回到前台后补放。
        return -- 后台状态不再处理旧闪避派生。
    end -- 结束后台状态判断。

    if not self._extremeDodgeCounterSourceAction then -- 当前没有打开成功闪避窗口时。
        return -- 本帧不处理旧闪避派生。
    end -- 结束成功闪避窗口存在性判断。

    if not self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) then -- 已不处于二阶段时。
        self:ResetExtremeDodgeCounterState() -- 二阶段专属旧闪避派生窗口必须立即失效。
        return -- 不再继续请求动作。
    end -- 结束二阶段阶段 Buff 判断。

    if not self._proxy:CheckNpcCurrentAction(self._uuid, self._extremeDodgeCounterSourceAction) then -- 来源闪避动作已经退出时。
        self:ResetExtremeDodgeCounterState() -- 窗口结束，不保留跨动作请求。
        return -- 本帧不再继续请求动作。
    end -- 结束来源闪避动作有效性判断。

    if self._extremeDodgeCounterRequested then -- 玩家已经在窗口里再次按下攻击键后。
        --[[
        self:TryCastExtremeDodgeCounterAction() -- 仅在来源闪避动作仍有效时持续重试普通动作接口。
        ]] -- 当前按需求临时停用成功闪避后的 Lua 反击释放，后续继续迭代。
    end -- 结束是否已记录攻击输入判断。
end -- 结束成功闪避旧派生每帧更新。

---按统一入口施放极限闪避表现链 Magic。
---@param targetUUID number 需要吃到本次 Magic 的目标 UUID。
---@param magicId number 本次需要施放的 Magic ID。
function XChar7010:ApplyExtremeDodgeMagic(targetUUID, magicId) -- 极限闪避 Magic 施放统一入口。
    self._proxy:ApplyMagic(self._uuid, targetUUID, magicId, 0, 0, 0) -- 极限闪避链统一使用表内参数，不在 Lua 覆盖运行时参数。
end -- 结束极限闪避 Magic 施放处理。

---按 7009 同口径选择极限闪避镜头细化分流。
---@param attackerUUID number 当前闪避对应的攻击者 UUID。
function XChar7010:PlayExtremeDodgeCameraSplit(attackerUUID) -- 极限闪避镜头细化分流入口。
    if attackerUUID == nil or attackerUUID == 0 or not self._proxy:CheckNpc(attackerUUID) then -- 攻击者无效时无法读取相对距离和高度差。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_FAR_OFFSET_MAGIC) -- 与 7009 的取值失败分支保持一致，先落远距离镜头偏移。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_FOV_MAGIC) -- 取值失败时仍补 FOV 拉大，避免镜头表现过平。
        return -- 无需继续读取坐标和距离。
    end -- 结束攻击者有效性判断。

    local selfPos = self._proxy:GetNpcPosition(self._uuid) -- 读取自身当前位置，供后续计算相对高度差。
    local attackerPos = self._proxy:GetNpcPosition(attackerUUID) -- 读取攻击者当前位置，供后续计算相对高度差。
    local heightDiff = nil -- 默认认为高度差暂不可用，沿用 7009 的取值失败兜底分支。
    if selfPos ~= nil and attackerPos ~= nil and selfPos.y ~= nil and attackerPos.y ~= nil then -- 两侧坐标都有效时。
        heightDiff = attackerPos.y - selfPos.y -- 与 7009 相同，按攻击者相对自身的高度差做镜头分流。
    end -- 结束高度差计算判断。

    local distance = self._proxy:GetNpcDistance(self._uuid, attackerUUID, true) -- 与 7009 相同，读取带三维判定的目标距离。
    if heightDiff == nil or distance == nil then -- 任一值取不到时按 7009 兜底分支处理。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_FAR_OFFSET_MAGIC) -- 取值失败时默认用远距离镜头偏移。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_FOV_MAGIC) -- 取值失败时默认补 FOV 拉大。
        return -- 兜底分支处理完成后结束。
    end -- 结束取值失败判断。

    if math.abs(heightDiff) <= EXTREME_DODGE_CAMERA_NEAR_HEIGHT_DIFF_LIMIT and distance <= EXTREME_DODGE_CAMERA_NEAR_DISTANCE_LIMIT then -- 高差和距离都落入近距离阈值时。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_NEAR_OFFSET_MAGIC) -- 近距离命中时播放近距离镜头偏移。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_FOV_MAGIC) -- 近距离分支同时补 FOV 拉大。
        return -- 近距离分流处理完成后结束。
    end -- 结束近距离镜头分流判断。

    self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_FAR_OFFSET_MAGIC) -- 其余情况与 7009 相同，只播放远距离镜头偏移。
end -- 结束极限闪避镜头细化分流。

---按当前已落地的 A103 工作簿播放极限闪避成功表现，并继续保留 7010 自己的反击窗口实现。
---@param attackerUUID number 当前闪避对应的攻击者 UUID。
function XChar7010:PlayExtremeDodgeFeedback(attackerUUID) -- 极限闪避成功表现播放入口。
    local isTransform = self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) -- 先读取当前是否处于二阶段，供奖励和窗口规则共用。

    self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_INVINCIBLE_MAGIC) -- 先给 7010 自己追加与 7009 同口径的额外无敌。
    self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_EFFECT_MAGIC) -- 播放极限闪避角色特效。
    self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_SCENE_DARKEN_MAGIC) -- 播放极限闪避场景压暗。
    self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_TIMESCALE_MAGIC) -- 播放极限闪避停顿。
    self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_CAMERA_ROTATE_MAGIC) -- 播放极限闪避镜头旋转。
    self:PlayExtremeDodgeCameraSplit(attackerUUID) -- 在固定旋转之外，按 7009 同口径补近距/远距/FOV 分流。

    if isTransform then -- 当前实际处于二阶段时。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_TRANSFORM_RED_BALL_REWARD_MAGIC) -- 复用现有二阶段红球 +2。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_TRANSFORM_BLUE_BALL_REWARD_MAGIC) -- 复用现有二阶段蓝球 +2。
    else -- 当前不处于二阶段时。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_NORMAL_RED_BALL_REWARD_MAGIC) -- 复用现有一阶段红球 +2。
        self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_NORMAL_BLUE_BALL_REWARD_MAGIC) -- 复用现有一阶段蓝球 +2。
    end -- 结束按阶段分流球奖励。

    self:ApplyExtremeDodgeMagic(self._uuid, EXTREME_DODGE_PT_REWARD_MAGIC) -- 当前工作簿已改成 A103 自有 PT 奖励 Magic。

    if attackerUUID ~= nil and attackerUUID ~= 0 and self._proxy:CheckNpc(attackerUUID) then -- 攻击者有效时仍按 7009 口径给攻击者追加停顿。
        self:ApplyExtremeDodgeMagic(attackerUUID, EXTREME_DODGE_TIMESCALE_MAGIC) -- 保留极限闪避成功时攻击者受停顿的机制。
    end -- 结束攻击者停顿判断。
end -- 结束极限闪避成功表现播放。

---在成功闪避时播放完整表现，并仅在二阶段打开旧闪避派生输入窗口。
---@param sourceUUID number 触发闪避的角色 UUID。
---@param attackerUUID number 当前闪避对应的攻击者 UUID。
---@param dodgeType number 闪避结果类型；1 表示成功闪避。
---@param missileTemplateId number 当前闪避对应的子弹模板 ID。
function XChar7010:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId) -- 闪避结果事件入口。
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId) -- 保留 Haru2 基类的通用闪避成功收益。

    if sourceUUID ~= self._uuid then -- 只处理 7010 自身的闪避事件。
        return -- 其他角色闪避不会打开本角色的旧派生窗口。
    end -- 结束闪避来源过滤。

    if dodgeType ~= 1 then -- 仅成功闪避才允许接入旧闪避派生。
        return -- 普通闪避或其他类型结果不处理。
    end -- 结束成功闪避类型判断。

    self:PlayExtremeDodgeFeedback(attackerUUID) -- 先按 7009 口径播放成功闪避效果链；效果播放不依赖后续能否闭合到旧派生来源动作。

    local sourceActionId = nil -- 成功闪避本次判定使用的来源动作。
    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid) -- 先读取闪避成功当刻的当前动作。
    if hasCurrentAction and EXTREME_DODGE_SOURCE_ACTION_MAP[currentActionId] then -- 当前动作仍是三种已接入闪避来源之一时。
        sourceActionId = currentActionId -- 优先使用当前动作，保持与实际正在播放的地空来源一致。
    else -- 如果 NpcDodge 事件到达时动作已经切帧或刚退出。
        sourceActionId = self:GetRecentExtremeDodgeSourceAction() -- 回退到最近一次成功启动的闪避动作来源缓存。
    end -- 结束来源动作优先级判断。

    if not sourceActionId or not EXTREME_DODGE_SOURCE_ACTION_MAP[sourceActionId] then -- 当前动作与最近缓存都无法闭合到三种闪避来源时。
        self:ResetExtremeDodgeCounterState() -- 效果已播放，但没有可用来源动作时不打开旧派生窗口。
        return -- 保持来源动作限制，但不再让来源动作识别失败连带吞掉成功闪避效果。
    end -- 结束成功闪避来源动作闭合判断。

    if not self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) then -- 旧闪避派生只在二阶段接入。
        self:ResetExtremeDodgeCounterState() -- 一阶段仅保留极限闪避效果，不记录额外的旧派生输入窗口。
        return -- 一阶段成功闪避到此为止。
    end -- 结束二阶段判断。

    local counterActionId = self:GetExtremeDodgeCounterAction(sourceActionId) -- 按本次闭合出来的闪避来源动作决定旧派生目标。
    if not counterActionId then -- 当前成功闪避来源动作不在已接入集合内时。
        return -- 保持现状，不误接其他闪避或系统动作。
    end -- 结束旧派生目标动作判断。

    self:ResetExtremeDodgeCounterState() -- 先清掉可能残留的旧窗口，再记录本次新的成功闪避入口。
    self._extremeDodgeCounterAction = counterActionId -- 保存本次成功闪避允许派生的目标动作。
    self._extremeDodgeCounterSourceAction = sourceActionId -- 锁定打开窗口的原闪避动作，后续只在该动作仍有效时重试。
end -- 结束闪避结果事件处理。

---将 7010 的当前位置作为闪现落点，修正到能够容纳角色的地面位置；修正失败时不移动角色。
function XChar7010:SnapToGroundBeforeAction() -- 施法前贴地入口。
    if not self._proxy:CheckNpcOnAir(self._uuid) then -- 已处于地面状态时无需进行位置修正或重置状态。
        return true -- 保持当前位置，避免地面施法前产生额外闪现。
    end -- 结束地面状态判断。

    local position = self._proxy:GetNpcPosition(self._uuid) -- 读取角色当前坐标，作为向下检测地面的基准。
    if not position then -- 未取得当前位置时无法构造安全的修正请求。
        return false -- 不移动、不重置空中状态。
    end -- 结束当前位置有效性判断。

    local isSucceed, groundedPosition = self._proxy:FixGroundPosByNpc(position, position, self._uuid, GROUND_FIX_RAY_MAX_DISTANCE, false) -- 使用角色碰撞体校验当前位置对应的可站立地面；不允许向起点横向回退，避免施法前意外位移。
    if not isSucceed or not groundedPosition then -- 在允许向下修正距离内未找到可容纳角色的地面时。
        return false -- 保留当前位置和空中状态，交由动作自身或后续逻辑处理。
    end -- 结束地面位置修正成功判断。

    self._proxy:SetNpcPosition(self._uuid, groundedPosition, false) -- 仅使用修正成功后的安全落点执行闪现。
    self._proxy:TeleportResetNpcOnGround(self._uuid) -- 成功贴地后清除跳跃状态和向上残余速度。
    return true -- 供后续需要区分贴地成功与失败的调用方复用。
end -- 结束施法前贴地处理。

---根据当前贴地动作选择需要写入的残影 Buff Magic。
---@param skillActionId number 即将释放的技能动作 ID。
---@return number|nil 贴地前需要施加的 Buff Magic；非贴地动作返回 nil。
function XChar7010:GetSnapToGroundBuffMagic(skillActionId) -- 贴地 Buff Magic 查询入口。
    if not SNAP_TO_GROUND_ACTIONS[skillActionId] then -- 非贴地动作不需要额外写入残影相关 Buff。
        return nil -- 交由原有动作前逻辑继续处理。
    end -- 结束贴地动作判断。

    if SNAP_TO_GROUND_NO_BUFF_ACTIONS[skillActionId] then -- 指定动作只贴地，不额外写入残影相关 Buff。
        return nil -- 保留贴地，但跳过贴地 Buff。
    end -- 结束只贴地不加 Buff 的动作判断。

    if SNAP_TO_GROUND_EX_SKILL_ACTIONS[skillActionId] then -- 必杀/超必杀贴地时使用取消残影 Buff。
        return SNAP_TO_GROUND_EX_SKILL_BUFF_MAGIC -- 7010841 对应取消残影。
    end -- 结束必杀/超必杀贴地判断。

    return SNAP_TO_GROUND_NORMAL_BUFF_MAGIC -- 其他贴地动作统一添加残影 Buff 7010842。
end -- 结束贴地 Buff Magic 查询。

---在指定动作释放前记录重击起手能量或将角色贴到实际地面。
---@param skillActionId number 即将释放的技能动作 ID。
---@param launcherId number 即将释放动作的角色 UUID。
---@param targetId number 动作目标 UUID。
---@param targetSceneObjId number 动作目标场景对象 ID。
---@param isAbort boolean 本次动作是否会被中断。
function XChar7010:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort) -- 技能动作释放前事件入口。
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort) -- 先保留基类的公共动作释放前处理。

    if launcherId ~= self._uuid then -- 如果即将释放动作的角色不是 7010 自身。
        return -- 其他角色不能修改 7010 的重击起手记录或位置。
    end -- 结束动作过滤。

    if skillActionId == HEAVY_ATTACK_START_ACTION then -- 如果即将释放的是重击起始动作 7010112。
        self._heavyAttackStartEnergy = self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR) or 0 -- 在表格 Magic 扣能前记录本次连段的起手能量。
    end -- 结束重击起始动作判断。

    local snapToGroundBuffMagic = self:GetSnapToGroundBuffMagic(skillActionId) -- 读取当前贴地动作应写入的残影 Buff Magic。
    if SNAP_TO_GROUND_ACTIONS[skillActionId] and self._proxy:CheckNpcOnAir(self._uuid) then -- 仅在空中释放指定动作时才执行贴地与贴地 Buff。
        if snapToGroundBuffMagic then -- 仅对需要写入贴地 Buff 的动作追加残影相关 Magic。
            self._proxy:ApplyMagic(self._uuid, self._uuid, snapToGroundBuffMagic, 1) -- 通过 Magic 写入残影或取消残影 Buff，禁止直接调用 AddBuff。
        end -- 结束贴地 Buff 追加判断。
        self:SnapToGroundBeforeAction() -- 在动作释放前修正到可容纳角色的实际地面位置。
    end -- 结束施法前贴地动作判断。
end -- 结束技能动作释放前事件处理。

---在 7010 实际成功启动后建立蓄力输入阶段，并处理指定动作的高度子弹判定。
---@param skillActionId number 已成功启动的技能动作 ID。
---@param launcherId number 已成功启动动作的角色 UUID。
---@param targetId number 动作目标 UUID。
---@param targetSceneObjId number 动作目标场景对象 ID。
---@param isAbort boolean 本次动作是否会被中断。
function XChar7010:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort) -- 技能动作成功启动后事件入口。
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort) -- 先保留 Haru2 基类的公共动作成功启动处理。

    if launcherId ~= self._uuid then -- 如果成功启动动作的角色不是 7010 自身。
        self:TryCastAllySuperQteTriggeredDodgeChargeFinal(skillActionId, launcherId) -- 仅在 A103 已进入奖励重击链时，允许队友重击动作将其直接推到 7010158。
        return -- 其他角色不继续进入 7010 自身动作后的重击、贴地、评分和高度判定逻辑。
    end -- 结束动作释放者判断。

    local ptState = self._proxy:Haru2GetPTState() -- 本次动作实际启动时读取一次 PT 状态，避免同帧分支口径不一致。
    local ptRateMagic = PT_RATE_MAGIC_BY_ACTION[skillActionId] -- 仅真重击、PT 合击和 PT 超 COMBO 存在评分奖励。
    if ptRateMagic and PT_ACTIVE_STATES[ptState] then -- 仅在已启动 PT 内为成功启动动作增加对应分类评分。
        self._proxy:ApplyMagic(self._uuid, self._uuid, ptRateMagic, 1) -- 使用 ApplyMagic，保证评分效果按运行时 Magic 链同步。
    end -- 结束 PT 评分奖励判断。

    if TRANSFORM_HEAVY_ATTACK_ACTIONS[skillActionId] and not PT_ACTIVE_STATES[ptState] then -- 非已启动 PT 内的二阶段真重击成功启动后恢复一阶段。
        self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_SKILL_GROUP_MAGIC, 1) -- 通过 Magic 添加 7010002；PT 内保持二阶段，其他状态均走原退出链。
    end -- 结束二阶段真重击后的阶段退出判断。

    if NORMAL_BALL1_CAST_ACTIONS[skillActionId] then -- 一阶段技能1起手动作实际成功启动后。
        self:StartNormalBall1CastingSkillGroup(skillActionId) -- 动作一启动就进入 701006，并等待后续脱离 14 号轴时回切。
        self:RefreshConditionalSkillGroups() -- 让 Ball1 在动作开始帧立即切到 701006，而不是等下一帧 Update。
    end -- 结束一阶段技能1起手动作切组即时刷新。

    if skillActionId == HEAVY_ATTACK_START_ACTION then -- 7010112 实际启动后立即建立第一段蓄力输入阶段。
        self:EnterHeavyAttackChainState(HEAVY_CHAIN_STATE_WAIT_FIRST_INPUT) -- 松手事件无需等待下一帧 Update 再确认来源动作。
    elseif skillActionId == HEAVY_ATTACK_FIRST_HOLD_ACTION then -- 7010111 实际启动后立即建立第二段蓄力输入阶段。
        self:EnterHeavyAttackChainState(HEAVY_CHAIN_STATE_WAIT_SECOND_INPUT) -- 松手事件直接按 7010111 作为普通动作衔接来源。
    elseif skillActionId == HEAVY_ATTACK_SECOND_HOLD_ACTION then -- 7010115 实际启动后立即建立最终蓄力输入阶段。
        self:EnterHeavyAttackChainState(HEAVY_CHAIN_STATE_WAIT_FINAL_RELEASE) -- 松手事件直接按 7010115 作为普通动作衔接来源。
    end -- 结束蓄力动作实际启动后的输入阶段建立。

    if skillActionId == DODGE_CHARGE_START_ACTION then -- 长按闪避奖励重击第一段实际启动后才开始独立计时。
        self:EnterDodgeChargeChainState(DODGE_CHARGE_STATE_WAIT_FIRST_TRANSITION) -- 7010152 满 1.2 秒后自动请求 7010153。
    elseif skillActionId == DODGE_CHARGE_FIRST_HOLD_ACTION then -- 长按闪避奖励重击第二段实际启动后才开始独立计时。
        self:EnterDodgeChargeChainState(DODGE_CHARGE_STATE_WAIT_SECOND_TRANSITION) -- 7010153 满 1.2 秒后自动请求 7010154。
    elseif skillActionId == DODGE_CHARGE_SECOND_HOLD_ACTION then -- 长按闪避奖励重击第三段实际启动后才开始独立计时。
        self:EnterDodgeChargeChainState(DODGE_CHARGE_STATE_WAIT_FINAL_RELEASE) -- 7010154 满 1.6 秒后自动请求 7010158。
    elseif skillActionId == DODGE_CHARGE_FINAL_RELEASE_ACTION then -- 自动终结动作已经实际启动时。
        self:ResetDodgeChargeChain() -- 终结动作不再继续回能或请求后续动作。
        self:ClearDodgeChargeSwitchScreenEffectSuppression(true) -- 终结段不再拦截新 Buff，但必须保留换人时已排队的删除。
    end -- 结束长按闪避自动蓄力动作实际启动处理。

    if EXTREME_DODGE_SOURCE_ACTION_MAP[skillActionId] then -- 三种闪避动作实际成功启动时。
        self:MarkRecentExtremeDodgeSourceAction(skillActionId) -- 记录最近一次成功启动的闪避动作来源，供 NpcDodge 事件跨帧回退使用。
    end -- 结束最近闪避动作来源缓存刷新。

    if HEIGHT_DECISION_ON_CAST_ACTIONS[skillActionId] then -- 如果当前成功启动的是没有高度事件关键帧的指定子弹动作。
        self:DecideMissileByHeight() -- 复用 7010128 的目标高度判定，写入供后续子弹条件读取的唯一 Buff。
        return -- 高度判定 Buff 已写入，无需继续处理。
    end -- 结束动作成功启动后的高度判定。
end -- 结束动作成功启动后的重击输入阶段与高度子弹判定处理。

---在当前已知队友 SuperQTE 动作成功启动时，将已进入奖励重击链的 A103 直接推到 7010158。
---@param skillActionId number 其他角色成功启动的动作 ID。
---@param launcherId number 其他角色的 UUID。
function XChar7010:TryCastAllySuperQteTriggeredDodgeChargeFinal(skillActionId, launcherId) -- 队友 SuperQTE 动作触发奖励重击终结入口。
    if not ALLY_SUPER_QTE_TRIGGERED_DODGE_FINAL_ENABLED then -- 当前需求要求先停用这条跨角色跳终结分支，但保留入口、动作名单和后续恢复位置。
        return -- 禁用期间其他角色动作不会再请求 7010158。
    end -- 结束跨角色跳终结功能开关判断。

    if not ALLY_SUPER_QTE_TRIGGER_ACTIONS[skillActionId] then -- 当前动作不在临时维护的队友 SuperQTE 动作集合内时。
        return -- 仅当前运行表已确认带 Haru2SuperQte 事件的 7008/7009 动作允许触发本链。
    end -- 结束队友 SuperQTE 动作识别。

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid) -- 读取 A103 当前动作，判断是否已经进入可跳段的奖励重击链。
    if not hasCurrentAction or not DODGE_CHARGE_HOLD_ACTION_MAP[currentActionId] then -- 当前不在 7010152、7010153、7010154 中时。
        return -- 保持原始起手规则：未进入奖励重击链前，队友动作不能绕开 7010003 与长按 0.3 秒。
    end -- 结束可跳段来源动作判断。

    if self._dodgeChargePendingAction == DODGE_CHARGE_FINAL_RELEASE_ACTION and self._dodgeChargePendingSourceAction == currentActionId then -- 当前来源动作下已经在等待 7010158 时。
        return -- 不重复覆盖同一来源动作的终结请求。
    end -- 结束重复终结请求判断。

    XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, string.format("队友SuperQTE动作触发奖励重击跳段|来源角色=%s|来源动作=%s|当前动作=%s|目标=%s", tostring(launcherId), tostring(skillActionId), tostring(currentActionId), tostring(DODGE_CHARGE_FINAL_RELEASE_ACTION))) -- 记录本次跨角色跳段入口，便于核对触发时机。
    self:QueueDodgeChargeAction(DODGE_CHARGE_FINAL_RELEASE_ACTION, currentActionId) -- 直接复用现有自动蓄力链的待释放逻辑，请求当前阶段跳过前段并进入 7010158。
end -- 结束队友 SuperQTE 动作触发奖励重击终结。

---在 PT 评分变化后切换 FullChain 超必杀或还原普通必杀技能组。
---@param oldRank number PT 评分变化前的等级。
---@param newState number PT 评分变化后的等级。
function XChar7010:Haru2OnPTRankChangeAfter(oldRank, newState) -- PT 评分变化后处理入口。
    Base.Haru2OnPTRankChangeAfter(self, oldRank, newState) -- 保留 Haru2 基类的 PT 评分变化处理。

    if newState == FULL_CHAIN_PT_RANK then -- PT 评分达到满级时。
        self:SetSkillGroupIfChanged(EX_SKILL_OPERATION_KEY, FULL_CHAIN_SUPER_SKILL_GROUP, "Haru2OnPTRankChangeAfter:EnterFullChain") -- 将 ExSkill 键切换为超必杀技能组 701013。
    elseif oldRank == FULL_CHAIN_PT_RANK and newState ~= FULL_CHAIN_PT_RANK then -- 已离开满评分状态时。
        self:SetSkillGroupIfChanged(EX_SKILL_OPERATION_KEY, NORMAL_SUPER_SKILL_GROUP, "Haru2OnPTRankChangeAfter:LeaveFullChain") -- 将 ExSkill 键还原为普通必杀技能组 701010。
    end -- 结束 PT 满评分技能组切换。
end -- 结束 PT 评分变化后处理。

---在 PT 状态结束时还原普通必杀技能组，避免 FullChain 技能组残留。
---@param playerUUID number PT 状态变化对应的玩家 UUID。
---@param prevState number PT 变化前状态（EHaru2PTState）。
---@param nextState number PT 变化后状态（EHaru2PTState）。
function XChar7010:OnPowerTimeStateChanged(playerUUID, prevState, nextState) -- PT 状态变化处理入口。
    Base.OnPowerTimeStateChanged(self, playerUUID, prevState, nextState) -- 保留 Haru2 基类的 PT 状态变化处理。

    if prevState == EHaru2PTState.Prepare and nextState == EHaru2PTState.SuperCombo and not self._proxy:CheckBuffByKind(self._uuid, TRANSFORM_SKILL_GROUP_BUFF) then -- 仅在 PT 启动实际成功从准备态进入 SuperCombo，且尚未处于二阶段时切入二阶段。
        self._proxy:ApplyMagic(self._uuid, self._uuid, TRANSFORM_SKILL_GROUP_MAGIC, 1) -- 通过 Magic 添加 7010001；后续由既有阶段 Buff 事件同步技能组、球层和阶段资源。
    end -- 结束 PT 成功进入二阶段的状态转换判断。

    if nextState == EHaru2PTState.End then -- PT 全局流程结束时。
        self._proxy:RemoveBuff(self._uuid, 7009468) -- 回收 7010901 PT 启动帧添加的持续领域特效 Buff；7009467 为一次性屏幕效果，不在此处移除。
        self:SetSkillGroupIfChanged(EX_SKILL_OPERATION_KEY, NORMAL_SUPER_SKILL_GROUP, "OnPowerTimeStateChanged:PTEnd") -- 无条件还原 ExSkill 键的普通必杀技能组 701010。
    end -- 结束 PT 退出判断。
end -- 结束 PT 状态变化处理。

-- ============================================================================
-- 重击按键连段：根据松手、持续长按和当前动作选择后续动作。
-- ============================================================================

---根据当前重击动作和攻击键状态推进重击分支连段。
function XChar7010:UpdateHeavyAttackInputChain() -- 重击按键连段每帧更新入口。
    if self._proxy:IsNpcBackState(self._uuid) then -- 如果角色处于后台状态，则不允许读取输入推进前台连段。
        self:ResetHeavyAttackInputChain() -- 清除已经记录的按键阶段和待释放动作。
        self._heavyAttackTransitionSourceAction = nil -- 清除可能残留的主动衔接来源动作。
        return -- 立即结束本次连段更新。
    end -- 结束后台状态判断。

    if self._heavyAttackPendingAction then -- 如果持续长按已经确定目标动作但尚未成功释放。
        self:TryCastPendingHeavyAttackAction() -- 保留既有重试与阻塞原因日志。
        return -- 待释放动作处理期间不再重新判断输入分支。
    end -- 结束待释放动作判断。

    if self._heavyAttackChainState == HEAVY_CHAIN_STATE_IDLE then -- 如果当前尚未进入重击按键连段。
        if not self._proxy:CheckNpcCurrentAction(self._uuid, HEAVY_ATTACK_START_ACTION) then -- 唯一允许 Lua 接管的重击起始动作不是 7010112 时。
            return -- 7010111、7010115、7010116 不能作为本规则的直接起手；候选表必须仅放行 7010112。
        end -- 结束唯一重击起手动作判断。

        self:EnterHeavyAttackChainState(HEAVY_CHAIN_STATE_WAIT_FIRST_INPUT) -- 从 7010112 开始进入第一段蓄力判断。
        self:LogHeavyAttackState("识别重击起手:7010112") -- 输出唯一重击起手动作诊断。
    end -- 结束空闲状态处理。

    if self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_FIRST_INPUT then -- 如果正在等待 7010112 阶段的输入结果。
        self:UpdateHeavyAttackFirstInput() -- 判断立即松手或持续按住满 1.2 秒。
    elseif self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_SECOND_INPUT then -- 如果正在等待 7010111 阶段的输入结果。
        self:UpdateHeavyAttackSecondInput() -- 判断立即松手或持续按住满 1.2 秒。
    elseif self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_FINAL_RELEASE then -- 如果正在等待 7010115 阶段的输入结果。
        self:UpdateHeavyAttackFinalRelease() -- 判断立即松手或持续按住满 6.1 秒。
    end -- 结束当前重击连段状态分发。
end -- 结束重击按键连段每帧更新。

---忽略闪避键松手，按自身时间自动推进长按闪避奖励重击。
function XChar7010:UpdateDodgeChargeChain() -- 长按闪避自动蓄力链每帧更新入口。
    if self._proxy:IsNpcBackState(self._uuid) then -- 真正进入后台后不能再保持自动蓄力请求。
        self:ResetDodgeChargeChain() -- 清理待释放动作和共享回能余量，禁止回到前台后补放。
        self._dodgeChargeTransitionSourceAction = nil -- 后台不是脚本主动转场，不能保留退出豁免。
        return -- 后台角色不继续执行自动蓄力逻辑。
    end -- 结束后台状态判断。

    if self._dodgeChargePendingAction then -- 后续动作已经到时但尚未成功启动时。
        self:TryCastPendingDodgeChargeAction() -- 仅在来源动作仍有效时重试当前释放接口。
        return -- 待释放期间不重复计算本阶段时间。
    end -- 结束待释放动作判断。

    if self._dodgeChargeChainState == DODGE_CHARGE_STATE_IDLE then -- 自动蓄力链尚未由 7010152 成功启动时。
        if self:TryCastDodgeChargeStartAction() then -- 奖励重击起手成功提交后等待动作成功回调建链。
            return -- 本帧已经交给动作系统处理 7010152，不再继续检查后续段逻辑。
        end -- 结束奖励重击起手请求判断。
    end -- 结束空闲状态下的奖励重击起手尝试。

    if self._dodgeChargeChainState == DODGE_CHARGE_STATE_IDLE then -- 没有通过成功启动回调建立状态时。
        if self._proxy:CheckNpcCurrentAction(self._uuid, DODGE_CHARGE_START_ACTION) then -- 仅允许 7010152 成为本链起点。
            self:EnterDodgeChargeChainState(DODGE_CHARGE_STATE_WAIT_FIRST_TRANSITION) -- 补建第一段的自身时间基准。
        else -- 当前并非长按闪避起始动作时。
            return -- 不从 7010153、7010154 或 7010158 反向接管链路。
        end -- 结束唯一链路起点判断。
    end -- 结束空闲状态处理。

    if self._dodgeChargeChainState == DODGE_CHARGE_STATE_WAIT_FIRST_TRANSITION then -- 7010152 阶段。
        self:UpdateDodgeChargeTransition(DODGE_CHARGE_START_ACTION, DODGE_CHARGE_FIRST_HOLD_ACTION, DODGE_CHARGE_FIRST_HOLD_TIME) -- 满 1.2 秒自动转第二段。
    elseif self._dodgeChargeChainState == DODGE_CHARGE_STATE_WAIT_SECOND_TRANSITION then -- 7010153 阶段。
        self:UpdateDodgeChargeTransition(DODGE_CHARGE_FIRST_HOLD_ACTION, DODGE_CHARGE_SECOND_HOLD_ACTION, DODGE_CHARGE_SECOND_HOLD_TIME) -- 满 1.2 秒自动转第三段。
    elseif self._dodgeChargeChainState == DODGE_CHARGE_STATE_WAIT_FINAL_RELEASE then -- 7010154 阶段。
        self:UpdateDodgeChargeTransition(DODGE_CHARGE_SECOND_HOLD_ACTION, DODGE_CHARGE_FINAL_RELEASE_ACTION, DODGE_CHARGE_FINAL_HOLD_TIME) -- 满 1.6 秒自动释放终结动作。
    end -- 结束自动蓄力阶段分发。
end -- 结束长按闪避自动蓄力链更新。

---在指定长按闪避来源动作有效时，按自身缩放时间请求下一段动作。
---@param sourceActionId number 当前自动蓄力阶段的来源动作。
---@param targetActionId number 本阶段到时后需要自动释放的目标动作。
---@param duration number 本阶段所需的自身缩放秒数。
function XChar7010:UpdateDodgeChargeTransition(sourceActionId, targetActionId, duration) -- 单阶段自动蓄力推进入口。
    if not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then -- 当前动作已被闪避或其他行为替换时。
        self:ResetDodgeChargeChain() -- 不从无关动作补放后续段。
        return -- 当前阶段已经失效。
    end -- 结束来源动作有效性判断。

    local currentNpcTime = self._proxy:GetNpcTime(self._uuid) -- 使用角色自身缩放时间，顿帧时与动作保持一致。
    if self._dodgeChargeStageStartNpcTime == nil then -- 当前阶段尚未建立时间基准时。
        self._dodgeChargeStageStartNpcTime = currentNpcTime -- 只从该段实际播放时刻开始计时。
        return -- 首帧不能把角色已有时间计入本阶段。
    end -- 结束首次进入阶段判断。

    if currentNpcTime < self._dodgeChargeStageStartNpcTime then -- 自身时间异常回退时。
        self._dodgeChargeStageStartNpcTime = currentNpcTime -- 重建基准，避免倒灌触发后续动作。
        return -- 本帧不请求动作。
    end -- 结束自身时间回退判断。

    if currentNpcTime - self._dodgeChargeStageStartNpcTime >= duration then -- 本阶段达到自动转场阈值时。
        self:QueueDodgeChargeAction(targetActionId, sourceActionId) -- 按现有打断裁决请求后续动作。
    end -- 结束阶段时长判断。
end -- 结束单阶段自动蓄力推进。

---记录长按闪避当前阶段并以实际启动时刻作为下一段计时基准。
---@param state number 需要进入的长按闪避自动蓄力阶段。
function XChar7010:EnterDodgeChargeChainState(state) -- 长按闪避自动蓄力阶段切换入口。
    self._dodgeChargeChainState = state -- 保存新的自动蓄力阶段。
    self._dodgeChargeStageStartNpcTime = self._proxy:GetNpcTime(self._uuid) -- 仅以动作实际启动后的自身时间开始本段计时。
end -- 结束长按闪避自动蓄力阶段切换。

---缓存自动蓄力的后续动作并在当前帧立即尝试释放。
---@param actionId number 到时后需要自动释放的目标动作。
---@param sourceActionId number 当前仍在播放的来源动作。
function XChar7010:QueueDodgeChargeAction(actionId, sourceActionId) -- 长按闪避自动蓄力动作入队入口。
    self._dodgeChargePendingAction = actionId -- 动作系统暂时拒绝时仅保留本阶段的重试请求。
    self._dodgeChargePendingSourceAction = sourceActionId -- 固定来源动作，禁止之后从无关动作补放。
    self._dodgeChargeLastCastBlockReason = nil -- 新目标动作允许记录一次新的阻塞原因。
    self:TryCastPendingDodgeChargeAction() -- 在达到阈值的同一帧先尝试一次。
end -- 结束长按闪避自动蓄力动作入队。

---优先向当前锁定或搜索到的目标释放指定技能动作，无目标时回退普通释放。
---@param actionId number 需要释放的目标动作 ID。
---@return boolean 是否已成功提交动作。
function XChar7010:TryCastActionToSearchTarget(actionId) -- 定向动作释放入口。
    self:TrySetSkillTarget() -- 优先复用当前锁定目标；没有锁定目标时尝试搜索并设置敌方软锁。
    local targetId = self._proxy:GetLockTarget() -- 对目标释放接口要求的是搜索或锁定目标 ID，而不是 NpcUUID。
    if targetId and targetId ~= 0 then -- 当前已有有效锁定或搜索目标时。
        return self._proxy:CastSkillActionToSearchTargetNotCheck(self._uuid, actionId, targetId, nil, nil) -- 直接按目标释放，不额外引入新的条件检查。
    end -- 结束目标有效性判断。

    return self._proxy:CastAction(self._uuid, actionId) -- 无有效目标时保持现有普通释放回退。
end -- 结束定向动作释放。

---尝试释放已经到时的长按闪避后续动作。
---@return boolean 当前调用中是否成功释放动作。
function XChar7010:TryCastPendingDodgeChargeAction() -- 长按闪避待释放动作处理入口。
    local actionId = self._dodgeChargePendingAction -- 读取当前等待释放的后续动作。
    local sourceActionId = self._dodgeChargePendingSourceAction -- 读取本次请求锁定的来源动作。
    if not actionId or not sourceActionId or not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then -- 来源离开后禁止补放。
        self:ResetDodgeChargeChain() -- 清除过期请求和共享回能余量。
        return false -- 本帧没有有效的自动衔接。
    end -- 结束待释放动作与来源动作有效性判断。

    self._dodgeChargeTransitionSourceAction = sourceActionId -- 标记随后发生的来源动作退出为脚本主动转场。
    local success
    if actionId == DODGE_CHARGE_FINAL_RELEASE_ACTION then -- 仅 7010158 需要按当前搜索或锁定目标定向释放。
        success = self:TryCastActionToSearchTarget(actionId) -- 先尝试补目标并按目标释放；无目标时回退普通释放。
    else -- 其余长按闪避中间段仍保持普通动作接口。
        success = self._proxy:CastAction(self._uuid, actionId) -- 保留现有条件、优先级与打断裁决。
    end -- 结束长按闪避动作释放接口选择。
    if not success then -- 动作系统本帧拒绝自动衔接时。
        self._dodgeChargeTransitionSourceAction = nil -- 未启动就不能豁免后续来源动作退出。
        if self._dodgeChargeLastCastBlockReason == nil then -- 每个目标动作只记录一次首个阻塞原因。
            self._dodgeChargeLastCastBlockReason = "动作衔接被上层裁决拒绝" -- 标记已经输出过本阶段阻塞日志。
            XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, string.format("长按闪避动作释放受阻|来源=%s|目标=%s", tostring(sourceActionId), tostring(actionId))) -- 输出最小诊断，便于实机确认打断裁决。
        end -- 结束阻塞日志去重判断。
        return false -- 保留请求，等待来源动作仍有效期间的下一帧重试。
    end -- 结束动作释放失败判断。

    self._dodgeChargePendingAction = nil -- 动作成功启动后清除待释放记录。
    self._dodgeChargePendingSourceAction = nil -- 动作成功启动后清除来源记录。
    self._dodgeChargeLastCastBlockReason = nil -- 新阶段可重新输出自己的阻塞诊断。
    if actionId == DODGE_CHARGE_FIRST_HOLD_ACTION then -- 成功请求第二段后立即切换到第二段状态，避免旧动作退出与新动作事件顺序造成误清理。
        self:EnterDodgeChargeChainState(DODGE_CHARGE_STATE_WAIT_SECOND_TRANSITION) -- 下一段仍以自身时间独立累计 1.2 秒。
    elseif actionId == DODGE_CHARGE_SECOND_HOLD_ACTION then -- 成功请求第三段后立即切换到第三段状态。
        self:EnterDodgeChargeChainState(DODGE_CHARGE_STATE_WAIT_FINAL_RELEASE) -- 下一段仍以自身时间独立累计 2.7 秒。
    else -- 成功请求终结动作后不再保留蓄力或回能状态。
        self:ResetDodgeChargeChain() -- 7010158 已提交，禁止后续重复请求。
    end -- 结束成功自动衔接后的阶段更新。
    return true -- 后续阶段由动作成功启动回调建立。
end -- 结束长按闪避待释放动作处理。

---在满足 7010003 与闪避物理长按阈值时，持续按普通动作裁决尝试起手 7010152。
---@return boolean 当前调用中是否成功提交 7010152。
function XChar7010:TryCastDodgeChargeStartAction() -- 长按闪避奖励重击起手请求入口。
    if self._proxy:CheckNpcCurrentAction(self._uuid, DODGE_CHARGE_START_ACTION) then -- 起手动作已经实际启动时。
        self._dodgeChargeStartCastBlockReason = nil -- 清理旧的起手阻塞日志去重标记。
        return false -- 实际建链交给现有动作成功启动回调处理。
    end -- 结束已在起手动作中的判断。

    if not self._proxy:CheckBuffByKind(self._uuid, NORMAL_DODGE_SWITCH_BUFF) then -- 奖励重击授权 Buff 已不存在时。
        self._dodgeChargeStartCastBlockReason = nil -- 失去授权后允许下一次重新输出起手阻塞日志。
        return false -- 不再尝试请求 7010152。
    end -- 结束奖励重击授权判断。

    local isHoldingDodge, holdTime = self._proxy:IsKeyHold(DODGE_INPUT_KEY) -- 读取当前闪避键是否仍在持续按住以及物理长按时长。
    if not isHoldingDodge then -- 玩家已松开闪避时。
        self._dodgeChargeStartCastBlockReason = nil -- 下一次新按住时允许重新记录阻塞日志。
        return false -- 奖励重击起手必须基于当前这次持续按住的物理输入。
    end -- 结束闪避键持续按住判断。

    if (holdTime or 0) < DODGE_CHARGE_START_HOLD_THRESHOLD then -- 当前物理长按还未达到设计要求的 0.3 秒时。
        self._dodgeChargeStartCastBlockReason = nil -- 阈值未达不视为阻塞，达到阈值后再允许输出一次日志。
        return false -- 保持与原设计一致的长按门槛。
    end -- 结束奖励重击起手长按阈值判断。

    local success = self._proxy:CastAction(self._uuid, DODGE_CHARGE_START_ACTION) -- 使用普通动作接口持续尝试起手 7010152。
    if success then -- 当前动作一旦允许或自然结束后起手成功时。
        self._dodgeChargeStartCastBlockReason = nil -- 清理起手阻塞日志去重标记。
        return true -- 后续自动蓄力链由既有动作成功回调继续维护。
    end -- 结束奖励重击起手成功判断。

    if self._dodgeChargeStartCastBlockReason == nil then -- 每次连续按住且达到阈值的请求只记录一次首个阻塞原因。
        self._dodgeChargeStartCastBlockReason = "奖励重击起手被上层裁决拒绝" -- 标记本次持续按住期间已经输出过日志。
        XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, "长按闪避起手受阻|目标=7010152") -- 输出最小诊断，便于实机确认是动作裁决而不是输入丢失。
    end -- 结束奖励重击起手阻塞日志去重判断。
    return false -- 保留当前持续按住，等待后续帧继续尝试。
end -- 结束长按闪避奖励重击起手请求。

---重置长按闪避自动蓄力状态，不影响普通重击或 Super QTE 状态。
function XChar7010:ResetDodgeChargeChain() -- 长按闪避自动蓄力重置入口。
    self._dodgeChargeChainState = DODGE_CHARGE_STATE_IDLE -- 清除当前阶段。
    self._dodgeChargeStageStartNpcTime = nil -- 清除自身时间基准。
    self._dodgeChargePendingAction = nil -- 清除尚未成功释放的自动衔接动作。
    self._dodgeChargePendingSourceAction = nil -- 清除待释放动作来源。
    self._dodgeChargeLastCastBlockReason = nil -- 清除本链阻塞日志标记。
    self._dodgeChargeStartCastBlockReason = nil -- 清除奖励重击起手阻塞日志标记。
    self:ResetChargeEnergyRecoveryTimer() -- 自动链终结、中断、后台或死亡时不保留回能余量。
end -- 结束长按闪避自动蓄力重置。

---处理 7010112 阶段的松手和持续长按分支。
function XChar7010:UpdateHeavyAttackFirstInput() -- 第一段输入判断入口。
    if self:TryCastHeavyAttackReleaseWhenInputReleased(HEAVY_ATTACK_START_ACTION) then -- 先在 Update 松手当帧处理 7010112 松手。
        return -- 松手请求无论成功或失败都已经清理，不再进入持续长按分支。
    end -- 结束 7010112 松手判断。

    if not self._proxy:CheckNpcCurrentAction(self._uuid, HEAVY_ATTACK_START_ACTION) then -- 如果当前动作已不再是 7010112，则输入窗口已经失效。
        self:ResetHeavyAttackInputChain() -- 清除本次未完成的重击输入连段。
        return -- 立即结束第一段输入判断。
    end -- 结束 7010112 当前动作判断。

    local isHolding = self._proxy:IsKeyHold(HEAVY_ATTACK_INPUT_KEY) -- 读取攻击键是否持续按住。
    if not isHolding then -- 来源动作失效后的松手状态不触发收尾。
        return -- 攻击键已松开但来源动作失效时不得缓存、重试或补放收尾动作。
    end -- 结束第一段松手状态判断。

    local isSuccess, elapsedTime = self:TryGetHeavyAttackCurrentActionElapsedTime(HEAVY_ATTACK_START_ACTION) -- 使用当前动作实际播放时间，保证顿帧时与表现保持一致。
    if not isSuccess then -- 当前帧未能取到动作实际播放时间时。
        return -- 不推进持续长按分支，等待下一帧继续检测。
    end -- 结束动作实际播放时间读取判断。

    if elapsedTime >= HEAVY_ATTACK_FIRST_HOLD_TIME then -- 当前 7010112 实际播放已达到 1.2 秒时。
        self:QueueHeavyAttackAction(HEAVY_ATTACK_FIRST_HOLD_ACTION, HEAVY_ATTACK_START_ACTION) -- 请求进入 7010111，底层拒绝时保留重试和日志。
    end -- 结束第一段长按阈值判断。
end -- 结束第一段输入处理。

---处理 7010111 阶段的松手和持续长按分支。
function XChar7010:UpdateHeavyAttackSecondInput() -- 第二段输入判断入口。
    if self:TryCastHeavyAttackReleaseWhenInputReleased(HEAVY_ATTACK_FIRST_HOLD_ACTION) then -- 先在 Update 松手当帧处理 7010111 松手。
        return -- 松手请求无论成功或失败都已经清理，不再进入持续长按分支。
    end -- 结束 7010111 松手判断。

    if not self._proxy:CheckNpcCurrentAction(self._uuid, HEAVY_ATTACK_FIRST_HOLD_ACTION) then -- 如果当前动作已不再是 7010111，则输入窗口已经失效。
        self:ResetHeavyAttackInputChain() -- 清除本次未完成的重击输入连段。
        return -- 立即结束第二段输入判断。
    end -- 结束 7010111 当前动作判断。

    local isHolding = self._proxy:IsKeyHold(HEAVY_ATTACK_INPUT_KEY) -- 读取攻击键是否仍持续按住。
    if not isHolding then -- 来源动作失效后的松手状态不触发收尾。
        return -- 攻击键已松开但来源动作失效时不得缓存、重试或补放收尾动作。
    end -- 结束第二段松手状态判断。

    local isSuccess, elapsedTime = self:TryGetHeavyAttackCurrentActionElapsedTime(HEAVY_ATTACK_FIRST_HOLD_ACTION) -- 使用当前动作实际播放时间，保证顿帧时与表现保持一致。
    if not isSuccess then -- 当前帧未能取到动作实际播放时间时。
        return -- 不推进持续长按分支，等待下一帧继续检测。
    end -- 结束动作实际播放时间读取判断。

    if elapsedTime >= HEAVY_ATTACK_SECOND_HOLD_TIME then -- 当前 7010111 实际播放已达到 1.2 秒时。
        self:QueueHeavyAttackAction(HEAVY_ATTACK_SECOND_HOLD_ACTION, HEAVY_ATTACK_FIRST_HOLD_ACTION) -- 请求进入 7010115，底层拒绝时保留重试和日志。
    end -- 结束第二段长按阈值判断。
end -- 结束第二段输入处理。

---处理 7010115 阶段的松手和最长持续按住收尾。
function XChar7010:UpdateHeavyAttackFinalRelease() -- 最终松手判断入口。
    if self:TryCastHeavyAttackReleaseWhenInputReleased(HEAVY_ATTACK_SECOND_HOLD_ACTION) then -- 先在 Update 松手当帧处理 7010115 松手。
        return -- 松手请求无论成功或失败都已经清理，不再进入持续长按分支。
    end -- 结束 7010115 松手判断。

    if not self._proxy:CheckNpcCurrentAction(self._uuid, HEAVY_ATTACK_SECOND_HOLD_ACTION) then -- 如果当前动作已不再是 7010115，则最终输入窗口已经失效。
        self:ResetHeavyAttackInputChain() -- 清除本次未完成的重击输入连段。
        return -- 立即结束最终松手判断。
    end -- 结束 7010115 当前动作判断。

    local isHolding = self._proxy:IsKeyHold(HEAVY_ATTACK_INPUT_KEY) -- 读取攻击键当前是否仍持续按住。
    if not isHolding then -- 来源动作失效后的松手状态不触发收尾。
        return -- 攻击键已松开但来源动作失效时不得缓存、重试或补放收尾动作。
    end -- 结束最终松手判断。

    local isSuccess, elapsedTime = self:TryGetHeavyAttackCurrentActionElapsedTime(HEAVY_ATTACK_SECOND_HOLD_ACTION) -- 使用当前动作实际播放时间，保证顿帧时与表现保持一致。
    if not isSuccess then -- 当前帧未能取到动作实际播放时间时。
        return -- 不推进持续长按分支，等待下一帧继续检测。
    end -- 结束动作实际播放时间读取判断。

    if elapsedTime >= HEAVY_ATTACK_FINAL_HOLD_TIME then -- 当前 7010115 实际播放已达到 6.1 秒时。
        self:QueueHeavyAttackAction(HEAVY_ATTACK_FINAL_RELEASE_ACTION, HEAVY_ATTACK_SECOND_HOLD_ACTION) -- 必然请求 7010116；动作系统拒绝时保留现有重试和阻塞日志。
    end -- 结束最终长按阈值判断。
end -- 结束最终松手处理。

---在 Update 检测到攻击键已松开时，当帧尝试一次重击收尾。
---@param sourceActionId number 当前输入阶段对应的蓄力动作 ID。
---@return boolean 是否已消费本次攻击键松手。
function XChar7010:TryCastHeavyAttackReleaseWhenInputReleased(sourceActionId) -- Update 松手即时收尾入口。
    local isHolding = self._proxy:IsKeyHold(HEAVY_ATTACK_INPUT_KEY) -- 读取持续状态，避免单帧 KeyUp 在 Update 前被消费。
    if isHolding then -- 攻击键仍持续按住时。
        return false -- 不消费输入，继续执行当前阶段的持续长按判断。
    end -- 结束攻击键持续按住判断。

    if not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then -- 来源动作已经退出时。
        return false -- 不在动作退出后补放收尾，交给当前阶段的失效清理。
    end -- 结束来源蓄力动作有效性判断。

    local releaseActionId = self:GetHeavyAttackReleaseAction() -- 在攻击键已松开且来源动作仍有效的同帧锁定 HeavyEnergy 档位。
    self:TryCastHeavyAttackReleaseImmediately(releaseActionId, sourceActionId) -- 仅尝试一次当前释放接口，失败后由即时入口清理且不重试。
    return true -- 已消费本次松手，禁止落入持续长按或后续补放。
end -- 结束 Update 松手即时收尾。

---松手收尾只在来源动作有效且攻击键已松开时当帧尝试，不保留待释放状态。

---读取指定普通重击蓄力动作的实际播放时间。
---@param expectedActionId number 需要校验的当前蓄力动作 ID。
---@return boolean 是否成功读取当前动作的实际播放时间。
---@return number 当前蓄力动作的实际播放时间。
function XChar7010:TryGetHeavyAttackCurrentActionElapsedTime(expectedActionId) -- 普通重击动作实际播放时间查询入口。
    if not self._proxy:CheckNpcCurrentAction(self._uuid, expectedActionId) then -- 当前动作已离开指定蓄力动作时。
        return false, 0 -- 只允许在来源动作仍有效时读取本段的实际播放时间。
    end -- 结束当前蓄力动作校验。

    local isSuccess, elapsedTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid) -- 读取当前动作真实已播放时长。
    if not isSuccess or elapsedTime == nil then -- 底层本帧未返回有效动作时长时。
        return false, 0 -- 不推进长按分支，等待下一帧继续检测。
    end -- 结束动作实际播放时间读取判断。

    return true, elapsedTime -- 返回当前蓄力动作真实已播放时长。
end -- 结束普通重击动作实际播放时间查询。

---进入指定的重击输入阶段。
---@param state number 需要进入的重击按键连段状态。
function XChar7010:EnterHeavyAttackChainState(state) -- 重击按键阶段切换入口。
    self._heavyAttackChainState = state -- 保存新的重击按键连段状态。
end -- 结束重击按键阶段切换。

---缓存持续长按转场目标并在当前帧立即尝试释放。
---@param actionId number 当前持续长按分支确定的目标动作 ID。
function XChar7010:QueueHeavyAttackAction(actionId, sourceActionId) -- 持续长按转场目标入队入口。
    self._heavyAttackPendingAction = actionId -- 保存持续长按转场结果，动作系统拒绝时仅在来源动作仍播放期间重试。
    self._heavyAttackPendingSourceAction = sourceActionId or self:GetHeavyAttackTransitionSourceAction() -- 优先保存调用点锁定的来源动作，保证持续长按转场重试始终对应原蓄力动作。
    self._heavyAttackLastCastBlockReason = nil -- 新的待释放动作需要重新输出一次首个阻塞原因。
    self:LogHeavyAttackState(string.format("请求释放动作:%s", tostring(actionId))) -- 输出本次输入分支确定的目标动作和当前重击状态。
    self:TryCastPendingHeavyAttackAction() -- 在记录分支结果的同一帧立即尝试释放目标动作。
end -- 结束持续长按转场目标入队。

---在攻击键松手事件当帧仅尝试一次收尾。
---@param actionId number 松手时按当前 HeavyEnergy 锁定的收尾动作 ID。
---@param sourceActionId number 松手事件当刻对应的蓄力动作 ID。
---@param sourceAlreadyExited boolean 来源动作已在当前退出回调中结束时为 true。
---@return boolean 目标动作是否在松手事件当帧成功释放。
function XChar7010:TryCastHeavyAttackReleaseImmediately(actionId, sourceActionId, sourceAlreadyExited) -- 松手即时收尾入口。
    self._heavyAttackPendingAction = nil -- 清除先前持续长按转场的待释放请求，禁止松手后跨帧再尝试。
    self._heavyAttackPendingSourceAction = nil -- 清除旧请求来源，禁止来源动作自然退出时延迟复用。
    self._heavyAttackLastCastBlockReason = nil -- 本次即时尝试需要记录自己的首个阻塞原因。
    if sourceAlreadyExited then -- 来源动作已进入退出回调时。
        self._heavyAttackTransitionSourceAction = nil -- 不能把已经发生的退出误标为主动衔接。
    else -- 来源动作仍在播放时。
        self._heavyAttackTransitionSourceAction = sourceActionId -- 用于识别本次成功衔接导致的来源动作退出。
    end -- 结束来源动作是否已退出判断。
    local castSuccess
    if actionId == HEAVY_ATTACK_FINAL_RELEASE_ACTION then -- 仅 7010116 需要按当前搜索或锁定目标定向释放。
        castSuccess = self:TryCastActionToSearchTarget(actionId) -- 先尝试补目标并按目标释放；无目标时回退普通释放。
    else -- 其他松手收尾动作仍保持普通动作接口。
        castSuccess = self._proxy:CastAction(self._uuid, actionId) -- 由动作系统按当前上层优先级和其他裁决决定本帧是否允许交接。
    end -- 结束松手收尾动作释放接口选择。
    self:LogHeavyAttackState(string.format("松手释放|来源=%s|目标=%s|返回=%s", tostring(sourceActionId), tostring(actionId), tostring(castSuccess))) -- 输出当前释放接口的本帧返回值及当前动作快照。
    if not castSuccess then -- 动作系统在本帧拒绝交接时。
        self._heavyAttackTransitionSourceAction = nil -- 动作未启动时不能将后续退出误判为主动衔接。
        self:LogHeavyAttackCastBlock(actionId, "松手事件当帧动作衔接被上层裁决拒绝") -- 记录真实拒绝，不等待窗口或自然退出。
        self:ResetHeavyAttackInputChain() -- 松手事件结束后立即清理，禁止逐帧重试或退出补放。
        return false -- 动作系统拒绝时不保留任何待释放状态。
    end -- 结束松手当帧动作释放结果判断。

    self:LogHeavyAttackState(string.format("松手事件当帧动作释放成功:%s", tostring(actionId))) -- 记录即时释放已经成功提交。
    self:ResetHeavyAttackInputChain() -- 松手收尾已提交，清理输入链但保留主动衔接来源给退出事件识别。
    return true -- 返回本次松手事件当帧已经成功释放。
end -- 结束松手即时收尾。
---尝试释放已经确定的持续长按转场动作。
---@return boolean 目标动作是否在本次调用中成功释放。
function XChar7010:TryCastPendingHeavyAttackAction() -- 待释放重击动作处理入口。
    local actionId = self._heavyAttackPendingAction -- 读取当前已经确定但尚未成功释放的动作 ID。
    if not actionId then -- 如果当前没有待释放动作。
        return false -- 返回本次没有释放动作。
    end -- 结束待释放动作存在性判断。

    local sourceActionId = self._heavyAttackPendingSourceAction or self:GetHeavyAttackTransitionSourceAction() -- 优先使用入队时记录的来源动作，保证待释放动作不会随状态变化失去来源。
    if not sourceActionId or not self._proxy:CheckNpcCurrentAction(self._uuid, sourceActionId) then -- 如果来源动作已经结束或连段阶段无效。
        self:ResetHeavyAttackInputChain() -- 取消过期的待释放动作，防止之后从无关动作中补放。
        return false -- 返回本次没有释放动作。
    end -- 结束主动衔接来源动作有效性判断。


    self._heavyAttackTransitionSourceAction = sourceActionId -- 在调用动作接口前记录本次主动衔接的来源动作。
    local success
    if actionId == HEAVY_ATTACK_FINAL_RELEASE_ACTION then -- 仅 7010116 需要按当前搜索或锁定目标定向释放。
        success = self:TryCastActionToSearchTarget(actionId) -- 先尝试补目标并按目标释放；无目标时回退普通释放。
    else -- 其余重击转场动作仍保持普通动作接口。
        success = self._proxy:CastAction(self._uuid, actionId) -- 尝试释放当前输入分支确定的目标动作。
    end -- 结束重击转场动作释放接口选择。
    if not success then -- 如果底层动作条件检查未通过或释放失败。
        self._heavyAttackTransitionSourceAction = nil -- 释放失败时取消主动衔接退出标记。
        self:LogHeavyAttackCastBlock(actionId, "动作衔接被上层裁决拒绝") -- 仅首次输出当前持续长按转场被动作系统拒绝的快照。
        return false -- 保留待释放动作并等待下一帧重试。
    end -- 结束动作释放结果判断。

    self._heavyAttackPendingAction = nil -- 动作释放成功后清除待释放记录。
    self._heavyAttackPendingSourceAction = nil -- 动作释放成功后清除对应的来源动作记录。
    self._heavyAttackLastCastBlockReason = nil -- 动作已成功释放后清除上一条阻塞日志标记。
    self:LogHeavyAttackState(string.format("动作释放成功:%s", tostring(actionId))) -- 输出动作释放成功后的当前动作和 Super QTE 状态。
    if actionId == HEAVY_ATTACK_FIRST_HOLD_ACTION then -- 如果成功进入长按分支动作 7010111。
        self:EnterHeavyAttackChainState(HEAVY_CHAIN_STATE_WAIT_SECOND_INPUT) -- 开始判断 7010111 阶段的松手或额外长按。
    elseif actionId == HEAVY_ATTACK_SECOND_HOLD_ACTION and sourceActionId == HEAVY_ATTACK_FIRST_HOLD_ACTION then -- 如果从 7010111 成功进入第二段长按动作 7010115。
        self:EnterHeavyAttackChainState(HEAVY_CHAIN_STATE_WAIT_FINAL_RELEASE) -- 开始等待 7010115 阶段的松手收尾。
    else -- 如果成功释放的是 7010115 持续按住满 6.1 秒后的最终收尾动作。
        self:ResetHeavyAttackInputChain() -- 输入分支已经完成，清除按键连段状态但保留 Super QTE 推进标记。
    end -- 结束动作成功后的连段状态更新。

    return true -- 返回目标动作已经成功释放。
end -- 结束待释放重击动作处理。


---按松手当刻当前 HeavyEnergy 取得唯一收尾动作，并在调用后不再重算。
---@return number 当前 HeavyEnergy 对应的 7010113、7010114、7010126 或 7010116。
function XChar7010:GetHeavyAttackReleaseAction() -- 重击松手收尾动作查询入口。
    local currentEnergy = self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR) or 0 -- 仅在松手或松手覆盖当刻读取 HeavyEnergy。
    if currentEnergy < HEAVY_ATTACK_RELEASE_ENERGY_FIRST_THRESHOLD then -- 当前 HeavyEnergy 小于 100 时。
        return HEAVY_ATTACK_FIRST_RELEASE_ACTION -- 请求 7010113。
    end -- 结束第一档能量判断。

    if currentEnergy < HEAVY_ATTACK_RELEASE_ENERGY_SECOND_THRESHOLD then -- 当前 HeavyEnergy 为 100 至不足 200 时。
        return HEAVY_ATTACK_SECOND_RELEASE_ACTION -- 请求 7010114。
    end -- 结束第二档能量判断。

    if currentEnergy < HEAVY_ATTACK_RELEASE_ENERGY_FINAL_THRESHOLD then -- 当前 HeavyEnergy 为 200 至不足 300 时。
        return HEAVY_ATTACK_THIRD_RELEASE_ACTION -- 请求 7010126。
    end -- 结束第三档能量判断。

    return HEAVY_ATTACK_FINAL_RELEASE_ACTION -- 当前 HeavyEnergy 大于等于 300 时请求 7010116。
end -- 结束重击松手收尾动作查询。

---重击起手能量仅用于运行日志；当前收尾动作由松手当刻 HeavyEnergy 决定。

---根据当前重击按键阶段取得主动衔接的来源动作。
---@return number|nil 当前预计退出的来源动作 ID。
function XChar7010:GetHeavyAttackTransitionSourceAction() -- 主动衔接来源动作查询入口。
    if self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_FIRST_INPUT then -- 如果当前正在处理 7010112 阶段的输入。
        return HEAVY_ATTACK_START_ACTION -- 本次主动衔接的来源动作是 7010112。
    elseif self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_SECOND_INPUT then -- 如果当前正在处理 7010111 阶段的输入。
        return HEAVY_ATTACK_FIRST_HOLD_ACTION -- 本次主动衔接的来源动作是 7010111。
    elseif self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_FINAL_RELEASE then -- 如果当前正在处理 7010115 阶段的输入。
        return HEAVY_ATTACK_SECOND_HOLD_ACTION -- 本次主动衔接的来源动作是 7010115。
    end -- 结束当前重击按键阶段判断。

    return nil -- 不处于重击输入阶段时没有主动衔接来源动作。
end -- 结束主动衔接来源动作查询。

---重置重击按键连段状态，不修改已经进入的 Super QTE 状态。
function XChar7010:ResetHeavyAttackInputChain() -- 重击按键连段重置入口。
    self._heavyAttackChainState = HEAVY_CHAIN_STATE_IDLE -- 将按键连段恢复为空闲状态。
    self._heavyAttackPendingAction = nil -- 清除尚未释放的输入分支动作。
    self._heavyAttackPendingSourceAction = nil -- 清除尚未释放动作对应的来源动作。
    self._heavyAttackLastCastBlockReason = nil -- 清除本次连段的动作释放阻塞日志标记。
    self._heavyAttackStartEnergy = nil -- 清除本次已结束或中断连段的起手能量，避免影响下一次重击。
    self:ResetChargeEnergyRecoveryTimer() -- 松手、中断、离开蓄力链、后台、死亡或重置时清空共用回能累计。
end -- 结束重击按键连段重置。

-- ============================================================================
-- 世界事件：处理技能动作关键帧和动作退出通知。
-- ============================================================================

---处理技能动作关键帧事件，包括重击组合的 Super QTE、空中状态和镜头 Magic。
---Super QTE 仅由真正重击动作的帧事件推进；7010113、7010114、7010126 的同名事件由角色 Lua 忽略。
---空中状态与镜头 Magic 相关技能：7010201、7010506。
---@param launcher number 发送关键帧事件的角色 UUID。
---@param eventName string 关键帧配置的 Lua 事件名称。
---@param skillActionId number 触发事件的技能动作 ID。
---@param keyFrameId number 触发事件的关键帧 ID。
---@param skillId number 触发事件的技能 ID。
function XChar7010:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId) -- 技能动作关键帧事件入口。
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId) -- 先交给基类处理 Haru2 公共关键帧逻辑。

    if launcher ~= self._uuid then -- 如果事件发送者不是 7010 自身，则不处理角色专属逻辑。
        return -- 立即结束本次事件处理。
    end -- 结束事件发送者判断。

    if eventName == FULL_CHAIN_END_EVENT then -- 如果 FullChain 帧事件请求释放终结技。
        self._proxy:AbortAction(self._uuid, true) -- 按 FullChain 流程立即中断当前动作，为终结技让出动作状态。
        self:TrySetSkillTarget() -- 优先复用当前锁定目标；没有锁定目标时搜索并设置敌方软锁定。
        self._proxy:CastAction(self._uuid, FULL_CHAIN_END_ACTION) -- 通过普通动作接口请求神威终结技 7010302。
        return -- 终结技请求完成后不再继续分发其他帧事件逻辑。
    end -- 结束 FullChain 终结技帧事件处理。

    if eventName == SUPER_QTE_EVENT_PREPARE or eventName == SUPER_QTE_EVENT_ACTIVATE or eventName == SUPER_QTE_EVENT_COUNT_DOWN then -- 如果当前关键帧属于 Super QTE 三段事件。
        self:LogSuperQte(string.format("帧事件=%s|动作=%s|关键帧=%s|技能=%s", tostring(eventName), tostring(skillActionId), tostring(keyFrameId), tostring(skillId))) -- 输出运行时实际传入的事件参数，确认动作和关键帧配置是否按预期派发。
    end -- 结束 Super QTE 原始事件日志判断。

    self:HandleHaru2SuperQteEvent(launcher, eventName, skillActionId) -- 按本角色发送的 Super QTE 事件名直接推进状态机。

    if eventName == "ChangeAirStatus" then -- 如果事件要求进入空中状态。
        XLog.Debug("[7010][Air]", string.format("收到信号=ChangeAirStatus|动作=%s|关键帧=%s", tostring(skillActionId), tostring(keyFrameId))) -- 输出实际收到的空中状态关键帧，便于确认事件是否按配置派发。
        self:EnterAirStatus(skillActionId) -- 进入空中状态并记录发送该事件的来源动作。
        return -- 空中状态处理完成后不再匹配其他事件。
    end -- 结束进入空中状态事件判断。

    if eventName == "EndAirStatus" then -- 如果事件要求结束空中状态。
        self:EndAirStatus() -- 按关键帧事件恢复默认重力并清除来源动作。
        return -- 空中状态结束处理完成后不再匹配其他事件。
    end -- 结束退出空中状态事件判断。

    if eventName == RESET_CAMERA_EVENT then -- 如果关键帧要求镜头回到默认战斗相机。
        self._proxy:ResetCamera(true, 0, true) -- 重置俯仰和朝向，并覆盖玩家正在进行的镜头拖拽。
        return -- 镜头复位完成后不再继续匹配其他帧事件。
    end -- 结束镜头复位事件处理。

    if eventName == DECIDE_MISSILE_BY_HEIGHT_EVENT then -- 如果关键帧要求按战斗目标高度决定后续表格子弹类型。
        self:DecideMissileByHeight() -- 清空旧判定并添加供 0.45/0.75 秒子弹条件读取的唯一 Buff。
        return -- 子弹类型判定完成后不再匹配镜头事件。
    end -- 结束按高度决定子弹事件判断。

    if eventName == DETERMINE_CAMERA_QUADRANT_EVENT then -- 如果当前关键帧要求按镜头方位写入象限判定 Buff。
        self:DecideCameraQuadrantBuff() -- 清空旧象限判定并写入当前镜头所属象限的唯一 Buff。
        return -- 镜头象限判定完成后不再继续匹配其他事件。
    end -- 结束镜头象限事件判断。
end -- 结束技能动作关键帧事件处理。

---按 7010 与战斗目标的高度差写入后续表格子弹读取的 Buff 判定。
function XChar7010:DecideMissileByHeight() -- 子弹高度判定入口。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, MISSILE_HORIZONTAL_BUFF_KIND, 0) -- 先清除上一次遗留的横飞子弹判定。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, MISSILE_DIAGONAL_BUFF_KIND, 0) -- 再清除上一次遗留的斜飞子弹判定。

    local _, lockTargetNpcUUID = self._proxy:GetLockTarget() -- 取得当前锁定目标，第二返回值才是可用于位置查询的 NpcUUID。
    local targetId = lockTargetNpcUUID -- 优先以玩家当前锁定的目标作为子弹高度差判定对象。
    if not targetId or targetId == 0 or not self._proxy:CheckNpc(targetId) then -- 锁定目标不存在或已失效时尝试读取动作分配的战斗目标。
        targetId = self._proxy:GetFightTargetId(self._uuid) -- 兼容非锁定施放但动作已经分配有效战斗目标的情况。
    end -- 结束锁定目标优先级判断。

    if not targetId or targetId == 0 or not self._proxy:CheckNpc(targetId) then -- 没有有效战斗目标时无法比较高度差。
        self._proxy:ApplyMagic(self._uuid, self._uuid, MISSILE_HORIZONTAL_BUFF_KIND, 1) -- 通过 Magic 添加横飞子弹判定 Buff，供无目标朝前施放时的条件子弹读取。
        return -- 无目标回退判定完成，后续表格仅发射横飞子弹。
    end -- 结束战斗目标有效性判断。

    local selfPosition = self._proxy:GetNpcPosition(self._uuid) -- 取得 7010 在关键帧时刻的位置。
    local targetPosition = self._proxy:GetNpcPosition(targetId) -- 取得战斗目标在关键帧时刻的位置。
    if not selfPosition or not targetPosition then -- 位置查询异常时无法比较高度差。
        self._proxy:ApplyMagic(self._uuid, self._uuid, MISSILE_HORIZONTAL_BUFF_KIND, 1) -- 通过 Magic 回退横飞，避免动作正常播放但全部条件子弹跳过。
        return -- 坐标查询失败回退判定完成，后续表格仅发射横飞子弹。
    end -- 结束位置有效性判断。

    local deltaY = targetPosition.y - selfPosition.y -- 计算目标相对 7010 的垂直高度差，负值表示目标更低。
    if deltaY <= -MISSILE_DIAGONAL_HEIGHT_THRESHOLD then -- 仅当目标比 7010 低至少 2 米时选择斜飞子弹。
        self._proxy:ApplyMagic(self._uuid, self._uuid, MISSILE_DIAGONAL_BUFF_KIND, 1) -- 通过 Magic 添加供表格斜飞子弹条件读取的 Buff。
        return -- 已完成斜飞判定，无需再添加横飞 Buff。
    end -- 结束斜飞高度差判断。

    self._proxy:ApplyMagic(self._uuid, self._uuid, MISSILE_HORIZONTAL_BUFF_KIND, 1) -- 通过 Magic 添加其他所有有效目标高度情况下的横飞子弹判定 Buff。
end -- 结束子弹高度判定处理。

---清空当前镜头四象限判定 Buff，保证任意时刻只保留一个结果。
function XChar7010:ClearCameraQuadrantBuffs() -- 镜头象限判定 Buff 清理入口。
    for _, buffKind in ipairs(CAMERA_QUADRANT_BUFFS) do -- 遍历全部镜头象限 Buff。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, buffKind, 0) -- 无论叠层如何都先移除旧的镜头象限判定。
    end -- 结束镜头象限 Buff 遍历。
end -- 结束镜头象限 Buff 清理。

---按当前镜头方位写入第一到第四象限的唯一判定 Buff。
function XChar7010:DecideCameraQuadrantBuff() -- 镜头象限判定入口。
    self:ClearCameraQuadrantBuffs() -- 先清空上一次残留的象限判定，避免同帧或跨帧叠加多个结果。

    local _, lockTargetNpcUUID = self._proxy:GetLockTarget() -- 优先以当前锁定目标构造镜头相对坐标系。
    local targetId = lockTargetNpcUUID -- 先尝试用锁定目标做镜头象限判断的参考对象。
    if not targetId or targetId == 0 or not self._proxy:CheckNpc(targetId) then -- 锁定目标失效时。
        targetId = self._proxy:GetFightTargetId(self._uuid) -- 回退到动作当前分配的战斗目标。
    end -- 结束锁定目标优先级判断。

    local _, cameraAngle -- 默认认为镜头角度尚未取到，后续按目标有效性分支读取。
    if targetId and targetId ~= 0 and self._proxy:CheckNpc(targetId) then -- 存在有效战斗目标时。
        _, cameraAngle = self._proxy:GetCameraPosInfo(self._uuid, targetId) -- 按 7010 与目标构成的坐标系读取镜头当前角度偏移。
    else -- 没有有效目标时。
        _, cameraAngle = self._proxy:GetCameraPosInfo(self._uuid, 0) -- 回退为仅基于 7010 自身与当前控制器朝向读取镜头角度。
    end -- 结束镜头角度来源判断。

    if not cameraAngle then -- 角度取值失败时无法稳定判断当前象限。
        return -- 保持四象限 Buff 全部清空，交由后续事件重新写入。
    end -- 结束镜头角度有效性判断。

    local normalizedAngle = cameraAngle % 360 -- 统一归一到 [0, 360) 区间，便于按四个 90 度扇区分象限。
    if normalizedAngle < 0 then -- Lua 取模在负值时仍做一次兜底，避免边界平台差异。
        normalizedAngle = normalizedAngle + 360 -- 补回到标准正角度区间。
    end -- 结束镜头角度归一判断。

    local quadrantBuffKind = CAMERA_QUADRANT_FIRST_BUFF -- 默认 0~89.999... 度为第一象限。
    if normalizedAngle >= 90 and normalizedAngle < 180 then -- 90~179.999... 度落在第二象限。
        quadrantBuffKind = CAMERA_QUADRANT_SECOND_BUFF -- 写入第二象限判定 Buff。
    elseif normalizedAngle >= 180 and normalizedAngle < 270 then -- 180~269.999... 度落在第三象限。
        quadrantBuffKind = CAMERA_QUADRANT_THIRD_BUFF -- 写入第三象限判定 Buff。
    elseif normalizedAngle >= 270 then -- 270~359.999... 度落在第四象限。
        quadrantBuffKind = CAMERA_QUADRANT_FOURTH_BUFF -- 写入第四象限判定 Buff。
    end -- 结束镜头四象限判断。

    self._proxy:ApplyMagic(self._uuid, self._uuid, quadrantBuffKind, 1) -- 以统一 Magic 入口写入当前镜头象限的唯一 Buff。
end -- 结束镜头象限判定处理。

---处理动作退出事件，在重击被中断时清理 Super QTE 状态。
---@param skillActionId number 退出的技能动作 ID。
---@param launcherId number 退出动作的角色 UUID。
---@param targetId number 动作目标 ID。
---@param targetSceneObjId number 动作目标的场景对象 ID。
---@param isAbort boolean 本次动作退出是否由中断触发。
function XChar7010:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort) -- 动作退出事件入口。
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort) -- 先交给基类处理公共动作退出逻辑。

    if launcherId ~= self._uuid then -- 如果退出动作的角色不是 7010 自身，则不处理角色专属逻辑。
        return -- 立即结束本次事件处理。
    end -- 结束动作释放者判断。

    if self._airStatusSourceAction == skillActionId then -- 如果退出的是当前维持空中状态的来源动作。
        self:EndAirStatus() -- 未收到 EndAirStatus 的情况下，由动作退出兜底恢复默认重力。
    end -- 结束空中状态动作退出兜底判断。

    local isExpectedTransition = self._heavyAttackTransitionSourceAction == skillActionId -- 判断本次退出是否由普通重击脚本主动释放后续动作触发。
    local isExpectedDodgeChargeTransition = self._dodgeChargeTransitionSourceAction == skillActionId -- 判断本次退出是否由长按闪避脚本主动释放后续动作触发。
    if self:IsHeavySkill(skillActionId) or DODGE_CHARGE_ACTION_MAP[skillActionId] then -- 只为本脚本管理的两条蓄力链输出退出诊断，避免无关动作刷屏。
        self:LogHeavyAttackState(string.format("动作退出:%s|中断=%s|普通重击主动衔接=%s|闪避蓄力主动衔接=%s", tostring(skillActionId), tostring(isAbort), tostring(isExpectedTransition), tostring(isExpectedDodgeChargeTransition))) -- 输出动作退出时是否被识别为任一脚本主动衔接或真实中断。
    end -- 结束重击动作退出日志判断。
    if isExpectedTransition then -- 如果退出的是当前记录的主动衔接来源动作。
        self._heavyAttackTransitionSourceAction = nil -- 消耗主动衔接标记，避免影响以后真正的中断判断。
    end -- 结束主动衔接退出判断。
    if isExpectedDodgeChargeTransition then -- 如果退出的是长按闪避当前记录的主动衔接来源动作。
        self._dodgeChargeTransitionSourceAction = nil -- 消耗主动衔接标记，避免影响以后真正的中断判断。
    end -- 结束长按闪避主动衔接退出判断。

    if EXTREME_DODGE_SOURCE_ACTION_MAP[skillActionId] and self._extremeDodgeCounterSourceAction == skillActionId then -- 成功闪避窗口的来源动作已经退出时。
        self:ResetExtremeDodgeCounterState() -- 旧闪避派生窗口随来源闪避动作一起结束，不允许跨动作补放。
    end -- 结束成功闪避窗口来源动作退出清理。

    if DODGE_CHARGE_ACTION_MAP[skillActionId] and not isExpectedDodgeChargeTransition then -- 长按闪避动作自然结束、被闪避打断或被其他行为替换时。
        self:ResetDodgeChargeChain() -- 禁止从无关动作补放后续段，并立即清除回能余量。
        self._dodgeChargeTransitionSourceAction = nil -- 非预期退出不能遗留主动衔接豁免。
        self:ClearDodgeChargeSwitchScreenEffectSuppression(true) -- 奖励重击异常结束后仍需执行换人时已排队的删除。
    end -- 结束长按闪避自动蓄力退出清理。

    local isReleaseInputActive = self:GetHeavyAttackTransitionSourceAction() == skillActionId -- 仅在本蓄力阶段尚未被其他松手尝试消费时处理当前中断。
    if isAbort and self:IsHeavyAttackChargeAction(skillActionId) and not isExpectedTransition and isReleaseInputActive and not self._proxy:IsKeyHold(HEAVY_ATTACK_INPUT_KEY) then -- 蓄力动作因攻击键松手同帧中断时。
        local releaseActionId = self:GetHeavyAttackReleaseAction() -- 在退出清理前按当前 HeavyEnergy 锁定收尾动作。
        if releaseActionId == HEAVY_ATTACK_THIRD_RELEASE_ACTION then -- 本轮只处理 HeavyEnergy 200 至不足 300 对应的 7010126。
            if self:TryCastHeavyAttackReleaseImmediately(releaseActionId, skillActionId, true) then -- 来源已退出，仅通过当前释放接口尝试一次。
                return -- 动作已提交时不能落入外部中断清理。
            end -- 结束松手即时收尾结果判断。
        end -- 结束 7010126 松手分支判断。
    end -- 结束蓄力动作松手中断即时收尾判断。

    if not isAbort then -- 如果当前重击来源动作是自然结束而不是外部中断。
        if self:IsHeavyAttackChargeAction(skillActionId) and not isExpectedTransition then -- 蓄力动作自然退出却没有进入脚本确认的下一段蓄力动作时。
            self:ResetHeavyAttackInputChain() -- 立即清理离开蓄力链后的 P1 回能计时。
        end -- 结束蓄力动作自然离链判断。
    end -- 结束来源动作自然退出清理。

    if isAbort and self:IsHeavySkill(skillActionId) and not isExpectedTransition then -- 仅在重击动作真正被外部中断时处理 Super QTE 状态。
        local superQteState = self._proxy:Haru2GetSuperQteState() -- 读取当前实际 Super QTE 状态，区分预备推进资格与倒计时保留窗口。
        if self._haru2SuperQteTriggered or superQteState == EHaru2SuperQteState.CountDown then -- 已进入预备或已经成功进入倒计时时不在此处强制回收。
            if self._haru2SuperQteTriggered then -- 如果中断前已经成功收到 Prepare 帧事件。
                self:LogSuperQte("技能中断，已进入预备，保留状态等待 ExcuteWhenSkip 帧事件推进") -- 不在退出回调强制推进，由关键帧表决定是否继续执行 Activate 或 CountDown。
            else -- 如果当前已经进入 CountDown。
                self:LogSuperQte("技能中断，已进入倒计时，保留状态等待底层倒计时自然结束") -- CountDown 后由底层组件统一负责倒计时收口。
            end -- 结束是否为 Prepare 推进资格的判断。
        else -- 如果中断前尚未成功进入 Prepare。
            self._proxy:Haru2SetSuperQteState(self._uuid, EHaru2SuperQteState.End) -- 未进入预备的重击中断需要将状态重置为结束。
            self:LogSuperQte(string.format("技能中断，未进入预备，状态 %s -> End", tostring(superQteState))) -- 记录未进入 Prepare 时的重置结果。
            self._haru2SuperQteTriggered = false -- 未进入预备时清除状态标记，防止后续跳过帧误推进。
        end -- 结束中断前是否已进入 Prepare 或 CountDown 的判断。
        self:ResetHeavyAttackInputChain() -- 清除中断时尚未完成的重击按键阶段和待释放动作。
        self._heavyAttackTransitionSourceAction = nil -- 清除中断时可能残留的主动衔接来源动作。
    end -- 结束重击中断判断。

    if NORMAL_BALL1_CAST_ACTIONS[skillActionId] then -- 一阶段技能1起手动作退出后。
        self:StopNormalBall1CastingSkillGroup() -- 动作自然结束或中断退出时兜底清理一阶段技能1切组状态。
        self:RefreshConditionalSkillGroups() -- 让 Ball1 在动作结束或中断帧立即从 701006 回到 701005。
    end -- 结束一阶段技能1起手动作退出切组即时刷新。
end -- 结束动作退出事件处理。

-- ============================================================================
-- Super QTE：识别三段帧事件并维护 Haru2 Super QTE 状态。
-- ============================================================================

---根据关键帧事件名推进 Super QTE 状态。
---@param launcher number 发送关键帧事件的角色 UUID。
---@param eventName string 关键帧配置的 Lua 事件名称。
---@param skillActionId number 发送关键帧事件的技能动作 ID。
function XChar7010:HandleHaru2SuperQteEvent(launcher, eventName, skillActionId) -- Super QTE 关键帧事件处理入口。
    if launcher ~= self._uuid then -- 如果事件发送者不是 7010 自身，则不允许推进本角色状态。
        return -- 立即结束本次处理。
    end -- 结束事件发送者判断。

    if eventName ~= SUPER_QTE_EVENT_PREPARE and eventName ~= SUPER_QTE_EVENT_ACTIVATE and eventName ~= SUPER_QTE_EVENT_COUNT_DOWN then -- 如果当前关键帧不是 Super QTE 事件。
        return -- 镜头和空中状态等其他关键帧不输出 Super QTE 诊断日志。
    end -- 结束 Super QTE 事件名判断。

    if NON_SUPER_QTE_RELEASE_ACTION_MAP[skillActionId] then -- 7010113、7010114、7010126 不是能推进 Super QTE 的真正重击。
        return -- 直接忽略这三个动作发出的 Prepare、Activate、CountDown 事件。
    end -- 结束非真正重击释放技 QTE 事件过滤。

    self:LogHeavyAttackState(string.format("收到QTE帧事件:%s|动作=%s", tostring(eventName), tostring(skillActionId))) -- 输出每个 Super QTE 帧事件到达时的重击和状态机快照。

    if eventName == SUPER_QTE_EVENT_PREPARE then -- 如果当前事件请求进入 Prepare。
        local currentSuperQteState = self._proxy:Haru2GetSuperQteState() -- 读取旧轮次当前停留的实际状态，避免 CountDown 尚未收口时直接被 Prepare 拒绝。
        if currentSuperQteState ~= EHaru2SuperQteState.End then -- 新的 Prepare 到来时，旧轮次还未自然回到 End。
            self:LogSuperQte(string.format("新Prepare到来，先结束旧轮次|动作=%s|旧状态=%s(%s)", tostring(skillActionId), self:GetSuperQteStateName(currentSuperQteState), tostring(currentSuperQteState))) -- 记录本次新轮次覆盖旧轮次的真实时序。
            self._proxy:Haru2SetSuperQteState(self._uuid, EHaru2SuperQteState.End) -- SuperQTE 底层只允许 End -> Prepare，先显式收口旧轮次。
            local endState = self._proxy:Haru2GetSuperQteState() -- 读取收口后的实际状态，便于和后续 Prepare 成功日志对照。
            self:LogSuperQte(string.format("旧轮次收口完成|当前=%s(%s)", self:GetSuperQteStateName(endState), tostring(endState))) -- 输出显式收口后的实际结果。
            self._haru2SuperQteTriggered = false -- 明确清除旧轮次推进资格，避免旧 Activate/CountDown 标记串到新轮次。
        end -- 结束新 Prepare 覆盖旧轮次的判断。

        self._haru2SuperQteTriggered = self:TrySetSuperQteState(EHaru2SuperQteState.Prepare) -- 直接按事件推进状态机，并记录 Prepare 是否成功。
        self:LogHeavyAttackState("QTE预备状态处理完成") -- 输出 Prepare 处理后的重击和 Super QTE 状态。
    elseif eventName == SUPER_QTE_EVENT_ACTIVATE and self._haru2SuperQteTriggered then -- 如果当前事件请求进入 Activate，且本次已经成功进入 Prepare。
        self:TrySetSuperQteState(EHaru2SuperQteState.Activate) -- 只允许 Prepare 成功后的 Activate 帧事件推进状态机。
        self:LogHeavyAttackState("QTE激活状态处理完成") -- 输出 Activate 处理后的重击和 Super QTE 状态。
    elseif eventName == SUPER_QTE_EVENT_COUNT_DOWN and self._haru2SuperQteTriggered then -- 如果当前事件请求进入 CountDown，且本次已经成功进入 Prepare。
        local success = self:TrySetSuperQteState(EHaru2SuperQteState.CountDown) -- 尝试切换到 CountDown 状态。
        if success then -- 如果 CountDown 状态实际设置成功。
            self._haru2SuperQteTriggered = false -- CountDown 成功后结束本次三段事件推进资格。
        end -- 结束 CountDown 状态设置结果判断。
        self:LogHeavyAttackState("QTE倒计时状态处理完成") -- 输出 CountDown 处理并清除推进资格后的重击状态。
    elseif eventName == SUPER_QTE_EVENT_ACTIVATE or eventName == SUPER_QTE_EVENT_COUNT_DOWN then -- 如果跳过帧请求后续状态，但本次尚未成功进入 Prepare。
        self:LogSuperQte(string.format("忽略未预备的帧事件=%s|动作=%s", tostring(eventName), tostring(skillActionId))) -- 阻止未进入 Prepare 的动作借 ExcuteWhenSkip 直接打开 Super QTE。
    end -- 结束 Super QTE 事件类型判断。
end -- 结束 Super QTE 关键帧事件处理。


---判断指定技能动作是否属于需要处理中断回退的重击组合。
---@param skillActionId number 需要检查的技能动作 ID。
---@return boolean 是否为本脚本管理的任一重击动作。
function XChar7010:IsHeavySkill(skillActionId) -- 重击技能识别入口。
    return HEAVY_ATTACK_ACTION_MAP[skillActionId] == true -- 只要动作存在于重击动作映射中就返回 true。
end -- 结束重击技能判断。

---判断指定动作是否属于可持续保留 P1 蓄力回能 Buff 的三段蓄力动作。
---@param skillActionId number 需要检查的动作 ID。
---@return boolean 是否为 7010112、7010111 或 7010115。
function XChar7010:IsHeavyAttackChargeAction(skillActionId) -- P1 蓄力动作识别入口。
    return HEAVY_ATTACK_CHARGE_ACTION_MAP[skillActionId] == true -- 仅三段持续蓄力动作允许保持回能 Buff。
end -- 结束 P1 蓄力动作判断。

---输出 7010 的 Super QTE 调试日志。
---@param message string 需要输出的日志正文。
function XChar7010:LogSuperQte(message) -- Super QTE 日志统一入口。
    if not ENABLE_SUPER_QTE_LOG then -- 如果日志开关已关闭，则不输出任何调试信息。
        return -- 立即结束日志处理。
    end -- 结束日志开关判断。

    XLog.Debug(SUPER_QTE_LOG_PREFIX, message) -- 使用固定前缀输出本次 Super QTE 日志。
end -- 结束 Super QTE 日志处理。

---重击日志直接输出松手能量和已锁定动作，不保留旧的 25/50/100 分段名称。

---将重击按键连段状态转换为便于日志定位的中文名称。
---@return string 当前重击连段状态的中文名称。
function XChar7010:GetHeavyAttackChainStateName() -- 重击连段状态名称查询入口。
    if self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_FIRST_INPUT then -- 如果正在处理 7010112 的输入。
        return "等待7010112输入" -- 返回第一段输入状态名称。
    end -- 结束第一段输入状态判断。

    if self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_SECOND_INPUT then -- 如果正在处理 7010111 的输入。
        return "等待7010111输入" -- 返回第二段输入状态名称。
    end -- 结束第二段输入状态判断。

    if self._heavyAttackChainState == HEAVY_CHAIN_STATE_WAIT_FINAL_RELEASE then -- 如果正在处理 7010115 的收尾。
        return "等待7010115收尾" -- 返回最终收尾状态名称。
    end -- 结束最终收尾状态判断。

    return "空闲" -- 不处于重击连段时返回空闲状态。
end -- 结束重击连段状态名称查询。

---将 Haru2 Super QTE 状态值转换为便于日志定位的中文名称。
---@param state number 需要显示的 EHaru2SuperQteState 状态值。
---@return string 当前 Super QTE 状态的中文名称。
function XChar7010:GetSuperQteStateName(state) -- Super QTE 状态名称查询入口。
    if state == EHaru2SuperQteState.Prepare then -- 如果当前处于预备状态。
        return "预备" -- 返回预备状态名称。
    end -- 结束预备状态判断。

    if state == EHaru2SuperQteState.Activate then -- 如果当前处于激活状态。
        return "激活" -- 返回激活状态名称。
    end -- 结束激活状态判断。

    if state == EHaru2SuperQteState.CountDown then -- 如果当前处于倒计时状态。
        return "倒计时" -- 返回倒计时状态名称。
    end -- 结束倒计时状态判断。

    if state == EHaru2SuperQteState.End then -- 如果当前处于结束状态。
        return "结束" -- 返回结束状态名称。
    end -- 结束状态判断。

    return "未知" -- 未在枚举中定义的值按未知状态输出。
end -- 结束 Super QTE 状态名称查询。

---输出 7010 当前重击输入连段和 Super QTE 状态快照。
---@param reason string 当前输出该快照的原因。
function XChar7010:LogHeavyAttackState(reason) -- 重击状态日志统一入口。
    if not ENABLE_HEAVY_ATTACK_LOG then -- 如果重击状态日志开关已关闭。
        return -- 立即结束日志处理。
    end -- 结束重击状态日志开关判断。

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid) -- 读取当前实际播放的动作，区分已请求动作和已提交动作。
    local heavyEnergy = self._proxy:GetNpcAttribValue(self._uuid, HEAVY_ENERGY_ATTR) or 0 -- 读取当前重击能量值，属性不存在时按 0 输出。
    local superQteState = self._proxy:Haru2GetSuperQteState() -- 读取 Haru2 状态机当前实际保存的 Super QTE 状态。
    local message = string.format("原因=%s|动作=%s|能量=%s|起手=%s|有动作=%s|连段=%s|待放=%s|来源=%s|衔接=%s|预备=%s|QTE=%s(%s)", tostring(reason), tostring(currentActionId), tostring(heavyEnergy), tostring(self._heavyAttackStartEnergy), tostring(hasCurrentAction), self:GetHeavyAttackChainStateName(), tostring(self._heavyAttackPendingAction), tostring(self._heavyAttackPendingSourceAction), tostring(self._heavyAttackTransitionSourceAction), tostring(self._haru2SuperQteTriggered), self:GetSuperQteStateName(superQteState), tostring(superQteState)) -- 拼接一次包含当前能量、起手诊断值、按键连段和 QTE 状态的紧凑快照。
    XLog.Debug(HEAVY_ATTACK_LOG_PREFIX, message) -- 使用固定前缀输出当前重击状态快照。
end -- 结束重击状态日志处理。

---在同一个待释放动作的相同阻塞原因下只输出一次重击状态快照。
---@param actionId number 当前被阻塞的待释放动作 ID。
---@param reason string 本次动作释放被阻塞的具体原因。
function XChar7010:LogHeavyAttackCastBlock(actionId, reason) -- 重击动作释放阻塞日志入口。
    local blockReason = string.format("%s:%s", tostring(actionId), tostring(reason)) -- 组合动作 ID 和阻塞原因，作为本次去重日志的唯一标记。
    if self._heavyAttackLastCastBlockReason == blockReason then -- 如果当前动作仍被同一个原因阻塞且已经输出过日志。
        return -- 不重复输出每帧相同的失败信息，避免遮蔽关键帧和状态切换日志。
    end -- 结束重击动作释放阻塞日志去重判断。

    self._heavyAttackLastCastBlockReason = blockReason -- 记录已经输出的阻塞原因，直到目标动作或连段状态变化。
    self:LogHeavyAttackState(string.format("动作释放受阻:%s|原因=%s", tostring(actionId), tostring(reason))) -- 输出首次阻塞时的完整重击和 Super QTE 状态快照。
end -- 结束重击动作释放阻塞日志处理。

---尝试设置 Haru2 Super QTE 状态，失败时统一回退到 End。
---@param state number 需要切换到的 EHaru2SuperQteState 状态值。
---@return boolean 本次目标状态是否设置成功。
function XChar7010:TrySetSuperQteState(state) -- Super QTE 状态切换统一入口。
    local previousState = self._proxy:Haru2GetSuperQteState() -- 读取请求切换前的实际 Super QTE 状态，用于确认三段事件是否按顺序到达。
    local success = self._proxy:Haru2SetSuperQteState(self._uuid, state) -- 请求 Haru2 状态机切换到目标状态并记录结果。
    local currentState = self._proxy:Haru2GetSuperQteState() -- 读取本次状态请求返回后的实际 Super QTE 状态。
    if success then -- 如果目标状态设置成功。
        self:LogSuperQte(string.format("状态切换=%s(%s)→%s(%s)|成功|当前=%s(%s)", self:GetSuperQteStateName(previousState), tostring(previousState), self:GetSuperQteStateName(state), tostring(state), self:GetSuperQteStateName(currentState), tostring(currentState))) -- 记录三段 QTE 状态切换的实际前后值。
    else -- 如果目标状态设置失败。
        self:LogSuperQte(string.format("状态切换=%s(%s)→%s(%s)|失败|当前=%s(%s)|回退结束", self:GetSuperQteStateName(previousState), tostring(previousState), self:GetSuperQteStateName(state), tostring(state), self:GetSuperQteStateName(currentState), tostring(currentState))) -- 记录失败时的实际状态，区分事件缺失和状态机拒绝。
        self._proxy:Haru2SetSuperQteState(self._uuid, EHaru2SuperQteState.End) -- 将状态机回退到安全的 End 状态。
        local endState = self._proxy:Haru2GetSuperQteState() -- 读取回退 End 后的实际状态值。
        self:LogSuperQte(string.format("已回退结束|当前=%s(%s)", self:GetSuperQteStateName(endState), tostring(endState))) -- 记录回退 End 后的最终实际状态。
    end -- 结束状态切换结果判断。

    return success -- 把首次目标状态设置结果返回给调用方。
end -- 结束 Super QTE 状态切换。

return XChar7010 -- 导出已注册的 7010 角色脚本类。
