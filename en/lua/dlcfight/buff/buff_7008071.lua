local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008071: XBuffBase
local XBuffScript7008071 = XDlcScriptManager.RegBuffScript(7008071, "XBuffScript7008071", Base)


function XBuffScript7008071:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetSkillGroup(self._uuid,14,700832)
end

function XBuffScript7008071:Terminate()
    Base.Terminate(self)
    self._proxy:SetSkillGroup(self._uuid,14,700831)
end

---@param dt number @ delta time 
function XBuffScript7008071:Update(dt)
    Base.Update(self, dt)
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008071:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end


return XBuffScript7008071
