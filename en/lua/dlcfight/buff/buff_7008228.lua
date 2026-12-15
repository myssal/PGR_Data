local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008228: XBuffBase
local XBuffScript7008228 = XDlcScriptManager.RegBuffScript(7008228, "XBuffScript7008228", Base)

---小梅2.0变身

function XBuffScript7008228:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

end

function XBuffScript7008228:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008229)
end

---@param dt number @ delta time 
function XBuffScript7008228:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008228:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008228
