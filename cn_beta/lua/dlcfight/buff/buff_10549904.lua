local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549904 : XBuffBase
local XBuffScript10549904 = XDlcScriptManager.RegBuffScript(10549904, "XBuffScript10549904", Base)
local DamageIds = { [10541103] = true, [10541104] = true }

function XBuffScript10549904:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
end

function XBuffScript10549904:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549904:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if self._buffId ~= 10549904 or not template or template.Id ~= 1054 or self._proxy:IsNpcDead(self._uuid) or
        not eventArgs or eventArgs.Launcher ~= self._uuid or eventArgs.Target == self._uuid or
        eventArgs.SkillActionId ~= 1054011 or not DamageIds[eventArgs.Id] then return end
    local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
    if level > 0 then
        -- 只修改本次次元斩伤害加成，原触发和消费不变。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10549963, level, eventArgs.ContextId, 1)
    end
end

function XBuffScript10549904:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
                                        deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then self._terminated = true end
end

function XBuffScript10549904:Terminate()
    self._terminated = true
    Base.Terminate(self)
end

return XBuffScript10549904