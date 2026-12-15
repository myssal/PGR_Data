---@diagnostic disable: param-type-mismatch, unnecessary-if, undefined-field
---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")

---@class XChar1062 : XRelinkCharBase
local XChar1062 = XDlcScriptManager.RegCharScript(1062, "XChar1062", Base)

function XChar1062:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

return XChar1062
