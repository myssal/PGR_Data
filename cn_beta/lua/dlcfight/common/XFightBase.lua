--v1
---@class XFightBase
---@field _uuid number 当前脚本挂载的NpcId
---@field _proxy XDlcCSharpFuncs
local XFightBase = XClass(nil, "FightBase")

---@param proxy XDlcCSharpFuncs
function XFightBase:Ctor(proxy)
    self._proxy = proxy
end

function XFightBase:_BaseInit()
    self._uuid = self._proxy:GetSelfNpcId()
    self:InitLuaEvent()
    self:InitEventCallBackRegister()
    self:InitAI()
end

---@private
---AI 状态只读访问器（self.AI.Enable / self.AI.FightStateTree.Enable / self.AI.LevelPlayStateTree.Enable）
function XFightBase:InitAI()
    local proxy = self._proxy
    -- 兼容尚未包含该接口的 C# 版本
    if not proxy.IsSelfAIEnabled then
        return
    end
    self.AI = setmetatable({
        FightStateTree = setmetatable({}, { __index = function(_, k)
            if k == "Enable" then
                return proxy:IsSelfFightStateTreeEnabled()
            end
        end }),
        LevelPlayStateTree = setmetatable({}, { __index = function(_, k)
            if k == "Enable" then
                return proxy:IsSelfLevelPlayStateTreeEnabled()
            end
        end }),
    }, { __index = function(_, k)
        if k == "Enable" then
            return proxy:IsSelfAIEnabled()
        end
    end })
end

function XFightBase:ScriptInit(isGainControl)
end

function XFightBase:Init()
    self:_BaseInit()
    self:ScriptInit(false)
end

function XFightBase:GainControl()
    self:_BaseInit()
    self:ScriptInit(true)
end

---@param dt number @ delta time
function XFightBase:Update(dt)

end

---@desc 当前角色是否可执行玩家输入分支；仅限制Commander/AI队友规则，旧玩法保持原行为。
---@return boolean
function XFightBase:CanRunPlayerInput()
    if not self._proxy:Haru2IsCommanderPT() and
        self._proxy:GetCharSwitchMode() ~= ECharSwitchMode.AiTeammate then
        return true
    end
    return self._proxy:GetNpcCharState(self._uuid) == CS.StatusSyncFight.ECharState.Control
end

---@param eventType number
---@param eventArgs userdata
function XFightBase:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.NpcDamage then
        self:OnNpcDamageEvent(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.MagicId, eventArgs.Kind,
                eventArgs.PhysicalDamage, eventArgs.ElementDamage, eventArgs.ElementType, eventArgs.RealDamage, eventArgs.IsCritical, eventArgs.SkillActionId, eventArgs.MagicTags, eventArgs.CustomValue, eventArgs.PartId)
    end
    if eventType == EWorldEvent.NpcCure then
        self:OnNpcCureEvent(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.MagicId, eventArgs.Kind, eventArgs.Value, eventArgs.SkillActionId)
    end
    if eventType == EWorldEvent.NpcCastActionBefore then
        self:OnNpcCastActionBeforeEvent(eventArgs.SkillActionId, eventArgs.LauncherId, eventArgs.TargetId, eventArgs.TargetSceneObjId, eventArgs.IsAbort)
    end
    if eventType == EWorldEvent.NpcSkillBeginBefore then
        self:OnSkillBeginBefore(eventArgs.LauncherNpcUUID, eventArgs.TargetNpcUUID, eventArgs.SkillId, eventArgs.Tags)
    end
    if eventType == EWorldEvent.NpcSkillCastTimeEndBefore then
        self:OnSkillCastTimeEndBefore(eventArgs.LauncherNpcUUID, eventArgs.SkillId, eventArgs)
    elseif eventType == EWorldEvent.NpcSkillEndBefore then
        self:OnSkillEndBefore(eventArgs.LauncherNpcUUID, eventArgs.SkillId, eventArgs)
    end
    if eventType == EWorldEvent.NpcCastActionAfter then
        self:OnNpcCastActionAfterEvent(eventArgs.SkillActionId, eventArgs.LauncherId, eventArgs.TargetId, eventArgs.TargetSceneObjId, eventArgs.IsAbort)
    end
    if eventType == EWorldEvent.NpcExitAction then
        self:OnNpcExitActionEvent(eventArgs.SkillActionId, eventArgs.LauncherId, eventArgs.TargetId, eventArgs.TargetSceneObjId, eventArgs.IsAbort)
    end
    if eventType == EWorldEvent.NpcGoingDie then
        self:OnNpcGoingDieEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.KillerUUID, eventArgs.MagicId, eventArgs.DeathType, eventArgs.DeathId, eventArgs.ReviveType, eventArgs.ReviveId)
    end
    if eventType == EWorldEvent.NpcDying then
        self:OnNpcDyingEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.KillerUUID, eventArgs.MagicId, eventArgs.DeathType, eventArgs.DeathId, eventArgs.ReviveType, eventArgs.ReviveId)
    end
    if eventType == EWorldEvent.NpcDie then
        self:OnNpcDieEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.KillerUUID, eventArgs.MagicId, eventArgs.DeathType, eventArgs.DeathId, eventArgs.ReviveType, eventArgs.ReviveId)
    end
    if eventType == EWorldEvent.NpcWaitRevive then
        self:OnNpcWaitReviveEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.KillerUUID, eventArgs.MagicId, eventArgs.DeathType, eventArgs.DeathId, eventArgs.ReviveType, eventArgs.ReviveId)
    end
    if eventType == EWorldEvent.NpcWaitRescue then
        self:OnNpcWaitRescueEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.KillerUUID, eventArgs.MagicId, eventArgs.DeathType, eventArgs.DeathId, eventArgs.ReviveType, eventArgs.ReviveId)
    end
    if eventType == EWorldEvent.OnNpcBeginRescue then
        self:OnNpcBeginRescueEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.RescuerUUID)
    end
    if eventType == EWorldEvent.OnNpcEndRescue then
        self:OnNpcEndRescueEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.RescuerUUID)
    end
    if eventType == EWorldEvent.NpcRevive then
        self:OnNpcReviveEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer)
    end
    if eventType == EWorldEvent.NpcLoadComplete then
        self:OnNpcLoadCompleteEvent(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer)
    end
    if eventType == EWorldEvent.Behavior2ScriptMsg then
        self:OnBehavior2ScriptMsgEvent(eventArgs.NpcUUID, eventArgs.MsgType, eventArgs.IntList, eventArgs.FloatList)
    end
    if eventType == EWorldEvent.NpcAddBuff then
        self:OnNpcAddBuffEvent(eventArgs.CasterUUID, eventArgs.NpcUUID, eventArgs.BuffTableId, eventArgs.BuffKinds, eventArgs.BuffId)
    end
    if eventType == EWorldEvent.NpcRemoveBuff then
        self:OnNpcRemoveBuffEvent(eventArgs.CasterUUID, eventArgs.NpcUUID, eventArgs.BuffTableId, eventArgs.BuffKinds, eventArgs.BuffId)
    end
    if eventType == EWorldEvent.MissileHit then
        self:OnMissileHitEvent(eventArgs.MissileUUID, eventArgs.TargetUUID, eventArgs.LauncherUUID)
    end
    if eventType == EWorldEvent.MissileDead then
        self:OnMissileDeadEvent(eventArgs.MissileUUID)
    end
    if eventType == EWorldEvent.MissileCreate then
        self:OnMissileCreateEvent(eventArgs.MissileUUID)
    end
    if eventType == EWorldEvent.OnMissileColliderNpc then
        self:OnMissileColliderNpc(eventArgs.ContextId, eventArgs.MissileUUID, eventArgs.LauncherNpcUUID, eventArgs.TargetNpcUUID, eventArgs.Result, eventArgs.Type)
    end
    if eventType == EWorldEvent.NpcEnterMissileTrigger then
        self:OnNpcEnterMissile(eventArgs.TriggerMissileUUID, eventArgs.TargetNpcUUID, eventArgs.LauncherUUID)
    end
    if eventType == EWorldEvent.NpcExitMissileTrigger then
        self:OnNpcExitMissile(eventArgs.TriggerMissileUUID, eventArgs.TargetNpcUUID, eventArgs.LauncherUUID)
    end
    if eventType == EWorldEvent.MissileEnterMissileTrigger then
        self:OnMissileEnterMissile(eventArgs.TriggerMissileUUID, eventArgs.TriggerLauncherUUID, eventArgs.TargetMissileUUID, eventArgs.TargetLauncherUUID)
    end
    if eventType == EWorldEvent.MissileExitMissileTrigger then
        self:OnMissileExitMissile(eventArgs.TriggerMissileUUID, eventArgs.TriggerLauncherUUID, eventArgs.TargetMissileUUID, eventArgs.TargetLauncherUUID)
    end
    if eventType == EWorldEvent.MissileHitPart then
        self:OnMissileHitPart(eventArgs.LauncherUUID, eventArgs.TargetUUID, eventArgs.MissileId,
            eventArgs.PartConfigId, eventArgs.PartId, eventArgs.PartTags, eventArgs.BoneName)
    end
    if eventType == EWorldEvent.NpcCalcDamageBefore then
        self:BeforeDamageCalc(eventArgs)
    end
    if eventType == EWorldEvent.NpcChangeDamageBeforeCalc then
        self:ChangeDamageBeforeCalc(eventArgs)
    end
    if eventType == EWorldEvent.NpcCalcDamageAfter then
        self:AfterDamageCalc(eventArgs)
    end
    if eventType == EWorldEvent.NpcCalcCureBefore then
        self:BeforeCureCalc(eventArgs)
    end
    if eventType == EWorldEvent.NpcCalcCureAfter then
        self:AfterCureCalc(eventArgs)
    end
    if eventType == EWorldEvent.NpcAddProtector then
        self:XNpcAddProtectorArgs(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.Value, eventArgs.TotalValue, eventArgs.MagicId)
    end
    if eventType == EWorldEvent.NpcHurtProtector then
        self:XNpcHurtProtectorArgs(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.Value, eventArgs.TotalValue)
    end
    if eventType == EWorldEvent.NpcChangeProtector then
        self:XNpcChangeProtectorArgs(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.Value, eventArgs.TotalValue)
    end
    if eventType == EWorldEvent.NpcDodge then
        self:OnNpcDodge(eventArgs.SourceUUID, eventArgs.AttackerUUID, eventArgs.Type, eventArgs.MissileTemplateId)
    end
    if eventType == EWorldEvent.NpcBrokenBefore then
        self:OnNpcBrokenBefore(eventArgs.LauncherUUID, eventArgs.TargetUUID, eventArgs.MagicId)
    end
    if eventType == EWorldEvent.NpcBrokenAfter then
        self:OnNpcBrokenAfter(eventArgs.LauncherUUID, eventArgs.TargetUUID, eventArgs.MagicId)
    end
    if eventType == EWorldEvent.NpcRecoverBrokenBefore then
        self:OnNpcRecoverBrokenBefore(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcRecoverBrokenAfter then
        self:OnNpcRecoverBrokenAfter(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcOverDriveFull then
        self:OnNpcOverDriveFull(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcEnterOverDrive then
        self:OnNpcEnterOverDrive(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcODBreakBefore then
        self:OnNpcODBreakBefore(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcODBreakAfter then
        self:OnNpcODBreakAfter(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcODExitBreakAfter then
        self:OnNpcODExitBreakAfter(eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcSkillActionEnd then
        self:OnNpcSkillActionEnd(eventArgs.SourceUUID, eventArgs.SkillId, eventArgs.SkillActionId, eventArgs.IsAbort)
    end
    if eventType == EWorldEvent.ActionStayTimeOut then
        self:OnActionStayTimeOut(eventArgs.NpcUUID, eventArgs.ActionId)
    end
    if eventType == EWorldEvent.CharStayStateChanged then
        self:OnCharStayStateChanged(eventArgs.NpcUUID, eventArgs.State, eventArgs.Position)
    end
    if eventType == EWorldEvent.RelinkPlayerNpcReplaced then
        self:OnRelinkPlayerNpcReplaced(eventArgs.ControllerId, eventArgs.OldNpcUUID, eventArgs.NewNpcUUID, eventArgs.NpcId)
    end
    if eventType == EWorldEvent.SwitchChar then
        self:OnSwitchChar(eventArgs.OutNpcUUID, eventArgs.InNpcUUID, eventArgs.KeyId, eventArgs.SwitchContext)
    end
    if eventType == EWorldEvent.KeyOperation then
        self:OnKeyOperation(eventArgs.KeyId, eventArgs.IsDown)
    end
    if eventType == EWorldEvent.ComboAttackExit then
        self:OnComboAttackExit(eventArgs.Source)
    end
    if eventType == EWorldEvent.BreakPursuitCountDownFinish then
        self:OnBreakPursuitCountDownFinish(eventArgs.PlayerUUID, eventArgs.State)
    end
    if eventType == EWorldEvent.BreakPursuitStateChanged then
        self:OnBreakPursuitStateChanged(eventArgs.PlayerUUID, eventArgs.PrevState, eventArgs.NextState)
    end
    if eventType == EWorldEvent.Haru2ShowPBPanel then
        self:OnHaru2ShowPBPanel(eventArgs.PlayerUUID, eventArgs.PanelType)
    end
    if eventType == EWorldEvent.Haru2PBAtkTargetListInitAfter then
        self:Haru2OnPBAtkTargetListInitAfter()
    end
    if eventType == EWorldEvent.Haru2PBAtkTargetListEmptyAfter then
        self:Haru2OnPBAtkTargetListEmptyAfter()
    end
    if eventType == EWorldEvent.PowerTimeCountDownFinish then
        self:OnPowerTimeCountDownFinish(eventArgs.PlayerUUID, eventArgs.State)
    end
    if eventType == EWorldEvent.PowerTimeStateChanged then
        self:OnPowerTimeStateChanged(eventArgs.PlayerUUID, eventArgs.PrevState, eventArgs.NextState)
    end
    if eventType == EWorldEvent.PowerTimeEnergyChanged then
        self:OnPowerTimeEnergyChanged(eventArgs.PlayerUUID, eventArgs.CurrentEnergy, eventArgs.MaxEnergy, eventArgs.Delta)
    end
    if eventType == EWorldEvent.NpcEnergyChange then
        self:OnNpcEnergyChange(eventArgs.NpcId, eventArgs.AttribType, eventArgs.Delta)
    end
    if eventType == EWorldEvent.Haru2ShowPTPanel then
        self:OnHaru2ShowPTPanel(eventArgs.PlayerUUID, eventArgs.PanelType, eventArgs.ComboStage, eventArgs.CurrentEnergy, eventArgs.MaxEnergy)
    end
    if eventType == EWorldEvent.PtRateLevelChanged then
        self:Haru2OnPTRankChangeAfter(eventArgs.OldLevel, eventArgs.NewLevel)
    end
    if eventType == EWorldEvent.Haru2PTButtonClick then
        self:OnHaru2PTButtonClick(eventArgs.ButtonType)
    end
    if eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent then
        self:OnNpcSkillActionKeyframeSendEvent(eventArgs.LauncherUUID,eventArgs.EventName,eventArgs.SkillActionId,eventArgs.KeyframeId,eventArgs.SkillId)
    end
    if eventType == EWorldEvent.NpcTeamWorkSkillCast then
        self:OnNpcTeamWorkSkillCast(eventArgs.SourceUUID, eventArgs.Camp, eventArgs.SkillId, eventArgs.ChainCount)
    end
    if eventType == EWorldEvent.NpcTeamWorkSkillChainCountChange then
         self:OnNpcTeamWorkSkillChainCountChange(eventArgs.SourceUUID, eventArgs.Camp, eventArgs.ChainCount)
    end
    if eventType == EWorldEvent.NpcCounterSuccess then
        self:OnNpcCounterSuccess(eventArgs.TriggerNpcUUID, eventArgs.CounterNpcUUID, eventArgs.TriggerTag, eventArgs.CounterTag)
    end
    if eventType == EWorldEvent.NpcAfterSyncCounterSuccess then
        self:OnNpcAfterSyncCounterSuccess(eventArgs.TriggerNpcUUID, eventArgs.CounterNpcUUID, eventArgs.TriggerTag, eventArgs.CounterTag)
    end
    if eventType == EWorldEvent.NpcBeforeTriggerCounter then
        self:OnNpcBeforeTriggerCounter(eventArgs.TriggerNpcUUID, eventArgs.CounterNpcUUID, eventArgs.TriggerTag, eventArgs.CounterTag, eventArgs.TriggerMissileTemplateId, eventArgs.TriggerMissileUUID, eventArgs.ContextId)
    end
    if eventType == EWorldEvent.NpcAfterTriggerCounter then
        self:OnNpcAfterTriggerCounter(eventArgs.TriggerNpcUUID, eventArgs.CounterNpcUUID, eventArgs.TriggerTag, eventArgs.CounterTag)
    end
    if eventType == EWorldEvent.NpcCounterSuccessBroadcast then
        self:OnNpcCounterSuccessBroadcast(eventArgs.TriggerNpcUUID, eventArgs.CounterNpcUUID,
                eventArgs.TriggerMissileUUID, eventArgs.TriggerMissileTemplateId,
                eventArgs.CounterMissileUUID, eventArgs.CounterMissileTemplateId,
                eventArgs.TriggerTag, eventArgs.CounterTag)
    end
    if eventType == EWorldEvent.NpcWrestleStart then
        self:OnNpcWrestleStart(eventArgs.LauncherUUID, eventArgs.TargetUUID, eventArgs.Succeed)
    end
    if eventType == EWorldEvent.NpcWrestleLocked then
        self:OnNpcWrestleLocked(eventArgs.LauncherUUID, eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcWrestleReversal then
        self:OnNpcWrestleReversal(eventArgs.LauncherUUID, eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcWrestlePursuit then
        self:OnNpcWrestlePursuit(eventArgs.LauncherUUID, eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcMultiParryStart then
        self:OnNpcMultiParryStart(eventArgs.LauncherUUID, eventArgs.TargetUUID, eventArgs.Succeed)
    end
    if eventType == EWorldEvent.NpcMultiParrySucceed then
        self:OnNpcMultiParrySucceed(eventArgs.LauncherUUID, eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcMultiParryFail then
        self:OnNpcMultiParryFail(eventArgs.LauncherUUID, eventArgs.TargetUUID)
    end
    -- 角力2.0
    if eventType == EWorldEvent.Wrestle2Start then
        self:OnWrestle2Start(eventArgs.BossUUID, eventArgs.TRoleUUID, eventArgs.WrestleId, eventArgs.IsResume)
    end
    if eventType == EWorldEvent.Wrestle2StageChanged then
        self:OnWrestle2StageChanged(eventArgs.Stage, eventArgs.BossUUID, eventArgs.TRoleUUID, eventArgs.WrestleId, eventArgs.PunishTierIndex, eventArgs.PlayerAdvantage, eventArgs.IsResume)
    end
    if eventType == EWorldEvent.Wrestle2Result then
        self:OnWrestle2Result(eventArgs.BossUUID, eventArgs.TRoleUUID, eventArgs.WrestleId, eventArgs.Result, eventArgs.FailReason)
    end
    if eventType == EWorldEvent.Wrestle2BossEndPerformEnd then
        self:OnWrestle2BossEndPerformEnd(eventArgs.BossUUID, eventArgs.ActionId, eventArgs.IsBossLocalControl)
    end
    if eventType == EWorldEvent.Wrestle2End then
        self:OnWrestle2End(eventArgs.BossUUID, eventArgs.TRoleUUID, eventArgs.WrestleId, eventArgs.Result, eventArgs.FailReason, eventArgs.AbortReason)
    end
    if eventType == EWorldEvent.Wrestle2NonTParryStart then
        self:OnWrestle2NonTParryStart(eventArgs.BossUUID, eventArgs.WrestleId, eventArgs.TriggerRoleUUID, eventArgs.IsResume)
    end
    if eventType == EWorldEvent.Wrestle2NonTParryEnd then
        self:OnWrestle2NonTParryEnd()
    end
    if eventType == EWorldEvent.Wrestle2NonTParryCountChanged then
        self:OnWrestle2NonTParryCountChanged(eventArgs.Count, eventArgs.IsResume)
    end
    if eventType == EWorldEvent.NpcGuardianAngelConsume then
        self:OnNpcGuardianAngelConsume(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.BuffTemplateId)
    end
    if eventType == EWorldEvent.FullChainSkillStart then
        self:OnFullChainSkillStart(eventArgs.GamePlayActive, eventArgs.IsInChain, eventArgs.ChainRemainTime, eventArgs.ChainNpcList, eventArgs.ChainLevel, eventArgs.CurChainStartNpcId)
    end
    if eventType == EWorldEvent.FullChainSkillEnd then
        self:OnFullChainSkillEnd(eventArgs.GamePlayActive, eventArgs.IsInChain, eventArgs.ChainRemainTime, eventArgs.ChainNpcList, eventArgs.ChainLevel, eventArgs.CurChainEndNpcId)
    end
    if eventType == EWorldEvent.CastFullChainFinalSkill then
        self:OnCastFullChainFinalSkill(eventArgs.GamePlayActive, eventArgs.IsInChain, eventArgs.ChainRemainTime, eventArgs.ChainNpcList, eventArgs.ChainLevel)
    end
    if eventType == EWorldEvent.CastTwoChainSkill then
        self:OnCastTwoChainSkill(eventArgs.ChainLevel, eventArgs.ChainNpcList)
    end
    if eventType == EWorldEvent.FullChainStageEnd then
        self:OnFullChainStageEnd(eventArgs.GamePlayActive, eventArgs.IsInChain, eventArgs.ChainRemainTime, eventArgs.ChainNpcList, eventArgs.ChainLevel, eventArgs.IsForceEnd)
    end
    if eventType == EWorldEvent.EnterFullChainHyperCompute then
        self:OnEnterFullChainHyperCompute(eventArgs.IsResume)
    end
    if eventType == EWorldEvent.FullChainHyperComputeEnd then
        self:OnFullChainHyperComputeEnd(eventArgs.IsForceEnd)
    end
    if eventType == EWorldEvent.FullChainShowStart then
        self:OnFullChainShowStart(eventArgs.GamePlayActive, eventArgs.ChainNpcList, eventArgs.ChainLevel)
    end
    if eventType == EWorldEvent.OnNpcBeHitBegin then
        self:OnNpcBeHitBegin(eventArgs.LauncherUUID, eventArgs.TargetUUID, eventArgs.HitType)
    end
    if eventType == EWorldEvent.StateTreeTask then
        self:StateTreeTask(eventArgs.NpcUUID, eventArgs.ContextId, eventArgs.EventName)
    end
    if eventType == EWorldEvent.RelinkPartDamage then
        self:OnRelinkPartDamage(eventArgs.Attacker, eventArgs.Target, eventArgs.PartId, eventArgs.DestructionValue)
    end
    if eventType == EWorldEvent.RelinkPartStateChange then
        self:OnRelinkPartStateChange(eventArgs.Attacker, eventArgs.Target, eventArgs.PartId, eventArgs.OldState, eventArgs.NewState, eventArgs.IsLocal)
    end
    if eventType == EWorldEvent.RelinkDamageBoostChanged then
        self:OnRelinkDamageBoostChanged(eventArgs.TargetUUID, eventArgs.BoostPercent)
    end
    -- 战斗状态
    if eventType == EWorldEvent.CombatStateChange then
        self:OnCombatStateChange(eventArgs.InCombat)
    end
    if eventType == EWorldEvent.FightHuntQteStatusMsg then
        self:OnFightHuntQteStatus(eventArgs.Status)
    end
    -- 关卡
    if eventType == EWorldEvent.EnterLevel then
        self:OnEnterLevel(eventArgs.NpcUUID, eventArgs.IsPlayer, eventArgs.IsMasterPlayer, eventArgs.LevelId)
    end
    if eventType == EWorldEvent.LeaveLevel then
        self:OnLeaveLevel(eventArgs.NpcUUID, eventArgs.IsPlayer, eventArgs.IsMasterPlayer, eventArgs.LevelId)
    end
    if eventType == EWorldEvent.LevelCreateNpc then
        self:OnLevelCreateNpc(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer)
    end
    if eventType == EWorldEvent.LevelDestroyNpc then
        self:OnLevelDestroyNpc(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer)
    end
    if eventType == EWorldEvent.FinishInstLevel then
        self:OnFinishInstLevel(eventArgs.LevelId)
    end
    if eventType == EWorldEvent.LoadSceneObjectSuccess then
        self:OnLoadSceneObjectSuccess(eventArgs.PlaceId, eventArgs.UUID)
    end
    if eventType == EWorldEvent.MasterControllerChanged then
        self:OnMasterControllerChanged(eventArgs.LevelId)
    end
    if eventType == EWorldEvent.PlayerLeaveLevel then
        self:OnPlayerLeaveLevel(eventArgs.PlayerId, eventArgs.IsMasterPlayer, eventArgs.LastLevelId, eventArgs.NextLevelId)
    end
    if eventType == EWorldEvent.PlayerSwitchLevelComplete then
        self:OnPlayerSwitchLevelComplete(eventArgs.PlayerId, eventArgs.IsMasterPlayer, eventArgs.LastLevelId, eventArgs.NextLevelId)
    end
    -- Npc削韧/输入
    if eventType == EWorldEvent.NpcBreak then
        self:OnNpcBreak(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.MagicId, eventArgs.BreakValue, eventArgs.SkillActionId)
    end
    if eventType == EWorldEvent.NpcCastActionByInputActionBefore then
        self:OnNpcCastActionByInputActionBefore(eventArgs.ContextId, eventArgs.SkillId, eventArgs.LauncherUUID)
    end
    -- Npc交互
    if eventType == EWorldEvent.NpcInteractStart then
        self:OnNpcInteractStart(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.TargetActorType, eventArgs.TargetPlaceId, eventArgs.Type, eventArgs.OptionId)
    end
    if eventType == EWorldEvent.NpcInteractStop then
        self:OnNpcInteractStop(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.TargetActorType, eventArgs.TargetPlaceId, eventArgs.Type, eventArgs.OptionId)
    end
    if eventType == EWorldEvent.NpcInteractComplete then
        self:OnNpcInteractComplete(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.TargetActorType, eventArgs.TargetPlaceId, eventArgs.Type, eventArgs.OptionId)
    end
    if eventType == EWorldEvent.NpcInteractCountDownFinish then
        self:OnNpcInteractCountDownFinish(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.TargetActorType, eventArgs.TargetPlaceId, eventArgs.Type, eventArgs.OptionId, eventArgs.AutoTriggerOnFinish)
    end
    -- Npc状态变化
    if eventType == EWorldEvent.NpcActionStateChange then
        self:OnNpcActionStateChange(eventArgs.NpcUUID, eventArgs.PrevState, eventArgs.NextState)
    end
    if eventType == EWorldEvent.NpcJumpStateChange then
        self:OnNpcJumpStateChange(eventArgs.NpcUUID, eventArgs.PrevState, eventArgs.NextState)
    end
    if eventType == EWorldEvent.NpcMoveTypeChange then
        self:OnNpcMoveTypeChange(eventArgs.NpcUUID, eventArgs.PrevType, eventArgs.NextType)
    end
    if eventType == EWorldEvent.NpcEnterSceneRegion then
        self:OnNpcEnterSceneRegion(eventArgs.NpcUUID, eventArgs.RegionId, eventArgs.GroupId, eventArgs.IsSwitch)
    end
    if eventType == EWorldEvent.NpcExitSceneRegion then
        self:OnNpcExitSceneRegion(eventArgs.NpcUUID, eventArgs.RegionId, eventArgs.GroupId, eventArgs.IsSwitch)
    end
    if eventType == EWorldEvent.NpcMoveByCmdFinish then
        self:OnNpcMoveByCmdFinish(eventArgs.NpcUUID)
    end
    if eventType == EWorldEvent.NpcFightInfoRecorderDataChanged then
        self:OnNpcFightInfoRecorderDataChanged(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer)
    end
    -- 仇恨
    if eventType == EWorldEvent.NpcAddThreat then
        self:OnNpcAddThreat(eventArgs.NpcUUID, eventArgs.TargetUUID, eventArgs.Threat)
    end
    if eventType == EWorldEvent.NpcRemoveThreat then
        self:OnNpcRemoveThreat(eventArgs.NpcUUID, eventArgs.TargetUUID)
    end
    if eventType == EWorldEvent.NpcClearThreatList then
        self:OnNpcClearThreatList(eventArgs.NpcUUID)
    end
    if eventType == EWorldEvent.NpcAddForceThreat then
        self:OnNpcAddForceThreat(eventArgs.NpcUUID, eventArgs.TargetUUID, eventArgs.MagicId)
    end
    if eventType == EWorldEvent.NpcRemoveForceThreat then
        self:OnNpcRemoveForceThreat(eventArgs.NpcUUID, eventArgs.TargetUUID, eventArgs.MagicId)
    end
    -- 索敌/锁定
    if eventType == EWorldEvent.SearchTargetReleased then
        self:OnSearchTargetReleased(eventArgs.UID, eventArgs.BelongingUUID)
    end
    if eventType == EWorldEvent.LockTargetChanged then
        self:OnLockTargetChanged(eventArgs.LockTargetType, eventArgs.LastTargetUID, eventArgs.CurTargetUID)
    end
    if eventType == EWorldEvent.SearchTargetBeSearchStatusChanged then
        self:OnSearchTargetBeSearchStatusChanged(eventArgs.TargetUID, eventArgs.CanBeSearch, eventArgs.RecoverLockType)
    end
    -- 人称/技能UI帧事件
    if eventType == EWorldEvent.PlayerPersonModeChanged then
        self:OnPlayerPersonModeChanged(eventArgs.IsFirstPersonMode)
    end
    if eventType == EWorldEvent.NpcSkillActionKeyframeSendUIEvent then
        self:OnNpcSkillActionKeyframeSendUIEvent(eventArgs.LauncherId, eventArgs.EventName, eventArgs.EventId, eventArgs.EventUiType, eventArgs.SendUiTipsSyncType)
    end
    -- 角力2.0反击QTE
    if eventType == EWorldEvent.Wrestle2CounterQte then
        self:OnWrestle2CounterQte(eventArgs.Show)
    end
    if eventType == EWorldEvent.Wrestle2CounterQteClick then
        self:OnWrestle2CounterQteClick(eventArgs.PlayerUUID)
    end
    if eventType == EWorldEvent.Wrestle2ActiveQte then
        self:OnWrestle2ActiveQte(eventArgs.Show)
    end
    if eventType == EWorldEvent.Wrestle2ProgressEvent then
        self:OnWrestle2ProgressEvent(eventArgs.PrevAdvantage, eventArgs.CurAdvantage, eventArgs.RoleActiveIndices, eventArgs.RoleDeactiveIndices, eventArgs.BossActiveIndices, eventArgs.BossDeactiveIndices, eventArgs.BossUUID, eventArgs.TRoleUUID)
    end
    -- 投票跳过（剧情演出）：会话开始/结束由 Lua 主动调 SkipVoteBegin/SkipVoteEnd 接口驱动，不走事件回调
    if eventType == EWorldEvent.SkipVoteChanged then
        self:OnSkipVoteChanged(eventArgs.VotedCount, eventArgs.TargetCount)
    end
    if eventType == EWorldEvent.SkipVotePassed then
        self:OnSkipVotePassed()
    end
    -- PT评分/破韧追击目标
    if eventType == EWorldEvent.PtRateValueChanged then
        self:OnPtRateValueChanged(eventArgs.PlayerUUID, eventArgs.Value, eventArgs.Level, eventArgs.LevelMin, eventArgs.LevelMax, eventArgs.Delta, eventArgs.DropPending, eventArgs.ShowPanel, eventArgs.SettlementCompleted)
    end
    if eventType == EWorldEvent.Haru2PBAtkTargetChangedAfter then
        self:OnHaru2PBAtkTargetChangedAfter(eventArgs.TargetUUID, eventArgs.IsTarget)
    end
    -- Actor/场景物件
    if eventType == EWorldEvent.ActorTrigger then
        self:OnActorTrigger(eventArgs.EnteredActorUUID, eventArgs.TriggerHolderUUID, eventArgs.HostSceneObjectPlaceId, eventArgs.HostNpcPlaceId, eventArgs.TouchType, eventArgs.TriggerId, eventArgs.TriggerState)
    end
    if eventType == EWorldEvent.ActorInteractableDestroyed then
        self:OnActorInteractableDestroyed(eventArgs.ActorUUID, eventArgs.NpcPlaceId, eventArgs.SceneObjectPlaceId)
    end
    if eventType == EWorldEvent.SceneObjectMoveStop then
        self:OnSceneObjectMoveStop(eventArgs.SceneObjectId, eventArgs.MoveState, eventArgs.FromNodeId, eventArgs.ToNodeId)
    end
    if eventType == EWorldEvent.SceneObjectActionFinish then
        self:OnSceneObjectActionFinish(eventArgs.SceneObjectId, eventArgs.ActionId)
    end
    -- 剧情
    if eventType == EWorldEvent.DramaBegin then
        self:OnDramaBegin(eventArgs.DramaName)
    end
    if eventType == EWorldEvent.DramaFinish then
        self:OnDramaFinish(eventArgs.DramaName, eventArgs.ReturnValue, eventArgs.HistoryDecisionDict)
    end
    if eventType == EWorldEvent.DramaCaptionBegin then
        self:OnDramaCaptionBegin(eventArgs.CaptionName)
    end
    if eventType == EWorldEvent.DramaCaptionEnd then
        self:OnDramaCaptionEnd(eventArgs.CaptionName)
    end
    if eventType == EWorldEvent.DramaInterTitleDialogBegin then
        self:OnDramaInterTitleDialogBegin(eventArgs.InterTitleDialogId)
    end
    if eventType == EWorldEvent.DramaInterTitleDialogEnd then
        self:OnDramaInterTitleDialogEnd(eventArgs.InterTitleDialogId)
    end
    if eventType == EWorldEvent.DramaPlay then
        self:OnDramaPlay(eventArgs.DramaName)
    end
    if eventType == EWorldEvent.DramaSignalAction then
        self:OnDramaSignalAction(eventArgs.DramaName, eventArgs.ActionType)
    end
    if eventType == EWorldEvent.DramaSignalEvent then
        self:OnDramaSignalEvent(eventArgs.DramaName, eventArgs.EventType, eventArgs.EventParam)
    end
    -- 任务
    if eventType == EWorldEvent.QuestPopupClosed then
        self:OnQuestPopupClosed(eventArgs.QuestId, eventArgs.PopupType)
    end
    if eventType == EWorldEvent.QuestVarChange then
        self:OnQuestVarChange(eventArgs.QuestId, eventArgs.VarName, eventArgs.VarType)
    end
    if eventType == EWorldEvent.QuestObjectiveComplete then
        self:OnQuestObjectiveComplete(eventArgs.QuestId, eventArgs.StepId, eventArgs.ObjectiveId)
    end
    if eventType == EWorldEvent.QuestObjectiveDeliverItemsSuccess then
        self:OnQuestObjectiveDeliverItemsSuccess(eventArgs.QuestId, eventArgs.QuestObjectiveId)
    end
    -- 短信
    if eventType == EWorldEvent.ShortMessageReadComplete then
        self:OnShortMessageReadComplete(eventArgs.MessageId)
    end
    -- 服务端条件检查
    if eventType == EWorldEvent.ConditionCheckTrigger then
        self:OnConditionCheckTrigger(eventArgs.ConditionType)
    end
    -- UI
    if eventType == EWorldEvent.UiClose then
        self:OnUiClose(eventArgs.UiName, eventArgs.IntParams)
    end
    if eventType == EWorldEvent.NarrativeComplete then
        self:OnNarrativeComplete(eventArgs.NarrativeId)
    end
    if eventType == EWorldEvent.SendUIEvent then
        self:OnSendUIEvent(eventArgs.EventId, eventArgs.EventUseType, eventArgs.UUId)
    end
    -- 拍照
    if eventType == EWorldEvent.TakePhotoComplete then
        self:OnTakePhotoComplete(eventArgs.DetectedNpcPlaceIdList, eventArgs.DetectedSoPlaceIdList, eventArgs.PhotoId)
    end
    if eventType == EWorldEvent.ExitPhotograph then
        self:OnExitPhotograph()
    end
    if eventType == EWorldEvent.PhotographFilterChanged then
        self:OnPhotographFilterChanged(eventArgs.PhotoFilterId, eventArgs.FilterId)
    end
    if eventType == EWorldEvent.TakePhotoSilentComplete then
        self:OnTakePhotoSilentComplete(eventArgs.ShotId, eventArgs.PhotoId)
    end
    if eventType == EWorldEvent.SeverAttackAimTargetEnter then
        self:OnSeverAttackAimTargetEnter(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.BoneName, eventArgs.LockTargetUID)
    end
    if eventType == EWorldEvent.SeverAttackAimTargetExit then
        self:OnSeverAttackAimTargetExit(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.BoneName, eventArgs.LockTargetUID)
    end
    if eventType == EWorldEvent.CommanderShootingAimTargetEnter then
        self:OnCommanderShootingAimTargetEnter(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.BoneName, eventArgs.LockTargetUID)
    end
    if eventType == EWorldEvent.CommanderShootingAimTargetExit then
        self:OnCommanderShootingAimTargetExit(eventArgs.NpcId, eventArgs.NpcPlaceId, eventArgs.NpcKind, eventArgs.IsPlayer, eventArgs.BoneName, eventArgs.LockTargetUID)
    end
    -- 大世界探索
    if eventType == EWorldEvent.ExplorationScanAbilityStateChanged then
        self:OnExplorationScanAbilityStateChanged(eventArgs.State)
    end
    if eventType == EWorldEvent.SceneObjectBeCollected then
        self:OnSceneObjectBeCollected(eventArgs.CollectableType, eventArgs.PlaceId, eventArgs.BaseId, eventArgs.LevelId)
    end
    if eventType == EWorldEvent.ScanPlusAbilitySearchedTargetChanged then
        self:OnScanPlusAbilitySearchedTargetChanged(eventArgs.SearchInfoId)
    end
    if eventType == EWorldEvent.ScanPlusAbilitySearchStateChanged then
        self:OnScanPlusAbilitySearchStateChanged(eventArgs.SearchState, eventArgs.SearchInfoId)
    end
    -- MiniGame
    if eventType == EWorldEvent.MiniGameStateChanged then
        self:OnMiniGameStateChanged(eventArgs.InstanceId, eventArgs.ConfigId, eventArgs.State, eventArgs.ModeType)
    end
    if eventType == EWorldEvent.MiniGameCompleted then
        self:OnMiniGameCompleted(eventArgs.InstanceId, eventArgs.ConfigId, eventArgs.Result, eventArgs.ResultCode)
    end
    -- 连锁玩法
    if eventType == EWorldEvent.FullChainStateChange then
        self:OnFullChainStateChange(eventArgs.GameplayActive, eventArgs.CurFullChainState, eventArgs.ChainRemainTime, eventArgs.ChainNpcList, eventArgs.ChainLevel)
    end
    -- 机制条
    if eventType == EWorldEvent.MechanismBarStateChange then
        self:OnMechanismBarStateChange(eventArgs)
    end
    if eventType == EWorldEvent.MechanismStart then
        self:OnMechanismStart(eventArgs.Id)
    end
    if eventType == EWorldEvent.MechanismStop then
        self:OnMechanismStop(eventArgs.Id)
    end
    -- 肉鸽6
    if eventType == EWorldEvent.Theatre6NpcAttribChange then
        self:OnTheatre6NpcAttribChange(eventArgs.NpcId, eventArgs.AttribType, eventArgs.Delta)
    end
    if eventType == EWorldEvent.Theatre6NpcEnergyChange then
        self:OnTheatre6NpcEnergyChange(eventArgs.NpcId, eventArgs.EnergyType, eventArgs.Delta)
    end
    if eventType == EWorldEvent.Theatre6WrestleRollDiceEnd then
        self:OnTheatre6WrestleRollDiceEnd(eventArgs.WinnerUUID, eventArgs.Diff)
    end
    if eventType == EWorldEvent.Theatre6DodgeRollDiceEnd then
        self:OnTheatre6DodgeRollDiceEnd(eventArgs.LauncherUUID, eventArgs.WinnerUUID)
    end
    -- 躲猫猫
    if eventType == EWorldEvent.MouseHunterMouseDropCheese then
        self:OnMouseHunterMouseDropCheese(eventArgs.NpcUUID)
    end
    if eventType == EWorldEvent.MouseHunterMouseTakingEnd then
        self:OnMouseHunterMouseTakingEnd(eventArgs.ItemBoxPlaceId, eventArgs.NpcUUID)
    end
    -- 重炮射击
    if eventType == EWorldEvent.GameplayEnterHeavyArtilleryFire then
        self:OnGameplayEnterHeavyArtilleryFire()
    end
    if eventType == EWorldEvent.GameplayLeaveHeavyArtilleryFire then
        self:OnGameplayLeaveHeavyArtilleryFire()
    end
    if eventType == EWorldEvent.GameplayHeavyArtilleryFireTriggerFire then
        self:OnGameplayHeavyArtilleryFireTriggerFire()
    end
    -- Relink引导
    if eventType == EWorldEvent.RelinkGuideFinish then
        self:OnRelinkGuideFinish(eventArgs.GuideId, eventArgs.GuideType)
    end
    -- Haru2头像
    if eventType == EWorldEvent.Haru2SuperQteUIActive then
        self:OnHaru2SuperQteUIActive(eventArgs.NpcUUID, eventArgs.Active)
    end
    if eventType == EWorldEvent.Haru2PortraitPlayStateChange then
        self:OnHaru2PortraitPlayStateChange(eventArgs.PlayState, eventArgs.ComboRemainingTime, eventArgs.ComboTotalTime, eventArgs.ComboCount)
    end
    if eventType == EWorldEvent.Haru2PortraitClick then
        self:OnHaru2PortraitClick(eventArgs.PlayState, eventArgs.KeyId, eventArgs.NpcUUID)
    end
end

---@param eventType number 来自EFightLuaEvent
---@param eventArgs table
function XFightBase:HandleLuaEvent(eventType, eventArgs)
end

function XFightBase:CancelControl()
end

---@desc 生命周期里CleanUp的上一步，可以理解为脚本专用的CleanUp
---@desc 回收前调用
function XFightBase:Terminate()
    self:ClearLuaEvent()
end

--region EventCallBack
---事件注册, Buff脚本需按需求在改方法注册事件响应
function XFightBase:InitEventCallBackRegister()
end

---Npc受到伤害
---@param launcherId number 伤害发起者的UUID
---@param targetId number 伤害目标的UUID
---@param magicId number 伤害Magic的配表Id
---@param kind number 策划定义的伤害类型
---@param physicalDamage number 物理伤害
---@param elementDamage number 元素伤害
---@param elementType number 元素伤害类型
---@param realDamage number 真实伤害
---@param isCritical boolean 是否暴击
---@param skillActionId number 技能Id
---@param MagicTags table Magic配置的Tags
---@param customValue table 自定义值
---@param partId number 部位Id
function XFightBase:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
end

---Npc进行治疗
---@param launcherId number 治疗发起者的UUID
---@param targetId number 治疗目标的UUID
---@param magicId number 治疗Magic的配表Id
---@param kind number 策划定义的伤害类型
---@param value number 治疗值
---@param skillActionId number 技能Id
function XFightBase:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
end

---Npc释放技能前
---@param skillActionId number 技能ID
---@param launcherId number 发动者UUID
---@param targetId number 目标UUID
---@param targetSceneObjId number 目标场景物件PlaceId
---@param isAbort number 目标场景物件PlaceId，仅在技能退出事件中有效？
function XFightBase:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
end

---技能启动前通知
---@param launcherNpcUuid number 技能发起者Npc UUID
---@param targetNpcUuid number 技能启动前目标未确定，固定为0
---@param skillId number 技能Id
---@param tags table 技能标签，C# List，未配置或未导出时为空
function XFightBase:OnSkillBeginBefore(launcherNpcUuid, targetNpcUuid, skillId, tags)
end

---Npc释放技能后
---@param skillActionId number 技能ID
---@param launcherId number 发动者UUID
---@param targetId number 目标UUID
---@param targetSceneObjId number 目标场景物件PlaceId
---@param isAbort number 目标场景物件PlaceId，仅在技能退出事件中有效？
function XFightBase:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
end

---Npc退出技能
---@param skillActionId number 技能ID
---@param launcherId number 发动者UUID
---@param targetId number 目标UUID
---@param targetSceneObjId number 目标场景物件PlaceId
---@param isAbort number 目标场景物件PlaceId，仅在技能退出事件中有效？
function XFightBase:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
end

---Npc将要死亡前
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XFightBase:OnNpcGoingDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
end

---Npc濒死
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XFightBase:OnNpcDyingEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
end

---Npc死亡
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XFightBase:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
end

---Npc等待复活
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XFightBase:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
end

---Npc等待救援
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XFightBase:OnNpcWaitRescueEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
end

---Npc开始救援
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param rescuerUUID number 救援者UUID
function XFightBase:OnNpcBeginRescueEvent(npcUUID, npcPlaceId, npcKind, isPlayer, rescuerUUID)
end

---Npc结束救援
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param rescuerUUID number 救援者UUID
function XFightBase:OnNpcEndRescueEvent(npcUUID, npcPlaceId, npcKind, isPlayer, rescuerUUID)
end

---Npc复活
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XFightBase:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
end

---Npc加载资源完成
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XFightBase:OnNpcLoadCompleteEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
end

---Npc行为树消息
---@param npcUUID number 消息源Npc的UUID
---@param msgType number 消息类型
---@param intList number int参数列表
---@param floatList number float参数列表
function XFightBase:OnBehavior2ScriptMsgEvent(npcUUID, msgType, intList, floatList)
end

---Npc添加Buff
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XFightBase:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
end

---Npc移除Buff
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XFightBase:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
end

---子弹命中NPC
---@param missileUUID number
---@param targetNpcUUID number 子弹目标NpcUUID
---@param launcherNpcUUID number 子弹释放单位NpcUUID
function XFightBase:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
end

---Npc移除Buff
---@param missileUUID number
function XFightBase:OnMissileDeadEvent(missileUUID)
end

---Npc移除Buff
---@param missileUUID number
function XFightBase:OnMissileCreateEvent(missileUUID)
end

---Npc子弹命中
---@param contextId number 伤害上下文Id
---@param missileUUID number
---@param launcherNpcUUID number 发起者NpcUUID
---@param targetNpcUUID number 目标NpcUUID
---@param result EMissileCollideNpcResult 命中结果
---@param type number 命中类型
function XFightBase:OnMissileColliderNpc(contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)
end

---子弹命中Npc部位(权威端派发，不区分目标是否玩家)
---仅派发给子弹发起者，需用 self._proxy:RegisterEventByTarget(EWorldEvent.MissileHitPart, 发起者UUID) 监听
---@param launcherUUID number 子弹发起者NpcUUID
---@param targetUUID number 命中目标NpcUUID
---@param missileId number 子弹配置Id
---@param partConfigId number 目标Npc的部位扩展配置Id(Npc表PartConfigId)，未配置时为0
---@param partId number 命中部位Id
---@param partTags userdata 命中骨骼配置的Tags(C# List<int>，下标从0开始，用 Count 取长度)，命中基础部位骨骼时为nil
---@param boneName string 命中骨骼配置的BoneName，命中基础部位骨骼时为nil
function XFightBase:OnMissileHitPart(launcherUUID, targetUUID, missileId, partConfigId, partId, partTags, boneName)
end

---Npc进入子弹触发区
---@param triggerMissileUUID number 触发器子弹UUID
---@param targetNpcUUID number 目标NpcUUID
---@param launcherUUID number 触发器子弹Launcher UUID
function XFightBase:OnNpcEnterMissile(triggerMissileUUID, targetNpcUUID, launcherUUID)
end

---Npc离开子弹触发区
---@param triggerMissileUUID number 触发器子弹UUID
---@param targetNpcUUID number 目标NpcUUID
---@param launcherUUID number 触发器子弹Launcher UUID
function XFightBase:OnNpcExitMissile(triggerMissileUUID, targetNpcUUID, launcherUUID)
end

---子弹进入子弹触发区
---@param triggerMissileUUID number 触发器子弹UUID
---@param triggerLauncherUUID number 触发器子弹Launcher UUID
---@param targetMissileUUID number 目标子弹UUID
---@param targetLauncherUUID number 目标子弹Launcher UUID
function XFightBase:OnMissileEnterMissile(triggerMissileUUID, triggerLauncherUUID, targetMissileUUID, targetLauncherUUID)
end

---子弹离开子弹触发区
---@param triggerMissileUUID number 触发器子弹UUID
---@param triggerLauncherUUID number 触发器子弹Launcher UUID
---@param targetMissileUUID number 目标子弹UUID
---@param targetLauncherUUID number 目标子弹Launcher UUID
function XFightBase:OnMissileExitMissile(triggerMissileUUID, triggerLauncherUUID, targetMissileUUID, targetLauncherUUID)
end
    
---计算伤害前
---@class BeforeDamageCalcEventArgs
---@field ContextId integer 伤害上下文Id
---@field Launcher number 发起者NpcId
---@field Target number 目标NpcId
---@field Part number 部位ID
---@field Id number MagicId
---@field Kind number 伤害类型
---@field PhysicalPermyriad number 物理伤害倍率 
---@field ElementPermyriad number 元素伤害倍率
---@field HackDamage number 击破伤害基础值
---@field HackPermyriad number 击破倍率
---@field IsCrit bool 是否暴击
---@field ElementType number 元素类型
---@field Additive table 附加值数组 （可更改）
---@field SkillActionId integer 触发伤害的动作Id
---@param eventArgs BeforeDamageCalcEventArgs
function XFightBase:BeforeDamageCalc(eventArgs)
end

---@class ChangeDamageBeforeCalcEventArgs
---@field ContextId int 伤害上下文Id
---@field Launcher number 发起者NpcId
---@field Target number 目标NpcId
---@field Part number 部位ID
---@field Id number MagicId
---@field Kind number 伤害类型
---@field PhysicalPermyriad number 物理伤害倍率
---@field ElementPermyriad number 元素伤害倍率
---@field HackDamage number 击破伤害基础值
---@field HackPermyriad number 击破倍率
---@field IsCrit bool 是否暴击
---@field ElementType number 元素类型
---@field Additive table 附加值数组 （可更改）
---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XFightBase:ChangeDamageBeforeCalc(eventArgs)
end

---计算伤害后
---@class AfterDamageCalcEventArgs
---@field ContextId integer 伤害上下文Id
---@field Launcher number 发起者NpcId
---@field Target number 目标NpcId
---@field Part number 部位ID
---@field Id number MagicId
---@field Kind number 伤害类型
---@field PhysicalDamage number 物理伤害（可更改）
---@field ElementDamage number 元素伤害（可更改）
---@field PhysicalPermyriad number 物理伤害倍率 
---@field ElementPermyriad number 元素伤害倍率 
---@field HackDamage number 击破伤害基础值
---@field HackPermyriad number 击破倍率
---@field FinalHackDamage number 最终破击伤害（可更改）
---@field RealDamage number 真实伤害 （Relink暂时无用）
---@field ElementType number 元素类型
---@field IsCrit bool 是否暴击
---@field SkillActionId integer 触发伤害的动作Id
---@param eventArgs AfterDamageCalcEventArgs
function XFightBase:AfterDamageCalc(eventArgs)
end

---@class BeforeCureCalcEventArgs
---@field Launcher number 发起者NpcId
---@field Target number 目标NpcId
---@field Id number MagicId
---@field AttribType number 参照属性类型
---@field Type number 计算类型
---@field Value number 基础值（可更改）
---@field Permyriad number 倍率（可更改）
---@field Additive table 附加值数组 （可更改）
---计算治疗前
---@param eventArgs BeforeCureCalcEventArgs
function XFightBase:BeforeCureCalc(eventArgs)

end

---@class AfterCureEventArgs
---@field Launcher number 发起者NpcId
---@field Target number 目标NpcId
---@field Id number MagicId
---@field AttribType number 参照属性类型
---@field Type number 计算类型
---@field Value number 基础值
---@field Permyriad number 倍率
---@field FinalValue number FinalValue：计算最终值
---计算治疗后
---@param eventArgs AfterCureEventArgs
function XFightBase:AfterCureCalc(eventArgs)

end

---@param LauncherId number 发起者NpcId
---@param TargetId number 目标NpcId
---@param Value number 获得的护盾值
---@param TotalValue number 当前总护盾值
---@param MagicId number magicId
function XFightBase:XNpcAddProtectorArgs(LauncherId, TargetId, Value, TotalValue, MagicId)

end

---@param LauncherId number 发起者NpcId
---@param TargetId number 目标NpcId
---@param Value number 获得的护盾值
---@param TotalValue number 当前总护盾值
function XFightBase:XNpcHurtProtectorArgs(LauncherId, TargetId, Value, TotalValue)

end

---@param LauncherId number 发起者NpcId
---@param TargetId number 目标NpcId
---@param Value number 获得的护盾值
---@param TotalValue number 当前总护盾值
function XFightBase:XNpcChangeProtectorArgs(LauncherId, TargetId, Value, TotalValue)

end

---@class XNpcDodgeEventArgs
---@field SourceUUID number 触发闪避目标
---@field AttackerUUID number 被闪避目标
---@field Type number 闪避窗口类型
---@field MissileTemplateId number 子弹配置ID
---触发闪避成功
---@param eventArgs XNpcDodgeEventArgs
function XFightBase:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)

end

--region 韧性事件

---Npc破韧前
---@param launcherUUID number 发起者的UUID
---@param targetUUID number 目标的UUID
---@param magicId number Magic的配表Id
function XFightBase:OnNpcBrokenBefore(launcherUUID, targetUUID, magicId)
end

---Npc破韧后
---@param launcherUUID number 发起者的UUID
---@param targetUUID number 目标的UUID
---@param magicId number Magic的配表Id
function XFightBase:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
end

---Npc恢复破韧前
---@param targetUUID number 目标的UUID
function XFightBase:OnNpcRecoverBrokenBefore(targetUUID)
end

---Npc恢复破韧后
---@param targetUUID number 目标的UUID
function XFightBase:OnNpcRecoverBrokenAfter(targetUUID)
end

---Npc OD满
---@param targetUUID number 目标的UUID
function XFightBase:OnNpcOverDriveFull(targetUUID)
end

---Npc 进入OD
---@param targetUUID number 目标的UUID
function XFightBase:OnNpcEnterOverDrive(targetUUID)
end

---Npc OD Break前
---@param targetUUID number 目标的UUID
function XFightBase:OnNpcODBreakBefore(targetUUID)
end

---Npc OD Break后
---@param targetUUID number 目标的UUID
function XFightBase:OnNpcODBreakAfter(targetUUID)
end

---Npc OD 退出Break后
---@param targetUUID number 目标的UUID
function XFightBase:OnNpcODExitBreakAfter(targetUUID)
end

--endregion

---Npc一个SkillAction完成
---@param sourceUUID number 来源UUID
---@param skillId number 技能ID
---@param skillActionId number ActionID
---@param isAbort number 是否打断
function XFightBase:OnNpcSkillActionEnd(sourceUUID, skillId, skillActionId, isAbort)
end

---单位当前Action的留场时间超时
---@param npcUUID number 单位UUID
---@param actionId number ActionId
function XFightBase:OnActionStayTimeOut(npcUUID, actionId)
end

---角色留场状态变化
---@param npcUUID number 单位UUID
---@param state number ECharState
---@param position userdata 坐标
function XFightBase:OnCharStayStateChanged(npcUUID, state, position)
end

---Relink 玩家角色替换结果，需注册 EWorldEvent.RelinkPlayerNpcReplaced
---@param controllerId number 目标玩家控制器 ID
---@param oldNpcUUID number 旧角色 UUID，成功后不应再操作
---@param newNpcUUID number 新角色 UUID；零表示联机请求失败，成功不代表模型已加载完成
---@param npcId number 请求的 NPC 配置 ID
function XFightBase:OnRelinkPlayerNpcReplaced(controllerId, oldNpcUUID, newNpcUUID, npcId)
end

---换人完成
---@param outNpcUUID number 退场角色UUID
---@param inNpcUUID number 登场角色UUID
---@param keyId number ENpcOperationKey
---@param switchContext table 换人上下文
function XFightBase:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
end

---玩家输入
---@param keyId number ENpcOperationKey
---@param isDown boolean 是否按下
function XFightBase:OnKeyOperation(keyId, isDown)
end

---合击退场
---@param source number EHaru2ComboAttackSource
function XFightBase:OnComboAttackExit(source)
end

---破韧追击倒计时结束
---@param playerUUID number 玩家UUID
---@param state EHaru2PBState 破韧追击状态
function XFightBase:OnBreakPursuitCountDownFinish(playerUUID, state)
end

---破韧追击状态发生变化
---@param playerUUID number 玩家UUID
---@param prevState EHaru2PBState 变化前状态
---@param nextState EHaru2PBState 变化后状态
function XFightBase:OnBreakPursuitStateChanged(playerUUID, prevState, nextState)
end

---破韧追击显示换人面板（QTE / 合击）
---@param playerUUID number 玩家UUID
---@param panelType EHaru2PBPanelType 面板类型
function XFightBase:OnHaru2ShowPBPanel(playerUUID, panelType)
end

---可破韧追击目标列表获得第一个元素
function XFightBase:Haru2OnPBAtkTargetListInitAfter()
end

---可破韧追击目标列表清空
function XFightBase:Haru2OnPBAtkTargetListEmptyAfter()
end

---PT倒计时结束
---@param playerUUID number 玩家UUID
---@param state EHaru2PTState 结束时的PT状态
function XFightBase:OnPowerTimeCountDownFinish(playerUUID, state)
end

---PT状态发生变化
---@param playerUUID number 玩家UUID
---@param prevState EHaru2PTState 变化前状态
---@param nextState EHaru2PTState 变化后状态
function XFightBase:OnPowerTimeStateChanged(playerUUID, prevState, nextState)
end

---PT能量发生变化
---@param playerUUID number 玩家UUID
---@param currentEnergy number 当前能量
---@param maxEnergy number 能量上限
---@param delta number 本次变化量
function XFightBase:OnPowerTimeEnergyChanged(playerUUID, currentEnergy, maxEnergy, delta)
end

---Npc指定能量发生变化（通过 RegisterNpcEnergyChangeEventByAttrib 注册后收到）
---@param npcUUID number Npc的UUID
---@param attribId number 能量属性枚举 ENpcAttrib
---@param delta number 本次变化量
function XFightBase:OnNpcEnergyChange(npcUUID, attribId, delta)
end

---PT显示面板（启动 / 超Combo / 合击）
---@param playerUUID number 玩家UUID
---@param panelType EHaru2PTPanelType 面板类型
---@param comboStage number 当前超Combo段数
---@param currentEnergy number 当前能量
---@param maxEnergy number 能量上限
function XFightBase:OnHaru2ShowPTPanel(playerUUID, panelType, comboStage, currentEnergy, maxEnergy)
end

---PT评分等级发生变化的通知
---@param oldRank number 变化前评分等级
---@param newState number 变化后评分等级
function XFightBase:Haru2OnPTRankChangeAfter(oldRank, newState)
end

---PT面板按钮点击（小PT / 大PT / 合击）
---@param buttonType EHaru2PTButtonType 按钮类型
function XFightBase:OnHaru2PTButtonClick(buttonType)
end

---Npc技能帧事件里发送事件
---@param launcher number 发送的Npc
---@param eventName string 事件的名字
---@param skillActionId number 技能ActionId
---@param keyFrameId number 技能帧事件Id
---@param skillId number 技能Id（可能为空）
function XFightBase:OnNpcSkillActionKeyframeSendEvent(launcher,eventName,skillActionId,keyFrameId,skillId)
end

---Npc团队极限技释放成功
---@param sourceUUID number 来源UUID
---@param camp number 阵营
---@param skillId number 技能ID
---@param chainCount number 当前连锁数
function XFightBase:OnNpcTeamWorkSkillCast(sourceUUID, camp, skillId, chainCount)
end

---Npc团队极限技连锁
---@param sourceUUID number 来源UUID
---@param camp number 阵营
---@param chainCount number 当前连锁数
function XFightBase:OnNpcTeamWorkSkillChainCountChange(sourceUUID, camp, chainCount)
end

--region 弹刀

---Npc本端弹刀反制成功后
---@param triggerNpcUUID number 被弹刀NpcUUID
---@param counterNpcUUID number 弹刀NpcUUID
---@param triggerTag table 被弹刀子弹Tag intList
---@param triggerTag table 弹刀子弹Tag intList
function XFightBase:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---Npc经对手校验后弹刀反制成功后
---@param triggerNpcUUID number 被弹刀NpcUUID
---@param counterNpcUUID number 弹刀NpcUUID
---@param triggerTag table 被弹刀子弹Tag intList
---@param triggerTag table 弹刀子弹Tag intList
function XFightBase:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---Npc被弹刀反制前
---@param triggerNpcUUID number 被弹刀NpcUUID
---@param counterNpcUUID number 弹刀NpcUUID
---@param triggerTag table 被弹刀子弹Tag intList
---@param triggerTag table 弹刀子弹Tag intList
---@param triggerMissileTemplateId number 弹刀触发盒子弹配置Id (被弹刀的子弹)
---@param triggerMissileUUID number 弹刀触发盒子弹UUID (被弹刀的子弹)
---@param contextId number 上下文ID
function XFightBase:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
end

---Npc被弹刀反制后
---@param triggerNpcUUID number 被弹刀NpcUUID
---@param counterNpcUUID number 弹刀NpcUUID
---@param triggerTag table 被弹刀子弹Tag intList
---@param triggerTag table 弹刀子弹Tag intList
function XFightBase:OnNpcAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---所有端弹刀反制成功后
---@param triggerNpcUUID number 被弹刀NpcUUID，对应Trigger子弹
---@param counterNpcUUID number 弹刀NpcUUID，对应Counter子弹
---@param triggerMissileUUID number Trigger子弹UUID
---@param triggerMissileTemplateId number Trigger子弹配置Id
---@param counterMissileUUID number Counter子弹UUID
---@param counterMissileTemplateId number Counter子弹配置Id
---@param triggerTag table Trigger子弹Tag intList
---@param counterTag table Counter子弹Tag intList
function XFightBase:OnNpcCounterSuccessBroadcast(triggerNpcUUID, counterNpcUUID,
        triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId,
        triggerTag, counterTag)
end

--endregion

--region 角力事件

---Npc角力开始
---@param launcherNpcUUID number 被弹刀NpcUUID
---@param targetNpcUUID number 弹刀NpcUUID
---@param succeed boolean 是否成功
function XFightBase:OnNpcWrestleStart(launcherNpcUUID, targetNpcUUID, succeed)
end

---Npc角力僵持
---@param launcherNpcUUID number 被弹刀NpcUUID
---@param targetNpcUUID number 弹刀NpcUUID
function XFightBase:OnNpcWrestleLocked(launcherNpcUUID, targetNpcUUID)
end

---Npc角力顶开
---@param launcherNpcUUID number 被弹刀NpcUUID
---@param targetNpcUUID number 弹刀NpcUUID
function XFightBase:OnNpcWrestleReversal(launcherNpcUUID, targetNpcUUID)
end

---Npc角力追击
---@param launcherNpcUUID number 被弹刀NpcUUID
---@param targetNpcUUID number 弹刀NpcUUID
function XFightBase:OnNpcWrestlePursuit(launcherNpcUUID, targetNpcUUID)
end

--region 角力2.0事件

---角力2.0玩法开始（断线重连落在角力进行中会以isResume=true重发）
---@param bossUUID number 怪物UUID
---@param tRoleUUID number T位角色UUID
---@param wrestleId number 角力配置Id
---@param isResume boolean true=断线重连的快照对齐（应只恢复上下文/对齐显示，跳过一次性表现），false=正常开始
function XFightBase:OnWrestle2Start(bossUUID, tRoleUUID, wrestleId, isResume)
end

---角力2.0阶段转换
---@param stage number 当前阶段，来自EWrestle2Stage
---@param bossUUID number 怪物UUID
---@param tRoleUUID number T位角色UUID
---@param wrestleId number 角力配置Id
---@param punishTierIndex number 当前惩罚表演档下标，-1=未在惩罚表演
---@param playerAdvantage number 角色优势0~100
---@param isResume boolean true=断线重连的快照对齐（应跳过一次性进入表现），false=正常阶段转换
function XFightBase:OnWrestle2StageChanged(stage, bossUUID, tRoleUUID, wrestleId, punishTierIndex, playerAdvantage, isResume)
end

---角力2.0结果通知（正常流程结算时派发；异常打断Abort不发此事件，只发结束事件）
---@param bossUUID number 怪物UUID
---@param tRoleUUID number T位角色UUID
---@param wrestleId number 角力配置Id
---@param result number 结算结果，来自EWrestle2Result（Success或Fail）
---@param failReason number 失败原因，来自EWrestle2FailReason（result==Fail时有效）
function XFightBase:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
end

---角力2.0怪物结束表演动作正常播完；各客户端本地通知，中断不触发，重连不补发。
---@param bossUUID number 播完结算动作的怪物UUID
---@param actionId number 已播完的结算动作ID
---@param isBossLocalControl boolean 事件发生时，本端是否为该怪物的主控端
---@return nil
function XFightBase:OnWrestle2BossEndPerformEnd(bossUUID, actionId, isBossLocalControl)
end

---角力2.0玩法结束（所有流程都发，完全回到None后派发）
---@param bossUUID number 怪物UUID
---@param tRoleUUID number T位角色UUID
---@param wrestleId number 角力配置Id
---@param result number 结算结果，来自EWrestle2Result（Success/Fail=正常结束，Abort=异常打断）
---@param failReason number 失败原因，来自EWrestle2FailReason（result==Fail时有效）
---@param abortReason number 打断原因，来自EWrestle2AbortReason（result==Abort时有效）
function XFightBase:OnWrestle2End(bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
end

---角力2.0非T位连续弹刀流程开始（Lua经Wrestle2EnterNonTParry请求，服务器权威切入NonTParry后同步回来触发；断线重连落在非T流程中会以isResume=true重发，随后另派次数变更回调对齐次数）
---@param bossUUID number 参与非T流程的怪物UUID
---@param wrestleId number 角力配置Id
---@param triggerRoleUUID number 初始触发流程的角色UUID
---@param isResume boolean true=断线重连的快照对齐（应只恢复上下文/对齐显示，跳过一次性表现），false=正常开始
function XFightBase:OnWrestle2NonTParryStart(bossUUID, wrestleId, triggerRoleUUID, isResume)
end

---角力2.0非T位连续弹刀流程结束（一次性信号，断线重连不重发；Lua经Wrestle2EndNonTParry主动结束，或T位角力进入打断，服务器切出NonTParry后同步回来触发）
function XFightBase:OnWrestle2NonTParryEnd()
end

---角力2.0非T位弹刀次数变更（流程进行中经Wrestle2AddNonTParryCount增减，服务器同步回来触发；流程开始/结束本身不触发此回调）
---@param count number 最新剩余弹刀次数
---@param isResume boolean true=断线重连的快照对齐（先收到OnWrestle2NonTParryStart(isResume=true)恢复上下文，本回调对齐次数），false=正常次数变更
function XFightBase:OnWrestle2NonTParryCountChanged(count, isResume)
end

--endregion

--region 多人弹刀

---Npc多人弹刀开始
---@param launcherNpcUUID number 被弹刀NpcUUID
---@param targetNpcUUID number 弹刀NpcUUID
---@param succeed boolean 是否成功
function XFightBase:OnNpcMultiParryStart(launcherNpcUUID, targetNpcUUID, succeed)
end

---Npc多人弹刀成功
---@param launcherNpcUUID number 被弹刀NpcUUID
---@param targetNpcUUID number 弹刀NpcUUID
function XFightBase:OnNpcMultiParrySucceed(launcherNpcUUID, targetNpcUUID)
end

---Npc多人弹刀失败
---@param launcherNpcUUID number 被弹刀NpcUUID
---@param targetNpcUUID number 弹刀NpcUUID
function XFightBase:OnNpcMultiParryFail(launcherNpcUUID, targetNpcUUID)
end

---Npc消耗复活甲
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param buffTemplateId int
function XFightBase:OnNpcGuardianAngelConsume(npcUUID, npcPlaceId, npcKind, isPlayer, buffTemplateId)
end

---FullChain开启连锁
---@param gameplayActive number 是否开启玩法
---@param isInChain number 是否在连锁状态
---@param chainRemainTime number 连锁剩余时间
---@param chainNpcList number 正在锁链的Npc
---@param chainLevel number 当前连锁段数
---@param curChainStartNpcId number 当前开始连锁的NpcId
function XFightBase:OnFullChainSkillStart(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainStartNpcId)
end

---FullChain连锁结束
---@param gameplayActive number 是否开启玩法
---@param isInChain number 是否在连锁状态
---@param chainRemainTime number 连锁剩余时间
---@param chainNpcList number 正在锁链的Npc
---@param chainLevel number 当前连锁段数
---@param curChainEndNpcId number 当前结束连锁的NpcId
function XFightBase:OnFullChainSkillEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainEndNpcId)
end

---FullChainSkill释放！
---@param gameplayActive number 是否开启玩法
---@param isInChain number 是否在连锁状态
---@param chainRemainTime number 连锁剩余时间
---@param chainNpcList number 正在锁链的Npc
---@param chainLevel number 当前连锁段数
function XFightBase:OnCastFullChainFinalSkill(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel)
end

---TwoChain技能释放
---@param chainLevel number 本次连携等级
---@param chainNpcList table 本次参与角色UUID列表
function XFightBase:OnCastTwoChainSkill(chainLevel, chainNpcList)
end

---FullChainSkill释放！
---@param gameplayActive number 是否开启玩法
---@param isInChain number 是否在连锁状态
---@param chainRemainTime number 连锁剩余时间
---@param chainNpcList number 正在锁链的Npc
---@param chainLevel number 当前连锁段数
---@param isForceEnd boolean 是否因结算直接清理，不再播放后续演出
function XFightBase:OnFullChainStageEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, isForceEnd)
end

---进入FullChain超算空间
---@param isResume boolean 是否断线重连恢复
function XFightBase:OnEnterFullChainHyperCompute(isResume)
end

---FullChain超算空间结束
---@param isForceEnd boolean 是否直接退出领域，跳过碎镜与终结伤害
function XFightBase:OnFullChainHyperComputeEnd(isForceEnd)
end

---FullChainSkill表演开始
---@param gameplayActive number 是否开启玩法
---@param chainNpcList number 正在锁链的Npc
---@param chainLevel number 当前连锁段数
function XFightBase:OnFullChainShowStart(gameplayActive, chainNpcList, chainLevel)
end

---Npc受击前/受击刚开始
---@param launcherUUID number 受击来源的Npc
---@param targetUUID number 受击目标的Npc
---@param hitType EConfigHitType 受击类型
function XFightBase:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
end

---状态树任务
---@param NpcUUID number 来源的Npc
---@param ContextId number 状态树上下文
---@param EventName string 事件名
function XFightBase:StateTreeTask(NpcUUID, ContextId, EventName)
end

--region AI组件
-- 需要先监听：self._proxy:RegisterEventByTarget(EWorldEvent.NpcAIEnable, self._uuid)（Disable / Reset 同理）
-- 只在主控端派发；source / reason 都为 0 表示断线重连或主控转移后的状态重放，不是一次真正的开关

---AI 打开
---@param npcUUID number 自身Npc的UUID
---@param source number 控制来源 EAIControlSource
---@param reason number 原因 ESetAIEnabledReason
function XFightBase:OnAiEnable(npcUUID, source, reason)
end

---AI 关闭（额外AI脚本会在本事件之后被屏蔽）
---@param npcUUID number 自身Npc的UUID
---@param source number 控制来源 EAIControlSource
---@param reason number 原因 ESetAIEnabledReason
function XFightBase:OnAiDisable(npcUUID, source, reason)
end

---AI 重置（开关状态不变；AI关闭期间被屏蔽的额外AI脚本收不到）
---@param npcUUID number 自身Npc的UUID
---@param source number 控制来源 EAIControlSource
---@param reason number 原因 ESetAIEnabledReason
function XFightBase:OnAiReset(npcUUID, source, reason)
end

--endregion

--endregion

--region 部位破坏(Relink)

---部位受伤(Relink)
---@param attackerUUID number 攻击者的UUID
---@param targetUUID number 部位所属Npc的UUID
---@param partId number 部位配置Id
---@param destructionValue number 本次扣除的部位破坏血量
function XFightBase:OnRelinkPartDamage(attackerUUID, targetUUID, partId, destructionValue)
end

---部位状态变化/部位破坏(Relink)，各端均可收到
---@param attackerUUID number 攻击者的UUID
---@param targetUUID number 部位所属Npc的UUID
---@param partId number 部位配置Id
---@param oldState number 变化前状态，来自XPartState（0=不可破坏 1=可破坏 2=已破坏）
---@param newState number 变化后状态，来自XPartState（0=不可破坏 1=可破坏 2=已破坏）
---@param isLocal boolean 部位所属怪物是否由本端控制
function XFightBase:OnRelinkPartStateChange(attackerUUID, targetUUID, partId, oldState, newState, isLocal)
end

--endregion

--region 增伤统计(Relink)

---增伤统计变化(Relink)
---@param targetUUID number 增伤所属目标的UUID
---@param boostPercent number 增伤百分比(直接用于显示)
function XFightBase:OnRelinkDamageBoostChanged(targetUUID, boostPercent)
end

--endregion

--region 战斗状态

---战斗状态改变
---@param inCombat boolean 是否处于战斗状态
function XFightBase:OnCombatStateChange(inCombat)
end

---猎矛QTE状态变化
---@param status number QTE状态
function XFightBase:OnFightHuntQteStatus(status)
end

--endregion

--region 关卡事件

---进入关卡(客户端事件)
---@param npcUUID number Npc的UUID
---@param isPlayer boolean 是否玩家
---@param isMasterPlayer boolean 是否主控玩家
---@param levelId number 关卡Id
function XFightBase:OnEnterLevel(npcUUID, isPlayer, isMasterPlayer, levelId)
end

---离开关卡(客户端事件)
---@param npcUUID number Npc的UUID
---@param isPlayer boolean 是否玩家
---@param isMasterPlayer boolean 是否主控玩家
---@param levelId number 关卡Id
function XFightBase:OnLeaveLevel(npcUUID, isPlayer, isMasterPlayer, levelId)
end

---关卡创建Npc
---@param npcUUID number Npc的UUID
---@param npcPlaceId number Npc的PlaceId
---@param npcKind number Npc类型
---@param isPlayer boolean 是否玩家
function XFightBase:OnLevelCreateNpc(npcUUID, npcPlaceId, npcKind, isPlayer)
end

---关卡销毁Npc
---@param npcUUID number Npc的UUID
---@param npcPlaceId number Npc的PlaceId
---@param npcKind number Npc类型
---@param isPlayer boolean 是否玩家
function XFightBase:OnLevelDestroyNpc(npcUUID, npcPlaceId, npcKind, isPlayer)
end

---完成副本关卡
---@param levelId number 关卡Id
function XFightBase:OnFinishInstLevel(levelId)
end

---加载场景物件成功
---@param placeId number 场景物件PlaceId
---@param uuid number 场景物件UUID
function XFightBase:OnLoadSceneObjectSuccess(placeId, uuid)
end

---主控端发生改变
---@param levelId number 关卡Id
function XFightBase:OnMasterControllerChanged(levelId)
end

---玩家离开关卡(服务端事件)
---@param playerId number 玩家Id
---@param isMasterPlayer boolean 是否主控玩家
---@param lastLevelId number 上一关卡Id
---@param nextLevelId number 下一关卡Id
function XFightBase:OnPlayerLeaveLevel(playerId, isMasterPlayer, lastLevelId, nextLevelId)
end

---玩家切换关卡完成(服务端事件)
---@param playerId number 玩家Id
---@param isMasterPlayer boolean 是否主控玩家
---@param lastLevelId number 上一关卡Id
---@param nextLevelId number 下一关卡Id
function XFightBase:OnPlayerSwitchLevelComplete(playerId, isMasterPlayer, lastLevelId, nextLevelId)
end

--endregion

--region Npc削韧/输入

---Npc造成削韧
---@param launcherId number 发起者的UUID
---@param targetId number 目标的UUID
---@param magicId number Magic的配表Id
---@param breakValue number 削韧值
---@param skillActionId number 技能Id
function XFightBase:OnNpcBreak(launcherId, targetId, magicId, breakValue, skillActionId)
end

---Npc通过输入行为释放动作前
---@param contextId number 上下文Id
---@param skillId number 技能Id
---@param launcherUUID number 发起者UUID
function XFightBase:OnNpcCastActionByInputActionBefore(contextId, skillId, launcherUUID)
end

--endregion

--region Npc交互

---Npc交互开始
---@param launcherId number 交互发起者的UUID
---@param targetId number 交互目标的UUID
---@param targetActorType number 交互目标Actor类型(ETargetActorType)
---@param targetPlaceId number 交互目标的PlaceId
---@param type number 交互类型
---@param optionId number 交互选项ID
function XFightBase:OnNpcInteractStart(launcherId, targetId, targetActorType, targetPlaceId, type, optionId)
end

---Npc交互停止
---@param launcherId number 交互发起者的UUID
---@param targetId number 交互目标的UUID
---@param targetActorType number 交互目标Actor类型(ETargetActorType)
---@param targetPlaceId number 交互目标的PlaceId
---@param type number 交互类型
---@param optionId number 交互选项ID
function XFightBase:OnNpcInteractStop(launcherId, targetId, targetActorType, targetPlaceId, type, optionId)
end

---Npc交互完成
---@param launcherId number 交互发起者的UUID
---@param targetId number 交互目标的UUID
---@param targetActorType number 交互目标Actor类型(ETargetActorType)
---@param targetPlaceId number 交互目标的PlaceId
---@param type number 交互类型
---@param optionId number 交互选项ID
function XFightBase:OnNpcInteractComplete(launcherId, targetId, targetActorType, targetPlaceId, type, optionId)
end

---Npc交互倒计时结束
---@param launcherId number 交互发起者的UUID
---@param targetId number 交互目标的UUID
---@param targetActorType number 交互目标Actor类型(ETargetActorType)
---@param targetPlaceId number 交互目标的PlaceId
---@param type number 交互类型
---@param optionId number 交互选项ID
---@param autoTriggerOnFinish boolean 倒计时结束后是否会自动触发交互
function XFightBase:OnNpcInteractCountDownFinish(launcherId, targetId, targetActorType, targetPlaceId, type, optionId, autoTriggerOnFinish)
end

--endregion

--region Npc状态变化

---Npc动作状态改变
---@param npcUUID number 消息源Npc的UUID
---@param prevState number 旧状态(ENpcAction)
---@param nextState number 新状态(ENpcAction)
function XFightBase:OnNpcActionStateChange(npcUUID, prevState, nextState)
end

---Npc跳跃状态改变
---@param npcUUID number 消息源Npc的UUID
---@param prevState number 旧状态(ENpcJumpState)
---@param nextState number 新状态(ENpcJumpState)
function XFightBase:OnNpcJumpStateChange(npcUUID, prevState, nextState)
end

---Npc移动类型改变
---@param npcUUID number 消息源Npc的UUID
---@param prevType number 旧类型(ENpcMoveType)
---@param nextType number 新类型(ENpcMoveType)
function XFightBase:OnNpcMoveTypeChange(npcUUID, prevType, nextType)
end

---Npc进入场景区域
---@param npcUUID number 消息源Npc的UUID
---@param regionId number 区域Id
---@param groupId number 层Id
---@param isSwitch boolean 是否切换自己角色导致的区域进入
function XFightBase:OnNpcEnterSceneRegion(npcUUID, regionId, groupId, isSwitch)
end

---Npc退出场景区域
---@param npcUUID number 消息源Npc的UUID
---@param regionId number 区域Id
---@param groupId number 层Id
---@param isSwitch boolean 是否切换自己角色导致的区域退出
function XFightBase:OnNpcExitSceneRegion(npcUUID, regionId, groupId, isSwitch)
end

---Npc走完指定路线
---@param npcUUID number 消息源Npc的UUID
function XFightBase:OnNpcMoveByCmdFinish(npcUUID)
end

---Npc战斗统计数据变更
---@param npcUUID number Npc的UUID
---@param npcPlaceId number Npc的PlaceId
---@param npcKind number Npc类型
---@param isPlayer boolean 是否玩家
function XFightBase:OnNpcFightInfoRecorderDataChanged(npcUUID, npcPlaceId, npcKind, isPlayer)
end

--endregion

--region 仇恨

---Npc添加仇恨值
---@param npcUUID number 仇恨列表所属Npc的UUID
---@param targetUUID number 被添加到仇恨列表的NpcUUID
---@param threat number 添加的仇恨值
function XFightBase:OnNpcAddThreat(npcUUID, targetUUID, threat)
end

---Npc从仇恨值列表移除
---@param npcUUID number 仇恨列表所属Npc的UUID
---@param targetUUID number 被移除的NpcUUID
function XFightBase:OnNpcRemoveThreat(npcUUID, targetUUID)
end

---Npc清空仇恨列表
---@param npcUUID number 仇恨列表所属Npc的UUID
function XFightBase:OnNpcClearThreatList(npcUUID)
end

---Npc添加强仇
---@param npcUUID number 仇恨列表所属Npc的UUID
---@param targetUUID number 被添加到仇恨列表的NpcUUID
---@param magicId number MagicId
function XFightBase:OnNpcAddForceThreat(npcUUID, targetUUID, magicId)
end

---Npc从强仇列表移除
---@param npcUUID number 仇恨列表所属Npc的UUID
---@param targetUUID number 被移除的NpcUUID
---@param magicId number MagicId
function XFightBase:OnNpcRemoveForceThreat(npcUUID, targetUUID, magicId)
end

--endregion

--region 索敌/锁定

---索敌目标被回收
---@param uid number 索敌目标UID
---@param belongingUUID number 归属NpcUUID
function XFightBase:OnSearchTargetReleased(uid, belongingUUID)
end

---锁定目标发生变动
---@param lockTargetType number 锁定目标类型(ELockTargetType)
---@param lastTargetUID number 上一锁定目标UID
---@param curTargetUID number 当前锁定目标UID
function XFightBase:OnLockTargetChanged(lockTargetType, lastTargetUID, curTargetUID)
end

---索敌目标被索敌锁定状态发生变化
---@param targetUID number 目标UID
---@param canBeSearch boolean 是否可被索敌
---@param recoverLockType number 恢复锁定类型(ERecoverLockType)
function XFightBase:OnSearchTargetBeSearchStatusChanged(targetUID, canBeSearch, recoverLockType)
end

--endregion

--region 人称/技能UI帧事件

---人称模式发生改变
---@param isFirstPersonMode boolean 是否第一人称
function XFightBase:OnPlayerPersonModeChanged(isFirstPersonMode)
end

---Npc技能帧事件里发送UI事件
---@param launcherId number 发送的Npc的UUID
---@param eventName string 事件名字
---@param eventId number 事件Id
---@param eventUiType number 事件UI类型
---@param sendUiTipsSyncType number UI提示同步类型
function XFightBase:OnNpcSkillActionKeyframeSendUIEvent(launcherId, eventName, eventId, eventUiType, sendUiTipsSyncType)
end

--endregion

--region 角力2.0反击QTE

---角力2.0反击QTE奖励按钮开关
---@param show boolean true=显示奖励按钮，false=关闭
function XFightBase:OnWrestle2CounterQte(show)
end

---角力2.0反击QTE奖励按钮按下（客户端本地事件：显示窗口内本端玩家点击时触发，在此衔接全队反击奖励追击流程）
---@param playerUUID number 按下按钮的本端玩家英雄UUID
function XFightBase:OnWrestle2CounterQteClick(playerUUID)
end

---角力2.0主动接入QTE按钮开关（EnterPerform 阶段内定时窗口：进入后 QteShowTime 显示，按下/阶段结束隐藏；仅本端T角色所属客户端派发显示）
---@param show boolean true=显示主动接入QTE按钮，false=关闭
function XFightBase:OnWrestle2ActiveQte(show)
end

---角力2.0进度条事件点(信号灯)（僵持阶段客户端逐帧检测角色优势条越过配置事件点时触发，仅客户端本地事件）。
---角色/怪物点各按同一根角色优势(0~100)判定、方向相同；序号=事件点在各自列表中的下标(0-based)，即信号灯编号。
---优势升高越过某点=该灯 active、降低越过=deactive；一次跳变跨多个点会在同一事件里全部列出。结束不补发归零，收尾在 OnWrestle2End 自理
---@param prevAdvantage number 上次检测时的角色优势
---@param curAdvantage number 本次检测的角色优势
---@param roleActive number[] 本次点亮的角色侧信号灯序号列表
---@param roleDeactive number[] 本次熄灭的角色侧信号灯序号列表
---@param bossActive number[] 本次点亮的怪物侧信号灯序号列表
---@param bossDeactive number[] 本次熄灭的怪物侧信号灯序号列表
---@param bossUUID number 当前角力的怪物UUID
---@param tRoleUUID number 当前角力的T位角色UUID
function XFightBase:OnWrestle2ProgressEvent(prevAdvantage, curAdvantage, roleActive, roleDeactive, bossActive, bossDeactive, bossUUID, tRoleUUID)
end

--endregion

--region 投票跳过（剧情演出）

---投票跳过票数变更（会话内有人投同意票时触发；重连恢复已有票数时也补发一次对齐）
---@param votedCount number 当前票数
---@param targetCount number 目标票数
function XFightBase:OnSkipVoteChanged(votedCount, targetCount)
end

---投票跳过票满通过（一次性信号，断线重连不重发）：在此执行跳过剧情演出的动作；玩法已自行结束会话，无需再调 SkipVoteEnd
function XFightBase:OnSkipVotePassed()
end

--endregion

--region PT评分/破韧追击目标

---PT评分值发生变化
---@param playerUUID number 玩家UUID
---@param value number 当前评分值
---@param level number 当前评分等级(EHaru2PtRateLevel)
---@param levelMin number 当前级区间下限
---@param levelMax number 当前级区间上限
---@param delta number 本次变化量
---@param dropPending boolean 是否处于超时掉段预警
---@param showPanel boolean 是否请求显示评分面板
---@param settlementCompleted boolean PT结束后的首次自然掉段是否已完成
function XFightBase:OnPtRateValueChanged(playerUUID, value, level, levelMin, levelMax, delta, dropPending, showPanel, settlementCompleted)
end

---可破韧追击目标状态变化
---@param targetUUID number 目标UUID
---@param isTarget boolean 是否为可破韧追击目标
function XFightBase:OnHaru2PBAtkTargetChangedAfter(targetUUID, isTarget)
end

--endregion

--region Actor/场景物件

---Actor触发器触发
---@param enteredActorUUID number 触发者UUID
---@param triggerHolderUUID number 触发器宿主的UUID
---@param hostSceneObjectPlaceId number 触发器宿主场景物件的PlaceId
---@param hostNpcPlaceId number 触发器宿主Npc的PlaceId
---@param touchType number 触发类型(ETriggerTouchType)
---@param triggerId number 触发器Id
---@param triggerState number 触发状态：1-Enter, 2-Exit
function XFightBase:OnActorTrigger(enteredActorUUID, triggerHolderUUID, hostSceneObjectPlaceId, hostNpcPlaceId, touchType, triggerId, triggerState)
end

---可交互的Actor被销毁
---@param actorUUID number ActorUUID
---@param npcPlaceId number Npc的PlaceId(若Actor为Npc)
---@param sceneObjectPlaceId number 场景物件的PlaceId(若Actor为场景物件)
function XFightBase:OnActorInteractableDestroyed(actorUUID, npcPlaceId, sceneObjectPlaceId)
end

---场景物件移动停止
---@param sceneObjectId number 场景物件PlaceId
---@param moveState number 移动状态：1-Start, 2-Stop
---@param fromNodeId number 起始节点Id
---@param toNodeId number 目标节点Id
function XFightBase:OnSceneObjectMoveStop(sceneObjectId, moveState, fromNodeId, toNodeId)
end

---场景物件动作执行结束
---@param sceneObjectId number 场景物件PlaceId
---@param actionId number 动作Id
function XFightBase:OnSceneObjectActionFinish(sceneObjectId, actionId)
end

--endregion

--region 剧情

---剧情播放开始
---@param dramaName string 剧情名称
function XFightBase:OnDramaBegin(dramaName)
end

---剧情播放结束
---@param dramaName string 剧情名称
---@param returnValue number 已废弃
---@param historyDecisionDict table 分歧选项选择记录(key=clipId, value=选项IdList)
function XFightBase:OnDramaFinish(dramaName, returnValue, historyDecisionDict)
end

---简易台词播放开始
---@param captionName string 台词名称
function XFightBase:OnDramaCaptionBegin(captionName)
end

---简易台词播放结束
---@param captionName string 台词名称
function XFightBase:OnDramaCaptionEnd(captionName)
end

---插卡字幕播放开始
---@param interTitleDialogId number 插卡字幕Id
function XFightBase:OnDramaInterTitleDialogBegin(interTitleDialogId)
end

---插卡字幕播放结束
---@param interTitleDialogId number 插卡字幕Id
function XFightBase:OnDramaInterTitleDialogEnd(interTitleDialogId)
end

---剧情播放
---@param dramaName string 剧情名称
function XFightBase:OnDramaPlay(dramaName)
end

---剧情信号行为
---@param dramaName string 剧情名称
---@param actionType number 信号行为类型(EDramaSignalActionType)
function XFightBase:OnDramaSignalAction(dramaName, actionType)
end

---剧情信号事件
---@param dramaName string 剧情名称
---@param eventType number 信号事件类型(EDramaSignalEventType)
---@param eventParam table 事件参数
function XFightBase:OnDramaSignalEvent(dramaName, eventType, eventParam)
end

--endregion

--region 任务

---任务弹窗关闭
---@param questId number 任务Id
---@param popupType number 弹窗类型
function XFightBase:OnQuestPopupClosed(questId, popupType)
end

---任务变量改变
---@param questId number 任务Id
---@param varName string 变量名
---@param varType number 变量类型(EVarType)
function XFightBase:OnQuestVarChange(questId, varName, varType)
end

---任务目标完成
---@param questId number 任务Id
---@param stepId number 任务步骤Id
---@param objectiveId number 任务目标Id
function XFightBase:OnQuestObjectiveComplete(questId, stepId, objectiveId)
end

---任务道具交付成功
---@param questId number 任务Id
---@param questObjectiveId number 任务目标Id
function XFightBase:OnQuestObjectiveDeliverItemsSuccess(questId, questObjectiveId)
end

--endregion

--region 短信

---短信阅读完毕
---@param messageId number 短信Id
function XFightBase:OnShortMessageReadComplete(messageId)
end

--endregion

--region 服务端条件检查

---触发条件检查
---@param conditionType number 条件类型
function XFightBase:OnConditionCheckTrigger(conditionType)
end

--endregion

--region UI

---Ui关闭
---@param uiName string UI名称
---@param intParams table int参数列表
function XFightBase:OnUiClose(uiName, intParams)
end

---叙事任务完成
---@param narrativeId number 叙事任务Id
function XFightBase:OnNarrativeComplete(narrativeId)
end

---发送UI事件
---@param eventId number 事件Id
---@param eventUseType number 事件用途类型
---@param uuId number 关联UUID
function XFightBase:OnSendUIEvent(eventId, eventUseType, uuId)
end

--endregion

--region 拍照

---拍照完成
---@param detectedNpcPlaceIdList table 检测到的Npc PlaceId列表
---@param detectedSoPlaceIdList table 检测到的场景物件 PlaceId列表
---@param photoId number 照片Id
function XFightBase:OnTakePhotoComplete(detectedNpcPlaceIdList, detectedSoPlaceIdList, photoId)
end

---拍照-退出
function XFightBase:OnExitPhotograph()
end

---拍照-滤镜切换
---@param photoFilterId number 照片滤镜Id
---@param filterId number 滤镜Id
function XFightBase:OnPhotographFilterChanged(photoFilterId, filterId)
end

---无感拍照完成
---@param shotId number 拍摄Id
---@param photoId number 照片Id
function XFightBase:OnTakePhotoSilentComplete(shotId, photoId)
end

--endregion

--region 镜头

---斩切目标进入瞄准
---@param npcUUID number 目标Npc的UUID
---@param npcPlaceId number 目标Npc的PlaceId
---@param npcKind number 目标Npc类型
---@param isPlayer boolean 是否玩家
---@param boneName string 弱点部位名
---@param lockTargetUID number 斩切实际选中部位的索敌目标UID
function XFightBase:OnSeverAttackAimTargetEnter(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
end

---斩切目标退出瞄准
---@param npcUUID number 目标Npc的UUID
---@param npcPlaceId number 目标Npc的PlaceId
---@param npcKind number 目标Npc类型
---@param isPlayer boolean 是否玩家
---@param boneName string 弱点部位名
---@param lockTargetUID number 斩切实际选中部位的索敌目标UID
function XFightBase:OnSeverAttackAimTargetExit(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
end

---指挥官射击弱点进入瞄准
---@param npcUUID number 目标Npc的UUID
---@param npcPlaceId number 目标Npc的PlaceId
---@param npcKind number 目标Npc类型
---@param isPlayer boolean 是否玩家
---@param boneName string 弱点骨骼配置名
---@param lockTargetUID number 命中弱点所属部位的索敌目标UID
function XFightBase:OnCommanderShootingAimTargetEnter(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
end

---指挥官射击弱点退出瞄准
---@param npcUUID number 目标Npc的UUID
---@param npcPlaceId number 目标Npc的PlaceId
---@param npcKind number 目标Npc类型
---@param isPlayer boolean 是否玩家
---@param boneName string 弱点骨骼配置名
---@param lockTargetUID number 进入瞄准时缓存的索敌目标UID
function XFightBase:OnCommanderShootingAimTargetExit(npcUUID, npcPlaceId, npcKind, isPlayer, boneName, lockTargetUID)
end

--endregion

--region 大世界探索

---扫描状态改变
---@param state number 扫描状态(EScanAbilityState)
function XFightBase:OnExplorationScanAbilityStateChanged(state)
end

---收集物收集
---@param collectableType number 收集物类型(ECollectableType)
---@param placeId number 收集物PlaceId
---@param baseId number 收集物BaseId
---@param levelId number 关卡Id
function XFightBase:OnSceneObjectBeCollected(collectableType, placeId, baseId, levelId)
end

---鹰眼Plus检索目标发生改变
---@param searchInfoId number 检索信息Id
function XFightBase:OnScanPlusAbilitySearchedTargetChanged(searchInfoId)
end

---鹰眼Plus检索状态发生改变
---@param searchState number 检索状态(EScanPlusSearchState)
---@param searchInfoId number 检索信息Id
function XFightBase:OnScanPlusAbilitySearchStateChanged(searchState, searchInfoId)
end

--endregion

--region MiniGame

---MiniGame状态改变
---@param instanceId number 实例Id
---@param configId number 配置Id
---@param state number 状态(EMiniGameState)
---@param modeType number 模式类型(EMiniGameModeType)
function XFightBase:OnMiniGameStateChanged(instanceId, configId, state, modeType)
end

---MiniGame完成
---@param instanceId number 实例Id
---@param configId number 配置Id
---@param result number 结果(EMiniGameResult)
---@param resultCode number 结果码
function XFightBase:OnMiniGameCompleted(instanceId, configId, result, resultCode)
end

--endregion

--region 连锁玩法

---连锁状态改变
---@param gameplayActive number 是否开启玩法
---@param curFullChainState number 当前连锁状态
---@param chainRemainTime number 连锁剩余时间
---@param chainNpcList table 正在锁链的Npc
---@param chainLevel number 当前连锁段数
function XFightBase:OnFullChainStateChange(gameplayActive, curFullChainState, chainRemainTime, chainNpcList, chainLevel)
end

--endregion

--region 机制条

---机制条状态变化
---@param eventArgs userdata 机制条事件参数(XMechanismBarEventArgs)
function XFightBase:OnMechanismBarStateChange(eventArgs)
end

---某一机制开始运行
---@param id number 机制Id
function XFightBase:OnMechanismStart(id)
end

---某一机制结束运行
---@param id number 机制Id
function XFightBase:OnMechanismStop(id)
end

--endregion

--region 肉鸽6

---肉鸽6属性值变化
---@param npcUUID number Npc的UUID
---@param attribType number 属性类型
---@param delta number 变化量
function XFightBase:OnTheatre6NpcAttribChange(npcUUID, attribType, delta)
end

---肉鸽6能量值变化
---@param npcUUID number Npc的UUID
---@param energyType number 能量类型
---@param delta number 变化量
function XFightBase:OnTheatre6NpcEnergyChange(npcUUID, energyType, delta)
end

---肉鸽6拼点结束
---@param winnerUUID number 胜者UUID
---@param diff number 点数差值
function XFightBase:OnTheatre6WrestleRollDiceEnd(winnerUUID, diff)
end

---肉鸽6超算拼点结束
---@param launcherUUID number 发起者UUID
---@param winnerUUID number 胜者UUID
function XFightBase:OnTheatre6DodgeRollDiceEnd(launcherUUID, winnerUUID)
end

--endregion

--region 躲猫猫

---躲猫猫丢弃奶酪
---@param npcUUID number Npc的UUID
function XFightBase:OnMouseHunterMouseDropCheese(npcUUID)
end

---躲猫猫道具箱拾取完毕
---@param itemBoxPlaceId number 道具箱PlaceId
---@param npcUUID number Npc的UUID
function XFightBase:OnMouseHunterMouseTakingEnd(itemBoxPlaceId, npcUUID)
end

--endregion

--region 重炮射击

---进入重炮射击玩法
function XFightBase:OnGameplayEnterHeavyArtilleryFire()
end

---离开重炮射击玩法
function XFightBase:OnGameplayLeaveHeavyArtilleryFire()
end

---重炮射击玩法触发辅助机射击
function XFightBase:OnGameplayHeavyArtilleryFireTriggerFire()
end

--endregion

--region Relink引导

---Relink引导完成
---@param guideId number 引导Id
---@param guideType number 引导类型
function XFightBase:OnRelinkGuideFinish(guideId, guideType)
end

--endregion

--region Haru2头像

---Haru2超QTE头像特效显隐
---@param npcUUID number 关联角色UUID
---@param active boolean 是否打开头像超QTE特效
function XFightBase:OnHaru2SuperQteUIActive(npcUUID, active)
end

---Haru2头像玩法表现状态变化
---@param playState number 头像表现状态(EHaru2PortraitPlayState)
---@param comboRemainingTime number 合击剩余时间
---@param comboTotalTime number 合击总时间
---@param comboCount number 当前合击次数
function XFightBase:OnHaru2PortraitPlayStateChange(playState, comboRemainingTime, comboTotalTime, comboCount)
end

---Haru2头像点击
---@param playState number 头像表现状态(EHaru2PortraitPlayState)
---@param keyId number 头像槽位对应的换人Key(ENpcOperationKey)
---@param npcUUID number 被点击头像绑定的角色UUID
function XFightBase:OnHaru2PortraitClick(playState, keyId, npcUUID)
end

--endregion

--endregion

--region LuaEvent
---初始化Lua事件列表
---@private
function XFightBase:InitLuaEvent()
    self._luaEventDict = {}
end

---注册Lua事件
---@param eventType number 来自EFightLuaEvent
function XFightBase:RegisterLuaEvent(eventType)
    if self._luaEventDict[eventType] then
        return
    end
    self._luaEventDict[eventType] = true
    self._proxy:RegisterLuaEvent(eventType)
end

---注销Lua事件
---@param eventType number 来自EFightLuaEvent
function XFightBase:UnRegisterLuaEvent(eventType)
    if not self._luaEventDict[eventType] then
        return
    end
    self._luaEventDict[eventType] = false
    self._proxy:UnregisterLuaEvent(eventType)
end

---派发Lua事件
---@param targetType number 来自ELuaEventTarget
---@param eventType number 来自EFightLuaEvent
---@param eventArgs table
function XFightBase:DispatchLuaEvent(targetType, eventType, eventArgs)
    self._proxy:DispatchLuaEvent(targetType, eventType, eventArgs)
end

---@private
function XFightBase:ClearLuaEvent()
    for eventType, _ in pairs(self._luaEventDict) do
        self:UnRegisterLuaEvent(eventType)
    end
end
--endregion

--region Random
---在一个选项List里随机选择一个选项
---@param list table
function XFightBase:GetValueByListRandom(list)
    if not list then
        return nil
    end
    local listCount = #list
    local listIndex = 1
    if listCount == 1 then
        listIndex = 1
    else
        listIndex = self._proxy:Random(1, #list)
    end
    return list[listIndex]
end

---在一个选项全是function的List里随机选择一个function并执行
---@param list table<number, function>
function XFightBase:DoFuncByListRandom(list)
    local func = self:GetValueByListRandom(list)
    if func and type(func) == "function" then
        func()
    else
        XLog.Error("[XFightBase] DoFuncByListRandom func is fail, please check the param!")
    end
end

---在一个key为选项 value为选项权值的Dict根据权值随机发里随机选择一个选项
---@param weightDict table key为选项 value为选项权值
function XFightBase:GetValueByWeightRandom(weightDict)
    if not weightDict then
        return nil
    end
    -- 第一步：计算总权值
    local totalWeight = 0
    for _, weight in pairs(weightDict) do
        totalWeight = totalWeight + weight
    end

    -- 第二步：生成随机数（注意：Lua的math.random()需要先调用math.randomseed(os.time())初始化）
    local randomPoint = self._proxy:Random(1, totalWeight)

    -- 第三步：遍历查找对应的选项
    local accumulated = 0
    for option, weight in pairs(weightDict) do
        accumulated = accumulated + weight
        if accumulated >= randomPoint then
            return option
        end
    end
end

---在一个key为function类型的选项 value为选项权值的Dict根据权值随机发里随机选择一个选项
---@param dict table<function, number> key为选项 value为选项权值
function XFightBase:DoFuncByWeightRandom(dict)
    local func = self:GetValueByWeightRandom(dict)
    if func and type(func) == "function" then
        func()
    else
        XLog.Error("[XFightBase] DoFuncByWeightRandom func is fail, please check the param!")
    end
end
--endregion

--region GameplayTags
--- 检测一个tags列表内是否含有目标tag
--- @param tags @ tags列表(C# List)
--- @param EGameplayTag @ 需要检测存在的目标tag
--- @return bool @ 是否包含
function XFightBase:ContainsGameplayTag(tags, targetTag)
    for i = 0, tags.Count - 1, 1 do
        if tags[i] == targetTag then
            return true
        end
    end
    return false
end
--endregion

-- Skill级Before通知；角色/状态树自行决定等待到哪一时点。
function XFightBase:OnSkillCastTimeEndBefore(launcherNpcUUID, skillId, eventArgs)
end

function XFightBase:OnSkillEndBefore(launcherNpcUUID, skillId, eventArgs)
end

return XFightBase
