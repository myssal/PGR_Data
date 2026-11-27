local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8031029 : XBuffBase
local XBuffScript8031029 = XDlcScriptManager.RegBuffScript(8031029, "XBuffScript8031029", Base)

-- 优先相对当前关卡 PB1 点位偏移；没有 PB1 时以世界原点为基准。
local TELEPORT_OFFSET = Vector3(-3.8, 2, 40.12)
local ANCHOR_SPOT_NAME = "PB1"

function XBuffScript8031029:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时传送；控制权转移时不再次移动 NPC。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local anchor = self._proxy:GetSpotByName(ANCHOR_SPOT_NAME)
    -- GetSpotByName 在点位不存在时返回零坐标，直接作为原点使用。
    local position = Vector3(
        anchor.x + TELEPORT_OFFSET.x,
        anchor.y + TELEPORT_OFFSET.y,
        anchor.z + TELEPORT_OFFSET.z
    )

    -- 只设置持有者的坐标，保留其朝向和当前动作状态。
    self._proxy:SetNpcPosition(self._uuid, position, false)
end

return XBuffScript8031029
