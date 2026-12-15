--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031122 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8031122, "XBuffScript8031122", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 负角度使镜头从玩家右后方观察：玩家偏左，锁定目标偏右。
local CAMERA_YAW_OFFSET = -31
local DIRECTION_EPSILON_SQR = 0.000001

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---首次添加时设置一次水平朝向；控制权交接不重播，不接管后续跟随、距离或高度。
---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if isGainControl or not XMain.IsClient then
        return
    end
    local proxy = self._proxy
    local playerUUID = proxy:GetLocalPlayerNpcId()
    -- 镜头属于当前受控玩家，Buff施加给Boss或其他玩家时不影响本端。
    if playerUUID == 0 or self._uuid ~= playerUUID then
        return
    end
    local camera = CS.StatusSyncFight.XFightRLManager.Camera
    if camera == nil then
        XLog.Error("Buff8031122设置水平朝向失败：当前战斗相机不存在")
        return
    end
    local yaw = 0
    local hasTargetDirection = false
    local targetUID = proxy:GetLockTarget()
    if targetUID ~= 0 then
        local playerX, _, playerZ = proxy:GetNpcPositionOptimise(playerUUID)
        local targetX, _, targetZ = proxy:GetSearchTargetPositionOptimise(targetUID)
        local deltaX = targetX - playerX
        local deltaZ = targetZ - playerZ
        if deltaX * deltaX + deltaZ * deltaZ > DIRECTION_EPSILON_SQR then
            yaw = math.deg(math.atan(deltaX, deltaZ))
            hasTargetDirection = true
        end
    end
    -- 无锁定目标或双方水平位置重合时，以玩家自身朝向作为基准。
    if not hasTargetDirection then
        local _, playerYaw = proxy:GetNpcRotationOptimise(playerUUID)
        yaw = playerYaw
    end
    -- 先结束旧的拖拽旋转覆盖，再直接设置世界Yaw；不叠加局部旋转，也不切换自定义镜头模式。
    camera:EndRotationOverride()
    camera:SetCameraYaw((yaw + CAMERA_YAW_OFFSET) % 360, true)
end

return BuffScript
