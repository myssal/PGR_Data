--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032065 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032065, "XBuffScript8032065", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CENTER_SPOT_ID = 90000005
-- 与100108二阶段黑洞、落雷使用同一场地中心，偏移采用世界坐标轴。
local CENTER_OFFSET_X = 0.76
local CENTER_OFFSET_Z = 6.62
local GROUND_PROBE_HEIGHT = 8
local GROUND_RAY_DISTANCE = 30
local SERVER_GROUND_Y = 507.44
local GROUND_OFFSET_Y = 0.05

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
    local spotX, spotY, spotZ = proxy:GetSpotOptimise(CENTER_SPOT_ID)
    if spotX == 0 and spotY == 0 and spotZ == 0 then
        XLog.Error("[Buff_8032065] 缺少100108二阶段PB2点位90000005，取消场地中心传送")
        return
    end
    local centerX = spotX + CENTER_OFFSET_X
    local centerZ = spotZ + CENTER_OFFSET_Z
    local probeY = spotY + GROUND_PROBE_HEIGHT
    local found, distance = proxy:GetGroundDistOptimise(centerX, probeY, centerZ, GROUND_RAY_DISTANCE)
    -- 服务端或射线未命中时，使用当前二阶段场地已核实的地面高度。
    local centerY = SERVER_GROUND_Y + GROUND_OFFSET_Y
    if found then
        centerY = probeY - distance + GROUND_OFFSET_Y
    end
    -- 只传送Buff持有者自身，保留其朝向和当前动作，并清除浮空动量。
    proxy:SetNpcPositionOptimise(npcUUID, centerX, centerY, centerZ, false)
    proxy:TeleportResetNpcOnGround(npcUUID)
end

return BuffScript
