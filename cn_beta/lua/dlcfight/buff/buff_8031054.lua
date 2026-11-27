--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031054 : XBuffBase
local XBuffScript8031054 = XDlcScriptManager.RegBuffScript(8031054, "XBuffScript8031054", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TARGET_X = 1706.396
local TARGET_Y = 424.277
local TARGET_Z = 6746.36
local FACING_TARGET_OFFSET_X = 5.50449
local FACING_TARGET_OFFSET_Z = 218.901
local ANCHOR_SPOT_NAME = "PB1"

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

    -- 截图显示的是绝对世界坐标，传送时不再叠加 PB1 的位置。
    proxy:SetNpcPositionOptimise(npcUUID, TARGET_X, TARGET_Y, TARGET_Z, false)

    -- 维持原有的 PB1 相对朝向目标，只调整传送落点。
    local anchorX, _, anchorZ = proxy:GetSpotByNameOptimise(ANCHOR_SPOT_NAME)
    local dx = anchorX + FACING_TARGET_OFFSET_X - TARGET_X
    local dz = anchorZ + FACING_TARGET_OFFSET_Z - TARGET_Z
    if dx * dx + dz * dz > 0.000001 then
        proxy:SetNpcRotationOptimise(npcUUID, 0, math.deg(math.atan(dx, dz)), 0)
    end
end

return XBuffScript8031054
