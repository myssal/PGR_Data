local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8032005 : XBuffBase
local XBuffScript8032005 = XDlcScriptManager.RegBuffScript(8032005, "XBuffScript8032005", Base)

-- 与 8032000 一样相对 PB1 传送；找不到 PB1 时以世界原点为基准。
local TELEPORT_OFFSET = Vector3(2.2, -1, 40.12)
local ANCHOR_SPOT_NAME = "PB1"
local GROUND_PROBE_HEIGHT = 3
local GROUND_RAY_DISTANCE = 15

function XBuffScript8032005:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加 Buff 时传送，控制权转移时避免重复传送。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local anchor = self._proxy:GetSpotByName(ANCHOR_SPOT_NAME) or Vector3(0, 0, 0)
    local target = Vector3(
        anchor.x + TELEPORT_OFFSET.x,
        anchor.y + TELEPORT_OFFSET.y,
        anchor.z + TELEPORT_OFFSET.z
    )

    -- 从目标点上方寻找地面；没有检测到地面时不传送到半空。
    local probe = Vector3(target.x, target.y + GROUND_PROBE_HEIGHT, target.z)
    local found, distance = self._proxy:GetGroundDist(probe, GROUND_RAY_DISTANCE)
    if not found then
        print("Buff_8032005 未找到目标位置的地面，取消传送")
        return
    end

    local groundedPosition = Vector3(target.x, probe.y - distance, target.z)
    self._proxy:SetNpcPosition(self._uuid, groundedPosition, false)
    -- 清理传送前的浮空状态及竖直速度，避免落地后再次弹起。
    self._proxy:TeleportResetNpcOnGround(self._uuid)
end

return XBuffScript8032005
