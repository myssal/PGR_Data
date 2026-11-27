--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1057923 : XBuffBase
---@field _pendingCooldownReturns table|false 按消耗时的天赋等级保存待结算档数。
local XBuffScript1057923 = XDlcScriptManager.RegBuffScript(1057923, "XBuffScript1057923", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1
local floor = math.floor
local min = math.min

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SHARPNESS_COST_ACTION_ID = 1057014 -- 三技能【疾虹突刺】。
local COOLDOWN_MAGIC_ID = 1057924 -- 【遥穹合斩】技能组105705，每档消耗100点锋锐。

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number
---@param attribId number
---@param delta number
function XBuffScript1057923:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= CustomEnergyGroup1 or delta >= 0 then
        return
    end
    if not self._proxy:CheckNpcCurrentAction(self._uuid, SHARPNESS_COST_ACTION_ID) then
        return
    end

    local level = self._proxy:GetBuffLevel() or 0
    if level < 1 then
        return
    end

    -- 只结算疾虹突刺的实际锋锐下降量，不计入其他动作或电锯的消耗。
    -- 每次消耗独立结算，不足100点的部分不跨次累计。
    local count = floor(-delta / 100)
    if count <= 0 then
        return
    end
    -- 保存消耗时的等级，延后到Update结算，保持技能释放及CD建立的顺序。
    level = min(level, 5)
    local pending = self._pendingCooldownReturns
    pending[level] = (pending[level] or 0) + count
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript1057923:Update(dt)
    Base.Update(self, dt)
    local pending = self._pendingCooldownReturns
    if not pending then
        return
    end
    for level = 1, 5 do
        local count = pending[level] or 0
        pending[level] = nil
        if count > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, COOLDOWN_MAGIC_ID, level, 0, count)
        end
    end
end

function XBuffScript1057923:Terminate()
    self._pendingCooldownReturns = false
    self._proxy:UnregisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript1057923:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._pendingCooldownReturns = self._pendingCooldownReturns or {}
    for level = 1, 5 do
        self._pendingCooldownReturns[level] = nil
    end
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
end

return XBuffScript1057923
