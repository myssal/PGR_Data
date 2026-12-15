local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008451: XBuffBase
local XBuffScript7008451 = XDlcScriptManager.RegBuffScript(7008451, "XBuffScript7008451", Base)

---小梅2.0变身

function XBuffScript7008451:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:AddBuff(self._uuid,7008009)
    self._proxy:AddBuff(self._uuid,7008421)
end

function XBuffScript7008451:Terminate()
    Base.Terminate(self)
    self._proxy:RemoveBuff(self._uuid,7008009)
    self._proxy:RemoveBuff(self._uuid,7008421)
end

---@param dt number @ delta time 
function XBuffScript7008451:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008451:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008451
