--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelUI = require("Level/Common/XRelinkLevelUI")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local EFightCVAction = require("Enum/XFightCVAction")
local XRelinkChainAudioPlayer = require("Tools/Audio/XRelinkChainAudioPlayer")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript90011
---@field _chainAudioPlayer XRelinkChainAudioPlayer
---@field _proxy StatusSyncFight.XFightScriptProxy
---@field _timer Level.Common.XTaskScheduler
---@field _levelUI XRelinkLevelUI
---@field _enter XRelinkLevelEntry
---@field _spawnPoint table<number, UnityEngine.Vector3>
---@field _masterChangeTipVersion number
---@field _levelTime number
---@field _initLosedStartPhase boolean
---@field _deathZoneId number
---@field _levelId number
---@field _localPlayerNpc number|nil
---@field _localPlayerID number|nil
---@field _hasPlayedWinSound boolean
---@field _phaseValue number|nil
---@field _bossCvHandledSequence number 本端最后处理的8112台词序号。
local XLevelScript90011 = XDlcScriptManager.RegLevelPresentScript(90011, "XLevelPresentScript90011")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local ActorTrigger = EWorldEvent.ActorTrigger
local EnterLevel = EWorldEvent.EnterLevel
local MasterControllerChanged = EWorldEvent.MasterControllerChanged
local Warning = XLog.Warning
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PLAYER_BORN_SPOT_NAMES = { "P1", "P2", "P3" }
local SPOT_IDS = { 100001, 100002, 100003, 100004, 100005 }
local UI_CONTROL = {
    ON = 100, -- 全开
    OFF = 10, -- 全关
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
-- 脚本构造函数
---@param proxy StatusSyncFight.XFightScriptProxy
function XLevelScript90011:Ctor(proxy) -- 创建关卡计时器、公共UI和统一入场流程实例。
    self._proxy = proxy
    self._chainAudioPlayer = XRelinkChainAudioPlayer.New(proxy)
    self._timer = Timer.New()
    self._levelUI = XRelinkLevelUI.New(proxy)
    self._enter = XRelinkLevelEntry.New(proxy, self._levelUI)
    self._spawnPoint = {}
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
-- 初始化
function XLevelScript90011:Init() -- 初始化客户端事件和与千子一致的巴拉德Timeline入场流程，将P1～P3映射为出生点。
    self._chainAudioPlayer:Init()
    self._enter:Init(XRelinkLevelEntry.Boss[90011], PLAYER_BORN_SPOT_NAMES, true) -- 本关出生点名称与其他关卡的PB1～PB3不同。
    self._hasPlayedWinSound = false -- 每名玩家仅在本端播放一次胜利结算音效。
    self._bossCvHandledSequence = 0
    self._proxy:RegisterEvent(NpcRemoveBuff)
    self._proxy:RegisterEvent(ActorTrigger) -- 事件注册：触发区碰撞
    self._proxy:RegisterEvent(EnterLevel)
    self._proxy:RegisterEvent(MasterControllerChanged) -- 各客户端响应主控切换提示。
    self._masterChangeTipVersion = 0
    self._levelTime = 0
    self._initLosedStartPhase = false
    self._deathZoneId = 1 -- 1为死区的PlacedID
    self._levelId = self._proxy:GetCurrentLevelId() -- 当前关卡ID
    for i = 1, 5 do
        local x, y, z = self._proxy:GetSpotOptimise(SPOT_IDS[i])
        self._spawnPoint[i] = { x = x, y = y, z = z } -- 获取关卡编辑器中配置好的点，1为BOSS出生点，2为场地中心，3~5是玩家出生点
    end
end

-- 事件
---@param eventType number
---@param eventArgs table
function XLevelScript90011:HandleEvent(eventType, eventArgs) -- 公共Entry处理本端Timeline入场，出生朝向由Logic传送同步；保留越界、Buff提示及主控切换提示。
    self._chainAudioPlayer:HandleEvent(eventType, eventArgs)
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
    elseif eventType == ActorTrigger then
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
        end
    end
end

local function PollBossCvChannel(proxy, channel, handledSequence)
    if not proxy:CheckLevelMemoryInt(channel) then
        return handledSequence
    end
    local latestSequence = proxy:GetLevelMemoryInt(channel)
    local nextSequence = math.max((handledSequence or 0) + 1, latestSequence - 7)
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
        proxy:PlayLevelCVOptimise(speakerNpcId, actionId, EAudioLuaFuncSyncType.ScriptController)
    end
    proxy:ShowCvTips(speakerNpcId, speakerUUID, actionId)
    return nextSequence
end

-- 每帧执行
---@param dt number 本帧时长
function XLevelScript90011:Update(dt) -- 更新公共UI、统一入场流程，并处理胜利音效、角色CV与结算表现。
    self._chainAudioPlayer:Update(dt)
    self._timer:Update(dt)
    self._enter:Update(dt)
    self._levelTime = self._levelTime + dt
    if not self._localPlayerNpc then
        return
    end
    self._bossCvHandledSequence = PollBossCvChannel(self._proxy, 8112800, self._bossCvHandledSequence)
    if not self._hasPlayedWinSound and self._proxy:CheckLevelMemoryInt(133027) and self._proxy:GetLevelMemoryInt(133027) == 1 then
        self._hasPlayedWinSound = true
        self._proxy:PlaySound(7115) -- 沿用9025的胜利结算音效；各客户端根据同步结果自行播放。
    end
    if self._proxy:CheckLevelMemoryInt(40001) then
        self._phaseValue = self._proxy:GetLevelMemoryInt(40001) -- 获取40001值
        -- 入场动画与UI恢复统一由公共模块按EnterType及本关配置推进。
        if self._phaseValue == 7 then -- 公共模块防重复显示，并在传送充能结束后保持输入锁定。
            self:ShowWinUI()
        elseif self._phaseValue == 100 and self._initLosedStartPhase == false then -- 失败提示显示3秒后关闭。
            self:ShowLoseUI()
        end
    end
end

-- 脚本卸载时解除传送门施加的相机禁用，避免影响下一关。
function XLevelScript90011:Terminate()
    self._chainAudioPlayer:Terminate()
    self._enter:Terminate()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param switchType number
function XLevelScript90011:ControlLevelUI(switchType) -- 保留原开关参数，UI列表和操作状态统一交给公共模块。
    if switchType == UI_CONTROL.OFF then
        self._levelUI:ControlLevelUI(false)
    elseif switchType == UI_CONTROL.ON then
        self._levelUI:ControlLevelUI(true)
    end
end

-- 胜利传送阶段首次显示公共胜利UI后，延迟1秒播放角色CV；结算音效继续由Update监听胜利结果播放。
function XLevelScript90011:ShowWinUI()
    if not self._levelUI:ShowWinUI() then
        return
    end
    self._timer:Schedule(1, self, self.PlayWinCV)
end

-- 失败时由公共UI关闭操作和复活面板，显示失败提示并在3秒后关闭。
function XLevelScript90011:ShowLoseUI()
    if self._levelUI:ShowLoseUI() then
        self._initLosedStartPhase = true
    end
end

-- 只关闭本次提示，避免旧计时提前关闭后一次提示。
---@param tipVersion number
function XLevelScript90011:CloseMasterChangeTip(tipVersion)
    if self._masterChangeTipVersion == tipVersion then
        self._proxy:CloseTip(90201)
    end
end

-- 在本端播放当前角色的胜利语音，已进入失败表现时跳过。
function XLevelScript90011:PlayWinCV()
    if self._initLosedStartPhase then
        return
    end
    self._proxy:PlayNpcCVOptimise(self._localPlayerNpc, 0, EFightCVAction.NotifyEnemyDead, EAudioLuaFuncSyncType.NpcController)
end

return XLevelScript90011
