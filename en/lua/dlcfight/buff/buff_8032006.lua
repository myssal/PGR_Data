local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032006 : XBuffBase
local XBuffScript8032006 = XDlcScriptManager.RegBuffScript(8032006, "XBuffScript8032006", Base)

local INVINCIBLE_BUFF_MAGIC_ID = 8038002

function XBuffScript8032006:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时执行；控制权转移不重复添加无敌 Buff。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 8038002 是 AddBuff 效果，施加到当前 Buff 的持有者身上。
    self._proxy:ApplyMagic(self._uuid, self._uuid, INVINCIBLE_BUFF_MAGIC_ID, 1)
end

return XBuffScript8032006
