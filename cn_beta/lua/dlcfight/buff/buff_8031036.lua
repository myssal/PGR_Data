local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031036 : XBuffBase
local XBuffScript8031036 = XDlcScriptManager.RegBuffScript(8031036, "XBuffScript8031036", Base)

function XBuffScript8031036:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次生效时移除持有者；控制权转移不重复触发。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 等当前 Buff 初始化完成后再回收 NPC，不触发死亡流程。
    self._proxy:DestroyNpcDelay(self._uuid)
end

return XBuffScript8031036
