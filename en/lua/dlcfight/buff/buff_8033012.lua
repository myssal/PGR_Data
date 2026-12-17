--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033012 : XBuffBase
---@field private _hasControl boolean 本端是否可以执行Buff逻辑
---@field private _finished boolean 是否已完成并请求移除
---@field private _manualSuccess boolean 检测期间是否已由玩家完成PT切卡俄斯
---@field private _checkDeadline number 八秒检测截止的战斗时间
---@field private _operationDeadline number 自动操作的短暂等待截止时间
---@field private _phase integer 检测、启动PT、切人和普攻的执行阶段
---@field private _playerUUID integer 本次检测绑定的本端玩家实例
---@field private _chaosUUID integer 自动切换请求对应的卡俄斯实例
local BuffScript = XDlcScriptManager.RegBuffScript(8033012, "XBuffScript8033012", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient
local LevelPresent = EScriptType.LevelPresent

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BUFF_KIND = 8033012
local CHECK_SECONDS = 6
-- 源表寿命为10秒；留出1.5秒处理原生输入及切人回调，不重试开启PT或重复普攻。
local OPERATION_WAIT_SECONDS = 1.5
local CHAOS_NPC_KIND = 7013
local PT_START_SKILL_ID = 7000115
local PT_START_KEY = CS.StatusSyncFight.ENpcOperationKey.Haru2PowerTimeStartSkill
local ATTACK_KEY = CS.StatusSyncFight.ENpcOperationKey.Attack
local SWITCH_KEY_1 = CS.StatusSyncFight.ENpcOperationKey.SwitchNpc1
local SWITCH_KEY_2 = CS.StatusSyncFight.ENpcOperationKey.SwitchNpc2
local NO_OPERATION_KEY = CS.StatusSyncFight.ENpcOperationKey.None
local OPERATION_DOWN = CS.StatusSyncFight.EOperationType.Down
local OPERATION_UP = CS.StatusSyncFight.EOperationType.Up
local PT_SYSTEM_FUNCTION = CS.StatusSyncFight.ESystemFunctionType.Haru2PowerTime
local PHASE_OBSERVE = 0
local PHASE_WAIT_PT = 1
local PHASE_SWITCH = 2
local PHASE_WAIT_CONTROL = 3
local PHASE_ATTACK = 4

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因接管控制权初始化
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._hasControl = IsClient
    if not isGainControl or self._checkDeadline == nil then
        self._finished = false
        self._manualSuccess = false
        self._checkDeadline = self._proxy:GetFightTime() + CHECK_SECONDS
        self._operationDeadline = 0
        self._phase = PHASE_OBSERVE
        self._playerUUID = 0
        self._chaosUUID = 0
    end
    if IsClient then
        self._proxy:RegisterEvent(EWorldEvent.PowerTimeStateChanged)
        self._proxy:RegisterEvent(EWorldEvent.SwitchChar)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次逻辑更新间隔，单位为秒
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._hasControl or self._finished then
        return
    end
    local proxy = self._proxy
    local fightTime = proxy:GetFightTime()
    local controller = proxy.Level.CurrentController
    if not controller or not controller.IsLocalController or not controller.Alive or not controller.Player or not controller.PlayerNpc then
        if fightTime >= self._checkDeadline then
            self:FinishBuff()
        end
        return
    end
    local playerUUID = controller.Player.UUID
    if self._playerUUID == 0 then
        self._playerUUID = playerUUID
    elseif self._playerUUID ~= playerUUID then
        self:FinishBuff()
        return
    end
    local npc = controller.PlayerNpc
    if npc.IsDead then
        self:FinishBuff()
        return
    end
    if self._phase == PHASE_OBSERVE then
        if self._manualSuccess or self:IsPlayerControllingChaos() then
            self:FinishBuff()
        elseif fightTime >= self._checkDeadline then
            self:BeginAutomaticPT(controller, npc, fightTime)
        end
        return
    end
    if fightTime >= self._operationDeadline then
        self:FinishBuff()
        return
    end
    if self._phase == PHASE_WAIT_PT then
        if proxy:Haru2IsPTActive() then
            self._phase = PHASE_SWITCH
        end
        return
    end
    if not proxy:Haru2IsPTActive() then
        self:FinishBuff()
        return
    end
    if self._phase == PHASE_SWITCH then
        if npc.Template.Kind == CHAOS_NPC_KIND then
            self._chaosUUID = npc.UUID
            self._phase = PHASE_ATTACK
            return
        end
        local center = self:GetFightControlCenter()
        local chaos, key = self:GetChaosSwitchTarget(controller)
        if not center or not chaos or not proxy:CanRequestPlayerSwitch() then
            self:FinishBuff()
            return
        end
        -- 只提交一次真实头像切人请求，保留入场动作、控制权、相机及AI的原生交接。
        self._chaosUUID = chaos.UUID
        self._phase = PHASE_WAIT_CONTROL
        center:OnHaru2PortraitClick(proxy:Haru2GetPTState(), key, chaos.UUID)
        return
    end
    if self._phase == PHASE_WAIT_CONTROL then
        if npc.UUID == self._chaosUUID and npc.Template.Kind == CHAOS_NPC_KIND then
            self._phase = PHASE_ATTACK
        end
        return
    end
    if self._phase == PHASE_ATTACK then
        if npc.UUID ~= self._chaosUUID or npc.Template.Kind ~= CHAOS_NPC_KIND then
            self:FinishBuff()
            return
        end
        local inputManager = proxy.Level.Fight.InputManager
        local found, attackKey = npc.InputHandleComponent:TryGetOperationKey(ATTACK_KEY)
        if not inputManager or not found or not attackKey.IsEnableState then
            self:FinishBuff()
            return
        end
        if not inputManager:CheckOperationEnabled(ATTACK_KEY) or attackKey.IsDown or inputManager:QueryKeyHold(ATTACK_KEY) then
            return
        end
        -- 按下/松开成对入队；只模拟一次点击，普攻仍由卡俄斯现有技能组处理。
        self._hasControl = false
        inputManager:OperateFromUiPointer(ATTACK_KEY, OPERATION_DOWN)
        inputManager:OperateFromUiPointer(ATTACK_KEY, OPERATION_UP, true)
        self:FinishBuff()
    end
end

---@param eventType number 世界事件类型
---@param eventArgs table 框架提供的事件参数，不跨帧保存
---@return nil
function BuffScript:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if not self._hasControl or self._finished or self._phase ~= PHASE_OBSERVE then
        return
    end
    if eventType ~= EWorldEvent.PowerTimeStateChanged and eventType ~= EWorldEvent.SwitchChar then
        return
    end
    -- 事件中只记录成功，下一安全更新点移除，避免打断原生PT/切人事件调用栈。
    if self._proxy:GetFightTime() <= self._checkDeadline and self:IsPlayerControllingChaos() then
        self._manualSuccess = true
    end
end

---@return nil
function BuffScript:CancelControl()
    self._hasControl = false
    Base.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self._hasControl = false
    self._finished = true
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean 本端玩家是否已开启PT并实际控制卡俄斯
function BuffScript:IsPlayerControllingChaos()
    local controller = self._proxy.Level.CurrentController
    if not controller or not controller.IsLocalController or not controller.Alive or not controller.Player or not controller.PlayerNpc then
        return false
    end
    if self._playerUUID ~= 0 and controller.Player.UUID ~= self._playerUUID then
        return false
    end
    local npc = controller.PlayerNpc
    return not npc.IsDead and npc.Template.Kind == CHAOS_NPC_KIND and self._proxy:Haru2IsPTActive()
end

---@return table|nil 当前关卡可用的指挥官PT控制中心
function BuffScript:GetFightControlCenter()
    local proxy = self._proxy
    local level = proxy:GetLevelScriptObjectOptimise(LevelPresent, proxy:GetCurrentLevelId())
    local center = level and level._fightControlCenter
    if not level or level._terminated or level._ptStageClosing or level._ptStageClosed or not center or center._terminated or not center._commanderInitialized then
        return
    end
    return center
end

---@param controller userdata 当前本端玩家的Controller
---@return userdata|nil 已加载且存活的卡俄斯Npc
---@return userdata 对应的C#操作键枚举；无可用卡俄斯时为None
function BuffScript:GetChaosSwitchTarget(controller)
    local npc1 = controller:FindSwitchTargetNpc(SWITCH_KEY_1)
    if npc1 and not npc1.IsDead and npc1.Template.Kind == CHAOS_NPC_KIND and npc1.RLNpc and npc1.RLNpc.LoadCompleted then
        return npc1, SWITCH_KEY_1
    end
    local npc2 = controller:FindSwitchTargetNpc(SWITCH_KEY_2)
    if npc2 and not npc2.IsDead and npc2.Template.Kind == CHAOS_NPC_KIND and npc2.RLNpc and npc2.RLNpc.LoadCompleted then
        return npc2, SWITCH_KEY_2
    end
    return nil, NO_OPERATION_KEY
end

---@param controller userdata 当前本端玩家的Controller
---@param npc userdata 当前实际受控Npc
---@param fightTime number 当前战斗时间
---@return nil
function BuffScript:BeginAutomaticPT(controller, npc, fightTime)
    local proxy = self._proxy
    local center = self:GetFightControlCenter()
    local chaos = self:GetChaosSwitchTarget(controller)
    if not center or not chaos then
        self:FinishBuff()
        return
    end
    self._operationDeadline = fightTime + OPERATION_WAIT_SECONDS
    if proxy:Haru2IsPTActive() then
        -- 玩家已开启PT但没有切到卡俄斯时，不重复启动、不重复消耗能量。
        self._phase = PHASE_SWITCH
        return
    end
    local fight = proxy.Level.Fight
    local inputManager = fight.InputManager
    if not inputManager or not fight.SystemFuncManager:CheckSystemFuncEntryEnable(PT_SYSTEM_FUNCTION) or not inputManager:CheckOperationEnabled(PT_START_KEY) or not npc.InputHandleComponent then
        self:FinishBuff()
        return
    end
    local foundKey, startKey = npc.InputHandleComponent:TryGetOperationKey(PT_START_KEY)
    local foundSkill, skill = npc.SkillComponentNew:TryGetSkill(PT_START_SKILL_ID)
    local commander = proxy:GetActorScriptObject(EScriptType.Npc, npc.UUID, npc.Template.ScriptId)
    if not foundKey or not startKey.IsEnableState or startKey.IsDown or inputManager:QueryKeyHold(PT_START_KEY) or not foundSkill or not commander or not commander.CanStartActionlessCommanderPT then
        self:FinishBuff()
        return
    end
    if not commander:CanStartActionlessCommanderPT(skill) then
        self:FinishBuff()
        return
    end
    -- 复用7000115原生输入/技能链，既不改PT状态机，也不添加启动Magic或补充能量。
    self._phase = PHASE_WAIT_PT
    inputManager:OperateFromUiPointer(PT_START_KEY, OPERATION_DOWN)
    inputManager:OperateFromUiPointer(PT_START_KEY, OPERATION_UP, true)
end

---@return nil
function BuffScript:FinishBuff()
    if self._finished then
        return
    end
    self._finished = true
    self._hasControl = false
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, BUFF_KIND, 1)
    end
end

return BuffScript
