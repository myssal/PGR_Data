--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031059 : XBuffBase
local XBuffScript8031059 = XDlcScriptManager.RegBuffScript(8031059, "XBuffScript8031059", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 关卡原 PB1 的世界坐标。
local TARGET_X = 1699.63
local TARGET_Y = 425.729
local TARGET_Z = 6756.2495

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031059:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时传送持有者，控制权转移不重复触发。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 只改变位置，保留当前朝向和动作状态。
    self._proxy:SetNpcPositionOptimise(self._uuid, TARGET_X, TARGET_Y, TARGET_Z, false)
end

return XBuffScript8031059
