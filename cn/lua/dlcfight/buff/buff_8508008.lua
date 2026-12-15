--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8508008 : XBuffBase
---@field _phase integer 0等待首次执行，1等待后续子弹，2结束。
---@field _elapsedTime number 首颗预警发射后的累计秒数。
---@field _targetPositionX number 本次锁定的目标位置X。
---@field _targetPositionY number 本次锁定的目标位置Y。
---@field _targetPositionZ number 本次锁定的目标位置Z。
local XBuffScript8508008 = XDlcScriptManager.RegBuffScript(8508008, "XBuffScript8508008", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Error = XLog.Error

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local LAUNCHER_ID = 8500003 -- 四颗子弹统一使用此发射器。
local WARNING_MISSILE_ID = 8508003 -- 首颗预警，记录目标位置后立即发射。
local SECOND_WARNING_MISSILE_ID = 8508004 -- 0.9秒后的预警光。
local ATTACK_EFFECT_MISSILE_ID = 8508217 -- 0.9秒后的攻击特效。
local DAMAGE_MISSILE_ID = 8508002 -- 0.9秒后的远程拳伤害。
local FOLLOWUP_DELAY_SECONDS = 0.9 -- 三颗后续子弹共用延迟，秒。
local MISSILE_LEVEL = 1

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8508008:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 初始化只记录状态，首个逻辑帧才锁定目标并发射预警。
    self._phase = 0
    self._elapsedTime = 0
    self._targetPositionX = 0
    self._targetPositionY = 0
    self._targetPositionZ = 0
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8508008:Update(dt)
    Base.Update(self, dt)
    if self._phase == 2 or dt <= 0 then
        return
    end
    if self._proxy:IsNpcDead(self._uuid) then
        self._phase = 2
        return
    end
    if self._phase == 0 then
        local targetUUID = self._proxy:GetFightTargetId(self._uuid)
        if targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
            targetUUID = self._proxy:GetMaxThreatNpc(self._uuid)
            if targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
                self._phase = 2
                return
            end
        end
        self._targetPositionX, self._targetPositionY, self._targetPositionZ = self._proxy:GetNpcPositionOptimise(targetUUID)
        self._phase = 1
        self._elapsedTime = 0
        self:LaunchTargetMissile(WARNING_MISSILE_ID)
        return
    end
    self._elapsedTime = self._elapsedTime + dt
    if self._elapsedTime >= FOLLOWUP_DELAY_SECONDS then
        self._phase = 2
        -- 固定在首颗预警记录的位置，玩家移动后不重新追踪。
        self:LaunchTargetMissile(SECOND_WARNING_MISSILE_ID)
        self:LaunchTargetMissile(ATTACK_EFFECT_MISSILE_ID)
        self:LaunchTargetMissile(DAMAGE_MISSILE_ID)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param missileId integer
function XBuffScript8508008:LaunchTargetMissile(missileId)
    local positionX = self._targetPositionX
    local positionY = self._targetPositionY
    local positionZ = self._targetPositionZ
    local success = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, LAUNCHER_ID, missileId, positionX, positionY, positionZ, positionX, positionY, positionZ, MISSILE_LEVEL)
    if not success then
        Error("[Buff_8508008] 子弹创建失败，子弹ID=" .. missileId)
    end
end

return XBuffScript8508008
