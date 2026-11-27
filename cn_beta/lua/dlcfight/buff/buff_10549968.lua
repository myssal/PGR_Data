local Base = require("Buff/BuffBase/XBuffBase")
local Settlement = require("Character/Char_1054").XBiankaPartSettlement

---@class XBuffScript10549968 : XBuffBase
local Buff = XDlcScriptManager.RegBuffScript(10549968, "XBuffScript10549968", Base)

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.RelinkPartStateChange)
end

function Buff:OnRelinkPartStateChange(attacker, target, partId, oldState, newState, isLocal)
    Base.OnRelinkPartStateChange(self, attacker, target, partId, oldState, newState, isLocal)
    Settlement.OnPartState(self._proxy, self._uuid, Settlement.Energy, target, partId, oldState, newState)
    Settlement.OnPartState(self._proxy, self._uuid, Settlement.Extreme, target, partId, oldState, newState)
end

function Buff:Update(dt)
    Base.Update(self, dt)
    Settlement.Update(self._proxy, self._uuid, Settlement.Energy)
    Settlement.Update(self._proxy, self._uuid, Settlement.Extreme)
end

return Buff