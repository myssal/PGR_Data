--v11
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500060 : XBuffBase
---@field _actionNoteKey integer
---@field _exitNoteKey integer
---@field _modern boolean
---@field _enabled boolean
---@field _started boolean
---@field _notified boolean
---@field _ending boolean
---@field _armorBreakPending boolean 收到眩晕后的待清理请求，仅属于当前060实例。
---@field _armorBreakCasterUUID integer 首次眩晕施加者，执行前核对是否仍存在。
local XBuffScript8500060 = XDlcScriptManager.RegBuffScript(8500060, "XBuffScript8500060", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COLOR = 3
local BALL_ACTIVE = 2
local BALL_SLOT = 1
local START_ACTION = 8500060
local START_NOTE = 851099012
local ACTION_NOTE = 851099011
local EXIT_NOTE = 851099007
local YELLOW_NOTIFICATION = 7000212
local COMMANDER_NOTIFICATION = 7000213
local COMMANDER_STUN_BUFF = 7100539
local ARMOR_BREAK_MAGIC = 8500089
local COMMANDER_NPC_ID = 7000
local COMMANDER_FEMALE_NPC_ID = 7101 -- 女指挥官NPC模板ID；与男7000沿用同一套判定和收益。
local HIT_EFFECT_SCRIPT_BUFF = 8500078

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8500060:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._started = false
    self._ending = false
    self._notified = false
    self._armorBreakPending = false
    self._armorBreakCasterUUID = 0
end

function XBuffScript8500060:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 三状态Buff使用统一协议，不按怪物或状态树ID限制。
    self._modern = true
    self._enabled = true
    self._actionNoteKey = 99011
    self._exitNoteKey = 99007
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    if self._modern then
        self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    end
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcRemoveBuff, self._uuid)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param actionId integer
---@param launcherUUID integer
---@param targetUUID integer
---@param targetSceneObjId integer
---@param isAbort boolean
function XBuffScript8500060:OnNpcCastActionAfterEvent(actionId, launcherUUID, targetUUID, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherUUID, targetUUID, targetSceneObjId, isAbort)
    if not self._modern and self._enabled and launcherUUID == self._uuid and actionId == START_ACTION and self:HasActiveBall() then
        self:MarkStarted()
    end
end

---@param casterUUID integer
---@param targetUUID integer
---@param buffTableId integer
---@param buffKinds table
---@param buffUUID integer
function XBuffScript8500060:OnNpcAddBuffEvent(casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    if not self._enabled or targetUUID ~= self._uuid then
        return
    end
    if buffTableId == COMMANDER_STUN_BUFF then
        if self._ending or self._armorBreakPending then
            return
        end
        -- 539回调只记录请求，避免089在事件分发中移除060自身及其脚本代理。
        self._armorBreakPending = true
        self._armorBreakCasterUUID = casterUUID
        return
    elseif buffTableId == YELLOW_NOTIFICATION then
        self:NotifyCommander(casterUUID)
    end
end

---@param casterUUID integer
---@param targetUUID integer
---@param buffTableId integer
---@param buffKinds table
---@param buffUUID integer
function XBuffScript8500060:OnNpcRemoveBuffEvent(casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, targetUUID, buffTableId, buffKinds, buffUUID)
    if self._enabled and targetUUID == self._uuid and buffTableId == YELLOW_NOTIFICATION then
        self._notified = false
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8500060:Update(dt)
    Base.Update(self, dt)
    if not self._enabled or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self._armorBreakPending = false
        self._armorBreakCasterUUID = 0
        return
    end
    if self._armorBreakPending then
        local sourceUUID = self._armorBreakCasterUUID
        -- 先消费请求，再执行089；XBuff.UpdateScript的占用保护会延后真正释放060。
        self._armorBreakPending = false
        self._armorBreakCasterUUID = 0
        if not self._proxy:CheckNpc(sourceUUID) then
            sourceUUID = self._uuid
        end
        self._proxy:ApplyMagic(sourceUUID, self._uuid, ARMOR_BREAK_MAGIC, 1)
        -- 清理会触发退出回调，不再继续本实例的起手及通知逻辑。
        return
    end
    -- 每轮起手只确认一次，直接读取当前球槽。
    if not self._modern and not self._started and self:HasActiveBall() then
        local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasAction and actionId == START_ACTION then
            self:MarkStarted()
        end
    end
end

function XBuffScript8500060:Terminate()
    self._armorBreakPending = false
    self._armorBreakCasterUUID = 0
    if self._enabled then
        if self._modern then
            self:EndState()
        elseif self._started and self._proxy:CheckNpc(self._uuid) then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, HIT_EFFECT_SCRIPT_BUFF, 0)
        end
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean
function XBuffScript8500060:HasActiveBall()
    local ball = self._proxy:GetBallSlotContext(BALL_SLOT, self._uuid)
    return ball.Color == COLOR and ball.State == BALL_ACTIVE
end

function XBuffScript8500060:MarkStarted()
    if self._started or self._proxy:GetNpcNoteInt(self._uuid, self._exitNoteKey) == 1 then
        return
    end
    self._started = true
    local now = self._proxy:GetFightTime()
    self._proxy:SetNpcNoteFloat(self._uuid, START_NOTE, now)
    self._proxy:SetNpcNoteInt(self._uuid, self._actionNoteKey, START_ACTION)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500063, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500067, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510905, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500078, 1)
end

---@param casterUUID integer
function XBuffScript8500060:NotifyCommander(casterUUID)
    if self._notified or not self._started or not self:HasActiveBall()
        or not self._proxy:CheckBuffByKind(self._uuid, START_ACTION)
        or not self._modern and self._proxy:GetNpcNoteInt(self._uuid, self._exitNoteKey) == 1
        or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if not self._proxy:IsPlayerNpc(casterUUID) or self._proxy:IsNpcDead(casterUUID) then
        return
    end
    local template = self._proxy:GetNpcTemplate(casterUUID)
    if not template or template.Id ~= COMMANDER_NPC_ID and template.Id ~= COMMANDER_FEMALE_NPC_ID then
        return
    end
    self._notified = true
    -- 黄光怪物向指挥官施加回传标记，指挥官从施加者读取黄光来源。
    self._proxy:ApplyMagic(self._uuid, casterUUID, COMMANDER_NOTIFICATION, 1)
end

---@param npcUUID integer
---@param contextId integer
---@param eventName string
function XBuffScript8500060:StateTreeTask(npcUUID, contextId, eventName)
    Base.StateTreeTask(self, npcUUID, contextId, eventName)
    if not self._modern or npcUUID ~= self._uuid then
        return
    end
    if eventName == "MobsYellowEnter" then
        self:BeginState()
    elseif eventName == "MobsYellowEnd" then
        self:EndState()
    end
end

function XBuffScript8500060:BeginState()
    if self._started then
        return
    end
    self._ending = false
    self._started = true
    self._notified = false
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500063, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500067, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8510905, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8500078, 1)
end

function XBuffScript8500060:EndState()
    -- 自然退出或被其他入口清理时，取消本实例尚未执行的眩晕请求。
    self._armorBreakPending = false
    self._armorBreakCasterUUID = 0
    if self._ending then
        return
    end
    self._ending = true
    local started = self._started
    self._started = false
    self._notified = false
    if started and self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, HIT_EFFECT_SCRIPT_BUFF, 0)
    end
end

return XBuffScript8500060
