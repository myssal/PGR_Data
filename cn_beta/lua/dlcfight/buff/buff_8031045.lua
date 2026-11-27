--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031045 : XBuffBase
local XBuffScript8031045 = XDlcScriptManager.RegBuffScript(8031045, "XBuffScript8031045", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 优先相对当前关卡 PB1 点位偏移；没有 PB1 时以世界原点为基准。
local ANCHOR_SPOT_NAME = "PB1"
local OFFSET_X = 3.2
local OFFSET_Y = 2.2
local OFFSET_Z = 42.12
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

    -- 点位不存在时接口返回零坐标，直接以世界原点为基准。
    local anchorX, anchorY, anchorZ = self._proxy:GetSpotByNameOptimise(ANCHOR_SPOT_NAME)
    local targetX = anchorX + OFFSET_X
    local targetY = anchorY + OFFSET_Y
    local targetZ = anchorZ + OFFSET_Z

    -- 地面射线仅客户端可用；未命中时仍按原坐标传送。
    if XMain.IsClient then
        local found, distance = self._proxy:GetGroundDistOptimise(targetX, targetY + GROUND_PROBE_HEIGHT, targetZ, GROUND_RAY_DISTANCE)
        if found then
            targetY = targetY + GROUND_PROBE_HEIGHT - distance
        end
    end

    -- 保留持有者原有朝向与动作，传送后清理旧的浮空状态和竖直速度。
    self._proxy:SetNpcPositionOptimise(self._uuid, targetX, targetY, targetZ, false)
    self._proxy:TeleportResetNpcOnGround(self._uuid)
end

return XBuffScript8031045
