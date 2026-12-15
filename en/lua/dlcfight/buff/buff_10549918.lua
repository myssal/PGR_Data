local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549918 : XBuffBase
local XBuffScript10549918 = XDlcScriptManager.RegBuffScript(10549918, "XBuffScript10549918", Base)

function XBuffScript10549918:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
end

function XBuffScript10549918:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

function XBuffScript10549918:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    if self._buffId ~= 10549918 or not eventArgs or eventArgs.Launcher ~= self._uuid or
        eventArgs.Target == self._uuid or eventArgs.Id ~= 10540512 or eventArgs.SkillActionId ~= 1054005 then return end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
    if not template or template.Id ~= 1054 or self._proxy:IsNpcDead(self._uuid) or level <= 0 then return end
    -- 只修改额外剑本次伤害加成，允许子弹在动作结束后命中。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10549967, level, eventArgs.ContextId, 1)
end

function XBuffScript10549918:Terminate()
    self._terminated = true
    Base.Terminate(self)
end

return XBuffScript10549918