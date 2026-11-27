--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------

local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript106101711 : XBuffBase
---@field _talentLevel number
---@field _isFullChainHyperComputeActive boolean
---@field _needsFullChainStateSync boolean
---@field _flowerAttackBuffTargetUuids table<number, boolean>
---@field _damageLimitBuffTargetUuids table<number, boolean>
---@field _livePlayerUuids table<number, boolean>
local XBuffScript106101711 = XDlcScriptManager.RegBuffScript(106101711, "XBuffScript106101711", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local pairs = pairs
local ipairs = ipairs
local min = math.min
local max = math.max
local EnterFullChainHyperCompute = EWorldEvent.EnterFullChainHyperCompute
local FullChainHyperComputeEnd = EWorldEvent.FullChainHyperComputeEnd
local NpcCure = EWorldEvent.NpcCure

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local FLOWER_HEAL_MAGIC = 105501006
local FLOWER_ATTACK_BUFF = 106101812
local FULL_CHAIN_DAMAGE_LIMIT_BUFF = 106101813
local MAX_TALENT_LEVEL = 5
local FULL_CHAIN_HYPER_COMPUTE_STATE = 3 -- EFullChainState.InHyperCompute

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

-- 首次初始化和重获控制共用入口，恢复等级及事件回调依赖的状态。
---@param isGainControl boolean
function XBuffScript106101711:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local talentLevel = self._proxy:GetBuffLevel() or 0
    self._talentLevel = min(max(talentLevel, 0), MAX_TALENT_LEVEL)
    self._isFullChainHyperComputeActive = false
    self._flowerAttackBuffTargetUuids = self._flowerAttackBuffTargetUuids or {}
    for key in pairs(self._flowerAttackBuffTargetUuids) do
        self._flowerAttackBuffTargetUuids[key] = nil
    end
    self._damageLimitBuffTargetUuids = self._damageLimitBuffTargetUuids or {}
    for key in pairs(self._damageLimitBuffTargetUuids) do
        self._damageLimitBuffTargetUuids[key] = nil
    end

    -- 首次初始化和接管都等待同步状态就绪，避免单次查询失败后整轮FC不再触发。
    self._needsFullChainStateSync = true
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

-- FullChain领域开始：开启花治疗攻击增益并提高全队伤害上限；重连只重建两种增益的目标记录。
---@param isResume boolean
function XBuffScript106101711:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._needsFullChainStateSync = false
    self._isFullChainHyperComputeActive = true

    if isResume then
        self:RecordExistingFlowerAttackBuffTargets()
        self:RecordExistingDamageLimitBuffTargets()
        return
    end

    -- 原712的伤害上限并入711，等级跟随711；重复进入时先清理上一次记录。
    self:ClearDamageLimitBuffs()
    if self._talentLevel <= 0 then
        return
    end

    for uuid in pairs(self:GetLivePlayerUuids()) do
        self._proxy:ApplyMagic(self._uuid, uuid, FULL_CHAIN_DAMAGE_LIMIT_BUFF, self._talentLevel, 0, 0)
        self._damageLimitBuffTargetUuids[uuid] = true
    end
end

-- FullChain领域结束：移除本领域的花治疗攻击增益与全队伤害上限。
function XBuffScript106101711:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._needsFullChainStateSync = false
    self._isFullChainHyperComputeActive = false
    self:ClearFlowerAttackBuffs()
    self:ClearDamageLimitBuffs()
end

-- FC期间收到持有者的花治疗通知：给该名队友叠加812，不再要求治疗溢出。
---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param value number
---@param skillActionId number
function XBuffScript106101711:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)

    -- 治疗通知可能早于首个Update，先完成待恢复的FC窗口，避免漏掉第一次花治疗。
    self:TrySyncFullChainState()

    if not self._isFullChainHyperComputeActive or launcherId ~= self._uuid or magicId ~= FLOWER_HEAL_MAGIC or not self:IsValidTeammate(targetId) then
        return
    end

    if self._talentLevel <= 0 then
        return
    end

    -- 812的等级跟随711天赋等级；812配置负责同等级Buff的三层叠加规则。
    self._proxy:ApplyMagic(self._uuid, targetId, FLOWER_ATTACK_BUFF, self._talentLevel, 0, 0)
    self._flowerAttackBuffTargetUuids[targetId] = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number
function XBuffScript106101711:Update(dt)
    Base.Update(self, dt)

    self:TrySyncFullChainState()
end

function XBuffScript106101711:Terminate()
    Base.Terminate(self)

    -- 天赋移除时同步关闭治疗判定并清理两种增益，避免领域效果脱离天赋残留。
    self._needsFullChainStateSync = false
    self._isFullChainHyperComputeActive = false
    self:ClearFlowerAttackBuffs()
    self:ClearDamageLimitBuffs()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XBuffScript106101711:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(NpcCure)
    self._proxy:RegisterEvent(EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(FullChainHyperComputeEnd)
end

-- 711首次初始化/接管恢复：状态未就绪则重试，只重建FC窗口与目标记录，不补发进场收益。
function XBuffScript106101711:TrySyncFullChainState()
    if not self._needsFullChainStateSync then
        return
    end

    local context = self._proxy:GetFullChainContext()
    if not context or not context.CurFullChainState then
        return
    end

    self._needsFullChainStateSync = false
    if context.CurFullChainState:GetHashCode() == FULL_CHAIN_HYPER_COMPUTE_STATE then
        self:OnEnterFullChainHyperCompute(true)
    end
end

-- 队友过滤：812仅提供给受到花治疗的其他存活玩家，不包括1061自己。
---@param targetUuid number
---@return boolean
function XBuffScript106101711:IsValidTeammate(targetUuid)
    if not targetUuid or targetUuid == 0 or targetUuid == self._uuid then
        return false
    end

    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid == targetUuid then
            return self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid)
        end
    end

    return false
end

-- 断线重连恢复：重新记录已经同步的812持有者，保证领域结束仍会清除它们。
function XBuffScript106101711:RecordExistingFlowerAttackBuffTargets()
    self._flowerAttackBuffTargetUuids = self._flowerAttackBuffTargetUuids or {}
    for key in pairs(self._flowerAttackBuffTargetUuids) do
        self._flowerAttackBuffTargetUuids[key] = nil
    end
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if self:IsValidTeammate(uuid) and self._proxy:CheckBuffByKind(uuid, FLOWER_ATTACK_BUFF) then
            self._flowerAttackBuffTargetUuids[uuid] = true
        end
    end
end

-- 领域结束清理：对本领域已记录目标移除812的全部层数。
function XBuffScript106101711:ClearFlowerAttackBuffs()
    for uuid in pairs(self._flowerAttackBuffTargetUuids) do
        if self._proxy:CheckNpc(uuid) then
            self._proxy:RemoveBuffByKindAndCount(uuid, FLOWER_ATTACK_BUFF, 0)
        end
    end

    self._flowerAttackBuffTargetUuids = self._flowerAttackBuffTargetUuids or {}
    for key in pairs(self._flowerAttackBuffTargetUuids) do
        self._flowerAttackBuffTargetUuids[key] = nil
    end
end

-- 领域伤害上限目标：玩家列表中的有效存活角色，且额外确保1061自己包含在内。
---@return table<number, boolean>
function XBuffScript106101711:GetLivePlayerUuids()
    self._livePlayerUuids = self._livePlayerUuids or {}
    local playerUuids = self._livePlayerUuids
    for uuid in pairs(playerUuids) do
        playerUuids[uuid] = nil
    end
    if self:IsValidDamageLimitTarget(self._uuid) then
        playerUuids[self._uuid] = true
    end

    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if self:IsValidDamageLimitTarget(uuid) then
            playerUuids[uuid] = true
        end
    end

    return playerUuids
end

-- 伤害上限Buff仅施加给仍有效且未死亡的玩家角色。
---@param uuid number
---@return boolean|nil
function XBuffScript106101711:IsValidDamageLimitTarget(uuid)
    return uuid and uuid ~= 0 and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid)
end

-- 断线重连恢复：重新记录已同步的813持有者，保证领域结束能完整清理。
function XBuffScript106101711:RecordExistingDamageLimitBuffTargets()
    self._damageLimitBuffTargetUuids = self._damageLimitBuffTargetUuids or {}
    for key in pairs(self._damageLimitBuffTargetUuids) do
        self._damageLimitBuffTargetUuids[key] = nil
    end
    for uuid in pairs(self:GetLivePlayerUuids()) do
        if self._proxy:CheckBuffByKind(uuid, FULL_CHAIN_DAMAGE_LIMIT_BUFF) then
            self._damageLimitBuffTargetUuids[uuid] = true
        end
    end
end

-- 领域或天赋结束清理：只处理本脚本曾施加或重连恢复的813目标。
function XBuffScript106101711:ClearDamageLimitBuffs()
    for uuid in pairs(self._damageLimitBuffTargetUuids) do
        if self._proxy:CheckNpc(uuid) then
            self._proxy:RemoveBuffByKindAndCount(uuid, FULL_CHAIN_DAMAGE_LIMIT_BUFF, 0)
        end
    end

    self._damageLimitBuffTargetUuids = self._damageLimitBuffTargetUuids or {}
    for key in pairs(self._damageLimitBuffTargetUuids) do
        self._damageLimitBuffTargetUuids[key] = nil
    end
end

return XBuffScript106101711
