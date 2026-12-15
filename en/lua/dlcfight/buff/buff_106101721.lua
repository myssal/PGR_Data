local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101721 : XBuffBase
local XBuffScript106101721 = XDlcScriptManager.RegBuffScript(106101721, "XBuffScript106101721", Base)

local EnhancedLimitActionId = 1055035
local FlyingBladeBuff = 106101823
local SharedFlyingBladeDamageBuff = 106101826
local FlyingBladeEnhanceTalentBuff = 106101720
local SharedFlyingBladeVisualMisLaunchId = 105509901
local SharedFlyingBladeVisualMisIds = { 105509904, 105509905, 105509906 }
local SharedFlyingBladeEnhanceBuffPairs = {
    [1] = { 106101827, 106101828 },
    [2] = { 106101829, 106101830 },
    [3] = { 106101831, 106101832 },
    [4] = { 106101833, 106101834 },
    [5] = { 106101835, 106101836 },
}
local MaxTalentLevel = 5
local MaxFlyingBladeStacks = 3

function XBuffScript106101721:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

-- 1061强化极限技：消耗全部飞刃，并将每把飞刃的提升效果共享给包含死亡队友的全队。
function XBuffScript106101721:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillActionId ~= EnhancedLimitActionId then
        return
    end

    local flyingBladeStacks = self:GetFlyingBladeStacks()
    local talentLevel = self:GetCurrentTalentLevel()
    if flyingBladeStacks <= 0 or talentLevel <= 0 then
        return
    end

    local flyingBladeEnhanceTalentLevel = self:GetFlyingBladeEnhanceTalentLevel()
    for uuid in pairs(self:GetTeamTargetUuids()) do
        self:ApplySharedFlyingBladeBuffs(uuid, flyingBladeStacks, talentLevel, flyingBladeEnhanceTalentLevel)
        if uuid == self._uuid then
            self:LaunchSharedFlyingBladeVisuals(uuid, flyingBladeStacks)
        end
    end

    -- 719和720分别监听823的移除事件，自动清理跟随表现与1061自身的824/825派生Buff。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, FlyingBladeBuff, 0)
end

-- 强化极限技共享：每把飞刃都提供一层826；解锁720后，额外提供当前721倍率档位对应的上限和减伤。
function XBuffScript106101721:ApplySharedFlyingBladeBuffs(targetUuid, flyingBladeStacks, talentLevel,
                                                            flyingBladeEnhanceTalentLevel)
    local sharedEnhanceBuffPair = SharedFlyingBladeEnhanceBuffPairs[talentLevel]
    for _ = 1, flyingBladeStacks do
        self._proxy:ApplyMagic(self._uuid, targetUuid, SharedFlyingBladeDamageBuff, talentLevel)
        if flyingBladeEnhanceTalentLevel > 0 and sharedEnhanceBuffPair then
            self._proxy:ApplyMagic(self._uuid, targetUuid, sharedEnhanceBuffPair[1], flyingBladeEnhanceTalentLevel)
            self._proxy:ApplyMagic(self._uuid, targetUuid, sharedEnhanceBuffPair[2], flyingBladeEnhanceTalentLevel)
        end
    end
end

-- 强化极限技只在施放者自身生成飞刃表现；队友只获得共享增益。
function XBuffScript106101721:LaunchSharedFlyingBladeVisuals(targetUuid, flyingBladeStacks)
    for index = 1, flyingBladeStacks do
        local visualMisId = SharedFlyingBladeVisualMisIds[index]
        self._proxy:LaunchMissile(self._uuid, targetUuid, SharedFlyingBladeVisualMisLaunchId, visualMisId, 1)
    end
end

-- 共享目标：始终包含1061自身，以及队伍中所有仍存在的角色；死亡队友也保留30秒共享Buff。
function XBuffScript106101721:GetTeamTargetUuids()
    local targetUuids = {}
    if self:IsValidTeamTarget(self._uuid) then
        targetUuids[self._uuid] = true
    end

    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if self:IsValidTeamTarget(uuid) then
            targetUuids[uuid] = true
        end
    end

    return targetUuids
end

function XBuffScript106101721:IsValidTeamTarget(uuid)
    return uuid
        and uuid ~= 0
        and self._proxy:CheckNpc(uuid)
end

-- 721等级决定1.1-1.5倍的共享档位，不读取Buff层数。
function XBuffScript106101721:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

-- 720等级决定共享上限/减伤Buff的数值等级；未拥有720时只共享826。
function XBuffScript106101721:GetFlyingBladeEnhanceTalentLevel()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, FlyingBladeEnhanceTalentBuff)
    if not success then
        return 0
    end

    return math.min(math.max(talentLevel or 0, 0), MaxTalentLevel)
end

-- 飞刃数量只读取同步Buff，避免重连或其他扣刃路径与Lua状态脱节。
function XBuffScript106101721:GetFlyingBladeStacks()
    local stacks = self._proxy:GetBuffStacks(self._uuid, FlyingBladeBuff) or 0
    return math.min(math.max(stacks, 0), MaxFlyingBladeStacks)
end

return XBuffScript106101721
