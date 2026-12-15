local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569412 : XBuffBase
local XBuffScript10569412 = XDlcScriptManager.RegBuffScript(10569412, "XBuffScript10569412", Base)

local CharacterId = 1056
local CooldownBlackboardKey = 10569412
local TriggerInterval = 1
local SwordScarBuff = 1056020
local ExtraJianqiDamageMagic = 1056021
local ExtraJianqiEffectMagic = 1056038
local JianqiDamageTalentBuff = 10569413
local JianqiLifeCostMagic = 10569517
local JianqiDamageMarkerBuff = 10569518
local JianqiDamageEnhanceMagic = 10569519
local ZhenleiHealTalentBuff = 10569414
local ZhenleiFinishActionId = 1051068
local TalentHealKeyframeEventName = "talentHeal"
local ZhenleiHealMagic = 10569520
local JianqiActionIds = {
    [1051040] = true,
    [1051041] = true,
    [1051042] = true,
    [1051043] = true,
    [1051045] = true,
    [1051046] = true,
    [1051047] = true,
    [1051048] = true,
    [1051049] = true,
}
local JianqiDamageSourceMagics = {
    [10564101] = true,
    [10564601] = true,
}

function XBuffScript10569412:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._nextExtraJianqiTime = self._proxy:GetFightTime()
    if isGainControl then
        local success, nextExtraJianqiTime = self._proxy:TryGetBBFloat(XVarDomain.Npc, self._uuid,
            CooldownBlackboardKey)
        if success then
            self._nextExtraJianqiTime = nextExtraJianqiTime
        end
        return
    end

    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, CooldownBlackboardKey)
    self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, CooldownBlackboardKey, self._nextExtraJianqiTime)
end

function XBuffScript10569412:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
end

-- Jianqi talent: each successful Jianqi action costs max life and refreshes the three-second damage marker.
function XBuffScript10569412:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not JianqiActionIds[skillActionId] or not self:IsCharacter1056() then
        return
    end

    local talentLevel = self:GetTalentLevel(JianqiDamageTalentBuff)
    if talentLevel <= 0 then
        return
    end

    local maxLife = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life)
    local currentLife = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life)
    if maxLife <= 0 or currentLife < maxLife * 0.4 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, JianqiLifeCostMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, JianqiDamageMarkerBuff, 1)
end

-- Zhenlei talent: the landing talentHeal keyframe restores missing life by the 10569414 level.
function XBuffScript10569412:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if launcher ~= self._uuid or eventName ~= TalentHealKeyframeEventName or skillActionId ~= ZhenleiFinishActionId
        or not self:IsCharacter1056() then
        return
    end

    local talentLevel = self:GetTalentLevel(ZhenleiHealTalentBuff)
    if talentLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, ZhenleiHealMagic, talentLevel)
    end
end

-- Sword-scar talent: once each second, any qualifying hit on a scarred target creates one extra Jianqi.
function XBuffScript10569412:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not self:IsCharacter1056() then
        return
    end

    self:TryApplyJianqiDamageEnhance(eventArgs)

    if not eventArgs.Target or eventArgs.Target == 0 or eventArgs.Id == ExtraJianqiDamageMagic
        or not self._proxy:CheckBuffByKind(eventArgs.Target, SwordScarBuff) then
        return
    end

    local fightTime = self._proxy:GetFightTime()
    if fightTime < self:GetNextExtraJianqiTime() then
        return
    end

    self._nextExtraJianqiTime = fightTime + TriggerInterval
    self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, CooldownBlackboardKey, self._nextExtraJianqiTime)
    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, ExtraJianqiDamageMagic)
    self._proxy:ApplyMagic(self._uuid, eventArgs.Target, ExtraJianqiEffectMagic)
end

-- Jianqi damage marker: while active, attach the talent bonus only to confirmed Jianqi damage contexts.
function XBuffScript10569412:TryApplyJianqiDamageEnhance(eventArgs)
    if not JianqiDamageSourceMagics[eventArgs.Id]
        or not self._proxy:CheckBuffByKind(self._uuid, JianqiDamageMarkerBuff) then
        return
    end

    local talentLevel = self:GetTalentLevel(JianqiDamageTalentBuff)
    if talentLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, JianqiDamageEnhanceMagic, talentLevel, eventArgs.ContextId, 1)
    end
end

function XBuffScript10569412:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                              deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID == self._uuid then
        self._nextExtraJianqiTime = nil
    end
end

-- Restore the synchronized cooldown after a death or script reconstruction without shortening it.
function XBuffScript10569412:GetNextExtraJianqiTime()
    if self._nextExtraJianqiTime ~= nil then
        return self._nextExtraJianqiTime
    end

    local success, nextExtraJianqiTime = self._proxy:TryGetBBFloat(XVarDomain.Npc, self._uuid,
        CooldownBlackboardKey)
    self._nextExtraJianqiTime = success and nextExtraJianqiTime or self._proxy:GetFightTime()
    return self._nextExtraJianqiTime
end

function XBuffScript10569412:GetTalentLevel(buffId)
    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10569412:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

function XBuffScript10569412:Terminate()
    self._nextExtraJianqiTime = nil

    Base.Terminate(self)
end

return XBuffScript10569412
