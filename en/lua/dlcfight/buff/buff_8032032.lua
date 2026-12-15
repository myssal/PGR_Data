--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032032 : XBuffBase
local XBuffScript8032032 = XDlcScriptManager.RegBuffScript(8032032, "XBuffScript8032032", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 关卡原 PB2 (-4.63, 13.2, 7.13) 偏移对应的世界坐标。
local TARGET_X = 1671.84
local TARGET_Y = 519.74
local TARGET_Z = 1686.75

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032032:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在首次添加 Buff 时传送，控制权转移时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 只改变 Buff 持有者的位置，保留朝向和动作状态。
    self._proxy:SetNpcPositionOptimise(self._uuid, TARGET_X, TARGET_Y, TARGET_Z, false)
end

return XBuffScript8032032
