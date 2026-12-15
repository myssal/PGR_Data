local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008462: XBuffBase
local XBuffScript7008462 = XDlcScriptManager.RegBuffScript(7008462, "XBuffScript7008462", Base)

---小梅2.0变身

function XBuffScript7008462:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

end

function XBuffScript7008462:Terminate()
    Base.Terminate(self)
    self._proxy:AddBuff(self._uuid,7008461)
end

---@param dt number @ delta time 
function XBuffScript7008462:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008462:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008462
