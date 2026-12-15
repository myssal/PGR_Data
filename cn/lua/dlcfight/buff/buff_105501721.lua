local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501721 : XBuffBase
local XBuffScript105501721 = XDlcScriptManager.RegBuffScript(105501721, "XBuffScript105501721", Base)

local MaxTalentLevel = 5
local ChargeLevel2ArrowActionId = 1055026
local ChargeLevel2HealTriggerMagic = 105501014
local ChargeLevel2TeamHealMagic = 105501820

function XBuffScript105501721:Init()
    Base.Init(self)

    self._isCurrentChargeLevel2Arrow = false
    self._hasTriggeredCurrentChargeLevel2 = false
end

function XBuffScript105501721:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

-- 二蓄动作开始：仅1055026开启本发箭的治疗窗口，其他1055动作会关闭遗留窗口。
function XBuffScript105501721:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    self._isCurrentChargeLevel2Arrow = skillActionId == ChargeLevel2ArrowActionId
    self._hasTriggeredCurrentChargeLevel2 = false
end

-- 二蓄首次命中：105501014只对应本段二蓄伤害，同一发箭无论命中多少目标只治疗队友一次。
function XBuffScript105501721:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    if launcherId ~= self._uuid or magicId ~= ChargeLevel2HealTriggerMagic
        or not self._isCurrentChargeLevel2Arrow or self._hasTriggeredCurrentChargeLevel2 then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._hasTriggeredCurrentChargeLevel2 = true
    self:ApplyTeamHeal(talentLevel)
end

-- 721等级动态读取：治疗Magic的等级始终跟随当前天赋等级，限制为配置支持的1-5级。
function XBuffScript105501721:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

-- 二蓄治疗：仅对其他有效存活玩家施加820，1055自身不作为“队友”治疗目标。
function XBuffScript105501721:ApplyTeamHeal(talentLevel)
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    local appliedUuids = {}
    for _, teammateUuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if teammateUuid and teammateUuid ~= 0 and teammateUuid ~= self._uuid
            and not appliedUuids[teammateUuid]
            and self._proxy:CheckNpc(teammateUuid) and not self._proxy:IsNpcDead(teammateUuid) then
            self._proxy:ApplyMagic(self._uuid, teammateUuid, ChargeLevel2TeamHealMagic, talentLevel)
            appliedUuids[teammateUuid] = true
        end
    end
end

return XBuffScript105501721
