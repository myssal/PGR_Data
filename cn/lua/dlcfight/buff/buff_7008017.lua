local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008017: XBuffBase
local XBuffScript7008017 = XDlcScriptManager.RegBuffScript(7008017, "XBuffScript7008017", Base)

---小梅2.0变身

function XBuffScript7008017:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript7008017:Terminate()
    Base.Terminate(self)
    self._proxy:ApplyMagic(self._uuid,self._uuid,7008098)
end

---@param dt number @ delta time 
function XBuffScript7008017:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008017:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008017
