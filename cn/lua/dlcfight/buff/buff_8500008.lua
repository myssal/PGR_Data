--[[
    【脚本用途】
    施加8500008时，立即移除自身持有的8500000至8500007。

    【执行说明】
    1. 先移除8500000，使格挡主状态立即结束。
    2. 再依次移除8500001至8500007，清理格挡状态、表现及结算Buff。
    3. 移除数量传0，表示移除目标Buff的全部层数。
    4. 控制权接管时不重复执行，避免同步过程中误清理后来重新获得的Buff。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8500008 : XBuffBase
local XBuffScript8500008 = XDlcScriptManager.RegBuffScript(8500008, "XBuffScript8500008", Base)

function XBuffScript8500008:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    ------------配置------------
    self._removeBuffIds = {
        8500000, -- 格挡主状态
        8500001, -- 格挡护盾特效
        8500002, -- 格挡效果
        8500003, -- 身体效果
        8500004, -- 受击特效
        8500005, -- 预留ID，时间调整功能由Lua完成
        8500006, -- 格挡失败Buff
        8500007, -- 格挡成功Buff
    }

    ------------执行------------
    if isGainControl then
        return
    end

    -- 必须先移除8500000，再清理其终止过程中可能施加的8500007。
    for _, buffId in ipairs(self._removeBuffIds) do
        self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
    end
end

return XBuffScript8500008
