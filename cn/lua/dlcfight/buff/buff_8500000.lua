--v9
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500000 : XBuffBase
---@field _actionNoteKey integer
---@field _exitNoteKey integer
---@field _windowResultNoteKey integer
---@field _modern boolean
---@field _presentationInCharacter boolean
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
local XBuffScript8500000 = XDlcScriptManager.RegBuffScript(8500000, "XBuffScript8500000", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COLOR = 1
local STATE_MARK_BUFF_ID = 1000528 -- 实际状态开始时添加、结束时移除，供怪物基类识别。
local BALL_ACTIVE = 2
local BALL_SLOT = 1
local START_ACTION = 8500000
local START_NOTE = 851099012
local ACTION_NOTE = 851099011
local EXIT_NOTE = 851099007
local HIT_EVENT = 851099030
local DETECTOR_TEMPLATE = 8500001
local DETECTOR_NOTE = 851099016
local NORMAL_EXIT_BUFF = 8500011
local WINDOW_RESULT_NOTE = 851099015
local DEADLINE_NOTE = 851099014
local START_DURATION = 8.0
local WINDOW_DURATION = 2.0
local WINDOW_DELAY = 0.4
local COUNTER_ACTION = 8500003
local HIT_COOLDOWN = 0.1

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8500000:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._started = false
    self._ending = false
    self._counterEventArgs = { Target = self._uuid, Launcher = 0, Operation = "", Played = false }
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
end

function XBuffScript8500000:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 三状态Buff使用统一协议，不按怪物或状态树ID限制。
    self._modern = true
    self._enabled = true
    self._presentationInCharacter = true -- 弹反动作和玩家反馈统一交给怪物自身Lua。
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
function XBuffScript8500000:OnNpcCastActionAfterEvent(actionId, launcherUUID, targetUUID, targetSceneObjId, isAbort)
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
function XBuffScript8500000:OnNpcRemoveBuffEvent(casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    if self._enabled and targetUUID == self._uuid and buffTableId == 8500010 then
        self:RetireDetector()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType integer
---@param eventArgs table
function XBuffScript8500000:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
    if eventType ~= HIT_EVENT or not self._enabled or eventArgs.Target ~= self._uuid
        or not self._started or not self:HasActiveBall() or not self._proxy:CheckBuffByKind(self._uuid, 8500000) then
        return
    end
    if self._modern then
        local now = self._proxy:GetFightTime()
        self:UpdateState(now)
        if eventArgs.Operation == "RedCounter" and self._window and now < self._windowEnd then
            self._window = false
            self._counterPending = true
            local played = false
            local args = self._counterEventArgs
            args.Launcher = eventArgs.Launcher
            args.Operation = "RedCounterReady"
            if self._presentationInCharacter then
                -- 现有Lua事件同步传递同一张表；怪物自身Lua回写播放结果，000仍维护窗口和动作完成判定。
                args.Played = false
                self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, HIT_EVENT, args)
                played = args.Played == true
            else
                -- 尚未迁移的共用单位保持原播放与通知顺序。
                self._proxy:AbortAction(self._uuid, true)
                if self._started and self:HasActiveBall() and not self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit) then
                    played = self._proxy:CastActionToTarget(self._uuid, COUNTER_ACTION, eventArgs.Launcher)
                end
                if played then
                    self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, HIT_EVENT, args)
                end
            end
            if not played then
                self._counterPending = false
                self._counterStarted = false
                XLog.Error("红格挡弹反动作未启动", COUNTER_ACTION, self._uuid)
            end
        elseif eventArgs.Operation == "Hit" and self._ordinaryHit and now - self._lastHit >= HIT_COOLDOWN then
            -- 普通受击只发标记；动作、特效和位移完全由状态树执行。
            self._lastHit = now
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8500018, 1)
        end
        return
    end
    if eventArgs.Operation == "RedCounter" then
        if self._window and self._proxy:GetFightTime() <= self._windowEnd then
            self._window = false
            self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 1)
            local args = self._counterEventArgs
            args.Launcher = eventArgs.Launcher
            args.Operation = "RedCounterReady"
            self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc, HIT_EVENT, args)
        end
    elseif eventArgs.Operation == "Hit" and self._ordinaryHit then
        self:OnRegularHit(eventArgs.Launcher)
    end
end

---@param npcUUID integer
---@param contextId integer
---@param eventName string
function XBuffScript8500000:StateTreeTask(npcUUID, contextId, eventName)
    Base.StateTreeTask(self, npcUUID, contextId, eventName)
    if not self._enabled or npcUUID ~= self._uuid then
        return
    end
    if self._modern then
        if eventName == "MobsRedEnter" then
            self:BeginState()
        elseif eventName == "MobsRedWindow" then
            self:BeginWindow()
        elseif eventName == "MobsRedEnd" then
            self:EndState()
        end
        return
    end
    if (eventName == "MobsRedArm" or eventName == "8510RedArm") then
        self._armed = true
        self._ordinaryHit = true
        self:UpdateDetector(self._proxy:GetFightTime())
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500521, 1)
    elseif (eventName == "MobsRedHit" or eventName == "8510RedHit") then
        local pending = self._proxy:GetNpcNoteInt(self._uuid, self._windowResultNoteKey)
        if pending < 0 then
            self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, pending + 1)
        end
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500522, 0)
    elseif (eventName == "MobsRedLight" or eventName == "8510RedLight") then
        self._ordinaryHit = false
    elseif (eventName == "MobsRedWindow" or eventName == "8510RedWindow") then
        self:OpenWindow()
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500521, 0)
    elseif (eventName == "MobsRedWindowClosed" or eventName == "8510RedWindowClosed") then
        self._window = false
    elseif (eventName == "MobsRedSkill" or eventName == "8510RedSkill") then
        self._ordinaryHit = false
        self._window = false
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500521, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510901, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510902, 0)
    end
end

---@param dt number
function XBuffScript8500000:Update(dt)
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

function XBuffScript8500000:Terminate()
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
function XBuffScript8500000:HasActiveBall()
    local ball = self._proxy:GetBallSlotContext(BALL_SLOT, self._uuid)
    return ball.Color == COLOR and ball.State == BALL_ACTIVE
end

function XBuffScript8500000:MarkStarted()
    if self._started or self._proxy:GetNpcNoteInt(self._uuid, self._exitNoteKey) == 1 then
        return
    end
    self._started = true
    local now = self._proxy:GetFightTime()
    self._proxy:SetNpcNoteFloat(self._uuid, START_NOTE, now)
    self._proxy:SetNpcNoteInt(self._uuid, self._actionNoteKey, START_ACTION)
    self._proxy:SetNpcNoteFloat(self._uuid, DEADLINE_NOTE, now + START_DURATION)
    self._proxy:ApplyMagic(self._uuid, self._uuid, STATE_MARK_BUFF_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500003, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510900, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510901, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510902, 1)
end

---@param now number
function XBuffScript8500000:UpdateDetector(now)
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

function XBuffScript8500000:RetireDetector()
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

function XBuffScript8500000:OpenWindow()
    self._ordinaryHit = false
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 0)
    self._window = true
    self._windowEnd = self._proxy:GetFightTime() + WINDOW_DURATION
end

---@param launcher integer
function XBuffScript8500000:OnRegularHit(launcher)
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
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, pending - 1)
    if launcher == 0 or not self._proxy:CheckNpc(launcher) then
        return
    end
    local x, y, z = self._proxy:GetNpcPositionOptimise(launcher)
    self._proxy:LookAtPositionImmediatelyOptimise(self._uuid, x, y, z)
    local selfX, selfY, selfZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local dx, dz = selfX - x, selfZ - z
    local length = math.sqrt(dx * dx + dz * dz)
    if length > 0.05 then
        local toX, toZ = selfX + dx / length * 0.5, selfZ + dz / length * 0.5
        self._proxy:SetNpcPositionOptimise(self._uuid, toX, selfY, toZ, false)
        self._proxy:TeleportResetNpcOnGround(self._uuid)
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:NpcMoveToOptimise(self._uuid, toX, selfY, toZ, ENpcMoveType.Sprint)
    end
end

---@param skillActionId integer
---@param launcherId integer
---@param targetId integer
---@param targetSceneObjId integer
---@param isAbort boolean
function XBuffScript8500000:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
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

function XBuffScript8500000:EndState()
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

function XBuffScript8500000:FinishWindow()
    if not self._started or self._phase == 4 then
        return
    end
    self._phase = 4
    self._ordinaryHit = false
    self._window = false
    self._counterPending = false
    self._counterStarted = false
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510901, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510902, 0)
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 1)
end

function XBuffScript8500000:BeginState()
    if self._started then
        return
    end
    self._ending = false
    self._started = true
    self._armed = true
    self._retired = false
    self._ordinaryHit = true
    self._phase = 1
    self._proxy:SetNpcNoteInt(self._uuid, self._windowResultNoteKey, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, STATE_MARK_BUFF_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500521, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500003, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510900, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510901, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510902, 1)
    self:UpdateDetector(self._proxy:GetFightTime())
end

function XBuffScript8500000:BeginWindow()
    if not self._started or self._phase ~= 1 then
        return
    end
    self._phase = 2
    self._ordinaryHit = false
    self._windowOpenTime = self._proxy:GetFightTime() + WINDOW_DELAY
    self._windowEnd = self._windowOpenTime + WINDOW_DURATION
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500018, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 8500521, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500015, 1)
end

---@param now number
function XBuffScript8500000:UpdateState(now)
    if self._phase < 2 or self._phase == 4 or self._counterPending then
        return
    end
    if now >= self._windowEnd then
        self:FinishWindow()
    elseif self._phase == 2 and now >= self._windowOpenTime then
        self._phase = 3
        self._window = true
    end
end

return XBuffScript8500000
