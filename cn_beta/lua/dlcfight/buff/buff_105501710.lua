local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501710 : XBuffBase
local XBuffScript105501710 = XDlcScriptManager.RegBuffScript(105501710, "XBuffScript105501710", Base)

local FullChainRefreshSkillMagics = { 105501804, 105501805, 105501806 }
local ExStageBuff = 105501115
local CoreSkillReadyBuff = 105501104
local ExEnergyMagic = 105501807

function XBuffScript105501710:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
end

-- 1055天赋105501710：FullChain正常进入时刷新1/2/3技能CD，二阶段额外补满阶段能量。
function XBuffScript105501710:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    if isResume then
        return
    end

    for _, refreshSkillMagic in ipairs(FullChainRefreshSkillMagics) do
        self._proxy:ApplyMagic(self._uuid, self._uuid, refreshSkillMagic, 1)
    end

    if self:IsExStage() then
        self._proxy:ApplyMagic(self._uuid, self._uuid, ExEnergyMagic, 1)
    end
end

-- 105501710二阶段判断与R5 Liv共用阶段Buff保持一致。
function XBuffScript105501710:IsExStage()
    local exStacks = self._proxy:GetBuffStacks(self._uuid, ExStageBuff) or 0
    if exStacks > 0 then
        return true
    end

    local coreReadyStacks = self._proxy:GetBuffStacks(self._uuid, CoreSkillReadyBuff) or 0
    return coreReadyStacks > 0
end

return XBuffScript105501710
