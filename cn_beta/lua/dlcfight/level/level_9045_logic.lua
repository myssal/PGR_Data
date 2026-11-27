--v5
-- Relink教学关2：巴拉德红/黄/紫警戒练习，蓝色阶段切换开场预召唤的白龙并接入对决。
---@class XLevelScript9045_Logic
local Level = XDlcScriptManager.RegLevelLogicScript(9045, "XLevel9045")
local TutorialConfig = require("Level/LevelConfig/RelinkTutorial9045Config")
local Settlement = require("Level/Common/XRelinkLevelSettlement")

-- 保存服务端代理；教学状态和退出横幅通信在Init中建立。
function Level:Ctor(proxy)
    self._proxy = proxy
end

-- 初始化极限技及教学状态，预生成并隐藏双方BOSS，将本场白龙攻击力设为1；胜负共用收尾且不依赖手动派生。
---@return nil
function Level:Init()
    self._cfg = TutorialConfig.New()
    self._proxy:SetTeamWorkSkillActive(false, self._cfg.TeamEnergy, self._cfg.ChainWindow)
    self._phase = -1
    self._player = 0
    self._guideSerial = 0
    self._roleSerial = 0
    self._trialSerial = 0
    self._resetSerial = 0
    self._resetRequest = nil
    self._pendingResetFinish = nil
    self._guideId = 0
    self._guideCallback = nil
    self._pendingGuideFinish = nil
    self._entryFinished = false
    self._trial = nil
    self._settled = false
    self._fightFinished = false
    self._victoryExitScheduled = false
    self._wrestleResultGuideShown = false
    self._wrestleResultGuideFinished = false
    self._spots = { Player = self._proxy:GetSpot(self._cfg.Spot.Player),
        Center = self._proxy:GetSpot(self._cfg.Spot.Center) }
    self._whiteDragon = self:PrecreateTutorialBoss(self._cfg.Npc.Boss, self._cfg.BossPrecreateOffset)
    -- 在蓝光攻击及角力接入之前降低白龙伤害，位置复位沿用此实例属性。
    self._proxy:AddNpcAttribAdditiveOptimise(self._whiteDragon, ENpcAttrib.Attack, 1 - self._proxy:GetNpcAttribValueOptimise(self._whiteDragon, ENpcAttrib.Attack), 0)
    self._barad = self:PrecreateTutorialBoss(self._cfg.Npc.Barad, self._cfg.BaradPrecreateOffset)
    self._boss = self._barad
    for _, event in ipairs({ EWorldEvent.NpcExitAction, EWorldEvent.RelinkPlayerNpcReplaced, EWorldEvent.NpcAddBuff,
        EWorldEvent.Wrestle2Start, EWorldEvent.Wrestle2StageChanged, EWorldEvent.Wrestle2End,
        EWorldEvent.NpcCounterSuccessBroadcast, EWorldEvent.NpcDamage }) do
        self._proxy:RegisterEvent(event)
    end
    self._proxy:RegisterLuaEvent(self._cfg.LuaEvent)
    for _, key in pairs(self._cfg.Memory) do self._proxy:SetLevelMemoryInt(key, 0) end
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Phase, -1)
end

-- 开场预召唤并隐藏BOSS，同时保护生命、OD与破韧；正式出场保留UUID和已加载资源。
function Level:PrecreateTutorialBoss(npcId, offset)
    local center = self._spots.Center
    local npc = self._proxy:GenerateNpc(npcId, ENpcCampType.Camp2,
        { x = center.x + offset.x, y = center.y + offset.y, z = center.z + offset.z },
        { x = 0, y = 180, z = 0 }, true, false)
    self._proxy:SetNpcActive(npc, false)
    self:ProtectBoss(npc)
    return npc
end

-- 持续关闭预召唤白龙的自主AI；巴拉德使用8118教学状态树消费Magic请求，不向8112伪发白龙AI事件。
function Level:KeepBossAIInactive()
    local script = self._proxy:GetActorScriptObject(EScriptType.Npc, self._whiteDragon, self._cfg.Npc.Boss)
    if script then
        script:HandleLuaEvent(EFightLuaEvent.RelinkSetAIActivate, { NpcUUid = self._whiteDragon, IsActivated = false })
    end
end

-- 保护指定或当前教学BOSS，禁止提前死亡、OD及破韧，同时保留真实闪避和格挡判定。
function Level:ProtectBoss(npc)
    npc = npc or self._boss
    for _, magic in ipairs({ self._cfg.Magic.LockLife, self._cfg.Magic.LockOD,
        self._cfg.Magic.LockBreak, self._cfg.Magic.LockBreakDamage }) do
        self._proxy:ApplyMagic(npc, npc, magic, 1)
    end
    self._proxy:SetNpcBreakGaugeActive(npc, false)
    self._proxy:SetNpcOverDriveActive(npc, false)
end

-- 接收单人通知并校验玩家与序号；处理转场和角力结果，不再接收派生开始通知。
---@param eventType number 本关Lua事件ID。
---@param args table 单人教学通知参数。
---@return nil
function Level:HandleLuaEvent(eventType, args)
    if eventType ~= self._cfg.LuaEvent then return end
    local command = args.Command
    if command == "Enter" and self._phase == -1 then
        if not args.Player or args.Player <= 0 or not self._proxy:IsPlayerNpc(args.Player) then return end
        self:SetPlayer(args.Player)
        self:SetPhase(self._cfg.Phase.Entry)
        self:ResetPracticePositions(function(owner)
            if owner._proxy:GetNpcTemplate(owner._player).Id == owner._cfg.Npc.Lucia then
                owner._initialRoleReady = true
            else
                owner:RequestRole(owner._cfg.Npc.Lucia)
            end
        end)
        return
    end
    if command == "RoleReady" then
        if args.RoleSerial == self._roleSerial then self:AcceptRoleReplacement(args) end
        return
    end
    if args.Player ~= self._player then return end
    if command == "ResetCovered" or command == "ResetRevealing" or command == "ResetFinished" then
        self:HandlePositionResetNotice(command, args)
        return
    end
    if command == "EntryFinished" and self._phase == self._cfg.Phase.Entry then
        self._entryFinished = true
    elseif command == "GuideFinish" and args.Guide == self._guideId and args.Serial == self._guideSerial then
        self._pendingGuideFinish = self._guideCallback
        self._guideCallback = nil
        self._guideId = 0
    elseif command == "WrestleStart" or command == "WrestleStage" or command == "WrestleEnd"
        or command == "WrestleResult" then
        self:HandleWrestleNotice(command, args)
    end
end

-- 接收真实弹刀与紫光受击诊断、替换和对决事件；成功记录只用于定位，不作为推进条件。
function Level:HandleEvent(eventType, args)
    if eventType == EWorldEvent.NpcAddBuff then
        if args.CasterUUID == self._boss and args.BuffTableId == self._cfg.BossAggroLineBuff then
            self._proxy:RemoveBuff(args.NpcUUID, self._cfg.BossAggroLineBuff)
        end
        return
    elseif eventType == EWorldEvent.RelinkPlayerNpcReplaced then
        self:AcceptRoleReplacement(args)
        return
    elseif eventType == EWorldEvent.Wrestle2Start then
        self:HandleWrestleNotice("WrestleStart", args)
        return
    elseif eventType == EWorldEvent.Wrestle2StageChanged then
        self:HandleWrestleNotice("WrestleStage", args)
        return
    elseif eventType == EWorldEvent.Wrestle2End then
        self:HandleWrestleNotice("WrestleEnd", args)
        return
    end
    local trial = self._trial
    if not trial or not trial.Started then return end
    if eventType == EWorldEvent.NpcCounterSuccessBroadcast and args.TriggerNpcUUID == self._boss
        and args.CounterNpcUUID == self._player then
        trial.CounterSucceeded = true
        XLog.Warning("[9045教学诊断] " .. trial.Name .. "真实弹刀成功，攻击子弹=" .. args.TriggerMissileTemplateId)
    elseif eventType == EWorldEvent.NpcDamage and args.LauncherId == self._boss and args.TargetId == self._player
        and trial.Name == "Purple" then
        local _, action = self._proxy:TryGetCurrentAction(self._player)
        trial.GuardObserved = self._proxy:CheckBuffByKind(self._player, self._cfg.Diagnostic.GuardBuff)
            or self._cfg.Diagnostic.GuardActions[action] == true
        XLog.Warning("[9045教学诊断] 紫光命中，玩家动作=" .. tostring(action)
            .. "，格挡Buff或受击格挡动作=" .. tostring(trial.GuardObserved))
    elseif eventType == EWorldEvent.NpcExitAction and args.LauncherId == self._boss
        and args.SkillActionId == trial.Action then
        trial.Exited = true
        trial.Aborted = args.IsAbort
    end
end

-- 转场与加载结束后推进练习；角力胜负均先完成胜利结算与告别，收到退出屏幕完成通知后退出。
---@param dt number 当前帧经过的秒数。
---@return nil
function Level:Update(dt)
    self:KeepBossAIInactive()
    if self._phase < 0 then return end
    if self._resetRequest then return end
    if self._pendingResetFinish then
        local callback = self._pendingResetFinish
        self._pendingResetFinish = nil
        callback(self)
        if self._resetRequest or self._bossSwitchRemaining then return end
    end
    if self._pendingGuideFinish then
        local callback = self._pendingGuideFinish
        self._pendingGuideFinish = nil
        callback(self)
        if self._resetRequest then return end
    end
    if self._bossSwitchRemaining then
        self._bossSwitchRemaining = self._bossSwitchRemaining - dt
        if self._bossSwitchRemaining > 0 then return end
        self._bossSwitchRemaining = nil
        self:BeginPractice("Blue", true)
        return
    end
    if self._phase == self._cfg.Phase.Entry and self._initialRoleReady and self._entryFinished then
        self:RevealBoss()
        return
    end
    self:UpdatePractice(dt)
    if self._phase >= self._cfg.Phase.End and not self._fightFinished
        and self._proxy:GetLevelMemoryInt(self._cfg.Memory.ExitStage) == 3 then
        self._fightFinished = true
        self._proxy:FinishFight()
    end
end

-- 切换阶段并关闭操作；每一步单独开放唯一操作，本关不发布任务目标。
function Level:SetPhase(phase)
    if self._phase == phase then return end
    self._phase = phase
    self:SetAllowedKey(0)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Phase, phase)
end

-- 发布唯一允许的键；真正的玩家输入和按钮显隐由Present执行，服务端接口本身不广播按键开关。
function Level:SetAllowedKey(key)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.AllowedKey, key)
end

-- 发布带序号的教程，回调推迟至Update，避免文本关闭时重入和同ID重试导致重复推进。
function Level:ShowGuide(id, callback)
    self._pendingGuideFinish = nil
    self._guideSerial = self._guideSerial + 1
    self._guideId = id
    self._guideCallback = callback
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Guide, id)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.GuideSerial, self._guideSerial)
end

-- 绑定当前受控角色并补满本场生命；雷白毛第一分支标记决定普攻及技能伤害子弹，替换不影响存档。
function Level:SetPlayer(player)
    self._player = player
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Player, player)
    self._proxy:ApplyMagic(player, player, self._cfg.Magic.LockLife, 1)
    if self._proxy:GetNpcTemplate(player).Id == self._cfg.Npc.Lucia then
        self._proxy:ApplyMagic(player, player, self._cfg.Magic.LuciaStyle, 1)
    end
    self:FillEnergy(player, ENpcAttrib.Life)
end

-- 请求客户端通过已有替换接口切换指定角色；等待旧新UUID真实事件，不按固定延迟认定替换完成。
function Level:RequestRole(role)
    self:SetAllowedKey(0)
    self._requestedOldPlayer = self._player
    self._requestedRole = role
    self._roleSerial = self._roleSerial + 1
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Role, role)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.RoleSerial, self._roleSerial)
end

-- 校验真实角色替换；黄光2在已有黑幕内切七实并复位，黑幕结束后才播放换人台词。
function Level:AcceptRoleReplacement(args)
    if not self._requestedRole or args.OldNpcUUID ~= self._requestedOldPlayer
        or args.NpcId ~= self._requestedRole then return end
    if not args.NewNpcUUID or args.NewNpcUUID <= 0 then
        XLog.Error("9045教学角色替换失败，请检查NPC模型与默认技能输入配置")
        return
    end
    if not self._proxy:CheckNpc(args.NewNpcUUID) then return end
    self._requestedRole = nil
    self:SetPlayer(args.NewNpcUUID)
    local request = self._resetRequest
    if request and request.Covered and request.Role == args.NpcId and not request.Applied then
        self:ApplyPracticePositions(request.PracticeName)
        request.Applied = true
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.ResetApplied, request.Serial)
        return
    end
    self:ResetPracticePositions(function(owner)
        if owner._phase == owner._cfg.Phase.Entry then
            owner._initialRoleReady = true
        end
    end)
end

-- 入场即时复位并显示预生成巴拉德，沿用公共入场表现；此处不额外播放复位黑幕。
function Level:RevealBoss()
    self:ResetPracticePositions(function(owner)
        owner:SetPhase(owner._cfg.Phase.Welcome)
        owner:ShowGuide(owner._cfg.Guide.Welcome, function(level) level:BeginPractice("Red") end)
    end, true)
end

-- 默认即时复位；四处切换使用黑幕，practiceName指定黄光补偿，role指定遮挡后切换的玩家角色。
function Level:ResetPracticePositions(callback, revealBoss, switchBoss, transition, practiceName, role)
    if self._resetRequest then return end
    if not transition then
        self:SetAllowedKey(0)
        self:ApplyPracticePositions(practiceName)
        if revealBoss then
            self._proxy:SetNpcActive(self._boss, true)
            self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.Spawn, 1)
            self._proxy:SetLevelMemoryInt(self._cfg.Memory.Boss, self._boss)
        end
        if callback then callback(self) end
        return
    end
    self._resetSerial = self._resetSerial + 1
    self._resetRequest = { Serial = self._resetSerial, Applied = false,
        Callback = callback, RevealBoss = revealBoss, SwitchBoss = switchBoss, PracticeName = practiceName, Role = role }
    self:SetAllowedKey(0)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.ResetSerial, self._resetSerial)
end

-- 遮挡时只换人和复位；淡出通知后才给七实或白龙加9022002，重复或过早通知不播放特效。
function Level:HandlePositionResetNotice(command, args)
    local request = self._resetRequest
    if not request or args.Serial ~= request.Serial then return end
    if command == "ResetCovered" and not request.Covered then
        request.Covered = true
        if request.Role then
            self:RequestRole(request.Role)
            return
        end
        request.Applied = true
        if request.SwitchBoss then
            local oldBoss = self._barad
            self._boss = self._whiteDragon
            self._barad = 0
            self._proxy:DestroyAllMissileDependOnLauncher(oldBoss)
            self._proxy:AbortAction(oldBoss, true)
            self._proxy:SetNpcActive(oldBoss, false)
            self._proxy:DestroyNpc(oldBoss)
        end
        self:ApplyPracticePositions(request.PracticeName)
        if request.RevealBoss then
            self._proxy:SetNpcActive(self._boss, true)
            self._proxy:SetLevelMemoryInt(self._cfg.Memory.Boss, self._boss)
        end
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.ResetApplied, request.Serial)
    elseif command == "ResetRevealing" and request.Applied and not request.Revealing then
        request.Revealing = true
        if request.Role then
            self._proxy:ApplyMagic(self._player, self._player, self._cfg.Magic.Spawn, 1)
        elseif request.RevealBoss then
            self._proxy:ApplyMagic(self._boss, self._boss, self._cfg.Magic.Spawn, 1)
        end
    elseif command == "ResetFinished" and request.Applied then
        if (request.Role or request.SwitchBoss) and not request.Revealing then return end
        self._resetRequest = nil
        self._pendingResetFinish = request.Callback
    end
end

-- 复位双方位置并按当前上限回满玩家血量；黄光补偿Attack05位移，玩家朝向提示时的目标位置。
function Level:ApplyPracticePositions(practiceName)
    local player, center = self._spots.Player, self._spots.Center
    local dx, dz = center.x - player.x, center.z - player.z
    local length = math.sqrt(dx * dx + dz * dz)
    if length == 0 then dx, dz, length = 0, 1, 1 end
    local forwardX, forwardZ = dx / length, dz / length
    local target = { x = player.x + forwardX * self._cfg.BossDistance, y = player.y,
        z = player.z + forwardZ * self._cfg.BossDistance }
    local practice = practiceName and self._cfg.Practice[practiceName]
    local offset = practice and self._boss == self._barad and practice.StartOffset
    local right, forward = offset and offset.Right or 0, offset and offset.Forward or 0
    local boss = { x = target.x + forwardZ * right + forwardX * forward, y = target.y,
        z = target.z - forwardX * right + forwardZ * forward }
    self._proxy:SetNpcPosition(self._player, player, false)
    self._proxy:TeleportResetNpcOnGround(self._player)
    self._proxy:SetNpcPosition(self._boss, boss, false)
    self._proxy:TeleportResetNpcOnGround(self._boss)
    self._proxy:SetNpcFaceToPosition(self._player, target)
    self._proxy:SetNpcFaceToPosition(self._boss, player)
    self:FillEnergy(self._player, ENpcAttrib.Life)
end

-- 建立对应颜色的演示试次并解除上一试次缩放；已复位直接准备，入场及异常重试即时复位。
function Level:BeginPractice(name, positionsReady)
    self:ResumePracticeActors(self._trial)
    self._trial = nil
    self:SetPhase(self._cfg.Phase[name])
    self._practiceName = name
    self:PrepareTrial(positionsReady)
end

-- 清理试次、补满能量并绑定巴拉德最高仇恨，避免8米站位被非仇恨目标弹刀校验拒绝。
function Level:PrepareTrial(positionsReady)
    self:ResumePracticeActors(self._trial)
    self._trialSerial = self._trialSerial + 1
    self._trial = { Config = self._cfg.Practice[self._practiceName], Name = self._practiceName,
        Ready = false, Started = false, GuideShown = false, Confirmed = false, RetryTime = 0 }
    self._trial.Action = self._trial.Config.Action
    self:SetAllowedKey(0)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.TrialSerial, self._trialSerial)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.WrestleRequest, 0)
    self._proxy:DestroyAllMissileDependOnLauncher(self._boss)
    if self._boss == self._barad then
        for _, name in ipairs({ "Red", "Light", "Purple" }) do
            self._proxy:RemoveBuff(self._boss, self._cfg.Practice[name].Magic)
        end
    end
    self:ProtectBoss()
    if self._boss == self._barad then
        self._proxy:AddThreat(self._boss, self._player, 0, 1)
        self._proxy:SetMaxThreatValueNpc(self._boss, self._player)
    end
    local trial = self._trial
    if positionsReady then
        trial.Ready = true
    else
        self:ResetPracticePositions(function(owner)
            if owner._trial == trial then trial.Ready = true end
        end, false, false, false, self._practiceName)
    end
    self:FillEnergy(self._player, ENpcAttrib.Life)
    self:FillEnergy(self._player, ENpcAttrib.DodgeEnergy)
end

-- 等待真实技能完整退出；包含反击动作及玩家后摇，查询兜底不以动作主段结束代替技能结束。
function Level:IsDoingSkill(npc)
    return self._proxy:CheckNpcFullActionState(npc, ENpcAction.Skill, -1)
end

-- 闪光和按键分段时停；黄光与紫光确认后校验真实响应抬手，完成演示即推进，不要求应对成功。
function Level:UpdatePractice(dt)
    local trial = self._trial
    if not trial or not trial.Ready or self._resetRequest
        or self._phase == self._cfg.Phase.Clash or self._phase == self._cfg.Phase.End then return end
    if trial.AwaitingWrestle then return end
    if not trial.Started then
        if trial.Config.Magic then
            self:UpdateMagicPracticeStart(trial, dt)
            if not trial.Started then return end
        else
            trial.RetryTime = trial.RetryTime - dt
            if trial.RetryTime > 0 or self:IsDoingSkill(self._boss) or self:IsDoingSkill(self._player) then return end
            if self._proxy:CastActionToTarget(self._boss, trial.Action, self._player) then
                trial.Started = true
            else
                trial.RetryTime = self._cfg.CastRetryDelay
            end
        end
        if not trial.Started then return end
    end
    local hasAction, action = self._proxy:TryGetCurrentAction(self._boss)
    local sameAction = hasAction and action == trial.Action and self:IsDoingSkill(self._boss)
    if sameAction and not trial.GuideShown then
        local ok, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._boss)
        if ok and trial.Config.FlashGuide and not trial.FlashShown and elapsed >= trial.Config.FlashTime then
            trial.FlashShown = true
            self:PausePracticeActors(trial)
            self:ShowGuide(trial.Config.FlashGuide, function(owner)
                if owner._trial ~= trial then return end
                trial.FlashFinished = true
                owner:ResumePracticeActors(trial)
            end)
            return
        end
        if trial.FlashShown and not trial.FlashFinished then return end
        if ok and elapsed >= trial.Config.ReactionTime then
            trial.GuideShown = true
            self:PausePracticeActors(trial)
            self:SetAllowedKey(trial.Config.Key)
            self:ShowGuide(trial.Config.Guide, function(owner)
                local current = owner._trial
                if current ~= trial then return end
                current.Confirmed = true
                current.ResponseWait = owner._cfg.ResponseFallbackDelay
                if current.Config.CounterTime then
                    -- 只让玩家走真实抬手；黄光等反制子弹、紫光等格挡Buff进入有效窗口后再释放巴拉德。
                    owner._proxy:SetFightPerformTimeScaleInfluence(0, owner._player)
                    current.PlayerUnpaused = true
                    current.Synchronizing = true
                    current.SynchronizeRemaining = owner._cfg.Diagnostic.ResponseTimeout
                else
                    owner:ResumePracticeActors(current)
                end
            end)
        end
    end
    if trial.GuideShown and not trial.Confirmed then return end
    if trial.ResponseWait then
        trial.ResponseWait = trial.ResponseWait - dt
        if trial.ResponseWait <= 0 then
            trial.ResponseWait = nil
            self:EnsurePracticeResponse(trial)
        end
    end
    if trial.Synchronizing then self:UpdateCounterResponse(trial, dt) end
    if trial.Synchronizing then return end
    if trial.ResponseWait or sameAction or self:IsDoingSkill(self._boss) or self:IsDoingSkill(self._player) then return end
    if not trial.GuideShown and not trial.MissingGuideLogged then
        trial.MissingGuideLogged = true
        XLog.Error("9045教学攻击在引导前退出，请按新技能警戒窗口检查ReactionTime，动作：" .. trial.Action)
    end
    if trial.GuideShown and not trial.Confirmed then return end
    self:SetAllowedKey(0)
    if trial.GuideShown then
        self:FinishPractice(trial.Name)
    else
        -- 仅攻击异常提前退出且没展示引导时重新演示，不以操作成败决定重试。
        trial.RetryTime = (trial.RetryTime or 0) + dt
        if trial.RetryTime >= self._cfg.RetryDelay then self:PrepareTrial() end
    end
end

-- 引导按键可能被UI消费或进入其他动作；保留已受理的正确响应，仅补发一次本步骤真实动作并记录结果。
function Level:EnsurePracticeResponse(trial)
    if self._boss == self._barad then
        self._proxy:AddThreat(self._boss, self._player, 0, 1)
        self._proxy:SetMaxThreatValueNpc(self._boss, self._player)
    end
    local hasAction, action = self._proxy:TryGetCurrentAction(self._player)
    local accepted = hasAction and action == trial.Config.Response
    if not accepted and not trial.CounterSucceeded and not trial.GuardObserved
        and (trial.Config.CounterTime or not self:IsDoingSkill(self._player)) then
        accepted = self._proxy:CastSkillActionToNpcNotCheck(self._player, trial.Config.Response, self._boss, 0, 0)
    end
    XLog.Warning("[9045教学诊断] " .. trial.Name .. "响应，原动作=" .. tostring(action)
        .. "，目标动作=" .. trial.Config.Response .. "，受理=" .. tostring(accepted)
        .. "，最高仇恨=" .. tostring(self._proxy:GetMaxThreatNpc(self._boss)))
end

-- 展示引导前冻结NPC，关卡逻辑继续；覆盖UI排队和引导关闭到下一次Update之间的跨帧空隙。
function Level:PausePracticeActors(trial)
    trial.ActorsPaused = true
    self._proxy:SetFightPerformTimeScale(0, 0, 0, false)
end

-- 解除本试次的NPC时停和玩家临时白名单；关卡销毁时框架也会回收该关卡的缩放状态。
function Level:ResumePracticeActors(trial)
    if not trial then return end
    if trial.PlayerUnpaused then
        self._proxy:SetFightPerformTimeScaleInfluence(1, self._player)
        trial.PlayerUnpaused = nil
    end
    if trial.ActorsPaused then
        self._proxy:SetFightPerformTimeScale(1, 0, 0, false)
        trial.ActorsPaused = nil
    end
    trial.Synchronizing = nil
end

-- 依据实际响应帧释放巴拉德；黄光匹配反制子弹，紫光确认格挡Buff存在；异常超时解除暂停。
function Level:UpdateCounterResponse(trial, dt)
    if trial.ResponseWait then return end
    trial.SynchronizeRemaining = trial.SynchronizeRemaining - dt
    if trial.SynchronizeRemaining <= 0 then
        XLog.Warning("[9045教学诊断] " .. trial.Name .. "响应动作或格挡Buff未正常推进，解除暂停")
        self:ResumePracticeActors(trial)
        return
    end
    local hasPlayerAction, playerAction = self._proxy:TryGetCurrentAction(self._player)
    local ok, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._player)
    if not hasPlayerAction or playerAction ~= trial.Config.Response or not ok then
        -- 响应未受理或进入了其他动作时仍释放演示，不能因弹刀失败卡住教学。
        self:ResumePracticeActors(trial)
        return
    end
    local bossOk, bossElapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._boss)
    if not bossOk then self:ResumePracticeActors(trial); return end
    local remaining = math.max(trial.Config.HitTime - bossElapsed, 0)
    local margin = math.min(trial.Config.CounterWindow * 0.5, 0.025)
    if elapsed >= math.max(trial.Config.CounterTime + margin - remaining, 0) then
        if trial.Name == "Purple" and not self._proxy:CheckBuffByKind(self._player, self._cfg.Diagnostic.GuardBuff) then
            return
        end
        XLog.Warning("[9045教学诊断] " .. trial.Name .. "释放BOSS，玩家动作帧=" .. elapsed
            .. "，BOSS动作帧=" .. bossElapsed .. "，预计命中剩余=" .. remaining)
        self:ResumePracticeActors(trial)
    end
end

-- 施加巴拉德教学Magic并校验8118导出的对应动作；观察到起手的本帧即可继续检查引导时间。
function Level:UpdateMagicPracticeStart(trial, dt)
    if not trial.Requested then
        if self:IsDoingSkill(self._boss) or self:IsDoingSkill(self._player) then return end
        trial.Requested = true
        trial.RequestElapsed = 0
        self._proxy:SetFightTarget(self._boss, self._player)
        self._proxy:ApplyMagic(self._boss, self._boss, trial.Config.Magic, 1)
        return
    end
    local hasAction, action = self._proxy:TryGetCurrentAction(self._boss)
    if hasAction and action == trial.Config.Action and self:IsDoingSkill(self._boss) then
        trial.Action = action
        trial.Started = true
        return
    end
    trial.RequestElapsed = trial.RequestElapsed + dt
    if trial.RequestElapsed >= self._cfg.MagicRequestTimeout and not trial.RequestMissingLogged then
        trial.RequestMissingLogged = true
        XLog.Error("9045巴拉德教学Magic未触发真实攻击，请战斗侧检查8118状态树导出与Buff入口，Magic：" .. trial.Config.Magic)
    end
end

-- 引导和动作结束后推进；黄光2先黑幕切七实再播9045106，颜色介绍仍等待实际亮光。
function Level:FinishPractice(name)
    if name == "Blue" then
        self._trial.AwaitingWrestle = true
        self:ResetPracticePositions()
        self:FillEnergy(self._player, ENpcAttrib.Life)
        self._proxy:SetLevelMemoryInt(self._cfg.Memory.WrestleRequest, self._trialSerial)
        return
    end
    self._trial = nil
    if name == "Red" then
        self:SetPhase(self._cfg.Phase.Yellow)
        self:ResetPracticePositions(function(owner)
            owner:BeginPractice("Light", true)
        end, false, false, true, "Light")
    elseif name == "Light" then
        self:ResetPracticePositions(function(owner) owner:BeginPractice("Heavy", true) end, false, false, true, "Heavy")
    elseif name == "Heavy" then
        self:SetPhase(self._cfg.Phase.Switch)
        self:ResetPracticePositions(function(owner)
            owner:ShowGuide(owner._cfg.Guide.Switch, function(level) level:BeginPractice("Purple", true) end)
        end, false, false, true, nil, self._cfg.Npc.Nanami)
    elseif name == "Purple" then
        self:SwitchToWhiteDragon()
    end
end

-- 紫光结束在黑幕下替换白龙，淡出时播放加载特效；保留转场结束后的3秒等待再开始蓝光。
function Level:SwitchToWhiteDragon()
    self:SetPhase(self._cfg.Phase.Blue)
    self:ResetPracticePositions(function(owner)
        owner._bossSwitchRemaining = owner._cfg.BossSwitchDelay
    end, true, true, true)
end

-- 首次连点前回满玩家血量，QTE结果确定即播胜负台词；失败首句播完收尾，成功保留原生结束时序，Abort重演蓝光。
---@param command string 角力通知类型。
---@param args table 原生角力通知参数。
---@return nil
function Level:HandleWrestleNotice(command, args)
    if args.BossUUID ~= self._boss or args.TRoleUUID ~= self._player or args.WrestleId ~= self._cfg.WrestleId then return end
    local p = self._cfg.Phase
    if command == "WrestleStart" and self._phase == p.Blue and self._trial then
        self._wrestleStarted = true
        self._wrestleResultGuideShown = false
        self._wrestleResultGuideFinished = false
        self:SetPhase(p.Clash)
    elseif command == "WrestleStage" and self._phase == p.Clash and self._wrestleStarted then
        if args.Stage == EWrestle2Stage.Clash or args.Stage == EWrestle2Stage.Punish then
            if not self._clashGuideShown then
                self._clashGuideShown = true
                -- 蓝光格挡可提前接入而跳过演示后的复位；首次连点前回满血，避免残留1血立即判负。
                self:FillEnergy(self._player, ENpcAttrib.Life)
                self:SetAllowedKey(ENpcOperationKey.Wrestle2ClashClick)
                self:ShowGuide(self._cfg.Guide.Clash)
            end
        else
            self:SetAllowedKey(0)
        end
    elseif command == "WrestleResult" and self._phase == p.Clash and self._wrestleStarted then
        if args.Result == EWrestle2Result.Success or args.Result == EWrestle2Result.Fail then
            self:SetAllowedKey(0)
            self:ShowWrestleResultGuide(args.Result == EWrestle2Result.Success)
        end
    elseif command == "WrestleEnd" and self._phase == p.Clash and self._wrestleStarted then
        self._wrestleStarted = false
        if args.Result == EWrestle2Result.Success then
            self:EndTutorial(true)
        elseif args.Result == EWrestle2Result.Fail then
            self:EndTutorial(false)
        else
            self._clashGuideShown = false
            self:BeginPractice("Blue")
        end
    end
end

-- 结束角力教学并解除缩放和进行标记；失败可由首句台词回调提前结束，胜负均接胜利告别。
---@param success boolean 原生角力是否成功。
---@return nil
function Level:EndTutorial(success)
    if self._phase >= self._cfg.Phase.End then
        return
    end
    self:ResumePracticeActors(self._trial)
    self._trial = nil
    self._wrestleStarted = false
    self:SetPhase(self._cfg.Phase.End)
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.Result, success and 1 or 2)
    self._proxy:DestroyAllMissileDependOnLauncher(self._boss)
    self:ShowWrestleResultGuide(success) -- 未收到结果事件时沿用结束事件保底，已播放的台词不重播。
    self:TryFinishWrestleResult()
end

-- QTE结果确定时仅播放一次胜负台词；失败播完立即收尾，成功仍等待原生角力结束，派生不阻塞。
---@param success boolean 原生角力是否成功。
---@return nil
function Level:ShowWrestleResultGuide(success)
    if self._wrestleResultGuideShown then
        return
    end
    self._wrestleResultGuideShown = true
    self:ShowGuide(success and self._cfg.Guide.Success or self._cfg.Guide.Fail, function(owner)
        owner._wrestleResultGuideFinished = true
        if not success and owner._phase == owner._cfg.Phase.Clash then
            owner:EndTutorial(false)
        else
            owner:TryFinishWrestleResult()
        end
    end)
end

-- 已进入收尾且结果台词结束后统一胜利告别；失败可由台词回调提前进入收尾。
---@return nil
function Level:TryFinishWrestleResult()
    if self._phase ~= self._cfg.Phase.End or not self._wrestleResultGuideFinished then
        return
    end
    self:StartVictoryFarewell()
end

-- 结果台词播完后统一胜利结算一次，失败不等待动作结束、成功保留结束时序；保护玩家并发布9021114。
---@return nil
function Level:StartVictoryFarewell()
    if self._settled then
        return
    end
    self._settled = true
    Settlement.Settle(self._proxy, true, nil)
    self._proxy:ApplyMagic(self._player, self._player, self._cfg.Victory.PlayerInvincibleMagic, 1)
    self:SetPhase(self._cfg.Phase.Victory)
    self:ShowGuide(self._cfg.Guide.End, function(owner)
        owner:ScheduleVictoryExit()
    end)
end

-- 收尾台词结束后启动3秒退出横幅；本端实际播放切关屏幕特效2秒后再由Update结束战斗。
function Level:ScheduleVictoryExit()
    if self._victoryExitScheduled or self._fightFinished then return end
    self._victoryExitScheduled = true
    self._proxy:SetLevelMemoryInt(self._cfg.Memory.ExitStage, 1)
end

-- 使用当前能量上限补满，本关锁血保护避免重试死亡；不改变账号角色等级或真实养成。
function Level:FillEnergy(npc, attrib)
    self._proxy:ChangeAttribValue(npc, attrib,
        self._proxy:GetNpcAttribMaxValue(npc, attrib) - self._proxy:GetNpcAttribValue(npc, attrib), 0)
end

return Level
