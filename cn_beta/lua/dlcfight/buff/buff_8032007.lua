local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032007 : XBuffBase
local XBuffScript8032007 = XDlcScriptManager.RegBuffScript(8032007, "XBuffScript8032007", Base)

local NEXT_BUFF_MAGIC_ID = 8032006

function XBuffScript8032007:Terminate()
    -- 无论自然到期还是提前移除，都在脚本结束时给仍存在的持有者添加 8032006。
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, NEXT_BUFF_MAGIC_ID, 1)
    end

    Base.Terminate(self)
end

return XBuffScript8032007
