local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8031073 : XBuffBase
local XBuffScript8031073 = XDlcScriptManager.RegBuffScript(8031073, "XBuffScript8031073", Base)

local MIN_DISTANCE = 4
local MAX_DISTANCE = 7
local HALF_ANGLE_RAD = math.rad(60)

function XBuffScript8031073:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self:TeleportToPlayerFrontSector()
end

function XBuffScript8031073:GetTargetPlayer()
    local playerUUID = self._proxy:GetMaxThreatNpc(self._uuid)
    if playerUUID and playerUUID ~= 0
            and self._proxy:CheckNpc(playerUUID)
            and self._proxy:IsPlayerNpc(playerUUID) then
        return playerUUID
    end

    for _, uuid in ipairs(self._proxy:GetPlayerNpcList(false) or {}) do
        if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) then
            return uuid
        end
    end

    return nil
end

function XBuffScript8031073:TeleportToPlayerFrontSector()
    local playerUUID = self:GetTargetPlayer()
    if not playerUUID then
        return
    end

    local playerPosition = self._proxy:GetNpcPosition(playerUUID)
    if not playerPosition then
        return
    end

    local angle = self._proxy:RandomFloat(-HALF_ANGLE_RAD, HALF_ANGLE_RAD)
    local distanceSq = self._proxy:RandomFloat(MIN_DISTANCE * MIN_DISTANCE, MAX_DISTANCE * MAX_DISTANCE)
    local distance = math.sqrt(distanceSq)
    local localOffset = Vector3(distance * math.sin(angle), 0, distance * math.cos(angle))
    local targetPosition = self._proxy:TransformPointByActor(playerUUID, localOffset)
    if not targetPosition then
        return
    end

    self._proxy:SetNpcPosition(self._uuid, Vector3(targetPosition.x, playerPosition.y, targetPosition.z), false)
    pcall(function()
        self._proxy:TeleportResetNpcOnGround(self._uuid)
    end)
end

return XBuffScript8031073
