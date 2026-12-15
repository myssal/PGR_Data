--v2
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
-- 沧龙血线负责启动斩杀演出，指挥官归队只负责放行演出后的试用角色清理。
---@class XLevelScript70102Logic : XDlcScript
---@field _proxy XFightScriptProxy
---@field _terminated boolean
---@field _bbSyncRegistered boolean
---@field _battleTree XBehaviorTree|false 当前正在运行沧龙战的任务树
---@field _watchedMosasaurusUUID integer 当前监听生命变化的沧龙实例
---@field _mosasaurusToInterrupt integer 服务端主控的沧龙留到下一次更新打断，避开伤害回调栈
---@field _finishReadyWritten boolean 本次战斗已发出斩杀通知
---@field _returnReadyWritten boolean 已确认指挥官归队
local XLevelScript70102Logic = XDlcScriptManager.RegLevelLogicScript(70102, "XLevelScript70102Logic")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug
local Debug = XLog.Debug
-- 两处就绪信号共用任务树已有的整数写入接口，true 参数同时记录同步变更。
local _setQuestInt = xlua.get_generic_method(CS.StatusSyncFight.XQuestVarBlock, "SetValue")(CS.System.Int32)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local EBtNodeState = CS.Protocol.Define.Dlc.Level.EBtNodeState
local QUEST_ID = 70102
local MOSASAURUS_NODE_ID = 24
local MOSASAURUS_PLACE_ID = 110000006
local MOSASAURUS_FINISH_PERCENT = 3
local MOSASAURUS_FINISH_VAR_KEY = "MosaFinishReady"
local COMMANDER_RETURN_NODE_ID = 49
local COMMANDER_RETURN_BB_KEY = 7010249
local COMMANDER_RETURN_VAR_KEY = "CommanderReturnReady"
local COMMANDER_NPC_KIND = 7000

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XFightScriptProxy
function XLevelScript70102Logic:Ctor(proxy)
    self._proxy = proxy
    self._terminated = false
    self._bbSyncRegistered = false
    self._battleTree = false
    self._watchedMosasaurusUUID = 0
    self._mosasaurusToInterrupt = 0
    self._finishReadyWritten = false
    self._returnReadyWritten = false
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XLevelScript70102Logic:Init()
    if not self._bbSyncRegistered then
        self._proxy:RegisterBBSync(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY)
        self._bbSyncRegistered = true
    end
    self._proxy:SetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY, 0)
end

---@param dt number
function XLevelScript70102Logic:Update(dt)
    if self._terminated then
        return
    end
    -- 主控在服务器的沧龙由这里打断；节点 44 的启动不依赖这次更新。
    if self._mosasaurusToInterrupt ~= 0 then
        local npc = self._proxy.Level:GetNpcByPlaceId(MOSASAURUS_PLACE_ID, false)
        local uuid = self._mosasaurusToInterrupt
        self._mosasaurusToInterrupt = 0
        if npc and npc.UUID == uuid and npc.IsLocalControl and not npc.IsDead then
            self._proxy:AbortAction(uuid, true)
            if self._proxy:CheckNpc(uuid) then
                self._proxy:NpcStopMove(uuid)
            end
        end
    end
    -- Logic 读取本机服务端任务树。达标由生命通知推动，逐帧只维护战斗阶段及放置点实例。
    local fight = self._proxy.Level.Fight
    local quest = fight and fight.QuestManager:GetQuest(QUEST_ID)
    local tree = quest and quest.Tree
    local battleRunning = false
    if tree then
        local found, state = tree:GetNodeState(MOSASAURUS_NODE_ID)
        battleRunning = found and state == EBtNodeState.Running
    end
    if battleRunning then
        if tree ~= self._battleTree then
            self:StopWatchingMosasaurus()
            self._battleTree = tree
            self._finishReadyWritten = false
            self._returnReadyWritten = false
            self._proxy:SetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY, 0)
        end
        if not self._finishReadyWritten then
            self:WatchMosasaurus()
        end
        return
    end
    if self._battleTree then
        self:StopWatchingMosasaurus()
        self._battleTree = false
    end
    if not tree or self._returnReadyWritten then
        return
    end
    -- 只有斩杀演出播完或跳过后，49 才开始等待归队确认。
    local foundGate, gateState = tree:GetNodeState(COMMANDER_RETURN_NODE_ID)
    if not foundGate or gateState ~= EBtNodeState.Running then
        return
    end
    local hasReady, readyNpcUUID = self._proxy:TryGetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY)
    if not hasReady or readyNpcUUID == 0 or readyNpcUUID ~= self._proxy:GetLocalPlayerNpcId() or readyNpcUUID ~= self._proxy:GetLocalPlayerSelfNpcId() then
        return
    end
    if not self._proxy:CheckNpc(readyNpcUUID) or self._proxy:IsNpcDead(readyNpcUUID) then
        return
    end
    -- 男女指挥官共用 Kind 7000；上方已确认回归通知对应当前主控的本人自机。
    if self._proxy:GetNpcKind(readyNpcUUID) ~= COMMANDER_NPC_KIND then
        return
    end
    _setQuestInt(tree.VarBlock, COMMANDER_RETURN_VAR_KEY, 1, true)
    self._returnReadyWritten = true
    if IsDebug then
        Debug("[70102] 指挥官归队已确认，放行节点 49。")
    end
end

---@param eventType integer
---@param eventArgs table
function XLevelScript70102Logic:HandleEvent(eventType, eventArgs)
    if not self._terminated and eventType == EWorldEvent.NpcEnergyChange and eventArgs.AttribType == ENpcAttrib.Life and eventArgs.NpcId == self._watchedMosasaurusUUID and self._battleTree and not self._finishReadyWritten then
        self:CheckMosasaurusLife(eventArgs.NpcId)
    end
end

---@param eventType integer
---@param eventArgs table
function XLevelScript70102Logic:HandleLuaEvent(eventType, eventArgs)
end

function XLevelScript70102Logic:Terminate()
    self._terminated = true
    self:StopWatchingMosasaurus()
    self._battleTree = false
    if self._bbSyncRegistered then
        self._proxy:UnregisterBBSync(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY)
        self._bbSyncRegistered = false
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
-- 放置点稍晚生成或换实例时重新注册。注册后立即补查，覆盖读档时已经到斩杀线的情况。
function XLevelScript70102Logic:WatchMosasaurus()
    local npc = self._proxy.Level:GetNpcByPlaceId(MOSASAURUS_PLACE_ID, false)
    local uuid = npc and npc.AttribComponent and npc.UUID or 0
    if uuid == self._watchedMosasaurusUUID then
        return
    end
    self:StopWatchingMosasaurus()
    if uuid == 0 or self._proxy:GetNpcAttribMaxValueOptimise(uuid, ENpcAttrib.Life) <= 0 then
        return
    end
    self._watchedMosasaurusUUID = uuid
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(uuid, ENpcAttrib.Life)
    self:CheckMosasaurusLife(uuid)
end

function XLevelScript70102Logic:StopWatchingMosasaurus()
    if self._watchedMosasaurusUUID ~= 0 then
        self._proxy:UnregisterNpcEnergyChangeEventByAttribOptimise(self._watchedMosasaurusUUID, ENpcAttrib.Life)
        self._watchedMosasaurusUUID = 0
    end
end

-- 保留原节点 24 的整百分比判定。服务端确认血量达标后直接置位，不依赖玩家当前动作或主控角色。
---@param uuid integer
function XLevelScript70102Logic:CheckMosasaurusLife(uuid)
    local maxLife = self._proxy:GetNpcAttribMaxValueOptimise(uuid, ENpcAttrib.Life)
    if maxLife <= 0 then
        return
    end
    local life = self._proxy:GetNpcAttribValueOptimise(uuid, ENpcAttrib.Life)
    if math.floor(100 * life / maxLife) > MOSASAURUS_FINISH_PERCENT then
        return
    end
    local npc = self._proxy.Level:GetNpcByPlaceId(MOSASAURUS_PLACE_ID, false)
    local found, state = self._battleTree:GetNodeState(MOSASAURUS_NODE_ID)
    if not npc or npc.UUID ~= uuid or not found or state ~= EBtNodeState.Running then
        return
    end
    _setQuestInt(self._battleTree.VarBlock, MOSASAURUS_FINISH_VAR_KEY, 1, true)
    self._finishReadyWritten = true
    if npc.IsLocalControl then
        self._mosasaurusToInterrupt = uuid
    end
    if IsDebug then
        Debug("[70102] 沧龙到达斩杀血线，放行节点 24。")
    end
end

return XLevelScript70102Logic
