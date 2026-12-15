local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101703 : XBuffBase
local XBuffScript106101703 = XDlcScriptManager.RegBuffScript(106101703, "XBuffScript106101703", Base)

local FlowerHealMagic = 105501006
local ReceiveHealAmpMagic = 106101802
local MaxTalentLevel = 5

-- 首次初始化和重获控制共用入口，恢复等级及事件回调依赖的状态。
function XBuffScript106101703:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local talentLevel = self._proxy:GetBuffLevel() or 0
    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

function XBuffScript106101703:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCure)
end

-- 1061花治疗：由天赋Buff持有者触发时，给治疗目标施加同等级的受疗提升Buff。
function XBuffScript106101703:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)

    if launcherId ~= self._uuid then
        return
    end

    if magicId ~= FlowerHealMagic then
        return
    end

    if self._talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, targetId, ReceiveHealAmpMagic, self._talentLevel)
end

return XBuffScript106101703
