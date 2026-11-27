--v1
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501714 : XBuffBase
local XBuffScript105501714 = XDlcScriptManager.RegBuffScript(105501714, "XBuffScript105501714", Base)

local MaxTalentLevel = 5
local Core2DamageMagic = 105501026
local ChargeArrowDamageMagics = {
    [105501014] = true,
    [105501036] = true,
}
local ChargeArrowDamageEnhanceMagic = 105501813
local ChargeArrowDamageEnhanceMarkerBuff = 105501814

function XBuffScript105501714:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

function XBuffScript105501714:Terminate()
    Base.Terminate(self)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    -- 天赋移除时清理其派生标记；正常到期和重复触发刷新交给Buff配置。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, ChargeArrowDamageEnhanceMarkerBuff, 0)
end

-- 二阶段Core2造成伤害后刷新814；不再记录或消费三次二蓄强化机会。
function XBuffScript105501714:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    if launcherId ~= self._uuid or magicId ~= Core2DamageMagic or self:GetCurrentTalentLevel() <= 0 then
        return
    end

    self._proxy:AddBuff(self._uuid, ChargeArrowDamageEnhanceMarkerBuff)
end

-- 每段二蓄伤害按结算时的814标记判断增伤，不在发射时锁定，也不因后续动作清除。
function XBuffScript105501714:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像Buff不执行Init，结算时重新取得所属NPC并读取同步标记。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    -- 镜像端在自身二阶段Core2结算前补注册伤害事件，仍在伤害发生后刷新增伤标记。
    if eventArgs and eventArgs.Launcher == self._uuid and eventArgs.Id == Core2DamageMagic then
        self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    end

    if not eventArgs or eventArgs.Launcher ~= self._uuid or not ChargeArrowDamageMagics[eventArgs.Id] then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 or not self._proxy:CheckBuffByKind(self._uuid, ChargeArrowDamageEnhanceMarkerBuff) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ChargeArrowDamageEnhanceMagic, talentLevel, eventArgs.ContextId, 1)
end

-- 714等级动态读取：813的伤害提升等级始终跟随当前天赋等级，限制为配置支持的1-5级。
function XBuffScript105501714:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

return XBuffScript105501714
