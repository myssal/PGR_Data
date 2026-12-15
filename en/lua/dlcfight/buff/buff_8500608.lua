--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500608 : XBuffBase
local XBuffScript8500608 = XDlcScriptManager.RegBuffScript(8500608, "XBuffScript8500608", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local ceil = math.ceil
local max = math.max
local min = math.min

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MIN_LIFE_PERCENT = 30
local PERCENT_BASE = 100
local LIFE_ATTRIB = ENpcAttrib.Life
local DAMAGE_AFTER_EVENT = EWorldEvent.NpcCalcDamageAfter

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否由获取控制权触发
function XBuffScript8500608:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:RestoreMinimumLife()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param eventArgs AfterDamageCalcEventArgs 计算后的伤害上下文
function XBuffScript8500608:AfterDamageCalc(eventArgs)
    Base.AfterDamageCalc(self, eventArgs)
    if eventArgs.Target ~= self._uuid then
        return
    end

    local proxy = self._proxy
    local uuid = self._uuid
    local maxLife = proxy:GetNpcAttribMaxValueOptimise(uuid, LIFE_ATTRIB)
    if maxLife <= 0 then
        return
    end

    local minimumLife = ceil(maxLife * MIN_LIFE_PERCENT / PERCENT_BASE)
    local currentLife = proxy:GetNpcAttribValueOptimise(uuid, LIFE_ATTRIB)
    local shield = proxy:GetNpcProtector(uuid)
    local maxDamage = max(0, currentLife - minimumLife) + max(0, shield)
    -- DLC本次结算只选物理或元素一路；破击伤害不扣生命，保持原值。
    local physicalDamage = min(eventArgs.PhysicalDamage, maxDamage)
    local elementDamage = min(eventArgs.ElementDamage, maxDamage)
    if physicalDamage == eventArgs.PhysicalDamage and elementDamage == eventArgs.ElementDamage then
        return
    end

    proxy:SetAfterDamageMagicContext(eventArgs.ContextId, physicalDamage, elementDamage, eventArgs.FinalHackDamage)
end

---@param npcUUID number 生命变化的NpcUUID
---@param attribId number 能量属性枚举
---@param delta number 本次生命变化量
function XBuffScript8500608:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= LIFE_ATTRIB then
        return
    end

    -- 同步回调先于常规伤害的死亡检查，兼容未读取伤害上下文的扣血入口。
    self:RestoreMinimumLife()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript8500608:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(DAMAGE_AFTER_EVENT, self._uuid)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, LIFE_ATTRIB)
end

function XBuffScript8500608:RestoreMinimumLife()
    local proxy = self._proxy
    local uuid = self._uuid
    local maxLife = proxy:GetNpcAttribMaxValueOptimise(uuid, LIFE_ATTRIB)
    if maxLife <= 0 then
        return
    end

    local minimumLife = ceil(maxLife * MIN_LIFE_PERCENT / PERCENT_BASE)
    local currentLife = proxy:GetNpcAttribValueOptimise(uuid, LIFE_ATTRIB)
    if currentLife >= minimumLife then
        return
    end

    -- 修正时暂时注销自身监听，避免加血再次进入本回调；随后以新生命值恢复监听。
    proxy:UnregisterNpcEnergyChangeEventByAttribOptimise(uuid, LIFE_ATTRIB)
    proxy:ChangeAttribValue(uuid, LIFE_ATTRIB, minimumLife - currentLife, 0)
    proxy:RegisterNpcEnergyChangeEventByAttribOptimise(uuid, LIFE_ATTRIB)
end

return XBuffScript8500608
