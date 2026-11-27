-- 文件说明：8025 的出生镜头效果、格挡、破韧表现、命中buff弹刀、子弹碰撞弹刀、主动远离和环绕游泳行为。
-- 格挡流程：Start 防御生效 → Loop 等待 → Hit 受击 → Loop；满足条件后反击、结束或破防。
-- 普通破韧与 OD Break 可以随时清除格挡，本文件通过 Base 的扩展回调接入这些状态。
-- 下文的 self._uuid 是当前怪物 UUID，self._proxy 是调用战斗引擎接口的对象。

-- region 一、依赖、技能编号和规则配置

local Base = require("Character/FightCharBase/XHaru20MonsterBase") -- 怪物基类：生命周期、事件分发及通用战斗状态。
local EGameplayTag = require("Enum/XGameplayTag") -- 游戏标签枚举：用于区分弹刀子弹的强度。
local GameplayTag = require("Tools/GameplayTag/GameplayTag") -- 标签工具：判断子弹是否具有允许的反制标签。

-- 缓存状态树 Bool 黑板写入器，OD Break 时清除 Turboexist。
local setTurboexistBlackboardBool

-- 沧龙首个非暂停更新帧施加给所有玩家编队角色的镜头效果，包含上场角色与后台角色。
local PLAYER_CAMERA_MAGIC_ID = 8025035 -- AddBuff：由 Buff 中的镜头修改 Magic 控制各玩家本地镜头。
local SPAWN_SOFT_LOCK_PART_ID = 0 -- 出生软锁使用 HitCase 本体锁点，该部位不在出生索敌屏蔽列表中。
local SPAWN_SOFT_LOCK_RETRY_INTERVAL = 0.2 -- 玩家或锁点未就绪时的重试间隔，单位秒。
local SM_PLAY_FINISH_ACTION_ID = 8025007 -- 状态树“被动行为/SMplay受击”释放的动作，仅供Lua识别表现回调。
local LARGE_PARRY_HIT_ACTION_ID = 8025013 -- 状态树“被动行为/大弹刀受击”播放的受击动作。
---@type number
local BREAK_GROUND_RAY_DISTANCE = 100 -- 破韧时在当前位置下方查找地面，最大检测距离为 100 米。
---@type number
local TEST_LOCK_HP_LEVEL_ID = 70102 -- 仅此任务关卡添加测试用锁血效果。

-- 8025 允许轻、中、重及 CommanderRed Counter 标签，通过 OnConfig 交给 Base 统一判定。
local PARRY_COUNTER_TAGS = {
    EGameplayTag.Missile_Parry_Counter_Heavy, -- 重强度反制。
    EGameplayTag.Missile_Parry_Counter_Light, -- 轻强度反制。
    EGameplayTag.Missile_Parry_Counter_Medium, -- 中强度反制。
    EGameplayTag.Missile_Parry_Counter_Light_CommanderRed, -- 指挥官红色攻击反制。
}

-- 格挡技能及规则集中配置，时间单位均为秒。
local BLOCK_ACTION = {
    Start = 8025036, -- 格挡起手：接到 BlockStart 帧事件后才开始防御。
    Loop = 8025037, -- 格挡待机：等待攻击，并计算连续待机时间。
    Hit = 8025038, -- 格挡受击：播放防御命中动作，累计次数和动作持续时间。
    Finish = 8025039, -- 格挡结束：连续 Loop 超过 15 秒后播放。
    Counter = 8025040, -- 格挡反击：受击次数达到 10 次或累计受击时间达到 10 秒后播放。
    Break = 8025041, -- 格挡破防：本轮实际扣血超过最大生命值 2% 后播放。
}
local BLOCK_BUFF_KIND = 1000528 -- 基类约定的怪物格挡状态，Magic ID 与 Kind 相同。
-- 护盾表现 Magic 均为 AddBuff，Buff Kind 与 Magic ID 相同，可按这些 Kind 统一移除。
local BLOCK_SHIELD_EFFECT_ID = 8025028 -- 防御期间的常驻护盾特效。
local BLOCK_SHIELD_ENTER_EFFECT_ID = 8025027 -- 进入防御时的附加护盾特效，持续时间沿用 Buff 配置。
local BLOCK_SHIELD_HIT_EFFECT_ID = 8025029 -- 防御期间每次受击时重播的护盾反馈特效。
local BLOCK_HIT_INTERVAL = 0.2 -- 两次格挡受击实际释放的最短间隔；间隔内命中不补播。
local BLOCK_HIT_COUNT_LIMIT = 10 -- 反击次数门槛：只统计成功释放的格挡受击动作。
local BLOCK_HIT_TIME_LIMIT = 10 -- 反击时间门槛：累计处于 Hit 动作的时间，Loop 期间暂停累计。
local BLOCK_LOOP_TIME_LIMIT = 15 -- 格挡结束门槛：连续 Loop 严格超过此时间，受击后重新计时。
local BLOCK_DAMAGE_RATE_LIMIT = 0.2 -- 破防比例：累计实际扣血严格超过最大生命值的此比例。

-- fangyujing 帧事件使用的子弹配置；由技能目标自己向自己发射预警子弹。
local FANGYUJING_LAUNCH_ID = 8025008 -- 发射器 ID：控制子弹的出生位置、朝向等参数。
local FANGYUJING_MISSILE_ID = 8025062 -- 子弹 ID：当前技能目标身上的预警表现。
local FANGYUJING_MISSILE_LEVEL = 1 -- 子弹等级：采用引擎说明中的默认等级 1。

-- Buff 弹刀的动作限制与反馈分类；不再用虚拟子弹配置 ID 代替判定来源。
local PARRY_TYPE_BY_ACTION = {
    [8025012] = "Small", -- 当前动作为 8025012：小弹刀。
    [8025049] = "Large", -- 当前动作为 8025049：大弹刀。
}
local PARRY_SUCCESS_EVENT_BY_TYPE = {
    Small = "tandaochenggongxiao", -- 小弹刀成功：发送给沧龙自身的单体事件。
    Large = "tandaochenggongda", -- 大弹刀成功：发送给沧龙自身的单体事件。
}

-- 主动远离的测试参数：距离是每轮前游的实际行程，单位米；时间单位秒。
local RETREAT_CONFIG = {
    Distance = 10, -- 从第二步开始时的位置向前游 10 米，不按与玩家的间隔补差。
    ArriveDistance = 0.1, -- 距离目的点不超过 0.1 米，视为已经抵达。
    TurnAngle = 45, -- 朝向误差不超过左右各 45 度时，不再补转向动作。
    TurnDuration = 2, -- 左右转动作按 2 秒配置，避免朝向提前满足时截断动作表现。
    TurnTimeout = 8, -- 单次转幅不足时补转；整段转向超过 8 秒仍未对准则失败。
    MoveTimeout = 8, -- 前游动最多执行 8 秒，到达后由脚本提前结束。
    StuckTimeout = 1.5, -- 连续 1.5 秒没有有效前进，视为受阻或技能没有位移。
    ProgressDistance = 0.1, -- 向目的点至少接近 0.1 米，才刷新受阻计时。
    GroundRayDistance = 5, -- 为目的点寻找地面时，允许向下检测的最大距离。
    WallPadding = 1, -- 直线路径遇到障碍时，目的点与命中位置至少保留 1 米。
    DirectionSamples = 16, -- 入场时比较周围 16 个方向，先找能游满 10 米的路径。
    WallClearance = 5, -- 比较目的点周围 5 米内的空气墙间距，优先游向更开阔的位置。
    DebugLog = true, -- 测试阶段输出进入、阶段结束和失败原因；稳定后可改为 false。
    ForwardAction = 8025022, -- 向前游动技能：位移由技能动画或技能移动帧事件提供。
    LeftAction = 8025046, -- 左转技能：使用 DynamicTurn 的固定逆时针方向。
    RightAction = 8025047, -- 右转技能：使用 DynamicTurn 的固定顺时针方向。
}

-- 环绕参数只在 Lua 中生效，不修改与主动远离共用的 Action/Keyframe 表。
local ORBIT_CONFIG = {
    Radius = 10, -- 期望与角色保持的水平距离，单位米；不要求入场时先到达精确半径。
    Duration = 4, -- 环绕前游持续 4 秒；起手和收尾转向不计入。
    Speed = 4, -- 前游最大速度，米/秒。当前 Walk 根位移为 0，由脚本提供位移。
    Acceleration = 4, -- 起游加速度，米/秒²，避免切到前游时立即达到最大速度。
    Direction = 0, -- 0 每轮交替；1 顺时针；-1 逆时针。方向在同一轮中保持不变。
    TurnSpeed = 90, -- 前游期间朝向每秒最多转 90 度；起手和收尾由左右转技能控制。
    ArriveAngle = 5, -- 起手对准环绕切线的角度误差；收尾使用状态树的头前范围。
    TurnTimeout = 5, -- 起手转向最多 5 秒，防止其他控制抢占朝向。
    TurnPointDistance = 10, -- 起手目标点：沿当前环绕切线前方10米，固定为世界坐标。
    TurnActionDuration = 1.2, -- 左右转动作的保底表现时间；优先读取本次动作的前摇+释放时间。
    OutsideFrontFrom = 45, -- 与状态树“非头前”判断一致：45°至315°为头前范围之外。
    OutsideFrontTo = 315,
    AimTurnTimeout = 5, -- 收尾最多 5 秒；目标移动或单次转幅不足时重新选左右转。
    RadialGain = 0.25, -- 半径误差转换为径向修正，越大越快回到期望距离。
    MaxRadialCorrection = 0.8, -- 限制径向修正强度，保留环绕分量。
    StuckTimeout = 2, -- 持续 2 秒没有实际 XZ 位移就退出本轮。
    ProgressDistance = 0.1, -- 累计移动 0.1 米刷新受阻计时。
    MaxStepTime = 0.1, -- 长帧最多按 0.1 秒移动/旋转，避免补算大距离。
    ForwardAction = 8025022, -- Walk：仅提供前游动画。
    LeftAction = 8025046, -- 起手/收尾左转，与主动远离共用；DynamicTurn读取世界坐标目标点。
    RightAction = 8025047, -- 起手/收尾右转，与主动远离共用；不调用左右游动或 Walkb。
    DebugLog = true,
}

local ORBIT_TASK_HANDLERS = {
    OrbitTurnEnter = "EnterOrbitTurn",
    OrbitTurnTick = "TickOrbitTurn",
    OrbitMoveEnter = "EnterOrbitMove",
    OrbitMoveTick = "TickOrbitMove",
    OrbitAimEnter = "EnterOrbitAim",
    OrbitAimTick = "TickOrbitAim",
    OrbitStageExit = "ExitOrbitStage",
    OrbitExit = "ExitOrbitSwim",
    WanderTurnEnter = "EnterRetreatTurn", -- 新徘徊先复用主动远离的转身与选路。
    WanderOrbitTurnEnter = "EnterWanderOrbitTurn", -- 远离完成后直接转向环绕切线。
    WanderExit = "ExitWander", -- 新徘徊父节点退出时统一清理两个阶段。
}

-- 状态树 Lua 任务名到处理函数的映射；名称必须与 8025 状态树中的字符串完全一致。
local RETREAT_TASK_HANDLERS = {
    RetreatTurnEnter = "EnterRetreatTurn", -- 初始化目的点，并开始第一步转身。
    RetreatTurnTick = "TickRetreatTurn", -- 检查第一步转身是否完成。
    RetreatMoveEnter = "EnterRetreatMove", -- 开始第二步前游动。
    RetreatMoveTick = "TickRetreatMove", -- 检查到达、越过目的点、受阻和超时。
    RetreatAimEnter = "EnterRetreatAim", -- 获取最新主控角色，并开始第三步瞄准。
    RetreatAimTick = "TickRetreatAim", -- 检查第三步瞄准是否完成。
    RetreatStageExit = "ExitRetreatStage", -- 子节点退出时，只结束该阶段持有的技能。
    RetreatExit = "ExitRetreat", -- 父节点退出时，清除整轮行为的运行数据。
}

-- endregion

-- region 二、角色注册与引擎生命周期入口

---8025 怪物脚本：格挡玩法在本类实现，通用仇恨、普通破韧和 OD 仍由 Base 管理。
---@class XChar8025 : XHaru20MonsterBase
local XChar8025 = XDlcScriptManager.RegCharScript(8025, "XChar8025", Base)

---脚本初始化入口：启动 Base 的 Awake → Config → Init 流程。
function XChar8025:ScriptInit()
    -- 先让基类创建模块和运行变量，出生效果由首帧回调执行。
    Base.ScriptInit(self)
    -- 等怪物创建完成、部位索敌目标注册后，在首次有效帧施加屏蔽。
    self._partSearchBlockPending = true
    self._spawnSoftLockPending = XMain.IsClient -- 每个客户端只为本端玩家请求一次出生软锁。
end

---每次初始化后的首个非暂停更新帧施加出生效果，早于各模块本帧更新。
---@param dt number 当前有效帧间隔，单位秒。
function XChar8025:OnFirstUpdate(dt)
    Base.OnFirstUpdate(self, dt)
    -- 出生效果：添加霸体，普通破韧期间会移除，恢复后补回。
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000418,0,0,0)
    -- 出生效果：免疫牵引，避免被牵引效果改变位置。
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000423,0,0,0)
    -- 调试效果：保留原有的挂机 Buff。
    --self._proxy:ApplyMagic(self._uuid,self._uuid,1000520,0,0,0)
    -- 锁定效果：保留原有的两条永久软锁相关 Magic 配置。
    self._proxy:ApplyMagic(self._uuid,self._uuid,8025001,0,0,0)
    self._proxy:ApplyMagic(self._uuid,self._uuid,8025002,0,0,0)
    -- 显示效果：添加怪物箭头标志。
    self._proxy:ApplyMagic(self._uuid,self._uuid,8025004,0,0,0)
    -- 测试用锁血：仅在任务关卡 70102 中添加。
    if self._proxy:GetCurrentLevelId() == TEST_LOCK_HP_LEVEL_ID then
        self._proxy:ApplyMagic(self._uuid,self._uuid,8025053,0,0,0)
    end
    -- 出生镜头：沧龙为施法者，对当前已经创建的所有玩家角色施加效果，包含后台角色。
    self:ApplyCameraMagicToAllPlayers()
end

---帧更新入口：Base 在首个有效帧调用 OnFirstUpdate，每个有效帧调用 OnUpdate，暂停时不推进。
---@param dt number 本次引擎更新间隔，单位秒；为 0 时由 Base 跳过具体怪物更新。
function XChar8025:Update(dt)
    -- 这里只转交基类；格挡判断统一写在 OnUpdate，避免重复推进时间。
    Base.Update(self, dt)


end

-- endregion

-- region 三、格挡初始化与模块订阅

---Awake 扩展口：创建格挡运行变量，此时不向引擎施加效果。
function XChar8025:OnAwake()
    Base.OnAwake(self)
    self._normalBreakEffectsActive = false -- 普通破韧是否仍持有瘫痪和霸体移除效果，覆盖 Before 到恢复结束的全流程。
    self._odBreakEffectsActive = false -- OD Break 是否仍持有同一套控制效果；两种状态都结束后才允许恢复。
    self._odBreakGaugeLocked = false -- 标记本轮 OD Break 添加的锁破韧效果，结束或脚本退出时解除。
    self._cameraMagicTargets = {} -- 记录本次初始化中已施加镜头效果的角色 UUID，避免重复加载通知重复加 Buff。
    self._cameraMagicPending = false -- 玩家晚于沧龙加载时，等待下一有效帧补发，避免在加载事件栈内操作角色。
    self._spawnSoftLockPending = false -- ScriptInit 在基类初始化完成后开启；出生锁定完成后不随换人重复触发。
    self._spawnSoftLockRetryTime = 0 -- 距离下一次出生锁点就绪检查的剩余时间。
    self._retreat = nil -- 主动远离每轮独立保存目标、目的点、计时和技能释放编号。
    self._orbitSwim = nil -- 当前环绕的动作、目标和计时数据，进入环绕时创建。
    self._orbitNextDirection = 1 -- 默认每轮交替方向，各怪物实例独立保存。
    self:ResetBlockData()
    self._blockChangingAction = false -- 标记脚本内部正在切技，防止退出回调误判为外部打断。
    self._blockActionToEnd = nil -- 暂存 BlockEnd 要结束的动作 ID，等待下一有效帧处理。
    self._skillTargetActionId = nil -- 保存目标所属的技能动作 ID，防止帧事件误用其他动作的目标。
    self._skillTargetUUID = nil -- 保存本次技能实际指定的 NPC 目标，不受主控换人或仇恨变化影响。
    self._smPlayFinishLauncherUUID = nil -- 暂存外部SMPlayFinish，下一有效帧转发给自身状态树。
    self._smPlayFinishFeedbackSourceUUID = nil -- 本次事件来源，只用于8025007成功释放后的表现。
end

---Config 扩展口：开启怪物格挡，配置本怪物允许的弹刀 Counter Tag。
function XChar8025:OnConfig()
    Base.OnConfig(self)
    self.moduleConfigs.MonsterBlockStateModule.Enabled = true
    -- 沿用 Base 的窗口 Buff Kind 1000544，不限制 Buff 配置 ID。
    -- 例如现有 Buff 8025051 的 Kind 包含 1000544 时，也能打开弹刀窗口。
    -- 两条判定路径共用此 Counter 范围；Buff 命中不检查怪物 Trigger Tag。
    self.moduleConfigs.CounterModule.CounterTags = PARRY_COUNTER_TAGS
end

---Init 扩展口：基类模块安装完成后，补充本角色需要的动作退出和生命变化订阅。
function XChar8025:OnInit()
    Base.OnInit(self)
    -- 玩家可能晚于怪物创建；使用引擎已有的加载完成事件，给后续就绪的上场、后台角色补发镜头效果。
    self._proxy:RegisterEvent(EWorldEvent.NpcLoadComplete)
    -- 状态树通过这个自身定向事件调用下文 StateTreeTask，Lua 必须回报任务运行状态。
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    -- 动作退出用于自然衔接和外部打断清理；生命变化给出实际扣血，避免把护盾伤害计入破防。
    -- 技能释放前记录目标，保证 0 秒帧事件也能使用；释放后再更新为引擎实际提交的目标。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore) -- 全局技能释放前通知，在回调中只记录自身。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter) -- 全局技能释放后通知，确认实际技能目标。
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction) -- 全局动作退出通知，清理目标记录并处理格挡衔接。
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.Life) -- 只监听自身生命属性的实际变化。
    -- 弹刀命中、Buff 增删及成功广播由 Base.CounterModule 统一订阅。
end

-- endregion

-- region 出生镜头与软锁：全体玩家编队镜头效果，以及本端玩家的一次性入场锁定

---给关卡内全部玩家的编队角色施加镜头效果；同一角色在本次初始化中只施加一次。
function XChar8025:ApplyCameraMagicToAllPlayers()
    -- true 表示包含后台角色；不只取本端主控，也不限制角色是否正在场上操作。
    local playerList = self._proxy:GetPlayerNpcList(true) or {}
    for _, playerUUID in ipairs(playerList) do
        -- 跳过无效或已销毁对象；后台角色仍是有效 NPC，所以不会因为未上场而被排除。
        if playerUUID and playerUUID ~= 0 and self._proxy:CheckNpc(playerUUID)
            and not self._cameraMagicTargets[playerUUID] then
            -- 先记录再施加，避免效果触发其他同步事件时对同一角色重复执行。
            self._cameraMagicTargets[playerUUID] = true
            self._proxy:ApplyMagic(self._uuid, playerUUID, PLAYER_CAMERA_MAGIC_ID, 0, 0, 0)
        end
    end
end

---玩家与本体锁点就绪后请求一次软锁；已有硬锁、强制锁或自身软锁时保留当前锁定。
---@param dt number 当前有效帧间隔，单位秒。
function XChar8025:UpdateSpawnSoftLock(dt)
    if not self._spawnSoftLockPending or self._partSearchBlockPending then
        return
    end
    if not XMain.IsClient or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self._spawnSoftLockPending = false
        return
    end

    self._spawnSoftLockRetryTime = self._spawnSoftLockRetryTime - dt
    if self._spawnSoftLockRetryTime > 0 then
        return
    end
    self._spawnSoftLockRetryTime = SPAWN_SOFT_LOCK_RETRY_INTERVAL

    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if not playerUUID or playerUUID <= 0 or not self._proxy:CheckNpc(playerUUID)
        or self._proxy:IsNpcDead(playerUUID) or not self._proxy:GetNpcActive(playerUUID)
        or not self._proxy:GetNpcActive(self._uuid) then
        return
    end
    local player = self._proxy.Level:GetActor(playerUUID)
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not player or not player.LoadCompleted or not npc or not npc.LoadCompleted then
        return -- 锁定变化通知会刷新镜头，先等待两边模型完成加载。
    end

    local lockType = self._proxy:GetCurLockTargetType()
    local previousUID, previousNpcUUID = self._proxy:GetLockTarget()
    if lockType == ELockTargetType.HardLock or lockType == ELockTargetType.ForceLock
        or (lockType == ELockTargetType.SoftLock and previousNpcUUID == self._uuid) then
        self._spawnSoftLockPending = false -- 出生请求到此结束，之后解除锁定或换人都不抢回目标。
        return
    end

    -- 先消费请求以防锁定通知重入；仅在本体锁点尚未注册时恢复待处理状态。
    self._spawnSoftLockPending = false
    if previousUID and previousUID > 0 then
        self._proxy:CancelSoftLockTarget(playerUUID) -- 先释放旧软锁，避免直接覆盖引擎持有的目标对象。
        lockType = self._proxy:GetCurLockTargetType()
        if lockType == ELockTargetType.HardLock or lockType == ELockTargetType.ForceLock then
            return -- 解除旧软锁的通知期间，其他玩法可能已经接管锁定。
        end
    end
    self._proxy:SetSoftLockToPart(playerUUID, self._uuid, SPAWN_SOFT_LOCK_PART_ID)
    local targetUID, targetNpcUUID = self._proxy:GetLockTarget()
    if not targetUID or targetUID <= 0 or targetNpcUUID ~= self._uuid then
        if previousUID and previousUID > 0 then
            self._proxy:SetSoftLock(playerUUID, previousUID) -- 锁点未注册时恢复原软锁，等待后续有效帧。
        end
        self._spawnSoftLockPending = true
        return
    end

    -- ToPart 不发送 LockTargetChanged；释放临时软锁，再用真实锁点 UID 正式建立并通知镜头/UI。
    self._proxy:CancelSoftLockTarget(playerUUID)
    self._proxy:SetSoftLock(playerUUID, targetUID)
    -- 已对就绪锁点请求一次；后续其他系统取消软锁时，不再反复施加。
end

---玩家角色加载完成时请求补发；下一有效帧重新读取编队列表，保证角色已经加入玩家队伍。
---@param npcUUID number 完成加载的角色 UUID，原样转交基类。
---@param npcPlaceId number NPC 场景放置 ID，原样转交基类。
---@param npcKind number NPC 类型，原样转交基类。
---@param isPlayer boolean 是否是玩家角色，后台编队角色也属于玩家角色。
function XChar8025:OnNpcLoadCompleteEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcLoadCompleteEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    -- 只处理玩家角色；其他怪物或场景 NPC 的加载不需要重新扫描玩家队伍。
    if isPlayer then
        self._cameraMagicPending = true
    end
end

-- endregion

-- region 四、格挡数据清理与动作切换公共方法

---只清运行数据；Awake 阶段也会调用，因此这里不能操作 Proxy。
function XChar8025:ResetBlockData()
    self._blockAction = nil -- 当前防御阶段的动作 ID：Start、Loop 或 Hit；nil 表示本轮防御已结束。
    self._blockHitCount = 0 -- 本轮已成功释放的格挡受击次数。
    self._blockHitTime = 0 -- 本轮累计的格挡受击动作持续时间，单位秒。
    self._blockLoopTime = 0 -- 当前这一段连续 Loop 时间，单位秒；受击动作成功释放后清零。
    self._blockNextHitTime = 0 -- 允许下次受击动作触发的脚本时间，用于实现 0.2 秒间隔。
    self._blockDamage = 0 -- 本轮累计实际扣血；治疗不会从此数值中扣回。
    self._blockPendingHit = false -- 是否收到有效命中，等待下一次 OnUpdate 播放格挡受击。
    self._blockPendingLoop = false -- 是否收到衔接通知，等待下一次 OnUpdate 回到 Loop。
    self._blockActionFinished = false -- 当前防御动作是否已经自然结束，等待后续衔接。
    self._blockActionToEnd = nil -- 清除待执行的收尾请求，防止退出格挡后误结束其他动作。
end

---所有离开防御的分支共用：先清状态再删 Buff，避免删除回调重入后保留旧计数。
function XChar8025:ClearBlock()
    -- ResetBlockData 清脚本侧数据；RemoveBuff 清引擎侧防御标识，两者需要同步移除。
    self:ResetBlockData()
    -- 在反击、结束、破防、破韧、死亡或外部打断时，同步撤掉全部护盾表现。
    self:ClearBlockShieldEffects()
    self._proxy:RemoveBuff(self._uuid, BLOCK_BUFF_KIND)
end

---只清理护盾表现 Buff，不删除 1000528；可安全地在格挡状态的删除回调中调用。
function XChar8025:ClearBlockShieldEffects()
    self._proxy:RemoveBuff(self._uuid, BLOCK_SHIELD_EFFECT_ID)
    self._proxy:RemoveBuff(self._uuid, BLOCK_SHIELD_ENTER_EFFECT_ID)
    self._proxy:RemoveBuff(self._uuid, BLOCK_SHIELD_HIT_EFFECT_ID)
end

---实时获取本端玩家当前操作的角色，供格挡动作和反馈统一选择目标。
---@return number|nil 有效的主控角色 UUID；玩家不存在或已死亡时返回 nil。
function XChar8025:GetBlockPlayerTarget()
    -- 不缓存 UUID，确保玩家换人后，下一次格挡动作和反馈使用新的主控角色。
    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if not playerUUID or playerUUID == 0 or not self._proxy:CheckNpc(playerUUID)
        or self._proxy:IsNpcDead(playerUUID) then
        return nil
    end
    return playerUUID
end

---统一向当前主控角色释放格挡动作；内部衔接在 Update 中执行，避免在事件回调栈里切技。
---脚本主动释放起手时也使用 self:CastBlockAction(BLOCK_ACTION.Start)，让起手带上玩家目标。
---@param actionId number 要播放的格挡相关动作 ID。
---@return boolean 是否实际释放成功
function XChar8025:CastBlockAction(actionId)
    local playerUUID = self:GetBlockPlayerTarget()
    if not playerUUID then
        -- 没有有效主控时取消本轮格挡，并结束仍在播放的防御动作，防止 Loop 留在原地。
        local blockAction = self._blockAction
        self:ClearBlock()
        if blockAction and self._proxy:CheckNpcCurrentAction(self._uuid, blockAction) then
            self._proxy:AbortAction(self._uuid, true)
        end
        return false
    end
    -- 内部切技会触发旧动作的退出事件，先开启标记，让该回调跳过外部打断清理。
    self._blockChangingAction = true
    -- 怪物仍是施法者，显式指定当前主控为技能目标；起止时间均传 0，沿用动作配置。
    self._proxy:AbortAction(self._uuid, true)
    local success = self._proxy:CastSkillActionToNpcNotCheck(self._uuid, actionId, playerUUID, 0, 0)
    self._blockChangingAction = false -- 切技调用返回后，恢复对外部打断的正常处理。
    if not success then
        -- 配置缺失或引擎拒绝释放时退出防御，不虚增格挡次数，也不留下永久格挡 Buff。
        self:ClearBlock()
        return false
    end
    return true
end

---反击、超时结束和破防都会结束本轮防御；收尾动作期间不再累计受击或扣血。
---@param actionId number 本轮结束后要播放的动作：Counter、Finish 或 Break。
---@return boolean 对应收尾动作是否成功释放。
function XChar8025:FinishBlock(actionId)
    -- 保留正在退出的防御动作 ID，供无有效目标、无法释放收尾技能时结束旧动作。
    local blockAction = self._blockAction
    -- 先撤销格挡状态，再播放对应收尾技能，避免收尾技能仍被当作防御阶段。
    self:ClearBlock()
    local success = self:CastBlockAction(actionId)
    if not success and blockAction and self._proxy:CheckNpcCurrentAction(self._uuid, blockAction) then
        self._proxy:AbortAction(self._uuid, true)
    end
    -- 仅在反击成功释放时给当前主控角色施加反馈，释放失败或普通格挡结束不触发。
    if success and actionId == BLOCK_ACTION.Counter then
        self:ApplyBlockFeedbackToCurrentPlayer()
    end
    return success
end

---给本端玩家当前正在操作的角色施加震屏与顿帧，供反击和破防效果共用。
---每次触发时实时获取主控 UUID，避免玩家换人后仍把效果加给旧角色。
function XChar8025:ApplyBlockFeedbackToCurrentPlayer()
    -- 与格挡动作共用目标选择规则，震屏、顿帧和反馈子弹都指向当前主控。
    local playerUUID = self:GetBlockPlayerTarget()
    if not playerUUID then
        return
    end

    -- 施法者仍为怪物自身，效果目标为当前主控角色；复用现有反馈配置。
    self._proxy:ApplyMagic(self._uuid, playerUUID, 8025010, 0, 0, 0) -- 震屏：Buff 触发 ShakeAllCamera。
    self._proxy:ApplyMagic(self._uuid, playerUUID, 8025023, 0, 0, 0) -- 顿帧：Buff 触发 PauseFrame。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8025024, 0, 0, 0) -- 顿帧：Buff 触发 PauseFrame。
    -- 弹开角色的子弹，和弹刀特效子弹

    self._proxy:LaunchMissile(self._uuid, self._uuid, 8025008, 8025122, 0)
    



end

-- endregion

-- region 五、技能目标记录与帧事件：目标预警、开启防御、衔接 Loop、结束收尾动作

---原始技能帧事件入口：SMPlayFinish 来自其他技能 NPC，必须在 Base 的自身过滤之前接收。
---发送方技能帧的 SendRange 必须为 All（全局）；Self 只发给发送方自己，沧龙无法收到。
function XChar8025:OnNpcSkillActionKeyframeSendEvent(launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    if eventName == "SMPlayFinish" then
        if launcherUUID and launcherUUID ~= 0 and launcherUUID ~= self._uuid then
            -- 不用沧龙当前动作匹配发送方动作；Self转发不再次入队，同帧外部通知合并。
            self._smPlayFinishLauncherUUID = self._smPlayFinishLauncherUUID or launcherUUID
        end
        return
    end
    -- 其他事件继续走原有自身过滤及模块分发，保留 fangyujing 和格挡帧事件的行为。
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcherUUID, eventName, skillActionId, keyFrameId, skillId)
end

---在有效帧中把其他技能 NPC 的完成通知转发到自身，状态切换和动作打断由状态树负责。
function XChar8025:UpdateSendSMPlayFinishEvent()
    local sourceNpcUUID = self._smPlayFinishLauncherUUID
    if not sourceNpcUUID then return end
    self._smPlayFinishLauncherUUID = nil -- 同一有效帧前的多条通知只转发一次。
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then return end
    local exists, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not exists or not npc then return end

    -- OnUpdate位于状态树Tick之外，Self事件同步切换；成功施放后的回调读取这次来源。
    self._smPlayFinishFeedbackSourceUUID = sourceNpcUUID
    local _, skillId, _, skillActionId, skillActionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    npc.Fight.WorldEventManager:OnActionKeyframeSendEvent(npc, skillActionId,
        skillActionCastId, skillId, 0, "SMPlayFinish", 1)
    -- 未命中跳转、树暂停或释放失败时也清掉来源，避免后续无关动作触发旧反馈。
    self._smPlayFinishFeedbackSourceUUID = nil
end

-- ==================== SMPlayFinish 战斗反馈编辑区：在下面这个函数里填写效果 ====================
---仅在自身SMPlayFinish触发状态树成功释放8025007后执行；此处不负责切状态或放技能。
---@param sourceNpcUUID number 发送事件的技能 NPC UUID；它可能已销毁，使用前需 CheckNpc。
function XChar8025:OnSMPlayFinishFeedback(sourceNpcUUID)
    -- 卡俄斯 SMPlay 受击技能成功释放后，由沧龙向自身发射倒地爆炸特效。
    self._proxy:LaunchMissile(self._uuid, self._uuid, 8025008, 8025071, 1)
end

---技能释放前记录本次动作的 NPC 目标；此通知早于技能的 0 秒帧事件。
---帧事件本身不携带目标，使用释放通知中的 targetId，避免把仇恨目标或当前主控当作技能目标。
---@param skillActionId number 即将释放的技能动作 ID。
---@param launcherId number 技能释放者 UUID；这里只处理当前怪物。
---@param targetId number 本次技能指定的 NPC 目标 UUID；坐标或场景物件目标时为 0。
---@param targetSceneObjId number 场景物件目标 ID，原样传给 Base，不用于发射 NPC 子弹。
---@param isAbort boolean 引擎事件参数，原样传给 Base。
function XChar8025:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return -- 忽略其他单位的技能，保留当前怪物自己的目标记录。
    end
    if skillActionId == LARGE_PARRY_HIT_ACTION_ID or skillActionId == SM_PLAY_FINISH_ACTION_ID then
        -- 大弹刀或 SMPlay 受击动作播放前恢复重力，让空中的沧龙正常下落。
        self._proxy:SetNpcGravity(self._uuid, -50, -15)
    end
    if skillActionId == SM_PLAY_FINISH_ACTION_ID then
        -- 状态树已经接管动作；只清理旧行为持有的数据，防止后续格挡或移动更新抢回技能。
        self:ClearOrbitSwim()
        self:ClearRetreat()
        self:ClearBlock()
    end
    self._skillTargetActionId = skillActionId -- 动作与目标成对保存，每次释放都会覆盖上一轮记录。
    self._skillTargetUUID = targetId -- 即使目标为 0 也覆盖旧值，避免无 NPC 目标时沿用旧目标。
end

---技能实际释放后确认目标；读取引擎提交的 targetId，更新同一动作的目标记录。
---@param skillActionId number 已释放的技能动作 ID。
---@param launcherId number 技能释放者 UUID。
---@param targetId number 引擎实际提交的 NPC 目标 UUID。
---@param targetSceneObjId number 场景物件目标 ID，原样传给 Base。
---@param isAbort boolean 引擎事件参数，原样传给 Base。
function XChar8025:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId) then
        return -- 忽略其他单位或已经退出的动作，避免迟到通知覆盖当前技能目标。
    end
    self._skillTargetActionId = skillActionId -- 确认目标属于当前正在执行的技能动作。
    self._skillTargetUUID = targetId -- 保存实际 NPC 目标；没有 NPC 目标时不发射预警子弹。
    if skillActionId == SM_PLAY_FINISH_ACTION_ID then
        local sourceNpcUUID = self._smPlayFinishFeedbackSourceUUID
        self._smPlayFinishFeedbackSourceUUID = nil -- 先消费，防止表现中的同步回调重复触发。
        if sourceNpcUUID then self:OnSMPlayFinishFeedback(sourceNpcUUID) end
    end
end

---收到 fangyujing 时，让当前技能的 NPC 目标自己向自己发射预警子弹。
---@param skillActionId number 发出 fangyujing 的当前技能动作 ID。
function XChar8025:LaunchFangyujingToSkillTarget(skillActionId)
    if self._skillTargetActionId ~= skillActionId then
        return -- 没有本次动作的目标记录时跳过，不能使用上一动作的目标。
    end
    local targetUUID = self._skillTargetUUID -- 使用技能释放通知记录的目标，不重新选择玩家或仇恨目标。
    if not targetUUID or targetUUID == 0 or not self._proxy:CheckNpc(targetUUID)
        or self._proxy:IsNpcDead(targetUUID) then
        return -- 目标为空、不是有效 NPC 或已经死亡时，不调用发射接口。
    end
    -- 前两个参数都传技能目标 UUID：目标既是子弹发射者，也是子弹指向的对象。
    self._proxy:LaunchMissile(targetUUID, targetUUID, FANGYUJING_LAUNCH_ID, FANGYUJING_MISSILE_ID, FANGYUJING_MISSILE_LEVEL)
end

---接收自身技能帧事件；Base 已按释放者 UUID 过滤，下面再核对当前动作和事件名。
---技能帧配置（事件名区分大小写）：
---8025036 防御生效帧发送 BlockStart；8025036 / 8025038 衔接 Loop 的帧发送 BlockLoop；
---8025039 / 8025040 / 8025041 收尾帧发送 BlockEnd（当前动作表后摇为 999 秒）。
---需要目标预警的技能帧发送 fangyujing，让本次技能目标自己向自己发射 8025062。
---@param launcherUUID number 技能释放者 UUID，经过 Base 过滤后为当前怪物。
---@param eventName string 技能编辑器配置的事件名称。
---@param skillActionId number 发出事件的动作配置 ID，用它匹配 BLOCK_ACTION。
---@param keyFrameId number 发出事件的关键帧 ID，本逻辑不按关键帧编号分支。
---@param skillId number 引擎提供的技能 ID，本逻辑使用 skillActionId 区分动作。
function XChar8025:OnSelfSkillActionKeyframeEvent(launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    Base.OnSelfSkillActionKeyframeEvent(self, launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    if not self._proxy:CheckNpcCurrentAction(self._uuid, skillActionId) then
        return -- 忽略被打断动作迟到的帧事件。
    end

    -- 目标预警分支：任意当前技能都可发送 fangyujing，不要求怪物已经进入格挡状态。
    if eventName == "fangyujing" then
        self:LaunchFangyujingToSkillTarget(skillActionId) -- 按本次技能目标发射，发射者和目标均为该 NPC。
        return -- 预警事件处理完成，不进入下方格挡状态分支。
    end

    -- 分支 1：只有格挡起手动作发来的 BlockStart 才能建立新一轮防御。
    if eventName == "BlockStart" and skillActionId == BLOCK_ACTION.Start then
        -- 已在防御、已死亡、普通破韧或 OD Break 期间，都不能重新开启格挡。
        if self._blockAction or self._proxy:IsNpcDead(self._uuid) or self:IsNormalBroken()
            or self:GetOverDriveState() == Base.OverDriveState.ODBreakStart
            or self:GetOverDriveState() == Base.OverDriveState.ODBreakLoop then
            return -- 重复帧事件不能刷新这一轮的时间、次数和伤害。
        end
        -- 新一轮从零开始；添加 1000528 后，基类才会转发格挡状态下的受击事件。
        self:ResetBlockData()
        self._blockAction = BLOCK_ACTION.Start
        self._blockActionToEnd = nil
        self._proxy:ApplyMagic(self._uuid, self._uuid, BLOCK_BUFF_KIND, 0, 0, 0)
        -- 格挡标识成功添加后，再给怪物自身附加两条护盾表现，随本轮防御统一清理。
        if self._blockAction and self._proxy:CheckBuffByKind(self._uuid, BLOCK_BUFF_KIND) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, BLOCK_SHIELD_EFFECT_ID, 0, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, BLOCK_SHIELD_ENTER_EFFECT_ID, 0, 0, 0)
        end
    elseif eventName == "BlockLoop" and self._blockAction == skillActionId
        and (skillActionId == BLOCK_ACTION.Start or skillActionId == BLOCK_ACTION.Hit) then
        -- 分支 2：起手或受击动作到达衔接帧，只记录请求，下一有效帧再切到 Loop。
        self._blockPendingLoop = true
    elseif eventName == "BlockEnd" and (skillActionId == BLOCK_ACTION.Finish
        or skillActionId == BLOCK_ACTION.Counter or skillActionId == BLOCK_ACTION.Break) then
        -- 分支 3：收尾动作到达结束帧，暂存动作 ID；处理时再确认，避免误停后续技能。
        self._blockActionToEnd = skillActionId
    end
end

-- endregion

-- region 六、每帧格挡判断：状态检查、计时和优先级裁决

---有效帧更新口：所有格挡动作切换都集中到这里执行，避免在引擎事件处理中重入切技。
---@param dt number 当前有效帧间隔，单位秒；Base 在 dt 为 0 时不会调用本函数。
function XChar8025:OnUpdate(dt)
    Base.OnUpdate(self, dt)
    self:UpdateSendSMPlayFinishEvent() -- 先转发跨NPC通知，状态树负责打断和释放8025007。
    if self._orbitSwim and not self:CanStartOrbitSwim() then
        self:ClearOrbitSwim() -- 即使状态树尚未 Tick/Exit，死亡、破韧、禁止移动也立即停止环绕。
    end
    if self._partSearchBlockPending then
        self._partSearchBlockPending = false -- 先消费标记，后续有效帧不重复施加。
        for magicId = 8025037, 8025044 do
            -- 这组 AddBuff Magic 的 ID 与 Buff Kind 相同，接管控制时保留已有屏蔽。
            if not self._proxy:CheckBuffByKind(self._uuid, magicId) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
            end
        end
    end
    -- 玩家角色晚于沧龙创建时补发出生镜头；放在格挡判断前，未进入格挡也能正常处理。
    if self._cameraMagicPending then
        self._cameraMagicPending = false -- 先消费本次请求，多条加载通知合并成一次扫描。
        self:ApplyCameraMagicToAllPlayers()
    end
    self:UpdateSpawnSoftLock(dt) -- 部位屏蔽和出生镜头完成后处理，放在格挡的提前返回之前。
    -- 第 1 步：处理 BlockEnd 请求。此时防御可能已经结束，所以要放在防御状态检查之前。
    if self._blockActionToEnd then
        local actionId = self._blockActionToEnd
        self._blockActionToEnd = nil
        if self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
            -- 只结束仍在播放的指定收尾动作，不打断已经切换的新技能。
            self._proxy:AbortAction(self._uuid, true)
        end
    end
    -- 第 2 步：没有正在进行的防御阶段，就不再运行本帧的格挡判断。
    if not self._blockAction then
        return
    end
    -- 第 3 步：死亡、普通破韧、OD Break 或防御 Buff 消失时，兜底清理整轮格挡。
    if self._proxy:IsNpcDead(self._uuid) or self:IsNormalBroken()
        or self:GetOverDriveState() == Base.OverDriveState.ODBreakStart
        or self:GetOverDriveState() == Base.OverDriveState.ODBreakLoop
        or not self._proxy:CheckBuffByKind(self._uuid, BLOCK_BUFF_KIND) then
        self:ClearBlock()
        return
    end
    -- 第 4 步：确认当前动作仍由格挡逻辑控制，外部技能接管时不再强制衔接。
    local actionTakenOver = false
    if self._blockActionFinished then
        -- 自然结束到下一帧之间，行为树可能已释放新技能；此时不能强行回到 Loop。
        actionTakenOver = self._proxy:TryGetCurrentAction(self._uuid)
    else
        -- 防御动作尚未自然结束时，当前动作 ID 应当与记录一致。
        actionTakenOver = not self._proxy:CheckNpcCurrentAction(self._uuid, self._blockAction)
    end
    if actionTakenOver then
        self:ClearBlock() -- 外部行为树、受击或其他技能接管时，不再拉回格挡。
        return
    end

    -- 第 5 步：只为仍在播放的防御动作计时，Start 阶段不累计受击或 Loop 时间。
    if not self._blockActionFinished then
        if self._blockAction == BLOCK_ACTION.Hit then
            -- 累计真正处于格挡受击动作的时间；回到 Loop 暂停累计，但不清零。
            self._blockHitTime = self._blockHitTime + dt
        elseif self._blockAction == BLOCK_ACTION.Loop then
            -- 这里只统计连续 Loop 时间，每次成功播放格挡受击都会重新计时。
            self._blockLoopTime = self._blockLoopTime + dt
        end
    end

    -- 第 6 步：在同一更新点统一裁决：破防 > 反击 > Loop 超时 > 受击 > 回到 Loop。
    -- 扣血、受击回调都只记数据，确保同一次攻击不会先反击再破防。
    local maxLife = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life)
    -- 优先级 1：实际累计扣血严格超过 2% 时破防；等于 2% 时继续防御。
    if maxLife > 0 and self._blockDamage > maxLife * BLOCK_DAMAGE_RATE_LIMIT then
        if self:FinishBlock(BLOCK_ACTION.Break) then
            -- Update 没有攻击者参数，破防反馈同样通过接口获取当前主控角色。
            self:ApplyBlockFeedbackToCurrentPlayer()

        end
        return
    end
    -- 优先级 2：次数或累计受击时间满足任一门槛即反击，并通过 FinishBlock 清空本轮数据。
    if self._blockHitCount >= BLOCK_HIT_COUNT_LIMIT or self._blockHitTime >= BLOCK_HIT_TIME_LIMIT then
        self:FinishBlock(BLOCK_ACTION.Counter)
        return
    end
    -- 优先级 3：只有处于 Loop 时才判断连续 15 秒超时，Hit 和 Start 不走此分支。
    if self._blockAction == BLOCK_ACTION.Loop and self._blockLoopTime > BLOCK_LOOP_TIME_LIMIT then
        self:FinishBlock(BLOCK_ACTION.Finish)
        return
    end

    -- 优先级 4：本帧存在有效命中时，受击表现优先于回到 Loop。
    if self._blockPendingHit then
        self._blockPendingHit = false
        if self:CastBlockAction(BLOCK_ACTION.Hit) then
            -- 只有动作实际释放成功才增加次数、重置连续 Loop 计时并启动下一次受击间隔。
            self._blockAction = BLOCK_ACTION.Hit
            self._blockActionFinished = false
            self._blockPendingLoop = false -- 丢弃旧受击动作的回 Loop 请求，等待本次动作的新衔接帧。
            self._blockLoopTime = 0
            self._blockHitCount = self._blockHitCount + 1
            self._blockNextHitTime = self.scriptRunTime + BLOCK_HIT_INTERVAL
            -- 第 10 次受击实际释放后，下一有效帧再反击，避免同帧覆盖该受击动作。
        end
    elseif self._blockPendingLoop then
        -- 优先级 5：没有更高优先级事件时回到 Loop，保留累计受击次数、受击时间与扣血。
        self._blockPendingLoop = false
        if self:CastBlockAction(BLOCK_ACTION.Loop) then
            self._blockAction = BLOCK_ACTION.Loop
            self._blockActionFinished = false
        end
    end
end

-- endregion

-- region 七、受击通知、实际扣血和动作退出回调

---防御期间每次受击都重播护盾反馈；Loop / Hit 的受击动作仍受 0.2 秒间隔限制。
---@param launcherUUID number 攻击者 UUID。
---@param targetUUID number 受击目标 UUID，Base 已确保是当前怪物。
---@param hitType number 引擎给出的受击类型，本逻辑对各类型采用相同间隔规则。
function XChar8025:OnMonsterBlockStateHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnMonsterBlockStateHitBegin(self, launcherUUID, targetUUID, hitType)
    -- 基类使用事件开始时的格挡快照；若前面的回调已退出防御，不再补回护盾特效。
    if not self._blockAction or not self._proxy:CheckBuffByKind(self._uuid, BLOCK_BUFF_KIND) then
        return
    end
    -- 8025029 配置了同 Kind 互斥，先删除旧反馈再添加，保证连续命中也能重新播放。
    -- 视觉反馈覆盖防御已生效的 Start / Loop / Hit；只影响特效，不增加受击动作计数。
    self._proxy:RemoveBuff(self._uuid, BLOCK_SHIELD_HIT_EFFECT_ID)
    self._proxy:ApplyMagic(self._uuid, self._uuid, BLOCK_SHIELD_HIT_EFFECT_ID, 0, 0, 0)
    -- Start 虽可累计扣血，但尚未进入 Loop，因此不在起手阶段播放格挡受击。
    if self._blockAction ~= BLOCK_ACTION.Loop and self._blockAction ~= BLOCK_ACTION.Hit then
        return
    end
    if self.scriptRunTime < self._blockNextHitTime then
        return -- 间隔内的攻击不补播、不累计次数；实际扣血仍正常参与破防。
    end
    -- 使用布尔请求合并同帧多段命中；这里只登记，不立即切技或增加次数。
    self._blockPendingHit = true
end

---生命变化接口提供扣除护盾、减伤等结算后的实际变化；治疗不抵消已经累计的扣血。
---@param npcUUID number 生命值变化的怪物 UUID。
---@param attribId number 发生变化的属性枚举，只处理 ENpcAttrib.Life。
---@param delta number 实际生命变化量：负数为扣血，正数为回血。
function XChar8025:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    -- 仅在防御期间累计自身扣血；正数回血、其他属性以及其他单位的变化都忽略。
    if npcUUID == self._uuid and attribId == ENpcAttrib.Life and delta < 0 and self._blockAction then
        self._blockDamage = self._blockDamage - delta
    end
end

---如果后续把技能时长改为正常值，自然播完 Start / Hit / Loop 也能继续 Loop。
---外部打断则结束防御；内部强制切技引发的退出事件由 _blockChangingAction 排除。
---@param skillActionId number 已退出的动作 ID。
---@param launcherId number 动作释放者 UUID，全局退出事件需要在本函数中筛选自身。
---@param targetId number 动作目标 UUID，本逻辑不使用，原样传给 Base。
---@param targetSceneObjId number 动作目标场景物件 ID，本逻辑不使用，原样传给 Base。
---@param isAbort boolean true 表示中途打断，false 表示自然结束。
function XChar8025:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    -- 所有自身动作退出都清理对应目标；放在内部切技标记检查之前，防止切技时留下旧目标。
    if launcherId == self._uuid and self._skillTargetActionId == skillActionId then
        self._skillTargetActionId = nil -- 该动作已退出，不再接受它的目标预警。
        self._skillTargetUUID = nil -- 同步删除目标 UUID，下一次释放重新记录。
    end
    -- 其他单位、脚本主动衔接旧动作、无关动作的退出，都不能清理当前格挡。
    if launcherId ~= self._uuid or self._blockChangingAction or self._blockAction ~= skillActionId then
        return
    end
    if isAbort then
        -- 外部打断：删除格挡，阻止后续计时或帧事件再次将动作拉回 Loop。
        self:ClearBlock()
    else
        -- 自然结束：停止该动作计时，并在下一有效帧尝试衔接 Loop。
        self._blockActionFinished = true
        self._blockPendingLoop = true
    end
end

---防御标识被外部清除时，同步结束这一轮的全部计时和计数。
---@param casterNpcUUID number 被删除 Buff 的施加者 UUID。
---@param npcUUID number Buff 所属怪物 UUID，Base 已过滤为当前怪物。
---@param buffTableId number 被删除 Buff 的配置 ID。
---@param buffKinds table 引擎传入的 Buff Kind 列表。
---@param buffUUID number 被删除 Buff 的运行实例 UUID。
function XChar8025:OnExitMonsterBlockState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnExitMonsterBlockState(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    -- 格挡标识已被删除，不再删除 1000528，避免递归触发同一回调；仍需清理附属护盾 Buff。
    self:ResetBlockData()
    self:ClearBlockShieldEffects()
end

-- endregion

-- region 八、普通破韧与 OD Break 共用表现、OD Break 专用入口

---进入任一种破韧状态时给沧龙添加瘫痪并移除霸体，效果 ID 与原普通破韧保持一致。
function XChar8025:ApplyBreakControlEffects()
    -- 持续瘫痪：沿用 1000524，由对应恢复回调负责移除。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000524, 0, 0, 0)
    -- 移除出生霸体：让破韧期间能够正常播放受击动作。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000436, 0, 0, 0)
end

---某一种破韧状态结束后尝试恢复；若另一种状态仍进行中，就继续保持瘫痪与无霸体。
function XChar8025:RestoreBreakControlEffects()
    -- 使用本类的效果持有标记：OD 退出回调发生时，Base 的 OD 状态还未重置为 None。
    if self._normalBreakEffectsActive or self._odBreakEffectsActive then
        return
    end
    -- 两种状态都结束：移除瘫痪，不恢复之前的格挡状态或计数。
    self._proxy:RemoveBuff(self._uuid, 1000524)
    -- 只给仍存在且存活的沧龙补回出生霸体，避免死亡或销毁过程中重新添加效果。
    if self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000418, 0, 0, 0)
    end
end

---普通破韧与 OD Break 共用的瞬时表现：角色震屏、双方顿帧和沧龙位置的三颗特效子弹。
---@param canglongNpcUUID number 沧龙 UUID，同时作为施法者和自身特效目标。
---@param feedbackNpcUUID number|nil 反馈角色 UUID；普通破韧传实际攻击者，OD Break 传当前主控。
function XChar8025:ApplyBreakHitFeedback(canglongNpcUUID, feedbackNpcUUID)
    -- 角色存在且存活时才加震屏和顿帧，没有有效玩家时仍会播放沧龙自己的反馈。
    if feedbackNpcUUID and feedbackNpcUUID ~= 0 and self._proxy:CheckNpc(feedbackNpcUUID)
        and not self._proxy:IsNpcDead(feedbackNpcUUID) then
        self._proxy:ApplyMagic(canglongNpcUUID, feedbackNpcUUID, 8025010, 0, 0, 0) -- 角色震屏。
        self._proxy:ApplyMagic(canglongNpcUUID, feedbackNpcUUID, 8025011, 0, 0, 0) -- 角色顿帧。
    end
    self._proxy:ApplyMagic(canglongNpcUUID, canglongNpcUUID, 8025011, 0, 0, 0) -- 沧龙顿帧。
    -- 三颗原普通破韧特效子弹；发射器、子弹 ID 和等级保持原配置。
    --self._proxy:LaunchMissile(canglongNpcUUID, canglongNpcUUID, 8025005, 8025260, 1)
    --self._proxy:LaunchMissile(canglongNpcUUID, canglongNpcUUID, 8025005, 8025261, 1)
    --self._proxy:LaunchMissile(canglongNpcUUID, canglongNpcUUID, 8025005, 8025262, 1)
    self._proxy:LaunchMissile(canglongNpcUUID, canglongNpcUUID, 8025005, 8025269, 1)
end

---OD Break 开始时锁定普通破韧，再清除格挡与主动远离、施加瘫痪并播放反馈。
---@param targetUUID number 进入 OD Break 的目标 UUID，Base 已过滤为当前怪物。
function XChar8025:OnODBreakBefore(targetUUID)
    -- OD Break 开始时恢复重力，避免沿用旋转切割留下的零重力。
    self._proxy:SetNpcGravity(self._uuid, -50, -15)
    self._odBreakEffectsActive = true -- 先声明效果持有权，避免同步回调在进入过程中提前恢复霸体。
    -- 在清理动作与施加反馈之前锁定削韧；重复进入通知不重复添加本轮锁破韧效果。
    if not self._odBreakGaugeLocked then
        self._odBreakGaugeLocked = true
        self:LockNormalBreakGauge() -- 基类施加 1000469，阻止 OD Break 期间继续削减普通韧性。
    end
    self:ClearOrbitSwim()
    self:ClearRetreat() -- OD Break 优先接管，结束主动远离持有的动作并清空目的点。
    self:ClearBlock()
    self:SnapBreakHeightToGround() -- 在破韧状态和反馈生效前，将沧龙直接放到当前位置的地面。
    Base.OnODBreakBefore(self, targetUUID)
    self:ApplyBreakControlEffects() -- 继承普通破韧的瘫痪与霸体移除效果。
    -- 只在 Break 开始时触发反馈；目标角色实时获取，不沿用格挡或弹刀时记录的目标。
    self:OnODBreakFeedback(targetUUID, self:GetBlockPlayerTarget())
end

---正式进入 OD Break Loop 后再清理一次，确保进入过程中的事件不会残留格挡状态。
---@param targetUUID number 完成 OD Break 进入流程的目标 UUID。
function XChar8025:OnODBreakAfter(targetUUID)
    self:ClearOrbitSwim()
    self:ClearRetreat() -- 进入 Break Loop 后兜底清理，防止旧阶段继续前游动。
    self:ClearBlock()
    Base.OnODBreakAfter(self, targetUUID)
    -- After 只负责进入 Loop 后的兜底清理，不再次播放开始反馈，避免一次 Break 出现两次效果。
end

---OD Break 结束时释放本轮控制效果；普通破韧还未恢复时继续保留瘫痪。
---@param targetUUID number 已结束 OD Break 的沧龙 UUID，Base 已过滤为当前怪物。
function XChar8025:OnODExitBreakAfter(targetUUID)
    Base.OnODExitBreakAfter(self, targetUUID) -- 保留基类 OD 退出回调链。
    self._odBreakEffectsActive = false -- 只释放 OD 的持有权，不修改普通破韧状态。
    self:RestoreBreakControlEffects() -- 最后一种破韧状态结束后，移除 1000524 并补回 1000418。
    -- OD Break 已结束，解除本轮锁破韧；不等待普通破韧恢复，恢复后续攻击的正常削韧。
    if self._odBreakGaugeLocked then
        self._odBreakGaugeLocked = false -- 先释放记录，避免解除效果的同步事件重复清理。
        self:UnlockNormalBreakGauge() -- 基类施加 1000470，移除锁破韧 Buff 1000469。
    end
end

-- ==================== OD Break 反馈编辑区：把效果代码集中写在下面 ====================
---沧龙开始进入 OD Break 时执行；普通破韧、格挡破防和弹刀不会调用本函数。
---引擎的 OD Break 通知只提供被 Break 的目标，没有攻击者参数；playerUUID 是本端当前主控，并非实际攻击者。
---@param canglongNpcUUID number 进入 OD Break 的沧龙 UUID，可用作施法者、自身效果目标或子弹目标。
---@param playerUUID number|nil 本端玩家当前操作且存活的角色 UUID；没有有效角色时为 nil。
function XChar8025:OnODBreakFeedback(canglongNpcUUID, playerUUID)
    -- OD Break 开始时移除 Turbo 常驻效果，并将状态树 Bool 黑板清为 false（0）。
    self._proxy:RemoveBuff(canglongNpcUUID, 8025030)
    local level = self._proxy.Level
    local npc = level and level:GetActor(canglongNpcUUID)
    local component = npc and npc.StateTreeComponent
    local context = component and component.Executor and component.Executor.Context
    if context then
        if not setTurboexistBlackboardBool then
            local generic = xlua.get_generic_method(CS.StatusSyncFight.XStateTreeBlackboard, "TrySet")
            setTurboexistBlackboardBool = generic(CS.System.Boolean)
        end
        setTurboexistBlackboardBool(context.Blackboard, "Turboexist", false) -- 写入时自动标脏同步。
    end
    -- 继承普通破韧的全部瞬时表现；使用参数 playerUUID，避免引用 OD 事件未提供的攻击者变量。
    self:ApplyBreakHitFeedback(canglongNpcUUID, playerUUID)
    -- TODO：OD Break 独有的额外反馈可以继续写在这里；瘫痪和霸体恢复由进入、退出回调管理。
end

-- endregion

-- region 脚本销毁清理

---脚本销毁扩展口：删除格挡数据与 Buff，注销本类主动添加的事件监听。
function XChar8025:OnTerminate()
    -- Base.Terminate 会先卸载模块；这里直接删除锁破韧 Buff，确保中途退出也能解除锁定。
    if self._odBreakGaugeLocked then
        self._odBreakGaugeLocked = false
        self._proxy:RemoveBuff(self._uuid, 1000469)
    end
    self:ClearOrbitSwim()
    self:ClearRetreat() -- 脚本销毁后，不再保留主动远离的动作和计时。
    -- 格挡模块由 Base 负责卸载，这里补充清理怪物专属状态。
    self:ClearBlock()
    -- 脚本销毁时撤掉自身持有的持续瘫痪；此时不补回霸体，避免退出过程中重新施加效果。
    if self._normalBreakEffectsActive or self._odBreakEffectsActive then
        self._normalBreakEffectsActive = false
        self._odBreakEffectsActive = false
        self._proxy:RemoveBuff(self._uuid, 1000524)
    end
    self._blockActionToEnd = nil
    self._skillTargetActionId = nil -- 脚本销毁时清掉动作记录，避免恢复控制后沿用旧动作。
    self._skillTargetUUID = nil -- 同步清掉技能目标，下一次初始化后重新记录。
    self._smPlayFinishLauncherUUID = nil -- 脚本退出后丢弃尚未转发的跨NPC通知。
    self._smPlayFinishFeedbackSourceUUID = nil
    self._partSearchBlockPending = false -- 脚本退出后停止处理待执行的部位索敌屏蔽。
    self._spawnSoftLockPending = false -- 脚本退出后不再补发出生锁定。
    self._spawnSoftLockRetryTime = 0
    self._cameraMagicPending = false -- 脚本退出后停止处理尚未执行的玩家镜头补发。
    self._cameraMagicTargets = nil -- 释放本次初始化的去重记录；镜头效果本身的持续与移除沿用 Buff 配置。
    -- 与 OnInit 中的订阅成对注销，避免留下已销毁脚本的回调。
    self._proxy:UnregisterEvent(EWorldEvent.NpcLoadComplete) -- 与玩家加载完成的补发订阅配对注销。
    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.Life)
    self._proxy:UnregisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid) -- 与主动远离任务订阅配对注销。
    Base.OnTerminate(self)
end

-- endregion

-- region 九、普通破韧的格挡清理、表现与恢复

---普通破韧开始前：先让出格挡控制，再执行原有的破韧标记、霸体移除及命中特效。
---@param launcherUUID number 造成此次破韧的攻击者 UUID，用于向攻击者施加反馈效果。
---@param targetUUID number 被破韧的目标 UUID，Base 已过滤为当前怪物。
---@param magicId number 造成此次破韧的 Magic ID，继续传给 Base。
function XChar8025:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 普通破韧开始时恢复重力，避免空中破韧后持续悬停。
    self._proxy:SetNpcGravity(self._uuid, -50, -15)
    self._normalBreakEffectsActive = true -- 从 Before 起持有控制效果，等待普通破韧恢复结束时释放。
    self:ClearOrbitSwim()
    self:ClearRetreat() -- 普通破韧优先接管，先停本轮远离动作，再执行基类破韧处理。
    -- 普通破韧优先接管：立即删除格挡 Buff，并清空本轮计时、计数及待执行请求。
    self:ClearBlock()
    self:SnapBreakHeightToGround() -- 普通破韧同样直接贴地，保留当前 XZ 和朝向。
    -- 必须调用 Base，保留基类施加的 1000521 破韧通知和 1000523 破韧状态标记。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)
    -- 保留普通破韧原表现，与 OD Break 共用相同的瘫痪、霸体移除和瞬时反馈实现。
    self:ApplyBreakControlEffects()
    self:ApplyBreakHitFeedback(targetUUID, launcherUUID)
    -- 调试日志：确认已进入普通破韧的处理入口。
    print("Char_8025 即将进入普通破韧")
end



---正式进入普通破韧后兜底清理，保留 Base 的破韧状态与效果处理。
---@param launcherUUID number 造成此次破韧的攻击者 UUID。
---@param targetUUID number 已进入普通破韧的目标 UUID。
---@param magicId number 造成此次破韧的 Magic ID。
function XChar8025:OnNormalBrokenAfter(launcherUUID, targetUUID, magicId)
    self:ClearOrbitSwim()
    self:ClearRetreat() -- 正式破韧后再次清理，确保中途打断不残留目的点。
    self:ClearBlock()
    Base.OnNormalBrokenAfter(self, launcherUUID, targetUUID, magicId)
end

---普通破韧恢复后释放控制效果；若 OD Break 仍进行中，则等待 OD Break 结束后统一恢复。
---@param targetUUID number 已从普通破韧恢复的目标 UUID。
function XChar8025:OnNormalBrokenRecoverAfter(targetUUID)
    -- 保留基类的恢复处理，包括移除通用破韧通知效果。
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._normalBreakEffectsActive = false -- 只释放普通破韧的持有权，不影响 OD Break。
    self:RestoreBreakControlEffects() -- 两种状态均已结束时，才删除持续瘫痪并恢复出生霸体。
    -- 调试日志只表示普通破韧已恢复；OD Break 重叠时，持续控制效果还会保留。
    print("Char_8025 普通破韧恢复结束")
end

-- endregion

-- region 十、命中buff弹刀：Base 负责判定与消费，本类配置动作条件和成功反馈

---Base 已通过窗口、角色与 Tag 检查；这里只填写 8025 的动作限制和反馈分类。
---拒绝时不消费窗口，不发送事件、不播放反馈；切换动作也不会重置 Base 的窗口成功资格。
---@param context XHaru20ParryContext
---@return boolean
function XChar8025:OnBeforeParry(context)
    if Base.OnBeforeParry(self, context) == false then
        return false
    end
    if context.SourceType ~= "BuffHit" then
        return true -- 子弹碰撞沿用 Base 判定，不附加 Buff 弹刀的动作限制。
    end

    local hasAction, _, _, actionId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    local parryType = hasAction and PARRY_TYPE_BY_ACTION[actionId]
    if not parryType then
        return false
    end
    -- 只传递本次反馈分类，避免消费 Buff 或发送状态树事件切技后把大小反馈串用。
    context.CustomData.BuffParryType = parryType
    return true
end

---确认成功并由 Base 消费窗口 Buff 后，统一发送成功事件、震屏、顿帧及特效。
---角色 OnParrySuccess(context) 由 Base 在本接口返回后通知；不再伪造原生 Counter 事件。
---@param context XHaru20ParryContext
function XChar8025:OnAfterParry(context)
    Base.OnAfterParry(self, context)
    if context.SourceType ~= "BuffHit" then
        return
    end
    local counterTags = context.CounterTags -- 实际角色子弹的完整 Tag，普通 Lua 数组。
    local parryType = context.CustomData.BuffParryType
    local eventName = PARRY_SUCCESS_EVENT_BY_TYPE[parryType]
    local exists, canglongNpc = self._proxy.Level:TryGetActor(context.TriggerNpcUUID)
    if not eventName or not exists or not canglongNpc or self._proxy:IsNpcDead(context.TriggerNpcUUID) then
        return
    end

    print("[Char_8025][命中buff弹刀] 成功", "Buff Kind:", context.BuffKind,
        "反馈类型:", parryType, "弹刀者 UUID:", context.CounterNpcUUID)
    self:SendParrySuccessEventToSelf(canglongNpc, eventName)
    if parryType == "Small" then
        self:OnSmallParryFeedback(context.CounterNpcUUID, context.TriggerNpcUUID,
            context.TriggerMissileUUID, context.CounterMissileUUID, counterTags)
    else
        self:OnLargeParryFeedback(context.CounterNpcUUID, context.TriggerNpcUUID,
            context.TriggerMissileUUID, context.CounterMissileUUID, counterTags)
    end
end

---通过引擎已有的技能事件 Self 通道发送单体事件，目标仅为当前沧龙。
---@param canglongNpc userdata 当前沧龙的引擎 NPC 对象，仅在本次调用中使用。
---@param eventName string 要发送的事件名：tandaochenggongxiao 或 tandaochenggongda。
function XChar8025:SendParrySuccessEventToSelf(canglongNpc, eventName)
    -- 读取当前动作信息，让状态树能够同时读取事件名和当前技能；无动作时这些编号均为 0。
    local _, skillId, _, skillActionId, skillActionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    -- KeyframeId 传 0：这是弹刀成功脚本主动发送的事件，没有对应的实际技能关键帧。
    -- 最后一个参数 1 对应 ESendEventTargetType.Self，只派发到沧龙自身的 ByTarget 通道。
    canglongNpc.Fight.WorldEventManager:OnActionKeyframeSendEvent(canglongNpc, skillActionId,
        skillActionCastId, skillId, 0, eventName, 1)
end

-- ==================== 小弹刀反馈编辑区（命中buff弹刀）：在下面这个函数里添加效果 ====================
---8025012 技能中的命中buff小弹刀成功时执行；事件发送完成后调用，与格挡反击反馈分别编辑。
---@param counterNpcUUID number 弹刀者 UUID；给弹刀者加顿帧、震屏或其他 Magic 时使用此参数。
---@param canglongNpcUUID number 沧龙 UUID；给沧龙加效果或释放技能时使用此参数。
---@param triggerMissileUUID number 命中buff弹刀固定为 0，没有参与碰撞的触发子弹。
---@param counterMissileUUID number 弹刀子弹的运行 UUID，回调时可能已被引擎销毁。
---@param counterTags number[] 实际角色攻击子弹的完整 Tag 列表，普通 Lua 数组。
function XChar8025:OnSmallParryFeedback(counterNpcUUID, canglongNpcUUID, triggerMissileUUID, counterMissileUUID, counterTags)
    -- 弹刀成功保护：小无敌和停止发射标记均按各自Buff配置的持续时间自动移除。
    self._proxy:ApplyMagic(canglongNpcUUID, counterNpcUUID, 8025055, 0, 0, 0) -- 给本次实际弹刀的角色添加小无敌。
    self._proxy:ApplyMagic(canglongNpcUUID, canglongNpcUUID, 8025056, 0, 0, 0) -- 给沧龙添加停止发射标记，供子弹发射帧条件检查。
    -- 按角色子弹 Tag 追加反馈时，可使用以下判断：
    -- if GameplayTag.MatchAnyTag(counterTags, { EGameplayTag.Missile_Parry_Counter_Heavy }) then
    --     在这里填写重弹刀额外反馈。
    -- end
    -- TODO：把小弹刀反馈代码写在这里；双方 UUID 已作为参数提供，无需查询当前玩家。
    -- 给弹刀者加 Magic 的写法：self._proxy:ApplyMagic(canglongNpcUUID, counterNpcUUID, MagicId, 1)
    -- 给沧龙自身加 Magic 的写法：self._proxy:ApplyMagic(canglongNpcUUID, canglongNpcUUID, MagicId, 1)
    -- 上述 MagicId 替换为你配置的效果 ID 后，再取消对应代码行的注释。
    -- 使用本次实际弹刀者 counterNpcUUID 作为反馈目标；此函数没有 playerUUID 变量。
    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8025010, 0, 0, 0) -- 震屏：Buff 触发 ShakeAllCamera。
    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8025048, 0, 0, 0) -- 顿帧：Buff 触发 PauseFrame。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8025049, 0, 0, 0) -- 顿帧：Buff 触发 PauseFrame。
    -- 弹开角色的子弹，和弹刀特效子弹

    self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8025007, 8025122, 0)
    self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8025005, 8025123, 0)
    




end

-- ==================== 大弹刀反馈编辑区（命中buff弹刀）：在下面这个函数里添加效果 ====================
---8025049 技能中的命中buff大弹刀成功时执行；事件发送完成后调用，大弹刀的效果在此独立配置。
---@param counterNpcUUID number 弹刀者 UUID；这是本次实际弹刀者，可以直接作为效果目标。
---@param canglongNpcUUID number 沧龙 UUID；可以直接作为沧龙技能、Magic 或子弹的发起者。
---@param triggerMissileUUID number 命中buff弹刀固定为 0，没有参与碰撞的触发子弹。
---@param counterMissileUUID number 弹刀子弹的运行 UUID，回调时可能已被引擎销毁。
---@param counterTags number[] 实际角色攻击子弹的完整 Tag 列表，普通 Lua 数组。
function XChar8025:OnLargeParryFeedback(counterNpcUUID, canglongNpcUUID, triggerMissileUUID, counterMissileUUID, counterTags)
    -- 弹刀成功保护：小无敌和停止发射标记均按各自Buff配置的持续时间自动移除。
    self._proxy:ApplyMagic(canglongNpcUUID, counterNpcUUID, 8025055, 0, 0, 0) -- 给本次实际弹刀的角色添加小无敌。
    self._proxy:ApplyMagic(canglongNpcUUID, canglongNpcUUID, 8025056, 0, 0, 0) -- 给沧龙添加停止发射标记，供子弹发射帧条件检查。
    -- 按角色子弹 Tag 追加反馈时，可使用以下判断：
    -- if GameplayTag.MatchAnyTag(counterTags, { EGameplayTag.Missile_Parry_Counter_Heavy }) then
    --     在这里填写重弹刀额外反馈。
    -- end
    -- 8025013 受击动作由状态树“被动行为/大弹刀受击”播放；此处保留震屏、顿帧和特效。
    

    -- TODO：把大弹刀反馈代码写在这里；可以使用独立的顿帧、震屏、子弹或技能效果。
    -- 给弹刀者加 Magic 的写法：self._proxy:ApplyMagic(canglongNpcUUID, counterNpcUUID, MagicId, 1)
    -- 给沧龙自身加 Magic 的写法：self._proxy:ApplyMagic(canglongNpcUUID, canglongNpcUUID, MagicId, 1)
    -- 上述 MagicId 替换为你配置的效果 ID 后，再取消对应代码行的注释。
    -- 使用本次实际弹刀者 counterNpcUUID 作为反馈目标；此函数没有 playerUUID 变量。
    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8025010, 0, 0, 0) -- 震屏：Buff 触发 ShakeAllCamera。
    self._proxy:ApplyMagic(self._uuid, counterNpcUUID, 8025023, 0, 0, 0) -- 顿帧：Buff 触发 PauseFrame。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8025024, 0, 0, 0) -- 顿帧：Buff 触发 PauseFrame。
    -- 弹开角色的子弹，和弹刀特效子弹

    self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8025007, 8025123, 0)
    self._proxy:LaunchMissile(self._uuid, counterNpcUUID, 8025005, 8025263, 0)






end

---8025003 与任意强度的 Counter 子弹接触时，放行本次子弹碰撞弹刀判定。
---子弹碰撞弹刀：沿用原有子弹反制逻辑，与上文命中buff弹刀分别处理。
---@param triggerNpcUUID number 被反制一方的怪物 UUID。
---@param counterNpcUUID number 发起反制的单位 UUID。
---@param triggerTag userdata 被反制一方的标签集合，原样传给 Base。
---@param counterTag userdata 反制方的标签集合，用于检查允许的 Counter 强度。
---@param triggerMissileTemplateId number 被反制子弹的配置 ID，本逻辑只处理 8025003。
---@param triggerMissileUUID number 被反制子弹的运行实例 UUID，原样传给 Base。
---@param contextId number 本次反制判定上下文 ID，用于向引擎写入放行结果。
function XChar8025:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    -- 保留 MonsterBase 的事件链路与后续可扩展逻辑。
    Base.OnBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    -- 第一层筛选：只修改本怪物指定子弹 8025003 的反制结果。
    if triggerMissileTemplateId ~= 8025003 then
        return
    end

    print("[Char_8025][子弹碰撞弹刀] 开始判定", "子弹 ID:", triggerMissileTemplateId, "弹刀者 UUID:", counterNpcUUID)

    -- 第二层筛选：反制方必须带有允许的 Counter 标签（轻、中、重或 CommanderRed）中的至少一种。
    if not GameplayTag.CSMatchAnyTag(counterTag, PARRY_COUNTER_TAGS) then
        return
    end

    -- 条件通过且上下文存在时，向引擎写入 true，允许本次弹刀判定。
    if contextId then
        self._proxy:SetTriggerCounterContextValue(contextId, true)
    end
    -- 调试日志：确认子弹配置和反制标签均已通过筛选。
    print("[Char_8025][子弹碰撞弹刀] Counter 标签通过", "子弹 ID:", triggerMissileTemplateId)
end










-- endregion

-- region 十一、主动远离：状态树负责三步跳转，Lua 负责坐标、技能和完成条件

---输出本轮行为的关键节点，便于测试时判断是状态树没进入，还是技能没有转向或位移。
function XChar8025:LogRetreat(message)
    if RETREAT_CONFIG.DebugLog then
        print(string.format("[Char_8025 主动远离][%s] %s", tostring(self._uuid), message))
    end
end

---计算两个坐标之间的水平距离；角色与怪物的高度差不参与远离判断。
local function RetreatHorizontalDistance(first, second)
    local dx, dz = first.x - second.x, first.z - second.z
    return math.sqrt(dx * dx + dz * dz)
end

---取得面向目标点需要旋转的有符号水平角：正数右转，负数左转，正后方固定选右转。
function XChar8025:GetRetreatTurnAngle(position)
    local origin = self._proxy:GetNpcPosition(self._uuid)
    local dx, dz = position.x - origin.x, position.z - origin.z
    local distance = math.sqrt(dx * dx + dz * dz)
    if distance < 0.001 then
        return 0 -- 目标点与自身重合时没有可转向的方向。
    end
    local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y)
    local fx, fz = math.sin(yaw), math.cos(yaw)
    local dot = math.max(-1, math.min(1, (fx * dx + fz * dz) / distance))
    local angle = math.deg(math.acos(dot))
    if angle >= 179.999 then
        return 180 -- 消除浮点误差对左右选择的影响，正后方始终走右转。
    end
    return fz * dx - fx * dz < 0 and -angle or angle
end

---检查当前动作是否仍是本阶段释放的那一次；同 ID 的外部重放也不能被误认为自己的动作。
function XChar8025:IsRetreatActionActive()
    local data = self._retreat
    if not data or not data.ActionId then
        return false
    end
    local active, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    return active and actionId == data.ActionId and castId == data.CastId
end

---只停止本阶段拥有的技能；先清所有权，再 Abort，避免动作退出回调重入后再次停止。
function XChar8025:StopRetreatAction()
    local data = self._retreat
    if not data or not data.ActionId then
        return
    end
    local shouldStop = self._proxy:CheckNpc(self._uuid) and self:IsRetreatActionActive()
    data.ActionId, data.CastId = nil, nil
    if shouldStop then
        self._proxy:AbortAction(self._uuid, true)
    end
end

---退出、破韧、OD Break、死亡和脚本销毁共用的清理；不会结束已经接管的其他技能。
function XChar8025:ClearRetreat()
    self:StopRetreatAction()
    self._retreat = nil
end

---任务失败时先清行为，再向状态树回报 Failed，统一走失败跳转离开当前分支。
function XChar8025:FailRetreat(contextId, reason)
    self:LogRetreat("失败：" .. reason)
    self:ClearRetreat()
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Failed)
end

---每个阶段都检查怪物和主控是否有效；破韧、OD Break 或死亡不允许继续释放移动动作。
function XChar8025:CanContinueRetreat(contextId)
    local od = self:GetOverDriveState()
    if not self._retreat or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self:IsNormalBroken() or od == Base.OverDriveState.ODBreakStart
        or od == Base.OverDriveState.ODBreakLoop then
        self:FailRetreat(contextId, "运行数据已清理，或怪物已死亡/进入破韧、OD Break")
        return false
    end
    if not self:GetBlockPlayerTarget() then
        self:FailRetreat(contextId, "当前主控角色不存在或已死亡")
        return false
    end
    return true
end

---向固定坐标释放技能，并保存实际动作的 CastId，供每帧检查和退出清理使用。
function XChar8025:CastRetreatAction(contextId, actionId, position, endTime)
    self:StopRetreatAction() -- 先强制打断本阶段旧动作，再释放下一动作，不依赖自动切技。
    if not self._proxy:DoSetSkillTurnPosition(self._uuid, position) then
        self:FailRetreat(contextId, "设置技能转向坐标失败")
        return false
    end
    if not self._proxy:CastSkillActionToPositionNotCheck(self._uuid, actionId, position, 0, endTime) then
        self:FailRetreat(contextId, "技能释放失败，Action ID=" .. tostring(actionId))
        return false
    end
    -- 设置转向坐标不等于转向；实际旋转由技能配置的 DynamicTurn 帧事件驱动。
    local active, _, _, currentActionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not self._retreat or not active or currentActionId ~= actionId then
        self:FailRetreat(contextId, "技能释放后没有找到对应的当前动作")
        return false
    end
    self._retreat.ActionId, self._retreat.CastId = actionId, castId
    return true
end

---检查一条直线路径；地面接口同时按沧龙碰撞体裁剪路径，禁止把近在脚下的点当成有效远离。
function XChar8025:ProbeRetreatDestination(origin, dx, dz, travelDistance)
    local destination = { x = origin.x + dx * travelDistance, y = origin.y, z = origin.z + dz * travelDistance }
    local wall, hitPosition = self._proxy:CheckNpcRayCastStaticCollider(self._uuid,
        { x = 0, y = 1, z = 0 }, { x = 0, y = self:GetRetreatTurnAngle(destination), z = 0 },
        travelDistance + RETREAT_CONFIG.WallPadding)
    if wall then
        travelDistance = math.min(travelDistance,
            math.max(0, RetreatHorizontalDistance(origin, hitPosition) - RETREAT_CONFIG.WallPadding))
        destination.x, destination.z = origin.x + dx * travelDistance, origin.z + dz * travelDistance
    end
    if travelDistance <= RETREAT_CONFIG.ArriveDistance * 2 then return end
    local fixed, groundPosition = self._proxy:FixGroundPosByNpc(origin, destination, self._uuid,
        RETREAT_CONFIG.GroundRayDistance, true)
    if not fixed then return end
    local distance = RetreatHorizontalDistance(origin, groundPosition)
    if distance <= RETREAT_CONFIG.ArriveDistance * 2 then return end
    return { x = groundPosition.x, y = groundPosition.y, z = groundPosition.z }, distance
end

---只检测关卡空气墙；目的点周围可容纳的空球越大，表示离空气墙越远。
function XChar8025:GetRetreatWallClearance(position)
    local center = { x = position.x, y = position.y + 1, z = position.z }
    local low, high = 0, RETREAT_CONFIG.WallClearance
    if not self._proxy:CheckSphereObstacle(self._uuid, center, high) then return high end
    for _ = 1, 4 do
        local radius = (low + high) * 0.5
        if self._proxy:CheckSphereObstacle(self._uuid, center, radius) then
            high = radius
        else
            low = radius
        end
    end
    return low
end

---优先保证完整行程，再比较空气墙间距；同样开阔时优先选择背离玩家的方向。
function XChar8025:FindRetreatDestination(origin, awayX, awayZ)
    local best
    for i = 0, RETREAT_CONFIG.DirectionSamples - 1 do
        local angle = i * math.pi * 2 / RETREAT_CONFIG.DirectionSamples
        local dx = awayX * math.cos(angle) + awayZ * math.sin(angle)
        local dz = awayZ * math.cos(angle) - awayX * math.sin(angle)
        local position, distance = self:ProbeRetreatDestination(origin, dx, dz, RETREAT_CONFIG.Distance)
        if position then
            local actualX, actualZ = (position.x - origin.x) / distance, (position.z - origin.z) / distance
            local candidate = { Position = position, Distance = distance,
                FullDistance = distance >= RETREAT_CONFIG.Distance - 0.05,
                Clearance = self:GetRetreatWallClearance(position),
                Away = actualX * awayX + actualZ * awayZ,
                DirectionX = actualX, DirectionZ = actualZ }
            local better = not best
            if best then
                if candidate.FullDistance ~= best.FullDistance then
                    better = candidate.FullDistance
                elseif not candidate.FullDistance and math.abs(distance - best.Distance) > 0.05 then
                    better = distance > best.Distance
                elseif math.abs(candidate.Clearance - best.Clearance) > 0.01 then
                    better = candidate.Clearance > best.Clearance
                else
                    better = candidate.Away > best.Away + 0.00001
                end
            end
            if better then best = candidate end
        end
    end
    return best
end

---第一步进入：只在本轮开始时获取角色位置、计算远离点，再决定是否需要播放转向动作。
function XChar8025:EnterRetreatTurn(contextId)
    self:ClearRetreat() -- 重进节点时使用新的坐标与计时，不沿用上次结果。
    self:ClearOrbitSwim() -- 远离接管时结束环绕；共用技能也按 CastId 区分所有权。
    local blockAction = self._blockAction
    self:ClearBlock() -- 主动远离开始时让出格挡状态，移除对应护盾和计数。
    if blockAction and self._proxy:CheckNpcCurrentAction(self._uuid, blockAction) then
        self._proxy:AbortAction(self._uuid, true) -- 开始远离前先结束格挡 Loop。
    end
    self._retreat = {}
    if not self:CanContinueRetreat(contextId) then return end

    local data = self._retreat
    local playerUUID = self:GetBlockPlayerTarget()
    local origin = self._proxy:GetNpcPosition(self._uuid)
    local playerPosition = self._proxy:GetNpcPosition(playerUUID)
    local dx, dz = origin.x - playerPosition.x, origin.z - playerPosition.z
    local distance = math.sqrt(dx * dx + dz * dz)
    data.PlayerUUID = playerUUID -- 玩家只影响首选方向；无论当前相距多远，都计划前游 10 米。

    -- 双方坐标重合时，使用怪物当前朝向的反方向，避免归一化除零或得到世界原点。
    if distance < 0.001 then
        local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y)
        dx, dz = -math.sin(yaw), -math.cos(yaw)
    else
        dx, dz = dx / distance, dz / distance
    end
    local route = self:FindRetreatDestination(origin, dx, dz)
    if not route then
        self:FailRetreat(contextId, "周围没有足够空间或可容纳怪物的地面，无法开始远离")
        return
    end
    data.Destination, data.TravelDistance = route.Position, math.min(RETREAT_CONFIG.Distance, route.Distance)
    data.MoveDirectionX, data.MoveDirectionZ = route.DirectionX, route.DirectionZ
    self:LogRetreat(string.format("进入：目标=%s，前游行程=%.2f 米，空气墙间距至少=%.2f 米，目的点=(%.2f, %.2f, %.2f)%s",
        tostring(playerUUID), data.TravelDistance, route.Clearance,
        data.Destination.x, data.Destination.y, data.Destination.z,
        route.FullDistance and "" or "；各方向均不足10米，采用最长安全路径"))
    self:BeginRetreatTurn(contextId, data.Destination, "远离转身")
end

---新徘徊远离完成后由状态树直接进入环绕，使用当前位置与角色的间隔作为本轮半径。
function XChar8025:EnterWanderOrbitTurn(contextId)
    self:EnterOrbitTurn(contextId, true)
end

---新徘徊父节点覆盖完整流程，任何阶段退出都停止本轮拥有的动作并清理数据。
function XChar8025:ExitWander(contextId)
    self:ClearOrbitSwim()
    self:ClearRetreat()
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
end

---第一步和第三步共用：按有符号夹角选择左右转动作，夹角足够小时直接完成任务。
function XChar8025:BeginRetreatTurn(contextId, position, stage)
    local data = self._retreat
    data.Stage, data.TurnPosition = stage, position
    data.StartTime = self._proxy:GetNpcTime(self._uuid) -- 使用怪物时间，顿帧或暂停时不额外累计。
    self:CastRetreatTurn(contextId)
end

---一次左右转最多约 82.8 度；保持世界目标点不变，必要时继续释放左右转。
function XChar8025:CastRetreatTurn(contextId)
    local data = self._retreat
    local angle = self:GetRetreatTurnAngle(data.TurnPosition)
    if math.abs(angle) <= RETREAT_CONFIG.TurnAngle then
        self:LogRetreat(data.Stage .. "：已经对准，跳过转向")
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
        return
    end
    local actionId = angle < 0 and RETREAT_CONFIG.LeftAction or RETREAT_CONFIG.RightAction
    if self:CastRetreatAction(contextId, actionId, data.TurnPosition, RETREAT_CONFIG.TurnDuration) then
        data.ActionStartTime = self._proxy:GetNpcTime(self._uuid)
        self:LogRetreat(string.format("%s：动作=%d，需要旋转 %.1f 度", data.Stage, actionId, angle))
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
    end
end

---转向每帧检查：同时满足动作表现时间和朝向要求才完成；外部技能接管立即失败。
function XChar8025:TickRetreatTurn(contextId)
    if not self:CanContinueRetreat(contextId) then return end
    local data = self._retreat
    local now = self._proxy:GetNpcTime(self._uuid)
    local elapsed = now - data.ActionStartTime
    local aligned = math.abs(self:GetRetreatTurnAngle(data.TurnPosition)) <= RETREAT_CONFIG.TurnAngle
    local active, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if active and (actionId ~= data.ActionId or castId ~= data.CastId) then
        self:FailRetreat(contextId, "转向期间动作被其他技能接管")
    elseif aligned and elapsed >= RETREAT_CONFIG.TurnDuration then
        self:StopRetreatAction()
        self:LogRetreat(data.Stage .. "：完成")
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
    elseif not active or now - data.StartTime >= RETREAT_CONFIG.TurnTimeout then
        self:FailRetreat(contextId, "转向结束但没有对准，请检查左右转技能的 DynamicTurn 配置")
    elseif elapsed >= RETREAT_CONFIG.TurnDuration then
        self:LogRetreat(data.Stage .. "：单次转幅不足，继续转向同一目的点")
        self:CastRetreatTurn(contextId)
    else
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
    end
end

---第二步进入：沿选定方向从当前位置起算前游行程，不重新追踪玩家位置。
function XChar8025:EnterRetreatMove(contextId)
    if not self:CanContinueRetreat(contextId) then return end
    -- 每次重进前走先打断上一阶段的本次动作，已经到点而跳过移动时也要完成清理。
    self:StopRetreatAction()
    local data = self._retreat
    local origin = self._proxy:GetNpcPosition(self._uuid)
    if data.TravelDistance then
        -- 转身可能自带根位移；前游行程从第二步的当前位置重新起算，不让转身消耗这 10 米。
        local destination, travelDistance = self:ProbeRetreatDestination(origin,
            data.MoveDirectionX, data.MoveDirectionZ, data.TravelDistance)
        if not destination then
            self:FailRetreat(contextId, "转身后前方路径被阻挡，无法开始前游动")
            return
        end
        data.Destination = destination
        if travelDistance < data.TravelDistance - 0.05 then
            self:LogRetreat(string.format("第二步：路径重新检查后缩短为 %.2f 米", travelDistance))
        end
    end
    local distance = RetreatHorizontalDistance(origin, data.Destination)
    if distance <= RETREAT_CONFIG.ArriveDistance then
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
        return
    end
    data.Stage, data.StartTime = "前游动", self._proxy:GetNpcTime(self._uuid)
    data.ProgressTime, data.ProgressDistance = data.StartTime, distance
    data.MoveDirectionX = (data.Destination.x - origin.x) / distance
    data.MoveDirectionZ = (data.Destination.z - origin.z) / distance
    -- endTime=0 沿用当前表格；8025022 的释放段为 999 秒，完成或退出必须 AbortAction(true)。
    if self:CastRetreatAction(contextId, RETREAT_CONFIG.ForwardAction, data.Destination, 0) then
        self:LogRetreat("第二步：开始前游动")
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
    end
end

---第二步每帧检查：到点或小幅越过目的点时结束技能，同时检测轨迹偏离、受阻和超时。
function XChar8025:TickRetreatMove(contextId)
    if not self:CanContinueRetreat(contextId) then return end
    local data = self._retreat
    if not self:IsRetreatActionActive() then
        self:FailRetreat(contextId, "前游动动作提前结束或被其他技能接管")
        return
    end
    local position = self._proxy:GetNpcPosition(self._uuid)
    local dx, dz = data.Destination.x - position.x, data.Destination.z - position.z
    local distance = math.sqrt(dx * dx + dz * dz)
    local remaining = dx * data.MoveDirectionX + dz * data.MoveDirectionZ
    local sideways = math.abs(dx * data.MoveDirectionZ - dz * data.MoveDirectionX)
    local now = self._proxy:GetNpcTime(self._uuid)
    if distance <= RETREAT_CONFIG.ArriveDistance
        or (remaining <= 0 and sideways <= RETREAT_CONFIG.ArriveDistance * 2) then
        self:StopRetreatAction() -- 必须在第三步开始之前结束前游动，避免转向时仍持续位移。
        self:LogRetreat("第二步：已抵达目的点，停止前游动")
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
    elseif remaining <= 0 then
        self:FailRetreat(contextId, "前游动轨迹偏离目的点，请检查移动技能朝向和位移")
    elseif now - data.StartTime >= RETREAT_CONFIG.MoveTimeout then
        self:FailRetreat(contextId, "前游动超过 8 秒仍未到达")
    else
        -- 累计实际接近目的点的距离；单帧的小位移也会累积，避免把慢速移动误判为受阻。
        if distance <= data.ProgressDistance - RETREAT_CONFIG.ProgressDistance then
            data.ProgressTime, data.ProgressDistance = now, distance
        end
        if now - data.ProgressTime >= RETREAT_CONFIG.StuckTimeout then
            self:FailRetreat(contextId, "前游动受阻或没有位移，请检查 8025022 的动画/移动帧事件")
        else
            self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
        end
    end
end

---第三步进入：重新获取当前主控和最新位置，决定是否需要通过转向动作瞄准。
function XChar8025:EnterRetreatAim(contextId)
    if not self:CanContinueRetreat(contextId) then return end
    -- 先打断前走再判断朝向；即使已面向角色而跳过转身，也不能留下 999 秒前走。
    self:StopRetreatAction()
    local playerUUID = self:GetBlockPlayerTarget()
    local position = self._proxy:GetNpcPosition(playerUUID)
    local origin = self._proxy:GetNpcPosition(self._uuid)
    self._retreat.PlayerUUID = playerUUID -- 玩家换人后，本次瞄准改用新主控角色。
    -- 在第三步进入时固定这次瞄准坐标，避免玩家不断移动导致转向阶段无限延长。
    self:BeginRetreatTurn(contextId, { x = position.x, y = origin.y, z = position.z }, "重新瞄准角色")
end

---第三步使用同一套转向完成判定，参数和左右转技能与第一步保持一致。
function XChar8025:TickRetreatAim(contextId)
    self:TickRetreatTurn(contextId)
end

---子节点退出时结束当前阶段动作，目的点和本轮数据继续交给下一个阶段。
function XChar8025:ExitRetreatStage(contextId)
    self:StopRetreatAction()
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
end

---整个主动远离分支退出时清理；成功、失败、破韧、OD Break 和死亡均能重复安全调用。
function XChar8025:ExitRetreat(contextId)
    self:ClearRetreat()
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
end

---状态树 Lua 任务入口；只处理当前沧龙实例的任务，使用本次 ContextId 同步回报结果。
function XChar8025:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then return end
    local orbitHandler = ORBIT_TASK_HANDLERS[eventName]
    if orbitHandler then
        self[orbitHandler](self, contextId)
        return
    end
    local handler = RETREAT_TASK_HANDLERS[eventName]
    if handler then
        self[handler](self, contextId)
    else
        Base.StateTreeTask(self, npcUUID, contextId, eventName) -- 其他任务继续交给原框架处理。
    end
end

-- endregion

-- region 十二、环绕游泳：转向、前游、收尾和退出清理

---只由当前怪物控制端移动；普通破韧、OD Break、禁止移动和死亡立即让出控制。
function XChar8025:CanStartOrbitSwim()
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
        or self._normalBreakEffectsActive or self._odBreakEffectsActive or self:IsNormalBroken()
        or self._proxy:CheckNpcFlag(self._uuid, ENpcFlag.ForbidMove) then return false end
    local od = self:GetOverDriveState()
    if od == Base.OverDriveState.ODBreakStart or od == Base.OverDriveState.ODBreakLoop then return false end
    local exists, npc = self._proxy.Level:TryGetActor(self._uuid)
    return exists and npc and npc.IsLocalControl
end

---开始环绕前清理共用移动行为和格挡；不能留下 999 秒的格挡 Loop 动作。
function XChar8025:PrepareOrbitSwim()
    self:ClearRetreat()
    local blockAction = self._blockAction
    self:ClearBlock()
    if blockAction and self._proxy:CheckNpcCurrentAction(self._uuid, blockAction) then
        self._proxy:AbortAction(self._uuid, true)
    end
end

local function OrbitClamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function OrbitHorizontalDistance(first, second)
    local dx, dz = first.x - second.x, first.z - second.z
    return math.sqrt(dx * dx + dz * dz)
end

function XChar8025:LogOrbitSwim(message)
    if ORBIT_CONFIG.DebugLog then
        print(string.format("[Char_8025 环绕转圈][%s] %s", tostring(self._uuid), message))
    end
end

function XChar8025:SetOrbitTaskStatus(contextId, status)
    self._proxy:SetStateTreeTaskContext(contextId, status)
end

function XChar8025:GetOwnedOrbitAction()
    local data = self._orbitSwim
    if not data or not data.ActionId then return end
    local active, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not active or actionId ~= data.ActionId or castId ~= data.CastId then return end
    local exists, npc = self._proxy.Level:TryGetActor(self._uuid)
    local component = exists and npc and npc.SkillActionComponent
    local action = component and component.CurrentSkillAction
    if action and action.Id == actionId and action.CastId == castId then return action end
end

function XChar8025:StopOrbitAction()
    local data = self._orbitSwim
    if not data then return end
    local action = self:GetOwnedOrbitAction()
    -- 只恢复仍属于本阶段的那次动作；退出后的动作由引擎重置，不能改写已被复用的对象。
    if action then action.UseAnimationMove = data.OriginalAnimationMove end
    data.ActionId, data.CastId, data.OriginalAnimationMove = nil, nil, nil
    if action then self._proxy:AbortAction(self._uuid, true) end
end

function XChar8025:ClearOrbitSwim()
    self:StopOrbitAction()
    self._orbitSwim = nil
end

function XChar8025:FailOrbitSwim(contextId, reason)
    self:LogOrbitSwim("失败：" .. reason)
    self:ClearOrbitSwim()
    self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Failed)
end

function XChar8025:ValidateOrbitSwim(contextId)
    if not self._orbitSwim or not self:CanStartOrbitSwim() then
        self:FailOrbitSwim(contextId, "运行数据已清理，或怪物死亡、禁止移动、进入普通破韧/OD Break")
        return false
    end
    local targetUUID = self:GetBlockPlayerTarget()
    if not targetUUID then
        self:FailOrbitSwim(contextId, "当前主控角色不存在或已死亡")
        return false
    end
    -- 换人后跟随新的主控；圆心每帧使用最新 XZ，不用目标的高度拉动怪物。
    self._orbitSwim.PlayerUUID = targetUUID
    return true
end

function XChar8025:CastOrbitAction(contextId, actionId, targetPosition)
    self:StopOrbitAction()
    local data = self._orbitSwim
    local position = targetPosition or self._proxy:GetNpcPosition(data.PlayerUUID)
    if not self._proxy:CastSkillActionToPositionNotCheck(self._uuid, actionId, position, 0, 0) then
        self:FailOrbitSwim(contextId, "技能释放失败，Action ID=" .. tostring(actionId))
        return false
    end
    local active, _, _, currentActionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if self._orbitSwim ~= data or not active or currentActionId ~= actionId then
        self:FailOrbitSwim(contextId, "技能释放后没有找到本轮动作")
        return false
    end
    data.ActionId, data.CastId = actionId, castId
    local action = self:GetOwnedOrbitAction()
    if not action then
        self:FailOrbitSwim(contextId, "当前动作实例不可用")
        return false
    end
    -- 本行为接管当前实例的位移与转向，防止以后重新导出根运动时与 Lua 位移叠加。
    -- 不修改 Action 表，也不影响主动远离下一次释放相同技能时的 UseAnimeMove 配置。
    data.OriginalAnimationMove = action.UseAnimationMove
    action.UseAnimationMove = false
    return true
end

function XChar8025:GetOrbitDirection(position, center)
    local dx, dz = position.x - center.x, position.z - center.z
    local distance = math.sqrt(dx * dx + dz * dz)
    if distance < 0.001 then
        -- 坐标重合时取当前朝向的反方向为径向，避免零向量和除零。
        local data = self._orbitSwim
        if data.FallbackX == nil then
            local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y)
            data.FallbackX, data.FallbackZ = -math.sin(yaw), -math.cos(yaw)
        end
        dx, dz = data.FallbackX, data.FallbackZ -- 固定退化方向，不能跟着转向每帧变化。
    else
        dx, dz = dx / distance, dz / distance
    end
    local radius = self._orbitSwim.Radius or ORBIT_CONFIG.Radius
    local correction = OrbitClamp((radius - distance) * ORBIT_CONFIG.RadialGain,
        -ORBIT_CONFIG.MaxRadialCorrection, ORBIT_CONFIG.MaxRadialCorrection)
    local direction = self._orbitSwim.Direction
    -- 圆周切线叠加径向修正：过近向外游，过远向内游，不需要后游或侧游动画。
    local x, z = direction * dz + correction * dx, -direction * dx + correction * dz
    local length = math.sqrt(x * x + z * z)
    return x / length, z / length
end

function XChar8025:FaceOrbitDirection(position, dx, dz, dt)
    local point = {x = position.x + dx, y = position.y, z = position.z + dz}
    local angle = self:GetRetreatTurnAngle(point)
    local step = OrbitClamp(angle, -ORBIT_CONFIG.TurnSpeed * dt, ORBIT_CONFIG.TurnSpeed * dt)
    local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y + step)
    if math.abs(step) > 0.0001 then
        -- 前游输入中间朝向而非直接看向圆心，玩家移动时也不会瞬间转向。
        self._proxy:SetNpcFaceToPosition(self._uuid,
            {x = position.x + math.sin(yaw), y = position.y, z = position.z + math.cos(yaw)})
    end
    return yaw, angle - step
end

function XChar8025:EnterOrbitTurn(contextId, afterRetreat)
    self:ClearOrbitSwim()
    if not self:CanStartOrbitSwim() then
        self:FailOrbitSwim(contextId, "当前怪物不能开始环绕")
        return
    end
    self:PrepareOrbitSwim() -- 远离与环绕互斥；新行为接管前结束旧行为持有的动作。
    local now = self._proxy:GetNpcTime(self._uuid)
    local direction = ORBIT_CONFIG.Direction == 0 and self._orbitNextDirection or ORBIT_CONFIG.Direction
    self._orbitNextDirection = -direction -- 默认每轮交替左右，不在一轮中反复改变游动方向。
    self._orbitSwim = {Direction = direction, Stage = "Turn", StageTime = now, LastTime = now}
    if not self:ValidateOrbitSwim(contextId) then return end
    local data = self._orbitSwim
    local position = self._proxy:GetNpcPosition(self._uuid)
    local center = self._proxy:GetNpcPosition(data.PlayerUUID)
    -- 新徘徊保持远离结束时的间隔；独立环绕仍使用原配置半径，不向玩家身边重新收缩。
    data.Radius = afterRetreat and math.max(RETREAT_CONFIG.ArriveDistance * 2,
        OrbitHorizontalDistance(position, center)) or ORBIT_CONFIG.Radius
    local dx, dz = self:GetOrbitDirection(position, center)
    -- 固定本阶段世界目标点，朝切线前方转身；目标角色不是这次转身的技能目标。
    data.TurnPosition = {x = position.x + dx * ORBIT_CONFIG.TurnPointDistance, y = position.y,
        z = position.z + dz * ORBIT_CONFIG.TurnPointDistance}
    self:LogOrbitSwim(string.format("进入：目标=%s，半径=%.1f 米，方向=%s，转向点=(%.2f, %.2f, %.2f)",
        tostring(data.PlayerUUID), data.Radius, direction == 1 and "顺时针" or "逆时针",
        data.TurnPosition.x, data.TurnPosition.y, data.TurnPosition.z))
    if math.abs(self:GetRetreatTurnAngle(data.TurnPosition)) <= ORBIT_CONFIG.ArriveAngle then
        self:CompleteOrbitStartTurn(contextId)
    else
        self:BeginOrbitPointTurn(contextId, data.TurnPosition)
    end
end

function XChar8025:CompleteOrbitStartTurn(contextId)
    self:StopOrbitAction()
    self._orbitSwim.TurnReady = true
    self:LogOrbitSwim("起手：已对准环绕目标点，进入前游")
    self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

function XChar8025:TickOrbitTurn(contextId)
    if not self:ValidateOrbitSwim(contextId) then return end
    local data = self._orbitSwim
    if data.TurnReady then self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Succeeded); return end
    local action = self:GetOwnedOrbitAction()
    if not action then
        self:FailOrbitSwim(contextId, "转向动作提前结束或被其他技能接管")
        return
    end
    if not self._proxy:DoSetSkillTurnPosition(self._uuid, data.TurnPosition) then
        self:FailOrbitSwim(contextId, "更新起手转向目标点失败")
        return
    end
    local now = self._proxy:GetNpcTime(self._uuid)
    local elapsed = action.ElapsedTime or (now - data.TurnActionTime)
    local aligned = math.abs(self:GetRetreatTurnAngle(data.TurnPosition)) <= ORBIT_CONFIG.ArriveAngle
    if elapsed >= data.TurnActionDuration and aligned then
        self:CompleteOrbitStartTurn(contextId)
    elseif now - data.StageTime >= ORBIT_CONFIG.TurnTimeout then
        self:FailOrbitSwim(contextId, "起手转向超时，检查左右转技能 DynamicTurn 配置或其他转向控制")
    elseif elapsed >= data.TurnActionDuration then
        self:BeginOrbitPointTurn(contextId, data.TurnPosition)
    else
        self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Running)
    end
end

function XChar8025:EnterOrbitMove(contextId)
    if not self:ValidateOrbitSwim(contextId) then return end
    self:StopOrbitAction() -- 重进前走也先打断上一阶段动作，再初始化本轮计时并重新释放。
    local data = self._orbitSwim
    local now = self._proxy:GetNpcTime(self._uuid)
    data.Stage, data.StageTime, data.LastTime = "Move", now, now
    data.Speed, data.ProgressTime, data.ProgressDistance = 0, now, 0
    if self:CastOrbitAction(contextId, ORBIT_CONFIG.ForwardAction) then
        self:LogOrbitSwim("开始前游：持续转向，圆心跟随角色")
        self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Running)
    end
end

function XChar8025:TickOrbitMove(contextId)
    if not self:ValidateOrbitSwim(contextId) then return end
    local data = self._orbitSwim
    if not self:GetOwnedOrbitAction() then
        self:FailOrbitSwim(contextId, "前游动作提前结束或被其他技能接管")
        return
    end
    local now = self._proxy:GetNpcTime(self._uuid)
    if now - data.StageTime >= ORBIT_CONFIG.Duration then
        self:StopOrbitAction() -- AbortAction(true) 先完成，再向状态树回报成功、进入下一动作。
        self:LogOrbitSwim("环绕时间到，停止前游")
        self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
        return
    end
    local dt = math.max(0, now - data.LastTime)
    data.LastTime = now -- 同一帧重复 Tick 或顿帧时不重复移动；长帧不补做大距离瞬移。
    if dt <= 0 then self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Running); return end
    dt = math.min(dt, ORBIT_CONFIG.MaxStepTime)
    local position = self._proxy:GetNpcPosition(self._uuid)
    local center = self._proxy:GetNpcPosition(data.PlayerUUID)
    local dx, dz = self:GetOrbitDirection(position, center)
    local yaw, remainingAngle = self:FaceOrbitDirection(position, dx, dz, dt)
    data.Speed = math.min(ORBIT_CONFIG.Speed, data.Speed + ORBIT_CONFIG.Acceleration * dt)
    local distance = data.Speed * dt * math.max(0, math.cos(math.rad(remainingAngle)))
    if distance > 0 then
        -- ControllerMove 保留场景/单位碰撞与技能停止位移配置，Y 交给原有重力和地面逻辑。
        -- 返回 false 也可能仅是 Below 地面接触，受阻按实际 XZ 位移判断。
        self._proxy:MoveNpc(self._uuid, {x = math.sin(yaw) * distance, y = 0, z = math.cos(yaw) * distance})
    end
    local moved = OrbitHorizontalDistance(position, self._proxy:GetNpcPosition(self._uuid))
    data.ProgressDistance = data.ProgressDistance + moved
    if data.ProgressDistance >= ORBIT_CONFIG.ProgressDistance then
        data.ProgressTime, data.ProgressDistance = now, 0
    end
    if now - data.ProgressTime >= ORBIT_CONFIG.StuckTimeout then
        self:FailOrbitSwim(contextId, "环绕持续受阻，退出本轮，不强行穿过碰撞")
    else
        self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Running)
    end
end

function XChar8025:EnterOrbitAim(contextId)
    if not self:ValidateOrbitSwim(contextId) then return end
    self:StopOrbitAction() -- 判断头前之前也必须结束前游；已经对准时不会再放任何收尾动作。
    local data = self._orbitSwim
    local now = self._proxy:GetNpcTime(self._uuid)
    data.Stage, data.StageTime, data.LastTime = "Aim", now, now
    data.AimReady = false
    if self:IsOrbitPlayerInFront() then
        self:CompleteOrbitAim(contextId)
    else
        self:BeginOrbitAimTurn(contextId)
    end
end

function XChar8025:IsOrbitPlayerInFront()
    -- 原状态树取“45°至315°内”为非头前，再反选；边界45°与315°归头前。
    return not self._proxy:CheckNpcInAngleRangeHorizontal(self._uuid, self._orbitSwim.PlayerUUID,
        ORBIT_CONFIG.OutsideFrontFrom, ORBIT_CONFIG.OutsideFrontTo)
end

function XChar8025:CompleteOrbitAim(contextId)
    self:StopOrbitAction()
    self._orbitSwim.AimReady = true
    self:LogOrbitSwim("收尾：角色已在头前，进入放技能决策")
    self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

function XChar8025:BeginOrbitPointTurn(contextId, position)
    self:StopOrbitAction() -- 先结束旧动作，再更新世界目标点，避免旧帧事件读到下一次目标。
    local data = self._orbitSwim
    if not self._proxy:DoSetSkillTurnPosition(self._uuid, position) then
        self:FailOrbitSwim(contextId, "设置转向目标点失败")
        return
    end
    local angle = self:GetRetreatTurnAngle(position)
    local actionId = angle < 0 and ORBIT_CONFIG.LeftAction or ORBIT_CONFIG.RightAction
    if not self:CastOrbitAction(contextId, actionId, position) then return end
    data.TurnActionTime = self._proxy:GetNpcTime(self._uuid)
    -- 8025046/8025047 当前后摇999秒，不能等待自然结束；前摇+释放段播完后主动打断。
    local action = self:GetOwnedOrbitAction()
    local duration = action.BeforeAndCastTime
    data.TurnActionDuration = duration and duration > 0 and duration < 999
        and duration or ORBIT_CONFIG.TurnActionDuration
    self:LogOrbitSwim(string.format("%s：播放%s，Action=%d，目标点相对角度=%.1f°",
        data.Stage == "Turn" and "起手" or "收尾", angle < 0 and "左转" or "右转", actionId, angle))
    self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Running)
end

function XChar8025:BeginOrbitAimTurn(contextId)
    local position = self._proxy:GetNpcPosition(self._orbitSwim.PlayerUUID)
    position.y = self._proxy:GetNpcPosition(self._uuid).y
    self:BeginOrbitPointTurn(contextId, position)
end

function XChar8025:TickOrbitAim(contextId)
    if not self:ValidateOrbitSwim(contextId) then return end
    local data = self._orbitSwim
    if data.AimReady then self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Succeeded); return end
    local action = self:GetOwnedOrbitAction()
    if not action then
        self:FailOrbitSwim(contextId, "收尾转向动作提前结束或被其他技能接管")
        return
    end
    local position = self._proxy:GetNpcPosition(data.PlayerUUID)
    position.y = self._proxy:GetNpcPosition(self._uuid).y
    if not self._proxy:DoSetSkillTurnPosition(self._uuid, position) then
        self:FailOrbitSwim(contextId, "更新收尾转向坐标失败")
        return
    end
    local now = self._proxy:GetNpcTime(self._uuid)
    local elapsed = action.ElapsedTime or (now - data.TurnActionTime)
    if elapsed >= data.TurnActionDuration and self:IsOrbitPlayerInFront() then
        self:CompleteOrbitAim(contextId)
    elseif now - data.StageTime >= ORBIT_CONFIG.AimTurnTimeout then
        self:FailOrbitSwim(contextId, "收尾转向超时，检查左右转技能 DynamicTurn 配置或角色是否持续绕行")
    elseif elapsed >= data.TurnActionDuration then
        -- 当前帧事件每次最多转约82.8°；正后方或目标移动时，重新按最新方向选下一次转身。
        self:BeginOrbitAimTurn(contextId)
    else
        self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Running)
    end
end

function XChar8025:ExitOrbitStage(contextId)
    self:StopOrbitAction() -- 前走节点提前退出时同样强制打断本次动作。
    self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

function XChar8025:ExitOrbitSwim(contextId)
    self:ClearOrbitSwim()
    self:SetOrbitTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end


-- endregion

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

---进入普通破韧或 OD Break 时，把沧龙的高度直接校正到当前位置下方的地面。
---@return boolean 是否成功找到地面并完成高度校正。
function XChar8025:SnapBreakHeightToGround()
    local proxy = self._proxy
    local position = proxy:GetNpcPosition(self._uuid)
    local hasGround, groundDistance = proxy:GetGroundDist(position, BREAK_GROUND_RAY_DISTANCE)
    if not hasGround then
        XLog.Error(string.format("[Char_8025] 破韧贴地失败：下方未找到地面，UUID=%s，坐标=(%.2f, %.2f, %.2f)，检测距离=%s",
            tostring(self._uuid), position.x, position.y, position.z, tostring(BREAK_GROUND_RAY_DISTANCE)))
        return false
    end
    position.y = position.y - groundDistance
    proxy:SetNpcPosition(self._uuid, position, false) -- 只更新坐标，不能把正在进入破韧的动作重置为 Idle。
    proxy:TeleportResetNpcOnGround(self._uuid) -- 清除原有空中速度，避免贴地后沿用旧动量。
    return true
end

-- 返回已注册的角色脚本类，供脚本加载器创建并驱动 8025 的脚本实例。
return XChar8025
