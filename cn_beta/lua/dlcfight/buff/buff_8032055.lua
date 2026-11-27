local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032055 : XBuffBase
local XBuffScript8032055 = XDlcScriptManager.RegBuffScript(8032055, "XBuffScript8032055", Base)

local ACTION_ID = 13

function XBuffScript8032055:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 控制权转移时不重复触发台词。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ShowCvTips(8031, self._uuid, ACTION_ID)
end

return XBuffScript8032055
