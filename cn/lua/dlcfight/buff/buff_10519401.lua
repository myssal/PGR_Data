--v1
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10519401 : XBuffBase
local XBuffScript10519401 = XDlcScriptManager.RegBuffScript(10519401, "XBuffScript10519401", Base)

local CharacterId = 1051
local OdachiStateBuff = 10513101
local CoreTalentBuff = 10519401
local DamageReductionTalentBuff = 10519402
local DamageEnhanceTalentBuff = 10519403
local OdachiDamageBuff = 10519501
local OdachiDamageReductionBuff = 10519502
local OdachiSuperArmorBuff = 10519503
local OdachiCountdownFullMagic = 10513123
local OdachiCountdownTickMagic = 10513124
local OdachiCountdownClearMagic = 10513125
local OdachiGlowMagic = 1051026
local OdachiGlowBuff = 1051026
local OdachiTrailBuff = 1051027
local OdachiTrailFadeBuff = 1051028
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
local OdachiSkillActionIds = {
    [1051046] = true,
    [1051047] = true,
    [1051048] = true,
    [1051049] = true,
    [1051050] = true,
    [1051051] = true,
    [1051052] = true,
    [1051053] = true,
    [1051054] = true,
    [1051055] = true,
    [1051056] = true,
    [1051057] = true,
    [1051060] = true,
    [1051061] = true,
    [1051062] = true,
    [1051063] = true,
    [1051064] = true,
    [1051065] = true,
    [1051066] = true,
    [1051067] = true,
    [1051068] = true,
    [1051080] = true,
    [1051081] = true,
    [1061082] = true,
    [1051083] = true,
    [1051085] = true,
    [1051086] = true,
    [1051088] = true,
    [1051089] = true,
    [1051091] = true,
    [1051093] = true,
    [1051096] = true,
}

function XBuffScript10519401:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isOdachiActive = false
    self._isLv2WindowActive = false
    self._isCountdownActive = false
    self._isTerminating = false
    self._shouldRecoverOdachi = false
    self._isZhenleiCountdownPaused = false
    self._nextCountdownTime = nil

    if not self:IsCharacter1051() then
        return
    end

    -- 新获得核心时保留补齐效果的行为；重连接续已有窗口，不因初始化查询失败而放弃恢复。
    self._shouldRecoverOdachi = not isGainControl
        and self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff)
end

function XBuffScript10519401:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, OdachiCountdownAttrib)
end

function XBuffScript10519401:Update(dt)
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

    self:UpdateOdachiTrail()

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

function XBuffScript10519401:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= OdachiCountdownAttrib or delta >= 0 or not self._isLv2WindowActive then
        return
    end

    if (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) <= 0 then
        self:EndLv2Window()
    end
end

function XBuffScript10519401:Terminate()
    self._isTerminating = true
    self:EndLv2Window()

    Base.Terminate(self)
end

function XBuffScript10519401:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffId ~= OdachiStateBuff or not self:IsCharacter1051() then
        return
    end

    self:StartLv2Window()
end

function XBuffScript10519401:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or not self:IsCharacter1051() then
        return
    end

    if buffId == OdachiStateBuff then
        self._isOdachiActive = false
        self:EndLv2Window()
        return
    end

    -- 增伤Buff是LV2窗口的主计时Buff；由配置自然结束时同步清理全部派生状态。
    if buffId == OdachiDamageBuff and self._isLv2WindowActive then
        self:EndLv2Window()
        return
    end

    -- 拖尾结束后只在LV2大太刀窗口内恢复常驻发光，退出时不会回挂残留特效。
    if buffId == OdachiTrailFadeBuff and self._isLv2WindowActive and self._isOdachiActive then
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiGlowMagic)
    end
end

function XBuffScript10519401:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID ~= self._uuid then
        return
    end

    self._isOdachiActive = false
    self:EndLv2Window()
end

-- 对应重连恢复：只接续同步回来的大太刀增伤窗口，保留属性49，不补发效果或能量。
function XBuffScript10519401:TryRecoverLv2Window()
    if self._isTerminating or self._isCountdownActive or not self:IsCharacter1051() then
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff)
        or not self._proxy:CheckBuffByKind(self._uuid, OdachiDamageBuff) then
        return
    end

    self._isOdachiActive = true
    self._isLv2WindowActive = true
    if (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) <= 0 then
        self:EndLv2Window()
        return
    end

    self._isCountdownActive = true
    self._isZhenleiCountdownPaused = false
    self._nextCountdownTime = self._proxy:GetNpcTime(self._uuid) + CountdownTickSeconds
end

-- 大太刀进入：以核心等级加增伤分支等级结算增伤，并按分支等级补齐减伤。
function XBuffScript10519401:StartLv2Window()
    if self._isLv2WindowActive then
        return
    end

    self._isOdachiActive = true
    self._isLv2WindowActive = true
    self._isZhenleiCountdownPaused = false

    local isRecoveringWindow = self._proxy:CheckBuffByKind(self._uuid, OdachiDamageBuff)
    if isRecoveringWindow and (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) <= 0 then
        self:EndLv2Window()
        return
    end

    if not isRecoveringWindow then
        local coreLevel = self:GetTalentLevel(CoreTalentBuff)
        local damageEnhanceLevel = self:GetTalentLevel(DamageEnhanceTalentBuff)
        local damageReductionLevel = self:GetTalentLevel(DamageReductionTalentBuff)

        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiDamageBuff, coreLevel + damageEnhanceLevel)
        if damageReductionLevel > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiDamageReductionBuff, damageReductionLevel)
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiSuperArmorBuff, coreLevel)
        -- 从340开始，首扣等待0.25秒，68次扣费对应完整17秒有效计时。
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiCountdownFullMagic)
    end

    self._isCountdownActive = true
    self._nextCountdownTime = self._proxy:GetNpcTime(self._uuid) + CountdownTickSeconds
    self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiGlowMagic)
end

-- Odachi action end: keep trail and persistent weapon glow inside the LV2 window only.
function XBuffScript10519401:UpdateOdachiTrail()
    if not self._isLv2WindowActive or not self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        return
    end

    local success, skillActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if success and OdachiSkillActionIds[skillActionId] then
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiTrailFadeBuff)
    end
end

-- 振雷斩动作链内不消耗属性49，动作退出后由Update恢复倒计时。
function XBuffScript10519401:IsZhenleiActionActive()
    local success, skillActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not success then
        return false
    end

    return ZhenleiActionIds[skillActionId] == true
end

-- LV2 cleanup keeps every derived state on a single exit path.
function XBuffScript10519401:EndLv2Window()
    if not self._isLv2WindowActive and not self._isCountdownActive then
        return
    end

    self._isLv2WindowActive = false
    self._isCountdownActive = false
    self._isZhenleiCountdownPaused = false
    self._nextCountdownTime = nil

    self._proxy:RemoveBuff(self._uuid, OdachiDamageBuff)
    self._proxy:RemoveBuff(self._uuid, OdachiDamageReductionBuff)
    self._proxy:RemoveBuff(self._uuid, OdachiSuperArmorBuff)
    if (self._proxy:GetNpcAttribValue(self._uuid, OdachiCountdownAttrib) or 0) > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, OdachiCountdownClearMagic)
    end
    self._proxy:RemoveBuff(self._uuid, OdachiTrailFadeBuff)
    self._proxy:RemoveBuff(self._uuid, OdachiTrailBuff)
    self._proxy:RemoveBuff(self._uuid, OdachiGlowBuff)
end

-- 天赋等级只从同步天赋Buff读取，避免以运行时效果Buff等级反推分支等级。
function XBuffScript10519401:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10519401:IsCharacter1051()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10519401
