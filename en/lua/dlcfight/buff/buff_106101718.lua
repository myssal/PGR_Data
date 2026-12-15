local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101718 : XBuffBase
local XBuffScript106101718 = XDlcScriptManager.RegBuffScript(106101718, "XBuffScript106101718", Base)

local NormalLimitActionId = 1055036
local TeammateUltimateChargeBuff = 106101820
local Core2ActionId = 1055021
local FullChainCore2EnhanceSkill4MarkerBuff = 106101821
local MaxTalentLevel = 5
local FullChainHyperComputeState = 3 -- EFullChainState.InHyperCompute

-- 首次初始化和重获控制共用入口，恢复等级及事件回调依赖的状态。
function XBuffScript106101718:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local talentLevel = self._proxy:GetBuffLevel() or 0
    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
    self._isFullChainHyperComputeActive = false

    -- 接管时从同步状态补回FC窗口，不依赖进入事件与脚本初始化的先后顺序。
    if isGainControl then
        local context = self._proxy:GetFullChainContext()
        if context and context.CurFullChainState
            and context.CurFullChainState:GetHashCode() == FullChainHyperComputeState then
            self:OnEnterFullChainHyperCompute(true)
        end
    end
end

function XBuffScript106101718:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
end

-- 1061释放普通极限技：仅为其他有效队友施加同等级的大招充能提升Buff，死亡队友也保留充能。
function XBuffScript106101718:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if skillActionId == NormalLimitActionId then
        if self._talentLevel <= 0 then
            return
        end

        for _, teammateUuid in ipairs(self._proxy:GetPlayerNpcList()) do
            if self:IsValidTeammate(teammateUuid) then
                self._proxy:ApplyMagic(self._uuid, teammateUuid, TeammateUltimateChargeBuff, self._talentLevel)
            end
        end

        return
    end

    -- 满级718的FullChain二阶核心2开始：预先添加821标记，供配置在核心2结束时自动释放强化4。
    if skillActionId == Core2ActionId and self._isFullChainHyperComputeActive
        and self._talentLevel >= MaxTalentLevel then
        self._proxy:AddBuff(self._uuid, FullChainCore2EnhanceSkill4MarkerBuff)
    end
end

-- FullChain领域开始：开启二阶核心2的强化4标记发放。
function XBuffScript106101718:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._isFullChainHyperComputeActive = true
end

-- FullChain领域结束：后续核心2开始不再获得821标记。
function XBuffScript106101718:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._isFullChainHyperComputeActive = false
end

-- 必杀充能Buff只给其他玩家；1061自身和无效对象不处理，死亡队友仍可获得充能。
function XBuffScript106101718:IsValidTeammate(targetUuid)
    return targetUuid
        and targetUuid ~= 0
        and targetUuid ~= self._uuid
        and self._proxy:CheckNpc(targetUuid)
end

return XBuffScript106101718
