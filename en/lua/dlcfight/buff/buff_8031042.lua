local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031042 : XBuffBase
local XBuffScript8031042 = XDlcScriptManager.RegBuffScript(8031042, "XBuffScript8031042", Base)

function XBuffScript8031042:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在客户端首次添加 Buff 时发送；控制权转移不重复发送。
    if isGainControl or not XMain.IsClient or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 发送者使用 Buff 持有者的实例 UUID，通知关卡信号 1。
    self._proxy:SendCombatSignal(self._uuid, 1)
    XLog.Warning("发送信号1成功")
end

return XBuffScript8031042
