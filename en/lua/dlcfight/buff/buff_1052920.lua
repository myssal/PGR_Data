--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052920 : XBuffBase
---@field _pendingCooldownReturns table<number, number>|false 按消耗时的天赋等级记录待返还档数
local XBuffScript1052920 = XDlcScriptManager.RegBuffScript(1052920, "XBuffScript1052920", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DASH_ACTION_ID = 1052014 -- 疾虹突刺
local COOLDOWN_MAGIC_ID = 1052921 -- 每档减少技能组 105205（遥穹合斩）的冷却。

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number
---@param attribId number
---@param delta number
function XBuffScript1052920:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= CustomEnergyGroup1 or delta > -100 then
        return
    end

    -- 在扣能回调中判断动作；到下一次 Update 时角色可能已经切换动作。
    local hasAction, actionId = self._proxy:TryGetCurrentAction(npcUUID)
    if not hasAction or actionId ~= DASH_ACTION_ID then
        return
    end
    local level = self._proxy:GetBuffLevel()
    if level < 1 then
        return
    end

    -- 每次实际消耗独立取整；等零秒帧执行完、技能冷却建立后再返还。
    local count = math.floor(-delta / 100)
    level = math.min(level, 5)
    self._pendingCooldownReturns = self._pendingCooldownReturns or {}
    self._pendingCooldownReturns[level] = (self._pendingCooldownReturns[level] or 0) + count
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript1052920:Update(dt)
    Base.Update(self, dt)
    local pending = self._pendingCooldownReturns
    if not pending then
        return
    end
    self._pendingCooldownReturns = false
    for level = 1, 5 do
        for _ = 1, pending[level] or 0 do
            self._proxy:ApplyMagic(self._uuid, self._uuid, COOLDOWN_MAGIC_ID, level)
        end
    end
end

---@return nil
function XBuffScript1052920:Terminate()
    self._pendingCooldownReturns = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript1052920:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
end

return XBuffScript1052920
