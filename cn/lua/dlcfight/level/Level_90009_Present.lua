--v7
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelUI = require("Level/Common/XRelinkLevelUI")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local XRelinkChainAudioPlayer = require("Tools/Audio/XRelinkChainAudioPlayer")
local EFightCVAction = require("Enum/XFightCVAction")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript90009
---@field _chainAudioPlayer XRelinkChainAudioPlayer
---@field _proxy StatusSyncFight.XFightScriptProxy
---@field _timer Level.Common.XTaskScheduler
---@field _levelUI XRelinkLevelUI
---@field _enter XRelinkLevelEntry
---@field _spawnPoint table<number, UnityEngine.Vector3>
---@field _masterChangeTipVersion number
---@field _levelTime number
---@field _initLosedStartPhase boolean
---@field _winStartPhaseUiOff boolean
---@field _deathZoneId number
---@field _levelId number
---@field _localPlayerNpc number|nil
---@field _localPlayerID number|nil
---@field _hasPlayedWinSound boolean
---@field _phaseValue number|nil
---@field _phaseBgmPlaying boolean|0
---@field _partLockRedirectNpcCache table<number, number>|false
---@field _partLockRedirectRegistered boolean|nil
---@field _partLockRedirectBusy boolean
---@field _partLockRedirectLastState string|nil
---@field _partLockRedirectMissingState string|false|nil
---@field _legacyBossPartSearchBlockUUID number
---@field _deadFightLockNextCheckTime number
---@field _deadFightOwnedLockUID number 本端水牢实际设置的强锁UID，清理时只撤销这一把锁。
---@field _bossCvHandledSequence number 本端最后处理的8053台词序号。
---@field _secondPhaseCvHandledSequence number 本端最后处理的8056台词序号。
local XLevelScript90009 = XDlcScriptManager.RegLevelPresentScript(90009, "XLevelPresentScript90009")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local ActorTrigger = EWorldEvent.ActorTrigger
local EnterLevel = EWorldEvent.EnterLevel
local MasterControllerChanged = EWorldEvent.MasterControllerChanged
local LockTargetChanged = EWorldEvent.LockTargetChanged
local Wrestle2Result = EWorldEvent.Wrestle2Result
local Success = EWrestle2Result.Success
local Warning = XLog.Warning
local Stage = FightAudioOperationControllerType.Stage
local ipairs = ipairs
local Debug = XLog.Debug
local format = string.format
local IsDebug = XMain.IsDebug
local tostring = tostring
local NpcController = EAudioLuaFuncSyncType.NpcController
local ScriptController = EAudioLuaFuncSyncType.ScriptController
local max = math.max

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 8053部位锁定重定向实验；关闭此开关即可恢复原锁定行为。
local PART_LOCK_REDIRECT_ENABLED = true
-- Lua临时兜底：独立轮盘操作按下时先改锁本体；不接管Focus的短按、长按取消或触屏滑动。
local BOSS_ROULETTE_FALLBACK_ENABLED = true
local PART_LOCK_ROULETTE_KEY = 112
-- ENpcOperationKey.PartLockRoulette；游戏操作编号，不是键盘键码。
local BOSS_NPC_MEMORY_KEY = 50001
-- Logic同步的本关BOSS运行时UUID。
local BOSS_BODY_PART_ID = 8053003
-- Root本体部位，不触发左右触手重定向。
local RANK_5_2_LEVEL_ID = 9039
local RANK_5_BOSS_NPC_ID = 8101
local LEGACY_BOSS_PART_ID = 100201
-- XSearchTargetManager的索敌UID低32位是配置部位ID，不读取可能指错的表现挂点。
local SEARCH_TARGET_PART_ID_MASK = 0xffffffff
local SOFT_LOCK_TYPE = 1
local HARD_LOCK_TYPE = 2
local FORCE_LOCK_TYPE = 3
-- ELockTargetType.ForceLock；不覆盖其他机制的强制锁定。
local NPC_CANNOT_LOCK_BUFF = 8053023
-- 8056在传送和生成触手之后提交；玩家键8056982为本轮强锁生效标记。
local DEAD_FIGHT_LOCK_BOSS_MEMORY_KEY = 8056981
local DEAD_FIGHT_LOCK_PLAYER_MEMORY_KEY = 8056982
local DEAD_FIGHT_LOCK_TENTACLE_1_MEMORY_KEY = 8056983
local DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_1_MEMORY_KEY = 8056984
local DEAD_FIGHT_LOCK_TENTACLE_2_MEMORY_KEY = 8056985
local DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_2_MEMORY_KEY = 8056986
local DEAD_FIGHT_BOSS_BODY_PART_ID = 8056001
local DEAD_FIGHT_TENTACLE_PART_ID = 8055001
local DEAD_FIGHT_LOCK_CHECK_INTERVAL = 0.1
-- 水牢中心Z=43.03，选人半径10；南北传送落点分别在Z=26.89/59.21。
local DEAD_FIGHT_INSIDE_MIN_Z = 33.03
local DEAD_FIGHT_INSIDE_MAX_Z = 53.03
-- 与角色脚本写入的两个关卡台词频道对应。
local BOSS_CV_CHANNEL = 8053800
local SECOND_PHASE_CV_CHANNEL = 8056800
local CHIKO_WRESTLE_ID = 2
local CHIKO_CV_KIND = 8056
local BIANKA_WRESTLE_NPC_ID = 1054
local BOSS_WRESTLE_REPLY_DELAY = 1.5
-- 沿用Level_90009_Logic的本体/左右触手配对；难度关的NpcId不同，但部位Id与8053共用。
local SIDE_TENTACLE_NPC_IDS = {
    [8053] = { 8054, 8055 },
    [8074] = { 8075, 8076 },
    [8083] = { 8084, 8085 },
    [8092] = { 8093, 8094 },
    [8101] = { 8102, 8103 },
    [8121] = { 8122, 8123 },
    [8127] = { 8128, 8129 },
}
-- 仅按实际部位ID把轮盘选中的左右触手部位转给独立触手NPC。
local PART_LOCK_REDIRECT = {
    [8053001] = { SideIndex = 1, BuffKind = 8054000, PartId = 8054001 },
    [8053002] = { SideIndex = 2, BuffKind = 8055000, PartId = 8055001 },
}
local UI_CONTROL = {
    ON = 100, -- 全开
    OFF = 10, -- 全关
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
-- 脚本构造函数
---@param proxy StatusSyncFight.XFightScriptProxy
function XLevelScript90009:Ctor(proxy) -- 创建关卡计时器、公共UI和统一入场流程实例。
    self._proxy = proxy
    self._chainAudioPlayer = XRelinkChainAudioPlayer.New(proxy)
    self._timer = Timer.New()
    self._levelUI = XRelinkLevelUI.New(proxy)
    self._enter = XRelinkLevelEntry.New(proxy, self._levelUI)
    self._spawnPoint = {}
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---正式联机端由服务器同步角力结果，客户端Present各播一次，不要求本端加载Logic或收到1000558。
---@param bossUUID number
---@param roleUUID number
---@param wrestleId number
---@param result number
---@return nil
function XLevelScript90009:OnWrestleEggResult(bossUUID, roleUUID, wrestleId, result)
    if wrestleId ~= CHIKO_WRESTLE_ID or result ~= Success then
        return
    end
    local template = self._proxy:GetNpcTemplate(roleUUID)
    if not template or template.Id ~= BIANKA_WRESTLE_NPC_ID then
        return
    end
    self._proxy:PlayNpcCVOptimise(roleUUID, BIANKA_WRESTLE_NPC_ID, EFightCVAction.WrestleSuccessChikoEgg, ScriptController)
    self._timer:Schedule(BOSS_WRESTLE_REPLY_DELAY, self, self.PlayWrestleEggReply, bossUUID)
    if IsDebug then
        Debug("[90009WrestleCV] Present播比安卡39，安排千子43，关卡=", self._levelId, " 比安卡UUID=", roleUUID, " 千子UUID=", bossUUID)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
-- 初始化
function XLevelScript90009:Init() -- 初始化客户端事件、点位和千子统一入场流程。
    self._chainAudioPlayer:Init() -- 公共播放器同时注册NpcAddBuff，关卡继续处理同一事件。
    self._enter:Init(XRelinkLevelEntry.Boss[90009], nil, true)
    self._hasPlayedWinSound = false -- 每名玩家仅在本端播放一次胜利结算音效。
    self._proxy:RegisterEvent(NpcRemoveBuff)
    self._proxy:RegisterEvent(ActorTrigger) -- 事件注册：触发区碰撞
    self._proxy:RegisterEvent(EnterLevel)
    self._proxy:RegisterEvent(MasterControllerChanged) -- 各客户端响应主控切换提示。
    self._proxy:RegisterEvent(Wrestle2Result)
    self:EnsurePartLockRedirectListener()
    self._masterChangeTipVersion = 0
    self._phaseBgmPlaying = 0 -- 尚未收到阶段BGM事件；同一状态不重复播放或停止。
    self._levelTime = 0
    self._deadFightLockNextCheckTime = 0
    self._deadFightOwnedLockUID = 0
    self._bossCvHandledSequence = 0
    self._secondPhaseCvHandledSequence = 0
    self._initLosedStartPhase = false
    self._winStartPhaseUiOff = false
    self._deathZoneId = 1 -- 1为死区的PlacedID
    self._levelId = self._proxy:GetCurrentLevelId() -- 当前关卡ID
    self._legacyBossPartSearchBlockUUID = self._legacyBossPartSearchBlockUUID or 0
    for i = 1, 5 do
        local x, y, z = self._proxy:GetSpotOptimise(i)
        self._spawnPoint[i] = { x = x, y = y, z = z } -- 获取关卡编辑器中配置好的点，1为BOSS出生点，2为场地中心，3~5是玩家出生点
    end
end

-- 事件
---@param eventType number
---@param eventArgs table
function XLevelScript90009:HandleEvent(eventType, eventArgs) -- 进场表现由公共模块处理，出生位置和朝向统一由Logic同步；处理越界、Buff提示及BGM，主控切换提示4秒后关闭。
    self._chainAudioPlayer:HandleEvent(eventType, eventArgs)
    if eventType == Wrestle2Result then
        self:OnWrestleEggResult(eventArgs.BossUUID, eventArgs.TRoleUUID, eventArgs.WrestleId, eventArgs.Result)
        return
    end
    if eventType == LockTargetChanged then
        self:TryRedirectBossPartLock()
        return
    end
    if eventType == MasterControllerChanged and eventArgs.LevelId == self._levelId then
        self._enter:HandleMasterControllerChanged()
        self._masterChangeTipVersion = self._masterChangeTipVersion + 1
        local tipVersion = self._masterChangeTipVersion
        self._proxy:ShowTip(90201, 5)
        self._timer:Schedule(4, self, self.CloseMasterChangeTip, tipVersion)
    end
    if eventType == EnterLevel then
        self._localPlayerNpc = self._enter:HandleEnterLevel()
        self._localPlayerID = self._proxy:GetPlayerIdByNpc(self._localPlayerNpc)
    end
    if eventType == ActorTrigger then
        if eventArgs.EnteredActorUUID == self._localPlayerNpc and eventArgs.TriggerState == 1 and eventArgs.HostSceneObjectPlaceId == self._deathZoneId then -- 玩家进入死区
            self._proxy:SetNpcPositionOptimise(eventArgs.EnteredActorUUID, self._spawnPoint[2].x, self._spawnPoint[2].y, self._spawnPoint[2].z, false)
            self._levelUI:ShowOutOfBoundsTip()
            if IsDebug then
                Warning("玩家出了地图边界，传送回出生点")
            end
        end
    elseif eventType == NpcAddBuff then
        if eventArgs.BuffTableId == 1000512 then
            self._levelUI:ShowBossStageInfo(false)
        elseif eventArgs.BuffTableId == 1000513 then
            self._levelUI:ShowBossStageInfo(true)
        elseif eventArgs.BuffTableId == 80560028 then -- 各端收到替换结算BOSS的同步Buff后停止BGM。
            if self._phaseBgmPlaying ~= false then
                self._phaseBgmPlaying = false
                self._proxy:PlayFightAudioBgm(Stage, 6209, 0, 0, 0, 0, 0.3, 0.3, true)
            end
        elseif eventArgs.BuffTableId == 80562901 then -- 各端收到切换BGM的同步Buff后播放，沿用0.3秒交叉淡化。
            if self._phaseBgmPlaying ~= true then
                self._phaseBgmPlaying = true
                self._proxy:PlayFightAudioBgm(Stage, 6208, 0, 0, 0, 0, 0.3, 0.3, true)
            end
        end
    end
end

-- 每帧执行
---@param dt number 本帧时长
function XLevelScript90009:Update(dt) -- 更新公共UI、统一入场流程和阶段表现，并在胜利时播放一次结算音效。
    self._chainAudioPlayer:Update(dt)
    if not self._partLockRedirectRegistered then
        self:EnsurePartLockRedirectListener()
    end -- 兼容战斗中热重载新增监听。
    self._timer:Update(dt)
    self._enter:Update(dt)
    if self._levelId == RANK_5_2_LEVEL_ID and not (self._legacyBossPartSearchBlockUUID and self._legacyBossPartSearchBlockUUID > 0) then
        self:BlockLegacyBossPartSearch()
    end
    self:TryPrepareBossRouletteLock()
    self._levelTime = self._levelTime + dt
    if self._levelTime >= (self._deadFightLockNextCheckTime or 0) then
        self._deadFightLockNextCheckTime = self._levelTime + DEAD_FIGHT_LOCK_CHECK_INTERVAL
        self:RefreshDeadFightForceLock()
    end
    if not self._localPlayerNpc then
        return
    end
    self:PollBossActionCv()
    if not self._hasPlayedWinSound and self._proxy:CheckLevelMemoryInt(133027) and self._proxy:GetLevelMemoryInt(133027) == 1 then
        self._hasPlayedWinSound = true
        self._proxy:PlaySound(7115) -- 沿用9025的胜利结算音效；各客户端根据同步结果自行播放。
    end
    if self._proxy:CheckLevelMemoryInt(40001) then
        self._phaseValue = self._proxy:GetLevelMemoryInt(40001) -- 获取40001值
        -- 入场动画与UI恢复统一由公共模块按EnterType及本关配置推进。
        if self._phaseValue == 7 and self._winStartPhaseUiOff == false then -- 胜利后统一只保留移动和跳跃。
            self:ShowWinUI()
        elseif self._phaseValue == 100 and self._initLosedStartPhase == false then -- 失败提示显示3秒后关闭。
            self:ShowLoseUI()
        end
    end
end

-- 脚本卸载时解除传送门施加的相机禁用，避免影响下一关。
function XLevelScript90009:Terminate()
    self._chainAudioPlayer:Terminate()
    self._proxy:UnregisterEvent(LockTargetChanged)
    self:ClearDeadFightForceLock()
    self:ClearLegacyBossPartSearchBlock()
    self._partLockRedirectRegistered = false
    self._partLockRedirectNpcCache = false
    self._enter:Terminate()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param bossUUID number
---@return nil
function XLevelScript90009:PlayWrestleEggReply(bossUUID)
    self._proxy:PlayNpcCVOptimise(bossUUID, CHIKO_CV_KIND, EFightCVAction.BossWrestleChikoBiankaEgg, ScriptController)
end

---本端按发布顺序播放单个Boss的台词；每个频道每帧最多一条，不因Boss换主控而重播。
---@param proxy StatusSyncFight.XFightScriptProxy
---@param channel number
---@param handledSequence number
---@return number
local function PollBossCvChannel(proxy, channel, handledSequence)
    if not proxy:CheckLevelMemoryInt(channel) then
        return handledSequence
    end
    local latestSequence = proxy:GetLevelMemoryInt(channel)
    local nextSequence = max((handledSequence or 0) + 1, latestSequence - 7)
    if nextSequence > latestSequence then
        return handledSequence
    end
    -- 与角色脚本写入的 8 槽、每槽 5 个整数对应。
    local slotKey = channel + 1 + (nextSequence - 1) % 8 * 5
    if not proxy:CheckLevelMemoryInt(slotKey) or proxy:GetLevelMemoryInt(slotKey) ~= nextSequence then
        return handledSequence
    end
    local ageMs = proxy:GetFightTime() * 1000 - proxy:GetLevelMemoryInt(slotKey + 4)
    if ageMs > 5000 then
        return nextSequence
    end
    local speakerNpcId = proxy:GetLevelMemoryInt(slotKey + 1)
    local speakerUUID = proxy:GetLevelMemoryInt(slotKey + 2)
    local actionId = proxy:GetLevelMemoryInt(slotKey + 3)
    if speakerUUID > 0 and not proxy:CheckActorExist(speakerUUID) then
        if ageMs < 350 then
            return handledSequence
        end
        speakerUUID = 0 -- 没有说话人实体时改用2D语音。
    end
    if speakerUUID == 0 then
        proxy:PlayLevelCVOptimise(speakerNpcId, actionId, ScriptController)
    end
    proxy:ShowCvTips(speakerNpcId, speakerUUID, actionId)
    return nextSequence
end

---@return nil
function XLevelScript90009:PollBossActionCv()
    self._bossCvHandledSequence = PollBossCvChannel(self._proxy, BOSS_CV_CHANNEL, self._bossCvHandledSequence)
    self._secondPhaseCvHandledSequence = PollBossCvChannel(self._proxy, SECOND_PHASE_CV_CHANNEL, self._secondPhaseCvHandledSequence)
end

---只清理由水牢表现设置、且目前仍是生效目标的强锁。
---@return nil
function XLevelScript90009:ClearDeadFightForceLock()
    local ownedUID = self._deadFightOwnedLockUID or 0
    if ownedUID == 0 then
        return
    end
    self._deadFightOwnedLockUID = 0
    local proxy = self._proxy
    local player = proxy.Level.CurrentNpc
    local lock = player and player.LockTargetComponent
    if lock and proxy:GetCurLockTargetType() == FORCE_LOCK_TYPE and proxy:GetLockTarget() == ownedUID then
        lock:CancelForceLockTarget()
    end
end

---各端只设置本端玩家的强锁；远端传送或触手对象未到齐时由下一次检查重试。
---@return nil
function XLevelScript90009:RefreshDeadFightForceLock()
    local proxy = self._proxy
    local insidePlayer = proxy:CheckLevelMemoryInt(DEAD_FIGHT_LOCK_PLAYER_MEMORY_KEY) and proxy:GetLevelMemoryInt(DEAD_FIGHT_LOCK_PLAYER_MEMORY_KEY) or 0
    if insidePlayer == 0 then
        self:ClearDeadFightForceLock()
        return
    end
    local playerUUID = proxy:GetLocalPlayerNpcId()
    if playerUUID <= 0 or not proxy:CheckActorExist(playerUUID) or proxy:IsNpcDead(playerUUID) then
        self:ClearDeadFightForceLock()
        return
    end
    local targetKey, partId = DEAD_FIGHT_LOCK_BOSS_MEMORY_KEY, DEAD_FIGHT_BOSS_BODY_PART_ID
    if playerUUID ~= insidePlayer then
        partId = DEAD_FIGHT_TENTACLE_PART_ID
        if proxy:CheckLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_1_MEMORY_KEY) and proxy:GetLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_1_MEMORY_KEY) == playerUUID then
            targetKey = DEAD_FIGHT_LOCK_TENTACLE_1_MEMORY_KEY
        elseif proxy:CheckLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_2_MEMORY_KEY) and proxy:GetLevelMemoryInt(DEAD_FIGHT_LOCK_OUTSIDE_PLAYER_2_MEMORY_KEY) == playerUUID then
            targetKey = DEAD_FIGHT_LOCK_TENTACLE_2_MEMORY_KEY
        else
            self:ClearDeadFightForceLock()
            return
        end
    end
    local targetUUID = proxy:CheckLevelMemoryInt(targetKey) and proxy:GetLevelMemoryInt(targetKey) or 0
    if targetUUID <= 0 or not proxy:CheckActorExist(targetUUID) or proxy:IsNpcDead(targetUUID) then
        self:ClearDeadFightForceLock()
        return
    end
    local _, lockedUUID = proxy:GetLockTarget()
    local hasForceLock = proxy:GetCurLockTargetType() == FORCE_LOCK_TYPE
    if hasForceLock and lockedUUID == targetUUID then
        return
    end
    if partId == DEAD_FIGHT_TENTACLE_PART_ID then
        local _, _, z = proxy:GetNpcPositionOptimise(playerUUID)
        if z >= DEAD_FIGHT_INSIDE_MIN_Z and z <= DEAD_FIGHT_INSIDE_MAX_Z then
            return
        end
    elseif (self._deadFightOwnedLockUID or 0) == 0 then
        -- 传送请求在远端生效；只在首次上锁前确认队友已移出，单人直接通过。
        for _, otherUUID in ipairs(proxy:GetPlayerNpcList()) do
            if otherUUID ~= playerUUID and proxy:CheckActorExist(otherUUID) and not proxy:IsNpcDead(otherUUID) and not proxy:CheckNpcIsDisconnect(otherUUID) then
                local _, _, z = proxy:GetNpcPositionOptimise(otherUUID)
                if z >= DEAD_FIGHT_INSIDE_MIN_Z and z <= DEAD_FIGHT_INSIDE_MAX_Z then
                    return
                end
            end
        end
    end
    local player = proxy.Level.CurrentNpc
    if not player or not player.LockTargetComponent then
        return
    end
    local lock = player.LockTargetComponent
    if hasForceLock then
        lock:CancelForceLockTarget()
    end
    lock:SetForceLockToPart(targetUUID, partId)
    local newLockUID, newLockedUUID = proxy:GetLockTarget()
    if newLockedUUID == targetUUID and proxy:GetCurLockTargetType() == FORCE_LOCK_TYPE then
        self._deadFightOwnedLockUID = newLockUID
    end
end

---9039只屏蔽本体的旧索敌部位；保留Root及独立触手，不关闭碰撞或部位。
---@return nil
function XLevelScript90009:BlockLegacyBossPartSearch()
    local proxy = self._proxy
    if not proxy:CheckLevelMemoryInt(BOSS_NPC_MEMORY_KEY) then
        return
    end
    local bossUUID = proxy:GetLevelMemoryInt(BOSS_NPC_MEMORY_KEY)
    if bossUUID <= 0 then
        return
    end
    local level = proxy.Level
    local exists, boss = level:TryGetActor(bossUUID)
    if not exists or boss.Template.Id ~= RANK_5_BOSS_NPC_ID or boss.IsDead then
        return
    end
    local manager = level.Fight.SearchTargetManager
    local targets = manager.BeSearchTargetList
    for index = 0, targets.Count - 1 do
        local target = targets[index]
        if target.BelongingUUID == bossUUID and target.UID & SEARCH_TARGET_PART_ID_MASK == BOSS_BODY_PART_ID then
            -- Root入表后再处理；热重载时先把已有旧部位锁移到Root，避免被动失锁。
            self._legacyBossPartSearchBlockUUID = bossUUID
            self:TryRedirectBossPartLock()
            manager:BlockTargetSearchByNpcAndPartId(boss, 0, true)
            manager:BlockTargetSearchByNpcAndPartId(boss, LEGACY_BOSS_PART_ID, true)
            return
        end
    end
end

---仅撤销此关卡脚本在本端增加的一层屏蔽。
---@return nil
function XLevelScript90009:ClearLegacyBossPartSearchBlock()
    local bossUUID = self._legacyBossPartSearchBlockUUID or 0
    if bossUUID <= 0 then
        return
    end
    self._legacyBossPartSearchBlockUUID = 0
    local level = self._proxy.Level
    local exists, boss = level:TryGetActor(bossUUID)
    if exists then
        local manager = level.Fight.SearchTargetManager
        manager:BlockTargetSearchByNpcAndPartId(boss, 0, false)
        manager:BlockTargetSearchByNpcAndPartId(boss, LEGACY_BOSS_PART_ID, false)
    end
end

---按原8053脚本的左右触手标记寻找实体；缓存失效时才重新查找，不逐帧扫描。
---@param proxy StatusSyncFight.XFightScriptProxy
---@param uuid number|nil
---@param targetNpcId number
---@param buffKind number
---@return boolean
local function IsPartLockTargetValid(proxy, uuid, targetNpcId, buffKind)
    if not uuid or uuid <= 0 or not proxy:CheckActorExist(uuid) or proxy:IsNpcDead(uuid) then
        return false
    end
    local template = proxy:GetNpcTemplate(uuid)
    return template ~= nil and template.Id == targetNpcId and proxy:CheckBuffByKind(uuid, buffKind)
end

---@param config table
---@param targetNpcId number
---@return number|nil
function XLevelScript90009:FindPartLockRedirectNpc(config, targetNpcId)
    local cachedUUID = self._partLockRedirectNpcCache[targetNpcId]
    if IsPartLockTargetValid(self._proxy, cachedUUID, targetNpcId, config.BuffKind) then
        return cachedUUID
    end
    self._partLockRedirectNpcCache[targetNpcId] = nil
    for _, uuid in ipairs(self._proxy:GetNpcList()) do
        if IsPartLockTargetValid(self._proxy, uuid, targetNpcId, config.BuffKind) then
            self._partLockRedirectNpcCache[targetNpcId] = uuid
            return uuid
        end
    end
end

---初始化/战斗中热重载后只注册一次；不轮询玩家锁定或扫描NPC。
function XLevelScript90009:EnsurePartLockRedirectListener()
    if not PART_LOCK_REDIRECT_ENABLED or self._partLockRedirectRegistered then
        return
    end
    self._partLockRedirectNpcCache = self._partLockRedirectNpcCache or {}
    self._partLockRedirectBusy = false
    self._proxy:RegisterEvent(LockTargetChanged)
    self._partLockRedirectRegistered = true
    if IsDebug then
        Debug(format("[8053PartLockRedirect] 监听已开启，关卡%d（含8053难度变体）", self._proxy:GetCurrentLevelId()))
    end
end

---只处理本端玩家，其他客户端各自执行；不依赖怪物控制权，不改变仇恨。
function XLevelScript90009:TryRedirectBossPartLock()
    if not PART_LOCK_REDIRECT_ENABLED or self._partLockRedirectBusy then
        return
    end
    local proxy = self._proxy
    local lockType = proxy:GetCurLockTargetType()
    if lockType ~= SOFT_LOCK_TYPE and lockType ~= HARD_LOCK_TYPE then
        return
    end
    -- 读取实际锁定状态：部分锁定类型变更事件的CurTargetUID会是0，不能仅依赖事件参数。
    local targetUID, bossUUID = proxy:GetLockTarget()
    if not targetUID or targetUID == 0 or not bossUUID or bossUUID <= 0 or not proxy:CheckActorExist(bossUUID) or proxy:IsNpcDead(bossUUID) then
        return
    end
    local template = proxy:GetNpcTemplate(bossUUID)
    local sideNpcIds = template and SIDE_TENTACLE_NPC_IDS[template.Id]
    if not sideNpcIds then
        return
    end
    local bossPartId = targetUID & SEARCH_TARGET_PART_ID_MASK
    local config = PART_LOCK_REDIRECT[bossPartId]
    local fixLegacyPart = self._levelId == RANK_5_2_LEVEL_ID and template.Id == RANK_5_BOSS_NPC_ID and (bossPartId == 0 or bossPartId == LEGACY_BOSS_PART_ID)
    if not config and not fixLegacyPart or proxy:CheckBuffByKind(bossUUID, NPC_CANNOT_LOCK_BUFF) then
        return
    end
    local playerUUID = proxy:GetLocalPlayerNpcId()
    if not playerUUID or playerUUID <= 0 or not proxy:CheckActorExist(playerUUID) or proxy:IsNpcDead(playerUUID) then
        return
    end
    local stateKey = ""
    if IsDebug then
        stateKey = format("%d:%d:%d:%d", playerUUID, bossUUID, bossPartId, lockType)
    end
    if IsDebug and self._partLockRedirectLastState ~= stateKey then
        self._partLockRedirectLastState = stateKey
        Debug(format("[8053PartLockRedirect] 玩家%d，本体NpcId%d/UUID%d，部位%d，锁定类型%d", playerUUID, template.Id, bossUUID, bossPartId, lockType))
    end
    local newUUID = bossUUID
    local newPartId = BOSS_BODY_PART_ID
    if config then
        local targetNpcId = sideNpcIds[config.SideIndex]
        local tentacleUUID = self:FindPartLockRedirectNpc(config, targetNpcId)
        if tentacleUUID and not proxy:CheckBuffByKind(tentacleUUID, NPC_CANNOT_LOCK_BUFF) then
            newUUID = tentacleUUID
            newPartId = config.PartId
        elseif self._levelId ~= RANK_5_2_LEVEL_ID then
            -- 其他难度保留触手不可用时的原行为。
            if IsDebug and self._partLockRedirectMissingState ~= stateKey then
                self._partLockRedirectMissingState = stateKey
                Warning(format("[8053PartLockRedirect] 无可用触手：本体NpcId%d，部位%d，触手NpcId%d，标记Buff%d", template.Id, bossPartId, targetNpcId, config.BuffKind))
            end
            return
        end
    end
    self._partLockRedirectMissingState = false

    -- 改锁同步触发LockTargetChanged；保留原来的软锁或硬锁，不抢其他机制的强制锁。
    self._partLockRedirectBusy = true
    if lockType == HARD_LOCK_TYPE then
        proxy:SetHardLockToPart(playerUUID, newUUID, newPartId)
    else
        proxy:SetSoftLockToPart(playerUUID, newUUID, newPartId)
    end
    self._partLockRedirectBusy = false
end

---只在独立轮盘操作Down时查询目标，不逐帧扫描；后续开盘/选部位仍由原UI处理。
function XLevelScript90009:TryPrepareBossRouletteLock()
    if not BOSS_ROULETTE_FALLBACK_ENABLED or self._partLockRedirectBusy or not self._proxy:IsKeyDown(PART_LOCK_ROULETTE_KEY) then
        return
    end
    -- 不在入场、胜负结算期间改锁；200是仍在战斗中的剩余时间提示阶段。
    if not self._proxy:CheckLevelMemoryInt(40001) then
        return
    end
    local phase = self._proxy:GetLevelMemoryInt(40001)
    if phase ~= 2 and phase ~= 200 then
        return
    end
    if self._proxy:CheckLevelMemoryInt(133027) and self._proxy:GetLevelMemoryInt(133027) == 1 then
        return
    end

    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if not playerUUID or playerUUID <= 0 or not self._proxy:CheckActorExist(playerUUID) or self._proxy:IsNpcDead(playerUUID) then
        return
    end
    if self._proxy:GetCurLockTargetType() == FORCE_LOCK_TYPE then
        return
    end
    local targetUID, targetUUID = self._proxy:GetLockTarget()
    if not targetUID or targetUID == 0 or not targetUUID or targetUUID <= 0 or not self._proxy:CheckActorExist(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
        return
    end
    local targetTemplate = self._proxy:GetNpcTemplate(targetUUID)
    if not targetTemplate or SIDE_TENTACLE_NPC_IDS[targetTemplate.Id] then
        return
    end
    -- 本关提供部位轮盘的是8053系列本体；锁定独立触手/小怪时切回本体。
    -- 用Logic的同步UUID，不在按键时搜索其他BOSS，也不根据仇恨列表猜测目标。
    if not self._proxy:CheckLevelMemoryInt(BOSS_NPC_MEMORY_KEY) then
        return
    end
    local bossUUID = self._proxy:GetLevelMemoryInt(BOSS_NPC_MEMORY_KEY)
    if not bossUUID or bossUUID <= 0 or not self._proxy:CheckActorExist(bossUUID) or self._proxy:IsNpcDead(bossUUID) then
        return
    end
    local bossTemplate = self._proxy:GetNpcTemplate(bossUUID)
    if not bossTemplate or not SIDE_TENTACLE_NPC_IDS[bossTemplate.Id] then
        return
    end

    -- 改锁异常时也要解除忙碌标记，避免后续改锁入口持续被拦截。
    self._partLockRedirectBusy = true
    local ok, err = pcall(self._proxy.SetHardLockToPart, self._proxy, playerUUID, bossUUID, BOSS_BODY_PART_ID)
    self._partLockRedirectBusy = false
    if not ok then
        XLog.Error(format("[8053BossRouletteFallback] 改锁异常：玩家%d，本体%d，目标部位%d，原因=%s", playerUUID, bossUUID, BOSS_BODY_PART_ID, tostring(err)))
        return
    end
    local _, currentNpcUUID = self._proxy:GetLockTarget()
    if currentNpcUUID == bossUUID then
        if IsDebug then
            Debug(format("[8053BossRouletteFallback] 玩家%d：目标%d -> 本体%d部位%d，等待原轮盘开盘", playerUUID, targetUUID, bossUUID, BOSS_BODY_PART_ID))
        end
    else
        if IsDebug then
            Warning(format("[8053BossRouletteFallback] 未成功改锁：玩家%d，本体%d，目标部位%d", playerUUID, bossUUID, BOSS_BODY_PART_ID))
        end
    end
end

---@param switchType number
function XLevelScript90009:ControlLevelUI(switchType) -- 保留原开关参数，UI列表和操作状态统一交给公共模块。
    if switchType == UI_CONTROL.OFF then
        self._levelUI:ControlLevelUI(false)
    elseif switchType == UI_CONTROL.ON then
        self._levelUI:ControlLevelUI(true)
    end
end

-- 胜利传送阶段显示公共胜利UI并播放角色语音；结算音效统一由Update监听胜利结果播放。
function XLevelScript90009:ShowWinUI()
    if not self._levelUI:ShowWinUI() then
        return
    end
    self._winStartPhaseUiOff = true
    self._timer:Schedule(1, self, self.PlayWinCV)
end

-- 失败时由公共UI关闭操作和复活面板，显示失败提示并在3秒后关闭。
function XLevelScript90009:ShowLoseUI()
    if self._levelUI:ShowLoseUI() then
        self._initLosedStartPhase = true
    end
end

-- 只关闭本次提示，避免旧计时提前关闭后一次提示。
---@param tipVersion number
function XLevelScript90009:CloseMasterChangeTip(tipVersion)
    if self._masterChangeTipVersion == tipVersion then
        self._proxy:CloseTip(90201)
    end
end

function XLevelScript90009:PlayWinCV()
    if self._initLosedStartPhase then
        return
    end
    self._proxy:PlayNpcCVOptimise(self._localPlayerNpc, 0, EFightCVAction.NotifyEnemyDead, NpcController)
end

return XLevelScript90009
