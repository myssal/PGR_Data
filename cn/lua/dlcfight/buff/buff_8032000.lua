--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032000 : XBuffBase
local XBuffScript8032000 = XDlcScriptManager.RegBuffScript(8032000, "XBuffScript8032000", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 关卡原 PB2 (1.98, 4.77, 0.09) 偏移对应的世界坐标。
local TARGET_X = 1682.67
local TARGET_Y = 514.16
local TARGET_Z = 1659.45

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032000:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加 Buff 时传送，控制权转移时避免重复传送。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 只改变持有者的位置，不修改朝向或动作状态。
    self._proxy:SetNpcPositionOptimise(self._uuid, TARGET_X, TARGET_Y, TARGET_Z, false)
    -- 清除转场等待期间残留的浮空状态与竖直速度，配合原开场零重力避免持续下落。
    self._proxy:TeleportResetNpcOnGround(self._uuid)
end

return XBuffScript8032000
