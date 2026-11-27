--v1
local Base = require("Buff/BuffBase/XBuffBase")
local State = require("Character/Char_1059").XAnbiMarkState

---@class XBuffScript10590027 : XBuffBase
---@field _hitEffectParts table<integer, integer> 待同步的命中特效部位队列
---@field _hitEffectHead integer 待同步队列的读位置
---@field _hitEffectTail integer 待同步队列的写位置
local XBuffScript10590027 = XDlcScriptManager.RegBuffScript(10590027, "XBuffScript10590027", Base)


local CoreId, CapId, ProbabilityId = 10599900, 10599901, 10599902
local ProbabilityBonuses = { [0] = 0, 3000, 4000, 5000, 6000, 7000 }
local MarkId, CounterId, BonusId, DetonateId, SignalId = 10590027, 10590028, 10590029, 10590030, 10590031
local TalentEvent = 10599990
-- 字段是实例通道内的偏移，不是效果ID；目标Npc＋印记实例隔离请求与回执。
local Request, Stacks, BatchKind, BatchOwner, BatchAction, BatchId, Receipt =
    State.Request, State.Stacks, State.BatchKind, State.BatchOwner, State.BatchAction, State.BatchId, State.Receipt
local ReceiptMark, FullChainRequest = State.ReceiptMark, State.FullChainRequest
local PartCoefficientId = 10599943
local HIT_EFFECT_REQUEST = State.HitEffectRequest
local HIT_EFFECT_PART = State.HitEffectPart
local HIT_EFFECT_RECEIPT = State.HitEffectReceipt

-- 原表系数Buff每个部位两档：原系数1、0.8；具体覆盖值只读原表Magic参数。
function XBuffScript10590027:GetPartCoefficientLevel(npc, part)
    local config = CS.StatusSyncFight.XPartConfig.GetRelinkPartDestructionAttributeTable(npc.Template.Id, part.PartId)
    local comp = part.BreakComponent
    if not config or not comp or not comp.IsValid then return end
    local base, offset = config.DestructionCoe
    if math.abs(base - 1) < 0.00001 then offset = 0
    elseif math.abs(base - 0.8) < 0.00001 then offset = 1
    else return end
    local magic = CS.StatusSyncFight.XMagicManager.GetMagic(PartCoefficientId * 100)
    local params = magic and magic.Params
    if not params then return end
    for index = 0, params.Length - 2, 2 do
        if params[index] and params[index].v1 == part.PartId then return index + offset + 1 end
    end
end

function XBuffScript10590027:ClearPartCoefficientBuffs(force)
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return end
    local ids, newerMark = {}, false
    -- XDictionary枚举器返回Buff本身，不是KeyValuePair；使用快照并在遍历结束后移除。
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff and buff.Template and ((buff.Caster and buff.Caster.UUID == self._casterUUID)
            or (buff.Template.Id == PartCoefficientId
                and State.ReadInt(self._proxy, self._uuid, buff.Id, State.PartCoefficientOwner) == self._casterUUID)) then
            if buff.Template.Id == MarkId and buff.Id ~= self._buffUUID and not buff.IsEnd then newerMark = true end
            if buff.Template.Id == PartCoefficientId then ids[#ids + 1] = buff.Id end
        end
    end
    -- 被替换的旧印记迟到清理，不能移除新印记接管的系数Buff。
    if newerMark and not force and self:GetTalentLevel(10599914, 1) > 0 then return end
    for _, id in ipairs(ids) do
        State.Clear(self._proxy, self._uuid, id, State.PartCoefficientOwner, State.PartCoefficientOwner)
        npc.BuffComponent:TryRemoveBuff(id, CS.StatusSyncFight.EBuffEndType.RemoveByKind)
    end
end

function XBuffScript10590027:SyncPartCoefficientBuffs()
    if not self:CanSettle() or self:GetTalentLevel(10599914, 1) == 0 then
        self:ClearPartCoefficientBuffs()
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local caster = self._proxy.Level:GetActor(self._casterUUID)
    local found, mark = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found or mark.IsEnd or not npc.PartComponent or not npc.PartComponent.Parts then return end
    local existing = {}
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff and buff.Template and buff.Template.Id == PartCoefficientId and not buff.IsEnd and buff.TargetPart
            and buff.Caster and buff.Caster.UUID == self._casterUUID then
            existing[buff.TargetPart.PartId] = true
        end
    end
    XTool.LoopMap(npc.PartComponent.Parts, function(_, part)
        if not existing[part.PartId] then
            local level = self:GetPartCoefficientLevel(npc, part)
            if level then
                -- 敌人控制端原生添加并广播；Buff结束由XSetPartDestructionCoeRelink恢复原系数。
                npc.BuffComponent:DoTryAddBuff(PartCoefficientId, level, part, caster,
                    mark.SkillActionId, mark.SkillActionCastId)
            end
        end
    end)
end

function XBuffScript10590027:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._removed = false
    self._settling = false
    self._pendingEvents = self._pendingEvents or {}
    self._hitEffectParts = self._hitEffectParts or {}
    self._hitEffectHead = self._hitEffectHead or 1
    self._hitEffectTail = self._hitEffectTail or 0
    self._detonateQueued = self._detonateQueued or false
    self._createTimer = not isGainControl
    self._timerEnded = false
    for field = Request, State.LastField do
        self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, State.Key(self._buffUUID, field))
    end
    for field = HIT_EFFECT_REQUEST, HIT_EFFECT_RECEIPT do
        self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, State.Key(self._buffUUID, field))
    end
    self._timerUUID = self:ReadState(State.Timer)
    if self:ReadState(Request) == self._buffUUID then self._detonateQueued = true end
    self._lastFullChainRequest = self:ReadState(State.FullChainSeen)
    if not isGainControl and self._proxy:CheckActorExist(self._casterUUID) then
        local found, value = self._proxy:TryGetBBInt(XVarDomain.Npc, self._casterUUID, FullChainRequest)
        self._lastFullChainRequest = found and value or 0
        self:WriteState(State.FullChainSeen, self._lastFullChainRequest)
    end
    -- 新印记入表后的AddBuff事件创建计时Buff；重获控制只接管原计时，不重新起算。
end

function XBuffScript10590027:ReadState(field)
    return State.ReadInt(self._proxy, self._uuid, self._buffUUID, field)
end

function XBuffScript10590027:WriteState(field, value)
    State.WriteInt(self._proxy, self._uuid, self._buffUUID, field, value)
end

-- 命中特效独立排队；一次只发布一个部位，回执到达前不覆盖快照。
function XBuffScript10590027:PublishHitEffect()
    if self._hitEffectHead > self._hitEffectTail or not self:CanSettle() then
        return
    end
    local request = self:ReadState(HIT_EFFECT_REQUEST)
    if request > self:ReadState(HIT_EFFECT_RECEIPT) then
        return
    end
    local head = self._hitEffectHead
    local partId = self._hitEffectParts[head]
    self._hitEffectParts[head] = nil
    self._hitEffectHead = head + 1
    if self._hitEffectHead > self._hitEffectTail then
        self._hitEffectHead = 1
        self._hitEffectTail = 0
    end
    self:WriteState(HIT_EFFECT_PART, partId)
    self:WriteState(HIT_EFFECT_REQUEST, request + 1)
end

function XBuffScript10590027:ClearHitEffects()
    for index = self._hitEffectHead, self._hitEffectTail do
        self._hitEffectParts[index] = nil
    end
    self._hitEffectHead = 1
    self._hitEffectTail = 0
    if self._proxy:CheckActorExist(self._uuid) then
        State.Clear(self._proxy, self._uuid, self._buffUUID, HIT_EFFECT_REQUEST, HIT_EFFECT_RECEIPT)
    end
end

function XBuffScript10590027:RemoveOwnMark()
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return end
    local found, mark = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if found and mark and mark.Template and mark.Template.Id == MarkId and mark.Npc
        and mark.Npc.UUID == self._uuid and (not mark.Caster or mark.Caster.UUID == self._casterUUID) then
        npc.BuffComponent:TryRemoveBuff(self._buffUUID, CS.StatusSyncFight.EBuffEndType.RemoveByKind)
    end
end

function XBuffScript10590027:ClearOwnCountersAndTimer()
    -- 旧印记的迟到回调不能清除同来源的新印记；其他暗比的状态始终不参与。
    if State.FindOwnBuff(self._proxy, self._uuid, self._casterUUID, MarkId, self._buffUUID) then return end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return end
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    local ids = {}
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if State.OwnsCounter(self._proxy, self._uuid, self._casterUUID, buff)
            or (buff and buff.Id == self._timerUUID and buff.Template
                and buff.Template.Id >= State.FirstTimerId and buff.Template.Id <= State.LastTimerId) then
            ids[#ids + 1] = buff.Id
        end
    end
    for _, id in ipairs(ids) do
        local found, buff = npc.BuffComponent:GetBuffTable():TryGetValue(id)
        if found and buff and buff.Template then
            if buff.Template.Id == CounterId then
                State.Clear(self._proxy, self._uuid, buff.Id, State.CounterOwner, State.CounterOwner)
            end
            npc.BuffComponent:TryRemoveBuff(id, CS.StatusSyncFight.EBuffEndType.RemoveByKind)
        end
    end
end

function XBuffScript10590027:PublishDetonation(pending)
    local kind, owner, action, id = 4, self._uuid, 0, self._buffUUID
    local signal = pending.key:match("^signal:(%d+)$")
    local cast = pending.key:match("^fc:(%-?%d+)$")
    if signal then kind, owner, id = 1, self._casterUUID, tonumber(signal)
    elseif cast then kind, owner, id = 2, self._casterUUID, tonumber(cast)
    else
        local attacker, sourceAction, sourceCast = pending.key:match("^part:(%d+):(%d+):(%d+)$")
        if attacker then kind, owner, action, id = 3, tonumber(attacker), tonumber(sourceAction), tonumber(sourceCast) end
    end
    self:WriteState(Stacks, pending.stacks)
    self:WriteState(BatchKind, kind)
    self:WriteState(BatchOwner, owner)
    self:WriteState(BatchAction, action)
    self:WriteState(BatchId, id)
    self:WriteState(ReceiptMark, 0)
    self:WriteState(Receipt, 0)
    -- 请求实例最后写入，避免发射者读到未完成的快照。
    self:WriteState(Request, self._buffUUID)
end

function XBuffScript10590027:ClearDetonationRequest()
    if not self._proxy:CheckActorExist(self._uuid) then return end
    if self:ReadState(Request) == self._buffUUID then
        self:WriteState(Request, 0)
    end
    State.Clear(self._proxy, self._uuid, self._buffUUID)
end

function XBuffScript10590027:SyncMarkTimer()
    if self._removed then return false end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return false end
    local found, mark = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found or not mark or not mark.Template or mark.Template.Id ~= MarkId then return false end
    if not mark.Caster or not self._proxy:CheckActorExist(self._casterUUID) then
        self:RemoveOwnMark()
        return false
    end
    if not State.IsOwnBuff(mark, self._uuid, self._casterUUID, MarkId) then return false end
    if self._timerUUID == 0 then
        self._timerUUID = self:ReadState(State.Timer)
        if self._timerUUID == 0 then
            -- 接管时允许从原生Buff恢复关联，但不能重新添加并重置剩余时间。
            local buffs = npc.BuffComponent:GetBuffTable():Copy()
            for index = 0, buffs.Count - 1 do
                local timer = buffs[index]
                if timer and timer.Template and timer.Template.Id >= State.FirstTimerId
                    and timer.Template.Id <= State.LastTimerId
                    and State.IsOwnBuff(timer, self._uuid, self._casterUUID, timer.Template.Id) then
                    self._timerUUID = timer.Id
                    break
                end
            end
        end
        if self._timerUUID == 0 and self._createTimer then
            local caster = self._proxy.Level:GetActor(self._casterUUID)
            if caster and self:CanSettle() then
                -- Duration由六档原表Buff承担，不调用全模板改时长接口。
                local timerId = State.FirstTimerId + self:GetTalentLevel(10599912, 5)
                self._timerUUID = npc.BuffComponent:DoTryAddBuff(timerId, 1, nil, caster,
                    mark.SkillActionId, mark.SkillActionCastId)
                if self._timerUUID == 0 then XLog.Error("[暗比印记] 创建独立计时Buff失败，请确认已导出10599958-10599963") end
            end
        end
        self._createTimer = false
        if self._timerUUID > 0 then self:WriteState(State.Timer, self._timerUUID) end
    end
    local hasTimer, timer = npc.BuffComponent:GetBuffTable():TryGetValue(self._timerUUID)
    if self._timerEnded or not hasTimer or not timer or timer.IsEnd or not timer.Caster
        or timer.Caster.UUID ~= self._casterUUID or not timer.Template
        or timer.Template.Id < State.FirstTimerId or timer.Template.Id > State.LastTimerId then
        self:RemoveOwnMark()
        return false
    end
    return true
end

function XBuffScript10590027:GetTalentLevel(id, maximum)
    local exists, level = self._proxy:TryQueryBuffLevel(self._casterUUID, id)
    return exists and math.max(0, math.min(maximum, math.floor(level or 0))) or 0
end

function XBuffScript10590027:GetValues()
    if self:GetTalentLevel(CoreId, 1) == 0 then
        return 50, 3000
    end
    -- 保留基础30%，天赋按等级额外增加30/40/50/60/70个百分点。
    return 50 + 10 * self:GetTalentLevel(CapId, 5), 3000 + ProbabilityBonuses[self:GetTalentLevel(ProbabilityId, 5)]
end

function XBuffScript10590027:CanSettle()
    return not self._removed and self._casterUUID ~= 0
        and self._proxy:CheckActorExist(self._casterUUID) and self._proxy:CheckActorExist(self._uuid)
        and not self._proxy:IsNpcDead(self._casterUUID) and not self._proxy:IsNpcDead(self._uuid)
        and not self._proxy:CompareNpcCamp(self._casterUUID, self._uuid)
end

function XBuffScript10590027:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage,
        elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage,
        elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    if launcherId ~= self._casterUUID or targetId ~= self._uuid or self._settling or self._detonateQueued
        or magicId == BonusId or magicId == DetonateId or not self:CanSettle() then
        return
    end
    local cap, probability = self:GetValues()
    if self._proxy:Random(1, 10000) > probability then
        return
    end
    -- 世界事件没有Buff占用保护；伤害及主动移除统一在Update中结算。
    self._pendingEvents[#self._pendingEvents + 1] = { cap = cap, partId = partId }
end

function XBuffScript10590027:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if buffId == CounterId and npcUUID == self._uuid and casterNpcUUID == self._casterUUID then
        State.RecordCounter(self._proxy, self._uuid, self._casterUUID, buffUUID)
    end
    if buffId == PartCoefficientId and npcUUID == self._uuid and casterNpcUUID == self._casterUUID then
        self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, State.Key(buffUUID, State.PartCoefficientOwner))
        State.WriteInt(self._proxy, self._uuid, buffUUID, State.PartCoefficientOwner, self._casterUUID)
    end
    if buffId == MarkId and npcUUID == self._uuid and buffUUID == self._buffUUID
        and casterNpcUUID == self._casterUUID then
        self:SyncMarkTimer()
        self:SyncPartCoefficientBuffs()
    elseif buffId == 10599914 and npcUUID == self._casterUUID then
        self:SyncPartCoefficientBuffs()
    end
    -- 信号在施加者身上，只有该施加者的印记结算；角色侧不再重复遍历引爆。
    if buffId ~= SignalId or npcUUID ~= self._casterUUID or casterNpcUUID ~= self._casterUUID
        or self._settling or self._detonateQueued
        or not self:CanSettle() then
        return
    end
    self:QueueDetonation("signal:" .. tostring(buffUUID), false)
end

function XBuffScript10590027:QueueDetonation(key, full)
    if self._detonateQueued or not self:CanSettle() then return end
    local cap = self:GetValues()
    local stacks = State.CountOwnStacks(self._proxy, self._uuid, self._casterUUID)
    -- 纳入信号之前已概率成功、尚待Update发放的计数，保持同帧先命中后引爆的顺序。
    for _, pending in ipairs(self._pendingEvents) do
        if pending.cap and stacks < pending.cap then
            stacks = stacks + 1
        end
    end
    self._detonateQueued = true
    self._pendingEvents[#self._pendingEvents + 1] = { detonate = true,
        stacks = full and cap or math.min(cap, stacks), key = key }
end

function XBuffScript10590027:HandleLuaEvent(eventType, e)
    Base.HandleLuaEvent(self, eventType, e)
    if eventType == TalentEvent and e and e.kind == "detonate" and e.owner == self._casterUUID
        and e.key and self:GetTalentLevel(10599909, 1) > 0
        and self:GetTalentLevel(10599910, 5) > 0 then
        self:QueueDetonation(e.key, e.full)
    end
end

function XBuffScript10590027:ChangeDamageBeforeCalc(e)
    Base.ChangeDamageBeforeCalc(self, e)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._casterUUID = self._proxy:GetSelfBuffCasterNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    if self._buffId ~= MarkId or not e or e.Target ~= self._uuid or not self:CanSettle() then return end
    if e.Launcher == self._casterUUID and self:GetTalentLevel(10599911, 1) > 0 then
        -- 印记只提供资格；增伤统一修改施加者本次攻击乘区，不给目标常驻属性。
        self._proxy:ApplyMagic(self._casterUUID, self._casterUUID, 10599939, 1, e.ContextId, 1)
    end
end

function XBuffScript10590027:Update(dt)
    Base.Update(self, dt)
    -- 引擎逐帧调用Update；只恢复上一轮异常遗留的标记，不重放已取出的结算队列。
    self._settling = false
    if not self:SyncMarkTimer() then return end
    self:SyncPartCoefficientBuffs()
    self:PublishHitEffect()
    if self:CanSettle() then
        local exists, value = self._proxy:TryGetBBInt(XVarDomain.Npc, self._casterUUID, FullChainRequest)
        if exists and value ~= self._lastFullChainRequest then
            self._lastFullChainRequest = value
            self:WriteState(State.FullChainSeen, value)
            if self:GetTalentLevel(10599909, 1) > 0 and self:GetTalentLevel(10599910, 5) > 0 then
                self:QueueDetonation("fc:" .. tostring(value - 1), true)
            end
        end
    end
    if not self._removed and self._detonateQueued then
        if self:ReadState(ReceiptMark) == self._buffUUID and self:ReadState(Receipt) == -1 then
            self:RemoveOwnMark()
            return
        end
    end
    if self._removed or #self._pendingEvents == 0 then
        return
    end
    local pendingEvents = self._pendingEvents
    self._pendingEvents = {}
    self._settling = true
    -- XBuff.UpdateScript使用Occupy保护；即使伤害击杀/移除印记，也在代理调用结束后回收。
    for _, pending in ipairs(pendingEvents) do
        if pending.detonate then
            if pending.stacks > 0 and self:CanSettle() then
                self:PublishDetonation(pending)
            elseif not self._removed and self._proxy:CheckActorExist(self._uuid) then
                -- 零层不发射；有层数则保留印记到命中或原本自然到期，不额外延长。
                self:RemoveOwnMark()
            end
            break
        elseif self:CanSettle() then
            if State.CountOwnStacks(self._proxy, self._uuid, self._casterUUID) < pending.cap then
                self._proxy:ApplyMagic(self._casterUUID, self._uuid, CounterId, 1)
            end
            if self:CanSettle() then
                self._proxy:ApplyMagic(self._casterUUID, self._uuid, BonusId, 1)
            end
            if self:CanSettle() then
                self._hitEffectTail = self._hitEffectTail + 1
                self._hitEffectParts[self._hitEffectTail] = pending.partId or 0
            end
        end
    end
    self._settling = false
    self:PublishHitEffect()
end

--region EventCallBack
function XBuffScript10590027:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    --XLog.Warning("注册伤害事件")
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage) --注册伤害事件
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) 
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff) 
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self:RegisterLuaEvent(TalentEvent)
end


function XBuffScript10590027:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self,casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if buffId == CounterId and npcUUID == self._uuid
        and State.ReadInt(self._proxy, self._uuid, buffUUID, State.CounterOwner) == self._casterUUID then
        State.Clear(self._proxy, self._uuid, buffUUID, State.CounterOwner, State.CounterOwner)
    end
    if buffId == PartCoefficientId and npcUUID == self._uuid
        and State.ReadInt(self._proxy, self._uuid, buffUUID, State.PartCoefficientOwner) == self._casterUUID then
        State.Clear(self._proxy, self._uuid, buffUUID, State.PartCoefficientOwner, State.PartCoefficientOwner)
    end
    if npcUUID == self._uuid and casterNpcUUID == self._casterUUID and buffUUID == self._timerUUID
        and buffId >= State.FirstTimerId and buffId <= State.LastTimerId then
        -- 世界事件内只标记；在Update占用保护内结束印记，避免回调重入回收脚本。
        self._timerEnded = true
    end
    if npcUUID == self._casterUUID and buffId == 10599914 then self:ClearPartCoefficientBuffs(true) end
    if casterNpcUUID ~= self._casterUUID or npcUUID ~= self._uuid or buffUUID ~= self._buffUUID then
        return
    end
    if buffId == MarkId then
        self._removed = true
        self._pendingEvents = {}
        self:ClearHitEffects()
        self:ClearPartCoefficientBuffs()
        self:ClearDetonationRequest()
        self:ClearOwnCountersAndTimer()
    end
end

--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript10590027:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript10590027:Terminate()
    self._removed = true
    self._settling = false
    self._pendingEvents = {}
    self:ClearHitEffects()
    self:ClearOwnCountersAndTimer()
    self:ClearPartCoefficientBuffs()
    self:ClearDetonationRequest()
    Base.Terminate(self)
end

return XBuffScript10590027
