local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1000494 : XFightBase
local XBuffScript1000494 = XDlcScriptManager.RegBuffScript(1000494, "XBuffScript1000494", Base)

-- 怪物破韧目标仍由Buff主Magic登记，玩家QTE资格统一由C#查询、发放和回收。

function XBuffScript1000494:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript1000494:Update(dt)
    Base.Update(self, dt)
end

function XBuffScript1000494:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript1000494:Terminate()
    Base.Terminate(self)
end

return XBuffScript1000494