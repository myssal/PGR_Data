--v11
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060044 : XBuffBase
---@field _refillPending boolean 是否等待在下一帧补充大招能量
---@field _teamWorkEventsRegistered boolean|nil 是否已登记极限技补能事件，旧热更新实例可能没有该字段
---@field _teamWorkRefillPending boolean 是否等待动作起手结算后补充极限技能量与使用次数
---@field _teamWorkCheckElapsed number 极限技补能兜底检查累计时间，单位秒
---@field _isLucia boolean|nil 是否为囚影，旧热更新实例可能没有该字段
local BuffScript = XDlcScriptManager.RegBuffScript(8060044, "XBuffScript8060044", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ENERGY_ATTRIB = 41 -- 大招点数
local MAX_ENERGY = 1000
local TEAM_WORK_ENERGY = 100 -- 极限技能量补充目标
local TEAM_WORK_CHECK_INTERVAL = 0.1 -- 极限技补能兜底检查间隔，单位秒
local LIMIT_ACTION_TYPE = 60 -- 极限技动作类型
local LUCIA_LIMIT_READY_BUFF = 1051023 -- 囚影极限技释放条件Buff及对应Magic
local REFILL_MAGIC_ID = 806004500 -- 直接设置能量，避免重复添加Buff受到层数限制

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function BuffScript:Ctor()
    self._refillPending = false
    self._teamWorkEventsRegistered = false
    self._teamWorkRefillPending = false
    self._teamWorkCheckElapsed = 0
    self._isLucia = false
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    local npcId = self._proxy:GetNpcTemplate(self._uuid).Id
    self._isLucia = npcId == 1051 or npcId == 1056
    -- 大招第一帧补满；极限技能量在初始化时直接补至100点。
    self._refillPending = true
    self._teamWorkRefillPending = true
    self._teamWorkCheckElapsed = 0
    self:RefillTeamWorkEnergy()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, ENERGY_ATTRIB)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._teamWorkEventsRegistered = true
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
        -- 合并到下一帧处理，避免事件回调中的后续结算覆盖已补充的能量或次数。
        self._teamWorkRefillPending = true
    end
end

---@param skillActionId number 动作ID
---@param launcherId number 动作发起者UUID
---@param targetId number 动作目标UUID
---@param targetSceneObjId number 目标场景物件PlaceId
---@param isAbort boolean 是否被打断
---@return nil
function BuffScript:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    BuffBase.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid and self._proxy:GetActionType(skillActionId) == LIMIT_ACTION_TYPE then
        -- 下一帧统一补充，确保角色脚本已完成本次极限技使用次数扣除。
        self._teamWorkRefillPending = true
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    -- 热更新不会重跑已有实例的初始化；旧实例补登记一次，随后不再调用注册接口。
    if not self._teamWorkEventsRegistered then
        self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
        self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
        self._teamWorkEventsRegistered = true
    end

    if self._isLucia == nil then
        local npcId = self._proxy:GetNpcTemplate(self._uuid).Id
        self._isLucia = npcId == 1051 or npcId == 1056
    end

    self._teamWorkCheckElapsed = (self._teamWorkCheckElapsed or 0) + dt
    if self._teamWorkRefillPending or self._teamWorkCheckElapsed >= TEAM_WORK_CHECK_INTERVAL then
        self._teamWorkRefillPending = false
        self._teamWorkCheckElapsed = 0
        self:RefillTeamWorkEnergy()
        -- 囚影还需要1051023释放标记；只在能量和次数已恢复后补回缺失标记。
        -- 添加Buff放在Update，避免ScriptInit期间同步修改Buff集合。
        if self._isLucia and not self._proxy:CheckBuffByKind(self._uuid, LUCIA_LIMIT_READY_BUFF)
            and self._proxy:GetTeamWorkEnergy(self._uuid) >= TEAM_WORK_ENERGY
            and self._proxy:GetTeamWorkSkillNpcRemainUseCount(self._uuid) > 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, LUCIA_LIMIT_READY_BUFF, 1)
        end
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
    self._teamWorkEventsRegistered = false
    self._teamWorkRefillPending = false
    self._teamWorkCheckElapsed = 0
    self._isLucia = false
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function BuffScript:RefillTeamWorkEnergy()
    local maxTeamWorkEnergy = self._proxy:GetTeamWorkMaxEnergy()
    if maxTeamWorkEnergy > 0 then
        local targetEnergy = TEAM_WORK_ENERGY
        if maxTeamWorkEnergy < targetEnergy then
            targetEnergy = maxTeamWorkEnergy
        end
        if self._proxy:GetTeamWorkEnergy(self._uuid) ~= targetEnergy then
            self._proxy:SetTeamWorkEnergy(self._uuid, targetEnergy)
        end
        -- 极限技起手会扣除使用次数；只恢复归零的次数，保留已有正数次数。
        if self._proxy:GetTeamWorkSkillNpcRemainUseCount(self._uuid) <= 0 then
            self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 1)
        end
    end
end

return BuffScript
