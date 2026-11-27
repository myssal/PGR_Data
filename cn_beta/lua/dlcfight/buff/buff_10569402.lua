local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569402 : XBuffBase
local XBuffScript10569402 = XDlcScriptManager.RegBuffScript(10569402, "XBuffScript10569402", Base)

local CharacterId = 1056
local CoreTalentBuff = 10569401
local DodgeEnergyRecoveryTalentBuff = 10569402
local OdachiStateBuff = 10513101
local OdachiCountdownAttrib = 49

function XBuffScript10569402:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
end

function XBuffScript10569402:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcDodge, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

-- 大太刀期间的普通闪避不消耗属性49倒计时；普攻等其他动作仍然按配置推进倒计时。
function XBuffScript10569402:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1056() then
        return
    end

    if skillActionId == 1051060 or skillActionId == 1051061 then
        self._isDenglongPending = true
    end
end

-- 天赋1.1分支等级只作为10569503的发放等级；本脚本不额外发放或清理效果Buff。
function XBuffScript10569402:OnNpcDodge(SourceUUID, AttackerUUID, Type)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type)

    if SourceUUID ~= self._uuid or not self:IsCharacter1056() then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, OdachiStateBuff) then
        return
    end

    -- 大太刀期间发生闪避：把倒计时窗口内的一次闪避标记为已消费。
    self._hasDodgedInOdachi = true
end

function XBuffScript10569402:Terminate()
    self._hasDodgedInOdachi = false
    self._isDenglongPending = false

    Base.Terminate(self)
end

-- 天赋等级只从同步天赋Buff读取；本脚本自身等级即1.1分支等级。
function XBuffScript10569402:GetTalentLevel(buffId)
    if buffId == DodgeEnergyRecoveryTalentBuff then
        return self._proxy:GetBuffLevel() or 0
    end

    local success, level = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
    if not success then
        return 0
    end

    return level or 0
end

function XBuffScript10569402:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10569402
