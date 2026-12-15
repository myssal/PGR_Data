--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060046 : XBuffBase
---@field _odUpdatePending boolean 是否等待进入OD或补满OD能量
local BuffScript = XDlcScriptManager.RegBuffScript(8060046, "XBuffScript8060046", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local OD_ATTRIB = 89
local OD_STATE = ENpcOverDriveState.OverDrive
local BREAK_STATE = ENpcOverDriveState.Break
local ENTER_OD_MAGIC_ID = 1000464 -- 真正切换到OD状态，不依赖AI推进或OD吼叫
local FILL_OD_MAGIC_ID = 100047300 -- 直接设置OD能量为上限
local UNLOCK_OD_MAGIC_ID = 1000466 -- 移除技能保护使用的通用锁OD Buff
local EXIT_OD_MAGIC_ID = 802001400 -- 直接扣除OD上限的100%，不经过伤害换算

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function BuffScript:Ctor()
    self._odUpdatePending = false
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 进入OD可能触发角色脚本添加Buff，延后至第一帧，避开Buff初始化过程。
    self._odUpdatePending = true
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, OD_ATTRIB)
end

---@param npcUUID number 能量发生变化的Npc UUID
---@param attribId number 能量属性枚举值
---@param delta number 本次实际变化量
---@return nil
function BuffScript:OnNpcEnergyChange(npcUUID, attribId, delta)
    BuffBase.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= OD_ATTRIB or delta >= 0 then
        return
    end

    -- 主效果806004600持有锁OD，消耗期间不会进入Break；同一帧的消耗合并补满。
    self._odUpdatePending = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._odUpdatePending then
        return
    end

    self._odUpdatePending = false
    if self._proxy:IsNpcDead(self._uuid) then
        return
    end

    local state = self._proxy:GetNpcOverDriveState(self._uuid)
    if state ~= OD_STATE then
        self._proxy:SetNpcOverDriveActive(self._uuid, true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, ENTER_OD_MAGIC_ID, 1)
        return
    end

    local energy = self._proxy:GetNpcAttribValueOptimise(self._uuid, OD_ATTRIB)
    local maxEnergy = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, OD_ATTRIB)
    if energy < maxEnergy then
        self._proxy:ApplyMagic(self._uuid, self._uuid, FILL_OD_MAGIC_ID, 1)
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
    self._odUpdatePending = false
    BuffBase.Terminate(self)
    -- Buff主效果在Terminate前自动解除自己的锁OD；销毁怪物时不播放Break流程。
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    if self._proxy:GetNpcOverDriveState(self._uuid) == BREAK_STATE then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, UNLOCK_OD_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, EXIT_OD_MAGIC_ID, 1)
end

return BuffScript
