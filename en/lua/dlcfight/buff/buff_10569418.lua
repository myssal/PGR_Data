local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10569418 : XBuffBase
local XBuffScript10569418 = XDlcScriptManager.RegBuffScript(10569418, "XBuffScript10569418", Base)

local CharacterId = 1056
local IaidoStartActionId = 1051071
local IaidoReleaseActionId = 1051075
local IaidoPreciseReleaseActionId = 1051076
local IaidoConsumeMagic = 10569524
local IaidoJianqiMagic = 10569525
local IaidoPreciseReleaseJianqiMagic = 10569526
local SwordScarDamageEnhanceMagic = 10569527
local IaidoCostReductionTalentBuff = 10569419
local IaidoPreciseReleaseTalentBuff = 10569420
local SwordScarDamageTalentBuff = 10569421
local SwordScarDamageMagics = {
    [1056021] = true,
    [1056037] = true,
}
local BaseIaidoConsumeMagicLevel = 1

function XBuffScript10569418:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- 大居合核心：起手成功后固定消耗800点闪避能量，避免条件通过但动作失败时错误扣除。
function XBuffScript10569418:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not self:IsCharacter1056() then
        return
    end

    if skillActionId == IaidoStartActionId then
        self._proxy:ApplyMagic(self._uuid, self._uuid, IaidoConsumeMagic, self:GetIaidoConsumeMagicLevel())
        return
    end

    -- 大居合释放：无论1051075从长按链的哪条既有路径进入，都只在成功起手时回60点剑气。
    if skillActionId == IaidoReleaseActionId then
        self._proxy:ApplyMagic(self._uuid, self._uuid, IaidoJianqiMagic, 1)
        return
    end

    -- 9420: precise release and the successful parry branch both enter 1051076.
    if skillActionId == IaidoPreciseReleaseActionId then
        local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, IaidoPreciseReleaseTalentBuff)
        if success and talentLevel and talentLevel > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, IaidoPreciseReleaseJianqiMagic, talentLevel)
        end
    end
end

-- 9421：周期、额外剑损及登龙引爆均按本次伤害发起者的天赋等级提高伤害。
function XBuffScript10569418:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，伤害修正前直接读取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not SwordScarDamageMagics[eventArgs.Id]
        or not self:IsCharacter1056() then
        return
    end

    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, SwordScarDamageTalentBuff)
    if success and talentLevel and talentLevel > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, SwordScarDamageEnhanceMagic, talentLevel,
            eventArgs.ContextId, 1)
    end
end

-- 居合消耗档位：未点9419使用10569524的Lv1，9419每级顺延一个Magic等级。
function XBuffScript10569418:GetIaidoConsumeMagicLevel()
    local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, IaidoCostReductionTalentBuff)
    if not success then
        return BaseIaidoConsumeMagicLevel
    end

    return BaseIaidoConsumeMagicLevel + math.max(talentLevel or 0, 0)
end

function XBuffScript10569418:IsCharacter1056()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template and template.Id == CharacterId
end

return XBuffScript10569418
