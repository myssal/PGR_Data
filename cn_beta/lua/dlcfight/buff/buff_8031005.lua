local Base = require("Common/XFightBase")

---@class XBuffScript8031005 : XFightBase
local XBuffScript8031005 = XDlcScriptManager.RegBuffScript(8031005, "XBuffScript8031005", Base)

---效果说明：将重力改回默认值

function XBuffScript8031005:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetNpcGravity(self._uuid, -50, -15)
end

return XBuffScript8031005
