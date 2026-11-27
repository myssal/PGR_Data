local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032012 : XBuffBase
local XBuffScript8032012 = XDlcScriptManager.RegBuffScript(8032012, "XBuffScript8032012", Base)

function XBuffScript8032012:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在客户端首次添加 Buff 时发送；控制权转移不重复发送。
    if isGainControl or not XMain.IsClient or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 发送者使用 Buff 持有者的实例 UUID，通知关卡信号 2。
    self._proxy:SendCombatSignal(self._uuid, 2)
end

return XBuffScript8032012
