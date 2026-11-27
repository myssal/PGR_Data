--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------

local Base = require("Buff/BuffBase/XBuffBase")
local Settlement = require("Character/Char_1054").XBiankaPartSettlement

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript10549915 : XBuffBase
local Buff = XDlcScriptManager.RegBuffScript(10549915, "XBuffScript10549915", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    Settlement.Ensure(self._proxy, self._uuid)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number
function Buff:Update(dt)
    Base.Update(self, dt)
    Settlement.Ensure(self._proxy, self._uuid)
end

return Buff
