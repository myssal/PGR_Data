--v1
-- 9021单机教学表现：本地进入通知、按阶段开放UI、文本黑屏高亮及教学CV播放。
---@class XLevelScript9021_Present
---@field _chainAudioPlayer XRelinkChainAudioPlayer
local Present = XDlcScriptManager.RegLevelPresentScript(9021, "XLevelPresentScript9021")
local XRelinkChainAudioPlayer = require("Tools/Audio/XRelinkChainAudioPlayer")
local TutorialConfig = require("Level/LevelConfig/RelinkTutorial9021Config")
local LevelUI = require("Level/Common/XRelinkLevelUI")
local LevelEntry = require("Level/Common/XRelinkLevelEntry")
local FightCVAction = require("Enum/XFightCVAction")

-- 保存客户端代理并创建公共入场表现实例，入场结束仍保持UI与输入关闭，等待首个小怪出场。
function Present:Ctor(proxy)
    self._proxy = proxy
    self._chainAudioPlayer = XRelinkChainAudioPlayer.New(proxy)
    self._entryUI = LevelUI.New(proxy)
    -- 公共入场结束不恢复操作，所有输入与玩家UI由本关教学阶段统一开放。
    self._entryUI.ControlLevelUI = function(entry, isShow)
        self:ControlLevelUI(-1)
    end
end

-- 初始化教学UI权限和退出横幅状态，注册进入、文本结束及玩家大招起手事件用于交还UI控制。
function Present:Init()
    self._chainAudioPlayer:Init()
    self._cfg = TutorialConfig.New()
    self._player = 0
    self._phase = -2
    self._serial = 0
    self._activeGuide = 0
    self._pendingGuide = nil
    self._entered = false
    self._ultimateReady = -1
    self._limitReady = -1
    self._pursuitReady = -1
    self._visibleBoss = 0
    self._visibleSmall = 0
    self._lockButtonOpened = false
    self._useBattleUI = false
    self._shownPartners = {}
    self._objective = 0
    self._entryStarted = false
    self._entryFinished = false
    self._pauseMenuOpened = false
    self._bossAttackWarningShown = false
    self._victoryShown = false
    self._victoryElapsed = nil
    self._victoryCVPlayed = false
    self._exitStage = 0
    self._exitElapsed = 0
    self._entryUI:Init(nil, { "PB1", "PB1", "PB1" })
    local enterType = self._proxy:GetLevelEnterType()
    local timing = {}
    for field, value in pairs(LevelEntry.GetTiming(enterType)) do timing[field] = value end
    local override = enterType == 2 and self._cfg.EntryTiming.Switch or self._cfg.EntryTiming.Normal
    for field, value in pairs(override) do timing[field] = value end
    self._entryUI:SetEnterTimingOverride(timing, false)
    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
    self._proxy:RegisterEvent(EWorldEvent.RelinkGuideFinish)
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillStart)
end

-- 本地进入隐藏UI；玩家真实大招起手后交还战斗UI控制；此前教程结束恢复阶段操作。
function Present:HandleEvent(eventType, args)
    self._chainAudioPlayer:HandleEvent(eventType, args)
    if eventType == EWorldEvent.EnterLevel then
        self._player = self._proxy:GetLocalPlayerNpcId()
        self:ControlLevelUI(-1)
        self._entered = true
    elseif eventType == EWorldEvent.FullChainSkillStart then
        if args.CurChainStartNpcId == self._player then
            self._useBattleUI = true -- 玩家真实大招起手后由战斗接管，后续FC阶段不再刷新战斗UI。
        end
        self:TraceFCPosition("Event=" .. tostring(eventType))
    elseif eventType == EWorldEvent.RelinkGuideFinish and args.GuideId == self._activeGuide then
        local requestedId = self._requestedGuide
        if self._serial ~= self._proxy:GetLevelMemoryInt(self._cfg.Memory.GuideSerial) then return end
        self._activeGuide = 0
        self:ControlLevelUI(self._proxy:GetLevelMemoryInt(self._cfg.Memory.Phase))
        self._proxy:DispatchLuaEvent(ELuaEventTarget.Level, EWorldEvent.RelinkGuideFinish,
            { GuideId = requestedId, Serial = self._serial })
    end
end

-- 同步出场锁定与设备对应轮盘文本、教学任务和退出表现；大招起手后不再接管战斗UI。
function Present:Update(dt)
    self._chainAudioPlayer:Update(dt)
    if not self._entered or self._player <= 0 then return end
    local m = self._cfg.Memory
    if not self._proxy:CheckLevelMemoryInt(m.Phase) then return end
    local phase = self._proxy:GetLevelMemoryInt(m.Phase)
    if phase == -1 then
        self._proxy:DispatchLuaEvent(ELuaEventTarget.Level, EWorldEvent.EnterLevel,
            { PlayerNpcId = self._player })
        return
    end
    if not self:UpdateEntry(dt) then return end
    self:UpdateVictoryPresentation(dt)
    self:UpdateTutorialExit(dt)
    local small = self._proxy:GetLevelMemoryInt(m.Small)
    if small > 0 and small ~= self._visibleSmall and phase == self._cfg.Phase.Basic then
        self._visibleSmall = small
        self._proxy:SetHardLockToPart(self._player, small, self._cfg.SmallDefaultLock)
    end
    local boss = self._proxy:GetLevelMemoryInt(m.Boss)
    if boss ~= self._visibleBoss then
        self._visibleBoss = boss
        self:ControlLevelUI(phase)
        if boss > 0 then
            self._proxy:SetHardLockToPart(self._player, boss, self._cfg.PartDefaultLock)
        end
    end
    if phase ~= self._phase then
        self._phase = phase
        if phase == self._cfg.Phase.Chain or phase == self._cfg.Phase.Field then
            self:TraceFCPosition("Phase=" .. tostring(phase))
        end
        self:ControlLevelUI(phase)
    end
    local ultimateReady = self._proxy:GetLevelMemoryInt(m.PlayerUltimateReady)
    if ultimateReady ~= self._ultimateReady then
        self._ultimateReady = ultimateReady
        self:ControlLevelUI(phase)
    end
    local limitReady = self._proxy:GetLevelMemoryInt(m.LimitReady)
    if limitReady ~= self._limitReady then
        self._limitReady = limitReady
        self:ControlLevelUI(phase)
    end
    local pursuitReady = self._proxy:GetLevelMemoryInt(m.PursuitReady)
    if pursuitReady ~= self._pursuitReady then
        self._pursuitReady = pursuitReady
        self:ControlLevelUI(phase)
    end
    for _, key in ipairs({ m.Partner1, m.Partner2 }) do
        if self._proxy:CheckLevelMemoryInt(key) then
            local npc = self._proxy:GetLevelMemoryInt(key)
            if npc > 0 and not self._shownPartners[npc] and self._proxy:CheckNpc(npc) then
                self._shownPartners[npc] = true
                self._proxy:SetNpcTopHpEnable(npc, true)
            end
        end
    end
    local serial = self._proxy:GetLevelMemoryInt(m.GuideSerial)
    if serial ~= self._serial then
        self._serial = serial
        self._requestedGuide = self._proxy:GetLevelMemoryInt(m.Guide)
        local id = self._requestedGuide
        -- 按当前设备选择轮盘文本；键鼠使用9021116，完成时仍回报逻辑端原请求ID。
        id = self:ResolveTutorialGuide(id)
        self._pendingGuide = nil
        if self:IsLockTutorialGuide(id) then
            local boss = self._proxy:GetLevelMemoryInt(m.Boss)
            -- 出场已经锁头；玩家中途解除锁定时，在轮盘引导前恢复真实锁定目标。
            self._proxy:SetHardLockToPart(self._player, boss, self._cfg.PartDefaultLock)
            self._activeGuide = 0
            self._pendingGuide = id
            self._lockButtonOpened = true -- 高亮创建前先显示锁定按钮，后续战斗持续保留。
            self:ControlLevelUI(phase)
        elseif id == self._cfg.Guide.Pursuit or id == self._cfg.Guide.Limit
            or id == self._cfg.Guide.Chain or id == self._cfg.Guide.ODWarning then
            self._activeGuide = 0
            self._pendingGuide = id
        else
            self:ShowTutorialGuide(id)
        end
    elseif self._pendingGuide then
        self:ShowTutorialGuide(self._pendingGuide)
        self._pendingGuide = nil
    end
    self:UpdateTutorialObjective()
    self:UpdateBossAttackWarning(phase)
end

-- 在轮盘引导发布时读取当前按键提示设备；非轮盘文本保持原ID，触屏沿用滑动说明。
function Present:ResolveTutorialGuide(id)
    if not self:IsLockTutorialGuide(id) then return id end
    local helper = CS.XUiPc.XUiButtonContainerHelper
    if helper.IsShowJoystickKeyCode() then return self._cfg.Guide.LockPC end
    if helper.IsShowKeyboardKeyCode() then return self._cfg.Guide.LockKeyboard end
    return self._cfg.Guide.LockMobile
end

-- 统一识别手柄、键鼠和触屏轮盘提示，复用锁定恢复、延后一帧高亮与操作限制。
function Present:IsLockTutorialGuide(id)
    local guide = self._cfg.Guide
    return id == guide.LockPC or id == guide.LockMobile or id == guide.LockKeyboard
end

-- 部位破坏任务显示时设置测试攻击，并按一级攻击倍率同步提高伤害上限；此前保持一级攻击。
function Present:ApplyBossPlayerAttributes()
    local cfg = self._cfg
    self._proxy:AddNpcAttribAdditive(self._player, ENpcAttrib.Attack,
        cfg.PlayerBossAttack - self._proxy:GetNpcAttribMaxValue(self._player, ENpcAttrib.Attack), 0)
    if cfg.ScaleBossDamageLimitWithAttack then
        local multiplier = cfg.PlayerBossAttack / cfg.PlayerLevelOneAttributes.Attack
        local limitP = math.max(0, math.floor((multiplier - 1) * 10000))
        self._proxy:AddNpcAttribAdditive(self._player, ENpcAttrib.DmgLimitP,
            limitP - self._proxy:GetNpcAttribMaxValue(self._player, ENpcAttrib.DmgLimitP), 0)
    end
    if cfg.DebugPlayerAttributes then
        XLog.Warning(string.format("[9021 玩家属性] 部位任务出现 Player=%d Attack=%d ExpectedAttack=%d DmgLimitP=%d",
            self._player, self._proxy:GetNpcAttribValue(self._player, ENpcAttrib.Attack), cfg.PlayerBossAttack,
            self._proxy:GetNpcAttribValue(self._player, ENpcAttrib.DmgLimitP)))
    end
end

-- 临时记录FC关键事件的本地玩家/白龙真实坐标、距离和当前动作，只读，不影响战斗与站位。
function Present:TraceFCPosition(moment)
    if not self._cfg.DebugFCPosition or self._player <= 0 then return end
    local boss = self._proxy:GetLevelMemoryInt(self._cfg.Memory.Boss)
    if boss <= 0 or not self._proxy:CheckNpc(boss) then return end
    local playerPos = self._proxy:GetNpcPosition(self._player)
    local bossPos = self._proxy:GetNpcPosition(boss)
    local dx, dz = playerPos.x - bossPos.x, playerPos.z - bossPos.z
    local _, playerAction = self._proxy:TryGetCurrentAction(self._player)
    local _, bossAction = self._proxy:TryGetCurrentAction(boss)
    XLog.Warning(string.format("[9021 FC位置] %s Player=%d (%.3f,%.3f,%.3f) Action=%s Boss=%d (%.3f,%.3f,%.3f) Action=%s DistanceXZ=%.3f",
        moment, self._player, playerPos.x, playerPos.y, playerPos.z, tostring(playerAction),
        boss, bossPos.x, bossPos.y, bossPos.z, tostring(bossAction), math.sqrt(dx * dx + dz * dz)))
end

-- 黑屏高亮前调用专用接口取消本端玩家轮盘；不提交预选、不改变锁定，避免UI重载类型转换异常。
function Present:CloseLockRouletteBeforeGuide(id)
    local template = CS.StatusSyncFight.XGuideConfig.GetCommentaryConfig(id)
    if not template or not template.IsMask then return end
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    if not fight then return end
    local ui = fight.UiManager:GetUi(typeof(CS.StatusSyncFight.XUiFightDlcCommonControl))
    if not ui or not ui.UiNodes then return end
    local controlType = typeof(CS.StatusSyncFight.XUiFightDlcRelink3SkillNode)
    local rouletteType = typeof(CS.StatusSyncFight.XUiFightRelinkPartLockRouletteNode.RelinkPartLockRouletteNode)
    for index = 0, ui.UiNodes.Count - 1 do
        local control = ui.UiNodes[index]
        if control:GetType() == controlType and control.Owner and control.Owner.UUID == self._player then
            for childIndex = 0, control.Childs.Count - 1 do
                local node = control.Childs[childIndex]
                if node:GetType() == rouletteType then
                    -- 使用无参数专用取消接口；由C#内部关闭轮盘并释放相机锁，避免Lua匹配到操作键SetUiState重载。
                    node:CancelRouletteInput()
                    return
                end
            end
        end
    end
end

-- 播放原文本与音频；先收起已有轮盘再刷新权限、开启高亮，白龙介绍起播后回写出场计时序号。
function Present:ShowTutorialGuide(id)
    self:CloseLockRouletteBeforeGuide(id)
    self._activeGuide = id
    self:ControlLevelUI(self._proxy:GetLevelMemoryInt(self._cfg.Memory.Phase))
    self._proxy:ShowDlcGuide(id, EGuideUiNodeType.GuideCommentary)
    if id == self._cfg.Guide.Boss then
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.BossIntroStarted, self._serial)
    end
    self:PlayTutorialAudio(id)
end

-- 出生坐标到达PB1后准备入场；等待加载界面隐藏并按公共时序播放，结束仅通知一次。
function Present:UpdateEntry(dt)
    if self._entryFinished then return true end
    if not self._entryStarted then
        local position = self._proxy:GetNpcPosition(self._player)
        local born = self._proxy:GetSpot(self._cfg.Spot.Player)
        local dx, dz = position.x - born.x, position.z - born.z
        if dx * dx + dz * dz > 1 then return false end
        self._entryStarted = true
        self._entryUI:SetLocalPlayerNpc(self._player)
        self._entryUI:PlayEnterScreenEffect()
        self._proxy:ResetCamera(true, 0, true)
    end
    self._entryUI:UpdateEnterPresentation(dt)
    if not self._entryUI:IsEnterUIReady() then return false end
    self._entryFinished = true
    self._proxy:DispatchLuaEvent(ELuaEventTarget.Level, EWorldEvent.EnterLevel,
        { PlayerNpcId = self._player, EntryFinished = true })
    return true
end

-- 离关时解除公共入场持有的相机输入禁用，防止残留到下一关。
function Present:Terminate()
    self._chainAudioPlayer:Terminate()
    self._entryUI:Terminate()
end

-- 大招前逐步开放教学UI；三种设备轮盘提示均限制其他操作，起手后战斗接管UI，仅处理胜利表现。
function Present:ControlLevelUI(phase)
    if self._exitStage >= 2 then return end -- 退出屏幕特效起播后不再恢复任何玩家UI。
    local p = self._cfg.Phase
    if self._useBattleUI and phase ~= p.End then return end
    if phase >= p.Basic then self._pauseMenuOpened = true end
    local menuState = self._pauseMenuOpened and 1 or 3
    self._proxy:SetLevelUiState(EFightUiType.CommonMenu, self._player, menuState)
    self._proxy:SetLevelOperationUiState(EFightUiType.CommonMenu, ENpcOperationKey.Pause, self._player, menuState)
    self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Pause, self._player, self._pauseMenuOpened)
    if phase == p.End then
        self:ShowVictoryPresentation()
        return
    end
    local on = phase >= p.Basic and phase < p.End
    local lockGuide = phase == p.Part and (self:IsLockTutorialGuide(self._activeGuide)
        or self:IsLockTutorialGuide(self._pendingGuide))
    local showPlayerUI = on
    local showBossUI = on and self._visibleBoss > 0
    local showBattleUI = on
    self._entryUI:SetCameraInputEnabled(on)
    local panel = {
        { EFightUiType.CommonJoystick, showPlayerUI }, { EFightUiType.CommonControl, showPlayerUI },
        { EFightUiType.CommonEnergy, showPlayerUI },
        { EFightUiType.CommonTargetInfo, showBossUI },
        { EFightUiType.CommonLockTarget, showBossUI },
        { EFightUiType.RelinkTeamInfo, on and phase >= p.Limit },
        { EFightUiType.RelinkControl, showBattleUI and phase >= p.Pursuit and phase < p.End
            and (phase ~= p.Pursuit or self._pursuitReady == 1) },
        { EFightUiType.RelinkGameplay, showBattleUI and phase >= p.Chain and phase < p.End },
        { EFightUiType.RelinkTips, self._objective > 0 and phase >= p.Welcome }, { EFightUiType.RelinkRoulette, false },
        { EFightUiType.RelinkPlayerInfo, on and phase >= p.Limit }, { EFightUiType.RelinkMonsterHpInfo, showPlayerUI },
        { EFightUiType.RelinkTeammateInfo, showBattleUI and phase >= p.OD and phase < p.End },
        { EFightUiType.RelinkTeammateIndicator, showBattleUI and phase >= p.OD and phase < p.End },
        { EFightUiType.RelinkMechanicInfo, false }, { EFightUiType.RelinkTrainingSet, false },
        { EFightUiType.RelinkBreakDamage, showBattleUI and phase >= p.Field and phase < p.End },
    }
    for _, item in ipairs(panel) do
        self._proxy:SetLevelUiState(item[1], self._player, item[2] and 1 or 3)
    end
    local keys = { ENpcOperationKey.Attack, ENpcOperationKey.Dodge, ENpcOperationKey.Jump,
        ENpcOperationKey.Move, ENpcOperationKey.Ball1, ENpcOperationKey.Ball2, ENpcOperationKey.Ball3,
        ENpcOperationKey.Focus, ENpcOperationKey.ExSkill, ENpcOperationKey.RelinkLimitSkill,
        ENpcOperationKey.RelinkBreakQte, ENpcOperationKey.RelinkQte }
    for _, key in ipairs(keys) do
        local enable = on
        local ui = EFightUiType.CommonControl
        if key == ENpcOperationKey.Focus then
            enable = showBossUI and self._lockButtonOpened
        elseif key == ENpcOperationKey.ExSkill then
            enable = on and phase == p.Chain and self._ultimateReady == 1
        elseif key == ENpcOperationKey.RelinkLimitSkill then
            enable = on and phase == p.Limit and self._limitReady == 1
            ui = EFightUiType.RelinkTeamInfo
        elseif key == ENpcOperationKey.RelinkBreakQte then
            enable = on and phase == p.Pursuit and self._pursuitReady == 1
            ui = EFightUiType.RelinkControl
        elseif key == ENpcOperationKey.RelinkQte then
            enable = false
            ui = EFightUiType.RelinkControl
        end
        if lockGuide and key ~= ENpcOperationKey.Focus then enable = false end
        self._proxy:SetLevelOperationUiState(ui, key, self._player, enable and 1 or 3)
        self._proxy:SetLevelButtonOpEnabled(key, self._player, enable)
    end
end

-- Logic发布独立时长的进攻横幅，Present负责显隐；显示时间结束或离开部位/追击阶段关闭，AI开启不提前关闭。
function Present:UpdateBossAttackWarning(phase)
    local show = (phase == self._cfg.Phase.Part or phase == self._cfg.Phase.Pursuit)
        and self._proxy:GetLevelMemoryInt(self._cfg.Memory.BossAIWarning) == 1
    if show == self._bossAttackWarningShown then return end
    self._bossAttackWarningShown = show
    if show then
        self._proxy:ShowTip(self._cfg.Tip.BossAttackWarning, 0)
    else
        self._proxy:CloseTip(self._cfg.Tip.BossAttackWarning)
    end
end

-- 沿用9002的公共胜利UI：关闭战斗操作、保留移动跳跃和相机，播放7115音效并开始角色语音延迟。
function Present:ShowVictoryPresentation()
    if self._victoryShown or not self._entryUI:ShowWinUI() then return end
    self._victoryShown = true
    self._victoryElapsed = 0
    self._proxy:PlaySound(self._cfg.Victory.SoundId)
    self._proxy:SetLevelUiState(EFightUiType.RelinkTips, self._player, 3)
end

-- 胜利音效开始后的下一次更新计时，1秒后播放玩家角色胜利CV，重复刷新UI不重复播放。
function Present:UpdateVictoryPresentation(dt)
    if self._victoryElapsed == nil or self._victoryCVPlayed then return end
    self._victoryElapsed = self._victoryElapsed + dt
    if self._victoryElapsed < self._cfg.Victory.PlayerCVDelay then return end
    self._victoryCVPlayed = true
    self._proxy:PlayNpcCV(self._player, 0, FightCVAction.NotifyEnemyDead, EAudioLuaFuncSyncType.NpcController)
end

-- 退出屏幕特效起播前关闭公共战斗面板、血条、任务与暂停入口，并禁用角色操作；不影响之前大招/FC的原生UI处理。
function Present:HideExitPlayerUI()
    LevelUI.ControlLevelUI(self._entryUI, false) -- 调用公共类方法，避开本实例的入场UI覆写。
    for _, uiType in ipairs({ EFightUiType.RelinkPlayerInfo, EFightUiType.RelinkMonsterHpInfo,
        EFightUiType.RelinkTeammateInfo, EFightUiType.RelinkBreakDamage, EFightUiType.RelinkMechanicInfo,
        EFightUiType.RelinkTrainingSet, EFightUiType.RelinkChat, EFightUiType.CommonTip,
        EFightUiType.CommonBuff, EFightUiType.CommonRollNumber }) do
        self._proxy:SetLevelUiState(uiType, self._player, 3)
    end
    for _, key in ipairs({ ENpcOperationKey.Pause, ENpcOperationKey.RelinkLimitSkill,
        ENpcOperationKey.RelinkBreakQte, ENpcOperationKey.RelinkQte }) do
        self._proxy:SetLevelButtonOpEnabled(key, self._player, false)
    end
    self._proxy:SetLevelOperationUiState(EFightUiType.CommonMenu, ENpcOperationKey.Pause, self._player, 3)
end

-- 死亡表现和结束台词完成后显示横幅；3秒后关闭横幅和全部玩家UI，播放连战切关特效并等待2秒退出。
function Present:UpdateTutorialExit(dt)
    local victory = self._cfg.Victory
    if self._exitStage == 0 then
        if self._proxy:GetLevelMemoryInt(self._cfg.Memory.ExitStage) ~= 1 then return end
        self._exitStage = 1
        self._exitElapsed = 0
        self._proxy:ShowTip(victory.ExitTip, 0)
        return
    end
    if self._exitStage == 3 then return end
    self._exitElapsed = self._exitElapsed + dt
    if self._exitStage == 1 and self._exitElapsed >= victory.ExitTipDuration then
        self._proxy:CloseTip(victory.ExitTip)
        self._exitStage = 2
        self:HideExitPlayerUI()
        self._proxy:PlayStayScreenEffectById(victory.ExitScreenEffect)
        self._exitElapsed = 0
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.ExitStage, 2)
    elseif self._exitStage == 2 and self._exitElapsed >= victory.ExitDelay then
        self._exitStage = 3
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.ExitStage, 3)
    end
end

-- 更新教学任务内容及部位阶段攻击；交还战斗UI后只更新任务内容，FC任务仍持续至死亡。
function Present:UpdateTutorialObjective()
    if self._exitStage >= 2 then return end
    local objective = self._proxy:GetLevelMemoryInt(self._cfg.Memory.Objective)
    if objective ~= self._cfg.PersistentObjective and objective ~= self._cfg.FieldObjective and self._activeGuide > 0
        and not self._cfg.ObjectiveDuringGuide[self._activeGuide] then objective = 0 end
    if objective == self._objective then return end
    self._objective = objective
    if not self._useBattleUI then
        self._proxy:SetLevelUiState(EFightUiType.RelinkTips, self._player, objective > 0 and 1 or 3)
    end
    if objective > 0 then
        if objective == self._cfg.Objective[self._cfg.Guide.PartPractice] then
            self:ApplyBossPlayerAttributes()
        end
        self._proxy:ShowStageInfo(objective, self._cfg.ObjectiveProcess, 1, false, {}, {})
    end
end

-- 按引导映射播放本地关卡CV，语言跟随设置；同优先级的新台词由底层中断上一句。
---@param guideId number 引导文本ID，对应共享配置中的FightCV行为ID。
function Present:PlayTutorialAudio(guideId)
    local actionId = self._cfg.Audio[guideId]
    if actionId and actionId > 0 then
        self._proxy:PlayLevelCV(self._cfg.AudioCVKind, actionId, EAudioLuaFuncSyncType.ScriptController)
    end
end

return Present
