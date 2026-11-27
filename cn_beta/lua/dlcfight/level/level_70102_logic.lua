local EBtNodeState = CS.Protocol.Define.Dlc.Level.EBtNodeState
local EVarType = CS.StatusSyncFight.EVarType

local QUEST_ID = 70102
local MOSASAURUS_NODE_ID = 24
local COMMANDER_RETURN_NODE_ID = 49
local COMMANDER_RETURN_BB_KEY = 7010249
local COMMANDER_RETURN_VAR_KEY = "CommanderReturnReady"
local COMMANDER_TEMPLATE_ID = 7000

-- 任务行为树等待 Present 完成回归，Logic 校验同步通知后放行战后演出。
---@class XLevelScript70102Logic : XDlcScript
local XLevelScript70102Logic = XDlcScriptManager.RegLevelLogicScript(70102, "XLevelScript70102Logic")

function XLevelScript70102Logic:Ctor(proxy)
    self._proxy = proxy
    self._terminated = false
    self._bbSyncRegistered = false
    self._mosasaurusNodeWasRunning = false
    self._returnReadyWritten = false
end

function XLevelScript70102Logic:Init()
    if not self._bbSyncRegistered then
        self._proxy:RegisterBBSync(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY)
        self._bbSyncRegistered = true
    end
    self._proxy:SetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY, 0)
end

function XLevelScript70102Logic:Update(dt)
    if self._terminated then return end
    -- RuntimeQuery 读取客户端树；这里必须查询当前 Logic 所属的服务器任务树。
    local fight = self._proxy.Level.Fight
    local quest = fight and fight.QuestManager:GetQuest(QUEST_ID)
    local tree = quest and quest.Tree
    if not tree then return end

    local foundBattle, battleState = tree:GetNodeState(MOSASAURUS_NODE_ID)
    local battleRunning = foundBattle and battleState == EBtNodeState.Running
    if battleRunning and not self._mosasaurusNodeWasRunning then
        -- 每次开始沧龙战清除旧通知；不能在等待回归期间清掉本轮新通知。
        self._proxy:SetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY, 0)
        self._returnReadyWritten = false
    end
    self._mosasaurusNodeWasRunning = battleRunning
    if battleRunning or self._returnReadyWritten then return end

    local foundGate, gateState = tree:GetNodeState(COMMANDER_RETURN_NODE_ID)
    if not foundGate or gateState ~= EBtNodeState.Running then return end

    local hasReady, readyNpcUUID =
        self._proxy:TryGetBBInt(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY)
    if not hasReady or readyNpcUUID == 0 then return end
    if readyNpcUUID ~= self._proxy:GetLocalPlayerNpcId() or
        readyNpcUUID ~= self._proxy:GetLocalPlayerSelfNpcId() then return end
    if not self._proxy:CheckNpc(readyNpcUUID) or self._proxy:IsNpcDead(readyNpcUUID) then return end
    local commanderTemplate = self._proxy:GetNpcTemplate(readyNpcUUID)
    if not commanderTemplate or commanderTemplate.Id ~= COMMANDER_TEMPLATE_ID then return end

    -- 这个非泛型接口写入 Tree.VarBlock，并派发目标节点监听的变量变更事件。
    local token = CS.StatusSyncFight.XConfigQuestVarRefToken()
    token.VarType = EVarType.Int
    token.StrKey = COMMANDER_RETURN_VAR_KEY
    local value = CS.StatusSyncFight.XQuestVarValueInt()
    value.Value = 1
    self._returnReadyWritten = token:WriteVarValueIntoBlock(tree.VarBlock, value)
    if self._returnReadyWritten then
        print("[70102] 指挥官回归已确认，放行沧龙战后演出。")
    end
end

function XLevelScript70102Logic:HandleEvent(eventType, eventArgs)
end

function XLevelScript70102Logic:HandleLuaEvent(eventType, eventArgs)
end

function XLevelScript70102Logic:Terminate()
    self._terminated = true
    if self._bbSyncRegistered then
        self._proxy:UnregisterBBSync(XVarDomain.Level, 0, COMMANDER_RETURN_BB_KEY)
        self._bbSyncRegistered = false
    end
end

return XLevelScript70102Logic
