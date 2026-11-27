local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549901 : XBuffBase
local XBuffScript10549901 = XDlcScriptManager.RegBuffScript(10549901, "XBuffScript10549901", Base)

local TalentBuffId = 10549901
local ShieldAdditionBuffId = 10549921
local CharacterId = 1054
local MaxLevel = 5

function XBuffScript10549901:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
    self._appliedLevel = 0
    -- 新标记的脚本先于旧标记的覆盖清理初始化，不能在这里添加收益。
    self._needsRefresh = true
end

function XBuffScript10549901:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549901:Update(dt)
    Base.Update(self, dt)
    if not self._terminated and (self._needsRefresh or self._appliedLevel ~= self:GetTalentLevel()) then
        self:RefreshShieldAddition()
    end
end

function XBuffScript10549901:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and buffId == TalentBuffId and buffUUID == self._buffUUID then
        self:RefreshShieldAddition()
    end
end

function XBuffScript10549901:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and buffId == ShieldAdditionBuffId and not self._terminated then
        -- 移除通知发生在旧 Kind 索引清理前，延后恢复避免读到旧实例。
        self._needsRefresh = true
    end
end

function XBuffScript10549901:GetTalentLevel()
    return math.max(0, math.min(self._proxy:GetBuffLevel() or 0, MaxLevel))
end

function XBuffScript10549901:RefreshShieldAddition()
    if self._terminated then
        return
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= CharacterId or self._proxy:IsNpcDead(self._uuid) then
        self._needsRefresh = false
        return
    end
    local level = self:GetTalentLevel()
    local exists, currentLevel = self._proxy:TryQueryBuffLevel(self._uuid, ShieldAdditionBuffId)
    if level > 0 and exists and currentLevel == level then
        self._appliedLevel = level
        self._needsRefresh = false
        return
    end
    self._proxy:RemoveBuff(self._uuid, ShieldAdditionBuffId)
    if level > 0 then
        -- 只配置指定 Kind 的后续加盾倍率，不重发或补满已有护盾。
        self._proxy:ApplyMagic(self._uuid, self._uuid, ShieldAdditionBuffId, level)
    end
    self._appliedLevel = level
    self._needsRefresh = false
end

function XBuffScript10549901:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                        deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)
    if npcUUID == self._uuid then
        self:ClearShieldAddition()
    end
end

function XBuffScript10549901:ClearShieldAddition()
    self._terminated = true
    self._needsRefresh = false
    self._appliedLevel = 0
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, ShieldAdditionBuffId)
    end
end

function XBuffScript10549901:Terminate()
    self:ClearShieldAddition()
    Base.Terminate(self)
end

return XBuffScript10549901