--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8039010 : XBuffBase
---@field _moving boolean 是否继续执行本Buff的前移
---@field _directionX number 首次生效时确定的水平飞行方向X分量
---@field _directionZ number 首次生效时确定的水平飞行方向Z分量
local BuffScript = XDlcScriptManager.RegBuffScript(8039010, "XBuffScript8039010", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MOVE_SPEED = 60 -- 每秒沿固定航向飞行的米数。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 初次添加和控制权接管都继续移动，不补算失去控制权期间的位移。
    self._moving = true
    if isGainControl and self._directionX and self._directionZ then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not isGainControl then
        -- 只读取本次动作的技能目标，不用相机目标或最大仇恨目标替代。
        local npc = proxy.Level:GetActor(npcUUID)
        local action = npc.SkillActionComponent.CurrentSkillAction
        if action then
            local target = action.UnifiedTarget
            if target and target.IsValid then
                local targetPosition = target.Position
                local _, positionY = proxy:GetNpcPositionOptimise(npcUUID)
                proxy:SetNpcFaceToPositionOptimise(npcUUID, targetPosition.x, positionY, targetPosition.z)
            end
        end
    end

    -- 无有效技能目标时沿当前朝向前飞；镜像端首次接管沿同步朝向恢复，不重新瞄准。
    local _, yaw = proxy:GetNpcRotationOptimise(npcUUID)
    local yawRadians = math.rad(yaw)
    self._directionX = math.sin(yawRadians)
    self._directionZ = math.cos(yawRadians)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次Buff更新经过的逻辑时间，已包含配置要求的时间缩放
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._moving or dt <= 0 then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        self._moving = false
        return
    end

    -- 飞行Buff直接推进逻辑世界坐标，不依赖碰撞控制器，避免控制器未启用时没有位移。
    local positionX, positionY, positionZ = proxy:GetNpcPositionOptimise(npcUUID)
    local distance = MOVE_SPEED * dt
    -- 只使用出生时缓存的航向，不再读取朝向或追踪目标；保留高度、动作和无碰撞前移方式。
    proxy:SetNpcPositionOptimise(npcUUID, positionX + self._directionX * distance, positionY, positionZ + self._directionZ * distance, false)
end

---@return nil
function BuffScript:CancelControl()
    self._moving = false
    BuffBase.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    -- 停止本Buff后续位移，不中断技能、导航或其他来源的移动。
    self._moving = false
    BuffBase.Terminate(self)
end

return BuffScript
