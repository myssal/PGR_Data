local Base = require("Buff/BuffBase/XBuffBase")
local Buff = XDlcScriptManager.RegBuffScript(10599900, "XBuffScript10599900", Base)
local MarkId, SpreadMissileId = 10590027, 10599904

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._dying = self._dying or {}
    self._processed = self._processed or {}
    self._ending = false
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcGoingDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
end

function Buff:CanSpread(target)
    local owner = self._proxy.Level:GetActor(self._uuid)
    return not self._ending and owner and owner.IsLocalControl
        and not self._proxy:IsNpcDead(self._uuid) and target ~= self._uuid
        and self._proxy:CheckActorExist(target)
        and not self._proxy:CompareNpcCamp(self._uuid, target)
end

function Buff:GetOwnMarkLevel(target)
    local npc = self._proxy.Level:GetActor(target)
    if not npc then return end
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local mark = buffs[index]
        if mark and mark.Template and mark.Template.Id == MarkId and not mark.IsEnd
            and mark.Caster and mark.Caster.UUID == self._uuid then
            return math.max(1, mark.Lv)
        end
    end
end

function Buff:OnNpcGoingDieEvent(target, placeId, kind, isPlayer, killer, magicId,
        deathType, deathId, reviveType, reviveId)
    Base.OnNpcGoingDieEvent(self, target, placeId, kind, isPlayer, killer, magicId,
        deathType, deathId, reviveType, reviveId)
    if not self:CanSpread(target) or self._processed[target] then return end
    -- NpcDie派发前会移除DyingRemove印记；死亡流程开始时先保留资格，复活则取消。
    self._dying[target] = self:GetOwnMarkLevel(target)
end

function Buff:OnNpcDieEvent(target, placeId, kind, isPlayer, killer, magicId,
        deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, target, placeId, kind, isPlayer, killer, magicId,
        deathType, deathId, reviveType, reviveId)
    local level = self._dying[target]
    self._dying[target] = nil
    if not self:CanSpread(target) or self._processed[target] then return end
    level = level or self:GetOwnMarkLevel(target)
    if not level then return end
    -- 按死亡Npc去重，不按部位/印记实例重复发射；击杀者不必是暗比。
    self._processed[target] = true
    local pos = self._proxy:GetNpcPosition(target)
    self._proxy:LaunchMissileFromPosToPos(self._uuid, SpreadMissileId, SpreadMissileId, pos, pos, level)
end

function Buff:OnNpcReviveEvent(target, placeId, kind, isPlayer)
    Base.OnNpcReviveEvent(self, target, placeId, kind, isPlayer)
    self._dying[target] = nil
    self._processed[target] = nil
end

function Buff:Update(dt)
    Base.Update(self, dt)
    -- 只清已销毁对象，不用Lua计时决定传播或子弹寿命。
    for target in pairs(self._dying) do
        if not self._proxy:CheckActorExist(target) then self._dying[target] = nil end
    end
    for target in pairs(self._processed) do
        if not self._proxy:CheckActorExist(target) then self._processed[target] = nil end
    end
end

function Buff:Terminate()
    self._ending = true
    self._dying = {}
    self._processed = {}
    Base.Terminate(self)
end

return Buff