local Base = require("Buff/BuffBase/XBuffBase")
local Buff = XDlcScriptManager.RegBuffScript(10599907, "XBuffScript10599907", Base)
local Frames = { [1059005] = 105900515, [1059006] = 105900615 }

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._casts = self._casts or {}
    self._ending = false
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
end

function Buff:HandleEvent(eventType, e)
    Base.HandleEvent(self, eventType, e)
    if self._ending or eventType ~= EWorldEvent.NpcSkillActionKeyframeSendEvent or not e
        or e.LauncherUUID ~= self._uuid or not Frames[e.SkillActionId]
        or Frames[e.SkillActionId] ~= e.KeyframeId
        or e.EventName ~= "anbiTalentTornado" or self._proxy:IsNpcDead(self._uuid) then return end
    local cast = e.SkillActionCastId
    if not cast or cast < 0 then return end
    if self._casts[e.SkillActionId] == cast then return end
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, 10599907)
    level = exists and math.max(0, math.min(5, math.floor(level or 0))) or 0
    if level == 0 then return end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local action = npc and npc.SkillActionComponent and npc.SkillActionComponent.CurrentSkillAction
    if not action or action.Id ~= e.SkillActionId or action.CastId ~= cast then return end
    self._casts[e.SkillActionId] = cast
    -- 发射/等级子弹映射在原表；保留动作及CastId，命中回能仍走伤害盒配置。
    -- 两动作的原发射配置都是自身出生、沿自身面向，空目标按自身回退。
    local target = action.TargetActor
    if not target or target.ActorType ~= CS.StatusSyncFight.EActorType.Npc then target = npc end
    npc.Fight.MagicManager:ApplyMagic(npc, target, 10599957, level, -1, nil, false,
        e.SkillActionId, cast)
end

function Buff:Terminate()
    self._ending = true
    self._casts = {}
    Base.Terminate(self)
end

return Buff