--v1
local Base = require("Buff/BuffBase/XBuffBase")
local State = require("Character/Char_1059").XAnbiMarkState
local Buff = XDlcScriptManager.RegBuffScript(10599909, "XBuffScript10599909", Base)
local TalentEvent = 10599990
local ExDetonateKeyframe, ExDetonateEvent = 105901471, "anbiFcExDetonate"
local ExDamage = { [10591401] = true, [10591402] = true, [10591403] = true }

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    local fc = self._proxy:GetFullChainContext()
    self._fcActive = fc and fc.CurFullChainState:GetHashCode() == 3 or false
    self._pending = self._pending or {}
    self._exStarts = self._exStarts or {}
    self._exCasts = self._exCasts or {}
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    -- 起手事件由引擎全局派发，必须全局订阅后按launcher过滤。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

function Buff:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    if self._fcActive then return end
    self._fcActive = true
    self._exStarts = {}
    self._exCasts = {}
    if not isResume then self._pending[#self._pending + 1] = { enter = true } end
end

function Buff:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)
    self._fcActive = false
    self._pending = {}
    self._exStarts = {}
    self._exCasts = {}
end

function Buff:RefillEnergyAndClearSkill3Cd()
    -- 1059两形态共用CustomEnergyGroup1，动态上限包含10599905，不能固定补100。
    local max = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.CustomEnergyGroup1)
    local value = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1)
    self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1, math.max(0, max - value), 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10599937, 1)
end

function Buff:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if not self._fcActive or launcherId ~= self._uuid or skillActionId ~= 1059014
        or self._proxy:IsNpcDead(self._uuid) then return end
    local cast = self._proxy:GetNpcSkillActionCastId(self._uuid, skillActionId)
    if cast < 0 or self._exStarts[cast] then return end
    self._exStarts[cast] = true
    -- 成功起手即兑现，不依赖命中；此回调在动作起手消耗处理后派发。
    self:RefillEnergyAndClearSkill3Cd()
end

function Buff:HandleEvent(eventType, e)
    Base.HandleEvent(self, eventType, e)
    if eventType ~= EWorldEvent.NpcSkillActionKeyframeSendEvent or not e or not self._fcActive
        or e.LauncherUUID ~= self._uuid or e.SkillActionId ~= 1059014
        or e.KeyframeId ~= ExDetonateKeyframe or e.EventName ~= ExDetonateEvent
        or self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckBuffByKind(self._uuid, 10599910) then return end
    local cast = e.SkillActionCastId
    if not cast or cast < 0 or self._exCasts[cast] then return end
    self._exCasts[cast] = true
    -- 仅动作2.15s帧事件引爆已有印记，不给EX命中的目标补印记。
    self:DispatchLuaEvent(4, TalentEvent, { kind = "detonate", owner = self._uuid,
        key = "fc:" .. tostring(cast), full = true })
end

function Buff:ChangeDamageBeforeCalc(e)
    Base.ChangeDamageBeforeCalc(self, e)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    if self._buffId ~= 10599909 or not e or e.Launcher ~= self._uuid or e.Target == self._uuid
        or e.SkillActionId ~= 1059014
        or not ExDamage[e.Id] then return end
    -- 结算端只读当前FC上下文，不依赖主控端ScriptInit维护的_fcActive。
    local fc = self._proxy:GetFullChainContext()
    if not fc or fc.CurFullChainState:GetHashCode() ~= 3 then return end
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, 10599910)
    if exists and (level or 0) > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10599938, math.min(5, level), e.ContextId, 1)
    end
end

function Buff:AfterDamageCalc(e)
    Base.AfterDamageCalc(self, e)
    if not self._fcActive or not e or e.Launcher ~= self._uuid
        or self._proxy:CompareNpcCamp(self._uuid, e.Target)
        or ((e.PhysicalDamage or 0) + (e.ElementDamage or 0) + (e.RealDamage or 0)) <= 0 then return end
    -- 跨端伤害通知不携带动作ID，使用鞭舞专属伤害Magic识别补刻印命中。
    if e.Id >= 10591201 and e.Id <= 10591212 then
        self._pending[#self._pending + 1] = { mark = e.Target }
    end
end

function Buff:Update(dt)
    Base.Update(self, dt)
    if not self._fcActive or self._proxy:IsNpcDead(self._uuid) then self._pending = {}; return end
    local pending = self._pending
    self._pending = {}
    for _, reward in ipairs(pending) do
        if reward.mark then
            if self._proxy:CheckActorExist(reward.mark) and not self._proxy:IsNpcDead(reward.mark)
                and not State.FindOwnBuff(self._proxy, reward.mark, self._uuid, State.MarkId) then
                self._proxy:ApplyMagic(self._uuid, reward.mark, 10590027, 1)
            end
        else
            self:RefillEnergyAndClearSkill3Cd()
        end
    end
end

function Buff:Terminate()
    self._fcActive = false
    self._pending = {}
    self._exStarts = {}
    self._exCasts = {}
    Base.Terminate(self)
end

return Buff