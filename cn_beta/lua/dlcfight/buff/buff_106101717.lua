local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101717 : XBuffBase
local XBuffScript106101717 = XDlcScriptManager.RegBuffScript(106101717, "XBuffScript106101717", Base)

local FlowerHealMagic = 105501006
local FlowerHealChargeBuff = 106101819
local MaxTalentLevel = 5

-- 首次初始化和重获控制共用入口，恢复等级及事件回调依赖的状态。
function XBuffScript106101717:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local talentLevel = self._proxy:GetBuffLevel() or 0
    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

function XBuffScript106101717:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCure)
end

-- 1061花治疗：命中自己或存活队友时，给1061自身施加同等级的必杀充能Buff。
function XBuffScript106101717:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)

    if launcherId ~= self._uuid or magicId ~= FlowerHealMagic then
        return
    end

    if self._talentLevel <= 0 or not self:IsValidPlayerTarget(targetId) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FlowerHealChargeBuff, self._talentLevel)
end

-- 花治疗目标过滤：允许1061自己及存活队友，排除死亡、敌人和非玩家对象。
function XBuffScript106101717:IsValidPlayerTarget(targetUuid)
    if not targetUuid or targetUuid == 0 or not self._proxy:CheckNpc(targetUuid)
        or self._proxy:IsNpcDead(targetUuid) then
        return false
    end

    if targetUuid == self._uuid then
        return true
    end

    for _, playerUuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if playerUuid == targetUuid then
            return true
        end
    end

    return false
end

return XBuffScript106101717
