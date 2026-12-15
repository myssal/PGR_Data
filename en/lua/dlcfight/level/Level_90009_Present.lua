--v4
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelUI = require("Level/Common/XRelinkLevelUI")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local EFightCVAction = require("Enum/XFightCVAction")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript90009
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
local XLevelScript90009 = XDlcScriptManager.RegLevelPresentScript(90009, "XLevelPresentScript90009")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local ActorTrigger = EWorldEvent.ActorTrigger
local EnterLevel = EWorldEvent.EnterLevel
local MasterControllerChanged = EWorldEvent.MasterControllerChanged
local LockTargetChanged = EWorldEvent.LockTargetChanged
local Warning = XLog.Warning
local Stage = FightAudioOperationControllerType.Stage
local ipairs = ipairs
local Debug = XLog.Debug
local format = string.format
local IsDebug = XMain.IsDebug
local tostring = tostring
local NpcController = EAudioLuaFuncSyncType.NpcController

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
local FORCE_LOCK_TYPE = 3
-- ELockTargetType.ForceLock；不覆盖其他机制的强制锁定。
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
-- 普通锁定接口只返回部位挂点名，按Part.tab中8053部位的DefaultBoneName识别。
local PART_LOCK_REDIRECT = {
    ChushouL = { BossPartId = 8053001, SideIndex = 1, BuffKind = 8054000, PartId = 8054001 },
    ChushouR = { BossPartId = 8053002, SideIndex = 2, BuffKind = 8055000, PartId = 8055001 },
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
    self._timer = Timer.New()
    self._levelUI = XRelinkLevelUI.New(proxy)
    self._enter = XRelinkLevelEntry.New(proxy, self._levelUI)
    self._spawnPoint = {}
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
-- 初始化
function XLevelScript90009:Init() -- 初始化客户端事件、点位和千子统一入场流程。
    self._enter:Init(XRelinkLevelEntry.Boss[90009], nil, true)
    self._hasPlayedWinSound = false -- 每名玩家仅在本端播放一次胜利结算音效。
    self._proxy:RegisterEvent(NpcAddBuff)
    self._proxy:RegisterEvent(NpcRemoveBuff)
    self._proxy:RegisterEvent(ActorTrigger) -- 事件注册：触发区碰撞
    self._proxy:RegisterEvent(EnterLevel)
    self._proxy:RegisterEvent(MasterControllerChanged) -- 各客户端响应主控切换提示。
    self:EnsurePartLockRedirectListener()
    self._masterChangeTipVersion = 0
    self._phaseBgmPlaying = 0 -- 尚未收到阶段BGM事件；同一状态不重复播放或停止。
    self._levelTime = 0
    self._initLosedStartPhase = false
    self._winStartPhaseUiOff = false
    self._deathZoneId = 1 -- 1为死区的PlacedID
    self._levelId = self._proxy:GetCurrentLevelId() -- 当前关卡ID
    for i = 1, 5 do
        local x, y, z = self._proxy:GetSpotOptimise(i)
        self._spawnPoint[i] = { x = x, y = y, z = z } -- 获取关卡编辑器中配置好的点，1为BOSS出生点，2为场地中心，3~5是玩家出生点
    end
end

-- 事件
---@param eventType number
---@param eventArgs table
function XLevelScript90009:HandleEvent(eventType, eventArgs) -- 进场表现由公共模块处理，出生位置和朝向统一由Logic同步；处理越界、Buff提示及BGM，主控切换提示4秒后关闭。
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
    if not self._partLockRedirectRegistered then
        self:EnsurePartLockRedirectListener()
    end -- 兼容战斗中热重载新增监听。
    self._timer:Update(dt)
    self._enter:Update(dt)
    self:TryPrepareBossRouletteLock()
    self._levelTime = self._levelTime + dt
    if not self._localPlayerNpc then
        return
    end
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
    self._proxy:UnregisterEvent(LockTargetChanged)
    self._partLockRedirectRegistered = false
    self._partLockRedirectNpcCache = false
    self._enter:Terminate()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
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
    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if not playerUUID or playerUUID <= 0 or not self._proxy:CheckActorExist(playerUUID) or self._proxy:IsNpcDead(playerUUID) then
        return
    end
    local lockType = self._proxy:GetCurLockTargetType()

    -- 读取实际锁定状态：部分锁定类型变更事件的CurTargetUID会是0，不能仅依赖事件参数。
    local targetUID, bossUUID = self._proxy:GetLockTarget()
    if not targetUID or targetUID == 0 or not bossUUID or bossUUID <= 0 or not self._proxy:CheckActorExist(bossUUID) or self._proxy:IsNpcDead(bossUUID) then
        return
    end
    local template = self._proxy:GetNpcTemplate(bossUUID)
    local sideNpcIds = template and SIDE_TENTACLE_NPC_IDS[template.Id]
    if not sideNpcIds then
        return
    end -- 只处理8053及其既有难度变体，不影响其他BOSS。
    local boneName = self._proxy:GetNpcLockPartBoneName(playerUUID)
    local stateKey = ""
    if IsDebug then
        stateKey = format("%d:%d:%s:%s", playerUUID, bossUUID, tostring(boneName), tostring(lockType))
    end
    if IsDebug and self._partLockRedirectLastState ~= stateKey then
        self._partLockRedirectLastState = stateKey
        Debug(format("[8053PartLockRedirect] 检查：玩家%d，本体NpcId%d/UUID%d，挂点%s，锁定类型%s", playerUUID, template.Id, bossUUID, tostring(boneName), tostring(lockType)))
    end
    if lockType == FORCE_LOCK_TYPE then
        return
    end
    local config = PART_LOCK_REDIRECT[boneName]
    if not config then
        return
    end
    local targetNpcId = sideNpcIds[config.SideIndex]
    local tentacleUUID = self:FindPartLockRedirectNpc(config, targetNpcId)
    if not tentacleUUID then
        -- 触手未生成或已死亡时保留原锁定；同一状态只报告一次，避免软锁事件刷屏。
        if IsDebug and self._partLockRedirectMissingState ~= stateKey then
            self._partLockRedirectMissingState = stateKey
            Warning(format("[8053PartLockRedirect] 无可用触手：本体NpcId%d，部位%d，触手NpcId%d，标记Buff%d", template.Id, config.BossPartId, targetNpcId, config.BuffKind))
        end
        return
    end
    self._partLockRedirectMissingState = false

    -- 切换本身会同步触发LockTargetChanged，防止重入；此处保留保护调用，异常时也必须解除标记。
    self._partLockRedirectBusy = true
    local ok, err = pcall(self._proxy.SetHardLockToPart, self._proxy, playerUUID, tentacleUUID, config.PartId)
    self._partLockRedirectBusy = false
    if not ok then
        XLog.Error(format("[8053PartLockRedirect] 切换锁定异常：玩家%d，触手%d，目标部位%d，原因=%s", playerUUID, tentacleUUID, config.PartId, tostring(err)))
        return
    end
    local _, currentNpcUUID = self._proxy:GetLockTarget()
    if currentNpcUUID == tentacleUUID then
        if IsDebug then
            Debug(format("[8053PartLockRedirect] 玩家%d：Boss%d部位%d -> 触手%d部位%d", playerUUID, bossUUID, config.BossPartId, tentacleUUID, config.PartId))
        end
    else
        if IsDebug then
            Warning(format("[8053PartLockRedirect] 未成功改锁：玩家%d，触手%d，目标部位%d", playerUUID, tentacleUUID, config.PartId))
        end
    end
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
