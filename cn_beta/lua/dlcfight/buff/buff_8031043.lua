--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031043 : XBuffBase
local XBuffScript8031043 = XDlcScriptManager.RegBuffScript(8031043, "XBuffScript8031043", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ANCHOR_SPOT_NAME = "PB1"
local OFFSET_X = 2.2
local OFFSET_Y = 2
local OFFSET_Z = 20.12
local GROUND_PROBE_HEIGHT = 3
local GROUND_RAY_DISTANCE = 15

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031043:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在首次添加时传送；控制权变化时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- Buff 在玩家身上时传送该玩家；否则优先传送持有者的一仇玩家。
    local playerUUID = self._uuid
    if not self._proxy:IsPlayerNpc(playerUUID) then
        playerUUID = self._proxy:GetMaxThreatNpc(self._uuid)
        if playerUUID == 0 or not self._proxy:CheckNpc(playerUUID)
                or not self._proxy:IsPlayerNpc(playerUUID) or self._proxy:IsNpcDead(playerUUID) then
            playerUUID = 0
            for _, uuid in ipairs(self._proxy:GetPlayerNpcList(false)) do
                if self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
                    playerUUID = uuid
                    break
                end
            end
        end
    end

    if playerUUID == 0 or self._proxy:IsNpcDead(playerUUID) then
        return
    end

    -- 沿用 PB1 相对偏移；点位不存在时接口返回世界原点。
    local anchorX, anchorY, anchorZ = self._proxy:GetSpotByNameOptimise(ANCHOR_SPOT_NAME)
    local targetX = anchorX + OFFSET_X
    local targetY = anchorY + OFFSET_Y
    local targetZ = anchorZ + OFFSET_Z

    -- 地面射线仅客户端可用；未命中时保留目标高度，仍执行传送。
    if XMain.IsClient then
        local found, distance = self._proxy:GetGroundDistOptimise(targetX, targetY + GROUND_PROBE_HEIGHT, targetZ, GROUND_RAY_DISTANCE)
        if found then
            targetY = targetY + GROUND_PROBE_HEIGHT - distance
        end
    end

    self._proxy:SetNpcPositionOptimise(playerUUID, targetX, targetY, targetZ, false)
    -- 清理玩家传送前的浮空状态和竖直速度。
    self._proxy:TeleportResetNpcOnGround(playerUUID)
end

return XBuffScript8031043
