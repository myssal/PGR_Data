local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569401 : XBuffBase
local XBuffScript10569401 = XDlcScriptManager.RegBuffScript(10569401, "XBuffScript10569401", Base)

local CharacterId = 1056
local OdachiStateBuff = 10513101
local CoreTalentBuff = 10569401
local DodgeEnergyRecoveryTalentBuff = 10569402
local DamageEnhanceTalentBuff = 10569403
local OdachiDamageBuff = 10569501
local OdachiDamageReductionBuff = 10569502
local OdachiDodgeEnergyRecoveryBuff = 10569503
local OdachiCountdownFullMagic = 10513123
local OdachiCountdownTickMagic = 10513124
local OdachiCountdownClearMagic = 10513125
local OdachiCountdownAttrib = 49
local CountdownTickSeconds = 0.25
local ZhenleiActionIds = {
    [1051063] = true,
    [1051064] = true,
    [1051065] = true,
    [1051066] = true,
    [1051067] = true,
    [1051068] = true,
}

function XBuffScript10569401:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isLv2WindowActive = false
    self._isCountdownActive = false
    self._shouldRecoverOdachi = false
    self._isZhenleiCountdownPaused = false
    self._isTerminating = false
    self._nextCountdownTime = nil

    if not self:IsCharacter1056() then
        return
    end

    -- 新获得核心时保留补齐效果的行为；重连接续已有窗口，不因初始化查询失败而放弃恢复。
    self._shouldRecoverOdachi = not isGainControl
        and self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff)
end

function XBuffScript10569401:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, OdachiCountdownAttrib)
end

function XBuffScript10569401:Update(dt)
    Base.Update(self, dt)

    if self._shouldRecoverOdachi then
        self._shouldRecoverOdachi = false
        if self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff) then
            self:StartLv2Window()
        end
    end

    -- 同步Buff可能晚于初始化到齐；未激活时持续尝试接续，但不创建新的增伤窗口。
    if not self._isCountdownActive then
        self:TryRecoverLv2Window()
    end

    -- 振雷斩整段暂停属性49倒计时，结束后从完整的0.25秒间隔重新开始。
    if self._isCountdownActive and self:IsZhenleiActionActive() then
        self._isZhenleiCountdownPaused = true
    elseif self._isZhenleiCountdownPaused then
        self._isZhenleiCountdownPaused = false
        self._nextCountdownTime = self._proxy:GetNpcTime(self._uuid) + CountdownTickSeconds
    elseif self._isCountdownActive then
        -- 按原到期节点推进并补扣迟到次数，避免每次从实际执行时间重排造成累计漂移。
        local currentTime = self._proxy:GetNpcTime(self._uuid)
        while self._isCountdownActive and currentTime >= self._nextCountdownTime do
            self._nextCountdownTime = self._nextCountdownTime + CountdownTickSeconds
            self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiCountdownTickMagic)
        end
    end
end

function XBuffScript10569401:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= OdachiCountdownAttrib or delta >= 0 or not self._isLv2WindowActive then
        return
    end

    if (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) <= 0 then
        self:EndLv2Window()
    end
end

function XBuffScript10569401:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffId ~= OdachiStateBuff or not self:IsCharacter1056() then
        return
    end

    self:StartLv2Window()
end

function XBuffScript10569401:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or not self:IsCharacter1056() then
        return
    end

    if buffId == OdachiStateBuff then
        self:EndLv2Window()
        return
    end

    -- An external removal of the runtime damage buff also ends this talent window.
    if buffId == OdachiDamageBuff and self._isLv2WindowActive then
        self:EndLv2Window()
    end
end

function XBuffScript10569401:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID == self._uuid then
        self:EndLv2Window()
    end
end

function XBuffScript10569401:Terminate()
    self._isTerminating = true
    self:EndLv2Window()

    Base.Terminate(self)
end

-- 对应重连恢复：只接续同步回来的大太刀增伤窗口，保留属性49，不补发效果或能量。
function XBuffScript10569401:TryRecoverLv2Window()
    if self._isTerminating or self._isCountdownActive or not self:IsCharacter1056() then
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff)
        or not self._proxy:CheckBuffByKind(self._uuid, OdachiDamageBuff) then
        return
    end

    self._isLv2WindowActive = true
    if (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) <= 0 then
        self:EndLv2Window()
        return
    end

    self._isCountdownActive = true
    self._isZhenleiCountdownPaused = false
    self._nextCountdownTime = self._proxy:GetNpcTime(self._uuid) + CountdownTickSeconds
end

-- On odachi entry, grant LV2 effects and start attribute 49 decay.
function XBuffScript10569401:StartLv2Window()
    if self._isLv2WindowActive then
        return
    end

    self._isLv2WindowActive = true
    self._isZhenleiCountdownPaused = false

    local isRecoveringWindow = self._proxy:CheckBuffByKind(self._uuid, OdachiDamageBuff)
    if isRecoveringWindow and (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) <= 0 then
        self:EndLv2Window()
        return
    end

    if not isRecoveringWindow then
        local coreLevel = self:GetTalentLevel(CoreTalentBuff)
        local dodgeEnergyRecoveryLevel = self:GetTalentLevel(DodgeEnergyRecoveryTalentBuff)
        local damageEnhanceLevel = self:GetTalentLevel(DamageEnhanceTalentBuff)

        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiDamageBuff, coreLevel + damageEnhanceLevel)
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiDamageReductionBuff, 1)
        if dodgeEnergyRecoveryLevel > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiDodgeEnergyRecoveryBuff, dodgeEnergyRecoveryLevel)
        end
        -- 从340开始，首扣等待0.25秒，68次扣费对应完整17秒有效计时。
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiCountdownFullMagic)
    end

    self._isCountdownActive = true
    self._nextCountdownTime = self._proxy:GetNpcTime(self._uuid) + CountdownTickSeconds
end

-- 振雷斩动作链内不消耗属性49，动作退出后由Update恢复倒计时。
function XBuffScript10569401:IsZhenleiActionActive()
    local success, skillActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not success then
        return false
    end

    return ZhenleiActionIds[skillActionId] == true
end

-- One cleanup path covers energy depletion, odachi exit, death, and script termination.
function XBuffScript10569401:EndLv2Window()
    if not self._isLv2WindowActive and not self._isCountdownActive then
        return
    end

    self._isLv2WindowActive = false
    self._isCountdownActive = false
    self._isZhenleiCountdownPaused = false
    self._nextCountdownTime = nil

    self._proxy:RemoveBuff(self._uuid, OdachiDamageBuff)
    self._proxy:RemoveBuff(self._uuid, OdachiDamageReductionBuff)
    self._proxy:RemoveBuff(self._uuid, OdachiDodgeEnergyRecoveryBuff)
    if (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiCountdownClearMagic)
    end
end

-- Read synced talent Buff levels; the core level belongs to this script instance.
function XBuffScript10569401:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10569401:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10569401
