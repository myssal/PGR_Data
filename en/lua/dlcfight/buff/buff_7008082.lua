local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008082: XBuffBase
local XBuffScript7008082 = XDlcScriptManager.RegBuffScript(7008082, "XBuffScript7008082", Base)


function XBuffScript7008082:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetSkillGroup(self._uuid,15,700872)
end

function XBuffScript7008082:Terminate()
    Base.Terminate(self)
    if not self._proxy:CheckBuffByKind(self._uuid,7008083) then
        self._proxy:SetSkillGroup(self._uuid,15,700871)
    end
end

---@param dt number @ delta time 
function XBuffScript7008082:Update(dt)
    Base.Update(self, dt)
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008082:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end


return XBuffScript7008082

