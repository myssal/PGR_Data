--v1
-- V7.0 巴拉德
---@class XLevelScript90011_Logic
local XLevelScript90011 = XDlcScriptManager.RegLevelLogicScript(90011, "XLevelLogicScript90011") -- 注册脚本类到管理器（逻辑脚本注册
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
local XRelinkEventRecord = require("Level/Common/XRelinkEventRecord")
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelAudioPlayer = require("Tools/Audio/XRelinkLevelAudioPlayer")
local XRelinkLevelSettlement = require("Level/Common/XRelinkLevelSettlement")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local XRelinkPlayerDefeat = require("Level/Common/XRelinkPlayerDefeat")

---@param proxy XDlcCSharpFuncs
function XLevelScript90011:Ctor(proxy) -- 构造计时器、玩家容器、每关掉线累计及原有关卡依赖实例。
    self._proxy = proxy                -- 脚本代理对象，通过它来调用战斗程序开放的函数接口。
    self._timer = Timer.New()
    self._playerNpcContainer = XPlayerNpcContainer.New(proxy)
    self._playerDefeat = XRelinkPlayerDefeat.New(proxy)
    self._eventRecord = XRelinkEventRecord.New()
    self._dataRecord = require("Level/Common/XRelinkEventRecord")
    ---@type XRelinkLevelAudioPlayer
    self._audioPlayer = XRelinkLevelAudioPlayer.New(proxy)
    self._levelSettlement = XRelinkLevelSettlement.New(proxy)
    self._levelEntry = XRelinkLevelEntry.New(proxy)
end

function XLevelScript90011:Init() -- 开启团队技后按关卡ID映射选择BOSS并按目标朝向生成，其他关卡保底使用8112，初始化公共出生检测、Timeline入场和更新初速度倍率后的死亡掉落参数。 每关重置玩家累计掉线时间。 传送人数复用本关在线宽限记录；注册BOSS边界圈并初始化重叠触发记录。 重置本关逻辑停用状态。
    self._isLevelLogicStopped = false -- 发起切关前保持结算、掉落及传送门正常运行。
    self._playerDefeat:Init()
    self._eventRecord:Init(self._proxy, "XLevelScript90011")
    -- 事件注册
    self._audioPlayer:Init(1200)                                   -- 默认是塞利卡
    self._audioPlayer:DisableLegacyChainCastCv()
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)                  -- 事件注册：NPC死亡
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)           -- 事件注册：BUFF移除
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)              -- 事件注册：BUFF添加
    self._proxy:RegisterEvent(EWorldEvent.ActorTrigger) -- 巴拉德进入边界触发圈。
    self._bossBoundaryTriggerId = 100010 -- 当前配置组的独立触发物件，不与玩家死区共用。
    self._bossBoundaryMagicId = 81120051 -- 战斗侧待导出的边界Magic。
    self._bossBoundaryEnteredTriggers = {} -- 记录BOSS所在的各段触发器，转角重叠只处理首次进入。

    self._localPlayerDeathTimes = 0                                -- 初始化本端玩家死亡次数
    self._spawnPoint = {}                                          -- 获取点位序号，初始化中获取
    self._isFinishFight = false                                    -- 完成战斗的flag
    self._levelId = self._proxy:GetCurrentLevelId()                -- 当前关卡ID
    self._levelCurrentTime = 0
    self._nextLevelId = XRelinkLevelSettlement.GetNextLevelId(self._proxy)
    self._levelSettlement:InitPortal(nil, self._playerDefeat)
    self._isReadyToEnd = false                                     -- 关卡时间初始化
    self._isPlayerWin = false                                      -- 结算结果
    self._hasPlayedBossDeathEffects = false -- 死亡特效和掉落表现整场只播放一次。
    self._bossDropConfig = { -- 巴拉德死亡掉落预览确认参数，距离单位为米，时间单位为秒。
        Delay = 0.5, -- 死亡特效播放后延迟启动掉落。
        Duration = 5.0,
        DropPower = 0.5,
        DropRatio = 0.7,
        Direction = 0,
        AngleRange = 360,
        StartPoint = "HitCase",
        MinDistance = 0.1,
        MaxDistance = 0.1,
        HoriSpeedMultiplier = 1.2,
        VertSpeedMultiplier = 0.7,
    }
    self._hasSettleLevel = false                                   -- 是否已经上传过服务器结果了
    self._currentPhase = 0                                         -- 当前阶段
    self._lastPhase = 0                                            -- 上一阶段
    self._playerNpcList = {}                                       -- 玩家列表
    self._teleportedPlayerCount = 0 -- 公共Enter返回的累计出生传送人数。
    self:InitPlayerEntryTiming()
    self._proxy:SetLevelMemoryInt(40001, 0)                        -- 初始化关卡
    self.soloWinPlayerId = 0                                       -- 初始化一个人胜利条件的玩家id
    self._delayToLosedTime = 3
    self._levelEndTime = 99999 -- 临时记录游戏结束的时间(初始化一个超级大的时间)

    -- 拿到玩家列表和关卡编辑器中的所有点位

    local spotList = {
        100001,
        100002,
        100003,
        100004,
        100005,
    }
    for i = 1, 5 do
        self._spawnPoint[i] = self._proxy:GetSpot(spotList[i]) -- 获取关卡编辑器中配置好的点，1为BOSS出生点，2为场地中心，3~5是玩家出生点
    end
    -- 与千子、白龙一致：按关卡ID直接配置BOSS ID，保留原关卡配置并补充五档Rank难度。
    local monsterIdByLevel = {
        [9022] = 8112, -- 难度1
        [9023] = 8117, -- 难度2
        [9024] = 8117, -- 难度3
        [9031] = 8112, -- Rank1
        [9035] = 8114, -- Rank3
        [9036] = 8115, -- Rank4
        [9041] = 8115, -- Rank5.2
        [9044] = 8116, -- Rank5.4
    }
    local monsterId = monsterIdByLevel[self._levelId] or 8112 -- 其他关卡保底使用8112。
    local monsterCamp = ENpcCampType.Camp2
    local monsterBornPos = self._spawnPoint[1]
    local monsterBornRot = self:GetPlayerBornRotation(monsterBornPos, self._spawnPoint[3]) -- 生成参数直接指定面向玩家1出生点的朝向。

    -- 初始化公共NPC
    local commonNpcId = 1200 -- 公共NPC
    local commonNpcCamp = ENpcCampType.Camp1
    local commonNpcBornPos = self._spawnPoint[1]
    local commonNpcBornRot = { x = 0, y = 180, z = 0 }

    -- 获取玩家列表
    self._playerNpcList = self._levelEntry:InitBornTeleport(
        self._playerNpcContainer, self._timer, self, self.TeleportBornPlayer
    )

    -- 参考9002和9025，在敌人生成前开启团队技系统，避免巴拉德初始化时读取到未设置的团队技状态。
    self._proxy:SetTeamWorkSkillActive(true, 300, 5)
    self.playerDeadCountList = {}
    XLog.Debug("开启团队协作系统")

    -----------------创建怪物--------------------------------------------------------------------------------------------
    self._monsterUUID = self._proxy:GenerateNpc(monsterId, monsterCamp, monsterBornPos, monsterBornRot) -- 召唤BOSS
    self._proxy:SetLevelMemoryInt(50001, self._monsterUUID)                                            -- 初始化关卡
    XLog.Debug("已召唤BOSS")

    -----------------创建公共NPC--------------------------------------------------------------------------------------------
    self.commonNpc_UUID = self._proxy:GenerateNpc(commonNpcId, commonNpcCamp, commonNpcBornPos, commonNpcBornRot)

    ------------初始化配置----------------------------------------------------------------------------------------
    --ID都是从DLC关卡编辑器里复制过来的，***不要轻易改动***

    XLog.Debug("初始化完毕")
end

-- 巴拉德与千子共用Timeline流程；先复制千子当前节奏，后续在此独立调整。
function XLevelScript90011:InitPlayerEntryTiming()
    self._bossEntryOverrides = { -- 显式填写当前公共Timeline节奏，后续可在本关独立调整；时间单位为秒。
        bossPlayerEntryTime = 3.15, -- Normal接入玩家表现的延迟；同时作为Switch淡入及UI恢复时间的自动计算偏移。
        bossCameraStopDelay = nil, -- Normal/Switch共用镜头截止；nil或负数不提前停止，0立即停止，正数按秒数停止。
        Normal = {
            screenEffectId = 900101, -- 正常进入屏幕特效ID。
            screenEffectStartDelay = 0, -- 加载界面完全关闭后到屏幕特效起播的延迟。
            playerFadeDelay = 4.6, -- 从屏幕特效起播到第一名玩家开始淡入。
            secondPlayerFadeDelay = 0.2, -- 第一名到第二名开始淡入的间隔。
            thirdPlayerFadeDelay = 0.1, -- 第二名到第三名开始淡入的间隔。
            playerFadeDuration = 0.5, -- 每名玩家淡入持续时间。
            screenEndTime = 5.1, -- 从屏幕特效起播到移除屏幕特效。
            timelineStartTime = 5.6, -- 从屏幕特效起播到恢复UI，之后等待公共BossAIStartDelay开启AI。
        },
        Switch = { -- 淡入及UI恢复时间由Entry自动取bossPlayerEntryTime加Normal对应时间。
            screenEffectId = 900103, -- 切关进入屏幕特效ID。
            screenEffectStartDelay = 0, -- 加载界面完全关闭后到屏幕特效起播的延迟。
            secondPlayerFadeDelay = 0.2, -- 第一名到第二名开始淡入的间隔。
            thirdPlayerFadeDelay = 0.1, -- 第二名到第三名开始淡入的间隔。
            playerFadeDuration = 0.5, -- 每名玩家淡入持续时间。
            screenEndTime = 2.5, -- 从屏幕特效起播到移除屏幕特效。
        },
    }
    self._levelEntry:InitTimelineLogic(90011, self._bossEntryOverrides)
end

-- #region 关卡阶段管理
local Phase = {
    --关卡流程阶段提前声明
    Start = 0,       -- 关卡开始:游戏内部分需要首先处理的事情，例如屏蔽UI和音乐调整之类的，接近初始化，但此时玩家已生成
    Show = 1,        -- 怪物入场动画，
    Battle = 2,      -- 战斗阶段，可以理解为主要游玩的阶段，不单单是战斗，包括一些演出转阶段。同时也是在这里进行判定战斗结算结果。
    LosedStart = 3,  -- 失败流程开始
    LosedDelay = 4,  -- 失败流程延迟时间段，用于做角色死亡表现
    LosedDialog = 5, -- 失败流程弹窗
    End = 10,       -- 完成关卡，按胜负和下一关配置执行切关或退出。
    WinPortal = 11  -- BOSS掉落开始后接入公共掉落等待、传送门及切关流程。
}

---@param dt int @ delta time
function XLevelScript90011:Update(dt) -- 先请求BOSS出生Timeline，确认8112051实际起播后再传送玩家，玩家UI恢复后按公共延迟开启AI。 先按未缩放时间累计玩家掉线时长，再执行原流程。 切关开始后停止更新，并在本帧切关后立即返回。
    if self._isLevelLogicStopped then return end
    self._playerDefeat:Update()
    self._timer:Update(dt)
    self._levelCurrentTime = self._levelCurrentTime + dt -- 记录关卡已进行时间
    self._audioPlayer:Update(dt)
    self:OnUpdatePhase(dt)
    if self._isLevelLogicStopped then return end -- 本帧已发起切关，不再执行后续旧关逻辑。
    if self._levelEntry:HasStartedTimeline() then self:BornTeleportUpdate() end
end

function XLevelScript90011:InitPhase()
    -- 初始化关卡各个阶段的相关变量
end

---@param phase int
function XLevelScript90011:SetPhase(phase) -- 跳转关卡阶段
    if phase == self._currentPhase then
        return
    end
    self:OnExitPhase(self._currentPhase)
    self:OnEnterPhase(phase)
    self:OnPhaseChanged(self._currentPhase, phase)

    self._lastPhase = self._currentPhase
    self._currentPhase = phase
end

function XLevelScript90011:OnEnterPhase(phase) -- Show阶段等待公共Timeline入场及AI许可，胜利后等待死亡掉落延迟及完整播放再接入公共传送门流程。
    -- 进入一个关卡阶段时需要做的事情在这里实现（最好不要在这里跳转关卡阶段
    if phase == Phase.Show then
        -- 一开始默认在Start，所以只有Show阶段开始才会有Enter流程
        XLog.Debug("进入Show阶段" .. self._levelCurrentTime)
        self._proxy:SetLevelMemoryInt(40001, 1) -- 传给present，UI控制
    elseif phase == Phase.Battle then
        XLog.Debug("进入Battle阶段")
        self._proxy:SetLevelMemoryInt(40001, 2)
    elseif phase == Phase.LosedStart then
        XLog.Debug("进入LosedStart阶段")
        self._LosedStartFlag = false
        self._timer:Schedule(3, self, function()
            self._LosedStartFlag = true
        end)
    elseif phase == Phase.LosedDelay then
        XLog.Debug("进入失败过场阶段")
        self._levelEndTime = self._levelCurrentTime
    elseif phase == Phase.LosedDialog then
        XLog.Debug("进入失败弹窗阶段")
    elseif phase == Phase.WinPortal then
        self._proxy:SetLevelMemoryInt(40001, 7) -- 胜利后保留移动、跳跃，供玩家进入传送范围。
        self._levelSettlement:StartPortalAfterDrop(self._nextLevelId, self._bossDropConfig.Delay + self._bossDropConfig.Duration)
    elseif phase == Phase.End then
        XLog.Debug("进入结束关卡阶段")
    end
end

---@param dt int @ delta time
function XLevelScript90011:OnUpdatePhase(dt) -- 推进入场、战斗与结算阶段；战斗胜负仅按敌人击杀和玩家败北条件判断。
    -- 当前关卡阶段需要一直执行的逻辑在这里实现（一般在这里跳转关卡阶段
    if self._currentPhase == Phase.Start then
        self:SetPhase(Phase.Show)
        self:UpdateBossEntry(0)
    elseif self._currentPhase == Phase.Show then
        self:UpdateBossEntry(dt)
    elseif self._currentPhase == Phase.Battle then
        ------正常胜负判断---------------
        self:CheckLevelEnd()        -- 检测关卡结束
        if self._isFinishFight then -- 是否已经完成战斗的判断
            if self._isPlayerWin then
                XLog.Debug("战斗阶段准备进入胜利流程")
                self:SetPhase(Phase.WinPortal) -- BOSS掉落后进入公共结算流程
            elseif self._isPlayerWin == false then
                XLog.Debug("战斗阶段准备进入失败流程")
                self:SetPhase(Phase.LosedDelay) -- 失败流程
            end
        end
    elseif self._currentPhase == Phase.LosedStart then
        if self._LosedStartFlag then
            self:SetPhase(Phase.LosedDelay)
        end
    elseif self._currentPhase == Phase.LosedDelay then -- 失败流程
        if (self._levelCurrentTime - self._levelEndTime) >= self._delayToLosedTime then
            self:SetPhase(Phase.End)
        end
    elseif self._currentPhase == Phase.WinPortal then
        if self._levelSettlement:Update(dt) then
            self:SetPhase(Phase.End)
        end
    elseif self._currentPhase == Phase.End then
        self:LevelEnd(self._isPlayerWin) -- 完成关卡流程退出关卡
    end
end

function XLevelScript90011:OnExitPhase(phase)
    -- 退出一个关卡阶段时需要做的事情在这里实现（最好不要在这里跳转关卡阶段
end

function XLevelScript90011:OnPhaseChanged(lastPhase, nextPhase)
    -- 关卡阶段改变时需要执行的逻辑，一般用于通知外部
end

function XLevelScript90011:HandlePhaseEvent(eventType, eventArgs)
    -- 处理阶段相关的事件响应，一般在这里跳转关卡阶段
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript90011:HandleEvent(eventType, eventArgs) -- 转发服务端事件，并处理巴拉德边界圈Magic；入场与开战由公共Entry推进，玩家触发不处理。 切关开始后忽略事件，不再转发给关卡模块。
    if self._isLevelLogicStopped then return end
    self._playerNpcContainer:HandleEvent(eventType, eventArgs)
    self._eventRecord:HandleEvent(eventType, eventArgs)
    self._audioPlayer:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.ActorTrigger then
        self:HandleBossBoundaryTrigger(eventArgs)
    end
end

function XLevelScript90011:HandleBossBoundaryTrigger(eventArgs) -- 仅BOSS首次进入边界圈时给自身施加Magic；多盒重叠防重复，全部退出后允许再次进入触发。
    if eventArgs.HostSceneObjectPlaceId ~= self._bossBoundaryTriggerId
        or not self._monsterUUID or self._monsterUUID == 0
        or eventArgs.EnteredActorUUID ~= self._monsterUUID then return end
    local triggerId = eventArgs.TriggerId -- 每段触发器的运行时ID，框架事件保证提供。
    if eventArgs.TriggerState == 1 then
        if self._bossBoundaryEnteredTriggers[triggerId] then return end
        local wasInside = next(self._bossBoundaryEnteredTriggers) ~= nil
        self._bossBoundaryEnteredTriggers[triggerId] = true
        if not wasInside and self._proxy:CheckNpc(self._monsterUUID) then
            self._proxy:ApplyMagic(self._monsterUUID, self._monsterUUID, self._bossBoundaryMagicId, 1)
        end
    elseif eventArgs.TriggerState == 2 then
        self._bossBoundaryEnteredTriggers[triggerId] = nil
    end
end

function XLevelScript90011:BornTeleportUpdate() -- 复用公共Enter出生规则，仅回填累计人数以保持关卡原有启动条件。
    self._teleportedPlayerCount = self._levelEntry:UpdateBornTeleport()
end

---@param spotIndex number @公共Enter按到达顺序分配的出生点序号，取值1～3。
function XLevelScript90011:TeleportBornPlayer(playerNpcId, spotIndex) -- 仅处理本关出生点、朝向和玩家团队技初始化；检测与去重统一交给公共Enter。
    local bornPosition = self._spawnPoint[spotIndex + 2]
    self._proxy:SetNpcPosAndRot(
        playerNpcId, bornPosition, self:GetPlayerBornRotation(bornPosition, self._spawnPoint[1])
    ) -- 保持原有位置与朝向同步方式。
    self:InitialPlayerSet(playerNpcId)
end

-- 与千子一致，通过9012002请求出生Timeline，由公共Entry按实际动作进度放行玩家并安排AI开启。
function XLevelScript90011:UpdateBossEntry(dt)
    self._levelEntry:UpdateTimelineLogic(dt, self._monsterUUID, self._playerNpcList,
        self._timer, self, self.OnEntryAIStarted, self.CanContinueEntry)
end

-- 玩家UI恢复并经过公共AI延迟后进入Battle，出生动作收尾由战斗侧负责。
function XLevelScript90011:OnEntryAIStarted()
    self:SetPhase(Phase.Battle)
end

-- 仅在Show且未结算时允许继续入场或执行延迟AI许可。
function XLevelScript90011:CanContinueEntry()
    return self._currentPhase == Phase.Show and not self._isFinishFight
end

-- 按明确起点和目标点计算水平欧拉角，供玩家出生传送和BOSS出生朝向使用，避免读取尚未同步的实体位置。
function XLevelScript90011:GetPlayerBornRotation(position, targetPosition)
    local dx = targetPosition.x - position.x
    local dz = targetPosition.z - position.z
    return { x = 0, y = math.deg(math.atan(dx, dz)), z = 0 }
end

---@param playerNpcId number @目标关中任意一名有效玩家NPC，用于确定团队阵营。
function XLevelScript90011:RestoreInheritedTeamWorkEnergy(playerNpcId) -- 通过公共模块恢复上一小怪关或BOSS关传入的团队技能量，并消费继承标记。
    XRelinkLevelSettlement.RestoreInheritedTeamWorkEnergy(self._proxy, playerNpcId)
end

function XLevelScript90011:Terminate() -- 脚本结束逻辑（脚本被卸载、Npc死亡、关卡结束......）
    self._audioPlayer:Terminate()
    self._eventRecord:Destory()
end

------自定义函数-------
function XLevelScript90011:CheckPlayerRebornChance(uuid) -- 复用公共模块查询单人或装备复活机会，保留原接口。
    return XRelinkPlayerDefeat.CheckPlayerRebornChance(self._proxy, uuid)
end

function XLevelScript90011:CheckAllPlayerDead() -- 在线及累计掉线不超过15秒的玩家均参与生死和复活检查；超时且当前离线才忽略，全员无法继续战斗时判负。
    return XRelinkPlayerDefeat.CheckAllPlayersDefeated(self._proxy, self._playerDefeat)
end

function XLevelScript90011:IsSoloWin()       -- 检查是否只有一个玩家存活，其他玩家都倒下时获得胜利
    local alivePlayer = #self._playerNpcList -- 暂定全员存活
    if #self._playerNpcList == 1 then        -- 单人模式恒为false
        return false
    else
        for i = 1, #self._playerNpcList do
            if self._proxy:IsNpcDead(self._playerNpcList[i]) == true and self._proxy:CheckNpcFullActionState(
                    self._playerNpcList[i], ENpcAction.Revive, ENpcReviveSubState.Reviving
                ) == false and self:CheckPlayerRebornChance(self._playerNpcList[i]) == false then
                alivePlayer = alivePlayer - 1                                               -- 死了一个
            else
                self.soloWinPlayerId = self._proxy:GetPlayerIdByNpc(self._playerNpcList[i]) -- 记录SOLO胜利玩家的玩家id
            end
        end
        if alivePlayer == 1 then
            return true
        else
            return false
        end
    end
end

function XLevelScript90011:CheckLevelEnd() -- 检查胜负；胜利先结算本关，末关再结算整场；公共玩家败北条件成立时，先按当前关卡ID结算本关，再结算整场。
    if not self._isFinishFight then
        ----胜利结算检测-----------------
        if self._monsterUUID ~= 0 then
            if self._proxy:CheckNpc(self._monsterUUID) == true or self._proxy:CheckActorExist(self._monsterUUID) == true then -- 判断BOSS存在
                if self._proxy:IsNpcDead(self._monsterUUID) then
                    if self:IsSoloWin() == true then
                        self._proxy:SetFightResultCustomData(self.soloWinPlayerId, 9002101, 1)
                        XLog.Debug("队友全倒但一人胜利")
                    else
                        self._proxy:SetFightResultCustomData(self.soloWinPlayerId, 9002101, 0)
                    end
                    for i = 1, #self._playerNpcList do
                        self._proxy:ApplyMagic(self._playerNpcList[i], self._playerNpcList[i], 9001021) -- BOSS死了，全队上无敌BUFF
                    end
                    self._audioPlayer:PlayAudioFightWin()
                    self._isPlayerWin = true                     -- 玩家胜利传参修改
                    self._isFinishFight = true
                    self._proxy:SetLevelMemoryInt(133027, 1)     -- 是否胜利黑板值传值
                    self._eventRecord:SetResultData(self._proxy) -- 传值
                    XRelinkLevelSettlement.Settle(self._proxy, self._isPlayerWin, self._nextLevelId)
                    self:PlayBossDeathEffects() -- BOSS仍存在时施加死亡特效Magic，延迟0.5秒发起掉落表现。
                    XLog.Debug("检测到Monster死亡")
                    return
                end
            end
        end
        -----失败结算检测----------
        if self:CheckAllPlayerDead() then
            self._isPlayerWin = false                -- 玩家失败传参修改
            self._isFinishFight = true
            self._proxy:SetLevelMemoryInt(133027, 0) -- 是否胜利黑板值传值
            if self._proxy:CheckNpc(self._monsterUUID) == true then
                self:SetMonsterHasLostLife(self._monsterUUID)
                self._proxy:ApplyMagic(self._monsterUUID, self._monsterUUID, 9001022) -- 玩家死了BOSS锁血
            end
            XLog.Debug("检测到所有玩家死亡")
            self._audioPlayer:PlayAudioFightLose()
            self._eventRecord:SetResultData(self._proxy) -- 传值
            XRelinkLevelSettlement.Settle(self._proxy, false, self._nextLevelId)   -- 后端结算通知API
            self._proxy:SetLevelMemoryInt(40001, 100)    -- 失败关闭所有UI
            return
        end
    end
end

function XLevelScript90011:PlayBossDeathEffects() -- 确认BOSS死亡时同步施加9022001死亡特效Magic，延迟0.5秒启动掉落，整场只执行一次。
    if self._hasPlayedBossDeathEffects or not self._isPlayerWin then return end
    self._hasPlayedBossDeathEffects = true

    if self._proxy:CheckNpc(self._monsterUUID) then
        self._proxy:ApplyMagic(self._monsterUUID, self._monsterUUID, 9022001, 1) -- FxRelinkBossDiex3S由该Magic配置播放。
    end
    self._timer:Schedule(self._bossDropConfig.Delay, self, self.PlayBossDropEffect)
end

function XLevelScript90011:PlayBossDropEffect() -- 死亡延迟结束后按巴拉德配置播放5.1秒掉落，发射点持续跟随HitCase骨骼。
    local config = self._bossDropConfig
    self._proxy:PlayDropEffect(
        self._monsterUUID, -- 掉落来源BOSS；实体已移除时由底层回退至缓存的BOSS位置。
        config.Duration, -- 持续5.1秒，最后一帧掉出剩余装备。
        config.DropPower, -- 0.5，前密后疏的节奏曲线。
        config.DropRatio, -- 前70%按节奏掉落，剩余30%末尾齐爆。
        config.Direction, -- 相对BOSS朝向的方向偏移。
        config.AngleRange, -- 向四周散落。
        config.StartPoint, -- 发射期间跟随BOSS的HitCase骨骼位置。
        config.MinDistance, -- 实际出发点相对原点的最小距离0.1米。
        config.MaxDistance, -- 实际出发点相对原点的最大距离0.1米。
        config.HoriSpeedMultiplier, -- 水平初速度倍率1.2。
        config.VertSpeedMultiplier -- 垂直初速度倍率0.7。
    )
end

function XLevelScript90011:LevelEnd(isPlayerWin) -- 结算出口只执行一次；胜利且有下一关时继承三项数据切关，否则结束战斗。 保存继承数据后先停用旧关逻辑，再发起全队切关。
    if not self._hasSettleLevel then
        self._hasSettleLevel = true
        self.isLeveEnd = true
        if isPlayerWin and self._nextLevelId then
            XRelinkLevelSettlement.SaveSwitchLevelData(self._proxy, self._playerNpcContainer:GetPlayerNpcList())
            self._isLevelLogicStopped = true -- 先屏蔽切关中同步派发的新房间事件。
            XRelinkLevelSettlement.SwitchLevel(self._proxy, self._nextLevelId)
        else
            self._proxy:FinishFight() -- 失败、非连续作战或末关仍按原流程结束。
        end
    end
end

function XLevelScript90011:SetMonsterHasLostLife(monsterId) -- 传值怪物损失百分比血量，用于失败结算给部分经验值
    local _monsterLostLifeDeci = 1.0
        - (self._proxy:GetNpcAttribValue(monsterId, ENpcAttrib.Life)
            / self._proxy:GetNpcAttribMaxValue(monsterId, ENpcAttrib.Life))
    local _monsterLostLifePersent = math.floor(_monsterLostLifeDeci * 100)
    self._proxy:SetLevelMemoryInt(133026, _monsterLostLifePersent)
    return true
end

function XLevelScript90011:InitialPlayerSet(npc, index) -- 登记本次到达玩家的事件记录与单人获胜ID；极限技次数由公共入关流程重置为1。
    self._playerNpcList = self._playerNpcContainer:GetPlayerNpcList()
    local playerNpcList = npc and { npc } or self._playerNpcList -- 传入NPC时仅初始化本次到达的玩家。
    for i = 1, #playerNpcList do
        local npcId = playerNpcList[i] -- uuid
        local playerId = self._proxy:GetPlayerIdByNpc(npcId)
        self._eventRecord:AddPlayerNpc(playerId, npcId)
        self.soloWinPlayerId = playerId -- 初始化一下solo获胜的玩家
    end
end

return XLevelScript90011
