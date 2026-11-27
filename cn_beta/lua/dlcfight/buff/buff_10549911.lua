local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549911 : XBuffBase
local XBuffScript10549911 = XDlcScriptManager.RegBuffScript(10549911, "XBuffScript10549911", Base)
local ReadyId, SnapshotId, PreciseNoticeId = 10549947, 10549948, 10549946
local RoundSlashId, FrontDodgeId = 1054024, 1054043
local DamageIds = { [10542412] = true, [10542413] = true, [10542414] = true }

function XBuffScript10549911:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
end

function XBuffScript10549911:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549911:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and
        not self._proxy:IsNpcDead(self._uuid) and (self._proxy:GetBuffLevel() or 0) > 0
end

function XBuffScript10549911:GrantRoundSlashBonus()
    if self:IsValidOwner() and not self._proxy:CheckBuffByKind(self._uuid, ReadyId) then
        -- 下次圆斩只有一份80%资格；重复成功不无限叠加。
        self._proxy:ApplyMagic(self._uuid, self._uuid, ReadyId, 1)
    end
end

function XBuffScript10549911:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if casterNpcUUID == self._uuid and npcUUID == self._uuid and buffId == PreciseNoticeId then
        self:GrantRoundSlashBonus()
    end
end

function XBuffScript10549911:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileId)
    if sourceUUID == self._uuid and dodgeType == 1 and
        self._proxy:CheckNpcCurrentAction(self._uuid, FrontDodgeId) then self:GrantRoundSlashBonus() end
end

function XBuffScript10549911:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId ~= self._uuid or not self:IsValidOwner() or actionId ~= RoundSlashId then return end
    self._proxy:RemoveBuff(self._uuid, SnapshotId)
    if self._proxy:CheckBuffByKind(self._uuid, ReadyId) then
        self._proxy:RemoveBuff(self._uuid, ReadyId)
        self._proxy:ApplyMagic(self._uuid, self._uuid, SnapshotId, 1)
    end
end

function XBuffScript10549911:OnNpcExitActionEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and actionId == RoundSlashId then self._proxy:RemoveBuff(self._uuid, SnapshotId) end
end

function XBuffScript10549911:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if self._buffId ~= 10549911 or not template or template.Id ~= 1054 or
        self._proxy:IsNpcDead(self._uuid) or (self._proxy:GetBuffLevel() or 0) <= 0 or
        not eventArgs or eventArgs.Launcher ~= self._uuid or
        eventArgs.Target == self._uuid or eventArgs.SkillActionId ~= RoundSlashId or
        not DamageIds[eventArgs.Id] or not self._proxy:CheckNpcCurrentAction(self._uuid, RoundSlashId) or
        eventArgs.SkillActionCastId ~= self._proxy:GetNpcSkillActionCastId(self._uuid, RoundSlashId) or
        not self._proxy:CheckBuffByKind(self._uuid, SnapshotId) then return end
    local hasTalent7, level7 = self._proxy:TryQueryBuffLevel(self._uuid, 10549907)
    local hasSnapshot7, snapshot7 = self._proxy:TryQueryBuffLevel(self._uuid, 10549931)
    -- 07仅在快速释放窗口内合并80%；窗口外由11自己兑现，避免丢失或重复增伤。
    if hasTalent7 and (level7 or 0) > 0 and hasSnapshot7 and (snapshot7 or 0) > 0 and
        self._proxy:CheckBuffByKind(self._uuid, 10549934) then return end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10549966, 1, eventArgs.ContextId, 1)
end

function XBuffScript10549911:ClearEffects()
    if not self._proxy:CheckNpc(self._uuid) then return end
    self._proxy:RemoveBuff(self._uuid, ReadyId)
    self._proxy:RemoveBuff(self._uuid, SnapshotId)
end

function XBuffScript10549911:OnNpcDieEvent(npcUUID, ...)
    Base.OnNpcDieEvent(self, npcUUID, ...)
    if npcUUID == self._uuid then self:ClearEffects() end
end

function XBuffScript10549911:Terminate()
    self._terminated = true
    local ok, level = self._proxy:TryQueryBuffLevel(self._uuid, 10549911)
    if not ok or (level or 0) <= 0 then self:ClearEffects() end
    Base.Terminate(self)
end

return XBuffScript10549911