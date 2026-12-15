local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008221: XBuffBase
local XBuffScript7008221 = XDlcScriptManager.RegBuffScript(7008221, "XBuffScript7008221", Base)

---小梅2.0变身

function XBuffScript7008221:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript7008221:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008223)
end

---@param dt number @ delta time 
function XBuffScript7008221:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008221:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008221
