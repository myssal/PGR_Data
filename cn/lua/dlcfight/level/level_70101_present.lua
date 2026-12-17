--v3
local CommanderFightControlCenter = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightControlCenter")

---@class XLevelScript70101
---@field _proxy XDlcCSharpFuncs
---@field _fightControlCenter XHaru2CommanderFightControlCenter
---@field _moveTriggerRising boolean 场景触发器是否正在向地面节点移动
local XLevelScript70101 = XDlcScriptManager.RegLevelPresentScript(70101)
local Ctx = CS.EnhancedInput.EInputMappingContext

local COMMANDER_KIND = 7000
local PT_START_SKILL_ID = 7000115

-- 引导Id沿用项目现有配置；本流程不要求引导Id全局唯一。
local SOFT_GUIDE_ID = 7010101
local STRONG_GUIDE_ID = 7010102
local BALL1_GUIDE_ID = 7010103
local SECOND_BREAK_GUIDE_ID = 7010104
local DODGE_GUIDE_ID = 7010105
local ATTACK_GUIDE_ID = 7010106
local BALL2_GUIDE_ID = 7010107
local POST_DRAMA_GUIDE_ID = 7010109
-- 沿用9025/9026的Level BB跨端通知模式；每个Npc独立请求键，避免同帧加载互相覆盖。
local LOAD_NPC_BB_KEYS = {
    [80000002] = 70101101,
    [80000003] = 70101102,
    [80000004] = 70101103,
    [80000005] = 70101104,
    [80000014] = 70101105,
    [80000013] = 70101106,
    [80000017] = 70101107,
    [80000007] = 70101108,
    [80000018] = 70101109,
    [80000012] = 70101110,
}
local TEACH3_BUFF_ID = 8500030
local TEACH_DODGE_BUFF_ID = 8502999
local BALL2_FINISH_BUFF_ID = 8500603

-- 教学阶段：第一批破韧教学 -> 第二批Ball1教学 -> 第三批玩家Buff触发Dodge引导 -> 完成。
local TeachPhase = {
    WaitDrama = 0,
    PrepareTeach1 = 1,
    NormalAttack = 2,
    BreakQte = 3,
    PrepareTeach2 = 5,
    SecondWaveBreak = 6,
    WaitTeach2Dead = 7,
    PrepareTeach3 = 8,
    WaitTeach3Npc17 = 9,
    WaitPlayerBuff = 10,
    DodgeGuide = 12,
    WaitBall2GuideDelay = 13,
    Ball2Guide = 14,
    Finished = 18,
}

---@param proxy XDlcCSharpFuncs
function XLevelScript70101:Ctor(proxy)
    self._fightControlCenter = CommanderFightControlCenter.New(self)
end

-- 玩家可能在教学结束后才就绪。本地主控为指挥官时配置 PT，能量由战斗积累，解锁由养成提供。
function XLevelScript70101:TryConfigureCommanderPT()
    local center = self._fightControlCenter
    if center._commanderInitialized or center._terminated then
        return
    end
    local npcUUID = self._proxy:GetLocalPlayerNpcId()
    if npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) and self._proxy:GetNpcKind(npcUUID) == COMMANDER_KIND then
        center._commanderInitialized = self._proxy:Haru2ConfigureCommanderPT(npcUUID)
    end
end

function XLevelScript70101:Terminate()
    self:CancelBreakQteGuideDelay()
    self._fightControlCenter:Terminate()
    if XMain.IsClient then
        self._proxy:SetHaru2EnhancedInputActive(false)
    end
end

---@param placeId number
function XLevelScript70101:RequestLevelNpcLoad(placeId)
    if placeId == nil or placeId <= 0 then
        return
    end

    local bbKey = LOAD_NPC_BB_KEYS[placeId]
    if bbKey == nil then
        XLog.Error("[Level70101] 未配置Npc加载请求键，PlaceId=" .. tostring(placeId))
        return
    end

    self._proxy:SetBBInt(XVarDomain.Level, 0, bbKey, 1)
end

function XLevelScript70101:Init()
    -- 单人 PT 只接入启动技能和战斗输入；倒计时与耗尽后的收尾由指挥官 PT 组件处理。
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
    if XMain.IsClient then
        self._proxy:SetHaru2EnhancedInputActive(true)
    end

    -----------------原场景触发器演出配置----------------
    self._BossNpc = 80000012
    self._MoveTrigger = 80000053
    self._Player = self._proxy:GetLocalPlayerNpcId()

    self._singleDramaPlayTime = 30 -- 单次剧情播放时间，单位秒
    self._originNodeIndex = 1 -- 初始节点
    self._underGroundNodeIndex = 2 -- 地下节点
    self._triggerMoveToNodeSpeed = 150 -- 触发器物件移动速度
    self._curMoveTimerTaskId = 0 -- 当前移动计时器任务Id
    self._moveTriggerRising = false
    self._delayMoveTriggerToUnderGround = false -- 延迟移动触发器到地下节点

    self._proxy:RegisterEvent(EWorldEvent.ActorTrigger)
    self._proxy:RegisterEvent(EWorldEvent.SceneObjectMoveStop)
    self._proxy:RegisterEvent(EWorldEvent.DramaBegin)
    self._proxy:RegisterEvent(EWorldEvent.DramaFinish)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcLoadComplete)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.RelinkGuideFinish)

    -----------------教学流程配置----------------
    self._Teach1Npc1 = 80000002
    self._Teach1Npc2 = 80000003
    self._Teach2Npc1 = 80000004
    self._Teach2Npc2 = 80000005
    self._Teach2Npc3 = 80000014
    self._Teach3Npc1 = 80000013
    self._Teach3Npc2 = 80000017
    self._Teach3Npc3 = 80000007
    self._TeachSceneObject = 80000001
    self._TeachSceneObject1 = 80000096
    self._TeachSceneObject2 = 80000097
    self._TeachSceneObject3 = 80000098
    self._TeachEndSceneObject = 80000003
    self._TeachEndNpc = 80000021
    self._TeachStopNpc = 80000010
    self._TeachFinalNpc = 80000018
    self._Teach1NpcCreateBuffId = 8500609
    self._TeachNpcCreateBuffId = 8500606
    self._teachTarget = 0
    self._Teach2Npc1UUID = 0
    self._Teach2Npc2UUID = 0
    self._Teach2Npc3UUID = 0
    self._Teach3Npc1UUID = 0
    self._Teach3Npc2UUID = 0
    self._Teach3Npc3UUID = 0
    self._teachNpcCreateBuffPlaceIdMap = {}
    self._teachNpcSpawnedPlaceIdMap = {}
    self._Teach1NpcPlaceIds = {
        self._Teach1Npc1,
        self._Teach1Npc2,
    }
    self._Teach2NpcPlaceIds = {
        self._Teach2Npc1,
        self._Teach2Npc2,
        self._Teach2Npc3,
    }
    self._Teach3NpcPlaceIds = {
        self._Teach3Npc1,
        self._Teach3Npc2,
        self._Teach3Npc3,
    }

    self._teachPhase = TeachPhase.WaitDrama
    self._hasStartedTeach = false -- 防止指定剧情结束事件重复启动教学
    self._hasCheckedTeachFallback = false -- 80000021实例就绪后只执行一次教学保底检查
    self._hasPreparedTeachEndNpc = false -- 防止80000021重复添加Buff和重复关闭AI
    self._hasPreparedTeach2 = false -- 防止第二批Npc重复添加Buff和重复创建计时器
    self._hasTriggeredSecondBreak = false -- 任意第二批Npc破韧后只触发一次最终引导
    self._hasShownAttackGuide = false -- 7010105完成后只弹出一次7010106
    self._pendingAttackGuide = false -- 延迟到下一帧播放7010106，避开7010105关闭回调重入
    self._hasAddedBall2FinishBuff = false -- 7010107完成后只给指定存活Npc添加一次8500603
    self._hasReceivedTeachDodgeBuff = false -- 记录第三波教学期间玩家是否曾获得8502999，避免1秒Buff提前消失
    self._pendingGuideId = 0 -- 等待UiDlcGuide完成异步打开后播放的引导Id
    self._pendingGuideType = 0 -- 等待播放的引导节点类型
    self._breakQteGuideDelayTimerTaskId = 0 -- 检测到破韧按钮Context后延迟0.5秒进入强引导
    self._lastTeachButtonUiType = 0 -- 最近一次明确开放的教学按钮所属面板，用于后续Npc刷出时补显示。
    self._lastTeachButtonOperationKey = 0 -- 最近一次明确开放的教学按钮操作键。
    self._hasShownDodgeGuide = false -- 仅在7010105节点实际进入显示状态后置为true。
    self._hasTriggeredDodgeGuideFallback = false -- Dodge引导0.5秒保底只允许补触发一次。
    self._hasStartedFinalNpcTeach = false -- 防止节点18重复启动80000018收尾流程
    self._hasFinishedFinalNpcTeach = false -- 80000018死亡后结束收尾流程
    self._hasStoppedTeach = false -- 80000010存活或7010109完成后，永久停止本轮后续教学
    self._hasRestoredStoppedTeachUi = false -- 玩家实例就绪后只恢复一次被教学调整的UI
    self._hasStartedDrama005 = false -- 记录剧情开始状态，为延迟加载的80000010补做死亡处理

    -----------------Drama005后任务目标引导配置----------------
    self._PostDramaQuestId = 700101
    self._PostDramaObjectiveId = 24
    self._hasFinishedDrama005 = false
    self._hasShownPostDramaGuide = false
    self._postDramaGuideTimerTaskId = 0
    self._postDramaPendingGuideId = 0
    self._postDramaPendingGuideType = 0
    self._pendingStopTeachAfterPostDramaGuide = false -- 7010109关闭完成后下一帧终止旧教学

    -----------------Boss战流程配置----------------
    self._bossNpcUUID = 0
    self._bossPlayerNpcId = 0
    self._bossMissileTimerTaskId = 0
    self._bossExtraMissileTimerTaskId = 0
    self._bossScanCycleTimerTaskId = 0
    self._bossScanRowTimerTaskId = 0
    self._bossBuildingMissileTimerTaskId1 = 0
    self._bossBuildingMissileTimerTaskId2 = 0
    self._bossMissileFlowStarted = false
    self._bossHideBuffCheckUUID = 0
    self._hasAddedBossStartBuff = false
    self._hasLoggedBossBuffsAtFirstShot = false

    -- 80000010已经存活时直接终止教学；否则处理80000021并检查教学保底。
    if not self:TryStopTeachForNpc10() then
        self:TryPrepareTeachEndNpc()
        self:TryStartTeachFallback()
    end
end

---@param dt number
function XLevelScript70101:Update(dt)
    self:TryConfigureCommanderPT()

    -- 单机流程中玩家可能在Init之后才创建，因此在Update中补取玩家Npc。
    if self._Player == 0 then
        self._Player = self._proxy:GetLocalPlayerNpcId()
    end

    -- Drama005后的任务目标引导与旧教学流程完全独立，旧教学停止后仍需继续检测和显示。
    self:UpdatePostDramaGuide()
    self:TryShowPendingPostDramaGuide()

    -- 7010109关闭事件回调结束后再终止旧教学，避免在引导节点关闭过程中重入隐藏。
    if self._pendingStopTeachAfterPostDramaGuide then
        self._pendingStopTeachAfterPostDramaGuide = false
        self:StopTeachGuideFlow()
    end

    -- 教学被终止后只补做UI恢复，不再推进阶段或弹出新的引导。
    if self._hasStoppedTeach then
        self:TryRestoreStoppedTeachUi()
        return
    end

    -- 7010105关闭完成后再播放7010106，避免同一引导节点被旧关闭流程再次隐藏。
    if self._pendingAttackGuide then
        self._pendingAttackGuide = false
        self:RequestDlcGuide(ATTACK_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
    end

    -- UiDlcGuide是独立异步UI，等待其真正显示并注册到战斗UiManager后再调用ShowDlcGuide。
    self:TryShowPendingDlcGuide()
    self:UpdateTeachPhase()
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript70101:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.NpcSkillBeginBefore then
        -- 满能按键时，仅将本地主控的启动技交给控制中心，由它把本次释放编号传给角色。
        if self._fightControlCenter._commanderInitialized and eventArgs.SkillId == PT_START_SKILL_ID
            and eventArgs.LauncherNpcUUID == self._proxy:GetLocalPlayerNpcId() then
            self._fightControlCenter:HandleEvent(eventType, eventArgs)
        end
        return
    end

    -- 指定剧情结束后加载教学Npc并启动教学，不再检测Npc是否存活。
    if eventType == EWorldEvent.DramaFinish
        and eventArgs.DramaName == "Drama_100106_004"
        and not self._hasStartedTeach
        and not self:TryStopTeachForNpc10()
    then
        self:LoadTeachNpcAfterDrama()
    end

    -- Drama_100106_005开始播放时记录状态，并按80000021相同方式检查80000010后立即执行死亡。
    if eventType == EWorldEvent.DramaBegin
        and eventArgs.DramaName == "Drama_100106_005"
    then
        self._hasStartedDrama005 = true
        self:KillTeachStopNpc()
    end

    -- Drama_100106_005结束后开始独立检测任务700101目标节点24，旧教学延后到7010109完成后终止。
    if eventType == EWorldEvent.DramaFinish
        and eventArgs.DramaName == "Drama_100106_005"
    then
        self._hasFinishedDrama005 = true
        self:UpdatePostDramaGuide()
    end

    -----------------Boss战事件----------------
    if eventType == EWorldEvent.DramaFinish
        and eventArgs.DramaName == "Drama_100106_008"
    then
        self:StartBossMissileFlow()
    end

    -- Drama_100106_009开始时立即停止Boss定时发射子弹流程。
    if eventType == EWorldEvent.DramaBegin
        and eventArgs.DramaName == "Drama_100106_009"
    then
        self:StopBossMissileFlow()
    end

    -- Boss加载完成处理保持独立，不受教学终止状态影响。
    if eventType == EWorldEvent.NpcLoadComplete
        and eventArgs.NpcPlaceId == self._BossNpc
    then
        self:OnBossNpcLoadComplete(eventArgs.NpcId)
    end

    -- 80000010为延迟加载Npc；其一旦存活，立即终止本轮全部后续教学。
    if eventType == EWorldEvent.NpcLoadComplete
        and eventArgs.NpcPlaceId == self._TeachStopNpc
    then
        self:TryStopTeachForNpc10()
        if self._hasStartedDrama005 then
            self:KillTeachStopNpc()
        end
    end

    -- 教学终止状态只屏蔽教学事件，不影响下方原有关卡触发器和Boss场景物件逻辑。
    if not self._hasStoppedTeach then
        -- 7010109完成后记录旧教学终止状态；下一帧再执行，避开引导关闭回调重入。
        if eventType == EWorldEvent.RelinkGuideFinish
            and eventArgs.GuideId == POST_DRAMA_GUIDE_ID
        then
            self._pendingStopTeachAfterPostDramaGuide = true
        end

        -- 7010105完成后记录7010106待播放状态；下一帧再显示，避开引导关闭回调重入。
        if eventType == EWorldEvent.RelinkGuideFinish
            and eventArgs.GuideId == DODGE_GUIDE_ID
            and not self._hasShownAttackGuide
        then
            self._hasShownAttackGuide = true
            self._pendingAttackGuide = true
        end

        -- 7010107完成后只处理一次；80000013或80000007已死亡时各自跳过。
        if eventType == EWorldEvent.RelinkGuideFinish
            and eventArgs.GuideId == BALL2_GUIDE_ID
            and not self._hasAddedBall2FinishBuff
        then
            self._hasAddedBall2FinishBuff = true
            self:AddBall2FinishBuffToAliveTeachNpc()
        end

        -- Npc加载完成后处理教学Npc补充流程。
        if eventType == EWorldEvent.NpcLoadComplete then
            self:RecordTeachNpcSpawned(eventArgs.NpcPlaceId)
            self:RestoreLastTeachButtonAfterNpcLoad(eventArgs.NpcPlaceId)
            self:TryAdvanceTeach3ToWaitPlayerBuff()
            if eventArgs.NpcPlaceId == self._TeachEndNpc then
                self:TryPrepareTeachEndNpc()
                self:TryStartTeachFallback()
            end
        end

        -- 第三波教学期间记录玩家曾获得8502999；进入等待阶段前触发也不会因1秒Buff消失而丢失。
        if eventType == EWorldEvent.NpcAddBuff
            and eventArgs.BuffTableId == TEACH_DODGE_BUFF_ID
        then
            local playerNpcId = self._proxy:GetLocalPlayerNpcId()
            if playerNpcId > 0 and eventArgs.NpcUUID == playerNpcId then
                if self._teachPhase >= TeachPhase.PrepareTeach3
                    and self._teachPhase <= TeachPhase.WaitPlayerBuff
                then
                    self._hasReceivedTeachDodgeBuff = true
                end

                if self._teachPhase == TeachPhase.WaitPlayerBuff then
                    self._Player = playerNpcId
                    self:SetTeachPhase(TeachPhase.DodgeGuide)
                end
            end
        end

        -- Npc死亡时记录其确实刷出过，并检查当前教学波次是否已经提前全灭。
        if eventType == EWorldEvent.NpcDie then
            self:RecordTeachNpcSpawned(eventArgs.NpcPlaceId)
            self:TryAdvanceTeach3ToWaitPlayerBuff(eventArgs.NpcPlaceId)

            if eventArgs.NpcPlaceId == self._TeachFinalNpc
                and self._hasStartedFinalNpcTeach
                and not self._hasFinishedFinalNpcTeach
            then
                self._hasFinishedFinalNpcTeach = true
                self:KillTeachEndNpc()
            end

            self:TrySkipDeadTeachWave(eventArgs.NpcPlaceId)
        end
    end

    -- 保留原有关卡触发器进入逻辑。
    if eventType == EWorldEvent.ActorTrigger
        and self._proxy:IsPlayerNpc(eventArgs.EnteredActorUUID)
        and eventArgs.HostSceneObjectPlaceId == self._MoveTrigger
        and eventArgs.TriggerState == ETriggerState.Enter
    then
        self:TimerMove()
    end

    -- 上浮结束后消费待处理的下沉请求。
    if eventType == EWorldEvent.SceneObjectMoveStop
        and eventArgs.SceneObjectId == self._MoveTrigger
        and eventArgs.ToNodeId == self._originNodeIndex
    then
        self._moveTriggerRising = false
        if self._delayMoveTriggerToUnderGround then
            self._delayMoveTriggerToUnderGround = false
            self._proxy:MoveSceneObjectToNode(self._MoveTrigger, self._underGroundNodeIndex, self._triggerMoveToNodeSpeed)
        end
    end

end

function XLevelScript70101:StartBossMissileFlow()
    -- Boss战流程只初始化一次，不引用任何教学或引导状态。
    if self._bossMissileFlowStarted then
        return
    end

    self._bossMissileFlowStarted = true
    self:RequestLevelNpcLoad(self._BossNpc)
    self:TryAddBossBuffs()
    self._proxy:LoadSceneObject(self._MoveTrigger)
    self:StartBossMissileTimer()
    self:StartBossScanCycleTimer()
    self:StartBossBuildingMissileTimers()
end

---@param npcUUID number
function XLevelScript70101:OnBossNpcLoadComplete(npcUUID)
    if self._proxy:GetNpcUUID(self._BossNpc) == npcUUID then
        self:TryAddBossBuffs()
        return
    end

    -- 资源加载事件可能在PlaceId映射注册之前同步派发，等当前创建流程返回后再挂Buff。
    self._proxy:AddTimerTask(0, function()
        if self._proxy:GetNpcUUID(self._BossNpc) == npcUUID then
            self:TryAddBossBuffs()
        end
    end)
end

function XLevelScript70101:TryAddBossBuffs()
    -- 80000012可能延迟加载，开战和加载完成时都检查Boss是否存活。
    local bossNpcUUID = self._proxy:GetNpcUUID(self._BossNpc)
    if bossNpcUUID == nil
        or bossNpcUUID <= 0
        or not self._proxy:CheckNpc(bossNpcUUID)
        or self._proxy:IsNpcDead(bossNpcUUID)
    then
        return
    end

    if self._bossHideBuffCheckUUID ~= bossNpcUUID then
        if self._proxy:GetBuffStacks(bossNpcUUID, 8025052) == 0 then
            self._proxy:AddBuff(bossNpcUUID, 8025052)
        end

        -- AddBuff可能跨端提交，开战后延迟确认实际层数，缺失时补加一次。
        if self._bossMissileFlowStarted then
            self._bossHideBuffCheckUUID = bossNpcUUID
            local timerId = self._proxy:AddTimerTask(0.5, function()
                if self._bossHideBuffCheckUUID ~= bossNpcUUID then
                    return
                end
                self._bossHideBuffCheckUUID = 0

                if not self._bossMissileFlowStarted
                    or self._proxy:GetNpcUUID(self._BossNpc) ~= bossNpcUUID
                    or not self._proxy:CheckNpc(bossNpcUUID)
                    or self._proxy:IsNpcDead(bossNpcUUID)
                then
                    return
                end

                if self._proxy:GetBuffStacks(bossNpcUUID, 8025052) == 0 then
                    self._proxy:AddBuff(bossNpcUUID, 8025052)
                end
            end)
            if timerId == 0 then
                self._bossHideBuffCheckUUID = 0
            end
        end
    end

    -- 8500401只在Boss战开启后添加一次，Boss迟到时由加载完成事件补加。
    if self._bossMissileFlowStarted and not self._hasAddedBossStartBuff then
        self._proxy:AddBuff(bossNpcUUID, 8500401)
        self._hasAddedBossStartBuff = true
    end
end

function XLevelScript70101:StartBossMissileTimer()
    if not self._bossMissileFlowStarted or self._bossMissileTimerTaskId > 0 then
        return
    end

    -- 每15秒重新获取Boss和本地玩家实例，保证切人或延迟加载后仍能正确发射。
    self._bossMissileTimerTaskId = self._proxy:AddTimerTask(15, function()
        self._bossMissileTimerTaskId = 0
        if not self._bossMissileFlowStarted then
            return
        end

        if self:TryLaunchBossMissile() then
            self:StartBossMissileTimer()
        end
    end)
end

---@return boolean @Boss仍存活或尚未完成加载时返回true，继续下一轮计时。
function XLevelScript70101:TryLaunchBossMissile()
    self._bossNpcUUID = self._proxy:GetNpcUUID(self._BossNpc)
    if self._bossNpcUUID == nil
        or self._bossNpcUUID <= 0
        or not self._proxy:CheckNpc(self._bossNpcUUID)
    then
        return true
    end

    if self._proxy:IsNpcDead(self._bossNpcUUID) then
        self._bossMissileFlowStarted = false
        return false
    end

    self._bossPlayerNpcId = self._proxy:GetLocalPlayerNpcId()
    if self._bossPlayerNpcId == nil
        or self._bossPlayerNpcId <= 0
        or not self._proxy:CheckNpc(self._bossPlayerNpcId)
        or self._proxy:IsNpcDead(self._bossPlayerNpcId)
    then
        return true
    end

    -- 倒计时结束时记录指挥官当前位置，并在该坐标原地生成子弹。
    local playerPosition = self._proxy:GetNpcPosition(self._bossPlayerNpcId)
    if playerPosition == nil then
        return true
    end

    if not self._hasLoggedBossBuffsAtFirstShot then
        self._hasLoggedBossBuffsAtFirstShot = true
    end

    self._proxy:LaunchMissileFromPosToPos(
        self._bossNpcUUID,
        8026002,
        8026012,
        playerPosition,
        playerPosition,
        1
    )

    -- 本轮额外落点在中心子弹生成时一次性确定，后续延迟发射时不再跟随指挥官移动。
    local randomPositions = self:GetBossMissileRandomPositions(playerPosition)
    self:StartBossExtraMissileSequence(randomPositions, 1)
    return true
end

---@param positions Vector3[] @本轮提前确定的额外8026012落点。
---@param index number @下一枚待发射子弹的下标。
function XLevelScript70101:StartBossExtraMissileSequence(positions, index)
    if not self._bossMissileFlowStarted
        or index > #positions
        or self._bossExtraMissileTimerTaskId > 0
    then
        return
    end

    -- 中心子弹发射后等待0.5至1.5秒；之后每枚额外子弹也按相同随机间隔依次生成。
    local delay = 0.5 + math.random()
    self._bossExtraMissileTimerTaskId = self._proxy:AddTimerTask(delay, function()
        self._bossExtraMissileTimerTaskId = 0
        if not self._bossMissileFlowStarted then
            return
        end

        local bossNpcUUID = self._proxy:GetNpcUUID(self._BossNpc)
        if bossNpcUUID == nil
            or bossNpcUUID <= 0
            or not self._proxy:CheckNpc(bossNpcUUID)
            or self._proxy:IsNpcDead(bossNpcUUID)
        then
            return
        end

        local missilePosition = positions[index]
        self._proxy:LaunchMissileFromPosToPos(
            bossNpcUUID,
            8026002,
            8026012,
            missilePosition,
            missilePosition,
            1
        )
        self:StartBossExtraMissileSequence(positions, index + 1)
    end)
end

---@param centerPosition Vector3 @本轮15秒倒计时结束时记录的指挥官坐标。
---@return Vector3[] @额外8026012的固定落点列表。
function XLevelScript70101:GetBossMissileRandomPositions(centerPosition)
    local missileCount = math.random(1, 2)
    local minRadius = 6.01
    local maxRadius = 11.99
    local minDistanceSquare = 36
    local maxAttempts = missileCount * 30
    local positions = {}
    local attempts = 0

    -- 半径平方等概率采样，使落点在圆环面积内均匀分布，而不是集中在内圈。
    while #positions < missileCount and attempts < maxAttempts do
        attempts = attempts + 1
        local angle = math.random() * math.pi * 2
        local radiusSquare = minRadius * minRadius
            + math.random() * (maxRadius * maxRadius - minRadius * minRadius)
        local radius = math.sqrt(radiusSquare)
        local candidate = {
            x = centerPosition.x + math.cos(angle) * radius,
            y = centerPosition.y,
            z = centerPosition.z + math.sin(angle) * radius,
        }
        local isValid = true

        -- 只比较本轮额外子弹之间的间距，中心位置原有子弹不参与校验。
        for _, existingPosition in ipairs(positions) do
            local dx = candidate.x - existingPosition.x
            local dz = candidate.z - existingPosition.z
            local distanceSquare = dx * dx + dz * dz
            if distanceSquare < minDistanceSquare then
                isValid = false
                break
            end
        end

        if isValid then
            table.insert(positions, candidate)
        end
    end

    if #positions >= missileCount then
        return positions
    end

    -- 极端随机结果无法凑够数量时，在外圈按随机起始角度均匀分布，保证数量和6米间距。
    positions = {}
    local fallbackRadius = 11.99
    local startAngle = math.random() * math.pi * 2
    for index = 1, missileCount do
        local angle = startAngle + (index - 1) * math.pi * 2 / missileCount
        table.insert(positions, {
            x = centerPosition.x + math.cos(angle) * fallbackRadius,
            y = centerPosition.y,
            z = centerPosition.z + math.sin(angle) * fallbackRadius,
        })
    end
    return positions
end

function XLevelScript70101:StartBossScanCycleTimer()
    if not self._bossMissileFlowStarted or self._bossScanCycleTimerTaskId > 0 then
        return
    end

    -- Boss战开始90秒后触发第一轮扫描；每轮触发后重新计时90秒。
    self._bossScanCycleTimerTaskId = self._proxy:AddTimerTask(90, function()
        self._bossScanCycleTimerTaskId = 0
        if not self._bossMissileFlowStarted then
            return
        end

        self:StartBossScanLine()
        self:StartBossScanCycleTimer()
    end)
end

function XLevelScript70101:StartBossScanLine()
    -- 单轮扫描约5秒，正常情况下不会跨越下一轮90秒周期；计时器状态用于阻止异常重复启动。
    if not self._bossMissileFlowStarted or self._bossScanRowTimerTaskId > 0 then
        return
    end

    self:LaunchBossScanRow(366.309998)
end

---@param currentZ number @当前扫描行的Z坐标。
function XLevelScript70101:LaunchBossScanRow(currentZ)
    if not self._bossMissileFlowStarted then
        return
    end

    local bossNpcUUID = self._proxy:GetNpcUUID(self._BossNpc)
    if bossNpcUUID == nil
        or bossNpcUUID <= 0
        or not self._proxy:CheckNpc(bossNpcUUID)
        or self._proxy:IsNpcDead(bossNpcUUID)
    then
        return
    end

    -- 每排沿X轴从中心左右各20米铺开，共5枚；相邻子弹间隔10米，总跨度40米。
    for xOffset = -20, 20, 10 do
        local missilePosition = {
            x = 174.899994 + xOffset,
            y = 14.6099997,
            z = currentZ,
        }
        self._proxy:LaunchMissileFromPosToPos(
            bossNpcUUID,
            8026002,
            8026012,
            missilePosition,
            missilePosition,
            1
        )
    end

    -- 已抵达扫描终点时结束本轮，不再创建新的行推进计时器。
    if currentZ <= 321.320007 then
        return
    end

    local nextZ = currentZ - 10
    if nextZ < 321.320007 then
        nextZ = 321.320007
    end

    self._bossScanRowTimerTaskId = self._proxy:AddTimerTask(1, function()
        self._bossScanRowTimerTaskId = 0
        if not self._bossMissileFlowStarted then
            return
        end

        self:LaunchBossScanRow(nextZ)
    end)
end

function XLevelScript70101:StartBossBuildingMissileTimers()
    if not self._bossMissileFlowStarted then
        return
    end

    -- Boss战开始21.5秒后，在固定坐标沿世界坐标+Z方向发射一次8026015，对应旋转(0, 0, 0)。
    if self._bossBuildingMissileTimerTaskId1 <= 0 then
        self._bossBuildingMissileTimerTaskId1 = self._proxy:AddTimerTask(21.5, function()
            self._bossBuildingMissileTimerTaskId1 = 0
            if not self._bossMissileFlowStarted then
                return
            end

            self:TryLaunchBossBuildingMissile(
                { x = 161.179993, y = 13.5, z = 344.299988 },
                { x = 161.179993, y = 13.5, z = 345.299988 }
            )
        end)
    end

    -- Boss战开始61.2秒后，在固定坐标沿世界坐标+X方向发射一次8026015，对应旋转(0, 90, 0)。
    if self._bossBuildingMissileTimerTaskId2 <= 0 then
        self._bossBuildingMissileTimerTaskId2 = self._proxy:AddTimerTask(61.2, function()
            self._bossBuildingMissileTimerTaskId2 = 0
            if not self._bossMissileFlowStarted then
                return
            end

            self:TryLaunchBossBuildingMissile(
                { x = 167.128311, y = 13.5, z = 344.299988 },
                { x = 168.128311, y = 13.5, z = 344.299988 }
            )
        end)
    end
end

---@param launchPosition Vector3 @子弹固定发射坐标。
---@param targetPosition Vector3 @通过目标点方向表达子弹旋转。
function XLevelScript70101:TryLaunchBossBuildingMissile(launchPosition, targetPosition)
    local bossNpcUUID = self._proxy:GetNpcUUID(self._BossNpc)
    if bossNpcUUID == nil
        or bossNpcUUID <= 0
        or not self._proxy:CheckNpc(bossNpcUUID)
        or self._proxy:IsNpcDead(bossNpcUUID)
    then
        return
    end

    self._proxy:LaunchMissileFromPosToPos(
        bossNpcUUID,
        8026015,
        8026015,
        launchPosition,
        targetPosition,
        1
    )
end

function XLevelScript70101:StopBossMissileFlow()
    self._bossMissileFlowStarted = false

    if self._bossMissileTimerTaskId > 0 then
        self._proxy:RemoveTimerTask(self._bossMissileTimerTaskId)
        self._bossMissileTimerTaskId = 0
    end

    if self._bossExtraMissileTimerTaskId > 0 then
        self._proxy:RemoveTimerTask(self._bossExtraMissileTimerTaskId)
        self._bossExtraMissileTimerTaskId = 0
    end

    if self._bossScanCycleTimerTaskId > 0 then
        self._proxy:RemoveTimerTask(self._bossScanCycleTimerTaskId)
        self._bossScanCycleTimerTaskId = 0
    end

    if self._bossScanRowTimerTaskId > 0 then
        self._proxy:RemoveTimerTask(self._bossScanRowTimerTaskId)
        self._bossScanRowTimerTaskId = 0
    end

    if self._bossBuildingMissileTimerTaskId1 > 0 then
        self._proxy:RemoveTimerTask(self._bossBuildingMissileTimerTaskId1)
        self._bossBuildingMissileTimerTaskId1 = 0
    end

    if self._bossBuildingMissileTimerTaskId2 > 0 then
        self._proxy:RemoveTimerTask(self._bossBuildingMissileTimerTaskId2)
        self._bossBuildingMissileTimerTaskId2 = 0
    end
    
end

function XLevelScript70101:TimerMove()
    -- 通过计时器任务Id防止同一触发器被玩家创建、切人等流程重复触发。
    if self._curMoveTimerTaskId > 0 then
        return
    end

    -- 上浮中的进入事件先登记，等到达地面后再下沉。
    if self._moveTriggerRising or not self._proxy:MoveSceneObjectToNode(self._MoveTrigger, self._underGroundNodeIndex, self._triggerMoveToNodeSpeed) then
        self._delayMoveTriggerToUnderGround = true
    end

    self._curMoveTimerTaskId = self._proxy:AddTimerTask(150, function()
        self._moveTriggerRising = self._proxy:MoveSceneObjectToNode(self._MoveTrigger, self._originNodeIndex, self._triggerMoveToNodeSpeed)
        self._curMoveTimerTaskId = 0
    end)
end

function XLevelScript70101:TryPrepareTeachEndNpc()
    -- 80000021可能已随场景恢复，也可能延迟加载；仅在有效存活实例上执行一次。
    if self._hasPreparedTeachEndNpc then
        return
    end

    local npcUUID = self._proxy:GetNpcUUID(self._TeachEndNpc)
    if not self:IsNpcAlive(npcUUID) then
        return
    end

    self._proxy:DispatchLuaEvent(
        ELuaEventTarget.Npc,
        EFightLuaEvent.RelinkSetAIActivate,
        {
            NpcUUid = npcUUID,
            IsActivated = false,
        }
    )
    self._hasPreparedTeachEndNpc = true
end

---@return boolean @80000010存活或教学已经终止时返回true。
function XLevelScript70101:TryStopTeachForNpc10()
    if self._hasStoppedTeach then
        return true
    end

    local npcUUID = self._proxy:GetNpcUUID(self._TeachStopNpc)
    if not self:IsNpcAlive(npcUUID) then
        return false
    end

    self:StopTeachGuideFlow()
    return true
end

function XLevelScript70101:StopTeachGuideFlow()
    self._hasStoppedTeach = true
    self:CancelBreakQteGuideDelay()
    self._teachPhase = TeachPhase.WaitDrama
    self._pendingGuideId = 0
    self._pendingGuideType = 0
    self._proxy:HideGuide()
    self:TryRestoreStoppedTeachUi()
end

function XLevelScript70101:TryRestoreStoppedTeachUi()
    if self._hasRestoredStoppedTeachUi then
        return
    end

    local playerNpcId = self._proxy:GetLocalPlayerNpcId()
    if playerNpcId == nil or playerNpcId <= 0 or not self._proxy:CheckNpc(playerNpcId) then
        return
    end

    self._Player = playerNpcId
    self:RestoreTeachUi()
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Jump, true)
    self._hasRestoredStoppedTeachUi = true
end

function XLevelScript70101:KillTeachStopNpc()
    local npcUUID = self._proxy:GetNpcUUID(self._TeachStopNpc)
    if self:IsNpcAlive(npcUUID) then
        local playerNpcId = self._proxy:GetLocalPlayerNpcId()
        self._proxy:NpcDie(npcUUID, 0, playerNpcId)
    end
end

function XLevelScript70101:TryStartTeachFallback()
    -- 保底仅由脚本初始化和80000021加载完成触发，与场景触发器80000053完全无关。
    if self._hasCheckedTeachFallback or self._hasStartedTeach then
        return
    end

    -- Drama_100106_004位于任务700101节点3的退出动作；节点3未完成说明仍处于正常首次流程。
    if not self._proxy:IsQuestObjectiveFinished(700101, 3)
        or self._proxy:IsQuestObjectiveFinished(700101, 4)
    then
        return
    end

    -- 正常播放剧情期间等待DramaFinish事件启动教学，不提前走保底。
    if self._proxy:HasRunningDrama() then
        return
    end

    -- 80000021尚未完成加载时不消耗一次性检查，等待NpcLoadComplete事件补查。
    local endNpcUUID = self._proxy:GetNpcUUID(self._TeachEndNpc)
    if endNpcUUID == nil or endNpcUUID <= 0 or not self._proxy:CheckNpc(endNpcUUID) then
        return
    end

    -- 80000021已经死亡时不执行任何处理。
    if not self:IsNpcAlive(endNpcUUID) then
        self._hasCheckedTeachFallback = true
        return
    end

    -- 保底启动前重新获取本地玩家；玩家尚未创建时不消耗保底机会。
    local playerNpcId = self._proxy:GetLocalPlayerNpcId()
    if playerNpcId == nil or playerNpcId <= 0 or not self._proxy:CheckNpc(playerNpcId) then
        return
    end
    self._hasCheckedTeachFallback = true
    self._Player = playerNpcId

    -- 将玩家重置到教学起始位置和朝向，随后强制恢复默认相机。
    self._proxy:SetNpcPosAndRot(
        playerNpcId,
        { x = 758.58, y = 11.18, z = 132.42 },
        { x = 0, y = 5.7, z = 0 },
        true
    )
    self._proxy:ResetCamera(true, 0, true)
    
    self:LoadTeachNpcAfterDrama()
end

function XLevelScript70101:LoadTeachNpcAfterDrama()
    if self:TryStopTeachForNpc10() then
        return
    end

    -- 节点1：Drama_100106_004结束后加载教学空气墙、关联场景物件和第一批教学Npc。
    self._hasStartedTeach = true
    self._proxy:LoadSceneObject(self._TeachSceneObject)
    self._proxy:LoadSceneObject(self._TeachSceneObject1)
    self._proxy:LoadSceneObject(self._TeachSceneObject2)
    self._proxy:LoadSceneObject(self._TeachSceneObject3)
    self._proxy:LoadSceneObject(self._TeachEndSceneObject)
    self:RequestLevelNpcLoad(self._Teach1Npc1)
    self:RequestLevelNpcLoad(self._Teach1Npc2)
    self:SetTeachPhase(TeachPhase.PrepareTeach1)

    -- 教学启动指令全部提交后再次检查，防止Drama结束过程中新出现的80000010继续推进教学。
    self:TryStopTeachForNpc10()
end

function XLevelScript70101:StartFinalNpcTeach()
    -- 节点18后立即加载80000018，并等待其死亡后继续处理80000021。
    if self._hasStartedFinalNpcTeach then
        return
    end

    self._hasStartedFinalNpcTeach = true
    self:RequestLevelNpcLoad(self._TeachFinalNpc)
end

---@param npcUUID number
---@return boolean
function XLevelScript70101:IsNpcAlive(npcUUID)
    if npcUUID == nil or npcUUID <= 0 then
        return false
    end

    if not self._proxy:CheckNpc(npcUUID) then
        return false
    end

    return not self._proxy:IsNpcDead(npcUUID)
end

---@param phase number
function XLevelScript70101:SetTeachPhase(phase)
    if self._hasStoppedTeach then
        return
    end

    if phase == self._teachPhase then
        return
    end

    self._teachPhase = phase
    self:OnEnterTeachPhase(phase)
    self:TrySkipDeadTeachWave()
end

function XLevelScript70101:CancelBreakQteGuideDelay()
    if self._breakQteGuideDelayTimerTaskId ~= nil
        and self._breakQteGuideDelayTimerTaskId > 0
    then
        self._proxy:RemoveTimerTask(self._breakQteGuideDelayTimerTaskId)
        self._breakQteGuideDelayTimerTaskId = 0
    end
end

---@param guideId number
---@param guideType number
function XLevelScript70101:RequestDlcGuide(guideId, guideType)
    if self._hasStoppedTeach then
        return
    end

    -- 记录最新教学引导；首次调用先安全打开UiDlcGuide，避免ShowDlcGuide同步取空实例。
    self._pendingGuideId = guideId
    self._pendingGuideType = guideType
    self:TryShowPendingDlcGuide()
end

---@param guideId number
---@return boolean
function XLevelScript70101:IsDlcGuideShowing(guideId)
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    if fight == nil or fight.UiManager == nil then
        return false
    end

    local guideUi = fight.UiManager:GetUi(typeof(CS.StatusSyncFight.XUiFightDlcCommonGuide))
    if guideUi == nil or guideUi.UiNodes == nil then
        return false
    end

    for index = 0, guideUi.UiNodes.Count - 1 do
        local node = guideUi.UiNodes[index]
        if node ~= nil
            and node.guideId == guideId
            and node:GetUiState() == CS.StatusSyncFight.EUiState.Show
        then
            return true
        end
    end

    return false
end

function XLevelScript70101:TryShowPendingDlcGuide()
    if self._pendingGuideId <= 0 then
        return
    end

    local uiManager = CS.XUiManager.Instance
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    local guideUi = nil
    if fight ~= nil and fight.UiManager ~= nil then
        guideUi = fight.UiManager:GetUi(typeof(CS.StatusSyncFight.XUiFightDlcCommonGuide))
    end

    if guideUi ~= nil then
        -- UiDlcGuide可能仍在栈内但已被上一条引导隐藏；先恢复根节点，再提交新的引导。
        guideUi:SetUiState(
            CS.StatusSyncFight.EUiStateControlSource.Scripts,
            CS.StatusSyncFight.EUiState.Show
        )
        local guideId = self._pendingGuideId
        local guideType = self._pendingGuideType
        self._pendingGuideId = 0
        self._pendingGuideType = 0
        self._proxy:ShowDlcGuide(guideId, guideType)
        if guideId == DODGE_GUIDE_ID then
            self._hasShownDodgeGuide = self:IsDlcGuideShowing(guideId)
        end
        return
    end

    -- Open为异步接口；未注册到战斗UiManager前允许重新唤起栈内隐藏实例。
    if not uiManager:IsUiPushing("UiDlcGuide") then
        uiManager:Open("UiDlcGuide")
    end
end

function XLevelScript70101:UpdatePostDramaGuide()
    if not self._hasFinishedDrama005
        or self._hasShownPostDramaGuide
        or self._postDramaGuideTimerTaskId > 0
    then
        return
    end

    if not self._proxy:IsQuestObjectiveFinished(self._PostDramaQuestId, self._PostDramaObjectiveId) then
        return
    end

    -- 任务700101目标节点24完成后只创建一次计时器，等待3秒再弹出7010109。
    self._postDramaGuideTimerTaskId = self._proxy:AddTimerTask(3, function()
        self._postDramaGuideTimerTaskId = 0
        if self._hasShownPostDramaGuide then
            return
        end

        self._hasShownPostDramaGuide = true
        self:RequestPostDramaGuide(POST_DRAMA_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
    end)
end

---@param guideId number
---@param guideType number
function XLevelScript70101:RequestPostDramaGuide(guideId, guideType)
    self._postDramaPendingGuideId = guideId
    self._postDramaPendingGuideType = guideType
    self:TryShowPendingPostDramaGuide()
end

function XLevelScript70101:TryShowPendingPostDramaGuide()
    if self._postDramaPendingGuideId <= 0 then
        return
    end

    local uiManager = CS.XUiManager.Instance
    if uiManager:IsUiShow("UiDlcGuide") then
        local guideId = self._postDramaPendingGuideId
        local guideType = self._postDramaPendingGuideType
        self._postDramaPendingGuideId = 0
        self._postDramaPendingGuideType = 0
        self._proxy:ShowDlcGuide(guideId, guideType)
        return
    end

    if not uiManager:IsUiPushing("UiDlcGuide")
        and not uiManager:IsStackUiOpen("UiDlcGuide")
    then
        uiManager:Open("UiDlcGuide")
    end
end

---@param phase number
function XLevelScript70101:OnEnterTeachPhase(phase)
    if phase == TeachPhase.PrepareTeach1 then
        -- 节点1补充：等待第一批Npc实例就绪，优先添加创建Buff，再进入普攻破韧教学。
    elseif phase == TeachPhase.NormalAttack then
        -- 节点2：只开放移动、锁定和普攻，并播放普攻破韧软引导。
        self:SetupNormalAttackTeachUi()
        self:RequestDlcGuide(SOFT_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
    elseif phase == TeachPhase.BreakQte then
        -- 节点3：自定义交互按钮Context激活时播放强引导；点击和后续处理交由引导配置与Npc死亡保底管理。
        self:RequestDlcGuide(STRONG_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
    elseif phase == TeachPhase.PrepareTeach2 then
        -- 节点5：加载第二批Npc；Npc实例就绪后添加Buff，并从添加完成时开始等待3秒。
        self:LoadTeach2Npc()
    elseif phase == TeachPhase.SecondWaveBreak then
        -- 节点6：等待3秒结束，显示Ball1按钮并播放对应强引导。
        self:SetupBall1TeachUi()
        self:RequestDlcGuide(BALL1_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
    elseif phase == TeachPhase.WaitTeach2Dead then
        -- 节点7：第二批任意Npc破韧后播放引导，并继续等待三个Npc全部死亡。
        self:RequestDlcGuide(SECOND_BREAK_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
    elseif phase == TeachPhase.PrepareTeach3 then
        -- 节点8：卸载楼梯场景物件，加载80000013和80000007；80000017延迟1秒加载。
        self:PrepareTeach3Npc()
    elseif phase == TeachPhase.WaitTeach3Npc17 then
        -- 节点9：等待第三批Npc均实际刷出；死亡对象跳过，仅为仍存活对象补创建Buff。
        self:TryAdvanceTeach3ToWaitPlayerBuff()
    elseif phase == TeachPhase.WaitPlayerBuff then
        -- 节点10：保留8502999立即触发；第三批Npc初始化完成1秒后无视Buff状态保底进入Dodge教学。
        self._proxy:AddTimerTask(1, function()
            -- Buff若已先触发DodgeGuide，阶段已经变化，此处直接退出，避免重复弹出7010105。
            if self._hasStoppedTeach
                or self._teachPhase ~= TeachPhase.WaitPlayerBuff
            then
                return
            end

            self:SetTeachPhase(TeachPhase.DodgeGuide)
        end)
    elseif phase == TeachPhase.DodgeGuide then
        -- 8502999或初始化1秒保底触发后，解锁指挥官Dodge按钮并播放7010105，随后等待2秒添加8500030。
        self:SetupDodgeTeachUi()
        self:RequestDlcGuide(DODGE_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
        -- 0.5秒后7010105仍未实际显示时仅补请求一次，不阻塞原有后续阶段计时。
        self._proxy:AddTimerTask(0.5, function()
            local isDodgeGuideShowing = self:IsDlcGuideShowing(DODGE_GUIDE_ID)
            if isDodgeGuideShowing then
                self._hasShownDodgeGuide = true
            end

            if self._hasStoppedTeach
                or self._teachPhase ~= TeachPhase.DodgeGuide
                or self._hasShownDodgeGuide
                or self._hasTriggeredDodgeGuideFallback
            then
                return
            end

            self._hasTriggeredDodgeGuideFallback = true
            self:SetupDodgeTeachUi()
            self:RequestDlcGuide(DODGE_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
        end)
        self._proxy:AddTimerTask(2, function()
            if self._teachPhase ~= TeachPhase.DodgeGuide then
                return
            end

            self:AddBuffToAliveTeach3Npc()
            self:SetTeachPhase(TeachPhase.WaitBall2GuideDelay)
        end)
    elseif phase == TeachPhase.WaitBall2GuideDelay then
        -- 第三批存活Npc添加8500030后再等待3秒，随后开放Ball2。
        self._proxy:AddTimerTask(3, function()
            if self._teachPhase == TeachPhase.WaitBall2GuideDelay then
                self:SetTeachPhase(TeachPhase.Ball2Guide)
            end
        end)
    elseif phase == TeachPhase.Ball2Guide then
        -- 开放指挥官Ball2按钮并播放7010107；点击处理继续由引导配置负责。
        self:SetupBall2TeachUi()
        self:RequestDlcGuide(BALL2_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
    elseif phase == TeachPhase.Finished then
        -- 节点18：第三批Npc全部死亡后，立即加载80000018并进入收尾流程。
        self:StartFinalNpcTeach()
    end
end

function XLevelScript70101:UpdateTeachPhase()
    if self._teachPhase == TeachPhase.PrepareTeach1 then
        -- 第一批两个Npc都成功添加创建Buff后，再进入普攻教学。
        if self:TryAddTeachNpcCreateBuff(self._Teach1Npc1, self._Teach1NpcCreateBuffId)
            and self:TryAddTeachNpcCreateBuff(self._Teach1Npc2, self._Teach1NpcCreateBuffId)
        then
            self._teachTarget = self._proxy:GetNpcUUID(self._Teach1Npc1)
            self:SetTeachPhase(TeachPhase.NormalAttack)
        end
    elseif self._teachPhase == TeachPhase.NormalAttack then
        local system = CS.EnhancedInput.EnhancedInputSystem.Instance
        if system == nil then
            return
        end

        -- 自定义交互按钮Context激活时，进入7010102强引导阶段。
        local imc = system:IsMappingContextActive(Ctx.IMC_CustomInteractButton)
        if imc and self._breakQteGuideDelayTimerTaskId <= 0 then
            -- Context就绪后只创建一次延迟任务，让按钮先完成本帧刷新，再弹出7010102。
            self._breakQteGuideDelayTimerTaskId = self._proxy:AddTimerTask(0.5, function()
                self._breakQteGuideDelayTimerTaskId = 0
                if self._hasStoppedTeach
                    or self._teachPhase ~= TeachPhase.NormalAttack
                then
                    return
                end

                self:SetTeachPhase(TeachPhase.BreakQte)
            end)
        end
    elseif self._teachPhase == TeachPhase.PrepareTeach2 then
        self:TryPrepareTeach2Npc()
    elseif self._teachPhase == TeachPhase.SecondWaveBreak then
        -- 第二批任意一个存活Npc韧性归零后播放强引导，并开始等待第二批全部死亡。
        if not self._hasTriggeredSecondBreak and self:IsAnyTeach2NpcBroken() then
            self._hasTriggeredSecondBreak = true
            self:SetTeachPhase(TeachPhase.WaitTeach2Dead)
        end
    elseif self._teachPhase == TeachPhase.WaitTeach2Dead then
        -- 第二批三个指定Npc都死亡后卸载场景物件，并进入第三批教学准备。
        if not self:IsPlaceNpcAlive(self._Teach2Npc1)
            and not self:IsPlaceNpcAlive(self._Teach2Npc2)
            and not self:IsPlaceNpcAlive(self._Teach2Npc3)
        then
            self:SetTeachPhase(TeachPhase.PrepareTeach3)
        end
    elseif self._teachPhase == TeachPhase.WaitPlayerBuff then
        -- 优先读取第三波教学期间的历史记录，再补查当前Buff，避免8502999在进入本阶段前已结束。
        if self._hasReceivedTeachDodgeBuff or self:HasTeachDodgeBuff() then
            self._hasReceivedTeachDodgeBuff = true
            self:SetTeachPhase(TeachPhase.DodgeGuide)
        end
    end
end

---@return boolean
function XLevelScript70101:HasTeachDodgeBuff()
    local playerNpcId = self._proxy:GetLocalPlayerNpcId()
    if playerNpcId == nil or playerNpcId <= 0 or not self._proxy:CheckNpc(playerNpcId) then
        return false
    end

    self._Player = playerNpcId
    return (self._proxy:GetBuffStacks(playerNpcId, TEACH_DODGE_BUFF_ID) or 0) > 0
end

---@param placeId number
---@return boolean
function XLevelScript70101:IsPlaceNpcAlive(placeId)
    return self:IsNpcAlive(self._proxy:GetNpcUUID(placeId))
end

---@param placeId number
function XLevelScript70101:RecordTeachNpcSpawned(placeId)
    if placeId == nil or placeId <= 0 then
        return
    end

    if placeId == self._Teach1Npc1
        or placeId == self._Teach1Npc2
        or placeId == self._Teach2Npc1
        or placeId == self._Teach2Npc2
        or placeId == self._Teach2Npc3
        or placeId == self._Teach3Npc1
        or placeId == self._Teach3Npc2
        or placeId == self._Teach3Npc3
    then
        self._teachNpcSpawnedPlaceIdMap[placeId] = true
    end
end

---@param placeIds table
function XLevelScript70101:RefreshTeachWaveNpcSpawned(placeIds)
    for _, placeId in ipairs(placeIds) do
        if not self._teachNpcSpawnedPlaceIdMap[placeId]
            and self._proxy:GetNpcUUID(placeId) > 0
        then
            self._teachNpcSpawnedPlaceIdMap[placeId] = true
        end
    end
end

---@param placeIds table
---@return boolean
function XLevelScript70101:AreTeachWaveNpcAllSpawned(placeIds)
    self:RefreshTeachWaveNpcSpawned(placeIds)
    for _, placeId in ipairs(placeIds) do
        if not self._teachNpcSpawnedPlaceIdMap[placeId] then
            return false
        end
    end
    return true
end

---@param placeIds table
---@param deadPlaceId number|nil @当前NpcDie事件对应的PlaceId；状态尚未同步时也直接视为已死亡。
---@return boolean
function XLevelScript70101:AreTeachWaveNpcAllDead(placeIds, deadPlaceId)
    for _, placeId in ipairs(placeIds) do
        if placeId ~= deadPlaceId and self:IsPlaceNpcAlive(placeId) then
            return false
        end
    end
    return true
end

---@param deadPlaceId number|nil @当前NpcDie事件对应的PlaceId；事件状态尚未同步时直接视为死亡。
function XLevelScript70101:TryAdvanceTeach3ToWaitPlayerBuff(deadPlaceId)
    if self._teachPhase ~= TeachPhase.WaitTeach3Npc17 then
        return
    end

    -- 必须等第三批三个配置对象都确实刷出过，避免尚未加载的对象被当成死亡后提前推进。
    if not self:AreTeachWaveNpcAllSpawned(self._Teach3NpcPlaceIds) then
        return
    end

    -- 全部死亡由原有波次跳过逻辑处理，不进入Dodge教学。
    if self:AreTeachWaveNpcAllDead(self._Teach3NpcPlaceIds, deadPlaceId) then
        return
    end

    -- 第三批存活数量动态变化：死亡对象直接跳过，仅要求当前仍存活对象完成创建Buff。
    for _, placeId in ipairs(self._Teach3NpcPlaceIds) do
        if placeId ~= deadPlaceId and self:IsPlaceNpcAlive(placeId) then
            if not self:TryAddTeachNpcCreateBuff(placeId) then
                return
            end
        end
    end

    self._Teach3Npc1UUID = self._proxy:GetNpcUUID(self._Teach3Npc1)
    self._Teach3Npc2UUID = self._proxy:GetNpcUUID(self._Teach3Npc2)
    self._Teach3Npc3UUID = self._proxy:GetNpcUUID(self._Teach3Npc3)
    self:SetTeachPhase(TeachPhase.WaitPlayerBuff)
end

---@param deadPlaceId number|nil @当前NpcDie事件对应的PlaceId。
function XLevelScript70101:TrySkipDeadTeachWave(deadPlaceId)
    if not self._hasStartedTeach then
        return
    end

    -- 第一批全部实际刷出后若提前全灭，直接进入第二批教学。
    if self._teachPhase >= TeachPhase.PrepareTeach1
        and self._teachPhase <= TeachPhase.BreakQte
        and self:AreTeachWaveNpcAllSpawned(self._Teach1NpcPlaceIds)
        and self:AreTeachWaveNpcAllDead(self._Teach1NpcPlaceIds, deadPlaceId)
    then
        self._pendingGuideId = 0
        self._pendingGuideType = 0
        self:SetTeachPhase(TeachPhase.PrepareTeach2)
        return
    end

    -- 第二批全部实际刷出后若提前全灭，保留已经开放的按钮并进入第三批教学。
    if self._teachPhase >= TeachPhase.PrepareTeach2
        and self._teachPhase <= TeachPhase.WaitTeach2Dead
        and self:AreTeachWaveNpcAllSpawned(self._Teach2NpcPlaceIds)
        and self:AreTeachWaveNpcAllDead(self._Teach2NpcPlaceIds, deadPlaceId)
    then
        self._pendingGuideId = 0
        self._pendingGuideType = 0
        self:SetTeachPhase(TeachPhase.PrepareTeach3)
        return
    end

    -- 第三批全部实际刷出后若提前全灭，恢复本脚本修改过的UI并进入原有收尾。
    if self._teachPhase >= TeachPhase.PrepareTeach3
        and self._teachPhase <= TeachPhase.Ball2Guide
        and self:AreTeachWaveNpcAllSpawned(self._Teach3NpcPlaceIds)
        and self:AreTeachWaveNpcAllDead(self._Teach3NpcPlaceIds, deadPlaceId)
    then
        self._pendingGuideId = 0
        self._pendingGuideType = 0
        self:RestoreTeachUi()
        self:SetTeachPhase(TeachPhase.Finished)
    end
end

function XLevelScript70101:LoadTeach2Npc()
    -- 80000004和80000014为延迟加载；80000005可能已随关卡初始化，避免对存量实例重复Load。
    if self._proxy:GetNpcUUID(self._Teach2Npc1) <= 0 then
        self:RequestLevelNpcLoad(self._Teach2Npc1)
    end

    if self._proxy:GetNpcUUID(self._Teach2Npc2) <= 0 then
        self:RequestLevelNpcLoad(self._Teach2Npc2)
    end

    if self._proxy:GetNpcUUID(self._Teach2Npc3) <= 0 then
        self:RequestLevelNpcLoad(self._Teach2Npc3)
    end
end

function XLevelScript70101:TryPrepareTeach2Npc()
    if self._hasPreparedTeach2 then
        return
    end

    -- 第一批死亡对象可能仍在播放退场；映射清理后继续补加载缺失的第二批Npc。
    self:LoadTeach2Npc()
    self._Teach2Npc1UUID = self._proxy:GetNpcUUID(self._Teach2Npc1)
    self._Teach2Npc2UUID = self._proxy:GetNpcUUID(self._Teach2Npc2)
    self._Teach2Npc3UUID = self._proxy:GetNpcUUID(self._Teach2Npc3)
    if not self:IsNpcAlive(self._Teach2Npc1UUID)
        or not self:IsNpcAlive(self._Teach2Npc2UUID)
        or not self:IsNpcAlive(self._Teach2Npc3UUID)
    then
        return
    end

    -- 第二批Npc先添加创建Buff，全部完成后再添加本阶段原有Buff。
    if not self:TryAddTeachNpcCreateBuff(self._Teach2Npc1)
        or not self:TryAddTeachNpcCreateBuff(self._Teach2Npc2)
        or not self:TryAddTeachNpcCreateBuff(self._Teach2Npc3)
    then
        return
    end

    -- 三个Npc实例均可用后分别添加指定Buff；本脚本不主动设置韧性条激活状态。
    self._hasPreparedTeach2 = true
    self._proxy:AddBuff(self._Teach2Npc1UUID, 8500000)
    self._proxy:AddBuff(self._Teach2Npc2UUID, 8500000)
    self._proxy:AddBuff(self._Teach2Npc3UUID, 8500000)

    self._proxy:AddTimerTask(3, function()
        if self._teachPhase == TeachPhase.PrepareTeach2 then
            self:SetTeachPhase(TeachPhase.SecondWaveBreak)
        end
    end)
end

---@return boolean
function XLevelScript70101:IsAnyTeach2NpcBroken()
    if self:IsNpcAlive(self._Teach2Npc1UUID)
        and self._proxy:GetNpcAttribValue(self._Teach2Npc1UUID, ENpcAttrib.BreakGauge) <= 0
    then
        return true
    end

    if self:IsNpcAlive(self._Teach2Npc2UUID)
        and self._proxy:GetNpcAttribValue(self._Teach2Npc2UUID, ENpcAttrib.BreakGauge) <= 0
    then
        return true
    end

    if self:IsNpcAlive(self._Teach2Npc3UUID)
        and self._proxy:GetNpcAttribValue(self._Teach2Npc3UUID, ENpcAttrib.BreakGauge) <= 0
    then
        return true
    end

    return false
end

function XLevelScript70101:PrepareTeach3Npc()
    -- 第二批全部死亡后卸载空气墙80000001及其关联场景物件80000096。
    self._proxy:UnloadSceneObject(self._TeachSceneObject)
    self._proxy:UnloadSceneObject(self._TeachSceneObject1)

    -- 80000013和80000007先加载；通过UUID判断避免重复加载已有实例。
    if self._proxy:GetNpcUUID(self._Teach3Npc1) <= 0 then
        self:RequestLevelNpcLoad(self._Teach3Npc1)
    end

    if self._proxy:GetNpcUUID(self._Teach3Npc3) <= 0 then
        self:RequestLevelNpcLoad(self._Teach3Npc3)
    end

    -- 80000017按需求延迟1秒加载，随后等待其出生和技能事件。
    self._proxy:AddTimerTask(1, function()
        if self._teachPhase ~= TeachPhase.PrepareTeach3 then
            return
        end

        if self._proxy:GetNpcUUID(self._Teach3Npc2) <= 0 then
            self:RequestLevelNpcLoad(self._Teach3Npc2)
        end
        self:SetTeachPhase(TeachPhase.WaitTeach3Npc17)
    end)
end

---@param placeId number
---@param buffId number|nil
---@return boolean
function XLevelScript70101:TryAddTeachNpcCreateBuff(placeId, buffId)
    if self._teachNpcCreateBuffPlaceIdMap[placeId] then
        return true
    end

    local npcUUID = self._proxy:GetNpcUUID(placeId)
    if not self:IsNpcAlive(npcUUID) then
        return false
    end

    self:RecordTeachNpcSpawned(placeId)
    self._proxy:AddBuff(npcUUID, buffId or self._TeachNpcCreateBuffId)
    self._teachNpcCreateBuffPlaceIdMap[placeId] = true
    return true
end

function XLevelScript70101:AddBuffToAliveTeach3Npc()
    -- 第三批Npc可能已有成员死亡，仅对当前仍存活的运行时对象添加8500030。
    for _, placeId in ipairs(self._Teach3NpcPlaceIds) do
        local npcUUID = self._proxy:GetNpcUUID(placeId)
        if self:IsNpcAlive(npcUUID) then
            self._proxy:AddBuff(npcUUID, TEACH3_BUFF_ID)
        end
    end
end

function XLevelScript70101:AddBall2FinishBuffToAliveTeachNpc()
    -- 7010107完成后仅给80000013和80000007添加Buff，死亡或无效对象不处理。
    local placeIds = {
        self._Teach3Npc1,
        self._Teach3Npc3,
    }

    for _, placeId in ipairs(placeIds) do
        local npcUUID = self._proxy:GetNpcUUID(placeId)
        if self:IsNpcAlive(npcUUID) then
            self._proxy:AddBuff(npcUUID, BALL2_FINISH_BUFF_ID)
        end
    end
end

---@param uiType number
---@param operationKey number
---@param enable boolean
function XLevelScript70101:SetOperationState(uiType, operationKey, enable)
    local state = enable and 1 or 3
    self._proxy:SetLevelOperationUiState(uiType, operationKey, self._Player, state)
    self._proxy:SetLevelButtonOpEnabled(operationKey, self._Player, enable)
end

---@param uiType number
---@param operationKey number
function XLevelScript70101:RememberTeachButton(uiType, operationKey)
    self._lastTeachButtonUiType = uiType
    self._lastTeachButtonOperationKey = operationKey
end

---@param placeId number
function XLevelScript70101:RestoreLastTeachButtonAfterNpcLoad(placeId)
    -- NpcLoadComplete同帧先恢复一次，再延迟补一次，防止Npc/UI后续初始化刷新覆盖按钮状态。
    self:RestoreLastTeachButton(placeId)
    self._proxy:AddTimerTask(0.1, function()
        self:RestoreLastTeachButton(placeId)
    end)
end

---@param placeId number
function XLevelScript70101:RestoreLastTeachButton(placeId)
    if not self._hasStartedTeach or self._hasStoppedTeach then
        return
    end

    -- 第一批完成后的后续教学Npc才补显示按钮；Boss和其他无关Npc加载不调整教学UI。
    if placeId ~= self._Teach2Npc1
        and placeId ~= self._Teach2Npc2
        and placeId ~= self._Teach2Npc3
        and placeId ~= self._Teach3Npc1
        and placeId ~= self._Teach3Npc2
        and placeId ~= self._Teach3Npc3
        and placeId ~= self._TeachFinalNpc
    then
        return
    end

    if self._lastTeachButtonUiType <= 0 or self._lastTeachButtonOperationKey <= 0 then
        return
    end

    local playerNpcId = self._proxy:GetLocalPlayerNpcId()
    if playerNpcId == nil or playerNpcId <= 0 or not self._proxy:CheckNpc(playerNpcId) then
        return
    end

    self._Player = playerNpcId
    self._proxy:SetLevelUiState(self._lastTeachButtonUiType, self._Player, 1)
    self:SetOperationState(self._lastTeachButtonUiType, self._lastTeachButtonOperationKey, true)
end

function XLevelScript70101:SetupNormalAttackTeachUi()
    -- 保留摇杆、怪物血量、锁定和韧性条相关界面，并显示普攻按钮。
    self._proxy:SetLevelUiState(EFightUiType.CommonJoystick, self._Player, 1)
    self._proxy:SetLevelUiState(EFightUiType.CommonControl, self._Player, 1)
    self._proxy:SetLevelUiState(EFightUiType.CommonTargetInfo, self._Player, 1)
    self._proxy:SetLevelUiState(EFightUiType.CommonLockTarget, self._Player, 1)

    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Move, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Attack, true)
    self:SetOperationState(EFightUiType.CommonLockTarget, ENpcOperationKey.Focus, true)
    self:RememberTeachButton(EFightUiType.CommonControl, ENpcOperationKey.Attack)

    -- 隐藏并禁用本流程需要限制的战斗按键；破韧相关按钮不做显隐或输入限制。
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Dodge, false)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Dodge, false)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Jump, false)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Ball1, false)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Ball2, false)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball2, false)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Ball3, false)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.ExSkill, false)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.UiMainLineRoulette6, false)
    self:SetOperationState(EFightUiType.RelinkTeamInfo, ENpcOperationKey.RelinkLimitSkill, false)
end

function XLevelScript70101:SetupBall1TeachUi()
    -- 第二批教学保持其他按键限制，仅显示并启用主线操作面板的Ball1按钮。
    self._proxy:SetLevelUiState(EFightUiType.Haru2MainLineControl, self._Player, 1)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball1, true)
    self:RememberTeachButton(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball1)
end

function XLevelScript70101:SetupDodgeTeachUi()
    -- 第三批闪避教学只恢复指挥官主线操作面板中的Dodge按钮。
    self._proxy:SetLevelUiState(EFightUiType.Haru2MainLineControl, self._Player, 1)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Dodge, true)
    self:RememberTeachButton(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Dodge)
end

function XLevelScript70101:SetupBall2TeachUi()
    -- 第三批技能教学仅显示并启用指挥官主线操作面板中的Ball2按钮。
    self._proxy:SetLevelUiState(EFightUiType.Haru2MainLineControl, self._Player, 1)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball2, true)
    self:RememberTeachButton(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball2)
end

function XLevelScript70101:RestoreTeachUi()
    -- 恢复本教学流程主动调整过的战斗面板。
    self._proxy:SetLevelUiState(EFightUiType.CommonJoystick, self._Player, 1)
    self._proxy:SetLevelUiState(EFightUiType.CommonControl, self._Player, 1)
    self._proxy:SetLevelUiState(EFightUiType.CommonTargetInfo, self._Player, 1)
    self._proxy:SetLevelUiState(EFightUiType.CommonLockTarget, self._Player, 1)

    -- 与SetupNormalAttackTeachUi成对恢复，避免教学结束后残留隐藏或输入禁用状态。
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Move, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Attack, true)
    self:SetOperationState(EFightUiType.CommonLockTarget, ENpcOperationKey.Focus, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Dodge, true)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Dodge, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Ball1, true)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball1, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Ball2, true)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball2, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.Ball3, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.ExSkill, true)
    self:SetOperationState(EFightUiType.CommonControl, ENpcOperationKey.UiMainLineRoulette6, true)
    self:SetOperationState(EFightUiType.RelinkTeamInfo, ENpcOperationKey.RelinkLimitSkill, true)
end

function XLevelScript70101:KillTeachEndNpc()
    -- 教学收尾先无条件恢复本脚本调整过的UI，不依赖80000021当前状态。
    self:RestoreTeachUi()

    -- 仅当80000021有效存活时，使用本地玩家作为killer执行死亡。
    local endNpcUUID = self._proxy:GetNpcUUID(self._TeachEndNpc)
    if self:IsNpcAlive(endNpcUUID) then
        local playerNpcId = self._proxy:GetLocalPlayerNpcId()
        self._proxy:NpcDie(endNpcUUID, 0, playerNpcId)
    end

    -- 跳跃按钮和场景物件收尾不依赖80000021状态，避免Npc不存在时流程残留。
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Jump, true)
    self._proxy:UnloadSceneObject(self._TeachEndSceneObject)
    self._proxy:UnloadSceneObject(self._TeachSceneObject2)
    self._proxy:UnloadSceneObject(self._TeachSceneObject3)
end

return XLevelScript70101