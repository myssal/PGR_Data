--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060044 : XBuffBase
---@field _refillPending boolean 是否等待在下一帧补充大招能量
local BuffScript = XDlcScriptManager.RegBuffScript(8060044, "XBuffScript8060044", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ENERGY_ATTRIB = 41 -- 大招点数
local MAX_ENERGY = 1000
local REFILL_MAGIC_ID = 806004500 -- 直接设置能量，避免重复添加Buff受到层数限制

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function BuffScript:Ctor()
    self._refillPending = false
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 启用或接管后第一帧补满，不依赖角色动作。
    self._refillPending = true
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, ENERGY_ATTRIB)
end

---@param npcUUID number 能量发生变化的Npc UUID
---@param attribId number 能量属性枚举值
---@param delta number 本次实际变化量
---@return nil
function BuffScript:OnNpcEnergyChange(npcUUID, attribId, delta)
    BuffBase.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= ENERGY_ATTRIB or delta >= 0 then
        return
    end

    -- 同一帧多次消耗合并处理，补能产生的正向变化不再安排补能。
    self._refillPending = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._refillPending then
        return
    end

    self._refillPending = false
    local energy = self._proxy:GetNpcAttribValueOptimise(self._uuid, ENERGY_ATTRIB)
    if energy >= MAX_ENERGY then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, REFILL_MAGIC_ID, 1)
end

---@param eventType number 世界事件类型
---@param eventArgs table 世界事件参数
---@return nil
function BuffScript:HandleEvent(eventType, eventArgs)
    BuffBase.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function BuffScript:Terminate()
    self._refillPending = false
    BuffBase.Terminate(self)
end

return BuffScript
