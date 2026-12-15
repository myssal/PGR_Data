local Base = require("Common/XBigWorldCharBase")
local XCharCamp1 = XDlcScriptManager.RegCharScript(10010399, "XCharCamp1_10010399", Base)

function XCharCamp1:CommonInit()
    Base.CommonInit(self)
    self._proxy:SetNpcCamp(self._uuid, ENpcCampType.Camp1)
end

return XCharCamp1
