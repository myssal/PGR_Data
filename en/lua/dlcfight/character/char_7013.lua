--v26
-- 卡厄斯 2.0/DLC：红字组的表侧事件只负责触发与资格 Gate；跨动作状态、领域 UUID 与 UI 收口由此脚本统一管理。
---@type XHaru2CharBase
local Base = require("Gameplay/Haru2Fight/XHaru2CharBase")

---@class XChar7013 : XHaru2CharBase
---@field _chaosCombatExitHandled boolean
---@field _chaosCombatExitDowngradePending boolean
---@field _chaosCombatExitDowngradePlaying boolean
---@field _chaosCombatExitDowngradeExited boolean
---@field _chaosCombatExitTreePause table|nil
---@field _chaosCombatExitCleanup table|nil 领域清理与退阶共用的脱战延后请求。
---@field _chaosWasBackstage boolean
---@field _chaosAiModeActive boolean 已完成留场AI交接，实际运行仍遵守多来源仲裁。
---@field _chaosStateTreeAI XAIComponent|false 已同步自身开关意图的AI组件。
---@field _chaosStateTreeEnabled boolean 最近一次同步给AI组件的自身开关意图。
---@field _chaosPausedStateTree XStateTreeComponent|false 本角色实际直接暂停的树。
---@field _chaosPausedStateTreeExecutor XStateTreeExecutor|false 直接暂停时的执行器，重建后不得沿用归属。
---@field _chaosApproachTask table|false
---@field _chaosApproachPath userdata|nil 选点校验用的原生路径缓冲，不是当前移动命令。
---@field _chaosApproachLastResult table|false
---@field _chaosApproachWaitingAt number|false
---@field _chaosApproachPauseNpc XNpc|false 已回收8032203暂停期间移动命令的本端NPC。
---@field _chaosSixWingAvatar table|nil 单次六翅演出，按本体Action/Cast隔离。
---@field _chaosSixWingAvatarInstance table|nil 初始化预创建并隐藏的小卡，按本体/关卡保留。
---@field _chaosSixWingAvatarLeavingLevel boolean|nil 离关/销毁后禁止Update补建。
---@field _chaosSixWingAvatarPrepareFailed boolean|nil 初始化创建失败后不每帧重试。
---@field _chaosSoulDestroyTimes table<number, number>|nil 待回收旧灵魂UUID及销毁截止战斗时间。
---@field _chaosSoulDestroyVisuals table<number, table>|nil 待回收旧灵魂的外形状态，不与新灵魂共享。
local XChar7013 = XDlcScriptManager.RegCharScript(7013, "XChar7013", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Error = XLog.Error
local tostring = tostring
local ipairs = ipairs
local pairs = pairs
local sqrt = math.sqrt
local abs = math.abs
local rad = math.rad
local cos = math.cos
local sin = math.sin
local IsClient = XMain.IsClient
local chaosSoulBeforeRender = IsClient and CS.UnityEngine.Application.onBeforeRender
local Stay = ECharState.Stay
--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 自身控制与关卡LevelAction、调试等来源独立投票，不覆盖其他来源的关闭意图。
local CHAOS_STATE_TREE_CONTROL_SOURCE = CS.StatusSyncFight.EAIControlSource.SelfLevelPlayAI
local CHAOS_STATE_TREE_CONTROL_REASON = CS.StatusSyncFight.ESetAIEnabledReason.LevelPlayStateTreeControl
local CHAOS_STATE_TREE_PAUSE_BUFF = 8032203
-- 与状态树7013的目标筛选器保持同一候选顺序：沧龙、子俊一阶段、子俊二阶段。
local CHAOS_APPROACH_TARGET_PLACE_IDS = { 110000006, 90000001, 90000002 }
local CHAOS_APPROACH_DISTANCE = 5
local CHAOS_APPROACH_ATTACK_RANGE = 7  -- 与7013战斗状态树正常技能的平面距离上限一致。
local CHAOS_APPROACH_MAX_FLOOR_DELTA = 2
local CHAOS_APPROACH_SAMPLE_EXTENTS = { x = 0.65, y = 2, z = 0.65 }
local CHAOS_APPROACH_PROJECTION_RADII = { 0.5, 1.5, 3, 5, 7 }
local CHAOS_APPROACH_DISTANCE_TOLERANCE = 0.5
local CHAOS_APPROACH_ARRIVAL_TOLERANCE = 0.25
local CHAOS_APPROACH_TARGET_REFRESH_DISTANCE = 0.75
local CHAOS_APPROACH_STUCK_SECONDS = 2
local CHAOS_APPROACH_TIMEOUT_SECONDS = 15
local CHAOS_APPROACH_ACTION_WAIT_SECONDS = 15
local CHAOS_APPROACH_FAILURE_LOG_INTERVAL = 2
local CHAOS_APPROACH_POINT_ANGLES = { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 }
local CHAOS_APPROACH_NO_POINT_KEY = "ApproachNoPoint"
local CHAOS_APPROACH_COMMANDER_KIND = 7000
local CHAOS_APPROACH_COMMANDER_RANGE = 3
local CHAOS_APPROACH_COMMANDER_FOLLOW_DISTANCE = 5
local CHAOS_APPROACH_COMMANDER_RADII = { 2.75, 1.5, 0.5 }
local setStateTreeBool

local CHAOS_STAGE_ONE_BUFF = 7013992
local CHAOS_STAGE_TWO_BUFF = 7013993
local CHAOS_STAGE_SIX_BUFF = 7013994
-- UI 控件跟随实际阶段 Buff；不是新的阶段判定源。
local CHAOS_STAGE_UI_MAGIC_IDS = {
    [1] = 7013997,
    [2] = 7013998,
    [6] = 7013999,
}
-- Animator Controller：BaseLayer=0 供一翅使用，Layer1=1 供二/六翅使用。
local CHAOS_STAGE_ONE_ANIMATOR_LAYER = 0
local CHAOS_ADVANCED_STAGE_ANIMATOR_LAYER = 1
-- 入场技能球：沿用现有的第一层红/蓝单球效果；不要改用旧 AddSkillBall，
-- 因为卡厄斯的按钮条件读取新版 SkillBallChargeComponent。
local CHAOS_INITIAL_RED_BALL_MAGIC_ID = 7013985
local CHAOS_INITIAL_BLUE_BALL_MAGIC_ID = 7013986
local CHAOS_INITIAL_SKILL_BALL_COUNT = 8
local CHAOS_TWO_WING_FIRST_BALL3_SKILL_GROUP = 701315 -- Skill32：本局首次二翅 Ball3
local CHAOS_TWO_WING_REPEAT_BALL3_SKILL_GROUP = 701325 -- Skill34：首次后所有二翅 Ball3
local CHAOS_TWO_WING_FIRST_BALL3_ACTION_ID = 7013503 -- Skill32 的 AOYI3 动作
local CHAOS_SIX_WING_AVATAR_TEMPLATE_ID = 7113
local CHAOS_SIX_WING_AVATAR_THROW_IMMUNITY_MAGIC_ID = 8031098
local CHAOS_SIX_WING_AVATAR_PAUSE_IMMUNITY_MAGIC_ID = 7013987
local CHAOS_SIX_WING_AVATAR_TEMP_IMMUNITY_MAGIC_ID = 7013527
local CHAOS_SIX_WING_AVATAR_ACTION_ID = 7113001 -- 小卡自己的Attack53，起手效果由动作表施加。
local CHAOS_SIX_WING_AVATAR_HIDE_TIME = 3
local CHAOS_SIX_WING_AVATAR_EFFECT_BUFFS = { 7113001, 7113002, 7113003 }
local CHAOS_UI_BLOCK_BUFF = 7013978
local CHAOS_FIELD_MISSILE_ID = 701310209
local CHAOS_FIELD_LAUNCH_ID = 701310209
-- 脱战后至少等待2.5秒，奥义尚未结束则继续等；领域回收与退一翅一起执行。
local CHAOS_COMBAT_EXIT_PROCESS_DELAY = 2.5
local CHAOS_COMBAT_EXIT_ULTIMATE_ACTIONS = {
    [7013501] = true,
    [7013502] = true,
    [7013503] = true,
}
-- 一阶攻核心（7013701）斩杀领域：逻辑命中与视觉表现必须分成独立实例，不能复用一阶大招的701310209。
local CHAOS_ATTACK_CORE_FIELD_LOGIC_MISSILE_ID = 701370117
local CHAOS_ATTACK_CORE_FIELD_LOGIC_LAUNCH_ID = 701370117
local CHAOS_ATTACK_CORE_FIELD_VISUAL_MISSILE_ID = 701370118
local CHAOS_ATTACK_CORE_FIELD_VISUAL_LAUNCH_ID = 701370118
local CHAOS_ATTACK_CORE_FIELD_DAMAGE_MAGIC_ID = 7013646
local CHAOS_ATTACK_CORE_FIELD_EXECUTE_MAGIC_ID = 7013882
local CHAOS_ATTACK_CORE_FIELD_EXECUTE_THRESHOLD_PERMYRIAD = 500
-- 攻核心斩杀领域的7013882累计到该值后主动回收；仅统计该领域仍存活期间的斩杀真实伤害。
local CHAOS_ATTACK_CORE_FIELD_EXECUTE_DAMAGE_LIMIT = 1000000
-- 7013702 的 Doppelganger 帧事件生成的可攻击魂体模板；阵营 2 使其作为玩家卡厄斯的敌对目标。
local CHAOS_DOPPELGANGER_TEMPLATE_ID = 7014
local CHAOS_DOPPELGANGER_CAMP = 2
-- 效果7013709在【效果】页填Duration=-1后，导表自动包装为AddBuff；必须由原怪施加给魂体，才会将魂体承伤转回原怪。
local CHAOS_DOPPELGANGER_DAMAGE_TRANSFER_MAGIC_ID = 7013709
-- 魂体专用状态 Buff：由卡厄斯施加给新生成的 7014 魂体；魂体 DestroyNpc 时随实例自然回收。
local CHAOS_DOPPELGANGER_BUFF_MAGIC_IDS = {
    7013995,
    7013996,
}
-- DLC采用三维判定：魂体实体与命中节点一起升空，二阶大招/原目标失效统一清理。
local CHAOS_SOUL_MARK_BUFF = 7013996
local CHAOS_SOUL_HOLD_MISSILE_ID = 701370220
local CHAOS_SOUL_JOINT = "Bip001"
-- 原敌人的通用受击挂点；魂体自身仍用正常站姿Bip001与外形球心对齐。
-- 效果7013709的MagicParam[5]（接收者/原敌人）须同步为HitCase。
local CHAOS_SOUL_SOURCE_JOINT = "HitCase"
-- 主线DoSetHeightEx的0→2.5m、0.3秒、Linear；DLC改为实体位移，不叠加模型高度。
local CHAOS_SOUL_RISE_HEIGHT = 2.5
local CHAOS_SOUL_RISE_SECONDS = 0.3
local CHAOS_SOUL_MODEL_WAIT_SECONDS = 3
local CHAOS_SOUL_GROUND_RAY_DISTANCE = 30
local CHAOS_SOUL_GROUND_CLEARANCE = 0.02
local CHAOS_SOUL_STAND_ANIMATION = "Stand1"
-- 纯表现弹：卡厄斯为发射者、魂体为绑定目标；不参与命中/顿帧/伤害转移。
local CHAOS_SOUL_VISUAL_MISSILE_ID = 701370221
local CHAOS_SOUL_IMMUNE_HIT_FLAG = 102 -- 生成即免受击反应，不免伤。
local CHAOS_SOUL_IGNORE_NPC_COLLISION_FLAG = 21 -- 只取消角色间推挤，Npc/MirrorNpc仍可被子弹命中。
local CHAOS_SOUL_VISUAL_CENTER_PATH = "Jian/LineQiu01b" -- 当前外形资源的球心节点，不修改资源内部。
local CHAOS_SOUL_LOCK_LIFE_FLAG = 43 -- 生命保底1，仍扣血并按finalDamage转伤。
local CHAOS_SOUL_HOLD_RENEW_SECONDS = 9000 -- 221寿命9999秒，提前续接；计时使用Fight.Time。
local CHAOS_SOUL_HOLD_RETRY_SECONDS = 0.5
local CHAOS_SOUL_HOLD_MAX_FAILURES = 3
local CHAOS_SOUL_DESTROY_DELAY = 0.5 -- 保留灵魂挂点，等待红线销毁过渡结束。
local CHAOS_CORE_CAMERA_ACTIONS = {
    [7013701] = true,
    [7013702] = true,
}
local CHAOS_ATTACK_CAMERA_LEFT_BUFF = 7013712
local CHAOS_ATTACK_CAMERA_RIGHT_BUFF = 7013713
local CHAOS_AI_MODE_BUFF = 7013921
-- 二阶大招附伤：Lua 仅在表侧 UltBuffCheck 时按资源C快照写入本次动作的档位 Buff。
-- 7013945~7013956 分别表示达到 30、60……360 点；子弹帧的实际时点和发射仍由表配置。
local CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID = 7013502
local CHAOS_TIER2_EXTRA_DAMAGE_ENERGY_ATTRIB = ENpcAttrib.CustomEnergyGroup3
local CHAOS_TIER2_EXTRA_DAMAGE_STEP = 30
local CHAOS_TIER2_EXTRA_DAMAGE_MAX_TIER = 12
local CHAOS_TIER2_EXTRA_DAMAGE_BUFF_FIRST_ID = 7013945
-- 能量属性均通过现有 ChangeAttribValue 效果结算；Lua 只负责阶段/次数等动态时机。
local CHAOS_RESOURCE_A_ATTRIB = ENpcAttrib.CustomEnergyGroup1
local CHAOS_RESOURCE_B_ATTRIB = ENpcAttrib.CustomEnergyGroup2
-- 六翅核心资格：本轮六翅曾经B<180即锁存；成功起手消费，回能不撤销/重授资格。
local CHAOS_SIX_WING_CORE_ACTION_ID = 7013703
local CHAOS_SIX_WING_CORE_READY_BUFF = 7013894
local CHAOS_SIX_WING_CORE_ENERGY_THRESHOLD = 180
local CHAOS_RESOURCE_C_ATTRIB = ENpcAttrib.CustomEnergyGroup3
local CHAOS_CORE_COUNT_ATTRIB = ENpcAttrib.CustomEnergyGroup4
local CHAOS_EX_SKILL_POINT_ATTRIB = ENpcAttrib.ExSkillPoint
local CHAOS_STAGE_ONE_EX_SKILL_POINT_MAX = 130
local CHAOS_ADVANCED_STAGE_EX_SKILL_POINT_MAX = 150
local CHAOS_RESOURCE_MAX = 360
local CHAOS_CORE_COUNT_MAX = 1
local CHAOS_CORE_COUNT_GRANT_MAGIC_ID = 7013940
local CHAOS_RESOURCE_A_CLEAR_MAGIC_ID = 7013937
local CHAOS_RESOURCE_B_CLEAR_MAGIC_ID = 7013938
local CHAOS_RESOURCE_C_CLEAR_MAGIC_ID = 7013939
local CHAOS_SIX_WING_TICK_COST_MAGIC_ID = 7013934
local CHAOS_SIX_WING_TICK_RESOURCE_C_MAGIC_ID = 7013961
-- 攻/闪核心奖励仅由当前源表 Magic 帧触发；不再按资源A分档，也不在Lua重复加奖励。
local CHAOS_TIER2_CORE1_ACTION_ID = 7013704
local CHAOS_TIER2_CORE2_ACTION_ID = 7013705
local CHAOS_TIER2_CORE2_FORWARD_TELEPORT_DISTANCE = 8
local CHAOS_TIER2_CORE_FX_MISSILE_ID = 701370410
local CHAOS_TIER2_CORE_FX_CHECK_DELAY = 1 -- 主线114072的延迟；不等于固定1秒销毁。
-- 配合表内核心1的抗打断值98，核心2保持打断优先级99，
-- 使 LinkCoreSkill 能以普通 CastAction 承接；仍保留释放条件与长按普攻检查。
local CHAOS_TIER2_CORE2_INTERRUPT_PRIORITY = 99
local CHAOS_TIER2_CORE2_RESOURCE_STEP = 60
local CHAOS_TIER2_CORE2_MAX_COUNT = 6
local CHAOS_TIER2_CORE2_MISSILE_FIRST_ID = 701370503
local CHAOS_SIX_WING_DOWNGRADE_ACTION_ID = 7013707
local CHAOS_COMBAT_EXIT_DOWNGRADE_ACTION_ID = 7013803
local CHAOS_SIX_WING_DRAIN_INTERVAL = 0.1
local CHAOS_SIX_WING_BALLS_PER_LAYER = 3
-- DLC球种按实际扣球效果区分，不按主线技能名称判断：RED消蓝球，YELLOW消红球。
local CHAOS_SIX_WING_BALL_LAYER = 1
local CHAOS_SIX_WING_BALL_ACTION_COSTS = {
    [7013204] = { ballType = 2, count = 1 }, -- RED12
    [7013205] = { ballType = 2, count = 2 }, -- RED22
    [7013206] = { ballType = 2, count = 3 }, -- RED32
    [7013307] = { ballType = 1, count = 1 }, -- YELLOW13
    [7013308] = { ballType = 1, count = 2 }, -- YELLOW23
    [7013309] = { ballType = 1, count = 3 }, -- YELLOW33
}
-- 二翅黄球连消：沿用原生Skill22输入缓存、条件与CastMagicIds扣球。
-- 输入窗口按主线20FPS的RunFrame>2且<=8判断；0.35秒标记来自表侧事件，不能只查一次。
local CHAOS_YELLOW_COMBO_ACTIONS = {
    [7013304] = { count = 1, eventId = 701330409 },
    [7013305] = { count = 2, eventId = 701330509 },
    [7013306] = { count = 3, eventId = 701330609 },
}
local CHAOS_YELLOW_COMBO_MISSILES = {
    [1] = { 701330402, 701330403 },
    [2] = { 701330502, 701330503 },
    [3] = { 701330602, 701330604 },
}
local CHAOS_YELLOW_COMBO_SKILL_GROUP = 701323
local CHAOS_YELLOW_COMBO_BALL_TYPE = 1 -- DLC黄球按钮实际使用一号层红球。
local CHAOS_YELLOW_COMBO_SOURCE_FPS = 20
-- 用变身技能量1替代主线第二球层的Key=4目标球：数值范围固定为0~4。
local CHAOS_SECOND_BALL_LAYER_ATTRIB = ENpcAttrib.TransformSkillEnergy1
local CHAOS_SECOND_BALL_LAYER_MAX_COUNT = 4
-- 特殊球前三段：原始逻辑帧窗口内刷新Npc时间截止点，窗口关闭后额外保留0.3秒。
-- 普通标记Buff只传递释放资格；时间与清理由Lua负责，不自动施放、不建立第四段回首段分支。
local CHAOS_SPECIAL_BALL_COMBO_FPS = 20
local CHAOS_SPECIAL_BALL_COMBO_KEEP_SECONDS = 0.3
local CHAOS_SPECIAL_BALL_COMBO_ACTIONS = {
    [7013401] = { firstFrame = 15, endFrame = 18, nextActionId = 7013402, buffId = 7013883 },
    [7013402] = { firstFrame = 9, endFrame = 12, nextActionId = 7013403, buffId = 7013884 },
    [7013403] = { firstFrame = 17, endFrame = 19, nextActionId = 7013404, buffId = 7013885 },
}
local CHAOS_SPECIAL_BALL_COMBO_BUFFS = { 7013883, 7013884, 7013885 }
local CHAOS_DOWNGRADE_RESOURCE_B_COST_MAGIC_ID = 7013935
local CHAOS_DOWNGRADE_RESOURCE_A_REFUND_MAGIC_ID = 7013936
local CHAOS_SPECIAL_ATTACK_LINK_CREATE_BUFF = 7013976
local CHAOS_SPECIAL_ATTACK_LINK_SELF_JOINT = "Bip001RHand"
-- 7013976也被普攻2使用：默认保留旧表现，仅三个特殊普攻切换为主线红线。
local CHAOS_SPECIAL_ATTACK_LINK_TARGET_JOINT = "HitCase"
local CHAOS_SPECIAL_ATTACK_LINK_EFFECT = "FxMb1TifaAttack13Line"
local CHAOS_SPECIAL_ATTACK_MAINLINE_LINK_TARGET_JOINT = "Bip001"
local CHAOS_SPECIAL_ATTACK_MAINLINE_LINK_EFFECT = "FxR3ChaosAttackLing01"
-- 当前主线114019由蓝1/2/3共用：右手连首目标，再以连续曲线穿过后续目标。
-- 首线使用双点Link；后半段通过新Proxy一次传入完整敌人列表，不包含自身。
local CHAOS_BLUE_LINK_ACTIONS = {
    [7013101] = true,
    [7013102] = true,
    [7013103] = true,
}
local CHAOS_BLUE_LINK_MAX_COUNT = 8
local CHAOS_BLUE_LINK_MAX_DISTANCE = 20
-- 主线CheckBehaviorTarget：通用行为免疫，以及按释放者阵营生效的行为免疫。
local CHAOS_BLUE_LINK_BEHAVIOR_IMMUNE_FLAG = 11
local CHAOS_BLUE_LINK_CAMP_IMMUNE_FLAGS = {
    { camp = 1, flag = 12 },
    { camp = 2, flag = 13 },
    { camp = 4, flag = 14 },
    { camp = 8, flag = 15 },
}
local CHAOS_BLUE3_LINK_SELF_JOINT = "Bip001RHand"
local CHAOS_BLUE3_LINK_TARGET_JOINT = "Bip001"
local CHAOS_BLUE3_FIRST_LINK_EFFECT = "FxR3ChaosAttack21Ling02"
local CHAOS_BLUE3_CHAIN_LINK_EFFECT = "FxR3ChaosAttack21Ling"
local CHAOS_BLUE_LINK_CURVATURE = 0.3
local CHAOS_BLUE_LINK_ROOT_HEIGHT = 1
local CHAOS_BLUE_SINGLE_TARGET_MISSILE_ID = 701310317
-- 7013975 由动作帧添加为技能Buff；窗口内持续刷新方向资格，退出窗口即清理。
-- 左右取未经过镜头旋转的二维输入；只有完全无输入才使用中间标记。
local CHAOS_SPECIAL_ATTACK_SOURCE_ACTION_ID = 7013004
local CHAOS_SPECIAL_ATTACK_WINDOW_BUFF = 7013975
local CHAOS_SPECIAL_ATTACK_CENTER_ACTION_ID = 7013007
local CHAOS_SPECIAL_ATTACK_RIGHT_ACTION_ID = 7013008
local CHAOS_SPECIAL_ATTACK_LEFT_ACTION_ID = 7013009
local CHAOS_SPECIAL_ATTACK_CENTER_BUFF = 7013965
local CHAOS_SPECIAL_ATTACK_RIGHT_BUFF = 7013964
local CHAOS_SPECIAL_ATTACK_LEFT_BUFF = 7013963
local CHAOS_SPECIAL_ATTACK_DIRECTION_BUFFS = {
    CHAOS_SPECIAL_ATTACK_LEFT_BUFF,
    CHAOS_SPECIAL_ATTACK_RIGHT_BUFF,
    CHAOS_SPECIAL_ATTACK_CENTER_BUFF,
}
local CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY = 5

-- 对应【操作键】SkillGroupList[1..3]整列的实际技能组 ID；Lua 不能传列表下标。
-- 空单元格不在这里写入，阶段切换时保留该操作键的当前组，不能传 0 让输入组件自行回退候选队列。
local CHAOS_STAGE_SKILL_GROUPS = {
    [1] = {
        { ENpcOperationKey.Attack, 701301 },                     -- Attack1
        { ENpcOperationKey.Dodge, 701302 },                      -- Dodge1
        { ENpcOperationKey.Ball1, 701305 },                      -- Skill2
        { ENpcOperationKey.Ball2, 701303 },                      -- Skill1
        { ENpcOperationKey.Ball3, 701306 },                      -- Skill3
        { ENpcOperationKey.ExSkill, 701307 },                    -- SuperSkill1
        { ENpcOperationKey.Haru2BreakPursuitStartSkill, 701311 },-- PosieBreakSkill
        { ENpcOperationKey.Haru2PowerTimeStartSkill, 701312 },   -- PowerTimeSkill
    },
    [2] = {
        { ENpcOperationKey.Attack, 701317 },                     -- Attack2
        { ENpcOperationKey.Dodge, 701319 },                      -- Dodge2
        { ENpcOperationKey.Ball1, 701323 },                      -- Skill22
        { ENpcOperationKey.Ball2, 701321 },                      -- Skill12
        { ENpcOperationKey.Ball3, CHAOS_TWO_WING_FIRST_BALL3_SKILL_GROUP }, -- Skill32 / Skill34 由首次释放状态决定
        { ENpcOperationKey.ExSkill, 701308 },                    -- SuperSkill2
    },
    [6] = {
        { ENpcOperationKey.Attack, 701318 },                     -- Attack3
        { ENpcOperationKey.Dodge, 701320 },                      -- Dodge3
        { ENpcOperationKey.Ball1, 701324 },                      -- Skill23
        { ENpcOperationKey.Ball2, 701322 },                      -- Skill13
        { ENpcOperationKey.Ball3, 701316 },                      -- Skill33
        { ENpcOperationKey.ExSkill, 701308 },                    -- SuperSkill2（操作键 SkillGroupList[3]）
    },
}

-- 以下是由已被 E 列资格 Buff Gate 的帧事件写入的本次动作状态；均必须在动作退出和角色生命周期结束时收口。
local CHAOS_TRANSIENT_BUFFS = {
    7013872, -- 二翅核心增伤状态
    7013873, -- SS 主动超算标记
    7013874, -- SS 离场落雷标记
    7013875, -- SS3 QTE 增伤标记
    7013877, -- 斩杀执行标记
    7013878, -- 二翅资源转换标记
    7013880, -- S5 双拉本次标记
    7013945, -- 二阶大招附伤资格：资源C达到30
    7013946, -- 二阶大招附伤资格：资源C达到60
    7013947, -- 二阶大招附伤资格：资源C达到90
    7013948, -- 二阶大招附伤资格：资源C达到120
    7013949, -- 二阶大招附伤资格：资源C达到150
    7013950, -- 二阶大招附伤资格：资源C达到180
    7013951, -- 二阶大招附伤资格：资源C达到210
    7013952, -- 二阶大招附伤资格：资源C达到240
    7013953, -- 二阶大招附伤资格：资源C达到270
    7013954, -- 二阶大招附伤资格：资源C达到300
    7013955, -- 二阶大招附伤资格：资源C达到330
    7013956, -- 二阶大招附伤资格：资源C达到360
}

local CHAOS_SPECIAL_ATTACK_LINK_ACTIONS = {
    [7013007] = true,
    [7013008] = true,
    [7013009] = true,
}

-- 一/二阶普攻1～4、特殊普攻中/右/左：同一Action的同一次Cast共用一次命中回必杀资格。
-- 必须同时核模板和来源动作，聚怪弹、旧孤儿及其它技能不参与。
local CHAOS_ATTACK_SP_MAGIC_ID = 7013826
local CHAOS_CAMERA_DITHER_BLOCK_BUFF = 7013974
local CHAOS_ATTACK_SP_MISSILE_ACTIONS = {
    [701300102] = 7013001,
    [701300201] = 7013002,
    [701300301] = 7013003,
    [701300401] = 7013004,
    [701300402] = 7013004,
    [701300708] = 7013007,
    [701300809] = 7013008,
    [701300810] = 7013008,
    [701300909] = 7013009,
    [701301301] = 7013013,
    [701301302] = 7013013,
    [701301401] = 7013014,
    [701301402] = 7013014,
    [701301403] = 7013014,
    [701301501] = 7013015,
    [701301502] = 7013015,
    [701301503] = 7013015,
    [701301601] = 7013016,
}

function XChar7013:ScriptInit(isGainControl)
    self._chaosSixWingAvatarLeavingLevel = false
    self._chaosSixWingAvatarPrepareFailed = false
    self:ClearChaosSixWingAvatar()
    self:ClearChaosCameraDitherBlock()
    self:ClearChaosCombatExitDowngrade()
    self:ClearChaosAttackSpRecovery()
    self:ClearChaosSixWingCoreQualification()
    -- 单机短时清理不跨脚本/主控重建继承；旧回调也用状态对象校验失效。
    self:CancelChaosCombatExitCleanup()
    -- 短时移动任务不跨脚本/主控重建保存；恢复后的Tick会按当前目标重新选点。
    self:ClearChaosApproachTask()
    self._chaosApproachPauseNpc = false
    self._chaosCombatExitHandled = false
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = false
    self._chaosCombatExitDowngradeExited = false
    self._chaosWasBackstage = false
    -- 单机短时表现不跨脚本/主控重建恢复；只回收当前角色名下的旧410。
    self:ClearChaosTier2CoreFx(true)
    self._chaosAiModeActive = false
    -- 短时玩家输入不跨主控交接恢复；不继承旧输入、结算或临时优先级。
    self:ClearChaosYellowCombo()
    -- 仅在本次战斗脚本生命周期初始化；二翅首次 Ball3 成功启动后，本局后续二翅均使用 Skill34。
    self._chaosTwoWingFirstBall3Consumed = false
    self._chaosStateTreeAI = false
    self._chaosStateTreeEnabled = false
    self._chaosPausedStateTree = self._chaosPausedStateTree or false
    self._chaosPausedStateTreeExecutor = self._chaosPausedStateTreeExecutor or false
    -- 出生/控制权恢复先关闭战斗树，等小队归属和登场动作就绪后再交接。
    self:SetChaosStateTreeEnabled(false)
    Base.ScriptInit(self, isGainControl)
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    self:GrantChaosInitialSkillBalls()
    self:EnsureChaosEnergyCapacities()
    self:EnsureChaosSecondBallLayerCapacity()
    -- 初始阶段固定是一翅；先收敛一次，随后阶段 Buff 刷新会再次按实际阶段校正。
    self:EnsureChaosExSkillPointCapacity(1)
    self._chaosStage = nil
    self._chaosSixWingDrainElapsed = 0
    self._chaosSixWingConsumedBallCount = 0
    self._chaosSixWingBallConsumeSnapshot = nil
    self._chaosSixWingDowngradeRequested = false
    -- 镜头资格是本端本次动作状态；初始化/重新获得控制时不继承旧标志。
    self:ClearChaosAttackCameraBranch()
    self._chaosFieldMissileUuid = nil
    self._chaosAttackCoreLogicFieldUuid = nil
    self._chaosAttackCoreVisualFieldUuid = nil
    self:ClearChaosDoppelganger()
    self:FlushChaosDoppelgangerDestroy(true)
    self._chaosSpecialAttackLinkId = nil
    self._isChaosUltimateUiBlocked = false
    -- 7013004 的抗打断优先级为 4；三个派生动作默认优先级为 0，
    -- 因此需在角色生命周期内提高到 5，才可由 CastAction 正常接管普攻4。
    self._proxy:SetActionPriority(self._uuid, CHAOS_SPECIAL_ATTACK_CENTER_ACTION_ID, CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY)
    self._proxy:SetActionPriority(self._uuid, CHAOS_SPECIAL_ATTACK_RIGHT_ACTION_ID, CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY)
    self._proxy:SetActionPriority(self._uuid, CHAOS_SPECIAL_ATTACK_LEFT_ACTION_ID, CHAOS_SPECIAL_ATTACK_INTERRUPT_PRIORITY)
    self._proxy:SetActionPriority(self._uuid, CHAOS_TIER2_CORE2_ACTION_ID, CHAOS_TIER2_CORE2_INTERRUPT_PRIORITY)
    -- 卡厄斯入场默认一阶段；阶段 Buff 是翅膀与操作键的唯一状态源。
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
    -- 出生UI不依赖阶段Buff事件派发或Kind查询刷新时机；默认一翅直接同步一次。
    -- 后续RefreshChaosStageState仍按实际阶段校正，已有目标Buff时不会重复施加。
    self:SyncChaosStageUi(1)
    -- 即便添加事件在初始化之后才派发，也先做一次幂等同步。
    self:RefreshChaosStageState()
    self:GrantChaosInitialStageTestEnergy()
    self:RefreshChaosCameraDitherBlock()
    self:PrepareChaosSixWingAvatar()
end

---角色出生时补满第一层红、蓝球；镜像转本地控制再次进入 ScriptInit 时不重复补球。
function XChar7013:GrantChaosInitialSkillBalls()
    if self._chaosInitialSkillBallsGranted then
        return
    end

    self._chaosInitialSkillBallsGranted = true
    for _ = 1, CHAOS_INITIAL_SKILL_BALL_COUNT do
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_INITIAL_RED_BALL_MAGIC_ID, 1, 0, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_INITIAL_BLUE_BALL_MAGIC_ID, 1, 0, 1)
    end
end

---将各能量最大值收敛到角色设计值；只调整上限，不重置当前战斗内的资源。
function XChar7013:EnsureChaosEnergyCapacities()
    local capacities = {
        { CHAOS_RESOURCE_A_ATTRIB, CHAOS_RESOURCE_MAX },
        { CHAOS_RESOURCE_B_ATTRIB, CHAOS_RESOURCE_MAX },
        { CHAOS_RESOURCE_C_ATTRIB, CHAOS_RESOURCE_MAX },
        { CHAOS_CORE_COUNT_ATTRIB, CHAOS_CORE_COUNT_MAX },
    }
    for _, capacity in ipairs(capacities) do
        local attribType, expectedMax = capacity[1], capacity[2]
        local currentMax = self._proxy:GetNpcAttribMaxValue(self._uuid, attribType) or 0
        local maxDelta = expectedMax - currentMax
        if maxDelta ~= 0 then
            self._proxy:AddNpcAttribAdditive(self._uuid, attribType, maxDelta, 0)
            -- 下调上限时立即令当前值按新上限收敛；上调时为零变化。
            self._proxy:ChangeAttribValue(self._uuid, attribType, 0, 0)
        end
    end
end

---SP 上限随翅膀阶段变化：一翅130，二/六翅150。
---上限变化只用当前最大值补差；下调时以零变化触发当前值按新上限收敛。
function XChar7013:EnsureChaosExSkillPointCapacity(stage)
    local expectedMax = stage == 1
        and CHAOS_STAGE_ONE_EX_SKILL_POINT_MAX
        or CHAOS_ADVANCED_STAGE_EX_SKILL_POINT_MAX
    local currentMax = self._proxy:GetNpcAttribMaxValue(self._uuid, CHAOS_EX_SKILL_POINT_ATTRIB) or 0
    local maxDelta = expectedMax - currentMax
    if maxDelta == 0 then
        return
    end

    self._proxy:AddNpcAttribAdditive(self._uuid, CHAOS_EX_SKILL_POINT_ATTRIB, maxDelta, 0)
    self._proxy:ChangeAttribValue(self._uuid, CHAOS_EX_SKILL_POINT_ATTRIB, 0, 0)
end

---测试用：仅角色首次以一翅出生时，将 SP 补到当前上限；资源A不再测试补满。
---不放入阶段刷新，避免二/六翅降回一翅时重复回满；核心次数仍由一翅阶段逻辑正常授予。
function XChar7013:GrantChaosInitialStageTestEnergy()
    if self._chaosInitialStageTestEnergyFilled then
        return
    end

    self._chaosInitialStageTestEnergyFilled = true
    local attributes = {
        CHAOS_EX_SKILL_POINT_ATTRIB,
    }
    for _, attribType in ipairs(attributes) do
        local currentValue = self._proxy:GetNpcAttribValue(self._uuid, attribType) or 0
        local maxValue = self._proxy:GetNpcAttribMaxValue(self._uuid, attribType) or 0
        local delta = maxValue - currentValue
        if delta ~= 0 then
            self._proxy:ChangeAttribValue(self._uuid, attribType, delta, 0)
        end
    end
end

---第二球层不再使用主线的实体Key=4球，改由148属性保存0~4层数。
---按当前最大值补差，避免脚本重新初始化时重复叠加上限，也不重置战斗中已积累的层数。
function XChar7013:EnsureChaosSecondBallLayerCapacity()
    local currentMax = self._proxy:GetNpcAttribMaxValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
    local maxDelta = CHAOS_SECOND_BALL_LAYER_MAX_COUNT - currentMax
    if maxDelta ~= 0 then
        self._proxy:AddNpcAttribAdditive(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, maxDelta, 0)
    end
end

---主动降格：固定扣资源B；消耗当前148中的至多4层，并按实际消耗层数返资源A。
function XChar7013:ConvertChaosSecondBallLayerOnDowngrade()
    local currentCount = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
    local removeCount = math.min(CHAOS_SECOND_BALL_LAYER_MAX_COUNT, math.max(0, math.floor(currentCount)))

    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_DOWNGRADE_RESOURCE_B_COST_MAGIC_ID, 1)
    if removeCount <= 0 then
        return
    end

    self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, -removeCount, 0)
    for _ = 1, removeCount do
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_DOWNGRADE_RESOURCE_A_REFUND_MAGIC_ID, 1)
    end
end

---仅清理阶段离场后不应跨阶段保留的数值资源；核心次数由进入一翅时重新授予。
function XChar7013:ClearChaosResourceEnergies(clearSecondBallLayer)
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_A_CLEAR_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_B_CLEAR_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_C_CLEAR_MAGIC_ID, 1)
    if clearSecondBallLayer then
        local currentCount = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
        local removeCount = math.min(CHAOS_SECOND_BALL_LAYER_MAX_COUNT, math.max(0, math.floor(currentCount)))
        if removeCount > 0 then
            self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, -removeCount, 0)
        end
    end
end

---二翅核心2：资源A决定附伤次数，资源B决定弹型；先快照，再清空资源B。
function XChar7013:ConvertChaosTier2Core2Resource()
    local resourceA = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_A_ATTRIB) or 0
    local resourceB = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_B_ATTRIB) or 0
    local aCount = math.min(CHAOS_TIER2_CORE2_MAX_COUNT,
        math.max(0, math.floor(resourceA / CHAOS_TIER2_CORE2_RESOURCE_STEP)))
    local bTier = math.min(CHAOS_TIER2_CORE2_MAX_COUNT,
        math.max(0, math.floor(resourceB / CHAOS_TIER2_CORE2_RESOURCE_STEP)))
    local fireCount = math.min(aCount, bTier)

    if fireCount > 0 then
        local missileId = CHAOS_TIER2_CORE2_MISSILE_FIRST_ID + bTier
        for _ = 1, fireCount do
            self._proxy:LaunchMissile(self._uuid, self._uuid, missileId, missileId, 1)
        end
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_B_CLEAR_MAGIC_ID, 1)
end

function XChar7013:InitializeChaosSixWingSecondBallLayer()
    local resourceA = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_A_ATTRIB) or 0
    local targetCount = math.min(CHAOS_SECOND_BALL_LAYER_MAX_COUNT, math.max(0, math.floor(resourceA / 90)))
    local currentCount = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB) or 0
    local delta = targetCount - math.floor(currentCount)
    if delta ~= 0 then
        self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, delta, 0)
    end
    -- 主线先用A生成特殊球，再清A；不能使用会同时清B/C的总清理。
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_A_CLEAR_MAGIC_ID, 1)
    self._chaosSixWingConsumedBallCount = 0
    self._chaosSixWingBallConsumeSnapshot = nil
    self._chaosSixWingDrainElapsed = 0
    self._chaosSixWingDowngradeRequested = false
end

---Before同步发生在本次CastMagics扣球前，只记录球数，不提前补特殊球。
function XChar7013:CaptureChaosSixWingBallConsume(skillActionId, launcherId)
    if launcherId ~= self._uuid then
        return
    end
    -- 自身新动作不能继承上次未收到After的快照。
    self._chaosSixWingBallConsumeSnapshot = nil
    if self._chaosStage ~= 6 then
        return
    end
    local cost = CHAOS_SIX_WING_BALL_ACTION_COSTS[skillActionId]
    if not cost then
        return
    end
    self._chaosSixWingBallConsumeSnapshot = {
        skillActionId = skillActionId,
        ballType = cost.ballType,
        maxConsumeCount = cost.count,
        beforeCount = self._proxy:GetChargeSkillBallCount(
            self._uuid, CHAOS_SIX_WING_BALL_LAYER, cost.ballType) or 0,
    }
end

---After在本次CastMagics结算后回读球数；每实际累计3消补1层148，最多4层。
function XChar7013:TryAccumulateChaosSixWingBall(skillActionId, launcherId)
    if launcherId ~= self._uuid then
        return
    end
    local snapshot = self._chaosSixWingBallConsumeSnapshot
    if not snapshot or snapshot.skillActionId ~= skillActionId then
        return
    end
    -- 先消费快照，防止重复After或补能量回调重入时再次结算。
    self._chaosSixWingBallConsumeSnapshot = nil
    if self._chaosStage ~= 6 then
        return
    end
    local currentCount = self._proxy:GetChargeSkillBallCount(
        self._uuid, CHAOS_SIX_WING_BALL_LAYER, snapshot.ballType) or 0
    local consumedCount = math.min(snapshot.maxConsumeCount,
        math.max(0, snapshot.beforeCount - currentCount))
    if consumedCount <= 0 then
        return
    end
    self._chaosSixWingConsumedBallCount = (self._chaosSixWingConsumedBallCount or 0) + consumedCount
    local addCount = math.floor(self._chaosSixWingConsumedBallCount / CHAOS_SIX_WING_BALLS_PER_LAYER)
    self._chaosSixWingConsumedBallCount = self._chaosSixWingConsumedBallCount % CHAOS_SIX_WING_BALLS_PER_LAYER
    if addCount > 0 then
        self._proxy:ChangeAttribValue(self._uuid, CHAOS_SECOND_BALL_LAYER_ATTRIB, addCount, 0)
    end
end

function XChar7013:ClearChaosSpecialBallCombo()
    self._chaosSpecialBallCombo = nil
    if not self._proxy:CheckActorExist(self._uuid) then return end
    for _, buffId in ipairs(CHAOS_SPECIAL_BALL_COMBO_BUFFS) do
        if self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

---实际起手后才开始维护，失败的Cast请求不会生产或消费连段资格。
function XChar7013:BeginChaosSpecialBallCombo(skillActionId, launcherId)
    if launcherId ~= self._uuid then return end
    self:ClearChaosSpecialBallCombo()
    local config = CHAOS_SPECIAL_BALL_COMBO_ACTIONS[skillActionId]
    if not config or self._chaosStage ~= 6
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or self._proxy:IsNpcBackState(self._uuid) or self._proxy:IsNpcDead(self._uuid) then return end
    self._chaosSpecialBallCombo = { actionId = skillActionId, config = config }
end

function XChar7013:UpdateChaosSpecialBallCombo()
    local state = self._chaosSpecialBallCombo
    if not state then return end
    if self._chaosStage ~= 6 or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or self._proxy:IsNpcBackState(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, state.actionId) then
        self:ClearChaosSpecialBallCombo()
        return
    end
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not hasTime then return end
    local now = self._proxy:GetNpcTime(self._uuid)
    local config = state.config
    local frame = math.floor(elapsed * CHAOS_SPECIAL_BALL_COMBO_FPS + 0.00001)
    if frame >= config.firstFrame and frame < config.endFrame then
        state.deadline = now + CHAOS_SPECIAL_BALL_COMBO_KEEP_SECONDS
    end
    if state.deadline and now < state.deadline then
        if not self._proxy:CheckBuffByKind(self._uuid, config.buffId) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, config.buffId, 1)
        end
    elseif state.deadline then
        self:ClearChaosSpecialBallCombo()
    end
end

function XChar7013:ClearChaosYellowCombo()
    self._chaosYellowCombo = nil
    self._chaosYellowComboCarry = nil
    self._chaosYellowComboPopping = nil
end

function XChar7013:CanProcessChaosYellowCombo()
    return self._chaosStage == 2
        and self._proxy:GetLocalPlayerNpcId() == self._uuid
        and not self._proxy:IsNpcBackState(self._uuid)
        and not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:GetSkillGroupByOperationKey(self._uuid, ENpcOperationKey.Ball1)
            == CHAOS_YELLOW_COMBO_SKILL_GROUP
end

---Before处于本次CastMagicIds扣球前；仅原生缓存接续时传递上一招的合法连消记录。
function XChar7013:BeginChaosYellowCombo(skillActionId, launcherId)
    if launcherId ~= self._uuid then return end
    local config = CHAOS_YELLOW_COMBO_ACTIONS[skillActionId]
    local previous = self._chaosYellowComboPopping
    self._chaosYellowComboCarry = nil
    self._chaosYellowCombo = nil
    if not config or not self:CanProcessChaosYellowCombo() then return end
    if previous and not previous.claimed and previous.pending and previous.pending.count == config.count then
        previous.claimed = true
        self._chaosYellowComboCarry = {
            actionId = skillActionId,
            count = previous.pending.count,
            beforeCount = self._proxy:GetChargeSkillBallCount(self._uuid, 1, CHAOS_YELLOW_COMBO_BALL_TYPE) or 0,
        }
    end
    self._chaosYellowCombo = {
        actionId = skillActionId,
        lastHitId = self._proxy:GetSkillGroupLastHitId(self._uuid, CHAOS_YELLOW_COMBO_SKILL_GROUP),
        markerReady = false,
    }
end

---只在新动作确实成功起手且实际扣球数量吻合时发配对补伤；不额外扣球、加能量。
function XChar7013:FinishChaosYellowCombo(skillActionId, launcherId, targetId)
    if launcherId ~= self._uuid then return end
    local carry = self._chaosYellowComboCarry
    self._chaosYellowComboCarry = nil -- 发射可能重入事件，必须先消费本次记录。
    if not carry or carry.actionId ~= skillActionId or not self:CanProcessChaosYellowCombo() then return end
    local afterCount = self._proxy:GetChargeSkillBallCount(self._uuid, 1, CHAOS_YELLOW_COMBO_BALL_TYPE) or 0
    if carry.beforeCount - afterCount ~= carry.count then return end
    -- 无有效Npc时用自身作发射参照，仍由同一Launch表计算前偏/朝向；
    -- 不用FromPos接口（当前实现不消费完整出生参数），也不把时间或偏移抄到Lua。
    if not targetId or targetId == 0 or not self._proxy:CheckNpc(targetId) or self._proxy:IsNpcDead(targetId) then
        targetId = self._uuid
    end
    for _, missileId in ipairs(CHAOS_YELLOW_COMBO_MISSILES[carry.count]) do
        local ok, success, missileUuid = pcall(function()
            return self._proxy:LaunchMissile(self._uuid, targetId, missileId, missileId, 1)
        end)
        if not ok or not success or not missileUuid or missileUuid <= 0 then
            -- 缺运行模板/资源异常不重试已结算的补伤，避免已成功的第一枚重复伤害。
            XLog.Warning("[ChaosYellowCombo] 追加弹创建失败，MissileId=" .. tostring(missileId)
                .. "，需要检查运行发射模板/异常：" .. tostring(success))
        end
    end
end

---轮询SkillGroup真实HitId而不是Hold，区分起手输入、持续长按及窗口内的新按下。
function XChar7013:UpdateChaosYellowCombo()
    local state = self._chaosYellowCombo
    if not state then return end
    if not self:CanProcessChaosYellowCombo()
        or not self._proxy:CheckNpcCurrentAction(self._uuid, state.actionId) then
        self:ClearChaosYellowCombo()
        return
    end
    local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    if not hasTime then return end
    local frame = math.floor(elapsed * CHAOS_YELLOW_COMBO_SOURCE_FPS + 0.00001)
    if frame > 8 then
        state.pending = nil
        state.closed = true
        return
    end
    local hitId = self._proxy:GetSkillGroupLastHitId(self._uuid, CHAOS_YELLOW_COMBO_SKILL_GROUP)
    if hitId ~= state.lastHitId then
        state.lastHitId = hitId
        if not state.pending and not state.closed and frame > 2 and hitId and hitId >= 0 then
            local count = self._proxy:GetChargeSkillBallCount(self._uuid, 1, CHAOS_YELLOW_COMBO_BALL_TYPE) or 0
            count = math.min(3, math.max(0, math.floor(count)))
            if count > 0 then state.pending = { count = count, hitId = hitId } end
        elseif state.pending and hitId ~= state.pending.hitId then
            -- 后续其他输入替换了缓存；不能拿第一条的档位给新输入结算。
            state.pending = nil
            state.closed = true
        end
    end
    if not state.markerReady or not state.pending or state.closed then return end
    local actionId = 7013303 + state.pending.count
    local hasSource, _, antiPriority = self._proxy:TryGetActionPriority(self._uuid, state.actionId)
    local hasNext, priority = self._proxy:TryGetActionPriority(self._uuid, actionId)
    if not hasSource or not hasNext then return end
    -- 只在本次消费缓存的同步调用内允许目标黄球接续；所有Condition/显式禁止仍由原生裁决。
    -- 立即恢复真实旧值，不把三招永久提高优先级，也不强制Abort/伪造新按键。
    self._proxy:SetActionPriority(self._uuid, actionId, math.max(priority, antiPriority + 1))
    self._chaosYellowComboPopping = state
    local ok, result = pcall(function() return self._proxy:PopInputCache(self._uuid) end)
    self._chaosYellowComboPopping = nil
    self._proxy:SetActionPriority(self._uuid, actionId, priority)
    if not ok then
        self:ClearChaosYellowCombo()
        XLog.Warning("[ChaosYellowCombo] 消费输入缓存失败：" .. tostring(result))
    elseif self._chaosYellowCombo == state and result then
        -- 缓存实际执行了其他输出或动作未成功启动，不能留下记录等待以后误补伤。
        state.pending = nil
        state.closed = true
    end
end

function XChar7013:MarkChaosYellowCombo(skillActionId, keyFrameId)
    local config = CHAOS_YELLOW_COMBO_ACTIONS[skillActionId]
    local state = self._chaosYellowCombo
    if not config or not state or state.actionId ~= skillActionId
        or keyFrameId ~= config.eventId or not self:CanProcessChaosYellowCombo()
        or not self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId) then return end
    state.markerReady = true
    -- 不在Keyframe.Run/AbortOccupy内部切动作；下一次Update消费，规避同步重入。
end

---真正退后台才清领域/灵魂及退六翅；留场AI不退阶，不在换人/动作退出栈内切动画层。
---@return boolean isBackstage 本次更新是否仍在后台
function XChar7013:UpdateChaosBackgroundRetreat()
    if not self._proxy:CheckActorExist(self._uuid) then
        self._chaosWasBackstage = false
        return false
    end
    local isBackstage = self._proxy:IsNpcBackState(self._uuid)
    if not isBackstage then
        self._chaosWasBackstage = false
        return false
    end

    -- 覆盖未经过SwitchChar或后台切换后晚到的魂体；无自有状态时不重复回收。
    if self._chaosDoppelgangerUuid or self._chaosSoulVisual or self._chaosSoulHover then
        self:ClearChaosDoppelganger()
    end
    if not self._chaosWasBackstage then
        self._chaosWasBackstage = true
        -- 也覆盖没有经过SwitchChar的真正退后台；仅删除当前角色的三枚领域模板。
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
    end
    if not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_SIX_BUFF) then
        -- 换出重置与正常降格补偿分开；普通球不动，SP仅由一翅上限收敛。
        self:ClearChaosResourceEnergies(true)
        self._chaosSixWingConsumedBallCount = 0
        self._chaosSixWingBallConsumeSnapshot = nil
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
        -- 事件派发延后时也按实际阶段Buff同步；不直接伪造_chaosStage。
        self:RefreshChaosStageState()
    end
    return true
end

function XChar7013:UpdateChaosSixWingResourceDrain(dt)
    if self._chaosStage ~= 6 or self._chaosSixWingDowngradeRequested
        or self._proxy:IsNpcBackState(self._uuid) then
        return
    end
    self._chaosSixWingDrainElapsed = self._chaosSixWingDrainElapsed + dt
    while self._chaosSixWingDrainElapsed >= CHAOS_SIX_WING_DRAIN_INTERVAL do
        self._chaosSixWingDrainElapsed = self._chaosSixWingDrainElapsed - CHAOS_SIX_WING_DRAIN_INTERVAL
        local resourceB = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_B_ATTRIB) or 0
        if resourceB <= 0 then
            self._chaosSixWingDowngradeRequested = true
            local castSuccess = self._proxy:CastAction(self._uuid, CHAOS_SIX_WING_DOWNGRADE_ACTION_ID)
            -- 当前动作不可打断时，7013707无法起手，不能让六翅状态永久卡住。
            -- 兜底只切阶段；正常可起手时仍由7013707在0.5秒帧执行7013993。
            if not castSuccess then
                self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_TWO_BUFF, 1)
            end
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_SIX_WING_TICK_COST_MAGIC_ID, 1)
        -- 每次六翅倒计时扣B时同步结算C；增量由效果7013961配置，不在Lua写死。
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_SIX_WING_TICK_RESOURCE_C_MAGIC_ID, 1)
    end
end

---脱战降格也适用于本端控制的留场AI，不把本端控制等同于当前主控。
function XChar7013:GetChaosCombatExitNpc()
    if not self._proxy:CheckActorExist(self._uuid) then return nil end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:IsNpcBackState(self._uuid) then return nil end
    return npc
end

---只持有本角色实际取得的暂停，不占用关卡/玩法树/GM来源票。
function XChar7013:HoldChaosCombatExitTree(npc)
    if self._proxy:GetCharState(self._uuid) ~= ECharState.Stay then
        self:ReleaseChaosCombatExitTree()
        return true
    end
    local template = npc.Template
    if not template or not template.StateTreeId or template.StateTreeId <= 0 then return true end
    local tree = npc.StateTreeComponent
    if not tree then return true end
    local owned = self._chaosCombatExitTreePause
    if owned and (owned.Tree ~= tree or owned.Executor ~= tree.Executor) then
        self:ReleaseChaosCombatExitTree()
        owned = nil
    end
    if not owned then
        owned = { Tree = tree, Executor = tree.Executor, OwnsPause = false }
        self._chaosCombatExitTreePause = owned
    end
    if not tree.IsPaused then
        if not tree:PauseTree() then return false end
        owned.OwnsPause = true
    end
    return true
end

function XChar7013:ReleaseChaosCombatExitTree()
    local owned = self._chaosCombatExitTreePause
    self._chaosCombatExitTreePause = nil
    if not owned or not owned.OwnsPause then return end
    local npc = self:GetChaosCombatExitNpc()
    if not npc or self._proxy:GetCharState(self._uuid) ~= ECharState.Stay then return end
    local tree = npc.StateTreeComponent
    if tree ~= owned.Tree or tree.Executor ~= owned.Executor or not tree.IsPaused then return end
    local ai = npc.AIComponent
    if not ai or ai.ShouldRunFightStateTree then tree:ResumeTree() end
end

function XChar7013:ClearChaosCombatExitDowngrade()
    self:CancelChaosCombatExitCleanup()
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = false
    self._chaosCombatExitDowngradeExited = false
    self:ReleaseChaosCombatExitTree()
end

---以当前真实Action判断奥义，不能把SubscribeSkillId当作动作Id。
function XChar7013:IsChaosCombatExitUltimatePlaying()
    local hasAction, _, _, actionId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    return hasAction and CHAOS_COMBAT_EXIT_ULTIMATE_ACTIONS[actionId] == true
end

---延时与奥义等待结束后，同一轮Update先回收领域，再交给现有降格/失败兜底。
---@return boolean processing 本次Update是否正在等待或处理脱战收尾。
function XChar7013:UpdateChaosCombatExitCleanup(dt)
    local pending = self._chaosCombatExitCleanup
    if not pending then return false end
    if not self._chaosCombatExitHandled or not self:GetChaosCombatExitNpc() then
        self:ClearChaosCombatExitDowngrade()
        self:ClearChaosField()
        return false
    end
    if not pending.ready then
        if not pending.taskId then
            -- 定时器创建失败时仍按脚本Update时钟等待，不提前打断奥义或立即退阶。
            pending.elapsed = pending.elapsed + math.max(0, dt or 0)
            pending.ready = pending.elapsed >= CHAOS_COMBAT_EXIT_PROCESS_DELAY
        end
        if not pending.ready then return true end
    end
    if self:IsChaosCombatExitUltimatePlaying() then return true end
    -- 先消费本次请求，防销毁子弹回调重入；重新入战可在回调中取消尚未启动的退阶。
    self:CancelChaosCombatExitCleanup()
    self:ClearChaosField()
    if self._chaosCombatExitHandled and self:GetChaosCombatExitNpc()
        and (self._chaosStage == 2 or self._chaosStage == 6) then
        self._chaosCombatExitDowngradePending = true
    end
    return true
end

---脱战只尝试一次关卡降格；不在世界事件栈重入Cast，不抢占六翅正常降格入口。
---@return boolean processing 是否应暂停本次六翅扣能和自动降格检查
function XChar7013:UpdateChaosCombatExitDowngrade()
    if not self._chaosCombatExitDowngradePending and not self._chaosCombatExitDowngradePlaying then
        return false
    end
    local npc = self:GetChaosCombatExitNpc()
    if not npc then
        self:ClearChaosCombatExitDowngrade()
        return false
    end
    if self._chaosCombatExitDowngradePlaying then
        if self._chaosCombatExitDowngradeExited
            or not self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_COMBAT_EXIT_DOWNGRADE_ACTION_ID) then
            -- 起手成功但未执行退阶帧就退出时，也不能留在二/六翅；避开动作退出栈切动画层。
            self._chaosCombatExitDowngradePlaying = false
            self._chaosCombatExitDowngradeExited = false
            if self._chaosStage == 2 or self._chaosStage == 6 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
            end
            self:ClearChaosCombatExitDowngrade()
        else
            self:HoldChaosCombatExitTree(npc)
        end
        return true
    end
    if self._chaosStage ~= 2 and self._chaosStage ~= 6 then
        self:ClearChaosCombatExitDowngrade()
        return false
    end
    -- 收尾中的同步回调可能切到另一条奥义，仍等该Action退出后再尝试降格。
    if self:IsChaosCombatExitUltimatePlaying() then return true end
    self._chaosCombatExitDowngradePending = false
    self._chaosCombatExitDowngradePlaying = true
    self._chaosCombatExitDowngradeExited = false
    local castSuccess = self:HoldChaosCombatExitTree(npc)
        and self._proxy:CastAction(self._uuid, CHAOS_COMBAT_EXIT_DOWNGRADE_ACTION_ID)
    if not castSuccess then
        self._chaosCombatExitDowngradePlaying = false
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_STAGE_ONE_BUFF, 1)
        self:ClearChaosCombatExitDowngrade()
    end
    -- 成功时由701380303的0.55秒Magic帧退一阶，不调用7013707或主动降格能量补偿。
    return true
end

function XChar7013:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.LeaveLevel)
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, CHAOS_RESOURCE_B_ATTRIB)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.CombatStateChange)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAIDisable, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAIReset, self._uuid)
end

function XChar7013:ClearChaosAttackSpRecovery()
    self._chaosAttackSpCasts = nil
end

---只保留仍在释放或仍有伤害弹存活的批次，不按每个命中敌人计数。
function XChar7013:PruneChaosAttackSpRecovery()
    local casts = self._chaosAttackSpCasts
    if not casts then return end
    for key, state in pairs(casts) do
        for uuid in pairs(state.missiles) do
            if not self._proxy:CheckActorExist(uuid) then state.missiles[uuid] = nil end
        end
        local current = self._proxy:CheckNpcCurrentAction(self._uuid, state.actionId)
            and self._proxy:GetNpcSkillActionCastId(self._uuid, state.actionId) == state.castId
        if not current and next(state.missiles) == nil then casts[key] = nil end
    end
end

---使用子弹出生时保存的动作/批次；不能取角色当前动作冒充旧弹的来源。
function XChar7013:TrackChaosAttackSpMissile(missileUUID)
    local level = self._proxy.Level
    local missile = level and level:GetActor(missileUUID)
    local launcher = missile and missile.Launcher
    if not launcher or launcher.UUID ~= self._uuid then return end
    local actionId = CHAOS_ATTACK_SP_MISSILE_ACTIONS[missile.Template.Id]
    local castId = missile.SkillActionCastId
    if not actionId or missile.SkillActionId ~= actionId or not castId or castId < 0 then return end
    local casts = self._chaosAttackSpCasts
    if not casts then
        casts = {}
        self._chaosAttackSpCasts = casts
    end
    -- CastId在各Action对象内独立递增，单独用CastId会把不同普攻段误合并。
    local key = tostring(actionId) .. ":" .. tostring(castId)
    local state = casts[key]
    if not state then
        state = { actionId = actionId, castId = castId, missiles = {}, recovered = false }
        casts[key] = state
    end
    state.missiles[missileUUID] = true
    return state, missile
end

function XChar7013:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    self:PruneChaosAttackSpRecovery()
    self:TrackChaosAttackSpMissile(missileUUID)
end

function XChar7013:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if launcherNpcUUID ~= self._uuid or targetNpcUUID == self._uuid
        or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then return end
    local state, missile = self:TrackChaosAttackSpMissile(missileUUID)
    if not state or state.recovered or not missile.Launcher.IsLocalControl then return end
    -- 世界命中事件已通过原碰撞/阵营/次数/权威Gate；先消费资格，防回能回调重入。
    state.recovered = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_ATTACK_SP_MAGIC_ID, missile.MissileLevel)
end

function XChar7013:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)
    for _, state in pairs(self._chaosAttackSpCasts or {}) do state.missiles[missileUUID] = nil end
    self:PruneChaosAttackSpRecovery()
end

---@param a table|userdata
---@param b table|userdata
---@return number
local function ChaosApproachDistanceXZ(a, b)
    local dx, dz = a.x - b.x, a.z - b.z
    return sqrt(dx * dx + dz * dz)
end

function XChar7013:ClearChaosApproachTask()
    local task = self._chaosApproachTask
    self._chaosApproachTask = false
    self._chaosApproachWaitingAt = false
    if not task or not task.MoveIssued or not self._proxy:CheckActorExist(self._uuid) then return end

    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then return end
    local isPlayer = self._proxy:GetLocalPlayerNpcId() == self._uuid
    -- 导航可能有多个路点；StopMove只切移动状态，仍需撤销本任务持有的命令。
    if npc.MoveComponent then npc.MoveComponent:ClearCmdTargetPos() end
    if not isPlayer then self._proxy:NpcStopMove(self._uuid) end
end

---@param contextId number
---@return boolean handled
function XChar7013:HandleChaosApproachBackstage(contextId)
    if not self._proxy:IsNpcBackState(self._uuid) then return false end
    self:RefreshChaosStateTreeControl()
    -- 回调已经派发，按控制权撤销收尾。恢复后Tick会用当前目标重新选点。
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
    return true
end

-- 只处理留场AI的剧情暂停，不停止手操/后台/镜像NPC，不清黑板或中断技能。
-- 移除Buff后只解除本次移动收口标记，是否恢复树仍由既有多来源仲裁决定。
---@param hasPauseBuff boolean|nil AddBuff回调可传true，避免依赖同帧Kind索引刷新。
---@return boolean paused
function XChar7013:PauseChaosApproachForBuff(hasPauseBuff)
    local proxy = self._proxy
    if not proxy:CheckActorExist(self._uuid) then
        self._chaosApproachPauseNpc = false
        return false
    end
    if hasPauseBuff == nil then
        hasPauseBuff = proxy:CheckBuffByKind(self._uuid, CHAOS_STATE_TREE_PAUSE_BUFF)
    end
    if not hasPauseBuff or proxy:IsNpcDead(self._uuid)
        or proxy:GetLocalPlayerNpcId() == self._uuid or proxy:GetCharState(self._uuid) ~= Stay then
        self._chaosApproachPauseNpc = false
        return false
    end
    local npc = proxy.Level and proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl then
        self._chaosApproachPauseNpc = false
        return false
    end
    local mover = npc.MoveComponent
    if mover and (self._chaosApproachPauseNpc ~= npc or self._chaosApproachTask
        or self._chaosApproachWaitingAt or mover.HasCmdTargetPos) then
        local moveIssued = self._chaosApproachTask and self._chaosApproachTask.MoveIssued
        self:ClearChaosApproachTask()
        if not moveIssued then
            -- 剧情暂停也需要收掉尚未正式归属接近任务的旧命令。
            mover:ClearCmdTargetPos()
            proxy:NpcStopMove(self._uuid)
        end
        self._chaosApproachPauseNpc = npc
    end
    self:SetChaosStateTreeEnabled(false)
    return true
end

---@param contextId number
---@param status number
---@param reason string
function XChar7013:FinishChaosApproachTask(contextId, status, reason)
    local task = self._chaosApproachTask
    local lastResult = self._chaosApproachLastResult
    if not lastResult then
        lastResult = {}
        self._chaosApproachLastResult = lastResult
    end
    local targetUUID = task and task.TargetUUID or self:GetChaosApproachTargetUUID()
    if status == EStateTreeRunStatus.Failed then
        local exists = self._proxy:CheckActorExist(self._uuid)
        local now = exists and self._proxy:GetNpcTime(self._uuid) or 0
        if lastResult.Status ~= status or lastResult.Reason ~= reason or not lastResult.LogTime
            or now < lastResult.LogTime or now - lastResult.LogTime >= CHAOS_APPROACH_FAILURE_LOG_INTERVAL then
            local hasAction, skillId, skillCastId, actionId, castId = false, 0, 0, 0, 0
            if exists then
                hasAction, skillId, skillCastId, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
            end
            Error("[ChaosApproach] Reason=" .. reason .. " SelfUUID=" .. tostring(self._uuid) .. " TargetUUID=" .. tostring(targetUUID)
                .. " HasAction=" .. tostring(hasAction) .. " ActionId=" .. tostring(actionId) .. " CastId=" .. tostring(castId)
                .. " SkillId=" .. tostring(skillId) .. " SkillCastId=" .. tostring(skillCastId) .. " PlayerUUID=" .. tostring(self._proxy:GetLocalPlayerNpcId())
                .. " OnAir=" .. tostring(exists and self._proxy:CheckNpcOnAir(self._uuid)) .. " WaitingAt=" .. tostring(self._chaosApproachWaitingAt)
                .. " Targets=" .. tostring(self._proxy:GetNpcUUID(110000006)) .. "/" .. tostring(self._proxy:GetNpcUUID(90000001)) .. "/" .. tostring(self._proxy:GetNpcUUID(90000002)))
            lastResult.LogTime = now
        end
    end
    lastResult.Status = status
    lastResult.Reason = reason
    lastResult.TargetUUID = targetUUID
    lastResult.Point = task and task.Point or false
    self:ClearChaosApproachTask()
    -- contextId只在本次同步派发内有效，绝不保存到Update或延时回调中使用。
    self._proxy:SetStateTreeTaskContext(contextId, status)
end

---@param noPoint boolean
---@return boolean
function XChar7013:SetChaosApproachNoPoint(noPoint)
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    local tree = npc and npc.StateTreeComponent
    local executor = tree and tree.Executor
    local context = executor and executor.Context
    if not context then return false end

    local blackboard = context.Blackboard
    if not noPoint and not blackboard:GetBool(CHAOS_APPROACH_NO_POINT_KEY) then
        return true
    end
    if not setStateTreeBool then
        -- XLua 需要先绑定值类型泛型。沿公开写入口保留黑板同步与调试标记。
        local runtime = rawget(_G, "xlua")
        if not runtime or not runtime.get_generic_method then return false end
        local bind = runtime.get_generic_method(CS.StatusSyncFight.XStateTreeBlackboard, "TrySet")
        if not bind then return false end
        setStateTreeBool = bind(CS.System.Boolean)
    end
    return setStateTreeBool(blackboard, CHAOS_APPROACH_NO_POINT_KEY, noPoint)
end

function XChar7013:FinishChaosApproachWithoutPoint(contextId, reason)
    -- 旧树或未初始化的黑板继续走原失败过渡。Finish统一撤销本次移动命令。
    local marked = self:SetChaosApproachNoPoint(true)
    local status = marked and EStateTreeRunStatus.Succeeded or EStateTreeRunStatus.Failed
    self:FinishChaosApproachTask(contextId, status, reason)
end

---@return number
function XChar7013:GetChaosApproachTargetUUID()
    for _, placeId in ipairs(CHAOS_APPROACH_TARGET_PLACE_IDS) do
        local targetUUID = self._proxy:GetNpcUUID(placeId)
        if targetUUID and targetUUID ~= 0 and self._proxy:CheckActorExist(targetUUID)
            and not self._proxy:IsNpcDead(targetUUID) then
            return targetUUID
        end
    end
    return 0
end

---@return boolean
---@return string
function XChar7013:CanRunChaosApproachTask()
    if not self._proxy:CheckActorExist(self._uuid) then
        return false, "角色实例不存在"
    elseif self._proxy:IsNpcDead(self._uuid) then
        return false, "角色已死亡"
    elseif self._proxy:IsNpcBackState(self._uuid) then
        return false, "角色已转为后台"
    elseif self._proxy:GetLocalPlayerNpcId() == self._uuid then
        return false, "角色已转为手操"
    elseif self.AI and not self.AI.Enable then
        return false, "AI总开关已关闭"
    elseif self.AI and not self.AI.FightStateTree.Enable then
        return false, "战斗状态树开关已关闭"
    end
    return true, ""
end

---@param contextId number
function XChar7013:WaitChaosApproachAction(contextId)
    local now = self._proxy:GetNpcTime(self._uuid)
    if not self._chaosApproachWaitingAt then
        -- 动作占用移动时只回收本任务的命令；连续Tick和重复Enter均保留首次等待时间。
        self:ClearChaosApproachTask()
        self._chaosApproachWaitingAt = now
    end
    if now - self._chaosApproachWaitingAt >= CHAOS_APPROACH_ACTION_WAIT_SECONDS then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "等待当前Action退出超时")
        return
    end
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
end

---Boss的XZ用于找地面锚点；实际落点取导航网格高度，不跟随Boss腾空高度。
---@param npc XNpc 本端控制的卡厄斯
---@param selfPos table|userdata
---@param targetPos table|userdata
---@return userdata|nil
function XChar7013:SelectChaosApproachPoint(npc, selfPos, targetPos)
    local nav = IsClient and self._proxy.Level.NavMesh
    if not nav or not nav.IsValid or not npc.IsLocalControl or npc:CheckFlag(ENpcFlag.ForbidMove) then return nil end
    self._chaosApproachPath = self._chaosApproachPath or CS.System.Collections.Generic.List(CS.UnityEngine.Vector3)()
    local path = self._chaosApproachPath

    local function project(x, z, extents)
        local found, point = nav:FindNearestPointOnNavMesh({ x = x, y = selfPos.y, z = z }, extents)
        if found and point and abs(point.y - selfPos.y) <= CHAOS_APPROACH_MAX_FLOOR_DELTA then
            return point
        end
    end

    local function reachable(point)
        -- 用站立高度判关卡空气墙，防止网格烘焙包含墙外地面。
        if npc:CheckObstacleToPoint(1, { x = point.x, y = point.y + 1, z = point.z }) then return false end
        local status = nav:FindPath(selfPos, point, path)
        if status ~= CS.StatusSyncFight.XNavMesh.DtStatus.DT_SUCCESS or path.Count == 0 then return false end
        local last = path[path.Count - 1]
        return ChaosApproachDistanceXZ(last, point) <= CHAOS_APPROACH_ARRIVAL_TOLERANCE
            and abs(last.y - point.y) <= 0.5
    end

    local candidates, visited = {}, {}
    local function collect(point)
        if not point then return end
        local distance = ChaosApproachDistanceXZ(point, targetPos)
        if distance > CHAOS_APPROACH_ATTACK_RANGE then return end
        local key = string.format("%.2f/%.2f/%.2f", point.x, point.y, point.z)
        if visited[key] then return end
        visited[key] = true
        candidates[#candidates + 1] = { point = point, distance = distance, order = #candidates + 1 }
    end

    local anchor = project(targetPos.x, targetPos.z, CHAOS_APPROACH_SAMPLE_EXTENTS)
    if not anchor or ChaosApproachDistanceXZ(anchor, targetPos) > 0.05 or not reachable(anchor) then
        collect(anchor)
        anchor = nil
        -- 投影不到可用点时，采样周围地面，从距Boss投影最近的候选开始验证。
        collect(project(targetPos.x, targetPos.z, { x = 7, y = 2, z = 7 }))
        for _, radius in ipairs(CHAOS_APPROACH_PROJECTION_RADII) do
            for degrees = 0, 315, 45 do
                local angle = rad(degrees)
                collect(project(targetPos.x + radius * cos(angle),
                    targetPos.z + radius * sin(angle), CHAOS_APPROACH_SAMPLE_EXTENTS))
            end
        end
        local blocked, hit = npc:CheckObstacleToPoint(1, { x = targetPos.x, y = selfPos.y + 1, z = targetPos.z })
        if blocked and hit then
            local distance = ChaosApproachDistanceXZ(hit, selfPos)
            if distance > 0.001 then
                local scale = math.min(0.5 / distance, 1)
                collect(project(hit.x + (selfPos.x - hit.x) * scale,
                    hit.z + (selfPos.z - hit.z) * scale, CHAOS_APPROACH_SAMPLE_EXTENTS))
            end
        end
        table.sort(candidates, function(a, b)
            if a.distance == b.distance then return a.order < b.order end
            return a.distance < b.distance
        end)
        for _, candidate in ipairs(candidates) do
            if reachable(candidate.point) then
                anchor = candidate.point
                break
            end
        end
        if not anchor then return nil end
    end

    local dx, dz = selfPos.x - anchor.x, selfPos.z - anchor.z
    local length = sqrt(dx * dx + dz * dz)
    if length < 0.0001 then
        dx, dz, length = 0, 1, 1
    end
    dx, dz = dx / length, dz / length
    local preferred, fallback
    local preferredDistance, fallbackError, fallbackDistance
    local function consider(point)
        if not point or ChaosApproachDistanceXZ(point, targetPos) > CHAOS_APPROACH_ATTACK_RANGE then return end
        local travel = ChaosApproachDistanceXZ(point, selfPos)
        if travel <= CHAOS_APPROACH_ARRIVAL_TOLERANCE then return end
        local error = abs(ChaosApproachDistanceXZ(point, anchor) - CHAOS_APPROACH_DISTANCE)
        if error <= CHAOS_APPROACH_DISTANCE_TOLERANCE then
            if (not preferredDistance or travel < preferredDistance) and reachable(point) then
                preferred, preferredDistance = point, travel
            end
        elseif not preferred and (not fallbackError or error < fallbackError
            or (error == fallbackError and travel < fallbackDistance)) and reachable(point) then
            fallback, fallbackError, fallbackDistance = point, error, travel
        end
    end

    for _, degrees in ipairs(CHAOS_APPROACH_POINT_ANGLES) do
        local angle = rad(degrees)
        local offsetX, offsetZ = dx * cos(angle) - dz * sin(angle), dx * sin(angle) + dz * cos(angle)
        consider(project(anchor.x + offsetX * CHAOS_APPROACH_DISTANCE,
            anchor.z + offsetZ * CHAOS_APPROACH_DISTANCE, CHAOS_APPROACH_SAMPLE_EXTENTS))
    end
    if not preferred then
        for _, candidate in ipairs(candidates) do consider(candidate.point) end
        consider(anchor)
    end
    return preferred or fallback
end

---@return number
function XChar7013:GetChaosApproachCommanderUUID()
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    local controller = npc and npc.Controller
    if not controller then return 0 end
    local function valid(candidate)
        return candidate and candidate.UUID ~= self._uuid and self._proxy:CheckActorExist(candidate.UUID) and candidate.Controller == controller
            and candidate.Level == level and candidate.Template.Kind == CHAOS_APPROACH_COMMANDER_KIND
            and not candidate.IsDead and not self._proxy:IsNpcBackState(candidate.UUID)
    end
    -- 按同编队Kind筛选，PT切主控后仍能找到本人指挥官，不绑定角色模板ID。
    local commander = controller.PlayerSelfNpc
    if valid(commander) then return commander.UUID end
    local team = controller:GetTeamPlayerNpcList()
    for index = 0, team.Count - 1 do
        local candidate = team[index]
        if valid(candidate) then return candidate.UUID end
    end
    return 0
end

---@return userdata|nil
function XChar7013:SelectChaosCommanderWaitPoint(npc, selfPos, commanderPos)
    local nav = IsClient and self._proxy.Level.NavMesh
    if not nav or not nav.IsValid or not npc.IsLocalControl or npc:CheckFlag(ENpcFlag.ForbidMove) then return nil end
    self._chaosApproachPath = self._chaosApproachPath or CS.System.Collections.Generic.List(CS.UnityEngine.Vector3)()
    local path = self._chaosApproachPath
    local candidates, visited = {}, {}
    local function collect(x, z)
        local found, point = nav:FindNearestPointOnNavMesh({ x = x, y = selfPos.y, z = z }, CHAOS_APPROACH_SAMPLE_EXTENTS)
        if not found or not point or abs(point.y - selfPos.y) > CHAOS_APPROACH_MAX_FLOOR_DELTA
            or ChaosApproachDistanceXZ(point, commanderPos) > CHAOS_APPROACH_COMMANDER_RANGE then return end
        local key = string.format("%.2f/%.2f/%.2f", point.x, point.y, point.z)
        if visited[key] then return end
        visited[key] = true
        candidates[#candidates + 1] = { point = point, distance = ChaosApproachDistanceXZ(point, selfPos), order = #candidates + 1 }
    end
    local dx, dz = selfPos.x - commanderPos.x, selfPos.z - commanderPos.z
    local length = sqrt(dx * dx + dz * dz)
    if length < 0.0001 then dx, dz, length = 0, 1, 1 end
    dx, dz = dx / length, dz / length
    -- 把当前点纳入候选，已在3米范围内不再反复换点；圆周留0.25米到达余量。
    if length <= CHAOS_APPROACH_COMMANDER_RANGE then collect(selfPos.x, selfPos.z) end
    for _, radius in ipairs(CHAOS_APPROACH_COMMANDER_RADII) do
        for _, degrees in ipairs(CHAOS_APPROACH_POINT_ANGLES) do
            local angle = rad(degrees)
            local offsetX, offsetZ = dx * cos(angle) - dz * sin(angle), dx * sin(angle) + dz * cos(angle)
            collect(commanderPos.x + radius * offsetX, commanderPos.z + radius * offsetZ)
        end
    end
    collect(commanderPos.x, commanderPos.z)
    table.sort(candidates, function(a, b)
        if a.distance == b.distance then return a.order < b.order end
        return a.distance < b.distance
    end)
    for _, candidate in ipairs(candidates) do
        local point = candidate.point
        if not npc:CheckObstacleToPoint(1, { x = point.x, y = point.y + 1, z = point.z }) then
            local status = nav:FindPath(selfPos, point, path)
            if status == CS.StatusSyncFight.XNavMesh.DtStatus.DT_SUCCESS and path.Count > 0 then
                local last = path[path.Count - 1]
                if ChaosApproachDistanceXZ(last, point) <= CHAOS_APPROACH_ARRIVAL_TOLERANCE and abs(last.y - point.y) <= 0.5 then
                    return point
                end
            end
        end
    end
    return nil
end

---@return userdata|nil, number|nil, table|nil, string|nil
function XChar7013:SelectChaosApproachDestination(npc, selfPos, targetPos)
    local point = npc and self:SelectChaosApproachPoint(npc, selfPos, targetPos)
    if point then return point end
    local commanderUUID = npc and self:GetChaosApproachCommanderUUID() or 0
    if commanderUUID == 0 then return nil end
    local commanderPos = self._proxy:GetNpcPosition(commanderUUID)
    -- 等待每0.5秒回Root重选，这里同时约束首次Enter及正常接近失效后的回退。
    if ChaosApproachDistanceXZ(selfPos, commanderPos) <= CHAOS_APPROACH_COMMANDER_FOLLOW_DISTANCE then
        return nil, commanderUUID, commanderPos, "距指挥官不超过5米，继续等待"
    end
    point = self:SelectChaosCommanderWaitPoint(npc, selfPos, commanderPos)
    return point, commanderUUID, commanderPos
end

---@param contextId number
function XChar7013:BeginChaosApproachTask(contextId)
    if self:HandleChaosApproachBackstage(contextId) then return end
    self:SetChaosApproachNoPoint(false)
    if self:PauseChaosApproachForBuff() then
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
        return
    end
    local canRun, reason = self:CanRunChaosApproachTask()
    if not canRun then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, reason)
        return
    end
    -- 检查整个CurrentSkillAction是否退出，不读取CastTime，也不提前中断动作。
    if self._proxy:TryGetNpcSkillLifecycle(self._uuid) then
        self:WaitChaosApproachAction(contextId)
        return
    end
    self:ClearChaosApproachTask()
    if self._proxy:CheckNpcOnAir(self._uuid) then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "角色仍在空中，不能开始移动")
        return
    end
    local targetUUID = self:GetChaosApproachTargetUUID()
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid
        or not self._proxy:CheckActorExist(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "目标不存在或已死亡")
        return
    end
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(targetUUID)
    if ChaosApproachDistanceXZ(selfPos, targetPos) <= CHAOS_APPROACH_ATTACK_RANGE then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Succeeded, "已进入目标平面技能范围")
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local point, commanderUUID, commanderPos, waitReason = self:SelectChaosApproachDestination(npc, selfPos, targetPos)
    if point and commanderUUID and ChaosApproachDistanceXZ(selfPos, point) <= CHAOS_APPROACH_ARRIVAL_TOLERANCE
        and abs(selfPos.y - point.y) <= 0.5 then
        self:FinishChaosApproachWithoutPoint(contextId, "已在指挥官附近的合法等待点")
        return
    end
    if not point or not npc:NavigateToNoSync(point, CS.StatusSyncFight.ENpcMoveType.Run) then
        self:FinishChaosApproachWithoutPoint(contextId, waitReason or "没有可达的地面选点")
        return
    end
    local now = self._proxy:GetNpcTime(self._uuid)
    self._chaosApproachTask = {
        TargetUUID = targetUUID, Point = point,
        TargetPosition = { x = targetPos.x, z = targetPos.z },
        CommanderUUID = commanderUUID,
        CommanderPosition = commanderPos and { x = commanderPos.x, z = commanderPos.z },
        ProgressPosition = { x = selfPos.x, y = selfPos.y, z = selfPos.z },
        StartedAt = now, LastProgressAt = now, MoveIssued = true,
    }
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
end

---@param contextId number
function XChar7013:TickChaosApproachTask(contextId)
    if self:HandleChaosApproachBackstage(contextId) then return end
    if self:PauseChaosApproachForBuff() then
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
        return
    end
    local task = self._chaosApproachTask
    local canRun, reason = self:CanRunChaosApproachTask()
    if not canRun then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, reason)
        return
    end
    if self._proxy:TryGetNpcSkillLifecycle(self._uuid) then
        self:WaitChaosApproachAction(contextId)
        return
    end
    if self._proxy:CheckNpcOnAir(self._uuid) then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "角色仍在空中，不能继续移动")
        return
    end
    if not task then
        -- 树恢复/重新获得控制后，Enter不一定重放；按当前状态重新开始，不复用旧contextId。
        self:BeginChaosApproachTask(contextId)
        return
    end
    local targetUUID = self:GetChaosApproachTargetUUID()
    if targetUUID ~= task.TargetUUID or not self._proxy:CheckActorExist(task.TargetUUID)
        or self._proxy:IsNpcDead(task.TargetUUID) then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "目标丢失或已更换")
        return
    end
    local now = self._proxy:GetNpcTime(self._uuid)
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(task.TargetUUID)
    if task.CommanderUUID then
        if self:GetChaosApproachCommanderUUID() ~= task.CommanderUUID then
            self:FinishChaosApproachWithoutPoint(contextId, "等待点指挥官已不可用")
            return
        end
    end
    local inDistance = ChaosApproachDistanceXZ(selfPos, targetPos) <= CHAOS_APPROACH_ATTACK_RANGE
    local reached = ChaosApproachDistanceXZ(selfPos, task.Point) <= CHAOS_APPROACH_ARRIVAL_TOLERANCE
        and abs(selfPos.y - task.Point.y) <= 0.5
    -- 回指挥官时固定本轮P点；到点即等待，指挥官的位置变化由下一轮判断。
    if task.CommanderUUID and reached then
        self:FinishChaosApproachWithoutPoint(contextId, "已到达指挥官附近等待点")
        return
    elseif not task.CommanderUUID and inDistance and reached then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Succeeded, "已到达选点")
        return
    end
    if now - task.StartedAt >= CHAOS_APPROACH_TIMEOUT_SECONDS then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "本次接近超时，返回重选")
        return
    end
    if ChaosApproachDistanceXZ(selfPos, task.ProgressPosition) >= 0.1 then
        task.ProgressPosition = { x = selfPos.x, y = selfPos.y, z = selfPos.z }
        task.LastProgressAt = now
    elseif now - task.LastProgressAt >= CHAOS_APPROACH_STUCK_SECONDS then
        self:FinishChaosApproachTask(contextId, EStateTreeRunStatus.Failed, "持续受阻，返回重选")
        return
    end
    if not task.CommanderUUID and (ChaosApproachDistanceXZ(targetPos, task.TargetPosition) >= CHAOS_APPROACH_TARGET_REFRESH_DISTANCE
        or (reached and not inDistance)) then
        local npc = self._proxy.Level:GetActor(self._uuid)
        local point, commanderUUID, nextCommanderPos, waitReason = self:SelectChaosApproachDestination(npc, selfPos, targetPos)
        if point and commanderUUID and ChaosApproachDistanceXZ(selfPos, point) <= CHAOS_APPROACH_ARRIVAL_TOLERANCE
            and abs(selfPos.y - point.y) <= 0.5 then
            task.Point = point
            self:FinishChaosApproachWithoutPoint(contextId, "已在指挥官附近的合法等待点")
            return
        end
        if not point or not npc:NavigateToNoSync(point, CS.StatusSyncFight.ENpcMoveType.Run) then
            self:FinishChaosApproachWithoutPoint(contextId, waitReason or "目标移动后没有可达的地面选点")
            return
        end
        task.Point = point
        task.TargetPosition = { x = targetPos.x, z = targetPos.z }
        task.CommanderUUID = commanderUUID
        task.CommanderPosition = nextCommanderPos and { x = nextCommanderPos.x, z = nextCommanderPos.z }
    end
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
end

-- 只在原生Idle下调整待机子状态，移动收尾、受击和技能仍由原状态机完成。
function XChar7013:UpdateChaosWaitFightIdle()
    if not IsClient or not self:CanRunChaosApproachTask()
        or self._proxy:GetCharState(self._uuid) ~= Stay
        or self._proxy:CheckBuffByKind(self._uuid, CHAOS_STATE_TREE_PAUSE_BUFF)
        or self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        or self._proxy:CheckNpcOnAir(self._uuid) then
        return
    end
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or npc.HasAbnormalFlag or npc.IsInThrow then return end

    local fsm, animator = npc.FSMComponent, npc.AnimatorComponent
    if not fsm or not animator or not fsm:IsActionState(CS.StatusSyncFight.ENpcAction.Idle) then return end
    local idle = fsm.IdleFSM
    local fightIdle = CS.StatusSyncFight.ENpcIdleType.FightIdle
    local hasFightThreat = npc.FightTarget ~= nil or (npc.IdleUseThreatMechanics and npc.FightThreatSign)
    if not idle or not hasFightThreat then return end
    local animation = idle:GetAnimName(fightIdle, nil)
    if not animation or not animator:HasState(animation) then return end
    if not fsm:IsIdleState(fightIdle) or animator.CurAnimation ~= animation then
        idle:Switch(fightIdle, true)
    end
end

function XChar7013:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then return end
    if eventName == "ChaosApproachEnter" then
        self:BeginChaosApproachTask(contextId)
    elseif eventName == "ChaosApproachTick" then
        self:TickChaosApproachTask(contextId)
    elseif eventName == "ChaosApproachExit" or eventName == "ChaosApproachCompleted" then
        self:ClearChaosApproachTask()
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
    elseif eventName == "ChaosWaitEnter" or eventName == "ChaosWaitTick" then
        if eventName == "ChaosWaitEnter" then
            -- 过渡已消费选点结果，避免此标记进入下一轮。
            self:SetChaosApproachNoPoint(false)
        end
        self:UpdateChaosWaitFightIdle()
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
    else
        Base.StateTreeTask(self, npcUUID, contextId, eventName)
    end
end

function XChar7013:OnAiDisable(npcUUID, source, reason)
    Base.OnAiDisable(self, npcUUID, source, reason)
    if npcUUID == self._uuid then self:ClearChaosApproachTask() end
end

function XChar7013:OnAiReset(npcUUID, source, reason)
    Base.OnAiReset(self, npcUUID, source, reason)
    if npcUUID == self._uuid then self:ClearChaosApproachTask() end
end

---方向Buff为普通标记；生命周期严格跟随动作托管的7013975，不跨窗口保留。
function XChar7013:ClearChaosSpecialAttackDirectionBuffs()
    if not self._proxy:CheckActorExist(self._uuid) then
        return
    end
    for _, buffId in ipairs(CHAOS_SPECIAL_ATTACK_DIRECTION_BUFFS) do
        if self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

---不要求按住普攻：点击和预输入也消费当前方向资格，而不是靠Lua主动施放来绕过条件。
function XChar7013:RefreshChaosSpecialAttackDirectionBuff()
    if not self._proxy:CheckActorExist(self._uuid) then
        return
    end
    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) then
        self:ClearChaosSpecialAttackDirectionBuffs()
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, CHAOS_SPECIAL_ATTACK_WINDOW_BUFF) then
        self:ClearChaosSpecialAttackDirectionBuffs()
        return
    end

    -- 有效玩家上下文下false表示零输入；有前后输入(x=0,y非0)不归入中间。
    local hasInput, axis = self._proxy:TryGetQueryStickAxisWithoutCamera()
    local axisX = hasInput and axis and axis.x or 0
    local axisY = hasInput and axis and axis.y or 0
    local directionBuffId = nil
    local targetActionId = nil
    if not hasInput or (axisX == 0 and axisY == 0) then
        directionBuffId = CHAOS_SPECIAL_ATTACK_CENTER_BUFF
        targetActionId = CHAOS_SPECIAL_ATTACK_CENTER_ACTION_ID
    elseif axisX < 0 then
        directionBuffId = CHAOS_SPECIAL_ATTACK_LEFT_BUFF
        targetActionId = CHAOS_SPECIAL_ATTACK_LEFT_ACTION_ID
    elseif axisX > 0 then
        directionBuffId = CHAOS_SPECIAL_ATTACK_RIGHT_BUFF
        targetActionId = CHAOS_SPECIAL_ATTACK_RIGHT_ACTION_ID
    end

    -- 仅在方向改变、Buff被外部移除或初次进入窗口时添加；不每帧重建实例。
    for _, buffId in ipairs(CHAOS_SPECIAL_ATTACK_DIRECTION_BUFFS) do
        if buffId ~= directionBuffId and self._proxy:CheckBuffByKind(self._uuid, buffId) then
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
    if directionBuffId and not self._proxy:CheckBuffByKind(self._uuid, directionBuffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, directionBuffId, 1)
    end
    return targetActionId
end

---保留原先普攻4长按自动派生；正常Cast仍检查目标NPC条件及来源Timing14。
function XChar7013:UpdateChaosSpecialAttackInput()
    local targetActionId = self:RefreshChaosSpecialAttackDirectionBuff()
    if not targetActionId or not self._proxy:IsKeyHold(ENpcOperationKey.Attack)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_SPECIAL_ATTACK_SOURCE_ACTION_ID) then
        return
    end
    self._proxy:CastAction(self._uuid, targetActionId)
end

---7013704 的 LinkCoreSkill 帧到达时，只有本地玩家仍按住普攻才派生 7013705。
---保持普通 CastAction：目标 Action 自身的可释放条件、死亡与中断裁决仍由底层处理。
function XChar7013:TryCastChaosTier2Core2(skillActionId)
    if skillActionId ~= CHAOS_TIER2_CORE1_ACTION_ID
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid
        or self._proxy:IsNpcBackState(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_TIER2_CORE1_ACTION_ID)
        or not self._proxy:IsKeyHold(ENpcOperationKey.Attack) then
        return
    end

    self._proxy:CastAction(self._uuid, CHAOS_TIER2_CORE2_ACTION_ID)
end

function XChar7013:ClearChaosTier2CoreFx(recoverOwnedMissiles)
    local state = self._chaosTier2CoreFx
    -- 先解除持有，避免销毁子弹的同步回调再次操作同一个实例。
    self._chaosTier2CoreFx = nil
    local shouldRecover = recoverOwnedMissiles
    if state and state.missileUuid and self._proxy:CheckActorExist(state.missileUuid) then
        local ok, removed = pcall(self._proxy.DestroyMissileByUUID, self._proxy, state.missileUuid)
        if not ok then
            XLog.Warning("[ChaosTier2CoreFx] 回收表现弹异常: " .. tostring(removed))
        end
        shouldRecover = shouldRecover or not ok or not removed
    end
    if shouldRecover then
        -- 精确UUID不可用或重初始化时才兜底；该接口只删除自身Children里的同模板。
        local ok, err = pcall(self._proxy.RemoveCurrentNpcMissileByTemplateId,
            self._proxy, CHAOS_TIER2_CORE_FX_MISSILE_ID)
        if not ok then XLog.Warning("[ChaosTier2CoreFx] 自身表现弹兜底回收异常: " .. tostring(err)) end
    end
end

function XChar7013:StartChaosTier2CoreFx(skillActionId)
    if skillActionId ~= CHAOS_TIER2_CORE1_ACTION_ID
        or not self._proxy:CheckActorExist(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:IsNpcBackState(self._uuid)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_TIER2_CORE1_ACTION_ID) then
        return
    end
    -- 同次起手事件重复派发不能叠加第二枚表现弹。
    if self._chaosTier2CoreFx then return end
    self:ClearChaosTier2CoreFx(true)
    local ok, launched, missileUuid = pcall(self._proxy.LaunchMissile, self._proxy,
        self._uuid, self._uuid, CHAOS_TIER2_CORE_FX_MISSILE_ID, CHAOS_TIER2_CORE_FX_MISSILE_ID, 1)
    if not ok or not launched or not missileUuid or missileUuid <= 0 then
        XLog.Warning("[ChaosTier2CoreFx] 701370410创建失败，请核对运行中的子弹/发射模板: "
            .. tostring(ok and missileUuid or launched))
        self:ClearChaosTier2CoreFx(true)
        return
    end
    self._chaosTier2CoreFx = {
        missileUuid = missileUuid,
        checkAt = self._proxy:GetFightTime() + CHAOS_TIER2_CORE_FX_CHECK_DELAY,
        checked = false,
        pendingFirstExit = false,
    }
end

function XChar7013:UpdateChaosTier2CoreFx()
    local state = self._chaosTier2CoreFx
    if not state then return end
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:IsNpcBackState(self._uuid) then
        self:ClearChaosTier2CoreFx()
        return
    end
    if not self._proxy:CheckActorExist(state.missileUuid) then
        -- 模板5秒自然寿命或外部回收已完成，不再把不存在的UUID当活跃表现。
        self._chaosTier2CoreFx = nil
        return
    end
    local inSecondAction = self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_TIER2_CORE2_ACTION_ID)
    if state.pendingFirstExit then
        -- 普通CastAction派生也会先Abort首段；等切技栈结束后核真实的新Action。
        if not inSecondAction then
            self:ClearChaosTier2CoreFx()
            return
        end
        state.pendingFirstExit = false
    end
    if not state.checked and self._proxy:GetFightTime() >= state.checkAt then
        state.checked = true
        -- 源114072为PrefixRoot一次检查。DLC CheckCanCastSkill不检查当前Action完成，
        -- 不可用它在第二段尚未结束时误删；已承接第二段由退出回调兜底清理。
        if not inSecondAction then self:ClearChaosTier2CoreFx() end
    end
end

function XChar7013:ClearChaosAttackCameraBranch()
    self._isChaosAttackCameraActive = false
    self._chaosAttackCameraTargetUuid = nil
    self._chaosAttackCameraBranchBuff = nil
    if not self._uuid or not self._proxy:CheckNpc(self._uuid) then
        return
    end
    for _, kind in ipairs({ CHAOS_ATTACK_CAMERA_LEFT_BUFF, CHAOS_ATTACK_CAMERA_RIGHT_BUFF }) do
        if self._proxy:CheckBuffByKind(self._uuid, kind) then
            self._proxy:RemoveBuff(self._uuid, kind)
        end
    end
end

function XChar7013:ClearChaosSpecialAttackLink()
    local linkId = self._chaosSpecialAttackLinkId
    self._chaosSpecialAttackLinkId = nil -- 先解除所有权，重复清理或同步回调不重复删除。
    if linkId and linkId > 0 then
        self._proxy:RemoveLink(self._uuid, linkId)
    end
end

---双点Link没有缺骨骼回落；只检查实际渲染挂点，不以零坐标判断是否存在。
function XChar7013:HasChaosSpecialAttackLinkJoint(npcUuid, jointName)
    if not npcUuid or npcUuid == 0 then return false end
    local ok, hasJoint = pcall(function()
        local level = self._proxy.Level
        if not level then return false end
        local npc = level:GetActor(npcUuid)
        if not npc then return false end
        local joint = npc:GetJointTransform(jointName, true)
        return joint ~= nil and joint.gameObject ~= nil
    end)
    return ok and hasJoint == true
end

function XChar7013:CreateChaosSpecialAttackLink()
    self:ClearChaosSpecialAttackLink()

    local targetJoint = CHAOS_SPECIAL_ATTACK_LINK_TARGET_JOINT
    local effectName = CHAOS_SPECIAL_ATTACK_LINK_EFFECT
    local isSpecialAttack = self._proxy:CheckNpcCurrentAction(self._uuid, 7013007)
        or self._proxy:CheckNpcCurrentAction(self._uuid, 7013008)
        or self._proxy:CheckNpcCurrentAction(self._uuid, 7013009)
    local targetUuid
    if isSpecialAttack then
        -- 新技能系统的目标在动作UnifiedTarget中；旧Npc.FightTarget可能始终为空。
        -- 只取本次动作保存的目标，不用旧目标/全局锁定/搜索结果兜底串线。
        local level = self._proxy.Level
        local npc = level and level:GetActor(self._uuid)
        local action = npc and npc.SkillActionComponent and npc.SkillActionComponent.CurrentSkillAction
        if not action or not CHAOS_SPECIAL_ATTACK_LINK_ACTIONS[action.Id] then return end
        local target = action.TargetActor
        targetUuid = target and target.UUID
    else
        targetUuid = self._proxy:GetFightTargetId(self._uuid)
    end
    if not targetUuid or targetUuid == 0 or not self._proxy:CheckNpc(targetUuid) or self._proxy:IsNpcDead(targetUuid) then
        return
    end
    if isSpecialAttack then
        if targetUuid == self._uuid then return end
        targetJoint = CHAOS_SPECIAL_ATTACK_MAINLINE_LINK_TARGET_JOINT
        effectName = CHAOS_SPECIAL_ATTACK_MAINLINE_LINK_EFFECT
        if not self:HasChaosSpecialAttackLinkJoint(self._uuid, CHAOS_SPECIAL_ATTACK_LINK_SELF_JOINT)
            or not self:HasChaosSpecialAttackLinkJoint(targetUuid, targetJoint) then
            XLog.Warning("[ChaosSpecialAttack] 跳过红线：角色右手或目标Bip001挂点缺失/尚未加载，target=" .. tostring(targetUuid))
            return
        end
    end

    local linkId = self._proxy:AddLink(
        self._uuid,
        self._uuid,
        targetUuid,
        CHAOS_SPECIAL_ATTACK_LINK_SELF_JOINT,
        targetJoint,
        effectName,
        true
    )
    if linkId and linkId > 0 then
        self._chaosSpecialAttackLinkId = linkId
    end
end

function XChar7013:ClearChaosBlueFirstLink()
    local linkId = self._chaosBlueFirstLinkId
    self._chaosBlueFirstLinkId = nil
    if linkId and linkId > 0 then
        self._proxy:RemoveLink(self._uuid, linkId)
    end
end

---资源寿命结束或有效目标不足两个时，C#会回收曲线；Lua只剔除已回收的ID。
function XChar7013:PruneChaosBlueCurveLinks()
    local linkIds = self._chaosBlueCurveLinkIds
    if not linkIds then return end
    for index = #linkIds, 1, -1 do
        if not self._proxy:CheckLink(linkIds[index]) then
            table.remove(linkIds, index)
        end
    end
    if #linkIds == 0 then self._chaosBlueCurveLinkIds = nil end
end

---中断／换出／死亡／Terminate完整清理；正常动作结束和0.65秒事件只清首线。
function XChar7013:ClearChaosBlue3Links()
    self:ClearChaosBlueFirstLink()
    if self._chaosBlueCurveLinkIds then
        for _, linkId in ipairs(self._chaosBlueCurveLinkIds) do
            self._proxy:RemoveLink(self._uuid, linkId)
        end
    end
    self._chaosBlueCurveLinkIds = nil
end

---补主线行为免疫资格；OnlyBehaviorByMaster未接通，不以NPC模板特判代替。
function XChar7013:IsChaosBlueLinkTargetValid(targetUuid, launcherCamp)
    if not targetUuid or targetUuid == 0 or targetUuid == self._uuid
        or not self._proxy:CheckNpc(targetUuid) or self._proxy:IsNpcDead(targetUuid) then
        return false
    end
    if self._proxy:CheckNpcFlagOptimise(targetUuid, CHAOS_BLUE_LINK_BEHAVIOR_IMMUNE_FLAG) then
        return false
    end
    for _, config in ipairs(CHAOS_BLUE_LINK_CAMP_IMMUNE_FLAGS) do
        -- Camp是位掩码；不依赖额外bit库，兼容Lua53和LuaJIT。
        if math.floor(launcherCamp / config.camp) % 2 == 1
            and self._proxy:CheckNpcFlagOptimise(targetUuid, config.flag) then
            return false
        end
    end
    return true
end

---保留原生范围/角度/后台/Kind筛选；剔除免疫目标后必须重算最近连锁，而非只删旧8项。
function XChar7013:GetChaosBlueLinkTargets()
    if not self._proxy:CheckNpc(self._uuid) then return {} end
    local launcherCamp = self._proxy:GetNpcCamp(self._uuid)
    local npcList = self._proxy:DoGetChainNpcList(self._uuid, 2, 120, nil, nil,
        CHAOS_BLUE_LINK_MAX_COUNT, CHAOS_BLUE_LINK_MAX_DISTANCE) or {}
    local targets = {}
    local needsRebuild = false
    for _, targetUuid in ipairs(npcList) do
        if self:IsChaosBlueLinkTargetValid(targetUuid, launcherCamp) then
            targets[#targets + 1] = targetUuid
        else
            needsRebuild = true
        end
    end
    -- 原生前8项全部合格时，资格过滤不会改变这8项的贪心连锁结果。
    if not needsRebuild then return targets end

    local allNpcs = self._proxy:GetNpcList() or {}
    if #allNpcs == 0 then return {} end
    local fullList = self._proxy:DoGetChainNpcList(self._uuid, 2, 120, nil, nil,
        #allNpcs, CHAOS_BLUE_LINK_MAX_DISTANCE) or {}
    local inRange = {}
    for _, targetUuid in ipairs(fullList) do inRange[targetUuid] = true end
    local candidates = {}
    -- 全量原生结果只作为范围集合；恢复Npc原遍历顺序以保留等距时的先遇到者。
    for _, targetUuid in ipairs(allNpcs) do
        if inRange[targetUuid] and self:IsChaosBlueLinkTargetValid(targetUuid, launcherCamp) then
            candidates[#candidates + 1] = {
                uuid = targetUuid,
                position = self._proxy:GetNpcPosition(targetUuid),
            }
        end
    end
    targets = {}
    local currentPosition = self._proxy:GetNpcPosition(self._uuid)
    for _ = 1, CHAOS_BLUE_LINK_MAX_COUNT do
        local nearestIndex
        local nearestDistanceSqr = math.huge
        for index, candidate in ipairs(candidates) do
            local dx = candidate.position.x - currentPosition.x
            local dz = candidate.position.z - currentPosition.z
            local distanceSqr = dx * dx + dz * dz
            if distanceSqr < nearestDistanceSqr then
                nearestIndex = index
                nearestDistanceSqr = distanceSqr
            end
        end
        if not nearestIndex then break end
        local nearest = table.remove(candidates, nearestIndex)
        targets[#targets + 1] = nearest.uuid
        currentPosition = nearest.position
    end
    return targets
end

---旧双点首线没有缺挂点回落；只读目标实际模型，缺失/未加载时跳过首线。
function XChar7013:HasChaosBlueFirstLinkTargetJoint(targetUuid)
    if not targetUuid or targetUuid == 0 then return false end
    local ok, hasJoint = pcall(function()
        local level = self._proxy.Level
        if not level then return false end
        local target = level:GetActor(targetUuid)
        if not target then return false end
        local joint = target:GetJointTransform(CHAOS_BLUE3_LINK_TARGET_JOINT, true)
        -- 访问GameObject也排除已销毁的Unity对象；异常只让首线失败，不阻断曲线。
        return joint ~= nil and joint.gameObject ~= nil
    end)
    return ok and hasJoint == true
end

---蓝1/2/3在表侧MosterLink时取连锁目标；120按当前Proxy的正面最大偏角参数传入。
---保留主干连锁顺序；无目标或单目标发备用表现弹，多目标创建首线和独立自然寿命曲线。
function XChar7013:CreateChaosBlue3Links(skillActionId)
    if not CHAOS_BLUE_LINK_ACTIONS[skillActionId] then
        return
    end
    self:ClearChaosBlueFirstLink()
    self:PruneChaosBlueCurveLinks()

    local npcList = self:GetChaosBlueLinkTargets()
    -- 显式构造List<int>，避免依赖LuaTable到C#泛型列表的隐式转换。
    local targets = CS.System.Collections.Generic['List`1[System.Int32]']()
    for _, targetUuid in ipairs(npcList) do
        targets:Add(targetUuid)
    end
    if targets.Count <= 1 then
        -- 复用11002815备用表现弹，无目标也以自身为参照；3秒寿命和既有清理策略不变。
        self._proxy:LaunchMissile(self._uuid, self._uuid,
            CHAOS_BLUE_SINGLE_TARGET_MISSILE_ID, CHAOS_BLUE_SINGLE_TARGET_MISSILE_ID, 1)
        return
    end

    if self:HasChaosBlueFirstLinkTargetJoint(targets[0]) then
        local firstLinkId = self._proxy:AddLink(
            self._uuid,
            self._uuid,
            targets[0],
            CHAOS_BLUE3_LINK_SELF_JOINT,
            CHAOS_BLUE3_LINK_TARGET_JOINT,
            CHAOS_BLUE3_FIRST_LINK_EFFECT,
            true
        )
        if firstLinkId and firstLinkId > 0 then
            self._chaosBlueFirstLinkId = firstLinkId
        end
    end

    local curveLinkId = self._proxy:DoAddParagraphsCurveEffect(self._uuid,
        CHAOS_BLUE3_CHAIN_LINK_EFFECT, CHAOS_BLUE_LINK_CURVATURE, targets,
        CHAOS_BLUE3_LINK_TARGET_JOINT, CHAOS_BLUE_LINK_ROOT_HEIGHT, self._uuid)
    if curveLinkId and curveLinkId > 0 then
        self._chaosBlueCurveLinkIds = self._chaosBlueCurveLinkIds or {}
        table.insert(self._chaosBlueCurveLinkIds, curveLinkId)
    end
end

function XChar7013:IsChaosAttackCameraTargetValid(targetUuid)
    return targetUuid and targetUuid ~= 0 and targetUuid ~= self._uuid
        and self._proxy:CheckNpc(targetUuid) and not self._proxy:IsNpcDead(targetUuid)
end

function XChar7013:RefreshChaosAttackCameraBranch(targetUuid)
    -- Before 回调的目标尚未写进 Action；起手优先使用回调参数，后续逐帧读取战斗目标。
    if not self:IsChaosAttackCameraTargetValid(targetUuid) then
        targetUuid = self._proxy:GetFightTargetId(self._uuid)
    end
    if not self:IsChaosAttackCameraTargetValid(targetUuid) then
        targetUuid = self._chaosAttackCameraTargetUuid
    end
    if not self:IsChaosAttackCameraTargetValid(targetUuid) then
        local _, lockTargetUuid = self._proxy:GetLockTarget()
        targetUuid = lockTargetUuid
    end

    local branchBuff = self._chaosAttackCameraBranchBuff
    if self:IsChaosAttackCameraTargetValid(targetUuid) then
        local selfPosition = self._proxy:GetNpcPosition(self._uuid)
        local targetPosition = self._proxy:GetNpcPosition(targetUuid)
        local cameraForward = self._proxy:GetCameraForwardDir()
        if selfPosition and targetPosition and cameraForward then
            local axisX = selfPosition.x - targetPosition.x
            local axisZ = selfPosition.z - targetPosition.z
            local cameraX, cameraZ = cameraForward.x, cameraForward.z
            if axisX * axisX + axisZ * axisZ > 0.000001
                and cameraX * cameraX + cameraZ * cameraZ > 0.000001 then
                -- 主线轴是“目标→自身”，yaw 从 +Z 向 +X 增长。
                -- sin(cameraYaw-axisYaw)<0 对应 180～360（象限3/2）；正好180也属左分支。
                local cross = cameraX * axisZ - cameraZ * axisX
                local dot = cameraX * axisX + cameraZ * axisZ
                if cross < 0 or (cross == 0 and dot < 0) then
                    branchBuff = CHAOS_ATTACK_CAMERA_LEFT_BUFF
                else
                    branchBuff = CHAOS_ATTACK_CAMERA_RIGHT_BUFF
                end
                self._chaosAttackCameraTargetUuid = targetUuid
            end
        end
    end
    -- 无有效目标/平面方向时，不凭默认角度0制造分支；已有采样仅在本次动作内保留。
    if not branchBuff then
        return
    end

    local otherBuff = branchBuff == CHAOS_ATTACK_CAMERA_LEFT_BUFF
        and CHAOS_ATTACK_CAMERA_RIGHT_BUFF or CHAOS_ATTACK_CAMERA_LEFT_BUFF
    if self._proxy:CheckBuffByKind(self._uuid, otherBuff) then
        self._proxy:RemoveBuff(self._uuid, otherBuff)
    end
    if not self._proxy:CheckBuffByKind(self._uuid, branchBuff) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, branchBuff, 1, 0, 1)
        -- 模板未导出/未重载时只尝试一次，避免每帧重复报错；下一次攻核心再尝试。
        if not self._proxy:CheckBuffByKind(self._uuid, branchBuff) then
            self:ClearChaosAttackCameraBranch()
            return
        end
    end
    self._chaosAttackCameraBranchBuff = branchBuff
end

function XChar7013:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid then
        -- 新动作只清上一轮演出，保留预创建小卡；显示由有效0秒帧事件提交。
        self:ClearChaosSixWingAvatar()
        if skillActionId == CHAOS_TIER2_CORE1_ACTION_ID then
            self:ClearChaosTier2CoreFx(true)
        elseif skillActionId == CHAOS_TIER2_CORE2_ACTION_ID then
            if self._chaosTier2CoreFx then self._chaosTier2CoreFx.pendingFirstExit = false end
        elseif self._chaosTier2CoreFx then
            self:ClearChaosTier2CoreFx()
        end
    end
    self:TryConsumeChaosTwoWingFirstBall3(skillActionId, launcherId)
    self:CaptureChaosSixWingBallConsume(skillActionId, launcherId)
    self:BeginChaosYellowCombo(skillActionId, launcherId)

    -- 二阶大招起手同步清领域与灵魂；一阶大招、普通动作及换人保留灵魂。
    if launcherId == self._uuid and skillActionId == CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        self:ClearChaosDoppelganger()
    end

    if launcherId ~= self._uuid or not CHAOS_CORE_CAMERA_ACTIONS[skillActionId] then
        return
    end
    self:ClearChaosAttackCameraBranch()
    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 基类已注册 Before；此回调同步发生在 RunKeyframe(0) 之前，不能改用 After。
    self._isChaosAttackCameraActive = true
    self:RefreshChaosAttackCameraBranch(targetId)
end

function XChar7013:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid and skillActionId == CHAOS_SIX_WING_CORE_ACTION_ID then
        -- After仅在起手已提交后派发；保留本轮锁存，不能调用会重置会话的Clear。
        self._chaosSixWingCoreLowEnergySeen = true
        if self._proxy:CheckActorExist(self._uuid)
            and self._proxy:CheckBuffByKind(self._uuid, CHAOS_SIX_WING_CORE_READY_BUFF) then
            self._proxy:RemoveBuff(self._uuid, CHAOS_SIX_WING_CORE_READY_BUFF)
        end
    end
    self:TryAccumulateChaosSixWingBall(skillActionId, launcherId)
    self:FinishChaosYellowCombo(skillActionId, launcherId, targetId)
    self:BeginChaosSpecialBallCombo(skillActionId, launcherId)
end

-- 只控制战斗树，不关闭AI总开关或角色脚本，也不重置黑板/中断当前技能。
---@param enabled boolean
---@param ensureBackstageDisabled boolean|nil 后台树仍在运行时补发关闭意图。
---@return boolean accepted 本角色开启意图已接入组件，实际运行由多来源仲裁决定。
function XChar7013:SetChaosStateTreeEnabled(enabled, ensureBackstageDisabled)
    local proxy = self._proxy
    if not proxy:CheckActorExist(self._uuid) then
        return false
    end
    local npc = proxy.Level:GetActor(self._uuid)
    if not npc.IsLocalControl then
        return false
    end
    local ai = npc.AIComponent
    local tree = npc.StateTreeComponent
    if enabled and not tree then
        return false
    end
    if ai then
        -- 只在意图变化或组件重建时同步，避免每帧重复发AI控制消息。
        -- 若同一来源后来被开启，以实际运行状态为准重新关树。
        local retryBackstageDisable = ensureBackstageDisabled and not enabled
            and tree and tree.IsRunning and ai.ShouldRunFightStateTree
        if self._chaosStateTreeAI ~= ai or self._chaosStateTreeEnabled ~= enabled or retryBackstageDisable then
            self._chaosStateTreeAI = ai
            self._chaosStateTreeEnabled = enabled
            ai:SetFightStateTreeEnabled(enabled, CHAOS_STATE_TREE_CONTROL_SOURCE, CHAOS_STATE_TREE_CONTROL_REASON)
        end
    else
        self._chaosStateTreeAI = false
        self._chaosStateTreeEnabled = enabled
    end
    if self._chaosPausedStateTree and (self._chaosPausedStateTree ~= tree or self._chaosPausedStateTreeExecutor ~= tree.Executor) then
        self._chaosPausedStateTree = false
        self._chaosPausedStateTreeExecutor = false
    end
    if not enabled then
        -- 组件晚加载/树重建时补停；无AI组件也使用现有PauseTree，不清技能。
        if tree and tree.IsRunning and (not ai or not ai.ShouldRunFightStateTree) and tree:PauseTree() then
            self._chaosPausedStateTree = tree
            self._chaosPausedStateTreeExecutor = tree.Executor
        end
    else
        -- 只恢复自己实际暂停的同一执行器，不越过关卡、调试等来源的关闭票。
        if tree and tree == self._chaosPausedStateTree and tree.Executor == self._chaosPausedStateTreeExecutor and (not ai or ai.ShouldRunFightStateTree) then
            tree:ResumeTree()
        end
        self._chaosPausedStateTree = false
        self._chaosPausedStateTreeExecutor = false
    end
    return enabled and tree ~= nil and (ai ~= nil or tree.IsRunning)
end

function XChar7013:EnsureChaosAiModeBuff()
    if not self._proxy:CheckBuffByKind(self._uuid, CHAOS_AI_MODE_BUFF) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_AI_MODE_BUFF, 1, 0, 1)
    end
end

function XChar7013:RefreshChaosStateTreeControl()
    local proxy = self._proxy
    if not proxy:CheckActorExist(self._uuid) or not proxy.Level:GetActor(self._uuid).IsLocalControl then
        return
    end
    local isBackstage = proxy:IsNpcBackState(self._uuid)
    -- 未绑定小队/尚未确定主控时按后台等待；GetCharState返回Lua数字枚举。
    local isStay = not isBackstage and not proxy:IsNpcDead(self._uuid) and proxy:GetCharState(self._uuid) == Stay
    local template = proxy:GetNpcTemplate(self._uuid)
    local hasTree = template and template.StateTreeId and template.StateTreeId > 0
    if not isStay or not hasTree then
        self:ClearChaosApproachTask()
        -- 控制权交接先于脱战降格保护。后台仅回收本任务发出的移动。
        self:SetChaosStateTreeEnabled(false, isBackstage)
        if self._chaosAiModeActive then
            self._chaosAiModeActive = false
            if not isBackstage then proxy:NpcStopMove(self._uuid) end
        end
        -- 7013921按设计保留，切回手操/后台均不移除。
        return
    end
    if self._chaosCombatExitDowngradePlaying then return end
    if self:PauseChaosApproachForBuff() then return end
    if self._chaosAiModeActive then
        -- 其他来源暂停期间保留自身开启票，不每帧反复开关；组件重建后重发意图。
        self._chaosAiModeActive = self:SetChaosStateTreeEnabled(true)
        return
    end
    -- 登场动作/空中过程未结束前保持停树，禁止留场AI抢占登场或PT退场动作。
    self:SetChaosStateTreeEnabled(false)
    local currentNpc = proxy:GetLocalPlayerNpcId()
    if currentNpc == 0 or not proxy:CheckActorExist(currentNpc) then
        return
    end
    if proxy:TryGetNpcSkillLifecycle(self._uuid) or proxy:CheckNpcOnAir(self._uuid) or not proxy:CheckCanCastSkill(self._uuid) then
        return
    end
    if not self:SetChaosStateTreeEnabled(true) then
        return
    end
    self._chaosAiModeActive = true
    self:EnsureChaosAiModeBuff()
end

-- 关闭角色近镜头Dither，使用RL层总开关；不调用另一套SetNpcDither透视开关。
function XChar7013:ClearChaosCameraDitherBlock()
    local state = self._chaosCameraDitherBlock
    self._chaosCameraDitherBlock = nil
    if not state then return end
    if state.renderCallback and chaosSoulBeforeRender then
        chaosSoulBeforeRender("-", state.renderCallback)
    end
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    if npc == state.npc and npc.RLNpc == state.rlNpc then
        state.rlNpc:SetDitherEnable(state.originalEnable)
    end
end

function XChar7013:RefreshChaosCameraDitherBlock(hasBuff)
    if not IsClient or not self._proxy:CheckNpc(self._uuid) then
        self:ClearChaosCameraDitherBlock()
        return
    end
    if hasBuff == nil then hasBuff = self._proxy:CheckBuffByKind(self._uuid, CHAOS_CAMERA_DITHER_BLOCK_BUFF) end
    if not hasBuff then
        self:ClearChaosCameraDitherBlock()
        return
    end
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    local rlNpc = npc and npc.RLNpc
    if not rlNpc then
        self:ClearChaosCameraDitherBlock()
        return -- 表现对象晚到时由下一次Update补接。
    end
    local state = self._chaosCameraDitherBlock
    if state and (state.npc ~= npc or state.rlNpc ~= rlNpc) then
        self:ClearChaosCameraDitherBlock()
        state = nil
    end
    if not state then
        state = { npc = npc, rlNpc = rlNpc, originalEnable = rlNpc.EnableDither }
        self._chaosCameraDitherBlock = state
        if chaosSoulBeforeRender then
            state.renderCallback = function()
                if self._chaosCameraDitherBlock ~= state then return end
                local ok, err = pcall(self.RefreshChaosCameraDitherBlock, self)
                if not ok then
                    XLog.Warning("[ChaosDither] 渲染前开关同步失败: " .. tostring(err))
                    self:ClearChaosCameraDitherBlock()
                end
            end
            chaosSoulBeforeRender("+", state.renderCallback)
        end
    end
    -- 镜头轨道退出也可能写true，Buff有效期内持续覆盖并在渲染前再次收束。
    rlNpc:SetDitherEnable(false)
end

function XChar7013:Update(dt)
    -- 必须先处理已到期的销魂请求，后台和镜头分支早退也不跳过收尾。
    self:FlushChaosDoppelgangerDestroy(false)
    self:UpdateChaosSixWingAvatar()
    self:RefreshChaosCameraDitherBlock()
    local isBackstage = self:UpdateChaosBackgroundRetreat()
    local combatExitDowngradeProcessing = self:UpdateChaosCombatExitCleanup(dt)
    if self:UpdateChaosCombatExitDowngrade() then combatExitDowngradeProcessing = true end
    self:RefreshChaosStateTreeControl()
    -- 在角色Update中刷新资格；原生输入/缓存仍由技能系统消费，不在Buff添加回调中重入Cast。
    self:UpdateChaosSpecialBallCombo()
    Base.Update(self, dt)
    self:RefreshChaosSixWingCoreQualification()
    self:UpdateChaosYellowCombo()
    self:UpdateChaosSpecialAttackInput()
    if not isBackstage and not combatExitDowngradeProcessing then
        self:UpdateChaosSixWingResourceDrain(dt)
    end
    self:PruneChaosBlueCurveLinks()
    self:UpdateChaosSoulLife()
    self:UpdateChaosSoulVisual()
    self:UpdateChaosSoulHover()
    self:UpdateChaosTier2CoreFx()
    if not self._isChaosAttackCameraActive then
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid)
        or not (self._proxy:CheckNpcCurrentAction(self._uuid, 7013701)
            or self._proxy:CheckNpcCurrentAction(self._uuid, 7013702)) then
        self:ClearChaosAttackCameraBranch()
        return
    end
    -- 每帧更新，0秒机位和0.3秒震屏分别消费当时的资格，不把起手侧别冻结到动作结束。
    self:RefreshChaosAttackCameraBranch()
end

---本轮资格不跨六翅Buff移除、死亡或脚本重建；不是一次技能的SkillBuff。
function XChar7013:ClearChaosSixWingCoreQualification()
    self._chaosSixWingCoreSessionActive = false
    self._chaosSixWingCoreLowEnergySeen = false
    if self._proxy:CheckActorExist(self._uuid)
        and self._proxy:CheckBuffByKind(self._uuid, CHAOS_SIX_WING_CORE_READY_BUFF) then
        self._proxy:RemoveBuff(self._uuid, CHAOS_SIX_WING_CORE_READY_BUFF)
    end
end

function XChar7013:BeginChaosSixWingCoreQualification()
    if self._chaosSixWingCoreSessionActive then return end
    self:ClearChaosSixWingCoreQualification()
    self._chaosSixWingCoreSessionActive = true
    -- 注册能量监听不会发送初值；进入六翅时就已低于阈值也应获得资格。
    self:RefreshChaosSixWingCoreQualification()
end

function XChar7013:RefreshChaosSixWingCoreQualification()
    if not self._chaosSixWingCoreSessionActive then return end
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_SIX_BUFF) then
        self:ClearChaosSixWingCoreQualification()
        return
    end
    if self._chaosSixWingCoreLowEnergySeen then return end
    local resourceB = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_RESOURCE_B_ATTRIB)
    if resourceB and resourceB < CHAOS_SIX_WING_CORE_ENERGY_THRESHOLD then
        -- 先锁存，避免ApplyMagic添加事件重入；只生产资格，不自动释放动作。
        self._chaosSixWingCoreLowEnergySeen = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_SIX_WING_CORE_READY_BUFF, 1)
    end
end

function XChar7013:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID == self._uuid and attribId == CHAOS_RESOURCE_B_ATTRIB then
        -- C#在每次能量写入后同步通知，捕获同帧先降后涨，不能只依靠Update采样。
        self:RefreshChaosSixWingCoreQualification()
    end
end

function XChar7013:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        return
    end
    if buffTableId == CHAOS_STATE_TREE_PAUSE_BUFF then
        self:PauseChaosApproachForBuff(true)
    end
    if buffTableId == CHAOS_CAMERA_DITHER_BLOCK_BUFF then
        self:RefreshChaosCameraDitherBlock(true)
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_WINDOW_BUFF then
        -- 只生产资格，不在AddBuff调用栈内切动作；同帧PopInputCache可立即读到标记。
        self:RefreshChaosSpecialAttackDirectionBuff()
    end
    if buffTableId == CHAOS_UI_BLOCK_BUFF then
        self:StartUltimateUiBlock()
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_LINK_CREATE_BUFF then
        self:CreateChaosSpecialAttackLink()
    end
    if buffTableId == CHAOS_STAGE_ONE_BUFF or buffTableId == CHAOS_STAGE_TWO_BUFF or buffTableId == CHAOS_STAGE_SIX_BUFF then
        if buffTableId == CHAOS_STAGE_SIX_BUFF then
            self:BeginChaosSixWingCoreQualification()
        else
            self:ClearChaosSixWingCoreQualification()
        end
        self:RefreshChaosStageState()
    end
end

function XChar7013:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        return
    end
    if buffTableId == CHAOS_CAMERA_DITHER_BLOCK_BUFF then
        self:ClearChaosCameraDitherBlock()
    end
    if buffTableId == CHAOS_STAGE_SIX_BUFF then
        -- 移除事件中Kind索引可能尚未移除旧Buff，直接结束会话，不依赖阶段回查。
        self:ClearChaosSixWingCoreQualification()
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_WINDOW_BUFF then
        self:ClearChaosSpecialAttackDirectionBuffs()
    end
    if buffTableId == CHAOS_UI_BLOCK_BUFF then
        self:EndUltimateUiBlock()
    end
    if buffTableId == CHAOS_SPECIAL_ATTACK_LINK_CREATE_BUFF then
        self:ClearChaosSpecialAttackLink()
    end
    if buffTableId == CHAOS_STAGE_ONE_BUFF or buffTableId == CHAOS_STAGE_TWO_BUFF or buffTableId == CHAOS_STAGE_SIX_BUFF then
        self:RefreshChaosStageState()
    end
end

function XChar7013:SyncChaosStageUi(stage)
    local targetMagicId = CHAOS_STAGE_UI_MAGIC_IDS[stage]
    for _, magicId in pairs(CHAOS_STAGE_UI_MAGIC_IDS) do
        if magicId ~= targetMagicId and self._proxy:CheckBuffByKind(self._uuid, magicId) then
            self._proxy:RemoveBuff(self._uuid, magicId)
        end
    end
    if targetMagicId and not self._proxy:CheckBuffByKind(self._uuid, targetMagicId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, targetMagicId, 1)
    end
end

function XChar7013:RefreshChaosStageState()
    -- Cover 切换时旧 Buff 会先触发移除事件；没有任一阶段时保持上一帧状态，等待新阶段 Add 事件。
    local stage = nil
    if self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_SIX_BUFF) then
        stage = 6
    elseif self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_TWO_BUFF) then
        stage = 2
    elseif self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_ONE_BUFF) then
        stage = 1
    end
    if not stage then
        return
    end

    self:SyncChaosStageUi(stage)

    -- 阶段 Buff 是翅膀、操作键与动画层的唯一状态源。
    -- SetNpcAnimationLayer 在底层会在切层后重播当前动作；同层调用会被底层幂等忽略。
    local animatorLayer = stage == 1
        and CHAOS_STAGE_ONE_ANIMATOR_LAYER
        or CHAOS_ADVANCED_STAGE_ANIMATOR_LAYER
    self._proxy:SetNpcAnimationLayer(self._uuid, animatorLayer)

    self:EnsureChaosExSkillPointCapacity(stage)

    local previousStage = self._chaosStage
    self._chaosStage = stage
    if previousStage ~= stage then
        if stage == 6 then
            self:BeginChaosSixWingCoreQualification()
        else
            self:ClearChaosSixWingCoreQualification()
        end
        self._chaosSixWingBallConsumeSnapshot = nil
        self:ClearChaosYellowCombo()
        self:ClearChaosSpecialAttackDirectionBuffs()
        if stage == 1 then
            self._chaosCombatExitDowngradePending = false
            -- 0.55秒已退一翅仍保留降格动作的停树；动作退出后再恢复AI选招。
            if not self._chaosCombatExitDowngradePlaying then
                self._chaosCombatExitDowngradeExited = false
            end
            -- 二大表侧切回一翅时清A；出生及一大进入二翅不在此结算。
            if previousStage == 2 or previousStage == 6 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_A_CLEAR_MAGIC_ID, 1)
            end
            -- 重新进入一翅时恢复一次双核心资格；上限为1，重复事件不会叠加到两次。
            self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_CORE_COUNT_GRANT_MAGIC_ID, 1)
            self._chaosSixWingDrainElapsed = 0
            self._chaosSixWingDowngradeRequested = false
        elseif stage == 6 then
            self:InitializeChaosSixWingSecondBallLayer()
        else
            self._chaosSixWingDrainElapsed = 0
            self._chaosSixWingDowngradeRequested = false
        end
    end

    local groups = CHAOS_STAGE_SKILL_GROUPS[stage]
    for _, group in ipairs(groups) do
        local skillGroupId = group[2]
        if stage == 2 and group[1] == ENpcOperationKey.Ball3 and self._chaosTwoWingFirstBall3Consumed then
            skillGroupId = CHAOS_TWO_WING_REPEAT_BALL3_SKILL_GROUP
        end
        self._proxy:SetSkillGroup(self._uuid, group[1], skillGroupId)
    end
end

---二翅首次 Ball3 的动作已被输入层实际接受后，将下一次 Ball3 改为后续组。
---不能在按键按下时切换：条件失败、输入被拒绝或动作未成功启动时，仍应保留首次组。
function XChar7013:TryConsumeChaosTwoWingFirstBall3(skillActionId, launcherId)
    if launcherId ~= self._uuid
        or skillActionId ~= CHAOS_TWO_WING_FIRST_BALL3_ACTION_ID
        or self._chaosTwoWingFirstBall3Consumed
        or not self._proxy:CheckBuffByKind(self._uuid, CHAOS_STAGE_TWO_BUFF) then
        return
    end

    self._chaosTwoWingFirstBall3Consumed = true
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, CHAOS_TWO_WING_REPEAT_BALL3_SKILL_GROUP)
end

function XChar7013:StartUltimateUiBlock()
    if self._isChaosUltimateUiBlocked then
        return
    end
    self._isChaosUltimateUiBlocked = true
    self:ControlSkillExUI(true)
end

function XChar7013:EndUltimateUiBlock()
    if not self._isChaosUltimateUiBlocked then
        return
    end
    self._isChaosUltimateUiBlocked = false
    self:ControlSkillExUI(false)
end

function XChar7013:LaunchChaosField()
    -- 统一脱战收尾前允许奥义晚到帧补建；实际收尾后不再接受迟到帧重建。
    if self._chaosCombatExitHandled and not self._chaosCombatExitCleanup then
        return
    end
    -- 一阶大招可重复触发该事件；已有仍存活的领域时沿用实例，避免重复创建或重置其生命周期。
    if self._chaosFieldMissileUuid and self._proxy:CheckActorExist(self._chaosFieldMissileUuid) then
        return
    end
    self._chaosFieldMissileUuid = nil
    local success, missileUuid = self._proxy:LaunchMissile(self._uuid, self._uuid, CHAOS_FIELD_LAUNCH_ID, CHAOS_FIELD_MISSILE_ID, 1)
    if success and missileUuid then
        self._chaosFieldMissileUuid = missileUuid
    end
end

function XChar7013:CancelChaosCombatExitCleanup()
    local pending = self._chaosCombatExitCleanup
    -- 先使回调失效：代理RemoveTimerTask在帧尾才移除，不能只依赖取消ID。
    self._chaosCombatExitCleanup = nil
    if pending and pending.taskId and pending.taskId > 0 then
        self._proxy:RemoveTimerTask(pending.taskId)
    end
end

function XChar7013:ScheduleChaosCombatExitCleanup()
    -- 重复脱战通知不重置首次脱战的截止时间。
    if self._chaosCombatExitCleanup then
        return
    end
    local pending = { ready = false, elapsed = 0 }
    self._chaosCombatExitCleanup = pending
    pending.taskId = self._proxy:AddTimerTask(CHAOS_COMBAT_EXIT_PROCESS_DELAY, function()
        if self._chaosCombatExitCleanup ~= pending then
            return
        end
        pending.taskId = nil
        pending.ready = true -- 定时器只标记到时；回收和施法由下一次角色Update统一执行。
    end)
    if not pending.taskId or pending.taskId <= 0 then
        pending.taskId = nil -- 由Update的elapsed降级计时，保持同一等待与奥义保护。
    end
end

function XChar7013:ClearChaosField()
    -- 技能自身清领域不取消待执行的脱战退阶；整次请求由重新入战/角色生命周期取消。
    if self._chaosFieldMissileUuid and self._proxy:CheckActorExist(self._chaosFieldMissileUuid) then
        self._proxy:DestroyMissileByUUID(self._chaosFieldMissileUuid)
    end
    self._chaosFieldMissileUuid = nil
    -- UUID 在重连、脚本重载或异常中可能丢失，按模板只清当前角色的领域锚点作兜底。
    self._proxy:RemoveCurrentNpcMissileByTemplateId(CHAOS_FIELD_MISSILE_ID)
end

function XChar7013:ClearChaosAttackCoreField()
    self._chaosAttackCoreExecuteDamageTotal = 0
    if self._chaosAttackCoreLogicFieldUuid and self._proxy:CheckActorExist(self._chaosAttackCoreLogicFieldUuid) then
        self._proxy:DestroyMissileByUUID(self._chaosAttackCoreLogicFieldUuid)
    end
    if self._chaosAttackCoreVisualFieldUuid and self._proxy:CheckActorExist(self._chaosAttackCoreVisualFieldUuid) then
        self._proxy:DestroyMissileByUUID(self._chaosAttackCoreVisualFieldUuid)
    end
    self._chaosAttackCoreLogicFieldUuid = nil
    self._chaosAttackCoreVisualFieldUuid = nil
    -- UUID 丢失时仅按模板清当前角色的攻核心领域，不触及一阶大招的701310209领域。
    self._proxy:RemoveCurrentNpcMissileByTemplateId(CHAOS_ATTACK_CORE_FIELD_LOGIC_MISSILE_ID)
    self._proxy:RemoveCurrentNpcMissileByTemplateId(CHAOS_ATTACK_CORE_FIELD_VISUAL_MISSILE_ID)
end

function XChar7013:LaunchChaosAttackCoreField()
    -- 对齐主线112025：每次启动前替换上一轮的逻辑领域与视觉领域。
    self:ClearChaosAttackCoreField()

    local logicSuccess, logicUuid = self._proxy:LaunchMissile(self._uuid, self._uuid,
        CHAOS_ATTACK_CORE_FIELD_LOGIC_LAUNCH_ID, CHAOS_ATTACK_CORE_FIELD_LOGIC_MISSILE_ID, 1)
    if logicSuccess and logicUuid then
        self._chaosAttackCoreLogicFieldUuid = logicUuid
    end

    local visualSuccess, visualUuid = self._proxy:LaunchMissile(self._uuid, self._uuid,
        CHAOS_ATTACK_CORE_FIELD_VISUAL_LAUNCH_ID, CHAOS_ATTACK_CORE_FIELD_VISUAL_MISSILE_ID, 1)
    if visualSuccess and visualUuid then
        self._chaosAttackCoreVisualFieldUuid = visualUuid
    end
end

function XChar7013:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical,
    skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical,
        skillActionId, magicTags, customValue, partId)

    -- 7013882由本领域命中后的5%阈值补刀触发；只在本轮逻辑领域仍存活时累计，避免混入其他同Magic调用。
    if launcherId == self._uuid and magicId == CHAOS_ATTACK_CORE_FIELD_EXECUTE_MAGIC_ID
        and self._chaosAttackCoreLogicFieldUuid
        and self._proxy:CheckActorExist(self._chaosAttackCoreLogicFieldUuid) then
        local executeDamage = tonumber(realDamage) or 0
        if executeDamage > 0 then
            self._chaosAttackCoreExecuteDamageTotal = (self._chaosAttackCoreExecuteDamageTotal or 0) + executeDamage
            if self._chaosAttackCoreExecuteDamageTotal >= CHAOS_ATTACK_CORE_FIELD_EXECUTE_DAMAGE_LIMIT then
                self:ClearChaosAttackCoreField()
            end
        end
        return
    end

    -- 专用DamageV3在结算伤害后才派发事件；只消费仍由当前角色持有的攻核心领域命中，避免伤及领域外残血单位。
    if launcherId ~= self._uuid or magicId ~= CHAOS_ATTACK_CORE_FIELD_DAMAGE_MAGIC_ID
        or not self._chaosAttackCoreLogicFieldUuid
        or not self._proxy:CheckActorExist(self._chaosAttackCoreLogicFieldUuid)
        or targetId == self._uuid
        or not self._proxy:CheckActorExist(targetId)
        or self._proxy:IsNpcDead(targetId)
        or self._proxy:GetNpcCamp(targetId) == self._proxy:GetNpcCamp(self._uuid) then
        return
    end

    local currentLife = self._proxy:GetNpcAttribValue(targetId, ENpcAttrib.Life)
    local maxLife = self._proxy:GetNpcAttribMaxValue(targetId, ENpcAttrib.Life)
    if maxLife > 0 and currentLife * 10000 <= maxLife * CHAOS_ATTACK_CORE_FIELD_EXECUTE_THRESHOLD_PERMYRIAD then
        -- 3|100|0|500|0：最大生命5% + 100 的真实伤害，确保只补刀，不是无条件秒杀。
        self._proxy:ApplyMagic(self._uuid, targetId, CHAOS_ATTACK_CORE_FIELD_EXECUTE_MAGIC_ID, 1)
    end
end

---停止刷新后，最后一次有限顿帧至多再保持0.1秒；不直接覆盖其他来源的时间倍率。
function XChar7013:StopChaosSoulHoldMissile(state)
    if state.holdMissileUuid then
        local ok, err = pcall(self._proxy.DestroyMissileByUUID, self._proxy, state.holdMissileUuid)
        if not ok then XLog.Warning("[ChaosSoul] 回收顿帧弹UUID异常：" .. tostring(err)) end
        state.holdMissileUuid = nil
    end
    -- UUID返回异常时仍按本角色唯一专用模板收口，不会删除普通伤害子弹。
    if self._proxy:CheckNpc(self._uuid) then
        local ok, err = pcall(self._proxy.RemoveCurrentNpcMissileByTemplateId,
            self._proxy, CHAOS_SOUL_HOLD_MISSILE_ID)
        if not ok then XLog.Warning("[ChaosSoul] 回收顿帧弹模板异常：" .. tostring(err)) end
    end
end

function XChar7013:ClearChaosSoulHover(isDestroying)
    local state = self._chaosSoulHover
    self._chaosSoulHover = nil
    if not state then return end
    -- 兼容旧版本状态的清理；新版本绝不再创建220顿帧弹。
    if state.holdMissileUuid then self:StopChaosSoulHoldMissile(state) end
    -- 销毁链已先禁用魂体碰撞，不再恢复重力/碰撞/受击标记；由NPC销毁统一回收。
    -- 只停止悬浮、仍保留NPC时，继续成对恢复本脚本持有的状态。
    if not isDestroying and self._proxy:CheckNpc(state.uuid) then
        if state.originalJumpGravity then
            self._proxy:SetNpcGravity(state.uuid, state.originalJumpGravity, state.originalFallGravity)
        end
        if state.originalOnAirMotionType ~= nil then
            local npc = self._proxy.Level:GetActor(state.uuid)
            if npc then npc.OnAirComponent:SetOnAirMotionType(state.originalOnAirMotionType) end
        end
        if state.originalOffset then
            self._proxy:SetNpcRLPositionOffset(state.uuid, state.originalOffset)
        end
        if state.ownedIgnoreCollision then
            self._proxy:RemoveNpcFlag(state.uuid, CHAOS_SOUL_IGNORE_NPC_COLLISION_FLAG)
        end
        if state.ownedImmuneHit then
            self._proxy:RemoveNpcFlag(state.uuid, CHAOS_SOUL_IMMUNE_HIT_FLAG)
        end
    end
end

function XChar7013:LaunchChaosSoulMissile(targetUuid, launchId, missileId)
    local ok, success, missileUuid = pcall(self._proxy.LaunchMissile, self._proxy,
        self._uuid, targetUuid, launchId, missileId, 1)
    if not ok or not success or not missileUuid or missileUuid <= 0 then
        XLog.Warning(string.format("[ChaosSoul] 子弹%d发射失败，目标=%s；请核对运行模板/导出。%s",
            missileId, tostring(targetUuid), ok and "" or tostring(success)))
        return nil
    end
    return missileUuid
end

-- 三维实体升空，不补发215/220，也不每帧用SetNpcPosition发送传送同步。
function XChar7013:BeginChaosSoulHover(uuid)
    self:ClearChaosSoulHover()
    if not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) then return end
    local npc = self._proxy.Level and self._proxy.Level:GetActor(uuid)
    if not npc then return end
    local offset = npc.RLOffset
    local state = {
        uuid = uuid, phase = "waitModel",
        originalOffset = { x = offset.x, y = offset.y, z = offset.z },
        modelDeadline = self._proxy:GetFightTime() + CHAOS_SOUL_MODEL_WAIT_SECONDS,
        ownedImmuneHit = false, ownedIgnoreCollision = false,
    }
    self._chaosSoulHover = state
    -- 不再等待物理击飞提交；生成即保护，仍可承伤/转伤。
    self._proxy:AddNpcFlag(uuid, CHAOS_SOUL_IMMUNE_HIT_FLAG)
    state.ownedImmuneHit = true
    -- 新魂体与原怪同点出生，避免升空时角色控制器相互推挤；保留场景碰撞及伤害判定。
    self._proxy:AddNpcFlag(uuid, CHAOS_SOUL_IGNORE_NPC_COLLISION_FLAG)
    state.ownedIgnoreCollision = true
end

-- 专用模型可复用渲染Controller而没有同名逻辑RootMotion数据；只初始化本魂体的渲染站姿。
-- 不能仅检查骨骼存在：Controller默认Born首帧会把Bip001放到7米，必须先求值到正常站姿。
function XChar7013:PrepareChaosSoulStandPose(state, npc)
    if state.standPoseReady then return true end
    local rendering = npc and npc.RLNpc and npc.RLNpc.UNpc
    local animator = rendering and rendering.Animator
    if not animator or not animator.runtimeAnimatorController then return false end
    local statePath = animator:GetLayerName(0) .. "." .. CHAOS_SOUL_STAND_ANIMATION
    local stateHash = CS.UnityEngine.Animator.StringToHash(statePath)
    if not animator:HasState(0, stateHash) then
        state.standPoseError = "Controller缺少" .. statePath
        return false
    end
    local fireEvents = animator.fireEvents
    local enabled = animator.enabled
    local applyRootMotion = animator.applyRootMotion
    local transform = rendering.transform
    local position, rotation = transform.position, transform.rotation
    local ok, ready = pcall(function()
        animator.fireEvents = false
        animator.applyRootMotion = false
        animator.enabled = true
        -- 沿已有UNpc渲染入口播放；不需要CurrentSkillAction，也不更改逻辑动作/Root。
        rendering:PlayAnimation(CHAOS_SOUL_STAND_ANIMATION, 0, 0, 0)
        animator:Update(0)
        return animator:GetCurrentAnimatorStateInfo(0).fullPathHash == stateHash
    end)
    animator.fireEvents = fireEvents
    animator.enabled = enabled
    animator.applyRootMotion = applyRootMotion
    transform.position, transform.rotation = position, rotation
    if not ok then
        state.standPoseError = tostring(ready)
        return false
    end
    state.standPoseReady = ready == true
    return state.standPoseReady
end

function XChar7013:UpdateChaosSoulHover()
    local state = self._chaosSoulHover
    if not state then return end
    local uuid = state.uuid
    if uuid ~= self._chaosDoppelgangerUuid or not self._proxy:CheckNpc(uuid)
        or self._proxy:IsNpcDead(uuid)
        or not self._proxy:CheckBuffByKind(uuid, CHAOS_SOUL_MARK_BUFF) then
        self:ClearChaosSoulHover()
        return
    end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:ClearChaosDoppelganger()
        return
    end
    local now = self._proxy:GetFightTime()
    if state.phase == "waitModel" then
        local sourceUuid = self._chaosDoppelgangerSourceUuid
        if not self:HasChaosSpecialAttackLinkJoint(uuid, CHAOS_SOUL_JOINT)
            or not self:HasChaosSpecialAttackLinkJoint(sourceUuid, CHAOS_SOUL_SOURCE_JOINT) then
            if now >= state.modelDeadline then
                XLog.Warning("[ChaosSoul] 灵魂Bip001/原目标HitCase未就绪，不隐藏模型或连接原点；请检查对应模型挂点。")
                self:ClearChaosDoppelganger()
            end
            return
        end
        if not self:PrepareChaosSoulStandPose(state, self._proxy.Level:GetActor(uuid)) then
            if now >= state.modelDeadline then
                XLog.Warning("[ChaosSoul] 正常站姿未就绪，不隐藏Born姿态；" .. tostring(state.standPoseError or "等待渲染采样"))
                self:ClearChaosDoppelganger()
            end
            return
        end
        -- 待骨骼已实际采样到正常站姿后创建绑定参考与转伤红线，避免冻结Born首帧。
        if not self:BeginChaosSoulVisual(uuid) then
            self:ClearChaosSoulHover()
            return
        end
        self._proxy:ApplyMagic(sourceUuid, uuid, CHAOS_DOPPELGANGER_DAMAGE_TRANSFER_MAGIC_ID, 1)
        local npc = self._proxy.Level:GetActor(uuid)
        state.startX = npc.Position.x
        state.startY = npc.Position.y
        state.startZ = npc.Position.z
        state.originalJumpGravity = npc.JumpGravity
        state.originalFallGravity = npc.FreeFallGravity
        state.originalOnAirMotionType = npc.OnAirComponent.OnAirMotionType
        self._proxy:SetNpcGravity(uuid, 0, 0)
        npc.OnAirComponent:SetOnAirMotionType(CS.StatusSyncFight.EOnAirMotionType.None)
        npc.OnAirComponent:SetSpeedY(0)
        state.phase = "rise"
        state.riseStart = now
    end
    local visual = self._chaosSoulVisual
    if not visual or visual.uuid ~= uuid then
        self:ClearChaosSoulHover()
        return
    end
    if state.phase == "rise" or state.phase == "hold" then
        local npc = self._proxy.Level:GetActor(uuid)
        if not npc or not npc.IsLocalControl then return end
        local progress = math.max(0, math.min(1,
            (now - state.riseStart) / CHAOS_SOUL_RISE_SECONDS))
        -- 非主动离地默认SlowMove也会在零输入下横移；只关闭本魂体的原生空中位移。
        npc.OnAirComponent:SetOnAirMotionType(CS.StatusSyncFight.EOnAirMotionType.None)
        -- 固定实际升空起点XZ，不跟随原怪；经正常控制器增量校正，仍尊重场景碰撞。
        local deltaX = state.startX - npc.Position.x
        local deltaY = state.startY + CHAOS_SOUL_RISE_HEIGHT * progress - npc.Position.y
        local deltaZ = state.startZ - npc.Position.z
        if math.abs(deltaX) > 0.0001 or math.abs(deltaY) > 0.0001 or math.abs(deltaZ) > 0.0001 then
            local moved = self._proxy:MoveNpc(uuid, { x = deltaX, y = deltaY, z = deltaZ })
            if moved == false and not state.blockedReported then
                XLog.Warning("[ChaosSoul] 灵魂升空受场景碰撞阻挡，保留实际位置，不穿越障碍。")
                state.blockedReported = true
            end
        end
        -- ControllerMove首次离地可能把None改回SlowMove，必须在移动后再次收口。
        npc.OnAirComponent:SetOnAirMotionType(CS.StatusSyncFight.EOnAirMotionType.None)
        npc.OnAirComponent:SetSpeedY(0)
        if progress >= 1 then state.phase = "hold" end
    end
end

---@param pendingState table|nil 指定旧魂外形时，不操作当前新灵魂的状态。
function XChar7013:ClearChaosSoulVisual(pendingState)
    local state = pendingState or self._chaosSoulVisual
    if self._chaosSoulVisual == state then
        self._chaosSoulVisual = nil -- 先解除所有权，清理重复调用不重复恢复隐藏计数。
    end
    if not state then return end
    if state.renderCallback then
        chaosSoulBeforeRender("-", state.renderCallback)
        state.renderCallback = nil
    end
    if state.missileUuid then
        local ok, err = pcall(self._proxy.DestroyMissileByUUID, self._proxy, state.missileUuid)
        if not ok then XLog.Warning("[ChaosSoul] 灵魂表现弹回收异常；" .. tostring(err)) end
    end
    if state.ownedHide and self._proxy:CheckNpc(state.uuid) then
        local ok, err = pcall(self._proxy.SetNpcJointActive, self._proxy, state.uuid, "Default", true)
        if not ok then XLog.Warning("[ChaosSoul] 灵魂模型隐藏计数恢复异常；" .. tostring(err)) end
    end
end

-- 原生Bind跟随已升高的魂体逻辑Root；渲染回调只负责直立及可见球心对齐。
function XChar7013:FollowChaosSoulRenderBone(state)
    if self._chaosSoulVisual ~= state or not self._proxy:CheckNpc(state.uuid)
        or not self._proxy:CheckActorExist(state.missileUuid) then return end
    local npc = self._proxy.Level:GetActor(state.uuid)
    local missile = self._proxy.Level:GetActor(state.missileUuid)
    local joint = npc and npc:GetJointTransform(CHAOS_SOUL_JOINT, true)
    local transform = missile and missile.RLMissile and missile.RLMissile.Transform
    -- 资源异步加载期间不缓存空骨骼或Transform，每次渲染重新获取。
    if joint and transform then
        if state.centerRoot ~= transform or not state.centerTransform then
            state.centerRoot = transform
            state.centerTransform = transform:Find(CHAOS_SOUL_VISUAL_CENTER_PATH)
        end
        if not state.centerTransform then
            if not state.centerMissingAt then state.centerMissingAt = self._proxy:GetFightTime() end
            if self._proxy:GetFightTime() - state.centerMissingAt >= CHAOS_SOUL_MODEL_WAIT_SECONDS then
                XLog.Warning("[ChaosSoul] 灵魂外形缺少Jian/LineQiu01b球心节点，恢复原模型；请联系资源负责人。")
                self:ClearChaosSoulVisual()
            end
            return
        end
        state.centerMissingAt = nil
        -- 不复制Bip001的俯仰/侧倾；以实体的水平朝向保持外形直立。
        transform.rotation = CS.UnityEngine.Quaternion.Euler(0, npc.Rotation.eulerAngles.y, 0)
        transform.position = joint.position
        -- 当前Local粒子的中心在此节点原点；按实际实例计算补偿，不硬编码旧场景偏移。
        transform.position = joint.position - (state.centerTransform.position - transform.position)
    end
end

function XChar7013:BeginChaosSoulVisual(uuid)
    self:ClearChaosSoulVisual()
    if not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid)
        or not self:HasChaosSpecialAttackLinkJoint(uuid, CHAOS_SOUL_JOINT) then return false end
    local missileUuid = self:LaunchChaosSoulMissile(uuid,
        CHAOS_SOUL_VISUAL_MISSILE_ID, CHAOS_SOUL_VISUAL_MISSILE_ID)
    if not missileUuid then return false end -- 缺模板时保留原模型。
    local state = { uuid = uuid, missileUuid = missileUuid, ownedHide = false,
        renewAt = self._proxy:GetFightTime() + CHAOS_SOUL_HOLD_RENEW_SECONDS, renewFailures = 0 }
    self._chaosSoulVisual = state
    if chaosSoulBeforeRender then
        state.renderCallback = function()
            local ok, err = pcall(self.FollowChaosSoulRenderBone, self, state)
            if not ok and self._chaosSoulVisual == state then
                XLog.Warning("[ChaosSoul] 表现骨骼跟随异常，恢复原模型；" .. tostring(err))
                self:ClearChaosSoulVisual()
            end
        end
        chaosSoulBeforeRender("+", state.renderCallback)
    end
    local ok, err = pcall(self._proxy.SetNpcJointActive, self._proxy, uuid, "Default", false)
    if not ok then
        XLog.Warning("[ChaosSoul] 灵魂模型隐藏失败，回收替代表现弹；" .. tostring(err))
        self:ClearChaosSoulVisual()
        return false
    end
    state.ownedHide = true -- Default只隐藏表现并联动装备，不停用NPC逻辑/碰撞。
    return true
end

function XChar7013:UpdateChaosSoulVisual()
    local state = self._chaosSoulVisual
    if not state then return end
    if state.uuid ~= self._chaosDoppelgangerUuid or not self._proxy:CheckNpc(state.uuid)
        or self._proxy:IsNpcDead(state.uuid) then
        self:ClearChaosSoulVisual()
        return
    end
    -- 绑定轨迹失去目标只停止跟随，不自行销毁；由本角色显式管理表现弹生命周期。
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:ClearChaosDoppelganger()
    elseif not self._proxy:CheckActorExist(state.missileUuid) then
        self:ClearChaosSoulVisual() -- 表现弹意外被回收/寿命结束时恢复本次隐藏，不每帧补发。
    else
        local now = self._proxy:GetFightTime()
        if now < state.renewAt or now < (state.nextRenewAttempt or 0) then return end
        local newUuid = self:LaunchChaosSoulMissile(state.uuid,
            CHAOS_SOUL_VISUAL_MISSILE_ID, CHAOS_SOUL_VISUAL_MISSILE_ID)
        if newUuid then
            self._proxy:DestroyMissileByUUID(state.missileUuid)
            state.missileUuid = newUuid
            state.renewAt = now + CHAOS_SOUL_HOLD_RENEW_SECONDS
            state.renewFailures = 0 -- 不重复隐藏，仍只拥有一层隐藏计数。
        else
            state.renewFailures = state.renewFailures + 1
            state.nextRenewAttempt = now + CHAOS_SOUL_HOLD_RETRY_SECONDS
            if state.renewFailures >= CHAOS_SOUL_HOLD_MAX_FAILURES then
                self:ClearChaosSoulVisual() -- 配置失效时恢复可见模型，不留下不可见的可攻击对象。
            end
        end
    end
end

-- 10米受击盒也是非Trigger Collider。销毁前先停用本魂体的全部逻辑碰撞，
-- 防止移除21或C# OnDestroy恢复默认Layer时，在真正移除对象前重新参与推挤。
function XChar7013:DisableChaosSoulCollisionsForDestroy(uuid)
    if not IsClient then return end
    local level = self._proxy.Level
    local npc = level and level:GetActor(uuid)
    local root = npc and npc.NodeComponent and npc.NodeComponent.Root
    if not root then return end -- 逻辑对象尚未创建或已回收时，没有需要停用的Collider。
    local colliders = root:GetComponentsInChildren(typeof(CS.UnityEngine.Collider), true)
    for index = 0, colliders.Length - 1 do
        local collider = colliders[index]
        if collider then collider.enabled = false end
    end
end

---先断开旧魂的转伤和红线，保留本体与外形0.5秒，等待红线销毁过渡。
function XChar7013:ClearChaosDoppelganger()
    local uuid = self._chaosDoppelgangerUuid
    self._chaosDoppelgangerUuid = nil -- 先解除配对，Buff移除/DestroyNpc回调不得重复接管旧魂。
    self._chaosDoppelgangerSourceUuid = nil
    self._chaosSoulOwnedLockLife = nil
    if uuid and self._proxy:CheckNpc(uuid) then
        self._chaosSoulDestroyTimes = self._chaosSoulDestroyTimes or {}
        self._chaosSoulDestroyVisuals = self._chaosSoulDestroyVisuals or {}
        if not self._chaosSoulDestroyTimes[uuid] then
            self._chaosSoulDestroyTimes[uuid] = self._proxy.Level.Fight.Time + CHAOS_SOUL_DESTROY_DELAY
            self._chaosSoulDestroyVisuals[uuid] = self._chaosSoulVisual
        end
        self._chaosSoulVisual = nil -- 停止续弹和渲染跟随；旧外形由待回收UUID单独持有。
        self:DisableChaosSoulCollisionsForDestroy(uuid)
        self:ClearChaosSoulHover(true)
        -- 先请求删线，再结束转伤Buff，避免Buff占用延迟End时仍留下旧链接。
        self._proxy:RemoveAllActorLink(uuid, uuid)
        self._proxy:RemoveBuff(uuid, CHAOS_DOPPELGANGER_DAMAGE_TRANSFER_MAGIC_ID)
        return
    end
    self:ClearChaosSoulVisual()
    self:ClearChaosSoulHover(true)
end

---@param force boolean 重置/失去控制/离关不会保证下一Update，强制收口自己持有的旧魂。
function XChar7013:FlushChaosDoppelgangerDestroy(force)
    local times = self._chaosSoulDestroyTimes
    if not times then
        return
    end
    local currentTime = self._proxy.Level.Fight.Time
    local visuals = self._chaosSoulDestroyVisuals
    for uuid, destroyTime in pairs(times) do
        if force or currentTime >= destroyTime then
            local visual = visuals[uuid]
            times[uuid] = nil
            visuals[uuid] = nil -- 先解除待回收所有权，销毁回调重入不重复处理。
            if visual then
                self:ClearChaosSoulVisual(visual)
            end
            if self._proxy:CheckNpc(uuid) then
                -- 锁血/免受击/无视NPC碰撞由销毁回收，不重新开放物理碰撞。
                self._proxy:DestroyNpc(uuid)
            end
        end
    end
end

function XChar7013:UpdateChaosSoulLife()
    local uuid = self._chaosDoppelgangerUuid
    if not uuid then return end
    local sourceUuid = self._chaosDoppelgangerSourceUuid
    if not sourceUuid or not self._proxy:CheckNpc(sourceUuid) or self._proxy:IsNpcDead(sourceUuid)
        or not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid)
        or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:ClearChaosDoppelganger()
    end
end

-- 主线 110042 会把原怪生命写入魂体；DLC 按当前设计同步最大生命与当前生命，保留残血状态。
function XChar7013:SyncChaosDoppelgangerLife(sourceUuid, doppelgangerUuid)
    if not self._proxy:CheckNpc(sourceUuid) or not self._proxy:CheckNpc(doppelgangerUuid) then
        return
    end

    local sourceMaxLife = self._proxy:GetNpcAttribMaxValue(sourceUuid, ENpcAttrib.Life) or 0
    if sourceMaxLife <= 0 then
        return
    end
    local sourceCurrentLife = self._proxy:GetNpcAttribValue(sourceUuid, ENpcAttrib.Life) or 0
    sourceCurrentLife = math.max(0, math.min(sourceCurrentLife, sourceMaxLife))

    -- AddNpcAttribAdditive 调整最大生命；随后重新读取魂体当前生命，再以差值精确同步原怪当前生命。
    local doppelgangerMaxLife = self._proxy:GetNpcAttribMaxValue(doppelgangerUuid, ENpcAttrib.Life) or 0
    self._proxy:AddNpcAttribAdditive(
        doppelgangerUuid,
        ENpcAttrib.Life,
        sourceMaxLife - doppelgangerMaxLife,
        0
    )

    local doppelgangerCurrentLife = self._proxy:GetNpcAttribValue(doppelgangerUuid, ENpcAttrib.Life) or 0
    self._proxy:ChangeAttribValue(
        doppelgangerUuid,
        ENpcAttrib.Life,
        sourceCurrentLife - doppelgangerCurrentLife,
        0
    )
end

function XChar7013:GetChaosSoulSpawnPosition(targetPosition)
    local found, distance = self._proxy:GetGroundDist(targetPosition, CHAOS_SOUL_GROUND_RAY_DISTANCE)
    if not found or type(distance) ~= "number" or distance ~= distance
        or distance < 0 or distance > CHAOS_SOUL_GROUND_RAY_DISTANCE then
        XLog.Warning("[ChaosSoul] 目标脚下未找到有效地面，跳过本次生成，不继承浮空高度。")
        return nil
    end
    return {
        x = targetPosition.x,
        y = targetPosition.y - distance + CHAOS_SOUL_GROUND_CLEARANCE,
        z = targetPosition.z,
    }
end

function XChar7013:SpawnChaosDoppelganger()
    -- 当前 FightTarget 优先反映本次攻击目标；失效时才回退锁定目标。
    local targetUuid = self._proxy:GetFightTargetId(self._uuid)
    if not targetUuid or targetUuid == 0 or not self._proxy:CheckNpc(targetUuid) then
        local _, lockTargetUuid = self._proxy:GetLockTarget()
        targetUuid = lockTargetUuid
    end
    if not targetUuid or targetUuid == 0 or targetUuid == self._uuid or not self._proxy:CheckNpc(targetUuid)
        or self._proxy:IsNpcDead(targetUuid) then
        return
    end

    local targetPosition = self._proxy:GetNpcPosition(targetUuid)
    local targetRotation = self._proxy:GetNpcRotation(targetUuid)
    if not targetPosition or not targetRotation then
        return
    end
    local spawnPosition = self:GetChaosSoulSpawnPosition(targetPosition)
    if not spawnPosition then return end

    -- 与主干重复触发时的处理一致：旧魂体先回收，场上最多保留一只。
    self:ClearChaosDoppelganger()
    self._chaosDoppelgangerUuid = self._proxy:GenerateNpc(
        CHAOS_DOPPELGANGER_TEMPLATE_ID,
        CHAOS_DOPPELGANGER_CAMP,
        spawnPosition,
        targetRotation,
        true, -- 跳过出生状态。
        false -- 灵魂资源不交给场景自动显隐/加载控制；外形与连线仍由既有入口管理。
    )
    if not self._chaosDoppelgangerUuid or self._chaosDoppelgangerUuid <= 0 then
        self._chaosDoppelgangerUuid = nil
        return
    end
    self:SyncChaosDoppelgangerLife(targetUuid, self._chaosDoppelgangerUuid)
    self._chaosDoppelgangerSourceUuid = targetUuid
    self._proxy:AddNpcFlag(self._chaosDoppelgangerUuid, CHAOS_SOUL_LOCK_LIFE_FLAG)
    self._chaosSoulOwnedLockLife = true
    for _, magicId in ipairs(CHAOS_DOPPELGANGER_BUFF_MAGIC_IDS) do
        self._proxy:ApplyMagic(self._uuid, self._chaosDoppelgangerUuid, magicId, 1)
    end
    self:BeginChaosSoulHover(self._chaosDoppelgangerUuid)
    self:UpdateChaosSoulHover()
end

function XChar7013:ClearChaosTransientStates()
    for _, buffKind in ipairs(CHAOS_TRANSIENT_BUFFS) do
        if self._proxy:CheckBuffByKind(self._uuid, buffKind) then
            self._proxy:RemoveBuff(self._uuid, buffKind)
        end
    end
end

---二阶大招起手时按资源C快照添加附伤资格；之后每条子弹帧自行用“执行Buff条件”判断。
---资源在动作末段再清空，故本次大招的12条附伤判定不会受清空影响。
function XChar7013:ApplyChaosTier2ExtraDamageBuffs(skillActionId)
    if skillActionId ~= CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
        return
    end

    local energy = self._proxy:GetNpcAttribValue(self._uuid, CHAOS_TIER2_EXTRA_DAMAGE_ENERGY_ATTRIB) or 0
    local tier = math.min(CHAOS_TIER2_EXTRA_DAMAGE_MAX_TIER, math.max(0, math.floor(energy / CHAOS_TIER2_EXTRA_DAMAGE_STEP)))
    for index = 1, CHAOS_TIER2_EXTRA_DAMAGE_MAX_TIER do
        local buffId = CHAOS_TIER2_EXTRA_DAMAGE_BUFF_FIRST_ID + index - 1
        if index <= tier then
            if not self._proxy:CheckBuffByKind(self._uuid, buffId) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
            end
        elseif self._proxy:CheckBuffByKind(self._uuid, buffId) then
            -- 防止本次大招被中断后仍有长时资格Buff残留，下一次低能量大招误触发附伤。
            self._proxy:RemoveBuff(self._uuid, buffId)
        end
    end
end

-- UUID仅在同一个本体/关卡中复用，避免切关后对同号的新Actor执行清理。
function XChar7013:GetChaosSixWingAvatarInstance()
    local instance = self._chaosSixWingAvatarInstance
    local level = self._proxy.Level
    if not instance or instance.level ~= level or not level
        or level:GetActor(self._uuid) ~= instance.parent
        or level:GetActor(instance.uuid) ~= instance.npc then return nil end
    return instance
end

-- 初始化时预创建并缓存隐藏；本体尚未注册时由Update补一次，不在大招中临时创建。
function XChar7013:PrepareChaosSixWingAvatar()
    if self._chaosSixWingAvatarLeavingLevel or self._chaosSixWingAvatarPrepareFailed
        or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then return end
    local level = self._proxy.Level
    local parent = level and level:GetActor(self._uuid)
    if not parent or not parent.IsLocalControl then return end
    local instance = self:GetChaosSixWingAvatarInstance()
    if instance then return instance end
    self:ClearChaosSixWingAvatar(true)
    local action = parent.SkillActionComponent and parent.SkillActionComponent.CurrentSkillAction
    if action and action.Id == CHAOS_TWO_WING_FIRST_BALL3_ACTION_ID then return end
    local ok, uuid = pcall(self._proxy.GenerateNpcForParent, self._proxy,
        self._uuid, CHAOS_SIX_WING_AVATAR_TEMPLATE_ID, self._proxy:GetNpcCamp(self._uuid),
        self._proxy:GetNpcPosition(self._uuid), self._proxy:GetNpcRotation(self._uuid), true)
    if not ok or not uuid or uuid <= 0 then
        self._chaosSixWingAvatarPrepareFailed = true
        XLog.Warning("[ChaosSixWingAvatar] 初始化小卡失败，请核对7113模板及模型资源；" .. tostring(uuid))
        return
    end
    instance = { uuid = uuid, level = level, parent = parent, npc = level:GetActor(uuid), ownedHide = true }
    self._chaosSixWingAvatarInstance = instance
    -- 预创建的演出小卡初始化即免疫投技；复用实例时不重复施加。
    self._proxy:ApplyMagic(self._uuid, uuid, CHAOS_SIX_WING_AVATAR_THROW_IMMUNITY_MAGIC_ID, 1, 0, 1)
    self._proxy:ApplyMagic(self._uuid, uuid, CHAOS_SIX_WING_AVATAR_PAUSE_IMMUNITY_MAGIC_ID, 1, 0, 1)
    self._proxy:ApplyMagic(self._uuid, uuid, CHAOS_SIX_WING_AVATAR_TEMP_IMMUNITY_MAGIC_ID, 1, 0, 1)
    -- 隐藏先于模型异步完成，准备期间也不显示默认出生/站立姿态。
    self._proxy:SetNpcJointActive(uuid, "Default", false)
    self:FollowChaosSixWingAvatar(instance)
    return instance
end

-- 演出子NPC仅跟随本体，不参与选招/伤害/物理推挤，也不每帧发送传送同步。
function XChar7013:FollowChaosSixWingAvatar(state)
    local instance = self:GetChaosSixWingAvatarInstance()
    if not instance or (state ~= instance and self._chaosSixWingAvatar ~= state)
        or state.uuid ~= instance.uuid then return end
    local parent, avatar = instance.parent, instance.npc
    if not parent.IsLocalControl or not avatar.IsLocalControl then return end
    local root = avatar.NodeComponent and avatar.NodeComponent.Root
    if root and instance.colliderRoot ~= root and IsClient then
        local colliders = root:GetComponentsInChildren(typeof(CS.UnityEngine.Collider), true)
        for index = 0, colliders.Length - 1 do
            if colliders[index] then colliders[index].enabled = false end
        end
        instance.colliderRoot = root
    end
    if avatar.MoveComponent then
        avatar.MoveComponent:SetPosition(parent.Position)
        avatar.MoveComponent:SetRotation(parent.Rotation)
    end
end

function XChar7013:FollowChaosSixWingAvatarRender(state)
    if self._chaosSixWingAvatar ~= state then return end
    self:FollowChaosSixWingAvatar(state)
    local instance = self:GetChaosSixWingAvatarInstance()
    if not instance or instance.uuid ~= state.uuid then return end
    local parentRoot = instance.parent.RLNpc and instance.parent.RLNpc.Transform
    local avatarRoot = instance.npc.RLNpc and instance.npc.RLNpc.Transform
    if parentRoot and avatarRoot and instance.npc.IsLocalControl then
        avatarRoot.position = parentRoot.position
        avatarRoot.rotation = parentRoot.rotation
    end
end

function XChar7013:BeginChaosSixWingAvatar(skillActionId)
    if skillActionId ~= CHAOS_TWO_WING_FIRST_BALL3_ACTION_ID
        or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self._proxy:IsNpcBackState(self._uuid) then return end
    local parent = self._proxy.Level:GetActor(self._uuid)
    local action = parent and parent.SkillActionComponent and parent.SkillActionComponent.CurrentSkillAction
    if not parent or not parent.IsLocalControl or not action or action.Id ~= skillActionId
        or action.ElapsedTime >= CHAOS_SIX_WING_AVATAR_HIDE_TIME then return end
    local old = self._chaosSixWingAvatar
    if old and old.castId == action.CastId and old.actionId == action.Id then return end
    self:ClearChaosSixWingAvatar()
    local instance = self:GetChaosSixWingAvatarInstance()
    if not instance then
        XLog.Warning("[ChaosSixWingAvatar] 初始化小卡尚未创建，本次不在大招中临时补建。")
        return
    end
    local state = { uuid = instance.uuid, actionId = action.Id, castId = action.CastId, phase = "loading" }
    self._chaosSixWingAvatar = state
    self:FollowChaosSixWingAvatar(state)
    if chaosSoulBeforeRender then
        state.renderCallback = function()
            local success, err = pcall(self.FollowChaosSixWingAvatarRender, self, state)
            if not success and self._chaosSixWingAvatar == state then
                XLog.Warning("[ChaosSixWingAvatar] 小卡跟随失败，清理本次演出；" .. tostring(err))
                self:ClearChaosSixWingAvatar()
            end
        end
        chaosSoulBeforeRender("+", state.renderCallback)
    end
    self:UpdateChaosSixWingAvatar()
end

function XChar7013:HideChaosSixWingAvatar(skillActionId)
    local state = self._chaosSixWingAvatar
    if not state or (skillActionId and skillActionId ~= state.actionId) then return end
    if state.phase == "hidden" then return end
    -- 加载晚到超过3秒也只隐藏保留，不补播、不销毁预创建实例。
    state.phase = "hidden"
    local instance = self:GetChaosSixWingAvatarInstance()
    if not instance or instance.uuid ~= state.uuid then return end
    if not instance.ownedHide then
        self._proxy:SetNpcJointActive(instance.uuid, "Default", false)
        instance.ownedHide = true
    end
    if instance.npc.IsLocalControl
        and self._proxy:CheckNpcCurrentAction(instance.uuid, CHAOS_SIX_WING_AVATAR_ACTION_ID) then
        self._proxy:AbortAction(instance.uuid, true)
    end
    -- 三项普通Buff仍按5/5/3秒自然计时；母动作结束才清本次残留。
end

function XChar7013:UpdateChaosSixWingAvatar()
    if self._chaosSixWingAvatarLeavingLevel then return end
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self:ClearChaosSixWingAvatar(true)
        return
    end
    local instance = self:GetChaosSixWingAvatarInstance()
    if not instance then
        self:PrepareChaosSixWingAvatar()
        return
    end
    if self._proxy:IsNpcDead(instance.uuid) then
        self:ClearChaosSixWingAvatar(true)
        return
    end
    local state = self._chaosSixWingAvatar
    if not state then
        -- 预创建阶段保持完整三维逻辑位置，模型隐藏，不持续注册渲染回调。
        self:FollowChaosSixWingAvatar(instance)
        return
    end
    local parent, avatar = instance.parent, instance.npc
    local action = parent.SkillActionComponent and parent.SkillActionComponent.CurrentSkillAction
    if self._proxy:IsNpcBackState(self._uuid) or not parent.IsLocalControl or not avatar.IsLocalControl
        or not action or action.Id ~= state.actionId or action.CastId ~= state.castId then
        self:ClearChaosSixWingAvatar()
        return
    end
    self:FollowChaosSixWingAvatar(state)
    if action.ElapsedTime >= CHAOS_SIX_WING_AVATAR_HIDE_TIME then
        self:HideChaosSixWingAvatar(state.actionId)
        return
    end
    if state.phase ~= "loading" or not avatar.RLNpc or not avatar.RLNpc.LoadCompleted then return end
    local templateAction = avatar.SkillActionComponent and avatar.SkillActionComponent.SkillTable[CHAOS_SIX_WING_AVATAR_ACTION_ID]
    if not templateAction or templateAction.Template.Animation ~= "Attack53"
        or templateAction.Template.CastTime < CHAOS_SIX_WING_AVATAR_HIDE_TIME then
        XLog.Warning("[ChaosSixWingAvatar] 7113001动作模板不正确，请核对Attack53、释放时间及起手效果导出。")
        self:ClearChaosSixWingAvatar()
        return
    end
    self._proxy:SetNpcAnimationLayer(state.uuid, 0)
    if not self._proxy:CastActionEx(state.uuid, CHAOS_SIX_WING_AVATAR_ACTION_ID, action.ElapsedTime, 0) then
        XLog.Warning("[ChaosSixWingAvatar] 7113001起手失败，清理本次演出。")
        self:ClearChaosSixWingAvatar()
        return
    end
    state.phase = "playing"
    self._proxy:SetNpcJointActive(state.uuid, "Default", true)
    instance.ownedHide = false
end

-- 默认只清单次演出并保留隐藏NPC；销毁/离关显式传true。
function XChar7013:ClearChaosSixWingAvatar(destroyInstance)
    local state = self._chaosSixWingAvatar
    self._chaosSixWingAvatar = nil -- 先解除Cast所有权，避免Abort/移Buff事件重入。
    if state and state.renderCallback and chaosSoulBeforeRender then
        chaosSoulBeforeRender("-", state.renderCallback)
        state.renderCallback = nil
    end
    local instance = self:GetChaosSixWingAvatarInstance()
    if destroyInstance then self._chaosSixWingAvatarInstance = nil end
    if not instance then
        self._chaosSixWingAvatarInstance = nil
        return
    end
    if not instance.ownedHide then
        self._proxy:SetNpcJointActive(instance.uuid, "Default", false)
        instance.ownedHide = true
    end
    local npc = instance.npc
    if npc.IsLocalControl then
        if self._proxy:CheckNpcCurrentAction(instance.uuid, CHAOS_SIX_WING_AVATAR_ACTION_ID) then
            self._proxy:AbortAction(instance.uuid, true)
        end
        for _, buffId in ipairs(CHAOS_SIX_WING_AVATAR_EFFECT_BUFFS) do
            if self._proxy:CheckBuffByKind(instance.uuid, buffId) then
                self._proxy:RemoveBuff(instance.uuid, buffId)
            end
        end
    end
    if not destroyInstance then return end
    -- 销毁前退出物理/显示；释放自己持有的一层隐藏，不影响别的隐藏来源。
    local root = npc.NodeComponent and npc.NodeComponent.Root
    if root and IsClient then
        local colliders = root:GetComponentsInChildren(typeof(CS.UnityEngine.Collider), true)
        for index = 0, colliders.Length - 1 do
            if colliders[index] then colliders[index].enabled = false end
        end
    end
    self._proxy:SetNpcActive(instance.uuid, false)
    if instance.ownedHide then
        self._proxy:SetNpcJointActive(instance.uuid, "Default", true)
        instance.ownedHide = false
    end
    if npc.IsLocalControl then self._proxy:DestroyNpc(instance.uuid) end
end

function XChar7013:OnLeaveLevel(npcUUID, isPlayer, isMasterPlayer, levelId)
    Base.OnLeaveLevel(self, npcUUID, isPlayer, isMasterPlayer, levelId)
    if npcUUID ~= self._uuid then return end
    self._chaosSixWingAvatarLeavingLevel = true
    self:ClearChaosSixWingAvatar(true)
end

function XChar7013:OnEnterLevel(npcUUID, isPlayer, isMasterPlayer, levelId)
    Base.OnEnterLevel(self, npcUUID, isPlayer, isMasterPlayer, levelId)
    if npcUUID ~= self._uuid then return end
    self._chaosSixWingAvatarLeavingLevel = false
    self._chaosSixWingAvatarPrepareFailed = false
    self:PrepareChaosSixWingAvatar()
end

function XChar7013:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end
    if eventName == "ChaosSixWingAvatarStart" then
        self:BeginChaosSixWingAvatar(skillActionId)
    elseif eventName == "ChaosSixWingAvatarHide" then
        self:HideChaosSixWingAvatar(skillActionId)
    elseif eventName == "ChaosLaunchField" then
        self:LaunchChaosField()
    elseif eventName == "ChaosTier2CoreFxStart" then
        self:StartChaosTier2CoreFx(skillActionId)
    elseif eventName == "ChaosYellowComboCheck" then
        self:MarkChaosYellowCombo(skillActionId, keyFrameId)
    elseif eventName == "MosterLink" then
        self:CreateChaosBlue3Links(skillActionId)
    elseif eventName == "ChaosClearBlueLinks" then
        if CHAOS_BLUE_LINK_ACTIONS[skillActionId] then
            self:ClearChaosBlueFirstLink()
        end
    elseif eventName == "ChaosClearField" then
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        if skillActionId == CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
            self:ClearChaosDoppelganger()
        end
    elseif eventName == "Doppelganger" then
        self:SpawnChaosDoppelganger()
    elseif eventName == "ChaosS5DoublePull" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013880, 1)
    elseif eventName == "ChaosSSSuperCompute" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013873, 1)
    elseif eventName == "ChaosSSExitLightning" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013874, 1)
    elseif eventName == "ChaosSS3QteDamage" then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7013875, 1)
    elseif eventName == "ChaosExecute" then
        self:LaunchChaosAttackCoreField()
    elseif eventName == "UltBuffCheck" then
        self:ApplyChaosTier2ExtraDamageBuffs(skillActionId)
    elseif eventName == "ChaosTier2ResourceConvert" then
        self:ConvertChaosTier2Core2Resource()
    elseif eventName == "ChaosForwardTeleport" and skillActionId == CHAOS_TIER2_CORE2_ACTION_ID then
        -- 一次提交前向位移，让角色控制器处理场景阻挡；受阻时保留实际落点，不传送补足距离。
        local position = self._proxy:GetNpcPosition(self._uuid)
        local targetPosition = self._proxy:GetNpcOffsetPositionByFacing(
            self._uuid, { x = 0, y = 0, z = 0 }, CHAOS_TIER2_CORE2_FORWARD_TELEPORT_DISTANCE)
        self._proxy:MoveNpc(self._uuid, {
            x = targetPosition.x - position.x,
            y = targetPosition.y - position.y,
            z = targetPosition.z - position.z,
        })
    elseif eventName == "LinkCoreSkill" then
        self:TryCastChaosTier2Core2(skillActionId)
    elseif eventName == "ChaosDowngradeResourceCompensate" then
        self:ConvertChaosSecondBallLayerOnDowngrade()
    elseif eventName == "ChaosClearTransientStates" then
        self:ClearChaosTransientStates()
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        if skillActionId == CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
            self:ClearChaosDoppelganger()
        end
    end
end

function XChar7013:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    if self._chaosSixWingAvatar and self._chaosSixWingAvatar.actionId == skillActionId then
        self:ClearChaosSixWingAvatar()
    end
    self:PruneChaosAttackSpRecovery()
    if skillActionId == CHAOS_COMBAT_EXIT_DOWNGRADE_ACTION_ID and self._chaosCombatExitDowngradePlaying then
        self._chaosCombatExitDowngradeExited = true
    end
    local specialBallState = self._chaosSpecialBallCombo
    if specialBallState and specialBallState.actionId == skillActionId then
        self:ClearChaosSpecialBallCombo()
    end
    if skillActionId == CHAOS_TIER2_CORE2_ACTION_ID then
        self:ClearChaosTier2CoreFx()
    elseif skillActionId == CHAOS_TIER2_CORE1_ACTION_ID and self._chaosTier2CoreFx then
        self._chaosTier2CoreFx.pendingFirstExit = true
    end
    if not self._proxy:CheckBuffByKind(self._uuid, CHAOS_SPECIAL_ATTACK_WINDOW_BUFF) then
        self:ClearChaosSpecialAttackDirectionBuffs()
    end
    local yellowState = self._chaosYellowCombo
    if yellowState and yellowState.actionId == skillActionId
        and self._chaosYellowComboPopping ~= yellowState then
        self:ClearChaosYellowCombo()
    end
    local ballSnapshot = self._chaosSixWingBallConsumeSnapshot
    if ballSnapshot and ballSnapshot.skillActionId == skillActionId then
        self._chaosSixWingBallConsumeSnapshot = nil
    end
    if CHAOS_CORE_CAMERA_ACTIONS[skillActionId] then
        self:ClearChaosAttackCameraBranch()
    end
    if CHAOS_SPECIAL_ATTACK_LINK_ACTIONS[skillActionId] then
        self:ClearChaosSpecialAttackLink()
    end
    if CHAOS_BLUE_LINK_ACTIONS[skillActionId] then
        if isAbort then
            self:ClearChaosBlue3Links()
        else
            self:ClearChaosBlueFirstLink()
        end
    end
    if skillActionId == CHAOS_TIER2_EXTRA_DAMAGE_ACTION_ID then
        -- 动作退出后清资源B/C；中断同样结算并清领域/灵魂，不把资源带到下次二大。
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_B_CLEAR_MAGIC_ID, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHAOS_RESOURCE_C_CLEAR_MAGIC_ID, 1)
        self:ClearChaosField()
        self:ClearChaosAttackCoreField()
        self:ClearChaosDoppelganger()
    end
    -- 领域由一阶 701350112 的 ChaosLaunchField 创建，不能随一阶 Action 退出删除。
    -- 它由二阶 701350211 的 ChaosClearField，以及换人、死亡和 Terminate 收口。
    self:ClearChaosTransientStates()
    self:EndUltimateUiBlock()
end

---@param inCombat boolean
function XChar7013:OnCombatStateChange(inCombat)
    Base.OnCombatStateChange(self, inCombat)
    if inCombat == false then
        self:ClearChaosTier2CoreFx()
        -- 斩杀领域仍立即清；一阶大招表现等晚到的ChaosLaunchField后再清。
        self:ClearChaosAttackCoreField()
        if not self._chaosCombatExitHandled then
            self._chaosCombatExitHandled = true
            self:ScheduleChaosCombatExitCleanup()
        end
    elseif inCombat == true then
        self:CancelChaosCombatExitCleanup()
        self._chaosCombatExitHandled = false
        -- 仅取消尚未起手的请求；已开始的7013803仍由自身帧和退出清理收口。
        self._chaosCombatExitDowngradePending = false
        if not self._chaosCombatExitDowngradePlaying then self:ReleaseChaosCombatExitTree() end
    end
end

function XChar7013:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    if outNpcUUID == self._uuid then self:ClearChaosSixWingAvatar() end
    -- 换入或真正退后台立即停树；换出留场仍等下一次Update再交接AI。
    if inNpcUUID == self._uuid or outNpcUUID == self._uuid
        and (self._proxy:IsNpcBackState(self._uuid) or self._proxy:GetCharState(self._uuid) ~= Stay) then
        self:RefreshChaosStateTreeControl()
    end
    Base.OnSwitchChar(self, outNpcUUID, inNpcUUID, keyId, switchContext)
    if outNpcUUID ~= self._uuid then
        return
    end
    -- 留场助战与退后台都属于自身换出，立即回收灵魂、外形弹和连接表现。
    self:ClearChaosDoppelganger()
    self:ClearChaosCombatExitDowngrade()
    self:ClearChaosTier2CoreFx()
    self._chaosSixWingBallConsumeSnapshot = nil
    self:ClearChaosAttackCameraBranch()
    self:ClearChaosYellowCombo()
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    self:ClearChaosSpecialAttackLink()
    self:ClearChaosBlue3Links()
    self:ClearChaosField()
    self:ClearChaosAttackCoreField()
    self:ClearChaosTransientStates()
    self:EndUltimateUiBlock()
end

function XChar7013:OnNpcDieEvent(npcUUID)
    local avatar = self._chaosSixWingAvatarInstance
    if npcUUID == self._uuid or (avatar and npcUUID == avatar.uuid) then
        self:ClearChaosSixWingAvatar(true)
    end
    if npcUUID == self._chaosDoppelgangerUuid or npcUUID == self._chaosDoppelgangerSourceUuid then
        self:ClearChaosDoppelganger()
        return
    end
    if npcUUID ~= self._uuid then
        return
    end
    self:ClearChaosSixWingCoreQualification()
    self:ClearChaosApproachTask()
    self:ClearChaosCombatExitDowngrade()
    self:ClearChaosTier2CoreFx()
    self._chaosSixWingBallConsumeSnapshot = nil
    self:ClearChaosYellowCombo()
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    self:RefreshChaosStateTreeControl()
    self:ClearChaosAttackCameraBranch()
    self:ClearChaosSpecialAttackLink()
    self:ClearChaosBlue3Links()
    self:ClearChaosField()
    self:ClearChaosAttackCoreField()
    self:ClearChaosDoppelganger()
    self:ClearChaosTransientStates()
    self:EndUltimateUiBlock()
end

function XChar7013:CancelControl()
    self:ClearChaosSixWingAvatar()
    self:ClearChaosCombatExitDowngrade()
    self:ClearChaosField()
    self:ClearChaosApproachTask()
    self._chaosApproachPauseNpc = false
    self:FlushChaosDoppelgangerDestroy(true)
    Base.CancelControl(self)
end

function XChar7013:Terminate()
    self._chaosSixWingAvatarLeavingLevel = true
    self:ClearChaosSixWingAvatar(true)
    self:ClearChaosCameraDitherBlock()
    self:ClearChaosAttackSpRecovery()
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, CHAOS_RESOURCE_B_ATTRIB)
    self:ClearChaosSixWingCoreQualification()
    self._chaosWasBackstage = false
    self:ClearChaosApproachTask()
    self._chaosApproachPauseNpc = false
    self._proxy:UnregisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcAIDisable, self._uuid)
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcAIReset, self._uuid)
    self:ClearChaosCombatExitDowngrade()
    self._chaosSixWingBallConsumeSnapshot = nil
    self:ClearChaosYellowCombo()
    self:ClearChaosSpecialBallCombo()
    self:ClearChaosSpecialAttackDirectionBuffs()
    if self._proxy:CheckActorExist(self._uuid) then
        self:SyncChaosStageUi(nil)
        self:SetChaosStateTreeEnabled(false)
        -- 退出角色脚本时恢复默认 BaseLayer，避免角色对象复用时遗留二/六翅动作层。
        self._proxy:SetNpcAnimationLayer(self._uuid, CHAOS_STAGE_ONE_ANIMATOR_LAYER)
        if self._chaosAiModeActive then self._proxy:NpcStopMove(self._uuid) end
    end
    self._chaosAiModeActive = false
    self._chaosStateTreeAI = false
    self._chaosPausedStateTree = false
    self._chaosPausedStateTreeExecutor = false
    self:ClearChaosAttackCameraBranch()
    self:ClearChaosSpecialAttackLink()
    self:ClearChaosBlue3Links()
    self:ClearChaosField()
    self:ClearChaosAttackCoreField()
    self:ClearChaosDoppelganger()
    self:FlushChaosDoppelgangerDestroy(true)
    self:ClearChaosTransientStates()
    self:ClearChaosResourceEnergies(true)
    self:EndUltimateUiBlock()
    self:ClearChaosTier2CoreFx(true)
    Base.Terminate(self)
end

---进入跳跃隐藏武器
function XChar7013:OnEnterJumpWeaponHide()
 self._proxy:ApplyMagic(self._uuid, self._uuid, 7013008, 1,0,1)
 self._proxy:ApplyMagic(self._uuid, self._uuid, 7013010, 1,0,1)
 self._proxy:LaunchMissile(self._uuid, self._uuid, 701399902, 701399902, 1)
end

---退出跳跃隐藏武器
function XChar7013:OnExitJumpWeaponShow()
 self._proxy:ApplyMagic(self._uuid, self._uuid, 7013009, 1,0,1)
  self._proxy:ApplyMagic(self._uuid, self._uuid, 7013011, 1,0,1)
 self._proxy:LaunchMissile(self._uuid, self._uuid, 701399901, 701399901, 1)
end

return XChar7013
