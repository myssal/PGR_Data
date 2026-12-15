local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569404 : XBuffBase
local XBuffScript10569404 = XDlcScriptManager.RegBuffScript(10569404, "XBuffScript10569404", Base)

local CharacterId = 1056
local CoreTalentBuff = 10569404
local DamageTalentBuff = 10569405
local EnergyTalentBuff = 10569406
local Skill1FirstActionId = 1051011
local Skill1SecondActionId = 1051013
local Skill1StrongArmorBuff = 10569504
local Skill1DamageMagic = 10569505
local Skill1EnergyMagic = 10569506
local Skill1DamageSourceMagics = {
    [10561101] = true,
    [10561105] = true,
}

function XBuffScript10569404:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isSkill1WindowActive = false
end

function XBuffScript10569404:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- Skill 1 and its second stage share one strong-armor window; each stage grants energy once.
function XBuffScript10569404:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1056() then
        return
    end

    if skillActionId == Skill1FirstActionId then
        self:EndSkill1Window()
        self:StartSkill1Window()
        self:GrantSkill1Energy()
        return
    end

    if skillActionId == Skill1SecondActionId then
        self:StartSkill1Window()
        self:GrantSkill1Energy()
        return
    end

    -- Any non-chain action means the previous Skill 1 window has been interrupted or completed.
    self:EndSkill1Window()
end

-- Any Skill 1 stage exit closes its temporary effects; a chained second stage opens a fresh window immediately.
function XBuffScript10569404:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if skillActionId == Skill1FirstActionId and self._proxy:CheckNpcCurrentAction(self._uuid, Skill1SecondActionId) then
        return
    end

    if skillActionId == Skill1FirstActionId or skillActionId == Skill1SecondActionId then
        self:EndSkill1Window()
    end
end

function XBuffScript10569404:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID == self._uuid then
        self:EndSkill1Window()
    end
end

-- Skill 1 damage branch: modify only the two confirmed damage Magic contexts.
function XBuffScript10569404:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not Skill1DamageSourceMagics[eventArgs.Id] then
        return
    end

    local damageLevel = self:GetTalentLevel(DamageTalentBuff)
    if damageLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1DamageMagic, damageLevel, eventArgs.ContextId, 1)
    end
end

function XBuffScript10569404:Terminate()
    self:EndSkill1Window()

    Base.Terminate(self)
end

-- Skill 1 window: the core grants strong armor for both stages.
function XBuffScript10569404:StartSkill1Window()
    if self._isSkill1WindowActive then
        return
    end

    self._isSkill1WindowActive = true

    -- Re-entry protection: clear stale strong armor before creating this Skill 1 window.
    self._proxy:RemoveBuff(self._uuid, Skill1StrongArmorBuff)
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1StrongArmorBuff, self:GetTalentLevel(CoreTalentBuff))
end

-- Skill 1 branch: each cast-stage adds Jianqi energy through the configured magic.
function XBuffScript10569404:GrantSkill1Energy()
    local energyLevel = self:GetTalentLevel(EnergyTalentBuff)
    if energyLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1EnergyMagic, energyLevel)
    end
end

-- Skill 1 cleanup removes the temporary strong-armor Buff on every exit path.
function XBuffScript10569404:EndSkill1Window()
    self._isSkill1WindowActive = false
    self._proxy:RemoveBuff(self._uuid, Skill1StrongArmorBuff)
end

-- Read synced LV4 talent Buff levels; the core level belongs to this script instance.
function XBuffScript10569404:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10569404:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10569404
