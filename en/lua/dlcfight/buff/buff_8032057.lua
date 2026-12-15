--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032057 : XBuffBase
---@field _enabled boolean 当前控制端是否继续检查演出与危险区域
---@field _hazardsEnabled boolean 火车警戒和伤害子弹配置是否可用
---@field _playId integer 当前演出实例ID；-1表示尚未读取
---@field _lastTriggeredPlayId integer 已成功避让的演出实例ID；每次演出最多成功跳转一次
---@field _lastJumpError EStateTreeForceEnterResult|false 上次跳转错误，避免逐帧刷屏
---@field _lastLaunchError integer 上次发射失败的子弹ID；0表示无错误
---@field _warningUUID integer 本次火车警戒子弹UUID；0表示没有待清理的警戒
---@field _warningTime number 本次实际警戒出现的演出时间；-1表示尚未出现
---@field _damageTriggered boolean 本次演出是否已发射伤害或已错过伤害窗口
---@field _missileLevel integer 子弹等级
local BuffScript = XDlcScriptManager.RegBuffScript(8032057, "XBuffScript8032057", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug
local Success = CS.StatusSyncFight.EStateTreeForceEnterResult.Success
local Busy = CS.StatusSyncFight.EStateTreeForceEnterResult.Busy

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DRAMA_NAME = "7_0_Boss_2_3"
local TRIGGER_TIME = 11
local TARGET_STATE_ID = "803200123"
local LAUNCH_ID = 8032002
local WARNING_MISSILE_ID = 8032066
local DAMAGE_MISSILE_ID = 8032067
-- 火车动画从17.033333秒开始，播放倍率1.18840575；车体边界曲线采样约19.35～19.80秒接触平台。
local DAMAGE_TIME = 19.35
local WARNING_LEAD_TIME = 2
local WARNING_TIME = DAMAGE_TIME - WARNING_LEAD_TIME
local DAMAGE_WINDOW_END = DAMAGE_TIME + 0.6
-- 平台圆形与火车通道的交集；保留之前避让区域的坐标和宽度，不修改关卡场景。
local PLATFORM_CENTER_X = 1682.135
local PLATFORM_CENTER_Z = 1695.30
local PLATFORM_RADIUS_SQUARED = 19 * 19
local TRAIN_ANCHOR_X = 1729.903
local TRAIN_ANCHOR_Z = 1643.599
local TRAIN_DIRECTION_X = -0.7487366911
local TRAIN_DIRECTION_Z = 0.6628675338
local TRAIN_HALF_WIDTH = 5
local TRAIN_DIRECTION_LENGTH_SQUARED = TRAIN_DIRECTION_X * TRAIN_DIRECTION_X + TRAIN_DIRECTION_Z * TRAIN_DIRECTION_Z
local PLATFORM_LATERAL_DISTANCE = (PLATFORM_CENTER_X - TRAIN_ANCHOR_X) * TRAIN_DIRECTION_Z - (PLATFORM_CENTER_Z - TRAIN_ANCHOR_Z) * TRAIN_DIRECTION_X
-- 警戒与伤害共用固定原点、朝向；10×36米长条覆盖通道穿过平台的部分，平台外角落没有可站立区域。
local HAZARD_CENTER_X = PLATFORM_CENTER_X - PLATFORM_LATERAL_DISTANCE * TRAIN_DIRECTION_Z / TRAIN_DIRECTION_LENGTH_SQUARED
local HAZARD_CENTER_Y = 507.49
local HAZARD_CENTER_Z = PLATFORM_CENTER_Z + PLATFORM_LATERAL_DISTANCE * TRAIN_DIRECTION_X / TRAIN_DIRECTION_LENGTH_SQUARED

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function BuffScript:Ctor(proxy)
    self._enabled = false
    self._hazardsEnabled = false
    self._playId = -1
    self._lastTriggeredPlayId = -1
    self._lastJumpError = false
    self._lastLaunchError = 0
    self._warningUUID = 0
    self._warningTime = -1
    self._damageTriggered = false
    self._missileLevel = 1
end

---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._enabled = false
    self._hazardsEnabled = false
    -- 演出实例仅在客户端可查询；Buff更新本身由XBuff限制为持有者主控端。
    if not XMain.IsClient then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    self:ResetDrama(-1)
    self._missileLevel = proxy:GetBuffLevel()
    self._hazardsEnabled = proxy:GetMissileTemplateTags(WARNING_MISSILE_ID) ~= nil and proxy:GetMissileTemplateTags(DAMAGE_MISSILE_ID) ~= nil
    if not self._hazardsEnabled then
        XLog.Error("[Buff_8032057] 缺少8032066警戒或8032067伤害子弹；本次只执行火车避让，请重载8032子弹包")
    end
    proxy:RegisterEvent(EWorldEvent.DramaBegin)
    self._enabled = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._enabled then
        return
    end
    local proxy = self._proxy
    local dramaManager = proxy.Level.Fight.DramaManager
    if not dramaManager then
        return
    end
    local drama = dramaManager:GetRunningDrama(DRAMA_NAME)
    if not drama or drama.IsFinished then
        self:ClearTrainWarning()
        return
    end
    if not drama.Playing then
        return
    end
    local playId = drama.PlayArgs.PlayId
    if self._playId ~= playId then
        self:ResetDrama(playId)
    end
    local elapsedTime = drama.ElapsedTime
    -- 火车子弹按演出时间独立推进；成功避让之后仍需要继续生成警戒与伤害。
    self:UpdateTrainHazard(elapsedTime)
    if not self._enabled or elapsedTime < TRIGGER_TIME or self._lastTriggeredPlayId == playId then
        return
    end
    local posX, posY, posZ = proxy:GetNpcPositionOptimise(self._uuid)
    if not self:IsInTrainArea(posX, posZ) then
        return
    end
    local npc = proxy.Level:GetActor(self._uuid)
    local stateTree = npc.StateTreeComponent
    -- 不擅自恢复由其它逻辑暂停的树；树恢复运行后继续检查条件。
    if not stateTree or not stateTree.IsRunning then
        return
    end
    local executor = stateTree.Executor
    local context = executor.Context
    local activePath = context.ActivePath
    local states = context.Tree.States
    for i = 0, activePath.Count - 1 do
        if states[activePath[i]].Id == TARGET_STATE_ID then
            return
        end
    end
    local result = executor:ForceEnterState(TARGET_STATE_ID)
    -- 新状态任务可能移除当前Buff；返回后不再使用已结束的Buff代理。
    if not self._enabled then
        return
    end
    if result == Success then
        self._lastTriggeredPlayId = playId
        self._lastJumpError = false
        if IsDebug then
            XLog.Debug(string.format("[Buff_8032057] 演出%s达到%.3f秒，持有者%d位于火车区域(%.3f, %.3f, %.3f)，已进入状态%s", DRAMA_NAME, elapsedTime, self._uuid, posX, posY, posZ, TARGET_STATE_ID))
        end
    elseif result ~= Busy and self._lastJumpError ~= result then
        self._lastJumpError = result
        XLog.Error(string.format("[Buff_8032057] 持有者%d强制进入状态%s失败，结果%s；请检查状态树导出和目标状态的技能任务", self._uuid, TARGET_STATE_ID, tostring(result)))
    end
end

---@param eventType EWorldEvent
---@param eventArgs table
function BuffScript:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if self._enabled and eventType == EWorldEvent.DramaBegin and eventArgs.DramaName == DRAMA_NAME then
        -- PlayId是本次播放的临时编号；新的演出重新检查，避免永久标记阻止重播和存读档后避让。
        self:ResetDrama(-1)
    end
end

function BuffScript:CancelControl()
    self._enabled = false
    -- 旧控制端停止更新；子弹控制权随引擎迁移，不由旧端销毁。
    Base.CancelControl(self)
end

function BuffScript:Terminate()
    self._enabled = false
    self:ClearTrainWarning()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param playId integer
function BuffScript:ResetDrama(playId)
    self:ClearTrainWarning()
    self._playId = playId
    self._lastTriggeredPlayId = -1
    self._lastJumpError = false
    self._lastLaunchError = 0
    self._warningTime = -1
    self._damageTriggered = false
end

function BuffScript:ClearTrainWarning()
    local missileUUID = self._warningUUID
    if missileUUID > 0 then
        self._warningUUID = 0
        self._proxy:DestroyMissileByUUID(missileUUID)
    end
end

---@param elapsedTime number
function BuffScript:UpdateTrainHazard(elapsedTime)
    if not self._hazardsEnabled or self._damageTriggered or elapsedTime < WARNING_TIME then
        return
    end
    if elapsedTime >= DAMAGE_WINDOW_END then
        self._damageTriggered = true
        self:ClearTrainWarning()
        return
    end
    if self._warningTime < 0 then
        -- 晚加入或时间跳跃已经错过预警窗口时，不补发没有完整2秒提醒的瞬间伤害。
        if elapsedTime >= DAMAGE_TIME then
            self._damageTriggered = true
            if IsDebug then
                XLog.Warning("[Buff_8032057] 已错过本次火车警戒窗口，跳过本轮伤害，避免无预警命中")
            end
            return
        end
        local success, missileUUID = self:SpawnTrainMissile(WARNING_MISSILE_ID)
        if not self._enabled then
            return
        end
        if success then
            self._warningUUID = missileUUID
            self._warningTime = elapsedTime
        end
        return
    end
    if elapsedTime < DAMAGE_TIME or elapsedTime < self._warningTime + WARNING_LEAD_TIME then
        return
    end
    local success = self:SpawnTrainMissile(DAMAGE_MISSILE_ID)
    if not self._enabled then
        return
    end
    if success then
        self._damageTriggered = true
        self:ClearTrainWarning()
        if IsDebug then
            XLog.Debug(string.format("[Buff_8032057] 火车伤害在演出%.3f秒生成，警戒提前%.3f秒，位置(%.3f, %.3f, %.3f)", elapsedTime, elapsedTime - self._warningTime, HAZARD_CENTER_X, HAZARD_CENTER_Y, HAZARD_CENTER_Z))
        end
    end
end

---@param missileId integer
---@return boolean success
---@return integer missileUUID
function BuffScript:SpawnTrainMissile(missileId)
    local success, missileUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, LAUNCH_ID, missileId, HAZARD_CENTER_X, HAZARD_CENTER_Y, HAZARD_CENTER_Z,
        HAZARD_CENTER_X + TRAIN_DIRECTION_X, HAZARD_CENTER_Y, HAZARD_CENTER_Z + TRAIN_DIRECTION_Z, self._missileLevel)
    if not self._enabled then
        return success, missileUUID
    end
    if success then
        self._lastLaunchError = 0
    elseif self._lastLaunchError ~= missileId then
        self._lastLaunchError = missileId
        XLog.Error(string.format("[Buff_8032057] 火车子弹%d生成失败，发射ID%d，持有者%d", missileId, LAUNCH_ID, self._uuid))
    end
    return success, missileUUID
end

---@param posX number
---@param posZ number
---@return boolean
function BuffScript:IsInTrainArea(posX, posZ)
    local platformX = posX - PLATFORM_CENTER_X
    local platformZ = posZ - PLATFORM_CENTER_Z
    if platformX * platformX + platformZ * platformZ > PLATFORM_RADIUS_SQUARED then
        return false
    end
    local trainX = posX - TRAIN_ANCHOR_X
    local trainZ = posZ - TRAIN_ANCHOR_Z
    local lateralDistance = trainX * TRAIN_DIRECTION_Z - trainZ * TRAIN_DIRECTION_X
    -- 水平投影判定，飞在平台上方的Boss也需避让；只取通道与平台的交集。
    return lateralDistance >= -TRAIN_HALF_WIDTH and lateralDistance <= TRAIN_HALF_WIDTH
end

return BuffScript
