--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031046 : XBuffBase
local XBuffScript8031046 = XDlcScriptManager.RegBuffScript(8031046, "XBuffScript8031046", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SIDE_OFFSET = -1
local FORWARD_DISTANCE = 5

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031046:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次生效时传送，控制权切换不重复执行。
    local proxy = self._proxy
    local npcUUID = self._uuid
    if isGainControl or not proxy:CheckNpc(npcUUID) then
        return
    end

    -- 持有者是玩家时使用自身位置，否则优先选择其仇恨目标中的玩家。
    local playerUUID = npcUUID
    if not proxy:IsPlayerNpc(playerUUID) then
        playerUUID = proxy:GetMaxThreatNpc(npcUUID)
        if playerUUID == 0 or not proxy:CheckNpc(playerUUID) or not proxy:IsPlayerNpc(playerUUID) or proxy:IsNpcDead(playerUUID) then
            playerUUID = 0
            for _, uuid in ipairs(proxy:GetPlayerNpcList(false)) do
                if proxy:CheckNpc(uuid) and not proxy:IsNpcDead(uuid) then
                    playerUUID = uuid
                    break
                end
            end
        end
    end

    if playerUUID == 0 or proxy:IsNpcDead(playerUUID) then
        XLog.Error("[Buff_8031046] 未找到存活的玩家，无法传送 Buff 持有者")
        return
    end

    -- 以世界零旋转的 +Z 为前、-X 为左；不随玩家朝向改变偏移方向。
    local playerX, playerY, playerZ = proxy:GetNpcPositionOptimise(playerUUID)
    proxy:SetNpcPositionOptimise(npcUUID, playerX + SIDE_OFFSET, playerY, playerZ + FORWARD_DISTANCE, false)
end

return XBuffScript8031046
