local Base = require("Common/XFightBase")

---7.0空战亚利乌斯一阶段
---@class XChar3509 : XRelinkMonsterBase
local XChar3509 = XDlcScriptManager.RegCharScript(3509, "XChar3509", Base)

function XChar3509:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

end

function XChar3509:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

end

return XChar3509
