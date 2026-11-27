--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031013 : XBuffBase
---@field _elapsed number
---@field _startX number
---@field _startY number
---@field _startZ number
---@field _centerX number
---@field _centerY number
---@field _centerZ number
local XBuffScript8031013 = XDlcScriptManager.RegBuffScript(8031013, "XBuffScript8031013", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local min = math.min
local sin = math.sin
local cos = math.cos
local pi = math.pi

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DURATION = 2.5
local ORBIT_RADIUS = 1.2
local ORBIT_TURNS = 1.5

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031013:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._elapsed = 0
    self._startX, self._startY, self._startZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local success, centerX, centerY, centerZ = self._proxy:TryGetSelfBuffSourceMissilePositionOptimise()
    if success then
        -- 命中时固定子弹中心，避免移动过程中目标点发生漂移。
        self._centerX, self._centerY, self._centerZ = centerX, centerY, centerZ
    else
        XLog.Error("[Buff_8031013] 找不到来源子弹，退回玩家起点绕圈，BuffUUID=" .. self._buffUUID)
        self._centerX, self._centerY, self._centerZ = self._startX, self._startY, self._startZ
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8031013:Update(dt)
    Base.Update(self, dt)
    if not self._centerX or not dt or dt <= 0 then
        return
    end

    self._elapsed = min(self._elapsed + dt, DURATION)
    local progress = self._elapsed / DURATION
    -- 绕圈半径在首尾归零，圆心从玩家起点线性移动到子弹中心。
    local radius = ORBIT_RADIUS * sin(pi * progress)
    local angle = 2 * pi * ORBIT_TURNS * progress
    local targetX = self._startX + (self._centerX - self._startX) * progress + radius * cos(angle)
    local targetY = self._startY + (self._centerY - self._startY) * progress
    local targetZ = self._startZ + (self._centerZ - self._startZ) * progress + radius * sin(angle)
    local currentX, currentY, currentZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    -- MoveNpc 使用相对位移；读取当前位置可抵消同帧的其他移动。
    self._proxy:MoveNpcOptimise(self._uuid, targetX - currentX, targetY - currentY, targetZ - currentZ)
end

return XBuffScript8031013
