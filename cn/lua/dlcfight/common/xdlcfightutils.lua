--2.0/Relink战斗 common func
local XDlcFightUtils = {}

--local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

--region 向量基础计算

---@desc 计算向量模长2D
function XDlcFightUtils.GetVecMag(vec3)
    local x = vec3.x
    local z = vec3.z
    -- XZ平面模长，忽略Y
    return math.sqrt(x*x + z*z)
end

---@desc 向量归一化2D
function XDlcFightUtils.NormalizeXZ(vec3)
    local mag = XDlcFightUtils.GetVecMag(vec3)
    local outVec = {x=0, y=0 , z=0}
    if mag < 0.001 then
        outVec.x = 0
        outVec.z = 1
    else
        outVec.x = vec3.x / mag
        outVec.z = vec3.z / mag
    end
    return outVec
end

function XDlcFightUtils.GetWorldYawOffsetVec3(vec3)
    local vec3XZ = {
        x = vec3.x,
        y = 0,
        z = vec3.z,
    }
    local mag = XDlcFightUtils.GetVecMag(vec3XZ)
    if mag < 0.001 then
        return 0 --无方向默认朝前
    end
    ---弧度转角度
    local yawRad = math.atan(vec3XZ.x, vec3XZ.z)
    local yawDeg = math.deg(yawRad)
    return yawDeg
end

--endregion

--region 位置角度计算

---@desc 给两坐标点，计算起点指向终点的向量在世界坐标系XZ平面相对坐标系原点的欧拉角旋转
function XDlcFightUtils.GetWorldYawOffsetPosToPos(basePos, lookPos)
    local dir = {
        x = lookPos.x - basePos.x,
        y = 0,
        z = lookPos.z - basePos.z
    }
    local yawDeg = XDlcFightUtils.GetWorldYawOffsetVec3(dir)
    return yawDeg
end

---@desc 获取传入坐标看向目标坐标的视线向量在xz面旋转指定角度后的方向上，偏移指定距离后的世界位置
---@desc 等价于主线的行为类型：坐标到坐标偏转角度长度的坐标
---@param basePosition Vector3 基准位置
---@param TargetPosition Vector3 目标位置
---@param rotateAngle Vector3 转向欧拉角
---@param distance number 在旋转后方向上的多远距离取位置
---@return Vector3
function XDlcFightUtils.GetPositionOffsetPosition(basePosition, TargetPosition, rotateAngle, distance)
    ---生成基准位置指向目标位置的方向向量，消除高度差只保留XZ水平面
    local dirToTarget = {
        x = TargetPosition.x - basePosition.x,
        y = 0,
        z = TargetPosition.z - basePosition.z
    }

    ---归一化为单位向量
    local dirMag = XDlcFightUtils.GetVecMag(dirToTarget)
    if dirMag < 0.001 then
        return basePosition --防呆，零向量时直接返回base位置
    end
    local unitDir = XDlcFightUtils.NormalizeXZ(dirToTarget)
    ---计算旋转后的朝向
    local angleXZ = rotateAngle.y
    local rad = math.rad(angleXZ)
    local cosR = math.cos(rad)
    local sinR = math.sin(rad)
    local rotX = unitDir.x * cosR + unitDir.z * sinR
    local rotZ = -unitDir.x * sinR + unitDir.z * cosR

    local finalPosition = {x=(basePosition.x + rotX * distance), y=0, z=(basePosition.z + rotZ * distance)}
    return finalPosition
end

---@desc 计算指定Npc面向在XZ平面上旋转至看向目标Npc所需的Yaw偏移
---@param fightScript XFightBase 当前脚本实例
---@param selfNpcUUID int 自身NpcUUID
---@param targetNpcUUID int 目标NpcUUID
---@return number
function XDlcFightUtils.GetRotateOffsetFromSelfFaceToTargetNpcXZ(fightScript, baseNpcUUID, targetNpcUUID)
    local selfPosition = fightScript._proxy:GetNpcPosition(baseNpcUUID)
    local targetPosition = fightScript._proxy:GetNpcPosition(targetNpcUUID)
    local dirToTarget = {
        x = targetPosition.x - selfPosition.x,
        y = 0,
        z = targetPosition.z - selfPosition.z,
    }

    if XDlcFightUtils.GetVecMag(dirToTarget) < 0.001 then
        return 0
    end

    local targetYaw = XDlcFightUtils.GetWorldYawOffsetPosToPos(selfPosition, targetPosition)
    local selfYaw = fightScript._proxy:GetNpcRotation(baseNpcUUID).y
    local yawOffset = targetYaw - selfYaw

    while yawOffset > 180 do
        yawOffset = yawOffset - 360
    end
    while yawOffset <= -180 do
        yawOffset = yawOffset + 360
    end

    return yawOffset
end

--endregion

--region 随机值
---@desc 两数字随机二选一
function XDlcFightUtils.RollAB(fightScript, number1, number2, Weight1, Weight2)
    local number1Prob = Weight1 / (Weight1 + Weight2)
    local randomTemp = fightScript._proxy:RandomFloat(0.0, 1.0)
    if number1Prob > randomTemp then
        return number1
    else
        return number2
    end
end
--endregion


return XDlcFightUtils
