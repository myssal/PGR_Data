local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032018 : XBuffBase
local XBuffScript8032018 = XDlcScriptManager.RegBuffScript(8032018, "XBuffScript8032018", Base)

function XBuffScript8032018:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在客户端首次添加 Buff 时发送；控制权转移不重复发送。
    if isGainControl or not XMain.IsClient or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 发送者使用 Buff 持有者的实例 UUID，通知关卡信号 8。
    self._proxy:SendCombatSignal(self._uuid, 8)
end

return XBuffScript8032018
