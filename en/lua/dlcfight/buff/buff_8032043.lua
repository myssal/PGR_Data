--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032043 : XBuffBase
---@field _moving boolean 是否继续执行本 Buff 的水平移动
---@field _frameDriver XChar8032|false 持有者的逐帧驱动；false 表示未绑定
local BuffScript = XDlcScriptManager.RegBuffScript(8032043, "XBuffScript8032043", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local rad = math.rad
local sin = math.sin
local cos = math.cos

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MOVE_SPEED = 60
local SIDE_SIGN = -1
local NPC_SCRIPT_TYPE = 3
local FRAME_DRIVER_SCRIPT_ID = 8032

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 接管后继续移动，不补算失去控制权期间的位移。
    self._moving = true
    self._frameDriver = false
    self:BindFrameDriver()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次 Buff 定时更新经过的时间，单位秒
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._moving or dt <= 0 then
        return
    end

    -- Buff 默认每 0.05 秒更新；已绑定角色逐帧入口时，禁止在这里再次产生位移。
    if self:BindFrameDriver() then
        return
    end
    -- 其他未接入逐帧入口的持有者保留原有移动，不强制挂载额外角色脚本。
    self:MoveHorizontal(dt)
end

function BuffScript:CancelControl()
    self._moving = false
    self:UnbindFrameDriver()
    Base.CancelControl(self)
end

function BuffScript:Terminate()
    -- 先解除角色对本脚本的引用，避免 Buff 代理回收后仍被逐帧调用。
    self._moving = false
    self:UnbindFrameDriver()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean 是否已由持有者的逐帧入口驱动
function BuffScript:BindFrameDriver()
    if self._frameDriver then
        -- 角色接管控制权时可能重置入口，在定时更新中恢复绑定即可。
        self._frameDriver:SetHorizontalMoveBuff(self)
        return true
    end

    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return false
    end
    local hasScript, scriptProxy = npc.ScriptComponent:TryGetScript(NPC_SCRIPT_TYPE, FRAME_DRIVER_SCRIPT_ID)
    if not hasScript then
        return false
    end
    local driver = scriptProxy.Script
    if not driver then
        return false
    end

    self._frameDriver = driver
    driver:SetHorizontalMoveBuff(self)
    return true
end

function BuffScript:UnbindFrameDriver()
    if self._frameDriver then
        self._frameDriver:ClearHorizontalMoveBuff(self)
        self._frameDriver = false
    end
end

---@param dt number 本次移动经过的时间，单位秒；由角色入口保留 Buff 原有的时间缩放
---@return boolean 本 Buff 是否仍可继续移动
function BuffScript:MoveHorizontal(dt)
    if not self._moving then
        return false
    end
    if dt <= 0 then
        return true
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return false
    end

    -- 使用持有者当前水平朝向的左侧，不修改朝向、动作、竖直运动或其他系统的移动。
    local _, yaw = proxy:GetNpcRotationOptimise(npcUUID)
    local yawRadians = rad(yaw)
    local distance = SIDE_SIGN * MOVE_SPEED * dt
    proxy:MoveNpcOptimise(npcUUID, cos(yawRadians) * distance, 0, -sin(yawRadians) * distance)
    return true
end

return BuffScript
