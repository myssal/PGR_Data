local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008062: XBuffBase
local XBuffScript7008062 = XDlcScriptManager.RegBuffScript(7008062, "XBuffScript7008062", Base)

---小梅2.0变身

function XBuffScript7008062:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript7008062:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008017)
end

---@param dt number @ delta time 
function XBuffScript7008062:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008062:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008062
