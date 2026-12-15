--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------

local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript1052936 : XBuffBase
---@field _reflectTraceCount number
---@field _shieldTargets table<number, boolean>
---@field _pendingHits table<number, table[]>
---@field _nextReflectTime table<number, number>
---@field _damageListenerTargets table<number, boolean>
---@field _shieldSyncKeys table<number, number>
---@field _pendingShieldRecovery boolean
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
local ARMOR_ALT_SKILL_ACTION_ID = 1052074
local REFLECT_MAGIC_ID = 1052937
local REFLECT_INTERVAL = 1
local EMPTY_HITS = {}
-- 持有者Npc域内按目标UUID分配通道；Int保存本次天赋Buff资格，Float保存反伤冷却截止时间。
local SHIELD_SYNC_KEY_BASE = 1500000000
local MAX_BB_KEY = 2147483647

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XBuffScript1052936:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:ResetRuntimeState()
    self._pendingShieldRecovery = isGainControl
    -- 本人可能在恢复扫描前被击破护盾，先监听伤害前事件保留这次受击。
    self:SetDamageListener(self._uuid, true)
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
    -- 必须是本天赋持有者通过极限技动作实际生成的护盾；不读取当前动作，避免延迟命中误判。
    self:SetShieldQualification(targetId, false)
    if launcherId == self._uuid and value > 0 and (skillActionId == ARMOR_SKILL_ACTION_ID or skillActionId == ARMOR_ALT_SKILL_ACTION_ID) then
        local template = self._proxy:GetNpcTemplate(self._uuid)
        if template and template.Id == 1052 then
            self:SetShieldQualification(targetId, true)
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
        self:SetShieldQualification(npcUUID, false)
        -- 破盾会先移除 Buff，再派发护盾受伤事件；保留本次受伤快照。
    end
end

---@param args BeforeDamageCalcEventArgs
function XBuffScript1052936:BeforeDamageCalc(args)
    Base.BeforeDamageCalc(self, args)
    if not self._shieldTargets[args.Target] then
        self:RestoreShieldTarget(args.Target, false)
    end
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
    if not self._shieldTargets[targetId] then
        -- 远端破盾的最后一次扣盾事件先于Buff移除到达，此时护盾总量已可能为0。
        -- 首次扫描失败或受盾队友重连时，按这次实际扣盾重新核对来源。
        self:RestoreShieldTarget(targetId, true)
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
    local syncKey = self._shieldSyncKeys[targetId]
    if syncKey then
        self._proxy:SetBBFloat(1, self._uuid, syncKey, self._nextReflectTime[targetId])
    end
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
    if self._pendingShieldRecovery then
        self:RestoreShieldTargets()
        self._pendingShieldRecovery = false
    end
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

function XBuffScript1052936:CancelControl()
    self._pendingShieldRecovery = false
    self:ResetRuntimeState()
    Base.CancelControl(self)
end

function XBuffScript1052936:Terminate()
    if self._pendingShieldRecovery then
        -- 天赋可能在恢复首帧之前被移除，仍须清理快照中的资格和冷却。
        local targets = self._proxy:GetNpcList()
        for _, targetId in ipairs(targets) do
            local syncKey = self:GetShieldSyncKey(targetId)
            if syncKey ~= 0 then
                self:ClearShieldSyncRecord(syncKey)
            end
        end
    end
    self._pendingShieldRecovery = false
    if self._shieldSyncKeys then
        for _, syncKey in pairs(self._shieldSyncKeys) do
            self:ClearShieldSyncRecord(syncKey)
        end
    end
    self:ResetRuntimeState()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XBuffScript1052936:ResetRuntimeState()
    self:ClearDamageListeners()
    self._shieldTargets = self._shieldTargets or {}
    for key in pairs(self._shieldTargets) do
        self._shieldTargets[key] = nil
    end
    self._pendingHits = self._pendingHits or {}
    for _, hits in pairs(self._pendingHits) do
        for index = #hits, 1, -1 do
            hits[index] = nil
        end
    end
    self._nextReflectTime = self._nextReflectTime or {}
    for key in pairs(self._nextReflectTime) do
        self._nextReflectTime[key] = nil
    end
    self._shieldSyncKeys = self._shieldSyncKeys or {}
    for key in pairs(self._shieldSyncKeys) do
        self._shieldSyncKeys[key] = nil
    end
end

---@param targetId number
---@return number
function XBuffScript1052936:GetShieldSyncKey(targetId)
    local syncKey = SHIELD_SYNC_KEY_BASE + targetId
    if targetId <= 0 or syncKey > MAX_BB_KEY then
        XLog.Error("1052936护盾同步通道超出int范围，目标UUID：" .. tostring(targetId))
        return 0
    end
    return syncKey
end

---@param syncKey number
function XBuffScript1052936:ClearShieldSyncRecord(syncKey)
    local hasSession, session = self._proxy:TryGetBBInt(1, self._uuid, syncKey)
    if hasSession and (session == self._buffUUID or session == -self._buffUUID) then
        self._proxy:SetBBInt(1, self._uuid, syncKey, 0)
        self._proxy:SetBBFloat(1, self._uuid, syncKey, 0)
    end
end

---@param targetId number
---@param syncKey number
function XBuffScript1052936:TrackShieldTarget(targetId, syncKey)
    if not self._shieldSyncKeys[targetId] then
        self._proxy:RegisterBBSync(1, self._uuid, syncKey)
        self._shieldSyncKeys[targetId] = syncKey
    end
    local hasSession, session = self._proxy:TryGetBBInt(1, self._uuid, syncKey)
    if not hasSession or session == self._buffUUID or session == -self._buffUUID then
        local hasCooldown, nextTime = self._proxy:TryGetBBFloat(1, self._uuid, syncKey)
        if hasCooldown and nextTime > (self._nextReflectTime[targetId] or 0) then
            self._nextReflectTime[targetId] = nextTime
        end
    else
        -- 旧天赋实例的记录不能供新天赋复用。
        self._nextReflectTime[targetId] = 0
        self._proxy:SetBBFloat(1, self._uuid, syncKey, 0)
    end
end

---@param targetId number
---@param enabled boolean
function XBuffScript1052936:SetShieldQualification(targetId, enabled)
    local syncKey = self:GetShieldSyncKey(targetId)
    if enabled then
        if syncKey ~= 0 then
            self:TrackShieldTarget(targetId, syncKey)
            self._proxy:SetBBInt(1, self._uuid, syncKey, self._buffUUID)
        end
        self._shieldTargets[targetId] = true
    else
        self._shieldTargets[targetId] = nil
        if syncKey ~= 0 then
            local hasSession, session = self._proxy:TryGetBBInt(1, self._uuid, syncKey)
            if hasSession and session == self._buffUUID then
                self:TrackShieldTarget(targetId, syncKey)
                -- 负实例Id表示资格失效，仍保留该受盾者的冷却；补盾不能重置1秒间隔。
                self._proxy:SetBBInt(1, self._uuid, syncKey, -self._buffUUID)
            end
        end
    end
    self:SetDamageListener(targetId, enabled)
end

---@param targetId number
---@param allowEmptyProtector boolean
---@param requireCurrentTalent boolean 缺少资格记录时，护盾不能早于当前天赋实例创建。
---@return boolean
function XBuffScript1052936:HasOwnArmorShield(targetId, allowEmptyProtector, requireCurrentTalent)
    if not self._proxy:CheckNpc(targetId) or not self._proxy:CheckBuffByKind(targetId, ARMOR_BUFF_ID) then
        return false
    end
    local npc = self._proxy.Level:GetActor(targetId)
    if not allowEmptyProtector and npc.ProtectorComponent:GetValueByBuff(ARMOR_BUFF_ID) <= 0 then
        return false
    end
    local talentElapsedTime = -1
    if requireCurrentTalent then
        local owner = self._proxy.Level:GetActor(self._uuid)
        local talentBuffs = owner.BuffComponent:GetBuffTable():Copy()
        for index = 0, talentBuffs.Count - 1 do
            local talentBuff = talentBuffs[index]
            if talentBuff.Id == self._buffUUID and not talentBuff.IsEnd then
                talentElapsedTime = talentBuff.ElapsedTime
                break
            end
        end
        if talentElapsedTime < 0 then
            return false
        end
    end
    -- Copy返回组件复用的缓冲列表，只在本次无副作用的遍历内读取，不缓存到Lua字段。
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff.Template.Id == ARMOR_BUFF_ID and not buff.IsEnd and buff.Caster and buff.Caster.UUID == self._uuid
            and (buff.SkillActionId == ARMOR_SKILL_ACTION_ID or buff.SkillActionId == ARMOR_ALT_SKILL_ACTION_ID) then
            -- 两种Buff均按世界时间计时、离线继续计时且不刷新时长，可用已持续时间排除旧天赋的护盾。
            return not requireCurrentTalent or buff.ElapsedTime <= talentElapsedTime
        end
    end
    return false
end

---@param targetId number
---@param allowEmptyProtector boolean
function XBuffScript1052936:RestoreShieldTarget(targetId, allowEmptyProtector)
    local syncKey = self:GetShieldSyncKey(targetId)
    if syncKey == 0 then
        return
    end
    local hasSession, session = self._proxy:TryGetBBInt(1, self._uuid, syncKey)
    if hasSession and session ~= self._buffUUID then
        if session == -self._buffUUID then
            self:TrackShieldTarget(targetId, syncKey)
        end
        -- 明确失效、已清理或属于其他天赋实例的记录不能通过护盾补回。
        return
    end
    if not self:HasOwnArmorShield(targetId, allowEmptyProtector, not hasSession) then
        -- 快照尚未就绪时不写失效记录，后续实际扣盾仍可重试；真正移除护盾由事件清理。
        return
    end
    self:SetShieldQualification(targetId, true)
end

function XBuffScript1052936:RestoreShieldTargets()
    -- 仅在重获控制权后查询一次完整Npc快照，覆盖队友、后台角色及其他有效受盾者。
    local targets = self._proxy:GetNpcList()
    for _, targetId in ipairs(targets) do
        self:RestoreShieldTarget(targetId, false)
    end
end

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
