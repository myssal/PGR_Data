--v23
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local FightBase = require("Common/XFightBase")
local CommanderAimBuff = require("Buff/Buff_8032080")
local CommanderLevelBase = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightLevelBase_Present")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript100108Present : XHaru2CommanderFightLevelBase_Present
---@field _uuid integer 关卡占位UUID，固定为0，不绑定NPC。
---@field _initialized boolean 指挥官关卡模块已初始化。
---@field _terminated boolean 关卡表现脚本已结束。
---@field _commanderUUID integer 本人指挥官的固定回归目标。
---@field _chaosBornBuffNpcUUID integer 已完成出生Buff处理的卡俄斯实例，0表示等待出生并加载。
---@field _chaosManualBuffNpcUUID integer 已同步手操标记的卡俄斯实例。
---@field _chaosInvincibleBuffNpcUUID integer 本关实际添加无敌的卡俄斯实例，0表示没有归属。
---@field _pausedChaosTreeNpcUUID integer 本关暂停战斗树的卡俄斯实例。
---@field _chaosTreeAI XAIComponent|false 最近同步暂停意图的AI组件。
---@field _chaosDirectTree XStateTreeComponent|false 本关实际直接暂停的战斗树。
---@field _chaosDirectExecutor XStateTreeExecutor|false 直接暂停时的执行器，重建后不能沿用归属。
---@field _chaosPTReturnNpcUUID integer 等待PT退场动作的卡俄斯实例。
---@field _chaosPTReturnCasting boolean 本次退场动作是否已接受施放。
---@field _commanderBackstageRetryTime number 指挥官退到后台的下次重试时间，0表示尚未请求或已结束。
---@field _chaosPTReturnDeadline number 退场动作起手重试截止时间。
---@field _chaosPortraitSyncPending boolean 等待按当前PT状态同步卡俄斯头像。
---@field _commanderAimInputRestoreRequests table<number, boolean> 8032080结束后仍待恢复输入的原指挥官UUID。
---@field _commanderAimUiRestorePending boolean 是否仍待恢复8032080的全局Player来源UI。
---@field _commanderAimUiRestoreNpcUUID number 待恢复UI优先使用的原指挥官UUID。
---@field _localAimInputUiSyncPending boolean 本端切人或8032080屏蔽释放后待同步技能2、技能3与奥义的Input来源UI。
local XLevelScript100108Present = XDlcScriptManager.RegLevelPresentScript(100108, "XLevelScript100108Present", CommanderLevelBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local pairs = pairs
local next = next
local IsDebug = XMain.IsDebug
local SwitchChar = EWorldEvent.SwitchChar
local LevelDestroyNpc = EWorldEvent.LevelDestroyNpc

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COMMANDER_NPC_KIND = 7000
local COMMANDER_BACKGROUND_STATE = CS.StatusSyncFight.ECharState.Background
local COMMANDER_BACKSTAGE_RETRY_INTERVAL = 0.25
local CHAOS_NPC_KIND = 7013
local CHAOS_BORN_BUFF_ID = 8031098
local CHAOS_TIME_SLOW_IMMUNITY_BUFF_ID = 8031062
local CHAOS_STUN_IMMUNITY_BUFF_ID = 8033002
local CHAOS_MANUAL_CONTROL_BUFF_ID = 8025054
local CHAOS_INVINCIBLE_MAGIC_ID = 7008001
local CHAOS_TWO_WING_BUFF_KIND = 7013993
local CHAOS_SWITCH_IN_ACTION_ID = 7013501
local CHAOS_TWO_WING_SWITCH_IN_ACTION_ID = 7013007
local CHAOS_PT_RETURN_ACTION_ID = 7013803
local PORTRAIT_NORMAL_STATE = 0
local PORTRAIT_WEAK_LINK_STATE = 4
-- 三段奥义使用独立动作；按完整动作寿命等待，不以可打断后摇或固定秒数放行。
local CHAOS_ULTIMATE_ACTION_IDS = { [7013501] = true, [7013502] = true, [7013503] = true }
local PT_RETURN_START_TIMEOUT = 1
-- 底层重载按C#枚举类型匹配，不能传XDlcFightEnum中的Lua数字。
local AIM_INPUT_KEY = CS.StatusSyncFight.ENpcOperationKey.Ball2
local ULTIMATE_INPUT_KEY = CS.StatusSyncFight.ENpcOperationKey.ExSkill
local SPECIAL_BALL_INPUT_KEY = CS.StatusSyncFight.ENpcOperationKey.Ball3
local CONTROL_PANEL_PROXY_TYPE = typeof(CS.StatusSyncFight.XUiHaru2FightMainLineControlPanel)
local CONTROL_PANEL_NODE_TYPE = typeof(CS.StatusSyncFight.XUiHaru2MainLineControlPanelNode)
local CHANGE_NPC_UI_SOURCE = CS.StatusSyncFight.EUiStateControlSource.ChangeNpc
local INPUT_UI_CONTROL_SOURCE = CS.StatusSyncFight.EUiStateControlSource.Input
local INPUT_UI_SHOW_STATE = CS.StatusSyncFight.EUiState.Show
local INPUT_UI_DISABLE_STATE = CS.StatusSyncFight.EUiState.Disable
local AI_CONTROL_SOURCE = CS.StatusSyncFight.EAIControlSource.LevelAction
local AI_CONTROL_REASON = CS.StatusSyncFight.ESetAIEnabledReason.QuestControl
local BASE_ATTACK_ACTION_TYPE = CS.StatusSyncFight.ESwitchInActionType.BaseAttack
-- 控制中心只读取并持有配置，不修改内容；普通登场缺表时复用70102的指挥官普攻回归动作。
local COMMANDER_SWITCH_IN_CONFIG = { ActionID = 7000001, Distance = 0, Angle = 0, Type = 1 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XLevelScript100108Present:Ctor(proxy)
    self._initialized = false
    self._terminated = false
    self._commanderUUID = 0
    self._commanderBackstageRetryTime = 0
    self._chaosBornBuffNpcUUID = 0
    self._chaosManualBuffNpcUUID = 0
    self._chaosInvincibleBuffNpcUUID = 0
    self._pausedChaosTreeNpcUUID = 0
    self._chaosTreeAI = false
    self._chaosDirectTree = false
    self._chaosDirectExecutor = false
    self._chaosPTReturnNpcUUID = 0
    self._chaosPTReturnCasting = false
    self._chaosPTReturnDeadline = 0
    self._chaosPortraitSyncPending = true
    self._commanderAimInputRestoreRequests = {}
    self._commanderAimUiRestorePending = false
    self._commanderAimUiRestoreNpcUUID = 0
    self._localAimInputUiSyncPending = false
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
-- 仅本地玩家进入SuperCombo或结束PT时切换头像表现，保留控制中心原有PT处理。
---@param playerUUID integer
---@param prevState number|userdata
---@param nextState number|userdata
---@return nil
function XLevelScript100108Present:OnPowerTimeStateChanged(playerUUID, prevState, nextState)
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

-- 控制中心通知PT结束时仅记录请求，不在事件栈里重新施放动作。
---@param prevState number|userdata
---@return nil
function XLevelScript100108Present:OnCommanderPTEnd(prevState)
    if self._terminated or not self._fightControlCenter._commanderInitialized or not self._fightControlCenter:IsHaru2PTActiveState(prevState) or self._chaosPTReturnNpcUUID ~= 0 then
        return
    end
    local npcUUID = self:GetChaosNpcUUID()
    if npcUUID ~= 0 and npcUUID == self._proxy:GetLocalPlayerNpcId() then
        self._chaosPTReturnNpcUUID = npcUUID
        self._chaosPTReturnCasting = false
        self._chaosPTReturnDeadline = 0
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
-- 关卡使用独立初始化入口，不进入NPC的GetSelfNpcId或AI初始化。
---@return nil
function XLevelScript100108Present:Init()
    if self._initialized or self._terminated then
        return
    end
    self._uuid = 0
    self:InitLuaEvent()
    self._initialized = true
    -- 本关IMC由主线操作面板管理；保留父类的玩家容器、控制中心与事件初始化。
    self._playerNpcContainer:Init(function(npcUUID, index)
        local npcObj = self._proxy:GetActorScriptObject(EScriptType.Npc, npcUUID, self._proxy:GetNpcTemplate(npcUUID).ScriptId)
        if npcObj and npcObj.LevelCreateCallBack then
            npcObj:LevelCreateCallBack()
        end
    end, nil)
    self._fightControlCenter:Init()
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.LevelDestroyNpc)
end

-- 控制权恢复沿用同一初始化保护，不重复创建事件或指挥官模块。
---@return nil
function XLevelScript100108Present:GainControl()
    self:Init()
    self._chaosPortraitSyncPending = true
end

XLevelScript100108Present.CancelControl = FightBase.CancelControl

---@param deltaTime number
function XLevelScript100108Present:Update(deltaTime)
    if self._terminated then
        return
    end
    -- 只消费进入本次Update前登记的切人或屏蔽释放请求；更新中新登记的请求留到下一次处理。
    if self._localAimInputUiSyncPending then
        self._localAimInputUiSyncPending = false
        if not self:SyncLocalAimButtonInputUi() then
            self._localAimInputUiSyncPending = true
        end
    end
    -- Buff结束后由关卡继续恢复；放在PT初始化前，避免等待模型或控制中心时漏处理。
    if self._commanderAimUiRestorePending or next(self._commanderAimInputRestoreRequests) then
        self:UpdateCommanderAimButtonRestores()
    end
    -- 无敌保护不等待PT初始化完成；每帧兜底覆盖漏换人事件与存读档恢复。
    self:SyncChaosBattleProtection()
    -- 出生Buff不依赖PT初始化；兼容卡俄斯先于关卡脚本创建，等本地编队与模型加载完成后添加一次。
    if self._chaosBornBuffNpcUUID == 0 then
        local npcUUID = self:GetChaosNpcUUID()
        local proxy = self._proxy
        if npcUUID ~= 0 and proxy.Level:GetActor(npcUUID).IsLocalControl then
            -- 先记录实例，避免添加Buff触发同步事件时重复处理；后续主动移除不会自动补加。
            self._chaosBornBuffNpcUUID = npcUUID
            if not proxy:CheckBuffByKind(npcUUID, CHAOS_BORN_BUFF_ID) then
                proxy:ApplyMagic(npcUUID, npcUUID, CHAOS_BORN_BUFF_ID, 1, 0, 1)
            end
            -- 本关卡俄斯出生时同时获得时缓白名单与免疫晕眩。
            if not proxy:CheckBuffByKind(npcUUID, CHAOS_TIME_SLOW_IMMUNITY_BUFF_ID) then
                proxy:ApplyMagic(npcUUID, npcUUID, CHAOS_TIME_SLOW_IMMUNITY_BUFF_ID, 1, 0, 1)
            end
            if not proxy:CheckBuffByKind(npcUUID, CHAOS_STUN_IMMUNITY_BUFF_ID) then
                proxy:ApplyMagic(npcUUID, npcUUID, CHAOS_STUN_IMMUNITY_BUFF_ID, 1, 0, 1)
            end
            -- 出生时添加双翅形态标记；退场降阶后不自动补回。
            if not proxy:CheckBuffByKind(npcUUID, CHAOS_TWO_WING_BUFF_KIND) then
                proxy:ApplyMagic(npcUUID, npcUUID, CHAOS_TWO_WING_BUFF_KIND, 1, 0, 1)
            end
        end
    end
    local center = self._fightControlCenter
    if not center._commanderInitialized then
        local proxy = self._proxy
        local controller = center:GetSwitchController()
        if not controller or not controller.Player or not controller.PlayerNpc then
            return
        end
        -- 固定回归本人指挥官，不把当前主控卡俄斯误配置成PT结束的回归目标。
        local commanderUUID = proxy:GetLocalPlayerSelfNpcId()
        if commanderUUID == 0 or not proxy:CheckNpc(commanderUUID) or proxy:GetNpcKind(commanderUUID) ~= COMMANDER_NPC_KIND then
            return
        end
        local commander = proxy.Level:GetActor(commanderUUID)
        if commander.IsDead or not center:IsNpcLoadCompleted(commander) then
            return
        end
        self._commanderUUID = commanderUUID
        -- 仅建立指挥官PT配置，是否开放由关卡流程控制，不主动解除出生Buff或系统功能屏蔽。
        center._commanderInitialized = proxy:Haru2ConfigureCommanderPT(commanderUUID)
        if not center._commanderInitialized then
            return
        end
    end
    if self._chaosPortraitSyncPending then
        self:SyncChaosPortraitState(self._proxy:Haru2GetPTState())
    end
    -- 先对齐手操标记与停树意图，避免状态树和登场/退场动作同时下发指令。
    self:SyncChaosFightStateTreeControl()
    CommanderLevelBase.Update(self, deltaTime)
    self:SyncCommanderBackstage()
    -- PT回归由控制中心的安全更新点完成；确认指挥官接管后再施放卡俄斯退场动作。
    self:UpdateChaosPTReturnAction()
end

---@param eventType EWorldEvent
---@param eventArgs table
function XLevelScript100108Present:HandleEvent(eventType, eventArgs)
    if self._terminated then
        return
    end
    if eventType == LevelDestroyNpc and eventArgs.NpcId == self._chaosBornBuffNpcUUID then
        -- 旧实例销毁后，下一次卡俄斯出生重新执行一次出生Buff处理。
        self._chaosBornBuffNpcUUID = 0
    end
    if eventType == LevelDestroyNpc and eventArgs.NpcId == self._chaosInvincibleBuffNpcUUID then
        self._chaosInvincibleBuffNpcUUID = 0
    end
    if eventType == SwitchChar then
        self:SyncChaosBattleProtection()
    end
    if self._fightControlCenter._commanderInitialized and eventType == SwitchChar and eventArgs.InNpcUUID == self._proxy:GetLocalPlayerNpcId() then
        -- 重新切入卡俄斯时撤销旧退场请求；先停树和同步Buff，再由控制中心释放登场技。
        if eventArgs.InNpcUUID == self._chaosPTReturnNpcUUID then
            self:ClearChaosPTReturnAction()
        end
        self:SetChaosManualControlBuff(eventArgs.OutNpcUUID, false)
        self:SyncChaosFightStateTreeControl()
    end
    if eventType == EWorldEvent.PowerTimeStateChanged then
        self:OnPowerTimeStateChanged(eventArgs.PlayerUUID, eventArgs.PrevState, eventArgs.NextState)
    end
    CommanderLevelBase.HandleEvent(self, eventType, eventArgs)
    if eventType == SwitchChar and eventArgs.InNpcUUID == self._proxy:GetLocalPlayerNpcId() then
        -- 不在切人事件栈里刷新，等待输入管理器完成当前角色状态的切换。
        self._localAimInputUiSyncPending = true
        self:SyncCommanderBackstage()
    end
end

---@param eventType integer
---@param eventArgs table
function XLevelScript100108Present:HandleLuaEvent(eventType, eventArgs)
    if self._terminated then
        return
    end
    CommanderLevelBase.HandleLuaEvent(self, eventType, eventArgs)
end

function XLevelScript100108Present:Terminate()
    if self._terminated then
        return
    end
    self:UpdateCommanderAimButtonRestores()
    self._terminated = true
    -- 离关时不把旧UUID和恢复请求带到下一关；已销毁单位的输入不需要迁移。
    for npcUUID in pairs(self._commanderAimInputRestoreRequests) do
        self._commanderAimInputRestoreRequests[npcUUID] = nil
    end
    self._commanderAimUiRestorePending = false
    self._commanderAimUiRestoreNpcUUID = 0
    self._localAimInputUiSyncPending = false
    self:ClearChaosBattleProtection()
    if not self._initialized then
        return
    end
    self:ClearChaosManualControlBuff()
    self:ClearChaosPTReturnAction()
    self:ReleaseChaosFightStateTree()
    -- 保留父类的处决恢复锁与控制中心清理，不移除主线操作面板管理的IMC。
    if not self._executionTerminated then
        self._executionTerminated = true
        for owner in pairs(self._pbRecoveryLockOwners) do
            self:ReleaseHaru2PBRecoveryLock(owner)
        end
        self._knifeExecutionRecoveryOwners = false
        self._pbDirectEndRecoveryActions = false
        self._pbRecoveryLockOwners = false
        self._pbRecoveryLockNpcMap = false
        self._pbRecoverBrokenEvents = false
        self._fightControlCenter:Terminate()
    end
    self:ClearLuaEvent()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
-- 仅复用通用Lua事件能力；指挥官流程与处决方法由CommanderLevelBase自动继承。
XLevelScript100108Present.InitLuaEvent = FightBase.InitLuaEvent

---@param eventType integer
XLevelScript100108Present.RegisterLuaEvent = FightBase.RegisterLuaEvent

---@param eventType integer
XLevelScript100108Present.UnRegisterLuaEvent = FightBase.UnRegisterLuaEvent

XLevelScript100108Present.ClearLuaEvent = FightBase.ClearLuaEvent

-- 8032080实际释放后登记当前角色的Input来源补同步，并保留尚未完成的指挥官恢复请求。
---@param commanderUUID number 原本被屏蔽的指挥官UUID
---@param inputPending boolean 是否待恢复原指挥官输入
---@param uiPending boolean 是否待恢复全局UI
---@return boolean 是否接收请求
function XLevelScript100108Present:QueueCommanderAimButtonRestore(commanderUUID, inputPending, uiPending)
    if self._terminated then
        return false
    end
    self._localAimInputUiSyncPending = true
    if inputPending then
        self._commanderAimInputRestoreRequests[commanderUUID] = true
    end
    if uiPending then
        self._commanderAimUiRestorePending = true
        self._commanderAimUiRestoreNpcUUID = commanderUUID
    end
    return true
end

---@desc 重试尚未完成的输入和UI恢复；新屏蔽接管时结束旧请求，避免误解禁。
function XLevelScript100108Present:UpdateCommanderAimButtonRestores()
    local proxy = self._proxy
    local inputRequests = self._commanderAimInputRestoreRequests
    for commanderUUID in pairs(inputRequests) do
        -- 先消费本次请求，接口回调期间新登记的请求不会被返回后的清理覆盖。
        inputRequests[commanderUUID] = nil
        if not CommanderAimBuff.TryRestoreCommanderAimInput(proxy, commanderUUID) then
            inputRequests[commanderUUID] = true
        end
    end
    if self._commanderAimUiRestorePending then
        local commanderUUID = self._commanderAimUiRestoreNpcUUID
        self._commanderAimUiRestorePending = false
        self._commanderAimUiRestoreNpcUUID = 0
        if not CommanderAimBuff.TryRestoreCommanderAimUi(proxy, commanderUUID) then
            self._commanderAimUiRestorePending = true
            self._commanderAimUiRestoreNpcUUID = commanderUUID
        end
    end
end

-- 主干直接同步当前节点；7.0使用按NPC接口，避免读取该分支不存在的SwitchManager。
---@return boolean 是否已处理；当前角色UI尚未就绪时保留请求。
function XLevelScript100108Present:SyncLocalAimButtonInputUi()
    local proxy = self._proxy
    local npcUUID = proxy:GetLocalPlayerNpcId()
    if npcUUID == 0 or not proxy:CheckNpc(npcUUID) then
        return true
    end
    local npc = proxy.Level:GetActor(npcUUID)
    if not npc.IsLocalControl then
        return true
    end
    local fight = proxy.Level.Fight
    local uiManager = fight.UiManager
    if not uiManager.UiFightDLC then
        return false
    end
    -- 按已注册Proxy类型查询，避开枚举中旧子UI名称；未创建时静默等待下一次Update。
    local controlUi = uiManager:GetUi(CONTROL_PANEL_PROXY_TYPE)
    if not controlUi then
        return false
    end
    local switchManager = uiManager.SwitchManager
    if not switchManager then
        -- 7.0按NPC定向写入；只检查节点是否存在，不以按钮显隐作为恢复条件。
        local hasNpcUi = controlUi:GetNpcUiState(npc)
        if not hasNpcUi then
            return false
        end
        local inputEnabled = fight.InputManager:CheckOperationEnabled(npc, AIM_INPUT_KEY)
        local uiState = INPUT_UI_SHOW_STATE
        if not inputEnabled then
            uiState = INPUT_UI_DISABLE_STATE
        end
        controlUi:SetUiState(npc, AIM_INPUT_KEY, INPUT_UI_CONTROL_SOURCE, uiState)
        local ultimateInputEnabled = fight.InputManager:CheckOperationEnabled(npc, ULTIMATE_INPUT_KEY)
        local ultimateUiState = INPUT_UI_SHOW_STATE
        if not ultimateInputEnabled then
            ultimateUiState = INPUT_UI_DISABLE_STATE
        end
        controlUi:SetUiState(npc, ULTIMATE_INPUT_KEY, INPUT_UI_CONTROL_SOURCE, ultimateUiState)
        local specialBallInputEnabled = fight.InputManager:CheckOperationEnabled(npc, SPECIAL_BALL_INPUT_KEY)
        local specialBallUiState = INPUT_UI_SHOW_STATE
        if not specialBallInputEnabled then
            specialBallUiState = INPUT_UI_DISABLE_STATE
        end
        controlUi:SetUiState(npc, SPECIAL_BALL_INPUT_KEY, INPUT_UI_CONTROL_SOURCE, specialBallUiState)
        if IsDebug then
            XLog.Warning("[Skill2Diag][100108][InputUiSync] 7.0兼容v21；主控UUID/技能2输入/UI状态/奥义输入/UI状态/技能3输入/UI状态：", npcUUID, inputEnabled, uiState, ultimateInputEnabled, ultimateUiState, specialBallInputEnabled, specialBallUiState)
        end
        return true
    end
    -- 主干同签名Proxy接口会写公共Input开关，继续定向写当前节点。
    local nodes = controlUi.UiNodes
    if not nodes then
        return false
    end
    for index = 0, nodes.Count - 1 do
        local node = nodes[index]
        if node:GetType() == CONTROL_PANEL_NODE_TYPE then
            -- 后台节点由ChangeNpc来源禁用；只处理当前节点，不以按钮本身的可见性筛选。
            local hasState, rootState = switchManager:TryGetState(node, node.GameObject)
            if hasState and not rootState.DisableControlSource:HasFlag(CHANGE_NPC_UI_SOURCE) then
                local inputEnabled = fight.InputManager:CheckOperationEnabled(npc, AIM_INPUT_KEY)
                local uiState = INPUT_UI_SHOW_STATE
                if not inputEnabled then
                    uiState = INPUT_UI_DISABLE_STATE
                end
                node:SetUiState(AIM_INPUT_KEY, INPUT_UI_CONTROL_SOURCE, uiState)
                local ultimateInputEnabled = fight.InputManager:CheckOperationEnabled(npc, ULTIMATE_INPUT_KEY)
                local ultimateUiState = INPUT_UI_SHOW_STATE
                if not ultimateInputEnabled then
                    ultimateUiState = INPUT_UI_DISABLE_STATE
                end
                node:SetUiState(ULTIMATE_INPUT_KEY, INPUT_UI_CONTROL_SOURCE, ultimateUiState)
                local specialBallInputEnabled = fight.InputManager:CheckOperationEnabled(npc, SPECIAL_BALL_INPUT_KEY)
                local specialBallUiState = INPUT_UI_SHOW_STATE
                if not specialBallInputEnabled then
                    specialBallUiState = INPUT_UI_DISABLE_STATE
                end
                node:SetUiState(SPECIAL_BALL_INPUT_KEY, INPUT_UI_CONTROL_SOURCE, specialBallUiState)
                if IsDebug then
                    XLog.Warning("[Skill2Diag][100108][InputUiSync] 主干v21；主控UUID/技能2输入/UI状态/奥义输入/UI状态/技能3输入/UI状态：", npcUUID, inputEnabled, uiState, ultimateInputEnabled, ultimateUiState, specialBallInputEnabled, specialBallUiState)
                end
                return true
            end
        end
    end
    return false
end

-- 通用控制中心先读取已有登场表；只在指挥官普通登场缺少配置时使用此回调。
---@param npcUUID integer
---@param actionType ESwitchInActionType
---@return table|nil
function XLevelScript100108Present:GetCommanderSwitchInConfig(npcUUID, actionType)
    if actionType == BASE_ATTACK_ACTION_TYPE and self._proxy:GetNpcKind(npcUUID) == COMMANDER_NPC_KIND then
        return COMMANDER_SWITCH_IN_CONFIG
    end
end

-- 100108没有70102的试用角色约束，按本地编队和Npc Kind查找卡俄斯，不绑定试用编号3026。
---@return integer
function XLevelScript100108Present:GetChaosNpcUUID()
    local center = self._fightControlCenter
    local controller = center:GetSwitchController()
    if not controller or not controller.AllPlayerNpcs then
        return 0
    end
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    local npcUUID = 0
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if not npc.IsDead and center:IsNpcLoadCompleted(npc) and self._proxy:GetNpcKind(npc.UUID) == CHAOS_NPC_KIND then
            npcUUID = npc.UUID
            break
        end
    end
    enumerator:Dispose()
    return npcUUID
end

-- PT激活时恢复正常头像；其他初始状态使用弱连接暗罩，角色未加载时等待补同步。
---@param ptState number|userdata
---@return nil
function XLevelScript100108Present:SyncChaosPortraitState(ptState)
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

-- 只选择普通登场动作，不覆盖PT超Combo；由控制中心在提交换人上下文前调用。
---@param outNpcUUID integer
---@param inNpcUUID integer
---@return integer
function XLevelScript100108Present:GetNormalSwitchInActionOverride(outNpcUUID, inNpcUUID)
    if not self._terminated and self._fightControlCenter._commanderInitialized and outNpcUUID == self._commanderUUID and inNpcUUID == self:GetChaosNpcUUID() then
        if self._proxy:CheckBuffByKind(inNpcUUID, CHAOS_TWO_WING_BUFF_KIND) then
            return CHAOS_TWO_WING_SWITCH_IN_ACTION_ID
        end
        return CHAOS_SWITCH_IN_ACTION_ID
    end
    return 0
end

-- 仅保护本关的非主控卡俄斯；玩家接管时立即撤掉这层无敌，不改变其他保护Buff。
---@return nil
function XLevelScript100108Present:SyncChaosBattleProtection()
    if self._terminated then
        self:ClearChaosBattleProtection()
        return
    end
    local npcUUID = self:GetChaosNpcUUID()
    if npcUUID == 0 then
        self:ClearChaosBattleProtection()
        return
    end
    local invincibleUuid = self._chaosInvincibleBuffNpcUUID
    if invincibleUuid ~= 0 and invincibleUuid ~= npcUUID then
        self:ClearChaosBattleProtection()
    end
    local proxy = self._proxy
    if not proxy.Level:GetActor(npcUUID).IsLocalControl then
        return
    end
    if npcUUID == proxy:GetLocalPlayerNpcId() then
        -- 兼容恢复现场没有本关归属记录的情况，主控时仍移除这一Kind的无敌。
        self._chaosInvincibleBuffNpcUUID = 0
        if proxy:CheckBuffByKind(npcUUID, CHAOS_INVINCIBLE_MAGIC_ID) then
            proxy:RemoveBuff(npcUUID, CHAOS_INVINCIBLE_MAGIC_ID)
        end
    elseif not proxy:CheckBuffByKind(npcUUID, CHAOS_INVINCIBLE_MAGIC_ID) then
        self._chaosInvincibleBuffNpcUUID = npcUUID
        proxy:ApplyMagic(npcUUID, npcUUID, CHAOS_INVINCIBLE_MAGIC_ID, 1, 0, 1)
    end
end

-- 离关或实例替换时，只清理由本关实际添加的无敌；已销毁的Actor仅丢弃旧归属。
---@return nil
function XLevelScript100108Present:ClearChaosBattleProtection()
    local npcUUID = self._chaosInvincibleBuffNpcUUID
    self._chaosInvincibleBuffNpcUUID = 0
    local proxy = self._proxy
    if npcUUID ~= 0 and proxy:CheckNpc(npcUUID) and proxy:CheckBuffByKind(npcUUID, CHAOS_INVINCIBLE_MAGIC_ID) then
        proxy:RemoveBuff(npcUUID, CHAOS_INVINCIBLE_MAGIC_ID)
    end
end

---@param npcUUID integer
---@param enabled boolean
---@return nil
function XLevelScript100108Present:SetChaosManualControlBuff(npcUUID, enabled)
    local proxy = self._proxy
    if npcUUID == 0 or not proxy:CheckNpc(npcUUID) or proxy:GetNpcKind(npcUUID) ~= CHAOS_NPC_KIND then
        return
    end
    if enabled then
        if npcUUID ~= proxy:GetLocalPlayerNpcId() then
            return
        end
        if self._chaosManualBuffNpcUUID ~= 0 and self._chaosManualBuffNpcUUID ~= npcUUID then
            self:ClearChaosManualControlBuff()
        end
        self._chaosManualBuffNpcUUID = npcUUID
        if not proxy:CheckBuffByKind(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID) then
            proxy:ApplyMagic(npcUUID, npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID, 1, 0, 1)
        end
    else
        if self._chaosManualBuffNpcUUID == npcUUID then
            self._chaosManualBuffNpcUUID = 0
        end
        if proxy:CheckBuffByKind(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID) then
            proxy:RemoveBuff(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID)
        end
    end
end

---@return nil
function XLevelScript100108Present:ClearChaosManualControlBuff()
    local npcUUID = self._chaosManualBuffNpcUUID
    self._chaosManualBuffNpcUUID = 0
    local proxy = self._proxy
    if npcUUID ~= 0 and proxy:CheckNpc(npcUUID) and proxy:CheckBuffByKind(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID) then
        proxy:RemoveBuff(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID)
    end
end

-- AI组件和战斗状态树是独立组件；无AI时直接停树，只记录本关实际暂停成功的执行器。
---@param npcUUID integer
---@param enabled boolean
---@return nil
function XLevelScript100108Present:SetChaosFightStateTreeEnabled(npcUUID, enabled)
    local proxy = self._proxy
    if npcUUID == 0 or not proxy:CheckNpc(npcUUID) or proxy:GetNpcKind(npcUUID) ~= CHAOS_NPC_KIND then
        return
    end
    local npc = proxy.Level:GetActor(npcUUID)
    if not npc.IsLocalControl then
        return
    end
    local ai = npc.AIComponent
    local tree = npc.StateTreeComponent
    if not enabled then
        self._pausedChaosTreeNpcUUID = npcUUID
        self._chaosTreeAI = ai or false
    end
    if ai then
        ai:SetFightStateTreeEnabled(enabled, AI_CONTROL_SOURCE, AI_CONTROL_REASON)
    end
    if not enabled then
        -- 树重建后丢弃旧执行器归属；别人已暂停的树不计为本关直接暂停。
        if self._chaosDirectTree and (self._chaosDirectTree ~= tree or self._chaosDirectExecutor ~= tree.Executor) then
            self._chaosDirectTree = false
            self._chaosDirectExecutor = false
        end
        if tree and tree.IsRunning and (not ai or not ai.ShouldRunFightStateTree) and tree:PauseTree() then
            self._chaosDirectTree = tree
            self._chaosDirectExecutor = tree.Executor
        end
    else
        -- 仅恢复同一执行器，并继续尊重AI仲裁中其他来源的关闭状态。
        if tree and tree == self._chaosDirectTree and tree.Executor == self._chaosDirectExecutor and (not ai or ai.ShouldRunFightStateTree) then
            tree:ResumeTree()
        end
        self._chaosDirectTree = false
        self._chaosDirectExecutor = false
        self._chaosTreeAI = false
        if self._pausedChaosTreeNpcUUID == npcUUID then
            self._pausedChaosTreeNpcUUID = 0
        end
    end
end

---@return nil
function XLevelScript100108Present:ReleaseChaosFightStateTree()
    self:SetChaosFightStateTreeEnabled(self._pausedChaosTreeNpcUUID, true)
    -- Actor被移除时同样丢弃旧归属，不将旧实例记录带入后续关卡。
    self._pausedChaosTreeNpcUUID = 0
    self._chaosTreeAI = false
    self._chaosDirectTree = false
    self._chaosDirectExecutor = false
end

---@return nil
function XLevelScript100108Present:SyncChaosFightStateTreeControl()
    if self._terminated or not self._fightControlCenter._commanderInitialized then
        return
    end
    local npcUUID = self:GetChaosNpcUUID()
    if npcUUID == 0 then
        self:ClearChaosManualControlBuff()
        self:ReleaseChaosFightStateTree()
        return
    end
    if self._pausedChaosTreeNpcUUID ~= 0 and self._pausedChaosTreeNpcUUID ~= npcUUID then
        self:ReleaseChaosFightStateTree()
    end
    local npc = self._proxy.Level:GetActor(npcUUID)
    if not npc.IsLocalControl then
        return
    end
    local isPlayer = npcUUID == self._proxy:GetLocalPlayerNpcId()
    if isPlayer and (self._chaosManualBuffNpcUUID ~= npcUUID or not self._proxy:CheckBuffByKind(npcUUID, CHAOS_MANUAL_CONTROL_BUFF_ID)) then
        self:SetChaosManualControlBuff(npcUUID, true)
    elseif not isPlayer and self._chaosManualBuffNpcUUID ~= 0 then
        self:ClearChaosManualControlBuff()
    end
    local ai = npc.AIComponent
    local tree = npc.StateTreeComponent
    -- 真正退到后台时保持停树；留场且未手操、未执行PT退场时才释放本关暂停。
    if isPlayer or self._proxy:IsNpcBackState(npcUUID) or npcUUID == self._chaosPTReturnNpcUUID then
        -- 补齐漏换人事件、树重建或AI组件晚加载，不对已结束的树逐帧无效暂停。
        if self._pausedChaosTreeNpcUUID ~= npcUUID or tree and tree.IsRunning or ai and ai.IsFightStateTreeEnabled or ai and self._chaosTreeAI ~= ai then
            self:SetChaosFightStateTreeEnabled(npcUUID, false)
        end
    elseif self._pausedChaosTreeNpcUUID ~= 0 then
        self:ReleaseChaosFightStateTree()
    end
end

-- PT普通切换会被C#强制留场；卡俄斯接管后通过正式三态接口让本人指挥官退到后台。
-- 换人锁尚未释放或同步回滚时按间隔重试；恢复现场没有SwitchChar事件也能补齐。
---@return nil
function XLevelScript100108Present:SyncCommanderBackstage()
    if self._terminated or not self._fightControlCenter._commanderInitialized then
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

-- 同时覆盖正常耗尽与恢复现场已有的回归等待；死亡、销毁和非卡俄斯主控不阻塞回归。
---@return boolean
function XLevelScript100108Present:ShouldDelayCommanderReturn()
    if self._terminated then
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

---@return nil
function XLevelScript100108Present:UpdateChaosPTReturnAction()
    local npcUUID = self._chaosPTReturnNpcUUID
    if npcUUID == 0 then
        return
    end
    local proxy = self._proxy
    local npc = proxy.Level:GetActor(npcUUID)
    local currentUUID = proxy:GetLocalPlayerNpcId()
    if not npc or not npc.IsLocalControl or npc.IsDead or not npc.SkillActionComponent or currentUUID ~= self._commanderUUID and currentUUID ~= npcUUID then
        self:ClearChaosPTReturnAction()
        return
    end
    if self._chaosPTReturnCasting then
        if currentUUID == npcUUID or not proxy:CheckNpcCurrentAction(npcUUID, CHAOS_PT_RETURN_ACTION_ID) then
            self:ClearChaosPTReturnAction()
        end
        return
    end
    if currentUUID ~= self._commanderUUID then
        return
    end
    self:SetChaosFightStateTreeEnabled(npcUUID, false)
    local now = proxy:GetFightTime()
    if self._chaosPTReturnDeadline == 0 then
        self._chaosPTReturnDeadline = now + PT_RETURN_START_TIMEOUT
    elseif now >= self._chaosPTReturnDeadline then
        XLog.Error("[100108] PT回归后卡俄斯退场动作7013803未能起手，已结束本次请求。")
        self:ClearChaosPTReturnAction()
        return
    end
    -- 保留7013803的动画、特效和0.55秒退一翅Magic帧，不直接移除形态Buff。
    self._chaosPTReturnCasting = true
    local accepted = proxy:CastSkillActionNotCheck(npcUUID, CHAOS_PT_RETURN_ACTION_ID, 0, 0)
    if self._chaosPTReturnNpcUUID == npcUUID then
        self._chaosPTReturnCasting = accepted
    end
end

---@return nil
function XLevelScript100108Present:ClearChaosPTReturnAction()
    self._chaosPTReturnNpcUUID = 0
    self._chaosPTReturnCasting = false
    self._chaosPTReturnDeadline = 0
    self:SyncChaosFightStateTreeControl()
end

return XLevelScript100108Present
