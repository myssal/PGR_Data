local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8032034 : XBuffBase
local XBuffScript8032034 = XDlcScriptManager.RegBuffScript(8032034, "XBuffScript8032034", Base)

-- 以三阶段 PB3 为基准，保持与 8032033 的相对位置，累计抬高 3 米。
local TELEPORT_OFFSET = Vector3(-12.18, 0.15, 34.1)
local TELEPORT_ROTATION = Vector3(0, -45, 0)
local ANCHOR_SPOT_NAME = "PB3"

function XBuffScript8032034:ScriptInit(isGainControl)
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

    -- 同步传送位置与朝向，不重置当前动作状态。
    self._proxy:SetNpcPosAndRot(self._uuid, position, TELEPORT_ROTATION, false)
end

return XBuffScript8032034
