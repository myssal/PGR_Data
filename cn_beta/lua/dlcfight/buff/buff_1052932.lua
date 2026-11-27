--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052932 : XBuffBase
---@field _fullChainActive boolean 是否处于FC超算窗口，false表示窗口失效
---@field _bonusRemainder number 百分之一点的星芯奖励余数
---@field _addingBonus boolean 是否正在发放额外星芯，false表示不在发放
local XBuffScript1052932 = XDlcScriptManager.RegBuffScript(1052932, "XBuffScript1052932", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local max = math.max
local min = math.min
local floor = math.floor

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHARACTER_TEMPLATE_ID = 1052
local FULL_CHAIN_HYPER_COMPUTE_STATE = 3 -- 对应EFullChainState.InHyperCompute。
local ENERGY_ATTRIB = ENpcAttrib.CustomEnergyGroup1
local BONUS_PERCENT = { 40, 55, 70, 85, 100 }
local ADD_ONE_ENERGY_MAGIC_ID = 1052933 -- ChangeAttribValue：48|1|。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript1052932:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:ResetFullChainWindow()
    if not isGainControl then
        return
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= CHARACTER_TEMPLATE_ID then
        return
    end
    -- 接管时读取已恢复的FC状态，不依赖可能已错过的进入事件，也不追补过去的获取。
    local context = self._proxy:GetFullChainContext()
    self._fullChainActive = context ~= nil and context.CurFullChainState:GetHashCode() == FULL_CHAIN_HYPER_COMPUTE_STATE
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param isResume boolean
function XBuffScript1052932:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= CHARACTER_TEMPLATE_ID or self._fullChainActive then
        return
    end
    self._fullChainActive = true
    self._bonusRemainder = 0 -- 百分之一点；重连恢复窗口，不追补过去的获取。
end

---@param npcUUID number
---@param attribId number
---@param delta number
function XBuffScript1052932:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if not self._fullChainActive or self._addingBonus or npcUUID ~= self._uuid
        or attribId ~= ENERGY_ATTRIB or delta <= 0 then
        return
    end
    local level = self._proxy:GetBuffLevel()
    if level < 1 then
        return
    end
    local current = self._proxy:GetNpcAttribValueOptimise(self._uuid, ENERGY_ATTRIB)
    local maximum = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, ENERGY_ATTRIB)
    local space = max(0, maximum - current)
    if space <= 0 then
        -- 包含FC进入时回满星芯；不把已溢出的奖励留到下次消耗后。
        self._bonusRemainder = 0
        return
    end

    local scaled = delta * BONUS_PERCENT[min(level, 5)] + self._bonusRemainder
    local bonus = min(floor(scaled / 100), space)
    self._bonusRemainder = bonus >= space and 0 or scaled % 100
    if bonus <= 0 then
        return
    end

    -- ApplyMagic的count会同步逐次执行；保护额外获取，避免递归放大。
    self._addingBonus = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, ADD_ONE_ENERGY_MAGIC_ID, 1, 0, bonus)
    self._addingBonus = false
end

---@param isForceEnd boolean
function XBuffScript1052932:OnFullChainHyperComputeEnd(isForceEnd)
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
function XBuffScript1052932:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then
        self:ResetFullChainWindow()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@return nil
function XBuffScript1052932:CancelControl()
    self:ResetFullChainWindow()
    Base.CancelControl(self)
end

---@return nil
function XBuffScript1052932:Terminate()
    self:ResetFullChainWindow()
    -- 代理在销毁和取消控制权时统一注销能量监听，不重复注销。
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript1052932:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, ENERGY_ATTRIB)
end

---@return nil
function XBuffScript1052932:ResetFullChainWindow()
    self._fullChainActive = false
    self._bonusRemainder = 0
    self._addingBonus = false
end

return XBuffScript1052932
