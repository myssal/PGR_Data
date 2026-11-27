local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10549905 : XBuffBase
local XBuffScript10549905 = XDlcScriptManager.RegBuffScript(10549905, "XBuffScript10549905", Base)
local TalentId = 10549905
local ArmorId = 10549927
local CritId = 10549928
local Actions = { [1054008] = true, [1054009] = true, [1054010] = true }
local DamageIds = { [10540804] = true, [10540805] = true }

function XBuffScript10549905:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
    -- 避免新天赋脚本初始化后，旧实例的Terminate反过来移除新收益。
end

function XBuffScript10549905:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript10549905:IsValidOwner()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return not self._terminated and template and template.Id == 1054 and
        not self._proxy:IsNpcDead(self._uuid) and (self._proxy:GetBuffLevel() or 0) > 0
end

function XBuffScript10549905:RefreshArmor(actionId)
    if not self:IsValidOwner() then return end
    -- 保留50霸体；旧全局暴击率Buff不再使用，清理后仅修改本次暴击伤害。
    self._proxy:RemoveBuff(self._uuid, CritId)
    if actionId == nil then
        local success
        success, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if not success then actionId = 0 end
    end
    if Actions[actionId] then
        if not self._proxy:CheckBuffByKind(self._uuid, ArmorId) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, ArmorId, 1)
        end
    else
        self._proxy:RemoveBuff(self._uuid, ArmorId)
    end
end

function XBuffScript10549905:Update(dt)
    Base.Update(self, dt)
    if not self:IsValidOwner() then return end
    self:RefreshArmor()
end

function XBuffScript10549905:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and buffId == TalentId and buffUUID == self._buffUUID then self:RefreshArmor() end
end

function XBuffScript10549905:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid then self:RefreshArmor(actionId) end
end

function XBuffScript10549905:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid then self:RefreshArmor(actionId) end
end

function XBuffScript10549905:OnNpcExitActionEvent(actionId, launcherId, targetId, sceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, sceneObjId, isAbort)
    if launcherId == self._uuid and Actions[actionId] then self._proxy:RemoveBuff(self._uuid, ArmorId) end
end

function XBuffScript10549905:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfBuffNpcUUID()
    self._buffId = self._proxy:GetSelfBuffId()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if self._buffId ~= TalentId or not template or template.Id ~= 1054 or
        self._proxy:IsNpcDead(self._uuid) or not eventArgs or eventArgs.Launcher ~= self._uuid or
        eventArgs.Target == self._uuid or not Actions[eventArgs.SkillActionId] or
        not DamageIds[eventArgs.Id] or not self._proxy:CheckBuffByKind(self._uuid, 10540027) then return end
    local level = math.min(math.max(self._proxy:GetBuffLevel() or 0, 0), 5)
    if level <= 0 then return end
    -- 结算端读取同步能量标记，只增加本次暴击伤害率，不重算暴击或修改角色常驻属性。
    self._proxy:ApplyMagic(self._uuid, self._uuid, CritId, level, eventArgs.ContextId, 1)
end

function XBuffScript10549905:ClearEffects()
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, ArmorId)
        self._proxy:RemoveBuff(self._uuid, CritId)
    end
end

function XBuffScript10549905:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
                                        deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId,
        deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then self._terminated = true; self:ClearEffects() end
end

function XBuffScript10549905:Terminate()
    self._terminated = true
    self:ClearEffects()
    Base.Terminate(self)
end

return XBuffScript10549905