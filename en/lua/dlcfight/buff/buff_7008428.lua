local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008428: XBuffBase
local XBuffScript7008428 = XDlcScriptManager.RegBuffScript(7008428, "XBuffScript7008428", Base)

---小梅2.0变身

function XBuffScript7008428:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:RemoveBuff(self._uuid,7008427)
end

function XBuffScript7008428:Terminate()
    Base.Terminate(self)
end

---@param dt number @ delta time 
function XBuffScript7008428:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008428:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008428
