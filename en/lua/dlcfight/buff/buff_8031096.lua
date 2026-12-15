--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031096 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8031096, "XBuffScript8031096", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local FORWARD_DISTANCE = 1
local HEIGHT_OFFSET = 2.7

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 每个新 Buff 只传送一次，控制权转移时不重复传送。
    local proxy = self._proxy
    local npcUUID = self._uuid
    if isGainControl or not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end

    -- 优先使用持有者的存活玩家仇恨目标；无有效目标时取场上玩家，不包含后台角色。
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

    if playerUUID == 0 then
        XLog.Error("[Buff_8031096] 未找到存活的玩家，取消瞬移")
        return
    end

    -- 身前按玩家当前水平朝向计算，上方按世界 +Y 计算，均以玩家当前根位置为基准。
    local playerX, playerY, playerZ = proxy:GetNpcPositionOptimise(playerUUID)
    local _, playerYaw = proxy:GetNpcRotationOptimise(playerUUID)
    local yawRadians = math.rad(playerYaw)
    local targetX = playerX + math.sin(yawRadians) * FORWARD_DISTANCE
    local targetZ = playerZ + math.cos(yawRadians) * FORWARD_DISTANCE
    -- 只改变持有者的位置；不重置当前动作，不强制落地，也不改变朝向。
    proxy:SetNpcPositionOptimise(npcUUID, targetX, playerY + HEIGHT_OFFSET, targetZ, false)
end

return BuffScript
