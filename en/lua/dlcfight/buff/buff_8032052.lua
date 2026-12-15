local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032052 : XBuffBase
local XBuffScript8032052 = XDlcScriptManager.RegBuffScript(8032052, "XBuffScript8032052", Base)

local ACTION_ID = 10

function XBuffScript8032052:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 控制权转移时不重复触发台词。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ShowCvTips(8031, self._uuid, ACTION_ID)
end

return XBuffScript8032052
