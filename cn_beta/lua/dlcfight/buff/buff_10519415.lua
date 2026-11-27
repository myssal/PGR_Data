local Base = require('Buff/BuffBase/XBuffBase')

---@class XBuffScript10519415 : XBuffBase
local XBuffScript10519415 = XDlcScriptManager.RegBuffScript(10519415, 'XBuffScript10519415', Base)

local CharacterId = 1051
local CoreTalentBuff = 10519415
local RiftDamageTalentBuff = 10519416
local RiftHealTalentBuff = 10519417
local RiftDamageSourceMagic = 10511081
local RiftDamageStackMagic = 10519518
local RiftDamageEnhanceMagics = {
    [1] = 10519519,
    [2] = 10519520,
    [3] = 10519521,
}
local RiftMaxStackCount = 3
local ZhenleiFinishActionId = 1051068
local TalentHealKeyframeEventName = 'talentHeal'
local RiftHealLaunchId = 10516818
local RiftHealMissileId = 10519417

function XBuffScript10519415:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript10519415:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
end

-- Rift damage uses only existing stacks, so its first hit receives no damage increase.
function XBuffScript10519415:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or eventArgs.Id ~= RiftDamageSourceMagic
        or not self:IsCharacter1051() then
        return
    end

    local talentLevel = self:GetTalentLevel(RiftDamageTalentBuff)
    if talentLevel <= 0 then
        return
    end

    local stackCount = math.min(self._proxy:GetBuffStacks(eventArgs.Target, RiftDamageStackMagic) or 0, RiftMaxStackCount)
    local damageMagic = RiftDamageEnhanceMagics[stackCount]
    if damageMagic then
        self._proxy:ApplyMagic(self._uuid, self._uuid, damageMagic, talentLevel, eventArgs.ContextId, 1)
    end
end

-- Add or refresh the marker only after a Rift damage settlement, including zero-damage settlements.
function XBuffScript10519415:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags,
                                                customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if launcherId ~= self._uuid or magicId ~= RiftDamageSourceMagic or not self:IsCharacter1051() then
        return
    end

    if self:GetTalentLevel(RiftDamageTalentBuff) > 0 then
        self._proxy:ApplyMagic(self._uuid, targetId, RiftDamageStackMagic, 1)
    end
end

-- The Zhenlei talentHeal keyframe launches the self-only healing Rift toward the current lock target.
function XBuffScript10519415:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if launcher ~= self._uuid or eventName ~= TalentHealKeyframeEventName or skillActionId ~= ZhenleiFinishActionId
        or not self:IsCharacter1051() then
        return
    end

    local talentLevel = self:GetTalentLevel(RiftHealTalentBuff)
    if talentLevel <= 0 then
        return
    end

    local _, targetNpcUuid = self._proxy:GetLockTarget()
    if not targetNpcUuid or targetNpcUuid == 0 or not self._proxy:CheckNpc(targetNpcUuid) then
        return
    end

    self._proxy:LaunchMissile(self._uuid, targetNpcUuid, RiftHealLaunchId, RiftHealMissileId, talentLevel)
end

function XBuffScript10519415:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10519415:IsCharacter1051()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10519415
