local Base = require("Buff/BuffBase/XBuffBase")
local Settlement = require("Character/Char_1054").XBiankaPartSettlement

---@class XBuffScript10599916 : XBuffBase
local Buff = XDlcScriptManager.RegBuffScript(10599916, "XBuffScript10599916", Base)

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    Settlement.Ensure(self._proxy, self._uuid)
end

function Buff:Update(dt)
    Base.Update(self, dt)
    Settlement.Ensure(self._proxy, self._uuid)
end

return Buff