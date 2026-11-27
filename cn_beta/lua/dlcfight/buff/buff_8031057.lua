--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031057 : XBuffBase
local XBuffScript8031057 = XDlcScriptManager.RegBuffScript(8031057, "XBuffScript8031057", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031057:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时销毁持有者，控制权转移不重复触发。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 延迟移除持有者，避免 Buff 初始化尚未结束时清空 NPC。
    self._proxy:DestroyNpcDelay(self._uuid)
end

return XBuffScript8031057
