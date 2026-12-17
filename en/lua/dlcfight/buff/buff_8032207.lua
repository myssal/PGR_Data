--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032207 : XBuffBase
---@field private _ownsLock boolean 本实例是否持有一份锁血标记引用
---@field private _healElapsedTime number 距离上次整秒回血的累计时间
---@field private _healRemainder number 不足一点生命值的回血余量
local BuffScript = XDlcScriptManager.RegBuffScript(8032207, "XBuffScript8032207", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Life = ENpcAttrib.Life
local floor = math.floor
local min = math.min

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local LOCK_LIFE_FLAG = 43 -- ENpcFlag.LockLife，普通生命扣减最低保留1点，不是无敌。
local HEAL_INTERVAL = 1
local HEAL_MAX_LIFE_RATIO = 0.01

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function BuffScript:Ctor(proxy)
    self._ownsLock = false
    self._healElapsedTime = 0
    self._healRemainder = 0
end

---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 接管时重新累计本端回血时间，不补算镜像端期间已经执行过的恢复。
    self._healElapsedTime = 0
    self._healRemainder = 0
    if self._ownsLock then
        return
    end
    self._ownsLock = true
    -- 锁血计数随Npc同步；控制权接管只承接移除责任，不重复添加。
    if not isGainControl then
        self._proxy:AddNpcFlag(self._uuid, LOCK_LIFE_FLAG)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if dt <= 0 then
        return
    end
    -- dt由Buff更新链提供，暂停时不累计；只在满1秒时读写生命属性。
    self._healElapsedTime = self._healElapsedTime + dt
    local healTicks = floor(self._healElapsedTime / HEAL_INTERVAL)
    if healTicks == 0 then
        return
    end
    self._healElapsedTime = self._healElapsedTime - healTicks * HEAL_INTERVAL
    local proxy = self._proxy
    local npcUUID = self._uuid
    if proxy:IsNpcDead(npcUUID) then
        self._healRemainder = 0
        return
    end
    local currentHp = proxy:GetNpcAttribValue(npcUUID, Life)
    local maxHp = proxy:GetNpcAttribMaxValue(npcUUID, Life)
    local missingHp = maxHp - currentHp
    if currentHp <= 0 or missingHp <= 0 then
        self._healRemainder = 0
        return
    end
    local expectedHeal = maxHp * HEAL_MAX_LIFE_RATIO * healTicks + self._healRemainder
    local wholeHeal = floor(expectedHeal)
    self._healRemainder = expectedHeal - wholeHeal
    local healAmount = min(wholeHeal, missingHp)
    if healAmount == missingHp then
        -- 满血不积攒回血额度，避免后续受伤时额外恢复。
        self._healRemainder = 0
    end
    if healAmount > 0 then
        proxy:ChangeAttribValue(npcUUID, Life, healAmount, 0)
    end
end

---@return nil
function BuffScript:Terminate()
    if self._ownsLock then
        self._ownsLock = false
        -- 只移除本实例的一份锁血引用，保留其他Buff或系统的锁血效果。
        self._proxy:RemoveNpcFlag(self._uuid, LOCK_LIFE_FLAG)
    end
    self._healElapsedTime = 0
    self._healRemainder = 0
    Base.Terminate(self)
end

return BuffScript
