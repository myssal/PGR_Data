local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101710 : XBuffBase
local XBuffScript106101710 = XDlcScriptManager.RegBuffScript(106101710, "XBuffScript106101710", Base)

local FullChainRefreshSkill1Magic = 106101808
local FullChainRefreshSkill2Magic = 106101809
local FullChainRefreshSkill3Magic = 106101810
local FullChainFillExEnergyMagic = 106101811
local ExStageBuff = 105501115
local CoreSkillReadyBuff = 105501104

function XBuffScript106101710:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
end

-- FullChain领域进入：710持有者刷新三个技能CD；处于二阶段时额外补满二阶段能量。
function XBuffScript106101710:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    -- 断线重连仅恢复领域状态，不能重复获得领域进入的一次性资源收益。
    if isResume then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FullChainRefreshSkill1Magic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, FullChainRefreshSkill2Magic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, FullChainRefreshSkill3Magic, 1)

    if self:IsExStage() then
        self._proxy:ApplyMagic(self._uuid, self._uuid, FullChainFillExEnergyMagic, 1)
    end
end

-- 710领域奖励的二阶段判断：与R5 Liv角色的IsExStage保持相同的阶段Buff口径。
function XBuffScript106101710:IsExStage()
    local exStacks = self._proxy:GetBuffStacks(self._uuid, ExStageBuff) or 0
    if exStacks > 0 then
        return true
    end

    local coreReadyStacks = self._proxy:GetBuffStacks(self._uuid, CoreSkillReadyBuff) or 0
    return coreReadyStacks > 0
end

return XBuffScript106101710
