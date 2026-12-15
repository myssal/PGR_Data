--v7
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Timer = require("Level/Common/XTaskScheduler")
local XRelinkLevelUI = require("Level/Common/XRelinkLevelUI")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local EFightCVAction = require("Enum/XFightCVAction")
local XRelinkChainAudioPlayer = require("Tools/Audio/XRelinkChainAudioPlayer")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript9002
---@field _proxy StatusSyncFight.XFightScriptProxy
---@field _timer Level.Common.XTaskScheduler
---@field _levelUI XRelinkLevelUI
---@field _enter XRelinkLevelEntry
---@field _chainAudioPlayer XRelinkChainAudioPlayer
---@field _spawnPoint table<number, UnityEngine.Vector3>
---@field _masterChangeTipVersion number
---@field _levelTime number
---@field _initLosedStartPhase boolean
---@field _winStartPhaseUiOff boolean
---@field _deathZoneId number
---@field _levelId number
---@field _localPlayerNpc number|nil
---@field _localPlayerID number|nil
---@field _haruCore number|nil
local XLevelScript9002 = XDlcScriptManager.RegLevelPresentScript(9002, "XLevelPresentScript9002")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local ActorTrigger = EWorldEvent.ActorTrigger
local EnterLevel = EWorldEvent.EnterLevel
local MasterControllerChanged = EWorldEvent.MasterControllerChanged
local NpcController = EAudioLuaFuncSyncType.NpcController

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local UI_CONTROL = {
    ON = 100, --全开
    OFF = 10, --全关
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
-- 脚本构造函数
---@param proxy StatusSyncFight.XFightScriptProxy
function XLevelScript9002:Ctor(proxy) -- 创建关卡计时器、公共UI和统一入场流程实例。
    self._proxy = proxy
    self._timer = Timer.New()
    self._levelUI = XRelinkLevelUI.New(proxy)
    self._enter = XRelinkLevelEntry.New(proxy, self._levelUI)
    self._chainAudioPlayer = XRelinkChainAudioPlayer.New(proxy)
    self._spawnPoint = {}
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
-- 初始化
function XLevelScript9002:Init() -- 初始化公共Timeline入场、事件与点位；白龙AI状态在公共Present入场中响应。
    self._enter:Init(XRelinkLevelEntry.Boss[9002], nil, true)
    self._chainAudioPlayer:Init()
    self._proxy:RegisterEvent(NpcAddBuff)
    self._proxy:RegisterEvent(NpcRemoveBuff)
    self._proxy:RegisterEvent(ActorTrigger) --事件注册：触发区碰撞
    self._proxy:RegisterEvent(EnterLevel)
    self._proxy:RegisterEvent(MasterControllerChanged) -- 各客户端响应主控切换提示。
    self._masterChangeTipVersion = 0
    self._levelTime = 0
    self._initLosedStartPhase = false
    self._winStartPhaseUiOff = false
    self._deathZoneId = 1 -- 1为死区的PlacedID
    self._levelId = self._proxy:GetCurrentLevelId() --当前关卡ID
    for i = 1, 5 do
        local x, y, z = self._proxy:GetSpotOptimise(i)
        self._spawnPoint[i] = { x = x, y = y, z = z } -- 获取编辑器点位：1～3为PB1～PB3，4为Center，5为BOSS出生点。
    end
end

-- 事件
---@param eventType number
---@param eventArgs table
function XLevelScript9002:HandleEvent(eventType, eventArgs) -- 处理入场、越界及提示；已进入Battle及后续阶段跳过入场，主控切换后的AI响应遵守角力保护。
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
        if self._localPlayerNpc ~= 0 then
            self._localPlayerID = self._proxy:GetPlayerIdByNpc(self._localPlayerNpc)
        end
    end
    if eventType == ActorTrigger then
        if eventArgs.HostSceneObjectPlaceId == self._deathZoneId and eventArgs.TriggerState == 1 then
            if eventArgs.EnteredActorUUID == self._proxy:GetLocalPlayerNpcId() then ----是本端玩家就会重置并提示
                self._proxy:SetNpcPositionOptimise(eventArgs.EnteredActorUUID, self._spawnPoint[4].x, self._spawnPoint[4].y, self._spawnPoint[4].z, false)
                self._levelUI:ShowOutOfBoundsTip()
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

-- 每帧执行
---@param dt number 本帧时长
function XLevelScript9002:Update(dt) -- 公共Entry推进白龙演出、镜头截止及玩家入场，并处理胜利与失败表现。
    self._timer:Update(dt)
    self._enter:Update(dt)
    self._chainAudioPlayer:Update(dt)
    self._levelTime = self._levelTime + dt
    if not self._localPlayerNpc then
        return
    end
    if self._proxy:CheckLevelMemoryInt(40001) then
        self._haruCore = self._proxy:GetLevelMemoryInt(40001)
        -- 入场动画与UI恢复统一由公共模块按EnterType及本关配置推进。
        if self._haruCore == 7 and self._winStartPhaseUiOff == false then -- 胜利后统一只保留移动和跳跃。
            self:ShowWinUI()
        elseif self._haruCore == 100 and self._initLosedStartPhase == false then -- 失败提示显示3秒后关闭。
            self:ShowLoseUI()
        end
    end
end

-- 脚本卸载时解除传送门施加的相机禁用，避免影响下一关。
function XLevelScript9002:Terminate()
    self._chainAudioPlayer:Terminate()
    self._enter:Terminate()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param switchType number
function XLevelScript9002:ControlLevelUI(switchType) -- 保留原开关参数，UI列表和操作状态统一交给公共模块。
    if switchType == UI_CONTROL.OFF then
        self._levelUI:ControlLevelUI(false)
    elseif switchType == UI_CONTROL.ON then
        self._levelUI:ControlLevelUI(true)
    end
end

-- 胜利UI使用公共模块，仅开放移动和跳跃；结算音效和角色语音由关卡播放。
function XLevelScript9002:ShowWinUI()
    if not self._levelUI:ShowWinUI() then
        return
    end
    self._winStartPhaseUiOff = true
    self._proxy:PlaySound(7115)
    self._timer:Schedule(1, self, self.PlayWinCV)
end

-- 失败时由公共UI关闭操作和复活面板，显示失败提示并在3秒后关闭。
function XLevelScript9002:ShowLoseUI()
    if self._levelUI:ShowLoseUI() then
        self._initLosedStartPhase = true
    end
end

-- 只关闭本次提示，避免旧计时提前关闭后一次提示。
---@param tipVersion number
function XLevelScript9002:CloseMasterChangeTip(tipVersion)
    if self._masterChangeTipVersion == tipVersion then
        self._proxy:CloseTip(90201)
    end
end

function XLevelScript9002:PlayWinCV()
    if self._initLosedStartPhase then
        return
    end
    self._proxy:PlayNpcCVOptimise(self._localPlayerNpc, 0, EFightCVAction.NotifyEnemyDead, NpcController)
end

return XLevelScript9002
