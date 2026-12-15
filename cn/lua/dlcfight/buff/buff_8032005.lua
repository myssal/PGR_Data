--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032005 : XBuffBase
local XBuffScript8032005 = XDlcScriptManager.RegBuffScript(8032005, "XBuffScript8032005", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 关卡原 PB1 (2.2, -1, 40.12) 偏移对应的世界坐标。
local TARGET_X = 1701.83
local TARGET_Y = 424.72900390625
local TARGET_Z = 6796.3696
local GROUND_PROBE_HEIGHT = 3
local GROUND_RAY_DISTANCE = 15

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032005:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加 Buff 时传送，控制权转移时避免重复传送。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 从目标点上方寻找地面；没有检测到地面时不传送到半空。
    local probeY = TARGET_Y + GROUND_PROBE_HEIGHT
    local found, distance = self._proxy:GetGroundDistOptimise(TARGET_X, probeY, TARGET_Z, GROUND_RAY_DISTANCE)
    if not found then
        XLog.Error("[Buff_8032005] 未找到目标位置的地面，取消传送")
        return
    end

    self._proxy:SetNpcPositionOptimise(self._uuid, TARGET_X, probeY - distance, TARGET_Z, false)
    -- 清理传送前的浮空状态及竖直速度，避免落地后再次弹起。
    self._proxy:TeleportResetNpcOnGround(self._uuid)
end

return XBuffScript8032005
