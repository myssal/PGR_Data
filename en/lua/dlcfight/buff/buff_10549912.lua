local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549912 : XBuffBase
local XBuffScript10549912 = XDlcScriptManager.RegBuffScript(10549912, "XBuffScript10549912", Base)
local InheritanceId = 10549929
local DefenseChain = { [1054043] = true, [1054026] = true, [1054027] = true, [1054028] = true,
    [1054019] = true, [1054020] = true, [1054046] = true, [1054047] = true }

function XBuffScript10549912:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
end

function XBuffScript10549912:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549912:ClearInheritance()
    if self._proxy:CheckNpc(self._uuid) then self._proxy:RemoveBuff(self._uuid, InheritanceId) end
end

function XBuffScript10549912:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileId)
    if self._terminated or sourceUUID ~= self._uuid or dodgeType ~= 1 or
        not self._proxy:CheckNpc(self._uuid) or
        not self._proxy:CheckNpcCurrentAction(self._uuid, 1054043) then return end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if template and template.Id == 1054 and not self._proxy:IsNpcDead(self._uuid) and
        (self._proxy:GetBuffLevel() or 0) > 0 and
        not self._proxy:CheckBuffByKind(self._uuid, InheritanceId) then
        -- 精确构中前闪也获得直升满蓄力资格，仍在原二阶帧事件兑现。
        self._proxy:ApplyMagic(self._uuid, self._uuid, InheritanceId, 1)
    end
end

function XBuffScript10549912:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and not DefenseChain[actionId] then self:ClearInheritance() end
end

function XBuffScript10549912:Update(dt)
    Base.Update(self, dt)
    if self._terminated or not self._proxy:CheckBuffByKind(self._uuid, InheritanceId) then return end
    local ok, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= 1054 or self._proxy:IsNpcDead(self._uuid) or
        (self._proxy:GetBuffLevel() or 0) <= 0 or not ok or not DefenseChain[actionId] then
        self:ClearInheritance()
    end
end

function XBuffScript10549912:OnNpcDieEvent(npcUUID, ...)
    Base.OnNpcDieEvent(self, npcUUID, ...)
    if npcUUID == self._uuid then self:ClearInheritance() end
end

function XBuffScript10549912:Terminate()
    self._terminated = true
    local has06, level06 = self._proxy:TryQueryBuffLevel(self._uuid, 10549906)
    local has12, level12 = self._proxy:TryQueryBuffLevel(self._uuid, 10549912)
    if (not has06 or (level06 or 0) <= 0) and (not has12 or (level12 or 0) <= 0) then
        self:ClearInheritance()
    end
    Base.Terminate(self)
end

return XBuffScript10549912