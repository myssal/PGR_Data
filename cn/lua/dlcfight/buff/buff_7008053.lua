local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008053: XBuffBase
local XBuffScript7008053 = XDlcScriptManager.RegBuffScript(7008053, "XBuffScript7008053", Base)

---小梅2.0变身

function XBuffScript7008053:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:ApplyMagic(self._uuid,self._uuid, 7008051)
end

function XBuffScript7008053:Terminate()
    Base.Terminate(self)
    self._proxy:RemoveBuff(self._uuid,7008051)
end

---@param dt number @ delta time 
function XBuffScript7008053:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008053:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008053
