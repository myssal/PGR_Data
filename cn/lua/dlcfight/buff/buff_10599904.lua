local Base = require("Buff/BuffBase/XBuffBase")
local Buff = XDlcScriptManager.RegBuffScript(10599904, "XBuffScript10599904", Base)

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 脚本挂在10599946动作判定Buff，退出/打断由10599948清除。
    self._counterMissiles = self._counterMissiles or {}
    if not isGainControl then
        self._cast = self._proxy:GetNpcSkillActionCastId(self._uuid, 1059007)
    else
        local npc = self._proxy.Level:GetActor(self._uuid)
        local found, host = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
        self._cast = found and host.SkillActionCastId or -1
    end
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcCounterSuccessBroadcast)
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
end

function Buff:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    local found, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not found or templateId ~= 10590704 then return end
    local exists, missile = self._proxy.Level:TryGetActor(missileUUID)
    if not exists or not missile or not missile.Launcher or missile.Launcher.UUID ~= self._uuid
        or missile.SkillActionId ~= 1059007 or self._cast < 0
        or missile.SkillActionCastId ~= self._cast then return end
    -- 广播可能晚于子弹销毁；只保存本判定Buff生命周期内的真实子弹UUID。
    self._counterMissiles[missileUUID] = true
end

function Buff:OnNpcCounterSuccessBroadcast(triggerNpc, counterNpc, triggerMissile, triggerTemplate,
        counterMissile, counterTemplate, triggerTag, counterTag)
    Base.OnNpcCounterSuccessBroadcast(self, triggerNpc, counterNpc, triggerMissile, triggerTemplate,
        counterMissile, counterTemplate, triggerTag, counterTag)
    if counterNpc ~= self._uuid or counterTemplate ~= 10590704 then return end
    local tracked = self._counterMissiles[counterMissile]
    if not tracked then
        -- 重获控制后仍存活的子弹可以按真实批次确认，已销毁的旧广播不能猜批次。
        local found, actionId, castId = self._proxy:GetMissileActionId(counterMissile)
        tracked = found and actionId == 1059007 and castId == self._cast
    end
    if not tracked
        or not self._proxy:CheckNpcCurrentAction(self._uuid, 1059007)
        or self._proxy:GetNpcSkillActionCastId(self._uuid, 1059007) ~= self._cast
        or not self._proxy:CheckBuffByKind(self._uuid, 10599904)
        or self._proxy:CheckBuffByKind(self._uuid, 10599947) then return end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10599947, 1)
end

function Buff:Terminate()
    self._counterMissiles = {}
    self._proxy:RemoveBuff(self._uuid, 10599947)
    Base.Terminate(self)
end

function Buff:ChangeDamageBeforeCalc(e)
    Base.ChangeDamageBeforeCalc(self, e)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    self._buffUUID = self._proxy:GetSelfBuffUUID()
    if self._buffId ~= 10599946 or not e or e.Launcher ~= self._uuid or e.Target == self._uuid
        or e.SkillActionId ~= 1059007
        or (e.Id ~= 10590701 and e.Id ~= 10590702) then return end
    -- 镜像端没有ScriptInit；本次电钻批次从实际同步的判定Buff读取。
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return end
    local found, host = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found or not host or not host.SkillActionCastId or host.SkillActionCastId < 0
        or e.SkillActionCastId ~= host.SkillActionCastId then return end
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, 10599904)
    if not exists or (level or 0) <= 0 then return end
    level = math.min(5, level)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 10599933, level, e.ContextId, 1)
    if self._proxy:CheckBuffByKind(self._uuid, 10599947) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10599934, level, e.ContextId, 1)
    end
end

return Buff