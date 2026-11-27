local Base = require('Buff/BuffBase/XBuffBase')

---@class XBuffScript10519418 : XBuffBase
---@field _detonatedTargetsByActionCast table<string, table<number, boolean>>|false 本控制周期内各次振雷斩已引爆的目标
local XBuffScript10519418 = XDlcScriptManager.RegBuffScript(10519418, 'XBuffScript10519418', Base)

local CharacterId = 1051
local ScarBuffKind = 10511012
local ScarDamageTalent = 10519419
local BossScarStackTalent = 10519420
local Skill3EnergyTalent = 10519421
local ScarDamageMagic = 10519523
local Skill3EnergyMagic = 10519524
local BaseScarStackLimit = 1
local BossScarStackLimitPerLevel = 1
local BossScarStackTalentMaxLevel = 5
local BossMonsterKind = ENpcKind.BossMonster
local ThunderMissileId = 10511011
local ThunderFirstLaunchDelay = 0.2
local ThunderLaunchInterval = 0.1
local ThunderLaunchIds = {
    10511011,
    10511012,
    10511013,
    10511014,
}
local Skill1FirstActionId = 1051011
local Skill1SecondActionId = 1051013
local DenglongFinishActionId = 1051062
local DenglongStartActionIds = {
    [1051060] = true,
    [1051061] = true,
}
local Skill3ActionIds = {
    [1051031] = true,
    [1051063] = true,
}
local Skill1ScarSourceActionByMagic = {
    [10511101] = Skill1FirstActionId,
    [10511105] = Skill1SecondActionId,
}
local DenglongScarSourceMagics = {
    [10516010] = true,
    [10516101] = true,
    [10516105] = true,
    [10516201] = true,
    [10516205] = true,
}
local ScarSourceMagics = {
    [10511101] = true,
    [10511105] = true,
    [10516010] = true,
    [10516101] = true,
    [10516105] = true,
    [10516201] = true,
    [10516205] = true,
}
local ScarDamageSourceMagics = {
    [10511101] = true,
    [10511105] = true,
    [10516010] = true,
    [10516101] = true,
    [10516105] = true,
    [10516201] = true,
    [10516205] = true,
    [10516310] = true,
    [10516314] = true,
    [10516401] = true,
    [10516410] = true,
}
local ThunderFinishDamageMagic = 10516410
local ScarSettlementKeepSeconds = 10
local ActionCastMappingKeepSeconds = 12
local THUNDER_FINISH_ACTION_ID = 1051068

---@param isGainControl boolean
function XBuffScript10519418:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._scarTokenSerial = 0
    self._settledTargetsByScarToken = {}
    self._scarTokenByActionCast = {}
    self._fallbackScarTokenByAction = {}
    self._currentDenglongScarToken = nil

    -- 控制权切换会打断旧动作；重连后只接收重新开始并登记过的振雷斩，不从旧伤害回调补建记录。
    if not self._detonatedTargetsByActionCast then
        self._detonatedTargetsByActionCast = {}
    else
        for actionCastKey in pairs(self._detonatedTargetsByActionCast) do
            self._detonatedTargetsByActionCast[actionCastKey] = nil
        end
    end
end

function XBuffScript10519418:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- Read the raw damage event so the per-cast SkillActionCastId remains available for scar settlement.
function XBuffScript10519418:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)

    if eventType ~= EWorldEvent.NpcDamage or not eventArgs then
        return
    end

    self:OnNpcDamageWithCastId(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.MagicId,
        eventArgs.SkillActionId, eventArgs.SkillActionCastId)
end

-- Scar damage talent: apply the current 10519419 level to only the designated damage contexts.
function XBuffScript10519418:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not self:IsCharacter1051()
        or not ScarDamageSourceMagics[eventArgs.Id] then
        return
    end

    local talentLevel = self:GetTalentLevel(ScarDamageTalent)
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ScarDamageMagic, talentLevel, eventArgs.ContextId, 1)
end

-- Create the action-plus-CastId mapping after the engine increments the action's CastId.
---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript10519418:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1051() then
        return
    end

    if skillActionId == THUNDER_FINISH_ACTION_ID then
        self:RegisterThunderDetonationCast(skillActionId)
        return
    end

    if Skill3ActionIds[skillActionId] then
        self:TryGrantSkill3Energy()
    end

    local scarToken = nil
    if skillActionId == Skill1FirstActionId then
        scarToken = self:CreateScarToken('skill1-first')
    elseif skillActionId == Skill1SecondActionId then
        scarToken = self:CreateScarToken('skill1-second')
    elseif DenglongStartActionIds[skillActionId] then
        scarToken = self:CreateScarToken('denglong')
        self._currentDenglongScarToken = scarToken
        self:ScheduleDenglongScarTokenClear(scarToken)
    elseif skillActionId == DenglongFinishActionId then
        scarToken = self._currentDenglongScarToken
        if not scarToken then
            scarToken = self:CreateScarToken('denglong')
            self._currentDenglongScarToken = scarToken
            self:ScheduleDenglongScarTokenClear(scarToken)
        end
    else
        return
    end

    self._fallbackScarTokenByAction[skillActionId] = scarToken

    local skillActionCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId)
    if skillActionCastId and skillActionCastId > 0 then
        local actionCastKey = self:GetActionCastKey(skillActionId, skillActionCastId)
        self._scarTokenByActionCast[actionCastKey] = scarToken
        self:ScheduleActionCastMappingClear(actionCastKey, scarToken)
    end
end

-- Skill-three talent: each successful small- or odachi-sword Skill 3 startup grants Denglong energy once.
function XBuffScript10519418:TryGrantSkill3Energy()
    local talentLevel = self:GetTalentLevel(Skill3EnergyTalent)
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill3EnergyMagic, talentLevel)
end

-- 伤痕按技能施放结算；振雷斩末段同时传入动作和CastId，避免多段伤害重复引爆。
---@param launcherId number
---@param targetId number
---@param magicId number
---@param skillActionId number
---@param skillActionCastId number
function XBuffScript10519418:OnNpcDamageWithCastId(launcherId, targetId, magicId, skillActionId, skillActionCastId)
    if launcherId ~= self._uuid or targetId == 0 or not self:IsCharacter1051() then
        return
    end

    if ScarSourceMagics[magicId] then
        local scarToken = self:GetScarTokenForDamage(magicId, skillActionId, skillActionCastId)
        if scarToken then
            self:TryAddScar(targetId, scarToken)
        end
    elseif magicId == ThunderFinishDamageMagic then
        self:TryDetonateScar(targetId, skillActionId, skillActionCastId)
    end
end

-- Resolve ordinary multi-hit skills by their own CastId and combine Denglong start and finish into one token.
function XBuffScript10519418:GetScarTokenForDamage(magicId, skillActionId, skillActionCastId)
    -- 溯轮杀子弹会继承首段的动作CastId，先按伤害Magic所属段落取令牌，避免两段合并。
    local skill1SourceActionId = Skill1ScarSourceActionByMagic[magicId]
    if skill1SourceActionId then
        if skillActionCastId and skillActionCastId > 0 then
            local scarToken = self._scarTokenByActionCast[self:GetActionCastKey(skill1SourceActionId, skillActionCastId)]
            if scarToken then
                return scarToken
            end
        end

        return self._fallbackScarTokenByAction[skill1SourceActionId]
    end

    if skillActionId and skillActionCastId and skillActionCastId > 0 then
        local scarToken = self._scarTokenByActionCast[self:GetActionCastKey(skillActionId, skillActionCastId)]
        if scarToken then
            return scarToken
        end
    end

    if skillActionId then
        local scarToken = self._fallbackScarTokenByAction[skillActionId]
        if scarToken then
            return scarToken
        end
    end

    if DenglongScarSourceMagics[magicId] then
        return self._currentDenglongScarToken
            or self._fallbackScarTokenByAction[DenglongFinishActionId]
    end

    return nil
end

-- Scar talent: the first eligible hit records this target before checking its current scar stack cap.
function XBuffScript10519418:TryAddScar(targetId, scarToken)
    local settledTargets = self._settledTargetsByScarToken[scarToken]
    if not settledTargets then
        settledTargets = {}
        self._settledTargetsByScarToken[scarToken] = settledTargets
        self:ScheduleScarSettlementClear(scarToken)
    end

    if settledTargets[targetId] then
        return
    end

    settledTargets[targetId] = true
    local scarStackLimit = self:GetScarStackLimit(targetId)
    if self._proxy:GetBuffStacks(targetId, ScarBuffKind) >= scarStackLimit then
        return
    end

    self._proxy:ApplyMagic(self._uuid, targetId, ScarBuffKind, 1)
end

-- Boss scar talent: only Boss monsters receive one additional Scar stack per talent level.
function XBuffScript10519418:GetScarStackLimit(targetId)
    if self._proxy:GetNpcKind(targetId) ~= BossMonsterKind then
        return BaseScarStackLimit
    end

    local hasTalent, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, BossScarStackTalent)
    if not hasTalent or not talentLevel or talentLevel <= 0 then
        return BaseScarStackLimit
    end

    talentLevel = math.min(talentLevel, BossScarStackTalentMaxLevel)
    return BaseScarStackLimit + talentLevel * BossScarStackLimitPerLevel
end

-- 振雷斩末段开始时登记本次施放；不同施放独立持有目标记录，旧清理任务不能清掉新记录。
---@param skillActionId number
function XBuffScript10519418:RegisterThunderDetonationCast(skillActionId)
    local skillActionCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId)
    if skillActionCastId <= 0 then
        return
    end

    local actionCastKey = self:GetActionCastKey(skillActionId, skillActionCastId)
    if self._detonatedTargetsByActionCast[actionCastKey] then
        return
    end

    local detonatedTargets = {}
    self._detonatedTargetsByActionCast[actionCastKey] = detonatedTargets
    self._proxy:AddTimerTask(ActionCastMappingKeepSeconds, function()
        if self._detonatedTargetsByActionCast[actionCastKey] == detonatedTargets then
            self._detonatedTargetsByActionCast[actionCastKey] = nil
        end
    end)
end

-- 振雷斩末段对每个目标只引爆一次；先登记已处理，再跨端移除伤痕并按层数快照安排落雷。
---@param targetId number
---@param skillActionId number
---@param skillActionCastId number
function XBuffScript10519418:TryDetonateScar(targetId, skillActionId, skillActionCastId)
    if skillActionId ~= THUNDER_FINISH_ACTION_ID or not skillActionCastId or skillActionCastId <= 0 then
        return
    end

    local actionCastKey = self:GetActionCastKey(skillActionId, skillActionCastId)
    local detonatedTargets = self._detonatedTargetsByActionCast[actionCastKey]
    if not detonatedTargets or detonatedTargets[targetId] then
        return
    end

    local scarStacks = self._proxy:GetBuffStacks(targetId, ScarBuffKind)
    if scarStacks <= 0 then
        return
    end

    detonatedTargets[targetId] = true
    self._proxy:RemoveBuffByKindAndCount(targetId, ScarBuffKind, 0)

    for stackIndex = 1, scarStacks do
        local launchDelay = ThunderFirstLaunchDelay + (stackIndex - 1) * ThunderLaunchInterval
        self._proxy:AddTimerTask(launchDelay, function()
            local launchId = ThunderLaunchIds[self._proxy:Random(1, #ThunderLaunchIds)]
            self._proxy:LaunchMissile(self._uuid, self._uuid, launchId, ThunderMissileId, 1)
        end)
    end
end

-- Unique scar token per logical skill release; token strings avoid collisions across repeated casts.
function XBuffScript10519418:CreateScarToken(category)
    self._scarTokenSerial = self._scarTokenSerial + 1
    return category .. ':' .. self._scarTokenSerial
end

function XBuffScript10519418:GetActionCastKey(skillActionId, skillActionCastId)
    return skillActionId .. ':' .. skillActionCastId
end

-- Talent levels are read from their synced tree Buffs; the core Buff's own level is not used for child effects.
function XBuffScript10519418:GetTalentLevel(buffId)
    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

-- Keep the per-target settlement record long enough for every delayed child missile in the current chain.
function XBuffScript10519418:ScheduleScarSettlementClear(scarToken)
    self._proxy:AddTimerTask(ScarSettlementKeepSeconds, function()
        self._settledTargetsByScarToken[scarToken] = nil
    end)
end

-- Remove old action-CastId mappings without affecting newer casts of the same action.
function XBuffScript10519418:ScheduleActionCastMappingClear(actionCastKey, scarToken)
    self._proxy:AddTimerTask(ActionCastMappingKeepSeconds, function()
        if self._scarTokenByActionCast[actionCastKey] == scarToken then
            self._scarTokenByActionCast[actionCastKey] = nil
        end
    end)
end

-- Denglong start and finish are one logical release; a later release cannot be cleared by an older timer.
function XBuffScript10519418:ScheduleDenglongScarTokenClear(scarToken)
    self._proxy:AddTimerTask(ActionCastMappingKeepSeconds, function()
        if self._currentDenglongScarToken == scarToken then
            self._currentDenglongScarToken = nil
        end
    end)
end

function XBuffScript10519418:Terminate()
    self._settledTargetsByScarToken = {}
    self._scarTokenByActionCast = {}
    self._fallbackScarTokenByAction = {}
    self._currentDenglongScarToken = nil
    self._detonatedTargetsByActionCast = false

    Base.Terminate(self)
end

function XBuffScript10519418:IsCharacter1051()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10519418
