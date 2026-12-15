local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549908 : XBuffBase
local XBuffScript10549908 = XDlcScriptManager.RegBuffScript(10549908, "XBuffScript10549908", Base)
local RoundSlashId, ReductionId = 1054024, 10549932

function XBuffScript10549908:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
end

function XBuffScript10549908:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549908:ClearReduction()
    if self._proxy:CheckNpc(self._uuid) then self._proxy:RemoveBuff(self._uuid, ReductionId) end
end

function XBuffScript10549908:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    -- 自动圆斩仍由角色防御成功入口派生；起手减耗在角色已有消费入口兑现。
    -- 仅清除旧版本圆斩减伤，不再给圆斩添加短时减伤。
    self:ClearReduction()
end

function XBuffScript10549908:OnNpcExitActionEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and actionId == RoundSlashId then self:ClearReduction() end
end

function XBuffScript10549908:OnNpcDieEvent(npcUUID, ...)
    Base.OnNpcDieEvent(self, npcUUID, ...)
    if npcUUID == self._uuid then self:ClearReduction() end
end

function XBuffScript10549908:Terminate()
    self._terminated = true
    self:ClearReduction()
    Base.Terminate(self)
end

return XBuffScript10549908