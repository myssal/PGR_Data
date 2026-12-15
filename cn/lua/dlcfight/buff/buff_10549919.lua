local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549919 : XBuffBase
local XBuffScript10549919 = XDlcScriptManager.RegBuffScript(10549919, "XBuffScript10549919", Base)
local CoreId, SwordCountId, FirstShieldId, SecondShieldId, SwordActionId = 10549917, 10549958, 10549961, 10549969, 1054005

function XBuffScript10549919:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 重获控制保留本次动作的结算记录，不重复发放护盾。
    self._terminated = false
end

function XBuffScript10549919:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
end

function XBuffScript10549919:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, actionId, keyframeId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, actionId, keyframeId, skillId)
    if self._terminated or launcher ~= self._uuid or eventName ~= "TalentExtraSwordShield" or
        actionId ~= SwordActionId or not self._proxy:CheckNpcCurrentAction(self._uuid, SwordActionId) or
        self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckBuffByKind(self._uuid, CoreId) then return end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
    if not template or template.Id ~= 1054 or level <= 0 then return end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, SwordActionId)
    if self._settledCast == castId then return end
    self._settledCast = castId
    local count = math.min(self._proxy:GetBuffStacks(self._uuid, SwordCountId), 2)
    -- 0.6秒发剑帧只刷新实际出剑的护盾；未出第二把时保留其旧护盾及剩余时间。
    if count >= 1 then self._proxy:ApplyMagic(self._uuid, self._uuid, FirstShieldId, level) end
    if count >= 2 then self._proxy:ApplyMagic(self._uuid, self._uuid, SecondShieldId, level) end
end

function XBuffScript10549919:Terminate()
    self._terminated = true
    Base.Terminate(self)
end

return XBuffScript10549919