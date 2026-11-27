local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052920 : XBuffBase
local XBuffScript1052920 = XDlcScriptManager.RegBuffScript(1052920, "XBuffScript1052920", Base)

local EnergyAttrib = ENpcAttrib.CustomEnergyGroup1
local CooldownMagicId = 1052921 -- 技能组 105205，每次减少一档（100 点资源）对应的冷却。

function XBuffScript1052920:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, EnergyAttrib)
end

function XBuffScript1052920:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= EnergyAttrib or delta >= 0 then
        return
    end

    local level = self._proxy:GetBuffLevel() or 0
    if level < 1 then
        return
    end

    -- 使用实际下降量：资源不足时不会按扣除 Magic 的标称数值多返冷却。
    -- 每次消耗独立结算，不足 100 的部分不跨次累计。
    local count = math.floor(-delta / 100)
    if count <= 0 then
        return
    end
    -- 105214 的零秒帧先扣资源，技能 Exec 返回后才建立冷却。
    -- 保存消耗时的天赋等级，在后续 Update 中返还，避免对尚未建立的 CD 扣减。
    level = math.min(level, 5)
    self._pendingCooldownReturns = self._pendingCooldownReturns or {}
    self._pendingCooldownReturns[level] = (self._pendingCooldownReturns[level] or 0) + count
end

function XBuffScript1052920:Update(dt)
    Base.Update(self, dt)
    local pending = self._pendingCooldownReturns
    self._pendingCooldownReturns = nil
    if not pending then
        return
    end
    for level = 1, 5 do
        for _ = 1, pending[level] or 0 do
            self._proxy:ApplyMagic(self._uuid, self._uuid, CooldownMagicId, level)
        end
    end
end

function XBuffScript1052920:Terminate()
    self._pendingCooldownReturns = nil
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, EnergyAttrib)
    Base.Terminate(self)
end

return XBuffScript1052920
