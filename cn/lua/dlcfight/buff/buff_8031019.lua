--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031019 : XBuffBase
local XBuffScript8031019 = XDlcScriptManager.RegBuffScript(8031019, "XBuffScript8031019", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SUMMON_NPC_ID = 8033
local SUMMON_FORWARD_DISTANCE = 2
local SUMMON_RIGHT_DISTANCE = 2
local FORWARD_EULER = { x = 0, y = 0, z = 0 }
local RIGHT_EULER = { x = 0, y = 90, z = 0 }

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- 代理按值读取 Vector3；生成 NPC 前已复制坐标，可以跨 Buff 实例复用。
local _tempPosition = { x = 0, y = 0, z = 0 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031019:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local proxy = self._proxy
    local uuid = self._uuid
    -- Buff 初次添加时召唤一次；控制权转移时不会再次生成 NPC。
    if isGainControl or not proxy:CheckNpc(uuid) then
        return
    end

    -- 沿用自身朝向坐标：右侧 2 米、前方 2 米，不额外偏移高度。
    -- 朝向偏移接口接收欧拉角，0 度为正前方，绕 Y 轴 90 度为右侧。
    local origin = proxy:GetNpcPosition(uuid)
    local forwardPosition = proxy:GetNpcOffsetPositionByFacing(uuid, FORWARD_EULER, SUMMON_FORWARD_DISTANCE)
    local rightPosition = proxy:GetNpcOffsetPositionByFacing(uuid, RIGHT_EULER, SUMMON_RIGHT_DISTANCE)
    _tempPosition.x = forwardPosition.x + rightPosition.x - origin.x
    _tempPosition.y = origin.y
    _tempPosition.z = forwardPosition.z + rightPosition.z - origin.z
    local rotation = proxy:GetNpcRotation(uuid)
    local camp = proxy:GetNpcCamp(uuid)

    -- 挂到持有者名下，继承阵营和出生朝向；随父 NPC 切换控制权并在父 NPC 回收时一并回收。
    proxy:GenerateNpcForParent(uuid, SUMMON_NPC_ID, camp, _tempPosition, rotation)
end

return XBuffScript8031019
