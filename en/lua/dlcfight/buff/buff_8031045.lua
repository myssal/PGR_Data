--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031045 : XBuffBase
local XBuffScript8031045 = XDlcScriptManager.RegBuffScript(8031045, "XBuffScript8031045", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 关卡原 PB1 (3.2, 2.2, 42.12) 偏移对应的世界坐标。
local TARGET_X = 1702.83
local TARGET_Y = 427.92900390625
local TARGET_Z = 6798.3696
local GROUND_PROBE_HEIGHT = 3
local GROUND_RAY_DISTANCE = 15

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031045:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时传送；控制权转移时不再次移动 NPC。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local targetY = TARGET_Y

    -- 地面射线仅客户端可用；未命中时仍按原坐标传送。
    if XMain.IsClient then
        local found, distance = self._proxy:GetGroundDistOptimise(TARGET_X, targetY + GROUND_PROBE_HEIGHT, TARGET_Z, GROUND_RAY_DISTANCE)
        if found then
            targetY = targetY + GROUND_PROBE_HEIGHT - distance
        end
    end

    -- 保留持有者原有朝向与动作，传送后清理旧的浮空状态和竖直速度。
    self._proxy:SetNpcPositionOptimise(self._uuid, TARGET_X, targetY, TARGET_Z, false)
    self._proxy:TeleportResetNpcOnGround(self._uuid)
end

return XBuffScript8031045
