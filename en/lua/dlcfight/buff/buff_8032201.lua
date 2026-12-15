--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032201 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032201, "XBuffScript8032201", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MIN_RADIUS = 7
local MAX_RADIUS = 12
local HALF_ANGLE = 40

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 仅在新添加Buff时传送；控制权切换不重新抽取落点。
    if isGainControl then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    -- 玩家持有时以自身为基准；其它单位优先使用仇恨玩家，无有效仇恨玩家时取本端玩家。
    local playerUUID = npcUUID
    if not proxy:IsPlayerNpc(playerUUID) then
        playerUUID = proxy:GetMaxThreatNpc(npcUUID)
        if playerUUID == 0 or not proxy:CheckNpc(playerUUID) or not proxy:IsPlayerNpc(playerUUID) or proxy:IsNpcDead(playerUUID) then
            playerUUID = proxy:GetLocalPlayerNpcId()
        end
    end
    if playerUUID == 0 or not proxy:CheckNpc(playerUUID) or not proxy:IsPlayerNpc(playerUUID) or proxy:IsNpcDead(playerUUID) then
        XLog.Error(string.format("[Buff_8032201] 持有者%d未找到存活玩家，取消扇形随机传送", npcUUID))
        return
    end
    local playerX, playerY, playerZ = proxy:GetNpcPositionOptimise(playerUUID)
    local _, playerYaw = proxy:GetNpcRotationOptimise(playerUUID)
    -- 半径平方均匀取样，使环形扇区内各处的单位面积概率一致；80度为总张角。
    local radius = math.sqrt(proxy:RandomFloat(MIN_RADIUS * MIN_RADIUS, MAX_RADIUS * MAX_RADIUS))
    local angleRadians = math.rad(playerYaw + proxy:RandomFloat(-HALF_ANGLE, HALF_ANGLE))
    local targetX = playerX + math.sin(angleRadians) * radius
    local targetZ = playerZ + math.cos(angleRadians) * radius
    -- 高度沿用玩家根位置；只改变持有者位置，保留朝向、当前动作和空地状态。
    proxy:SetNpcPositionOptimise(npcUUID, targetX, playerY, targetZ, false)
end

return BuffScript
