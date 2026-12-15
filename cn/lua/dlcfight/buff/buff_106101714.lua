local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101714 : XBuffBase
local XBuffScript106101714 = XDlcScriptManager.RegBuffScript(106101714, "XBuffScript106101714", Base)

local Core2DamageMagic = 106101026
local Skill4ExDamageMagics = {
    [106101038] = true,
    [106101039] = true,
}
local Skill4ExCureMagic = 106101042
local Core2EnhanceSkill4MarkerBuff = 106101817
local Core2EnhanceSkill4DamageMagic = 106101815
local Core2EnhanceSkill4CureMagic = 106101816
local MaxTalentLevel = 5

function XBuffScript106101714:Ctor()
    -- XClass已先执行Base构造；镜像不执行Init，治疗回调在构造阶段注册。
    self._proxy:RegisterEvent(EWorldEvent.NpcCalcCureBefore)
end

function XBuffScript106101714:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
    self._proxy:RegisterEvent(EWorldEvent.NpcCalcCureBefore)
end

-- 觅光时造成伤害后刷新20秒标记，时长与重复触发刷新交给817配置。
function XBuffScript106101714:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    if launcherId ~= self._uuid or magicId ~= Core2DamageMagic then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, Core2EnhanceSkill4MarkerBuff, talentLevel)
end

-- 强化4伤害修正：只让106101038/106101039使用同等级815修改自己的伤害上下文。
function XBuffScript106101714:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像Buff不执行初始化，结算时重新取得所属NPC并读取同步标记。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not self:IsValidEnhancedSkill4Damage(eventArgs) then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, Core2EnhanceSkill4DamageMagic, talentLevel, eventArgs.ContextId, 1)
end

-- 强化4治疗修正：只让106101042使用同等级816修改自己的治疗上下文。
function XBuffScript106101714:BeforeCureCalc(eventArgs)
    Base.BeforeCureCalc(self, eventArgs)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not self:IsValidEnhancedSkill4Cure(eventArgs) then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, Core2EnhanceSkill4CureMagic, talentLevel, eventArgs.ContextId, 1)
end

function XBuffScript106101714:Terminate()
    Base.Terminate(self)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    -- 仅在天赋移除时清理派生标记；叠光释放、结束和打断不消费817。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, Core2EnhanceSkill4MarkerBuff, 0)
end

-- 714等级读取：强化标记、815和816均使用当前714等级，而非Buff层数。
function XBuffScript106101714:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

-- 叠光每段伤害和治疗只按结算时的817判定增益，不依赖本地动作窗口。
function XBuffScript106101714:HasEnhancedSkill4Marker()
    return self._proxy:CheckBuffByKind(self._uuid, Core2EnhanceSkill4MarkerBuff)
end

function XBuffScript106101714:IsValidEnhancedSkill4Damage(eventArgs)
    return eventArgs
        and eventArgs.Launcher == self._uuid
        and Skill4ExDamageMagics[eventArgs.Id]
        and self:HasEnhancedSkill4Marker()
end

function XBuffScript106101714:IsValidEnhancedSkill4Cure(eventArgs)
    return eventArgs
        and eventArgs.Launcher == self._uuid
        and eventArgs.Id == Skill4ExCureMagic
        and self:HasEnhancedSkill4Marker()
end

return XBuffScript106101714
