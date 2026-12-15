local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501143 : XBuffBase
local XBuffScript105501143 = XDlcScriptManager.RegBuffScript(105501143, "XBuffScript105501143", Base)

local FullChainCureLauncherTemplateId = 1061
local Skill4HealMagic = 106101027
local Skill4ExHealMagic = 106101042
local FlowerHealMagic = 105501006
local ValidHealMagics = {
    [Skill4HealMagic] = true,
    [Skill4ExHealMagic] = true,
    [FlowerHealMagic] = true,
}

function XBuffScript105501143:Init()
    Base.Init(self)

    self._pendingCureContexts = {}
    self._lastPendingCureContext = nil
end

function XBuffScript105501143:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCalcCureBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCalcCureAfter)
end

function XBuffScript105501143:BeforeCureCalc(eventArgs)
    Base.BeforeCureCalc(self, eventArgs)

    if not self:IsValidOverflowShieldCure(eventArgs) then
        return
    end

    local context = {
        curLife = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life),
        maxLife = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life),
    }
    if not context.curLife or not context.maxLife then
        return
    end

    local contextId = eventArgs.ContextId
    if contextId then
        self._pendingCureContexts[contextId] = context
    else
        self._lastPendingCureContext = context
    end
end

function XBuffScript105501143:AfterCureCalc(eventArgs)
    Base.AfterCureCalc(self, eventArgs)

    if not self:IsValidOverflowShieldCure(eventArgs) then
        return
    end

    local context = self:GetPendingCureContext(eventArgs.ContextId)
    if not context then
        return
    end

    local missingLifeBefore = math.max(0, context.maxLife - context.curLife)
    local finalCureValue = eventArgs.FinalValue or 0
    local overflowValue = finalCureValue - missingLifeBefore
    if overflowValue <= 0 then
        return
    end

    self:AddOverflowShield(overflowValue)
end

-- FullChain demo debug: the target owns one global buff, so any valid 1061 heal magic on it converts once.
function XBuffScript105501143:IsValidOverflowShieldCure(eventArgs)
    if not eventArgs then
        return false
    end

    if eventArgs.Target ~= self._uuid then
        return false
    end

    if ValidHealMagics[eventArgs.Id] ~= true then
        return false
    end

    return self:IsValidFullChainCureLauncher(eventArgs.Launcher)
end

-- FullChain demo debug: allow any 1061 launcher so multiple 1061 characters can share one target-unique buff.
function XBuffScript105501143:IsValidFullChainCureLauncher(launcherId)
    if not launcherId or launcherId == 0 or not self._proxy:CheckNpc(launcherId) then
        return false
    end

    local template = self._proxy:GetNpcTemplate(launcherId)
    return template and template.Id == FullChainCureLauncherTemplateId
end

-- FullChain demo debug: match cure before/after by ContextId, falling back to the last valid cure context.
function XBuffScript105501143:GetPendingCureContext(contextId)
    if contextId and self._pendingCureContexts[contextId] then
        local context = self._pendingCureContexts[contextId]
        self._pendingCureContexts[contextId] = nil
        return context
    end

    local context = self._lastPendingCureContext
    self._lastPendingCureContext = nil
    return context
end

-- FullChain demo debug: rebuild the holder's all-damage protector with the overflow cure added.
function XBuffScript105501143:AddOverflowShield(overflowValue)
    local curProtector = self._proxy:GetNpcProtector(self._uuid) or 0
    local protectorValue = curProtector + overflowValue
    self._proxy:RemoveProtector()
    self._proxy:AddProtector(protectorValue, EDamageType.None, 0)
end

return XBuffScript105501143
