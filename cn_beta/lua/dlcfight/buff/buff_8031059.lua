local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031059 : XBuffBase
local XBuffScript8031059 = XDlcScriptManager.RegBuffScript(8031059, "XBuffScript8031059", Base)

local TARGET_SPOT_NAME = "PB1"

function XBuffScript8031059:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时传送持有者，控制权转移不重复触发。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 直接传送到当前关卡的 PB1 点位，不叠加额外偏移。
    local position = self._proxy:GetSpotByName(TARGET_SPOT_NAME)
    if not position or (position.x == 0 and position.y == 0 and position.z == 0) then
        -- 点位不存在时接口返回零坐标，避免误传到世界原点。
        return
    end

    -- 只改变位置，保留当前朝向和动作状态。
    self._proxy:SetNpcPosition(self._uuid, position, false)
end

return XBuffScript8031059
