local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032013 : XBuffBase
local XBuffScript8032013 = XDlcScriptManager.RegBuffScript(8032013, "XBuffScript8032013", Base)

function XBuffScript8032013:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在客户端首次添加 Buff 时发送；控制权转移不重复发送。
    if isGainControl or not XMain.IsClient or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 发送者使用 Buff 持有者的实例 UUID，通知关卡信号 3。
    self._proxy:SendCombatSignal(self._uuid, 3)
end

return XBuffScript8032013
