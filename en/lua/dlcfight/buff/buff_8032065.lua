--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032065 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032065, "XBuffScript8032065", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 直接使用指定世界坐标，不再依赖PB2点位、偏移或地面射线。
local TELEPORT_POSITION_X = 1682.67
local TELEPORT_POSITION_Y = 507.5
local TELEPORT_POSITION_Z = 1687.45

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 每个新Buff仅传送一次，控制权转移时不重新传送。
    if isGainControl then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    -- 只传送Buff持有者自身，保留其朝向和当前动作，并清除浮空动量。
    proxy:SetNpcPositionOptimise(npcUUID, TELEPORT_POSITION_X, TELEPORT_POSITION_Y, TELEPORT_POSITION_Z, false)
    proxy:TeleportResetNpcOnGround(npcUUID)
end

return BuffScript
