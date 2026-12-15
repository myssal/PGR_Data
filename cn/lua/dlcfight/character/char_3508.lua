--v49
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Common/XFightBase")
local OpeningMissileDebug = require("Common/XOpeningMissileDebug")
local DEBUG_OPENING_MISSILE = true -- 临时调试，关闭后不监听额外子弹事件。

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---7.0 卡尔斯玩家角色
---@class XChar3508 : XFightBase
---@field _airCombatDialogueQueue table[] 台词待播队列
---@field _airCombatDialogueFinishTime number|false 当前台词结束时刻
---@field _haveCharInitialized boolean 首帧角色初始化是否完成
---@field _pendingModeBuffId number|false 首帧初始化前收到的模式标记
---@field _pendingDistanceBuffId number|false 首帧初始化前收到的传送标记
---@field _attackCharged boolean
---@field _attackPressTime false|number
---@field _burstFireCameraShakeNextTime false|number
---@field _bufferedDodgeExpireTime false|number
---@field _bufferedFireCharged boolean
---@field _bufferedFireExpireTime false|number
---@field _cameraSwayAxisX number
---@field _cameraSwayAxisY number
---@field _appliedCameraSwayAxisX number 已生效的横向压弯方向
---@field _turnCameraShakeNextTime false|number
---@field _hitFeedbackNextTime false|number
---@field _damageFeedbackNextTime false|number
---@field _damageCameraSuppressUntil false|number 受击冲击期间抑制较弱震屏
---@field _enemyTargetNextTime false|number
---@field _enemyTargetUUID number|false
---@field _combatSignalNpcUUID number 当前订阅战斗信号的3510运行时UUID，0表示未订阅
---@field _flyForwardMoveStopped boolean 阶段结束停飞，切距离时保持到下次进入空战
---@field _forwardFlightPhase number|false 当前持续前飞阶段
---@field _forwardFlightStartedAt number|false 当前场前飞开始时刻
---@field _forwardFlightSpeed number|false 本场已应用前飞速度，仅递增
---@field _forwardFlightAfterExplosion boolean 当前场已发生大恒星爆炸，保持连续前飞
---@field _forwardFlightExplosionAt number|false 爆炸后加速开始时刻
---@field _forwardFlightNextUpdate number|false 前飞速度下次更新时间
---@field _forwardFlightParam table|false 复用的前飞增量参数
---@field _battleKnockbackCameraState table|false 专用击退临时跟随、后拉和FOV恢复时钟
---@field _battleKnockbackState table|false 专用吹飞起点、时长和减速参数，使用NPC时间
---@field _forwardFlightRecoveryActive boolean|nil 爆炸后吹飞结束，按Boss剩余流程补回至原近处附近
---@field _interactionNoiseStates table<string, table>|nil 交互噪声分组请求及持续时间
---@field _interactionNoiseActive boolean|nil 是否占用相机噪声通道
---@field _interactionNoiseGain number|nil 当前平滑噪声增益
---@field _interactionNoiseLastAt number|nil 上次噪声包络更新时间
---@field _flightCameraNoiseActive boolean
---@field _flightCameraNoiseNextTime false|number
---@field _flightCameraNoiseMagicId number
---@field _flightCameraNoiseMoveUntil false|number 操控停止后的气流尾留时间
---@field _flightCameraCompositionReleased boolean|nil 收尾Timeline已接管，不重挂空战构图
---@field _flightCameraDownActive boolean|nil 爆炸后的下移构图补偿已启用
---@field _flightCameraDownKnockbackFinished boolean|nil 本阶段专用击退和临时镜头恢复已结束
---@field _nearFlightCameraLookUp boolean 本场爆炸后开始上仰，停飞/换场清理
---@field _flightCameraSwayBuffId number
---@field _flyCameraFollowActive boolean
---@field _flySwayHandleId number
---@field _flySwayPlaying boolean
---@field _lastCameraSwayToggleTime false|number
---@field _moveShakeActive boolean
---@field _moveShakeBuffId number 当前移动微震Buff
---@field _nextDodgeTime number
---@field _nextFireTime number
---@field _phase number|nil
---@field _flyCombatMode number|nil
---@field _baseFlyCombatParam XNpcFlyCombatModeParam|nil
---@field _fireTargetPosition table|nil
---@field _phaseExtraBuffList number[]|false
---@field _playerDistanceIndex number
---@field _targetSearchDebugCount number
---@field _targetSearchDebugTime number
local XChar3508 = XDlcScriptManager.RegCharScript(3508, "XChar3508", Base)

local INTERACTION_NOISE_PROFILE = "AirCombatInteractionNoise"
local INTERACTION_NOISE_URL = "Assets/Product/Camera/DLCNoise/Noise/AirCombatInteractionNoise.asset"
local CONFIG_NOISE_BUFF_DURATIONS = {
    [3510204] = 0.1,
    [3510205] = 0.4,
    [3510206] = 3.4,
    [3510207] = 1.9,
    [3510208] = 0.45,
    [3510209] = 1.9,
    [3510216] = 3.2,
    [3510219] = 0.25,
    [3510220] = 0.2,
    [3510222] = 0.3,
    [3510210] = 0.45,
    [3510211] = 3,
    [3510217] = 0.45,
    [3510218] = 3,
}
local INTERACTION_NOISE_CONFIG = {} -- 交互震动已改由Buff配置触发CameraNoise

-- 3510204同时供吼叫与激光使用，仅16/17的范围子弹使用低强度持续段。



--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Camp2 = ENpcCampType.Camp2
local NormalMonster = ENpcKind.NormalMonster
local EliteMonster = ENpcKind.EliteMonster
local BossMonster = ENpcKind.BossMonster
local ForbidCheckOnAir = ENpcFlag.ForbidCheckOnAir
local Fly = ENpcFlySubMode.Fly
local Move = EFlyCombatControlMask.Move
local rad = math.rad
local sin = math.sin
local cos = math.cos
local pi = math.pi
local sqrt = math.sqrt
local max = math.max
local min = math.min
local ceil = math.ceil
local remove = table.remove
local Death = ENpcAction.Death
local Dying = ENpcAction.Dying
local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local concat = table.concat
local NpcAddBuff = EWorldEvent.NpcAddBuff
local DramaQteResult = EWorldEvent.DramaQteResult
local MissileHit = EWorldEvent.MissileHit
local CombatSignal = EWorldEvent.CombatSignal
local ToLevel = ECombatSignalFlow.ToLevel
local EFlyCombatControlMask = EFlyCombatControlMask
local ENpcOperationKey = ENpcOperationKey
local ipairs = ipairs
local pairs = pairs
local tostring = tostring

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

-- 距离档只切角色位置；相机使用基础3508配置，不额外挂距离偏移/FOV Buff。
local PLAYER_POSITION_BY_DISTANCE_INDEX = {
    [1] = { x = 5177.5, y = 1365, z = 9000 }, -- 近
    [2] = { x = 5177.5, y = 1365, z = 8900 }, -- 中，一阶段默认位置
    [3] = { x = 5177.5, y = 1365, z = 8850 }, -- 远
}
local PLAYER_DISTANCE_NAME_BY_INDEX = {
    [1] = "近处",
    [2] = "中处",
    [3] = "远处",
}
---传送 Buff 对应的距离档位。
local PLAYER_DISTANCE_INDEX_BY_BUFF_ID = {
    [3508009] = 1,
    [3508010] = 2,
    [3508011] = 3,
}
local MISSILE_LAUNCH_CONFIG_LIST = {
    { LAUNCH_ID = 350800405, DEPTH = "outer", HEIGHT = "top", SIDE = "left" }, -- 上外左
    { LAUNCH_ID = 350800406, DEPTH = "outer", HEIGHT = "top", SIDE = "right" }, -- 上外右
    { LAUNCH_ID = 350800407, DEPTH = "inner", HEIGHT = "middle", SIDE = "left" }, -- 内收左
    { LAUNCH_ID = 350800408, DEPTH = "inner", HEIGHT = "middle", SIDE = "right" }, -- 内收右
    { LAUNCH_ID = 350800409, DEPTH = "outer", HEIGHT = "bottom", SIDE = "left" }, -- 下外左
    { LAUNCH_ID = 350800410, DEPTH = "outer", HEIGHT = "bottom", SIDE = "right" }, -- 下外右
    { LAUNCH_ID = 350800411, DEPTH = "outer", HEIGHT = "middle", SIDE = "left" }, -- 中外左
    { LAUNCH_ID = 350800412, DEPTH = "outer", HEIGHT = "middle", SIDE = "right" }, -- 中外右
    { LAUNCH_ID = 350800413, DEPTH = "inner", HEIGHT = "top", SIDE = "left" }, -- 上内左
    { LAUNCH_ID = 350800414, DEPTH = "inner", HEIGHT = "top", SIDE = "right" }, -- 上内右
    { LAUNCH_ID = 350800415, DEPTH = "outer", HEIGHT = "top", SIDE = "left" }, -- 正上外偏左
    { LAUNCH_ID = 350800416, DEPTH = "outer", HEIGHT = "top", SIDE = "right" }, -- 正上外偏右
    { LAUNCH_ID = 350800417, DEPTH = "outer", HEIGHT = "bottom", SIDE = "left" }, -- 正下外偏左
    { LAUNCH_ID = 350800418, DEPTH = "outer", HEIGHT = "bottom", SIDE = "right" }, -- 正下外偏右
    { LAUNCH_ID = 350800419, DEPTH = "inner", HEIGHT = "top", SIDE = "left" }, -- 正上内偏左
    { LAUNCH_ID = 350800420, DEPTH = "inner", HEIGHT = "top", SIDE = "right" }, -- 正上内偏右
    { LAUNCH_ID = 350800421, DEPTH = "inner", HEIGHT = "bottom", SIDE = "left" }, -- 正下内偏左
    { LAUNCH_ID = 350800422, DEPTH = "inner", HEIGHT = "bottom", SIDE = "right" }, -- 正下内偏右
    -- 2026-10-15 补充：填 yaw 28° / 48° 两个空档，外圈 10 -> 18、内圈 8 -> 16
    { LAUNCH_ID = 350800423, DEPTH = "outer", HEIGHT = "top", SIDE = "left" }, -- 斜上外左
    { LAUNCH_ID = 350800424, DEPTH = "outer", HEIGHT = "top", SIDE = "right" }, -- 斜上外右
    { LAUNCH_ID = 350800425, DEPTH = "outer", HEIGHT = "bottom", SIDE = "left" }, -- 斜下外左
    { LAUNCH_ID = 350800426, DEPTH = "outer", HEIGHT = "bottom", SIDE = "right" }, -- 斜下外右
    { LAUNCH_ID = 350800427, DEPTH = "outer", HEIGHT = "top", SIDE = "left" }, -- 上外斜中左
    { LAUNCH_ID = 350800428, DEPTH = "outer", HEIGHT = "top", SIDE = "right" }, -- 上外斜中右
    { LAUNCH_ID = 350800429, DEPTH = "outer", HEIGHT = "bottom", SIDE = "left" }, -- 下外斜中左
    { LAUNCH_ID = 350800430, DEPTH = "outer", HEIGHT = "bottom", SIDE = "right" }, -- 下外斜中右
    { LAUNCH_ID = 350800431, DEPTH = "inner", HEIGHT = "top", SIDE = "left" }, -- 内收斜上左
    { LAUNCH_ID = 350800432, DEPTH = "inner", HEIGHT = "top", SIDE = "right" }, -- 内收斜上右
    { LAUNCH_ID = 350800433, DEPTH = "inner", HEIGHT = "bottom", SIDE = "left" }, -- 内收斜下左
    { LAUNCH_ID = 350800434, DEPTH = "inner", HEIGHT = "bottom", SIDE = "right" }, -- 内收斜下右
    { LAUNCH_ID = 350800435, DEPTH = "inner", HEIGHT = "top", SIDE = "left" }, -- 内收上偏左
    { LAUNCH_ID = 350800436, DEPTH = "inner", HEIGHT = "top", SIDE = "right" }, -- 内收上偏右
    { LAUNCH_ID = 350800437, DEPTH = "inner", HEIGHT = "bottom", SIDE = "left" }, -- 内收下偏左
    { LAUNCH_ID = 350800438, DEPTH = "inner", HEIGHT = "bottom", SIDE = "right" }, -- 内收下偏右
}
local MISSILE_TEMPLATE_ID = 35080000
--玩家发射出去的子弹
-- 开场独立使用 New 配置；出生点和散射角度由开场发射器表控制。
local OPENING_MISSILE_TEMPLATE_ID = 350800501
local OPENING_TRACK_MISSILE_TEMPLATE_ID = 350800502 -- 发射时判断目标距离；追踪延迟0.25秒，1秒内4→150、50度内收拢；不由Lua回收。
local OPENING_CLOSE_TRACK_MISSILE_TEMPLATE_ID = 350800505
local OPENING_STRAIGHT_FIRE_DISTANCE = 10
local OPENING_CLOSE_TRACK_DISTANCE = 15
local OPENING_CLOSE_TRACK_LAUNCH_IDS = { left = 350800536, right = 350800537 }
local OPENING_MISSILE_LAUNCH_CONFIG_LIST = {}
for _, launchId in ipairs({ 350800511, 350800512, 350800519, 350800520, 350800527, 350800528 }) do
    local config = MISSILE_LAUNCH_CONFIG_LIST[launchId - 350800500]
    OPENING_MISSILE_LAUNCH_CONFIG_LIST[#OPENING_MISSILE_LAUNCH_CONFIG_LIST + 1] = {
        LAUNCH_ID = launchId,
        DEPTH = config.DEPTH,
        HEIGHT = config.HEIGHT,
        SIDE = config.SIDE,
    }
end
local OPENING_TARGET_BUFF_ID = 3510001

-- 当前导弹目标，后续确认其来源后替换
local INPUT_COOLDOWN = 0.15
local ATTACK_BUFFER_TIME = 0.1
local BATTLE_FIRE_COOLDOWN = 0.24
local BATTLE_ATTACK_BUFFER_TIME = 0.25
local BATTLE_BUFFERED_CLICK_LIMIT = 2
local DODGE_BUFFER_TIME = 0.1
-- 闪避冷却中的输入缓存时长
local DODGE_ACTION_ID = 3508001
local HIT_ACTION_IDS = { 3508002, 3508003 }
local ATTACK_CHARGE_TIME = 0.3
local FORWARD_FIRE_DISTANCE = 500
local FORWARD_FIRE_RANDOM_RADIUS = 10
-- 无目标时，围绕前方基准终点随机落点的半径（米）
local FLY_COMBAT_AIM_PARAM = {
    OFFSET_X = 0,
    OFFSET_Y = 0.5,
    MIN_DISTANCE = 0,
    MAX_DISTANCE = 1000,
    SMOOTH_TIME = 0.05,
    SCALE = 1,
}
---空战控制面板参数：进入空战前覆盖 FlyCombatConfig.tab 的默认手感，只写需要改的字段。
---偏移宽 = 左右最大偏移（MaxOffsetLeft / MaxOffsetRight），偏移高 = 上下最大偏移（MaxOffsetUp / MaxOffsetDown）。
---开场空战独立参数：仅由3508012开启，始终关闭瞄准。
local OPENING_FLY_COMBAT_PARAM = {
    ForwardMoveSpeed = 0, -- 开场空战关闭自动前飞
    MaxOffsetLeft = 2,
    MaxOffsetRight = 2,
    MaxOffsetUp = 1.7,
    MaxOffsetDown = 1.3,
    OffsetMoveSpeed = 5,
    OffsetReturnSpeed = 3,
    InputAcceleration = 105,
    InputDeceleration = 85,
    FlyBlendSpeed = 2.5,
    FlyBlendStopSpeed = 3,
    BounceDistance = 0,
    BounceSpeed = 0,
    BounceLockDuration = 0,
    CollisionRetriggerCooldown = 0,
}

local FLY_COMBAT_STOP_PARAM = { ForwardMoveSpeed = 0 }
local BATTLE_SIGNAL_NPC_ID = 3510
local BATTLE_AI_PHASE_BUFF_ID_BY_PHASE = { [1] = 3510001, [2] = 3510002 }
local NUCLEAR_QTE_MISSILE_ID = 350800601
local NUCLEAR_QTE_LAUNCH_ID = 350800601
local FORWARD_FLIGHT_REFRESH_INTERVAL = 0.1
local FORWARD_FLIGHT_PHASE_CONFIG = {
    [1] = { StartSpeed = 2.4, CruiseSpeed = 2.5, CruiseRampSeconds = 35, PostExplosionAcceleration = 0.4, FinishTolerance = 10 },
    [2] = { StartSpeed = 2.5, CruiseSpeed = 2.6, CruiseRampSeconds = 35, PostExplosionAcceleration = 0.4, FinishTolerance = 10 },
}
local FLY_COMBAT_PARAM = {
    MaxOffsetLeft = 8.5, -- 左右各8.5米，三个距离档共用。
    MaxOffsetRight = 8.5,
    MaxOffsetUp = 2.5, -- 上移最大2.5米，相机上下统一跟随。
    MaxOffsetDown = 1.5,
    OffsetMoveSpeed = 8.5, -- 满舵偏移移动速度
    OffsetReturnSpeed = 4, -- 松手回中速度
    InputAcceleration = 105, -- 输入加速度
    InputDeceleration = 85, -- 输入减速度
    FlyBlendSpeed = 2.5, -- 方向动画混合加速速率
    FlyBlendStopSpeed = 3, -- 方向动画混合回正速率
    BounceDistance = 0, -- 碰撞反弹距离
    BounceSpeed = 0, -- 碰撞反弹速度
    BounceLockDuration = 0, -- 反弹锁定时长
    CollisionRetriggerCooldown = 0, -- 反弹后再触发碰撞的冷却
}
-- 通过现有相机属性效果添加死区缓跟；退出时移除并恢复原配置。
local FLY_CAMERA_FOLLOW_BUFF_ID = 3508110
-- 上下共用基础相机跟随参数，不按面板区域切换。
local NEAR_FLY_COMBAT_PARAM = {
    MaxOffsetLeft = 8.5,
    MaxOffsetRight = 8.5,
    MaxOffsetUp = 2.5,
    MaxOffsetDown = 1.5,
    OffsetMoveSpeed = 8.5,
}
---八方向组合倾斜：相机旋转偏移只采用一条有效配置，斜向需使用组合Buff。
local FLY_CAMERA_SWAY_BUFF_BY_AXIS = {
    [-1] = { [-1] = 3508128, [0] = 3508122, [1] = 3508126 },
    [0] = { [-1] = 3508125, [0] = 0, [1] = 3508124 },
    [1] = { [-1] = 3508129, [0] = 3508123, [1] = 3508127 },
}
-- 各距离共用纯操控倾斜；清理旧版近档基础上仰和方向组合，避免残留叠加。
local LEGACY_NEAR_FLIGHT_CAMERA_PITCH_BUFF_IDS = { 3508115, 3508142, 3508143, 3508144, 3508145, 3508146, 3508147, 3508148, 3508149 }
-- 结尾空战使用独立半强度配置，八方向对应原操控倾斜。
local BATTLE_FLY_CAMERA_SWAY_BUFF_BY_AXIS = {
    [-1] = { [-1] = 3508178, [0] = 3508172, [1] = 3508176 },
    [0] = { [-1] = 3508175, [0] = 0, [1] = 3508174 },
    [1] = { [-1] = 3508179, [0] = 3508173, [1] = 3508177 },
}
-- 爆炸后前飞到近处时，使用独立组合效果平滑上仰；不改变相机Y跟随和角色移动范围。
local NEAR_FLIGHT_LOOK_UP_BASE_BUFF_ID = 3508115
local EXPLOSION_CAMERA_DOWN_BUFF_ID = 3508188
local BATTLE_KNOCKBACK_CAMERA_RETURN_DOWN_BUFF_ID = 3508189
local NEAR_FLIGHT_LOOK_UP_SWAY_BUFF_BY_AXIS = {
    [-1] = { [-1] = 3508148, [0] = 3508142, [1] = 3508146 },
    [0] = { [-1] = 3508145, [0] = 0, [1] = 3508144 },
    [1] = { [-1] = 3508149, [0] = 3508143, [1] = 3508147 },
}
local BATTLE_MOVE_SHAKE_BUFF_ID = 3508170
local BATTLE_FLY_CAMERA_NOISE_MAGIC_ID = 3508180
local BATTLE_LONG_HIT_NOISE_BUFF_ID = 3510261
local BATTLE_FLY_CAMERA_TURN_LEFT_MAGIC_ID = 3508181
local BATTLE_FLY_CAMERA_TURN_RIGHT_MAGIC_ID = 3508182
local BATTLE_BREATHING_SWAY_ID = 3508001
local FLY_CAMERA_SWAY_DEAD_ZONE = 0.18
local FLY_CAMERA_SWAY_RELEASE_DEAD_ZONE = 0.08
local FLY_CAMERA_SWAY_TOGGLE_INTERVAL = 0.12
local FLY_CAMERA_NOISE_MAGIC_ID = 3508130
local FLY_CAMERA_IDLE_NOISE_MAGIC_ID = 3508132
local FLY_CAMERA_NOISE_STOP_MAGIC_ID = 3508131
-- 噪声持续1.2秒，每0.8秒续播；NoiseTime不会重置，持续移动时相位连续。
local FLY_CAMERA_NOISE_REFRESH_INTERVAL = 0.8
local FLY_CAMERA_NOISE_MOVE_TAIL = 0.25
local FLY_CAMERA_TURN_LEFT_MAGIC_ID = 3508160
local FLY_CAMERA_TURN_RIGHT_MAGIC_ID = 3508161
local FLY_CAMERA_TURN_SHAKE_INTERVAL = 0.22
-- 仅结尾空战启用自然呼吸，可与独立 CameraNoise 叠加。
local ENABLE_FLIGHT_BREATHING_SWAY = true
---移动微震的启停也用迟滞，避免 GetMoveNormalizedDist 在阈值附近抖动时反复挂/摘。
local MOVE_SHAKE_DEAD_ZONE = 0.15
local MOVE_SHAKE_RELEASE_DEAD_ZONE = 0.08
-- G013 的移动微震 Buff 持续到松手，内部间隔触发，不再轮询补挂。
---结尾开火阶段：一阶段每次点击2颗，二阶段4颗；开场独立保留原蓄力。
local NORMAL_FIRE_PHASE = 1
local BURST_FIRE_PHASE = 2
local OPENING_FLY_COMBAT_MODE = 1
local BATTLE_FLY_COMBAT_MODE = 2
local BATTLE_KNOCKBACK_MISSILE_ID = 3510128
local LASER_MISSILE_IDS = {
    [3510130] = true, [3510131] = true, [3510132] = true,
    [3510133] = true, [3510134] = true, [3510135] = true,
    [3510109] = true, [3510110] = true,
    [351010910] = true, [351010911] = true, [351010912] = true,
    [351010913] = true, [351010914] = true, [351010915] = true,
    [351010916] = true, [351010917] = true, [351010918] = true, [351010919] = true,
}
local BATTLE_KNOCKBACK_IMPACT_SHAKE_MAGIC_ID = 3510210
local BATTLE_KNOCKBACK_AFTER_SHAKE_MAGIC_ID = 3510211
local BATTLE_HIT_SHIELD_BUFF_ID = 3508014
local BATTLE_KNOCKBACK_DISTANCE = 50
local BATTLE_LIGHT_KNOCKBACK_DISTANCE = 15
local BATTLE_LIGHT_KNOCKBACK_DURATION = 1.2
local BATTLE_LIGHT_KNOCKBACK_CAMERA_FOLLOW_BUFF_ID = 3508195
local BATTLE_LIGHT_KNOCKBACK_CAMERA_OFFSET_BUFF_ID = 3508196
local BATTLE_LIGHT_KNOCKBACK_CAMERA_FOV_BUFF_ID = 3508197
local BATTLE_KNOCKBACK_CAMERA_FOLLOW_BUFF_ID = 3508183
local BATTLE_KNOCKBACK_CAMERA_OFFSET_BUFF_ID = 3508184
local BATTLE_KNOCKBACK_CAMERA_FOV_BUFF_ID = 3508185
local BATTLE_KNOCKBACK_CAMERA_RETURN_OFFSET_BUFF_ID = 3508186
local BATTLE_KNOCKBACK_CAMERA_RETURN_FOV_BUFF_ID = 3508187
local BATTLE_KNOCKBACK_CAMERA_RETURN_START_BEFORE_END = 0 -- 后退结束才恢复，避免镜头提前反向回拉。
local BATTLE_KNOCKBACK_CAMERA_RETURN_SECONDS = 3
local BATTLE_FORWARD_RECOVERY_MAX_SPEED = 12 -- 异常晚受击时也不瞬间高速冲回。
local BATTLE_KNOCKBACK_ZERO_PARAM = { ForwardMoveSpeed = 0 }
-- 范围表现弹也会上报MissileHit，只播放其配置Magic，不触发角色受击/命中反馈/污染计数。
-- 大恒星保持命中/爆炸反馈，只不播放玩家受击动作。
local GIANT_MISSILE_NO_HIT_ACTION_IDS = { [3510107] = true, [3510108] = true }
local MISSILE_FEEDBACK_ONLY_IDS = {
    [3510164] = true, -- 挥剑蓄势/余震检测弹，仅执行自身Magic
    [3510163] = true, -- 第一挥剑延迟余震
    [3510136] = true, -- 配置震动范围弹，不触发通用受击反馈
    [3510152] = true, [3510153] = true, [3510154] = true, [3510155] = true, [3510156] = true, [3510157] = true, [3510158] = true, [3510159] = true, [3510160] = true, -- 3510023震屏范围弹

    [3510139] = true, [3510140] = true, [3510141] = true, -- 激光外围噪声，不触发受击/顿帧/污染
    [3510121] = true, -- 大恒星接近震屏：远
    [3510122] = true, -- 大恒星接近震屏：中
    [3510123] = true, -- 大恒星接近震屏：近
    [3510124] = true, -- 死亡余震
    [3510125] = true, -- 一阶段爆炸范围检测
    [3510126] = true, -- 二阶段爆炸范围检测
}
local OPENING_FLY_COMBAT_BUFF_ID = 3508012
local MODE_BUFF_IDS = { 3508002, 3508001, OPENING_FLY_COMBAT_BUFF_ID }
local PHASE_TELEPORT_MAGIC_IDS = {
    [3508001] = 3508010, -- 一阶段：中距离
    [3508002] = 3508011, -- 二阶段：远距离
}
---阶段标识 Buff：3508001 切一阶段，3508002 切二阶段。
local PHASE_BUFF_IDS = {
    [3508001] = NORMAL_FIRE_PHASE,
    [3508002] = BURST_FIRE_PHASE,
}
---结尾两阶段点击齐射数量；共用0.12秒冷却、0.25秒缓存，最多排队两次点击。
local NORMAL_FIRE_COUNT, BURST_FIRE_COUNT = 2, 4
local FIRE_SOUND_MAGIC_BY_PHASE = { [NORMAL_FIRE_PHASE] = 3508300, [BURST_FIRE_PHASE] = 3508301 }
-- 发射震屏配置在 G013 效果表中；一轮齐射只播放一次。
local FIRE_CAMERA_SHAKE_MAGIC = {
    NORMAL = 3508150,
    CHARGED = 3508151,
    BURST = 3508152,
}
local BURST_FIRE_CAMERA_SHAKE_INTERVAL = 0.12
-- 秒，只限制二阶段发射震屏的续播间隔
local MISSILE_HIT_CAMERA_MAGIC_ID = 3508153
local MISSILE_DAMAGE_CAMERA_MAGIC_ID = 3508154
local MISSILE_HIT_PAUSE_BUFF_ID = 3508156
local MISSILE_DAMAGE_PAUSE_BUFF_ID = 3508157
local MISSILE_HIT_FEEDBACK_INTERVAL = 0.24
local MISSILE_DAMAGE_FEEDBACK_INTERVAL = 0.32
local MISSILE_DAMAGE_CAMERA_SUPPRESS_TIME = 0.26

---蓄力齐射：瞄准列表里的目标每个都发一发（优先）；
---目标数不足 chargedMinShotCount 时，剩余子弹打到 BOSS 附近的随机落点；
---总发数不超过 chargedMaxShotCount。
local CHARGED_MIN_SHOT_COUNT = 8
local CHARGED_MAX_SHOT_COUNT = 50
---非目标子弹的目标点：以 BOSS 所在坐标为基准，沿 BOSS 左右方向在这么米以内随机偏移。
local CHARGED_TARGET_SIDE_OFFSET = 35
---找不到 BOSS 时的保底落点距离（米）：角色自身朝向的前方。
local CHARGED_FALLBACK_FORWARD_DISTANCE = 300
---非目标子弹的落点高度：取 BOSS 位置的 Y 加上这段区间内的随机值（米）。
---找不到 BOSS 时保持按角色自身朝向算出的高度。
local CHARGED_FIRE_HEIGHT_OFFSET_MIN = 320
local CHARGED_FIRE_HEIGHT_OFFSET_MAX = 350
---敌人阵营：空战关卡里怪物生成在 Camp2。
local ENEMY_CAMP_TYPE = Camp2
---敌方（BOSS）标识 Buff：里昂斯一阶段 / 二阶段标记，带着其中任意一个就算敌人。
---初始没有目标（或目标失效）时，会按这个列表在场上找 BOSS 并设置成 FightTarget。
local ENEMY_IDENTITY_BUFF_IDS = { 3510001, 3510002 }
---敌方 Npc 类型：怪物类 Npc 直接按敌人处理，不依赖阵营配置（3510 的 Kind 是 BossMonster）。
local ENEMY_NPC_KINDS = { NormalMonster, EliteMonster, BossMonster }
---BOSS 查找刷新间隔（秒）：与开火模式无关，Update 里按这个频率常驻刷新。
local ENEMY_TARGET_SEARCH_INTERVAL = 0.5
---临时调试：打开后每秒打印一次目标搜索过程（阵营 / Kind / 标识 Buff / 搜索结果），最多 20 条。
---确认完请改成 false。
local DEBUG_TARGET_SEARCH = true
---阶段附加 Buff 配置：切到该阶段时挂上这一组，切走时按 Kind（这里用 Buff id，表里 AA 列需填自己的 id）摘掉上一组。
---一阶段 = 3508006身上特效 + 3508003屏幕特效；二阶段 = 3508007 + 3508004。
local PHASE_EXTRA_BUFF_LIST = {
    [NORMAL_FIRE_PHASE] = { 3508006, 3508003 },
    [BURST_FIRE_PHASE] = { 3508007, 3508004 },
}

local EMPTY_LIST = {}

---台词需求63-75行；字幕走已有DramaCaption，76/77不接入。
---duration为中文ACB时长兜底；播放队列优先查询当前语种Cue的实际时长。
local AIR_COMBAT_DIALOGUE = {
    [63] = { npc = 3510, cv = 100024060, duration = 31.369 },
    [64] = { npc = 3508, cv = 100024061, duration = 4.578 },
    [65] = { npc = 3508, cv = 100024062, duration = 4.550 },
    [66] = { npc = 3508, cv = 100024063, duration = 2.250 },
    [67] = { npc = 3510, cv = 100024064, duration = 3.939 },
    [69] = { npc = 3508, cv = 100024066, duration = 2.500 },
    [70] = { npc = 3508, cv = 100024067, duration = 7.400 },
    [71] = { npc = 3508, cv = 100024068, duration = 9.840 },
    [72] = { npc = 3508, cv = 100024069, duration = 8.788 },
    [73] = { npc = 3510, cv = 100024070, duration = 5.290 },
    [74] = { npc = 3510, cv = 100024071, duration = 5.300 },
    [75] = { npc = 3510, cv = 100024072, duration = 12.579 },
}
local AIR_COMBAT_CONTAMINATION_HIT_COUNT = 3 -- 首版：累计3颗不同敌弹命中提示一次污染；可按演出调整。
local AIR_COMBAT_DIALOGUE_TAIL = 0.45 -- DramaCaption字幕尾留300ms，再留150ms句间间隔。

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
local _outerLaunchPool = {}
local _innerLaunchPool = {}
local _salvoLaunchConfigs = {}
local _innerLaunchConfigs = {}
local _launchBag = {}
local _chargedTargets = {}
local _targetSearchParts = {}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function XChar3508:ScriptInit(isGainControl)
    self._openingTrackedMissiles, self._openingTrackedMissileNextCheck = nil, nil
    Base.ScriptInit(self, isGainControl)
    self._openingMissileDebug = nil
    self._haveCharInitialized = false
    self._pendingModeBuffId = false
    self._pendingDistanceBuffId = false
    self._airCombatDialogueQueue = {}
    self._airCombatDialogueFinishTime = false
    self._airCombatDialogueHitMissiles = {}
    self._airCombatDialogueHitCount = 0
    if not isGainControl then
        self._airCombatDialogueSeen = {}
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---监听开场、阶段与传送Buff；传送不会选择新的空战模式。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar3508:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    if not self._haveCharInitialized then
        if buffId == OPENING_FLY_COMBAT_BUFF_ID or PHASE_BUFF_IDS[buffId] then
            self._pendingModeBuffId = buffId
        elseif PLAYER_DISTANCE_INDEX_BY_BUFF_ID[buffId] then
            self._pendingDistanceBuffId = buffId
        end
        return
    end
    if buffId == 3510304 or buffId == 3510305 then
        if self._uuid == self._proxy:GetLocalPlayerNpcId() and self._flyCombatMode == BATTLE_FLY_COMBAT_MODE then
            -- 等实际击飞事件再切段，不用NPC时间延迟推测第一段的结束。
            self:ClearSwordPreKnockbackShake()
            local started = self:PlayBattleLightKnockback(true, buffId == 3510304 and 3 or 4.5,
                buffId == 3510304 and 3508241 or 3508240, 0.6)
            if started then
                self._proxy:ApplyMagic(self._uuid, self._uuid, buffId == 3510304 and 351030400 or 351030500, 1, 0, 1)
                self._proxy:ApplyMagic(self._uuid, self._uuid, buffId == 3510304 and 3510306 or 3510307, 1, 0, 1)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 3510300, 1, 0, 1)
            end
        end
        return
    end
    if CONFIG_NOISE_BUFF_DURATIONS[buffId] then
        local now = self._proxy:GetFightTime()
        self._configuredNoiseUntil = math.max(self._configuredNoiseUntil or 0, now + CONFIG_NOISE_BUFF_DURATIONS[buffId])
    end
    if INTERACTION_NOISE_CONFIG[buffId] then
        self:RequestInteractionNoise(buffId)
        return
    end
    if buffId == 3508230 then
        self:OnContaminationHit()
        return
    end
    if buffId == OPENING_FLY_COMBAT_BUFF_ID then
        self:ClearContamination()
        self._phase = NORMAL_FIRE_PHASE
        self:ApplyPhaseExtraBuffs(nil)
        self:EnterFlyCombatMode(OPENING_FLY_COMBAT_MODE)
        return
    end
    local distanceIndex = PLAYER_DISTANCE_INDEX_BY_BUFF_ID[buffId]
    if distanceIndex then
        self:SetPlayerPositionByDistanceIndex(distanceIndex)
        return
    end
    local phase = PHASE_BUFF_IDS[buffId]
    if not phase then
        return
    end
    self:EnterFlyCombatMode(BATTLE_FLY_COMBAT_MODE)
    -- 重复挂阶段标记时也补该阶段的附加Buff。
    self:SetPhase(phase)
    local teleportMagicId = PHASE_TELEPORT_MAGIC_IDS[buffId]
    if teleportMagicId then
        self._proxy:ApplyMagic(self._uuid, self._uuid, teleportMagicId, 1, 0, 0)
    end
end

---收到亚利乌斯本次3510024第4秒通知后，自己向自己发射根节点绑定弹。
function XChar3508:HandleLuaEvent(eventType, args)
    Base.HandleLuaEvent(self, eventType, args)
    if eventType == EFightLuaEvent.AriusNuclearQTE then return end -- 暂停9秒绑定护盾外观。
    if eventType ~= EFightLuaEvent.AriusNuclearQTE or not self._haveCharInitialized
        or self._uuid ~= self._proxy:GetLocalPlayerNpcId() or args.TargetNpcUUID ~= self._uuid
        or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE or self._phase ~= BURST_FIRE_PHASE
        or args.SkillActionId ~= 3510024 or args.CastId < 0 then return end
    if self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckNpc(args.SourceNpcUUID) then return end
    local template = self._proxy:GetNpcTemplate(args.SourceNpcUUID)
    if not template or template.Id ~= BATTLE_SIGNAL_NPC_ID then return end
    if self._nuclearQteSourceUUID == args.SourceNpcUUID and self._nuclearQteCastId == args.CastId then return end
    self._proxy:RemoveCurrentNpcMissileByTemplateId(NUCLEAR_QTE_MISSILE_ID)
    if self._proxy:LaunchMissile(self._uuid, self._uuid, NUCLEAR_QTE_LAUNCH_ID, NUCLEAR_QTE_MISSILE_ID, 1) then
        self._nuclearQteSourceUUID, self._nuclearQteCastId = args.SourceNpcUUID, args.CastId
    end
end

---二阶段护盾存在时不进入受击动作；只看现有Buff，不把护盾外观当免疫标记。
---@return boolean
function XChar3508:HasBattleHitShield()
    return self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and self._phase == BURST_FIRE_PHASE
        and self._proxy:TryQueryBuffLevel(self._uuid, BATTLE_HIT_SHIELD_BUFF_ID)
end

---真实攻击弹命中自己时随机受击；范围表现弹不触发，普通受击不缓存。
---@param missileUUID number
---@param targetNpcUUID number
---@param launcherNpcUUID number
---@return nil
function XChar3508:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if not self._haveCharInitialized or not self._flyCombatMode then
        return
    end
    if launcherNpcUUID == self._uuid then
        if self._proxy:CheckNpc(targetNpcUUID) and self:IsEnemyNpcKind(targetNpcUUID) and not self._proxy:IsNpcDead(targetNpcUUID) then
            self:PlayMissileHitFeedback(targetNpcUUID, false)
        end
        return
    end
    if targetNpcUUID ~= self._uuid then
        return
    end
    if not self._proxy:CheckNpc(launcherNpcUUID) or not self:IsEnemyNpcKind(launcherNpcUUID) then
        return
    end
    local hasMissileTemplate, missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local phase1SwordHit = false
    if hasMissileTemplate and missileTemplateId == 3510111 then
        local hasAction, actionId = self._proxy:GetMissileActionId(missileUUID)
        local hasTime, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(launcherNpcUUID)
        if hasAction and actionId == 3510015 and hasTime then
            phase1SwordHit = true
            if self._uuid == self._proxy:GetLocalPlayerNpcId() then
                local firstSwing = elapsed < 7
                self._swordPreKnockbackShakeActive = true
                self._proxy:ApplyMagic(self._uuid, self._uuid, firstSwing and 3510294 or 3510295, 1, 0, 1)
                self._proxy:ApplyMagic(self._uuid, self._uuid, firstSwing and 3510302 or 3510303, 1, 0, 1)
                self._proxy:ApplyMagic(self._uuid, self._uuid, 3510299, 1, 0, 1)
            end
        end
    end
    if hasMissileTemplate and (missileTemplateId == 3510161 or missileTemplateId == 3510162) then
        -- 第一段震屏由命中Magic开始，实际击飞时再切第二段。
        if self._uuid == self._proxy:GetLocalPlayerNpcId() then
            self._swordPreKnockbackShakeActive = true
            self._proxy:ApplyMagic(self._uuid, self._uuid, 3510299, 1, 0, 1)
        end
        return
    end
    if not hasMissileTemplate or MISSILE_FEEDBACK_ONLY_IDS[missileTemplateId] then
        return
    end
    if missileTemplateId == BATTLE_KNOCKBACK_MISSILE_ID then
        self:PlayBattleKnockbackHitAction(missileUUID)
        return
    end
    -- 激光用子弹自身的 3510200/3510251 处理高频镜头震动与顿帧，不叠加通用受击镜头反馈；
    -- 仍继续下方的激光命中计数与受击动作逻辑。
    if not LASER_MISSILE_IDS[missileTemplateId] and not phase1SwordHit then
        self:PlayMissileHitFeedback(self._uuid, true, missileTemplateId == 3510111)
    end
    if self._flyCombatMode == BATTLE_FLY_COMBAT_MODE
        and self._phase ~= BURST_FIRE_PHASE and not LASER_MISSILE_IDS[missileTemplateId]
        and not (self._airCombatDialogueSeen and self._airCombatDialogueSeen[65])
        and not self._airCombatDialogueHitMissiles[missileUUID] then
        self._airCombatDialogueHitMissiles[missileUUID] = true
        self._airCombatDialogueHitCount = self._airCombatDialogueHitCount + 1
        if self._airCombatDialogueHitCount >= AIR_COMBAT_CONTAMINATION_HIT_COUNT then
            self:QueueAirCombatDialogueRows({ 65 }, self._phase)
        end
    end
    if LASER_MISSILE_IDS[missileTemplateId] then
        self:PlayLaserMissileHitAction()
        return
    end
    if GIANT_MISSILE_NO_HIT_ACTION_IDS[missileTemplateId]
        or self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and self._phase == BURST_FIRE_PHASE then return end -- 大恒星与二阶段都保留命中/爆炸，不播放受击动作。
    if self:HasBattleHitShield() or not self._proxy:CheckNpcCurActionIsDone(self._uuid)
        or not self._proxy:CheckCanCastSkill(self._uuid) then
        return
    end
    local actionId = HIT_ACTION_IDS[self._proxy:Random(1, #HIT_ACTION_IDS)]
    self._proxy:CastAction(self._uuid, actionId)
end

---激光命中沿用角色受击动作，但与通用镜头/顿帧反馈分开处理；震屏和顿帧由激光自己的命中 Magic 控制。
---@return nil
function XChar3508:PlayLaserMissileHitAction()
    if self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and self._phase == BURST_FIRE_PHASE
        or self:HasBattleHitShield() or not self._proxy:CheckNpcCurActionIsDone(self._uuid)
        or not self._proxy:CheckCanCastSkill(self._uuid)
        or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    local actionId = HIT_ACTION_IDS[self._proxy:Random(1, #HIT_ACTION_IDS)]
    self._proxy:CastAction(self._uuid, actionId)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function XChar3508:Update(dt)
    if not self._haveCharInitialized then
        self:CharInit()
    end
    if self._swordPreKnockbackShakeActive and self._proxy:IsNpcDead(self._uuid) then
        self:ClearSwordPreKnockbackShake()
    end
    self:UpdateAirCombatDialogue(dt)
    self:UpdateContamination()
    if not self._flyCombatMode then return end
    local currentTime = self._proxy:GetNpcTime(self._uuid) --攻击间隔CD
    self:UpdateMoveShake()
    local cameraTime = self._proxy:GetFightTime()
    self:UpdateMoveCameraSway(cameraTime)
    self:UpdateFlightCameraNoise(cameraTime)
    self:UpdateEnemyTarget(currentTime)
    self:UpdateForwardFlightSpeed(dt)
    self:UpdateBattleKnockbackCamera()
    self:DebugTargetSearch(currentTime)
    self:UpdateAttackInput(currentTime)

    if self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self:UpdateDodgeInput(currentTime)
    else
        self._bufferedDodgeExpireTime = false
    end
end

---@return nil
-- Only explicitly configured hit Magic 3508230 accumulates contamination.
local CONTAMINATION_HITS_PER_LEVEL = 3
local CONTAMINATION_DECAY_SECONDS = 5

function XChar3508:IsContaminationEnabled()
    return self._uuid == self._proxy:GetLocalPlayerNpcId()
        and self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and self._phase == NORMAL_FIRE_PHASE
end

function XChar3508:SetContaminationLevel(level)
    local previous = self._contaminationLevel or 0
    if previous == level then return end
    if previous > 0 then self._proxy:RemoveBuff(self._uuid, 3508230 + previous) end
    self._contaminationLevel = level
    if level > 0 then self._proxy:ApplyMagic(self._uuid, self._uuid, 3508230 + level, 1, 0, 0) end
end

function XChar3508:ClearContamination()
    self._contaminationHits, self._contaminationDecayAt = 0, nil
    self._contaminationLevel = 0
    for id = 3508231, 3508233 do self._proxy:RemoveBuff(self._uuid, id) end
end

function XChar3508:OnContaminationHit()
    if not self:IsContaminationEnabled() then return end
    self._contaminationDecayAt = self._proxy:GetNpcTime(self._uuid) + CONTAMINATION_DECAY_SECONDS
    local level = self._contaminationLevel or 0
    if level >= 3 then return end
    self._contaminationHits = (self._contaminationHits or 0) + 1
    if self._contaminationHits >= CONTAMINATION_HITS_PER_LEVEL then
        self._contaminationHits = 0
        self:SetContaminationLevel(level + 1)
    end
end

function XChar3508:UpdateContamination()
    if not self._contaminationDecayAt then return end
    if not self:IsContaminationEnabled() then self:ClearContamination(); return end
    local now = self._proxy:GetNpcTime(self._uuid)
    while self._contaminationDecayAt and now >= self._contaminationDecayAt do
        self._contaminationHits = 0
        local level = max(0, (self._contaminationLevel or 0) - 1)
        self:SetContaminationLevel(level)
        self._contaminationDecayAt = level > 0 and self._contaminationDecayAt + CONTAMINATION_DECAY_SECONDS or nil
    end
end

function XChar3508:RequestInteractionNoise(buffId)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or self._flyForwardMoveStopped or self._flightCameraCompositionReleased then return end
    local config = INTERACTION_NOISE_CONFIG[buffId]
    if not config then return end
    local now = self._proxy:GetFightTime()
    self._interactionNoiseStates = self._interactionNoiseStates or {}
    local previous = self._interactionNoiseStates[config.group]
    -- Repeated proximity notifications extend duration without restarting the attack envelope.
    local startTime = previous and now < previous.endTime and previous.startTime or now
    self._interactionNoiseStates[config.group] = {config=config,startTime=startTime,endTime=now+config.duration}
end

function XChar3508:ClearInteractionNoiseGroup(prefix)
    for group in pairs(self._interactionNoiseStates or {}) do
        if string.sub(group,1,#prefix)==prefix then self._interactionNoiseStates[group]=nil end
    end
end

---只查询已完成的战斗资源；避免GetAsset未加载时每帧报错。
function XChar3508:IsInteractionNoiseResourceReady()
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    local manager = fight and fight.FightResourceManager
    return manager and manager.CompletedFightResources:ContainsKey(INTERACTION_NOISE_URL) or false
end

function XChar3508:ClearInteractionNoise()
    if self._interactionNoiseActive and self._uuid == self._proxy:GetLocalPlayerNpcId()
        and self:IsInteractionNoiseResourceReady() then
        local camera = CS.StatusSyncFight.XFightRLManager.Camera
        if camera then camera:Noise(INTERACTION_NOISE_PROFILE,0,0,0) end
    end
    self._interactionNoiseStates = nil
    self._interactionNoiseMissingWarned = false
    self._interactionNoiseActive = false
    self._interactionNoiseGain = 0
    self._interactionNoiseFrequency = nil
    self._interactionNoiseLastAt = nil
    self._flightCameraNoiseMagicId, self._flightCameraNoiseNextTime = 0, false
end

function XChar3508:UpdateInteractionNoise(now)
    local targetGain = 0
    local targetFrequency = self._interactionNoiseFrequency or 1
    for group,state in pairs(self._interactionNoiseStates or {}) do
        if now >= state.endTime then
            self._interactionNoiseStates[group] = nil
        else
            local config = state.config
            local attack = math.min(1,math.max(0,(now-state.startTime)/math.max(.001,config.attack)))
            local release = math.min(1,math.max(0,(state.endTime-now)/math.max(.001,config.release)))
            attack = attack*attack*(3-2*attack)
            release = release*release*(3-2*release)
            local candidateGain = config.gain*attack*release
            if candidateGain > targetGain then
                targetGain = candidateGain
                targetFrequency = config.frequency or 1
            end
        end
    end
    local gain = self._interactionNoiseGain or 0
    local dt = math.min(.1,math.max(0,now-(self._interactionNoiseLastAt or now-.016)))
    local tau = targetGain > gain and .035 or .10
    gain = gain+(targetGain-gain)*(1-math.exp(-dt/tau))
    self._interactionNoiseGain = gain
    self._interactionNoiseLastAt = now
    local frequency = self._interactionNoiseFrequency or targetFrequency
    frequency = frequency+(targetFrequency-frequency)*(1-math.exp(-dt/.12))
    self._interactionNoiseFrequency = frequency
    if targetGain > 0 or gain > .00005 then
        if not self:IsInteractionNoiseResourceReady() then
            if not self._interactionNoiseMissingWarned then
                XLog.Warning("[3508] 交互噪声资源未预加载，保留原操控镜头；请重新进入关卡加载资源。")
                self._interactionNoiseMissingWarned = true
            end
            return false
        end
        self._interactionNoiseMissingWarned = false
        local camera = CS.StatusSyncFight.XFightRLManager.Camera
        if not camera then return false end
        camera:Noise(INTERACTION_NOISE_PROFILE,.15,gain,frequency)
        self._interactionNoiseActive = true
        return true
    end
    if self._interactionNoiseActive then
        if self:IsInteractionNoiseResourceReady() then
            local camera = CS.StatusSyncFight.XFightRLManager.Camera
            if camera then camera:Noise(INTERACTION_NOISE_PROFILE,0,0,0) end
        end
        self._interactionNoiseActive = false
        self._interactionNoiseGain = 0
        self._interactionNoiseFrequency = nil
    end
    return false
end

function XChar3508:ClearFlyCombatMode(skipGameplayCleanup)
    self:ClearInteractionNoise()
    self:ClearContamination()
    self._openingTrackedMissiles, self._openingTrackedMissileNextCheck = nil, nil
    self:ClearFlightCameraPositionOffset()
    self:ClearBattleCombatSignalListener()
    self._flyForwardMoveStopped = false
    self:ClearExplosionCameraDown()
    self:ClearBattleKnockbackShake()
    self:ClearBattleKnockbackCamera()
    self._battleKnockbackState = false
    self._forwardFlightRecoveryActive = false
    self._airCombatDialogueQueue = {}
    self._airCombatDialogueFinishTime = false
    self._attackPressTime = false
    self._attackCharged = false
    self._bufferedFireExpireTime = false
    self._bufferedFireClicks = 0
    self._bufferedFireCharged = false
    self._burstFireCameraShakeNextTime = false
    self._turnCameraShakeNextTime = false
    self._hitFeedbackNextTime = false
    self._damageFeedbackNextTime = false
    self._damageCameraSuppressUntil = false
    self._proxy:RemoveBuff(self._uuid, MISSILE_DAMAGE_PAUSE_BUFF_ID)
    self._bufferedDodgeExpireTime = false
    if self._moveShakeActive then
        self._proxy:RemoveBuff(self._uuid, self._moveShakeBuffId or 3508120)
        self._moveShakeActive = false
    end
    self._moveShakeBuffId = 0
    self:ClearFlightCameraSway()
    self:ClearNearFlightCameraBaseHeight()
    if self._flightCameraNoiseActive and self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self._proxy:ApplyMagic(self._uuid, self._uuid, FLY_CAMERA_NOISE_STOP_MAGIC_ID, 1, 0, 0)
    end
    self._flightCameraNoiseActive = false
    self._flightCameraNoiseNextTime = false
    self._flightCameraNoiseMagicId = 0
    self._flightCameraNoiseMoveUntil = false
    if self._flySwayPlaying then
        self._proxy:StopCameraViewSway(self._flySwayHandleId, 0.5)
        self._flySwayPlaying = false
    end
    if self._flyCameraFollowActive then
        self._proxy:RemoveBuff(self._uuid, 3508114)
        self._proxy:RemoveBuff(self._uuid, FLY_CAMERA_FOLLOW_BUFF_ID)
        self._flyCameraFollowActive = false
    end
    for _, buffId in ipairs(self._phaseExtraBuffList or EMPTY_LIST) do
        self._proxy:RemoveBuff(self._uuid, buffId)
    end
    self._phaseExtraBuffList = false
    if not skipGameplayCleanup and self._flyCombatMode and self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self._proxy:CloseFlyCombat()
        self._proxy:SetCameraIgnoreHeightLerpOnAir(true) -- 恢复框架默认空中高度跟随。
        if self._baseFlyCombatParam then
            self._proxy:SetFlyCombatParam(self._baseFlyCombatParam)
        end
    end
    self._baseFlyCombatParam = nil
    self._forwardFlightParam = false
    self._forwardFlightNextUpdate = false
    self._forwardFlightPhase = false
    self._forwardFlightStartedAt = false
    self._forwardFlightSpeed = false
    self._nearFlightCameraLookUp = false
    self._forwardFlightAfterExplosion = false
    self._forwardFlightExplosionAt = false
    self._flyCombatMode = nil
    self._phase = nil
end

function XChar3508:Terminate()
    if self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self._proxy:RemoveCurrentNpcMissileByTemplateId(NUCLEAR_QTE_MISSILE_ID)
    end
    self._openingMissileDebug = nil
    self._haveCharInitialized = false
    self._pendingModeBuffId = false
    self._pendingDistanceBuffId = false
    -- 退出关卡时Gameplay已先卸载，不再关闭或恢复已销毁的空战Actor。
    self:ClearFlyCombatMode(true)
    Base.Terminate(self)
end

---@param eventType number
---@param eventArgs table
---@return nil
function XChar3508:HandleEvent(eventType, eventArgs)
    if DEBUG_OPENING_MISSILE then
        OpeningMissileDebug.HandleEvent(self, eventType, eventArgs)
    end
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == CombatSignal and eventArgs.Flow == ToLevel then
        if eventArgs.SignalId == 9 or eventArgs.SignalId == 10 then
            self:StopFlyCombatForwardMove()
        end
    end
    if eventType == DramaQteResult and (eventArgs.ClipId == 6 or eventArgs.ClipId == 4) then
        XLog.Warning("收到QTE事件")
        self:Dodge(self._proxy:GetNpcTime(self._uuid))
    end
end

---停飞后的正式剧情接管时清理空战构图；台词Caption不触发此事件。
function XChar3508:OnDramaBegin(dramaName)
    Base.OnDramaBegin(self, dramaName)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or not self._flyForwardMoveStopped then return end
    self:ClearFlightCameraSway()
    self:ClearExplosionCameraDown()
    self:ClearBattleKnockbackShake()
    self:ClearBattleKnockbackCamera()
    self._nearFlightCameraLookUp = false
    self._flightCameraCompositionReleased = true
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---首帧角色初始化：补出生Buff并执行原ScriptInit逻辑。
---@return nil
function XChar3508:CharInit()
    self._proxy:RemoveBuff(self._uuid, 3508220) -- 清除已退役的录制隐藏Buff残留，结束Magic会恢复模型。
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3508000) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3508000, 1, 0, 0)
    end
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3510000) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3510000, 1, 0, 0)
    end
    self:ClearFlyCombatMode()
    -- 开局补锁1血；默认进入开场空战，关闭瞄准。
    if not self._proxy:TryQueryBuffLevel(self._uuid, 1000446) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000446, 1, 0, 0)
    end
    local currentTime = self._proxy:GetNpcTime(self._uuid)
    self._nextFireTime = currentTime
    self._nextDodgeTime = currentTime
    self._enemyTargetUUID = false
    self._enemyTargetNextTime = false
    self._cameraSwayAxisX = 0
    self._cameraSwayAxisY = 0
    self._lastCameraSwayToggleTime = false
    self._flightCameraNoiseActive = false
    self._flightCameraNoiseNextTime = false
    -- 首帧之前的模式事件延后处理；重获控制也按当前仍存在的标记恢复。
    self._haveCharInitialized = true
    local modeBuffId = self._pendingModeBuffId
    self._pendingModeBuffId = false
    if modeBuffId and self._proxy:TryQueryBuffLevel(self._uuid, modeBuffId) then
        self:OnNpcAddBuffEvent(self._uuid, self._uuid, modeBuffId)
    else
        for _, buffId in ipairs(MODE_BUFF_IDS) do
            if self._proxy:TryQueryBuffLevel(self._uuid, buffId) then
                self:OnNpcAddBuffEvent(self._uuid, self._uuid, buffId)
                break
            end
        end
    end
    -- 没有恢复已有模式时，默认开启开场空战；独立开场参数且不开瞄准。
    if not self._flyCombatMode then
        self._phase = NORMAL_FIRE_PHASE
        self:EnterFlyCombatMode(OPENING_FLY_COMBAT_MODE)
    end
    local distanceBuffId = self._pendingDistanceBuffId
    self._pendingDistanceBuffId = false
    if distanceBuffId and self._proxy:TryQueryBuffLevel(self._uuid, distanceBuffId) then
        self:SetPlayerPositionByDistanceIndex(PLAYER_DISTANCE_INDEX_BY_BUFF_ID[distanceBuffId])
    end
    self:SetFlyCombatUi()
end

function XChar3508:SetFlyCombatUi()
    --self._proxy:SetCombatState(true);
    self._proxy:SetSystemFuncEntryEnable(ESystemFunctionType.News, false)
    self._proxy:SetSystemFuncEntryEnable(ESystemFunctionType.Bag, false)
    self._proxy:SetSystemFuncEntryEnable(ESystemFunctionType.Haru2PowerTime, false) -- 当前PT总开关，同时屏蔽功能和能量条。
    self._proxy:SetLevelOperationUiState(EFightUiType.Haru2MainLineControl,ENpcOperationKey.Dodge, self._uuid, 3)
    self._proxy:SetLevelOperationUiState(EFightUiType.Haru2MainLineControl,ENpcOperationKey.Focus, self._uuid, 3)
    self._proxy:SetLevelOperationUiState(EFightUiType.Haru2MainLineControl,ENpcOperationKey.ExSkill, self._uuid, 3)
    self._proxy:SetLevelOperationUiState(EFightUiType.Haru2MainLineControl,ENpcOperationKey.Ball1, self._uuid, 3)
    self._proxy:SetLevelOperationUiState(EFightUiType.Haru2MainLineControl,ENpcOperationKey.Ball2, self._uuid, 3)
    self._proxy:SetLevelOperationUiState(EFightUiType.Haru2MainLineControl,ENpcOperationKey.Ball3, self._uuid, 3)
    self._proxy:SetLevelOperationUiState(EFightUiType.Haru2MainLineControl,ENpcOperationKey.Jump, self._uuid, 3)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._uuid,false)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._uuid,false)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._uuid,false)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._uuid,false)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._uuid,false)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._uuid,false)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._uuid,false)
end

---模式切换时清除输入缓存，保留v3的false哨兵约定。
function XChar3508:ResetFlyCombatInput()
    self._attackPressTime = false
    self._attackCharged = false
    self._bufferedFireExpireTime = false
    self._bufferedFireClicks = 0
    self._bufferedFireCharged = false
    self._burstFireCameraShakeNextTime = false
    self._bufferedDodgeExpireTime = false
end

---默认进入开场模式，标记Buff切换模式；表现接口仅操作本地玩家。
---@param mode number
---@return nil
function XChar3508:EnterFlyCombatMode(mode)
    self._proxy:RemoveBuff(self._uuid, 3508220) -- 空战不保留录制隐藏表现。
    local previousMode = self._flyCombatMode
    self._flyCombatMode = mode
    self._flyForwardMoveStopped = false
    self:ClearExplosionCameraDown()
    self:ClearBattleKnockbackShake()
    self:ClearBattleKnockbackCamera()
    self._battleKnockbackState = false
    self._forwardFlightRecoveryActive = false
    self._nuclearQteSourceUUID, self._nuclearQteCastId = nil, nil
    self._proxy:RemoveCurrentNpcMissileByTemplateId(NUCLEAR_QTE_MISSILE_ID)
    self._proxy:RemoveBuff(self._uuid, BATTLE_HIT_SHIELD_BUFF_ID)
    self._forwardFlightNextUpdate = false
    self._forwardFlightPhase = false
    self._forwardFlightStartedAt = false
    self._forwardFlightSpeed = false
    self._nearFlightCameraLookUp = false
    self._forwardFlightAfterExplosion = false
    self._forwardFlightExplosionAt = false
    self._enemyTargetUUID = false
    self._enemyTargetNextTime = false
    self:ResetFlyCombatInput()
    if not previousMode then
        self._proxy:AddNpcFlag(self._uuid, ForbidCheckOnAir)
        self._proxy:SetNpcGravity(self._uuid, 0, 0)
    end
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    if mode == OPENING_FLY_COMBAT_MODE then
        self._airCombatDialogueStartedPhase = false
        -- 开场空战不播台词，清理结尾模式留下的待播内容。
        local queue = self._airCombatDialogueQueue
        if queue then
            for i = #queue, 1, -1 do
                queue[i] = nil
            end
        end
        self._airCombatDialogueFinishTime = false
    end
    self._baseFlyCombatParam = self._baseFlyCombatParam or self._proxy:GetFlyCombatParam()
    if previousMode and previousMode ~= mode then
        self._proxy:CloseFlyCombat()
    end
    self:ApplyDistanceFlightProfile(self._playerDistanceIndex or 2)
    self:OpenCurrentFlyCombatMode()
    if mode == BATTLE_FLY_COMBAT_MODE then
        self:UpdateBattleCombatSignalListener(self:GetCachedEnemyNpcUUID() or false)
        self:UpdateForwardFlightSpeed(0, true)
    else
        self:ClearBattleCombatSignalListener()
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, FLY_CAMERA_FOLLOW_BUFF_ID, 1, 0, 0)
    self._flyCameraFollowActive = true
    -- 开场不播放自然呼吸；从结尾切回开场时停止已有实例。
    if mode == BATTLE_FLY_COMBAT_MODE and ENABLE_FLIGHT_BREATHING_SWAY then
        if not self._flySwayPlaying then
            self._flySwayHandleId = 3508120
            self._flySwayPlaying = self._proxy:PlayCameraViewSway(self._flySwayHandleId, BATTLE_BREATHING_SWAY_ID, 0.65, false)
        end
    elseif self._flySwayPlaying then
        self._proxy:StopCameraViewSway(self._flySwayHandleId, 0.5)
        self._flySwayPlaying = false
    end
end

---进入或传送后恢复当前模式；开场空战主动关闭瞄准。
function XChar3508:OpenCurrentFlyCombatMode()
    if not self._flyCombatMode or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    self:ClearFlightCameraPositionOffset()
    self._proxy:OpenFlyCombat(Fly, Move + EFlyCombatControlMask.Attack + EFlyCombatControlMask.Dodge)
    local forwardFlightStarted = self._forwardFlightStartedAt ~= false and self._forwardFlightStartedAt ~= nil
    self._proxy:SetFlyCombatForwardMove(self._flyCombatMode == BATTLE_FLY_COMBAT_MODE
        and not self._flyForwardMoveStopped and forwardFlightStarted)
    if self._flyCombatMode == BATTLE_FLY_COMBAT_MODE then
        self._proxy:OpenFlyCombatAim(FLY_COMBAT_AIM_PARAM.OFFSET_X, FLY_COMBAT_AIM_PARAM.OFFSET_Y,
            FLY_COMBAT_AIM_PARAM.MIN_DISTANCE, FLY_COMBAT_AIM_PARAM.MAX_DISTANCE,
            FLY_COMBAT_AIM_PARAM.SMOOTH_TIME, FLY_COMBAT_AIM_PARAM.SCALE)
    else
        self._proxy:CloseFlyCombatAim()
    end
end

---一阶段等击退和镜头恢复结束，再6秒渐入下移；二阶段无专用击退，爆炸后直接过渡。
function XChar3508:ApplyExplosionCameraDown()
    local proxy = self._proxy
    if self._uuid ~= proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or not self._forwardFlightAfterExplosion or self._flightCameraCompositionReleased then return end
    if self._phase == NORMAL_FIRE_PHASE and not self._flightCameraDownKnockbackFinished then return end
    if self._battleKnockbackState or self._battleKnockbackCameraState then return end
    if not proxy:TryQueryBuffLevel(self._uuid, EXPLOSION_CAMERA_DOWN_BUFF_ID) then
        proxy:ApplyMagic(self._uuid, self._uuid, EXPLOSION_CAMERA_DOWN_BUFF_ID, 1, 0, 1)
    end
    self._flightCameraDownActive = true
end

---仅在换场、切阶段、传送或退出时清理；击退恢复保留爆炸后的下移补偿。
function XChar3508:ClearExplosionCameraDown()
    self._flightCameraCompositionReleased = false
    self._flightCameraDownActive = false
    self._flightCameraDownKnockbackFinished = false
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    self._proxy:RemoveBuff(self._uuid, EXPLOSION_CAMERA_DOWN_BUFF_ID)
    self._proxy:RemoveBuff(self._uuid, BATTLE_KNOCKBACK_CAMERA_RETURN_DOWN_BUFF_ID)
end

---清理临时镜头层；退出/传送/阶段切换不让击退效果泄漏到下一段。
function XChar3508:ClearBattleKnockbackCamera()
    if self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self._proxy:RemoveBuff(self._uuid, 3510306)
        self._proxy:RemoveBuff(self._uuid, 3510307)
    end
    local naturalFovId=self._battleNaturalFovBuffId
    self._battleNaturalFovBuffId=nil
    if naturalFovId and self._uuid==self._proxy:GetLocalPlayerNpcId() then
        self._proxy:RemoveBuff(self._uuid,naturalFovId) -- 仅换场/切阶段/新冲击时清理。
    end
    local state = self._battleKnockbackCameraState
    self._battleKnockbackCameraState = false
    if not state or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    if state.fovBuffId then self._proxy:RemoveBuff(self._uuid, state.fovBuffId) end
    for _, buffId in ipairs({ BATTLE_KNOCKBACK_CAMERA_FOLLOW_BUFF_ID, BATTLE_KNOCKBACK_CAMERA_OFFSET_BUFF_ID,
        BATTLE_KNOCKBACK_CAMERA_FOV_BUFF_ID, BATTLE_KNOCKBACK_CAMERA_RETURN_OFFSET_BUFF_ID,
        BATTLE_KNOCKBACK_CAMERA_RETURN_FOV_BUFF_ID, BATTLE_KNOCKBACK_CAMERA_RETURN_DOWN_BUFF_ID,
        BATTLE_LIGHT_KNOCKBACK_CAMERA_FOLLOW_BUFF_ID, BATTLE_LIGHT_KNOCKBACK_CAMERA_OFFSET_BUFF_ID,
        BATTLE_LIGHT_KNOCKBACK_CAMERA_FOV_BUFF_ID }) do
        self._proxy:RemoveBuff(self._uuid, buffId)
    end
end

---命中第一段持续震屏：实际击飞、停飞、换场或退出时按Kind停止。
function XChar3508:ClearSwordPreKnockbackShake()
    if not self._swordPreKnockbackShakeActive then return end
    self._swordPreKnockbackShakeActive = false
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 3510308, 1, 0, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 3510309, 1, 0, 1)
end

---退出/换场时清推飞专用震动；正常结束让3秒余震自然衰减。
function XChar3508:ClearBattleKnockbackShake()
    self:ClearSwordPreKnockbackShake()
    self:ClearInteractionNoiseGroup("knock-")
    if not self._battleKnockbackShakeActive then return end
    self._battleKnockbackShakeActive = false
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 3510214, 1, 0, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 3510215, 1, 0, 1)
end

---3510015专用弹出生时预先启动镜头；实际命中才开始受击和吹飞。
function XChar3508:PrepareBattleKnockbackCamera(missileUUID)
    local proxy = self._proxy
    if self._uuid ~= proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or self._battleKnockbackState or self:HasBattleHitShield()
        or proxy:IsNpcDead(self._uuid) then return end
    local current = self._battleKnockbackCameraState
    if current and current.preparedMissileUUID == missileUUID then return end
    local template = proxy:GetSkillActionTemplate(HIT_ACTION_IDS[1])
    local duration = template and template.BeforeTime + template.CastTime + template.AfterTime or 1.767
    self:StartBattleKnockbackCamera(duration)
    self._battleKnockbackCameraState.preparedMissileUUID = missileUUID
    self._battleKnockbackCameraState.awaitingHitUntil = proxy:GetNpcTime(self._uuid) + 0.6
end

function XChar3508:StartBattleKnockbackCamera(duration, isLight, fovOnly, fovBuffId)
    self:ClearBattleKnockbackCamera()
    local proxy = self._proxy
    if fovOnly then
        -- 二阶段纯FOV：交给Buff自身Duration/BlendOut自然恢复，不挂3508187。
        local id=fovBuffId or BATTLE_LIGHT_KNOCKBACK_CAMERA_FOV_BUFF_ID
        self._battleNaturalFovBuffId=id
        proxy:ApplyMagic(self._uuid, self._uuid, id, 1, 0, 1)
        return
    end
    self._battleKnockbackCameraState = {
        phase = self._phase,
        isLight = isLight == true,
        fovOnly = fovOnly == true,
        fovBuffId = fovBuffId or (isLight and BATTLE_LIGHT_KNOCKBACK_CAMERA_FOV_BUFF_ID or BATTLE_KNOCKBACK_CAMERA_FOV_BUFF_ID),
        hitConfirmed = false, -- 预备镜头未命中时不触发击退结束后的构图。
        restoreAt = proxy:GetNpcTime(self._uuid) + max(0, duration - BATTLE_KNOCKBACK_CAMERA_RETURN_START_BEFORE_END),
    }
    if not fovOnly then
        proxy:ApplyMagic(self._uuid, self._uuid, isLight and BATTLE_LIGHT_KNOCKBACK_CAMERA_FOLLOW_BUFF_ID or BATTLE_KNOCKBACK_CAMERA_FOLLOW_BUFF_ID, 1, 0, 1)
        proxy:ApplyMagic(self._uuid, self._uuid, isLight and BATTLE_LIGHT_KNOCKBACK_CAMERA_OFFSET_BUFF_ID or BATTLE_KNOCKBACK_CAMERA_OFFSET_BUFF_ID, 1, 0, 1)
    end
    proxy:ApplyMagic(self._uuid, self._uuid, self._battleKnockbackCameraState.fovBuffId, 1, 0, 1)
end

---恢复层目标与巡航/爆炸构图一致；过渡3秒，Buff寿命3.5秒，由本地时钟统一清理。
function XChar3508:BeginBattleKnockbackCameraRestore()
    local state = self._battleKnockbackCameraState
    if not state or state.restoreStartedAt then return end
    local proxy = self._proxy
    state.restoreStartedAt = proxy:GetNpcTime(self._uuid)
    local returnOffset = self._flightCameraDownActive and BATTLE_KNOCKBACK_CAMERA_RETURN_DOWN_BUFF_ID
        or BATTLE_KNOCKBACK_CAMERA_RETURN_OFFSET_BUFF_ID
    if not state.fovOnly then proxy:ApplyMagic(self._uuid, self._uuid, returnOffset, 1, 0, 1) end
    proxy:ApplyMagic(self._uuid, self._uuid, BATTLE_KNOCKBACK_CAMERA_RETURN_FOV_BUFF_ID, 1, 0, 1)
    if not state.fovOnly then proxy:RemoveBuff(self._uuid, state.isLight and BATTLE_LIGHT_KNOCKBACK_CAMERA_OFFSET_BUFF_ID or BATTLE_KNOCKBACK_CAMERA_OFFSET_BUFF_ID) end
    proxy:RemoveBuff(self._uuid, state.fovBuffId or (state.isLight and BATTLE_LIGHT_KNOCKBACK_CAMERA_FOV_BUFF_ID or BATTLE_KNOCKBACK_CAMERA_FOV_BUFF_ID))
end

function XChar3508:UpdateBattleKnockbackCamera()
    local state = self._battleKnockbackCameraState
    if not state then return end
    local proxy = self._proxy
    if self._uuid ~= proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or state.phase ~= self._phase
        or not proxy:CheckNpc(self._uuid) or proxy:IsNpcDead(self._uuid) then
        self:ClearBattleKnockbackCamera()
        return
    end
    local now = proxy:GetNpcTime(self._uuid)
    if state.awaitingHitUntil then
        if now < state.awaitingHitUntil then return end
        state.awaitingHitUntil = nil
        self:BeginBattleKnockbackCameraRestore()
    elseif now >= state.restoreAt or not self._battleKnockbackState then
        self:BeginBattleKnockbackCameraRestore()
    end
    if state.restoreStartedAt and now >= state.restoreStartedAt + BATTLE_KNOCKBACK_CAMERA_RETURN_SECONDS then
        self:ClearBattleKnockbackCamera()
        -- 第一下不提前开启原本第二下击退结束后的构图。
        if not state.isLight and state.hitConfirmed then
            self._flightCameraDownKnockbackFinished = true
            self:ApplyExplosionCameraDown()
        end
    end
end

---专用击退弹按完整受击动作时长减速到0，后退约50米；二阶段只位移、不播受击动作。

---@return nil
---动画4.1秒的轻推：不用受击动作，复用现有空战速度/镜头恢复接口。
---@return boolean 是否成功开始本次轻推
function XChar3508:PlayBattleLightKnockback(fovOnly, distance, fovBuffId, duration)
    return self:PlayBattleKnockbackHitAction(nil, true, fovOnly, distance, fovBuffId, duration)
end

function XChar3508:PlayBattleKnockbackHitAction(missileUUID, isLight, fovOnly, distanceOverride, fovBuffId, durationOverride)
    local proxy = self._proxy
    local npcUUID = self._uuid
    if self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or self:HasBattleHitShield() or self._battleKnockbackState
        or npcUUID ~= proxy:GetLocalPlayerNpcId() or proxy:CheckNpcAction(npcUUID, Death) or proxy:CheckNpcAction(npcUUID, Dying) then
        return
    end
    local actionId = HIT_ACTION_IDS[proxy:Random(1, #HIT_ACTION_IDS)]
    local template = proxy:GetSkillActionTemplate(actionId)
    if not template then
        XLog.Error("[3508] 击退弹受击动作配置缺失 actionId=" .. tostring(actionId))
        return
    end
    local duration = durationOverride or (isLight and BATTLE_LIGHT_KNOCKBACK_DURATION or template.BeforeTime + template.CastTime + template.AfterTime)
    if duration <= 0 then return end
    local requiresHitAction = not isLight and self._phase ~= BURST_FIRE_PHASE
    if requiresHitAction then
        proxy:AbortAction(npcUUID, true)
        if not proxy:CastSkillActionNotCheck(npcUUID, actionId, 0, 0) then
            XLog.Error("[3508] 击退弹受击动作释放失败 npcUUID=" .. tostring(npcUUID) .. " actionId=" .. tostring(actionId))
            return
        end
    end
    local distance = distanceOverride or (isLight and BATTLE_LIGHT_KNOCKBACK_DISTANCE or BATTLE_KNOCKBACK_DISTANCE)
    local initialSpeed = 2 * distance / duration
    self._battleKnockbackState = {
        startTime = proxy:GetNpcTime(npcUUID),
        duration = duration,
        initialSpeed = initialSpeed,
        acceleration = -initialSpeed / duration, -- 后退速度幅值的加速度为负数。
        requiresHitAction = requiresHitAction,
        actionId = actionId,
        castId = requiresHitAction and proxy:GetNpcSkillActionCastId(npcUUID, actionId) or -1,
        param = { ForwardMoveSpeed = -initialSpeed },
    }
    local camera = self._battleKnockbackCameraState
    if camera and camera.preparedMissileUUID == missileUUID and camera.awaitingHitUntil then
        camera.awaitingHitUntil = nil
        camera.restoreAt = proxy:GetNpcTime(npcUUID) + max(0, duration - BATTLE_KNOCKBACK_CAMERA_RETURN_START_BEFORE_END)
    else
        self:StartBattleKnockbackCamera(duration, isLight, fovOnly, fovBuffId)
    end
    if self._battleKnockbackCameraState then self._battleKnockbackCameraState.hitConfirmed = true end
    self._forwardFlightRecoveryActive = self._forwardFlightAfterExplosion == true
    proxy:SetFlyCombatForwardMove(true)
    proxy:SetFlyCombatParam(self._battleKnockbackState.param)
    local cameraTime = proxy:GetFightTime()
    self._damageCameraSuppressUntil = cameraTime + MISSILE_DAMAGE_CAMERA_SUPPRESS_TIME
    self._damageFeedbackNextTime = cameraTime + MISSILE_DAMAGE_FEEDBACK_INTERVAL
    self:ClearBattleKnockbackShake()
    self._battleKnockbackShakeActive = true
    if not (isLight and fovOnly and self._phase == BURST_FIRE_PHASE) then
        proxy:ApplyMagic(npcUUID, npcUUID, isLight and 3510217 or BATTLE_KNOCKBACK_IMPACT_SHAKE_MAGIC_ID, 1, 0, 1)
        proxy:ApplyMagic(npcUUID, npcUUID, isLight and 3510218 or BATTLE_KNOCKBACK_AFTER_SHAKE_MAGIC_ID, 1, 0, 1)
    end
    -- 临时跟随/后拉/FOV由独立镜头层恢复，保留基础上仰。
    return true
end

---每帧只更新现有空战速度接口；动作被打断时立即停止后退，不延长受击。
---@return boolean 是否已处理本帧前后速度
function XChar3508:UpdateBattleKnockback()
    local state = self._battleKnockbackState
    if not state then return false end
    local proxy = self._proxy
    self._forwardFlightPositiveUpdateAt = proxy:GetFightTime() -- 后退期间不累计恢复前飞的加速额度。
    local elapsed = max(0, proxy:GetNpcTime(self._uuid) - state.startTime)
    local hasAction, actionId = proxy:TryGetCurrentAction(self._uuid)
    local sameAction = hasAction and actionId == state.actionId
        and proxy:GetNpcSkillActionCastId(self._uuid, state.actionId) == state.castId
    if elapsed >= state.duration or (state.requiresHitAction ~= false and (not sameAction or proxy:CheckNpcCurActionIsDone(self._uuid))) then
        self:BeginBattleKnockbackCameraRestore()
        self._battleKnockbackState = false
        self._forwardFlightNextUpdate = false
        if self._flyForwardMoveStopped then
            proxy:SetFlyCombatForwardMove(false)
            proxy:SetFlyCombatParam(FLY_COMBAT_STOP_PARAM) -- 击退结束后保持停飞。
        else
            proxy:SetFlyCombatParam(BATTLE_KNOCKBACK_ZERO_PARAM) -- 先到0，下一帧恢复前飞。
        end
        return true
    end
    state.param.ForwardMoveSpeed = -max(0, state.initialSpeed + state.acceleration * elapsed)
    proxy:SetFlyCombatParam(state.param)
    return true
end

---爆炸后按真实剩余轴补足连续飞行距离；吹飞增加的距离也统一计入。
---@return number|nil
function XChar3508:GetBattleForwardRecoverySpeed()
    if not self._forwardFlightRecoveryActive or not self._forwardFlightAfterExplosion then return nil end
    local npcUUID = self._combatSignalNpcUUID or 0
    if npcUUID == 0 or not self._proxy:CheckNpc(npcUUID) then return nil end
    local boss = self._proxy:GetActorScriptObject(EScriptType.Npc, npcUUID, BATTLE_SIGNAL_NPC_ID)
    if not boss or not boss.GetForwardFlightPlan then return nil end
    local phase, afterExplosion, remaining = boss:GetForwardFlightPlan()
    if phase ~= self._phase or not afterExplosion or not remaining or remaining <= 0 then return nil end
    local position = self._proxy:GetNpcPosition(self._uuid)
    -- 结尾两阶段允许收尾在近处前后约10米；已有速度足够时不再追求精确终点。
    local config = FORWARD_FLIGHT_PHASE_CONFIG[self._phase]
    local tolerance = config and config.FinishTolerance or 0
    local distance = max(0, PLAYER_POSITION_BY_DISTANCE_INDEX[1].z - position.z - tolerance)
    return min(BATTLE_FORWARD_RECOVERY_MAX_SPEED, distance / remaining)
end

---移动微震：超过阈值挂当前模式的Buff，模式切换或回到释放阈值以下时摘掉（带迟滞）。
---@return nil
function XChar3508:UpdateMoveShake()
    local isLocalPlayer = self._uuid == self._proxy:GetLocalPlayerNpcId()
    local moveDistance = isLocalPlayer and self._proxy:GetMoveNormalizedDist() or 0
    local wantedBuffId = self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and BATTLE_MOVE_SHAKE_BUFF_ID or 3508120
    if self._moveShakeActive and (self._moveShakeBuffId or 3508120) ~= wantedBuffId then
        self._proxy:RemoveBuff(self._uuid, self._moveShakeBuffId or 3508120)
        self._moveShakeActive = false
        self._moveShakeBuffId = 0
    end
    local threshold = self._moveShakeActive and MOVE_SHAKE_RELEASE_DEAD_ZONE or MOVE_SHAKE_DEAD_ZONE
    local hasMoveInput = moveDistance > threshold
    if not hasMoveInput then
        if self._moveShakeActive then
            self._proxy:RemoveBuff(self._uuid, self._moveShakeBuffId or 3508120)
            self._moveShakeActive = false
            self._moveShakeBuffId = 0
        end
        return
    end
    if not self._moveShakeActive then
        self._proxy:ApplyMagic(self._uuid, self._uuid, wantedBuffId, 1, 0, 0)
        self._moveShakeActive = true
        self._moveShakeBuffId = wantedBuffId
    end
end

---把摇杆轴值转为带迟滞的方向，避免零点附近反复切换。
---@param value any
---@param previous number
---@return number
function XChar3508:GetCameraSwayAxis(value, previous)
    if value > FLY_CAMERA_SWAY_DEAD_ZONE then
        return 1
    end
    if value < -FLY_CAMERA_SWAY_DEAD_ZONE then
        return -1
    end
    if previous == 1 and value > FLY_CAMERA_SWAY_RELEASE_DEAD_ZONE then
        return 1
    end
    if previous == -1 and value < -FLY_CAMERA_SWAY_RELEASE_DEAD_ZONE then
        return -1
    end
    return 0
end

---移动只清方向组合；停飞保留基础上仰，切档和退出再清理。
---@param keepLookUp boolean|nil 移动切换时保留3508115，兼容旧实例将它记为方向Buff。
---@return nil
function XChar3508:ClearFlightCameraSway(keepLookUp)
    local buffId = self._flightCameraSwayBuffId
    if buffId and buffId ~= 0 and (buffId ~= NEAR_FLIGHT_LOOK_UP_BASE_BUFF_ID or not keepLookUp) then
        self._proxy:RemoveBuff(self._uuid, buffId)
    end
    if not keepLookUp and buffId ~= NEAR_FLIGHT_LOOK_UP_BASE_BUFF_ID then
        self._proxy:RemoveBuff(self._uuid, NEAR_FLIGHT_LOOK_UP_BASE_BUFF_ID)
    end
    self._flightCameraSwayBuffId = 0
    self._appliedCameraSwayAxisX = 0
end

---只在方向变化时切换一条组合Buff；保持方向时不重复挂载。
---@param currentTime number
---@return nil
function XChar3508:UpdateMoveCameraSway(currentTime)
    local axisX, axisY = 0, 0
    local isLocalPlayer = self._uuid == self._proxy:GetLocalPlayerNpcId()
    if isLocalPlayer then
        local success, stick = self._proxy:TryGetQueryStickAxisWithoutCamera()
        if success and stick then
            axisX, axisY = stick.x, stick.y
        end
    end
    local x = self:GetCameraSwayAxis(axisX, self._cameraSwayAxisX or 0)
    local y = self:GetCameraSwayAxis(axisY, self._cameraSwayAxisY or 0)
    self._cameraSwayAxisX, self._cameraSwayAxisY = x, y
    local swayBuffByAxis = self._flyCombatMode == BATTLE_FLY_COMBAT_MODE
        and BATTLE_FLY_CAMERA_SWAY_BUFF_BY_AXIS or FLY_CAMERA_SWAY_BUFF_BY_AXIS
    local keepLookUp = isLocalPlayer and self._flyCombatMode == BATTLE_FLY_COMBAT_MODE
        and self._forwardFlightAfterExplosion and not self._flightCameraCompositionReleased
    local lookUpRestored = false
    if keepLookUp then
        self:ApplyExplosionCameraDown()
        self._nearFlightCameraLookUp = true
        swayBuffByAxis = NEAR_FLIGHT_LOOK_UP_SWAY_BUFF_BY_AXIS
        -- 基础上仰独立保留；先补基础，再应用含上仰的方向组合，保持现有旋转层选择顺序。
        if not self._proxy:TryQueryBuffLevel(self._uuid, NEAR_FLIGHT_LOOK_UP_BASE_BUFF_ID) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, NEAR_FLIGHT_LOOK_UP_BASE_BUFF_ID, 1, 0, 0)
            lookUpRestored = true
        end
    end
    local wanted = swayBuffByAxis[x][y]
    if wanted == self._flightCameraSwayBuffId and not (lookUpRestored and wanted ~= 0) then
        return
    end
    if wanted ~= 0 and isLocalPlayer and self._lastCameraSwayToggleTime and currentTime - self._lastCameraSwayToggleTime < FLY_CAMERA_SWAY_TOGGLE_INTERVAL then
        return
    end
    local previousAxisX = self._appliedCameraSwayAxisX
    self:ClearFlightCameraSway(keepLookUp)
    if wanted ~= 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, wanted, 1, 0, 0)
    end
    self._flightCameraSwayBuffId = wanted
    self._appliedCameraSwayAxisX = x
    self._lastCameraSwayToggleTime = currentTime
    if isLocalPlayer and self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE and x ~= 0 and x ~= previousAxisX
        and (not self._turnCameraShakeNextTime or currentTime >= self._turnCameraShakeNextTime)
        and (not self._damageCameraSuppressUntil or currentTime >= self._damageCameraSuppressUntil) then
        local leftMagicId = self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and BATTLE_FLY_CAMERA_TURN_LEFT_MAGIC_ID or FLY_CAMERA_TURN_LEFT_MAGIC_ID
        local rightMagicId = self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and BATTLE_FLY_CAMERA_TURN_RIGHT_MAGIC_ID or FLY_CAMERA_TURN_RIGHT_MAGIC_ID
        local turnMagicId = x < 0 and leftMagicId or rightMagicId
        self._proxy:ApplyMagic(self._uuid, self._uuid, turnMagicId, 1, 0, 0)
        self._turnCameraShakeNextTime = currentTime + FLY_CAMERA_TURN_SHAKE_INTERVAL
    end
end

---清理已撤销的上下构图偏移，保留正常零偏移和独立上仰旋转层。
function XChar3508:ClearFlightCameraPositionOffset()
    self._proxy:RemoveBuff(self._uuid, 3508102) -- 清理已取消的距离偏移旧实例。
    self._proxy:RemoveBuff(self._uuid, 3508111) -- FOV由基础3508相机配置提供。
    self._proxy:RemoveBuff(self._uuid, 3508103)
    self._proxy:RemoveBuff(self._uuid, 3508104)
end

---巡航保留低频气流，操控期间增强；松手尾留后回落。续播保持原噪声相位。
---@param currentTime number
---@return nil
function XChar3508:UpdateFlightCameraNoise(currentTime)
    local isLocalPlayer = self._uuid == self._proxy:GetLocalPlayerNpcId()
    if not isLocalPlayer then
        self._flightCameraNoiseActive = false
        self._flightCameraNoiseNextTime = false
        self._flightCameraNoiseMagicId = 0
        self._flightCameraNoiseMoveUntil = false
        return
    end
    -- 吼叫持续噪声 Buff 存续期间拥有唯一 CameraNoise 通道，避免常规续播覆盖。
    if self._flyCombatMode == BATTLE_FLY_COMBAT_MODE
        and self._proxy:TryQueryBuffLevel(self._uuid, BATTLE_LONG_HIT_NOISE_BUFF_ID) then
        return
    end
    if self._cameraSwayAxisX ~= 0 or self._cameraSwayAxisY ~= 0 then
        self._flightCameraNoiseMoveUntil = currentTime + FLY_CAMERA_NOISE_MOVE_TAIL
    end
    if self._configuredNoiseUntil and currentTime < self._configuredNoiseUntil then return end
    if self:UpdateInteractionNoise(currentTime) then return end
    local moving = self._flightCameraNoiseMoveUntil and currentTime < self._flightCameraNoiseMoveUntil
    local movingNoiseMagicId = self._flyCombatMode == BATTLE_FLY_COMBAT_MODE and BATTLE_FLY_CAMERA_NOISE_MAGIC_ID or FLY_CAMERA_NOISE_MAGIC_ID
    local magicId = moving and movingNoiseMagicId or FLY_CAMERA_IDLE_NOISE_MAGIC_ID
    if magicId ~= self._flightCameraNoiseMagicId or not self._flightCameraNoiseNextTime or currentTime >= self._flightCameraNoiseNextTime then
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1, 0, 0)
        self._flightCameraNoiseActive = true
        self._flightCameraNoiseMagicId = magicId
        self._flightCameraNoiseNextTime = currentTime + FLY_CAMERA_NOISE_REFRESH_INTERVAL
    end
end

-- 开场与结尾只认点击，冷却中排队两次点击，不在松开时追加蓄力攻击。
---@param currentTime number
---@return nil
function XChar3508:UpdateAttackInput(currentTime)
    if not self._flyCombatMode then return end
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        self._attackPressTime, self._attackCharged = false, false
        self._bufferedFireExpireTime, self._bufferedFireClicks = false, 0
        return
    end
    self._attackPressTime, self._attackCharged = false, false
    if self._proxy:IsKeyDown(ENpcOperationKey.Attack) then self:BufferFire(currentTime, false) end
    if self._bufferedFireExpireTime then
        if currentTime > self._bufferedFireExpireTime then
            self._bufferedFireExpireTime, self._bufferedFireClicks = false, 0
        elseif self:TryFire(currentTime, self._bufferedFireCharged) then
            if (self._bufferedFireClicks or 0) > 1 then
                self._bufferedFireClicks = self._bufferedFireClicks - 1
            else
                self._bufferedFireExpireTime, self._bufferedFireClicks = false, 0
            end
        end
    end
end

---设置结尾开火阶段：一阶段点击2颗，二阶段点击4颗。
---@param phase number
---@return boolean
function XChar3508:SetPhase(phase)
    if phase ~= NORMAL_FIRE_PHASE and phase ~= BURST_FIRE_PHASE then
        return false
    end

    local previousPhase = self._phase
    self._phase = phase
    if phase == BURST_FIRE_PHASE then self:ClearContamination() end
    if previousPhase ~= phase then
        self:ClearInteractionNoise()
        self._airCombatDialogueStartedPhase = false
        self:ClearExplosionCameraDown()
        self:ClearBattleKnockbackShake()
        self:ClearBattleKnockbackCamera()
        self._battleKnockbackState = false
        self._forwardFlightRecoveryActive = false
        -- 已经开始的台词播完；清理上一阶段尚未开始的战斗短句，结尾空战入场接话保留。
        local queue = self._airCombatDialogueQueue or {}
        for i = #queue, 1, -1 do
            if queue[i].phase ~= 0 and queue[i].phase ~= phase then
                remove(queue, i)
            end
        end
        self._airCombatDialogueHitMissiles = {}
        self._airCombatDialogueHitCount = 0
    end
    -- 切阶段时清掉按键相关状态，避免蓄力或缓存射击跨阶段残留
    self._attackPressTime = false
    self._attackCharged = false
    self._bufferedFireExpireTime = false
    self._bufferedFireClicks = 0
    self._burstFireCameraShakeNextTime = false
    -- 切阶段附加 Buff：先摘掉上一阶段的，再挂当前阶段的
    self:ApplyPhaseExtraBuffs(phase)
    self:UpdateForwardFlightSpeed(0, true)

    return true
end

---怪物阶段标记生效且锁定玩家、AI实际启动后，才开放本阶段结尾CV。
---@param phase number
---@return boolean
function XChar3508:OnAirCombatAiStarted(phase)
    if not self._haveCharInitialized or self._uuid ~= self._proxy:GetLocalPlayerNpcId()
        or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE or phase ~= self._phase then return false end
    self._airCombatDialogueStartedPhase = phase
    if phase == NORMAL_FIRE_PHASE then
        return self:QueueAirCombatDialogueRows({ 63, 64 }, 0)
    elseif phase == BURST_FIRE_PHASE then
        return self:QueueAirCombatDialogueRows({ 70, 71, 72, 73 }, phase)
    end
    return false
end

---仅结尾两阶段空战接收台词；两名角色共用本地玩家队列，每条每场只播一次。
---3510经GetActorScriptObject调用本入口，不额外播放3d语音。
---@param rows number[] 台词需求行号
---@param phase number 0=结尾空战入场接话，1/2=所属结尾空战阶段
---@return boolean 是否已交给本地玩家处理
function XChar3508:QueueAirCombatDialogueRows(rows, phase)
    if not self._haveCharInitialized or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return false
    end
    if self._airCombatDialogueStartedPhase ~= self._phase then return false end
    if phase and phase ~= 0 and phase ~= self._phase then return false end
    self._airCombatDialogueQueue = self._airCombatDialogueQueue or {}
    self._airCombatDialogueSeen = self._airCombatDialogueSeen or {}
    for _, row in ipairs(rows) do
        if AIR_COMBAT_DIALOGUE[row] and not self._airCombatDialogueSeen[row] then
            self._airCombatDialogueSeen[row] = true
            self._airCombatDialogueQueue[#self._airCombatDialogueQueue + 1] = { row = row, phase = phase or 0 }
        end
    end
    return true
end

---只在本地卡俄斯的结尾空战播放；配音走关卡相机，DramaCaption只显示文字。
---字幕表各屏CvId=0，切换字幕批次时不会截断正在播放的整段配音。
---@param dt number
function XChar3508:UpdateAirCombatDialogue(dt)
    if dt == 0 or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    if self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE or self._proxy:CheckNpcAction(self._uuid, Death)
        or self._proxy:CheckNpcAction(self._uuid, Dying) then
        local queue = self._airCombatDialogueQueue
        if queue then
            for i = #queue, 1, -1 do
                queue[i] = nil
            end
        end
        self._airCombatDialogueFinishTime = false
        return
    end
    if self._airCombatDialogueStartedPhase ~= self._phase then return end
    local currentTime = self._proxy:GetFightTime()
    if self._airCombatDialogueFinishTime and currentTime < self._airCombatDialogueFinishTime then return end
    local queue = self._airCombatDialogueQueue
    if not queue or #queue == 0 then return end
    local entry = remove(queue, 1)
    local config = AIR_COMBAT_DIALOGUE[entry.row]
    self._proxy:PlayLevelCV(config.npc, entry.row, EAudioLuaFuncSyncType.ScriptController)
    self._proxy:PlayDramaCaption("AirCombat3508Row" .. entry.row, false)
    local durationMs = CS.XAudioManager.GetCvDurationMs(config.cv, CS.XAudioManager.CvType)
    local duration = durationMs > 0 and durationMs * 0.001 or config.duration
    self._airCombatDialogueFinishTime = currentTime + duration + AIR_COMBAT_DIALOGUE_TAIL
end

---按 PhaseExtraBuffList 切换阶段附加 Buff；摘除用 Kind（= Buff id），所以表里这些 Buff 的 AA 列要填自己的 id。
---@param phase number
---@return nil
function XChar3508:ApplyPhaseExtraBuffs(phase)
    local lastBuffList = self._phaseExtraBuffList or EMPTY_LIST
    for _, buffId in ipairs(lastBuffList) do
        self._proxy:RemoveBuff(self._uuid, buffId)
    end

    local buffList = PHASE_EXTRA_BUFF_LIST[phase] or EMPTY_LIST
    for _, buffId in ipairs(buffList) do
        self._proxy:AddBuff(self._uuid, buffId)
    end

    self._phaseExtraBuffList = buffList
end

---保留二阶段齐射入口，数量统一读取4颗配置。
---@return boolean 是否至少成功发射一颗
function XChar3508:FirePhaseTwoBurst()
    return self:FirePhaseBurst(BURST_FIRE_COUNT)
end

---结尾一/二阶段一次点击发射2/4颗，逐颗取瞄准列表，失效目标使用原兜底。
function XChar3508:FirePhaseBurst(shotCount)
    local hasFired = false
    for _ = 1, shotCount do
        local success = false
        if not self._proxy:IsFlyCombatAimListEmpty() then success = self:FireToAimTarget() end
        if not success then success = self:FireWhenNoAimTarget() end
        hasFired = success or hasFired
    end
    return hasFired
end

---只给本地玩家自己震屏；二阶段齐射按战斗时间节流，让短震屏完成淡出再续播。
---@param magicId number
---@return nil
function XChar3508:PlayFireCameraShake(magicId)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    local cameraTime = self._proxy:GetFightTime()
    if self._damageCameraSuppressUntil and cameraTime < self._damageCameraSuppressUntil then
        return
    end
    if magicId == FIRE_CAMERA_SHAKE_MAGIC.BURST then
        if self._burstFireCameraShakeNextTime and cameraTime < self._burstFireCameraShakeNextTime then
            return
        end
        self._burstFireCameraShakeNextTime = cameraTime + BURST_FIRE_CAMERA_SHAKE_INTERVAL
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1, 0, 0)
end

---命中与受击共用冲击通道，强受击优先；顿帧仅作用命中的Npc，不缩放世界。
---@param targetNpcUUID number
---@param damaged boolean
---@return nil
function XChar3508:PlayMissileHitFeedback(targetNpcUUID, damaged, skipPause)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    local cameraTime = self._proxy:GetFightTime()
    if damaged then
        if self._damageFeedbackNextTime and cameraTime < self._damageFeedbackNextTime then
            return
        end
        self._damageFeedbackNextTime = cameraTime + MISSILE_DAMAGE_FEEDBACK_INTERVAL
        self._damageCameraSuppressUntil = cameraTime + MISSILE_DAMAGE_CAMERA_SUPPRESS_TIME
        self._proxy:ApplyMagic(self._uuid, self._uuid, MISSILE_DAMAGE_CAMERA_MAGIC_ID, 1, 0, 0)
        if not skipPause then self._proxy:ApplyMagic(self._uuid, targetNpcUUID, MISSILE_DAMAGE_PAUSE_BUFF_ID, 1, 0, 0) end
    else
        if self._damageCameraSuppressUntil and cameraTime < self._damageCameraSuppressUntil
            or self._hitFeedbackNextTime and cameraTime < self._hitFeedbackNextTime then
            return
        end
        self._hitFeedbackNextTime = cameraTime + MISSILE_HIT_FEEDBACK_INTERVAL
        self._proxy:ApplyMagic(self._uuid, self._uuid, MISSILE_HIT_CAMERA_MAGIC_ID, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, targetNpcUUID, MISSILE_HIT_PAUSE_BUFF_ID, 1, 0, 0)
    end
end

---@param currentTime number
---@param charged boolean
---@return nil
function XChar3508:BufferFire(currentTime, charged)
    local pending = self._bufferedFireExpireTime and currentTime <= self._bufferedFireExpireTime and (self._bufferedFireClicks or 0) or 0
    self._bufferedFireClicks = math.min(BATTLE_BUFFERED_CLICK_LIMIT, pending + 1)
    self._bufferedFireExpireTime = currentTime + BATTLE_ATTACK_BUFFER_TIME
    self._bufferedFireCharged = false
end

---@param currentTime number
---@param charged boolean
---@return boolean
function XChar3508:TryFire(currentTime, charged)
    if not self._flyCombatMode then return false end
    if currentTime < self._nextFireTime then return false end
    local success
    local cameraShakeMagic = FIRE_CAMERA_SHAKE_MAGIC.NORMAL
    if self._flyCombatMode == OPENING_FLY_COMBAT_MODE then
        success = self:FireOpening()
    else
        success = self:FirePhaseBurst(self._phase == BURST_FIRE_PHASE and BURST_FIRE_COUNT or NORMAL_FIRE_COUNT)
        if self._phase == BURST_FIRE_PHASE then cameraShakeMagic = FIRE_CAMERA_SHAKE_MAGIC.BURST end
    end
    if success then
        self:PlayFireCameraShake(cameraShakeMagic)
        if self._uuid == self._proxy:GetLocalPlayerNpcId() then
            local soundPhase = self._flyCombatMode == OPENING_FLY_COMBAT_MODE and NORMAL_FIRE_PHASE or self._phase
            local soundMagicId = FIRE_SOUND_MAGIC_BY_PHASE[soundPhase]
            if soundMagicId then self._proxy:ApplyMagic(self._uuid, self._uuid, soundMagicId, 1, 0, 1) end
        end
    end
    self._nextFireTime = currentTime + BATTLE_FIRE_COOLDOWN
    return true
end

---开场射击只判断目标位置是否落在当前DLC镜头内，不做遮挡或角色朝向锥形检查。
---@param targetUUID number|nil
---@param targetUUID number|nil
---@return number|nil
function XChar3508:GetOpeningMissileId(targetUUID)
    if not self:IsValidEnemyNpc(targetUUID) then return nil end
    local targetPosition = self._proxy:GetNpcPosition(targetUUID)
    local selfPosition = self._proxy:GetNpcPosition(self._uuid)
    local dx = targetPosition.x - selfPosition.x
    local dy = targetPosition.y - selfPosition.y
    local dz = targetPosition.z - selfPosition.z
    local distanceSquared = dx * dx + dy * dy + dz * dz
    if distanceSquared <= OPENING_STRAIGHT_FIRE_DISTANCE ^ 2 then
        return OPENING_MISSILE_TEMPLATE_ID
    end
    if distanceSquared < OPENING_CLOSE_TRACK_DISTANCE ^ 2 then
        return OPENING_CLOSE_TRACK_MISSILE_TEMPLATE_ID
    end
    return OPENING_TRACK_MISSILE_TEMPLATE_ID
end

-- Fire two opening shots with the selected tracking template or the straight-shot fallback.
---@return boolean
function XChar3508:FireOpening()
    local targetUUID = self:GetCachedEnemyNpcUUID()
    local missileId = self:GetOpeningMissileId(targetUUID)
    local fireStraight = missileId == OPENING_MISSILE_TEMPLATE_ID
    local count = NORMAL_FIRE_COUNT
    local hasFired = false
    for index = 1, count do
        local config = self:GetSpreadMissileLaunchConfig()
        local success = false
        if fireStraight then
            local x, y, z = self:GetForwardFirePosition()
            success = self:LaunchOpeningMissileToPosition(x, y, z, config.LAUNCH_ID, true)
        elseif missileId then
            local launchId = config.LAUNCH_ID
            if missileId == OPENING_CLOSE_TRACK_MISSILE_TEMPLATE_ID then
                launchId = OPENING_CLOSE_TRACK_LAUNCH_IDS[config.SIDE]
            end
            success = self._proxy:LaunchMissile(self._uuid, targetUUID, launchId, missileId, 1)
        end
        if not success and not fireStraight then
            local x, y, z = self:GetRandomForwardFirePosition()
            XLog.Warning(x..","..y..","..z)
            success = self:LaunchOpeningMissileToPosition(x, y, z, config.LAUNCH_ID)
        end
        hasFired = success or hasFired
    end
    return hasFired
end

-- 以角色朝向计算前方500米，支持飞行中的转向和俯仰。
---@return number, number, number
function XChar3508:GetForwardFirePosition()
    local position = self._proxy:GetNpcPosition(self._uuid)
    local positionX, positionY, positionZ = position.x, position.y, position.z
    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local rotationX, rotationY = rotation.x, rotation.y
    local pitch = rad(rotationX)
    local yaw = rad(rotationY)
    return positionX + sin(yaw) * cos(pitch) * FORWARD_FIRE_DISTANCE, positionY - sin(pitch) * FORWARD_FIRE_DISTANCE, positionZ + cos(yaw) * cos(pitch) * FORWARD_FIRE_DISTANCE
end

-- 在基准终点周围的球体内均匀随机；使用战斗随机源。
---@return number, number, number
function XChar3508:GetRandomForwardFirePosition()
    local centerX, centerY, centerZ = self:GetForwardFirePosition()
    local z = self._proxy:RandomFloat(-1, 1)
    local angle = self._proxy:RandomFloat(0, 2 * pi)
    local radius = FORWARD_FIRE_RANDOM_RADIUS * self._proxy:RandomFloat(0, 1) ^ (1 / 3)
    local planarRadius = sqrt(max(0, 1 - z * z)) * radius
    return centerX + cos(angle) * planarRadius, centerY + sin(angle) * planarRadius, centerZ + z * radius
end

---@param list table
---@return nil
function XChar3508:ShuffleFireList(list)
    for index = #list, 2, -1 do
        local other = self._proxy:Random(1, index)
        list[index], list[other] = list[other], list[index]
    end
end

-- 蓄力齐射：瞄准列表里的目标每个都发一发；目标不足 chargedMinShotCount 发时，
-- 剩余子弹打到 BOSS 所在坐标附近（左右 chargedTargetSideOffset 米以内）的随机落点；
-- 总发数不超过 chargedMaxShotCount。

---@return boolean
function XChar3508:FireCharged()
    local targets = _chargedTargets
    for i = #targets, 1, -1 do
        targets[i] = nil
    end
    local aimList = self._proxy:GetFlyCombatAimUUIDList()
    if aimList ~= nil then
        -- 先复制出来再打乱，避免修改原列表顺序。
        for index = 0, aimList.Count - 1 do
            targets[#targets + 1] = aimList[index]
        end
    end
    self:ShuffleFireList(targets)

    local shotCount = #targets
    if shotCount < CHARGED_MIN_SHOT_COUNT then
        shotCount = CHARGED_MIN_SHOT_COUNT
    end
    if shotCount > CHARGED_MAX_SHOT_COUNT then
        shotCount = CHARGED_MAX_SHOT_COUNT
    end

    local launchConfigs = self:GetSalvoLaunchConfigs(shotCount)
    local bossUUID = self:GetCachedEnemyNpcUUID()
    local hasFired = false
    for index = 1, shotCount do
        local config = launchConfigs[index]
        local targetUUID = targets[index]
        local success = false
        if targetUUID ~= nil then
            success = self._proxy:LaunchMissileToSceneObject(self._uuid, targetUUID, config.LAUNCH_ID, MISSILE_TEMPLATE_ID, 1)
            if success then
                self._proxy:TryRemoveFlyCombatAim(targetUUID)
            end
        end
        -- 没有瞄准目标、或瞄准目标发射失败时，这一发打到 BOSS 附近的随机落点。
        if not success then
            local targetX, targetY, targetZ = self:GetChargedFirePosition(bossUUID)
            success = self:LaunchMissileToPosition(targetX, targetY, targetZ, config.LAUNCH_ID)
        end
        hasFired = success or hasFired
    end
    return hasFired
end

---没有瞄准目标时的发射：场上有 BOSS 就朝 BOSS 附近打（和蓄力发射同一套落点），真的没有敌人才打角色正前方。

---@return boolean, number
function XChar3508:FireWhenNoAimTarget()
    local bossUUID = self:GetCachedEnemyNpcUUID()
    if bossUUID ~= nil then
        local launchConfig = self:GetSpreadMissileLaunchConfig()
        local targetX, targetY, targetZ = self:GetChargedFirePosition(bossUUID)
        return self:LaunchMissileToPosition(targetX, targetY, targetZ, launchConfig.LAUNCH_ID)
    end
    return self:FireByNoneTaget()
end

---固定点开场发射也读取New发射器的局部出生偏移，随卡俄斯的朝向变换到世界坐标。
---@return boolean, number
function XChar3508:LaunchOpeningMissileToPosition(x, y, z, launchId, parallelToActorForward)
    local launch = CS.StatusSyncFight.XMissileConfig.GetLaunchTemplate(launchId)
    if not launch then
        return false
    end
    local launchPosition = self._proxy:TransformPointByActor(self._uuid, launch.BornOffset)
    if parallelToActorForward then
        local actorPosition = self._proxy:GetNpcPosition(self._uuid)
        x = x + launchPosition.x - actorPosition.x
        y = y + launchPosition.y - actorPosition.y
        z = z + launchPosition.z - actorPosition.z
    end
    local targetPosition = self._fireTargetPosition
    if not targetPosition then
        targetPosition = {}
        self._fireTargetPosition = targetPosition
    end
    targetPosition.x, targetPosition.y, targetPosition.z = x, y, z
    return self._proxy:LaunchMissileFromPosToPos(self._uuid, launchId, OPENING_MISSILE_TEMPLATE_ID, launchPosition, targetPosition, 1)
end

---复用本实例的目标坐标表；Proxy会同步转换为Vector3，不需要每发创建Lua表。
---@return boolean, number
function XChar3508:LaunchMissileToPosition(x, y, z, launchId, missileId)
    local position = self._fireTargetPosition
    if not position then
        position = {}
        self._fireTargetPosition = position
    end
    position.x, position.y, position.z = x, y, z
    local launch = CS.StatusSyncFight.XMissileConfig.GetLaunchTemplate(launchId)
    if not launch then return false end
    local from = self._proxy:TransformPointByActor(self._uuid, launch.BornOffset)
    return self._proxy:LaunchMissileFromPosToPos(self._uuid, launchId, missileId or MISSILE_TEMPLATE_ID, from, position, 1)
end

---兜底发射：只有找不到敌人时才打角色正前方。
---@return boolean
function XChar3508:FireByNoneTaget()
    local targetX, targetY, targetZ = self:GetRandomForwardFirePosition()
    local missileLaunchConfig = self:GetSpreadMissileLaunchConfig() --等概率随机一个发射方向

    return self:LaunchMissileToPosition(targetX, targetY, targetZ, missileLaunchConfig.LAUNCH_ID)
end

-- 每次随机选择一个瞄准目标，成功发射后移除其瞄准标记。

---@return boolean
function XChar3508:FireToAimTarget()
    local aimList = self._proxy:GetFlyCombatAimUUIDList()
    if aimList == nil or aimList.Count == 0 then
        return false
    end

    local index = self._proxy:Random(0, aimList.Count - 1)
    local targetUUID = aimList[index]
    local launchConfig = self:GetSpreadMissileLaunchConfig()
    local success = self._proxy:LaunchMissileToSceneObject(self._uuid, targetUUID, launchConfig.LAUNCH_ID, MISSILE_TEMPLATE_ID, 1)
    if success then
        self._proxy:TryRemoveFlyCombatAim(targetUUID)
    end
    return success
end

-- 按 4 外 2 内 的比例挑选发射器，数量超过一轮时循环取（每轮重新打乱），保证外圈始终占多数。
---@param shotCount number
---@return table[]
function XChar3508:GetSalvoLaunchConfigs(shotCount)
    local outer, inner = _outerLaunchPool, _innerLaunchPool
    for i = #outer, 1, -1 do
        outer[i] = nil
    end
    for i = #inner, 1, -1 do
        inner[i] = nil
    end
    local launchList = self._flyCombatMode == OPENING_FLY_COMBAT_MODE and OPENING_MISSILE_LAUNCH_CONFIG_LIST or MISSILE_LAUNCH_CONFIG_LIST
    for _, config in ipairs(launchList) do
        local group = config.DEPTH == "outer" and outer or inner
        group[#group + 1] = config
    end

    local count = shotCount or CHARGED_MIN_SHOT_COUNT
    local outerCount = ceil(count * 2 / 3)
    local selected = self:TakeLaunchConfigsFromPool(outer, outerCount, _salvoLaunchConfigs)
    local innerConfigs = self:TakeLaunchConfigsFromPool(inner, count - outerCount, _innerLaunchConfigs)
    for _, config in ipairs(innerConfigs) do
        selected[#selected + 1] = config
    end
    self:ShuffleFireList(selected)
    return selected
end

-- 从池子里随机取 count 个；池子取空后重新打乱再取，避免同一轮出现重复发射器。
---@param pool table
---@param count number
---@param result table
---@return table
function XChar3508:TakeLaunchConfigsFromPool(pool, count, result)
    for i = #result, 1, -1 do
        result[i] = nil
    end
    local bag = _launchBag
    for i = #bag, 1, -1 do
        bag[i] = nil
    end
    while #result < count do
        if #bag == 0 then
            for _, config in ipairs(pool) do
                bag[#bag + 1] = config
            end
            if #bag == 0 then
                break
            end
            self:ShuffleFireList(bag)
        end
        result[#result + 1] = remove(bag)
    end
    return result
end

-- 齐射落点：以 BOSS 所在坐标为基准，沿 BOSS 的左右方向随机偏移
-- （不超过 chargedTargetSideOffset 米）；高度取 BOSS 的 Y 加随机区间。
-- 找不到 BOSS 时退回角色朝向前方 chargedFallbackForwardDistance 米。
---@param bossUUID number|nil
---@return number, number, number
function XChar3508:GetChargedFirePosition(bossUUID)
    if bossUUID then
        local position = self._proxy:GetNpcPosition(bossUUID)
        local positionX, positionY, positionZ = position.x, position.y, position.z
        local rotation = self._proxy:GetNpcRotation(bossUUID)
        local rotationX, rotationY = rotation.x, rotation.y
        local yaw = rad(rotationY)
        local sideOffset = self._proxy:RandomFloat(-CHARGED_TARGET_SIDE_OFFSET, CHARGED_TARGET_SIDE_OFFSET)
        return positionX + cos(yaw) * sideOffset, positionY + self._proxy:RandomFloat(CHARGED_FIRE_HEIGHT_OFFSET_MIN, CHARGED_FIRE_HEIGHT_OFFSET_MAX), positionZ - sin(yaw) * sideOffset
    end
    local position = self._proxy:GetNpcPosition(self._uuid)
    local positionX, positionY, positionZ = position.x, position.y, position.z
    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local rotationX, rotationY = rotation.x, rotation.y
    local pitch = rad(rotationX)
    local yaw = rad(rotationY)
    local distance = CHARGED_FALLBACK_FORWARD_DISTANCE
    return positionX + sin(yaw) * cos(pitch) * distance, positionY - sin(pitch) * distance, positionZ + cos(yaw) * cos(pitch) * distance
end

---场上存活判定：存在、不是自己、且不在死亡 / 濒死状态。
---@param npcUUID number
---@return boolean
function XChar3508:IsAliveNpc(npcUUID)
    if not npcUUID or npcUUID == 0 or npcUUID == self._uuid then
        return false
    end
    if not self._proxy:CheckNpc(npcUUID) then
        return false
    end
    if self._proxy:CheckNpcAction(npcUUID, Death) or self._proxy:CheckNpcAction(npcUUID, Dying) then
        return false
    end
    return true
end

---是否带着敌方（BOSS）标识 Buff：带里昂斯 3510001 / 3510002 任意一个即为敌人。
---@param npcUUID number
---@return boolean
function XChar3508:HasEnemyIdentityBuff(npcUUID)
    if self._flyCombatMode == OPENING_FLY_COMBAT_MODE then
        return self._proxy:TryQueryBuffLevel(npcUUID, OPENING_TARGET_BUFF_ID)
    end
    for _, buffId in ipairs(ENEMY_IDENTITY_BUFF_IDS) do
        if self._proxy:TryQueryBuffLevel(npcUUID, buffId) then
            return true
        end
    end
    return false
end

---是否怪物类 Npc（NormalMonster / EliteMonster / BossMonster），不依赖阵营配置。
---@param npcUUID number
---@return boolean
function XChar3508:IsEnemyNpcKind(npcUUID)
    local kind = self._proxy:GetNpcKind(npcUUID)
    for _, enemyKind in ipairs(ENEMY_NPC_KINDS) do
        if kind == enemyKind then
            return true
        end
    end
    return false
end

---判断一个 Npc 是否为敌人：带敌方标识 Buff，或怪物类 Kind，或阵营为 enemyCampType，且未死亡。
---@param npcUUID number
---@return boolean
function XChar3508:IsValidEnemyNpc(npcUUID)
    if not self:IsAliveNpc(npcUUID) then
        return false
    end
    if self._flyCombatMode == OPENING_FLY_COMBAT_MODE then
        return self:HasEnemyIdentityBuff(npcUUID)
    end
    if self:HasEnemyIdentityBuff(npcUUID) then
        return true
    end
    if self:IsEnemyNpcKind(npcUUID) then
        return true
    end
    return self._proxy:GetNpcCamp(npcUUID) == ENEMY_CAMP_TYPE
end

---初始没有目标（或目标失效）时按敌方标识 Buff 找 BOSS，取最近的一个。

---@return number|nil
function XChar3508:FindEnemyNpcByIdentityBuff()
    local selected, selectedDistance = nil, nil
    for _, npcUUID in pairs(self._proxy:GetNpcList()) do
        if self:IsAliveNpc(npcUUID) and self:HasEnemyIdentityBuff(npcUUID) then
            local distance = self._proxy:GetNpcDistance(self._uuid, npcUUID, true)
            if distance and (selectedDistance == nil or distance < selectedDistance) then
                selected, selectedDistance = npcUUID, distance
            end
        end
    end
    return selected
end

---取敌人（怪物）UUID：先看 FightTarget；失效时先按敌方标识 Buff 找 BOSS 并记成 FightTarget；
---都没有时回退为最近的敌对 Npc。

---@return number|nil
function XChar3508:GetEnemyNpcUUID()
    local fightTarget = self._proxy:GetFightTargetId(self._uuid)
    if self:IsValidEnemyNpc(fightTarget) then
        return fightTarget
    end

    local buffTarget = self:FindEnemyNpcByIdentityBuff()
    if buffTarget then
        if self._proxy:GetFightTargetId(self._uuid) ~= buffTarget then
            self._proxy:SetFightTarget(self._uuid, buffTarget)
        end
        return buffTarget
    end

    local selected, selectedDistance = nil, nil
    for _, npcUUID in pairs(self._proxy:GetNpcList()) do
        if self:IsValidEnemyNpc(npcUUID) then
            local distance = self._proxy:GetNpcDistance(self._uuid, npcUUID, true)
            if distance and (selectedDistance == nil or distance < selectedDistance) then
                selected, selectedDistance = npcUUID, distance
            end
        end
    end
    return selected
end

---常驻刷新 BOSS：与开火模式无关，按 enemyTargetSearchInterval 间隔重算并缓存。
---@param currentTime number
---@return nil
function XChar3508:UpdateEnemyTarget(currentTime)
    if self._enemyTargetNextTime and currentTime < self._enemyTargetNextTime then
        return
    end
    self._enemyTargetNextTime = currentTime + ENEMY_TARGET_SEARCH_INTERVAL
    self._enemyTargetUUID = self:GetEnemyNpcUUID() or false
    self:UpdateBattleCombatSignalListener(self._enemyTargetUUID)
end

---取消旧Boss的定向信号订阅；模式退出与角色终止时清理。
---@return nil
function XChar3508:ClearBattleCombatSignalListener()
    local npcUUID = self._combatSignalNpcUUID or 0
    if npcUUID ~= 0 then
        self._proxy:UnregisterEventByTarget(CombatSignal, npcUUID)
    end
    self._combatSignalNpcUUID = 0
end

---沿现有低频索敌刷新订阅3510，保留有效Boss订阅，避免换目标时漏掉收尾信号。
---@param npcUUID number|false
---@return nil
function XChar3508:UpdateBattleCombatSignalListener(npcUUID)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE then
        self:ClearBattleCombatSignalListener()
        return
    end
    local signalNpcUUID = self._combatSignalNpcUUID or 0
    if signalNpcUUID ~= 0 then
        if self:IsAliveNpc(signalNpcUUID) then
            return
        end
        self:ClearBattleCombatSignalListener()
    end
    if not npcUUID then
        return
    end
    local template = self._proxy:GetNpcTemplate(npcUUID)
    if template and template.Id == BATTLE_SIGNAL_NPC_ID then
        self._proxy:RegisterEventByTarget(CombatSignal, npcUUID)
        self._combatSignalNpcUUID = npcUUID
    end
end

---收到3510收尾信号只停止前飞，保留上仰/构图直到退出空战；击退镜头平滑恢复。
---@return nil
function XChar3508:StopFlyCombatForwardMove()
    self:ClearSwordPreKnockbackShake()
    self:ClearInteractionNoise()
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE or self._flyForwardMoveStopped then
        return
    end
    self._flyForwardMoveStopped = true
    self:ClearFlightCameraPositionOffset()
    -- 停前飞保留爆炸后的上仰/下移；临时击退镜头继续平滑恢复。
    local cameraState = self._battleKnockbackCameraState
    if cameraState then
        cameraState.awaitingHitUntil = nil
        self:BeginBattleKnockbackCameraRestore()
    end
    self._battleKnockbackState = false
    self._forwardFlightRecoveryActive = false
    self._proxy:SetFlyCombatForwardMove(false)
    self._proxy:SetFlyCombatParam(FLY_COMBAT_STOP_PARAM)
end

---Forward flight is gated by the current Boss AI phase buff.
---@return boolean
function XChar3508:IsBattleForwardFlightAiReady()
    local bossUUID = self:GetCachedEnemyNpcUUID()
    if not bossUUID or not self._proxy:CheckNpc(bossUUID) or self._proxy:IsNpcDead(bossUUID) then return false end
    local template = self._proxy:GetNpcTemplate(bossUUID)
    if not template or template.Id ~= BATTLE_SIGNAL_NPC_ID then return false end
    local buffId = BATTLE_AI_PHASE_BUFF_ID_BY_PHASE[self._phase or NORMAL_FIRE_PHASE]
    return buffId ~= nil and self._proxy:TryQueryBuffLevel(bossUUID, buffId)
end

---Enter air-combat controls first; begin auto-flight after the matching Boss buff.
---@param dt number Delta time.
---@param force boolean|nil Force immediate check.
---@return nil
function XChar3508:UpdateForwardFlightSpeed(dt, force)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId()
        or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE then return end
    if self:UpdateBattleKnockback() then return end
    if self._flyForwardMoveStopped then return end
    -- 两阶段到达近处终点即停飞，不依赖测试动作或阶段序列结束。
    local position = self._proxy:GetNpcPosition(self._uuid)
    if position and position.z >= PLAYER_POSITION_BY_DISTANCE_INDEX[1].z then
        self:StopFlyCombatForwardMove()
        return
    end
    local now = self._proxy:GetFightTime()
    if not force and (dt == 0 or self._forwardFlightNextUpdate and now < self._forwardFlightNextUpdate) then return end
    self._forwardFlightNextUpdate = now + FORWARD_FLIGHT_REFRESH_INTERVAL
    local phase = self._phase or NORMAL_FIRE_PHASE
    local config = FORWARD_FLIGHT_PHASE_CONFIG[phase]
    local phaseChanged = self._forwardFlightPhase ~= phase
    if not self:IsBattleForwardFlightAiReady() then
        self._proxy:SetFlyCombatForwardMove(false)
        self._proxy:SetFlyCombatParam(FLY_COMBAT_STOP_PARAM)
        if phaseChanged then
            self._forwardFlightPhase = phase
            self._forwardFlightRecoveryActive = false
            self._nearFlightCameraLookUp = false
            self._forwardFlightAfterExplosion = false
            self._forwardFlightExplosionAt = false
        end
        self._forwardFlightStartedAt = false
        self._forwardFlightSpeed = 0
        return
    end
    if phaseChanged then
        self._forwardFlightPhase = phase
        self._forwardFlightStartedAt = false
        self._forwardFlightSpeed = 0
        self._forwardFlightRecoveryActive = false
        self._nearFlightCameraLookUp = false
        self._forwardFlightAfterExplosion = false
        self._forwardFlightExplosionAt = false
    end
    if self._forwardFlightStartedAt == false or self._forwardFlightStartedAt == nil then
        self._forwardFlightStartedAt = now
        self._forwardFlightSpeed = config.StartSpeed
        self._forwardFlightRecoveryActive = false
        self._nearFlightCameraLookUp = false
        self._forwardFlightAfterExplosion = false
        self._forwardFlightExplosionAt = false
        self._proxy:SetFlyCombatForwardMove(true)
    end
    local elapsed = max(0, now - self._forwardFlightStartedAt)
    local ramp = min(1, elapsed / config.CruiseRampSeconds)
    local speed = config.StartSpeed + (config.CruiseSpeed - config.StartSpeed) * ramp
    local recoverySpeed = self:GetBattleForwardRecoverySpeed()
    if recoverySpeed then speed = max(speed, recoverySpeed) end
    if self._forwardFlightAfterExplosion then
        local previous = self._forwardFlightSpeed
        local updateElapsed = max(0, now - (self._forwardFlightPositiveUpdateAt or now))
        self._forwardFlightSpeed = max(previous, min(speed, previous + config.PostExplosionAcceleration * updateElapsed))
    else
        self._forwardFlightSpeed = max(self._forwardFlightSpeed, speed)
    end
    self._forwardFlightPositiveUpdateAt = now
    local param = self._forwardFlightParam
    if not param then
        param = {}
        self._forwardFlightParam = param
    end
    param.ForwardMoveSpeed = self._forwardFlightSpeed
    self._proxy:SetFlyCombatParam(param)
end

function XChar3508:OnBattleGiantExplosion(phase)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE
        or self._flyForwardMoveStopped or phase ~= self._phase then return false end
    if self._forwardFlightAfterExplosion then return true end
    self:UpdateForwardFlightSpeed(0, true)
    self._forwardFlightAfterExplosion = true
    self._forwardFlightExplosionAt = self._proxy:GetFightTime()
    self._forwardFlightPositiveUpdateAt = self._forwardFlightExplosionAt
    self._forwardFlightRecoveryActive = true
    self:ApplyExplosionCameraDown()
    -- 复用原6秒渐入上仰；不重建面板、不重置镜头、不改变当前位置。
    self:UpdateMoveCameraSway(self._forwardFlightExplosionAt)
    return true
end

---兼容旧运行中已安排的回调；入口现只处理镜头/连续前飞，不再传送。
function XChar3508:TeleportForBattleExplosion(phase)
    return self:OnBattleGiantExplosion(phase)
end

---取缓存的 BOSS UUID：缓存失效（死了 / 不存在）时立刻重算一次。

---@return number|nil
function XChar3508:GetCachedEnemyNpcUUID()
    if self._enemyTargetUUID and self:IsValidEnemyNpc(self._enemyTargetUUID) then
        return self._enemyTargetUUID
    end
    self._enemyTargetUUID = self:GetEnemyNpcUUID() or false
    return self._enemyTargetUUID or nil
end

-- 从所有发射器里等概率随机挑一个（每次发射独立随机）。
---@return table
function XChar3508:GetSpreadMissileLaunchConfig()
    local launchList = self._flyCombatMode == OPENING_FLY_COMBAT_MODE and OPENING_MISSILE_LAUNCH_CONFIG_LIST or MISSILE_LAUNCH_CONFIG_LIST
    return launchList[self._proxy:Random(1, #launchList)]
end

---临时调试：打印一次目标搜索过程，确认 BOSS 是否被找到（phase / fightTarget / 每个 Npc 的阵营、Kind、标识 Buff / 搜索结果）。
---@param currentTime number
---@return nil
function XChar3508:DebugTargetSearch(currentTime)
    if not IsDebug or not DEBUG_TARGET_SEARCH then
        return
    end
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    if (self._targetSearchDebugCount or 0) >= 20 then
        return
    end
    if self._targetSearchDebugTime ~= nil and currentTime < self._targetSearchDebugTime then
        return
    end
    self._targetSearchDebugTime = currentTime + 1
    self._targetSearchDebugCount = (self._targetSearchDebugCount or 0) + 1

    local parts = _targetSearchParts
    for i = #parts, 1, -1 do
        parts[i] = nil
    end
    for _, npcUUID in pairs(self._proxy:GetNpcList()) do
        parts[#parts + 1] = npcUUID
            .. ":camp="
            .. tostring(self._proxy:GetNpcCamp(npcUUID))
            .. ",kind="
            .. tostring(self._proxy:GetNpcKind(npcUUID))
            .. ",b3510001="
            .. tostring(self._proxy:TryQueryBuffLevel(npcUUID, 3510001))
            .. ",b3510002="
            .. tostring(self._proxy:TryQueryBuffLevel(npcUUID, 3510002))
    end
    local bossUUID = self:GetCachedEnemyNpcUUID()
    if IsDebug then
        Warning("[3508Target] phase=" .. tostring(self._phase) .. " self=" .. tostring(self._uuid) .. " fightTarget=" .. tostring(self._proxy:GetFightTargetId(self._uuid)) .. " npc[" .. concat(parts, " | ") .. "]" .. " => boss=" .. tostring(bossUUID))
    end
end

---闪避输入：按下即记一次；最多保留 dodgeBufferTime 秒，冷却结束且前一动作到后摇时补发。
---@param currentTime number
---@return nil
function XChar3508:UpdateDodgeInput(currentTime)
    if not self._flyCombatMode then return end
    if self._proxy:IsKeyDown(ENpcOperationKey.Dodge) then
        self._bufferedDodgeExpireTime = currentTime + DODGE_BUFFER_TIME
    end

    if not self._bufferedDodgeExpireTime then
        return
    end
    if currentTime > self._bufferedDodgeExpireTime then
        self._bufferedDodgeExpireTime = false
        return
    end
    if currentTime >= self._nextDodgeTime and self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        self._bufferedDodgeExpireTime = false
        self:Dodge(currentTime)
    end
end

---@param currentTime number
---@return nil
function XChar3508:Dodge(currentTime)
    if not self._haveCharInitialized or not self._flyCombatMode then
        return
    end
    if currentTime < self._nextDodgeTime or not self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        return
    end
    if not self._proxy:CastAction(self._uuid, DODGE_ACTION_ID) then
        return
    end
    self._nextDodgeTime = currentTime + INPUT_COOLDOWN
end

---@return nil
function XChar3508:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self:RegisterLuaEvent(EFightLuaEvent.AriusNuclearQTE)
    self._proxy:RegisterEvent(NpcAddBuff) -- OnNpcAddBuffEvent
    self._proxy:RegisterEvent(DramaQteResult)
    self._proxy:RegisterEvent(EWorldEvent.DramaBegin)
    self._proxy:RegisterEvent(MissileHit)
    if DEBUG_OPENING_MISSILE and XMain.IsClient and IsDebug then
        self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
        self._proxy:RegisterEvent(EWorldEvent.MissileDead)
        self._proxy:RegisterEvent(EWorldEvent.OnMissileColliderNpc)
    end
end

---清理历史近档相机覆盖；所有距离只使用3508基础相机配置。
---@return nil
function XChar3508:ClearNearFlightCameraBaseHeight()
    self:ClearExplosionCameraDown()
    self._proxy:RemoveBuff(self._uuid, 3508114) -- 撤销3508001覆盖，避免近档改用另一套参数。
    self._proxy:RemoveBuff(self._uuid, 3508116) -- 清理旧下半面板覆盖，改用统一基础跟随。
    for _, buffId in ipairs(LEGACY_NEAR_FLIGHT_CAMERA_PITCH_BUFF_IDS) do
        self._proxy:RemoveBuff(self._uuid, buffId)
    end
end

---@param distanceIndex number
---@return nil
function XChar3508:ApplyDistanceFlightProfile(distanceIndex)
    if not self._flyCombatMode or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    -- 关闭空中直接跟高；上下共用相机属性的死区、跟随系数和硬限制。
    self._proxy:SetCameraIgnoreHeightLerpOnAir(false)
    self:ClearFlightCameraSway()
    -- SetFlyCombatParam是增量接口，每次先恢复完整快照，避免近/中/远或开场参数残留。
    if self._baseFlyCombatParam then
        self._proxy:SetFlyCombatParam(self._baseFlyCombatParam)
    end
    self:ClearNearFlightCameraBaseHeight()
    if self._flyCombatMode == OPENING_FLY_COMBAT_MODE then
        self._proxy:SetFlyCombatParam(OPENING_FLY_COMBAT_PARAM)
        return
    end
    self._proxy:SetFlyCombatParam(FLY_COMBAT_PARAM)
    if self._flyForwardMoveStopped then
        self._proxy:SetFlyCombatParam(FLY_COMBAT_STOP_PARAM)
    else
        self:UpdateForwardFlightSpeed(0, true)
    end
    if distanceIndex == 1 then
        self._proxy:SetFlyCombatParam(NEAR_FLY_COMBAT_PARAM)
    end
    -- 近/中/远只使用3508110应用的CameraPropertyModify3508，不再挂近档相机覆盖。
end

---按近、中、远档位传送角色，并应用对应的相机表现。
---@param distanceIndex number
---@return nil
function XChar3508:SetPlayerPositionByDistanceIndex(distanceIndex)
    local position = PLAYER_POSITION_BY_DISTANCE_INDEX[distanceIndex]
    if not position then
        if IsDebug then
            Warning("[3508] 缺少玩家位置档位 " .. tostring(distanceIndex))
        end
        return
    end
    self:ClearFlightCameraPositionOffset()
    self:ClearExplosionCameraDown()
    self:ClearBattleKnockbackCamera()
    self._battleKnockbackState = false
    self._forwardFlightRecoveryActive = false -- 传送后不继续旧位置的吹飞或距离补偿。
    local isLocalPlayer = self._uuid == self._proxy:GetLocalPlayerNpcId()
    local shouldResumeFlyCombat = isLocalPlayer and self._flyCombatMode ~= nil
    if shouldResumeFlyCombat then
        self._proxy:CloseFlyCombat()
    end
    self._proxy:SetNpcPosAndRot(self._uuid, position, { x = 0, y = 0, z = 0 }, false)
    if IsDebug then
        Warning("[3508Teleport] 传送" .. PLAYER_DISTANCE_NAME_BY_INDEX[distanceIndex]
            .. " npcUUID=" .. tostring(self._uuid)
            .. " target=(" .. tostring(position.x) .. ", " .. tostring(position.y) .. ", " .. tostring(position.z) .. ")")
    end
    self._playerDistanceIndex = distanceIndex
    if not self._flyCombatMode then return end
    self:ApplyDistanceFlightProfile(distanceIndex)
    if shouldResumeFlyCombat then
        self:OpenCurrentFlyCombatMode()
    end
    if isLocalPlayer then
        self._proxy:ResetCamera(true, 0, true)
        self:UpdateForwardFlightSpeed(0, true)
    end
end

return XChar3508
