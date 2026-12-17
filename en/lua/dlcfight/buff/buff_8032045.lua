--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032045 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032045, "XBuffScript8032045", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TELEPORT_POSITION_X = 1681.363
local TELEPORT_POSITION_Y = 507.4603
local TELEPORT_POSITION_Z = 1695.24
local TELEPORT_ROTATION_Y = -180

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅新添加Buff时传送，控制权切换不重复执行。
    if isGainControl then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end

    -- 使用固定世界坐标和欧拉角，不重置持有者当前动作。
    proxy:SetNpcPosAndRotOptimise(npcUUID, TELEPORT_POSITION_X, TELEPORT_POSITION_Y, TELEPORT_POSITION_Z, 0, TELEPORT_ROTATION_Y, 0, false)

    -- 传送后按当前主控的自身朝向复位水平镜头，保留俯仰并覆盖旧的手动转向；其他角色不影响本端镜头。
    if npcUUID == proxy:GetLocalPlayerNpcId() then
        proxy:ResetCamera(false, 0, true)
    end
end

return BuffScript
