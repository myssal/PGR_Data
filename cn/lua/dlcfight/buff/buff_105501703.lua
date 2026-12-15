local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501703 : XBuffBase
local XBuffScript105501703 = XDlcScriptManager.RegBuffScript(105501703, "XBuffScript105501703", Base)

local MaxTalentLevel = 5
local ChargeLevel2DamageMagics = {
    [105501014] = true,
    [105501036] = true,
}
local ChargeLevel2DamageEnhanceMagic = 105501803

function XBuffScript105501703:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- 105501703：仅在二级蓄力箭伤害结算时，以当前天赋等级施加803的伤害上下文修正。
function XBuffScript105501703:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    -- 镜像 Buff 不执行初始化，过滤伤害前先获取所属 NPC。
    self._uuid = self._proxy:GetSelfBuffNpcUUID()

    if not self:IsChargeLevel2Damage(eventArgs) then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ChargeLevel2DamageEnhanceMagic, talentLevel, eventArgs.ContextId, 1)
end

-- 703等级读取：803的伤害提升等级始终跟随当前天赋等级，限制为配置支持的1-5级。
function XBuffScript105501703:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

-- 二级蓄力箭过滤：只接受703持有者发起的105501014或105501036伤害。
function XBuffScript105501703:IsChargeLevel2Damage(eventArgs)
    return eventArgs
        and eventArgs.Launcher == self._uuid
        and ChargeLevel2DamageMagics[eventArgs.Id]
end

return XBuffScript105501703
