local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549913 : XBuffBase
local XBuffScript10549913 = XDlcScriptManager.RegBuffScript(10549913, "XBuffScript10549913", Base)
local SpeedId, ReductionId, PreciseNoticeId = 10549949, 10549953, 10549946
local StartWindowId, FollowWindowId, BaseReductionId = 10540059, 10540061, 10541912
local DefenseChain = { [1054043] = true, [1054026] = true, [1054027] = true, [1054028] = true,
    [1054019] = true, [1054020] = true, [1054046] = true, [1054047] = true }

function XBuffScript10549913:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
end

function XBuffScript10549913:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549913:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and
        not self._proxy:IsNpcDead(self._uuid) and (self._proxy:GetBuffLevel() or 0) > 0
end

function XBuffScript10549913:GrantSpeed()
    if not self:IsValidOwner() or self._proxy:CheckBuffByKind(self._uuid, SpeedId) then return end
    self._proxy:ApplyMagic(self._uuid, self._uuid, SpeedId, 1)
end

function XBuffScript10549913:ClearSpeed()
    self._proxy:RemoveBuff(self._uuid, SpeedId)
end

function XBuffScript10549913:RefreshReduction(removedId)
    local hasWindow = self:IsValidOwner() and removedId ~= BaseReductionId and
        self._proxy:CheckBuffByKind(self._uuid, BaseReductionId) and
        ((self._proxy:CheckNpcCurrentAction(self._uuid, 1054026) and removedId ~= StartWindowId and
            self._proxy:CheckBuffByKind(self._uuid, StartWindowId)) or
         (self._proxy:CheckNpcCurrentAction(self._uuid, 1054027) and removedId ~= FollowWindowId and
            self._proxy:CheckBuffByKind(self._uuid, FollowWindowId)))
    if hasWindow then
        local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
        local exists, currentLevel = self._proxy:TryQueryBuffLevel(self._uuid, ReductionId)
        if not exists or currentLevel ~= level then
            self._proxy:RemoveBuff(self._uuid, ReductionId)
            self._proxy:ApplyMagic(self._uuid, self._uuid, ReductionId, level)
        end
    else self._proxy:RemoveBuff(self._uuid, ReductionId) end
end

function XBuffScript10549913:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then return end
    if casterNpcUUID == self._uuid and buffId == PreciseNoticeId then self:GrantSpeed() end
    if buffId == StartWindowId or buffId == FollowWindowId or buffId == BaseReductionId or
        buffId == 10549913 then self:RefreshReduction() end
end

function XBuffScript10549913:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and (buffId == StartWindowId or buffId == FollowWindowId or
        buffId == BaseReductionId) then
        -- 移除事件派发时Kind仍可查到，排除正在移除的窗口。
        self:RefreshReduction(buffId)
    end
end

function XBuffScript10549913:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    if not DefenseChain[actionId] then self:ClearSpeed() end
    self:RefreshReduction()
end

function XBuffScript10549913:Update(dt)
    Base.Update(self, dt)
    if not self._proxy:CheckNpc(self._uuid) then return end
    local ok, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not ok or not DefenseChain[actionId] then self:ClearSpeed() end
    self:RefreshReduction()
end

function XBuffScript10549913:OnNpcDieEvent(npcUUID, ...)
    Base.OnNpcDieEvent(self, npcUUID, ...)
    if npcUUID == self._uuid then self:ClearSpeed(); self._proxy:RemoveBuff(self._uuid, ReductionId) end
end

function XBuffScript10549913:Terminate()
    self._terminated = true
    if self._proxy:CheckNpc(self._uuid) then
        local ok, level = self._proxy:TryQueryBuffLevel(self._uuid, 10549913)
        if not ok or (level or 0) <= 0 then
            self._proxy:RemoveBuff(self._uuid, ReductionId)
            self:ClearSpeed()
        end
    end
    Base.Terminate(self)
end

return XBuffScript10549913