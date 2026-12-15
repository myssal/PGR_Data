local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101716 : XBuffBase
local XBuffScript106101716 = XDlcScriptManager.RegBuffScript(106101716, "XBuffScript106101716", Base)

local Skill4ExActionId = 1055041
local Core2ActionId = 1055021
local Skill4ExLastDamageMagic = 106101039
local ExtendFullChainMagic = 106101841

local FullChainHyperComputeState = 3 -- EFullChainState.InHyperCompute

-- 首次初始化和重获控制共用入口；重连接管时从同步状态补回FC窗口。
function XBuffScript106101716:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._isFullChainHyperComputeActive = false
    -- 同一脚本重获控制保留已处理动作，新建的重连脚本初始化空表。
    self._extendedActionCastKeys = self._extendedActionCastKeys or {}

    if isGainControl then
        local context = self._proxy:GetFullChainContext()
        self._isFullChainHyperComputeActive = context ~= nil and context.CurFullChainState ~= nil
            and context.CurFullChainState:GetHashCode() == FullChainHyperComputeState
    end
end

function XBuffScript106101716:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
end

-- 保留原始伤害事件中的SkillActionCastId，用技能动作实例区分普通强化4和核心2追加强化4。
function XBuffScript106101716:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)

    if eventType ~= EWorldEvent.NpcDamage or not eventArgs then
        return
    end

    self:TryExtendFullChain(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.MagicId,
        eventArgs.SkillActionId, eventArgs.SkillActionCastId)
end

function XBuffScript106101716:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._isFullChainHyperComputeActive = true
    self._extendedActionCastKeys = {}
end

function XBuffScript106101716:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._isFullChainHyperComputeActive = false
    self._extendedActionCastKeys = {}
end

-- 强化4末段命中：普通强化4和核心2追加强化4各按动作实例仅延长一次FC时间。
function XBuffScript106101716:TryExtendFullChain(launcherId, targetId, magicId, skillActionId, skillActionCastId)
    if not self._isFullChainHyperComputeActive or launcherId ~= self._uuid or targetId == 0
        or magicId ~= Skill4ExLastDamageMagic or not self:IsExtendSourceAction(skillActionId)
        or not skillActionCastId or skillActionCastId <= 0 then
        return
    end

    local actionCastKey = self:GetActionCastKey(skillActionId, skillActionCastId)
    if self._extendedActionCastKeys[actionCastKey] then
        return
    end

    self._extendedActionCastKeys[actionCastKey] = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, ExtendFullChainMagic)
end

-- 强化4本体走1055041；核心2追加的强化4子弹链继承1055021的动作来源。
function XBuffScript106101716:IsExtendSourceAction(skillActionId)
    return skillActionId == Skill4ExActionId or skillActionId == Core2ActionId
end

-- 同一技能动作的多目标命中共享去重键，不同动作或不同CastId独立触发。
function XBuffScript106101716:GetActionCastKey(skillActionId, skillActionCastId)
    return string.format("%d:%d", skillActionId, skillActionCastId)
end

return XBuffScript106101716
