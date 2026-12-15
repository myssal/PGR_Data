local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549909 : XBuffBase
local XBuffScript10549909 = XDlcScriptManager.RegBuffScript(10549909, "XBuffScript10549909", Base)
local ActiveId, DragonRewardId = 10549936, 10549942
local DragonActions = { [1054012] = true, [1054040] = true }
local DragonCompleteId = 10549945

function XBuffScript10549909:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
    self._initialized = false
end

function XBuffScript10549909:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549909:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and
        not self._proxy:IsNpcDead(self._uuid) and (self._proxy:GetBuffLevel() or 0) > 0
end

function XBuffScript10549909:Apply(magicId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
end

function XBuffScript10549909:SyncFullChain()
    if self._initialized or not self:IsValidOwner() then return end
    self._initialized = true
    local context = self._proxy:GetFullChainContext()
    if context and context.CurFullChainState:GetHashCode() == 3 then
        -- 重获控制或领域中获得天赋只恢复窗口，不重复补能和刷新CD。
        self:OnEnterFullChainHyperCompute(true)
    else
        self:ClearFullChain()
    end
end

function XBuffScript10549909:Update(dt)
    Base.Update(self, dt)
    self:SyncFullChain()
end

function XBuffScript10549909:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    if not self:IsValidOwner() then return end
    self._initialized = true
    if self._proxy:CheckBuffByKind(self._uuid, ActiveId) then return end
    self:Apply(ActiveId)
    if isResume then return end
    -- 变身后不刷新响指，也不清登龙已有CD。
    if not self._proxy:CheckBuffByKind(self._uuid, 10540001) then self:Apply(10549938) end
    self:Apply(10549937)
end

function XBuffScript10549909:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or buffId ~= DragonCompleteId or not self:IsValidOwner() or
        not self._proxy:CheckBuffByKind(self._uuid, ActiveId) or
        not self._proxy:CheckBuffByKind(self._uuid, DragonRewardId) then return end
    local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not success or not DragonActions[actionId] then return end
    -- 2.5秒主体完成帧领取；后摇接招虽是Abort，也不会丢失返能和冷却。
    self._proxy:RemoveBuff(self._uuid, DragonRewardId)
    self:Apply(10549937)
    -- ChangeCd是增减接口：先清空再加3秒，避免叠在原5秒CD上。
    self:Apply(10549939)
    self:Apply(10549940)
end

function XBuffScript10549909:OnNpcExitActionEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId ~= self._uuid or not DragonActions[actionId] then return end
    -- 提前打断只撤销本次资格；完成事件已领取的收益不再重复发放。
    self._proxy:RemoveBuff(self._uuid, DragonRewardId)
end

function XBuffScript10549909:ClearFullChain()
    if not self._proxy:CheckNpc(self._uuid) then return end
    self._proxy:RemoveBuff(self._uuid, ActiveId)
    self._proxy:RemoveBuff(self._uuid, DragonRewardId)
    self._proxy:RemoveBuff(self._uuid, DragonCompleteId)
end

function XBuffScript10549909:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)
    self._initialized = true
    self:ClearFullChain()
end

function XBuffScript10549909:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
                                        deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then self._terminated = true; self:ClearFullChain() end
end

function XBuffScript10549909:Terminate()
    self._terminated = true
    self:ClearFullChain()
    Base.Terminate(self)
end

return XBuffScript10549909