local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008064: XBuffBase
local XBuffScript7008064 = XDlcScriptManager.RegBuffScript(7008064, "XBuffScript7008064", Base)

---小梅2.0变身

function XBuffScript7008064:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript7008064:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008098)
end

---@param dt number @ delta time 
function XBuffScript7008064:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008064:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008064
