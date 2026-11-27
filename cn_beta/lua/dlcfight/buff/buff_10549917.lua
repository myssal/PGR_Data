local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549917 : XBuffBase
local XBuffScript10549917 = XDlcScriptManager.RegBuffScript(10549917, "XBuffScript10549917", Base)
local FirstSwordId, SecondSwordId = 10549958, 10549959
local RoundActionId, SwordActionId = 1054024, 1054005
local RoundDamageIds = { [10542412] = true, [10542413] = true, [10542414] = true }

function XBuffScript10549917:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 重获控制不重置本次起手已结算记录。
    self._terminated = false
    self:SyncSecondSwordMarker()
end

function XBuffScript10549917:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549917:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and
        not self._proxy:IsNpcDead(self._uuid) and (self._proxy:GetBuffLevel() or 0) > 0
end

function XBuffScript10549917:ClearSwordMarkers()
    self._clearingSwordMarkers = true
    self._proxy:RemoveBuff(self._uuid, FirstSwordId)
    self._proxy:RemoveBuff(self._uuid, SecondSwordId)
    self._clearingSwordMarkers = false
    self._syncSwordMarkersPending = false
end

function XBuffScript10549917:SyncSecondSwordMarker()
    if not self:IsValidOwner() or self._clearingSwordMarkers then return end
    local count = self._proxy:GetBuffStacks(self._uuid, FirstSwordId)
    local hasSecondSword = self._proxy:GetBuffStacks(self._uuid, SecondSwordId) > 0
    if count >= 2 then
        if not hasSecondSword then self._proxy:ApplyMagic(self._uuid, self._uuid, SecondSwordId, 1) end
    elseif hasSecondSword then
        self._proxy:RemoveBuff(self._uuid, SecondSwordId)
    end
end

function XBuffScript10549917:OnNpcAddBuffEvent(caster, npc, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, caster, npc, buffId, buffKinds, buffUUID)
    if npc == self._uuid and buffId == FirstSwordId then self:SyncSecondSwordMarker() end
end

function XBuffScript10549917:OnNpcRemoveBuffEvent(caster, npc, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, caster, npc, buffId, buffKinds, buffUUID)
    if npc ~= self._uuid or self._clearingSwordMarkers then return end
    if buffId == FirstSwordId then
        self:SyncSecondSwordMarker()
    elseif buffId == SecondSwordId then
        -- 移除回调结束后再同步，避免旧Kind查询表尚未移除时重入添加。
        self._syncSwordMarkersPending = true
    end
end

function XBuffScript10549917:Update(dt)
    Base.Update(self, dt)
    if self._syncSwordMarkersPending then
        self._syncSwordMarkersPending = false
        self:SyncSecondSwordMarker()
    end
end

function XBuffScript10549917:OnNpcDamageEvent(launcher, target, magicId, kind, physical, element, elementType,
        realDamage, isCritical, actionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcher, target, magicId, kind, physical, element, elementType,
        realDamage, isCritical, actionId, magicTags, customValue, partId)
    if not self:IsValidOwner() or launcher ~= self._uuid or target == self._uuid or
        actionId ~= RoundActionId or not RoundDamageIds[magicId] or
        not self._proxy:CheckNpcCurrentAction(self._uuid, RoundActionId) then return end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, RoundActionId)
    if self._earnedCast == castId then return end
    self._earnedCast = castId
    -- 每次大回环命中攒一把，多段、多目标不重复，最多两把。
    if self._proxy:GetBuffStacks(self._uuid, FirstSwordId) < 2 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, FirstSwordId, 1)
    end
    self:SyncSecondSwordMarker()
end

function XBuffScript10549917:OnNpcExitActionEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and actionId == SwordActionId then
        self:ClearSwordMarkers()
    end
end

function XBuffScript10549917:OnNpcDieEvent(npcUUID, ...)
    Base.OnNpcDieEvent(self, npcUUID, ...)
    if npcUUID == self._uuid then self:ClearSwordMarkers() end
end

function XBuffScript10549917:Terminate()
    self._terminated = true
    if self._proxy:CheckNpc(self._uuid) then self:ClearSwordMarkers() end
    Base.Terminate(self)
end

return XBuffScript10549917