--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032067 : XBuffBase
---@field _checkElapsedTime number 距离上次范围检测的累计时间
local XBuffScript8032067 = XDlcScriptManager.RegBuffScript(8032067, "XBuffScript8032067", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 中心位置为 (1681.48, 506.54, 1696.32)，圆形区域只比较 XZ 平面距离，不限制高度。
local CENTER_X = 1681.48
local CENTER_Z = 1696.32
local RADIUS_SQUARED = 11.5 * 11.5
local CHECK_INTERVAL = 0.5
local OUTSIDE_BUFF_ID = 8032068

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032067:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._checkElapsedTime = 0
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本帧逻辑时间
function XBuffScript8032067:Update(dt)
    Base.Update(self, dt)

    if dt <= 0 then
        return
    end

    local elapsedTime = self._checkElapsedTime + dt
    if elapsedTime < CHECK_INTERVAL then
        self._checkElapsedTime = elapsedTime
        return
    end

    -- 保留不足一个检测周期的余量；长帧只检测当前位置一次，不补发重复判定。
    self._checkElapsedTime = elapsedTime % CHECK_INTERVAL
    local proxy = self._proxy
    local npcUUID = self._uuid
    local positionX, _, positionZ = proxy:GetNpcPositionOptimise(npcUUID)
    local offsetX = positionX - CENTER_X
    local offsetZ = positionZ - CENTER_Z
    if offsetX * offsetX + offsetZ * offsetZ > RADIUS_SQUARED and proxy:GetBuffStacks(npcUUID, OUTSIDE_BUFF_ID) == 0 then
        -- 8032068 由后续传送逻辑移除，本脚本不在回到圈内时清除或重复刷新。
        proxy:ApplyMagic(npcUUID, npcUUID, OUTSIDE_BUFF_ID, 1)
    end
end

return XBuffScript8032067
