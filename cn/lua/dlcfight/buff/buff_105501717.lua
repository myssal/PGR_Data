local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501717 : XBuffBase
local XBuffScript105501717 = XDlcScriptManager.RegBuffScript(105501717, "XBuffScript105501717", Base)

local MaxTalentLevel = 5
local SkillCategory = 1
local ChargeLevel2Category = 2
local FullChainHyperComputeState = 3 -- EFullChainState.InHyperCompute
local AlternatingDamageEnhanceMagic = 105501816
local ChargeArrowDamageEnhanceMarkerBuff = 105501821
local SkillDamageEnhanceMarkerBuff = 105501822

local DamageCategories = {
    [105501014] = ChargeLevel2Category,
    [105501036] = ChargeLevel2Category,
    [105501015] = SkillCategory,
    [105501016] = SkillCategory,
    [105501017] = SkillCategory,
    [105501018] = SkillCategory,
    [105501037] = SkillCategory,
    [105501038] = SkillCategory,
    [105501039] = SkillCategory,
    [105501040] = SkillCategory,
    [105501041] = SkillCategory,
}
local DamageEnhanceMarkers = {
    [ChargeLevel2Category] = ChargeArrowDamageEnhanceMarkerBuff,
    [SkillCategory] = SkillDamageEnhanceMarkerBuff,
}

function XBuffScript105501717:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

function XBuffScript105501717:Terminate()
    Base.Terminate(self)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ChargeArrowDamageEnhanceMarkerBuff, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, SkillDamageEnhanceMarkerBuff, 0)
end

-- 超链协议期间，每段有效伤害结算后刷新另一类增伤标记；不消费自身正在使用的标记。
function XBuffScript105501717:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    if launcherId ~= self._uuid then
        return
    end

    local category = DamageCategories[magicId]
    if not category or self:GetCurrentTalentLevel() <= 0 or not self:IsFullChainHyperComputeActive() then
        return
    end

    if category == ChargeLevel2Category then
        self._proxy:AddBuff(self._uuid, SkillDamageEnhanceMarkerBuff)
    else
        self._proxy:AddBuff(self._uuid, ChargeArrowDamageEnhanceMarkerBuff)
    end
end

-- 每段伤害读取自身类别的同步标记；不依赖释放历史，已有标记在超链结束后仍可持续至到期。
function XBuffScript105501717:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    if not eventArgs or eventArgs.Launcher ~= self._uuid then
        return
    end

    local category = DamageCategories[eventArgs.Id]
    local markerBuff = DamageEnhanceMarkers[category]
    if not markerBuff then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 or not self._proxy:CheckBuffByKind(self._uuid, markerBuff) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, AlternatingDamageEnhanceMagic, talentLevel,
        eventArgs.ContextId, 1)
end

-- 触发资格读取当前超链状态，避免中途获得天赋或接管主控时遗漏之前的进入事件。
function XBuffScript105501717:IsFullChainHyperComputeActive()
    local context = self._proxy:GetFullChainContext()
    return context and context.CurFullChainState
        and context.CurFullChainState:GetHashCode() == FullChainHyperComputeState
end

-- 天赋等级用于读取105501816的五级伤害配置。
function XBuffScript105501717:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

return XBuffScript105501717
