--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500078 : XBuffBase
---@field _enabled boolean
---@field _lastHit number
local XBuffScript8500078 = XDlcScriptManager.RegBuffScript(8500078, "XBuffScript8500078", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COLOR = 3
local BALL_ACTIVE = 2
local BALL_SLOT = 1
local ARMOR_OWNER_BUFF = 8500060
local HIT_FX = 8500526
local HIT_COOLDOWN = 0.1

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8500078:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._lastHit = -9999
end

function XBuffScript8500078:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 黄霸体受击子效果与060共用，不按怪物或状态树ID限制。
    self._enabled = true
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID integer
---@param targetUUID integer
---@param hitType integer
function XBuffScript8500078:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)
    if not self._enabled or targetUUID ~= self._uuid or not self:HasActiveBall()
        or not self._proxy:CheckBuffByKind(self._uuid, ARMOR_OWNER_BUFF)
        or launcherUUID == 0 or launcherUUID == self._uuid or self._proxy:CompareNpcCamp(self._uuid, launcherUUID) then
        return
    end
    local now = self._proxy:GetFightTime()
    if now - self._lastHit < HIT_COOLDOWN then
        return
    end
    self._lastHit = now
    if self._proxy:CheckNpc(launcherUUID) then
        local x, y, z = self._proxy:GetNpcPositionOptimise(launcherUUID)
        self._proxy:LookAtPositionImmediatelyOptimise(self._uuid, x, y, z)
    end
    -- 重建原特效实例；覆盖或退出只清本次霸体的受击表现。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, HIT_FX, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, HIT_FX, 1)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript8500078:Terminate()
    if self._enabled then
        if self._proxy:CheckNpc(self._uuid) then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, HIT_FX, 0)
        end
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean
function XBuffScript8500078:HasActiveBall()
    local ball = self._proxy:GetBallSlotContext(BALL_SLOT, self._uuid)
    return ball.Color == COLOR and ball.State == BALL_ACTIVE
end

return XBuffScript8500078
