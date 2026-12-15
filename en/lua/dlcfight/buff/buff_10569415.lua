local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569415 : XBuffBase
local XBuffScript10569415 = XDlcScriptManager.RegBuffScript(10569415, "XBuffScript10569415", Base)

local CharacterId = 1056
local CooldownBlackboardKey = 10569415
local CooldownTriggerInterval = 1
local SwordScarBuff = 1056020
local DualBladeSwordScarStackBuff = 1056024
local OdachiStateBuff = 10513101
local CooldownRefundTalentBuff = 10569415
local SwordScarCritTalentBuff = 10569417
local Skill1CooldownRefundMagic = 10569521
local Skill2CooldownRefundMagic = 10569522
local SwordScarCritStackMagic = 10569523
local JianqiDamageSourceMagics = {
    [10564101] = true,
    [10564601] = true,
}
local SwordScarDamageMagic = 1056021

function XBuffScript10569415:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._nextCooldownRefundTime = self._proxy:GetFightTime()
    if isGainControl then
        local success, nextCooldownRefundTime = self._proxy:TryGetBBFloat(XVarDomain.Npc, self._uuid,
            CooldownBlackboardKey)
        if success then
            self._nextCooldownRefundTime = nextCooldownRefundTime
        end
        return
    end

    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, CooldownBlackboardKey)
    self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, CooldownBlackboardKey, self._nextCooldownRefundTime)
end

function XBuffScript10569415:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

-- Sword-scar cooldown branch: the first small-sword Jianqi hit on any normal scarred target refunds both skill CDs.
function XBuffScript10569415:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not self:IsCharacter1056()
        or not JianqiDamageSourceMagics[eventArgs.Id] or self:IsOdachiActive()
        or not eventArgs.Target or eventArgs.Target == 0
        or not self._proxy:CheckBuffByKind(eventArgs.Target, SwordScarBuff)
        or not self._proxy:CheckBuffByKind(eventArgs.Target, DualBladeSwordScarStackBuff) then
        return
    end

    if self:GetTalentLevel(CooldownRefundTalentBuff) <= 0 then
        return
    end

    local fightTime = self._proxy:GetFightTime()
    if fightTime < self:GetNextCooldownRefundTime() then
        return
    end

    self._nextCooldownRefundTime = fightTime + CooldownTriggerInterval
    self._proxy:SetBBFloat(XVarDomain.Npc, self._uuid, CooldownBlackboardKey, self._nextCooldownRefundTime)
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1CooldownRefundMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill2CooldownRefundMagic, 1)
end

-- Sword-scar critical branch: every 1056021 damage settlement, including the 10569412 extra Jianqi, adds one stack.
function XBuffScript10569415:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                 elementType, realDamage, isCritical, skillActionId, magicTags,
                                                 customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if launcherId ~= self._uuid or magicId ~= SwordScarDamageMagic or not self:IsCharacter1056() then
        return
    end

    local talentLevel = self:GetTalentLevel(SwordScarCritTalentBuff)
    if talentLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, SwordScarCritStackMagic, talentLevel)
    end
end

function XBuffScript10569415:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID == self._uuid then
        self._nextCooldownRefundTime = nil
    end
end

-- Recover the synchronized one-second gate after death or script reconstruction without shortening it.
function XBuffScript10569415:GetNextCooldownRefundTime()
    if self._nextCooldownRefundTime ~= nil then
        return self._nextCooldownRefundTime
    end

    local success, nextCooldownRefundTime = self._proxy:TryGetBBFloat(XVarDomain.Npc, self._uuid,
        CooldownBlackboardKey)
    self._nextCooldownRefundTime = success and nextCooldownRefundTime or self._proxy:GetFightTime()
    return self._nextCooldownRefundTime
end

function XBuffScript10569415:GetTalentLevel(buffId)
    if buffId == CooldownRefundTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10569415:IsOdachiActive()
    return self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff)
end

function XBuffScript10569415:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

function XBuffScript10569415:Terminate()
    self._nextCooldownRefundTime = nil

    Base.Terminate(self)
end

return XBuffScript10569415
