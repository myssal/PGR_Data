--v2
local Base = require("Buff/BuffBase/XBuffBase")
local State = require("Character/Char_1059").XAnbiMarkState
---@class XBuffScript10590021 : XBuffBase
---@field _hitEffectRequests table<string, table>|false 已处理的命中特效请求，随印记结束清理
local Buff = XDlcScriptManager.RegBuffScript(10590021, "XBuffScript10590021", Base)
--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local pairs = pairs
local ipairs = ipairs
--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MarkId, MissileId, TalentEvent = 10590027, 10599903, 10599990
-- 每个目标的每个印记实例独立提交；回执大于0为子弹UUID，-1表示结束。
local Request, Stacks, BatchKind, BatchOwner, BatchAction, BatchId, Receipt =
    State.Request, State.Stacks, State.BatchKind, State.BatchOwner, State.BatchAction, State.BatchId, State.Receipt
local ReceiptMark, FullChainRequest = State.ReceiptMark, State.FullChainRequest
local HIT_EFFECT_REQUEST = State.HitEffectRequest
local HIT_EFFECT_PART = State.HitEffectPart
local HIT_EFFECT_RECEIPT = State.HitEffectReceipt
local HIT_MISSILE_ID = 10599901
local FALLBACK_HIT_MISSILE_ID = 10599902

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._flights = self._flights or {}
    self._processed = self._processed or {}
    self._partDetonations = self._partDetonations or {}
    self._hitEffectRequests = self._hitEffectRequests or {}
    self._ending = false
    self._fullChainRequest = self._fullChainRequest or nil
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, FullChainRequest)
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
    self:RegisterLuaEvent(TalentEvent)
end

function Buff:HandleLuaEvent(eventType, e)
    Base.HandleLuaEvent(self, eventType, e)
    if self._ending or eventType ~= TalentEvent or not e or e.owner ~= self._uuid then return end
    if e.kind == "partDetonate" and e.target and e.key and e.stacks and e.stacks > 0 then
        local owner = self._proxy.Level:GetActor(self._uuid)
        if not owner or not owner.IsLocalControl or not self._proxy:IsPlayerNpc(self._uuid) then
            return
        end
        -- 独立伤害不伪造印记请求，也不触碰普通引爆的黑板/移除回执。
        self._partDetonations[#self._partDetonations + 1] = { target = e.target,
            stacks = math.min(100, math.floor(e.stacks)), key = e.key }
    elseif e.kind == "detonate" then
        local cast = e.key and e.key:match("^fc:(%-?%d+)$")
        if cast then self._fullChainRequest = tonumber(cast) + 1 end
    end
end

function Buff:ReadState(target, runtimeId, field)
    return State.ReadInt(self._proxy, target, runtimeId, field)
end

function Buff:ReadReceipt(target, runtimeId)
    return self:ReadState(target, runtimeId, ReceiptMark) == runtimeId
        and self:ReadState(target, runtimeId, Receipt) or 0
end

function Buff:SetReceipt(target, runtimeId, missileUUID)
    State.WriteInt(self._proxy, target, runtimeId, Receipt, missileUUID)
    State.WriteInt(self._proxy, target, runtimeId, ReceiptMark, runtimeId)
end

function Buff:FindMark(target, runtimeId)
    local npc = self._proxy.Level:GetActor(target)
    if not npc then return nil end
    local found, mark = npc.BuffComponent:GetBuffTable():TryGetValue(runtimeId)
    if found and State.IsOwnBuff(mark, target, self._uuid, MarkId) then return mark end
end

---@param target integer
---@param runtimeId integer
function Buff:ProcessHitEffect(target, runtimeId)
    local request = self:ReadState(target, runtimeId, HIT_EFFECT_REQUEST)
    if request <= 0 or self:ReadState(target, runtimeId, HIT_EFFECT_RECEIPT) >= request then
        return
    end
    local identity = State.Identity(self._uuid, target, runtimeId)
    local processed = self._hitEffectRequests[identity]
    if not processed or processed.Sequence ~= request then
        if not processed then
            processed = { Target = target, Mark = runtimeId, Sequence = request }
            self._hitEffectRequests[identity] = processed
        else
            processed.Sequence = request
        end
        -- 先记序号；回执尚未同步或表现发生异常时，不重复发射同一请求。
        if not self._proxy:IsNpcDead(target) and not self._proxy:CompareNpcCamp(self._uuid, target) then
            local partId = self:ReadState(target, runtimeId, HIT_EFFECT_PART)
            local missileId = partId ~= 0 and HIT_MISSILE_ID or FALLBACK_HIT_MISSILE_ID
            local pos = partId ~= 0 and self._proxy:GetNpcPartBonePosition(target, partId) or self._proxy:GetNpcPosition(target)
            self._proxy:LaunchMissileFromPosToPos(self._uuid, missileId, missileId, pos, pos, 1)
        end
    end
    -- 镜像目标上的SetBBInt由原生接口请求目标控制端写入，再广播回执。
    State.WriteInt(self._proxy, target, runtimeId, HIT_EFFECT_RECEIPT, request)
end

function Buff:ReadRequest(target, runtimeId)
    local kind = self:ReadState(target, runtimeId, BatchKind)
    return { target = target, mark = runtimeId, stacks = self:ReadState(target, runtimeId, Stacks),
        identity = State.Identity(self._uuid, target, runtimeId),
        key = tostring(kind) .. ":" .. tostring(self:ReadState(target, runtimeId, BatchOwner))
            .. ":" .. tostring(self:ReadState(target, runtimeId, BatchAction))
            .. ":" .. tostring(self:ReadState(target, runtimeId, BatchId)) }
end

function Buff:ProcessMark(target, runtimeId)
    if self:ReadState(target, runtimeId, Request) ~= runtimeId or not self:FindMark(target, runtimeId) then return end
    local receipt = self:ReadReceipt(target, runtimeId)
    local flight = self:ReadRequest(target, runtimeId)
    if receipt > 0 then
        if not self._flights[receipt] then
            local missile = self._proxy.Level:GetActor(receipt)
            if missile and missile.Template.Id == MissileId and missile.Launcher
                and missile.Launcher.UUID == self._uuid and missile.TargetActor
                and missile.TargetActor.UUID == target then
                self._flights[receipt] = flight
            else
                self:Finish(flight)
            end
            self._processed[flight.identity] = flight
        end
    elseif receipt == 0 and not self._processed[flight.identity] and flight.stacks > 0
        and not self._proxy:IsNpcDead(target) and not self._proxy:CompareNpcCamp(self._uuid, target) then
        local ok, success, missileUUID = pcall(self._proxy.LaunchMissile, self._proxy,
            self._uuid, target, MissileId, MissileId, flight.stacks)
        if ok and success and missileUUID and missileUUID > 0 then
            self._flights[missileUUID] = flight
            self._processed[flight.identity] = flight
            self:SetReceipt(target, runtimeId, missileUUID)
            local missile = self._proxy.Level:GetActor(missileUUID)
            if missile then self:RestrictCollision(missile, target) end
        else
            self:Finish(flight)
        end
    end
end

function Buff:RestrictCollision(missile, target)
    -- 指定追踪目标不等于只碰撞该目标；忽略其他Npc的判定盒，避免串伤/先撞旁人。
    for _, uuid in ipairs(self._proxy:GetNpcList()) do
        if uuid ~= target then
            local npc = self._proxy.Level:GetActor(uuid)
            if npc and npc.ColliderComponent then
                missile.ColliderComponent:IgnoreHitColliders(npc.ColliderComponent:GetAllColliders(), true)
            end
        end
    end
end

function Buff:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    local missile = self._proxy.Level:GetActor(missileUUID)
    if not self._ending and missile and missile.Template.Id == MissileId and missile.Launcher
        and missile.Launcher.UUID == self._uuid and missile.Launcher.IsLocalControl then
        local target = missile.TargetActor
        if target then self:RestrictCollision(missile, target.UUID) end
    end
end

function Buff:OnMissileHitEvent(missileUUID, target, launcher)
    Base.OnMissileHitEvent(self, missileUUID, target, launcher)
    local flight = self._flights[missileUUID]
    if launcher == self._uuid and flight and target == flight.target then
        -- MissileHit早于命中Magic；这里只记录，印记留到Update移除；子弹不处理13回血。
        flight.hitTime = self._proxy:GetFightTime()
    end
end

function Buff:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)
    local flight = self._flights[missileUUID]
    if flight then flight.dead = true end
end

function Buff:Finish(flight)
    if flight.mark then
        self._processed[flight.identity] = flight
        local npc = self._proxy.Level:GetActor(flight.target)
        if npc then
            if self:ReadState(flight.target, flight.mark, Request) == flight.mark
                and self:FindMark(flight.target, flight.mark) then
                self:SetReceipt(flight.target, flight.mark, -1)
            end
            -- 按实例移除，飞行期间重新挂上的印记不受旧子弹影响；跨控制端走原生请求。
            if self:FindMark(flight.target, flight.mark) then
                npc.BuffComponent:TryRemoveBuff(flight.mark, CS.StatusSyncFight.EBuffEndType.RemoveByKind)
            end
        end
    end
end

function Buff:Update(dt)
    Base.Update(self, dt)
    local owner = self._proxy.Level:GetActor(self._uuid)
    if self._ending or not owner or not owner.IsLocalControl then return end
    local dead = self._proxy:IsNpcDead(self._uuid)
    for identity, processed in pairs(self._hitEffectRequests) do
        if not self:FindMark(processed.Target, processed.Mark) then
            self._hitEffectRequests[identity] = nil
        end
    end
    for identity, flight in pairs(self._processed) do
        if not self:FindMark(flight.target, flight.mark) then self._processed[identity] = nil end
    end
    for missileUUID, flight in pairs(self._flights) do
        local missile = self._proxy.Level:GetActor(missileUUID)
        local targetGone = not self._proxy:CheckActorExist(flight.target) or self._proxy:IsNpcDead(flight.target)
        if dead or targetGone or flight.hitTime or flight.dead or not missile then
            self._flights[missileUUID] = nil
            self:Finish(flight)
            if missile then self._proxy:DestroyMissileByUUID(missileUUID) end
        else
            -- 新生成Npc也不能截走发给其他目标的子弹。
            self:RestrictCollision(missile, flight.target)
        end
    end
    if dead then self._partDetonations = {}; return end
    local partDetonations = self._partDetonations
    self._partDetonations = {}
    for _, flight in ipairs(partDetonations) do
        local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, 10599915)
        -- 发弹前再核对真人身份和宿主控制权，不限制普通引爆或FC的其他分支。
        if owner.IsLocalControl and self._proxy:IsPlayerNpc(self._uuid) and exists and level > 0 and self._proxy:CheckActorExist(flight.target)
            and not self._proxy:IsNpcDead(flight.target) and not self._proxy:CompareNpcCamp(self._uuid, flight.target) then
            local ok, success, missileUUID = pcall(self._proxy.LaunchMissile, self._proxy,
                self._uuid, flight.target, MissileId, MissileId, flight.stacks)
            if ok and success and missileUUID and missileUUID > 0 then
                self._flights[missileUUID] = flight
                local missile = self._proxy.Level:GetActor(missileUUID)
                if missile then self:RestrictCollision(missile, flight.target) end
            end
        end
    end
    if self._fullChainRequest then
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, FullChainRequest, self._fullChainRequest)
        self._fullChainRequest = nil
    end
    for _, target in ipairs(self._proxy:GetNpcList()) do
        local npc = self._proxy.Level:GetActor(target)
        if npc then
            local buffs = npc.BuffComponent:GetBuffTable():Copy()
            for index = 0, buffs.Count - 1 do
                local mark = buffs[index]
                if State.IsOwnBuff(mark, target, self._uuid, MarkId) then
                    self:ProcessHitEffect(target, mark.Id)
                    self:ProcessMark(target, mark.Id)
                end
            end
        end
    end
end

function Buff:Terminate()
    self._ending = true
    self._hitEffectRequests = false
    for missileUUID, flight in pairs(self._flights or {}) do
        self:Finish(flight)
        if self._proxy:CheckActorExist(missileUUID) then self._proxy:DestroyMissileByUUID(missileUUID) end
    end
    self._flights = {}
    self._processed = {}
    self._partDetonations = {}
    if self._proxy:CheckActorExist(self._uuid) then
        self._proxy:UnregisterBBSync(XVarDomain.Npc, self._uuid, FullChainRequest)
    end
    Base.Terminate(self)
end

return Buff