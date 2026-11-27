---@type XFightBase
local Base = require("Common/XFightBase")

--[[
    8056状态树配套Lua脚本

    职责划分：
    1. 状态树负责阶段选择、动作顺序以及成功/失败分流。
    2. 本脚本负责状态树不便持有的动态数据，例如召唤物UUID、导弹UUID、玩家列表和延时回调。
    3. 状态树中的XLuaTask通过StateTreeTask入口调用下方处理函数；处理函数必须使用原contextId回报状态。

    死斗主流程：
    805630准备位移 -> 805631 -> 805637生成水牢 -> 805638预警及范围选人
    -> 成功选人后805639并生成水墙/触手 -> 15秒解锁 -> 18秒收墙 -> 20秒清场。
    若范围内没有玩家，则状态树改走失败惩罚激光。
]]

-- 死斗机制条固定ID；显示和隐藏必须使用同一个ID。
local DEAD_FIGHT_MECHANISM_BAR_ID = 7
-- 以动态水牢Npc（8072）为圆心的选人半径，而不是以Boss或80563806特效为圆心。
local DEAD_FIGHT_SELECT_RADIUS = 10
-- 各阶段延时均从对应Lua任务或805639开始时计算，单位为秒。
local DEAD_FIGHT_PREPARE_MOVE_DELAY = 1
local DEAD_FIGHT_PRISON_ACTIVATE_DELAY = 1
local DEAD_FIGHT_PRISON_PULSE_DELAY = 2
local DEAD_FIGHT_PRISON_FINISH_DELAY = 4
-- 805639开始后的独立场地生命周期节点。
local DEAD_FIGHT_PRISON_DESTROY_TIME = 2
local DEAD_FIGHT_UNLOCK_TIME = 15
local DEAD_FIGHT_WALL_CLOSE_TIME = 18
local DEAD_FIGHT_RESULT_TIME = 20
-- 玩家倒地不一定派发最终NpcDie事件，因此水牢期间同时按该间隔主动检查目标死亡状态。
local DEAD_FIGHT_TARGET_DEATH_POLL_INTERVAL = 0.1

-- Boss完成805630准备动作后的死斗中央落点与朝向。
local DEAD_FIGHT_CENTER_POS = { x = 38.27, y = 9.86, z = 42.97 }
local DEAD_FIGHT_CENTER_ROTATION = { x = 0, y = 90, z = 0 }
-- 中央水牢Npc（NpcId 8072）的生成位置与朝向；选人距离以它为圆心计算。
local DEAD_FIGHT_PRISON_POS = { x = 40.87, y = 9.86, z = 43.03 }
local DEAD_FIGHT_PRISON_ROTATION = { x = 0, y = 180, z = 0 }
-- 未被水牢选中的玩家传送落点；按玩家到水牢的距离排序后依次使用。
-- 这两个坐标是玩家位置，不是触手生成位置。
local DEAD_FIGHT_OUTSIDE_POSITIONS = {
    { x = 40.7, y = 9.86, z = 26.89 },
    { x = 41.02, y = 9.86, z = 59.21 },
}
-- 两只场外触手Npc（NpcId 8071）的实际生成位置。
local DEAD_FIGHT_TENTACLE_POSITIONS = {
    { x = 41.65 , y =8.86 , z = 22.88 },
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

---@class XChar8300 : XFightBase
local XChar8300 = XDlcScriptManager.RegCharScript(8300, "XChar8300", Base)

---初始化脚本持有的动态机制对象和Lua任务计时状态。
---这些UUID由运行时GenerateNpc/LaunchMissile返回，不能写入状态树静态配置。
---@param isGainControl boolean
function XChar8300:ScriptInit(isGainControl)
    XLog.Warning("Char_8300脚本初始化，NpcUUID=" .. tostring(self._uuid)
        .. "，GainControl=" .. tostring(isGainControl))
    -- 每次初始化或重置时递增代次；旧Timer捕获的代次不一致时会自行失效。
    self._deadFightEpoch = (self._deadFightEpoch or 0) + 1
    -- 当前死斗持有的动态对象UUID。0表示尚未生成、已销毁或已移交清场。
    self._deadFightPrisonUUID = 0
    self._deadFightTargetUUID = 0
    self._deadFightEffectMissileUUID = 0
    self._deadFightWallMissileUUID = 0
    self._deadFightTentacle1UUID = 0
    self._deadFightTentacle2UUID = 0
    -- 选人与场地生命周期运行标记。
    self._deadFightSelectReady = false
    self._deadFightActiveStartTime = 0
    self._deadFightTargetActionStartTime = 0
    self._deadFightPrisonDestroyed = false
    self._deadFightOdUnlocked = false
    self._deadFightWallClosed = false
    -- 水牢目标死亡保底只允许触发一次；NpcDie、动作轮询和旧Timer可能在相邻帧同时观察到死亡。
    self._deadFightTargetDeathFallbackTriggered = false
    -- 惩罚/狂暴激光的闪现可由动作关键帧或1秒兜底Timer完成，任一路径成功后都会清除此标记。
    self._deadFightFailureLaserTeleportPending = false
    -- Lua轮询任务使用绝对战斗时间作为截止点，避免依赖每帧累加误差。
    self._deadFightTaskDeadline = 0
    self._openingTaskDeadline = 0
    self._odBreakActionStartTime = 0
end

---注册状态树Lua任务、动作关键帧、OD/Break及原8056脚本依赖的战斗事件。
function XChar8300:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 保留8056原脚本依赖的战斗事件订阅；具体AI动作由状态树消费。
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCounterSuccess, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    -- 玩家倒地可能依次进入濒死、等待救援、等待复活或最终死亡；任一阶段都应终止水牢。
    self._proxy:RegisterEvent(EWorldEvent.NpcDying)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRescue)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)

    -- 状态树会消费OD、破韧和Break阶段；Lua只负责补充标记及同步副作用。
    self._proxy:RegisterEvent(EWorldEvent.NpcOverDriveFull)
    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcODExitBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAfterTriggerCounter, self._uuid)

    -- StateTreeTask属于Npc定向事件，必须监听当前8056实例，否则XLuaTask不会回调到本脚本。
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    -- 动作关键帧目前处理LuoYu（落雨）和ShanXian（闪现）两个事件名。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)

    self._proxy:RegisterLuaEvent(EFightLuaEvent.RelinkSetAIActivate)

    -- 初始化时启用韧性条和OD条；机制中的锁条通过成对Magic控制。
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
    self._proxy:SetNpcOverDriveActive(self._uuid, true)
end

---OD充满时给Boss添加80560007标记，不在事件回调里强行打断当前动作。
---状态树在当前动作自然结束后读取该标记，并根据ODEnterCount切入首次OD或OD3。
---@param targetUUID number
function XChar8300:OnNpcOverDriveFull(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560007, 1)
end

---统一回报当前Lua任务的同步执行结果。
---contextId由状态树运行时创建，必须原样传回，否则XLuaTask会一直停留在Running。
---@param contextId number
---@param status number
function XChar8300:_SetStateTreeTaskStatus(contextId, status)
    self._proxy:SetStateTreeTaskContext(contextId, status)
end

---记录通用死斗延时的绝对截止时间，并先把当前XLuaTask置为Running。
---同一时刻只允许一个使用_deadFightTaskDeadline的状态树延时任务处于活动状态。
---@param contextId number
---@param delay number
function XChar8300:_StartDeadFightTaskDelay(contextId, delay)
    self._deadFightTaskDeadline = self._proxy:GetFightTime() + delay
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
end

---轮询通用死斗延时：到点回报Succeeded，未到点继续回报Running。
---@param contextId number
function XChar8300:_PollDeadFightTaskDelay(contextId)
    if self._deadFightTaskDeadline > 0
        and self._proxy:GetFightTime() >= self._deadFightTaskDeadline then
        self._deadFightTaskDeadline = 0
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
        return
    end

    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
end

---开场进攻门控：记录3秒截止时间，期间状态树不会进入后续开场动作链。
---@param contextId number
function XChar8300:_BeginOpeningDelay(contextId)
    self._openingTaskDeadline = self._proxy:GetFightTime() + 3
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
end

---轮询开场3秒门控；单独使用_openingTaskDeadline，避免与死斗延时互相覆盖。
---@param contextId number
function XChar8300:_PollOpeningDelay(contextId)
    if self._openingTaskDeadline > 0
        and self._proxy:GetFightTime() >= self._openingTaskDeadline then
        self._openingTaskDeadline = 0
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
        return
    end
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
end

---开场动作805629开始时，对当时仍在场的所有玩家施加原脚本效果80560039。
---该任务只负责同步副作用，不控制805629动作叶子的完成时机。
---@param contextId number
function XChar8300:_ApplyOpeningFinalEffectsToAllPlayers(contextId)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 80560039, 1)
    end
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---判断动态Npc是否仍然存在。
---所有延时回调在访问召唤物前都应先调用该函数，避免操作已清场的旧UUID。
---@param uuid number
---@return boolean
function XChar8300:_ActorExists(uuid)
    return type(uuid) == "number"
        and uuid > 0
        and self._proxy:CheckActorExist(uuid)
end

---直接销毁机制Npc，不触发正常死亡表现；主要用于水牢等纯机制对象。
---@param uuid number
function XChar8300:_DestroyNpcIfExists(uuid)
    if self:_ActorExists(uuid) then
        self._proxy:DestroyNpc(uuid)
    end
end

---让机制Npc走正常死亡流程；触手需要保留死亡表现，因此不使用DestroyNpc。
---@param uuid number
function XChar8300:_KillNpcIfExists(uuid)
    if self:_ActorExists(uuid) then
        self._proxy:NpcDie(uuid)
    end
end

---销毁死斗爆炸特效子弹和水墙导弹并把UUID清零，允许重复调用而不会重复销毁。
function XChar8300:_DestroyDeadFightWallMissile()
    local effectMissileUUID = tonumber(self._deadFightEffectMissileUUID) or 0
    if effectMissileUUID > 0 then
        self._proxy:DestroyMissileByUUID(effectMissileUUID)
    end
    self._deadFightEffectMissileUUID = 0

    local missileUUID = tonumber(self._deadFightWallMissileUUID) or 0
    if missileUUID > 0 then
        self._proxy:DestroyMissileByUUID(missileUUID)
    end
    self._deadFightWallMissileUUID = 0
end

---清空当前死斗持有的机制条、水墙、水牢和触手，但不修改状态树CombatPhase。
---进入新死斗、失败分支和20秒正常清场都会复用该函数。
---@param delayPrisonDestroy boolean 是否先给水牢播放8072004效果并延迟4秒销毁
---@param delayTentacleDestroy boolean 是否延迟2秒让触手正常死亡
function XChar8300:_CleanupDeadFightObjects(delayPrisonDestroy, delayTentacleDestroy)
    -- Hide接口按机制条ID关闭，不依赖ShowMechanismBar的返回值。
    self._proxy:HideMechanismBar(DEAD_FIGHT_MECHANISM_BAR_ID)
    self:_DestroyDeadFightWallMissile()

    -- 先摘除成员变量，再处理局部UUID，避免后续回调把旧对象误认为当前对象。
    local prisonUUID = self._deadFightPrisonUUID
    self._deadFightPrisonUUID = 0
    if delayPrisonDestroy and self:_ActorExists(prisonUUID) then
        self._proxy:ApplyMagic(self._uuid, prisonUUID, 8072004, 1)
        self._proxy:AddTimerTask(4, function()
            self:_DestroyNpcIfExists(prisonUUID)
        end)
    else
        self:_DestroyNpcIfExists(prisonUUID)
    end

    -- 触手使用NpcDie保留死亡流程；延迟清场时Timer只捕获本轮局部UUID。
    local tentacle1 = self._deadFightTentacle1UUID
    local tentacle2 = self._deadFightTentacle2UUID
    self._deadFightTentacle1UUID = 0
    self._deadFightTentacle2UUID = 0
    if delayTentacleDestroy then
        self._proxy:AddTimerTask(2, function()
            self:_KillNpcIfExists(tentacle1)
            self:_KillNpcIfExists(tentacle2)
        end)
    else
        self:_KillNpcIfExists(tentacle1)
        self:_KillNpcIfExists(tentacle2)
    end
end

---开始新一轮死斗前，使旧Timer失效、清除遗留动态对象并重置本轮状态。
function XChar8300:_ResetDeadFightRuntime()
    self._deadFightEpoch = (self._deadFightEpoch or 0) + 1
    self:_CleanupDeadFightObjects(false, false)
    self._deadFightTargetUUID = 0
    self._deadFightSelectReady = false
    self._deadFightActiveStartTime = 0
    self._deadFightTargetActionStartTime = 0
    self._deadFightPrisonDestroyed = false
    self._deadFightOdUnlocked = false
    self._deadFightWallClosed = false
    self._deadFightTargetDeathFallbackTriggered = false
    self._deadFightFailureLaserTeleportPending = false
    self._deadFightTaskDeadline = 0
end

---水牢持续期间，被选中的玩家死亡时立即终止场地机制并请求状态树抢占当前动作。
---该统一入口由死亡阶段事件和0.1秒主动轮询共同调用，重复通知只会处理一次。
---@param npcUUID number
---@param source string 触发来源，仅用于一次性调试日志
function XChar8300:_TriggerDeadFightTargetDeathFallback(npcUUID, source)
    -- 只响应本轮水牢已经锁定的目标；触手死亡和其他玩家死亡都不能触发该保底。
    if self._deadFightTargetDeathFallbackTriggered
        or self._deadFightActiveStartTime <= 0
        or npcUUID ~= self._deadFightTargetUUID then
        return
    end

    self._deadFightTargetDeathFallbackTriggered = true
    XLog.Warning("死斗水牢目标死亡，立即进入惩罚分支。Target="
        .. tostring(npcUUID) .. "，Source=" .. tostring(source))
    -- 令本轮2/15/18/20秒旧Timer全部失效，避免惩罚分支开始后再次清场或改变Boss状态。
    self._deadFightEpoch = (self._deadFightEpoch or 0) + 1

    -- 死斗提前结束：立刻解锁OD/韧性、关闭水墙阶段并清除机制条及所有动态对象。
    if not self._deadFightOdUnlocked then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1)
        self._deadFightOdUnlocked = true
    end
    if not self._deadFightWallClosed then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560013, 1)
        self._deadFightWallClosed = true
    end
    self:_CleanupDeadFightObjects(false, false)

    -- 80560044记录“水牢目标死亡”，80560021让状态树抢占到闪现+惩罚激光。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560044, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560021, 1)
    self._proxy:AbortAction(self._uuid, true)
end

---最终死亡事件。部分玩家倒地流程不会走到这里，因此下方还监听濒死、等待救援和等待复活。
function XChar8300:OnNpcDieEvent(npcUUID)
    self:_TriggerDeadFightTargetDeathFallback(npcUUID, "NpcDie")
end

---玩家进入濒死阶段时立即按水牢失败处理。
function XChar8300:OnNpcDyingEvent(npcUUID)
    self:_TriggerDeadFightTargetDeathFallback(npcUUID, "NpcDying")
end

---多人战斗中玩家倒地等待队友救援时立即按水牢失败处理。
function XChar8300:OnNpcWaitRescueEvent(npcUUID)
    self:_TriggerDeadFightTargetDeathFallback(npcUUID, "NpcWaitRescue")
end

---玩家无法继续战斗、进入等待复活阶段时立即按水牢失败处理。
function XChar8300:OnNpcWaitReviveEvent(npcUUID)
    self:_TriggerDeadFightTargetDeathFallback(npcUUID, "NpcWaitReboot")
end

---按固定间隔主动检查水牢目标，覆盖没有派发上述事件或事件早于水牢启动的情况。
---epoch、目标UUID或本轮触发标记变化后立即停止递归，不会遗留跨轮Timer。
---@param epoch number
---@param targetUUID number
function XChar8300:_ScheduleDeadFightTargetDeathPoll(epoch, targetUUID)
    self._proxy:AddTimerTask(DEAD_FIGHT_TARGET_DEATH_POLL_INTERVAL, function()
        if epoch ~= self._deadFightEpoch
            or self._deadFightTargetDeathFallbackTriggered
            or targetUUID ~= self._deadFightTargetUUID
            or self._deadFightActiveStartTime <= 0 then
            return
        end

        if not self:_ActorExists(targetUUID)
            or self._proxy:IsNpcDead(targetUUID) then
            self:_TriggerDeadFightTargetDeathFallback(targetUUID, "IsNpcDeadPoll")
            return
        end

        self:_ScheduleDeadFightTargetDeathPoll(epoch, targetUUID)
    end)
end

---收到NpcODBreakBefore后进入OD Break。
---同步原8056脚本的Boss/玩家效果，打断当前动作并强制播放Break开始动作805652。
---本Lua任务保持Running，直到_PollOdBreakStartAction确认805652已结束。
---@param contextId number
function XChar8300:_BeginOdBreak(contextId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560009, 1)
 XLog.Warning("Break开始")
    -- 以下四个Magic是原脚本在Break开始时对每名玩家施加的同步效果。
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        local player = players[i]
        self._proxy:ApplyMagic(self._uuid, player, 8005302, 1)
        self._proxy:ApplyMagic(self._uuid, player, 8005201, 1)
        self._proxy:ApplyMagic(self._uuid, player, 8005401, 1)
        self._proxy:ApplyMagic(self._uuid, player, 8005401, 1)
    end

    -- Break动作面向当前最高仇恨目标；动作顺序仍由状态树Break叶子继续衔接。
    local targetUUID = self._proxy:GetMaxThreatNpc(self._uuid)
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastActionToTarget(self._uuid, 805652, targetUUID)
    self._odBreakActionStartTime = self._proxy:GetFightTime()
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
end

---等待805652实际播放结束，再让状态树切换到Break等待动作805653。
---起播后的0.2秒保护窗用于避免动作尚未进入CheckNpcAction就被误判为已经结束。
---@param contextId number
function XChar8300:_PollOdBreakStartAction(contextId)
    if self._proxy:CheckNpcAction(self._uuid, 805652) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
        return
    end

    if self._proxy:GetFightTime() - self._odBreakActionStartTime < 0.2 then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
        return
    end

    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---收到NpcODExitBreakAfter并播放Break结束动作时，补充原脚本退出标记80560010。
---@param contextId number
function XChar8300:_ApplyOdBreakExitEffects(contextId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560010, 1)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---805630之后开始死斗准备：清理旧运行态，添加死斗标记并锁定OD条与韧性条。
---1000465/1000467为锁定效果；对应解锁效果1000466/1000468在15秒节点施加。
---@param contextId number
function XChar8300:_BeginDeadFightPrepare(contextId)
    XLog.Warning("死斗位移")
    self:_ResetDeadFightRuntime()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560019, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000465, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1)
    self:_StartDeadFightTaskDelay(contextId, DEAD_FIGHT_PREPARE_MOVE_DELAY)
end

---805630准备演出满1秒后，将Boss强制移动并转向死斗中央。
---位置来自DEAD_FIGHT_CENTER_POS，与中央水牢的生成位置不是同一组坐标。
---@param contextId number
function XChar8300:_FinishDeadFightPrepare(contextId)
    self._proxy:SetNpcPosition(self._uuid, DEAD_FIGHT_CENTER_POS, true)
    self._proxy:SetNpcRotation(self._uuid, DEAD_FIGHT_CENTER_ROTATION)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---805637开始时生成中央水牢Npc 8072，并安排1秒后的死斗激活标记80560016。
---生成成功后立即回报Succeeded，因此不会阻断805637到805638的连续动作。
---@param contextId number
function XChar8300:_CreateDeadFightPrison(contextId)
    self:_DestroyNpcIfExists(self._deadFightPrisonUUID)
    self._deadFightPrisonUUID = self._proxy:GenerateNpc(
        8072,
        ENpcCampType.Camp1,
        DEAD_FIGHT_PRISON_POS,
        DEAD_FIGHT_PRISON_ROTATION
    )

    if not self:_ActorExists(self._deadFightPrisonUUID) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return
    end

    -- Timer同时校验死斗代次和水牢存活，防止清场后旧回调重新施加效果。
    local epoch = self._deadFightEpoch
    local prisonUUID = self._deadFightPrisonUUID
    self._proxy:AddTimerTask(DEAD_FIGHT_PRISON_ACTIVATE_DELAY, function()
        if epoch ~= self._deadFightEpoch or not self:_ActorExists(prisonUUID) then
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560016, 1)
    end)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---兼容状态树显式调用：确认水牢仍存在后立即添加死斗开始标记80560016。
---当前创建函数自身也安排了延时激活，因此重复施加应由Magic配置保证幂等。
---@param contextId number
function XChar8300:_ActivateDeadFightPrison(contextId)
    if not self:_ActorExists(self._deadFightPrisonUUID) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560016, 1)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---805638开始时为水牢和所有玩家布置预警，并启动2秒/6秒两个阶段回调。
---2秒：水牢施加8072001；6秒：落地效果80560032/80560029完成后开放范围选人。
---@param contextId number
function XChar8300:_ArmDeadFightPrison(contextId)
    local prisonUUID = self._deadFightPrisonUUID
    if not self:_ActorExists(prisonUUID) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return
    end

    -- 水牢自身的预警/机制效果。
    self._proxy:ApplyMagic(self._uuid, prisonUUID, 80560030, 1)
    self._proxy:ApplyMagic(self._uuid, prisonUUID, 80560031, 1)

    -- 强制玩家朝向Boss，并同步原脚本的两种玩家预警效果。
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        local player = players[i]
        self._proxy:SetNpcFaceToSearchTarget(player, self._uuid)
        self._proxy:ApplyMagic(self._uuid, player, 80560033, 1)
        self._proxy:ApplyMagic(self._uuid, player, 80560034, 1)
    end

    local epoch = self._deadFightEpoch
    self._deadFightSelectReady = false

    -- 两个Timer是动作演出期间的兜底时序；任何旧代次回调都不能操作新一轮水牢。
    self._proxy:AddTimerTask(DEAD_FIGHT_PRISON_PULSE_DELAY, function()
        if epoch ~= self._deadFightEpoch or not self:_ActorExists(prisonUUID) then
            return
        end
        self._proxy:ApplyMagic(self._uuid, prisonUUID, 8072001, 1)
    end)
    self._proxy:AddTimerTask(DEAD_FIGHT_PRISON_PULSE_DELAY + DEAD_FIGHT_PRISON_FINISH_DELAY, function()
        if epoch ~= self._deadFightEpoch or not self:_ActorExists(prisonUUID) then
            return
        end
        self._proxy:ApplyMagic(self._uuid, prisonUUID, 80560032, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560029, 1)
        self._deadFightSelectReady = true
    end)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
end

---状态树分段任务：预警开始2秒后显示水牢分摊圈8072001。
---随后使用通用延时等待4秒，让805638动作内的总准备时间达到约6秒。
---@param contextId number
function XChar8300:_PulseDeadFightPrison(contextId)
    if not self:_ActorExists(self._deadFightPrisonUUID) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._deadFightPrisonUUID, 8072001, 1)
    self:_StartDeadFightTaskDelay(contextId, DEAD_FIGHT_PRISON_FINISH_DELAY)
end

---状态树分段任务：分摊圈保持4秒后播放落地效果，并把_deadFightSelectReady置为true。
---这里只开放判定门，实际目标选择由_PollDeadFightTarget在同一805638叶子中完成。
---@param contextId number
function XChar8300:_FinishArmDeadFightPrison(contextId)
    if not self:_ActorExists(self._deadFightPrisonUUID) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._deadFightPrisonUUID, 80560032, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560029, 1)
    self._deadFightSelectReady = true
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---取得水牢10米范围内距离中心最近的玩家。
---距离相同时按UUID排序，保证多端对同一批候选玩家得到稳定结果；无人符合时返回0。
---@return number
function XChar8300:_SelectDeadFightTarget()
    if not self:_ActorExists(self._deadFightPrisonUUID) then
        return 0
    end

    -- CheckNpcDistance的起点必须是动态水牢UUID，不能替换为Boss UUID或特效导弹UUID。
    local players = self._proxy:GetPlayerNpcList()
    local candidates = {}
    for i = 1, #players do
        local player = players[i]
        if self._proxy:CheckNpcDistance(
            self._deadFightPrisonUUID,
            player,
            DEAD_FIGHT_SELECT_RADIUS
        ) then
            candidates[#candidates + 1] = {
                uuid = player,
                distance = self._proxy:GetNpcDistance(
                    self._deadFightPrisonUUID,
                    player,
                    false
                ),
            }
        end
    end

    table.sort(candidates, function(left, right)
        if left.distance == right.distance then
            return left.uuid < right.uuid
        end
        return left.distance < right.distance
    end)

    return candidates[1] and candidates[1].uuid or 0
end

---把未被水牢选中的玩家传送到场外两处固定落点。
---玩家先按距水牢的距离排序，最近者对应第一处，次近者对应第二处；被选中者留在水牢内。
---@param targetUUID number 被留在水牢内并承受805639的玩家UUID
function XChar8300:_MoveOtherPlayersOutside(targetUUID)
    local players = self._proxy:GetPlayerNpcList()
    local outsidePlayers = {}
    for i = 1, #players do
        local player = players[i]
        if player ~= targetUUID then
            outsidePlayers[#outsidePlayers + 1] = {
                uuid = player,
                distance = self._proxy:GetNpcDistance(
                    self._deadFightPrisonUUID,
                    player,
                    false
                ),
            }
        end
    end

    table.sort(outsidePlayers, function(left, right)
        if left.distance == right.distance then
            return left.uuid < right.uuid
        end
        return left.distance < right.distance
    end)

    -- 最多只有两处场外落点；单人模式下outsidePlayers为空，不会发生传送。
    for i = 1, math.min(#outsidePlayers, #DEAD_FIGHT_OUTSIDE_POSITIONS) do
        self._proxy:SetNpcPosition(
            outsidePlayers[i].uuid,
            DEAD_FIGHT_OUTSIDE_POSITIONS[i],
            true
        )
    end
end

---805638落地效果完成后执行一次范围判定。
---成功：保存动态目标UUID、移走其他玩家并回报Succeeded；无人入圈：立即回报Failed进入惩罚激光。
---@param contextId number
function XChar8300:_PollDeadFightTarget(contextId)
    if not self:_ActorExists(self._deadFightPrisonUUID) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return true
    end

    -- 落地效果尚未完成时持续Running；这里没有额外10秒选人超时。
    if not self._deadFightSelectReady then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
        return false
    end

    local targetUUID = self:_SelectDeadFightTarget()
    if targetUUID > 0 then
        self._deadFightTargetUUID = targetUUID
        self:_MoveOtherPlayersOutside(targetUUID)
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
        return true
    end

    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
    return true
end

---在指定位置生成一只场外触手Npc 8071，并补齐原脚本的激活效果。
---生成后立即施加8057002，2秒后再施加8053025和8053006。
---@param position table 触手生成世界坐标
---@param rotation table 触手生成朝向
---@return number tentacleUUID 生成失败返回0
function XChar8300:_SpawnDeadFightTentacle(position, rotation)
    local tentacleUUID = self._proxy:GenerateNpc(
        8071,
        ENpcCampType.Camp2,
        position,
        rotation
    )
    if not self:_ActorExists(tentacleUUID) then
        return 0
    end

    self._proxy:ApplyMagic(self._uuid, tentacleUUID, 8057002, 1)
    -- 延时效果只允许作用于本轮仍存活的触手。
    local epoch = self._deadFightEpoch
    self._proxy:AddTimerTask(2, function()
        if epoch ~= self._deadFightEpoch or not self:_ActorExists(tentacleUUID) then
            return
        end
        self._proxy:ApplyMagic(self._uuid, tentacleUUID, 8053025, 1)
        self._proxy:ApplyMagic(self._uuid, tentacleUUID, 8053006, 1)
    end)
    return tentacleUUID
end

---根据当前玩家总数显示15秒机制条并生成场外触手。
---正式2/3人配置应为：少于2人直接返回；2人生成第一只；3人再生成第二只。
---当前两个阈值均被手动改为1，属于单人测试配置：1名玩家会直接生成两只触手。
function XChar8300:_SpawnDeadFightTentacles()
    local playerCount = #self._proxy:GetPlayerNpcList()
    -- 单人测试值为1；恢复正式配置时应改回：if playerCount < 2 then。
    if playerCount < 1 then
        return
    end

    -- 参数含义：机制条ID、15秒当前值、目标值、优先级、归属Boss、属性类型、反向、自动关闭。
    self._proxy:ShowMechanismBar(
        DEAD_FIGHT_MECHANISM_BAR_ID,
        DEAD_FIGHT_UNLOCK_TIME,
        0,
        0,
        self._uuid,
        0,
        true,
        true
    )
    -- 第一只触手在通过人数门槛后必定尝试生成。
    self._deadFightTentacle1UUID = self:_SpawnDeadFightTentacle(
        DEAD_FIGHT_TENTACLE_POSITIONS[1],
        DEAD_FIGHT_TENTACLE_ROTATIONS[1]
    )
    -- 单人测试值为1；恢复正式配置时应改回：if playerCount >= 3 then。
    if playerCount >= 1 then
        self._deadFightTentacle2UUID = self:_SpawnDeadFightTentacle(
            DEAD_FIGHT_TENTACLE_POSITIONS[2],
            DEAD_FIGHT_TENTACLE_ROTATIONS[2]
        )
    end
end

---向水牢动态选中的玩家释放死斗终结动作805639，并建立后续场地机制。
---本函数同时创建爆炸特效、水墙导弹、触手和20秒独立生命周期；任何关键UUID失效都会回报Failed。
---@param contextId number
function XChar8300:_CastDeadFightTargetAction(contextId)
    local targetUUID = self._deadFightTargetUUID
    local prisonUUID = self._deadFightPrisonUUID
    if targetUUID <= 0
        or not self:_ActorExists(targetUUID)
        or not self:_ActorExists(prisonUUID) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return
    end

    -- 水牢选人成功、正式开启死斗时，立即给Boss自身添加80562301（无月环预警标记）。
    -- 该位置位于目标和水牢UUID校验之后，因此选人失败的惩罚路线不会误加此Buff。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80562501, 1)

    -- 805639必须紧接805638判定结果，因此先终止可能残留的动作再向动态目标释放。
    self._proxy:AbortAction(self._uuid, true)
    self._proxy:CastActionToTarget(self._uuid, 805639, targetUUID)
    -- 80563806是后续爆炸/演出导弹，不参与前面的10米范围选人。
    local _, effectMissileUUID = self._proxy:LaunchMissile(
        self._uuid,
        prisonUUID,
        80531204,
        80563806,
        1
    )
    self._deadFightEffectMissileUUID = effectMissileUUID or 0
    -- 80560018标记成功路线；其余Magic启动水牢收束和死斗场效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560018, 1)
    self._proxy:ApplyMagic(self._uuid, prisonUUID, 8072004, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560012, 1)

    -- 80720001返回的第二个值为水墙导弹UUID，必须保存以便20秒或失败分支销毁。
    local _, wallMissileUUID = self._proxy:LaunchMissile(
        self._uuid,
        prisonUUID,
        80531204,
        80720001,
        1
    )
    self._deadFightWallMissileUUID = wallMissileUUID or 0
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560043, 1)
    self:_SpawnDeadFightTentacles()

    -- 805639动作完成后状态树可立即进入死斗后OD2，但以下场地计时继续独立运行。
    self._deadFightActiveStartTime = self._proxy:GetFightTime()
    self._deadFightPrisonDestroyed = false
    self._deadFightOdUnlocked = false
    self._deadFightWallClosed = false
    self._deadFightTargetActionStartTime = self._proxy:GetFightTime()
    self:_StartDeadFightFieldLifecycle()
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
end

---等待805639实际播放结束，再允许状态树切入死斗后OD2技能组。
---与Break动作相同，使用0.2秒起播保护窗防止CheckNpcAction过早返回false。
---@param contextId number
function XChar8300:_PollDeadFightTargetAction(contextId)
    -- 若805639期间目标死亡，必须让本叶子走Failed出口；否则动作被打断会被误判为成功路线。
    if self._deadFightTargetDeathFallbackTriggered then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return
    end

    if self._proxy:CheckNpcAction(self._uuid, 805639) then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
        return
    end

    if self._proxy:GetFightTime() - self._deadFightTargetActionStartTime < 0.2 then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
        return
    end

    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---805639开始后注册独立的死斗场地生命周期，不阻塞状态树进入死斗后OD2。
---所有Timer捕获当前epoch；新一轮死斗开始后，旧Timer会因代次不一致直接退出。
function XChar8300:_StartDeadFightFieldLifecycle()
    local epoch = self._deadFightEpoch
    local prisonUUID = self._deadFightPrisonUUID
    local targetUUID = self._deadFightTargetUUID

    -- 主动死亡检查与事件监听并行；先触发的一方会设置一次性标记并令另一方安全退出。
    self:_ScheduleDeadFightTargetDeathPoll(epoch, targetUUID)

    -- 2秒：销毁中央水牢实体。选人已完成，因此此后不再需要它作为距离圆心。
    self._proxy:AddTimerTask(DEAD_FIGHT_PRISON_DESTROY_TIME, function()
        if epoch ~= self._deadFightEpoch then
            return
        end
        self:_DestroyNpcIfExists(prisonUUID)
        if self._deadFightPrisonUUID == prisonUUID then
            self._deadFightPrisonUUID = 0
        end
        self._deadFightPrisonDestroyed = true
    end)
    -- 15秒：解除死斗开始时的OD/韧性锁定，同时关闭倒计时机制条。
    self._proxy:AddTimerTask(DEAD_FIGHT_UNLOCK_TIME, function()
        if epoch ~= self._deadFightEpoch then
            return
        end
        if not self._deadFightOdUnlocked then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1)
            self._proxy:HideMechanismBar(DEAD_FIGHT_MECHANISM_BAR_ID)
            self._deadFightOdUnlocked = true
        end
    end)
    -- 18秒：施加80560013，触发水墙收束/关闭阶段。
    self._proxy:AddTimerTask(DEAD_FIGHT_WALL_CLOSE_TIME, function()
        if epoch ~= self._deadFightEpoch then
            return
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560013, 1)
        self._deadFightWallClosed = true
    end)
    -- 20秒：检查被选中玩家是否死亡，随后统一清理水墙和触手。
    self._proxy:AddTimerTask(DEAD_FIGHT_RESULT_TIME, function()
        if epoch ~= self._deadFightEpoch then
            return
        end
        if self:_ActorExists(targetUUID) and self._proxy:IsNpcDead(targetUUID) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 80560044, 1)
        end
        self:_CleanupDeadFightObjects(false, true)
        self._deadFightTargetUUID = 0
    end)
end

---轮询式死斗结果处理器，保留与状态树PollDeadFightResult任务的兼容。
---它与独立Timer使用同一组标记，确保2/15/18/20秒节点最多各执行一次。
---@param contextId number
function XChar8300:_PollDeadFightResult(contextId)
    -- 目标不存在或已经死亡时立即标记80560044并让状态树走失败出口。
    local targetUUID = self._deadFightTargetUUID
    if targetUUID <= 0
        or not self:_ActorExists(targetUUID)
        or self._proxy:IsNpcDead(targetUUID) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560044, 1)
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
        return true
    end

    -- elapsed以805639开始时记录的战斗时间为零点。
    local elapsed = self._proxy:GetFightTime() - self._deadFightActiveStartTime
    if not self._deadFightPrisonDestroyed
        and elapsed >= DEAD_FIGHT_PRISON_DESTROY_TIME then
        self:_DestroyNpcIfExists(self._deadFightPrisonUUID)
        self._deadFightPrisonUUID = 0
        self._deadFightPrisonDestroyed = true
    end

    if not self._deadFightOdUnlocked and elapsed >= DEAD_FIGHT_UNLOCK_TIME then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1)
        self._proxy:HideMechanismBar(DEAD_FIGHT_MECHANISM_BAR_ID)
        self._deadFightOdUnlocked = true
    end

    if not self._deadFightWallClosed and elapsed >= DEAD_FIGHT_WALL_CLOSE_TIME then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560013, 1)
        self._deadFightWallClosed = true
    end

    if elapsed >= DEAD_FIGHT_RESULT_TIME then
        self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
        return true
    end

    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Running)
    return false
end

---805639动作结束后添加80560020，通知状态树进入“死斗后OD2技能组”。
---这里只完成阶段衔接；OD/韧性解锁、机制条关闭以及触手清场仍由独立生命周期处理。
---@param contextId number
function XChar8300:_CompleteDeadFightSuccess(contextId)
    -- 805639结束只切入OD2；OD/韧性解锁与机制条关闭仍由15秒场地生命周期处理。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560020, 1)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---完成死斗失败分支的即时清场，并添加80560021开启惩罚激光。
---若选人前就失败，则水牢保留4秒退场效果；已选人后的失败则直接处理当前场地对象。
---@param contextId number
function XChar8300:_CompleteDeadFightFailure(contextId)
    local hadTarget = self._deadFightTargetUUID > 0
    -- 失败路线不再等待15/18秒节点，立即解锁OD/韧性并关闭水墙阶段。
    if not self._deadFightOdUnlocked then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000466, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000468, 1)
        self._deadFightOdUnlocked = true
    end
    if not self._deadFightWallClosed then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 80560013, 1)
        self._deadFightWallClosed = true
    end

    self:_CleanupDeadFightObjects(not hadTarget, false)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560021, 1)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---把Boss移动到原8056惩罚激光使用的场边点位，并同步设置Y轴90度朝向。
function XChar8300:_MoveToDeadFightFailureLaserPosition()
    self._proxy:SetNpcPosition(self._uuid, DEAD_FIGHT_FAILURE_LASER_POS, true)
    self._proxy:SetNpcRotation(self._uuid, DEAD_FIGHT_FAILURE_LASER_ROTATION)
end

---惩罚激光首段805630开始时，等待动作闪现关键帧；若关键帧未触发，则1秒Timer负责兜底位移。
---位置与旋转严格复用原8056 JiGangSkill1：{24.46, 9.77, 43}、Y轴90度。
---@param contextId number
function XChar8300:_BeginDeadFightFailureLaser(contextId)
    local epoch = self._deadFightEpoch
    self._deadFightFailureLaserTeleportPending = true
    self._proxy:AddTimerTask(1, function()
        if epoch ~= self._deadFightEpoch
            or not self._deadFightFailureLaserTeleportPending then
            return
        end
        self:_MoveToDeadFightFailureLaserPosition()
        self._deadFightFailureLaserTeleportPending = false
    end)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---惩罚激光进入实际激光段805641时，给当前所有玩家施加三种机制效果。
---该Lua任务与805641同步启动，但不参与动作叶子的完成判定。
---@param contextId number
function XChar8300:_ApplyDeadFightFailureLaserPlayerEffects(contextId)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 8071010, 1)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071012, 1)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071013, 1)
    end
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---OD3结束后的狂暴激光首段805630：永久循环开始前锁定OD条和韧性条。
---首轮复用惩罚激光的一秒延迟位移；后续循环只重复805641/805642/805643，不再闪现。
---@param contextId number
function XChar8300:_BeginRageLaser(contextId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000465, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000467, 1)

    local epoch = self._deadFightEpoch
    self._deadFightFailureLaserTeleportPending = true
    self._proxy:AddTimerTask(1, function()
        if epoch ~= self._deadFightEpoch
            or not self._deadFightFailureLaserTeleportPending then
            return
        end
        self:_MoveToDeadFightFailureLaserPosition()
        self._deadFightFailureLaserTeleportPending = false
    end)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---每轮狂暴激光从805641开始时，重新给所有当前玩家施加三种激光机制效果。
---放在805641叶子而不是首次闪现叶子，确保每次805643回环后都能刷新。
---@param contextId number
function XChar8300:_ApplyRageLaserPlayerEffects(contextId)
    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:ApplyMagic(self._uuid, players[i], 8071010, 1)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071012, 1)
        self._proxy:ApplyMagic(self._uuid, players[i], 8071013, 1)
    end
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---惩罚激光805643结束后只清空动态目标UUID。
---状态树会先进入“OD2惩罚分支”；80560020延后到该分支最后一段805627结束后再添加。
---@param contextId number
function XChar8300:_FinishDeadFightFailure(contextId)
    self._deadFightTargetUUID = 0
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---OD2惩罚分支最后一段805627播放完毕后，添加80560020并允许状态树回到原死斗后OD2技能组。
---@param contextId number
function XChar8300:_FinishDeadFightPenaltyBranch(contextId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 80560020, 1)
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Succeeded)
end

---生成一轮落雨机制导弹：场地内随机散布，并额外对每名玩家当前位置发射一枚。
---随机点由PoissonDiscPoints生成，随后平移到当前战斗场地坐标系。
function XChar8300:_LaunchRainWave()
    local points = self._proxy:PoissonDiscPoints(28, 26, 11)
    for index = 1, #points, 2 do
        local point = {
            x = points[index] + 26.32,
            y = 9.8,
            z = points[index + 1] + 29,
        }
        self._proxy:LaunchMissileFromPosToPos(
            self._uuid,
            80530115,
            80564012,
            point,
            point,
            1
        )
    end

    local players = self._proxy:GetPlayerNpcList()
    for i = 1, #players do
        self._proxy:LaunchMissile(self._uuid, players[i], 80531204, 80564012, 1)
    end
end

---处理Boss动作时间轴发送的机制关键帧。
---LuoYu：在1/3/5/7秒各生成一轮落雨；ShanXian：把Boss瞬移到固定演出位置。
function XChar8300:OnNpcSkillActionKeyframeSendEvent(
    launcher,
    eventName,
    skillActionId,
    keyFrameId,
    skillId
)
    Base.OnNpcSkillActionKeyframeSendEvent(
        self,
        launcher,
        eventName,
        skillActionId,
        keyFrameId,
        skillId
    )

    -- 只消费当前Boss自己的关键帧，避免同名事件由其他Npc触发本机制。
    if launcher ~= self._uuid then
        return
    end

    if eventName == "LuoYu" then
        for _, delay in ipairs({ 1, 3, 5, 7 }) do
            self._proxy:AddTimerTask(delay, function()
                self:_LaunchRainWave()
            end)
        end
        return
    end

    if eventName == "ShanXian"
        and self._deadFightFailureLaserTeleportPending then
        -- 惩罚/狂暴激光优先在动作闪现帧落到场边；1秒Timer随后会因标记清除而安全退出。
        self:_MoveToDeadFightFailureLaserPosition()
        self._deadFightFailureLaserTeleportPending = false
        return
    end

    if eventName == "ShanXian" then
        self._proxy:SetNpcPosition(
            self._uuid,
            { x = 36, y = 9.86, z = 43 },
            false
        )
    end
end

-- 状态树XLuaTask的EventName到Lua处理函数映射。
-- JSON中的EnterTask/TickTask名称必须与此处键名完全一致，否则统一入口会回报Failed。
local STATE_TREE_TASK_HANDLERS = {
    BeginOpeningDelay = XChar8300._BeginOpeningDelay,
    PollOpeningDelay = XChar8300._PollOpeningDelay,
    ApplyOpeningFinalEffectsToAllPlayers = XChar8300._ApplyOpeningFinalEffectsToAllPlayers,
    BeginOdBreak = XChar8300._BeginOdBreak,
    PollOdBreakStartAction = XChar8300._PollOdBreakStartAction,
    ApplyOdBreakExitEffects = XChar8300._ApplyOdBreakExitEffects,
    BeginDeadFightPrepare = XChar8300._BeginDeadFightPrepare,
    PollDeadFightTaskDelay = XChar8300._PollDeadFightTaskDelay,
    FinishDeadFightPrepare = XChar8300._FinishDeadFightPrepare,
    CreateDeadFightPrison = XChar8300._CreateDeadFightPrison,
    ActivateDeadFightPrison = XChar8300._ActivateDeadFightPrison,
    ArmDeadFightPrison = XChar8300._ArmDeadFightPrison,
    PulseDeadFightPrison = XChar8300._PulseDeadFightPrison,
    FinishArmDeadFightPrison = XChar8300._FinishArmDeadFightPrison,
    PollDeadFightTarget = XChar8300._PollDeadFightTarget,
    CastDeadFightTargetAction = XChar8300._CastDeadFightTargetAction,
    PollDeadFightTargetAction = XChar8300._PollDeadFightTargetAction,
    PollDeadFightResult = XChar8300._PollDeadFightResult,
    CompleteDeadFightSuccess = XChar8300._CompleteDeadFightSuccess,
    CompleteDeadFightFailure = XChar8300._CompleteDeadFightFailure,
    BeginDeadFightFailureLaser = XChar8300._BeginDeadFightFailureLaser,
    ApplyDeadFightFailureLaserPlayerEffects = XChar8300._ApplyDeadFightFailureLaserPlayerEffects,
    BeginRageLaser = XChar8300._BeginRageLaser,
    ApplyRageLaserPlayerEffects = XChar8300._ApplyRageLaserPlayerEffects,
    FinishDeadFightFailure = XChar8300._FinishDeadFightFailure,
    FinishDeadFightPenaltyBranch = XChar8300._FinishDeadFightPenaltyBranch,
}

---状态树XLuaTask统一入口。
---调用链：状态树任务事件 -> 本函数按eventName查表 -> 处理函数 -> SetStateTreeTaskContext回报结果。
---@param npcUUID number
---@param contextId number
---@param eventName string
function XChar8300:StateTreeTask(npcUUID, contextId, eventName)
    -- StateTreeTask是Npc定向事件；再次校验UUID，防止其他实例的任务串入本脚本。
    if npcUUID ~= self._uuid then
        return
    end

    -- 高频Tick任务不逐帧打印日志，避免测试时刷屏；一次性Enter任务仍保留可追踪日志。
    local isPoll = eventName == "PollDeadFightTaskDelay"
        or eventName == "PollDeadFightTarget"
        or eventName == "PollDeadFightResult"
        or eventName == "PollOdBreakStartAction"
    if not isPoll then
        XLog.Warning("Char_8300执行状态树任务：" .. tostring(eventName)
            .. "，ContextId=" .. tostring(contextId))
    end

    local handler = STATE_TREE_TASK_HANDLERS[eventName]
    if handler then
        handler(self, contextId)
        return
    end

    -- 未配置处理器时必须显式Failed，静默return会让状态树永久卡在Running。
    XLog.Warning("Char_8300未实现的状态树任务：" .. tostring(eventName))
    self:_SetStateTreeTaskStatus(contextId, EStateTreeRunStatus.Failed)
end

return XChar8300
