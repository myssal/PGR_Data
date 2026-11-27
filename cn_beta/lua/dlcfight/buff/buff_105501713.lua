local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501713 : XBuffBase
local XBuffScript105501713 = XDlcScriptManager.RegBuffScript(105501713, "XBuffScript105501713", Base)

local Core1ActionId = 1055020
local Core1DamageMagic = 105501024
local Core2MarkBuff = 105501108
local RequiredMarkStacks = 10
local SpreadMarkStacks = 10

function XBuffScript105501713:Init()
    Base.Init(self)

    self:ResetCore1MarkSpreadState()
end

function XBuffScript105501713:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

-- 二阶段Core1开始：重置本次动作的目标去重和标记扩散状态。
function XBuffScript105501713:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid and skillActionId == Core1ActionId then
        self:ResetCore1MarkSpreadState()
    end
end

-- 二阶段Core1命中：每个目标只在首次命中时判定，避免多段伤害重复查询层数或重复扩散。
function XBuffScript105501713:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    if launcherId ~= self._uuid or magicId ~= Core1DamageMagic or not self:IsValidCore1Target(targetId) then
        return
    end

    if self._core1HitTargetUuids[targetId] then
        return
    end

    self._core1HitTargetUuids[targetId] = true
    if self._hasSpreadCurrentCore1 then
        self:AddCore2MarkStacks(targetId)
        return
    end

    local markStacks = self._proxy:GetBuffStacks(targetId, Core2MarkBuff) or 0
    if markStacks < RequiredMarkStacks then
        return
    end

    self._core1MarkSpreadSourceUuid = targetId
    self._hasSpreadCurrentCore1 = true
    self:SpreadCore2MarkToRecordedTargets()
end

-- 二阶段Core1状态：同一动作内只允许一名10层来源触发一次扩散。
function XBuffScript105501713:ResetCore1MarkSpreadState()
    self._core1HitTargetUuids = {}
    self._core1MarkSpreadSourceUuid = nil
    self._hasSpreadCurrentCore1 = false
end

-- 标记扩散：来源不消耗也不补层，其他本次已命中目标各额外获得10层。
function XBuffScript105501713:SpreadCore2MarkToRecordedTargets()
    for targetUuid in pairs(self._core1HitTargetUuids) do
        if targetUuid ~= self._core1MarkSpreadSourceUuid and self:IsValidCore1Target(targetUuid) then
            self:AddCore2MarkStacks(targetUuid)
        end
    end
end

-- 105501108每次AddBuff增加一层；扩散固定额外叠加10层。
function XBuffScript105501713:AddCore2MarkStacks(targetUuid)
    for _ = 1, SpreadMarkStacks do
        self._proxy:AddBuff(targetUuid, Core2MarkBuff)
    end
end

-- Core1扩散仅处理当前仍有效且存活的伤害目标。
function XBuffScript105501713:IsValidCore1Target(targetUuid)
    return targetUuid
        and targetUuid ~= 0
        and self._proxy:CheckNpc(targetUuid)
        and not self._proxy:IsNpcDead(targetUuid)
end

return XBuffScript105501713
