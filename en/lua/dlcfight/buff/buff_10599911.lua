--v1
local Base = require("Buff/BuffBase/XBuffBase")
local Buff = XDlcScriptManager.RegBuffScript(10599911, "XBuffScript10599911", Base)
local TalentEvent = 10599990

-- 11负责一次引爆治疗；14监听部位破坏兑现15；16由自身独立Buff统一结算团队回能。
function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._seen = self._seen or {}
    self._pending = self._pending or {}
    self._brokenParts = self._brokenParts or {}
    self._partSources = self._partSources or {}
    self._ending = false
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self:RegisterLuaEvent(TalentEvent)
    if self._buffId == 10599911 then
        self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
    end
    if self._buffId == 10599914 then
        self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
        self._proxy:RegisterEvent(EWorldEvent.RelinkPartStateChange)
    end
end

-- 部位事件的IsLocal是怪物控制权，天赋按所属角色控制权结算。
---@return boolean
function Buff:IsOwnerLocalControl()
    local owner = self._proxy.Level:GetActor(self._uuid)
    -- 14承载的部位破坏奖励只由真人宿主兑现，不影响11原有的引爆治疗入口。
    if self._buffId == 10599914 and not self._proxy:IsPlayerNpc(self._uuid) then
        return false
    end
    return owner and owner.IsLocalControl or false
end

function Buff:GetTalentLevel(id, maximum)
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, id)
    return exists and math.max(0, math.min(maximum or 5, math.floor(level or 0))) or 0
end

function Buff:GetFullStacks()
    -- 与印记GetValues一致：核心未启用时50层，启用后上限天赋每级增加10层。
    return 50 + (self:GetTalentLevel(10599900, 1) > 0 and 10 * self:GetTalentLevel(10599901) or 0)
end

function Buff:QueueOnce(kind, key, target, stacks)
    local seenKey = kind .. ":" .. tostring(key) .. (target and ":" .. tostring(target) or "")
    if self._seen[seenKey] then return end
    self._seen[seenKey] = self._proxy:GetFightTime()
    self._pending[#self._pending + 1] = { kind = kind, key = key, target = target, stacks = stacks }
end

function Buff:RestoreOnDetonation(key)
    if self._buffId ~= 10599911 or self._ending or not key or not self:IsOwnerLocalControl()
        or self._proxy:IsNpcDead(self._uuid) then return end
    local level = self:GetTalentLevel(10599913)
    if level <= 0 then return end
    local seenKey = "detonate:" .. tostring(key)
    if self._seen[seenKey] then return end
    -- 先去重再直接回复；不等待Update、子弹生成/命中或伤害回调。
    self._seen[seenKey] = self._proxy:GetFightTime()
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10599940, level)
end

function Buff:OnNpcAddBuffEvent(caster, target, buffId, kinds, runtimeId)
    Base.OnNpcAddBuffEvent(self, caster, target, buffId, kinds, runtimeId)
    if target == self._uuid and buffId == 10590031 and runtimeId then
        self:RestoreOnDetonation("signal:" .. tostring(runtimeId))
    end
end

function Buff:HandleEvent(eventType, e)
    -- NpcDamage在ApplyPartDestruction之前派发；直接读完整事件，保留基类未传出的CastId。
    if not self._ending and self._buffId == 10599914 and eventType == EWorldEvent.NpcDamage and e
        and e.TargetId and e.LauncherId and self:IsOwnerLocalControl() then
        self._partSources[e.TargetId] = { attacker = e.LauncherId, action = e.SkillActionId,
            cast = e.SkillActionCastId, time = self._proxy:GetFightTime() }
    end
    Base.HandleEvent(self, eventType, e)
end

function Buff:OnRelinkPartStateChange(attacker, target, partId, oldState, newState, isLocal)
    Base.OnRelinkPartStateChange(self, attacker, target, partId, oldState, newState, isLocal)
    if not self:IsOwnerLocalControl() then return end
    local partKey = tostring(target) .. ":" .. tostring(partId)
    if newState ~= 2 then self._brokenParts[partKey] = nil; return end
    if self._ending or self._buffId ~= 10599914 or oldState == 2 or self._brokenParts[partKey]
        or self._proxy:IsNpcDead(self._uuid)
        or self:GetTalentLevel(10599915) == 0
        or not self._proxy:CheckActorExist(target)
        or self._proxy:CompareNpcCamp(self._uuid, target) then return end
    self._brokenParts[partKey] = true
    local source = self._partSources[target]
    -- 延用一次攻击只回一次的去重；同一次攻击破坏多个敌人，每个敌人各发一颗伤害弹。
    local key = source and source.time == self._proxy:GetFightTime() and source.attacker == attacker
        and source.action and source.cast and source.cast >= 0
        and (tostring(attacker) .. ":" .. tostring(source.action) .. ":" .. tostring(source.cast))
        or (partKey .. ":" .. tostring(self._proxy:GetFightTime()))
    -- 15回角色能量不要求印记或有效攻击者；16不再由此重复增加团队共享能量。
    self:QueueOnce("partEnergy", key)
    -- 满层引爆的来源规则保持不变，不能让这次回能调整扩大伤害/回血触发范围。
    if not self._proxy:CheckActorExist(attacker)
        or not self._proxy:CompareNpcCamp(self._uuid, attacker) then return end
    local detonationKey = "part:" .. key
    -- 部位破坏决定引爆时直接通知回血；各目标的伤害弹仍按原流程分别发射。
    self:DispatchLuaEvent(4, TalentEvent, { kind = "detonateRestore", owner = self._uuid, key = detonationKey })
    self:QueueOnce("partDetonate", detonationKey, target, self:GetFullStacks())
end

function Buff:HandleLuaEvent(eventType, e)
    Base.HandleLuaEvent(self, eventType, e)
    if not self:IsOwnerLocalControl() then return end
    if self._ending or eventType ~= TalentEvent or not e or e.owner ~= self._uuid or not e.key then return end
    -- 16只从原生部位状态变化结算，旧印记part事件不能再重复发奖。
    if self._buffId == 10599911 and (e.kind == "detonate" or e.kind == "detonateRestore") then
        self:RestoreOnDetonation(e.key)
    end
end

function Buff:Update(dt)
    Base.Update(self, dt)
    if not self:IsOwnerLocalControl() then return end
    local now = self._proxy:GetFightTime()
    for key, time in pairs(self._seen) do if now - time > 60 then self._seen[key] = nil end end
    for target in pairs(self._partSources) do
        if not self._proxy:CheckActorExist(target) then self._partSources[target] = nil end
    end
    for key in pairs(self._brokenParts) do
        local target = tonumber(key:match("^(%d+):"))
        if target and not self._proxy:CheckActorExist(target) then self._brokenParts[key] = nil end
    end
    if self._ending or self._proxy:IsNpcDead(self._uuid) then self._pending = {}; return end
    local pending = self._pending
    self._pending = {}
    for _, item in ipairs(pending) do
        if item.kind == "partDetonate" then
            if self:GetTalentLevel(10599915) > 0 then
                -- 这里只交接伤害弹；13回血已在部位破坏决定引爆时直接兑现。
                self:DispatchLuaEvent(4, TalentEvent, { kind = item.kind, owner = self._uuid,
                    key = item.key, target = item.target, stacks = item.stacks })
            end
        else
            local talent, magic
            if item.kind == "partEnergy" then talent, magic = 10599915, 10599941
            end
            if talent then
                local level = self:GetTalentLevel(talent)
                if level > 0 then self._proxy:ApplyMagic(self._uuid, self._uuid, magic, level) end
            end
        end
    end
end

function Buff:Terminate()
    self._ending = true
    self._pending = {}
    self._seen = {}
    self._brokenParts = {}
    self._partSources = {}
    Base.Terminate(self)
end

return Buff