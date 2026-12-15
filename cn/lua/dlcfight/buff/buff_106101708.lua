local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101708 : XBuffBase
local XBuffScript106101708 = XDlcScriptManager.RegBuffScript(106101708, "XBuffScript106101708", Base)

local CritRateUpMagic = 106101805
local WeakSuperArmorMagic = 106101806

function XBuffScript106101708:Terminate()
    Base.Terminate(self)

    -- 106101708：天赋移除时清理其通过圈内增幅触发的残留效果。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, CritRateUpMagic, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, WeakSuperArmorMagic, 0)
end

return XBuffScript106101708
