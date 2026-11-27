local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10519404 : XBuffBase
local XBuffScript10519404 = XDlcScriptManager.RegBuffScript(10519404, "XBuffScript10519404", Base)

local CharacterId = 1051
local CoreTalentBuff = 10519404
local DamageTalentBuff = 10519405
local EnergyTalentBuff = 10519406
local Skill1FirstActionId = 1051011
local Skill1SecondActionId = 1051013
local Skill1StrongArmorBuff = 10519504
local Skill1DamageMagic = 10519505
local Skill1EnergyBuff = 10519506
local Skill1DamageSourceMagics = {
    [10511101] = true,
    [10511105] = true,
}

function XBuffScript10519404:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isSkill1WindowActive = false
end

function XBuffScript10519404:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- Skill 1 and its second stage share one strong-armor window; each stage grants energy once.
function XBuffScript10519404:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1051() then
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
function XBuffScript10519404:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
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

function XBuffScript10519404:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID == self._uuid then
        self:EndSkill1Window()
    end
end

-- Skill 1 damage branch: modify only the two confirmed damage Magic contexts.
function XBuffScript10519404:ChangeDamageBeforeCalc(eventArgs)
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

function XBuffScript10519404:Terminate()
    self:EndSkill1Window()

    Base.Terminate(self)
end

-- Skill 1 window: core always gives strong armor; the damage branch supplies its matching damage buff.
function XBuffScript10519404:StartSkill1Window()
    if self._isSkill1WindowActive then
        return
    end

    self._isSkill1WindowActive = true

    -- Re-entry protection: clear stale strong armor before creating this Skill 1 window.
    self._proxy:RemoveBuff(self._uuid, Skill1StrongArmorBuff)
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1StrongArmorBuff, self:GetTalentLevel(CoreTalentBuff))
end

-- Skill 1 branch: each cast-stage adds Dragon energy through the configured 10519506 magic.
function XBuffScript10519404:GrantSkill1Energy()
    local energyLevel = self:GetTalentLevel(EnergyTalentBuff)
    if energyLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1EnergyBuff, energyLevel)
    end
end

function XBuffScript10519404:EndSkill1Window()
    self._isSkill1WindowActive = false
    self._proxy:RemoveBuff(self._uuid, Skill1StrongArmorBuff)
end

function XBuffScript10519404:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10519404:IsCharacter1051()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10519404
