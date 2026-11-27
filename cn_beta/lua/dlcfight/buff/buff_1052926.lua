local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052926 : XBuffBase
local XBuffScript1052926 = XDlcScriptManager.RegBuffScript(1052926, "XBuffScript1052926", Base)

local EffectBuffId = 1052927
local StrongAttackBuffs = { 1052254, 1052275 }

function XBuffScript1052926:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
end

function XBuffScript1052926:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 控制权恢复时由 Update 核对现有 Buff，避免依赖旧 Lua 状态。
    if not isGainControl then
        self:RefreshEffect()
    end
end

function XBuffScript1052926:RefreshEffect(excludedBuffId)
    if self._terminated or not self._proxy:CheckNpc(self._uuid) then return end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= 1052 then return end
    local active = false
    if not self._proxy:IsNpcDead(self._uuid) then
        for _, buffId in ipairs(StrongAttackBuffs) do
            if buffId ~= excludedBuffId and self._proxy:CheckBuffByKind(self._uuid, buffId) then
                active = true
                break
            end
        end
    end
    local level = math.min(self._proxy:GetBuffLevel() or 0, 5)
    local hasEffect = self._proxy:CheckBuffByKind(self._uuid, EffectBuffId)
    if active and level > 0 then
        if not hasEffect or self._appliedLevel ~= level then
            if hasEffect then
                self._proxy:RemoveBuffByKindAndCount(self._uuid, EffectBuffId, 0)
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, EffectBuffId, level)
            self._appliedLevel = level
        end
    else
        if hasEffect then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, EffectBuffId, 0)
        end
        self._appliedLevel = nil
    end
end

function XBuffScript1052926:OnNpcAddBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and (buffId == 1052254 or buffId == 1052275) then
        self:RefreshEffect()
    end
end

function XBuffScript1052926:OnNpcRemoveBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and (buffId == 1052254 or buffId == 1052275) then
        self:RefreshEffect(buffId)
    end
end

function XBuffScript1052926:Update(dt)
    Base.Update(self, dt)
    -- 同时覆盖等级变化、效果被驱散、复活及控制权恢复。
    self:RefreshEffect()
end

function XBuffScript1052926:Terminate()
    self._terminated = true
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, EffectBuffId, 0)
    end
    Base.Terminate(self)
end

return XBuffScript1052926
