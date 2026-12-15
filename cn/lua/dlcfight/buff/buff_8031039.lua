local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8031039 : XBuffBase
local XBuffScript8031039 = XDlcScriptManager.RegBuffScript(8031039, "XBuffScript8031039", Base)

local TARGET_NPC_ID = 8031
local VORTEX_MOVE_BUFF_KIND = 8031013
local LIFT_HEIGHT = 3
local LIFT_SPEED = 5
local PAUSE_DURATION = 1
local MOVE_SPEED = 5
local STOP_DISTANCE = 5

function XBuffScript8031039:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._targetUUID = nil
    -- 仅在初次获得 Buff 时重置上升阶段，控制权切换后不重复上升。
    if not isGainControl then
        self._liftTargetY = nil
        self._liftFinished = false
        self._pauseRemaining = nil
    end
end

-- Find the nearest living 8031 in the current level.
function XBuffScript8031039:FindTarget()
    local origin = self._proxy:GetNpcPosition(self._uuid)
    if not origin then
        return nil
    end

    local nearestUUID, nearestDistanceSq
    for _, uuid in ipairs(self._proxy:GetNpcList() or {}) do
        if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            local template = self._proxy:GetNpcTemplate(uuid)
            if template and template.Id == TARGET_NPC_ID then
                local position = self._proxy:GetNpcPosition(uuid)
                if position then
                    local dx = position.x - origin.x
                    local dz = position.z - origin.z
                    local distanceSq = dx * dx + dz * dz
                    if not nearestDistanceSq or distanceSq < nearestDistanceSq then
                        nearestUUID, nearestDistanceSq = uuid, distanceSq
                    end
                end
            end
        end
    end
    return nearestUUID
end

function XBuffScript8031039:Update(dt)
    Base.Update(self, dt)
    if not dt or dt <= 0 or not self._proxy:CheckNpc(self._uuid)
            or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    -- 同一子弹还会施加8031013漩涡位移；等它结束后再开始上升，避免两段位移互相拉扯。
    if self._proxy:CheckBuffByKind(self._uuid, VORTEX_MOVE_BUFF_KIND) then
        return
    end

    local origin = self._proxy:GetNpcPosition(self._uuid)
    if not origin then
        return
    end

    if not self._liftFinished then
        self._liftTargetY = self._liftTargetY or (origin.y + LIFT_HEIGHT)
        local remaining = self._liftTargetY - origin.y
        if remaining > 0.01 then
            -- 按实际高度逐帧上升；碰撞阻挡时不提前进入靠近阶段。
            self._proxy:MoveNpc(self._uuid, Vector3(0, math.min(LIFT_SPEED * dt, remaining), 0))
            local movedPosition = self._proxy:GetNpcPosition(self._uuid)
            if movedPosition and movedPosition.y >= self._liftTargetY - 0.01 then
                self._liftFinished = true
                self._pauseRemaining = PAUSE_DURATION
            end
            return
        end
        self._liftFinished = true
        self._pauseRemaining = PAUSE_DURATION
        return
    end

    if self._pauseRemaining and self._pauseRemaining > 0 then
        -- 到达上升高度后悬停一秒；只补偿垂直位移，不提前靠近目标。
        local heightDelta = self._liftTargetY - origin.y
        if math.abs(heightDelta) > 0.01 then
            self._proxy:MoveNpc(self._uuid, Vector3(0, heightDelta, 0))
        end
        self._pauseRemaining = math.max(0, self._pauseRemaining - dt)
        return
    end

    local targetUUID = self._targetUUID
    if targetUUID and (not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID)) then
        targetUUID = nil
    end
    if not targetUUID then
        targetUUID = self:FindTarget()
        self._targetUUID = targetUUID
    end
    if not targetUUID then
        return
    end

    local target = self._proxy:GetNpcPosition(targetUUID)
    if not target then
        return
    end

    local dx = target.x - origin.x
    local dz = target.z - origin.z
    local distance = math.sqrt(dx * dx + dz * dz)
    if distance <= STOP_DISTANCE then
        return
    end

    -- MoveNpc takes a per-frame delta. Preserve the holder's vertical position.
    local step = math.min(MOVE_SPEED * dt, distance - STOP_DISTANCE)
    self._proxy:MoveNpc(self._uuid, Vector3(dx / distance * step, 0, dz / distance * step))
end

return XBuffScript8031039
