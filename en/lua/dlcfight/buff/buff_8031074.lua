--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031074 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8031074, "XBuffScript8031074", BuffBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MIN_DISTANCE = 20
local MAX_DISTANCE = 30
local MIN_DISTANCE_SQ = MIN_DISTANCE * MIN_DISTANCE
local MAX_DISTANCE_SQ = MAX_DISTANCE * MAX_DISTANCE
local HALF_ANGLE_RAD = math.rad(60)
local BACK_ANGLE_RAD = math.pi
local BACK_HALF_ANGLE_COS = 0.5
local ANGLE_STEP_RAD = math.rad(10)
local DISTANCE_STEP = 2
local DISTANCE_STEP_COUNT = (MAX_DISTANCE - MIN_DISTANCE) / DISTANCE_STEP
local BACK_RANDOM_ATTEMPTS = 24
local OTHER_RANDOM_ATTEMPTS = 48
local GROUND_RAY_DISTANCE = 5
local WALL_RAY_HEIGHT = 1
local WALL_CLEARANCE = 0.2

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
local _tempVector3 = {
    x = 0,
    y = 0,
    z = 0,
}
local _rayOrigin = {
    x = 0,
    y = 0,
    z = 0,
}
local _rayDirection = {
    x = 0,
    y = 0,
    z = 0,
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)

    -- 地面和空气墙检测只在客户端可用，无法检测时不执行传送。
    if isGainControl or not XMain.IsClient or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self:TeleportToPlayerBackSector()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return number|nil
function BuffScript:GetTargetPlayer()
    local proxy = self._proxy
    local playerUuid = proxy:GetMaxThreatNpc(self._uuid)
    if playerUuid ~= 0 and proxy:CheckNpc(playerUuid) and proxy:IsPlayerNpc(playerUuid) then
        return playerUuid
    end

    local playerNpcList = proxy:GetPlayerNpcList(false)
    for _, uuid in ipairs(playerNpcList) do
        if uuid ~= self._uuid and proxy:CheckNpc(uuid) then
            return uuid
        end
    end

    return nil
end

function BuffScript:TeleportToPlayerBackSector()
    local playerUuid = self:GetTargetPlayer()
    if not playerUuid then
        return
    end

    local proxy = self._proxy
    local playerPosition = proxy:GetNpcPosition(playerUuid)

    if self:TryTeleportInSector(playerUuid, playerPosition, BACK_ANGLE_RAD - HALF_ANGLE_RAD, BACK_ANGLE_RAD + HALF_ANGLE_RAD, true, BACK_RANDOM_ATTEMPTS) then
        return
    end

    -- 背后搜索失败后再查其余 240 度，始终保留 20～30 米的距离限制。
    self:TryTeleportInSector(playerUuid, playerPosition, -BACK_ANGLE_RAD + HALF_ANGLE_RAD, BACK_ANGLE_RAD - HALF_ANGLE_RAD, false, OTHER_RANDOM_ATTEMPTS)
end

---@param playerUuid number
---@param playerPosition UnityEngine.Vector3
---@param minAngle number
---@param maxAngle number
---@param requireBackSector boolean
---@param randomAttempts number
---@return boolean
function BuffScript:TryTeleportInSector(playerUuid, playerPosition, minAngle, maxAngle, requireBackSector, randomAttempts)
    local proxy = self._proxy
    for _ = 1, randomAttempts do
        local angle = proxy:RandomFloat(minAngle, maxAngle)
        local distance = sqrt(proxy:RandomFloat(MIN_DISTANCE_SQ, MAX_DISTANCE_SQ))
        if self:TryTeleportToPoint(playerUuid, playerPosition, angle, distance, requireBackSector) then
            return true
        end
    end

    -- 补查角度和距离网格，避免仅靠随机采样漏掉墙内的狭窄可用区域。
    local angleStepCount = math.floor((maxAngle - minAngle) / ANGLE_STEP_RAD + 0.5)
    local angleStart = proxy:Random(0, angleStepCount)
    local distanceStart = proxy:Random(0, DISTANCE_STEP_COUNT)
    for angleIndex = 0, angleStepCount do
        local angle = minAngle + (angleStart + angleIndex) % (angleStepCount + 1) * ANGLE_STEP_RAD
        for distanceIndex = 0, DISTANCE_STEP_COUNT do
            local distance = MIN_DISTANCE + (distanceStart + distanceIndex) % (DISTANCE_STEP_COUNT + 1) * DISTANCE_STEP
            if self:TryTeleportToPoint(playerUuid, playerPosition, angle, distance, requireBackSector) then
                return true
            end
        end
    end

    return false
end

---@param playerUuid number
---@param playerPosition UnityEngine.Vector3
---@param angle number
---@param distance number
---@param requireBackSector boolean
---@return boolean
function BuffScript:TryTeleportToPoint(playerUuid, playerPosition, angle, distance, requireBackSector)
    local proxy = self._proxy
    _tempVector3.x = distance * sin(angle)
    _tempVector3.y = 0
    _tempVector3.z = distance * cos(angle)
    local targetPosition = proxy:TransformPointByActor(playerUuid, _tempVector3)

    _tempVector3.x = targetPosition.x
    _tempVector3.y = playerPosition.y
    _tempVector3.z = targetPosition.z
    local hasGround, groundedPosition = proxy:FixGroundPosByNpc(playerPosition, _tempVector3, self._uuid, GROUND_RAY_DISTANCE, false)
    if not hasGround then
        return false
    end

    local deltaX = groundedPosition.x - playerPosition.x
    local deltaY = groundedPosition.y - playerPosition.y
    local deltaZ = groundedPosition.z - playerPosition.z
    local horizontalDistanceSq = deltaX * deltaX + deltaZ * deltaZ
    if horizontalDistanceSq < MIN_DISTANCE_SQ or horizontalDistanceSq > MAX_DISTANCE_SQ then
        return false
    end

    if requireBackSector then
        local localPosition = proxy:InverseTransformPointByActor(playerUuid, groundedPosition)
        local localDistance = sqrt(localPosition.x * localPosition.x + localPosition.z * localPosition.z)
        if localPosition.z > -localDistance * BACK_HALF_ANGLE_COS then
            return false
        end
    end

    -- 修正后的终点再次检测空气墙；rot 参数在此接口中实际接收世界空间方向向量。
    _rayOrigin.x = playerPosition.x
    _rayOrigin.y = playerPosition.y + WALL_RAY_HEIGHT
    _rayOrigin.z = playerPosition.z
    local rayDistance = sqrt(horizontalDistanceSq + deltaY * deltaY)
    _rayDirection.x = deltaX / rayDistance
    _rayDirection.y = deltaY / rayDistance
    _rayDirection.z = deltaZ / rayDistance
    local hasWall = proxy:CheckRayCastObstacle(playerUuid, _rayOrigin, _rayDirection, rayDistance + WALL_CLEARANCE)
    if hasWall then
        return false
    end

    proxy:SetNpcPosition(self._uuid, groundedPosition, false)
    proxy:TeleportResetNpcOnGround(self._uuid)
    return true
end

return BuffScript
