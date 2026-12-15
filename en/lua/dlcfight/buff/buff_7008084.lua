local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008084: XBuffBase
local XBuffScript7008084 = XDlcScriptManager.RegBuffScript(7008084, "XBuffScript7008084", Base)


function XBuffScript7008084:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetSkillGroup(self._uuid,15,700874)
end

function XBuffScript7008084:Terminate()
    Base.Terminate(self)
    if not self._proxy:CheckBuffByKind(self._uuid,7008085) then
        self._proxy:SetSkillGroup(self._uuid,15,700871)
    end
end

---@param dt number @ delta time 
function XBuffScript7008084:Update(dt)
    Base.Update(self, dt)
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008084:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end


return XBuffScript7008084

