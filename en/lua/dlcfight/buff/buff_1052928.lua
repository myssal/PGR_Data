--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052928 : XBuffBase
---@field _fullChainActive boolean 是否处于FC超算窗口，false表示窗口失效
---@field _pendingCooldownClear boolean 是否等待清除变形技能CD，false表示无待处理请求
local XBuffScript1052928 = XDlcScriptManager.RegBuffScript(1052928, "XBuffScript1052928", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local ipairs = ipairs

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHARACTER_TEMPLATE_ID = 1052
local FULL_CHAIN_HYPER_COMPUTE_STATE = 3 -- 对应EFullChainState.InHyperCompute。
local STRONG_ATTACK_BUFF_ID = 1052254
local STRONG_ATTACK_BASE_DURATION = 3.5 -- 与BuffA010中1052254的Duration保持一致。
local STRONG_ATTACK_EXTRA_DURATION = 10
local FULL_ENERGY_MAGIC_ID = 1052929
local CLEAR_COOLDOWN_MAGIC_IDS = { 1052930, 1052931 } -- 技能组105205、105210。
local TRANSFORM_ACTIONS = {
    [1052013] = true,
    [1052014] = true,
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript1052928:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:ResetFullChainWindow()
    if not isGainControl then
        return
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= CHARACTER_TEMPLATE_ID then
        return
    end
    -- 重连的FC恢复事件可能早于Buff注册监听，接管时直接读取已恢复的玩法状态。
    local context = self._proxy:GetFullChainContext()
    self._fullChainActive = context ~= nil and context.CurFullChainState:GetHashCode() == FULL_CHAIN_HYPER_COMPUTE_STATE
    -- 初始化只恢复持续窗口；后续Update清CD，不重放强攻和回满星芯奖励。
    self._pendingCooldownClear = self._fullChainActive
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param isResume boolean
function XBuffScript1052928:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= CHARACTER_TEMPLATE_ID or self._fullChainActive then
        return
    end

    self._fullChainActive = true
    if not isResume then
        local extraDuration = STRONG_ATTACK_EXTRA_DURATION
        if not self._proxy:CheckBuffByKind(self._uuid, STRONG_ATTACK_BUFF_ID) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, STRONG_ATTACK_BUFF_ID, 1, 0, 1)
            extraDuration = extraDuration - STRONG_ATTACK_BASE_DURATION
        end
        -- 延长已有强攻；新加强攻扣除表内默认时间，保留其他天赋给予的额外延长。
        self._proxy:ChangeBuffTimeByTemplateIdOptimise(STRONG_ATTACK_BUFF_ID, extraDuration, EBuffModifyType.Value, EBuffValueRefType.BornTime)
        self._proxy:ApplyMagic(self._uuid, self._uuid, FULL_ENERGY_MAGIC_ID, 1, 0, 1)
    end

    -- 正常进入清除已有CD；重连仅恢复无冷却窗口，不重复给强攻和星芯。
    self:ClearTransformCooldowns()
    self._pendingCooldownClear = true
end

---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript1052928:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if self._fullChainActive and launcherId == self._uuid and TRANSFORM_ACTIONS[skillActionId] then
        -- CastActionAfter仍早于技能Exec返回后的CD建立，必须在后续Update清除。
        self._pendingCooldownClear = true
    end
end

---@param isForceEnd boolean
function XBuffScript1052928:OnFullChainHyperComputeEnd(isForceEnd)
    Base.OnFullChainHyperComputeEnd(self, isForceEnd)
    self:ResetFullChainWindow()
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
function XBuffScript1052928:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then
        self:ResetFullChainWindow()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript1052928:Update(dt)
    Base.Update(self, dt)
    if self._fullChainActive and self._pendingCooldownClear then
        self._pendingCooldownClear = false
        self:ClearTransformCooldowns()
    end
end

---@return nil
function XBuffScript1052928:CancelControl()
    self:ResetFullChainWindow()
    Base.CancelControl(self)
end

---@return nil
function XBuffScript1052928:Terminate()
    self:ResetFullChainWindow()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript1052928:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

---@return nil
function XBuffScript1052928:ClearTransformCooldowns()
    for _, magicId in ipairs(CLEAR_COOLDOWN_MAGIC_IDS) do
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1, 0, 1)
    end
end

---@return nil
function XBuffScript1052928:ResetFullChainWindow()
    self._fullChainActive = false
    self._pendingCooldownClear = false
end

return XBuffScript1052928
