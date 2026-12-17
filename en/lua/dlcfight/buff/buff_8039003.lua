--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8039003 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8039003, "XBuffScript8039003", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BREAK_STATE_CONDITION_NONE = 0 -- ENpcBreakStateCondition.None，不限制当前韧性状态。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅新添加Buff时恢复一次，控制权接管不重复恢复。
    if isGainControl then
        return
    end

    local proxy = self._proxy
    local currentGauge, maxGauge = proxy:GetNpcBreakGauge(self._uuid)
    if currentGauge == maxGauge then
        return
    end

    if not proxy:SetNpcBreakGaugeOptimise(self._uuid, maxGauge, BREAK_STATE_CONDITION_NONE) then
        XLog.Error("[Buff8039003] 恢复持有者韧性失败。持有者：", self._uuid, "，当前韧性：", currentGauge, "，韧性上限：", maxGauge)
    end
end

return BuffScript
