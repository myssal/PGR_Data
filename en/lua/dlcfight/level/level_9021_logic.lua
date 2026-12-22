-- 7.0 Relink单机教学：基础战斗、部位破坏、OD、极限技与FullChain。
---@class XLevelScript9021_Logic
local Level = XDlcScriptManager.RegLevelLogicScript(9021, "XLevel9021")
local Timer = require("Level/Common/XTaskScheduler")
local TutorialConfig = require("Level/LevelConfig/RelinkTutorial9021Config")
local Settlement = require("Level/Common/XRelinkLevelSettlement")
local FightCVAction = require("Enum/XFightCVAction")
local XRelinkLevelAudioPlayer = require("Tools/Audio/XRelinkLevelAudioPlayer")

-- 构造代理、关卡计时器和统一CV调度；业务配置及运行状态在Init中初始化。
function Level:Ctor(proxy)
    self._proxy = proxy
    self._timer = Timer.New()
    ---@type XRelinkLevelAudioPlayer
    self._audioPlayer = XRelinkLevelAudioPlayer.New(proxy)
end

-- 初始化共享键、教学状态及本关退出等待配置，预先创建四个单位并隐藏，再允许通知进入。
function Level:Init()
    -- 必须在任何GenerateNpc/ApplyMagic之前初始化，NPC出生Buff会立即触发音频事件。
    self._audioPlayer:Init(1200)
    -- FC/TC分句语音由表现端XRelinkChainAudioPlayer播放，关闭Logic旧分句避免双响。
    self._audioPlayer:DisableLegacyChainCastCv()
    self._cfg = TutorialConfig.New()
    self._phase = -1
    self._player = 0
    self._boss = 0
    self._small = 0
    self._partners = {}
    self._phaseTime = 0
    self._guideSerial = 0
    self._pendingGuideFinish = nil
    self._guideCallback = nil
    self._guideId = 0
    self._welcomeShown = false
    self._finalDamageDone = false
    self._settled = false
    self._victoryFlowReady = false
    self._victoryGuideFinished = false
    self._fightFinished = false
    self._exitSequenceStarted = false
    self._partPollElapsed = 0
    self._partDefenseDelta = nil
    self._partMultiplierActive = false
    self._basicDefeated = false
    self._bossIntroFinished = false
    self._limitGuideAdvanceElapsed = nil
    self._limitAdvanceElapsed = nil
    self._limitProtectionChecked = false
    self._fireEndAdvanceElapsed = nil
    self._fireAborted = false
    self._bossDefeatObjectiveActive = false
    self._chainPartnersStarted = false
    self._awaitPlayerUltimate = false
    self._spots = {}
    for name, id in pairs(self._cfg.Spot) do
        self._spots[name] = self._proxy:GetSpot(id)
    end
    local boss, small = self._spots.Boss, self._spots.Small
    local dx, dz = boss.x - small.x, boss.z - small.z
    local distance = math.sqrt(dx * dx + dz * dz)
    if distance > 0 then
        self._spots.Boss = { x = boss.x + dx / distance * self._cfg.BossSpawnBackOffset,
            y = boss.y, z = boss.z + dz / distance * self._cfg.BossSpawnBackOffset }
    end
    for _, event in ipairs({ EWorldEvent.NpcDie, EWorldEvent.NpcAddBuff,
        EWorldEvent.NpcEnterOverDrive, EWorldEvent.RelinkPartStateChange,
        EWorldEvent.NpcCastActionAfter, EWorldEvent.NpcExitAction,
        EWorldEvent.FullChainSkillStart,
        EWorldEvent.EnterFullChainHyperCompute, EWorldEvent.FullChainHyperComputeEnd,
        EWorldEvent.NpcSkillActionKeyframeSendEvent }) do
        self._proxy:RegisterEvent(event)
    end
    -- 单机下Lua事件在同一战斗实例中分发给Logic与Present；不依赖网络请求。
    self._proxy:RegisterLuaEvent(EWorldEvent.RelinkGuideFinish)
    self._proxy:RegisterLuaEvent(EWorldEvent.EnterLevel)
    for name, key in pairs(self._cfg.Memory) do
        if name ~= "Phase" then
            self._proxy:SetLevelMemoryInt(key, 0)
        end
    end
    -- Phase作为初始化就绪标记，必须在其他共享键值写入后发布。
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Phase, -1)
    self._proxy:SetTeamWorkSkillActive(false, self._cfg.TeamEnergy, self._cfg.ChainWindow)
    self._proxy:SetGameplayFullChainActive(false)
    self:PrecreateTutorialNpcs()
end

-- 接收本地入场、入场结束与文本结束通知；欢迎文本去重，文本回调延后以避开UI关闭重入。
function Level:HandleLuaEvent(eventType, args)
    if eventType == EWorldEvent.EnterLevel and self._phase == -1 and args.PlayerNpcId > 0 then
        self._player = args.PlayerNpcId
        self:SetPhase(self._cfg.Phase.Welcome)
    elseif eventType == EWorldEvent.EnterLevel and args.EntryFinished
        and self._phase == self._cfg.Phase.Welcome and args.PlayerNpcId == self._player
        and not self._welcomeShown then
        self._welcomeShown = true
        self:ShowGuide(self._cfg.Guide.Welcome, function(owner) owner:SetPhase(owner._cfg.Phase.Basic) end)
    elseif eventType == EWorldEvent.RelinkGuideFinish and args.GuideId == self._guideId
        and args.Serial == self._guideSerial then
        self._pendingGuideFinish = self._guideCallback
        self._guideCallback = nil
        self._guideId = 0
    end
end

-- 更新教学战斗与承伤保护；极限技引导完成后计时进入FC，仅终结阶段检查仍存在的白龙死亡状态。
function Level:Update(dt)
    self._audioPlayer:Update(dt)
    self:HideTutorialAggroLines()
    if self._phase < 0 then return end
    self:UpdateVictorySettlement(dt)
    self:UpdateLimitAdvance(dt)
    self:KeepTemporaryEnemyInactive()
    self:UpdateBossIntroduction(dt)
    self:CheckTutorialPartCompletion(dt)
    self:UpdatePursuitIntro(dt)
    self:UpdatePartnerEntrance()
    self:UpdateODSkillIntro(dt)
    self:UpdateTutorialActionState()
    self:UpdateODTutorial(dt)
    self._timer:Update(dt)
    self._phaseTime = self._phaseTime + dt
    if self._pendingGuideFinish then
        local callback = self._pendingGuideFinish
        self._pendingGuideFinish = nil
        callback(self)
    end
    local p = self._cfg.Phase
    -- 等待玩家先手大招时维持满能量，队友不提前释放。
    if self._phase == p.Chain and self._awaitPlayerUltimate then
        self:FillUltimate(self._player)
    end
    -- 仅终结阶段查询仍存在的白龙；死亡销毁后等待结束表现期间不再查询旧UUID。
    if self._phase == p.Finale and self._boss > 0
        and self._proxy:CheckNpc(self._boss) and self._proxy:IsNpcDead(self._boss) then
        self:SetPhase(p.End)
    end
end

-- 屏蔽队友镜头Buff，处理极限技起手与击破；玩家FC大招起始帧同步触发两名队友接入原生连携。
function Level:HandleEvent(eventType, args)
    self._audioPlayer:HandleEvent(eventType, args)
    if eventType == EWorldEvent.NpcAddBuff and self._precreatedNpcs
        and (args.NpcUUID == self._precreatedNpcs.Partner1 or args.NpcUUID == self._precreatedNpcs.Partner2)
        and self._cfg.PartnerCameraBuffs[args.BuffTableId] then
        -- 只移除教学AI身上的技能镜头，保留特效、攻击及玩家自己的镜头配置。
        self._proxy:RemoveBuff(args.NpcUUID, args.BuffTableId)
        return
    end
    if eventType == EWorldEvent.NpcAddBuff and self._precreatedNpcs
        and args.CasterUUID == self._precreatedNpcs.Boss and args.BuffTableId == self._cfg.BossAggroLineBuff then
        self._proxy:RemoveBuff(args.NpcUUID, self._cfg.BossAggroLineBuff)
        return
    end
    if self._phase < 0 then return end
    local p = self._cfg.Phase
    local a, checks = self._cfg.Action, self._cfg.SkillAction
    if eventType == EWorldEvent.NpcDie then
        if args.NpcId == self._small and self._phase == p.Basic then
            if self._basicDefeated then return end
            self._basicDefeated = true
            self:SetTutorialObjective(0)
            self:SetPhase(p.Part)
        elseif args.NpcId == self._boss and self._phase == p.Finale then
            self:SetPhase(p.End)
        end
    elseif eventType == EWorldEvent.NpcAddBuff then
        if self._boss > 0 and args.CasterUUID == self._boss
            and args.BuffTableId == self._cfg.BossAggroLineBuff then
            -- Buff结束会自动清理其连线；只移除专用Kind，换仇恨目标时仍由此事件清理。
            self._proxy:RemoveBuff(args.NpcUUID, self._cfg.BossAggroLineBuff)
        end
    elseif eventType == EWorldEvent.NpcEnterOverDrive then
        if args.TargetUUID == self._boss then self:BeginODCombat() end
    elseif eventType == EWorldEvent.RelinkPartStateChange then
        if self._phase == p.Part and args.Target == self._boss
            and self._cfg.BossParts[args.PartId] and args.NewState == self._cfg.PartStateBroken then
            self:MarkTutorialPartDestroyed()
        end
    elseif eventType == EWorldEvent.NpcCastActionAfter then
        if args.LauncherId == self._boss and args.SkillActionId == a.BossFire
            and self._phase == p.Fire then
            if not self._fireStarted then
                self._fireStarted = true
                self._fireElapsed = 0
            end
        end
        if args.LauncherId == self._player then
            if self._phase == p.Pursuit and self._pursuitGuideShown and checks.PlayerPursuits[args.SkillActionId] then
                self._pursuitAction = args.SkillActionId
            elseif self._phase == p.Limit and checks.PlayerLimits[args.SkillActionId] then
                self:BeginLimitAdvance()
            end
        end
    elseif eventType == EWorldEvent.NpcExitAction then
        if args.LauncherId == self._partners[1] and args.SkillActionId == a.PartnerEntryFinish then
            self._partnerEntryLayerActive = false
            self._proxy:SetNpcAnimationLayer(args.LauncherId, self._cfg.PartnerNormalAnimationLayer)
        elseif args.LauncherId == self._boss and args.SkillActionId == a.BossFire then
            if args.IsAbort then
                self._fireAborted = true
                self._fireEnded = false
                self._fireEndAdvanceElapsed = nil
                if self._phase == p.Fire then
                    self._fireStarted = false
                    self._fireElapsed = 0
                end
            else
                self:MarkTutorialFireEnded()
            end
        elseif args.LauncherId == self._common and args.SkillActionId == a.Final
            and self._phase == p.Finale then
            if not args.IsAbort then
                self:FinishBoss()
            else
                self._timer:Schedule(self._cfg.FinalRetryDelay, self, function(owner)
                    if owner._phase == p.Finale then
                        owner._proxy:CastActionToTarget(owner._common, a.Final, owner._boss)
                    end
                end)
            end
        end
    elseif eventType == EWorldEvent.FullChainSkillStart then
        if self._phase == p.Chain and args.CurChainStartNpcId == self._player then
            self:BeginPlayerFirstChain()
        end
    elseif eventType == EWorldEvent.EnterFullChainHyperCompute and self._phase == p.Chain then
        self:SetPhase(p.Field)
    elseif eventType == EWorldEvent.FullChainHyperComputeEnd and self._phase == p.Field then
        self:SetPhase(p.Finale)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent then
        if self._phase == p.Finale and args.LauncherUUID == self._common
            and args.SkillActionId == a.Final and args.EventName == "FullChainMirrorEnd" then
            self:FinishBoss()
        end
    end
end

-- 切换阶段并同步表现，普通目标随阶段清理；击败白龙任务由发布函数保留到死亡，阶段进入只执行一次。
function Level:SetPhase(phase)
    if self._phase == phase then return end
    self._phase = phase
    self:SetTutorialObjective(0)
    self._phaseTime = 0
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Phase, phase)
    self:OnEnterPhase(phase)
end

-- 统一教学战斗推进；极限技引导结束后启动FC计时，FC领域替换为乘胜追击，死亡播放原胜利表现。
function Level:OnEnterPhase(phase)
    local p, g, m = self._cfg.Phase, self._cfg.Guide, self._cfg.Magic
    if phase == p.Welcome then
        local bornPosition, targetPosition = self._spots.Player, self._spots.Small
        local rotation = { x = 0,
            y = math.deg(math.atan(targetPosition.x - bornPosition.x, targetPosition.z - bornPosition.z)), z = 0 }
        self:ApplyTutorialPlayerAttributes()
        self._proxy:SetNpcPosAndRot(self._player, bornPosition, rotation)
        self._proxy:ApplyMagic(self._player, self._player, m.LockLife, 1)
        -- 欢迎文本由表现端入场结束通知触发，避免Guide时停中断入场特效。
    elseif phase == p.Basic then
        self:SetEnergy(self._player, ENpcAttrib.Life, self._proxy:GetNpcAttribMaxValue(self._player, ENpcAttrib.Life))
        self:SpawnTutorialDummy()
        self:ShowGuide(g.Basic, function(owner)
            if not owner._basicDefeated then owner:SetTutorialObjective(g.Basic) end
        end)
    elseif phase == p.Part then
        self._bossIntroFinished = false
        self:ShowGuide(g.Boss, function(owner)
            owner._bossIntroFinished = true
            owner:TryStartPartIntroduction()
        end)
        self._bossIntroSerial = self._guideSerial
        self._bossIntroElapsed = 0
    elseif phase == p.Pursuit then
        self._proxy:ApplyMagic(self._boss, self._boss, m.UnlockBreak, 1)
        self._pursuitIntroElapsed = 0
        self._pursuitGuideShown = false
        self._pursuitAction = nil
        self._pursuitAdvanceScheduled = false
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.PursuitReady, 0)
    elseif phase == p.OD then
        self._proxy:RemoveBuff(self._player, m.PursuitReady)
        self._proxy:ApplyMagic(self._boss, self._boss, m.LockBreak, 1)
        self._proxy:ApplyMagic(self._boss, self._boss, m.LockOD, 1)
        self._proxy:SetNpcOverDriveActive(self._boss, true)
        self._odAccumulating = false
        self._odRequested = false
        self._odCombatStarted = false
        self:SetEnergy(self._boss, ENpcAttrib.OverDrive,
            self._proxy:GetNpcAttribMaxValue(self._boss, ENpcAttrib.OverDrive) * self._cfg.ODStartRate)
        self:ShowGuide(g.ODWarning, function(owner)
            owner:BeginPartnerODAccumulation()
        end)
    elseif phase == p.Fire then
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.BossNormalAI, 0)
        self._fireStarted = false
        self._fireEnded = false
        self._fireAborted = false
        self._fireEndAdvanceElapsed = nil
        self._fireElapsed = 0
        self:StartFire()
        self:SetTutorialObjective(g.ODState)
    elseif phase == p.Limit then
        -- 表现端随后显示玩家血条和极限技UI，先补满生命再发布点击引导。
        self:SetEnergy(self._player, ENpcAttrib.Life, self._proxy:GetNpcAttribMaxValue(self._player, ENpcAttrib.Life))
        self._proxy:SetTeamWorkSkillActive(true, self._cfg.TeamEnergy, self._cfg.ChainWindow)
        self._proxy:SetTeamWorkEnergy(self._player, self._cfg.TeamEnergy)
        self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._player, 1)
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.LimitReady, 1)
        self:ShowGuide(g.Limit, function(owner)
            owner:BeginLimitGuideAdvance()
            if not owner._limitCast then owner:CastPlayerTutorialAction("Limit") end
        end)
    elseif phase == p.Chain then
        -- 普通AI保持启用；原生FC自身管理暂停，关卡不关闭技能轴或主动打断尚未结束的喷火。
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.BossNormalAI, 1)
        self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._player, 0)
        self._proxy:SetGameplayFullChainActive(true)
        self._common = self:Spawn(self._cfg.Npc.Common, ENpcCampType.Camp1, self._spots.Center)
        self._chainPartnersStarted = false
        self._awaitPlayerUltimate = true
        self:FillUltimate(self._player)
        for _, npc in ipairs(self._partners) do self:FillUltimate(npc) end
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.PlayerUltimateReady, 1)
        self:ShowGuide(g.Chain, function(owner)
            if owner._awaitPlayerUltimate then owner:CastPlayerTutorialAction("Ultimate") end
        end)
    elseif phase == p.Field then
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.PartnerAI, 1)
        self:SetTutorialObjective(g.Chain) -- 领域内改为乘胜追击，仍持续至白龙被最终伤害击杀。
    elseif phase == p.Finale then
        -- 原生公共NPC负责终结大范围攻击，本关只在碎镜结束帧保证教学白龙死亡。
        self._finalDamageDone = false
    elseif phase == p.End then
        if self._settled then return end
        self._settled = true
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.PartnerAI, 0)
        self:StartTutorialVictory()
        self:ShowGuide(g.End, function(owner)
            owner._victoryGuideFinished = true
            owner:TryFinishTutorialVictory()
        end)
    end
end

-- 白龙死亡后结算并复用9002死亡特效；等待配置时长，再与结束台词完成条件汇合，不执行掉落。
function Level:StartTutorialVictory()
    local victory = self._cfg.Victory
    self._proxy:ApplyMagic(self._player, self._player, victory.PlayerInvincibleMagic, 1)
    self._proxy:PlayLevelCV(victory.LevelCVKind, FightCVAction.NotifyEnemyDead, EAudioLuaFuncSyncType.All)
    Settlement.Settle(self._proxy, true, nil)
    if self._proxy:CheckNpc(self._boss) then
        self._proxy:ApplyMagic(self._boss, self._boss, victory.BossDeathLaserMagic, 1)
        self._proxy:ApplyMagic(self._boss, self._boss, victory.BossDeathMagic, 1)
        self._timer:Schedule(victory.BossDeathEffectDuration, self, function(owner)
            owner._victoryFlowReady = true
            owner:TryFinishTutorialVictory()
        end)
    else
        self._victoryFlowReady = true
    end
end

-- 本地退出横幅关闭、切关屏幕特效播放2秒后才通知结束；不再叠加原无下一关的退出倒计时。
function Level:UpdateVictorySettlement(dt)
    if self._phase ~= self._cfg.Phase.End or self._fightFinished then return end
    if self._proxy:GetLevelMemoryInt(self._cfg.Memory.ExitStage) == 3 then
        self._fightFinished = true
        self._proxy:FinishFight()
    end
end

-- 白龙死亡表现及结束台词都完成后，通知本端开始横幅与切关屏幕特效；重复回调不重启。
function Level:TryFinishTutorialVictory()
    if self._exitSequenceStarted or not self._victoryFlowReady or not self._victoryGuideFinished then return end
    self._exitSequenceStarted = true
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.ExitStage, 1)
end

-- 狂怒值由原生受击增长；介绍结束后检测涨满并衔接教学OD状态，不回写数值，进入OD后按配置计时战斗。
function Level:UpdateODTutorial(dt)
    if self._phase ~= self._cfg.Phase.OD then return end
    if self._odCombatStarted then
        self._odCombatElapsed = self._odCombatElapsed + dt
        if self._odCombatElapsed >= self._cfg.ODCombatTime then self:SetPhase(self._cfg.Phase.Fire) end
    elseif self._odAccumulating then
        if self._proxy:GetNpcOverDriveState(self._boss) == ENpcOverDriveState.OverDrive then
            self:BeginODCombat()
        elseif not self._odRequested
            and self._proxy:GetNpcAttribValue(self._boss, ENpcAttrib.OverDrive)
                >= self._proxy:GetNpcAttribMaxValue(self._boss, ENpcAttrib.OverDrive) then
            self._odRequested = true
            self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.UnlockOD, 1)
            self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.EnterOD, 1)
        end
    end
end

-- 狂怒UI介绍结束后移入队友并同时显示击败光煌龙任务，播放丽芙台词及CV；登龙结束后接续普攻。
function Level:BeginPartnerODAccumulation()
    if self._phase ~= self._cfg.Phase.OD or self._odAccumulating or self._odCombatStarted then return end
    self._odAccumulating = true
    local position = self._proxy:GetNpcPosition(self._player)
    local bossPosition = self._proxy:GetNpcPosition(self._boss)
    local dx, dz = bossPosition.x - position.x, bossPosition.z - position.z
    local distance = math.sqrt(dx * dx + dz * dz)
    local forwardX, forwardZ = 0, 1
    if distance > 0.01 then forwardX, forwardZ = dx / distance, dz / distance end
    for index, offset in ipairs(self._cfg.PartnerSpawnOffsets) do
        local name = index == 1 and "Partner1" or "Partner2"
        local npc = self:RevealTutorialNpc(name,
            { x = position.x + forwardZ * offset.x + forwardX * offset.z,
                y = position.y + offset.y, z = position.z - forwardX * offset.x + forwardZ * offset.z }, bossPosition)
        self._partners[index] = npc
        self._proxy:ApplyMagic(npc, npc, self._cfg.Magic.LockLife, 1)
        self._proxy:SetLevelMemoryInt(index == 1 and self._cfg.Memory.Partner1 or self._cfg.Memory.Partner2, npc)
    end
    self:SetTutorialObjective(self._cfg.Guide.ODState)
    self._proxy:SetNpcAnimationLayer(self._partners[1], self._cfg.PartnerEntryAnimationLayer)
    self._partnerEntryLayerActive = true
    self._partnerDenglongPending = true
    if not self._proxy:CastSkillActionToNpcNotCheck(self._partners[1], self._cfg.Action.PartnerEntry, self._boss, 0, 0) then
        self._partnerDenglongPending = false
        self._partnerEntryLayerActive = false
        self._proxy:SetNpcAnimationLayer(self._partners[1], self._cfg.PartnerNormalAnimationLayer)
    end
    self._proxy:CastSkillActionToNpcNotCheck(self._partners[2], self._cfg.Action.HealerEntry, self._boss, 0, 0)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.PartnerAI, 1)
    self._partnerEntryGuideFinished = false
    self:ShowGuide(self._cfg.Guide.PartnerEntry, function(owner)
        owner._partnerEntryGuideFinished = true
        owner:ShowODStateIntroduction()
    end)
    local cv = self._cfg.PartnerEntryCV
    self._proxy:PlayNpcCV(self._partners[2], cv.Kind, cv.Action, EAudioLuaFuncSyncType.All)
end

-- 在大太刀动画层按实际窗口衔接下劈；动作中断或结束后恢复普通层，避免后续普攻缺动画。
function Level:UpdatePartnerEntrance()
    if self._partnerEntryLayerActive and not self._proxy:CheckNpcCurrentAction(self._partners[1], self._cfg.Action.PartnerEntry)
        and not self._proxy:CheckNpcCurrentAction(self._partners[1], self._cfg.Action.PartnerEntryFinish) then
        self._partnerEntryLayerActive = false
        self._proxy:SetNpcAnimationLayer(self._partners[1], self._cfg.PartnerNormalAnimationLayer)
    end
    if not self._partnerDenglongPending then return end
    local npc = self._partners[1]
    if not self._proxy:CheckNpcCurrentAction(npc, self._cfg.Action.PartnerEntry) then
        self._partnerDenglongPending = false
        return
    end
    if not self._proxy:CheckActionTiming(npc, self._cfg.PartnerDenglongTiming) then return end
    self._partnerDenglongPending = false
    self._proxy:AbortAction(npc, true)
    self._proxy:CastSkillActionToNpcNotCheck(npc, self._cfg.Action.PartnerEntryFinish, self._boss, 0, 0)
end

-- 单机教学只有一只白龙；在预创建、隐藏与正式出场期间清理玩家和队友身上的仇恨连线Buff。
function Level:HideTutorialAggroLines()
    if not self._precreatedNpcs or not self._precreatedNpcs.Boss then return end
    for _, npc in ipairs(self._proxy:GetPlayerNpcList()) do
        if self._proxy:CheckBuffByKind(npc, self._cfg.BossAggroLineBuff) then
            self._proxy:RemoveBuff(npc, self._cfg.BossAggroLineBuff)
        end
    end
    for _, npc in ipairs(self._partners) do
        if self._proxy:CheckBuffByKind(npc, self._cfg.BossAggroLineBuff) then
            self._proxy:RemoveBuff(npc, self._cfg.BossAggroLineBuff)
        end
    end
end

-- 真实OD后开启白龙普通进攻、播放状态说明及继续战斗任务；队友已在介绍结束时召唤，不再重复生成。
function Level:BeginODCombat()
    if self._phase ~= self._cfg.Phase.OD or not self._odAccumulating or self._odCombatStarted then return end
    self._odCombatStarted = true
    self._odCombatElapsed = 0
    self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.LockOD, 1)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.BossNormalAI, 1)
    self:ShowODStateIntroduction()
    self:SetTutorialObjective(self._cfg.Guide.ODState)
end

-- OD状态说明与丽芙登场台词串行，避免极快命中时覆盖旧配音；OD战斗和任务不因此暂停。
function Level:ShowODStateIntroduction()
    if not self._odCombatStarted or not self._partnerEntryGuideFinished or self._odStateGuideShown then return end
    if self._phase ~= self._cfg.Phase.OD and self._phase ~= self._cfg.Phase.Fire then return end
    self._odStateGuideShown = true
    self:ShowGuide(self._cfg.Guide.ODState, function(owner)
        if owner._phase == owner._cfg.Phase.OD or owner._phase == owner._cfg.Phase.Fire then
            owner:SetTutorialObjective(owner._cfg.Guide.ODState)
        end
    end)
    self:SetTutorialObjective(self._cfg.Guide.ODState)
end

-- 查询完整技能状态补足起手与结束事件；喷火已退出技能状态或切换到其他技能才认定结束，后摇不提前推进。
function Level:UpdateTutorialActionState()
    local p = self._cfg.Phase
    if self._phase ~= p.Fire and self._phase ~= p.Limit then return end
    if self._phase == p.Fire and not self._fireStarted then self:StartFire() end
    local hasBossAction, bossAction = self._proxy:TryGetCurrentAction(self._boss)
    local bossDoingSkill = self._proxy:CheckNpcFullActionState(self._boss, ENpcAction.Skill, -1)
    if bossDoingSkill and hasBossAction and bossAction == self._cfg.Action.BossFire then
        if not self._fireStarted then
            self._fireStarted = true
            self._fireElapsed = 0
        end
    elseif self._fireStarted and not self._fireEnded and not self._fireAborted then
        self:MarkTutorialFireEnded()
    end
    if self._phase == p.Limit then
        local hasAction, action = self._proxy:TryGetCurrentAction(self._player)
        local playerDoingSkill = self._proxy:CheckNpcFullActionState(self._player, ENpcAction.Skill, -1)
        if playerDoingSkill and hasAction and self._cfg.SkillAction.PlayerLimits[action] then
            self:BeginLimitAdvance()
        end
    end
end

-- 极限技真实起手仅触发一次并补满生命；该计时仅用于原护盾检查，与引导完成后的FC倒计时独立。
function Level:BeginLimitAdvance()
    if self._phase ~= self._cfg.Phase.Limit or self._limitAdvanceElapsed ~= nil then return end
    self._limitCast = true
    self._limitAdvanceElapsed = 0
    self._limitProtectionChecked = false
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.LimitReady, 0)
    self:SetEnergy(self._player, ENpcAttrib.Life, self._proxy:GetNpcAttribMaxValue(self._player, ENpcAttrib.Life))
end

-- 极限技引导结束后启动一次FC倒计时；不要求玩家成功释放，也不依赖白龙喷火退出状态。
function Level:BeginLimitGuideAdvance()
    if self._phase ~= self._cfg.Phase.Limit or self._limitGuideAdvanceElapsed ~= nil then return end
    self._limitGuideAdvanceElapsed = 0
end

-- 原护盾帧后仅检查一次；原护盾未到账时补同一Buff，已有护盾不刷新或叠加，保留真实伤害消耗。
function Level:EnsureLimitProtection()
    if self._limitProtectionChecked then return end
    self._limitProtectionChecked = true
    local protection = self._cfg.PlayerLimitProtection
    if not self._proxy:CheckBuffByKind(self._player, protection.Armor) then
        self._proxy:ApplyMagic(self._player, self._player, protection.Armor, 1)
    end
    if not self._proxy:CheckBuffByKind(self._player, protection.Shield)
        or self._proxy:GetNpcProtector(self._player) <= 0 then
        self._proxy:RemoveBuff(self._player, protection.Shield)
        self._proxy:ApplyMagic(self._player, self._player, protection.Shield, 1)
    end
end

-- 完整喷火结束事件或实际状态查询只记录一次；恢复白龙AI，下一次更新开始累计FC进入延迟。
function Level:MarkTutorialFireEnded()
    if not self._fireStarted or self._fireEnded then return end
    self._fireEnded = true
    self._fireAborted = false
    self._fireEndAdvanceElapsed = 0
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.BossNormalAI, 1)
end

-- 真实极限技起手后检查护盾；引导完成后的下一次更新开始独立计时，到时进入FC，不检查技能结束。
function Level:UpdateLimitAdvance(dt)
    if self._phase ~= self._cfg.Phase.Limit then return end
    if self._limitAdvanceElapsed ~= nil then
        self._limitAdvanceElapsed = self._limitAdvanceElapsed + dt
        if self._limitAdvanceElapsed >= self._cfg.LimitProtectionCheckDelay then self:EnsureLimitProtection() end
    end
    if self._limitGuideAdvanceElapsed == nil then return end
    self._limitGuideAdvanceElapsed = self._limitGuideAdvanceElapsed + dt
    local delay = self._cfg.LimitGuideAdvanceWait + self._cfg.FireEndAdvanceDelay
    if self._limitGuideAdvanceElapsed >= delay then self:SetPhase(self._cfg.Phase.Chain) end
end

-- 从喷火实际起手后的下一帧累计配置延迟，再进入时停极限技引导；失败起手保持等待并重试。
function Level:UpdateODSkillIntro(dt)
    if self._phase ~= self._cfg.Phase.Fire or not self._fireStarted then return end
    self._fireElapsed = self._fireElapsed + dt
    if self._fireElapsed >= self._cfg.ODSkillGuideDelay then self:SetPhase(self._cfg.Phase.Limit) end
end

-- 从真实破韧后的下一次Update起计时；倒地展示后开启QTE，按钮确认后启动下一阶段延迟。
function Level:UpdatePursuitIntro(dt)
    if self._phase ~= self._cfg.Phase.Pursuit or self._pursuitGuideShown then return end
    self._pursuitIntroElapsed = self._pursuitIntroElapsed + dt
    if self._pursuitIntroElapsed < self._cfg.PursuitGuideDelay then return end
    self._pursuitGuideShown = true
    self._proxy:ApplyMagic(self._player, self._player, self._cfg.Magic.PursuitReady, 1)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.PursuitReady, 1)
    self:ShowGuide(self._cfg.Guide.Pursuit, function(owner)
        owner:BeginPursuitAdvance()
    end)
end

-- 追击教程按键确认后仅启动一次延迟；保留按键被时停UI消费时的补发动作，不依赖动作退出。
function Level:BeginPursuitAdvance()
    if self._phase ~= self._cfg.Phase.Pursuit or not self._pursuitGuideShown
        or self._pursuitAdvanceScheduled then return end
    self._pursuitAdvanceScheduled = true
    if not self._pursuitAction then self:CastPlayerTutorialAction("Pursuit") end
    -- 文本回调在本帧计时器更新后执行，新延迟从下一帧起算，避免提前消费本帧时长。
    self._timer:Schedule(self._cfg.PursuitAdvanceDelay, self, function(owner)
        if owner._phase == owner._cfg.Phase.Pursuit then owner:SetPhase(owner._cfg.Phase.OD) end
    end)
end

-- 白龙介绍实际起播后按配置延迟出场，发布出场通知供玩家端锁头并增攻；短文本先结束也等出场后继续。
function Level:UpdateBossIntroduction(dt)
    if self._phase ~= self._cfg.Phase.Part or self._boss > 0
        or self._proxy:GetLevelMemoryInt(self._cfg.Memory.BossIntroStarted) ~= self._bossIntroSerial then return end
    self._bossIntroElapsed = self._bossIntroElapsed + dt
    if self._bossIntroElapsed < self._cfg.BossRevealDelay then return end
    self._boss = self:RevealTutorialNpc("Boss", self._spots.Boss, self._spots.Center)
    self:HideTutorialAggroLines()
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Boss, self._boss)
    self:PrepareTutorialPartDefense()
    local m = self._cfg.Magic
    for _, magic in ipairs({ m.LockLife, m.LockBreak, m.LockBreakDamage, m.LockOD }) do
        self._proxy:ApplyMagic(self._boss, self._boss, magic, 1)
    end
    self._proxy:SetNpcBreakGaugeActive(self._boss, false)
    self:TryStartPartIntroduction()
end

-- 部位任务发布时开启倍率和进攻横幅；显示时长结束后先关闭横幅，再开启白龙普通进攻AI。
function Level:TryStartPartIntroduction()
    if self._phase ~= self._cfg.Phase.Part or not self._bossIntroFinished or self._boss <= 0 then return end
    self._bossIntroFinished = false
    local g = self._cfg.Guide
    self:ShowGuide(g.PartIntro, function(current)
        current:ShowGuide(g.LockPC, function(nextOwner)
            nextOwner:ShowGuide(g.PartDamage, function(lastOwner)
                lastOwner:ShowGuide(g.PartPractice, function(practiceOwner)
                    practiceOwner._partPractice = true
                    practiceOwner:TryFinishPartPractice()
                    if not practiceOwner._partDestroyed then
                        practiceOwner:SetTutorialPartMultiplier(true)
                        practiceOwner:SetTutorialObjective(g.PartPractice)
                        practiceOwner._proxy:SetLevelMemoryInt(practiceOwner._cfg.Memory.BossAIWarning, 1)
                        practiceOwner._timer:Schedule(practiceOwner._cfg.Tip.BossAttackWarningDuration, practiceOwner, function(tipOwner)
                            tipOwner._proxy:SetLevelMemoryInt(tipOwner._cfg.Memory.BossAIWarning, 0)
                            -- 提前完成部位任务也保持正常AI；若已进入后续强制演出则不重开技能轴。
                            if tipOwner._phase == tipOwner._cfg.Phase.Part or tipOwner._phase == tipOwner._cfg.Phase.Pursuit then
                                tipOwner._proxy:SetLevelMemoryInt(tipOwner._cfg.Memory.BossNormalAI, 1)
                            end
                        end)
                    end
                end)
            end)
        end)
    end)
end

-- 部位任务发布时给白龙添加四个部位破坏系数Buff，真实击破立即移除，状态去重。
function Level:SetTutorialPartMultiplier(enabled)
    if self._partMultiplierActive == enabled then return end
    self._partMultiplierActive = enabled
    for _, magic in pairs(self._cfg.BossParts) do
        if enabled then self._proxy:ApplyMagic(self._boss, self._boss, magic, 1)
        else self._proxy:RemoveBuff(self._boss, magic) end
    end
end

-- 部位教学暂时将白龙防御对齐首个木桩；记录本次加值，避免修改共享单位属性表。
function Level:PrepareTutorialPartDefense()
    if self._partDefenseDelta ~= nil then return end
    self._partDefenseDelta = self._cfg.SmallDefense
        - self._proxy:GetNpcAttribValue(self._boss, ENpcAttrib.Defense)
    self._proxy:AddNpcAttribAdditive(self._boss, ENpcAttrib.Defense, self._partDefenseDelta, 0)
end

-- 真实部位击破后撤销本关加值；后续OD与极限技教学沿用白龙原防御。
function Level:RestoreTutorialPartDefense()
    if self._partDefenseDelta == nil then return end
    self._proxy:AddNpcAttribAdditive(self._boss, ENpcAttrib.Defense, -self._partDefenseDelta, 0)
    self._partDefenseDelta = nil
end

-- 真实击破保持白龙普通AI开启，立即撤销倍率并清除任务；提前击破待讲解结束后倒地追击。
function Level:MarkTutorialPartDestroyed()
    if self._partDestroyed then return end
    self._partDestroyed = true
    self:SetTutorialPartMultiplier(false)
    self:SetTutorialObjective(0)
    self:TryFinishPartPractice()
end

-- 定期查询本关白龙实际部位状态，补足来源UUID不同或事件漏收的情况；不按经过时间强制破坏。
function Level:CheckTutorialPartCompletion(dt)
    if self._phase ~= self._cfg.Phase.Part or self._partDestroyed or self._boss <= 0 then return end
    self._partPollElapsed = self._partPollElapsed + dt
    if self._partPollElapsed < self._cfg.PartPollInterval then return end
    self._partPollElapsed = 0
    for partId, _ in pairs(self._cfg.BossParts) do
        if self._proxy:GetPartAttribValue(self._boss, partId, self._cfg.PartAttribState)
            == self._cfg.PartStateBroken then
            self:MarkTutorialPartDestroyed()
            return
        end
    end
end

-- 整段练习说明结束且真实部位已破坏时推进；恢复韧性显示、教学属性与削韧，触发真实破韧追击，仅一次。
function Level:TryFinishPartPractice()
    if not self._partPractice or not self._partDestroyed then return end
    self._partPractice = false
    self:RestoreTutorialPartDefense()
    self._timer:Schedule(0.2, self, function(owner)
        if owner._phase ~= owner._cfg.Phase.Part then return end
        owner._proxy:SetNpcBreakGaugeActive(owner._boss, true)
        owner._proxy:ApplyMagic(owner._boss, owner._boss, owner._cfg.Magic.UnlockBreakDamage, 1)
        owner._proxy:ApplyMagic(owner._boss, owner._boss, owner._cfg.Magic.UnlockBreak, 1)
        owner._proxy:ApplyMagic(owner._player, owner._boss, owner._cfg.Magic.ForceBreak, 1)
        owner:SetPhase(owner._cfg.Phase.Pursuit)
    end)
end

-- 持续战斗任务跨教程与阶段保留；进入FC领域允许替换为乘胜追击，二者均在白龙真实死亡后清理。
function Level:SetTutorialObjective(guideId)
    local objective = self._cfg.Objective[guideId] or 0
    if self._bossDefeatObjectiveActive and self._phase < self._cfg.Phase.End
        and self._boss > 0 and not self._proxy:IsNpcDead(self._boss)
        and objective ~= self._cfg.FieldObjective then return end
    self._bossDefeatObjectiveActive = objective == self._cfg.PersistentObjective or objective == self._cfg.FieldObjective
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Objective, objective)
end

-- 请求教程时清理普通任务并记录回调；击败光煌龙或乘胜追击持续任务继续显示，序号防止重复推进。
function Level:ShowGuide(id, callback)
    self:SetTutorialObjective(0)
    self._pendingGuideFinish = nil
    self._guideSerial = self._guideSerial + 1
    self._guideId = id
    self._guideCallback = callback
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Guide, id)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.GuideSerial, self._guideSerial)
end

-- 生成指定阵营NPC并面向战场，返回运行时UUID。
function Level:Spawn(id, camp, position)
    local npc = self._proxy:GenerateNpc(id, camp, position, { x = 0, y = 180, z = 0 })
    self._proxy:SetNpcFaceToPosition(npc, self._spots.Center)
    return npc
end

-- 预创建四单位并隐藏；教学队友补齐分支标记，利用客户端PopInputCache入口建立其动画输出轨道。
function Level:PrecreateTutorialNpcs()
    self._precreatedNpcs = {}
    for _, name in ipairs({ "Small", "Boss", "Partner1", "Partner2" }) do
        local offset = self._cfg.PrecreateOffsets[name]
        local center = self._spots.Center
        local camp = (name == "Small" or name == "Boss") and ENpcCampType.Camp2 or ENpcCampType.Camp1
        local npc = self._proxy:GenerateNpc(self._cfg.Npc[name], camp,
            { x = center.x + offset.x, y = center.y + offset.y, z = center.z + offset.z },
            { x = 0, y = 180, z = 0 }, true, false)
        self._precreatedNpcs[name] = npc
        self._proxy:SetNpcActive(npc, false)
        self._proxy:ApplyMagic(npc, npc, self._cfg.Magic.LockLife, 1)
        if name == "Partner1" or name == "Partner2" then
            -- 该接口内部使用GetNpcAnimationTrack懒创建轨道；AI队友没有玩家输入缓存，仅执行初始化。
            self._proxy:PopInputCache(npc)
            self._proxy:ApplyMagic(npc, npc, self._cfg.PartnerStyleMagics[name == "Partner1" and 1 or 2], 1)
        end
    end
end

-- 将预创建单位移到正式出场点后恢复模型和碰撞，保持原UUID及资源，不再次召唤。
function Level:RevealTutorialNpc(name, position, facePosition)
    local npc = self._precreatedNpcs[name]
    self._proxy:AbortAction(npc, true)
    self._proxy:SetNpcPosition(npc, position, false)
    self._proxy:TeleportResetNpcOnGround(npc)
    self._proxy:SetNpcFaceToPosition(npc, facePosition)
    self._proxy:SetNpcActive(npc, true)
    self._proxy:ApplyMagic(npc, npc, self._cfg.Magic.Spawn, 1)
    return npc
end

-- 显示预创建9909并调整生命与防御，解除锁血后发布实例供本地锁定；保留临时炮台回退开关。
function Level:SpawnTutorialDummy()
    self._small = self:RevealTutorialNpc("Small", self._spots.Small, self._spots.Player)
    self._proxy:AddNpcAttribAdditive(self._small, ENpcAttrib.Life,
        self._cfg.SmallLife - self._proxy:GetNpcAttribMaxValue(self._small, ENpcAttrib.Life), 0)
    self._proxy:AddNpcAttribAdditive(self._small, ENpcAttrib.Defense,
        self._cfg.SmallDefense - self._proxy:GetNpcAttribValue(self._small, ENpcAttrib.Defense), 0)
    self:SetEnergy(self._small, ENpcAttrib.Life, self._cfg.SmallLife)
    self._proxy:ApplyMagic(self._small, self._small, self._cfg.Magic.UnlockLife, 1)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Small, self._small)
    if self._cfg.TemporarySmall then
        self._proxy:ApplyMagic(self._small, self._small, self._cfg.Magic.DisableCast, 1)
        self._proxy:ApplyMagic(self._small, self._small, self._cfg.Magic.DisableMove, 1)
        self:KeepTemporaryEnemyInactive()
    end
end

-- 直接通知已挂载炮台脚本关闭AI，不依赖其未注册的Lua事件；持续覆盖原脚本4秒延迟开AI任务。
function Level:KeepTemporaryEnemyInactive()
    if not self._cfg.TemporarySmall or self._phase ~= self._cfg.Phase.Basic or self._small <= 0
        or not self._proxy:CheckNpc(self._small) or self._proxy:IsNpcDead(self._small) then return end
    local script = self._proxy:GetActorScriptObject(EScriptType.Npc, self._small, self._cfg.SmallScriptId)
    if script then
        script:HandleLuaEvent(EFightLuaEvent.RelinkSetAIActivate,
            { NpcUUid = self._small, IsActivated = false })
    end
end

-- 设置当前能量值；ChangeAttribValue接收增量，因此先减去当前值。
function Level:SetEnergy(npc, attrib, value)
    local current = self._proxy:GetNpcAttribValue(npc, attrib)
    self._proxy:ChangeAttribValue(npc, attrib, math.floor(value) - current, 0)
end

-- 第一段喷火后设置全队教学残血，保留锁1血保障玩家可完成后续教学。
function Level:SetTeamLowLife()
    local team = { self._player, self._partners[1], self._partners[2] }
    for _, npc in ipairs(team) do
        self:SetEnergy(npc, ENpcAttrib.Life,
            self._proxy:GetNpcAttribMaxValue(npc, ENpcAttrib.Life) * self._cfg.LowLifeRate)
    end
end

-- 等前招完整结束再释放喷火；起手后恢复普通AI，原生技能状态阻止普通选招抢占，结束后可自然继续进攻。
function Level:StartFire()
    if self._phase ~= self._cfg.Phase.Fire or self._fireStarted then return end
    if self._proxy:CheckNpcFullActionState(self._boss, ENpcAction.Skill, -1) then return end
    self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.LockOD, 1)
    self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.LockBreakDamage, 1)
    if self._proxy:CastActionToTarget(self._boss, self._cfg.Action.BossFire, self._player) then
        self._fireStarted = true
        self._fireElapsed = 0
        self._fireEnded = false
        self._fireAborted = false
        self._fireEndAdvanceElapsed = nil
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.BossNormalAI, 1)
    end
end

-- 入场一次性覆盖本场有效属性为七实1级基础+成长，生命采用喷火承伤预算；不修改存档、技能和角色等级。
function Level:ApplyTutorialPlayerAttributes()
    if self._playerAttributesApplied then return end
    self._playerAttributesApplied = true
    for name, configured in pairs(self._cfg.PlayerLevelOneAttributes) do
        local attrib = ENpcAttrib[name]
        if attrib ~= nil then
            local desired = name == "Life" and self._cfg.PlayerLife or configured
            local current = self._proxy:GetNpcAttribMaxValue(self._player, attrib)
            self._proxy:AddNpcAttribAdditive(self._player, attrib, desired - current, 0)
        end
    end
    self:SetEnergy(self._player, ENpcAttrib.Life, self._cfg.PlayerLife)
end

-- 将三人大招能量填至真实上限，供玩家先手和两名AI同步释放使用。
function Level:FillUltimate(npc)
    self:SetEnergy(npc, ENpcAttrib.ExSkillPoint,
        self._proxy:GetNpcAttribMaxValue(npc, ENpcAttrib.ExSkillPoint))
end

-- 玩家FC起始帧暂停队友普攻并同步释放两名队友大招，进入领域后恢复普攻循环。
function Level:BeginPlayerFirstChain()
    if self._phase ~= self._cfg.Phase.Chain or self._chainPartnersStarted then return end
    self._chainPartnersStarted = true
    self._awaitPlayerUltimate = false
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.PlayerUltimateReady, 0)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.PartnerAI, 0)
    for _, npc in ipairs(self._partners) do self:CastPartnerUltimate(npc) end
end

-- 玩家先手后同步释放队友真实大招，沿用动作帧的FullChainSkillStart/End进入原生FC。
function Level:CastPartnerUltimate(npc)
    self:FillUltimate(npc)
    self._proxy:AbortAction(npc, true)
    local action = npc == self._partners[2] and self._cfg.Action.HealerUltimate or self._cfg.Action.PartnerUltimate
    self._proxy:CastSkillActionToNpcNotCheck(npc, action, self._boss, 0, 0)
end

-- 引导确认后补发真实动作；极限技成功起手仅启动承伤保护检查，FC倒计时由引导完成独立启动。
function Level:CastPlayerTutorialAction(kind)
    local form = self._proxy:CheckBuffByKind(self._player, self._cfg.PlayerAxeBuff) and "Axe" or "Cannon"
    local action = self._cfg.Action["Player" .. form .. kind]
    if kind == "Ultimate" then
        self:SetEnergy(self._player, ENpcAttrib.ExSkillPoint, 0)
    elseif kind == "Limit" then
        self._proxy:SetTeamWorkEnergy(self._player, 0)
        self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._player, 0)
    end
    self._proxy:AbortAction(self._player, true)
    local success = self._proxy:CastSkillActionToNpcNotCheck(self._player, action, self._boss, 0, 0)
    if success and kind == "Limit" then self:BeginLimitAdvance() end
end

-- 终结碎镜后解除白龙锁血并造成真实伤害；死亡事件才触发胜利结算。
function Level:FinishBoss()
    if self._finalDamageDone then return end
    self._finalDamageDone = true
    self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.UnlockLife, 1)
    self._proxy:ApplyMagic(self._player, self._boss, self._cfg.Magic.FinishDamage, 1)
end

function Level:Terminate()
    self._audioPlayer:Terminate()
end

return Level
