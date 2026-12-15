--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032074 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032074, "XBuffScript8032074", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local GROUND_RAY_DISTANCE = 200
local GROUND_OFFSET_Y = 0.05

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 每次新加Buff立即落地一次；控制权迁移时不重复移动。
    if isGainControl then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    local posX, posY, posZ = proxy:GetNpcPositionOptimise(npcUUID)
    local found, distance = proxy:GetGroundDistOptimise(posX, posY, posZ, GROUND_RAY_DISTANCE)
    if not found then
        XLog.Error(string.format("[Buff_8032074] 持有者%d正下方%d米内未检测到地面，取消落地；当前位置(%.3f, %.3f, %.3f)", npcUUID, GROUND_RAY_DISTANCE, posX, posY, posZ))
        return
    end
    -- 只向下贴地，保留X/Z、朝向和当前动作；已经贴地时不额外抬高位置。
    if distance > GROUND_OFFSET_Y then
        proxy:SetNpcPositionOptimise(npcUUID, posX, posY - distance + GROUND_OFFSET_Y, posZ, false)
    end
    proxy:TeleportResetNpcOnGround(npcUUID)
end

return BuffScript
