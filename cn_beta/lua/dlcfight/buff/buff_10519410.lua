local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10519410 : XBuffBase
local XBuffScript10519410 = XDlcScriptManager.RegBuffScript(10519410, "XBuffScript10519410", Base)

local CharacterId = 1051
local CoreTalentBuff = 10519410
local ZhenleiActiveBlackboardKey = 10519410
local FullChainSkill3EnergyGrantedBlackboardKey = 105194100
local FullChainInHyperComputeState = 3
local ZhenleiTalentBuff = 10519411
local OdachiStateBuff = 10513101
local FullChainEnergyMagic = 10519509
local DenglongSkill3RefreshMagic = 10519510
local ZhenleiEnhanceStackMagic = 10519511
local ZhenleiOneStackDamageMagic = 10519512
local ZhenleiTwoStackDamageMagic = 10519513
local SmallSwordSkill3ActionId = 1051031
local ZhenleiStartActionId = 1051063
local DenglongStartActionIds = {
    [1051060] = true,
    [1051061] = true,
}
local ZhenleiActionIds = {
    [1051063] = true,
    [1051064] = true,
    [1051065] = true,
    [1051066] = true,
    [1051067] = true,
    [1051068] = true,
}
local ZhenleiDamageSourceMagics = {
    [10516310] = true,
    [10516314] = true,
    [10516401] = true,
    [10516410] = true,
}

function XBuffScript10519410:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isFullChainHyperComputeActive = false
    self._hasGrantedCurrentFullChainSkill3Energy = false
    self._zhenleiExitCheckSerial = 0

    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, ZhenleiActiveBlackboardKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, FullChainSkill3EnergyGrantedBlackboardKey)
    self._shouldRecoverFullChain = isGainControl == true

    -- 接管保留同步振雷窗口和本轮补能记录，不重放进入FC的一次性效果。
    if isGainControl then
        self._isZhenleiActive = self:IsZhenleiActive()
        self:RecoverFullChainState()
        return
    end

    self:SetZhenleiActive(false)
    self:SetFullChainSkill3EnergyGranted(false)
end

function XBuffScript10519410:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

function XBuffScript10519410:Update(dt)
    Base.Update(self, dt)

    if self._shouldRecoverFullChain then
        self._shouldRecoverFullChain = false
        self:RecoverFullChainState()
    end
end

-- FC开始：正常进入补登龙能量；重连恢复只还原窗口状态，避免重复补能。
function XBuffScript10519410:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    if not self:IsCharacter1051() then
        return
    end

    self._isFullChainHyperComputeActive = true
    if isResume then
        self:RestoreFullChainSkill3EnergyGranted()
    else
        self:SetFullChainSkill3EnergyGranted(false)
        self:ApplyCoreMagic(FullChainEnergyMagic)
    end
end

-- FC结束：关闭本轮FC资格，但保留尚未消费的振雷强化层数。
function XBuffScript10519410:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._isFullChainHyperComputeActive = false
    self:SetFullChainSkill3EnergyGranted(false)
end

-- 动作开始：FC内每次登龙累加振雷强化。
function XBuffScript10519410:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1051() then
        return
    end

    if self._shouldRecoverFullChain then
        self:RecoverFullChainState()
    end

    if self._isZhenleiActive and not ZhenleiActionIds[skillActionId] then
        self:ClearZhenleiEnhanceStacks()
    end

    if DenglongStartActionIds[skillActionId] and self._isFullChainHyperComputeActive then
        self:TryAddZhenleiEnhanceStack()
        return
    end

    if skillActionId == ZhenleiStartActionId then
        self:SetZhenleiActive(self:GetZhenleiEnhanceStackCount() > 0)
    end
end

-- 动作成功开始：小太刀登龙立即刷新技能三；本轮FC首次技能三补一次登龙能量。
function XBuffScript10519410:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1051() then
        return
    end

    if self._shouldRecoverFullChain then
        self:RecoverFullChainState()
    end
    if not self._isFullChainHyperComputeActive then
        return
    end

    if DenglongStartActionIds[skillActionId] and not self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff) then
        self:ApplyCoreMagic(DenglongSkill3RefreshMagic)
    elseif (skillActionId == SmallSwordSkill3ActionId or skillActionId == ZhenleiStartActionId)
        and not self._hasGrantedCurrentFullChainSkill3Energy then
        self:SetFullChainSkill3EnergyGranted(true)
        self:ApplyCoreMagic(FullChainEnergyMagic)
    end
end

-- 振雷流程结束或确认中断时消耗全部强化层数。
function XBuffScript10519410:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1051() then
        return
    end

    if not self._isZhenleiActive or not ZhenleiActionIds[skillActionId] then
        return
    end

    if skillActionId == 1051068 then
        self:ClearZhenleiEnhanceStacks()
        return
    end

    self:ScheduleZhenleiExitCheck()
end

function XBuffScript10519410:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID ~= self._uuid or not self:IsCharacter1051() then
        return
    end

    self._isFullChainHyperComputeActive = false
    self:ClearZhenleiEnhanceStacks()
end

-- 振雷伤害：仅四个指定伤害Magic在1051063起手后的流程内按当前层数获得对应增伤。
function XBuffScript10519410:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not self:IsCharacter1051()
        or not ZhenleiDamageSourceMagics[eventArgs.Id] or not self:IsZhenleiActive() then
        return
    end

    local talentLevel = self:GetTalentLevel(ZhenleiTalentBuff)
    if talentLevel <= 0 then
        return
    end

    local stackCount = self:GetZhenleiEnhanceStackCount()
    if stackCount >= 2 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, ZhenleiTwoStackDamageMagic, talentLevel, eventArgs.ContextId,
            1)
    elseif stackCount == 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, ZhenleiOneStackDamageMagic, talentLevel, eventArgs.ContextId,
            1)
    end
end

function XBuffScript10519410:Terminate()
    self._isFullChainHyperComputeActive = false
    if self:IsCharacter1051() then
        self:ClearZhenleiEnhanceStacks()
    end

    Base.Terminate(self)
end

-- 对应断线重连：直接读取玩法快照，避免FC恢复事件早于Buff初始化而丢失资格。
function XBuffScript10519410:RecoverFullChainState()
    local context = self._proxy:GetFullChainContext()
    self._isFullChainHyperComputeActive = context ~= nil
        and context.CurFullChainState:GetHashCode() == FullChainInHyperComputeState
    self:RestoreFullChainSkill3EnergyGranted()
end

-- 对应FC恢复：只读取本轮技能三补能记录，重连本身不消费首次释放资格。
function XBuffScript10519410:RestoreFullChainSkill3EnergyGranted()
    local success, granted = self._proxy:TryGetBBBoolean(
        XVarDomain.Npc, self._uuid, FullChainSkill3EnergyGrantedBlackboardKey)
    self._hasGrantedCurrentFullChainSkill3Energy = success and granted or false
end

-- 对应新一轮FC和首次技能三：同步补能资格，防止重连后重复领取。
function XBuffScript10519410:SetFullChainSkill3EnergyGranted(granted)
    self._hasGrantedCurrentFullChainSkill3Energy = granted
    self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, FullChainSkill3EnergyGrantedBlackboardKey, granted)
end

-- FC登龙分支：分支已点亮时通过10519511叠加最多两层的振雷强化标记。
function XBuffScript10519410:TryAddZhenleiEnhanceStack()
    if self:GetTalentLevel(ZhenleiTalentBuff) <= 0 or self:GetZhenleiEnhanceStackCount() >= 2 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ZhenleiEnhanceStackMagic, 1)
end

-- 振雷中间动作会主动Abort切到下一段；延后一帧仅确认是否已离开完整流程，避免误清层数。
function XBuffScript10519410:ScheduleZhenleiExitCheck()
    self._zhenleiExitCheckSerial = self._zhenleiExitCheckSerial + 1
    local exitCheckSerial = self._zhenleiExitCheckSerial
    self._proxy:AddTimerTask(0, function()
        if exitCheckSerial ~= self._zhenleiExitCheckSerial or not self._isZhenleiActive then
            return
        end

        for actionId in pairs(ZhenleiActionIds) do
            if self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
                return
            end
        end

        self:ClearZhenleiEnhanceStacks()
    end)
end

-- 振雷窗口：所属控制端维护本地动作状态，并同步给参与伤害结算的镜像端。
function XBuffScript10519410:SetZhenleiActive(active)
    self._isZhenleiActive = active
    self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, ZhenleiActiveBlackboardKey, active)
end

-- 振雷伤害与主控接管：每次读取同步窗口，避免镜像缓存旧值后漏掉后续开启或关闭。
function XBuffScript10519410:IsZhenleiActive()
    local success, active = self._proxy:TryGetBBBoolean(XVarDomain.Npc, self._uuid, ZhenleiActiveBlackboardKey)
    return success and active or false
end

-- 振雷流程结束、死亡或核心移除时统一移除全部强化标记。
function XBuffScript10519410:ClearZhenleiEnhanceStacks()
    self:SetZhenleiActive(false)
    self._zhenleiExitCheckSerial = self._zhenleiExitCheckSerial + 1
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ZhenleiEnhanceStackMagic, 0)
end

function XBuffScript10519410:GetZhenleiEnhanceStackCount()
    return math.min(self._proxy:GetBuffStacks(self._uuid, ZhenleiEnhanceStackMagic) or 0, 2)
end

function XBuffScript10519410:ApplyCoreMagic(magicId)
    local coreLevel = self:GetTalentLevel(CoreTalentBuff)
    if coreLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, coreLevel)
    end
end

-- 天赋等级只读取同步天赋Buff，运行时层数Buff不参与等级结算。
function XBuffScript10519410:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10519410:IsCharacter1051()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10519410
