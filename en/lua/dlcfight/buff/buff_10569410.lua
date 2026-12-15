local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569410 : XBuffBase
local XBuffScript10569410 = XDlcScriptManager.RegBuffScript(10569410, "XBuffScript10569410", Base)

local CharacterId = 1056
local FullChainInHyperComputeState = 3
local ZhenleiLockedStackBlackboardKey = 10569410
local ZhenleiTalentBuff = 10569411
local FullChainEnergyMagic = 10569509
local FullChainRefreshSkill3CdMagic = 10569510
local ZhenleiEnhanceStackMagic = 10569511
local ZhenleiDamageMagicByTalentLevel = {
    [1] = 10569512,
    [2] = 10569513,
    [3] = 10569514,
    [4] = 10569515,
    [5] = 10569516,
}
local FullChainSkill3Actions = {
    [1051061] = true,
    [1051063] = true,
}
local JianqiDamageSourceMagics = {
    [10564101] = true,
    [10564601] = true,
}
local ZhenleiStartActionId = 1051063
local ZhenleiActionIds = {
    [1051063] = true,
    [1051064] = true,
    [1051065] = true,
    [1051066] = true,
    [1051067] = true,
    [1051068] = true,
}
local ZhenleiDamageSourceMagics = {
    [10566310] = true,
    [10566314] = true,
    [10566401] = true,
    [10566410] = true,
}

function XBuffScript10569410:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isFullChainHyperComputeActive = false
    self._zhenleiExitCheckSerial = 0

    -- 接管时恢复本次已消费的层数快照，不能用当前层数 Buff 重算。
    if isGainControl then
        local context = self._proxy:GetFullChainContext()
        self._isFullChainHyperComputeActive = context ~= nil
            and context.CurFullChainState:GetHashCode() == FullChainInHyperComputeState
        self._lockedZhenleiEnhanceStackCount = self:GetLockedZhenleiEnhanceStackCount()
        self._isZhenleiEnhanceActive = self._lockedZhenleiEnhanceStackCount > 0
        return
    end

    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, ZhenleiLockedStackBlackboardKey)
    self:SetLockedZhenleiEnhanceStackCount(0)
end

function XBuffScript10569410:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- Read raw hit events so every successful Jianqi target hit contributes one Zhenlei stack.
function XBuffScript10569410:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)

    if eventType ~= EWorldEvent.NpcDamage or not eventArgs then
        return
    end

    self:TryAddZhenleiEnhanceStack(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.MagicId)
end

-- FC entry grants the one-time skill-3 refresh and Jianqi refill; reconnect only restores the active window.
function XBuffScript10569410:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    if not self:IsCharacter1056() then
        return
    end

    self._isFullChainHyperComputeActive = true
    if isResume then
        return
    end

    self:ApplyCoreMagic(FullChainEnergyMagic)
    self:ApplyCoreMagic(FullChainRefreshSkill3CdMagic)
end

function XBuffScript10569410:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._isFullChainHyperComputeActive = false
end

-- FC skill-3 casts refill Jianqi every time after the action has started successfully.
function XBuffScript10569410:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1056() then
        return
    end

    if skillActionId == ZhenleiStartActionId then
        self:ConsumeZhenleiEnhanceStacks()
    end

    if self._isFullChainHyperComputeActive and FullChainSkill3Actions[skillActionId] then
        self:ApplyCoreMagic(FullChainEnergyMagic)
    end
end

-- Zhenlei's chained actions abort one another; only clear the locked stacks after leaving the whole action flow.
function XBuffScript10569410:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1056() or not self._isZhenleiEnhanceActive
        or not ZhenleiActionIds[skillActionId] then
        return
    end

    if skillActionId == 1051068 then
        self:ClearLockedZhenleiEnhanceState()
        return
    end

    self:ScheduleZhenleiExitCheck()
end

function XBuffScript10569410:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                              deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID == self._uuid then
        self._isFullChainHyperComputeActive = false
        self:ClearLockedZhenleiEnhanceState()
    end
end

-- Apply the locked stack count to only the four Zhenlei damage contexts.
function XBuffScript10569410:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not self:IsCharacter1056()
        or not ZhenleiDamageSourceMagics[eventArgs.Id] then
        return
    end

    local lockedStackCount = self:GetLockedZhenleiEnhanceStackCount()
    local damageMagic = ZhenleiDamageMagicByTalentLevel[self:GetTalentLevel(ZhenleiTalentBuff)]
    if not damageMagic or lockedStackCount <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, damageMagic, lockedStackCount,
        eventArgs.ContextId, 1)
end

function XBuffScript10569410:Terminate()
    self._isFullChainHyperComputeActive = false
    self:ClearLockedZhenleiEnhanceState()

    Base.Terminate(self)
end

-- FC branch: each eligible Jianqi hit on a valid target adds a stack, with the Buff configuration enforcing its cap.
function XBuffScript10569410:TryAddZhenleiEnhanceStack(launcherId, targetId, magicId)
    if launcherId ~= self._uuid or targetId == 0 or not self:IsCharacter1056()
        or not self._isFullChainHyperComputeActive or not JianqiDamageSourceMagics[magicId]
        or self:GetTalentLevel(ZhenleiTalentBuff) <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ZhenleiEnhanceStackMagic, 1)
end

-- Zhenlei startup snapshots and consumes all persistent FC stacks for this one action flow.
function XBuffScript10569410:ConsumeZhenleiEnhanceStacks()
    local stackCount = self:GetZhenleiEnhanceStackCount()
    if stackCount <= 0 or not ZhenleiDamageMagicByTalentLevel[self:GetTalentLevel(ZhenleiTalentBuff)] then
        return
    end

    self:SetLockedZhenleiEnhanceStackCount(stackCount)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ZhenleiEnhanceStackMagic, 0)
end

-- Verify an intermediate action exit did not leave the complete Zhenlei flow before clearing its one-time snapshot.
function XBuffScript10569410:ScheduleZhenleiExitCheck()
    self._zhenleiExitCheckSerial = self._zhenleiExitCheckSerial + 1
    local exitCheckSerial = self._zhenleiExitCheckSerial
    self._proxy:AddTimerTask(0, function()
        if exitCheckSerial ~= self._zhenleiExitCheckSerial or not self._isZhenleiEnhanceActive then
            return
        end

        for actionId in pairs(ZhenleiActionIds) do
            if self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
                return
            end
        end

        self:ClearLockedZhenleiEnhanceState()
    end)
end

-- 振雷起手与清理：以锁定层数同步本次窗口，0 表示关闭，正数表示本次已消费的强化层数。
function XBuffScript10569410:SetLockedZhenleiEnhanceStackCount(stackCount)
    self._lockedZhenleiEnhanceStackCount = stackCount
    self._isZhenleiEnhanceActive = stackCount > 0
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, ZhenleiLockedStackBlackboardKey, stackCount)
end

-- 振雷伤害与主控接管：每次读取同步快照，不依赖镜像缓存或已被消费的层数 Buff。
function XBuffScript10569410:GetLockedZhenleiEnhanceStackCount()
    local success, stackCount = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, ZhenleiLockedStackBlackboardKey)
    return success and stackCount or 0
end

-- Death, script teardown, and the completed/interrupted Zhenlei flow clear only its transient snapshot.
function XBuffScript10569410:ClearLockedZhenleiEnhanceState()
    self:SetLockedZhenleiEnhanceStackCount(0)
    self._zhenleiExitCheckSerial = self._zhenleiExitCheckSerial + 1
end

function XBuffScript10569410:GetZhenleiEnhanceStackCount()
    return math.min(self._proxy:GetBuffStacks(self._uuid, ZhenleiEnhanceStackMagic) or 0, 20)
end

-- Runtime FC effects always use the synchronized core talent level.
function XBuffScript10569410:ApplyCoreMagic(magicId)
    local coreLevel = self._proxy:GetBuffLevel() or 0
    if coreLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, coreLevel)
    end
end

-- Talent levels are read from synchronized talent Buffs; runtime enhancement stacks are never used as levels.
function XBuffScript10569410:GetTalentLevel(buffId)
    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10569410:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10569410
