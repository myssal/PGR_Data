local Base = require("Buff/BuffBase/XBuffBase")
local Buff = XDlcScriptManager.RegBuffScript(10599918, "XBuffScript10599918", Base)
local HitBuff, InvincibleBuff, ShadowDamage = 10599949, 10599950, 10591215

local function TalentLevel(level)
    return math.max(0, math.min(5, math.floor(level or 0)))
end

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._buffId == InvincibleBuff then
        -- 原生Buff保管经过时间；这里只在入表后按等级补齐寿命，重连不重开计时。
        self._needsDurationSync = true
    elseif self._buffId == HitBuff and not isGainControl then
        -- 命中及单盒一次限制由子弹Magics2Launcher承担，不监听NPC/伤害命中事件。
        local found, level = self._proxy:TryQueryBuffLevel(self._uuid, 10599918)
        level = found and TalentLevel(level) or 0
        if level > 0 then self._proxy:ApplyMagic(self._uuid, self._uuid, InvincibleBuff, level) end
    end
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    if self._buffId == InvincibleBuff then
        self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
    elseif self._buffId == 10599919 or self._buffId == 10599920 then
        self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    end
end

function Buff:SyncInvincibleDuration()
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return end
    local found, host = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found then return end
    local duration = host.Template.Duration * TalentLevel(self._proxy:GetBuffLevel())
    local delta = duration - host.Duration
    if math.abs(delta) > 0.00001 then
        self._proxy:ChangeBuffTimeByTemplateId(InvincibleBuff, delta,
            EBuffModifyType.Value, EBuffValueRefType.BornTime)
    end
    self._needsDurationSync = false
end

function Buff:OnNpcAddBuffEvent(caster, target, buffId, kinds, runtimeId)
    Base.OnNpcAddBuffEvent(self, caster, target, buffId, kinds, runtimeId)
    if self._buffId == InvincibleBuff and target == self._uuid
        and buffId == InvincibleBuff and runtimeId == self._buffUUID then
        self:SyncInvincibleDuration()
    end
end

function Buff:Update(dt)
    Base.Update(self, dt)
    if self._buffId == InvincibleBuff and self._needsDurationSync then self:SyncInvincibleDuration() end
end

function Buff:ChangeDamageBeforeCalc(e)
    Base.ChangeDamageBeforeCalc(self, e)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    if not e or e.Launcher ~= self._uuid or e.Target == self._uuid then return end
    local magicId
    if self._buffId == 10599919 and e.Id == ShadowDamage then
        magicId = 10599955
    elseif self._buffId == 10599920 and (e.Id == ShadowDamage
        or e.Id >= 10591201 and e.Id <= 10591212) then
        magicId = 10599956
    end
    if not magicId then return end
    local level = TalentLevel(self._proxy:GetBuffLevel())
    if level > 0 then self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, level, e.ContextId, 1) end
end

return Buff
