local Base = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightLevelBase_Present")

local Input = CS.UnityEngine.Input
local KeyCode = CS.UnityEngine.KeyCode
local XUiCePause = CS.StatusSyncFight.XUiCePause


---@class XLevelScript6019:XHaru2CommanderFightLevelBase_Present
local XLevelScript6019 = XDlcScriptManager.RegLevelPresentScript(6019, "XLevelPresentScript6019", Base)

function XLevelScript6019:Ctor(proxy)
    self._lastHandleTime = -1
    self._commanderTestAiStateDict = {} -- 本关示例AI状态，按NPC实例保存
    -- 指挥官尚无通用普通登场配置，测试关复用普攻1作登场攻击。
    self._commanderSwitchInConfig = { ActionID = 7000001, Distance = 0, Angle = 0, Type = 1 }
end

function XLevelScript6019:Init()
    Base.Init(self)
    -- 6019 为纯战斗测试关，进场后直接启用战斗 UI 和输入。
    self._proxy:SetCombatState(true)
    -- 仅本测试关补载 6018 的暂停界面，共用的主线 UI 组保持原样。
    local uiManager = CS.StatusSyncFight.XFightClient.FightInstance.UiManager
    uiManager.UiFightDLC.Ui:SetChildActive("UiCePause", true)
    self._pauseUi = uiManager.UiFightDLC:FindChildUi("UiCePause")
    uiManager:RegisterInst(self._pauseUi.UiProxy)
    self._pauseUi.UiProxy:SetActive(false)
    for _, npcUUID in pairs(self._playerNpcContainer:GetPlayerNpcList()) do
        self:RegisterCommanderTestAiNpc(npcUUID)
    end
    -- 默认场景二；测试场景一时由调试调用SetInitialAllPresent(true)。不在PT激活时批量出场。
end

---退出时释放本关补载的暂停界面，注销输入和关卡事件，避免带入正式主线。
function XLevelScript6019:Terminate()
    if self._pauseUi then
        local uiManager = self._pauseUi.UiProxy.Fight.UiManager
        self._pauseUi.ParentUi:SetChildActive("UiCePause", false)
        self._pauseUi:DestroyAsync(false)
        uiManager.InstanceDic:Remove(typeof(XUiCePause))
        self._pauseUi = nil
    end
    Base.Terminate(self)
end

---测试场景初始化入口，只允许PT外切换初始阵容状态。
function XLevelScript6019:SetInitialAllPresent(allPresent)
    if self._proxy:Haru2IsPTActive() then return false end
    local controller = self._fightControlCenter:GetSwitchController()
    if not controller then return false end
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if npc.UUID ~= self._proxy:GetLocalPlayerNpcId() and not npc.IsDead then
            local state = allPresent and CS.StatusSyncFight.ECharState.Stay or CS.StatusSyncFight.ECharState.Background
            local position = self._proxy:GetNpcOffsetPositionByFacing(self._proxy:GetLocalPlayerNpcId(), { x = 2, y = 0, z = 0 }, 1)
            if self._proxy:GetNpcCharState(npc.UUID) ~= state and
                not self._proxy:ChangeCharStayState(npc.UUID, state, position) then
                enumerator:Dispose()
                return false
            end
        end
    end
    enumerator:Dispose()
    return true
end

---只补本关指挥官的登场配置，火露继续读取原普通登场表。
function XLevelScript6019:GetCommanderSwitchInConfig(npcUUID, actionType)
    if actionType == CS.StatusSyncFight.ESwitchInActionType.BaseAttack and
        self._proxy:GetNpcTemplate(npcUUID).Id == 7000 then
        return self._commanderSwitchInConfig
    end
end

function XLevelScript6019:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == EWorldEvent.LevelCreateNpc and eventArgs.IsPlayer then
        self:RegisterCommanderTestAiNpc(eventArgs.NpcId)
    elseif eventType == EWorldEvent.LevelDestroyNpc then
        self._commanderTestAiStateDict[eventArgs.NpcId] = nil
    end
end

function XLevelScript6019:Update(dt)
    Base.Update(self, dt)
    self:UpdateSwitchInput()
    self:UpdateCommanderTestAi()
end

---只为6019的两名测试角色保存示例策略数据，创建时分配，Update不创建集合。
function XLevelScript6019:RegisterCommanderTestAiNpc(npcUUID)
    if self._commanderTestAiStateDict[npcUUID] then return end
    local template = self._proxy:GetNpcTemplate(npcUUID)
    local actionId = template.Id == 7000 and 7000001 or template.Id == 7009 and 7009001 or 0
    if actionId == 0 then return end
    self._commanderTestAiStateDict[npcUUID] = {
        ActionId = actionId,
        NextActionTime = 0,
        MoveHandoffAt = 0,
        WasStay = false,
    }
end

---测试策略留在测试关；正式角色AI使用Npc.StateTreeId及角色自身的策略。
function XLevelScript6019:UpdateCommanderTestAi()
    for npcUUID, state in pairs(self._commanderTestAiStateDict) do
        if self._proxy:CheckNpc(npcUUID) then
            self:UpdateCommanderTestAiNpc(npcUUID, state)
        end
    end
end

---验证留场接管：等待技能/受击结束，普通移动延续0.25秒，再搜敌释放基础攻击。
function XLevelScript6019:UpdateCommanderTestAiNpc(npcUUID, state)
    if self._proxy:GetNpcCharState(npcUUID) ~= CS.StatusSyncFight.ECharState.Stay then
        state.WasStay = false
        return
    end
    local now = self._proxy:GetFightTime()
    if not state.WasStay then
        state.WasStay = true
        state.MoveHandoffAt = now + 0.25
    end
    -- 测试AI也按角色配置查脚本，不绑定具体脚本Id。
    local ai = self._proxy:GetNpcAIScriptObject(npcUUID)
    if not ai or not ai.CanStartAiAction or not ai:CanStartAiAction() or self._proxy:GetNpcBeHitState(npcUUID) ~= 0 then return end
    if self._proxy:TryGetCurrentAction(npcUUID) or now < state.NextActionTime then return end
    if self._proxy:IsNpcMoving(npcUUID) then
        if now < state.MoveHandoffAt then return end
        self._proxy:NpcStopMove(npcUUID)
    end
    local target = self._proxy:SearchNpc(npcUUID, -1, ENpcTargetType.Enemy, 10, 0)
    if target == nil or target == 0 then return end
    if self._proxy:CastActionToTarget(npcUUID, state.ActionId, target) then
        state.NextActionTime = now + 1.5
    end
end

function XLevelScript6019:UpdateSwitchInput()
    if self:IsHandledThisFrame() then
        return
    end

    if self:IsExitLevelKeyDown() then
        self:RequestExitLevel()
    end
end

---请求打开 CE 暂停界面。
function XLevelScript6019:RequestExitLevel()
    self._lastHandleTime = self._proxy:GetFightTime()
    XUiCePause.ShowPause()
end

---Esc 打开 CE 战斗内暂停界面。
function XLevelScript6019:IsExitLevelKeyDown()
    return Input.GetKeyDown(KeyCode.Escape)
end

function XLevelScript6019:IsHandledThisFrame()
    return self._lastHandleTime == self._proxy:GetFightTime()
end

return XLevelScript6019