local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501716 : XBuffBase
local XBuffScript105501716 = XDlcScriptManager.RegBuffScript(105501716, "XBuffScript105501716", Base)

local ChargeLevel2ActionIds = {
    [1055006] = true,
    [1055026] = true,
}
local ChargeLevel2DamageMagic = 105501036
local Core2ActionId = 1055021
local Core2DamageMagic = 105501026
local ExtendFullChainMagic = 105501817
local FullChainHyperComputeState = 3 -- EFullChainState.InHyperCompute

-- 首次初始化和重获控制共用入口；重连接管时从同步状态补回FC窗口。
function XBuffScript105501716:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isFullChainHyperComputeActive = false
    -- 同一脚本重获控制保留本次动作的延时记录，新建的重连脚本初始化为未触发。
    self._hasTriggeredCurrentChargeLevel2 = self._hasTriggeredCurrentChargeLevel2 or false
    self._hasTriggeredCurrentCore2 = self._hasTriggeredCurrentCore2 or false

    if isGainControl then
        local context = self._proxy:GetFullChainContext()
        self._isFullChainHyperComputeActive = context ~= nil and context.CurFullChainState ~= nil
            and context.CurFullChainState:GetHashCode() == FullChainHyperComputeState
    end
end

function XBuffScript105501716:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

-- FC开始：开启716延时判定，并清理上轮领域遗留的动作命中记录。
function XBuffScript105501716:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._isFullChainHyperComputeActive = true
    self._hasTriggeredCurrentChargeLevel2 = false
    self._hasTriggeredCurrentCore2 = false
end

-- FC结束：后续二蓄或Core2伤害不再延长超算空间。
function XBuffScript105501716:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._isFullChainHyperComputeActive = false
    self._hasTriggeredCurrentChargeLevel2 = false
    self._hasTriggeredCurrentCore2 = false
end

-- 二蓄发射与二阶段Core2开始：分别重置本次动作的一次性延时触发标记。
function XBuffScript105501716:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if ChargeLevel2ActionIds[skillActionId] then
        self._hasTriggeredCurrentChargeLevel2 = false
        return
    end

    if skillActionId == Core2ActionId then
        self._hasTriggeredCurrentCore2 = false
    end
end

-- FC中的二蓄或二阶段Core2首次命中：各自延长一次超算空间时间。
function XBuffScript105501716:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                elementType, realDamage, isCritical, skillActionId, magicTags)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType,
        realDamage, isCritical, skillActionId, magicTags)

    if not self._isFullChainHyperComputeActive or launcherId ~= self._uuid then
        return
    end

    if magicId == ChargeLevel2DamageMagic then
        self:TryExtendFullChainFromChargeLevel2()
        return
    end

    if magicId == Core2DamageMagic then
        self:TryExtendFullChainFromCore2()
    end
end

-- 二蓄首次命中：同一发二蓄无论命中多少目标，只延长一次FC时间。
function XBuffScript105501716:TryExtendFullChainFromChargeLevel2()
    if self._hasTriggeredCurrentChargeLevel2 then
        return
    end

    self._hasTriggeredCurrentChargeLevel2 = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, ExtendFullChainMagic)
end

-- 二阶段Core2首次最终伤害：同一次Core2无论命中多少目标，只延长一次FC时间。
function XBuffScript105501716:TryExtendFullChainFromCore2()
    if self._hasTriggeredCurrentCore2 then
        return
    end

    self._hasTriggeredCurrentCore2 = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, ExtendFullChainMagic)
end

return XBuffScript105501716
