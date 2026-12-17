--v3
-- Relink教学关2本地表现：固定玩家输入、分步按钮与文本高亮、真实格挡通知和教学角色替换。
---@class XLevelScript9045_Present
---@field _wrestleSucceeded boolean 本次原生角力是否成功。
---@field _counterQteShown boolean 当前是否开放玩家手动派生按钮。
local Present = XDlcScriptManager.RegLevelPresentScript(9045, "XLevelPresentScript9045")
local TutorialConfig = require("Level/LevelConfig/RelinkTutorial9045Config")
local LevelUI = require("Level/Common/XRelinkLevelUI")
local LevelEntry = require("Level/Common/XRelinkLevelEntry")

-- 构造公共入场表现实例，覆写入场UI恢复为本关白名单，结束入场也保持移动和相机关闭。
function Present:Ctor(proxy)
    self._proxy = proxy
    self._entryUI = LevelUI.New(proxy)
    self._entryUI.ControlLevelUI = function() self:ControlTutorialUI() end
end

-- 初始化同步、转场、退出和锁定缓存，注册角力按钮显隐及点击；胜利后的反击按钮沿用普通白龙结果延迟。
---@return nil
function Present:Init()
    self._cfg = TutorialConfig.New()
    self._player = 0
    self._entered = false
    self._entryStarted = false
    self._entryFinished = false
    self._phase = -1
    self._key = 0
    self._serial = 0
    self._roleSerial = 0
    self._resetSerial = 0
    self._resetTransition = nil
    self._activeGuide = 0
    self._pendingGuide = nil
    self._wrestleSucceeded = false
    self._counterQteShown = false
    self._replacePending = false
    self._autoLockPlayer = 0
    self._autoLockBoss = 0
    self._autoLockDone = false
    self._autoLockRetry = 0
    self._wrestleRequestedTrial = 0
    self._wrestleFallbackSerial = 0
    self._wrestleFallbackRemaining = 0
    self._wrestleFallbackElapsed = 0
    self._victoryShown = false
    self._exitStage = 0
    self._exitElapsed = 0
    self._wrestleStage = EWrestle2Stage.None
    self._entryUI:Init(nil, { "PB1", "PB1", "PB1" })
    local enterType = self._proxy:GetLevelEnterType()
    local timing = {}
    for field, value in pairs(LevelEntry.GetTiming(enterType)) do timing[field] = value end
    local override = enterType == 2 and self._cfg.EntryTiming.Switch or self._cfg.EntryTiming.Normal
    for field, value in pairs(override) do timing[field] = value end
    self._entryUI:SetEnterTimingOverride(timing, false)
    self._blockedKeys = {}
    -- 覆盖方向键、球7～12和特殊技能等真实输入；Max是数组长度，不能作为按键传入。
    for _, operation in pairs(ENpcOperationKey) do
        if operation > 0 and operation < ENpcOperationKey.Max and operation ~= ENpcOperationKey.GuideClick then
            self._blockedKeys[#self._blockedKeys + 1] = operation
        end
    end
    for _, event in ipairs({ EWorldEvent.EnterLevel, EWorldEvent.RelinkGuideFinish,
        EWorldEvent.RelinkPlayerNpcReplaced, EWorldEvent.NpcCounterSuccessBroadcast,
        EWorldEvent.Wrestle2Start, EWorldEvent.Wrestle2StageChanged, EWorldEvent.Wrestle2Result,
        EWorldEvent.Wrestle2End, EWorldEvent.Wrestle2CounterQte, EWorldEvent.Wrestle2CounterQteClick }) do self._proxy:RegisterEvent(event) end
end

-- 沿用教学1的单人主控入口，将本地真实通知分发给同端Logic；DispatchLuaEvent本身不跨端同步。
function Present:SendNotice(command, args)
    args = args or {}
    args.Command = command
    args.Player = self._player
    self._proxy:DispatchLuaEvent(ELuaEventTarget.Level, self._cfg.LuaEvent, args)
end

-- 角力结果即通知播放台词；成功后按普通白龙时机延迟开启反击按钮，玩家点击后才释放派生。
---@param eventType number 本地世界事件类型。
---@param args table 本地世界事件参数。
---@return nil
function Present:HandleEvent(eventType, args)
    if eventType == EWorldEvent.EnterLevel then
        self._player = self._proxy:GetLocalPlayerNpcId()
        self._entered = true
        self._entryUI:SetLocalPlayerNpc(self._player)
        self:ControlTutorialUI()
        return
    elseif eventType == EWorldEvent.RelinkPlayerNpcReplaced then
        if args.OldNpcUUID ~= self._replaceOldPlayer or args.NpcId ~= self._replaceRole then return end
        self._replacePending = false
        if args.NewNpcUUID and args.NewNpcUUID > 0 then
            self._player = args.NewNpcUUID
            self._entryUI:SetLocalPlayerNpc(self._player)
        else
            self:ReleasePositionResetBlackScreen()
            XLog.Error("9045教学角色替换失败，当前步骤保持等待，请检查NPC资源")
        end
        self:ControlTutorialUI()
        self:SendNotice("RoleReady", { OldNpcUUID = args.OldNpcUUID, NewNpcUUID = args.NewNpcUUID,
            NpcId = args.NpcId, RoleSerial = self._roleSerial })
        return
    elseif eventType == EWorldEvent.RelinkGuideFinish then
        if args.GuideId ~= self._activeGuide or self._activeGuide == 0 then return end
        if self._serial ~= self._proxy:GetLevelMemoryInt(self._cfg.Memory.GuideSerial) then return end
        if self._cfg.GuideMaskOnly[self._activeGuide] then self:SetGuideContentVisible(true) end
        self._activeGuide = 0
        self:SendNotice("GuideFinish", { Guide = args.GuideId, Serial = self._serial })
        return
    end
    if not self._entered or self._player <= 0 then return end
    if eventType == EWorldEvent.NpcCounterSuccessBroadcast then
        if args.CounterNpcUUID ~= self._player or args.TriggerNpcUUID ~= self:GetBoss() then return end
        self:ReportCounterSuccess(args)
    elseif eventType == EWorldEvent.Wrestle2Start or eventType == EWorldEvent.Wrestle2StageChanged
        or eventType == EWorldEvent.Wrestle2End or eventType == EWorldEvent.Wrestle2Result then
        if args.BossUUID ~= self:GetBoss() or args.TRoleUUID ~= self._player or args.WrestleId ~= self._cfg.WrestleId then return end
        if eventType == EWorldEvent.Wrestle2Start then
            self._wrestleSucceeded = false
            self._proxy:Wrestle2SetCounterQteButton(false, false)
            self:SendNotice("WrestleStart", self:CopyWrestleArgs(args))
        elseif eventType == EWorldEvent.Wrestle2StageChanged then
            self._wrestleStage = args.Stage
            self:SendNotice("WrestleStage", self:CopyWrestleArgs(args))
        elseif eventType == EWorldEvent.Wrestle2End then
            self._wrestleStage = EWrestle2Stage.None
            self._wrestleRequestedTrial = 0
            self._wrestleSucceeded = args.Result == EWrestle2Result.Success
            if not self._wrestleSucceeded then
                self._proxy:Wrestle2SetCounterQteButton(false, false)
            end
            self:SendNotice("WrestleEnd", self:CopyWrestleArgs(args))
        else
            self._wrestleSucceeded = args.Result == EWrestle2Result.Success
            self._wrestleStage = EWrestle2Stage.EndPerform
            self:SendNotice("WrestleResult", self:CopyWrestleArgs(args))
            if self._wrestleSucceeded then
                -- 沿用普通白龙：结果确定后1秒开按钮，不依赖主控归还时可能漏发的角色主体结束事件。
                self._proxy:AddTimerTask(self._cfg.WrestleFollowup.ShowDelay, function()
                    if not self._wrestleSucceeded or self._exitStage >= 2 then
                        return
                    end
                    -- 先释放教学UI与输入的禁用，再开启原生反击按钮及全局倒计时。
                    self._counterQteShown = true
                    self:ControlTutorialUI()
                    self._proxy:Wrestle2SetCounterQteButton(true, true)
                end)
            end
        end
        self:ControlTutorialUI()
    elseif eventType == EWorldEvent.Wrestle2CounterQte then
        self._counterQteShown = args.Show and self._wrestleSucceeded and self._exitStage < 2
        self:ControlTutorialUI()
    elseif eventType == EWorldEvent.Wrestle2CounterQteClick then
        if args.PlayerUUID ~= self._player or not self._counterQteShown or self._exitStage >= 2 then
            return
        end
        self._proxy:Wrestle2SetCounterQteButton(false, false)
        if not self._proxy:CastSkillActionToNpcNotCheck(self._player, self._cfg.WrestleFollowup.AttackAction, self:GetBoss(), 0, 0) then
            XLog.Error("[9045教学诊断] 玩家手动巨斧派生1052094请求未受理；教学正常收尾")
        end
    end
end

-- 复制原生对决参数，保持真实开始、阶段及胜负来源；不传输C#事件对象或自行构造成功结果。
function Present:CopyWrestleArgs(args)
    return { BossUUID = args.BossUUID, TRoleUUID = args.TRoleUUID, WrestleId = args.WrestleId,
        Stage = args.Stage, Result = args.Result, FailReason = args.FailReason, AbortReason = args.AbortReason }
end

-- 蓝光真实格挡仍可提前请求原生对决；红黄紫不再发送成功通知，也不以标签决定教学推进。
function Present:ReportCounterSuccess(args)
    if self._phase ~= self._cfg.Phase.Blue then return end
    local tags = {}
    if type(args.CounterTag) == "table" then
        for _, value in pairs(args.CounterTag) do tags[#tags + 1] = value end
    elseif args.CounterTag then
        for index = 0, args.CounterTag.Count - 1 do tags[#tags + 1] = args.CounterTag[index] end
    end
    local trial = self._proxy:GetLevelMemoryInt(self._cfg.Memory.TrialSerial)
    if self._phase ~= self._cfg.Phase.Blue or self._wrestleRequestedTrial == trial
        or not self._cfg.Practice.Blue.Missile[args.TriggerMissileTemplateId] then return end
    local block = false
    for _, tag in ipairs(tags) do
        if tag == self._cfg.Tag.BlockNormal or tag == self._cfg.Tag.BlockPrecise then block = true end
    end
    if not block then return end
    self._wrestleRequestedTrial = trial
    self._proxy:Wrestle2Enter(self:GetBoss(), self._player, self._cfg.WrestleId)
end

-- 先处理退出表现，再推进换人、转场与文本；反击按钮按独立结果计时开启，不等待角色主体结束。
---@param dt number 当前帧经过的秒数。
function Present:Update(dt)
    if not self._entered or self._player <= 0 then return end
    local m = self._cfg.Memory
    if not self._proxy:CheckLevelMemoryInt(m.Phase) then return end
    local phase = self._proxy:GetLevelMemoryInt(m.Phase)
    if phase == -1 then self:SendNotice("Enter"); return end
    local player = self._proxy:GetLocalPlayerNpcId()
    if player > 0 and player ~= self._player then
        self._player = player
        self._entryUI:SetLocalPlayerNpc(player)
    end
    self._phase = phase
    self:UpdateTutorialExit(dt)
    if self._exitStage >= 2 then return end
    self._key = self._proxy:GetLevelMemoryInt(m.AllowedKey)
    local roleSerial = self._proxy:GetLevelMemoryInt(m.RoleSerial)
    if roleSerial ~= self._roleSerial then
        self._roleSerial = roleSerial
        self:ReplaceTutorialRole(self._proxy:GetLevelMemoryInt(m.Role))
    end
    if self:UpdatePositionResetTransition(dt) then
        self:ControlTutorialUI()
        return
    end
    if self._replacePending then
        self:ControlTutorialUI()
        return
    end
    self:UpdateTutorialAutoLock(dt)
    self:ControlTutorialUI()
    if phase == self._cfg.Phase.Victory then self:ShowVictoryPresentation() end
    if phase == self._cfg.Phase.Entry then
        if self._proxy:GetNpcTemplate(self._player).Id == self._cfg.Npc.Lucia then self:UpdateEntry(dt) end
        return
    end
    local serial = self._proxy:GetLevelMemoryInt(m.GuideSerial)
    if serial ~= self._serial then
        self._serial = serial
        self._pendingGuide = self._proxy:GetLevelMemoryInt(m.Guide)
        self._activeGuide = 0
    end
    if self._pendingGuide then
        local id = self._pendingGuide
        self._pendingGuide = nil
        self._activeGuide = id
        self._proxy:ShowDlcGuide(id, self._cfg.GuideType[id] or EGuideUiNodeType.GuideCommentary)
        if self._activeGuide == id then self:SetGuideContentVisible(not self._cfg.GuideMaskOnly[id]) end
        local actionId = self._cfg.Audio[id]
        if actionId and actionId > 0 then
            self._proxy:PlayLevelCV(self._cfg.AudioCVKind, actionId, EAudioLuaFuncSyncType.ScriptController)
        end
    end
    self:UpdateWrestleEntry(dt)
end

-- 开场及换玩家/BOSS后申请一次普通硬锁；索敌尚未就绪按间隔重试，成功后不反复切换部位。
function Present:UpdateTutorialAutoLock(dt)
    if self._phase < self._cfg.Phase.Welcome or self._phase >= self._cfg.Phase.Clash then return end
    local boss = self:GetBoss()
    if self._autoLockPlayer ~= self._player or self._autoLockBoss ~= boss then
        self._autoLockPlayer, self._autoLockBoss = self._player, boss
        self._autoLockDone, self._autoLockRetry = false, 0
    end
    if self._autoLockDone or boss <= 0 or not self._proxy:CheckNpc(self._player)
        or not self._proxy:CheckNpc(boss) or not self._proxy:GetNpcActive(boss) then return end
    self._autoLockRetry = self._autoLockRetry - dt
    if self._autoLockRetry > 0 then return end
    self._autoLockRetry = self._cfg.AutoLockRetryDelay
    local _, target = self._proxy:GetLockTarget()
    local lockType = self._proxy:GetCurLockTargetType()
    if target == boss and lockType == ELockTargetType.HardLock then
        self._autoLockDone = true
        return
    end
    if lockType == ELockTargetType.ForceLock then return end
    self._proxy:SetHardLockBySearch(self._player)
    _, target = self._proxy:GetLockTarget()
    if target == boss and self._proxy:GetCurLockTargetType() == ELockTargetType.HardLock then
        self._autoLockDone = true
    elseif target and target > 0 and target ~= boss then
        self._proxy:CancelHardLockTarget(self._player)
    end
end

-- 仅控制当前战斗Guide实例的PanelGuide正文；保留根节点、时停、遮罩、按键及结束事件，不修改公共UI。
function Present:SetGuideContentVisible(visible)
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    if not fight then return end
    local ui = fight.UiManager:GetUi(typeof(CS.StatusSyncFight.XUiFightDlcCommonGuide))
    if not ui or not ui.UiNodes then return end
    for index = 0, ui.UiNodes.Count - 1 do
        local node = ui.UiNodes[index]
        local content = node.UiObject:GetObject(self._cfg.GuideContentWidget, false)
        if content then content.gameObject:SetActive(visible) end
    end
end

-- 蓝光演示完成后不要求格挡成功；请求原生对决并等真实开始事件，静默拒绝时按间隔重发并记录诊断。
function Present:UpdateWrestleEntry(dt)
    if self._phase ~= self._cfg.Phase.Blue or self._wrestleStage ~= EWrestle2Stage.None then return end
    local serial = self._proxy:GetLevelMemoryInt(self._cfg.Memory.WrestleRequest)
    if serial <= 0 or serial ~= self._proxy:GetLevelMemoryInt(self._cfg.Memory.TrialSerial) then return end
    if serial ~= self._wrestleFallbackSerial then
        self._wrestleFallbackSerial = serial
        self._wrestleFallbackRemaining = 0
        self._wrestleFallbackElapsed = 0
        self._wrestleFallbackLogged = false
    end
    self._wrestleFallbackRemaining = self._wrestleFallbackRemaining - dt
    self._wrestleFallbackElapsed = self._wrestleFallbackElapsed + dt
    if self._wrestleFallbackRemaining <= 0 then
        self._wrestleFallbackRemaining = self._cfg.WrestleRequestRetryDelay
        self._proxy:Wrestle2Enter(self:GetBoss(), self._player, self._cfg.WrestleId)
    end
    if self._wrestleFallbackElapsed >= self._cfg.WrestleRequestTimeout and not self._wrestleFallbackLogged
        and self._wrestleStage == EWrestle2Stage.None then
        self._wrestleFallbackLogged = true
        XLog.Error("9045教学对决入口未被受理，请检查9045对决配置、1052角色状态与落位障碍")
    end
end

-- 胜利阶段只播放一次音乐7115；由本关开放移动、跳跃和相机，不调用会打开任务栏的公共胜利UI。
function Present:ShowVictoryPresentation()
    if self._victoryShown then return end
    self._victoryShown = true
    self._proxy:PlaySound(self._cfg.Victory.SoundId)
    self:ControlTutorialUI()
end

-- 白龙和七实切换使用可控淡出，复位完成后开始退出并通知加特效；其余两次沿用原黑幕。
function Present:UpdatePositionResetTransition(dt)
    local m, timing = self._cfg.Memory, self._cfg.PositionResetTransition
    local serial = self._proxy:GetLevelMemoryInt(m.ResetSerial)
    if serial ~= self._resetSerial then
        self._resetSerial = serial
        local waitReveal = self._phase == self._cfg.Phase.Switch or self._phase == self._cfg.Phase.Blue
        self._resetTransition = { Serial = serial, Elapsed = 0, Covered = false, WaitReveal = waitReveal,
            BlackEffectId = waitReveal and CS.StatusSyncFight.XFightConfig.BlackScreenEffectID or nil }
        self:ControlTutorialUI()
        if waitReveal then
            -- 已核实LevelProcess四参数分别为特效ID、渐入、渐出、保持；显式配置渐出，确认复位后结束保持。
            self._proxy.LevelProcess:PlayScreenEffectById(self._resetTransition.BlackEffectId,
                timing.EnterDuration, timing.ExitDuration, math.huge)
        else
            self._proxy:PlayBlackScreenEffect(timing.EnterDuration, timing.BlackHoldDuration)
        end
        return true
    end
    local transition = self._resetTransition
    if not transition then return false end
    transition.Elapsed = transition.Elapsed + dt
    if not transition.Covered and transition.Elapsed > timing.EnterDuration then
        transition.Covered = true
        self:SendNotice("ResetCovered", { Serial = transition.Serial })
        return true
    end
    if not transition.Covered or self._proxy:GetLevelMemoryInt(m.ResetApplied) ~= transition.Serial then return true end
    if transition.Elapsed <= timing.EnterDuration + timing.BlackHoldDuration then return true end
    if transition.WaitReveal then
        if not transition.Released then
            self:ReleasePositionResetBlackScreen(true)
            return true
        end
        transition.RevealElapsed = transition.RevealElapsed + dt
        if transition.RevealElapsed <= timing.ExitDuration then return true end
    end
    if not transition.EndFrames then
        transition.EndFrames = timing.EndFrameWait
        return true
    end
    transition.EndFrames = transition.EndFrames - 1
    if transition.EndFrames > 0 then return true end
    self._resetTransition = nil
    self:SendNotice("ResetFinished", { Serial = transition.Serial })
    return true
end

-- 开始黑幕淡出后通知加切换特效；失败时只撤下黑幕，同一序号仅结束一次。
function Present:ReleasePositionResetBlackScreen(showSwitchEffect)
    local transition = self._resetTransition
    if not transition or not transition.WaitReveal or transition.Released then return end
    transition.Released = true
    transition.RevealElapsed = 0
    if showSwitchEffect and self._phase == self._cfg.Phase.Switch and self._replaceRole == self._cfg.Npc.Nanami then
        -- 黑幕下把七实的透明度从 0 切回 1，避免透明度未变时跳过已挂武器的材质刷新。
        local proxy, player = self._proxy, self._player
        proxy:SetNpcFade(player, false, 0)
        proxy:SetNpcFade(player, true, 0)
    end
    self._proxy:KillStayScreenEffectById(transition.BlackEffectId)
    if showSwitchEffect then self:SendNotice("ResetRevealing", { Serial = transition.Serial }) end
end

-- 使用已有替换接口等待真实UUID；拒绝时撤下黑幕且不加切换特效，保留旧角色和诊断。
function Present:ReplaceTutorialRole(role)
    if role <= 0 or self._replacePending then return end
    self._replacePending = true
    self._replaceOldPlayer = self._player
    self._replaceRole = role
    self:ControlTutorialUI()
    if not self._proxy:RequestReplaceRelinkPlayerNpc(self._player, role) then
        self._replacePending = false
        self:ReleasePositionResetBlackScreen()
        XLog.Error("9045教学角色替换请求未受理，请检查玩家控制器、NPC与技能配置")
    end
end

-- 加载关闭后使用教学1同款入场时序；完成只通知一次，不显示出生圈、不恢复自由移动。
function Present:UpdateEntry(dt)
    if self._entryFinished then return end
    if not self._entryStarted then
        local player, spot = self._proxy:GetNpcPosition(self._player), self._proxy:GetSpot(self._cfg.Spot.Player)
        local dx, dz = player.x - spot.x, player.z - spot.z
        if dx * dx + dz * dz > 1 then return end
        self._entryStarted = true
        self._entryUI:PlayEnterScreenEffect()
        self._proxy:ResetCamera(true, 0, true)
    end
    self._entryUI:UpdateEnterPresentation(dt)
    if not self._entryUI:IsEnterUIReady() then return end
    self._entryFinished = true
    self:ControlTutorialUI()
    self:SendNotice("EntryFinished")
end

-- 返回当前正式显示的教学BOSS UUID；前三色为巴拉德，蓝光切预召唤白龙。
function Present:GetBoss()
    return self._proxy:GetLevelMemoryInt(self._cfg.Memory.Boss)
end

-- 退出屏幕起播前关闭手动派生窗口、公共战斗UI和玩家输入；按钮未点击也照常退出。
---@return nil
function Present:HideExitPlayerUI()
    self._proxy:Wrestle2SetCounterQteButton(false, false)
    LevelUI.ControlLevelUI(self._entryUI, false) -- 调用公共类方法，避开本实例的入场UI覆写。
    for _, uiType in ipairs({ EFightUiType.RelinkPlayerInfo, EFightUiType.RelinkMonsterHpInfo,
        EFightUiType.RelinkTeammateInfo, EFightUiType.RelinkBreakDamage, EFightUiType.RelinkMechanicInfo,
        EFightUiType.RelinkTrainingSet, EFightUiType.RelinkChat, EFightUiType.CommonTip,
        EFightUiType.CommonBuff, EFightUiType.CommonRollNumber }) do
        self._proxy:SetLevelUiState(uiType, self._player, 3)
    end
    for _, key in ipairs(self._blockedKeys) do
        self._proxy:SetLevelButtonOpEnabled(key, self._player, false)
    end
    self._proxy:SetLevelOperationUiState(EFightUiType.CommonMenu, ENpcOperationKey.Pause, self._player, 3)
end

-- 结束台词完成后显示横幅；3秒后关闭横幅和全部玩家UI，播放连战切关特效并等待2秒退出。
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

-- 按教学白名单显示UI，反击按钮按原生窗口跨结果和告别阶段显示；点击、倒计时或退出转场时关闭。
---@return nil
function Present:ControlTutorialUI()
    if self._exitStage >= 2 then return end
    if self._player <= 0 or not self._cfg then return end
    local key = (self._replacePending or self._resetTransition) and 0 or self._key
    if key == ENpcOperationKey.Wrestle2ClashClick and self._wrestleStage ~= EWrestle2Stage.Clash
        and self._wrestleStage ~= EWrestle2Stage.Punish then key = 0 end
    if self._phase == self._cfg.Phase.End then key = 0 end
    local free = self._phase == self._cfg.Phase.Victory
    local common = key > 0 and key ~= ENpcOperationKey.Wrestle2ClashClick
    local counterQte = self._counterQteShown and not self._replacePending and not self._resetTransition
    local extra = key == ENpcOperationKey.Wrestle2ClashClick or counterQte
    self._entryUI:SetCameraInputEnabled(free)
    local show = { [EFightUiType.CommonJoystick] = free, [EFightUiType.CommonControl] = common, [EFightUiType.RelinkControl] = extra,
        [EFightUiType.RelinkTips] = false, [EFightUiType.CommonMenu] = self._entryFinished,
        [EFightUiType.CommonLockTarget] = self._phase >= self._cfg.Phase.Welcome
            and self._phase < self._cfg.Phase.Clash and not self._resetTransition and not self._replacePending,
        [EFightUiType.RelinkPlayerInfo] = self._phase >= self._cfg.Phase.Red,
        [EFightUiType.RelinkMechanicInfo] = self._phase == self._cfg.Phase.Clash }
    for _, ui in ipairs({ EFightUiType.CommonJoystick, EFightUiType.CommonControl, EFightUiType.CommonMenu,
        EFightUiType.CommonEnergy, EFightUiType.CommonTargetInfo, EFightUiType.CommonLockTarget,
        EFightUiType.RelinkTeamInfo, EFightUiType.RelinkControl, EFightUiType.RelinkGameplay,
        EFightUiType.RelinkTips, EFightUiType.RelinkRoulette, EFightUiType.RelinkPlayerInfo,
        EFightUiType.RelinkMonsterHpInfo, EFightUiType.RelinkTeammateInfo,
        EFightUiType.RelinkTeammateIndicator, EFightUiType.RelinkMechanicInfo,
        EFightUiType.RelinkTrainingSet, EFightUiType.RelinkBreakDamage }) do
        self._proxy:SetLevelUiState(ui, self._player, show[ui] and 1 or 3)
    end
    for _, operation in ipairs(self._blockedKeys) do
        local ui = EFightUiType.CommonControl
        if operation == ENpcOperationKey.Pause then ui = EFightUiType.CommonMenu
        elseif operation == ENpcOperationKey.Move or operation == ENpcOperationKey.Jump then ui = EFightUiType.CommonJoystick
        elseif operation == ENpcOperationKey.RelinkLimitSkill then ui = EFightUiType.RelinkTeamInfo
        elseif operation == ENpcOperationKey.RelinkQte or operation == ENpcOperationKey.RelinkBreakQte
            or operation == ENpcOperationKey.Wrestle2ActiveQte or operation == ENpcOperationKey.Wrestle2ClashClick
            or operation == ENpcOperationKey.Wrestle2CounterQte then ui = EFightUiType.RelinkControl end
        local allowed = (operation == ENpcOperationKey.Pause and self._entryFinished) or operation == key
            or (operation == ENpcOperationKey.Wrestle2CounterQte and counterQte)
            or (free and self._cfg.Victory.FreedomKeys[operation] == true)
        self._proxy:SetLevelOperationUiState(ui, operation, self._player, allowed and 1 or 3)
        self._proxy:SetLevelButtonOpEnabled(operation, self._player, allowed)
    end
end

-- 离开时恢复本关修改的对白子区域和公共相机禁用计数；事件及脚本任务由框架回收。
function Present:Terminate()
    self:SetGuideContentVisible(true)
    self._entryUI:Terminate()
end

return Present
