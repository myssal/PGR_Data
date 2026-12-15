--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032075 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032075, "XBuffScript8032075", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 截图中指定的世界位置，不进行相对偏移或地面高度修正。
local TELEPORT_POSITION_X = 1690.66
local TELEPORT_POSITION_Y = 507.4603
local TELEPORT_POSITION_Z = 1686.81

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因获得控制权初始化
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加Buff时传送持有者，控制权转移时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 只设置世界位置，保持原有旋转和当前动作状态。
    self._proxy:SetNpcPositionOptimise(self._uuid, TELEPORT_POSITION_X, TELEPORT_POSITION_Y, TELEPORT_POSITION_Z, false)
end

return BuffScript
