local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008055: XBuffBase
local XBuffScript7008055 = XDlcScriptManager.RegBuffScript(7008055, "XBuffScript7008055", Base)

---小梅2.0变身

function XBuffScript7008055:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetNpcDither(self._uuid,false)
end

function XBuffScript7008055:Terminate()
    Base.Terminate(self)
    self._proxy:SetNpcDither(self._uuid,true)
end

---@param dt number @ delta time 
function XBuffScript7008055:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008055:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008055
