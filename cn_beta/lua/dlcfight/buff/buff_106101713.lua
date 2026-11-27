local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101713 : XBuffBase
local XBuffScript106101713 = XDlcScriptManager.RegBuffScript(106101713, "XBuffScript106101713", Base)

local Core2ActionId = 1055021
local Core2DamageMagic = 106101026
local WeakSuperArmorBuff = 106101814

function XBuffScript106101713:Init()
    Base.Init(self)

    self._hasTriggeredCurrentCore2 = false
end

function XBuffScript106101713:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

-- 1061二阶核心2开始：重置本次核心2的全队弱霸体触发标记。
function XBuffScript106101713:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid and skillActionId == Core2ActionId then
        self._hasTriggeredCurrentCore2 = false
    end
end

-- 敌方命中弱霸体持有者后，由本天赋脚本消费目标Buff，避免Buff在自身事件回调中销毁代理。
function XBuffScript106101713:TryConsumeWeakSuperArmorOnEnemyDamage(launcherId, targetId)
    if not launcherId or launcherId == 0 or not targetId or targetId == 0 then
        return
    end

    if not self._proxy:CheckNpc(launcherId) or not self._proxy:CheckNpc(targetId) then
        return
    end

    if self._proxy:CompareNpcCamp(launcherId, targetId) then
        return
    end

    if self._proxy:CheckBuffByKind(targetId, WeakSuperArmorBuff) then
        self._proxy:RemoveBuff(targetId, WeakSuperArmorBuff)
    end
end

-- 1061二阶核心2命中：首次最终伤害成功后，为所有存活队友附加无限时长的弱霸体。
function XBuffScript106101713:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    self:TryConsumeWeakSuperArmorOnEnemyDamage(launcherId, targetId)

    if launcherId ~= self._uuid or magicId ~= Core2DamageMagic or self._hasTriggeredCurrentCore2 then
        return
    end

    self._hasTriggeredCurrentCore2 = true
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid ~= 0 and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            self._proxy:AddBuff(uuid, WeakSuperArmorBuff)
        end
    end
end

return XBuffScript106101713
