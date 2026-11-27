local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008223: XBuffBase
local XBuffScript7008223 = XDlcScriptManager.RegBuffScript(7008223, "XBuffScript7008223", Base)

---小梅2.0变身

function XBuffScript7008223:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript7008223:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008225)
end

---@param dt number @ delta time 
function XBuffScript7008223:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008223:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008223
