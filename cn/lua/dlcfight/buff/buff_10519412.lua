local Base = require("Buff/BuffBase/XBuffBase")
local EGameplayTag = require("Enum/XGameplayTag")

---@class XBuffScript10519412 : XBuffBase
local XBuffScript10519412 = XDlcScriptManager.RegBuffScript(10519412, "XBuffScript10519412", Base)

local CharacterId = 1051
local CoreTalentBuff = 10519412
local ZhenleiPendingBlackboardKey = 1051941201
local ZhenleiActiveBlackboardKey = 1051941202
local ZhenleiDamageTalentBuff = 10519413
local CounterEnergyTalentBuff = 10519414
local IaidoStartActionId = 1051071
local IaidoActionIds = {
    [1051071] = true,
    [1051072] = true,
    [1051073] = true,
    [1051074] = true,
    [1051075] = true,
    [1051076] = true,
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
    [10516310] = true,
    [10516314] = true,
    [10516401] = true,
    [10516410] = true,
}
local IaidoConsumeMagic = 10519514
local IaidoHeavyCounterEnergyMagic = 10519515
local ZhenleiDamageEnhanceMagic = 10519516
local CounterEnergyMagic = 10519517

function XBuffScript10519412:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isIaidoWindowActive = false
    self._hasGrantedIaidoHeavyCounterEnergy = false
    self._iaidoExitCheckSerial = 0
    self._zhenleiDamageEnhanceExitCheckSerial = 0

    -- 接管时分别恢复待使用资格和本次窗口，避免丢失弹刀资格或中断进行中的增伤。
    if isGainControl then
        self._hasPendingZhenleiDamageEnhance = self:HasPendingZhenleiDamageEnhance()
        self._isZhenleiDamageEnhanceActive = self:IsZhenleiDamageEnhanceActive()
        return
    end

    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, ZhenleiPendingBlackboardKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, ZhenleiActiveBlackboardKey)
    self:SetZhenleiDamageEnhanceState(false, false)
end

function XBuffScript10519412:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCounterSuccess, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcCounterSuccessBroadcast)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- 振雷起手：将任意队员弹刀留下的一次增伤资格绑定到本次完整振雷流程。
function XBuffScript10519412:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillActionId ~= ZhenleiStartActionId or not self:IsCharacter1051() then
        return
    end

    self:SetZhenleiDamageEnhanceState(false, self._hasPendingZhenleiDamageEnhance)
    self._zhenleiDamageEnhanceExitCheckSerial = self._zhenleiDamageEnhanceExitCheckSerial + 1
end

-- 大居合成功启动后才扣除属性44，并为本次动作重置强弹反回能资格。
function XBuffScript10519412:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillActionId ~= IaidoStartActionId or not self:IsCharacter1051() then
        return
    end

    self._isIaidoWindowActive = true
    self._hasGrantedIaidoHeavyCounterEnergy = false
    self._iaidoExitCheckSerial = self._iaidoExitCheckSerial + 1
    self:ApplyCoreMagic(IaidoConsumeMagic)
end

-- 大居合的各段会互相打断；延后一帧确认已离开完整动作链后再关闭窗口。
function XBuffScript10519412:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1051() then
        return
    end

    if IaidoActionIds[skillActionId] then
        self:ScheduleIaidoExitCheck()
    end

    if ZhenleiActionIds[skillActionId] and self._isZhenleiDamageEnhanceActive then
        self:ScheduleZhenleiDamageEnhanceExitCheck()
    end
end

function XBuffScript10519412:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType,
                                             deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId,
        rebootType, rebootId)

    if npcUUID == self._uuid then
        self:ClearIaidoWindow()
        self:ClearZhenleiDamageEnhance()
    end
end

-- 自身弹刀分支：仅处理10519412大居合窗口内的强弹反回能。
function XBuffScript10519412:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)

    if not self:IsCharacter1051() or counterNpcUUID ~= self._uuid or not self._isIaidoWindowActive
        or self._hasGrantedIaidoHeavyCounterEnergy or not self:IsCurrentIaidoAction()
        or not self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy) then
        return
    end

    self._hasGrantedIaidoHeavyCounterEnergy = true
    self:ApplyCoreMagic(IaidoHeavyCounterEnergyMagic)
end

-- 全端弹刀广播：任意队员成功弹刀，为持有者提供下一次振雷增伤资格及10519414回能。
function XBuffScript10519412:OnNpcCounterSuccessBroadcast(triggerNpcUUID, counterNpcUUID,
    triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId,
    triggerTag, counterTag)
    Base.OnNpcCounterSuccessBroadcast(self, triggerNpcUUID, counterNpcUUID,
        triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId,
        triggerTag, counterTag)

    if not self:IsCharacter1051() or not self:IsPlayerTeammate(counterNpcUUID) then
        return
    end

    if self:GetTalentLevel(ZhenleiDamageTalentBuff) > 0 then
        self:SetZhenleiDamageEnhanceState(true, self._isZhenleiDamageEnhanceActive)
    end

    local counterEnergyLevel = self:GetTalentLevel(CounterEnergyTalentBuff)
    if counterEnergyLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, CounterEnergyMagic, counterEnergyLevel)
    end
end

-- 振雷伤害分支：仅在本次带资格的振雷流程中，为四个确认的伤害Magic上下文附加10519516。
function XBuffScript10519412:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not self:IsCharacter1051()
        or not ZhenleiDamageSourceMagics[eventArgs.Id] or not self:IsZhenleiDamageEnhanceActive() then
        return
    end

    local talentLevel = self:GetTalentLevel(ZhenleiDamageTalentBuff)
    if talentLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, ZhenleiDamageEnhanceMagic, talentLevel, eventArgs.ContextId,
            1)
    end
end

function XBuffScript10519412:Terminate()
    self:ClearIaidoWindow()
    self:ClearZhenleiDamageEnhance()

    Base.Terminate(self)
end

-- 振雷中间段会主动切到下一段；延后一帧确认已离开完整流程后关闭本次增伤窗口。
function XBuffScript10519412:ScheduleZhenleiDamageEnhanceExitCheck()
    self._zhenleiDamageEnhanceExitCheckSerial = self._zhenleiDamageEnhanceExitCheckSerial + 1
    local exitCheckSerial = self._zhenleiDamageEnhanceExitCheckSerial
    self._proxy:AddTimerTask(0, function()
        if exitCheckSerial ~= self._zhenleiDamageEnhanceExitCheckSerial or self:IsCurrentZhenleiAction() then
            return
        end

        self:ClearZhenleiDamageEnhance()
    end)
end

-- 大居合退出确认：只有当前动作不再属于1051071-1051076时，才视为正常结束或被中断。
function XBuffScript10519412:ScheduleIaidoExitCheck()
    self._iaidoExitCheckSerial = self._iaidoExitCheckSerial + 1
    local exitCheckSerial = self._iaidoExitCheckSerial
    self._proxy:AddTimerTask(0, function()
        if exitCheckSerial ~= self._iaidoExitCheckSerial or self:IsCurrentIaidoAction() then
            return
        end

        self:ClearIaidoWindow()
    end)
end

function XBuffScript10519412:ClearIaidoWindow()
    self._isIaidoWindowActive = false
    self._hasGrantedIaidoHeavyCounterEnergy = false
    self._iaidoExitCheckSerial = self._iaidoExitCheckSerial + 1
end

-- 弹刀与振雷起手：分别同步待使用资格和本次窗口，允许振雷中再次弹刀时两者同时成立。
function XBuffScript10519412:SetZhenleiDamageEnhanceState(pending, active)
    self._hasPendingZhenleiDamageEnhance = pending
    self._isZhenleiDamageEnhanceActive = active
    self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, ZhenleiPendingBlackboardKey, pending)
    self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, ZhenleiActiveBlackboardKey, active)
end

-- 主控接管：恢复尚未在振雷起手时消费的弹刀增伤资格。
function XBuffScript10519412:HasPendingZhenleiDamageEnhance()
    local success, pending = self._proxy:TryGetBBBoolean(XVarDomain.Npc, self._uuid, ZhenleiPendingBlackboardKey)
    return success and pending or false
end

-- 振雷伤害与主控接管：每次读取同步窗口，镜像端不缓存本次增伤资格。
function XBuffScript10519412:IsZhenleiDamageEnhanceActive()
    local success, active = self._proxy:TryGetBBBoolean(XVarDomain.Npc, self._uuid, ZhenleiActiveBlackboardKey)
    return success and active or false
end

-- 振雷流程退出、死亡或核心移除：沿用原规则，同时清除待使用资格和本次窗口。
function XBuffScript10519412:ClearZhenleiDamageEnhance()
    self:SetZhenleiDamageEnhanceState(false, false)
    self._zhenleiDamageEnhanceExitCheckSerial = self._zhenleiDamageEnhanceExitCheckSerial + 1
end

function XBuffScript10519412:IsCurrentIaidoAction()
    for actionId in pairs(IaidoActionIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
            return true
        end
    end

    return false
end

function XBuffScript10519412:IsCurrentZhenleiAction()
    for actionId in pairs(ZhenleiActionIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
            return true
        end
    end

    return false
end

function XBuffScript10519412:IsPlayerTeammate(npcUuid)
    if not npcUuid or npcUuid == 0 then
        return false
    end

    if npcUuid == self._uuid then
        return true
    end

    for _, playerUuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if playerUuid == npcUuid then
            return true
        end
    end

    return false
end

function XBuffScript10519412:ApplyCoreMagic(magicId)
    local coreLevel = self:GetTalentLevel(CoreTalentBuff)
    if coreLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, coreLevel)
    end
end

function XBuffScript10519412:GetTalentLevel(buffId)
    if buffId == CoreTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10519412:IsCharacter1051()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10519412
