--v3
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501702 : XBuffBase
---@field _lastHealDodgeActionId number|nil 上次触发治疗的闪避动作 ID
---@field _lastHealDodgeCastId number|nil 上次触发治疗时该动作的释放计数
local XBuffScript105501702 = XDlcScriptManager.RegBuffScript(105501702, "XBuffScript105501702", Base)

local PerfectDodgeType = 1
local FrontDodgeActionId = 1055011
local BackDodgeActionId = 1055012
local MaxTalentLevel = 5
local HealMagicId = 105501801
local HealEffectMagicId = 105501802

function XBuffScript105501702:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)
end

-- 105501702：完美闪避后，按天赋等级直接治疗每名其他存活队友一次，并播放治疗特效。
function XBuffScript105501702:OnNpcDodge(sourceUuid, attackerUuid, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUuid, attackerUuid, dodgeType, missileTemplateId)

    if sourceUuid ~= self._uuid or dodgeType ~= PerfectDodgeType then
        return
    end

    local active, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not active or (actionId ~= FrontDodgeActionId and actionId ~= BackDodgeActionId) then
        return
    end
    if self._lastHealDodgeActionId == actionId and self._lastHealDodgeCastId == castId then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    -- 一次闪避可能躲过多枚子弹；发放治疗前先标记本次动作，避免重复触发。
    self._lastHealDodgeActionId = actionId
    self._lastHealDodgeCastId = castId

    for _, teammateUuid in ipairs(self:GetLiveTeammateUuids()) do
        self._proxy:ApplyMagic(self._uuid, teammateUuid, HealMagicId, talentLevel)
        self._proxy:ApplyMagic(self._uuid, teammateUuid, HealEffectMagicId, 1)
    end
end

-- 702等级动态读取：等级变化后立即用于下一次治疗等级，限制为配置支持的1-5级。
function XBuffScript105501702:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

-- 完美闪避治疗仅面向其他有效存活玩家；没有队友时不产生治疗。
function XBuffScript105501702:GetLiveTeammateUuids()
    local teammateUuids = {}
    for _, teammateUuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if teammateUuid and teammateUuid ~= 0 and teammateUuid ~= self._uuid
            and self._proxy:CheckNpc(teammateUuid) and not self._proxy:IsNpcDead(teammateUuid) then
            table.insert(teammateUuids, teammateUuid)
        end
    end
    return teammateUuids
end

return XBuffScript105501702
