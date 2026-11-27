local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032053 : XBuffBase
local XBuffScript8032053 = XDlcScriptManager.RegBuffScript(8032053, "XBuffScript8032053", Base)

local ACTION_ID = 11

function XBuffScript8032053:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 控制权转移时不重复触发台词。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ShowCvTips(8031, self._uuid, ACTION_ID)
end

return XBuffScript8032053
