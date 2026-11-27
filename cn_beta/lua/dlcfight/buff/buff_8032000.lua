local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8032000 : XBuffBase
local XBuffScript8032000 = XDlcScriptManager.RegBuffScript(8032000, "XBuffScript8032000", Base)

-- 以当前关卡 PB1 点位为基准；没有 PB1 时以世界原点为基准。
local TELEPORT_OFFSET = Vector3(1.98, 4.77, 0.09)
local ANCHOR_SPOT_NAME = "PB2"

function XBuffScript8032000:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加 Buff 时传送，控制权转移时避免重复传送。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local anchor = self._proxy:GetSpotByName(ANCHOR_SPOT_NAME)
    -- 点位不存在时返回零坐标，直接按原点加偏移量计算。
    local position = Vector3(
        anchor.x + TELEPORT_OFFSET.x,
        anchor.y + TELEPORT_OFFSET.y,
        anchor.z + TELEPORT_OFFSET.z
    )

    -- 只改变持有者的位置，不修改朝向或动作状态。
    self._proxy:SetNpcPosition(self._uuid, position, false)
end

return XBuffScript8032000
