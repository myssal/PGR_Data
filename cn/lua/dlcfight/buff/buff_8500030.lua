--v9
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500030 : XBuffBase
---@field _actionNoteKey integer
---@field _exitNoteKey integer
---@field _windowResultNoteKey integer
---@field _modern boolean
---@field _enabled boolean
---@field _started boolean
---@field _counterEventArgs table
---@field _detector number
---@field _armed boolean
---@field _retired boolean
---@field _nextAttempt number
---@field _attempts number
---@field _lastHit number
---@field _ordinaryHit boolean
---@field _window boolean
---@field _windowEnd number
---@field _phase integer
---@field _counterPending boolean
---@field _counterStarted boolean
---@field _nextPhaseTime number
---@field _windowOpenTime number
---@field _ending boolean
---@field _hitTargets number[]
---@field _readHit integer
---@field _writeHit integer
---@field _bodyHitUUID number
---@field _bodyHitTime number
local XBuffScript8500030 = XDlcScriptManager.RegBuffScript(8500030, "XBuffScript8500030", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COLOR = 2
local STATE_MARK_BUFF_ID = 1000527 -- 实际状态开始时添加、结束时移除，供怪物基类识别。
local BALL_ACTIVE = 2
local BALL_SLOT = 1
local START_ACTION = 8500030
local START_NOTE = 851099012
local ACTION_NOTE = 851099011
local EXIT_NOTE = 851099007
local HIT_EVENT = 851099030
local DETECTOR_TEMPLATE = 8500002
local DETECTOR_NOTE = 851099017
local NORMAL_EXIT_BUFF = 8500012
local WINDOW_RESULT_NOTE = 851099015
local DEADLINE_NOTE = 851099014
local START_DURATION = 8.0
local WINDOW_DURATION = 2.0
local WINDOW_DELAY = 0.5
local COUNTER_ACTION = 8500033
local HIT_COOLDOWN = 0.25
local DODGE_DISTANCE = 3.0
local COUNTER_DISTANCE = 1.0
local TIME_STOP_RANGE = 15.0
local TIME_STOP_MAGIC = 8510906

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8500030:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._started = false
    self._ending = false
    self._counterEventArgs = { Target = self._uuid, Launcher = 0, Operation = "" }
    self._detector = 0
    self._armed = false
    self._retired = false
    self._nextAttempt = 0
    self._attempts = 0
    self._lastHit = -9999
    self._ordinaryHit = false
    self._window = false
    self._windowEnd = 0
    self._phase = 0
    self._counterPending = false
    self._counterStarted = false
    self._nextPhaseTime = 0
    self._windowOpenTime = 0
    if self._enabled then
        self:RegisterLuaEvent(HIT_EVENT)
    end
    self._hitTargets = {}
    self._readHit = 1
    self._writeHit = 0
    self._bodyHitUUID = 0
    self._bodyHitTime = -1
end

function XBuffScript8500030:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 三状态Buff使用统一协议，不按怪物或状态树ID限制。
    self._modern = true
    self._enabled = true
    self._actionNoteKey = 99011
    self._exitNoteKey = 99007
    self._windowResultNoteKey = 99015
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    if self._modern then
        self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    end
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcRemoveBuff, self._uuid)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param actionId integer
---@param launcherUUID integer
---@param targetUUID integer
---@param targetSceneObjId integer
---@param isAbort boolean
function XBuffScript8500030:OnNpcCastActionAfterEvent(actionId, launcherUUID, targetUUID, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherUUID, targetUUID, targetSceneObjId, isAbort)
    if self._modern and self._started and launcherUUID == self._uuid and actionId == COUNTER_ACTION and self._counterPending then
        self._counterStarted = true
    end
    if not self._modern and self._enabled and launcherUUID == self._uuid and actionId == START_ACTION and self:HasActiveBall() then
        self:MarkStarted()
    end
end

---@param casterUUID integer
---@param targetUUID integer
---@param buffTableId integer
---@param buffKinds table
---@param buffUUID integer
function XBuffScript8500030:OnNpcRemoveBuffEvent(casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    if self._enabled and targetUUID == self._uuid and buffTableId == 8500010 then
        self:RetireDetector()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType integer
---@param eventArgs table
function XBuffScript8500030:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
    if eventType ~= HIT_EVENT or not self._enabled or eventArgs.Target ~= self._uuid
        or not self._started or not self:HasActiveBall() or not self._proxy:CheckBuffByKind(self._uuid, 8500030) then
        return
    end
    if eventArgs.Operation ~= "Hit" then
        return
    end
    local now = self._proxy:GetFightTime()
    if self._modern then
        self:UpdateState(now)
        if self._window and self._bodyHitTime < 0 and now < self._windowEnd then
            self._bodyHitTime = now
            self._bodyHitUUID = eventArgs.Launcher
        elseif self._ordinaryHit and now - self._lastHit >= HIT_COOLDOWN then
            self._lastHit = now
            -- 每次有效受击直接处理位移、朝向和烟雾，不再等待树的受击任务。
            self._nextPhaseTime = self._nextPhaseTime - 1
            self:MoveLeft(self._uuid, DODGE_DISTANCE, eventArgs.Launcher)
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500524, 0)
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500525, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8500524, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8500525, 1)
        end
        return
    end
    if self._window then
        if self._bodyHitTime < 0 and now <= self._windowEnd then
            self._bodyHitTime = now
            self._bodyHitUUID = eventArgs.Launcher
            self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 1)
        end
    elseif self._ordinaryHit then
        self:OnRegularHit(eventArgs.Launcher)
    end
end

---@param npcUUID integer
---@param contextId integer
---@param eventName string
function XBuffScript8500030:StateTreeTask(npcUUID, contextId, eventName)
    Base.StateTreeTask(self, npcUUID, contextId, eventName)
    if not self._enabled or npcUUID ~= self._uuid then
        return
    end
    if self._modern then
        if eventName == "MobsBlueEnter" then
            self:BeginState()
        elseif eventName == "MobsBlueEnd" then
            self:EndState()
        end
        return
    end
    if (eventName == "MobsBlueArm" or eventName == "8510BlueArm") then
        self._armed = true
        self._ordinaryHit = true
        self:UpdateDetector(self._proxy:GetFightTime())
    elseif (eventName == "MobsBlueHit" or eventName == "8510BlueHit") then
        self:PlayRegularHit()
    elseif (eventName == "MobsBlueLight" or eventName == "8510BlueLight") then
        self._ordinaryHit = false
    elseif (eventName == "MobsBlueWindow" or eventName == "8510BlueWindow") then
        self:OpenWindow()
        self._bodyHitTime = -1
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510904, 0)
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
    elseif (eventName == "MobsBlueWindowTick" or eventName == "8510BlueWindowTick") then
        self:TryWindowHit()
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Running)
    elseif (eventName == "MobsBlueSkill" or eventName == "8510BlueSkill") then
        self._ordinaryHit = false
        self._window = false
        self._bodyHitTime = -1
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510904, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500046, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500524, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500525, 0)
    end
end

---@param dt number
function XBuffScript8500030:Update(dt)
    Base.Update(self, dt)
    if not self._enabled or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 每轮起手只确认一次，直接读取当前球槽。
    if not self._modern and not self._started and self:HasActiveBall() then
        local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasAction and actionId == START_ACTION then
            self:MarkStarted()
        end
    end
    local now = self._proxy:GetFightTime()
    if self._modern and self._started and not self._retired then
        self:UpdateState(now)
    end
    if self._started and self._armed and not self._retired then
        self:UpdateDetector(now)
    end
end

function XBuffScript8500030:Terminate()
    if self._enabled then
        if self._modern then
            self:EndState()
        else
            self:RetireDetector()
            if self._started and self._proxy:CheckNpc(self._uuid) then
                self._started = false
                self._proxy:RemoveBuffByKindAndCount(self._uuid, STATE_MARK_BUFF_ID, 0)
            end
        end
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean
function XBuffScript8500030:HasActiveBall()
    local ball = self._proxy:GetBallSlotContext(BALL_SLOT, self._uuid)
    return ball.Color == COLOR and ball.State == BALL_ACTIVE
end

function XBuffScript8500030:MarkStarted()
    if self._started or self._proxy:GetNpcNoteInt(self._uuid, self._exitNoteKey) == 1 then
        return
    end
    self._started = true
    local now = self._proxy:GetFightTime()
    self._proxy:SetNpcNoteFloat(self._uuid, START_NOTE, now)
    self._proxy:SetNpcNoteInt(self._uuid, self._actionNoteKey, START_ACTION)
    self._proxy:SetNpcNoteFloat(self._uuid, DEADLINE_NOTE, now + START_DURATION)
    self._proxy:ApplyMagic(self._uuid, self._uuid, STATE_MARK_BUFF_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510903, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510904, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500033, 1)
end

---@param now number
function XBuffScript8500030:UpdateDetector(now)
    if not self._started or self._retired or not self._modern and self._proxy:GetNpcNoteInt(self._uuid, self._exitNoteKey) == 1 then
        return
    end
    if self._detector ~= 0 then
        local found, template = self._proxy:MissileUUIDToTemplateId(self._detector)
        if found and template == DETECTOR_TEMPLATE then
            local x, y, z = self._proxy:TransformPointByActorOptimise(self._uuid, 0, 1, 0)
            self._proxy:SetMissilePositionOptimise(self._detector, x, y, z)
            return
        end
        self._detector = 0
        self._proxy:SetNpcNoteInt(self._uuid, DETECTOR_NOTE, 0)
    end
    if now < self._nextAttempt then
        return
    end
    self._nextAttempt = now + 0.1
    local ok, uuid = self._proxy:LaunchMissile(self._uuid, self._uuid, 8500001, DETECTOR_TEMPLATE, 1)
    if ok and uuid and uuid ~= 0 then
        self._detector = uuid
        self._attempts = 0
        self._proxy:SetNpcNoteInt(self._uuid, DETECTOR_NOTE, uuid)
        return
    end
    self._attempts = self._attempts + 1
    if self._attempts >= 10 then
        self:RetireDetector()
        XLog.Error("三状态检测弹创建失败", DETECTOR_TEMPLATE, self._uuid)
        self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_EXIT_BUFF, 1)
    end
end

function XBuffScript8500030:RetireDetector()
    if self._retired then
        return
    end
    self._retired = true
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:SetNpcNoteInt(self._uuid, DETECTOR_NOTE, 0)
    end
    if self._detector ~= 0 then
        local detector = self._detector
        self._detector = 0
        self._proxy:DestroyMissileByUUID(detector)
    end
end

function XBuffScript8500030:OpenWindow()
    self._ordinaryHit = false
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 0)
    self._window = true
    self._windowEnd = self._proxy:GetFightTime() + WINDOW_DURATION
end

---@param launcher integer
function XBuffScript8500030:OnRegularHit(launcher)
    local now = self._proxy:GetFightTime()
    if now - self._lastHit < HIT_COOLDOWN then
        return
    end
    local deadline = self._proxy:GetNpcNoteFloat(self._uuid, DEADLINE_NOTE)
    if now >= deadline then
        return
    end
    self._lastHit = now
    self._proxy:SetNpcNoteFloat(self._uuid, DEADLINE_NOTE, deadline - 1)
    local pending = self._proxy:GetNpcNoteInt(self._uuid, self._windowResultNoteKey)
    self._writeHit = self._writeHit + 1
    self._hitTargets[self._writeHit] = launcher
    -- 负数只用于普通闪避受击。超算窗口沿用 0/1/2/3，不共用候选队列。
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, pending - 1)
end

function XBuffScript8500030:PlayRegularHit()
    if self._readHit > self._writeHit then
        return
    end
    local launcher = self._hitTargets[self._readHit]
    self._hitTargets[self._readHit] = nil
    self._readHit = self._readHit + 1
    local pending = self._proxy:GetNpcNoteInt(self._uuid, self._windowResultNoteKey)
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, pending + 1)
    self:MoveLeft(self._uuid, DODGE_DISTANCE, launcher)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500524, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500525, 0)
end

---@param referenceUUID integer
---@param distance number
---@param launcherUUID integer
function XBuffScript8500030:MoveLeft(referenceUUID, distance, launcherUUID)
    local x, _, z = self._proxy:TransformPointByActorOptimise(referenceUUID, -distance, 0, 0)
    local _, y = self._proxy:GetNpcPositionOptimise(self._uuid)
    self._proxy:SetNpcPositionOptimise(self._uuid, x, y, z, false)
    self._proxy:TeleportResetNpcOnGround(self._uuid)
    if launcherUUID ~= 0 and self._proxy:CheckNpc(launcherUUID) then
        local lookX, lookY, lookZ = self._proxy:GetNpcPositionOptimise(launcherUUID)
        self._proxy:LookAtPositionImmediatelyOptimise(self._uuid, lookX, lookY, lookZ)
    end
end

function XBuffScript8500030:TryWindowHit()
    if not self._window or self._bodyHitTime < 0 or self._proxy:GetFightTime() <= self._bodyHitTime
        or not self._proxy:CheckBuffByKind(self._uuid, 8500030)
        or self._proxy:GetNpcNoteInt(self._uuid, self._exitNoteKey) == 1
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit) then
        return
    end
    local attacker = self._bodyHitUUID
    self._window = false
    self._bodyHitTime = -1
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500033, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500033, 1)
    local all = self._proxy:GetNpcList()
    for _, uuid in pairs(all) do
        if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) and self._proxy:CalcNpcDistance(self._uuid, uuid) <= TIME_STOP_RANGE then
            self._proxy:ApplyMagic(self._uuid, uuid, TIME_STOP_MAGIC, 1)
        end
    end
    if self._proxy:CheckNpc(attacker) then
        -- 超算反击统一移动到目标左侧1米。
        self:MoveLeft(attacker, COUNTER_DISTANCE, attacker)
    end
    local args = self._counterEventArgs
    args.Launcher = attacker
    args.Operation = "BlueCounterReady"
    self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, HIT_EVENT, args)
    if self._proxy:CheckBuffByKind(self._uuid, 8500030) and self._proxy:GetNpcNoteInt(self._uuid, self._windowResultNoteKey) ~= 3 then
        self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 2)
    end
end

---@param skillActionId integer
---@param launcherId integer
---@param targetId integer
---@param targetSceneObjId integer
---@param isAbort boolean
function XBuffScript8500030:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if not self._modern or not self._started or launcherId ~= self._uuid or skillActionId ~= COUNTER_ACTION or not self._counterPending or not self._counterStarted then
        return
    end
    self._counterPending = false
    self._counterStarted = false
    if not isAbort then
        self:FinishWindow()
    end
end

function XBuffScript8500030:EndState()
    if self._ending then
        return
    end
    self._ending = true
    local started = self._started
    self._started = false
    self._armed = false
    self._ordinaryHit = false
    self._phase = 0
    self._window = false
    self._windowEnd = 0
    self._nextPhaseTime = 0
    self._counterPending = false
    self._counterStarted = false
    self:RetireDetector()
    if started and self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, STATE_MARK_BUFF_ID, 0)
        self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 0)
    end
end

function XBuffScript8500030:FinishWindow()
    if not self._started or self._phase == 4 then
        return
    end
    self._phase = 4
    self._ordinaryHit = false
    self._window = false
    self._counterPending = false
    self._counterStarted = false
    self._bodyHitTime = -1
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510904, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500046, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500524, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500525, 0)
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 1)
end

function XBuffScript8500030:BeginState()
    if self._started then
        return
    end
    self._ending = false
    self._started = true
    self._armed = true
    self._retired = false
    self._ordinaryHit = false
    self._phase = 1
    self._bodyHitTime = -1
    -- 起手动作由树播放；在0.5秒起手接续点进入Lua管理的8秒循环。
    self._nextPhaseTime = self._proxy:GetFightTime() + 0.5
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, STATE_MARK_BUFF_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510903, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510904, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500033, 1)
    self:UpdateDetector(self._proxy:GetFightTime())
end

---@param actionId integer
function XBuffScript8500030:PlayStateAction(actionId)
    self._proxy:AbortAction(self._uuid, true)
    if not self._started or not self:HasActiveBall() or self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit) then
        return
    end
    if not self._proxy:CastAction(self._uuid, actionId) then
        XLog.Error("蓝闪避阶段动作未启动", actionId, self._uuid)
    end
end

---@param now number
function XBuffScript8500030:UpdateState(now)
    if self._phase == 4 or self._counterPending or not self._started then
        return
    end
    if self._phase == 1 and now >= self._nextPhaseTime then
        self._phase = 2
        self._ordinaryHit = true
        self._nextPhaseTime = now + START_DURATION
        self:PlayStateAction(8500031)
    elseif self._phase == 2 and now >= self._nextPhaseTime then
        self._ordinaryHit = false
        self._phase = 3
        self._window = false
        self._windowOpenTime = now + WINDOW_DELAY
        self._windowEnd = self._windowOpenTime + WINDOW_DURATION
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500046, 1)
        self:PlayStateAction(8500034)
    elseif self._phase == 3 then
        if not self._window and now >= self._windowOpenTime and now < self._windowEnd then
            self._window = true
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510904, 0)
        end
        -- 命中发生在截止前的候选优先处理，允许下一帧跨过截止线。
        if self._bodyHitTime >= 0 and now > self._bodyHitTime then
            self:PlayCounter()
        elseif now >= self._windowEnd then
            self:FinishWindow()
        end
    end
end

function XBuffScript8500030:PlayCounter()
    local attacker = self._bodyHitUUID
    self._bodyHitTime = -1
    self._window = false
    self._counterPending = true
    self._windowOpenTime = self._windowEnd
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500033, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500033, 1)
    local all = self._proxy:GetNpcList()
    for _, uuid in pairs(all) do
        if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) and self._proxy:CalcNpcDistance(self._uuid, uuid) <= TIME_STOP_RANGE then
            self._proxy:ApplyMagic(self._uuid, uuid, TIME_STOP_MAGIC, 1)
        end
    end
    if self._proxy:CheckNpc(attacker) then
        self:MoveLeft(attacker, COUNTER_DISTANCE, attacker)
    end
    self._proxy:AbortAction(self._uuid, true)
    local played = false
    if self._started and self:HasActiveBall() and not self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit) then
        played = self._proxy:CastAction(self._uuid, COUNTER_ACTION)
    end
    if not played then
        self._counterPending = false
        self._counterStarted = false
        XLog.Error("蓝闪避超算反击未启动", COUNTER_ACTION, self._uuid)
    end
end

return XBuffScript8500030
