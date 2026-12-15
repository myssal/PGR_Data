--v4
---V4.2 白龙战斗 简单模式
---@class XLevelScript9002_Logic
local XLevelScript9002 = XDlcScriptManager.RegLevelLogicScript(9002, "XLevelLogicScript9002") --注册脚本类到管理器（逻辑脚本注册
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
local XRelinkEventRecord = require("Level/Common/XRelinkEventRecord")
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local XRelinkLevelAudioPlayer = require("Tools/Audio/XRelinkLevelAudioPlayer")
local XRelinkLevelSettlement = require("Level/Common/XRelinkLevelSettlement")
local XRelinkPlayerDefeat = require("Level/Common/XRelinkPlayerDefeat")

---@param proxy XDlcCSharpFuncs
function XLevelScript9002:Ctor(proxy) -- 构造计时器、玩家容器、每关掉线累计及原有关卡依赖实例。
    self._proxy = proxy --脚本代理对象，通过它来调用战斗程序开放的函数接口。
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

function XLevelScript9002:Init() -- 初始化白龙、按巴拉德倍率变化同比调整的死亡掉落参数、共用镜头截止时间及供Present执行的AI期望状态；正常进入等客户端首帧通知，切关由进入事件直接通知起播，均不等待玩家传送；点位顺序为PB1、PB2、PB3、Center、BOSS。 每关重置玩家累计掉线时间。 传送人数复用本关在线宽限记录。 重置本关逻辑停用状态。
    self._isLevelLogicStopped = false -- 发起切关前保持结算、掉落及传送门正常运行。
    self._playerDefeat:Init()
    self._eventRecord:Init(self._proxy, "XLevelScript9002")
    --事件注册
    self._audioPlayer:Init(1200)--默认是塞利卡
    --[TC/FC分句] 9002由客户端Present接管，关闭Logic分句播放，避免单机双响；其他关卡不受影响。
    self._audioPlayer:DisableLegacyChainCastCv()
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)                                       --事件注册：NPC死亡
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)                --事件注册：BUFF移除
    
    self._localPlayerDeathTimes = 0                                                      -- 初始化本端玩家死亡次数
    self._spawnPoint = {}                                                               --获取点位序号，初始化中获取
    self._isFinishFight = false                                                         --完成战斗的flag
    self._levelId = self._proxy:GetCurrentLevelId()                                     --当前关卡ID
    self._levelTime = 0 
    self._nextLevelId = XRelinkLevelSettlement.GetNextLevelId(self._proxy)
    self._levelSettlement:InitPortal(nil, self._playerDefeat)
    self._isReadyToEnd = false                                                                 --关卡时间初始化
    self._isPlayerWin = false                                                                   --结算结果
    self._hasPlayedBossDeathEffects = false                                                     --死亡特效和掉落表现整场只播放一次
    self._bossDropConfig = { -- 白龙死亡掉落预览确认参数，距离单位为米，时间单位为秒。
        Delay = 0.3, -- 死亡特效播放后延迟启动掉落。
        Duration = 5.2,
        DropPower = 0.2,
        DropRatio = 0.6,
        Direction = 0,
        AngleRange = 360,
        StartPoint = "HitCase1",
        MinDistance = 0.3,
        MaxDistance = 0.3,
        HoriSpeedMultiplier = 1.92, -- 原1.6，按巴拉德水平倍率变化乘1.2。
        VertSpeedMultiplier = 1.7 * (0.7 / 1.5), -- 原1.7，按巴拉德垂直倍率变化同比缩放，保留计算精度。
    }
    self._hasSettleLevel = false                                                                --是否已经上传过服务器结果了
    self._currentPhase = 0                                                              --当前阶段
    self._lastPhase = 0                                                                  --上一阶段
    self._playerNpcList = {}                                                            --玩家列表
    self._teleportedPlayerCount = 0 -- 公共Enter返回的累计出生传送人数。
    self.monster_UUID = 0 -- 初始化末尾生成白龙，不依赖玩家创建或出生传送。
    self:InitPlayerEntryTiming()
    self._playerNpcList = self._levelEntry:InitBornTeleport(
        self._playerNpcContainer, self._timer, self, self.TeleportBornPlayer
    )
    self._proxy:SetLevelMemoryInt(40001, 0)                                             --初始化关卡
    self.soloWinPlayerId = 0                                                --初始化一个人胜利条件的玩家id
    --拿到玩家列表和关卡编辑器中的所有点位
    XLog.Debug("玩家列表长度现在是"..#self._playerNpcList)
    for i = 1, 5 do
        self._spawnPoint[i] = self._proxy:GetSpot(i)    -- 获取编辑器点位：1～3为PB1～PB3，4为Center，5为BOSS出生点。
    end
    
    -- 初始化公共NPC
    local commonNpcId = 1200 --公共NPC
    local commonNpcCamp = ENpcCampType.Camp1
    local commonNpcBornPos = self._spawnPoint[5]
    local commonNpcBornRota = {x = 0, y = 180, z = 0}
    
    self._delayToLosedTime = 3
    self._levelEndTime = 99999               --临时记录游戏结束的时间(初始化一个超级大的时间)
    self._proxy:SetTeamWorkSkillActive(true,300,5)--团队极限技开启
    -----------------创建公共NPC--------------------------------------------------------------------------------------------
    self.commonNpc_UUID = self._proxy:GenerateNpc(commonNpcId, commonNpcCamp, commonNpcBornPos, commonNpcBornRota)
    self.playerDeadCountList = {}
    XLog.Debug("开启团队协作系统")
   
    ------------初始化配置----------------------------------------------------------------------------------------
    self:OnUpdatePhase(0) -- 配置和点位就绪后立即进入Show并召唤，起播另等客户端首帧通知。
end

-- 白龙使用公共Timeline流程且不创建中心特效；显式保留其他节奏参数，便于查看和覆写；Switch淡入及UI恢复时间由Entry自动计算。
function XLevelScript9002:InitPlayerEntryTiming()
    self._bossEntryOverrides = { -- 显式填写当前公共Timeline节奏，后续可在本关独立调整；时间单位为秒。
        bossPlayerEntryTime = 4.4, -- Normal接入玩家表现的延迟；同时作为Switch淡入及UI恢复时间的自动计算偏移。
        bossCameraStopDelay = 6, -- Normal/Switch共用镜头截止；nil或负数不提前停止，0立即停止，正数按秒数停止。
        Normal = {
            screenEffectId = 900101, -- 正常进入屏幕特效ID。
            screenEffectStartDelay = 0, -- 加载界面完全关闭后到屏幕特效起播的延迟。
            playerFadeDelay = 2, -- 从屏幕特效起播到第一名玩家开始淡入。
            secondPlayerFadeDelay = 0.2, -- 第一名到第二名开始淡入的间隔。
            thirdPlayerFadeDelay = 0.1, -- 第二名到第三名开始淡入的间隔。
            playerFadeDuration = 0.5, -- 每名玩家淡入持续时间。
            screenEndTime = 2.7, -- 从屏幕特效起播到移除屏幕特效。
            timelineStartTime = 3.2, -- 从屏幕特效起播到恢复UI，之后等待公共BossAIStartDelay开启AI。
        },
        Switch = { -- 淡入及UI恢复时间由Entry自动取bossPlayerEntryTime加Normal对应时间。
            screenEffectId = 900103, -- 切关进入屏幕特效ID。
            screenEffectStartDelay = 0, -- 加载界面完全关闭后到屏幕特效起播的延迟。
            secondPlayerFadeDelay = 0.2, -- 第一名到第二名开始淡入的间隔。
            thirdPlayerFadeDelay = 0.1, -- 第二名到第三名开始淡入的间隔。
            playerFadeDuration = 1, -- 每名玩家淡入持续时间。
            screenEndTime = 2.5, -- 从屏幕特效起播到移除屏幕特效。
        },
    }
    self._levelEntry:InitTimelineLogic(9002, self._bossEntryOverrides)
end

--region 关卡阶段管理
local Phase = {
    --关卡流程阶段提前声明
    Start = 0,--关卡开始:游戏内部分需要首先处理的事情，例如屏蔽UI和音乐调整之类的，接近初始化
    Show = 1,--怪物入场动画，
    Battle = 2,--战斗阶段，可以理解为主要游玩的阶段，不单单是战斗，包括一些演出转阶段。同时也是在这里进行判定战斗结算结果。
    LosedStart = 3,--失败流程开始
    LosedDelay = 4,--失败流程延迟时间段，用于做角色死亡表现
    LosedDialog = 5,--失败流程弹窗
    End = 10,       -- 完成关卡，按胜负和下一关配置执行切关或退出。
    WinPortal = 11  -- BOSS掉落开始后接入公共掉落等待、传送门及切关流程。
}

---@param dt number @ delta time
function XLevelScript9002:Update(dt) -- 先推进白龙演出及关卡阶段，Timeline成功起播后再按公共规则处理玩家出生传送。 先按未缩放时间累计玩家掉线时长，再执行原流程。 切关开始后停止更新，并在本帧切关后立即返回。
    if self._isLevelLogicStopped then return end
    self._playerDefeat:Update()
    self._timer:Update(dt)
    self._levelTime = self._levelTime + dt       --记录关卡已进行时间
    self._audioPlayer:Update(dt)
    self:OnUpdatePhase(dt)
    if self._isLevelLogicStopped then return end -- 本帧已发起切关，不再执行后续旧关逻辑。
    if self._levelEntry:HasStartedTimeline() then
        self:TeleportUpdate() -- 起播前不传送；起播后按公共规则检测、分配出生点并去重。
    end
end



function XLevelScript9002:InitPhase()
    --初始化关卡各个阶段的相关变量
end
function XLevelScript9002:SetPhase(phase)    --跳转关卡阶段
    
    if phase == self._currentPhase then
        return
    end
    self:OnExitPhase(self._currentPhase)
    self:OnEnterPhase(phase)
    self:OnPhaseChanged(self._currentPhase, phase)

    self._lastPhase = self._currentPhase
    self._currentPhase = phase
end
function XLevelScript9002:OnEnterPhase(phase) -- Show阶段等待白龙先行演出与玩家入场，胜利后等待死亡掉落延迟及完整播放再接入公共传送门流程。
    --进入一个关卡阶段时需要做的事情在这里实现（最好不要在这里跳转关卡阶段
    if phase == Phase.Show then    
         --一开始默认在Start，所以只有Show阶段开始才会有Enter流程
        XLog.Debug("进入Show阶段")
        self._proxy:SetLevelMemoryInt(40001, 1)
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
function XLevelScript9002:OnUpdatePhase(dt) -- 推进入场、战斗与结算阶段；战斗胜负仅按敌人击杀和玩家败北条件判断。
    --当前关卡阶段需要一直执行的逻辑在这里实现（一般在这里跳转关卡阶段
    if self._currentPhase == Phase.Start then
        self:SetPhase(Phase.Show)
        self:UpdateBossEntry(0) -- Start兜底先召唤，起播仍需客户端首帧通知，不依赖玩家传送。
    elseif self._currentPhase == Phase.Show then   
        self:UpdateBossEntry(dt)
    elseif self._currentPhase == Phase.Battle then
        ------正常胜负判断---------------
        self:CheckLevelEnd()                                                        --检测关卡结束
        if self._isFinishFight then                                                 --是否已经完成战斗的判断
            if self._isPlayerWin then
                XLog.Debug("战斗阶段准备进入胜利流程")
                self:SetPhase(Phase.WinPortal)                                      --BOSS掉落后进入公共结算流程
            elseif self._isPlayerWin == false then
                XLog.Debug("战斗阶段准备进入失败流程")
                self:SetPhase(Phase.LosedStart)                                     --失败流程
            end                                  
        end
    elseif self._currentPhase == Phase.LosedStart then
       
        if self._LosedStartFlag then 
            self:SetPhase(Phase.LosedDelay)
        end
    elseif self._currentPhase == Phase.LosedDelay then                                 --失败流程
        if (self._levelTime - self._levelEndTime) >= self._delayToLosedTime then
            self:SetPhase(Phase.End) 
        end
    elseif self._currentPhase == Phase.WinPortal then
        if self._levelSettlement:Update(dt) then
            self:SetPhase(Phase.End)
        end
    elseif self._currentPhase == Phase.End then
        self:LevelEnd(self._isPlayerWin)                                                  --完成关卡流程退出关卡
    end
end
function XLevelScript9002:OnExitPhase(phase)
    --退出一个关卡阶段时需要做的事情在这里实现（最好不要在这里跳转关卡阶段

end
function XLevelScript9002:OnPhaseChanged(lastPhase, nextPhase)
    --关卡阶段改变时需要执行的逻辑，一般用于通知外部
end
function XLevelScript9002:HandlePhaseEvent(eventType, eventArgs)
    --处理阶段相关的事件响应，一般在这里跳转关卡阶段

end

---@param eventType number
---@param eventArgs userdata 
function XLevelScript9002:HandleEvent(eventType, eventArgs) -- 转发服务端事件给玩家容器、统计和语音模块。 切关开始后忽略事件，不再转发给关卡模块。
    if self._isLevelLogicStopped then return end
    self._playerNpcContainer:HandleEvent(eventType, eventArgs)
    self._eventRecord:HandleEvent(eventType, eventArgs)
    self._audioPlayer:HandleEvent(eventType,eventArgs)
end

function XLevelScript9002:TeleportUpdate() -- 复用公共Enter出生规则，仅回填累计人数以保持关卡原有启动条件。
    self._teleportedPlayerCount = self._levelEntry:UpdateBornTeleport()
end

---@param spotIndex number @公共Enter按到达顺序分配的出生点序号，取值1～3。
function XLevelScript9002:TeleportBornPlayer(playerNpcId, spotIndex) -- 按1～3号PB点传送玩家并面向5号BOSS点，再初始化团队技；检测与去重统一交给公共Enter。
    local bornPosition = self._spawnPoint[spotIndex]
    self._proxy:SetNpcPosAndRot(
        playerNpcId, bornPosition, self:GetPlayerBornRotation(bornPosition, self._spawnPoint[5])
    ) -- 保持原有位置与朝向同步方式。
    self:InitialPlayerSet(playerNpcId)
end

function XLevelScript9002:GenerateBoss() -- 按关卡ID选择白龙难度，在5号BOSS点生成一次并面向1号PB1点，同步UUID后由Present执行关闭AI事件。
    if self.monster_UUID ~= 0 then return end

    local monsterIdByLevel = {
        [9002] = 8007,
        [9003] = 8008,
        [9004] = 8009,
        [9005] = 8010,
        [9006] = 8011,
        [9032] = 8015, -- Rank2
        [9034] = 8016, -- Rank3
        [9038] = 8017, -- Rank4
        [9040] = 8017, -- Rank5第二层
        [9043] = 8018, -- Rank5最后一层（Rank5.5）
    }
    local monsterId = monsterIdByLevel[self._levelId] or 8005
    self.monster_UUID = self._proxy:GenerateNpc(
        monsterId, ENpcCampType.Camp2, self._spawnPoint[5], self:GetPlayerBornRotation(self._spawnPoint[5], self._spawnPoint[1]), false
    )
    if not self.monster_UUID or self.monster_UUID == 0 then
        self.monster_UUID = 0
        XLog.Error("白龙入场：Timeline节点生成BOSS失败，关卡ID：" .. self._levelId)
        return
    end

    self._proxy:SetLevelMemoryInt(XRelinkLevelEntry.Boss[9002].npcMemoryKey, self.monster_UUID)
end

-- 保留白龙召唤与阶段接口，演出、玩家放行和AI延迟统一交给公共Entry。
function XLevelScript9002:UpdateBossEntry(dt)
    if self.monster_UUID == 0 then self:GenerateBoss() end
    self._levelEntry:UpdateTimelineLogic(dt, self.monster_UUID, self._playerNpcList,
        self._timer, self, self.OnEntryAIStarted, self.CanContinueEntry)
end

-- 公共入场AI许可完成后进入Battle，保持白龙原有开战节点。
function XLevelScript9002:OnEntryAIStarted()
    self:SetPhase(Phase.Battle)
end

-- 公共入场计时只在Show未结算期间有效。
function XLevelScript9002:CanContinueEntry()
    return self._currentPhase == Phase.Show and not self._isFinishFight
end

-- 按明确起点和目标点计算水平欧拉角，供玩家出生传送和BOSS出生朝向使用，避免读取尚未同步的实体位置。
function XLevelScript9002:GetPlayerBornRotation(position, targetPosition)
    local dx = targetPosition.x - position.x
    local dz = targetPosition.z - position.z
    return { x = 0, y = math.deg(math.atan(dx, dz)), z = 0 }
end

function XLevelScript9002:CheckPlayerRebornChance(uuid) -- 复用公共模块查询单人或装备复活机会，保留原接口。
    return XRelinkPlayerDefeat.CheckPlayerRebornChance(self._proxy, uuid)
end
function XLevelScript9002:CheckAllPlayerDead() -- 在线及累计掉线不超过15秒的玩家均参与生死和复活检查；超时且当前离线才忽略，全员无法继续战斗时判负。
    return XRelinkPlayerDefeat.CheckAllPlayersDefeated(self._proxy, self._playerDefeat)
end
function XLevelScript9002:IsSoloWin() --检查是否只有一个玩家存活，其他玩家都倒下时获得胜利
    local alivePlayer = #self._playerNpcList --暂定全员存活
    if #self._playerNpcList == 1 then --单人模式恒为false
        return false 
    else
        for i = 1,#self._playerNpcList do   
            if self._proxy:IsNpcDead(self._playerNpcList[i]) == true and 
                self._proxy:CheckNpcFullActionState(self._playerNpcList[i],ENpcAction.Revive,ENpcReviveSubState.Reviving) == false and 
                self:CheckPlayerRebornChance(self._playerNpcList[i]) == false   then
                alivePlayer = alivePlayer - 1 --死了一个
            else
                self.soloWinPlayerId = self._proxy:GetPlayerIdByNpc(self._playerNpcList[i])--记录SOLO胜利玩家的玩家id
            end
        end
        if alivePlayer == 1 then
            return true
        else 
            return false 
        end
    end
end

function XLevelScript9002:CheckLevelEnd() -- 检查胜负；胜利先结算本关，末关再结算整场；公共玩家败北条件成立时，先按当前关卡ID结算本关，再结算整场。
    ----胜利结算检测-----------------
    if not self._isFinishFight then
        if self.monster_UUID ~= 0 then
            if self._proxy:CheckNpc(self.monster_UUID) == true or self._proxy:CheckActorExist(self.monster_UUID) == true then
                if self._proxy:IsNpcDead(self.monster_UUID) then
                    if self:IsSoloWin() == true then
                        self._proxy:SetFightResultCustomData(self.soloWinPlayerId, 9002101,1)
                        XLog.Debug("队友全倒但一人胜利")
                    else
                        self._proxy:SetFightResultCustomData(self.soloWinPlayerId, 9002101,0)
                    end
                    for i = 1,#self._playerNpcList do 
                        self._proxy:ApplyMagic(self._playerNpcList[i],self._playerNpcList[i],9001021)--BOSS死了，全队上无敌BUFF
                    end
                    self._audioPlayer:PlayAudioFightWin()
                    self._isPlayerWin = true                             --玩家胜利传参修改
                    self._isFinishFight = true
                    self._proxy:SetLevelMemoryInt(133027,1)  --是否胜利黑板值传值
                    self._eventRecord:SetResultData(self._proxy)        --传值
                    XRelinkLevelSettlement.Settle(self._proxy, self._isPlayerWin, self._nextLevelId)
                    self:PlayBossDeathEffects() -- BOSS仍存在时施加死亡特效Magic，延迟0.3秒发起掉落表现。
                    XLog.Debug("检测到Monster死亡")
                    return
                end
            end
        end
        --失败结算检测
        if self:CheckAllPlayerDead() then
            self._isPlayerWin = false                               --玩家失败传参修改
            self._isFinishFight = true
            self._proxy:SetLevelMemoryInt(133027,0)  --是否胜利黑板值传值
            if self._proxy:CheckNpc(self.monster_UUID) == true then
                self:SetMonsterHasLostLife(self.monster_UUID)
                self._proxy:ApplyMagic(self.monster_UUID,self.monster_UUID,9001022)--玩家死了BOSS锁血
            end
            XLog.Debug("检测到所有玩家死亡")
            self._audioPlayer:PlayAudioFightLose()
            self._eventRecord:SetResultData(self._proxy)--传值
            XRelinkLevelSettlement.Settle(self._proxy, false, self._nextLevelId)          --后端结算通知API
            self._proxy:SetLevelMemoryInt(40001,100)                  --失败关闭所有UI
            return
        end
    end
end

function XLevelScript9002:PlayBossDeathEffects() -- 确认BOSS死亡时同时施加9002001和9002002死亡特效Magic，延迟0.3秒启动掉落，整场只执行一次。
    if self._hasPlayedBossDeathEffects or not self._isPlayerWin then return end
    self._hasPlayedBossDeathEffects = true

    if self._proxy:CheckNpc(self.monster_UUID) then
        self._proxy:ApplyMagic(self.monster_UUID, self.monster_UUID, 9002001, 1) -- 与死亡表现同时播放激光特效。
        self._proxy:ApplyMagic(self.monster_UUID, self.monster_UUID, 9002002, 1) -- 与死亡表现同时播放爆炸特效。
    end
    self._timer:Schedule(self._bossDropConfig.Delay, self, self.PlayBossDropEffect)
end

function XLevelScript9002:PlayBossDropEffect() -- 死亡延迟结束后按白龙配置播放5.2秒掉落，发射点持续跟随HitCase1骨骼。
    local config = self._bossDropConfig
    self._proxy:PlayDropEffect(
        self.monster_UUID, -- 掉落来源BOSS；实体已移除时由底层回退至缓存的BOSS位置。
        config.Duration, -- 持续5.2秒，最后一帧掉出剩余装备。
        config.DropPower, -- 0.2，前密后疏的节奏曲线。
        config.DropRatio, -- 前60%按节奏掉落，剩余40%末尾齐爆。
        config.Direction, -- 相对BOSS朝向的方向偏移。
        config.AngleRange, -- 向四周散落。
        config.StartPoint, -- 发射期间跟随BOSS的HitCase1骨骼位置。
        config.MinDistance, -- 实际出发点相对原点的最小距离0.3米。
        config.MaxDistance, -- 实际出发点相对原点的最大距离0.3米。
        config.HoriSpeedMultiplier, -- 水平初速度倍率1.92。
        config.VertSpeedMultiplier -- 垂直初速度倍率约0.793333。
    )
end

function XLevelScript9002:LevelEnd(isPlayerWin) -- 结算出口只执行一次；胜利且有下一关时继承三项数据切关，否则结束战斗。 保存继承数据后先停用旧关逻辑，再发起全队切关。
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
function XLevelScript9002:SetMonsterHasLostLife(monsterId)--传值怪物损失百分比血量，用于失败结算给部分经验值
    local _monsterLostLifePersent = 1.0
    _monsterLostLifePersent = 1 - ( self._proxy:GetNpcAttribValue(monsterId,ENpcAttrib.Life)/self._proxy:GetNpcAttribMaxValue(monsterId,ENpcAttrib.Life) )
    _monsterLostLifePersent = math.floor(_monsterLostLifePersent * 100 )
    self._proxy:SetLevelMemoryInt(133026,_monsterLostLifePersent)
    return true
end
function XLevelScript9002:InitialPlayerSet(npc, index) -- 登记本次到达玩家的事件记录与单人获胜ID；极限技次数由公共入关流程重置为1。
    -- 防止单机时，在self._playerNpcList未初始化情况下进行访问。
    self._playerNpcList = self._playerNpcContainer:GetPlayerNpcList()
    local playerNpcList = npc and { npc } or self._playerNpcList -- 只初始化本次到达的玩家
    for i = 1, #playerNpcList do
        local npcId = playerNpcList[i] -- uuid
        local playerId = self._proxy:GetPlayerIdByNpc(npcId)                        
        self._eventRecord:AddPlayerNpc(playerId, npcId)
        self.soloWinPlayerId = playerId  --初始化一下solo获胜的玩家
    end
end

function XLevelScript9002:Terminate() --脚本结束逻辑（脚本被卸载、Npc死亡、关卡结束......）
    self._audioPlayer:Terminate()
    self._eventRecord:Destory()
end

return XLevelScript9002
