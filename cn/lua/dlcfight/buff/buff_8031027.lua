local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031027 : XBuffBase
local XBuffScript8031027 = XDlcScriptManager.RegBuffScript(8031027, "XBuffScript8031027", Base)

function XBuffScript8031027:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在 Buff 首次生效时解除全员强锁，控制权转移不重复广播。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:CanceAllPlayerForceLockTarget()
end

return XBuffScript8031027
