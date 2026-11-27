local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549907 : XBuffBase
local XBuffScript10549907 = XDlcScriptManager.RegBuffScript(10549907, "XBuffScript10549907", Base)
local WindowId, SnapshotId, FullChargeNoticeId, FastBonusId = 10549930, 10549931, 10549933, 10549934
local RoundSlashId = 1054024
local DefenseChain = { [1054043] = true, [1054026] = true, [1054027] = true, [1054028] = true,
    [1054019] = true, [1054020] = true, [1054046] = true, [1054047] = true }
local DamageIds = { [10542412] = true, [10542413] = true, [10542414] = true }

function XBuffScript10549907:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
end

function XBuffScript10549907:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549907:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and not self._proxy:IsNpcDead(self._uuid)
end

function XBuffScript10549907:ClearCastBonus()
    if not self._proxy:CheckNpc(self._uuid) then return end
    self._proxy:RemoveBuff(self._uuid, SnapshotId)
    self._proxy:RemoveBuff(self._uuid, FastBonusId)
end

function XBuffScript10549907:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and casterNpcUUID == self._uuid and buffId == FullChargeNoticeId and
        self:IsValidOwner() and (self._proxy:GetBuffLevel() or 0) > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, WindowId, 1)
    end
end

function XBuffScript10549907:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId ~= self._uuid or not self:IsValidOwner() then return end
    if actionId == RoundSlashId then
        local fast = self._proxy:CheckBuffByKind(self._uuid, WindowId)
        local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
        self:ClearCastBonus()
        self._proxy:RemoveBuff(self._uuid, WindowId)
        if level > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, SnapshotId, level)
            if fast then self._proxy:ApplyMagic(self._uuid, self._uuid, FastBonusId, 1) end
        end
    elseif not DefenseChain[actionId] then
        self:ClearCastBonus()
        self._proxy:RemoveBuff(self._uuid, WindowId)
    end
end

function XBuffScript10549907:OnNpcExitActionEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and actionId == RoundSlashId then self:ClearCastBonus() end
end

function XBuffScript10549907:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if self._buffId ~= 10549907 or not template or template.Id ~= 1054 or
        self._proxy:IsNpcDead(self._uuid) or (self._proxy:GetBuffLevel() or 0) <= 0 or
        not eventArgs or eventArgs.Launcher ~= self._uuid or
        eventArgs.Target == self._uuid or eventArgs.SkillActionId ~= RoundSlashId or
        not DamageIds[eventArgs.Id] or not self._proxy:CheckNpcCurrentAction(self._uuid, RoundSlashId) or
        eventArgs.SkillActionCastId ~= self._proxy:GetNpcSkillActionCastId(self._uuid, RoundSlashId) then return end
    local ok, level = self._proxy:TryQueryBuffLevel(self._uuid, SnapshotId)
    level = math.min(math.max(level or 0, 0), 5)
    if not ok or level == 0 or not self._proxy:CheckBuffByKind(self._uuid, FastBonusId) then return end
    -- 仍须满蓄力后0.5秒内起手；窗口内统一用等级档位，不再叠加独立30%。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10549964, level, eventArgs.ContextId, 1)
    local hasTalent11, level11 = self._proxy:TryQueryBuffLevel(self._uuid, 10549911)
    if hasTalent11 and (level11 or 0) > 0 and self._proxy:CheckBuffByKind(self._uuid, 10549948) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10549966, 1, eventArgs.ContextId, 1)
    end
end

function XBuffScript10549907:ClearEffects()
    self:ClearCastBonus()
    if self._proxy:CheckNpc(self._uuid) then self._proxy:RemoveBuff(self._uuid, WindowId) end
end

function XBuffScript10549907:OnNpcDieEvent(npcUUID, ...)
    Base.OnNpcDieEvent(self, npcUUID, ...)
    if npcUUID == self._uuid then self:ClearEffects() end
end

function XBuffScript10549907:Terminate()
    self._terminated = true
    self:ClearEffects()
    Base.Terminate(self)
end

return XBuffScript10549907