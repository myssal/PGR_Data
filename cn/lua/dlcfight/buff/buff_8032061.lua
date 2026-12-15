--v10
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032061 : XBuffBase
---@field _elapsed number 本实例经过时间
---@field _nextTrackingTime number 下次追踪预警时间
---@field _nextRandomTime number 下次场地随机预警时间
---@field _gapElapsed number 动作间空档时间
---@field _centerX number 二阶段场地中央世界X
---@field _centerZ number 二阶段场地中央世界Z
---@field _probeY number 地面射线起点高度
---@field _missileLevel number 子弹等级
---@field _slotCount number 尚有预警或落雷的槽位数
---@field _warningUUIDs table<number, number>|false 实例独有的预警UUID
---@field _warningEndTimes table<number, number>|false 预警移除时间
---@field _damageTimes table<number, number>|false 落雷生成时间
---@field _damageMissileIds table<number, number>|false 待生成的落雷模板ID
---@field _posXs table<number, number>|false 锁定点位世界X
---@field _posYs table<number, number>|false 锁定点位世界Y
---@field _posZs table<number, number>|false 锁定点位世界Z
---@field _isFinisher boolean 是否为End终结阶段
---@field _enabled boolean 是否执行落雷
---@field _stopped boolean 是否因打断或切换动作停止
local BuffScript = XDlcScriptManager.RegBuffScript(8032061, "XBuffScript8032061", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Error = XLog.Error
local format = string.format
local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local START_SKILL_ID = 8032031
local LOOP_SKILL_ID = 8032032
local END_SKILL_ID = 8032033
local FINISHER_BUFF_ID = 8032062
local LAUNCH_ID = 8032002
-- 固定阵列沿用8032000的2500伤害；追踪、随机及周边雷使用独立5000伤害模板。
local SMALL_MISSILE_ID = 8032079
local LARGE_MISSILE_ID = 8032001
local SHORT_WARNING_ID = 8032060
local LONG_WARNING_ID = 8032061
local LARGE_WARNING_ID = 8032062
local RING_WARNING_ID = 8032063
-- 按100108二阶段地面区域90000004居中；Boss出生点不代表战斗区域中心。
local CENTER_X = 1683.29
local CENTER_Y = 507.44
local CENTER_Z = 1696.40
-- 大雷电独立使用指定世界坐标，保留其他小雷电原有点位及贴地规则。
local LARGE_CENTER_X = 1679.66
local LARGE_CENTER_Y = 507.5902
local LARGE_CENTER_Z = 1683.07
-- 保留13米随机点半径及3米小雷电判定；场景空气墙仍由关卡配置管理。
local FIELD_RADIUS = 13
-- 追踪雷每1.5秒一轮，随机雷每两轮一次，保留受击恢复后的脱身间隔。
local TRACKING_INTERVAL = 1.5
local TRACKING_WARNING_DURATION = 0.55
local RANDOM_INTERVAL = TRACKING_INTERVAL * 2
local RANDOM_COUNT = 2
local RANDOM_WARNING_DURATION = 1.1
-- End第1秒生成8032001特效；其8032002子代在0.6秒后判伤。
local LARGE_EFFECT_TIME = 1
local LARGE_HIT_TIME = 1.6
local RING_COUNT = 8
-- 中央判伤后开始依次落雷；首道与后续每道均间隔0.15秒。
local RING_INTERVAL = 0.15
local RING_MIN_RADIUS = 11
local RING_MAX_RADIUS = 13
local RING_ANGLE_JITTER = 0.2
local TWO_PI = math.pi * 2
local ACTION_GAP_LIMIT = 0.2
local GROUND_PROBE_HEIGHT = 8
local GROUND_RAY_DISTANCE = 30
-- 地面射线未命中或服务端不支持时，使用二阶段场地参考高度。
local SERVER_GROUND_Y = CENTER_Y
local GROUND_OFFSET_Y = 0.05

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function BuffScript:Ctor()
    -- 独立实例保存尚未结算的点位，跨帧原地复用，不共享不同Boss的雷电。
    self._warningUUIDs = {}
    self._warningEndTimes = {}
    self._damageTimes = {}
    self._damageMissileIds = {}
    self._posXs = {}
    self._posYs = {}
    self._posZs = {}
    self._elapsed = 0
    self._nextTrackingTime = 0
    self._nextRandomTime = 0
    self._gapElapsed = 0
    self._centerX = 0
    self._centerZ = 0
    self._probeY = 0
    self._missileLevel = 1
    self._slotCount = 0
    self._isFinisher = false
    self._enabled = false
    self._stopped = false
end

---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:ClearWarnings()
    self._elapsed = 0
    self._gapElapsed = 0
    -- 长预警先出现，短预警晚0.55秒出现，两组尽量在同一轮落雷。
    self._nextTrackingTime = RANDOM_WARNING_DURATION - TRACKING_WARNING_DURATION
    self._nextRandomTime = RANDOM_INTERVAL
    self._isFinisher = self._buffId == FINISHER_BUFF_ID
    self._enabled = false
    self._stopped = true
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    if not proxy:GetMissileTemplateTags(SMALL_MISSILE_ID) or not proxy:GetMissileTemplateTags(LARGE_MISSILE_ID)
        or not proxy:GetMissileTemplateTags(SHORT_WARNING_ID) or not proxy:GetMissileTemplateTags(LONG_WARNING_ID)
        or not proxy:GetMissileTemplateTags(LARGE_WARNING_ID) or not proxy:GetMissileTemplateTags(RING_WARNING_ID) then
        Error("[Buff_8032061] 缺少落雷或预警子弹，请重载并保存导出8032子弹编辑器")
        return
    end
    self._centerX = CENTER_X
    self._centerZ = CENTER_Z
    self._probeY = CENTER_Y + GROUND_PROBE_HEIGHT
    self._missileLevel = proxy:GetBuffLevel()
    self._enabled = true
    self._stopped = false
    if self._isFinisher then
        self:BeginFinisher(isGainControl)
    else
        -- 接管端重新给足预警；不补发旧端未同步的待落雷队列。
        self:SpawnRandomWarnings()
    end
end

function BuffScript:InitEventCallBackRegister()
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function BuffScript:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not self._enabled then
        return
    end
    if self._isFinisher then
        if skillId == END_SKILL_ID then
            return
        end
    elseif skillId == START_SKILL_ID or skillId == LOOP_SKILL_ID then
        return
    end
    self._enabled = false
    self._stopped = true
    self:ClearWarnings()
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function BuffScript:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not self._enabled or not isAbort then
        return
    end
    -- 31/32同组切技也会把旧动作标为中断，不能在退出回调里清掉持续落雷。
    -- 由Update确认新动作：仍为31/32则保留计时和队列，其他动作立即停止。
    -- 没有当前动作时沿用0.2秒衔接宽限，暂停发射；超时再取消持续组。
    if self._isFinisher and skillId == END_SKILL_ID then
        self._enabled = false
        self._stopped = true
        self:ClearWarnings()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function BuffScript:Update(dt)
    Base.Update(self, dt)
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) then
        return
    end
    if self._stopped or proxy:IsNpcDead(npcUUID) then
        self._enabled = false
        self:ClearWarnings()
        proxy:RemoveBuff(npcUUID, self._buffId)
        return
    end
    if not self._enabled or dt <= 0 then
        return
    end
    local hasAction, actionId = proxy:TryGetCurrentAction(npcUUID)
    if not hasAction then
        -- 容许状态树31到32的短空档，但空档期间不生产新雷电。
        self._gapElapsed = self._gapElapsed + dt
        if self._gapElapsed > ACTION_GAP_LIMIT then
            self._enabled = false
            self._stopped = true
            self:ClearWarnings()
            proxy:RemoveBuff(npcUUID, self._buffId)
        end
        return
    end
    self._gapElapsed = 0
    if self._isFinisher and actionId ~= END_SKILL_ID
        or not self._isFinisher and actionId ~= START_SKILL_ID and actionId ~= LOOP_SKILL_ID then
        self._enabled = false
        self._stopped = true
        self:ClearWarnings()
        proxy:RemoveBuff(npcUUID, self._buffId)
        return
    end
    self._elapsed = self._elapsed + dt
    self:ResolveWarnings()
    if self._isFinisher then
        if self._slotCount == 0 then
            self._enabled = false
        end
        return
    end
    -- 卡帧不集中补发多轮雷电；随机长预警先行，重新对齐本轮追踪预警。
    if self._elapsed >= self._nextRandomTime then
        self:SpawnRandomWarnings()
        self._nextRandomTime = self._elapsed + RANDOM_INTERVAL
        self._nextTrackingTime = self._elapsed + RANDOM_WARNING_DURATION - TRACKING_WARNING_DURATION
    end
    if self._elapsed >= self._nextTrackingTime then
        self:SpawnTrackingWarning()
        self._nextTrackingTime = self._elapsed + TRACKING_INTERVAL
    end
end

function BuffScript:CancelControl()
    self._enabled = false
    Base.CancelControl(self)
end

function BuffScript:Terminate()
    self._enabled = false
    self:ClearWarnings()
    self._warningUUIDs = false
    self._warningEndTimes = false
    self._damageTimes = false
    self._damageMissileIds = false
    self._posXs = false
    self._posYs = false
    self._posZs = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function BuffScript:SpawnTrackingWarning()
    local proxy = self._proxy
    local targetUUID = proxy:GetFightTargetId(self._uuid)
    if targetUUID == 0 or not proxy:CheckNpc(targetUUID) or not proxy:IsPlayerNpc(targetUUID) or proxy:IsNpcDead(targetUUID) then
        targetUUID = proxy:GetLocalPlayerNpcId()
    end
    if targetUUID == 0 or not proxy:CheckNpc(targetUUID) or proxy:IsNpcDead(targetUUID) then
        return
    end
    -- 中间的Y返回值仅占位；落点高度由场地地面射线确定。
    local posX, posY, posZ = proxy:GetNpcPositionOptimise(targetUUID)
    -- 将本轮尚未结算的随机雷对齐到追踪雷实际落下时间，避免一帧偏差形成交错受击。
    local hitTime = self._elapsed + TRACKING_WARNING_DURATION
    for index = 1, self._slotCount do
        if self._damageMissileIds[index] == SMALL_MISSILE_ID and self._damageTimes[index] > self._elapsed then
            self._damageTimes[index] = hitTime
            self._warningEndTimes[index] = hitTime
        end
    end
    -- 每次预警重新取玩家当前位置，出现预警后锁点，不让伤害追着移动预警跑。
    self:QueueWarning(SHORT_WARNING_ID, SMALL_MISSILE_ID, posX, posZ, TRACKING_WARNING_DURATION, TRACKING_WARNING_DURATION)
end

function BuffScript:SpawnRandomWarnings()
    local proxy = self._proxy
    for index = 1, RANDOM_COUNT do
        local angle = proxy:RandomFloat(0, TWO_PI)
        local radius = sqrt(proxy:RandomFloat(0, FIELD_RADIUS * FIELD_RADIUS))
        self:QueueWarning(LONG_WARNING_ID, SMALL_MISSILE_ID, self._centerX + cos(angle) * radius, self._centerZ + sin(angle) * radius, RANDOM_WARNING_DURATION, RANDOM_WARNING_DURATION)
    end
end

---@param isGainControl boolean
---@return nil
function BuffScript:BeginFinisher(isGainControl)
    local actionElapsed = 0
    if isGainControl then
        local hasAction, currentElapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
        if not hasAction or not self._proxy:CheckNpcCurrentAction(self._uuid, END_SKILL_ID) then
            self._enabled = false
            self._stopped = true
            return
        end
        actionElapsed = currentElapsed
    end
    if actionElapsed < LARGE_EFFECT_TIME then
        self:QueueWarning(LARGE_WARNING_ID, LARGE_MISSILE_ID, LARGE_CENTER_X, LARGE_CENTER_Z, LARGE_HIT_TIME - actionElapsed, LARGE_EFFECT_TIME - actionElapsed)
    end
    if actionElapsed >= LARGE_HIT_TIME + RING_COUNT * RING_INTERVAL then
        self._enabled = false
        return
    end
    -- 周围8个分散随机点逐个落下；接管时跳过已到期或无法给足预警的点，不集中补发。
    local proxy = self._proxy
    for index = 1, RING_COUNT do
        local duration = LARGE_HIT_TIME + index * RING_INTERVAL - actionElapsed
        if not isGainControl or duration >= TRACKING_WARNING_DURATION then
            local angle = (index - 1) * TWO_PI / RING_COUNT + proxy:RandomFloat(-RING_ANGLE_JITTER, RING_ANGLE_JITTER)
            local radius = sqrt(proxy:RandomFloat(RING_MIN_RADIUS * RING_MIN_RADIUS, RING_MAX_RADIUS * RING_MAX_RADIUS))
            self:QueueWarning(RING_WARNING_ID, SMALL_MISSILE_ID, self._centerX + cos(angle) * radius, self._centerZ + sin(angle) * radius, duration, duration)
        end
    end
end

---@param warningId number
---@param damageId number
---@param posX number
---@param posZ number
---@param warningDuration number
---@param damageDelay number
function BuffScript:QueueWarning(warningId, damageId, posX, posZ, warningDuration, damageDelay)
    local proxy = self._proxy
    -- 大雷电预警和本体使用同一完整世界坐标，不让地面射线改写指定高度。
    local posY = LARGE_CENTER_Y
    if damageId ~= LARGE_MISSILE_ID then
        local probeY = self._probeY
        local found, distance = proxy:GetGroundDistOptimise(posX, probeY, posZ, GROUND_RAY_DISTANCE)
        posY = SERVER_GROUND_Y + GROUND_OFFSET_Y
        if found then
            posY = probeY - distance + GROUND_OFFSET_Y
        end
    end
    local success, missileUUID = proxy:LaunchMissileFromPosToPosOptimise(self._uuid, LAUNCH_ID, warningId, posX, posY, posZ, posX, posY, posZ + 1, self._missileLevel)
    if not success then
        Error(format("[Buff_8032061] 预警子弹%d生成失败，取消对应落雷", warningId))
        return
    end
    local index = self._slotCount + 1
    self._slotCount = index
    self._warningUUIDs[index] = missileUUID
    self._warningEndTimes[index] = self._elapsed + warningDuration
    self._damageTimes[index] = self._elapsed + damageDelay
    self._damageMissileIds[index] = damageId
    self._posXs[index] = posX
    self._posYs[index] = posY
    self._posZs[index] = posZ
end

---@return nil
function BuffScript:ResolveWarnings()
    local proxy = self._proxy
    local elapsed = self._elapsed
    local warningUUIDs = self._warningUUIDs
    local warningEndTimes = self._warningEndTimes
    local damageTimes = self._damageTimes
    local damageMissileIds = self._damageMissileIds
    local posXs = self._posXs
    local posYs = self._posYs
    local posZs = self._posZs
    -- 清理队列会交换槽位，按计划时间选最早的一道；终结小雷每帧最多发射一道。
    local nextRingIndex = 0
    if self._isFinisher then
        for index = 1, self._slotCount do
            if damageMissileIds[index] == SMALL_MISSILE_ID and elapsed >= damageTimes[index]
                and (nextRingIndex == 0 or damageTimes[index] < damageTimes[nextRingIndex]) then
                nextRingIndex = index
            end
        end
    end
    for index = 1, self._slotCount do
        local damageId = damageMissileIds[index]
        if damageId > 0 and elapsed >= damageTimes[index]
            and (not self._isFinisher or damageId ~= SMALL_MISSILE_ID or index == nextRingIndex) then
            local posX = posXs[index]
            local posY = posYs[index]
            local posZ = posZs[index]
            local success = proxy:LaunchMissileFromPosToPosOptimise(self._uuid, LAUNCH_ID, damageId, posX, posY, posZ, posX, posY, posZ + 1, self._missileLevel)
            if not success then
                Error(format("[Buff_8032061] 落雷子弹%d生成失败，发射ID%d", damageId, LAUNCH_ID))
            end
            damageMissileIds[index] = 0
            if damageId == LARGE_MISSILE_ID then
                -- 卡帧后以大雷电实际出生时间加0.6秒重排判伤，预警不会提前撤掉。
                local actualHitTime = elapsed + LARGE_HIT_TIME - LARGE_EFFECT_TIME
                local hitDelay = elapsed - damageTimes[index]
                warningEndTimes[index] = actualHitTime
                for ringIndex = 1, self._slotCount do
                    if damageMissileIds[ringIndex] == SMALL_MISSILE_ID then
                        damageTimes[ringIndex] = damageTimes[ringIndex] + hitDelay
                        warningEndTimes[ringIndex] = warningEndTimes[ringIndex] + hitDelay
                    end
                end
            elseif self._isFinisher and damageId == SMALL_MISSILE_ID then
                -- 卡帧导致本次落雷变晚时，后续点同步顺延，保留间隔及对应预警。
                local ringDelay = elapsed - damageTimes[index]
                for ringIndex = 1, self._slotCount do
                    if damageMissileIds[ringIndex] == SMALL_MISSILE_ID then
                        damageTimes[ringIndex] = damageTimes[ringIndex] + ringDelay
                        warningEndTimes[ringIndex] = warningEndTimes[ringIndex] + ringDelay
                    end
                end
            end
        end
    end
    for index = self._slotCount, 1, -1 do
        if warningUUIDs[index] > 0 and elapsed >= warningEndTimes[index] then
            proxy:DestroyMissileByUUID(warningUUIDs[index])
            warningUUIDs[index] = 0
        end
        if warningUUIDs[index] == 0 and damageMissileIds[index] == 0 then
            local last = self._slotCount
            warningUUIDs[index] = warningUUIDs[last]
            warningEndTimes[index] = warningEndTimes[last]
            damageTimes[index] = damageTimes[last]
            damageMissileIds[index] = damageMissileIds[last]
            posXs[index] = posXs[last]
            posYs[index] = posYs[last]
            posZs[index] = posZs[last]
            warningUUIDs[last] = nil
            warningEndTimes[last] = nil
            damageTimes[last] = nil
            damageMissileIds[last] = nil
            posXs[last] = nil
            posYs[last] = nil
            posZs[last] = nil
            self._slotCount = last - 1
        end
    end
end

function BuffScript:ClearWarnings()
    local warningUUIDs = self._warningUUIDs
    for index = self._slotCount, 1, -1 do
        if warningUUIDs[index] > 0 then
            self._proxy:DestroyMissileByUUID(warningUUIDs[index])
        end
        warningUUIDs[index] = nil
        self._warningEndTimes[index] = nil
        self._damageTimes[index] = nil
        self._damageMissileIds[index] = nil
        self._posXs[index] = nil
        self._posYs[index] = nil
        self._posZs[index] = nil
    end
    self._slotCount = 0
end

return BuffScript
