local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549910 : XBuffBase
local XBuffScript10549910 = XDlcScriptManager.RegBuffScript(10549910, "XBuffScript10549910", Base)
local ActiveId = 10549944
local DragonActions = { [1054012] = true, [1054040] = true }
local DragonDamageIds = { [10541205] = true, [10541206] = true, [10541207] = true }

function XBuffScript10549910:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
    self._initialized = false
end

function XBuffScript10549910:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549910:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and
        not self._proxy:IsNpcDead(self._uuid) and (self._proxy:GetBuffLevel() or 0) > 0
end

function XBuffScript10549910:Update(dt)
    Base.Update(self, dt)
    if self._initialized or not self:IsValidOwner() then return end
    self._initialized = true
    local context = self._proxy:GetFullChainContext()
    if context and context.CurFullChainState:GetHashCode() == 3 then
        self:OnEnterFullChainHyperCompute(true)
    else
        self:ClearFullChain()
    end
end

function XBuffScript10549910:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    if not self:IsValidOwner() then return end
    self._initialized = true
    if self._proxy:CheckBuffByKind(self._uuid, ActiveId) then return end
    -- 循环顺序由技能组与条件表管理，不累计直升机斩次数，也不检查能量。
    self._proxy:ApplyMagic(self._uuid, self._uuid, ActiveId, 1)
end

function XBuffScript10549910:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if self._buffId ~= 10549910 or not template or template.Id ~= 1054 or
        self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckBuffByKind(self._uuid, ActiveId) or
        not eventArgs or eventArgs.Launcher ~= self._uuid or
        eventArgs.Target == self._uuid or not DragonActions[eventArgs.SkillActionId] or
        not DragonDamageIds[eventArgs.Id] then return end
    local fc = self._proxy:GetFullChainContext()
    if not fc or fc.CurFullChainState:GetHashCode() ~= 3 then return end
    local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
    if level <= 0 then return end
    -- FC资格从同步标记读取，只提高本次登龙命中的上限。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10549943, level, eventArgs.ContextId, 1)
end

function XBuffScript10549910:ClearFullChain()
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, ActiveId)
    end
end

function XBuffScript10549910:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)
    self._initialized = true
    self:ClearFullChain()
end

function XBuffScript10549910:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
                                        deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then self._terminated = true; self:ClearFullChain() end
end

function XBuffScript10549910:Terminate()
    self._terminated = true
    self:ClearFullChain()
    Base.Terminate(self)
end

return XBuffScript10549910