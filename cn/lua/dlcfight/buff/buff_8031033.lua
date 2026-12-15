--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031033 : XBuffBase
local XBuffScript8031033 = XDlcScriptManager.RegBuffScript(8031033, "XBuffScript8031033", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local FORWARD_DISTANCE = 12
local SIDE_DISTANCE = 2.5

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031033:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 初次添加时传送；控制权转移不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 优先使用当前仇恨目标；没有有效玩家目标时取场上玩家。
    local playerUUID = self._proxy:GetMaxThreatNpc(self._uuid)
    if playerUUID == 0
            or not self._proxy:CheckNpc(playerUUID)
            or not self._proxy:IsPlayerNpc(playerUUID) then
        playerUUID = 0
        for _, uuid in ipairs(self._proxy:GetPlayerNpcList(false)) do
            if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) then
                playerUUID = uuid
                break
            end
        end
    end

    if playerUUID == 0 then
        return
    end

    -- 以玩家世界位置为起点，世界零旋转时的 +Z 为前、-X 为左。
    local playerX, playerY, playerZ = self._proxy:GetNpcPositionOptimise(playerUUID)
    -- 前方 17 米、左侧 4 米；高度保持为玩家当前高度。
    -- 只移动 Buff 持有者，不修改朝向及当前动作。
    self._proxy:SetNpcPositionOptimise(self._uuid, playerX - SIDE_DISTANCE, playerY, playerZ + FORWARD_DISTANCE, false)
end

return XBuffScript8031033
