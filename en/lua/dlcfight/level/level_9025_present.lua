--v3
-- 7.0Relink小怪关_前端
---@class XLevelScript9025_Present
---@field _chainAudioPlayer XRelinkChainAudioPlayer
---@field _firstWaveTipSoundId number 首波开场横幅出现时播放的音效ID。
local XLevelScript9025 = XDlcScriptManager.RegLevelPresentScript(9025, "XLevelPresentScript9025")
local Timer = require("Level/Common/XTaskScheduler")
local EFightCVAction = require("Enum/XFightCVAction") -- CV播放插件
local XRelinkLevelUI = require("Level/Common/XRelinkLevelUI")
local XRelinkLevelEntry = require("Level/Common/XRelinkLevelEntry")
local XRelinkChainAudioPlayer = require("Tools/Audio/XRelinkChainAudioPlayer")

-- 脚本构造函数
---@param proxy XDlcCSharpFuncs
function XLevelScript9025:Ctor(proxy)
    self._proxy = proxy
    self._chainAudioPlayer = XRelinkChainAudioPlayer.New(proxy)
    self._timer = Timer.New()
    self._levelUI = XRelinkLevelUI.New(proxy)
    self._enter = XRelinkLevelEntry.New(proxy, self._levelUI)
end

-- 初始化事件、首波横幅及音效、入场运镜和波次提示与本关死区参数；9025～9029共用UI恢复后出现的四面空气墙连线。
function XLevelScript9025:Init()
    self._chainAudioPlayer:Init()
    self._proxy:RegisterEvent(EWorldEvent.ActorTrigger) -- 事件注册：触发区碰撞
    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
    self._hasWinUiShown = false
    self._hasLoseUiShown = false
    self._lastDisplayedWave = 0
    self._firstWaveTipId = 90207 -- 首波刷新时显示“消灭所有敌人！”横幅，持续时间由FightTips的Time配置。
    self._firstWaveTipSoundId = 8870 -- “消灭所有敌人！”开场横幅出现时，同帧在本端播放的音效ID。
    self._hasShownFirstWaveTip = false -- 各玩家本地每次入关只显示一次战斗横幅并播放一次音效。
    self._waveStageInfoTextId = 9025001 -- “当前波次：{0}/{1}”文本配置。
    self._emptyStageInfoTextId = 90005200 -- 空进度文本配置。
    self._waveCurrentMemoryKey = 40006 -- Logic同步的当前主波编号。
    self._waveMaxMemoryKey = 40007 -- Logic同步的最大主波数。
    self._enter:Init(nil, nil, true)
    self._levelUI:SetEnterCenterEffectSpotName("PB1", { x = 0, y = 0, z = 0.5 }) -- 小怪关入场特效位置偏移（米）：PB1当前朝向为0度，前方为+Z，向前3米且高度不变。
    self:InitEnterCameraConfig()
    self._lastMemoryLevelUIInt = 0                  -- 关卡默认UIInt值
    self:InitDeathZoneConfig() -- 各子关使用自己的死区物件和Center点。
    self._levelId = self._proxy:GetCurrentLevelId() -- 关卡ID,获取本关ID
    if self._levelId >= 9025 and self._levelId <= 9029 then
        self:InitBoundaryLinkConfig()
    end
end

function XLevelScript9025:InitDeathZoneConfig() -- 配置9025外围及地底死区共用的物件ID和安全回传点；子关覆写本函数。
    self._deathZoneId = 1
    self._centerPoint = self._proxy:GetSpot(200018) -- 9025的Center点。
end

function XLevelScript9025:InitEnterCameraConfig() -- 9025～9029仅正常进入时接入两段运镜；局内切关不播放，时序跟随屏幕特效起播和关闭。
    if self._proxy:GetLevelEnterType() ~= 1 then return end -- 1为系统入口正常进入，2为局内切关；无效入口也不启用运镜。
    self._enterCameraConfig = {
        enabled = true, -- 关闭此开关即可停用小怪关入场运镜，沿用原出生镜头。
        initialMagicIds = { 9022003, 9022004 }, -- 入场准备时施加，保持第一镜头直到屏幕特效实际起播。
        movingMagicIds = { 9022006, 9022007 }, -- 屏幕特效实际起播时替换第一组，屏幕特效关闭时移除，过渡回角色。
        -- 四个Buff的Kind均等于Magic ID；持续时间需在B005源表配置为-1，由脚本按节点移除。
        -- 两镜头之间的过渡时间由第二组Magic的进入过渡参数控制；回到角色的时间由其退出过渡参数控制。
    }
    self._levelUI:SetEnterCameraConfig(self._enterCameraConfig)
end

function XLevelScript9025:InitBoundaryLinkConfig() -- 9025～9029四面障碍的位置、尺寸和地面高度一致，共用内侧闭合矩形，高度为地面上1.5米。
    self._boundaryLinkNpcMemoryKey = 40008 -- Logic同步的公共NPC UUID；由AddPosLink底层检查该NPC的本端控制权。
    self._boundaryLinkMemoryKeys = { 9025081, 9025082, 9025083, 9025084 } -- 公共NPC同步黑板：每条边的连线ID，主控切换后继续复用。
    self._boundaryLinkCheckInterval = 0.5 -- 每半秒检查一次，避免非控制端每帧尝试创建。
    self._boundaryLinkCheckElapsed = self._boundaryLinkCheckInterval
    self._boundaryLinkEffectName = "FxRelinkBlockedBarBlull"
    self._boundaryLinkHeight = 1.5
    self._boundaryLinkPoints = {
        { x = 25.7, y = self._boundaryLinkHeight, z = -7.7 },
        { x = 55.5, y = self._boundaryLinkHeight, z = -7.7 },
        { x = 55.5, y = self._boundaryLinkHeight, z = 22.3 },
        { x = 25.7, y = self._boundaryLinkHeight, z = 22.3 }
    }
    self._boundaryLinkIds = {}
    self._hasBoundaryLinkUIOpened = false -- 本端入场UI首次恢复后才允许创建；后续结算关UI不移除已生成的边界。
end

function XLevelScript9025:UpdateBoundaryLinks(dt) -- 9025～9029本端入场UI首次恢复后，由公共NPC控制端创建并同步四条连线；NPC黑板保存ID供主控切换复用。
    if not self._boundaryLinkPoints or not self._localPlayerNpc then return end
    if not self._hasBoundaryLinkUIOpened then
        if not self._levelUI:IsEnterUIReady() then return end
        self._hasBoundaryLinkUIOpened = true
    end
    self._boundaryLinkCheckElapsed = self._boundaryLinkCheckElapsed + dt
    if self._boundaryLinkCheckElapsed < self._boundaryLinkCheckInterval then return end
    self._boundaryLinkCheckElapsed = 0
    if not self._proxy:CheckLevelMemoryInt(self._boundaryLinkNpcMemoryKey) then return end
    local commonNpcId = self._proxy:GetLevelMemoryInt(self._boundaryLinkNpcMemoryKey)
    if commonNpcId == 0 or not self._proxy:CheckNpc(commonNpcId) then return end

    for i, from in ipairs(self._boundaryLinkPoints) do
        local linkId = self._boundaryLinkIds[i]
        if not linkId or not self._proxy:CheckLink(linkId) then
            local memoryKey = self._boundaryLinkMemoryKeys[i]
            local hasLinkId, syncedLinkId = self._proxy:TryGetBBInt(XVarDomain.Npc, commonNpcId, memoryKey)
            if hasLinkId and syncedLinkId ~= 0 and self._proxy:CheckLink(syncedLinkId) then
                self._boundaryLinkIds[i] = syncedLinkId
            else
                local to = self._boundaryLinkPoints[i % #self._boundaryLinkPoints + 1]
                linkId = self._proxy:AddPosLink(from, to, self._boundaryLinkEffectName, commonNpcId, true)
                if linkId and linkId ~= 0 then
                    self._boundaryLinkIds[i] = linkId -- 同步消息到达前先用本端ID防重复。
                    self._proxy:RegisterBBSync(XVarDomain.Npc, commonNpcId, memoryKey)
                    self._proxy:SetBBInt(XVarDomain.Npc, commonNpcId, memoryKey, linkId)
                    XLog.Debug(self._levelId .. "可视空气墙：公共NPC创建第" .. i .. "条连线，ID=" .. linkId)
                end
            end
        end
    end
end

-- 每帧更新入场、UI、首波横幅、波次提示和9025～9029可视空气墙；Ball6一击必杀测试入口已屏蔽。
---@param dt int @ delta time
function XLevelScript9025:Update(dt)
    self._chainAudioPlayer:Update(dt)
    self._timer:Update(dt)
    self._enter:Update(dt)
    self:UpdateBoundaryLinks(dt)
    self:UpdateUI()
    self:UpdateWaveStageInfo()
    -- 狂暴预告使用独立时间机制条，由Logic同步。
    -- self:UpdateAttackTestCheat() -- 已屏蔽：正常游玩不通过Ball6修改角色属性。
end

function XLevelScript9025:UpdateWaveStageInfo() -- 首波刷新同步到本端时显示一次战斗横幅并播放音效；常驻显示当前/最大波次，切波时仅刷新一次。
    if not self._localPlayerNpc or self._hasWinUiShown or self._hasLoseUiShown then return end
    if not self._proxy:CheckLevelMemoryInt(self._waveCurrentMemoryKey)
        or not self._proxy:CheckLevelMemoryInt(self._waveMaxMemoryKey) then return end

    local currentWave = self._proxy:GetLevelMemoryInt(self._waveCurrentMemoryKey)
    if currentWave <= 0 or currentWave == self._lastDisplayedWave then return end
    local maxWave = self._proxy:GetLevelMemoryInt(self._waveMaxMemoryKey)
    if maxWave <= 0 then return end

    self._lastDisplayedWave = currentWave
    if currentWave == 1 and not self._hasShownFirstWaveTip then
        self._hasShownFirstWaveTip = true
        self._proxy:ShowTip(self._firstWaveTipId)
        self._proxy:PlaySound(self._firstWaveTipSoundId) -- 与横幅共用防重复标记，各玩家仅播放自己的本地音效。
    end
    self._proxy:ShowStageInfo(
        self._waveStageInfoTextId, self._emptyStageInfoTextId, 1, false,
        { tostring(currentWave), tostring(maxWave) }, {}
    )
end

function XLevelScript9025:ClearWaveStageInfo() -- 清空波次内容，仅在本端玩家NPC仍存在时隐藏任务子面板；离关NPC已回收时跳过隐藏，保留公共胜利流程的DPS显示状态。
    self._proxy:HideMechanismBar(9025002)
    self._proxy:ShowStageInfo(
        self._emptyStageInfoTextId, self._emptyStageInfoTextId, 1, false, {}, {}
    )
    self._lastDisplayedWave = 0
    local localPlayerNpc = self._localPlayerNpc
    if localPlayerNpc and self._proxy:CheckNpc(localPlayerNpc) then
        self._levelUI:HideVictoryTaskPanel()
    end
end

--[=[ 已屏蔽的Ball6一击必杀测试逻辑，仅保留源码备查，不定义或执行该测试函数。
-- 按下Ball6时，将本端当前角色的攻击力和伤害上限属性补到99999999，重复按键不累加。
function XLevelScript9025:UpdateAttackTestCheat()
    if not self._proxy:IsKeyDown(ENpcOperationKey.Ball6) then return end

    local npcId = self._proxy:GetLocalPlayerNpcId()
    if not npcId or npcId == 0 or not self._proxy:CheckNpc(npcId) then return end

    local targetValue = 99999999
    local attack = self._proxy:GetNpcAttribValue(npcId, ENpcAttrib.Attack)
    local dmgLimit = self._proxy:GetNpcAttribValue(npcId, ENpcAttrib.DmgLimitP)
    if attack ~= targetValue then
        self._proxy:AddNpcAttribAdditive(npcId, ENpcAttrib.Attack, targetValue - attack, 0)
    end
    if dmgLimit ~= targetValue then
        -- DmgLimitP是伤害上限的万分比属性，不是单次伤害的固定上限值。
        self._proxy:AddNpcAttribAdditive(npcId, ENpcAttrib.DmgLimitP, targetValue - dmgLimit, 0)
    end
    XLog.Warning("9025快速测试：当前角色攻击力和伤害上限属性已设为" .. targetValue)
end
]=]

function XLevelScript9025:UpdateUI() -- 同步40001关卡结算数值并更新胜负UI
    if not self._localPlayerNpc then return end
    if not self._proxy:CheckLevelMemoryInt(40001) then return end
    local levelResult = self._proxy:GetLevelMemoryInt(40001)
    if  self._lastMemoryLevelUIInt ~= levelResult then
        XLog.Debug("LevelMemoryInt[40001]发生变化：" .. self._lastMemoryLevelUIInt .. " -> " .. levelResult)
    end
    self._lastMemoryLevelUIInt = levelResult
    if levelResult == 1 and not self._hasWinUiShown then
        self:ShowWinUI()
    elseif levelResult == 2 and not self._hasLoseUiShown then
        self:ShowLoseUI()
    end
end


-- 处理入场及死区进入事件；只回传本端实际越界玩家到本关Center，恢复Idle、落地状态和本端镜头，退出不重复处理。
---@param eventType number
---@param eventArgs userdata
function XLevelScript9025:HandleEvent(eventType, eventArgs)
    self._chainAudioPlayer:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.EnterLevel then
        XLog.Warning("玩家进入了关卡" .. self._levelId)
        self._localPlayerNpc = self._enter:HandleEnterLevel()
    elseif eventType == EWorldEvent.ActorTrigger then
        local localPlayerNpc = self._proxy:GetLocalPlayerNpcId()
        if localPlayerNpc ~= 0 and eventArgs.EnteredActorUUID == localPlayerNpc
            and eventArgs.TriggerState == 1 and eventArgs.HostSceneObjectPlaceId == self._deathZoneId then
            self._proxy:SetNpcPosition(localPlayerNpc, self._centerPoint, true) -- 回传并恢复Idle，避免保留越界前的动作状态。
            self._proxy:TeleportResetNpcOnGround(localPlayerNpc) -- 清除空中状态与竖直动量，并由NPC控制端同步。
            self._proxy:ResetCamera(true, 0, true) -- 仅恢复实际越界玩家本端的默认镜头。
            self._levelUI:ShowOutOfBoundsTip()
            XLog.Warning("玩家进入外围或地底死区，传送回本关中心点")
        end
    end
end

---@param isShow boolean @ 是否显示关卡UI并启用玩家操作
function XLevelScript9025:ControlLevelUI(isShow) -- 保留关卡调用入口，具体表现统一由公共模块维护。
    self._levelUI:ControlLevelUI(isShow)
end

function XLevelScript9025:ShowWinUI() -- 处理关卡胜利UI，并隐藏战斗阶段的波次提示。
    if self._levelUI:ShowWinUI() then
        self._hasWinUiShown = true
        self:ClearWaveStageInfo()
        self._proxy:PlaySound(7115) -- 胜利结算音效由关卡播放。
        self._timer:Schedule(1, self, function()
            if self._hasLoseUiShown then return end
            self._proxy:PlayNpcCV(
                self._localPlayerNpc, 0, EFightCVAction.NotifyEnemyDead, EAudioLuaFuncSyncType.NpcController
            ) -- 延迟1秒播放角色自己的胜利语音。
        end)
    end
end

function XLevelScript9025:ShowLoseUI() -- 处理关卡失败UI，并清除战斗阶段的波次提示。
    if self._levelUI:ShowLoseUI() then
        self._hasLoseUiShown = true
        self:ClearWaveStageInfo()
    end
end

-- 离关时清除波次提示，并解除传送门施加的相机禁用。
function XLevelScript9025:Terminate()
    self._chainAudioPlayer:Terminate()
    self:ClearWaveStageInfo()
    self._enter:Terminate()
end

return XLevelScript9025
