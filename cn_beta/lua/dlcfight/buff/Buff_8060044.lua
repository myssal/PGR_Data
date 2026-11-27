--v8
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060044 : XBuffBase
---@field _refillPending boolean 是否等待在下一帧补充大招能量
---@field _actionEventRegistered boolean|nil 是否已登记动作退出事件，旧热更新实例可能没有该字段
local BuffScript = XDlcScriptManager.RegBuffScript(8060044, "XBuffScript8060044", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ENERGY_ATTRIB = 41 -- 大招点数
local MAX_ENERGY = 1000
local REFILL_MAGIC_ID = 806004500 -- 直接设置能量，避免重复添加Buff受到层数限制

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function BuffScript:Ctor()
    self._refillPending = false
    self._actionEventRegistered = false
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 大招第一帧补满；极限技能量在初始化时直接补满。
    self._refillPending = true
    self:RefillTeamWorkEnergy()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, ENERGY_ATTRIB)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._actionEventRegistered = true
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

---@param skillActionId number 动作ID
---@param launcherId number 动作发起者UUID
---@param targetId number 动作目标UUID
---@param targetSceneObjId number 目标场景物件PlaceId
---@param isAbort boolean 是否被打断
---@return nil
function BuffScript:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    BuffBase.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid then
        -- 自身任意动作退出后直接补满能量，并恢复已消耗的极限技使用资格。
        self:RefillTeamWorkEnergy()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    -- 热更新不会重跑已有实例的初始化；旧实例补登记一次，随后不再调用注册接口。
    if not self._actionEventRegistered then
        self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
        self._actionEventRegistered = true
    end

    if self._refillPending then
        self._refillPending = false
        local energy = self._proxy:GetNpcAttribValueOptimise(self._uuid, ENERGY_ATTRIB)
        if energy < MAX_ENERGY then
            self._proxy:ApplyMagic(self._uuid, self._uuid, REFILL_MAGIC_ID, 1)
        end
    end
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
    self._actionEventRegistered = false
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function BuffScript:RefillTeamWorkEnergy()
    local maxTeamWorkEnergy = self._proxy:GetTeamWorkMaxEnergy()
    if maxTeamWorkEnergy > 0 then
        self._proxy:SetTeamWorkEnergy(self._uuid, maxTeamWorkEnergy)
        -- 1054等角色释放极限技后会把资格清零；只恢复归零的次数，保留已有正数次数。
        if self._proxy:GetTeamWorkSkillNpcRemainUseCount(self._uuid) <= 0 then
            self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 1)
        end
    end
end

return BuffScript
