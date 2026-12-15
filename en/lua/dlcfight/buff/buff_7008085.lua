local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7008085: XBuffBase
local XBuffScript7008085 = XDlcScriptManager.RegBuffScript(7008085, "XBuffScript7008085", Base)


function XBuffScript7008085:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetSkillGroup(self._uuid,15,700875)
end

function XBuffScript7008085:Terminate()
    Base.Terminate(self)
    self._proxy:SetSkillGroup(self._uuid,15,700871)
end

---@param dt number @ delta time 
function XBuffScript7008085:Update(dt)
    Base.Update(self, dt)
end

--region EventCallBack
--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript7008085:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end


return XBuffScript7008085

