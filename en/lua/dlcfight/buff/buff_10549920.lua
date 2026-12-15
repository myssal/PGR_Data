local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549920 : XBuffBase
local XBuffScript10549920 = XDlcScriptManager.RegBuffScript(10549920, "XBuffScript10549920", Base)
local CoreId, SwordCountId, EnergyId, SwordActionId = 10549917, 10549958, 10549960, 1054005

function XBuffScript10549920:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 重获控制保留本次动作的结算记录，不重复发放回能。
    self._terminated = false
end

function XBuffScript10549920:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
end

function XBuffScript10549920:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, actionId, keyframeId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, actionId, keyframeId, skillId)
    if self._terminated or launcher ~= self._uuid or eventName ~= "TalentExtraSwordEnergy" or
        actionId ~= SwordActionId or not self._proxy:CheckNpcCurrentAction(self._uuid, SwordActionId) or
        self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckBuffByKind(self._uuid, CoreId) then return end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
    if not template or template.Id ~= 1054 or level <= 0 then return end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, SwordActionId)
    if self._settledCast == castId then return end
    self._settledCast = castId
    local count = math.min(self._proxy:GetBuffStacks(self._uuid, SwordCountId), 2)
    -- 0秒起手按每把剑结算回能，保留数量供原表0.6秒直接发射。
    for i = 1, count do self._proxy:ApplyMagic(self._uuid, self._uuid, EnergyId, level) end
end

function XBuffScript10549920:Terminate()
    self._terminated = true
    Base.Terminate(self)
end

return XBuffScript10549920