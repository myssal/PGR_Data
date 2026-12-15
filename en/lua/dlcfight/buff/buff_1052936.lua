--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------

local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript1052936 : XBuffBase
---@field _reflectTraceCount number
---@field _shieldTargets table<number, boolean>
---@field _pendingHits table<number, table[]>
---@field _nextReflectTime table<number, number>
---@field _damageListenerTargets table<number, boolean>
local XBuffScript1052936 = XDlcScriptManager.RegBuffScript(1052936, "XBuffScript1052936", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local pairs = pairs
local ipairs = ipairs
local remove = table.remove
local min = math.min
local tostring = tostring
local Warning = XLog.Warning
local IsDebug = XMain.IsDebug
local NpcAddProtector = EWorldEvent.NpcAddProtector
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcDamage = EWorldEvent.NpcDamage
local NpcHurtProtector = EWorldEvent.NpcHurtProtector
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local ARMOR_BUFF_ID = 105294
local ARMOR_SHIELD_MAGIC_ID = 10529400
local ARMOR_SKILL_ACTION_ID = 1052068
local REFLECT_MAGIC_ID = 1052937
local REFLECT_INTERVAL = 1
local EMPTY_HITS = {}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XBuffScript1052936:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:ClearDamageListeners()
    self._shieldTargets = self._shieldTargets or {}
    for key in pairs(self._shieldTargets) do
        self._shieldTargets[key] = nil
    end
    self._pendingHits = self._pendingHits or {}
    for key in pairs(self._pendingHits) do
        self._pendingHits[key] = nil
    end
    self._nextReflectTime = self._nextReflectTime or {}
    for key in pairs(self._nextReflectTime) do
        self._nextReflectTime[key] = nil
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param launcherId number
---@param targetId number
---@param value number
---@param magicId number
---@param skillActionId number
function XBuffScript1052936:OnArmorShieldAdded(launcherId, targetId, value, magicId, skillActionId)
    if magicId ~= ARMOR_SHIELD_MAGIC_ID then
        return
    end
    if IsDebug and (self._reflectTraceCount or 0) < 24 then
        self._reflectTraceCount = (self._reflectTraceCount or 0) + 1
        Warning("[1052936反伤] " .. "护盾创建" .. " owner=" .. tostring(self._uuid) .. " " .. "caster=" .. tostring(launcherId) .. " target=" .. tostring(targetId) .. " action=" .. tostring(skillActionId) .. " value=" .. tostring(value))
    end
    -- 必须是本天赋持有者通过 105268 实际生成的护盾；不读取当前动作，避免延迟命中误判。
    self._shieldTargets[targetId] = nil
    self:SetDamageListener(targetId, false)
    if launcherId == self._uuid and value > 0 and skillActionId == ARMOR_SKILL_ACTION_ID then
        local template = self._proxy:GetNpcTemplate(self._uuid)
        if template and template.Id == 1052 then
            self._shieldTargets[targetId] = true
            self:SetDamageListener(targetId, true)
            if IsDebug and (self._reflectTraceCount or 0) < 24 then
                self._reflectTraceCount = (self._reflectTraceCount or 0) + 1
                Warning("[1052936反伤] " .. "获得资格" .. " owner=" .. tostring(self._uuid) .. " " .. "target=" .. tostring(targetId))
            end
        end
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XBuffScript1052936:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if buffId == ARMOR_BUFF_ID and casterNpcUUID == self._uuid then
        self._shieldTargets[npcUUID] = nil
        self:SetDamageListener(npcUUID, false)
        -- 破盾会先移除 Buff，再派发护盾受伤事件；保留本次受伤快照。
    end
end

---@param args BeforeDamageCalcEventArgs
function XBuffScript1052936:BeforeDamageCalc(args)
    Base.BeforeDamageCalc(self, args)
    if not self._shieldTargets[args.Target]
        or args.Id == REFLECT_MAGIC_ID
        or args.Launcher == args.Target
        or not self._proxy:CheckNpc(args.Launcher)
        or not self._proxy:CheckBuffByKind(args.Target, ARMOR_BUFF_ID)
        or self._proxy:CompareNpcCamp(args.Launcher, args.Target) then
        return
    end
    local hits = self._pendingHits[args.Target] or {}
    self._pendingHits[args.Target] = hits
    -- 同一伤害上下文可能分别向攻击者和受击者派发，不能重复记录。
    for _, hit in ipairs(hits) do
        if hit.ContextId == args.ContextId then
            return
        end
    end
    hits[#hits + 1] = {
        ContextId = args.ContextId,
        Attacker = args.Launcher,
        MagicId = args.Id,
        Time = self._proxy:GetFightTime(),
    }
    if IsDebug and (self._reflectTraceCount or 0) < 24 then
        self._reflectTraceCount = (self._reflectTraceCount or 0) + 1
        Warning("[1052936反伤] " .. "记录受击" .. " owner=" .. tostring(self._uuid) .. " " .. "target=" .. tostring(args.Target) .. " Attacker=" .. tostring(args.Launcher) .. " context=" .. tostring(args.ContextId))
    end
end

---@param launcherId number
---@param targetId number
---@param value number
---@param totalValue number
function XBuffScript1052936:XNpcHurtProtectorArgs(launcherId, targetId, value, totalValue)
    Base.XNpcHurtProtectorArgs(self, launcherId, targetId, value, totalValue)
    if value >= 0 then
        return
    end
    local hits = self._pendingHits[targetId] or EMPTY_HITS
    local now = self._proxy:GetFightTime()
    if IsDebug and (self._reflectTraceCount or 0) < 24 then
        self._reflectTraceCount = (self._reflectTraceCount or 0) + 1
        Warning("[1052936反伤] " .. "护盾扣减" .. " owner=" .. tostring(self._uuid) .. " " .. "target=" .. tostring(targetId) .. " Attacker=" .. tostring(launcherId) .. " delta=" .. tostring(value) .. " pending=" .. tostring(#hits))
    end
    for i = #hits, 1, -1 do
        if hits[i].Attacker == launcherId and not hits[i].ShieldWasHurt and now - hits[i].Time <= 1 then
            hits[i].ShieldWasHurt = true
            return
        end
    end
    -- 远端队友的伤害前事件只在其主控端派发，本端用已同步的实际扣盾事件补记。
    -- 必须仍有本人的极限技护盾资格；普通受伤、其他来源护盾不补记。
    -- 本地主控破盾时 Buff 先移除，依靠上面的伤害前快照；镜像端先收到扣盾再移除 Buff。
    if not self._shieldTargets[targetId] or launcherId == targetId
        or not self._proxy:CheckNpc(launcherId)
        or not self._proxy:CheckBuffByKind(targetId, ARMOR_BUFF_ID)
        or self._proxy:CompareNpcCamp(launcherId, targetId) then
        return
    end
    if hits == EMPTY_HITS then
        hits = {}
        self._pendingHits[targetId] = hits
    end
    -- 补记独立保存到后续伤害结算；复用其他受击记录会覆盖尚未配对的攻击者和时间。
    hits[#hits + 1] = { Attacker = launcherId, Time = now, ShieldWasHurt = true }
    if IsDebug and (self._reflectTraceCount or 0) < 24 then
        self._reflectTraceCount = (self._reflectTraceCount or 0) + 1
        Warning("[1052936反伤] 扣盾补记 owner=" .. tostring(self._uuid) .. " target=" .. tostring(targetId) .. " Attacker=" .. tostring(launcherId))
    end
end

---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param physicalDamage number
---@param elementDamage number
---@param elementType number
---@param realDamage number
---@param isCritical boolean
---@param skillActionId number
---@param magicTags table
---@param customValue number
---@param partId number
function XBuffScript1052936:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    if magicId == REFLECT_MAGIC_ID then
        return
    end
    local hits = self._pendingHits[targetId] or EMPTY_HITS
    local now = self._proxy:GetFightTime()
    local hitIndex = 0
    for i = #hits, 1, -1 do
        -- 扣盾事件没有 MagicId；补记只与同目标、同攻击者随后到达的伤害结算配对。
        if hits[i].Attacker == launcherId and (hits[i].MagicId == nil or hits[i].MagicId == magicId) and now - hits[i].Time <= 1 then
            hitIndex = i
            break
        end
    end
    local hit = hitIndex > 0 and remove(hits, hitIndex) or nil
    if not hit or not hit.ShieldWasHurt then
        if self._shieldTargets[targetId] or hit then
            if IsDebug and (self._reflectTraceCount or 0) < 24 then
                self._reflectTraceCount = (self._reflectTraceCount or 0) + 1
                Warning("[1052936反伤] " .. "未满足反伤" .. " owner=" .. tostring(self._uuid) .. " " .. "target=" .. tostring(targetId) .. " hit=" .. tostring(hit ~= nil) .. " shieldHurt=" .. tostring(hit and hit.ShieldWasHurt))
            end
        end
        return
    end
    if now < (self._nextReflectTime[targetId] or 0) or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckNpc(launcherId) or self._proxy:IsNpcDead(launcherId) then
        return
    end
    local level = self._proxy:GetBuffLevel() or 0
    if level < 1 then
        return
    end
    -- 先占用冷却再造成伤害；每位受盾者独立计时，补盾不重置冷却。
    self._nextReflectTime[targetId] = now + REFLECT_INTERVAL
    if IsDebug and (self._reflectTraceCount or 0) < 24 then
        self._reflectTraceCount = (self._reflectTraceCount or 0) + 1
        Warning("[1052936反伤] " .. "释放反伤" .. " owner=" .. tostring(self._uuid) .. " " .. "target=" .. tostring(launcherId) .. " magic=" .. REFLECT_MAGIC_ID .. " level=" .. tostring(level))
    end
    self._proxy:ApplyMagic(self._uuid, launcherId, REFLECT_MAGIC_ID, min(level, 5), 0, 0)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param eventType number
---@param eventArgs table
function XBuffScript1052936:HandleEvent(eventType, eventArgs)
    if eventType == NpcAddProtector then
        -- 基类的简化回调不传 SkillActionId，直接读取原始事件保留护盾来源。
        self:OnArmorShieldAdded(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.Value, eventArgs.MagicId, eventArgs.SkillActionId)
        return
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---@param dt number
function XBuffScript1052936:Update(dt)
    Base.Update(self, dt)
    local now = self._proxy:GetFightTime()
    for targetId, hits in pairs(self._pendingHits) do
        for i = #hits, 1, -1 do
            if now - hits[i].Time > 1 then
                remove(hits, i)
            end
        end
        -- 每位受盾者保留自己的空列表，下一次受击复用；Buff结束时统一清理。
    end
end

function XBuffScript1052936:Terminate()
    self:ClearDamageListeners()
    self._shieldTargets = self._shieldTargets or {}
    for key in pairs(self._shieldTargets) do
        self._shieldTargets[key] = nil
    end
    self._pendingHits = self._pendingHits or {}
    for key in pairs(self._pendingHits) do
        self._pendingHits[key] = nil
    end
    self._nextReflectTime = self._nextReflectTime or {}
    for key in pairs(self._nextReflectTime) do
        self._nextReflectTime[key] = nil
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XBuffScript1052936:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(NpcAddProtector)
    self._proxy:RegisterEvent(NpcRemoveBuff)
    self._proxy:RegisterEvent(NpcHurtProtector)
    self._proxy:RegisterEvent(NpcDamage)
end

function XBuffScript1052936:ClearDamageListeners()
    self._damageListenerTargets = self._damageListenerTargets or {}
    for targetId in pairs(self._damageListenerTargets) do
        self._proxy:UnregisterEventByTarget(NpcCalcDamageBefore, targetId)
        self._damageListenerTargets[targetId] = nil
    end
end

---@param targetId number
---@param enabled boolean
function XBuffScript1052936:SetDamageListener(targetId, enabled)
    self._damageListenerTargets = self._damageListenerTargets or {}
    if enabled and not self._damageListenerTargets[targetId] then
        -- 伤害前事件只派发至参与伤害的 NPC 个人频道，不会派发到全局频道。
        self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, targetId)
        self._damageListenerTargets[targetId] = true
    elseif not enabled and self._damageListenerTargets[targetId] then
        self._proxy:UnregisterEventByTarget(NpcCalcDamageBefore, targetId)
        self._damageListenerTargets[targetId] = nil
    end
end

return XBuffScript1052936
