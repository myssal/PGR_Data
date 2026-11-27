--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------

local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript10549903 : XBuffBase
---@field _terminated boolean
---@field _initialized boolean
---@field _needsControlRestore boolean 首帧前禁止将形态交接当作新一轮充能
---@field _roundActive boolean
---@field _dragonAction number|false
local XBuffScript10549903 = XDlcScriptManager.RegBuffScript(10549903, "XBuffScript10549903", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local ipairs = ipairs
local min = math.min
local floor = math.floor
local Npc = XVarDomain.Npc
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcChangeDamageBeforeCalc = EWorldEvent.NpcChangeDamageBeforeCalc
local NpcDie = EWorldEvent.NpcDie
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local TALENT_ID = 10549903
local DANCE_ID = 10540001
-- 由Char_1054管理；等待角色补回剑舞标记后再恢复当前充能轮。
local BLADE_DANCE_RESTORE_KEY = 10549989
local CHARGE_ID = 10549923
local READY_ID = 10549924
local DAMAGE_ID = 10549925
local BUTTON_ID = 10549926
local MAX_CHARGE = 100
local READY_BUFF_IDS = { READY_ID, BUTTON_ID }
local CONSUME_BUFF_IDS = { CHARGE_ID, READY_ID, BUTTON_ID }
local CLEAR_BUFF_IDS = { CHARGE_ID, READY_ID, DAMAGE_ID, BUTTON_ID }
local DRAGON_ACTIONS = { [1054012] = true, [1054040] = true }
local DRAGON_DAMAGE = { [10541205] = true, [10541206] = true, [10541207] = true }
local CONSUME_ACTIONS = { [1054008] = true, [1054009] = true, [1054010] = true, [1054011] = true }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XBuffScript10549903:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
    self._initialized = false
    self._needsControlRestore = isGainControl
    self._roundActive = false
    self._dragonAction = false
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param npcUUID number
---@param attribId number
---@param delta number
function XBuffScript10549903:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or self._needsControlRestore or attribId ~= CustomEnergyGroup1 or delta >= 0 or not self:IsValidOwner() then
        return
    end
    self:InitializeRound()
    -- FC充能轮尚未恢复时，首笔耗能也能重新开启累计，不丢掉这次实际消耗。
    self:RefreshReady()
    if not self._roundActive or self._dragonAction or not self._proxy:CheckBuffByKind(self._uuid, DANCE_ID) then
        return
    end
    local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    -- 只统计当前已确认的技能消费动作，不把切形态/死亡清空当消耗。
    if not success or not CONSUME_ACTIONS[actionId] then
        return
    end
    local charge = self._proxy:GetBuffStacks(self._uuid, CHARGE_ID) or 0
    local gain = min(floor(-delta), MAX_CHARGE - charge)
    for i = 1, gain do
        self._proxy:ApplyMagic(self._uuid, self._uuid, CHARGE_ID, 1, 0, 0)
    end
    self:RefreshReady()
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XBuffScript10549903:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or self._needsControlRestore or not self:IsValidOwner() then
        return
    end
    if buffId == TALENT_ID and buffUUID == self._buffUUID then
        self:InitializeRound()
    elseif buffId == DANCE_ID then
        -- 新一轮剑舞从零开始；不能承接上一轮的不足100点充能。
        self:ClearRound()
        self._initialized = true
        self._roundActive = true
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XBuffScript10549903:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and buffId == DANCE_ID and not self._needsControlRestore and not self._dragonAction then
        self:ClearRound()
    end
end

---@param actionId number
---@param launcherId number
---@param targetId number
---@param sceneObjId number
---@param isAbort boolean
function XBuffScript10549903:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId ~= self._uuid or self._needsControlRestore or not DRAGON_ACTIONS[actionId] or not self:IsValidOwner() then
        return
    end
    self:InitializeRound()
    self._dragonAction = actionId
    self._roundActive = false
    local ready = (self._proxy:GetBuffStacks(self._uuid, CHARGE_ID) or 0) >= MAX_CHARGE
    self._proxy:RemoveBuff(self._uuid, DAMAGE_ID)
    if ready then
        self._proxy:ApplyMagic(self._uuid, self._uuid, DAMAGE_ID, 1, 0, 0)
    end
    -- 起手锁定本次强化，消费累计和按钮；FC内结束后重新从零累计下一次强化。
    for _, id in ipairs(CONSUME_BUFF_IDS) do
        self._proxy:RemoveBuff(self._uuid, id)
    end
end

---@param actionId number
---@param launcherId number
---@param targetId number
---@param sceneObjId number
---@param isAbort boolean
function XBuffScript10549903:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and not self._needsControlRestore and self._dragonAction and actionId ~= self._dragonAction then
        self:ClearRound()
        if self:IsValidOwner() then
            self:RefreshReady()
        end
    end
end

---@param actionId number
---@param launcherId number
---@param targetId number
---@param sceneObjId number
---@param isAbort boolean
function XBuffScript10549903:OnNpcExitActionEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and not self._needsControlRestore and DRAGON_ACTIONS[actionId] then
        self:ClearRound()
        if self:IsValidOwner() then
            self:RefreshReady()
        end
    end
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XBuffScript10549903:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if self._buffId ~= TALENT_ID
        or not template
        or template.Id ~= 1054
        or self._proxy:IsNpcDead(self._uuid)
        or (self._proxy:GetBuffLevel() or 0) <= 0
        or not eventArgs
        or eventArgs.Launcher ~= self._uuid
        or eventArgs.Target == self._uuid
        or not DRAGON_ACTIONS[eventArgs.SkillActionId]
        or not DRAGON_DAMAGE[eventArgs.Id]
        or not self._proxy:CheckBuffByKind(self._uuid, DAMAGE_ID) then
        return
    end
    -- 结算端只读取同步强化标记，不重新消费充能；只修改本次伤害加成。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10549962, 1, eventArgs.ContextId, 1)
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XBuffScript10549903:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then
        self._terminated = true
        self:ClearRound()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number
function XBuffScript10549903:Update(dt)
    Base.Update(self, dt)
    if not self:IsValidOwner() then
        return
    end
    if self._needsControlRestore then
        local found, isRestoring = self._proxy:TryGetBBBoolean(Npc, self._uuid, BLADE_DANCE_RESTORE_KEY)
        if found and isRestoring then
            return
        end
        self._needsControlRestore = false
    end
    self:InitializeRound()
    if self._dragonAction and not self._proxy:CheckNpcCurrentAction(self._uuid, self._dragonAction) then
        self:ClearRound()
    elseif not self._dragonAction and not self._proxy:CheckBuffByKind(self._uuid, DANCE_ID) then
        self:ClearRound()
    end
    self:RefreshReady()
end

function XBuffScript10549903:Terminate()
    self._terminated = true
    self:ClearRound()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XBuffScript10549903:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(NpcAddBuff)
    self._proxy:RegisterEvent(NpcRemoveBuff)
    self._proxy:RegisterEvent(NpcCastActionBefore)
    self._proxy:RegisterEvent(NpcCastActionAfter)
    self._proxy:RegisterEvent(NpcExitAction)
    self._proxy:RegisterEventByTarget(NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(NpcDie)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
end

---@return boolean|nil
function XBuffScript10549903:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and not self._proxy:IsNpcDead(self._uuid) and (self._proxy:GetBuffLevel() or 0) > 0
end

function XBuffScript10549903:InitializeRound()
    if self._initialized or self._needsControlRestore or not self:IsValidOwner() then
        return
    end
    self._initialized = true
    local success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if success and DRAGON_ACTIONS[actionId] then
        -- 控制权重获不重发充能或消费资格；本次增伤由同步标记保留。
        self._dragonAction = actionId
        self._roundActive = false
    else
        self._roundActive = self._proxy:CheckBuffByKind(self._uuid, DANCE_ID)
        if not self._roundActive then
            self:ClearRound()
        end
    end
    self:RefreshReady()
end

---@return boolean
function XBuffScript10549903:IsInFullChain()
    -- 使用FC天赋生效标记，避免C#枚举对象与数字比较导致后续累计无法重开。
    return self._proxy:CheckBuffByKind(self._uuid, 10549936)
end

function XBuffScript10549903:RefreshReady()
    -- FC登龙不退出剑舞，结束后恢复下一轮耗能累计；强化和按钮仍需实际消耗100点。
    if not self._dragonAction and not self._roundActive and self:IsInFullChain() and self._proxy:CheckBuffByKind(self._uuid, DANCE_ID) then
        self._roundActive = true
    end
    if self._dragonAction or not self._roundActive then
        return
    end
    if (self._proxy:GetBuffStacks(self._uuid, CHARGE_ID) or 0) >= MAX_CHARGE then
        for _, id in ipairs(READY_BUFF_IDS) do
            if not self._proxy:CheckBuffByKind(self._uuid, id) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, id, 1, 0, 0)
            end
        end
    end
end

function XBuffScript10549903:ClearRound()
    self._roundActive = false
    self._dragonAction = false
    if self._proxy:CheckNpc(self._uuid) then
        for _, id in ipairs(CLEAR_BUFF_IDS) do
            self._proxy:RemoveBuff(self._uuid, id)
        end
    end
end

return XBuffScript10549903
