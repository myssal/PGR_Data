--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031054 : XBuffBase
local XBuffScript8031054 = XDlcScriptManager.RegBuffScript(8031054, "XBuffScript8031054", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TARGET_X = 1706.396
local TARGET_Y = 424.277
local TARGET_Z = 6746.36
-- 100108 关卡原 PB1 (5.50449, 0, 218.901) 偏移对应的世界朝向目标。
local FACING_TARGET_X = 1705.1344948828125
local FACING_TARGET_Z = 6975.15051171875

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031054:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时传送；控制权转移时不再次移动 NPC。
    local proxy = self._proxy
    local npcUUID = self._uuid
    if isGainControl or not proxy:CheckNpc(npcUUID) then
        return
    end

    -- 维持已有的绝对世界坐标传送落点。
    proxy:SetNpcPositionOptimise(npcUUID, TARGET_X, TARGET_Y, TARGET_Z, false)

    -- 保持原来的朝向目标，改为直接使用世界坐标。
    local dx = FACING_TARGET_X - TARGET_X
    local dz = FACING_TARGET_Z - TARGET_Z
    if dx * dx + dz * dz > 0.000001 then
        proxy:SetNpcRotationOptimise(npcUUID, 0, math.deg(math.atan(dx, dz)), 0)
    end
end

return XBuffScript8031054
