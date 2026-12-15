local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101719 : XBuffBase
local XBuffScript106101719 = XDlcScriptManager.RegBuffScript(106101719, "XBuffScript106101719", Base)

local XMarkBuff = 106101822
local FlyingBladeBuff = 106101823
local MaxXMarkStacks = 10
local MaxFlyingBladeStacks = 3
local FlyingBladeVisualMisLaunchId = 105509901
local FlyingBladeVisualMisIds = { 105509901, 105509902, 105509903 }
local FlyingBladeVisualBBKeys = { 1061017191, 1061017192, 1061017193 }

-- 重获控制时接回仍存活的飞刃表现，只补建缺失项，不重复生成已有飞刃。
function XBuffScript106101719:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._flyingBladeVisualMisUuids = self._flyingBladeVisualMisUuids or {}
    self._isTerminating = false
    self._hasClearedResourcesForDown = false

    for index, key in ipairs(FlyingBladeVisualBBKeys) do
        self._proxy:RegisterBBSync(1, self._uuid, key)
        local hasRecord, recordedUuid = self._proxy:TryGetBBInt(1, self._uuid, key)
        local visualMisUuid = hasRecord and recordedUuid or self._flyingBladeVisualMisUuids[index]
        local isValid = false
        if visualMisUuid and visualMisUuid ~= 0 then
            local exists, templateId = self._proxy:MissileUUIDToTemplateId(visualMisUuid)
            isValid = exists and templateId == FlyingBladeVisualMisIds[index]
        end
        self._flyingBladeVisualMisUuids[index] = isValid and visualMisUuid or nil
    end

    -- 重连或先有飞刃后获得719时，按同步层数重建缺失的跟随表现。
    self:SyncFlyingBladeVisuals()
end

function XBuffScript106101719:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCure)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
end

function XBuffScript106101719:Terminate()
    self._isTerminating = true
    self:ClearFlyingBladeVisuals()

    Base.Terminate(self)
end

-- 1061任意治疗：未满三把飞刃时叠加X标记，达到10层后立即清空并转化为一把飞刃。
function XBuffScript106101719:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)

    if launcherId ~= self._uuid or self:GetFlyingBladeStacks() >= MaxFlyingBladeStacks then
        return
    end

    self._proxy:AddBuff(self._uuid, XMarkBuff)
    self:TryConvertXMarkToFlyingBlade()
end

function XBuffScript106101719:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffId ~= FlyingBladeBuff then
        return
    end

    self:SyncFlyingBladeVisuals()
end

function XBuffScript106101719:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffId ~= FlyingBladeBuff then
        return
    end

    self:SyncFlyingBladeVisuals()
end

function XBuffScript106101719:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)

    for index = 1, MaxFlyingBladeStacks do
        local visualMisUuid = self._flyingBladeVisualMisUuids[index]
        if visualMisUuid == missileUUID then
            self._flyingBladeVisualMisUuids[index] = nil
            self._proxy:SetBBInt(1, self._uuid, FlyingBladeVisualBBKeys[index], 0)
            if not self._isTerminating then
                self:SyncFlyingBladeVisuals()
            end
            return
        end
    end
end

-- 1061进入重启等待：立即清空X标记并扣一把天赋飞刃，不等待最终NpcDie。
function XBuffScript106101719:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
                                                    deathType, deathId, reviveType, reviveId)
    Base.OnNpcWaitReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, reviveType, reviveId)

    if npcUUID ~= self._uuid then
        return
    end

    self:ClearTalentResourcesOnDown("NpcWaitRevive")
end

-- 不可重启的死亡仍清理资源；同一次倒地已处理时不再重复扣刃。
function XBuffScript106101719:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID ~= self._uuid then
        return
    end

    self:ClearTalentResourcesOnDown("NpcDie")
end

-- 重启成功后允许下一次倒地再次扣一把飞刃。
function XBuffScript106101719:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if npcUUID ~= self._uuid then
        return
    end

    self._hasClearedResourcesForDown = false
end

-- 对应719死亡惩罚：清空未转化标记、只扣一层飞刃，并同步删去多余的跟随表现。
function XBuffScript106101719:ClearTalentResourcesOnDown(reason)
    if self._hasClearedResourcesForDown then
        return
    end
    self._hasClearedResourcesForDown = true

    local xMarkStacks = self._proxy:GetBuffStacks(self._uuid, XMarkBuff) or 0
    local bladeStacks = self:GetFlyingBladeStacks()
    XLog.Warning(string.format("[106101719Down] event=%s self=%s marks=%s blades=%s",
        tostring(reason), tostring(self._uuid), tostring(xMarkStacks), tostring(bladeStacks)))

    self:ClearXMark()
    if bladeStacks > 0 then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, FlyingBladeBuff, 1)
    end
    self:SyncFlyingBladeVisuals()
end

-- X标记转飞刃：达到10层后先清空X标记，再增加一层飞刃。
function XBuffScript106101719:TryConvertXMarkToFlyingBlade()
    if self._proxy:GetBuffStacks(self._uuid, XMarkBuff) < MaxXMarkStacks then
        return
    end

    self:ClearXMark()
    self._proxy:AddBuff(self._uuid, FlyingBladeBuff)
    self:SyncFlyingBladeVisuals()
end

-- 清空当前未转化的X标记，不影响已获得的飞刃。
function XBuffScript106101719:ClearXMark()
    self._proxy:RemoveBuff(self._uuid, XMarkBuff)
end

-- 飞刃层数只从同步Buff读取，避免重连后出现Lua侧资源不同步。
function XBuffScript106101719:GetFlyingBladeStacks()
    local stacks = self._proxy:GetBuffStacks(self._uuid, FlyingBladeBuff) or 0
    return math.min(math.max(stacks, 0), MaxFlyingBladeStacks)
end

-- 飞刃跟随表现：第1/2/3把飞刃分别对应901/902/903，始终与同步Buff层数保持一致。
function XBuffScript106101719:SyncFlyingBladeVisuals()
    local bladeStacks = self:GetFlyingBladeStacks()
    for index, visualMisId in ipairs(FlyingBladeVisualMisIds) do
        local visualMisUuid = self._flyingBladeVisualMisUuids[index]
        if index <= bladeStacks then
            if not visualMisUuid then
                local success, missileUUID = self._proxy:LaunchMissile(self._uuid, self._uuid,
                    FlyingBladeVisualMisLaunchId, visualMisId, 1)
                if success and missileUUID then
                    self._flyingBladeVisualMisUuids[index] = missileUUID
                end
            end
        elseif visualMisUuid then
            self._flyingBladeVisualMisUuids[index] = nil
            self._proxy:DestroyMissileByUUID(visualMisUuid)
        end
        self._proxy:SetBBInt(1, self._uuid, FlyingBladeVisualBBKeys[index],
            self._flyingBladeVisualMisUuids[index] or 0)
    end
end

-- 719移除时仅清掉自身创建的表现子弹，不影响同步飞刃资源Buff。
function XBuffScript106101719:ClearFlyingBladeVisuals()
    if not self._flyingBladeVisualMisUuids then
        return
    end

    for index = 1, MaxFlyingBladeStacks do
        local visualMisUuid = self._flyingBladeVisualMisUuids[index]
        self._flyingBladeVisualMisUuids[index] = nil
        self._proxy:SetBBInt(1, self._uuid, FlyingBladeVisualBBKeys[index], 0)
        if visualMisUuid then
            self._proxy:DestroyMissileByUUID(visualMisUuid)
        end
    end
end

return XBuffScript106101719
