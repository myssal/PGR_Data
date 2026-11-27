local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549902 : XBuffBase
local XBuffScript10549902 = XDlcScriptManager.RegBuffScript(10549902, "XBuffScript10549902", Base)

local TalentBuffId = 10549902
local PartDestructionBuffId = 10549922
local CharacterId = 1054
local MaxLevel = 5

function XBuffScript10549902:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
    self._appliedLevel = 0
    self._talentLevel = self:GetTalentLevel()
    -- 延后到添加完成或首次 Update，兼容旧标记覆盖及控制权重获。
    self._needsRefresh = true
end

function XBuffScript10549902:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549902:Update(dt)
    Base.Update(self, dt)
    if not self._terminated and (self._needsRefresh or self._talentLevel ~= self:GetTalentLevel()) then
        self:RefreshPartDestruction(self._proxy:GetNpcProtector(self._uuid))
    end
end

function XBuffScript10549902:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and buffId == TalentBuffId and buffUUID == self._buffUUID then
        self:RefreshPartDestruction(self._proxy:GetNpcProtector(self._uuid))
    end
end

function XBuffScript10549902:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and buffId == PartDestructionBuffId and not self._terminated then
        self._needsRefresh = true
    end
end

function XBuffScript10549902:XNpcChangeProtectorArgs(launcherId, targetId, value, totalValue)
    Base.XNpcChangeProtectorArgs(self, launcherId, targetId, value, totalValue)
    if targetId == self._uuid then
        self:RefreshPartDestruction(totalValue)
    end
end

function XBuffScript10549902:GetTalentLevel()
    return math.max(0, math.min(self._proxy:GetBuffLevel() or 0, MaxLevel))
end

function XBuffScript10549902:RefreshPartDestruction(totalProtector)
    if self._terminated then
        return
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= CharacterId or self._proxy:IsNpcDead(self._uuid) then
        self._needsRefresh = false
        return
    end
    self._talentLevel = self:GetTalentLevel()
    local level = (totalProtector or 0) > 0 and self._talentLevel or 0
    local exists, currentLevel = self._proxy:TryQueryBuffLevel(self._uuid, PartDestructionBuffId)
    if level > 0 and exists and currentLevel == level then
        self._appliedLevel = level
        self._needsRefresh = false
        return
    end
    if exists then
        self._proxy:RemoveBuff(self._uuid, PartDestructionBuffId)
    end
    if level > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, PartDestructionBuffId, level)
    end
    self._appliedLevel = level
    self._needsRefresh = false
end

function XBuffScript10549902:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                        deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)
    if npcUUID == self._uuid then
        self:ClearPartDestruction()
    end
end

function XBuffScript10549902:ClearPartDestruction()
    self._terminated = true
    self._needsRefresh = false
    self._appliedLevel = 0
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, PartDestructionBuffId)
    end
end

function XBuffScript10549902:Terminate()
    self:ClearPartDestruction()
    Base.Terminate(self)
end

return XBuffScript10549902