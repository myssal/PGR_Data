local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008424: XBuffBase
local XBuffScript7008424 = XDlcScriptManager.RegBuffScript(7008424, "XBuffScript7008424", Base)

---小梅2.0变身

function XBuffScript7008424:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:RemoveBuff(self._uuid,7008422)
end

function XBuffScript7008424:Terminate()
    Base.Terminate(self)
end

---@param dt number @ delta time 
function XBuffScript7008424:Update(dt)
    Base.Update(self, dt)

end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008424:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

return XBuffScript7008424
