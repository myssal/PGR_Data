local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501711 : XBuffBase
local XBuffScript105501711 = XDlcScriptManager.RegBuffScript(105501711, "XBuffScript105501711", Base)

local MaxTalentLevel = 5
local FullChainHyperComputeState = 3 -- EFullChainState.InHyperCompute
local ChargeLevel2ActionIds = {
    [1055006] = true,
    [1055026] = true,
}
local ChargeLevel2DamageMagic = 105501036
local ChargeLevel2CooldownDamageMagics = {
    [105501014] = true,
    [ChargeLevel2DamageMagic] = true,
}
local Core2ActionId = 1055021
local Core2DamageMagic = 105501026
local TeamAttackMagic = 105501808
local FullChainDamageLimitBuff = 105501812
local Skill1CooldownReduceMagic = 105501810
local Skill2CooldownReduceMagic = 105501811

-- 首次初始化和重获控制共用入口，恢复等级及事件回调依赖的状态。
function XBuffScript105501711:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isFullChainHyperComputeActive = false
    self._hasTriggeredCurrentChargeLevel2 = false
    self._hasTriggeredCurrentCore2 = false
    self._hasReducedCurrentChargeLevel2Cooldown = false
    self._teamAttackBuffTargetUuids = {}
    self._damageLimitBuffTargetUuids = {}

    -- 接管时从同步状态补回FC窗口，不依赖进入事件与脚本初始化的先后顺序。
    if isGainControl then
        local context = self._proxy:GetFullChainContext()
        if context and context.CurFullChainState
            and context.CurFullChainState:GetHashCode() == FullChainHyperComputeState then
            self:OnEnterFullChainHyperCompute(true)
        end
    end
end

function XBuffScript105501711:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

-- FC开始：开启二蓄/Core2命中增益与二蓄减CD窗口，并给全队施加伤害上限。
function XBuffScript105501711:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._isFullChainHyperComputeActive = true
    self._hasTriggeredCurrentChargeLevel2 = false
    self._hasTriggeredCurrentCore2 = false
    self._hasReducedCurrentChargeLevel2Cooldown = false

    if isResume then
        self:RecordExistingTeamAttackBuffTargets()
        self:RecordExistingDamageLimitBuffTargets()
        return
    end

    -- 清理上一轮领域记录，避免重复进入时遗留攻击增益或重复施加伤害上限。
    self:ClearTeamAttackBuffs()
    self:ClearDamageLimitBuffs()
    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    for uuid in pairs(self:GetLivePlayerUuids()) do
        self._proxy:ApplyMagic(self._uuid, uuid, FullChainDamageLimitBuff, talentLevel)
        self._damageLimitBuffTargetUuids[uuid] = true
    end
end

-- FC结束：关闭命中触发窗口，并移除本领域的攻击增益与伤害上限。
function XBuffScript105501711:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._isFullChainHyperComputeActive = false
    self._hasTriggeredCurrentChargeLevel2 = false
    self._hasTriggeredCurrentCore2 = false
    self._hasReducedCurrentChargeLevel2Cooldown = false
    self:ClearTeamAttackBuffs()
    self:ClearDamageLimitBuffs()
end

function XBuffScript105501711:Terminate()
    Base.Terminate(self)

    -- 天赋移除时关闭命中触发并清理领域收益，避免808/812脱离天赋残留。
    self._isFullChainHyperComputeActive = false
    self._hasTriggeredCurrentChargeLevel2 = false
    self._hasTriggeredCurrentCore2 = false
    self._hasReducedCurrentChargeLevel2Cooldown = false
    self:ClearTeamAttackBuffs()
    self:ClearDamageLimitBuffs()
end

-- 二蓄发射与二阶段Core2开始：分别重置本次动作的一次性命中触发标记。
function XBuffScript105501711:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if ChargeLevel2ActionIds[skillActionId] then
        self._hasTriggeredCurrentChargeLevel2 = false
        self._hasReducedCurrentChargeLevel2Cooldown = false
        return
    end

    if skillActionId == Core2ActionId then
        self._hasTriggeredCurrentCore2 = false
    end
end

-- FC命中：二蓄直击/爆炸首次减CD；爆炸与Core2最终伤害分别触发全队攻击增益。
function XBuffScript105501711:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    if not self._isFullChainHyperComputeActive or launcherId ~= self._uuid then
        return
    end

    -- 减CD与攻击增益独立去重，直击不能消耗后续爆炸的攻击增益机会。
    if ChargeLevel2CooldownDamageMagics[magicId] then
        self:TryReduceChargeLevel2Cooldown()
    end

    if magicId == ChargeLevel2DamageMagic then
        self:TryApplyChargeLevel2TeamAttackBuff()
        return
    end

    -- Core2 第二段由 Lua 发射且不携带动作ID；使用唯一伤害Magic和动作开始时重置的标记识别。
    if magicId == Core2DamageMagic then
        self:TryApplyCore2TeamAttackBuff()
    end
end

-- 二蓄直击或爆炸首次命中：同一发箭仅对自身施加一次技能1/2减CD Magic。
function XBuffScript105501711:TryReduceChargeLevel2Cooldown()
    if self._hasReducedCurrentChargeLevel2Cooldown then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._hasReducedCurrentChargeLevel2Cooldown = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1CooldownReduceMagic, talentLevel)
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill2CooldownReduceMagic, talentLevel)
end

-- 二蓄爆炸首次命中：同一发二蓄无论命中多少目标，只施加一次808。
function XBuffScript105501711:TryApplyChargeLevel2TeamAttackBuff()
    if self._hasTriggeredCurrentChargeLevel2 then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._hasTriggeredCurrentChargeLevel2 = true
    self:ApplyTeamAttackBuff(TeamAttackMagic, talentLevel)
end

-- 二阶段Core2首次最终伤害：同一次Core2无论命中多少目标，只刷新同一份808。
function XBuffScript105501711:TryApplyCore2TeamAttackBuff()
    if self._hasTriggeredCurrentCore2 then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._hasTriggeredCurrentCore2 = true
    self:ApplyTeamAttackBuff(TeamAttackMagic, talentLevel)
end

-- 711等级动态读取：攻击增益、伤害上限与减CD均跟随当前天赋等级，限制为1-5级。
function XBuffScript105501711:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

-- 711攻击增益：对全部有效存活玩家施加808并记录目标，供领域结束时清理。
function XBuffScript105501711:ApplyTeamAttackBuff(magicId, talentLevel)
    for uuid in pairs(self:GetLivePlayerUuids()) do
        self._proxy:ApplyMagic(self._uuid, uuid, magicId, talentLevel)
        self._teamAttackBuffTargetUuids[uuid] = true
    end
end

-- FC团队增益目标：玩家列表中的有效存活角色，且额外确保1055自身包含在内。
function XBuffScript105501711:GetLivePlayerUuids()
    local playerUuids = {}
    if self:IsValidTeamBuffTarget(self._uuid) then
        playerUuids[self._uuid] = true
    end

    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if self:IsValidTeamBuffTarget(uuid) then
            playerUuids[uuid] = true
        end
    end

    return playerUuids
end

-- FC团队增益仅施加给仍有效且未死亡的玩家角色。
function XBuffScript105501711:IsValidTeamBuffTarget(uuid)
    return uuid
        and uuid ~= 0
        and self._proxy:CheckNpc(uuid)
        and not self._proxy:IsNpcDead(uuid)
end

-- 断线重连恢复：只记录已同步的808目标，不补发命中攻击增益。
function XBuffScript105501711:RecordExistingTeamAttackBuffTargets()
    self._teamAttackBuffTargetUuids = {}
    for uuid in pairs(self:GetLivePlayerUuids()) do
        if self._proxy:CheckBuffByKind(uuid, TeamAttackMagic) then
            self._teamAttackBuffTargetUuids[uuid] = true
        end
    end
end

-- 断线重连恢复：只记录已同步的812目标，不重复发放伤害上限。
function XBuffScript105501711:RecordExistingDamageLimitBuffTargets()
    self._damageLimitBuffTargetUuids = {}
    for uuid in pairs(self:GetLivePlayerUuids()) do
        if self._proxy:CheckBuffByKind(uuid, FullChainDamageLimitBuff) then
            self._damageLimitBuffTargetUuids[uuid] = true
        end
    end
end

-- 领域或天赋结束：清理曾施加或重连恢复记录的808攻击增益。
function XBuffScript105501711:ClearTeamAttackBuffs()
    for uuid in pairs(self._teamAttackBuffTargetUuids) do
        if self._proxy:CheckNpc(uuid) then
            self._proxy:RemoveBuffByKindAndCount(uuid, TeamAttackMagic, 0)
        end
    end

    self._teamAttackBuffTargetUuids = {}
end

-- 领域或天赋结束：清理曾施加或重连恢复记录的812伤害上限。
function XBuffScript105501711:ClearDamageLimitBuffs()
    for uuid in pairs(self._damageLimitBuffTargetUuids) do
        if self._proxy:CheckNpc(uuid) then
            self._proxy:RemoveBuffByKindAndCount(uuid, FullChainDamageLimitBuff, 0)
        end
    end

    self._damageLimitBuffTargetUuids = {}
end

return XBuffScript105501711
