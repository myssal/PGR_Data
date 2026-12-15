--v19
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
---@field _flightCameraNoiseActive boolean
---@field _flightCameraNoiseNextTime false|number
---@field _flightCameraNoiseMagicId number
---@field _flightCameraNoiseMoveUntil false|number 操控停止后的气流尾留时间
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

local FOV_MAGIC = {
    CAMERA_FOV50_MAGIC = 3508111, -- 默认 50fov
    CAMERA_FOV45_MAGIC = 3508112, -- 近处 45fov
    CAMERA_FOV40_MAGIC = 3508113, -- 近处 40fov
}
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
local PLAYER_POSITION_OFFSET_MAGIC_LIST = {
    [1] = 3508101,
    [2] = 3508102,
    [3] = 3508103,
}
local PLAYER_POSITION_FOV_MAGIC_LIST = {
    [1] = FOV_MAGIC.CAMERA_FOV40_MAGIC,
    [2] = FOV_MAGIC.CAMERA_FOV45_MAGIC,
    [3] = FOV_MAGIC.CAMERA_FOV50_MAGIC,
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
local OPENING_TRACK_MISSILE_TEMPLATE_ID = 350800502 -- 插值追踪试用；普通追踪对照为350800504。
local OPENING_MISSILE_LAUNCH_CONFIG_LIST = {}
for index, config in ipairs(MISSILE_LAUNCH_CONFIG_LIST) do
    OPENING_MISSILE_LAUNCH_CONFIG_LIST[index] = {
        LAUNCH_ID = 350800500 + index,
        DEPTH = config.DEPTH,
        HEIGHT = config.HEIGHT,
        SIDE = config.SIDE,
    }
end
local OPENING_TARGET_BUFF_ID = 3510001
local OPENING_TRACK_MAX_DISTANCE = 1000
local OPENING_TRACK_HALF_ANGLE = 35
local OPENING_TRACK_MIN_FORWARD_DOT = cos(rad(OPENING_TRACK_HALF_ANGLE))

-- 当前导弹目标，后续确认其来源后替换
local INPUT_COOLDOWN = 0.15
local ATTACK_BUFFER_TIME = 0.1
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
    BounceDistance = 2,
    BounceSpeed = 2,
    BounceLockDuration = 1,
    CollisionRetriggerCooldown = 0,
}

local FLY_COMBAT_STOP_PARAM = { ForwardMoveSpeed = 0 }
local BATTLE_SIGNAL_NPC_ID = 3510
local NUCLEAR_QTE_MISSILE_ID = 350800601
local NUCLEAR_QTE_LAUNCH_ID = 350800601
local FORWARD_FLIGHT_MAX_SPEED = 6 -- 动态追赶的最高速度，米/秒
local FORWARD_FLIGHT_REFRESH_INTERVAL = 0.1
local FORWARD_FLIGHT_PHASE_CONFIG = {
    [1] = { teleportZ = 8950 }, -- 爆炸前不越过8950，爆炸后飞到近处
    [2] = { teleportZ = 8900 }, -- 爆炸前不越过中处，爆炸后飞到近处
}
local FLY_COMBAT_PARAM = {
    ForwardMoveSpeed = 0, -- 等待3510实际技能轴，速度由UpdateForwardFlightSpeed动态设置
    MaxOffsetLeft = 18, -- 偏移宽（左）
    MaxOffsetRight = 12, -- 偏移宽（右）
    MaxOffsetUp = 20, -- 偏移高（上）
    MaxOffsetDown = 8, -- 偏移高（下）
    OffsetMoveSpeed = 8.5, -- 满舵偏移移动速度
    OffsetReturnSpeed = 4, -- 松手回中速度
    InputAcceleration = 105, -- 输入加速度
    InputDeceleration = 85, -- 输入减速度
    FlyBlendSpeed = 2.5, -- 方向动画混合加速速率
    FlyBlendStopSpeed = 3, -- 方向动画混合回正速率
    BounceDistance = 2, -- 碰撞反弹距离
    BounceSpeed = 2, -- 碰撞反弹速度
    BounceLockDuration = 1, -- 反弹锁定时长
    CollisionRetriggerCooldown = 0, -- 反弹后再触发碰撞的冷却
}
-- 通过现有相机属性效果添加死区缓跟；退出时移除并恢复原配置。
local FLY_CAMERA_FOLLOW_BUFF_ID = 3508110
local NEAR_FLIGHT_CAMERA_BUFF_ID = 3508114
local NEAR_FLIGHT_CAMERA_BASE_HEIGHT_BUFF_ID = 3508116
-- 基础高度上仰，不占用旋转偏移层
local NEAR_FLY_COMBAT_PARAM = {
    MaxOffsetLeft = 30,
    MaxOffsetRight = 20,
    MaxOffsetUp = 5,
    MaxOffsetDown = 7,
    OffsetMoveSpeed = 20,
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
local BATTLE_MOVE_SHAKE_BUFF_ID = 3508170
local BATTLE_FLY_CAMERA_NOISE_MAGIC_ID = 3508180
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
---开火阶段：一阶段单发/长按蓄力齐射，二阶段每次点击攻击发射三颗。
local NORMAL_FIRE_PHASE = 1
local BURST_FIRE_PHASE = 2
local OPENING_FLY_COMBAT_MODE = 1
local BATTLE_FLY_COMBAT_MODE = 2
local BATTLE_KNOCKBACK_MISSILE_ID = 3510128
-- 范围表现弹也会上报MissileHit，只播放其配置Magic，不触发角色受击/命中反馈/污染计数。
local MISSILE_FEEDBACK_ONLY_IDS = {
    [3510121] = true, -- 大恒星接近震屏：远
    [3510122] = true, -- 大恒星接近震屏：中
    [3510123] = true, -- 大恒星接近震屏：近
    [3510124] = true, -- 死亡余震
    [3510125] = true, -- 一阶段爆炸范围检测
    [3510126] = true, -- 二阶段爆炸范围检测
    [3510127] = true, -- 激光期间持续震屏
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
---二阶段点击齐射数量；输入冷却和缓存与一阶段共用。
local BURST_FIRE_COUNT = 3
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
    [68] = { npc = 3510, cv = 100024065, duration = 11.219 },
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
    if buffId == OPENING_FLY_COMBAT_BUFF_ID then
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
    if not hasMissileTemplate or MISSILE_FEEDBACK_ONLY_IDS[missileTemplateId] then
        return
    end
    if missileTemplateId == BATTLE_KNOCKBACK_MISSILE_ID then
        self:PlayBattleKnockbackHitAction()
        return
    end
    self:PlayMissileHitFeedback(self._uuid, true)
    if self._flyCombatMode == BATTLE_FLY_COMBAT_MODE
        and not (self._airCombatDialogueSeen and self._airCombatDialogueSeen[65])
        and not self._airCombatDialogueHitMissiles[missileUUID] then
        self._airCombatDialogueHitMissiles[missileUUID] = true
        self._airCombatDialogueHitCount = self._airCombatDialogueHitCount + 1
        if self._airCombatDialogueHitCount >= AIR_COMBAT_CONTAMINATION_HIT_COUNT then
            self:QueueAirCombatDialogueRows({ 65 }, self._phase)
        end
    end
    if not self._proxy:CheckNpcCurActionIsDone(self._uuid) or not self._proxy:CheckCanCastSkill(self._uuid) then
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
    self:UpdateAirCombatDialogue(dt)
    if not self._flyCombatMode then return end
    local currentTime = self._proxy:GetNpcTime(self._uuid) --攻击间隔CD
    self:UpdateMoveShake()
    local cameraTime = self._proxy:GetFightTime()
    self:UpdateMoveCameraSway(cameraTime)
    self:UpdateFlightCameraNoise(cameraTime)
    self:UpdateEnemyTarget(currentTime)
    self:UpdateForwardFlightSpeed(dt)
    self:DebugTargetSearch(currentTime)
    self:UpdateAttackInput(currentTime)

    if self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self:UpdateDodgeInput(currentTime)
    else
        self._bufferedDodgeExpireTime = false
    end
end

---@return nil
function XChar3508:ClearFlyCombatMode()
    self:ClearBattleCombatSignalListener()
    self._flyForwardMoveStopped = false
    self._airCombatDialogueQueue = {}
    self._airCombatDialogueFinishTime = false
    self._attackPressTime = false
    self._attackCharged = false
    self._bufferedFireExpireTime = false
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
        self._proxy:RemoveBuff(self._uuid, NEAR_FLIGHT_CAMERA_BUFF_ID)
        self._proxy:RemoveBuff(self._uuid, FLY_CAMERA_FOLLOW_BUFF_ID)
        self._flyCameraFollowActive = false
    end
    for _, buffId in ipairs(self._phaseExtraBuffList or EMPTY_LIST) do
        self._proxy:RemoveBuff(self._uuid, buffId)
    end
    self._phaseExtraBuffList = false
    if self._flyCombatMode and self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self._proxy:CloseFlyCombat()
        if self._baseFlyCombatParam then
            self._proxy:SetFlyCombatParam(self._baseFlyCombatParam)
        end
    end
    self._baseFlyCombatParam = nil
    self._forwardFlightParam = nil
    self._forwardFlightNextUpdate = nil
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
    self:ClearFlyCombatMode()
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

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---首帧角色初始化：补出生Buff并执行原ScriptInit逻辑。
---@return nil
function XChar3508:CharInit()
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3508000) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3508000, 1, 0, 0)
    end
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3510000) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3510000, 1, 0, 0)
    end
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3508111) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3508111, 1, 0, 0)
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
    self._bufferedFireCharged = false
    self._burstFireCameraShakeNextTime = false
    self._bufferedDodgeExpireTime = false
end

---默认进入开场模式，标记Buff切换模式；表现接口仅操作本地玩家。
---@param mode number
---@return nil
function XChar3508:EnterFlyCombatMode(mode)
    local previousMode = self._flyCombatMode
    self._flyCombatMode = mode
    self._flyForwardMoveStopped = false
    self._nuclearQteSourceUUID, self._nuclearQteCastId = nil, nil
    self._forwardFlightNextUpdate = nil
    self._enemyTargetUUID = false
    self._enemyTargetNextTime = false
    self:ResetFlyCombatInput()
    if not previousMode then
        self._proxy:AddNpcFlag(self._uuid, ForbidCheckOnAir)
        self._proxy:SetNpcGravity(self._uuid, 0, 0)
    end
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    if mode == OPENING_FLY_COMBAT_MODE then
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
    self._proxy:OpenFlyCombat(Fly, Move + EFlyCombatControlMask.Attack + EFlyCombatControlMask.Dodge)
    if self._flyCombatMode == BATTLE_FLY_COMBAT_MODE then
        self._proxy:OpenFlyCombatAim(FLY_COMBAT_AIM_PARAM.OFFSET_X, FLY_COMBAT_AIM_PARAM.OFFSET_Y,
            FLY_COMBAT_AIM_PARAM.MIN_DISTANCE, FLY_COMBAT_AIM_PARAM.MAX_DISTANCE,
            FLY_COMBAT_AIM_PARAM.SMOOTH_TIME, FLY_COMBAT_AIM_PARAM.SCALE)
    else
        self._proxy:CloseFlyCombatAim()
    end
end

---专用子弹命中时触发一次飞行受击动作。
---@return nil
function XChar3508:PlayBattleKnockbackHitAction()
    local proxy = self._proxy
    local npcUUID = self._uuid
    if self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE or npcUUID ~= proxy:GetLocalPlayerNpcId() or proxy:CheckNpcAction(npcUUID, Death) or proxy:CheckNpcAction(npcUUID, Dying) then
        return
    end
    local actionId = HIT_ACTION_IDS[proxy:Random(1, #HIT_ACTION_IDS)]
    -- 专用击退弹立即进入受击动作，不等待攻击或闪避结束，也不走普通敌弹的第二次受击分支。
    proxy:AbortAction(npcUUID, true)
    if not proxy:CastSkillActionNotCheck(npcUUID, actionId, 0, 0) then
        XLog.Error("[3508] 击退弹受击动作释放失败 npcUUID=" .. tostring(npcUUID) .. " actionId=" .. tostring(actionId))
    end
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

---@return nil
function XChar3508:ClearFlightCameraSway()
    if self._flightCameraSwayBuffId and self._flightCameraSwayBuffId ~= 0 then
        self._proxy:RemoveBuff(self._uuid, self._flightCameraSwayBuffId)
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
    local wanted = swayBuffByAxis[x][y]
    if wanted == self._flightCameraSwayBuffId then
        return
    end
    if wanted ~= 0 and isLocalPlayer and self._lastCameraSwayToggleTime and currentTime - self._lastCameraSwayToggleTime < FLY_CAMERA_SWAY_TOGGLE_INTERVAL then
        return
    end
    local previousAxisX = self._appliedCameraSwayAxisX
    self:ClearFlightCameraSway()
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
    if self._cameraSwayAxisX ~= 0 or self._cameraSwayAxisY ~= 0 then
        self._flightCameraNoiseMoveUntil = currentTime + FLY_CAMERA_NOISE_MOVE_TAIL
    end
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

-- 一阶段按下单发、长按蓄满松开齐射；二阶段点击三连发。冷却中的输入最多保留0.1秒。
---@param currentTime number
---@return nil
function XChar3508:UpdateAttackInput(currentTime)
    if not self._flyCombatMode then return end
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        self._attackPressTime = false
        self._attackCharged = false
        self._bufferedFireExpireTime = false
        return
    end

    -- 二阶段只在按下时缓存一次齐射，长按与松开不再续发。
    if self._phase == BURST_FIRE_PHASE then
        if self._proxy:IsKeyDown(ENpcOperationKey.Attack) then
            self:BufferFire(currentTime, false)
        end
    else
        if self._proxy:IsKeyDown(ENpcOperationKey.Attack) then
            self._attackPressTime = currentTime
            self._attackCharged = false
            self:BufferFire(currentTime, false)
        end

        local isHeld = self._proxy:IsKeyHold(ENpcOperationKey.Attack)
        local isReleased = self._proxy:IsKeyUp(ENpcOperationKey.Attack)
        if self._attackPressTime then
            if (isHeld or isReleased) and currentTime - self._attackPressTime >= ATTACK_CHARGE_TIME then
                self._attackCharged = true
            end
            if isReleased then
                if self._attackCharged then
                    self:BufferFire(currentTime, true)
                end
                self._attackPressTime = false
                self._attackCharged = false
            elseif not isHeld and not self._proxy:IsKeyDown(ENpcOperationKey.Attack) then
                -- 输入被禁用或中断时取消蓄力。
                self._attackPressTime = false
                self._attackCharged = false
            end
        end
    end

    if self._bufferedFireExpireTime then
        if currentTime > self._bufferedFireExpireTime then
            self._bufferedFireExpireTime = false
        elseif self:TryFire(currentTime, self._bufferedFireCharged) then
            self._bufferedFireExpireTime = false
        end
    end
end

---设置开火阶段：一阶段单发/蓄力齐射，二阶段点击三连发。
---@param phase number
---@return boolean
function XChar3508:SetPhase(phase)
    if phase ~= NORMAL_FIRE_PHASE and phase ~= BURST_FIRE_PHASE then
        return false
    end

    local previousPhase = self._phase
    self._phase = phase
    if previousPhase ~= phase then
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
    if phase == BURST_FIRE_PHASE then
        self:QueueAirCombatDialogueRows({ 70, 71, 72, 73 }, phase)
    else
        -- 结尾一阶段进入时播放入场对话；开场空战不触发。
        self:QueueAirCombatDialogueRows({ 63, 64 }, 0)
    end
    -- 切阶段时清掉按键相关状态，避免蓄力或缓存射击跨阶段残留
    self._attackPressTime = false
    self._attackCharged = false
    self._bufferedFireExpireTime = false
    self._burstFireCameraShakeNextTime = false
    -- 切阶段附加 Buff：先摘掉上一阶段的，再挂当前阶段的
    self:ApplyPhaseExtraBuffs(phase)

    return true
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

---二阶段一次点击发射三颗；每颗优先选择瞄准目标，无目标时沿用BOSS/正前方兜底。
---@return boolean 是否至少成功发射一颗
function XChar3508:FirePhaseTwoBurst()
    local hasFired = false
    for _ = 1, BURST_FIRE_COUNT do
        local success
        if self._proxy:IsFlyCombatAimListEmpty() then
            success = self:FireWhenNoAimTarget()
        else
            success = self:FireToAimTarget()
        end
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
function XChar3508:PlayMissileHitFeedback(targetNpcUUID, damaged)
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
        self._proxy:ApplyMagic(self._uuid, targetNpcUUID, MISSILE_DAMAGE_PAUSE_BUFF_ID, 1, 0, 0)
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
    self._bufferedFireExpireTime = currentTime + ATTACK_BUFFER_TIME
    self._bufferedFireCharged = charged
end

---@param currentTime number
---@param charged boolean
---@return boolean
function XChar3508:TryFire(currentTime, charged)
    if not self._flyCombatMode then return false end
    if currentTime < self._nextFireTime then
        return false
    end

    local success
    local cameraShakeMagic = charged and FIRE_CAMERA_SHAKE_MAGIC.CHARGED or FIRE_CAMERA_SHAKE_MAGIC.NORMAL
    if self._flyCombatMode == OPENING_FLY_COMBAT_MODE then
        success = self:FireOpening(charged)
    elseif self._phase == BURST_FIRE_PHASE then
        success = self:FirePhaseTwoBurst()
        cameraShakeMagic = FIRE_CAMERA_SHAKE_MAGIC.BURST
    elseif charged then
        success = self:FireCharged()
    elseif self._proxy:IsFlyCombatAimListEmpty() then --判断瞄准列表是否为空
        success = self:FireWhenNoAimTarget()
    else
        success = self:FireToAimTarget() --向瞄准列表的对象发射子弹
    end
    if success then
        self:PlayFireCameraShake(cameraShakeMagic)
    end

    self._nextFireTime = currentTime + INPUT_COOLDOWN
    return true
end

---开场只追踪带3510001的存活Npc，按角色实时三维朝向判断前方锥形范围。
---@param targetUUID number|nil
---@return boolean
function XChar3508:IsOpeningTargetInFront(targetUUID)
    if not self:IsAliveNpc(targetUUID) or not self._proxy:TryQueryBuffLevel(targetUUID, OPENING_TARGET_BUFF_ID) then
        return false
    end
    local position = self._proxy:GetNpcPosition(self._uuid)
    local target = self._proxy:GetNpcPosition(targetUUID)
    local x, y, z = target.x - position.x, target.y - position.y, target.z - position.z
    local distanceSquared = x * x + y * y + z * z
    if distanceSquared < 0.000001 or distanceSquared > OPENING_TRACK_MAX_DISTANCE * OPENING_TRACK_MAX_DISTANCE then
        return false
    end
    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local pitch, yaw = rad(rotation.x), rad(rotation.y)
    local forwardDot = x * sin(yaw) * cos(pitch) - y * sin(pitch) + z * cos(yaw) * cos(pitch)
    return forwardDot >= sqrt(distanceSquared) * OPENING_TRACK_MIN_FORWARD_DOT
end

---普通/蓄力：开场追踪分支使用502插值追踪弹；发射失败用501线性弹打前方随机点。
---@param charged boolean
---@return boolean
function XChar3508:FireOpening(charged)
    local targetUUID = self:GetCachedEnemyNpcUUID()
    local trackTarget = self:IsValidEnemyNpc(targetUUID)
    local configs = charged and self:GetSalvoLaunchConfigs(CHARGED_MIN_SHOT_COUNT) or nil
    local count = charged and CHARGED_MIN_SHOT_COUNT or 1
    local hasFired = false
    for index = 1, count do
        local config = configs and configs[index] or self:GetSpreadMissileLaunchConfig()
        local success = false
        success = self._proxy:LaunchMissile(self._uuid, targetUUID, config.LAUNCH_ID, OPENING_TRACK_MISSILE_TEMPLATE_ID, 1)
        --if trackTarget then
        --    XLog.Warning("向目标释放，目标是"..targetUUID)
        --    success = self._proxy:LaunchMissile(self._uuid, targetUUID, config.LAUNCH_ID, OPENING_TRACK_MISSILE_TEMPLATE_ID, 1)
        --end
        if not success then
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
function XChar3508:LaunchOpeningMissileToPosition(x, y, z, launchId)
    local launch = CS.StatusSyncFight.XMissileConfig.GetLaunchTemplate(launchId)
    if not launch then
        return false
    end
    local launchPosition = self._proxy:TransformPointByActor(self._uuid, launch.BornOffset)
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

---收到3510的阶段收尾信号后停止前飞，停飞状态保持到下一次进入空战。
---@return nil
function XChar3508:StopFlyCombatForwardMove()
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE or self._flyForwardMoveStopped then
        return
    end
    self._flyForwardMoveStopped = true
    self._proxy:SetFlyCombatParam(FLY_COMBAT_STOP_PARAM)
end

---每0.1秒按Boss当前流程和玩家剩余Z距离调速；位置硬上限在C#每次提交时生效。
function XChar3508:UpdateForwardFlightSpeed(dt, force)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId()
        or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE or self._flyForwardMoveStopped then return end
    local now = self._proxy:GetFightTime()
    if not force and (dt == 0 or self._forwardFlightNextUpdate and now < self._forwardFlightNextUpdate) then return end
    self._forwardFlightNextUpdate = now + FORWARD_FLIGHT_REFRESH_INTERVAL
    -- 老客户端没有硬边界参数时保持停飞，避免仅依靠Lua采样出现越界。
    if not self._baseFlyCombatParam or self._baseFlyCombatParam.ForwardMoveMaxZ == nil then
        self._proxy:SetFlyCombatParam(FLY_COMBAT_STOP_PARAM)
        return
    end
    local bossUUID = self._combatSignalNpcUUID or 0
    local boss = bossUUID ~= 0 and self._proxy:GetActorScriptObject(EScriptType.Npc, bossUUID, 3510)
    local phase, afterTeleport, remaining
    if boss and boss.GetForwardFlightPlan then phase, afterTeleport, remaining = boss:GetForwardFlightPlan() end
    local config = FORWARD_FLIGHT_PHASE_CONFIG[phase or self._phase]
    local targetZ = afterTeleport and PLAYER_POSITION_BY_DISTANCE_INDEX[1].z or config and config.teleportZ
        or PLAYER_POSITION_BY_DISTANCE_INDEX[1].z
    if not phase and self._forwardFlightParam then targetZ = self._forwardFlightParam.ForwardMoveMaxZ end
    local position = self._proxy:GetNpcPosition(self._uuid)
    local speed = 0
    if remaining and remaining > 0 and position.z < targetZ then
        speed = math.min(FORWARD_FLIGHT_MAX_SPEED, (targetZ - position.z) / math.max(remaining, 0.15))
    end
    local param = self._forwardFlightParam
    if not param then param = {}; self._forwardFlightParam = param end
    param.ForwardMoveSpeed, param.ForwardMoveMaxZ = speed, targetZ
    self._proxy:SetFlyCombatParam(param)
end

---爆炸传送保留原档位相机，使用独立落点，避免把一阶段终点9000当作爆炸落点。
function XChar3508:TeleportForBattleExplosion(phase)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() or self._flyCombatMode ~= BATTLE_FLY_COMBAT_MODE then return false end
    local config = FORWARD_FLIGHT_PHASE_CONFIG[phase]
    if not config then return false end
    self._battleExplosionPositionZ = config.teleportZ
    self:SetPlayerPositionByDistanceIndex(phase == 1 and 1 or 2)
    self._battleExplosionPositionZ = nil
    return true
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
    self._proxy:RegisterEvent(MissileHit)
    if DEBUG_OPENING_MISSILE and XMain.IsClient and IsDebug then
        self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
        self._proxy:RegisterEvent(EWorldEvent.MissileDead)
        self._proxy:RegisterEvent(EWorldEvent.OnMissileColliderNpc)
    end
end

---近档使用更大的移动范围及独立相机层，中/远档恢复基础配置。
---@return nil
function XChar3508:ClearNearFlightCameraBaseHeight()
    self._proxy:RemoveBuff(self._uuid, NEAR_FLIGHT_CAMERA_BASE_HEIGHT_BUFF_ID)
    for _, buffId in ipairs(LEGACY_NEAR_FLIGHT_CAMERA_PITCH_BUFF_IDS) do
        self._proxy:RemoveBuff(self._uuid, buffId)
    end
end

---@param distanceIndex number
---@return nil
function XChar3508:ApplyDistanceFlightProfile(distanceIndex)
    if not self._flyCombatMode or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then return end
    self:ClearFlightCameraSway()
    -- SetFlyCombatParam是增量接口，每次先恢复完整快照，避免近/中/远或开场参数残留。
    if self._baseFlyCombatParam then
        self._proxy:SetFlyCombatParam(self._baseFlyCombatParam)
    end
    self:ClearNearFlightCameraBaseHeight()
    if self._flyCombatMode == OPENING_FLY_COMBAT_MODE then
        self._proxy:SetFlyCombatParam(OPENING_FLY_COMBAT_PARAM)
        self._proxy:RemoveBuff(self._uuid, NEAR_FLIGHT_CAMERA_BUFF_ID)
        return
    end
    self._proxy:SetFlyCombatParam(FLY_COMBAT_PARAM)
    if self._flyForwardMoveStopped then
        self._proxy:SetFlyCombatParam(FLY_COMBAT_STOP_PARAM)
    end
    if distanceIndex == 1 then
        self._proxy:SetFlyCombatParam(NEAR_FLY_COMBAT_PARAM)
        self._proxy:ApplyMagic(self._uuid, self._uuid, NEAR_FLIGHT_CAMERA_BUFF_ID, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, NEAR_FLIGHT_CAMERA_BASE_HEIGHT_BUFF_ID, 1, 0, 0)
    else
        self._proxy:RemoveBuff(self._uuid, NEAR_FLIGHT_CAMERA_BUFF_ID)
    end
end

---按近、中、远档位传送角色，并应用对应的相机表现。
---@param distanceIndex number
---@return nil
function XChar3508:SetPlayerPositionByDistanceIndex(distanceIndex)
    local position = PLAYER_POSITION_BY_DISTANCE_INDEX[distanceIndex]
    if position and self._battleExplosionPositionZ then
        position = { x = position.x, y = position.y, z = self._battleExplosionPositionZ }
    end
    if not position then
        if IsDebug then
            Warning("[3508] 缺少玩家位置档位 " .. tostring(distanceIndex))
        end
        return
    end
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
    self._proxy:ApplyMagic(self._uuid, self._uuid, PLAYER_POSITION_OFFSET_MAGIC_LIST[distanceIndex], 0, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, PLAYER_POSITION_FOV_MAGIC_LIST[distanceIndex], 0, 0, 0)
    if isLocalPlayer then
        self._proxy:ResetCamera(true, 0, true)
        self:UpdateForwardFlightSpeed(0, true)
    end
end

return XChar3508
