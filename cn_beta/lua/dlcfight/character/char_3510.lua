--v1
local Base = require("Common/XFightBase")

local EnemyCamp = ENpcCampType.Camp1

local hideSwordBuffId = 3510005 -- 隐藏 Mb1AriusMd010003Blade

---Boss阶段标记：外部添加后，准备对应阶段技能轴并开启AI。
local PhaseBuffIds = {
    [3510001] = 1,
    [3510002] = 2,
}

---正式开战BGM：音频表已配置循环Cue；收到阶段标记并锁定有效玩家后才播放。
local PhaseBgmCueIds = { [1] = 8765, [2] = 8766 }
local PhaseBgmBuffIds = { [1] = 3510001, [2] = 3510002 }

---玩家标识 Buff：场上带其中之一（含其二阶段变体）的 Npc 才被认作玩家，作为亚利乌斯的目标。
local PlayerBuffIds = { 3508001, 3508002 }

---大能量球死亡后直接通知缓存玩家传送；延迟从死亡/被击破事件开始，单位秒。
local TELEPORT_DELAY_SECONDS = 0.35
local PLAYER_TARGET_SEARCH_INTERVAL = 0.2
local TELEPORT_MAGIC_BY_MISSILE_ID = {
    [3510107] = 3508009, -- 一阶段大能量球：近处
    [3510108] = 3508010, -- 二阶段大能量球：中处
}

---关卡通过 SetPhase(1/2) 手动切阶段；阶段内按数组顺序释放，最后一招放完不再循环。
---interval 是当前动作结束后的等待，单位秒；cooldown 从成功释放时计时。
---带 waitMissileId 的动作先等本次对应主弹全部死亡，再等待该动作的 interval。
---最后一招的 interval 作为该阶段收尾等待的默认值，可用 SetPhaseEndCallback 覆盖。
local PhaseSkillSequences = {
    [1] = {
        { skillActionId = 3510011, initialCooldown = 2, cooldown = 0, interval = 0.6 },
        { skillActionId = 3510012, initialCooldown = 0, cooldown = 0, interval = 0.6 },
        { skillActionId = 3510013, initialCooldown = 0, cooldown = 0, interval = 0.6 },
        { skillActionId = 3510014, initialCooldown = 0, cooldown = 0, interval = 3, waitMissileId = 3510107 },
        { skillActionId = 3510015, initialCooldown = 0, cooldown = 0, interval = 0.6 },
        { skillActionId = 3510016, initialCooldown = 0, cooldown = 0, interval = 0.6 },
        { skillActionId = 3510017, initialCooldown = 0, cooldown = 0, interval = 3 },
    },
    [2] = {
        { skillActionId = 3510021, initialCooldown = 0, cooldown = 0, interval = 0.6 },
        { skillActionId = 3510022, initialCooldown = 0, cooldown = 0, interval = 3, waitMissileId = 3510108 },
        { skillActionId = 3510023, initialCooldown = 0, cooldown = 0, interval = 0.6 },
        { skillActionId = 3510024, initialCooldown = 0, cooldown = 0, interval = 4.5 },
    },
}

---定时强制释放模式配置。skillActionId 为 0 时，该模式不释放技能。
---initialDelay、interval 单位为秒；首次释放从战斗开始计时。
local TimedForceSkill = {
    skillActionId = 3510023, -- 测试强制模式默认关闭，避免每3秒打断两阶段动作。
    initialDelay = 3,
    interval = 25,
}

---7.0空战亚利乌斯两阶段（维罗妮卡占位）
---初始没有目标：直到场上出现带 3508001/3508002 Buff 的玩家，才锁定为目标并正式开始执行 AI。
---@class XChar3510 : XFightBase
---@field _haveCharInitialized boolean 首帧角色初始化是否完成
---@field _pendingPhaseBuffId number|false 首帧初始化前收到的阶段标记
---@field _playerTargetUUID number|nil 首次找到后固定缓存的玩家UUID
---@field _teleportMissiles table<number, table>|nil 已记录的大能量球及其目标
---@field _teleportTimerTasks table<number, boolean>|nil 待执行的死亡传送计时器
local XChar3510 = XDlcScriptManager.RegCharScript(3510, "XChar3510", Base)

XChar3510.SkillCastType = {
    Sequence = 1,
    TimedForce = 2,
}

---首帧角色初始化：补出生Buff并执行原ScriptInit逻辑。
---@return nil
function XChar3510:CharInit()
    if not self._proxy:TryQueryBuffLevel(self._uuid, 1000418) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000418, 1, 0, 0)
    end
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3510000) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3510000, 1, 0, 0)
    end
    if not self._proxy:TryQueryBuffLevel(self._uuid, 3510005) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 3510005, 1, 0, 0)
    end
    -- 开局添加通用锁1血 Buff；重新获得控制权时只补缺失的 Buff。
    if not self._proxy:TryQueryBuffLevel(self._uuid, 1000446) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000446, 1)
    end
    --self:SetMonsterAiOpen(false)
    -- 正式 AI：按 PhaseSkillSequences 顺序释放；TimedForce 仅保留给单招测试。
    self:SetSkillCastType(XChar3510.SkillCastType.Sequence)
    self._proxy:AddNpcFlag(self._uuid, ENpcFlag.ForbidCheckOnAir) --去掉地空检查
    self._proxy:SetNpcGravity(self._uuid, 0, 0) --清空重力
    self._proxy:NpcStopMove(self._uuid)
    self._proxy:AbortAction(self._uuid, true)
    -- 新生成Boss默认关闭AI，等待外部添加3510001/3510002阶段标记。
    -- 重新获得控制权时保留已明确设置的开关状态。
    if self.isMonsterAiOpen == nil then
        self:SetMonsterAiOpen(false)
    end
    if not self._sequencePhase then
        self:SetPhase(PhaseSkillSequences[self.phase] and self.phase or 1)
    else
        self._nextCastTime = nil
    end
    self._timedForceNextCastTime = self._timedForceNextCastTime
            or self._proxy:GetFightTime() + TimedForceSkill.initialDelay
    --self:SetMonsterAiOpen(false)
    self._haveCharInitialized = true
    local phaseBuffId = self._pendingPhaseBuffId
    self._pendingPhaseBuffId = false
    if phaseBuffId and self._proxy:TryQueryBuffLevel(self._uuid, phaseBuffId) then
        self:OnNpcAddBuffEvent(self._uuid, self._uuid, phaseBuffId)
    end
end

function XChar3510:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._haveCharInitialized = false
    self._pendingPhaseBuffId = false
    self:ClearDeathTeleportNotifications()
    self._playerTargetUUID = nil
    self._nextPlayerTargetSearchTime = nil
    self._airCombatPendingDialogue = {}
end

---切换阶段并重置到该阶段第一招；不打断当前动作，完成后再开始新序列。
---重复设置同一阶段不重置；forceRestart 为 true 时即使已是该阶段也重置。
---兼容关卡直接修改 self.phase 的旧写法。
---@param phase number 1或2
---@param forceRestart boolean|nil
---@return boolean
function XChar3510:SetPhase(phase, forceRestart)
    local sequence = PhaseSkillSequences[phase]
    if not sequence then
        return false
    end
    if self._sequencePhase == phase and not forceRestart then
        self.phase = phase
        return true
    end
    if self._sequencePhase ~= phase then
        self._airCombatPendingDialogue = {}
    end
    self:ClearDeathTeleportNotifications()
    self.phase = phase
    self._sequencePhase = phase
    self._skillIndex = 1
    self._skillReadyTimeById = {}
    self._nextCastTime = nil
    self:_resetSequenceEndState()
    self:ClearMissileSequenceWait()
    local fightTime = self._proxy:GetFightTime()
    for _, skillConfig in ipairs(sequence) do
        self._skillReadyTimeById[skillConfig.skillActionId] = fightTime + skillConfig.initialCooldown
    end
    return true
end

---设置亚利乌斯怪物 AI 开关；关闭后不释放技能，未缓存玩家时仍由Tick查找。
---@param isOpen boolean
function XChar3510:SetMonsterAiOpen(isOpen)
    if self._haveCharInitialized and isOpen and not self._proxy:TryQueryBuffLevel(self._uuid, hideSwordBuffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, hideSwordBuffId, 1)
    end
    self.isMonsterAiOpen = isOpen
    if not isOpen then
        self._nextCastTime = nil
    end
end

---设置亚利乌斯的技能释放模式。
---@param castType number XChar3510.SkillCastType
function XChar3510:SetSkillCastType(castType)
    if castType == XChar3510.SkillCastType.Sequence
        or castType == XChar3510.SkillCastType.TimedForce then
        if self.skillCastType ~= castType then
            self:ClearMissileSequenceWait()
        end
        self.skillCastType = castType
        self._nextCastTime = nil
    end
end

---注册“当前阶段 Sequences 技能全部放完 -> 等待 interval -> 执行函数”的接口。
---一二阶段各自独立注册，重复注册同一阶段会覆盖；计时从最后一招释放成功那一刻开始。
---interval 传 nil 时，沿用该阶段最后一招的 interval 作为默认收尾等待。
---@param phase number 1 或 2
---@param interval number|nil 收尾等待时间，单位秒
---@param callback function|nil 形如 function(char, phase) end；传 nil 表示只停止循环、不执行逻辑
---@return boolean 是否注册成功
function XChar3510:SetPhaseEndCallback(phase, interval, callback)
    if not PhaseSkillSequences[phase] then
        return false
    end
    if callback ~= nil and type(callback) ~= "function" then
        return false
    end
    self._phaseEndConfig = self._phaseEndConfig or {}
    self._phaseEndConfig[phase] = {
        interval = interval,
        callback = callback,
    }
    return true
end

---清空当前阶段的收尾状态。
function XChar3510:_resetSequenceEndState()
    self._sequenceFinished = false
    self._sequenceEndFired = false
    self._sequenceEndTime = nil
end

---取当前阶段收尾等待：优先用注册时的 interval，否则用该阶段最后一招的 interval。
---@return number
function XChar3510:GetPhaseSequenceEndInterval()
    local config = self._phaseEndConfig and self._phaseEndConfig[self._sequencePhase]
    if config and config.interval then
        return math.max(0, config.interval)
    end
    local sequence = PhaseSkillSequences[self._sequencePhase]
    local lastSkillConfig = sequence and sequence[#sequence]
    return lastSkillConfig and lastSkillConfig.interval or 0
end

---阶段序列放完后接管 Update：等待 interval 并执行一次阶段结束逻辑，期间不再释放技能。
---@return boolean true 表示本帧已由收尾流程接管
function XChar3510:UpdatePhaseSequenceEnd()
    if not self._sequenceFinished then
        return false
    end
    if self._sequenceEndFired then
        return true
    end
    if self._proxy:GetFightTime() < self._sequenceEndTime
        or not self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        return true
    end
    self._sequenceEndFired = true
    local config = self._phaseEndConfig and self._phaseEndConfig[self._sequencePhase]
    if config and config.callback then
        config.callback(self, self._sequencePhase)
    else
        self:OnPhaseSequenceEnd(self._sequencePhase)
    end
    return true
end

---阶段收尾等待结束后的默认入口；未注册回调时调用，可在本脚本或关卡里覆写。
---@param phase number
function XChar3510:OnPhaseSequenceEnd(phase)
    self:SetMonsterAiOpen(false) --关闭AI
    if phase == 1 then
        self._proxy:SendCombatSignal(self._uuid, 9) --一阶段结束标记备进QTE
    end
    if phase == 2 then
        self._proxy:SendCombatSignal(self._uuid, 10) --二阶段结束标记准备进QTE
    end
end

---重新武装当前阶段序列，供收尾回调里再循环一轮时调用。
---@return boolean
function XChar3510:RestartPhaseSequence()
    local sequence = PhaseSkillSequences[self._sequencePhase]
    if not sequence then
        return false
    end
    self._skillReadyTimeById = self._skillReadyTimeById or {}
    self._skillIndex = 1
    self._nextCastTime = nil
    self:_resetSequenceEndState()
    self:ClearMissileSequenceWait()
    local fightTime = self._proxy:GetFightTime()
    for _, skillConfig in ipairs(sequence) do
        self._skillReadyTimeById[skillConfig.skillActionId] = fightTime
    end
    return true
end

---注册本脚本需要监听的世界事件。
function XChar3510:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) -- OnNpcAddBuffEvent
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.SceneObjectHpChanged)
end

---只使用已有事件字段；场景物仍在受击事件派发时存在，可查询其当前模板。
function XChar3510:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.SceneObjectHpChanged
        and eventArgs.OldHp > 0 and eventArgs.NewHp <= 0
        and eventArgs.LauncherUUID == self:GetMarkedPlayerTarget()
        and self._proxy:GetLocalPlayerNpcId() > 0 then
        local fight = CS.StatusSyncFight.XFightClient.FightInstance
        local sceneObject = fight and fight.CurrentLevel:GetActor(eventArgs.SceneObjectUUID)
        -- 血量归零才算一阶段大能量球被击破；寿命结束不触发这句。
        if sceneObject and sceneObject.TemplateId == 3510107 then
            self:RequestAirCombatDialogue(67, 1)
        end
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

---切阶段、重获控制或终止时取消旧传送，避免上一阶段的子弹迟到后传送玩家。
function XChar3510:ClearDeathTeleportNotifications()
    for taskId in pairs(self._teleportTimerTasks or {}) do
        self._proxy:RemoveTimerTask(taskId)
    end
    self._teleportTimerTasks = {}
    self._teleportMissiles = {}
end

---只缓存本Boss生成的两种传送大能量球；检测弹不参与传送计时。
function XChar3510:TrackDeathTeleportMissile(missileUUID)
    if not self._haveCharInitialized then return end
    local found, missileId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local magicId = found and TELEPORT_MAGIC_BY_MISSILE_ID[missileId]
    if not magicId then return end
    if missileId == 3510107 then
        self:RequestAirCombatDialogue(66, 1)
    elseif missileId == 3510108 then
        self:RequestAirCombatDialogue(74, 2)
    end
    local targetUUID = self:GetMarkedPlayerTarget()
    if not targetUUID then
        XLog.Warning("[3510Teleport] 大能量球生成时未找到带标记Buff的玩家：", missileId)
        return
    end
    self._teleportMissiles = self._teleportMissiles or {}
    self._teleportMissiles[missileUUID] = {
        missileId = missileId,
        targetUUID = targetUUID,
        magicId = magicId,
    }
end

---每颗已记录的大能量球仅安排一次传送；直接施加传送标记，不经过检测弹碰撞。
function XChar3510:ScheduleDeathTeleport(missileUUID)
    local notification = self._teleportMissiles and self._teleportMissiles[missileUUID]
    if not notification then return end
    self._teleportMissiles[missileUUID] = nil
    self._teleportTimerTasks = self._teleportTimerTasks or {}
    local taskId
    taskId = self._proxy:AddTimerTask(TELEPORT_DELAY_SECONDS, function()
        if not self._teleportTimerTasks[taskId] then return end
        self._teleportTimerTasks[taskId] = nil
        if not self._haveCharInitialized or not self._proxy:CheckNpc(self._uuid)
            or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
            or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying)
            or not self:IsEnemyTargetValid(notification.targetUUID) then return end
        self._proxy:ApplyMagic(self._uuid, notification.targetUUID, notification.magicId, 1, 0, 0)
        if XMain.IsDebug then
            XLog.Warning("[3510Teleport] 大能量球死亡后延迟传送：", notification.missileId,
                notification.targetUUID, notification.magicId, TELEPORT_DELAY_SECONDS)
        end
    end)
    if taskId and taskId > 0 then
        self._teleportTimerTasks[taskId] = true
    else
        XLog.Warning("[3510Teleport] 创建死亡传送计时器失败：", notification.missileId)
    end
end

---阶段重置或模式切换时清理等待；不修改关卡控制的 AI 开关。
function XChar3510:ClearMissileSequenceWait()
    self._missileSequenceWait = nil
    self._skipNextSkillInterval = false
end

---释放前建立等待，兼容动作在 CastActionToTarget 内立即生成子弹。
function XChar3510:BeginMissileSequenceWait(skillConfig)
    if not skillConfig.waitMissileId then return end
    self._missileSequenceWait = {
        actionId = skillConfig.skillActionId,
        missileId = skillConfig.waitMissileId,
        interval = math.max(0, skillConfig.interval),
        missiles = {},
        count = 0,
        hasMissile = false,
    }
end

---按主弹配置、动作 ID 和本次 CastId 筛选；检测弹和其他释放批次不参与。
function XChar3510:OnMissileCreateEvent(missileUUID)
    local found, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    local valid, actionId, castId = self._proxy:GetMissileActionId(missileUUID)
    -- 现有事件没有Launcher字段，按大能量球的动作和本Boss本次CastId筛选。
    local ballActionId = templateId == 3510107 and 3510014 or templateId == 3510108 and 3510022
    if found and valid and ballActionId and actionId == ballActionId and castId >= 0
        and castId == self._proxy:GetNpcSkillActionCastId(self._uuid, ballActionId) then
        self:TrackDeathTeleportMissile(missileUUID)
    end
    local wait = self._missileSequenceWait
    if not wait or wait.missiles[missileUUID] then return end
    if not found or templateId ~= wait.missileId then return end
    local expectedCastId = wait.castId
        or self._proxy:GetNpcSkillActionCastId(self._uuid, wait.actionId)
    if not valid or actionId ~= wait.actionId or castId ~= expectedCastId
        or expectedCastId < 0 then return end
    wait.missiles[missileUUID] = true
    wait.count = wait.count + 1
    wait.hasMissile = true
    wait.lastDeathTime = nil
end

---命中、击破和寿命结束统一由死亡事件移除已记录的子弹 UUID。
function XChar3510:OnMissileDeadEvent(missileUUID)
    self:ScheduleDeathTeleport(missileUUID)
    local wait = self._missileSequenceWait
    if not wait or not wait.missiles[missileUUID] then return end
    wait.missiles[missileUUID] = nil
    wait.count = wait.count - 1
    if wait.count == 0 then
        wait.lastDeathTime = self._proxy:GetFightTime()
    end
end

---停止推进技能轴，直到动作结束、主弹全部死亡且该动作 interval 到期。
function XChar3510:UpdateMissileSequenceWait()
    local wait = self._missileSequenceWait
    if not wait then return false end
    if not self._proxy:CheckNpcCurActionIsDone(self._uuid) or wait.count > 0 then
        return true
    end
    if not wait.lastDeathTime then
        -- 动作被打断或没有成功生成主弹时，从动作结束起等待，避免 AI 永久挂起。
        wait.lastDeathTime = self._proxy:GetFightTime()
        if not wait.hasMissile then
            XLog.Warning("[3510AI] 动作未生成等待主弹，改为动作结束后等待：", wait.actionId, wait.missileId)
        end
    end
    local fightTime = self._proxy:GetFightTime()
    if fightTime < wait.lastDeathTime + wait.interval then return true end
    self._missileSequenceWait = nil
    -- 已等过特殊动作的 interval，不再追加下一条技能的普通 interval。
    self._skipNextSkillInterval = true
    self._nextCastTime = fightTime
    return false
end

---监听 Buff 添加：显示剑时清理隐藏剑；阶段标记准备技能轴并开启AI。
---@param casterNpcUUID number 添加Buff的发起者UUID
---@param npcUUID number 被添加Buff的NpcUUID
---@param buffId number Buff表Id
---@param buffKinds table
---@param buffUUId number
function XChar3510:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid then
        return
    end
    if not self._haveCharInitialized and PhaseBuffIds[buffId] then
        self._pendingPhaseBuffId = buffId
        return
    end

    -- 显示剑 Buff 添加时，清理仍残留的隐藏剑 Buff（3510005 的 Kind 同号）。
    if buffId == 3510006 then
        if self._proxy:CheckBuffByKind(self._uuid, 3510005) then
            self._proxy:RemoveBuff(self._uuid, 3510005)
        end
        return
    end

    local phase = PhaseBuffIds[buffId]
    if not phase then
        return
    end

    -- 先重置技能序列和等待状态；找到有效玩家后才正式开始攻击。
    self:SetPhase(phase, true)
    self._aiStarted = false
    self:SetMonsterAiOpen(true)
end

---@param dt number
function XChar3510:Update(dt)
    Base.Update(self, dt)
    if not self._haveCharInitialized then
        self:CharInit()
    end
    self:UpdateMarkedPlayerTarget()
    if self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying) then
        self:ClearPhaseBgm()
    end
    if dt ~= 0 then self:FlushAirCombatDialogueRequests() end
    if dt == 0 or not self.isMonsterAiOpen then
        return
    end

    if self.phase ~= self._sequencePhase then
        if not self:SetPhase(self.phase) then
            self.phase = self._sequencePhase
        end
    end

    if self:UpdateMissileSequenceWait() then return end

    -- 当前阶段序列已放完：等待 interval 后执行一次阶段结束逻辑，期间不再释放技能
    if self:UpdatePhaseSequenceEnd() then
        return
    end

    local targetUUID = self:GetValidTarget()
    if not targetUUID then
        -- 场上还没有带玩家标识 Buff 的目标：保持待机，AI 不正式开始
        self._nextCastTime = nil
        return
    end
    if self._proxy:GetFightTargetId(self._uuid) ~= targetUUID then
        self._proxy:SetFightTarget(self._uuid, targetUUID)
    end

    if not self._aiStarted then
        self:_OnAiStart(targetUUID)
    end

    if self.skillCastType == XChar3510.SkillCastType.Sequence then
        self:TryCastNextSkill(targetUUID)
    elseif self.skillCastType == XChar3510.SkillCastType.TimedForce then
        self:TryCastTimedForceSkill(targetUUID)
    end
end

---首次锁定到带玩家标识 Buff 的目标：从这一刻起才算正式开始执行 AI。
---启动时把当前阶段技能轴重置到第一招，开场等待从锁定那一刻开始计时。
---@param targetUUID number
function XChar3510:_OnAiStart(targetUUID)
    self._aiStarted = true
    self:SetPhase(self.phase, true)
    self:PlayPhaseBgm()
end

---BGM走客户端全局战斗音乐通道；阶段切换立即结束旧请求，避免两曲同时播放。
---同阶段重复标记/AI重启不重播，不影响CV台词通道。
function XChar3510:PlayPhaseBgm()
    local cueId = PhaseBgmCueIds[self._sequencePhase]
    if not cueId or self._phaseBgmCueId == cueId then return end
    local buffId = PhaseBgmBuffIds[self._sequencePhase]
    if not self.isMonsterAiOpen or not self._aiStarted
        or not self._proxy:TryQueryBuffLevel(self._uuid, buffId) then return end
    if self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying) then return end
    -- 显式清除上一首；淡出为0，停止后才发起新曲，不做交叉淡入淡出。
    local otherCueId = self._sequencePhase == 1 and PhaseBgmCueIds[2] or PhaseBgmCueIds[1]
    self._proxy:StopMusic(otherCueId, 0)
    self._proxy:PlayMusicInOut(cueId, 0, -1, -1, -1, 0, 0)
    self._phaseBgmCueId = cueId
end

---退出Boss脚本时结束该脚本来源的两首阶段BGM，避免战斗结束后残留。
function XChar3510:ClearPhaseBgm()
    if not self._phaseBgmCueId then return end
    self._proxy:StopMusic(PhaseBgmCueIds[1], 0)
    self._proxy:StopMusic(PhaseBgmCueIds[2], 0)
    self._phaseBgmCueId = nil
end

---按实际成功起手事件触发，兼容技能轴及外部强制释放。
function XChar3510:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then return end
    if skillActionId == 3510015 then
        self:RequestAirCombatDialogue(68, 1)
    elseif skillActionId == 3510017 then
        self:RequestAirCombatDialogue(69, 1)
    elseif skillActionId == 3510023 then
        self:RequestAirCombatDialogue(75, 2)
    end
end

---Boss只请求台词，由3508本地队列统一播；玩家首帧未就绪时保留请求重试。
function XChar3510:RequestAirCombatDialogue(row, phase)
    if self._sequencePhase ~= phase then return end
    self._airCombatPendingDialogue = self._airCombatPendingDialogue or {}
    for _, request in ipairs(self._airCombatPendingDialogue) do
        if request.row == row then return end
    end
    self._airCombatPendingDialogue[#self._airCombatPendingDialogue + 1] = { row = row, phase = phase }
    self:FlushAirCombatDialogueRequests()
end

function XChar3510:FlushAirCombatDialogueRequests()
    local pending = self._airCombatPendingDialogue
    if not pending or #pending == 0 then return end
    local playerUUID = self:GetMarkedPlayerTarget()
    if not playerUUID then return end
    local playerScript = self._proxy:GetActorScriptObject(EScriptType.Npc, playerUUID, 3508)
    if not playerScript or not playerScript.QueueAirCombatDialogueRows then return end
    for i = #pending, 1, -1 do
        if pending[i].phase ~= self._sequencePhase then table.remove(pending, i) end
    end
    while #pending > 0 do
        local request = pending[1]
        if not playerScript:QueueAirCombatDialogueRows({ request.row }, request.phase) then return end
        table.remove(pending, 1)
    end
end

---目标是否带玩家标识 Buff（3508001/3508002 任一）。
---@param targetUUID number
---@return boolean
function XChar3510:HasPlayerBuff(targetUUID)
    if not targetUUID or targetUUID == 0 then
        return false
    end
    for _, buffId in ipairs(PlayerBuffIds) do
        if self._proxy:TryQueryBuffLevel(targetUUID, buffId) then
            return true
        end
    end
    return false
end

---仅由Tick查找玩家：未找到时持续尝试，首次找到后固定缓存，不再重新查找。
function XChar3510:UpdateMarkedPlayerTarget()
    if self._playerTargetUUID then return end
    local fightTime = self._proxy:GetFightTime()
    if self._nextPlayerTargetSearchTime and fightTime < self._nextPlayerTargetSearchTime then
        return
    end
    self._nextPlayerTargetSearchTime = fightTime + PLAYER_TARGET_SEARCH_INTERVAL
    self._playerTargetUUID = self:FindEnemyTarget()
end

---只读取已缓存的玩家；失效时停止使用，不触发重新查找或替换UUID。
---@return number|nil targetUUID
function XChar3510:GetMarkedPlayerTarget()
    if self:IsEnemyTargetValid(self._playerTargetUUID) then
        return self._playerTargetUUID
    end
    return nil
end

---@return number|nil targetUUID
function XChar3510:GetValidTarget()
    return self:GetMarkedPlayerTarget()
end

---从阵营 1 的敌人中选择 UUID 最小的有效目标，避免遍历顺序影响目标选择。
---@return number|nil targetUUID
function XChar3510:FindEnemyTarget()
    local selectedTargetUUID = nil
    local npcUUIDList = self._proxy:GetNpcList()
    for _, npcUUID in pairs(npcUUIDList) do
        if self:IsEnemyTargetValid(npcUUID)
            and (not selectedTargetUUID or npcUUID < selectedTargetUUID) then
            selectedTargetUUID = npcUUID
        end
    end
    return selectedTargetUUID
end

---@param targetUUID number|nil
---@return boolean
function XChar3510:IsEnemyTargetValid(targetUUID)
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid or not self._proxy:CheckNpc(targetUUID) then
        return false
    end
    if self._proxy:GetNpcCamp(targetUUID) ~= EnemyCamp then
        return false
    end
    if not self:HasPlayerBuff(targetUUID) then
        return false
    end
    if self._proxy:CheckNpcAction(targetUUID, ENpcAction.Death)
        or self._proxy:CheckNpcAction(targetUUID, ENpcAction.Dying) then
        return false
    end
    return true
end

---@param targetUUID number
function XChar3510:TryCastNextSkill(targetUUID)
    local sequence = PhaseSkillSequences[self._sequencePhase]
    local skillConfig = sequence and sequence[self._skillIndex]
    if not skillConfig then
        return
    end

    local fightTime = self._proxy:GetFightTime()
    if fightTime < self._skillReadyTimeById[skillConfig.skillActionId] then
        self._nextCastTime = nil
        return
    end
    if not self:CheckSkillCastCondition(skillConfig.skillActionId) then
        self._nextCastTime = nil
        return
    end
    if not self._nextCastTime then
        if self._skipNextSkillInterval then
            self._nextCastTime = fightTime
        else
            self._nextCastTime = fightTime + skillConfig.interval
            return
        end
    end
    if fightTime < self._nextCastTime then
        return
    end

    self:BeginMissileSequenceWait(skillConfig)
    if self._proxy:CastActionToTarget(self._uuid, skillConfig.skillActionId, targetUUID) then
        if self._missileSequenceWait then
            self._missileSequenceWait.castId = self._proxy:GetNpcSkillActionCastId(self._uuid, skillConfig.skillActionId)
        end
        self:OnSkillCastSuccess(skillConfig, fightTime)
    elseif skillConfig.waitMissileId then
        self._missileSequenceWait = nil
    end
end

---技能成功释放后处理 CD、下一次释放等待和顺序推进。
---@param skillConfig table
---@param fightTime number
function XChar3510:OnSkillCastSuccess(skillConfig, fightTime)
    self._skipNextSkillInterval = false
    self._skillReadyTimeById[skillConfig.skillActionId] = fightTime + skillConfig.cooldown
    self._nextCastTime = nil
    local sequence = PhaseSkillSequences[self._sequencePhase]
    if self._skillIndex >= #sequence then
        -- 最后一招释放成功：进入阶段收尾，不再循环释放技能
        self._sequenceFinished = true
        self._sequenceEndFired = false
        self._sequenceEndTime = fightTime + self:GetPhaseSequenceEndInterval()
        return
    end
    self._skillIndex = self._skillIndex + 1
end

---到定时点后，先强制打断当前行为，再无条件对目标释放配置的动作。
---@param targetUUID number
function XChar3510:TryCastTimedForceSkill(targetUUID)
    if TimedForceSkill.skillActionId <= 0 then
        return
    end

    local fightTime = self._proxy:GetFightTime()
    if fightTime < self._timedForceNextCastTime then
        return
    end

    self._proxy:AbortAction(self._uuid, true)
    if self._proxy:CastSkillActionToNpcNotCheck(
        self._uuid, TimedForceSkill.skillActionId, targetUUID, 0, 0) then
        self:OnTimedForceSkillCastSuccess(fightTime)
    end
end

---定时强制技能释放成功后，记录下一次释放时间。
---@param fightTime number
function XChar3510:OnTimedForceSkillCastSuccess(fightTime)
    self._timedForceNextCastTime = fightTime + TimedForceSkill.interval
end

---参考 XRelinkMonsterBase 的技能条件，只保留当前序列 AI 需要的动作与状态检查。
---@param skillActionId number
---@return boolean
function XChar3510:CheckSkillCastCondition(skillActionId)
    if not self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        return false
    end
    if not self._proxy:CheckCanCastSkill(self._uuid) then
        return false
    end
    if self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Death)
        or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Dying)
        or self._proxy:CheckNpcFullActionState(self._uuid, ENpcAction.Born, -1) then
        return false
    end
    return self._proxy:CheckNpcActionCondition(self._uuid, skillActionId)
end

function XChar3510:Terminate()
    self:ClearPhaseBgm()
    self._haveCharInitialized = false
    self._pendingPhaseBuffId = false
    self:ClearMissileSequenceWait()
    self:ClearDeathTeleportNotifications()
    self._playerTargetUUID = nil
    self._nextPlayerTargetSearchTime = nil
    self._airCombatPendingDialogue = {}
    Base.Terminate(self)
end

return XChar3510
