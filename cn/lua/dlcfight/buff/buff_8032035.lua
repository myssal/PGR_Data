--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032035 : XBuffBase
local XBuffScript8032035 = XDlcScriptManager.RegBuffScript(8032035, "XBuffScript8032035", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 100108 三阶段原 PB3 (10.381238, 2.155, 25.37648) 偏移对应的世界坐标。
local TARGET_X = 6834.68115234375
local TARGET_Y = 175.86000061035156
local TARGET_Z = 1849.208984375
local FALLBACK_ROTATION_Y = 3.9

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032035:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在首次添加 Buff 时传送，控制权转移时不重复执行。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 优先朝向最大仇恨的玩家，未取得目标时查找场上的有效玩家。
    local playerUUID = self._proxy:GetMaxThreatNpc(self._uuid)
    if not playerUUID or playerUUID == 0
            or not self._proxy:CheckNpc(playerUUID)
            or not self._proxy:IsPlayerNpc(playerUUID) then
        playerUUID = nil
        local playerList = self._proxy:GetPlayerNpcList(false)
        if playerList then
            for _, uuid in ipairs(playerList) do
                if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) then
                    playerUUID = uuid
                    break
                end
            end
        end
    end

    -- 以传送后的坐标计算水平朝向；没有有效玩家时沿用原先的固定朝向。
    local rotationY = FALLBACK_ROTATION_Y
    if playerUUID then
        local playerPosition = self._proxy:GetNpcPosition(playerUUID)
        if playerPosition then
            local dx = playerPosition.x - TARGET_X
            local dz = playerPosition.z - TARGET_Z
            if dx * dx + dz * dz > 0.000001 then
                rotationY = math.deg(math.atan(dx, dz))
            end
        end
    end

    self._proxy:SetNpcPosAndRotOptimise(self._uuid, TARGET_X, TARGET_Y, TARGET_Z, 0, rotationY, 0, false)
end

return XBuffScript8032035
