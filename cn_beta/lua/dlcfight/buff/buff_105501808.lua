--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript105501808 : XBuffBase
---@field _needsFullChainStateSync boolean
---@field _pendingFullChainClear boolean? 收到FC结束事件后等待清理
local XBuffScript105501808 = XDlcScriptManager.RegBuffScript(105501808, "XBuffScript105501808", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TEAM_ATTACK_BUFF_KIND = 105501808
local FULL_CHAIN_HYPER_COMPUTE_STATE = 3 -- EFullChainState.InHyperCompute

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript105501808:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 711团队攻击增益首次添加或恢复控制后，等Buff入表再核对FC状态，避免初始化期间移除自身无效。
    self._needsFullChainStateSync = true
end

function XBuffScript105501808:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param isForceEnd boolean
function XBuffScript105501808:OnFullChainHyperComputeEnd(isForceEnd)
    Base.OnFullChainHyperComputeEnd(self, isForceEnd)

    -- 事件分发期间不能移除自身，否则后续Buff可能收不到结束事件。
    self._pendingFullChainClear = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript105501808:Update(dt)
    Base.Update(self, dt)

    if self._pendingFullChainClear then
        self._pendingFullChainClear = false
        self._needsFullChainStateSync = false
        self:ClearTeamAttackBuffs()
        return
    end

    if not self._needsFullChainStateSync then
        return
    end

    local context = self._proxy:GetFullChainContext()
    if not context or not context.CurFullChainState then
        return
    end

    self._needsFullChainStateSync = false
    -- 恢复时FC已经结束，或增益晚于结束事件到达：由持有者补清理，不依赖1055在线。
    if context.CurFullChainState:GetHashCode() ~= FULL_CHAIN_HYPER_COMPUTE_STATE then
        self:ClearTeamAttackBuffs()
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
-- 对应711团队攻击增益的FC结束/恢复校正：只清除持有者自身的全部105501808层数，不访问施加者。
function XBuffScript105501808:ClearTeamAttackBuffs()
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, TEAM_ATTACK_BUFF_KIND, 0)
    end
end

return XBuffScript105501808
