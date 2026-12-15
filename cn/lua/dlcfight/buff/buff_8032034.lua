--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032034 : XBuffBase
local XBuffScript8032034 = XDlcScriptManager.RegBuffScript(8032034, "XBuffScript8032034", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- Buff 持有者的目标世界坐标与世界欧拉角，旋转单位为度。
local TARGET_X = 6818.852
local TARGET_Y = 184.2797
local TARGET_Z = 1863.351
local TELEPORT_ROTATION_X = 0.341
local TELEPORT_ROTATION_Y = 51.534
local TELEPORT_ROTATION_Z = -0.117

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032034:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在首次添加 Buff 时传送，控制权转移时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 同步传送位置与朝向，不重置当前动作状态。
    self._proxy:SetNpcPosAndRotOptimise(self._uuid, TARGET_X, TARGET_Y, TARGET_Z, TELEPORT_ROTATION_X, TELEPORT_ROTATION_Y, TELEPORT_ROTATION_Z, false)
    -- 清除传送前的浮空状态及竖直速度，配合零重力避免演讲期间持续下落。
    self._proxy:TeleportResetNpcOnGround(self._uuid)
end

return XBuffScript8032034
