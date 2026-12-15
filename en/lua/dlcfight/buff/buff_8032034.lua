--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032034 : XBuffBase
local XBuffScript8032034 = XDlcScriptManager.RegBuffScript(8032034, "XBuffScript8032034", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 三阶段原 PB3 (-12.18, 0.15, 34.1) 偏移对应的世界坐标。
local TARGET_X = 6812.1196
local TARGET_Y = 173.855
local TARGET_Z = 1857.9325
local TELEPORT_ROTATION_Y = -45

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032034:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在首次添加 Buff 时传送，控制权转移时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 同步传送位置与朝向，不重置当前动作状态。
    self._proxy:SetNpcPosAndRotOptimise(self._uuid, TARGET_X, TARGET_Y, TARGET_Z, 0, TELEPORT_ROTATION_Y, 0, false)
end

return XBuffScript8032034
