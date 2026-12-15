local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008083: XBuffBase
local XBuffScript7008083 = XDlcScriptManager.RegBuffScript(7008083, "XBuffScript7008083", Base)


function XBuffScript7008083:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetSkillGroup(self._uuid,15,700873)
end

function XBuffScript7008083:Terminate()
    Base.Terminate(self)
    if not self._proxy:CheckBuffByKind(self._uuid,7008084) then
        self._proxy:SetSkillGroup(self._uuid,15,700871)
    end
end

---@param dt number @ delta time 
function XBuffScript7008083:Update(dt)
    Base.Update(self, dt)
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008083:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end


return XBuffScript7008083

