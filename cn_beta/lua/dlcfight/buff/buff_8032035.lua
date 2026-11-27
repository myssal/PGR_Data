local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8032035 : XBuffBase
local XBuffScript8032035 = XDlcScriptManager.RegBuffScript(8032035, "XBuffScript8032035", Base)

-- 以三阶段 PB3 为基准，保持与 8032033 的相对位置，累计抬高 3 米。
local TELEPORT_OFFSET = Vector3(10.381238, 2.155, 25.37648)
local FALLBACK_ROTATION = Vector3(0, 3.9, 0)
local ANCHOR_SPOT_NAME = "PB3"

function XBuffScript8032035:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在首次添加 Buff 时传送，控制权转移时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 找不到 PB3 时不传送，避免将 NPC 移至原点附近。
    local anchor = self._proxy:GetSpotByName(ANCHOR_SPOT_NAME)
    if not anchor or (anchor.x == 0 and anchor.y == 0 and anchor.z == 0) then
        return
    end
    local position = Vector3(
        anchor.x + TELEPORT_OFFSET.x,
        anchor.y + TELEPORT_OFFSET.y,
        anchor.z + TELEPORT_OFFSET.z
    )

    -- 优先朝向最大仇恨的玩家，未取得目标时查找场上的有效玩家。
    local playerUUID = self._proxy:GetMaxThreatNpc(self._uuid)
    if not playerUUID or playerUUID == 0
            or not self._proxy:CheckNpc(playerUUID)
            or not self._proxy:IsPlayerNpc(playerUUID) then
        playerUUID = nil
        for _, uuid in ipairs(self._proxy:GetPlayerNpcList(false) or {}) do
            if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) then
                playerUUID = uuid
                break
            end
        end
    end

    -- 以传送后的坐标计算水平朝向；没有有效玩家时沿用原先的固定朝向。
    local rotation = FALLBACK_ROTATION
    if playerUUID then
        local playerPosition = self._proxy:GetNpcPosition(playerUUID)
        if playerPosition then
            local dx = playerPosition.x - position.x
            local dz = playerPosition.z - position.z
            if dx * dx + dz * dz > 0.000001 then
                rotation = Vector3(0, math.deg(math.atan(dx, dz)), 0)
            end
        end
    end

    self._proxy:SetNpcPosAndRot(self._uuid, position, rotation, false)
end

return XBuffScript8032035
