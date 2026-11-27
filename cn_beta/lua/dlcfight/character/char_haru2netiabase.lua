---@diagnostic disable: undefined-field
---@type XHaru2CharBase
local Base = require("Gameplay/Haru2Fight/XHaru2CharBase")

---@class Char_Haru2NetiaBase : XHaru2CharBase
local Char_Haru2NetiaBase = XClass(Base, "Char_Haru2NetiaBase")

function Char_Haru2NetiaBase:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._netiaAtkIndexBySkillId = {}
    self._netiaLastAtkSkillId = nil
    self._netiaNextAtkSkillId = nil
    self._isNetiaWuyaState = false
    self._netiaWuyaEnterRequested = false
    self._netiaWuyaExitRequested = false
    self._netiaWuyaReleaseDelay = 0
    self._netiaDodgeButtonHitId = nil
    self._netiaWuyaHoldThreshold = 0.2
    self._enableNetiaJumpLog = false

    if self.InitNetiaChildConfig then
        self:InitNetiaChildConfig()
    end

    self:InitNetiaAttackIndex()
    self:ApplyNetiaInitialSkillGroups()
end

function Char_Haru2NetiaBase:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.KeyOperation)
end

function Char_Haru2NetiaBase:Update(dt)
    Base.Update(self, dt)
    self:UpdateNetiaWuyaEnterByHold()
    self:UpdateNetiaWuyaRelease(dt)
    self:UpdateNetiaInterruptedState()
end

function Char_Haru2NetiaBase:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    if self:IsNetiaNormalDodgeSkill(skillId) then
        self._netiaDodgeButtonHitId = self:GetNetiaDodgeButtonHitId()
    end

    if skillId == self._netiaWuyaExitSkillId then
        self._netiaWuyaExitRequested = true
        return
    end
end

function Char_Haru2NetiaBase:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    if self:IsNetiaAttackSkill(skillId) then
        self._netiaLastAtkSkillId = skillId
        self._netiaNextAtkSkillId = self:GetNextNetiaAttackSkillId(skillId)
        return
    end

    if skillId == self._netiaWuyaEnterSkillId then
        self._netiaWuyaEnterRequested = false
        return
    end
end

function Char_Haru2NetiaBase:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    if skillId == self._netiaWuyaExitSkillId then
        self._netiaWuyaEnterRequested = false
        self._netiaDodgeButtonHitId = nil
        return
    end

    if isAbort and self:IsNetiaWuyaSkill(skillId) then
        self._netiaWuyaEnterRequested = false
        self._netiaWuyaExitRequested = false
        self._netiaDodgeButtonHitId = nil
    end
end

function Char_Haru2NetiaBase:OnKeyOperation(keyId, isDown)
    Base.OnKeyOperation(self, keyId, isDown)

    if keyId ~= ENpcOperationKey.Dodge or isDown then
        return
    end

    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid or self._proxy:IsNpcBackState(self._uuid) then
        return
    end

    if self._isNetiaWuyaState then
        self:TryCastNetiaWuyaExit("dodge key up")
    end
end

function Char_Haru2NetiaBase:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    if launcher ~= self._uuid then
        return
    end

    if eventName == "NetiaWuyaEnter" then
        self:EnterNetiaWuyaState("keyframe enter")
        return
    end

    if eventName == "NetiaWuyaReleaseCheck" then
        self:TryCastNetiaWuyaExit("keyframe release check")
        return
    end

    if eventName == "NetiaWuyaExit" then
        self:TryCastNetiaWuyaExit("keyframe exit")
    end
end

function Char_Haru2NetiaBase:InitNetiaAttackIndex()
    self._netiaAtkIndexBySkillId = {}
    if not self._netiaAttackSkillIds then
        return
    end

    for index, skillId in ipairs(self._netiaAttackSkillIds) do
        self._netiaAtkIndexBySkillId[skillId] = index
    end
end

function Char_Haru2NetiaBase:ApplyNetiaInitialSkillGroups()
    if not self._netiaSkillGroups then
        return
    end

    if self._netiaSkillGroups.attack then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Attack, self._netiaSkillGroups.attack)
    end

    if self._netiaSkillGroups.dodge then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Dodge, self._netiaSkillGroups.dodge)
    end
end

function Char_Haru2NetiaBase:IsNetiaAttackSkill(skillId)
    return self._netiaAtkIndexBySkillId and self._netiaAtkIndexBySkillId[skillId] ~= nil
end

function Char_Haru2NetiaBase:GetNextNetiaAttackSkillId(skillId)
    if not self._netiaAttackSkillIds then
        return nil
    end

    local index = self._netiaAtkIndexBySkillId and self._netiaAtkIndexBySkillId[skillId]
    if not index then
        return self._netiaAttackSkillIds[1]
    end

    index = index + 1
    if index > #self._netiaAttackSkillIds then
        index = 1
    end
    return self._netiaAttackSkillIds[index]
end

function Char_Haru2NetiaBase:IsNetiaWuyaSkill(skillId)
    return skillId == self._netiaWuyaEnterSkillId or skillId == self._netiaWuyaExitSkillId
end

function Char_Haru2NetiaBase:IsNetiaNormalDodgeSkill(skillId)
    if not self._netiaNormalDodgeSkillIds then
        return false
    end

    for _, dodgeSkillId in ipairs(self._netiaNormalDodgeSkillIds) do
        if skillId == dodgeSkillId then
            return true
        end
    end
    return false
end

function Char_Haru2NetiaBase:IsInNetiaNormalDodgeAction()
    if not self._netiaNormalDodgeSkillIds then
        return false
    end

    for _, dodgeSkillId in ipairs(self._netiaNormalDodgeSkillIds) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, dodgeSkillId) then
            return true
        end
    end
    return false
end

function Char_Haru2NetiaBase:GetNetiaWuyaHoldThreshold()
    local thresholdBySkillId = self._netiaWuyaHoldThresholdBySkillId
    if thresholdBySkillId and self._netiaNormalDodgeSkillIds then
        for _, dodgeSkillId in ipairs(self._netiaNormalDodgeSkillIds) do
            if self._proxy:CheckNpcCurrentAction(self._uuid, dodgeSkillId) then
                return thresholdBySkillId[dodgeSkillId] or self._netiaWuyaHoldThreshold or 0
            end
        end
    end

    return self._netiaWuyaHoldThreshold or 0
end

function Char_Haru2NetiaBase:EnterNetiaWuyaState(reason)
    if self._isNetiaWuyaState then
        return
    end

    self._isNetiaWuyaState = true
    self._netiaWuyaExitRequested = false
    self._netiaWuyaReleaseDelay = 0.03
    self:NetiaJumpLog("enter wuya: " .. tostring(reason))
end

function Char_Haru2NetiaBase:LeaveNetiaWuyaState(reason)
    if not self._isNetiaWuyaState then
        return
    end

    self._isNetiaWuyaState = false
    self._netiaWuyaReleaseDelay = 0
    self:NetiaJumpLog("leave wuya: " .. tostring(reason))
end

function Char_Haru2NetiaBase:UpdateNetiaWuyaEnterByHold()
    if self._isNetiaWuyaState or self._netiaWuyaEnterRequested then
        return
    end

    if not self:IsInNetiaNormalDodgeAction() then
        return
    end

    local isHoldingDodge, holdTime = self._proxy:IsKeyHold(ENpcOperationKey.Dodge)
    if not isHoldingDodge then
        return
    end

    if (holdTime or 0) < self:GetNetiaWuyaHoldThreshold() then
        return
    end

    if not self:IsSameNetiaDodgePress() then
        return
    end

    self:TryCastNetiaWuyaEnter("dodge hold")
end

function Char_Haru2NetiaBase:UpdateNetiaWuyaRelease(dt)
    if not self._isNetiaWuyaState or self._netiaWuyaExitRequested then
        return
    end

    if self._netiaWuyaReleaseDelay and self._netiaWuyaReleaseDelay > 0 then
        self._netiaWuyaReleaseDelay = self._netiaWuyaReleaseDelay - (dt or 0)
        return
    end

    local isHoldingDodge = self._proxy:IsKeyHold(ENpcOperationKey.Dodge)
    local isDodgeUp = self._proxy:IsKeyUp(ENpcOperationKey.Dodge)
    if isDodgeUp or not isHoldingDodge then
        self:TryCastNetiaWuyaExit("dodge released")
    end
end

function Char_Haru2NetiaBase:UpdateNetiaInterruptedState()
    if not self._isNetiaWuyaState then
        return
    end

    local isBeHit = self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit)
    local isDying = self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying)
    local isDeath = self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
    local isReboot = self._proxy:CheckNpcAction(self._uuid, ENpcAction.Revive)
    if isBeHit or isDying or isDeath or isReboot then
        -- 正常进/退出由动作帧的标记 Buff 决定；只有实际切入受击/濒死等状态时，
        -- 才由角色侧主动触发同一套退出标记，避免“伤害结算但未播放受击”误退鸟。
        self:ForceExitNetiaWuyaState("interrupted")
        self._netiaWuyaEnterRequested = false
        self._netiaWuyaExitRequested = false
    end
end

function Char_Haru2NetiaBase:ForceExitNetiaWuyaState(reason)
    -- 子类可覆写为施加角色专属退出标记 Buff；基类保留纯状态回退，避免影响其它继承者。
    self:LeaveNetiaWuyaState(reason)
end

function Char_Haru2NetiaBase:TryCastNetiaWuyaEnter(reason)
    if self._isNetiaWuyaState or self._netiaWuyaEnterRequested then
        return false
    end

    if not self._netiaWuyaEnterSkillId then
        return false
    end

    self._netiaWuyaEnterRequested = true
    local success = self:TryCastNetiaAction(self._netiaWuyaEnterSkillId)
    self:NetiaJumpLog("try wuya enter: " .. tostring(reason) .. ", success=" .. tostring(success))
    if not success then
        self._netiaWuyaEnterRequested = false
    end
    return success
end

function Char_Haru2NetiaBase:TryCastNetiaWuyaExit(reason)
    if not self._isNetiaWuyaState or self._netiaWuyaExitRequested then
        return false
    end

    if not self._netiaWuyaExitSkillId then
        return false
    end

    self._netiaWuyaExitRequested = true
    local success = self:TryCastNetiaAction(self._netiaWuyaExitSkillId)
    if not success then
        success = self._proxy:CastSkillActionNotCheck(self._uuid, self._netiaWuyaExitSkillId, 0, 999)
    end
    self:NetiaJumpLog("try wuya exit: " .. tostring(reason) .. ", success=" .. tostring(success))
    if not success then
        self._netiaWuyaExitRequested = false
    end
    return success
end

function Char_Haru2NetiaBase:TryCastNetiaAction(skillActionId)
    local target = self:GetNetiaActionTarget()
    local success = false
    if target and target ~= 0 then
        success = self._proxy:CastActionToSearchTarget(self._uuid, skillActionId, target)
    end
    if not success then
        success = self._proxy:CastAction(self._uuid, skillActionId)
    end
    return success
end

function Char_Haru2NetiaBase:GetNetiaActionTarget()
    local lockTargetId, lockTargetNpcUUID = self._proxy:GetLockTarget()
    local target = lockTargetNpcUUID or lockTargetId
    if not target or target == 0 then
        target = self._proxy:GetFightTargetId(self._uuid)
    end
    return target
end

function Char_Haru2NetiaBase:GetNetiaDodgeButtonHitId()
    if not self._netiaSkillGroups or not self._netiaSkillGroups.dodge then
        return nil
    end
    return self._proxy:GetSkillGroupLastHitId(self._uuid, self._netiaSkillGroups.dodge)
end

function Char_Haru2NetiaBase:IsSameNetiaDodgePress()
    local recordedHitId = self._netiaDodgeButtonHitId
    if not recordedHitId or recordedHitId < 0 then
        return true
    end

    local currentHitId = self:GetNetiaDodgeButtonHitId()
    if not currentHitId or currentHitId < 0 then
        return true
    end

    return currentHitId == recordedHitId
end

function Char_Haru2NetiaBase:NetiaJumpLog(message)
    if self._enableNetiaJumpLog then
        XLog.Debug("[Char_Haru2NetiaBase]", message)
    end
end

return Char_Haru2NetiaBase
