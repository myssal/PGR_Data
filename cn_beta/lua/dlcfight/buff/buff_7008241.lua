local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008241: XBuffBase
local XBuffScript7008241 = XDlcScriptManager.RegBuffScript(7008241, "XBuffScript7008241", Base)

---小梅2.0变身

function XBuffScript7008241:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript7008241:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008242)
end

---@param dt number @ delta time 
function XBuffScript7008241:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008241:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008241
