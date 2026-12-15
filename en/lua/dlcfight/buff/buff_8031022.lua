local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031022 : XBuffBase
local XBuffScript8031022 = XDlcScriptManager.RegBuffScript(8031022, "XBuffScript8031022", Base)

function XBuffScript8031022:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时移除持有者，控制权转移不会重复触发。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 延迟到当前 Buff 初始化处理结束后移除实体，不触发 NPC 死亡流程。
    self._proxy:DestroyNpcDelay(self._uuid)
end

return XBuffScript8031022
