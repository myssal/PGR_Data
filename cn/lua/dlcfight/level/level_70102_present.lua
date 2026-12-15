--v12
-- 【70102 关卡流程】
-- 沧龙战节点运行并且编队加载完成后，初始化指挥官 PT、关卡技能和卡俄斯控制交接。
-- 指挥官切入卡俄斯后暂停状态树、添加 8025054；有二翅标记时以 7013007 登场，否则释放 7013501。
-- 沧龙战中卡俄斯永久锁 1 血；非玩家主控时永久无敌，玩家接管时移除无敌。
-- 沧龙达到斩杀血线时打断战斗，节点 44 先播演出；节点 49 再回归指挥官并通知任务。
-- 本文件处理关卡表现；技能组、试用角色和任务节点的正式配置仍需在对应配置中维护。
local Base = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightLevelBase_Present")
local BtRuntimeQuery = CS.StatusSyncFight.LevelManager.BehaviorTree.XBtRuntimeQuery
local ECharSwitchMode = CS.StatusSyncFight.ECharSwitchMode
local EHaru2PTState = CS.StatusSyncFight.EHaru2PTState
local EOperationKey = CS.StatusSyncFight.ENpcOperationKey
local IsDebug = XMain.IsDebug

-- 【任务接入】节点 ID 对应任务 70102；编辑器中改节点时，要同步核对这里的 ID。
local QUEST_ID = 70102
-- 节点 24 是正常开战的启动条件；恢复到节点 49 时也会补初始化，随后执行回归收尾。
local MOSASAURUS_NODE_ID = 24
local MOSASAURUS_CINEMATIC_NODE_ID = 44
-- 节点 49 在斩杀演出播完或跳过后确认回归，随后允许移除试用角色。
local COMMANDER_RETURN_NODE_ID = 49
-- 关卡整数黑板：0 表示尚未就绪；写入已回归指挥官的 UUID，供任务等待节点检查。
local COMMANDER_RETURN_BB_KEY = 7010249
-- 这两个数字用于任务节点状态查询：任务树类型为 0，运行中状态为 1。
local BT_QUEST_TYPE = 0
local BT_NODE_RUNNING = 1
-- 指挥官和卡俄斯按 NPC 类型（Kind）识别；试用编号用于找到本关加入编队的卡俄斯实例。
local COMMANDER_NPC_KIND = 7000
local COMMANDER_BACKGROUND_STATE = CS.StatusSyncFight.ECharState.Background
local COMMANDER_BACKSTAGE_RETRY_INTERVAL = 0.25
local CHAOS_NPC_KIND = 7013
local CHAOS_TRIAL_ID = 3026
local CHAOS_SWITCH_IN_ACTION_ID = 7013501
local CHAOS_TWO_WING_SWITCH_IN_ACTION_ID = 7013007
local CHAOS_TWO_WING_BUFF_KIND = 7013993
local CHAOS_PT_RETURN_ACTION_ID = 7013803
local PORTRAIT_NORMAL_STATE = 0
local PORTRAIT_WEAK_LINK_STATE = 4
-- 三段奥义使用独立动作；按完整动作寿命等待，不以可打断后摇或固定秒数放行。
local CHAOS_ULTIMATE_ACTION_IDS = { [7013501] = true, [7013502] = true, [7013503] = true }
-- 主控标记：现有 Magic ID 和 Buff Kind 都是 8025054；本关通过 Magic 添加、按 Kind 移除。
local CHAOS_MANUAL_CONTROL_BUFF_ID = 8025054
-- 两个 Magic 均为 AddBuff，Buff Kind 与 Magic ID 相同，持续时间和最大持续时间均为 -1。
local CHAOS_INVINCIBLE_MAGIC_ID = 7008001
local CHAOS_LOCK_LIFE_MAGIC_ID = 1000446
-- 指挥官尚未回归且没有在途回归请求时，最多每 0.25 秒补发一次换人。
local RETURN_RETRY_INTERVAL = 0.25
-- 固定索敌对象为此放置点的沧龙，不随卡俄斯 AI 的当前搜索目标变化。
local MOSASAURUS_PLACE_ID = 110000006
-- 与 Logic 的任务完成条件相同：生命百分比向下取整后与 3 比较。
local MOSASAURUS_FINISH_PERCENT = 3
local CHAOS_LEVEL_SKILL_ID = 7013802
-- 关卡按钮绑定技能组 701314，并强制使用技能 7013802。
local CHAOS_LEVEL_SKILL_GROUP_ID = 701314
-- 必须与技能组表的 CD 参数一致；技能成功接受施放后，由本关设置 30 秒冷却。
local CHAOS_LEVEL_SKILL_CD = 30
-- 旧动作中断最多等待 1 秒；新技能未观察到起手时也用此时限兜底，不限制实际技能时长。
local LEVEL_SKILL_ABORT_TIMEOUT = 1
-- 临时诊断：只记录现场，不改变 AI、技能或输入；定位完成后可关闭此开关。
local CHAOS_TREE_TRACE_ENABLED = true
-- 每 0.25 秒检查一次诊断快照，只在关键状态变化时输出；动作日志只关注下面两个 ID。
local CHAOS_TREE_TRACE_INTERVAL = 0.25
local CHAOS_TREE_TRACE_ACTIONS = { [7013103] = true, [7013206] = true }

-- 安全读取诊断值：保留 false，空值显示 <none>，异常显示为文本，避免日志影响战斗。
local function ReadChaosTreeTraceValue(reader)
    local ok, value = pcall(reader)
    if not ok then return "<error:" .. tostring(value):gsub("[\r\n]+", " ") .. ">" end
    if value == nil then return "<none>" end
    return tostring(value)
end

-- 把状态树当前执行路径拼成节点串，用于定位是哪条分支正在下发动作。
local function GetChaosTreeTracePath(tree)
    if not tree then return "<none>" end
    local context = tree.Executor and tree.Executor.Context
    local path = context and context.ActivePath
    if not path then return "<none>" end
    local values = {}
    for index = 0, path.Count - 1 do values[#values + 1] = tostring(path[index]) end
    return table.concat(values, ">")
end

-- 等待战后演出时持有独立的输入禁用计数，放行或离关时只释放本段的计数。
local CLOSING_INPUT_KEYS = {
    EOperationKey.Attack, EOperationKey.Dodge, EOperationKey.Jump, EOperationKey.ExSkill,
    EOperationKey.Red, EOperationKey.Yellow, EOperationKey.Blue, EOperationKey.SpecialSkill1,
    EOperationKey.Haru2PowerTimeStartSkill, EOperationKey.Haru2BreakPursuitStartSkill,
    EOperationKey.ComboAttack, EOperationKey.RelinkLimitSkill,
    EOperationKey.Move, EOperationKey.MoveForward, EOperationKey.MoveBack,
    EOperationKey.MoveLeft, EOperationKey.MoveRight, EOperationKey.SwitchSprint, EOperationKey.SwitchWalk,
    EOperationKey.SwitchNpc1, EOperationKey.SwitchNpc2, EOperationKey.SwitchNpc3,
    EOperationKey.SwitchNpc4, EOperationKey.SwitchNpc5, EOperationKey.SwitchNpc6,
    EOperationKey.Ball1, EOperationKey.Ball2, EOperationKey.Ball3, EOperationKey.Ball4,
    EOperationKey.Ball5, EOperationKey.Ball6, EOperationKey.Ball7, EOperationKey.Ball8,
    EOperationKey.Ball9, EOperationKey.Ball10, EOperationKey.Ball11, EOperationKey.Ball12,
}

---@class XLevelScript70102 : XHaru2CommanderFightLevelBase_Present
---@field _watchedMosasaurusUUID integer 本关已注册生命通知的沧龙实例，0 表示未注册。
---@field _finishThresholdReached boolean 已观察到斩杀血线，下一次表现更新优先打断战斗。
---@field _finishHitInterrupted boolean 这次越过血线已打断过，等待任务同步不重复打断。
---@field _cinematicPTPaused boolean 演出期间只提交一次 PT 倒计时暂停。
---@field _chaosInvincibleBuffNpcUUID integer 本关实际添加无敌的卡俄斯实例，0 表示未持有。
---@field _chaosLockLifeBuffNpcUUID integer 本关实际添加锁 1 血的卡俄斯实例，0 表示未持有。
---@field _chaosPTReturnNpcUUID integer PT 结束后等待退场动作的卡俄斯实例，0 表示无请求。
---@field _chaosPTReturnCasting boolean 本次 PT 退场动作是否已接受施放。
---@field _commanderBackstageRetryTime number 指挥官退到后台的下次重试时间，0表示尚未请求或已结束。
---@field _chaosPTReturnDeadline number 本次退场动作未起手时的重试截止时间，0 表示尚未尝试。
---@field _chaosPortraitSyncPending boolean 等待按当前 PT 状态同步卡俄斯头像。
local XLevelScript70102 = XDlcScriptManager.RegLevelPresentScript(70102, "XLevelScript70102", Base)

-- 初始化本段生命周期和资源记录；暂停、Buff、输入禁用都要在收尾时对应释放。
function XLevelScript70102:Ctor(proxy)
    -- 三个阶段标记分别表示已接管 PT、已停止战斗（演出及回归）、已完成收尾。
    self._ptStageInitialized = false
    self._ptStageClosing = false
    self._ptStageClosed = false
    self._terminated = false
    self._watchedMosasaurusUUID = 0
    self._finishThresholdReached = false
    self._finishHitInterrupted = false
    self._cinematicPTPaused = false
    -- 固定指挥官实例，避免恢复现场时把当前主控卡俄斯误当成回归目标。
    self._commanderUUID = 0
    self._commanderBackstageRetryTime = 0
    self._returnReadyUUID = 0
    -- 保存本关的暂停意图，以及成功直接暂停的状态树/执行器；不能据此恢复任意旧树。
    self._pausedChaosTreeNpcUUID = 0
    self._chaosDirectTreePause = nil
    -- 记录本关添加主控 Buff 的卡俄斯实例，方便切出、战后和离关时清理。
    self._chaosManualBuffNpcUUID = 0
    self._chaosInvincibleBuffNpcUUID = 0
    self._chaosLockLifeBuffNpcUUID = 0
    self._chaosPTReturnNpcUUID = 0
    self._chaosPTReturnCasting = false
    self._chaosPTReturnDeadline = 0
    self._chaosPortraitSyncPending = true
    -- 指挥官尚无通用普通登场配置，沿用 6019 的普攻1回归动作。
    self._commanderSwitchInConfig = { ActionID = 7000001, Distance = 0, Angle = 0, Type = 1 }
end

-- 初始阶段只注册排查所需的动作事件；PT 基类初始化延迟到沧龙战接管时执行。
function XLevelScript70102:Init()
    -- 前段仍操控试用角色；节点 24 和编队就绪后再启用指挥官 PT。
    if CHAOS_TREE_TRACE_ENABLED then
        -- 裸 Action 不经过 NpcSkillBeginBefore；换人事件保持 Base.Init 原注册顺序。
        for _, eventType in ipairs({ EWorldEvent.NpcCastActionBefore, EWorldEvent.NpcCastActionAfter }) do
            local registration = ReadChaosTreeTraceValue(function() return self._proxy:RegisterEvent(eventType) end)
            self:TraceChaosFightStateTree("TraceRegistered", 0,
                "version=20261102-2 event=" .. tostring(eventType) .. " registered=" .. registration)
        end
    end
end

-- 控制权恢复后按当前 PT 状态补同步，不重复初始化指挥官模块或事件。
---@return nil
function XLevelScript70102:GainControl()
    self._chaosPortraitSyncPending = true
end

-- 诊断字段单独保护；桥接缺字段、Actor 销毁或调用栈不可用都不能中断原战斗流程。
-- 输出控制归属、AI 仲裁票、战斗树/表现树及当前动作快照；changedOnly 用于轮询去重。
-- AIComponent 与 StateTreeComponent 是独立组件，日志中 AI 为空不代表没有状态树。
function XLevelScript70102:TraceChaosFightStateTree(tag, npcUUID, detail, changedOnly)
    if not CHAOS_TREE_TRACE_ENABLED then return end
    local ok, message = pcall(function()
        local playerUUID = self._proxy:GetLocalPlayerNpcId()
        local level = self._proxy.Level
        local npc
        if level and npcUUID and npcUUID ~= 0 then npc = level:GetActor(npcUUID) end
        local ai = npc and npc.AIComponent
        local tree = npc and npc.StateTreeComponent
        local playTree = npc and npc.LevelPlayStateTreeComponent
        local values = {
            "npc=" .. tostring(npcUUID), "player=" .. tostring(playerUUID),
            "initialized=" .. tostring(self._ptStageInitialized),
            "closing=" .. tostring(self._ptStageClosing), "terminated=" .. tostring(self._terminated),
            "heldPause=" .. tostring(self._pausedChaosTreeNpcUUID),
            "directPauseOwned=" .. tostring(self._chaosDirectTreePause ~= nil
                and self._chaosDirectTreePause.NpcUUID == npcUUID),
        }
        local function field(name, reader)
            values[#values + 1] = name .. "=" .. ReadChaosTreeTraceValue(reader)
        end
        field("template", function() return npc and npc.Template and npc.Template.Id end)
        field("kind", function() return npc and npc.Template and npc.Template.Kind end)
        field("controller", function() return npc and npc.Controller and npc.Controller.Id end)
        field("localControl", function() return npc and npc.IsLocalControl end)
        field("charState", function() if npc then return self._proxy:GetCharState(npcUUID) end end)
        field("aiEnabled", function() return ai and ai.IsAIEnabled end)
        field("fightEnabled", function() return ai and ai.IsFightStateTreeEnabled end)
        field("shouldFight", function() return ai and ai.ShouldRunFightStateTree end)
        field("fightPaused", function() return tree and tree.IsPaused end)
        field("fightRunning", function() return tree and tree.IsRunning end)
        field("fightStatus", function() return tree and tree.Status end)
        field("playEnabled", function() return ai and ai.IsLevelPlayStateTreeEnabled end)
        field("playPaused", function() return playTree and playTree.IsPaused end)
        field("playRunning", function() return playTree and playTree.IsRunning end)
        field("votes", function() if ai then return ai:DescribeAISourceVotes() end end)
        -- 轮询只在控制归属或树开关变化时输出，不因动作时间/路径变化每帧刷日志。
        if changedOnly then
            local signature = table.concat(values, " ")
            if signature == self._chaosTreeTraceWatchSignature then return end
            self._chaosTreeTraceWatchSignature = signature
        end
        field("fightPath", function() return GetChaosTreeTracePath(tree) end)
        field("playPath", function() return GetChaosTreeTracePath(playTree) end)
        field("currentAction", function()
            local component = npc and npc.SkillActionComponent
            local action = component and component.CurrentSkillAction
            if not action then return "<none>" end
            return tostring(action.Id) .. "#" .. tostring(action.CastId)
                .. " elapsed=" .. tostring(action.ElapsedTime) .. " done=" .. tostring(action.IsDone)
        end)
        self._chaosTreeTraceSequence = (self._chaosTreeTraceSequence or 0) + 1
        print("[70102][TreeTrace] seq=" .. tostring(self._chaosTreeTraceSequence)
            .. " t=" .. ReadChaosTreeTraceValue(function() return self._proxy:GetFightTime() end)
            .. " tag=" .. tag .. " " .. (detail or "") .. " " .. table.concat(values, " "))
    end)
    if not ok then
        pcall(print, "[70102][TreeTrace] tag=TraceReadFailed source=" .. tostring(tag)
            .. " error=" .. tostring(message))
    end
end

-- 记录换人和指定动作的前后事件；手操期间每次换人最多抓一次 7013103 起手调用栈。
function XLevelScript70102:TraceChaosWorldEvent(eventType, eventArgs)
    if not CHAOS_TREE_TRACE_ENABLED then return end
    local ok, message = pcall(function()
        if eventType == EWorldEvent.SwitchChar then
            self._chaosTreeTraceStackLogged = false
            self:TraceChaosFightStateTree("SwitchReceived", eventArgs.InNpcUUID,
                "out=" .. tostring(eventArgs.OutNpcUUID) .. " in=" .. tostring(eventArgs.InNpcUUID)
                .. " matchesPlayer=" .. tostring(eventArgs.InNpcUUID == self._proxy:GetLocalPlayerNpcId()))
            return
        end
        if eventType ~= EWorldEvent.NpcCastActionBefore and eventType ~= EWorldEvent.NpcCastActionAfter then return end
        if not CHAOS_TREE_TRACE_ACTIONS[eventArgs.SkillActionId] then return end
        local uuid = eventArgs.LauncherId
        local template = self._proxy:GetNpcTemplate(uuid)
        if not template or template.Kind ~= CHAOS_NPC_KIND then
            return
        end
        local isBefore = eventType == EWorldEvent.NpcCastActionBefore
        -- 批次号从实时动作对象读取：Before 是旧批次，After 是已提交批次，不是事件快照字段。
        local castId = ReadChaosTreeTraceValue(function()
            return self._proxy.Level:GetActor(uuid).SkillActionComponent:GetSkillAction(eventArgs.SkillActionId).CastId
        end)
        self:TraceChaosFightStateTree(isBefore and "ActionBefore" or "ActionAfter", uuid,
            "action=" .. tostring(eventArgs.SkillActionId) .. " target=" .. tostring(eventArgs.TargetId)
            .. " skill=" .. tostring(eventArgs.SkillId)
            .. (isBefore and " previousCast=" or " committedCast=") .. castId)
        if isBefore and eventArgs.SkillActionId == 7013103
            and uuid == self._proxy:GetLocalPlayerNpcId() and not self._chaosTreeTraceStackLogged then
            self._chaosTreeTraceStackLogged = true
            -- 每次换人只抓一次手操起手栈；同一日志前缀可同时筛选 Lua 和 C# 来源。
            local luaStack = ReadChaosTreeTraceValue(function() return debug.traceback("", 2) end)
            local managedStack = ReadChaosTreeTraceValue(function() return CS.System.Environment.StackTrace end)
            print("[70102][TreeTrace] tag=ActionCallStackLua npc=" .. tostring(uuid)
                .. " action=7013103 " .. luaStack:gsub("[\r\n]+", " <- "))
            print("[70102][TreeTrace] tag=ActionCallStackManaged npc=" .. tostring(uuid)
                .. " action=7013103 " .. managedStack:gsub("[\r\n]+", " <- "))
        end
    end)
    if not ok then pcall(print, "[70102][TreeTrace] tag=EventReadFailed error=" .. tostring(message)) end
end

-- 诊断轮询与实际控制逻辑分开；读取失败只记录一次，不影响后续 PT 或关卡技能。
function XLevelScript70102:UpdateChaosFightStateTreeTrace()
    if not CHAOS_TREE_TRACE_ENABLED or not self._ptStageInitialized then return end
    local ok, message = pcall(function()
        local now = self._proxy:GetFightTime()
        if self._chaosTreeTraceNextTime and now < self._chaosTreeTraceNextTime then return end
        self._chaosTreeTraceNextTime = now + CHAOS_TREE_TRACE_INTERVAL
        self:TraceChaosFightStateTree("StateChanged", self:GetChaosNpcUUID(), "", true)
    end)
    if not ok and not self._chaosTreeTracePollErrorLogged then
        self._chaosTreeTracePollErrorLogged = true
        pcall(print, "[70102][TreeTrace] tag=PollReadFailed error=" .. tostring(message))
    end
end

-- 节点 24 运行战斗，44 只播斩杀演出，49 才允许发起回归。
---@param dt number
function XLevelScript70102:Update(dt)
    if self._terminated then return end
    self:SyncChaosBattleProtection()
    self:SyncChaosFightStateTreeControl()
    self:UpdateChaosFightStateTreeTrace()
    local foundBattle, battleState =
        BtRuntimeQuery.GetNodeStateForLua(BT_QUEST_TYPE, QUEST_ID, MOSASAURUS_NODE_ID)
    local foundGate, gateState =
        BtRuntimeQuery.GetNodeStateForLua(BT_QUEST_TYPE, QUEST_ID, COMMANDER_RETURN_NODE_ID)
    -- 离开任务立即关闭技能并释放本段资源，防止旧关卡状态带到后续流程。
    if not self._proxy:IsInQuest(QUEST_ID) then
        self:StopWatchingMosasaurusLife()
        self:CloseChaosLevelSkill(true)
        if self._ptStageInitialized or self._ptStageClosing then self:FinishCommanderStage(false) end
        self:ReleaseClosingInput()
        return
    end

    -- PT 已收尾：持续通知等待节点，直到任务确认推进后释放本段输入禁用。
    if self._ptStageClosed then
        self:RefreshChaosLevelSkillButton(false)
        if foundGate and gateState == BT_NODE_RUNNING then
            -- 持续到服务器确认，避免恢复过程中黑板重置吞掉一次性通知。
            self:PublishCommanderReturnReady()
        elseif foundGate and gateState > BT_NODE_RUNNING then
            self:ReleaseClosingInput()
        end
        return
    end

    local gateRunning = foundGate and gateState == BT_NODE_RUNNING
    if not self._ptStageClosing then
        if foundBattle and battleState == BT_NODE_RUNNING and not gateRunning then
            self:WatchMosasaurusLife()
            if self._finishThresholdReached and not self._finishHitInterrupted then
                -- 本端先看到伤害，只打断当下这一拍。长期封输入和停 AI 以任务真正离开战斗为准。
                self._fightControlCenter._inputCacheMgr:ClearCache()
                self._fightControlCenter:ClearPendingSwitchInAction()
                self:CancelChaosLevelSkill(true)
                self:InterruptMosasaurusCombat()
                self._finishHitInterrupted = self._finishThresholdReached
                return
            end
            if not self._ptStageInitialized then
                local controller, commander = self:GetReadyCommanderController()
                if not controller then return end
                self:InitializeCommanderStage(controller, commander)
            end
            self:UpdateCommanderCenter(dt)
            self:SyncCommanderBackstage()
            self:UpdateChaosPTReturnAction()
            self:UpdateChaosLevelSkill()
            if self._fightControlCenter._commanderInitialized and not self._ptInitLogged then
                self._ptInitLogged = true
                print("[70102] 沧龙战指挥官 PT 已初始化，可在 PT 内普通换人。")
            end
            return
        elseif gateRunning or (self._ptStageInitialized and foundBattle and battleState > BT_NODE_RUNNING) then
            -- 服务端先推进或直接恢复到 49 时，补关本地战斗。演出角色由任务管理。
            self:BeginMosasaurusCinematic(self._ptStageInitialized)
        else
            local foundCinematic, cinematicState =
                BtRuntimeQuery.GetNodeStateForLua(BT_QUEST_TYPE, QUEST_ID, MOSASAURUS_CINEMATIC_NODE_ID)
            if not foundCinematic or cinematicState ~= BT_NODE_RUNNING then return end
            -- 中途恢复到 44 时只锁战斗输入；不重新初始化 PT，也不干预演出演员。
            self:BeginMosasaurusCinematic(self._ptStageInitialized)
        end
    end

    self:AcquireClosingInput()
    self:HoldClosingSwitchAndPT()
    self:RefreshChaosLevelSkillButton(false)
    if self._ptStageInitialized then self:UpdateHaru2PBRecoveryActions() end
    if not gateRunning then
        if foundGate and gateState > BT_NODE_RUNNING then
            -- 任务已越过回归节点（例如恢复快照），不再补发换人。
            self:FinishCommanderStage(false)
            self:ReleaseClosingInput()
        end
        return
    end
    if not self._ptStageInitialized then
        -- 直接恢复到演出尾部时仍以固定自机为回归目标，当前主控可能是卡俄斯。
        local controller = self._fightControlCenter:GetSwitchController()
        local commander = self:GetCommanderNpc(controller)
        if not controller or not controller.PlayerNpc or not commander then return end
        self:InitializeCommanderStage(controller, commander)
        self:HoldClosingSwitchAndPT()
    end
    self:UpdateCommanderStageReturn()
end

---接管控制器时先保存原换人模式；从 44 恢复后进 49 时继续使用最初的快照。
---@param controller XController
function XLevelScript70102:CaptureCommanderController(controller)
    if self._stageController == controller then return end
    self._stageController = controller
    self._previousDefaultSwitchMode = controller.DefaultCharSwitchMode
    self._previousSwitchMode = controller.CharSwitchMode
end

-- 初始化 PT 基类；恢复现场时同时补齐状态树暂停和主控 Buff。
function XLevelScript70102:InitializeCommanderStage(controller, commander)
    self:CaptureCommanderController(controller)
    self._commanderUUID = commander.UUID
    self._ptStageInitialized = true
    self._proxy:SetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY, 0)
    Base.Init(self)
    -- 固定目标不随重试时的当前主控变化；恢复到节点 49 时主控可能是卡俄斯。
    if not self._ptStageClosing then
        self._fightControlCenter._commanderInitialized = self._proxy:Haru2ConfigureCommanderPT(self._commanderUUID)
    end
    -- 恢复到等待节点时可能已经在手操卡俄斯，没有新的换人事件，先对齐树的开关。
    self:SetChaosFightStateTreeEnabled(self._proxy:GetLocalPlayerNpcId(), false, "StageInit")
    self:SetChaosManualControlBuff(self._proxy:GetLocalPlayerNpcId(), true)
    self:SyncChaosBattleProtection()
    self:SyncChaosPortraitState(self._proxy:Haru2GetPTState())
end

-- PT 配置未就绪时继续重试；就绪后交给基类处理正常 PT、头像换人及登场动作。
function XLevelScript70102:UpdateCommanderCenter(dt)
    local center = self._fightControlCenter
    if not center._commanderInitialized then
        center._commanderInitialized = self._proxy:Haru2ConfigureCommanderPT(self._commanderUUID)
    end
    if center._commanderInitialized then
        if self._chaosPortraitSyncPending then
            self:SyncChaosPortraitState(self._proxy:Haru2GetPTState())
        end
        Base.Update(self, dt)
    end
end

-- 本地换人完成后，先取消关卡技能、对齐树和 Buff，再让基类处理登场技。
-- 当前玩家只认 GetLocalPlayerNpcId()；不把其他玩家的换人事件当作本地主控切换。
function XLevelScript70102:HandleEvent(eventType, eventArgs)
    -- 在阶段/当前玩家过滤前记录事件，避免把未进入关闭分支误认为接口失效。
    self:TraceChaosWorldEvent(eventType, eventArgs)
    if self._terminated then return end
    if eventType == EWorldEvent.NpcEnergyChange then
        if eventArgs.NpcId == self._watchedMosasaurusUUID and eventArgs.AttribType == ENpcAttrib.Life then
            self:CheckMosasaurusFinishThreshold(eventArgs.NpcId)
        end
        return
    end
    if not self._ptStageInitialized then return end
    if eventType == EWorldEvent.PowerTimeStateChanged then
        self:OnPowerTimeStateChanged(eventArgs.PlayerUUID, eventArgs.PrevState, eventArgs.NextState)
    end
    local combatStopped = self._ptStageClosing or (self._finishThresholdReached and not self._finishHitInterrupted)
    if combatStopped then
        -- 强制打断可能执行动作的必跑帧。忽略战斗输入和 PT 启动/倒计时帧，保留处决解锁和动作退出。
        if eventType == EWorldEvent.Haru2PortraitClick or eventType == EWorldEvent.NpcSkillBeginBefore then return end
        if (eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent or eventType == EWorldEvent.NpcSkillActionKeyframeSendUIEvent) and
            (eventArgs.EventName == "Haru2CommanderPowerTimeActivate" or eventArgs.EventName == "Haru2PowerTimeCountDown") then return end
    end
    if eventType == EWorldEvent.SwitchChar and
        eventArgs.InNpcUUID == self._proxy:GetLocalPlayerNpcId() then
        -- 换人优先于尚未执行的指令，已施放的本关动作交还给普通换人流程。
        self:TraceChaosFightStateTree("SwitchCancelBegin", eventArgs.InNpcUUID)
        self:CancelChaosLevelSkill(true)
        self:TraceChaosFightStateTree("SwitchCancelEnd", eventArgs.InNpcUUID)
        -- 换人已实际完成；先暂停切入的卡俄斯，再由基类释放登场技。
        self:SetChaosFightStateTreeEnabled(eventArgs.InNpcUUID, false, "SwitchIn")
        -- 切出先移除，再给切入主控添加，确保登场技执行前 Buff 已对齐。
        self:SetChaosManualControlBuff(eventArgs.OutNpcUUID, false)
        self:SetChaosManualControlBuff(eventArgs.InNpcUUID, true)
        self:SyncChaosBattleProtection()
        -- 普通切出恢复 AI；PT 退场动作和斩杀收尾继续暂停，避免状态树抢动作。
        self:SetChaosFightStateTreeEnabled(eventArgs.OutNpcUUID,
            not self._ptStageClosing and eventArgs.OutNpcUUID ~= self._chaosPTReturnNpcUUID, "SwitchOut")
        -- 换人完成后按新主控的 NPC 类型刷新 SMPlay 按钮。
        self:RefreshChaosLevelSkillButton(true)
    end
    if combatStopped and eventType == EWorldEvent.SwitchChar then
        -- 切人请求可能在命中之前已经发出；接受真实交接，跳过通用中心的登场技能。
        self._fightControlCenter:ClearPendingSwitchInAction()
        self:HoldClosingSwitchAndPT()
        return
    end
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == EWorldEvent.SwitchChar and eventArgs.InNpcUUID == self._proxy:GetLocalPlayerNpcId() then
        self:SyncCommanderBackstage()
    end
    if self._ptStageClosing then self:HoldClosingSwitchAndPT() end
    if eventType == EWorldEvent.SwitchChar then
        self:TraceChaosFightStateTree("SwitchHandled", eventArgs.InNpcUUID,
            "out=" .. tostring(eventArgs.OutNpcUUID))
    end
end

-- 任务节点 24 保存正式绑定与战斗开关；本关 Lua 同步客户端绑定并维护临时显示状态。
-- 获取客户端关卡技能管理器和任务树实例 ID；实例 ID 是绑定/解绑的归属标记。
function XLevelScript70102:GetChaosLevelSkillManager()
    if not XMain.IsClient then return nil end
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    -- GetTree 的重载要求 C# 枚举；数字 0 仅用于 GetNodeStateForLua 的 int 参数。
    local tree = fight and fight.LevelBtManager and
        fight.LevelBtManager:GetTree(CS.Protocol.Define.Dlc.Level.EBtType.Quest, QUEST_ID)
    if not tree then return nil end
    self._levelSkillOwnerTreeId = tree.Id
    return fight.SpecialSkillManager, tree.Id
end

-- 轮询关卡技能键的按下沿（C 键），同一战斗时间只受理一次，不按住连续发指令。
function XLevelScript70102:PollChaosLevelSkillInput()
    if not XMain.IsClient or not self._proxy.IsKeyDown then return end
    -- 现成代理使用 int 操作键，不需要 Action<EOperationType> 的 CSharpCallLua 桥接。
    -- InputManager 已在 PreUpdateFight 合并本帧输入；Down+Up 同帧也会保留 Down。
    -- 111 对应 SpecialSkill1；这里用代理要求的整数键值读取。
    if not self._proxy:IsKeyDown(111) then return end
    local now = self._proxy:GetFightTime()
    if self._lastChaosLevelSkillDownTime == now then return end
    self._lastChaosLevelSkillDownTime = now
    self:RequestChaosLevelSkill()
end

-- 首次建立本关客户端绑定，覆盖前段旧技能；建立成功后不逐帧重复绑定。
function XLevelScript70102:EnsureChaosLevelSkillBinding()
    if self._levelSkillBindingEstablished then return end
    local manager, owner = self:GetChaosLevelSkillManager()
    if not manager then return end
    -- 服务端仍以节点 24 的正式动作存档；此处建立相同的客户端镜像。
    -- 本关两个剧情技能都拒绝自然输入，仅由下方的 Down 轮询发起固定技能。
    manager:Unbind(EOperationKey.SpecialSkill1, owner)
    local binding = CS.StatusSyncFight.XSpecialSkillBinding()
    binding.OperationKey = EOperationKey.SpecialSkill1
    -- 沿用任务配置中的 NPC 选择器 1441003，使按钮技能归属于本关卡俄斯。
    binding.NpcSelector = CS.StatusSyncFight.XSpecialSkillNpcSelector(1441003, 0)
    binding.SkillGroupId, binding.ForceSkillId = CHAOS_LEVEL_SKILL_GROUP_ID, CHAOS_LEVEL_SKILL_ID
    binding.OwnerTreeId, binding.Enabled = owner, false
    self._levelSkillBindingEstablished = manager:Bind(binding)
end

-- 从本关编队找到存活且加载完成的试用卡俄斯，同时核对试用编号和 NPC Kind。
---@param currentController XController|nil
---@return integer
function XLevelScript70102:GetChaosNpcUUID(currentController)
    local controller = currentController or self._stageController
    if not controller or not controller.AllPlayerNpcs then return 0 end
    local uuid = 0
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if npc.NpcData.TrialId == CHAOS_TRIAL_ID and not npc.IsDead and
            self._fightControlCenter:IsNpcLoadCompleted(npc) and
            self._proxy:GetNpcKind(npc.UUID) == CHAOS_NPC_KIND then
            uuid = npc.UUID
            break
        end
    end
    enumerator:Dispose()
    return uuid
end

-- PT 激活时恢复正常头像；其他初始状态使用弱连接暗罩，角色未加载时等待补同步。
---@param ptState number|userdata
---@return nil
function XLevelScript70102:SyncChaosPortraitState(ptState)
    local chaosUUID = self:GetChaosNpcUUID()
    if chaosUUID == 0 then
        self._chaosPortraitSyncPending = true
        return
    end
    if self._fightControlCenter:IsHaru2PTActiveState(ptState) then
        self._proxy:SetNpcPortraitState(PORTRAIT_NORMAL_STATE, chaosUUID)
    else
        self._proxy:SetNpcPortraitState(PORTRAIT_WEAK_LINK_STATE, chaosUUID)
    end
    self._chaosPortraitSyncPending = false
end

-- 供专用技能脚本判断是否由本关接管；接管期间禁用自然输入，由本关下发固定指令。
function XLevelScript70102:IsChaosLevelSkillManaged()
    -- 战后仍屏蔽旧点击缓存，避免恢复自然输入后补放一次。
    if self._ptStageInitialized or self._ptStageClosing or self._ptStageClosed then return true end
    local found, state = BtRuntimeQuery.GetNodeStateForLua(BT_QUEST_TYPE, QUEST_ID, MOSASAURUS_NODE_ID)
    return found and state == BT_NODE_RUNNING
end

-- SMPlay 以当前主控为指挥官判定及瞬移落点的参考；男女指挥官共用 Kind 7000。
---@return XNpc|nil
function XLevelScript70102:GetChaosLevelSkillCommander()
    local uuid = self._proxy:GetLocalPlayerNpcId()
    if uuid == 0 then
        return nil
    end
    local npc = self._proxy.Level:GetActor(uuid)
    if npc and not npc.IsDead and self._proxy:GetNpcKind(uuid) == COMMANDER_NPC_KIND and self._fightControlCenter:IsNpcLoadCompleted(npc) then
        return npc
    end
    return nil
end

-- 沧龙战中，玩家主控指挥官且施法的卡俄斯就绪时显示 SMPlay 按钮。
-- 只在可见性、输入状态或技能组不匹配时提交，抵消恢复快照对临时状态的覆盖。
function XLevelScript70102:RefreshChaosLevelSkillButton(enabled)
    local manager, owner = self:GetChaosLevelSkillManager()
    if not manager then return end
    enabled = enabled and self._ptStageInitialized and not self._ptStageClosing and not self._ptStageClosed
        and self:GetChaosLevelSkillCommander() ~= nil and self:GetChaosNpcUUID() ~= 0
    local state = manager:GetSlotState(EOperationKey.SpecialSkill1)
    local wrongGroup = enabled and state.KeyObj and state.KeyObj.SkillGroup and
        state.KeyObj.SkillGroup.Id ~= CHAOS_LEVEL_SKILL_GROUP_ID
    -- 恢复快照可能覆盖临时隐藏；逐帧核对最终状态，只有变化时重新提交。
    if state.Visible ~= enabled or (enabled and not state.InputEnabled) or wrongGroup then
        manager:SetEnabled(EOperationKey.SpecialSkill1, enabled, owner)
    end
end

-- 按键和排队执行共用此判定，切离指挥官后丢弃尚未施放的 SMPlay。
function XLevelScript70102:GetChaosLevelSkillActors()
    if not self._ptStageInitialized or self._ptStageClosing or self._ptStageClosed or self._terminated
        or self._chaosPTReturnNpcUUID ~= 0 then
        return
    end
    local commander = self:GetChaosLevelSkillCommander()
    if not commander then
        return
    end
    local uuid = self:GetChaosNpcUUID()
    if uuid == 0 then
        return
    end
    local level = self._proxy.Level
    local chaos = level:GetActor(uuid)
    local target = level:GetNpcByPlaceId(MOSASAURUS_PLACE_ID)
    -- 卡俄斯由本端模拟并代为施法，落点方向取实际主控指挥官的位置。
    if not chaos or not chaos.IsLocalControl or not target or target.IsDead or
        not self._proxy:CheckNpc(target.UUID) then return end
    return chaos, target, commander
end

-- 检查技能/技能组运行时、30 秒 CD 配置、当前 CD 和组条件；失败不创建有效施放。
function XLevelScript70102:GetChaosLevelSkillRuntime(chaos, target)
    local handle = chaos.InputHandleComponent
    local group = handle and handle:GetSkillGroup(CHAOS_LEVEL_SKILL_GROUP_ID)
    local found, skill
    if chaos.SkillComponentNew then found, skill = chaos.SkillComponentNew:TryGetSkill(CHAOS_LEVEL_SKILL_ID) end
    if not found or not skill or not group then return end
    local cd = group.CdContainer
    if not cd or math.abs(cd.DefaultValue - CHAOS_LEVEL_SKILL_CD) > 0.01 then
        if not self._levelSkillCdWarning then
            self._levelSkillCdWarning = true
            print("[70102] 请配置技能组 701314 的 CD 参数为 30 后导表，关卡技能暂不施放。")
        end
        return
    end
    if cd.IsInCD or not group:CheckCondition(target) then return end
    return skill, group, cd
end

-- 取沧龙靠近指挥官的一侧，按双方碰撞半径之和再留 1 米，随后校验地面落点。
function XLevelScript70102:GetChaosLevelSkillLanding(chaos, target, commander)
    local targetPos = self._proxy:GetNpcPosition(target.UUID)
    local commanderPos = self._proxy:GetNpcPosition(commander.UUID)
    local chaosPos = self._proxy:GetNpcPosition(chaos.UUID)
    local dx, dz = commanderPos.x - targetPos.x, commanderPos.z - targetPos.z
    local length = math.sqrt(dx * dx + dz * dz)
    -- 指挥官与目标重合时改用卡俄斯所在方向；仍重合则用固定方向，避免除以零。
    if length < 0.001 then
        dx, dz = chaosPos.x - targetPos.x, chaosPos.z - targetPos.z
        length = math.sqrt(dx * dx + dz * dz)
    end
    if length < 0.001 then dx, dz, length = 0, 1, 1 end
    local radius = (target.ColliderComponent and target.ColliderComponent.Radius or 0) +
        (chaos.ColliderComponent and chaos.ColliderComponent.Radius or 0) + 1
    local desired = CS.UnityEngine.Vector3(targetPos.x + dx / length * radius, targetPos.y,
        targetPos.z + dz / length * radius)
    -- 不向远处回退；附近没有能容纳卡俄斯的地面时取消本次施放。
    local valid, position = self._proxy:FixGroundPosByNpc(chaosPos, desired, chaos.UUID, 5, false)
    if valid then return position, targetPos end
end

-- 点击只排队一个请求；按钮、角色、目标、CD 或落点无效时直接拒绝，不消耗 CD。
function XLevelScript70102:RequestChaosLevelSkill()
    if self._levelSkillRequest then return end
    local chaos, target, commander = self:GetChaosLevelSkillActors()
    if not chaos then return end
    local manager = self:GetChaosLevelSkillManager()
    local state = manager and manager:GetSlotState(EOperationKey.SpecialSkill1)
    if not state or not state.Visible or not state.InputEnabled or not state.Npc or state.Npc.UUID ~= chaos.UUID then return end
    if not self:GetChaosLevelSkillRuntime(chaos, target) or not self:GetChaosLevelSkillLanding(chaos, target, commander) then return end
    -- Manager 的同帧输入已合并；只登记指令，旧动作退出后再强制执行。
    self._levelSkillRequest = { NpcUUID = chaos.UUID, TargetUUID = target.UUID, Phase = "Queued" }
end

-- 清空本关两个剧情技能的输出轨输入缓存，防止切人或战后旧点击补放。
function XLevelScript70102:ClearChaosLevelSkillInput(uuid)
    if not uuid or uuid == 0 then return end
    local npc = self._proxy.Level and self._proxy.Level:GetActor(uuid)
    local found, skill
    if not npc or not npc.SkillComponentNew then return end
    -- 阶段切换可能曾把按钮改成 SupSkill；一并清掉它的旧点击，避免战后补放。
    for _, skillId in ipairs({7013801, CHAOS_LEVEL_SKILL_ID}) do
        found, skill = npc.SkillComponentNew:TryGetSkill(skillId)
        if found and skill and skill.OutputTrackCollection then
            local enumerator = skill.OutputTrackCollection:GetEnumerator()
            while enumerator:MoveNext() do enumerator.Current:ClearCache() end
            enumerator:Dispose()
        end
    end
end

-- 撤销本次请求并清缓存/输出轨；abortCast 为 true 时，只中断该请求仍活跃的技能批次。
-- 请求暂停过树且卡俄斯当前不是主控时，才释放本请求的暂停；手操暂停继续保留。
function XLevelScript70102:CancelChaosLevelSkill(abortCast)
    local request = self._levelSkillRequest
    self._levelSkillRequest = nil
    self._levelSkillDispatch = nil
    if not request then return end
    self:ClearChaosLevelSkillInput(request.NpcUUID)
    if self._proxy:CheckNpc(request.NpcUUID) then
        if abortCast and request.CastId and request.Skill and request.Skill:IsCastActive(request.CastId) then
            self._proxy:AbortAction(request.NpcUUID, true)
        end
        if request.TreePaused and not self._ptStageClosing and request.NpcUUID ~= self._chaosPTReturnNpcUUID and
            request.NpcUUID ~= self._proxy:GetLocalPlayerNpcId() then
            self:SetChaosFightStateTreeEnabled(request.NpcUUID, true, "LevelSkillEnd")
        end
    end
    if request.OutputFragments then
        for _, fragment in ipairs(request.OutputFragments) do fragment:OnOwnerEnd() end
        request.OutputFragments = nil
    end
end

-- 只在本次同步 Exec 调用期间向 Skill_7013802 提供指令，固定施法者和沧龙 UUID。
-- 技能脚本将实际动作施放结果写入 context.Accepted，供本关判定是否成功并扣 CD。
function XLevelScript70102:GetChaosLevelSkillDispatch(uuid)
    local context = self._levelSkillDispatch
    if context and context.NpcUUID == uuid then return context end
end

-- 为强制执行准备输出片段并记录清理对象；结束/取消时配对调用 OnOwnerEnd。
function XLevelScript70102:PrepareChaosLevelSkillOutput(skill, request)
    -- XSkill 的同名 Lua 包装只暴露 Exec(input)，父类 AOutput 的三参重载被遮住。
    -- 按 AOutput.Exec(ForceClear) 的原顺序准备各输出轨，再走 XSkill 完整生命周期。
    local collection = skill.OutputFragmentCollection
    if not collection then return end
    local enumerator = collection:GetEnumerator()
    request.OutputFragments = {}
    local success, message = pcall(function()
        while enumerator:MoveNext() do
            local fragment = enumerator.Current
            table.insert(request.OutputFragments, fragment)
            fragment:OnOwnerBegin()
            fragment.Track:ClearCache()
        end
    end)
    enumerator:Dispose()
    if not success then error(message) end
end

-- 关卡技能流程：排队（Queued）→等待旧动作退出（Aborting）→观察完整新技能批次（Running）。
function XLevelScript70102:UpdateChaosLevelSkill()
    self:EnsureChaosLevelSkillBinding()
    self:RefreshChaosLevelSkillButton(true)
    self:PollChaosLevelSkillInput()
    local request = self._levelSkillRequest
    if not request then return end
    local chaos, target, commander = self:GetChaosLevelSkillActors()
    if not chaos or chaos.UUID ~= request.NpcUUID or target.UUID ~= request.TargetUUID then
        self:CancelChaosLevelSkill(true)
        return
    end
    local now = self._proxy:GetFightTime()
    -- 起手后只要该批次仍活跃就继续等；Deadline 仅用于一直未观察到起手的兜底。
    if request.Phase == "Running" then
        if request.Skill:IsCastActive(request.CastId) then
            request.ActionObserved = true
        elseif request.ActionObserved or now >= request.Deadline then
            -- 等完整动作结束，不使用 0.6 秒的 SMPlayFinish 事件作为树恢复时机。
            self:CancelChaosLevelSkill(false)
        end
        return
    end
    local skill, group, cd = self:GetChaosLevelSkillRuntime(chaos, target)
    if not skill then self:CancelChaosLevelSkill(false); return end
    local position, targetPos = self:GetChaosLevelSkillLanding(chaos, target, commander)
    if not position then self:CancelChaosLevelSkill(false); return end
    -- 先停树、停移动、打断旧动作，下一帧确认旧动作退出后再瞬移和施放，避免 AI 抢回动作。
    if request.Phase == "Queued" then
        self:SetChaosFightStateTreeEnabled(chaos.UUID, false, "LevelSkillQueued")
        request.TreePaused = true
        self._proxy:NpcStopMove(chaos.UUID)
        self._proxy:AbortAction(chaos.UUID, true)
        request.Phase, request.Deadline = "Aborting", now + LEVEL_SKILL_ABORT_TIMEOUT
        return
    end
    -- 中断请求不保证旧动作当帧退出；超过等待时限就取消，不强行叠放技能。
    if self._proxy:TryGetCurrentAction(chaos.UUID) then
        if now >= request.Deadline then self:CancelChaosLevelSkill(false) end
        return
    end
    local action = chaos.SkillActionComponent and chaos.SkillActionComponent:GetSkillAction(CHAOS_LEVEL_SKILL_ID)
    if not self._proxy:CheckCanCastSkill(chaos.UUID) or not action or not action:CheckCondition(target) then
        self:CancelChaosLevelSkill(false)
        return
    end
    -- 临施放前再次检查施法与动作条件，成功后才落位并立即朝向沧龙。
    self._proxy:SetNpcPosAndRot(chaos.UUID, position, self._proxy:GetNpcRotation(chaos.UUID), false)
    self._proxy:LookAtPositionImmediately(chaos.UUID, targetPos)
    local input = CS.StatusSyncFight.XInputEventRecord()
    input:InitAsSkillGroupEvent(group)
    -- 提前记录本次预期批次，执行中异常或同步换人时也能只清理自己的动作。
    request.Skill, request.CastId = skill, skill.CastId + 1
    self._levelSkillDispatch = request
    -- 完整 Skill 生命周期，保留技能批次、动作订阅和输出轨打断清理。
    local executed, message = pcall(function()
        self:PrepareChaosLevelSkillOutput(skill, request)
        skill:Exec(input)
    end)
    self._levelSkillDispatch = nil
    if not executed then
        self:CancelChaosLevelSkill(true)
        print("[70102] 关卡技能 7013802 执行失败，已清理本次指令：" .. tostring(message))
        return
    end
    if self._levelSkillRequest ~= request then
        -- 动作起手事件可能同步触发换人/战斗结束；不保留已被撤销的在途施放。
        if request.Accepted and skill:IsCastActive(skill.CastId) then self._proxy:AbortAction(chaos.UUID, true) end
        return
    end
    -- Exec 未抛异常不等于动作已施放；必须由技能脚本确认 Accepted 才进入 Running 并扣 CD。
    if not request.Accepted then self:CancelChaosLevelSkill(false); return end
    request.CastId = skill.CastId
    request.ActionObserved = skill:IsCastActive(request.CastId)
    request.Phase, request.Deadline = "Running", now + LEVEL_SKILL_ABORT_TIMEOUT
    -- 7013802 没有配置自动 CD 消耗；仅成功施放后扣组 CD，显式上限避免重复累加。
    cd:ChangeCd(CHAOS_LEVEL_SKILL_CD, CHAOS_LEVEL_SKILL_CD, true, true)
end

-- 斩杀时立即停用 C 键，保留绑定供节点 24 的退出动作解绑。中途离开时由本关清理绑定。
---@param leavingQuest boolean 已离开任务或正在销毁关卡
function XLevelScript70102:CloseChaosLevelSkill(leavingQuest)
    self:CancelChaosLevelSkill(true)
    self:ClearChaosLevelSkillInput(self:GetChaosNpcUUID())
    local manager, owner = self:GetChaosLevelSkillManager()
    if manager and owner then
        if leavingQuest then
            manager:Unbind(EOperationKey.SpecialSkill1, owner)
        else
            manager:SetEnabled(EOperationKey.SpecialSkill1, false, owner)
        end
    end
    self._levelSkillBindingEstablished = false
    self._lastChaosLevelSkillDownTime = nil
end

-- 保护仅覆盖节点 24 的沧龙战；等待 PT 初始化时也保护已经加载的试用卡俄斯。
-- 当前玩家按 GetLocalPlayerNpcId 判断，本地模拟权仅用于避免逐帧向远端重复发 Buff 请求。
---@return nil
function XLevelScript70102:SyncChaosBattleProtection()
    if self._terminated or self._ptStageClosing or self._ptStageClosed or not self._proxy:IsInQuest(QUEST_ID) then
        self:ClearChaosBattleProtection()
        return
    end
    local found, state = BtRuntimeQuery.GetNodeStateForLua(BT_QUEST_TYPE, QUEST_ID, MOSASAURUS_NODE_ID)
    if not found or state ~= BT_NODE_RUNNING then
        self:ClearChaosBattleProtection()
        return
    end
    local controller = self._stageController or self._fightControlCenter:GetSwitchController()
    local uuid = self:GetChaosNpcUUID(controller)
    if uuid == 0 then
        self:ClearChaosBattleProtection()
        return
    end
    if self._chaosInvincibleBuffNpcUUID ~= 0 and self._chaosInvincibleBuffNpcUUID ~= uuid
        or self._chaosLockLifeBuffNpcUUID ~= 0 and self._chaosLockLifeBuffNpcUUID ~= uuid then
        self:ClearChaosBattleProtection()
    end
    local npc = self._proxy.Level:GetActor(uuid)
    if not npc or not npc.IsLocalControl then
        return
    end
    -- 锁 1 血与玩家是否接管无关，已有同 Kind 时不重复添加，也不取得其清理归属。
    if not self._proxy:CheckBuffByKind(uuid, CHAOS_LOCK_LIFE_MAGIC_ID) then
        self._proxy:ApplyMagic(uuid, uuid, CHAOS_LOCK_LIFE_MAGIC_ID, 1)
        self._chaosLockLifeBuffNpcUUID = uuid
    end
    if uuid == self._proxy:GetLocalPlayerNpcId() then
        -- 恢复现场可能已有无敌但没有本关归属记录，玩家接管时仍必须移除这项无敌。
        if self._proxy:CheckBuffByKind(uuid, CHAOS_INVINCIBLE_MAGIC_ID) then
            self._proxy:RemoveBuff(uuid, CHAOS_INVINCIBLE_MAGIC_ID)
        end
        self._chaosInvincibleBuffNpcUUID = 0
    elseif not self._proxy:CheckBuffByKind(uuid, CHAOS_INVINCIBLE_MAGIC_ID) then
        self._proxy:ApplyMagic(uuid, uuid, CHAOS_INVINCIBLE_MAGIC_ID, 1)
        self._chaosInvincibleBuffNpcUUID = uuid
    end
end

-- 战后、实例替换和离关时，只清理由本关实际添加的保护；Actor 销毁后清除旧记录。
---@return nil
function XLevelScript70102:ClearChaosBattleProtection()
    local invincibleUuid = self._chaosInvincibleBuffNpcUUID
    self._chaosInvincibleBuffNpcUUID = 0
    if invincibleUuid ~= 0 and self._proxy:CheckNpc(invincibleUuid) and self._proxy:CheckBuffByKind(invincibleUuid, CHAOS_INVINCIBLE_MAGIC_ID) then
        self._proxy:RemoveBuff(invincibleUuid, CHAOS_INVINCIBLE_MAGIC_ID)
    end
    local lockLifeUuid = self._chaosLockLifeBuffNpcUUID
    self._chaosLockLifeBuffNpcUUID = 0
    if lockLifeUuid ~= 0 and self._proxy:CheckNpc(lockLifeUuid) and self._proxy:CheckBuffByKind(lockLifeUuid, CHAOS_LOCK_LIFE_MAGIC_ID) then
        self._proxy:RemoveBuff(lockLifeUuid, CHAOS_LOCK_LIFE_MAGIC_ID)
    end
end

-- 本关手操标记：8025054 对应现有 AddBuff Magic，Buff 的 Kind 同样是 8025054。
-- enabled=true 仅允许给当前玩家主控的卡俄斯加 Buff；false 用于切出或生命周期清理。
-- 先用 NPC Kind 确认卡俄斯，再用 Buff Kind 检查主控标记是否已经生效。
function XLevelScript70102:SetChaosManualControlBuff(npcUUID, enabled)
    if not npcUUID or npcUUID == 0 or not self._proxy:CheckNpc(npcUUID) then
        if not enabled and self._chaosManualBuffNpcUUID == npcUUID then self._chaosManualBuffNpcUUID = 0 end
        return
    end
    if self._proxy:GetNpcKind(npcUUID) ~= CHAOS_NPC_KIND then
        return
    end
    if enabled then
        if npcUUID ~= self._proxy:GetLocalPlayerNpcId() then return end
        if self._chaosManualBuffNpcUUID ~= 0 and self._chaosManualBuffNpcUUID ~= npcUUID then
            self:SetChaosManualControlBuff(self._chaosManualBuffNpcUUID, false)
        end
        self._chaosManualBuffNpcUUID = npcUUID
        if not self._proxy:CheckBuffByKind(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID) then
            -- 用现有 AddBuff Magic 让卡俄斯给自身添加，避免重复叠加。
            self._proxy:ApplyMagic(npcUUID, npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID, 1, 0, 1)
        end
    else
        if self._chaosManualBuffNpcUUID == npcUUID then self._chaosManualBuffNpcUUID = 0 end
        if self._proxy:CheckBuffByKind(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID) then
            -- RemoveBuff 的第二参是 Buff Kind，不是运行时 Buff 实例 ID。
            self._proxy:RemoveBuff(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID)
        end
    end
    self:TraceChaosFightStateTree("ManualControlBuff", npcUUID,
        "buff=" .. tostring(CHAOS_MANUAL_CONTROL_BUFF_ID) .. " enabled=" .. tostring(enabled)
        .. " present=" .. tostring(self._proxy:CheckBuffByKind(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID)))
end

-- 清理本关记录的主控 Buff；实例已销毁时也清掉旧 UUID，不影响后续生命周期。
function XLevelScript70102:ClearChaosManualControlBuff()
    local uuid = self._chaosManualBuffNpcUUID
    self._chaosManualBuffNpcUUID = 0
    if uuid and uuid ~= 0 then self:SetChaosManualControlBuff(uuid, false) end
end

-- 只有本关成功暂停过的同一执行器才由本关直接恢复，保留其它流程已有的暂停。
-- AI 组件缺失或实际树未随仲裁暂停时，直接暂停战斗树；只有 PauseTree 成功才记录归属。
function XLevelScript70102:PauseChaosTreeDirectly(npcUUID, tree, nativeAI)
    local paused = tree:PauseTree()
    local owned = self._chaosDirectTreePause
    -- 保存当前执行器，恢复时核对同一对象，避免把重建后的树或别人的既有暂停直接恢复。
    if paused then
        self._chaosDirectTreePause = { NpcUUID = npcUUID, Tree = tree,
            Executor = tree.Executor, NativeAI = nativeAI }
    elseif owned and owned.NpcUUID == npcUUID then
        if owned.Tree ~= tree or owned.Executor ~= tree.Executor then
            self._chaosDirectTreePause = nil
        else
            owned.NativeAI = nativeAI
        end
    end
    return paused
end

-- 只控制卡俄斯的战斗状态树，不切换总 AI 开关，也不控制关卡表现状态树。
-- 有 AI 组件时走 LevelAction 来源的开关仲裁；没有 AI 组件时直接暂停实际状态树。
-- 暂停只阻止树继续下发动作，不自动打断已在播的动作；关卡技能另有主动打断流程。
function XLevelScript70102:SetChaosFightStateTreeEnabled(npcUUID, enabled, traceReason)
    local traceDetail = "requestedEnabled=" .. tostring(enabled) .. " reason=" .. tostring(traceReason)
    self:TraceChaosFightStateTree("TreeSwitchRequest", npcUUID, traceDetail)
    if not npcUUID or npcUUID == 0 or not self._proxy:CheckNpc(npcUUID) then
        self:TraceChaosFightStateTree("TreeSwitchSkipped", npcUUID, traceDetail .. " skipReason=InvalidNpc")
        return
    end
    if self._proxy:GetNpcKind(npcUUID) ~= CHAOS_NPC_KIND then
        self:TraceChaosFightStateTree("TreeSwitchSkipped", npcUUID, traceDetail .. " skipReason=NotChaos")
        return
    end
    local level = self._proxy.Level
    local npc = level and level:GetActor(npcUUID)
    local ai = npc and npc.AIComponent
    local tree = npc and npc.StateTreeComponent
    traceDetail = traceDetail .. (ai and " backend=AIComponent" or " backend=StateTreeComponent")
    self:TraceChaosFightStateTree("TreeSwitchBefore", npcUUID, traceDetail)

    if not enabled then
        -- 即使执行器尚未启动，也保留关卡暂停意图，后续 Update 会对齐。
        self._pausedChaosTreeNpcUUID = npcUUID
    end
    if ai then
        -- 提交/释放本关来源的开关，最终运行状态仍由 AI 组件结合其他来源决定。
        ai:SetFightStateTreeEnabled(enabled, CS.StatusSyncFight.EAIControlSource.LevelAction,
            CS.StatusSyncFight.ESetAIEnabledReason.QuestControl)
        local owned = self._chaosDirectTreePause
        if owned and owned.NpcUUID == npcUUID then owned.NativeAI = ai end
        -- 同值关闭票不一定触发重新暂停；树重启或组件晚到时仍核对实际执行器。
        if not enabled and npc.IsLocalControl and tree and not tree.IsPaused
            and not ai.ShouldRunFightStateTree then
            self:PauseChaosTreeDirectly(npcUUID, tree, ai)
        end
    -- AI 与状态树独立：有树无 AI 也必须停树，不能因 AI 为空跳过玩家接管。
    elseif tree then
        if not enabled then self:PauseChaosTreeDirectly(npcUUID, tree, nil) end
    else
        self:TraceChaosFightStateTree("TreeSwitchSkipped", npcUUID, traceDetail .. " skipReason=MissingTree")
    end

    if enabled then
        local owned = self._chaosDirectTreePause
        if owned and owned.NpcUUID == npcUUID then
            -- AI 后续出现时也按当前仲裁结果释放直接暂停，不越过其它来源的关闭票。
            if tree == owned.Tree and tree.Executor == owned.Executor
                and (not ai or ai.ShouldRunFightStateTree) then
                tree:ResumeTree()
            end
            self._chaosDirectTreePause = nil
        end
        if self._pausedChaosTreeNpcUUID == npcUUID then self._pausedChaosTreeNpcUUID = 0 end
    end
    self:TraceChaosFightStateTree("TreeSwitchAfter", npcUUID, traceDetail)
end

-- 无 AI 组件的树重启没有禁用票可读；关卡维持手操/指令期间的暂停意图。
-- 每帧补齐换人事件遗漏、恢复现场或树重建后的状态；主控 Buff 与树暂停条件分别计算。
function XLevelScript70102:SyncChaosFightStateTreeControl()
    if not self._ptStageInitialized and not (self._ptStageClosing and self._stageController) then return end
    local uuid = self:GetChaosNpcUUID()
    if not uuid or uuid == 0 then return end
    local npc = self._proxy.Level:GetActor(uuid)
    -- 仅在本客户端负责模拟的实例上同步；这项判断本身不代表它是玩家当前主控。
    if not npc or not npc.IsLocalControl then return end
    -- 恢复现场、漏换人事件或同 UUID 复活丢失 Buff 时补齐；已有 Buff 时不重复施加。
    local isPlayer = uuid == self._proxy:GetLocalPlayerNpcId()
    if isPlayer and (self._chaosManualBuffNpcUUID ~= uuid
        or not self._proxy:CheckBuffByKind(uuid, CHAOS_MANUAL_CONTROL_BUFF_ID)) then
        self:SetChaosManualControlBuff(uuid, true)
    elseif not isPlayer and self._chaosManualBuffNpcUUID ~= 0 then
        self:ClearChaosManualControlBuff()
    end
    local request = self._levelSkillRequest
    -- 手操、关卡技能或 PT 退场动作期间停树；只有手操才添加 8025054。
    local shouldPause = isPlayer or self._ptStageClosing or uuid == self._chaosPTReturnNpcUUID
        or (request and request.NpcUUID == uuid and request.TreePaused == true)
    local ai, tree = npc.AIComponent, npc.StateTreeComponent
    local owned = self._chaosDirectTreePause
    if shouldPause then
        -- 只有暂停意图未对齐、树又在运行、关闭票丢失或 AI 组件晚到时重新提交。
        -- 用 IsRunning 检查，避免对未启动/已结束的树逐帧无效暂停。
        local needSync = self._pausedChaosTreeNpcUUID ~= uuid
            or (tree and tree.IsRunning)
            or (ai and ai.IsFightStateTreeEnabled)
            or (ai and owned and owned.NpcUUID == uuid and owned.NativeAI ~= ai)
        if needSync then self:SetChaosFightStateTreeEnabled(uuid, false, "StateSync") end
    elseif self._pausedChaosTreeNpcUUID == uuid or (owned and owned.NpcUUID == uuid) then
        self:SetChaosFightStateTreeEnabled(uuid, true, "StateSyncRelease")
    end
end

-- 结束本关接管时释放暂停；直接恢复仍遵守本关归属和当前 AI 仲裁，不强行启动任意树。
function XLevelScript70102:ReleaseChaosFightStateTree()
    if self._pausedChaosTreeNpcUUID == 0 then return end
    self:SetChaosFightStateTreeEnabled(self._pausedChaosTreeNpcUUID, true, "StageRelease")
    -- Actor 已移除时也清掉本段记录，不把旧 UUID 带入后续生命周期。
    self._pausedChaosTreeNpcUUID = 0
    self._chaosDirectTreePause = nil
end

-- PT 接管期间才向基类转交 Lua 事件，前段剧情和离关后不继续处理本段玩法事件。
function XLevelScript70102:HandleLuaEvent(eventType, eventArgs)
    if self._terminated or not self._ptStageInitialized then return end
    Base.HandleLuaEvent(self, eventType, eventArgs)
end

-- 沿用 PT 基类事件分发，同时受本关生命周期限制。
function XLevelScript70102:DispatchLuaEvent(eventType, eventArgs, targetType)
    if self._terminated or not self._ptStageInitialized then return end
    return Base.DispatchLuaEvent(self, eventType, eventArgs, targetType)
end

-- 仅本地玩家进入 SuperCombo 或结束 PT 时切换头像表现，保留控制中心原有 PT 处理。
---@param playerUUID integer
---@param prevState number|userdata
---@param nextState number|userdata
---@return nil
function XLevelScript70102:OnPowerTimeStateChanged(playerUUID, prevState, nextState)
    local center = self._fightControlCenter
    local controller = center:GetSwitchController()
    if not controller or not controller.Player or controller.Player.UUID ~= playerUUID then
        return
    end
    local stateValue = center:GetHaru2PTStateValue(nextState)
    if center:IsHaru2PTActiveState(stateValue) or stateValue == _G.EHaru2PTState.End then
        self:SyncChaosPortraitState(stateValue)
    end
end

-- 只记录正常激活态结束时的卡俄斯；回归交接在控制中心 Update 中完成，不在事件栈里施放。
---@param prevState number|userdata
function XLevelScript70102:OnCommanderPTEnd(prevState)
    if not self._ptStageInitialized or self._ptStageClosing or self._ptStageClosed or self._terminated
        or not self._fightControlCenter:IsHaru2PTActiveState(prevState) or self._chaosPTReturnNpcUUID ~= 0 then
        return
    end
    local uuid = self:GetChaosNpcUUID()
    if uuid ~= 0 and uuid == self._proxy:GetLocalPlayerNpcId() then
        self._chaosPTReturnNpcUUID = uuid
        self._chaosPTReturnCasting = false
        self._chaosPTReturnDeadline = 0
    end
end

-- PT普通切换会被C#强制留场；卡俄斯接管后通过正式三态接口让本人指挥官退到后台。
-- 换人锁尚未释放或同步回滚时按间隔重试；恢复现场没有SwitchChar事件也能补齐。
---@return nil
function XLevelScript70102:SyncCommanderBackstage()
    if not self._ptStageInitialized or self._ptStageClosing or self._ptStageClosed or self._terminated then
        self._commanderBackstageRetryTime = 0
        return
    end
    local proxy = self._proxy
    local commanderUUID = self._commanderUUID
    local currentUUID = proxy:GetLocalPlayerNpcId()
    if commanderUUID == 0 or currentUUID == 0 or currentUUID == commanderUUID or not proxy:CheckNpc(currentUUID) or proxy:GetNpcKind(currentUUID) ~= CHAOS_NPC_KIND then
        self._commanderBackstageRetryTime = 0
        return
    end
    local commander = proxy.Level:GetActor(commanderUUID)
    if not commander or not commander.IsLocalControl or commander.IsDead or proxy:IsNpcBackState(commanderUUID) then
        self._commanderBackstageRetryTime = 0
        return
    end
    local now = proxy:GetFightTime()
    if now < self._commanderBackstageRetryTime then
        return
    end
    self._commanderBackstageRetryTime = now + COMMANDER_BACKSTAGE_RETRY_INTERVAL
    proxy:ChangeCharStayState(commanderUUID, COMMANDER_BACKGROUND_STATE, proxy:GetNpcPosition(commanderUUID))
end

-- PT能量已经耗尽时保留回归意图，当前主控卡俄斯的大招完整退出后才允许自动换人。
---@return boolean
function XLevelScript70102:ShouldDelayCommanderReturn()
    if not self._ptStageInitialized or self._ptStageClosing or self._ptStageClosed or self._terminated then
        return false
    end
    local proxy = self._proxy
    local npcUUID = proxy:GetLocalPlayerNpcId()
    if npcUUID == 0 or not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) or proxy:GetNpcKind(npcUUID) ~= CHAOS_NPC_KIND then
        return false
    end
    local hasAction, actionId = proxy:TryGetCurrentAction(npcUUID)
    return hasAction and CHAOS_ULTIMATE_ACTION_IDS[actionId] == true
end

-- 指挥官已接管后，卡俄斯留场强制释放一次 7013803；动作退出后才释放本段停树意图。
function XLevelScript70102:UpdateChaosPTReturnAction()
    local uuid = self._chaosPTReturnNpcUUID
    if uuid == 0 then
        return
    end
    local npc = self._proxy.Level:GetActor(uuid)
    local currentUUID = self._proxy:GetLocalPlayerNpcId()
    if not self._ptStageInitialized or self._ptStageClosing or self._ptStageClosed or self._terminated
        or not npc or not npc.IsLocalControl or npc.IsDead or not npc.SkillActionComponent
        or currentUUID ~= self._commanderUUID and currentUUID ~= uuid then
        self:ClearChaosPTReturnAction()
        return
    end
    if self._chaosPTReturnCasting then
        if currentUUID == uuid or not self._proxy:CheckNpcCurrentAction(uuid, CHAOS_PT_RETURN_ACTION_ID) then
            self:ClearChaosPTReturnAction()
        end
        return
    end
    if currentUUID ~= self._commanderUUID then
        return
    end
    self:SetChaosFightStateTreeEnabled(uuid, false, "PTReturn")
    local now = self._proxy:GetFightTime()
    if self._chaosPTReturnDeadline == 0 then
        self._chaosPTReturnDeadline = now + LEVEL_SKILL_ABORT_TIMEOUT
    elseif now >= self._chaosPTReturnDeadline then
        XLog.Error("[70102] PT 回归后卡俄斯退场动作 7013803 未能起手，已结束本次请求。")
        self:ClearChaosPTReturnAction()
        return
    end
    -- 强制动作入口会处理旧动作中断，保留 7013803 的动画、特效和 0.55 秒退一翅 Magic 帧。
    self._chaosPTReturnCasting = true
    local accepted = self._proxy:CastSkillActionNotCheck(uuid, CHAOS_PT_RETURN_ACTION_ID, 0, 0)
    if self._chaosPTReturnNpcUUID == uuid then
        self._chaosPTReturnCasting = accepted
    end
end

-- 先清本次请求，再按主控、关卡技能和剧情收尾的现有规则恢复状态树。
function XLevelScript70102:ClearChaosPTReturnAction()
    self._chaosPTReturnNpcUUID = 0
    self._chaosPTReturnCasting = false
    self._chaosPTReturnDeadline = 0
    self:SyncChaosFightStateTreeControl()
end

-- 沧龙战中，从本关指挥官切入试用卡俄斯时，根据当前二翅标记选择登场动作。
-- 7013501 的 3.4 秒帧添加 7013993；正常切出保留，提前打断或形态变化后以实际 Buff 为准。
-- 此处只选动作；换人完成事件确认本地主控并暂停卡俄斯状态树后，由控制中心施放一次。
---@param outNpcUUID integer
---@param inNpcUUID integer
---@return integer|nil
function XLevelScript70102:GetNormalSwitchInActionOverride(outNpcUUID, inNpcUUID)
    if self._ptStageInitialized and not self._ptStageClosing and not self._ptStageClosed
        and outNpcUUID == self._commanderUUID and inNpcUUID == self:GetChaosNpcUUID() then
        if self._proxy:CheckBuffByKind(inNpcUUID, CHAOS_TWO_WING_BUFF_KIND) then
            return CHAOS_TWO_WING_SWITCH_IN_ACTION_ID
        end
        return CHAOS_SWITCH_IN_ACTION_ID
    end
end

-- 控制中心优先读取已有表格配置；此回调仅补充指挥官缺失的普通登场动作配置。
function XLevelScript70102:GetCommanderSwitchInConfig(npcUUID, actionType)
    if actionType == CS.StatusSyncFight.ESwitchInActionType.BaseAttack and
        self._proxy:GetNpcKind(npcUUID) == COMMANDER_NPC_KIND then
        return self._commanderSwitchInConfig
    end
end

-- 开战接管条件：本人指挥官及试用卡俄斯均已就绪。重连后若 PT 已开启，允许主控仍是卡俄斯。
---@return XController|nil
---@return XNpc|nil
function XLevelScript70102:GetReadyCommanderController()
    local controller = self._fightControlCenter:GetSwitchController()
    if not controller or not controller.Player or not controller.PlayerNpc then return nil end
    local commander = self:GetCommanderNpc(controller)
    if not commander then return nil end
    local chaosUUID = self:GetChaosNpcUUID(controller)
    if chaosUUID == 0 then
        return nil
    end
    local currentUUID = controller.PlayerNpc.UUID
    if currentUUID == commander.UUID or currentUUID == chaosUUID and self._proxy:Haru2IsCommanderPT() then
        return controller, commander
    end
end

-- 优先使用阶段初始化保存的指挥官 UUID，从编队取存活且加载完成的回归目标。
function XLevelScript70102:GetCommanderNpc(controller)
    if not controller or not controller.Player or not controller.AllPlayerNpcs then return nil end
    local targetUUID = self._commanderUUID ~= 0 and self._commanderUUID or self._proxy:GetLocalPlayerSelfNpcId()
    local commander = nil
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if npc.UUID == targetUUID and not npc.IsDead and self._fightControlCenter:IsNpcLoadCompleted(npc) and
            self._proxy:GetNpcKind(npc.UUID) == COMMANDER_NPC_KIND then
            commander = npc
            break
        end
    end
    enumerator:Dispose()
    return commander
end

-- 战后等待时对指定输入逐项增加禁用计数；已有本段记录时不重复增加。
function XLevelScript70102:AcquireClosingInput()
    if self._closingInputManager or not XMain.IsClient then return end
    local fight = CS.StatusSyncFight.XFightClient.FightInstance
    local inputManager = fight and fight.InputManager
    if not inputManager then return end
    self._closingInputManager = inputManager
    for _, key in ipairs(CLOSING_INPUT_KEYS) do inputManager:BlockButtonOp(true, key) end
end

-- 与本段增加的禁用计数一一配对释放，保留其他流程持有的输入禁用。
function XLevelScript70102:ReleaseClosingInput()
    if not self._closingInputManager then return end
    for _, key in ipairs(CLOSING_INPUT_KEYS) do self._closingInputManager:BlockButtonOp(false, key) end
    self._closingInputManager = nil
end

---演出及回归期间暂停 PT 计时、禁用普通换人；现场恢复时控制器可能稍后才加载。
function XLevelScript70102:HoldClosingSwitchAndPT()
    if not self._ptStageClosing then return end
    if not self._stageController then
        local controller = self._fightControlCenter:GetSwitchController()
        if controller and controller.Player and controller.PlayerNpc then
            self:CaptureCommanderController(controller)
        end
    end
    if self._stageController and not self._cinematicPTPaused and self._proxy:Haru2IsCommanderPT() then
        self._cinematicPTPaused = true
        self._proxy:Haru2PausePtCountDown()
    end
    if self._stageController and self._stageController.CharSwitchMode ~= ECharSwitchMode.Disabled then
        self._stageController:SetCharSwitchMode(ECharSwitchMode.Disabled)
    end
end

-- 节点 49 开始收尾时清空 PT 能量，避免回归自动进入下一轮准备态。
function XLevelScript70102:StopCommanderPT()
    local controller = self._stageController
    local pt = controller and controller.Player and controller.Player.PowerTimeComponent
    if pt and pt.IsCommander then
        -- 先清能量，防止回归完成时自动进入下一轮 Prepare。
        if pt:GetPTEnergy() ~= 0 then
            pt:ModifyPtEnergy(0, CS.StatusSyncFight.EHaru2PTEnergyModifyType.Set)
        end
        if pt.CurrentState ~= EHaru2PTState.End then
            pt.PowerTimeFSM:Switch(EHaru2PTState.End)
        end
    end
end

---退出战斗或沧龙实例被替换时，注销本脚本持有的生命监听。
function XLevelScript70102:StopWatchingMosasaurusLife()
    self._finishThresholdReached = false
    self._finishHitInterrupted = false
    if self._watchedMosasaurusUUID == 0 then return end
    self._proxy:UnregisterNpcEnergyChangeEventByAttribOptimise(self._watchedMosasaurusUUID, ENpcAttrib.Life)
    self._watchedMosasaurusUUID = 0
end

---首进、恢复及换实例时补读生命，避免错过已经发生的最后一次扣血。
function XLevelScript70102:WatchMosasaurusLife()
    local uuid = self._proxy:GetNpcUUID(MOSASAURUS_PLACE_ID)
    if uuid == self._watchedMosasaurusUUID then return end
    self:StopWatchingMosasaurusLife()
    if uuid == 0 or self._proxy:GetNpcAttribMaxValueOptimise(uuid, ENpcAttrib.Life) <= 0 then return end
    self._watchedMosasaurusUUID = uuid
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(uuid, ENpcAttrib.Life)
    self:CheckMosasaurusFinishThreshold(uuid)
end

---血量回调只记下达线；表现更新优先打断，避免在造成这次伤害的技能调用栈中重入打断。
---@param uuid integer
function XLevelScript70102:CheckMosasaurusFinishThreshold(uuid)
    local maximum = self._proxy:GetNpcAttribMaxValueOptimise(uuid, ENpcAttrib.Life)
    if maximum <= 0 then return end
    local current = self._proxy:GetNpcAttribValueOptimise(uuid, ENpcAttrib.Life)
    self._finishThresholdReached = math.floor(current * 100 / maximum) <= MOSASAURUS_FINISH_PERCENT
    if not self._finishThresholdReached then self._finishHitInterrupted = false end
end

---只中断本端模拟的实际战斗角色。演出创建的独立演员不走此入口。
---@param uuid integer
function XLevelScript70102:InterruptBattleNpc(uuid)
    if uuid == 0 then return end
    local npc = self._proxy.Level:GetActor(uuid)
    if not npc or not npc.IsLocalControl or npc.IsDead then return end
    self._proxy:AbortAction(uuid, true)
    if self._proxy:CheckNpc(uuid) then self._proxy:NpcStopMove(uuid) end
end

---打断三名实战角色的当前动作并停止移动；同一主控与编队实例只处理一次。
function XLevelScript70102:InterruptMosasaurusCombat()
    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    local commanderUUID = self._proxy:GetLocalPlayerSelfNpcId()
    local chaosUUID = self:GetChaosNpcUUID(self._stageController or self._fightControlCenter:GetSwitchController())
    self:InterruptBattleNpc(playerUUID)
    if chaosUUID ~= playerUUID then self:InterruptBattleNpc(chaosUUID) end
    if commanderUUID ~= playerUUID then self:InterruptBattleNpc(commanderUUID) end
    self:InterruptBattleNpc(self._proxy:GetNpcUUID(MOSASAURUS_PLACE_ID))
end

---停下上一段实战，封住输入与在途登场技。任务节点可直接播放斩杀，不等待换人。
---@param interruptCombat boolean 是否还持有原战斗角色
function XLevelScript70102:BeginMosasaurusCinematic(interruptCombat)
    self._ptStageClosing = true
    self:ClearChaosPTReturnAction()
    self:ClearChaosBattleProtection()
    self:StopWatchingMosasaurusLife()
    self:AcquireClosingInput()
    self:HoldClosingSwitchAndPT()
    self._fightControlCenter._inputCacheMgr:ClearCache()
    self._fightControlCenter:ClearPendingSwitchInAction()
    self:CloseChaosLevelSkill(false)
    if interruptCombat then
        self:SyncChaosFightStateTreeControl()
        local bossUUID = self._proxy:GetNpcUUID(MOSASAURUS_PLACE_ID)
        if bossUUID ~= 0 then
            local boss = self._proxy.Level:GetActor(bossUUID)
            if boss and boss.IsLocalControl and boss.AIComponent then
                -- 与节点 24 退出使用同一关卡来源，先阻止本端沧龙在同步间隙重新出招。
                boss.AIComponent:SetAIEnabled(false, CS.StatusSyncFight.EAIControlSource.LevelAction,
                    CS.StatusSyncFight.ESetAIEnabledReason.QuestControl)
            end
        end
        self:InterruptMosasaurusCombat()
    end
    if IsDebug then
        XLog.Debug("[70102] 沧龙战已停，进入斩杀演出。")
    end
end

---只在节点 49 运行。保留真实换人请求和确认，以 Move 登场跳过回归普攻。
function XLevelScript70102:UpdateCommanderStageReturn()
    self:StopCommanderPT()
    self:HoldClosingSwitchAndPT()
    local controller = self._stageController
    local commander = self:GetCommanderNpc(controller)
    if not commander then return end

    -- 先等已发出的换人请求返回，避免把即将切出的指挥官提前判为回归成功。
    if controller.Player.LockComponent:HasOpLockOfType(CS.StatusSyncFight.ECharOpLockType.SwitchChar) then return end
    if self._proxy:GetLocalPlayerNpcId() ~= self._commanderUUID then
        local now = self._proxy:GetFightTime()
        if self._nextStageReturnRetryTime and now < self._nextStageReturnRetryTime then return end
        self._nextStageReturnRetryTime = now + RETURN_RETRY_INTERVAL
        local context = self._proxy:StartGameplaySwitchChar(commander.UUID)
        if context then
            -- 接口默认原地 Move 登场、动作 ID 为 0；卡俄斯留场但不延续移动，随后由任务移除试用。
            context.ActualSwitchType = CS.StatusSyncFight.ECharSwitchType.Normal
            context.ActualOutState = CS.StatusSyncFight.ECharState.Stay
            context.IsInAir = self._proxy:CheckNpcOnAir(context.OutNpcUUID)
            self._proxy:ExecSwitchChar(context, 0)
        end
        return
    end

    if self._proxy:Haru2IsCommanderReturnPending() and not self._proxy:Haru2CompleteCommanderReturn() then return end
    self:FinishCommanderStage(true)
end

-- 只有已完成回归且当前仍为有效主控的指挥官才写入黑板，供任务演出等待节点确认。
function XLevelScript70102:PublishCommanderReturnReady()
    if self._returnReadyUUID == 0 then return end
    if self._proxy:GetLocalPlayerNpcId() ~= self._returnReadyUUID or
        not self._proxy:CheckNpc(self._returnReadyUUID) or self._proxy:IsNpcDead(self._returnReadyUUID) then return end
    self._proxy:SetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY, self._returnReadyUUID)
end

-- 完成 PT 收尾并恢复原换人模式；正常回归则通知任务，异常离开则直接释放输入。
function XLevelScript70102:FinishCommanderStage(returnReady)
    if self._ptStageClosed or (not self._ptStageInitialized and not self._ptStageClosing) then return end
    self:CloseChaosLevelSkill(false)
    self._ptStageClosed = true
    self:ClearChaosPTReturnAction()
    local controller = self._stageController
    self:StopCommanderPT()
    local pt = controller and controller.Player and controller.Player.PowerTimeComponent
    if pt and pt.IsCommander then pt:LeaveCommanderLevel() end
    -- 在终止 PT 基类控制中心前，先清本关保护、主控 Buff 并释放状态树暂停。
    self:ClearChaosBattleProtection()
    self:ClearChaosManualControlBuff()
    self:ReleaseChaosFightStateTree()
    -- 直接从 44 离关时可能尚未初始化基类，仍需恢复输入、换人模式和此前暂停的 PT。
    if self._ptStageInitialized then Base.Terminate(self) end
    self._ptStageInitialized = false
    if controller then
        controller:SetCharSwitchMode(self._previousDefaultSwitchMode, true)
        controller:SetCharSwitchMode(self._previousSwitchMode)
    end
    self._stageController = nil
    if returnReady then
        self._returnReadyUUID = self._commanderUUID
        self:PublishCommanderReturnReady()
    else
        self:ReleaseClosingInput()
    end
end

-- 关卡销毁兜底：先标记终止，再清 Buff、技能、PT 和输入，阻止后续事件重新接管。
function XLevelScript70102:Terminate()
    self._terminated = true
    self:ClearChaosPTReturnAction()
    self:ClearChaosBattleProtection()
    self:StopWatchingMosasaurusLife()
    self:ClearChaosManualControlBuff()
    self:CloseChaosLevelSkill(true)
    self:FinishCommanderStage(false)
    self:ReleaseClosingInput()
end

return XLevelScript70102
