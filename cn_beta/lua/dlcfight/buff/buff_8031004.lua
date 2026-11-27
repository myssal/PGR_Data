local Base = require("Common/XFightBase")

---@class XBuffScript8031004 : XFightBase
local XBuffScript8031004 = XDlcScriptManager.RegBuffScript(8031004, "XBuffScript8031004", Base)

---效果说明：将重力改为0

function XBuffScript8031004:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetNpcGravity(self._uuid, 0, 0)
end

return XBuffScript8031004
