--v3
-- V4.x 千子
---@class XLevelScript90009_Logic
local XLevelScript90009 = XDlcScriptManager.RegLevelLogicScript(90009, "XLevelLogicScript90009") -- 注册脚本类到管理器（逻辑脚本注册
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
local XRelinkEventRecord = require("Level/Common/XRelinkEventRecord")
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local XRelinkLevelAudioPlayer = require("Tools/Audio/XRelinkLevelAudioPlayer")
local XRelinkLevelSettlement = require("Level/Common/XRelinkLevelSettlement")
local XRelinkPlayerDefeat = require("Level/Common/XRelinkPlayerDefeat")
local FightCVAction = require("Enum/XFightCVAction")

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHIKO_WRESTLE_ID = 2
local CHIKO_CV_KIND = 8056
local BIANKA_WRESTLE_NPC_ID = 1054
local WRESTLE_SUCCESS_CV_BUFF_ID = 1000558

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XLevelScript90009:Ctor(proxy) -- 构造计时器、玩家容器、每关掉线累计及原有关卡依赖实例。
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

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---彩蛋由各端Present播放。Logic保留千子默认认可台词，不再同步旧的玩家终结语音或重复的回应。
---@param eventType number
---@param eventArgs userdata
---@return boolean 已处理语音，不再转发给通用播放器。
function XLevelScript90009:TryFilterWrestleEggCv(eventType, eventArgs)
    if eventType == EWorldEvent.NpcAddBuff and eventArgs.BuffTableId == WRESTLE_SUCCESS_CV_BUFF_ID then
        local speakerUUID = eventArgs.NpcUUID
        local template = self._proxy:GetNpcTemplate(speakerUUID)
        return template ~= nil and template.Id == BIANKA_WRESTLE_NPC_ID
    elseif eventType == EWorldEvent.Wrestle2Result and eventArgs.WrestleId == CHIKO_WRESTLE_ID and eventArgs.Result == EWrestle2Result.Success then
        local template = self._proxy:GetNpcTemplate(eventArgs.TRoleUUID)
        if template and template.Id == BIANKA_WRESTLE_NPC_ID then
            self._audioPlayer:PlayNpcCV(eventArgs.BossUUID, CHIKO_CV_KIND, FightCVAction.BossWrestleSuccessPraise, EAudioLuaFuncSyncType.All)
            return true
        end
    end
    return false
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XLevelScript90009:Init() -- 初始化关卡状态和按巴拉德倍率变化同比调整的死亡掉落参数，先初始化障碍组、关闭水墙并开启团队技系统，再通过关卡ID映射生成千子，并按G10本体对应组生成左右触手，并仅通过生成参数指定敌人出生朝向、重置入场通知与AI开启标记；通过公共Enter管理出生检测，二阶段空气墙初始化关闭并等待原起手信号开启。 每关重置玩家累计掉线时间。 传送人数复用本关在线宽限记录。 重置本关逻辑停用状态。
    self._isLevelLogicStopped = false -- 发起切关前保持结算、掉落及传送门正常运行。
    self._playerDefeat:Init()
    self._eventRecord:Init(self._proxy, "XLevelScript90009")
    -- 事件注册
    self._audioPlayer:Init(1200)                                   -- 默认是塞利卡
    self._audioPlayer:DisableLegacyChainCastCv()
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)                  -- 事件注册：NPC死亡
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)           -- 事件注册：BUFF移除
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)              -- 事件注册：BUFF添加

    self._localPlayerDeathTimes = 0                                -- 初始化本端玩家死亡次数
    self._spawnPoint = {}                                          -- 获取点位序号，初始化中获取
    self._isFinishFight = false                                    -- 完成战斗的flag
    self._levelId = self._proxy:GetCurrentLevelId()                -- 当前关卡ID
    self._levelTime = 0
    self._nextLevelId = XRelinkLevelSettlement.GetNextLevelId(self._proxy)
    self._levelSettlement:InitPortal(nil, self._playerDefeat)
    self._isReadyToEnd = false                                     -- 关卡时间初始化
    self._isPlayerWin = false                                      -- 结算结果
    self._hasPlayedBossDeathEffects = false                        -- 死亡特效和掉落表现整场只播放一次
    self._bossDropConfig = { -- 千子死亡掉落预览确认参数，距离单位为米，时间单位为秒。
        Delay = 0.5, -- 死亡特效播放后延迟启动掉落。
        Duration = 5.1,
        DropPower = 0.5,
        DropRatio = 0.7,
        Direction = 0,
        AngleRange = 360,
        StartPoint = "HitCase",
        MinDistance = 0.1,
        MaxDistance = 0.1,
        HoriSpeedMultiplier = 1.2, -- 原1，按巴拉德水平倍率变化乘1.2。
        VertSpeedMultiplier = 0.56, -- 原1.2，按巴拉德垂直倍率变化乘0.7/1.5。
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

    for i = 1, 12 do
        self._spawnPoint[i] = self._proxy:GetSpot(i) -- 获取关卡编辑器中配置好的点，1为BOSS出生点，2为场地中心，3~5是玩家出生点,67是左右触手，8~12是其余触手
    end
    -- 与白龙一致：按关卡ID直接配置BOSS ID，未配置关卡沿用木桩BOSS。
    local monsterIdByLevel = {
        [9013] = 8121, -- 原难度1，专属BOSS
        [9014] = 8074, -- 原难度2
        [9015] = 8127, -- 原难度3，专属BOSS
        [9016] = 8092, -- 原难度4
        [9017] = 8101, -- 原难度5
        [90009] = 8053, -- 原千子关
        [9030] = 8053, -- Rank1
        [9033] = 8083, -- Rank3
        [9037] = 8092, -- Rank4
        [9039] = 8101, -- Rank5.2
        [9042] = 8101, -- Rank5.4
    }
    local monsterId = monsterIdByLevel[self._levelId] or 8111 -- 未配置关卡使用木桩BOSS。
    local monsterCamp = ENpcCampType.Camp2
    local monsterBornPos = self._spawnPoint[1]
    local monsterBornRot = self:GetBornFacingRotation(monsterBornPos, self._spawnPoint[3]) -- 从出生点直接计算面向玩家1出生点的旋转，生成时即生效。

    -- 按G10单位表中本体下方的左右触手配对；木桩8111没有对应组，沿用原8054/8055。
    local sideTentacleIdsByBoss = {
        [8053] = {8054, 8055},
        [8074] = {8075, 8076},
        [8083] = {8084, 8085},
        [8092] = {8093, 8094},
        [8101] = {8102, 8103},
        [8121] = {8122, 8123},
        [8127] = {8128, 8129},
    }
    local sideTentacleIds = sideTentacleIdsByBoss[monsterId] or sideTentacleIdsByBoss[8053]
    local BossSummonLeftId = sideTentacleIds[1] -- 与本体匹配的左触手。
    local BossSummonLeftIdBornPoint = self._spawnPoint[6]
    local BossSummonRightId = sideTentacleIds[2] -- 与本体匹配的右触手。
    local BossSummonRightIdBornPoint = self._spawnPoint[7]

    -- 初始化公共NPC
    local commonNpcId = 1200 -- 公共NPC
    local commonNpcCamp = ENpcCampType.Camp1
    local commonNpcBornPos = self._spawnPoint[1]
    local commonNpcBornRot = { x = 0, y = 180, z = 0 }

    -- 获取玩家列表
    self._playerNpcList = self._levelEntry:InitBornTeleport(
        self._playerNpcContainer, self._timer, self, self.TeleportBornPlayer
    )

    -- 在敌人生成前开启团队技系统，避免千子及触手初始化时读取到未设置的团队技状态。
    self._proxy:SetTeamWorkSkillActive(true, 300, 5)
    self.playerDeadCountList = {}
    XLog.Debug("开启团队协作系统")

    -- 先初始化障碍组ID，再关闭水墙，确保BOSS生成前调用不会访问未初始化的配置。
    self.ColliderGroup = {
        AirWall = 1,   -- 外圈的静态空气墙，无法开关
        WaterWall = 3, -- BOSS的水墙
        PhaseWall = 4, -- 一阶段摄像机阻挡。
        Phase2Wall = 5 -- 二阶段空气墙，收到80560028起手信号后开启。
    }
    self:SetWaterWallActive(false)
    self._proxy:SetObstacleGroupActive(self.ColliderGroup.Phase2Wall, false) -- 二阶段起手前保持关闭。

    -----------------创建怪物--------------------------------------------------------------------------------------------
    self._monsterUUID = self._proxy:GenerateNpc(monsterId, monsterCamp, monsterBornPos, monsterBornRot)                          -- 召唤BOSS
    self._proxy:SetLevelMemoryInt(50001, self._monsterUUID)                                                                   -- 初始化关卡
    self.BossSummon01Id = self._proxy:GenerateNpc(BossSummonLeftId, monsterCamp, BossSummonLeftIdBornPoint, self:GetBornFacingRotation(BossSummonLeftIdBornPoint, self._spawnPoint[3]))   -- 召唤触手1
    self.BossSummon02Id = self._proxy:GenerateNpc(BossSummonRightId, monsterCamp, BossSummonRightIdBornPoint, self:GetBornFacingRotation(BossSummonRightIdBornPoint, self._spawnPoint[3])) -- 召唤触手2
    XLog.Debug("已召唤BOSS")

    -----------------创建公共NPC--------------------------------------------------------------------------------------------
    self.commonNpc_UUID = self._proxy:GenerateNpc(commonNpcId, commonNpcCamp, commonNpcBornPos, commonNpcBornRot)

    ------------初始化配置----------------------------------------------------------------------------------------
    --ID都是从DLC关卡编辑器里复制过来的，***不要轻易改动***

    self._proxy:SetObstacleGroupActive(self.ColliderGroup.PhaseWall, true)
    XLog.Debug("初始化完毕")
end

-- #region 关卡阶段管理
-- 千子使用公共Timeline流程且不创建中心特效；先填写白龙当前节奏，具体秒数在此调整，Switch淡入及UI恢复自动跟随Normal。
function XLevelScript90009:InitPlayerEntryTiming()
    self._bossEntryOverrides = { -- 显式填写当前公共Timeline节奏，后续可在本关独立调整；时间单位为秒。
        bossPlayerEntryTime = 6.9, -- Normal接入玩家表现的延迟；同时作为Switch淡入及UI恢复时间的自动计算偏移。
        bossCameraStopDelay = nil, -- Normal/Switch共用镜头截止；nil或负数不提前停止，0立即停止，正数按秒数停止。
        Normal = {
            screenEffectId = 900101, -- 正常进入屏幕特效ID。
            screenEffectStartDelay = 0, -- 加载界面完全关闭后到屏幕特效起播的延迟。
            playerFadeDelay = 3.1, -- 从屏幕特效起播到第一名玩家开始淡入。
            secondPlayerFadeDelay = 0.2, -- 第一名到第二名开始淡入的间隔。
            thirdPlayerFadeDelay = 0.1, -- 第二名到第三名开始淡入的间隔。
            playerFadeDuration = 0.5, -- 每名玩家淡入持续时间。
            screenEndTime = 3.7, -- 从屏幕特效起播到移除屏幕特效。
            timelineStartTime = 4.2, -- 从屏幕特效起播到恢复UI，之后等待公共BossAIStartDelay开启AI。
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
    self._levelEntry:InitTimelineLogic(90009, self._bossEntryOverrides)
end

local Phase = {
    --关卡流程阶段提前声明
    Start = 0,       -- 关卡开始:游戏内部分需要首先处理的事情，例如屏蔽UI和音乐调整之类的，接近初始化
    Show = 1,        -- 怪物入场动画，
    Battle = 2,      -- 战斗阶段，可以理解为主要游玩的阶段，不单单是战斗，包括一些演出转阶段。同时也是在这里进行判定战斗结算结果。
    LosedStart = 3,  -- 失败流程开始
    LosedDelay = 4,  -- 失败流程延迟时间段，用于做角色死亡表现
    LosedDialog = 5, -- 失败流程弹窗
    End = 10,       -- 完成关卡，按胜负和下一关配置执行切关或退出。
    WinPortal = 11  -- BOSS掉落开始后接入公共掉落等待、传送门及切关流程。
}

---@param dt number @ delta time
function XLevelScript90009:Update(dt) -- 先推进统一Timeline与关卡阶段，再执行玩家出生传送；不等待传送才请求BOSS出生演出。 先按未缩放时间累计玩家掉线时长，再执行原流程。 切关开始后停止更新，并在本帧切关后立即返回。
    if self._isLevelLogicStopped then return end
    self._playerDefeat:Update()
    self._timer:Update(dt)
    self._levelTime = self._levelTime + dt -- 记录关卡已进行时间
    self._audioPlayer:Update(dt)
    self:OnUpdatePhase(dt)
    if self._isLevelLogicStopped then return end -- 本帧已发起切关，不再执行后续旧关逻辑。
    if self._levelEntry:HasStartedTimeline() then self:BornTeleportUpdate() end
end

function XLevelScript90009:InitPhase()
    -- 初始化关卡各个阶段的相关变量
end

---@param phase number
function XLevelScript90009:SetPhase(phase) -- 跳转关卡阶段
    if phase == self._currentPhase then
        return
    end
    self:OnExitPhase(self._currentPhase)
    self:OnEnterPhase(phase)
    self:OnPhaseChanged(self._currentPhase, phase)

    self._lastPhase = self._currentPhase
    self._currentPhase = phase
end

function XLevelScript90009:OnEnterPhase(phase) -- Show阶段使用公共Timeline入场，AI许可完成后开战，胜利后等待死亡掉落延迟及完整播放再接入公共传送门流程。
    -- 进入一个关卡阶段时需要做的事情在这里实现（最好不要在这里跳转关卡阶段
    if phase == Phase.Show then
        -- 一开始默认在Start，所以只有Show阶段开始才会有Enter流程
        XLog.Debug("进入Show阶段" .. self._levelTime)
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
        self._levelEndTime = self._levelTime
    elseif phase == Phase.LosedDialog then
        XLog.Debug("进入失败弹窗阶段")
    elseif phase == Phase.WinPortal then
        self._proxy:SetLevelMemoryInt(40001, 7) -- 胜利后保留移动、跳跃，供玩家进入传送范围。
        self._levelSettlement:StartPortalAfterDrop(self._nextLevelId, self._bossDropConfig.Delay + self._bossDropConfig.Duration)
    elseif phase == Phase.End then
        XLog.Debug("进入结束关卡阶段")
    end
end

---@param dt number @ delta time
function XLevelScript90009:OnUpdatePhase(dt) -- 推进入场、战斗与结算阶段；战斗胜负仅按敌人击杀和玩家败北条件判断。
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
        if (self._levelTime - self._levelEndTime) >= self._delayToLosedTime then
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

function XLevelScript90009:OnExitPhase(phase)
    -- 退出一个关卡阶段时需要做的事情在这里实现（最好不要在这里跳转关卡阶段
end

function XLevelScript90009:OnPhaseChanged(lastPhase, nextPhase)
    -- 关卡阶段改变时需要执行的逻辑，一般用于通知外部
end

function XLevelScript90009:HandlePhaseEvent(eventType, eventArgs)
    -- 处理阶段相关的事件响应，一般在这里跳转关卡阶段
end

-- 按明确的出生点与目标点计算水平欧拉角，供敌人生成和玩家出生传送设置朝向，避免读取实体旧位置。
function XLevelScript90009:GetBornFacingRotation(position, targetPosition)
    local dx = targetPosition.x - position.x
    local dz = targetPosition.z - position.z
    return { x = 0, y = math.deg(math.atan(dx, dz)), z = 0 }
end

-- 千子保留9012002状态树起播方式，其余入场节点与白龙共用。
function XLevelScript90009:UpdateBossEntry(dt)
    self._levelEntry:UpdateTimelineLogic(dt, self._monsterUUID, self._playerNpcList,
        self._timer, self, self.OnEntryAIStarted, self.CanContinueEntry)
end

-- 玩家UI恢复并经过公共延迟后进入Battle；角色出生动作收尾仍由状态树管理。
function XLevelScript90009:OnEntryAIStarted()
    self:SetPhase(Phase.Battle)
end

-- 只在Show未结算期间推进统一入场。
function XLevelScript90009:CanContinueEntry()
    return self._currentPhase == Phase.Show and not self._isFinishFight
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript90009:HandleEvent(eventType, eventArgs) -- 转发服务端事件；80560028起手信号关闭一阶段墙、开启二阶段墙并替换结算BOSS，提示及BGM由Present响应。 切关开始后忽略事件，不再转发给关卡模块。
    if self._isLevelLogicStopped then return end
    self._playerNpcContainer:HandleEvent(eventType, eventArgs)
    self._eventRecord:HandleEvent(eventType, eventArgs)
    if not self:TryFilterWrestleEggCv(eventType, eventArgs) then
        self._audioPlayer:HandleEvent(eventType, eventArgs)
    end
    if eventType == EWorldEvent.NpcAddBuff then
        if eventArgs.BuffTableId == 80560012 then     -- 开启水墙magic
            self:SetWaterWallActive(true)
        elseif eventArgs.BuffTableId == 80560013 then -- 关闭水墙magic
            self:SetWaterWallActive(false)
        elseif eventArgs.BuffTableId == 8053060 then  -- BOSS登场结束magic
            XLog.Debug("BOSS登场特写结束")
        elseif eventArgs.BuffTableId == 80560028 then -- 二阶段起手：切换空气墙并替换结算BOSS。
            self._proxy:SetObstacleGroupActive(self.ColliderGroup.PhaseWall, false) -- 关闭一阶段摄像机空气墙。
            self._proxy:SetObstacleGroupActive(self.ColliderGroup.Phase2Wall, true) -- 按原起手信号开启二阶段空气墙。
            local npcUuidList = self._proxy:GetNpcList()
            for i = 1, #npcUuidList, 1 do
                if self._proxy:CheckBuffByKind(npcUuidList[i], 80560011) then
                    self._monsterUUID = npcUuidList[i]
                    XLog.Debug("结算目标" .. self._monsterUUID)
                end
            end
        end
    end
end

function XLevelScript90009:BornTeleportUpdate() -- 复用公共Enter出生规则，仅回填累计人数以保持关卡原有启动条件。
    self._teleportedPlayerCount = self._levelEntry:UpdateBornTeleport()
end

---@param spotIndex number @公共Enter按到达顺序分配的出生点序号，取值1～3。
function XLevelScript90009:TeleportBornPlayer(playerNpcId, spotIndex) -- 按分配的出生点同步传送并面向BOSS，再初始化玩家团队技；检测与去重由公共Enter处理。
    local bornPosition = self._spawnPoint[spotIndex + 2]
    self._proxy:SetNpcPosAndRot(
        playerNpcId, bornPosition, self:GetBornFacingRotation(bornPosition, self._spawnPoint[1])
    ) -- 按传送目的地计算指向BOSS出生点的水平朝向，一次同步位置和旋转。
    self:InitialPlayerSet(playerNpcId)
end

function XLevelScript90009:Terminate() -- 脚本结束逻辑（脚本被卸载、Npc死亡、关卡结束......）
    self._audioPlayer:Terminate()
    self._eventRecord:Destory()
end

------自定义函数-------
function XLevelScript90009:CheckPlayerRebornChance(uuid) -- 复用公共模块查询单人或装备复活机会，保留原接口。
    return XRelinkPlayerDefeat.CheckPlayerRebornChance(self._proxy, uuid)
end

function XLevelScript90009:CheckAllPlayerDead() -- 在线及累计掉线不超过15秒的玩家均参与生死和复活检查；超时且当前离线才忽略，全员无法继续战斗时判负。
    return XRelinkPlayerDefeat.CheckAllPlayersDefeated(self._proxy, self._playerDefeat)
end

function XLevelScript90009:IsSoloWin()       -- 检查是否只有一个玩家存活，其他玩家都倒下时获得胜利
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

function XLevelScript90009:CheckLevelEnd() -- 检查胜负；BOSS死亡时先关闭水牢空气墙，再结算本关，末关再结算整场；公共玩家败北条件成立时，先按当前关卡ID结算本关，再结算整场。
    if not self._isFinishFight then
        ----胜利结算检测-----------------
        if self._monsterUUID ~= 0 then
            if self._proxy:CheckNpc(self._monsterUUID) == true or self._proxy:CheckActorExist(self._monsterUUID) == true then -- 判断BOSS存在
                if self._proxy:IsNpcDead(self._monsterUUID) then
                    self:SetWaterWallActive(false) -- BOSS死亡后立即关闭水牢空气墙，避免水墙机制中断后继续阻挡玩家。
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

function XLevelScript90009:PlayBossDeathEffects() -- 确认BOSS死亡时同步施加9022001死亡特效Magic，延迟0.5秒启动掉落，整场只执行一次。
    if self._hasPlayedBossDeathEffects or not self._isPlayerWin then return end
    self._hasPlayedBossDeathEffects = true

    if self._proxy:CheckNpc(self._monsterUUID) then
        self._proxy:ApplyMagic(self._monsterUUID, self._monsterUUID, 9022001, 1) -- 死亡特效资源由9022001对应Buff配置控制。
    end
    self._timer:Schedule(self._bossDropConfig.Delay, self, self.PlayBossDropEffect)
end

function XLevelScript90009:PlayBossDropEffect() -- 死亡延迟结束后按千子配置播放5.1秒掉落，发射点持续跟随HitCase骨骼。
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
        config.VertSpeedMultiplier -- 垂直初速度倍率0.56。
    )
end

function XLevelScript90009:LevelEnd(isPlayerWin) -- 结算出口只执行一次；胜利且有下一关时继承三项数据切关，否则结束战斗。 保存继承数据后先停用旧关逻辑，再发起全队切关。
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

function XLevelScript90009:SetMonsterHasLostLife(monsterId) -- 传值怪物损失百分比血量，用于失败结算给部分经验值
    local _monsterLostLifeDeci = 1.0
        - (self._proxy:GetNpcAttribValue(monsterId, ENpcAttrib.Life)
            / self._proxy:GetNpcAttribMaxValue(monsterId, ENpcAttrib.Life))
    local _monsterLostLifePersent = math.floor(_monsterLostLifeDeci * 100)
    self._proxy:SetLevelMemoryInt(133026, _monsterLostLifePersent)
    return true
end

function XLevelScript90009:InitialPlayerSet(npc, index) -- 登记本次到达玩家的事件记录与单人获胜ID；极限技次数由公共入关流程重置为1。
    -- 防止单机时，在self._playerNpcList未初始化情况下进行访问。
    self._playerNpcList = self._playerNpcContainer:GetPlayerNpcList()
    local playerNpcList = npc and { npc } or self._playerNpcList -- 只初始化本次到达的玩家
    for i = 1, #playerNpcList do
        local npcId = playerNpcList[i] -- uuid
        local playerId = self._proxy:GetPlayerIdByNpc(npcId)
        self._eventRecord:AddPlayerNpc(playerId, npcId)
        self.soloWinPlayerId = playerId -- 初始化一下solo获胜的玩家
    end
end

function XLevelScript90009:SetWaterWallActive(value) -- 按已初始化的障碍组配置开关水墙碰撞，并记录状态。
    self._proxy:SetObstacleGroupActive(self.ColliderGroup.WaterWall, value)
    if value then
        XLog.Debug("开启障碍")
    else
        XLog.Debug("关闭障碍")
    end
end

return XLevelScript90009
