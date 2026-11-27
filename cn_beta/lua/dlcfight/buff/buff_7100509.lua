-- 主效果为常驻词缀，只监听本人红球白名单伤害的击杀或破韧结果，同一目标每周期随机一次。
-- 可调参数：红蓝随机权重（无单位）；调试日志开关；同类日志间隔（战斗时间秒）。
-- 三级共用固定红50、蓝50权重，即各50%；二三级复制一级，不随等级提高概率。
-- 词缀等级只接受整数1、2、3，在随机前读取当前等级；非法不抽取、不占用目标奖励资格。
-- 7100510、7100511为瞬时回能效果，单位分别为属性49、50的能量点，数值由三级效果表控制。
-- 三级回能直接使用用户最新效果表，允许各级不同；本脚本不修改表。
local ENABLE_DEBUG_LOG = true
local LOG_INTERVAL_SECONDS = 1
local DEFAULT_RED_ENERGY_WEIGHT = 50
local DEFAULT_BLUE_ENERGY_WEIGHT = 50

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100509 : XBuffBase
local XBuffScript7100509 = XDlcScriptManager.RegBuffScript(7100509, "XBuffScript7100509", Base)

-- 红球击杀或击破弱点后，随机回复红球或蓝球能量。
local RED_ORB_DAMAGE_MAGICS = {
    [7100107] = true,
    [7100108] = true,
    [7100109] = true,
}

local RED_ORB_EXECUTE_MAGICS = {
    [7100116] = true,
    [7100117] = true,
    [7100118] = true,
}

local RED_ENERGY_MAGIC = 7100510 -- 回复红球能量的效果 Magic。
local BLUE_ENERGY_MAGIC = 7100511 -- 回复蓝球能量的效果 Magic。

function XBuffScript7100509:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- Buff 效果仍然生效时重新获得控制，不重置按目标记录的防重复状态。
    self._redDamageTargets = self._redDamageTargets or {}
    self._rewardedTargets = self._rewardedTargets or {}
    self._redEnergyWeight = self._redEnergyWeight or DEFAULT_RED_ENERGY_WEIGHT
    self._blueEnergyWeight = self._blueEnergyWeight or DEFAULT_BLUE_ENERGY_WEIGHT
end

function XBuffScript7100509:LogLimited(key, message)
    if not ENABLE_DEBUG_LOG then
        return
    end
    local now = self._proxy:GetFightTime()
    self._logTimes = self._logTimes or {}
    local previous = self._logTimes[key]
    if previous ~= nil and now >= previous and now - previous < LOG_INTERVAL_SECONDS then
        return
    end
    self._logTimes[key] = now
    XLog.Debug("[指挥官红球随机回能] 角色=" .. tostring(self._uuid) .. "，主词缀=7100509，" .. message)
end

function XBuffScript7100509:GetValidLevel(targetUUID)
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level ~= level or level < 1 or level > 3 or level % 1 ~= 0 then
        self:LogLimited("invalid_level", "回能未触发：等级非法，等级=" .. tostring(level)
            .. "，目标=" .. tostring(targetUUID) .. "，效果=7100510或7100511，要求整数1至3")
        return nil
    end
    return level
end

function XBuffScript7100509:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
end

---@param launcherId number 伤害来源 NPC 的 UUID
---@param targetId number 伤害目标 NPC 的 UUID
---@param magicId number 造成伤害的 Magic ID
function XBuffScript7100509:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage,
    elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
        elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if targetId == nil or targetId == 0 or targetId == self._uuid then
        return
    end

    if launcherId == self._uuid and
        (RED_ORB_DAMAGE_MAGICS[magicId] or RED_ORB_EXECUTE_MAGICS[magicId]) then
        self._redDamageTargets[targetId] = true
    else
        -- 后续非红球伤害命中时，清除先前红球命中的记录，避免错误归因击杀。
        self._redDamageTargets[targetId] = nil
    end
end

---@param npcUUID number 死亡 NPC 的 UUID
---@param killerUUID number 击杀者 NPC 的 UUID
---@param magicId number 死亡事件记录的 Magic ID
function XBuffScript7100509:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
    magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, rebootType, rebootId)

    if killerUUID ~= self._uuid then
        self._redDamageTargets[npcUUID] = nil
        return
    end

    local deathMagicIsRed = RED_ORB_DAMAGE_MAGICS[magicId] or RED_ORB_EXECUTE_MAGICS[magicId]
    if self._redDamageTargets[npcUUID] or deathMagicIsRed then
        self:GrantRandomEnergy(npcUUID)
    end
    self._redDamageTargets[npcUUID] = nil
end

---@param launcherUUID number 伤害来源 NPC 的 UUID
---@param targetUUID number 弱点量表被打空的 NPC 的 UUID
---@param magicId number 打空弱点量表的 Magic ID
function XBuffScript7100509:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNpcBrokenAfter(self, launcherUUID, targetUUID, magicId)

    if launcherUUID ~= self._uuid or not RED_ORB_DAMAGE_MAGICS[magicId] then
        return
    end

    self:GrantRandomEnergy(targetUUID)
end

function XBuffScript7100509:OnNpcRecoverBrokenAfter(targetUUID)
    Base.OnNpcRecoverBrokenAfter(self, targetUUID)

    -- 目标弱点恢复后进入新的破韧周期，可以再次触发效果。
    self._rewardedTargets[targetUUID] = nil
    self._redDamageTargets[targetUUID] = nil
end

function XBuffScript7100509:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self._rewardedTargets[npcUUID] = nil
    self._redDamageTargets[npcUUID] = nil
end

---@param targetUUID number 触发击杀或破韧奖励的目标 UUID
function XBuffScript7100509:GrantRandomEnergy(targetUUID)
    if targetUUID == nil or targetUUID == 0 or targetUUID == self._uuid
        or self._rewardedTargets[targetUUID] then
        return
    end

    local level = self:GetValidLevel(targetUUID)
    if level == nil then
        return
    end

    local redWeight = math.max(0, self._redEnergyWeight or 0)
    local blueWeight = math.max(0, self._blueEnergyWeight or 0)
    local totalWeight = redWeight + blueWeight
    if totalWeight <= 0 then
        return
    end

    -- 先记录已奖励目标，避免死亡与破韧回调同时到达时重复发放。
    self._rewardedTargets[targetUUID] = true
    local roll = self._proxy:Random(1, totalWeight)
    if roll <= redWeight then
        self._proxy:ApplyMagic(self._uuid, self._uuid, RED_ENERGY_MAGIC, level)
        self:LogLimited("reward_red", "目标奖励资格已消费，执行红能回复，目标=" .. tostring(targetUUID)
            .. "，效果=" .. tostring(RED_ENERGY_MAGIC) .. "，等级=" .. tostring(level) .. "，随机值=" .. tostring(roll))
    elseif blueWeight > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, BLUE_ENERGY_MAGIC, level)
        self:LogLimited("reward_blue", "目标奖励资格已消费，执行蓝能回复，目标=" .. tostring(targetUUID)
            .. "，效果=" .. tostring(BLUE_ENERGY_MAGIC) .. "，等级=" .. tostring(level) .. "，随机值=" .. tostring(roll))
    end
end

function XBuffScript7100509:Terminate()
    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    self._proxy:UnregisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRevive)
    Base.Terminate(self)
end

return XBuffScript7100509
