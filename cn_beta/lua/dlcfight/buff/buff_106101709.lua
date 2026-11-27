local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101709 : XBuffBase
local XBuffScript106101709 = XDlcScriptManager.RegBuffScript(106101709, "XBuffScript106101709", Base)

local CircleEmpowerBuff = 105501101
local CritRateAttrib = ENpcAttrib.CritP
local DamageReductionMagicsByTalentLevel = {
    [1] = 106101807,
    [2] = 106101837,
    [3] = 106101838,
    [4] = 106101839,
    [5] = 106101840,
}
local MaxTalentLevel = 5
local MaxCritRatePermyriad = 10000

-- 首次初始化和重获控制时均恢复天赋等级，避免重连后治疗回调读取未初始化状态。
function XBuffScript106101709:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local talentLevel = self._proxy:GetBuffLevel() or 0
    self._talentLevel = math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

function XBuffScript106101709:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCure)
end

-- 1061圈内治疗：任意治疗按当前暴击率判定，并按天赋等级选择持续1-5秒的免伤效果。
function XBuffScript106101709:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)

    if launcherId ~= self._uuid then
        return
    end

    if self._talentLevel <= 0 or not self._proxy:CheckBuffByKind(self._uuid, CircleEmpowerBuff) then
        return
    end

    local critRatePermyriad = self._proxy:GetNpcAttribValue(self._uuid, CritRateAttrib) or 0
    critRatePermyriad = math.min(math.max(math.floor(critRatePermyriad), 0), MaxCritRatePermyriad)
    if critRatePermyriad <= 0 then
        return
    end

    if self._proxy:Random(1, MaxCritRatePermyriad) > critRatePermyriad then
        return
    end

    local damageReductionMagic = DamageReductionMagicsByTalentLevel[self._talentLevel]
    if not damageReductionMagic then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, damageReductionMagic, 1)
end

return XBuffScript106101709
