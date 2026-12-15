local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008072: XBuffBase
local XBuffScript7008072 = XDlcScriptManager.RegBuffScript(7008072, "XBuffScript7008072", Base)


function XBuffScript7008072:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetSkillGroup(self._uuid,14,700862)
end

function XBuffScript7008072:Terminate()
    Base.Terminate(self)
    self._proxy:SetSkillGroup(self._uuid,14,700861)
end

---@param dt number @ delta time 
function XBuffScript7008072:Update(dt)
    Base.Update(self, dt)
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008072:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end


return XBuffScript7008072

