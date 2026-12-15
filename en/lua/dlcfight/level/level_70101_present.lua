---@class XLevelScript70101
---@field _proxy XDlcCSharpFuncs
local XLevelScript70101 = XDlcScriptManager.RegLevelPresentScript(70101)

-- 引导Id沿用项目现有配置；本流程不要求引导Id全局唯一。
local SOFT_GUIDE_ID = 7010101
local STRONG_GUIDE_ID = 7010102
local BALL1_GUIDE_ID = 7010103
local SECOND_BREAK_GUIDE_ID = 7010104
local DODGE_GUIDE_ID = 7010105
local ATTACK_GUIDE_ID = 7010106
local BALL2_GUIDE_ID = 7010107
local POST_DRAMA_GUIDE_ID = 7010109
local TEACH3_BUFF_ID = 8500030
local TEACH_DODGE_BUFF_ID = 8502999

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
end

function XLevelScript70101:Init()
    -----------------原场景触发器演出配置----------------
    self._BossNpc = 80000012
    self._MoveTrigger = 80000053
    self._Player = self._proxy:GetLocalPlayerNpcId()

    self._singleDramaPlayTime = 30 -- 单次剧情播放时间，单位秒
    self._originNodeIndex = 1 -- 初始节点
    self._underGroundNodeIndex = 2 -- 地下节点
    self._triggerMoveToNodeSpeed = 150 -- 触发器物件移动速度
    self._curMoveTimerTaskId = 0 -- 当前移动计时器任务Id
    self._delayMoveTriggerToUnderGround = false -- 延迟移动触发器到地下节点

    self._proxy:RegisterEvent(EWorldEvent.ActorTrigger)
    self._proxy:RegisterEvent(EWorldEvent.SceneObjectMoveStop)
    self._proxy:RegisterEvent(EWorldEvent.DramaBegin)
    self._proxy:RegisterEvent(EWorldEvent.DramaFinish)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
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
    self._TeachNpcCreateBuffId = 8500606
    XLog.Debug("看看脚本触发了吗")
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
    self._pendingGuideId = 0 -- 等待UiDlcGuide完成异步打开后播放的引导Id
    self._pendingGuideType = 0 -- 等待播放的引导节点类型
    self._hasStartedFinalNpcTeach = false -- 防止节点18重复启动80000018收尾流程
    self._hasFinishedFinalNpcTeach = false -- 80000018死亡后结束收尾流程
    self._hasStoppedTeach = false -- 80000010存活或Drama_100106_005开始后，永久停止本轮后续教学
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

    -----------------Boss战流程配置----------------
    self._bossNpcUUID = 0
    self._bossPlayerNpcId = 0
    self._bossMissileTimerTaskId = 0
    self._bossBuildingMissileTimerTaskId1 = 0
    self._bossBuildingMissileTimerTaskId2 = 0
    self._bossMissileFlowStarted = false
    self._hasAddedBossHideBuff = false

    -- 80000010已经存活时直接终止教学；否则处理80000021并检查教学保底。
    if not self:TryStopTeachForNpc10() then
        self:TryPrepareTeachEndNpc()
        self:TryStartTeachFallback()
    end
end

---@param dt number
function XLevelScript70101:Update(dt)
    -- 单机流程中玩家可能在Init之后才创建，因此在Update中补取玩家Npc。
    if self._Player == 0 then
        self._Player = self._proxy:GetLocalPlayerNpcId()
    end

    -- Drama005后的任务目标引导与旧教学流程完全独立，旧教学停止后仍需继续检测和显示。
    self:UpdatePostDramaGuide()
    self:TryShowPendingPostDramaGuide()

    -- 教学被终止后只补做UI恢复，不再推进阶段或弹出新的引导。
    if self._hasStoppedTeach then
        self:TryRestoreStoppedTeachUi()
        return
    end

    -- UiDlcGuide是独立异步UI，等待其真正显示并注册到战斗UiManager后再调用ShowDlcGuide。
    self:TryShowPendingDlcGuide()
    self:UpdateTeachPhase()
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript70101:HandleEvent(eventType, eventArgs)
    -- 指定剧情结束后加载教学Npc并启动教学，不再检测Npc是否存活。
    if eventType == EWorldEvent.DramaFinish
        and eventArgs.DramaName == "Drama_100106_004"
        and not self._hasStartedTeach
        and not self:TryStopTeachForNpc10()
    then
        self:LoadTeachNpcAfterDrama()
    end

    -- Drama_100106_005开始播放时终止教学，并按80000021相同方式检查80000010后立即执行死亡。
    if eventType == EWorldEvent.DramaBegin
        and eventArgs.DramaName == "Drama_100106_005"
    then
        self._hasStartedDrama005 = true
        self:StopTeachGuideFlow()
        self:KillTeachStopNpc()
    end

    -- Drama_100106_005结束后再次终止旧教学，并开始独立检测任务700101目标节点24。
    if eventType == EWorldEvent.DramaFinish
        and eventArgs.DramaName == "Drama_100106_005"
    then
        self._hasFinishedDrama005 = true
        self:StopTeachGuideFlow()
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
        self:TryAddBossHideBuff()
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
        -- 7010105完成后立即串联7010106；完成事件重复上报时不重复弹出。
        if eventType == EWorldEvent.RelinkGuideFinish
            and eventArgs.GuideId == DODGE_GUIDE_ID
            and not self._hasShownAttackGuide
        then
            self._hasShownAttackGuide = true
            self:RequestDlcGuide(ATTACK_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
            XLog.Debug("[Level70101] 引导7010105已完成，立即弹出引导7010106")
        end

        -- Npc加载完成后处理教学Npc补充流程。
        if eventType == EWorldEvent.NpcLoadComplete then
            self:RecordTeachNpcSpawned(eventArgs.NpcPlaceId)
            if eventArgs.NpcPlaceId == self._TeachEndNpc then
                self:TryPrepareTeachEndNpc()
                self:TryStartTeachFallback()
            end
        end

        -- 玩家获得8502999时立即进入Dodge教学，不再依赖80000017的技能释放。
        if eventType == EWorldEvent.NpcAddBuff
            and self._teachPhase == TeachPhase.WaitPlayerBuff
            and eventArgs.BuffTableId == TEACH_DODGE_BUFF_ID
        then
            local playerNpcId = self._proxy:GetLocalPlayerNpcId()
            if playerNpcId > 0 and eventArgs.NpcUUID == playerNpcId then
                self._Player = playerNpcId
                XLog.Debug("[Level70101] 玩家获得8502999，立即开放Dodge教学")
                self:SetTeachPhase(TeachPhase.DodgeGuide)
            end
        end

        -- Npc死亡时记录其确实刷出过，并检查当前教学波次是否已经提前全灭。
        if eventType == EWorldEvent.NpcDie then
            self:RecordTeachNpcSpawned(eventArgs.NpcPlaceId)

            if eventArgs.NpcPlaceId == self._TeachFinalNpc
                and self._hasStartedFinalNpcTeach
                and not self._hasFinishedFinalNpcTeach
            then
                self._hasFinishedFinalNpcTeach = true
                XLog.Debug("[Level70101] 80000018已死亡，进入教学收尾")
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

    -- 保留原有移动冲突后的延迟下沉逻辑。
    if eventType == EWorldEvent.SceneObjectMoveStop
        and self._delayMoveTriggerToUnderGround
        and eventArgs.SceneObjectId == self._MoveTrigger
        and eventArgs.ToNodeId == self._originNodeIndex
    then
        local success = self._proxy:MoveSceneObjectToNode(
            self._MoveTrigger,
            self._underGroundNodeIndex,
            self._triggerMoveToNodeSpeed
        )
        if not success then
            XLog.Debug("-----【主线关-沧龙实时演出】，延迟移动触发器物件到地下失败")
        end
        self._delayMoveTriggerToUnderGround = false
    end

end

function XLevelScript70101:StartBossMissileFlow()
    -- Boss战流程只初始化一次，不引用任何教学或引导状态。
    if self._bossMissileFlowStarted then
        return
    end

    self._bossMissileFlowStarted = true
    self._proxy:LoadLevelNpc(self._BossNpc)
    self:TryAddBossHideBuff()
    self._proxy:LoadSceneObject(self._MoveTrigger)
    self:StartBossMissileTimer()
    self:StartBossBuildingMissileTimers()
    XLog.Debug("[Level70101][Boss战] Drama_100106_008结束，加载Boss和MoveTrigger并启动子弹流程")
end

function XLevelScript70101:TryAddBossHideBuff()
    -- 80000012可能为延迟加载；仅在有效存活实例上添加一次隐身Buff。
    if self._hasAddedBossHideBuff then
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

    self._proxy:AddBuff(bossNpcUUID, 8025052)
    self._hasAddedBossHideBuff = true
    XLog.Debug("[Level70101][Boss战] 80000012添加隐身Buff 8025052")
end

function XLevelScript70101:StartBossMissileTimer()
    if not self._bossMissileFlowStarted or self._bossMissileTimerTaskId > 0 then
        return
    end

    -- 每10秒重新获取Boss和本地玩家实例，保证切人或延迟加载后仍能正确发射。
    self._bossMissileTimerTaskId = self._proxy:AddTimerTask(10, function()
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

    self._proxy:LaunchMissileFromPosToPos(
        self._bossNpcUUID,
        8026002,
        8026012,
        playerPosition,
        playerPosition,
        1
    )
    return true
end

function XLevelScript70101:StartBossBuildingMissileTimers()
    if not self._bossMissileFlowStarted then
        return
    end

    -- Boss战开始22秒后，在固定坐标沿世界坐标+X方向发射一次8026015，对应旋转(0, 90, 0)。
    if self._bossBuildingMissileTimerTaskId1 <= 0 then
        self._bossBuildingMissileTimerTaskId1 = self._proxy:AddTimerTask(22, function()
            self._bossBuildingMissileTimerTaskId1 = 0
            if not self._bossMissileFlowStarted then
                return
            end

            self:TryLaunchBossBuildingMissile(
                { x = 161.179993, y = 13.5, z = 344.299988 },
                { x = 162.179993, y = 13.5, z = 344.299988 }
            )
        end)
    end

    -- Boss战开始62秒后，在固定坐标沿世界坐标+Z方向发射一次8026015，对应旋转(0, 0, 0)。
    if self._bossBuildingMissileTimerTaskId2 <= 0 then
        self._bossBuildingMissileTimerTaskId2 = self._proxy:AddTimerTask(62, function()
            self._bossBuildingMissileTimerTaskId2 = 0
            if not self._bossMissileFlowStarted then
                return
            end

            self:TryLaunchBossBuildingMissile(
                { x = 167.128311, y = 13.5, z = 344.299988 },
                { x = 167.128311, y = 13.5, z = 345.299988 }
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

    if self._bossBuildingMissileTimerTaskId1 > 0 then
        self._proxy:RemoveTimerTask(self._bossBuildingMissileTimerTaskId1)
        self._bossBuildingMissileTimerTaskId1 = 0
    end

    if self._bossBuildingMissileTimerTaskId2 > 0 then
        self._proxy:RemoveTimerTask(self._bossBuildingMissileTimerTaskId2)
        self._bossBuildingMissileTimerTaskId2 = 0
    end

    XLog.Debug("[Level70101][Boss战] Drama_100106_009开始，停止全部子弹计时器")
end

function XLevelScript70101:TimerMove()
    -- 通过计时器任务Id防止同一触发器被玩家创建、切人等流程重复触发。
    if self._curMoveTimerTaskId > 0 then
        return
    end

    XLog.Debug("-----【主线关-沧龙实时演出】添加计时器任务，移动触发器到地下")
    local success = self._proxy:MoveSceneObjectToNode(
        self._MoveTrigger,
        self._underGroundNodeIndex,
        self._triggerMoveToNodeSpeed
    )
    if not success then
        -- 上一次移动未完成时，等待SceneObjectMoveStop事件后再尝试移动到地下。
        XLog.Debug("-----【主线关-沧龙实时演出】移动触发器到地下失败，等待当前移动完成")
        self._delayMoveTriggerToUnderGround = true
    end

    self._curMoveTimerTaskId = self._proxy:AddTimerTask(150, function()
        XLog.Debug("-----【主线关-沧龙实时演出】移动触发器回到地面")
        self._curMoveTimerTaskId = 0
        self._proxy:MoveSceneObjectToNode(
            self._MoveTrigger,
            self._originNodeIndex,
            self._triggerMoveToNodeSpeed
        )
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
    XLog.Debug("[Level70101] 80000021关闭AI")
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
    XLog.Debug("[Level70101] 检测到80000010存活，终止本轮全部后续教学")
    return true
end

function XLevelScript70101:StopTeachGuideFlow()
    self._hasStoppedTeach = true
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

    XLog.Debug("[Level70101] 未收到Drama_100106_004结束事件，触发教学保底")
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
    self._proxy:LoadLevelNpc(self._Teach1Npc1)
    self._proxy:LoadLevelNpc(self._Teach1Npc2)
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
    self._proxy:LoadLevelNpc(self._TeachFinalNpc)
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

function XLevelScript70101:TryShowPendingDlcGuide()
    if self._pendingGuideId <= 0 then
        return
    end

    local uiManager = CS.XUiManager.Instance
    if uiManager:IsUiShow("UiDlcGuide") then
        -- UI完成OnStart后才会注册到Fight.UiManager，此时调用公共接口不会产生空引用。
        local guideId = self._pendingGuideId
        local guideType = self._pendingGuideType
        self._pendingGuideId = 0
        self._pendingGuideType = 0
        self._proxy:ShowDlcGuide(guideId, guideType)
        return
    end

    -- Open为异步接口；打开过程中只等待，不重复提交打开请求。
    if not uiManager:IsUiPushing("UiDlcGuide")
        and not uiManager:IsStackUiOpen("UiDlcGuide")
    then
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
        XLog.Debug("[Level70101] 任务700101目标节点24完成3秒后，弹出引导7010109")
    end)
    XLog.Debug("[Level70101] 检测到任务700101目标节点24完成，等待3秒弹出引导7010109")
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
        XLog.Debug("[Level70101] 等待第一批教学Npc添加8500606")
    elseif phase == TeachPhase.NormalAttack then
        -- 节点2：只开放移动、锁定和普攻，并播放普攻破韧软引导。
        self:SetupNormalAttackTeachUi()
        self._proxy:SetNpcBreakGaugeActive(self._teachTarget, true)
        self:RequestDlcGuide(SOFT_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
        XLog.Debug("[Level70101] 进入普攻破韧教学")
    elseif phase == TeachPhase.BreakQte then
        -- 节点3：怪物破韧后播放强引导；点击和后续处理交由引导配置与Npc死亡保底管理。
        self:RequestDlcGuide(STRONG_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
        XLog.Debug("[Level70101] 怪物已破韧，进入破韧QTE教学")
    elseif phase == TeachPhase.PrepareTeach2 then
        -- 节点5：加载第二批Npc；Npc实例就绪后添加Buff，并从添加完成时开始等待3秒。
        self:LoadTeach2Npc()
        XLog.Debug("[Level70101] 开始加载第二批教学Npc")
    elseif phase == TeachPhase.SecondWaveBreak then
        -- 节点6：等待3秒结束，显示Ball1按钮并播放对应强引导。
        self:SetupBall1TeachUi()
        self:RequestDlcGuide(BALL1_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
        XLog.Debug("[Level70101] 第二批教学开放Ball1按钮")
    elseif phase == TeachPhase.WaitTeach2Dead then
        -- 节点7：第二批任意Npc破韧后播放引导，并继续等待三个Npc全部死亡。
        self:RequestDlcGuide(SECOND_BREAK_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
        XLog.Debug("[Level70101] 第二批Npc已破韧，等待第二批全部死亡")
    elseif phase == TeachPhase.PrepareTeach3 then
        -- 节点8：卸载楼梯场景物件，加载80000013和80000007；80000017延迟1秒加载。
        self:PrepareTeach3Npc()
        XLog.Debug("[Level70101] 开始加载第三批教学Npc")
    elseif phase == TeachPhase.WaitTeach3Npc17 then
        -- 节点9：等待第三批Npc实例全部就绪。
        XLog.Debug("[Level70101] 等待第三批Npc全部出生")
    elseif phase == TeachPhase.WaitPlayerBuff then
        -- 节点10：等待玩家身上出现8502999；已存在时由阶段更新立即补推进。
        XLog.Debug("[Level70101] 等待玩家获得Buff 8502999")
    elseif phase == TeachPhase.DodgeGuide then
        -- 玩家存在8502999后立即解锁指挥官Dodge按钮并播放7010105，随后等待2秒添加8500030。
        self:SetupDodgeTeachUi()
        self:RequestDlcGuide(DODGE_GUIDE_ID, EGuideUiNodeType.GuideCommentary)
        self._proxy:AddTimerTask(2, function()
            if self._teachPhase ~= TeachPhase.DodgeGuide then
                return
            end

            self:AddBuffToAliveTeach3Npc()
            self:SetTeachPhase(TeachPhase.WaitBall2GuideDelay)
        end)
        XLog.Debug("[Level70101] 开放Dodge按钮，2秒后给第三批存活Npc添加8500030")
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
        XLog.Debug("[Level70101] 开放Ball2按钮并播放引导7010107")
    elseif phase == TeachPhase.Finished then
        -- 节点18：第三批Npc全部死亡后，立即加载80000018并进入收尾流程。
        self:StartFinalNpcTeach()
        XLog.Debug("[Level70101] 第三批Npc已全部死亡，进入80000018收尾流程")
    end
end

function XLevelScript70101:UpdateTeachPhase()
    if self._teachPhase == TeachPhase.PrepareTeach1 then
        -- 第一批两个Npc都成功添加创建Buff后，再开始读取教学目标韧性。
        if self:TryAddTeachNpcCreateBuff(self._Teach1Npc1)
            and self:TryAddTeachNpcCreateBuff(self._Teach1Npc2)
        then
            self._teachTarget = self._proxy:GetNpcUUID(self._Teach1Npc1)
            self:SetTeachPhase(TeachPhase.NormalAttack)
        end
    elseif self._teachPhase == TeachPhase.NormalAttack then
        -- 教学Npc由剧情结束事件加载；这里保持原逻辑，只读取目标韧性。
        local breakGauge = self._proxy:GetNpcAttribValue(self._teachTarget, ENpcAttrib.BreakGauge)
        if breakGauge <= 0 then
            self:SetTeachPhase(TeachPhase.BreakQte)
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
    elseif self._teachPhase == TeachPhase.WaitTeach3Npc17 then
        -- 第三批Npc实例就绪后记录运行时UUID，先添加创建Buff，再进入玩家Buff检测。
        self._Teach3Npc1UUID = self._proxy:GetNpcUUID(self._Teach3Npc1)
        self._Teach3Npc2UUID = self._proxy:GetNpcUUID(self._Teach3Npc2)
        self._Teach3Npc3UUID = self._proxy:GetNpcUUID(self._Teach3Npc3)
        if self:TryAddTeachNpcCreateBuff(self._Teach3Npc1)
            and self:TryAddTeachNpcCreateBuff(self._Teach3Npc2)
            and self:TryAddTeachNpcCreateBuff(self._Teach3Npc3)
        then
            self:SetTeachPhase(TeachPhase.WaitPlayerBuff)
        end
    elseif self._teachPhase == TeachPhase.WaitPlayerBuff then
        -- Buff可能在进入本阶段前已经添加，主动补查避免错过NpcAddBuff事件。
        if self:HasTeachDodgeBuff() then
            XLog.Debug("[Level70101] 检测到玩家已有8502999，立即开放Dodge教学")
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
        XLog.Debug("[Level70101] 第一批教学Npc提前全灭，跳到第二批教学")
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
        XLog.Debug("[Level70101] 第二批教学Npc提前全灭，跳到第三批教学")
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
        XLog.Debug("[Level70101] 第三批教学Npc提前全灭，进入教学收尾")
        self:SetTeachPhase(TeachPhase.Finished)
    end
end

function XLevelScript70101:LoadTeach2Npc()
    -- 80000004和80000014为延迟加载；80000005可能已随关卡初始化，避免对存量实例重复Load。
    if self._proxy:GetNpcUUID(self._Teach2Npc1) <= 0 then
        self._proxy:LoadLevelNpc(self._Teach2Npc1)
    end

    if self._proxy:GetNpcUUID(self._Teach2Npc2) <= 0 then
        self._proxy:LoadLevelNpc(self._Teach2Npc2)
    end

    if self._proxy:GetNpcUUID(self._Teach2Npc3) <= 0 then
        self._proxy:LoadLevelNpc(self._Teach2Npc3)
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

    -- 三个Npc实例均可用后分别添加指定Buff，并显示其韧性条。
    self._hasPreparedTeach2 = true
    self._proxy:AddBuff(self._Teach2Npc1UUID, 8500000)
    self._proxy:AddBuff(self._Teach2Npc2UUID, 8500000)
    self._proxy:AddBuff(self._Teach2Npc3UUID, 8500000)
    self._proxy:SetNpcBreakGaugeActive(self._Teach2Npc1UUID, true)
    self._proxy:SetNpcBreakGaugeActive(self._Teach2Npc2UUID, true)
    self._proxy:SetNpcBreakGaugeActive(self._Teach2Npc3UUID, true)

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
        self._proxy:LoadLevelNpc(self._Teach3Npc1)
    end

    if self._proxy:GetNpcUUID(self._Teach3Npc3) <= 0 then
        self._proxy:LoadLevelNpc(self._Teach3Npc3)
    end

    -- 80000017按需求延迟1秒加载，随后等待其出生和技能事件。
    self._proxy:AddTimerTask(1, function()
        if self._teachPhase ~= TeachPhase.PrepareTeach3 then
            return
        end

        if self._proxy:GetNpcUUID(self._Teach3Npc2) <= 0 then
            self._proxy:LoadLevelNpc(self._Teach3Npc2)
        end
        self:SetTeachPhase(TeachPhase.WaitTeach3Npc17)
    end)
end

---@param placeId number
---@return boolean
function XLevelScript70101:TryAddTeachNpcCreateBuff(placeId)
    if self._teachNpcCreateBuffPlaceIdMap[placeId] then
        return true
    end

    local npcUUID = self._proxy:GetNpcUUID(placeId)
    if not self:IsNpcAlive(npcUUID) then
        return false
    end

    self:RecordTeachNpcSpawned(placeId)
    self._proxy:AddBuff(npcUUID, self._TeachNpcCreateBuffId)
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

---@param uiType number
---@param operationKey number
---@param enable boolean
function XLevelScript70101:SetOperationState(uiType, operationKey, enable)
    local state = enable and 1 or 3
    self._proxy:SetLevelOperationUiState(uiType, operationKey, self._Player, state)
    self._proxy:SetLevelButtonOpEnabled(operationKey, self._Player, enable)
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
end

function XLevelScript70101:SetupDodgeTeachUi()
    -- 第三批闪避教学只恢复指挥官主线操作面板中的Dodge按钮。
    self._proxy:SetLevelUiState(EFightUiType.Haru2MainLineControl, self._Player, 1)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Dodge, true)
end

function XLevelScript70101:SetupBall2TeachUi()
    -- 第三批技能教学仅显示并启用指挥官主线操作面板中的Ball2按钮。
    self._proxy:SetLevelUiState(EFightUiType.Haru2MainLineControl, self._Player, 1)
    self:SetOperationState(EFightUiType.Haru2MainLineControl, ENpcOperationKey.Ball2, true)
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