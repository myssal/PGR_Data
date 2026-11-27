local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008222: XBuffBase
local XBuffScript7008222 = XDlcScriptManager.RegBuffScript(7008222, "XBuffScript7008222", Base)

---小梅2.0变身

function XBuffScript7008222:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript7008222:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008224)
end

---@param dt number @ delta time 
function XBuffScript7008222:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008222:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008222
