local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8032032 : XBuffBase
local XBuffScript8032032 = XDlcScriptManager.RegBuffScript(8032032, "XBuffScript8032032", Base)

-- 与 8032000 一致，以关卡 PB2 为基准；截图坐标作为相对偏移量。
local TELEPORT_OFFSET = Vector3(-4.63, 13.2, 7.13)
local ANCHOR_SPOT_NAME = "PB2"

function XBuffScript8032032:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在首次添加 Buff 时传送，控制权转移时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 关卡未配置 PB2 时以世界原点为基准。
    local anchor = self._proxy:GetSpotByName(ANCHOR_SPOT_NAME) or Vector3(0, 0, 0)
    local position = Vector3(
        anchor.x + TELEPORT_OFFSET.x,
        anchor.y + TELEPORT_OFFSET.y,
        anchor.z + TELEPORT_OFFSET.z
    )

    -- 只改变 Buff 持有者的位置，保留朝向和动作状态。
    self._proxy:SetNpcPosition(self._uuid, position, false)
end

return XBuffScript8032032
