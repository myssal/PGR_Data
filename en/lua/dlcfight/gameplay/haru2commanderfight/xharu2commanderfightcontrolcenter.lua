--v2
---@class XHaru2CommanderFightSwitchCharContext
---@field ContextId integer
---@field KeyId ENpcOperationKey
---@field OutNpcUUID integer
---@field InNpcUUID integer
---@field CurrentValidSwitchType ECharSwitchType
---@field ActualSwitchType ECharSwitchType
---@field ExpectedSwitchInType ECharSwitchInType
---@field ActualSwitchInType ECharSwitchInType
---@field TargetId integer
---@field IsInAir bool 是否空中登场标记（由策划在 ExecSwitchChar 前填充，C# 仅创建默认 false）
---@field ExpectedOutState ECharState
---@field ActualOutState ECharState
---@field KeepOutMovement boolean 本次切出留场时是否延续移动
---@field NeedSwitchOutAction bool
---@field SwitchOutActionId integer
---@field StayActionId integer
---@field SwitchInActionId integer
---@field SwitchInTargetId integer
---@field ActualInPosition Vector3


---@class XHaru2CommanderFightControlCenter
local XHaru2CommanderFightControlCenter = XClass(nil, "XHaru2CommanderFightControlCenter")
local InputCacheMgrBase = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightSwitchCharInputCacheMgr")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

local ECharState = CS.StatusSyncFight.ECharState
local ECharSwitchType = CS.StatusSyncFight.ECharSwitchType
local ECharSwitchInType = CS.StatusSyncFight.ECharSwitchInType
local ESwitchInActionType = CS.StatusSyncFight.ESwitchInActionType
local Vector3 = CS.UnityEngine.Vector3
local XFightClient = CS.StatusSyncFight.XFightClient
local SWITCH_IN_ACTION_MAX_RETRY = 5


--#region 初始化

---@param level XHaru2CommanderFightLevelBase_Present
function XHaru2CommanderFightControlCenter:Ctor(level)
    self._level = level
    self._proxy = level._proxy

    self._pendingSwitchInNpcUUID = 0
    self._pendingSwitchInActionId = 0
    self._pendingSwitchInRetryCount = 0
    self._pendingSwitchInSkillCfg = nil
    self:InitHaru2PowerTimeState()
    self._pendingSwitchInActionType = 0 -- 新增：记录本次登场技对应的ActionType

    ---@type XHaru2CommanderFightSwitchCharInputCacheMgr
    self._inputCacheMgr = InputCacheMgrBase.New(self)

end

function XHaru2CommanderFightControlCenter:Init()
    -- 关卡Init先于小队创建，等Controller/Player/当前NPC就绪后初始化。
    self._commanderInitialized = false
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar)
    self._proxy:RegisterEvent(EWorldEvent.Haru2PortraitClick)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendUIEvent)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeStateChanged)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeEnergyChanged)
end

--#region 事件注册

function XHaru2CommanderFightControlCenter:HandleEvent(eventType, eventArgs)
    if self._terminated then return end
    if eventType == EWorldEvent.NpcSkillBeginBefore then
        ---技能动作开始前事件
        self:OnNpcSkillActionBefore(eventArgs.LauncherNpcUUID, eventArgs.TargetNpcUUID, eventArgs.SkillId, eventArgs
            .Tags, eventArgs.SkillCastId)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent then
        ---技能帧事件发送事件
        self:OnNpcSkillActionKeyFrameEvent(eventArgs.LauncherUUID, eventArgs.EventName, eventArgs.SkillActionId,
            eventArgs.KeyframeId, eventArgs.SkillId, eventArgs.SkillActionCastId)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendUIEvent then
        ---技能帧事件发送UI事件
        self:OnNpcSkillActionKeyFrameUIEvent(eventArgs.LauncherUUID, eventArgs.EventName, eventArgs.SkillActionId,
            eventArgs.KeyframeId, eventArgs.SkillId, eventArgs.SkillActionCastId)
    elseif eventType == EWorldEvent.PowerTimeStateChanged then
        ---PT状态变化事件
        self:OnHaru2PowerTimeStateChanged(eventArgs.PlayerUUID, eventArgs.PrevState, eventArgs.NextState)
    elseif eventType == EWorldEvent.PowerTimeEnergyChanged then
        ---PT能量变化事件
        self:OnHaru2PowerTimeEnergyChanged(eventArgs.PlayerUUID, eventArgs.CurrentEnergy, eventArgs.MaxEnergy,
            eventArgs.Delta)
    elseif eventType == EWorldEvent.SwitchChar then
        ---触发换人事件
        self:OnSwitchChar(eventArgs.OutNpcUUID, eventArgs.InNpcUUID, eventArgs.KeyId, eventArgs.SwitchContext)
    elseif eventType == EWorldEvent.Haru2PortraitClick then
        ---缓存换人输入
        self._inputCacheMgr:RefreshSwitchCache(eventArgs.PlayState, eventArgs.KeyId, eventArgs.NpcUUID)

        ---点击换人头像面板
        self:OnHaru2PortraitClick(eventArgs.PlayState, eventArgs.KeyId, eventArgs.NpcUUID)
    end
end

function XHaru2CommanderFightControlCenter:HandleLuaEvent(eventType, eventArgs)
end

function XHaru2CommanderFightControlCenter:DispatchLuaEvent(eventType, eventArgs, targetType)
    return self._level:DispatchLuaEvent(eventType, eventArgs, targetType)
end

--#endregion

--#region 事件回调

function XHaru2CommanderFightControlCenter:OnNpcSkillActionBefore(LauncherNpcUUID, TargetNpcUUID, SkillId, Tags, releaseId)
    ---PT启动模块,检查技能Tag 若为PT启动技则推进PT状态
    self:TryOpenPtByPtStartSkill(LauncherNpcUUID, TargetNpcUUID, SkillId, Tags, releaseId)
end

function XHaru2CommanderFightControlCenter:OnNpcSkillActionKeyFrameEvent(LauncherUUID, EventName, SkillActionId, KeyframeId,
                                                                SkillId, castId)
    --print("Npc Get SkillKeyFrame Event!")
    ---根据PT相关事件Tag处理UI面板
    self:TrySetUiPanelByPtState(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId, castId)


    self._inputCacheMgr:OnNpcSkillActionKeyframeSendEvent(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId)
end

function XHaru2CommanderFightControlCenter:OnNpcSkillActionKeyFrameUIEvent(LauncherUUID, EventName, SkillActionId, KeyframeId,
                                                                  SkillId, castId)
    ---根据PT相关事件Tag处理UI面板
    self:TrySetUiPanelByPtState(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId, castId)
end

function XHaru2CommanderFightControlCenter:OnHaru2PowerTimeStateChanged(playerUUID, prevState, nextState)
    local controller = self:GetSwitchController()
    if not controller or not controller.Player or controller.Player.UUID ~= playerUUID then return end
    if self:GetHaru2PTStateValue(nextState) == EHaru2PTState.End then
        self._inputCacheMgr:ClearCache()
        self:ClearPendingSwitchInAction()
        -- 回归在Update安全点处理，避免结束事件栈内重入换人。
        if self._level.OnCommanderPTEnd then self._level:OnCommanderPTEnd(prevState) end
    end
    if self:IsHaru2PTActiveState(prevState) and not self:IsHaru2PTActiveState(nextState) then
        self:ClearHaru2PTStartSkillState()
    end
end

function XHaru2CommanderFightControlCenter:OnHaru2PowerTimeEnergyChanged(playerUUID, currentEnergy, maxEnergy, delta)
    --[[
    print("[Haru2PT] PT能量变化:", "玩家:", playerUUID,"当前能量:", currentEnergy, "最大能量:", maxEnergy, "变化量:", delta)
    ]] --
end

--#endregion

--#region 工具接口

---检查指定动作是否可以被指定优先级的行为打断
---@param actionId integer 动作Id
---@param interruptPriority integer 新行为的打断优先级
---@return boolean
function XHaru2CommanderFightControlCenter:CheckCanInterruptAction(npcUUID, actionId, interruptPriority)
    local proxy = self._proxy

    local isSucced, curAct = proxy:TryGetCurrentAction(npcUUID)
    -- 传进来的act并非当前正在执行的act
    if not isSucced or curAct ~= actionId then return not proxy:IsNpcDead(npcUUID) end

    -- 当前act已经进入后摇
    if proxy:CheckNpcCurActionIsDone(npcUUID) then return true end

    local _, _, antiPriority = proxy:TryGetActionPriority(npcUUID, actionId)

    return interruptPriority > antiPriority
end

--取登场技的优先级
function XHaru2CommanderFightControlCenter:GetSwitchInterruptPriority(switchType)
    local haru2Const = self._proxy:Haru2GetConst()
    if haru2Const == nil then
        return 0
    end

    if switchType == ECharSwitchType.PTCombo then
        return haru2Const:GetInt("PowerTimeComboAtkSwitchInterruptPriority")
    end

    return haru2Const:GetInt("NormalSwitchInterruptPriority")
end

--#endregion

function XHaru2CommanderFightControlCenter:Update(deltaTime)
    if not self._commanderInitialized then
        local controller = self:GetSwitchController()
        if not controller or not controller.Player or not controller.PlayerNpc then return end
        self._commanderInitialized = self._proxy:Haru2ConfigureCommanderPT(controller.PlayerNpc.UUID)
        if not self._commanderInitialized then return end
    end
    self:UpdatePendingSwitchInAction()
    self:UpdateCommanderReturn()
end

-- 头像点击统一进入普通换人或PT超Combo换人链路。
function XHaru2CommanderFightControlCenter:OnHaru2PortraitClick(playState, keyId, npcUuid)
    local npc = self:GetSwitchTargetNpc(keyId)
    local curNpcUuid = self._proxy:GetLocalPlayerNpcId()

    ---当前npc处于动作时间轴101时不受理头像点击
    if self._proxy:CheckActionTiming(curNpcUuid, 101) then
        return
    end

    self._lastHandleTime = self._proxy:GetFightTime()
    local actualSwitchType = self:GetActualSwitchType(ECharSwitchType.Normal)
    local outState = ECharState.Background

    --留场换人类型
    if self._proxy:GetCharSwitchMode() == ECharSwitchMode.AiTeammate then
        outState = ECharState.Stay
    end
    print("点击换人", actualSwitchType)
    self:ExecSwitchCharByNpc(npc, keyId, outState, actualSwitchType)
end

function XHaru2CommanderFightControlCenter:ExecSwitchCharByNpc(npc, keyId, outState, switchType, gameplayReturn)
    if not gameplayReturn then
        if not self._proxy:CanRequestPlayerSwitch() or
            self:GetHaru2PTStateValue(self._proxy:Haru2GetPTState()) ~= EHaru2PTState.SuperCombo or
            self._proxy:CheckActionTiming(self._proxy:GetLocalPlayerNpcId(), 101) then
            self._inputCacheMgr:ClearCache()
            return
        end
    end
    if npc == nil or npc.UUID == nil or npc.UUID == 0 then
        return
    end

    ---@type table
    local switchContext
    if gameplayReturn then
        switchContext = self._proxy:StartGameplaySwitchChar(npc.UUID)
    else
        switchContext = self._proxy:StartSwitchChar(keyId)
    end

    -- 正常回归重试不输出逐帧日志。
    if switchContext == nil then
        return
    end


    local outNpcUUID = switchContext.OutNpcUUID -- 新增：离场角色UUID
    local switchInSkillCfg, switchInPosition, isOutNpcInAir = self:GetSwitchInActionId(npc.UUID, outNpcUUID, switchType)
    local switchInActionId = switchInSkillCfg ~= nil and switchInSkillCfg.ActionID or 0 -- 新增

    if switchInActionId == nil or switchInActionId == 0 then -- 新增
        if gameplayReturn and self._lastReturnFailure ~= "MissingSwitchInAction" then
            self._lastReturnFailure = "MissingSwitchInAction"
            if self._level.OnCommanderReturnFailed then self._level:OnCommanderReturnFailed(npc.UUID, self._lastReturnFailure) end
        end
        self._proxy:AbortSwitchChar(switchContext) -- 新增：如果此时已经StartSwitchChar，需要释放换人流程
        return -- 新增
    end -- 新增



    local needInterruptCheck = not gameplayReturn

    if needInterruptCheck then -- 新增
        local curNpcUUID = switchContext.OutNpcUUID -- 修改：用换人上下文里的离场角色
        local interruptPriority = self:GetSwitchInterruptPriority(switchType) -- 原有
        local hasAction, outNpcActionId = self._proxy:TryGetCurrentAction(curNpcUUID) -- 修改

        if not hasAction or outNpcActionId == nil or outNpcActionId == 0 then -- 新增：当前没有动作，允许换人
        else -- 新增
            local canInterrupt = self:CheckCanInterruptAction(curNpcUUID, outNpcActionId, interruptPriority) -- 修改

            if not canInterrupt then -- 原有
                print("换人失败，优先级不够") -- 原有
                self._proxy:AbortSwitchChar(switchContext) -- 原有
                return -- 原有
            end -- 原有
        end -- 新增
    end

    -- 本次换人的所有决策字段必须在 ExecSwitchChar 前写入。

    switchContext.ActualOutState = outState
    -- 包含PT结束后的强制回归：由本次留场策略决定移动交接。
    switchContext.KeepOutMovement = outState == ECharState.Stay

    --决策是否换人
    switchContext.ActualSwitchType = switchType
    switchContext.ExpectedSwitchInType = ECharSwitchInType.Move
    switchContext.ActualSwitchInType = ECharSwitchInType.NewSkill
    switchContext.ActualInPosition = switchInPosition or self:GetSwitchPosition(npc)
    -- 在发出换人请求前确定本次登场动作，让同步消息和接管后的施放使用同一个动作 ID。
    if not gameplayReturn and switchType == ECharSwitchType.Normal and self._level.GetNormalSwitchInActionOverride then
        switchInActionId = self._level:GetNormalSwitchInActionOverride(outNpcUUID, npc.UUID) or switchInActionId
    end
    switchContext.SwitchInActionId = switchInActionId
    switchContext.IsInAir = isOutNpcInAir
    local _, targetNpcUUID = self._proxy:GetLockTarget()
    if targetNpcUUID ~= 0 then
        self._proxy:SetNpcFocusTarget(npc.UUID, targetNpcUUID)
        switchContext.TargetId = targetNpcUUID
    else
        switchContext.TargetId = 0
    end


    self._pendingSwitchInSkillCfg = switchInSkillCfg
    -- 附加脚本由角色AIScriptId决定；未配置或不提供接管回调时直接沿用换人流程。
    local ai = self._proxy:GetNpcAIScriptObject(npc.UUID)
    if ai and ai.PrepareManualControl then ai:PrepareManualControl() end
    self._proxy:ExecSwitchChar(switchContext, 0.1)
end

---@param switchContext XHaru2CommanderFightSwitchCharContext
---@
function XHaru2CommanderFightControlCenter:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    --换人执行成功后, 清理换人输入缓存
    self._inputCacheMgr:ClearCache()

    if switchContext == nil or switchContext.ActualSwitchInType ~= ECharSwitchInType.NewSkill then
        return
    end

    if inNpcUUID == nil or inNpcUUID == 0 or not self._proxy:CheckNpc(inNpcUUID) then
        return
    end

    local switchInActionId = switchContext.SwitchInActionId
    local switchInSkillCfg = self._pendingSwitchInSkillCfg
    if switchInSkillCfg == nil then
        switchInSkillCfg = self:GetSwitchInActionId(inNpcUUID, outNpcUUID, switchContext.ActualSwitchType)
    end
    self:ApplySwitchInSkillBuffIds(inNpcUUID, switchInSkillCfg)                                              -- 新增：把实际选中的换人技配置BuffIds加给入场角色

    if switchInActionId == nil or switchInActionId == 0 then
        switchInActionId = switchInSkillCfg ~= nil and switchInSkillCfg.ActionID or 0
    end

    if switchInActionId == nil or switchInActionId == 0 then
        return
    end

    -- 换人完成后立即尝试释放登场技
    self._pendingSwitchOutNpcUUID = outNpcUUID
    self._pendingSwitchInNpcUUID = inNpcUUID
    self._pendingSwitchInActionId = switchInActionId
    self._pendingSwitchInActionType = switchContext.ActualSwitchType -- 新增：记录本次实际换人类型
    self._pendingSwitchInRetryCount = 0

    -- print("换人类型", switchContext.ActualSwitchType)
    self:UpdatePendingSwitchInAction()
end

function XHaru2CommanderFightControlCenter:FixPos(IsAir, StartPos, TargetPos, Npc)
    if not IsAir then
        local Bol1, Pos1 = self._proxy:FixGroundPosByNpc(StartPos, TargetPos, Npc, 20, false)
        if Bol1 == false then
            Bol1, Pos1 = self._proxy:FixGroundPosByNpc(StartPos, TargetPos, Npc, 20, true)
        end
        return Pos1
    elseif IsAir then
        local Bol1, Pos1 = self._proxy:FixAirPosByNpc(StartPos, TargetPos, Npc, 1.5)               --限制高于x米才能放空中登场技
        if Bol1 == false then
            Bol1, Pos1 = self._proxy:FixGroundPosByNpc(StartPos, TargetPos, Npc, 20, false)        --尝试选地面登场技但无边缘回退检测
            if Bol1 == false then
                Bol1, Pos1 = self._proxy:FixAirPosByNpc(StartPos, TargetPos, Npc, 1000)            --取消限制高度直接原地释放空中登场技
                if Bol1 == false then
                    Bol1, Pos1 = self._proxy:FixGroundPosByNpc(StartPos, TargetPos, Npc, 20, true) --尝试选地面登场技但无边缘回退检测
                end
            end
        end
        return Pos1
    end
end

--找登场技的buffid
function XHaru2CommanderFightControlCenter:ApplySwitchInSkillBuffIds(inNpcUUID, switchInSkillCfg)
    if inNpcUUID == nil or inNpcUUID == 0 or not self._proxy:CheckNpc(inNpcUUID) then
        return nil
    end

    if switchInSkillCfg == nil or switchInSkillCfg.BuffIds == nil then
        return nil
    end

    local buffIds = switchInSkillCfg.BuffIds
    if buffIds.Count ~= nil then -- C# List
        for i = 1, buffIds.Count do
            local buffId = buffIds[i - 1]
            if buffId ~= nil and buffId ~= 0 then
                self._proxy:AddBuff(inNpcUUID, buffId)
            end
        end
        return buffIds
    end

    if type(buffIds) == "table" then -- Lua table
        for _, buffId in pairs(buffIds) do
            if buffId ~= nil and buffId ~= 0 then
                self._proxy:AddBuff(inNpcUUID, buffId)
            end
        end
        return buffIds
    end

    return nil
end

--选技能
function XHaru2CommanderFightControlCenter:GetSwitchInActionId(inNpcUUID, outNpcUUID2, switchType)
    local actionType = ESwitchInActionType.BaseAttack
    if switchType == ECharSwitchType.PTCombo then
        actionType = ESwitchInActionType.PTCombo
    end

    local outNpcPosition = self:GetSwitchPosition(nil)
    local isOutNpcInAir = false
    if outNpcUUID2 ~= nil and outNpcUUID2 ~= 0 and self._proxy:CheckNpc(outNpcUUID2) then
        outNpcPosition = self._proxy:GetNpcPosition(outNpcUUID2)
        if self._proxy:CheckNpcOnAir(outNpcUUID2) then
            local _, groundDistance = self._proxy:GetGroundDist(outNpcPosition, 20)
            isOutNpcInAir = type(groundDistance) == "number" and groundDistance > 1.5
        end
    end

    local skillList = self._proxy:GetSuperQteCfg(inNpcUUID, actionType, isOutNpcInAir)
    if isOutNpcInAir and (skillList == nil or skillList.Count == 0) then
        isOutNpcInAir = false
        skillList = self._proxy:GetSuperQteCfg(inNpcUUID, actionType, false)
    end

    if skillList == nil or skillList.Count == 0 then
        -- 指定NPC的特例由关卡配置，底层仍走同一普通登场/执行链。
        if self._level.GetCommanderSwitchInConfig then
            local config = self._level:GetCommanderSwitchInConfig(inNpcUUID, actionType)
            if config then return config, outNpcPosition, isOutNpcInAir end
        end
        return nil
    end

    local expectedPhase = nil
    if actionType == ESwitchInActionType.PTCombo then
        expectedPhase = self._proxy:Haru2GetPTComboStage() + 1
    end

    for i = 1, skillList.Count do
        local skillCfg = skillList[i - 1]
        local phaseMatched = expectedPhase == nil or skillCfg.Phase == expectedPhase
        if phaseMatched and self._proxy:CheckNpcActionCondition(inNpcUUID, skillCfg.ActionID) then
            local targetPosition = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillCfg, outNpcPosition)
            targetPosition = targetPosition or outNpcPosition
            local fixedPosition = self:FixPos(isOutNpcInAir, outNpcPosition, targetPosition, inNpcUUID)
            return skillCfg, fixedPosition or targetPosition, isOutNpcInAir
        end
    end
end

--计算入场角色的登场技位置
function XHaru2CommanderFightControlCenter:FindInNpcPosition(InNpc, OutNpc, skillCfg, Vect1)
    if skillCfg == nil or skillCfg.Distance == nil or skillCfg.Angle == nil then
        return nil                                                           -- 新增
    end                                                                      -- 新增

    if OutNpc == nil or OutNpc == 0 or not self._proxy:CheckNpc(OutNpc) then -- 新增
        return nil                                                           -- 新增
    end                                                                      -- 新增
    if skillCfg.Angle == 0 and skillCfg.Distance == 0 then
        return Vect1
    end
    local outNpcPosition = self._proxy:GetNpcPosition(OutNpc)                                     -- 新增：离场角色坐标
    if outNpcPosition == nil then                                                                 -- 新增
        return nil                                                                                -- 新增
    end                                                                                           -- 新增

    local _, targetNpcUUID = self._proxy:GetLockTarget()                                          -- 新增：当前目标
    if targetNpcUUID == nil or targetNpcUUID == 0 or not self._proxy:CheckNpc(targetNpcUUID) then -- 新增
        return outNpcPosition                                                                     -- 新增：没目标时兜底用离场角色位置
    end                                                                                           -- 新增

    local targetPosition = self._proxy:GetNpcPosition(targetNpcUUID)                              -- 新增
    if targetPosition ~= nil then                                                                 -- 新增
        outNpcPosition.y = targetPosition
            .y                                                                                    -- 新增：水平按离场角色，Y按目标高度，避免偏移点高度怪
    end                                                                                           -- 新增

    local angle = {                                                                               -- 新增
        x = 0,                                                                                    -- 新增
        y = skillCfg.Angle,                                                                       -- 新增：顺时针正角度，逆时针负角度
        z = 0,                                                                                    -- 新增
    }                                                                                             -- 新增

    return self._proxy:GetNpcOffsetPosition(                                                      -- 新增
        targetNpcUUID,                                                                            -- 新增：以目标为基准
        outNpcPosition,                                                                           -- 新增：目标朝向离场角色为0度正方向
        angle,                                                                                    -- 新增
        skillCfg.Distance                                                                         -- 新增
    )                                                                                             -- 新增
end

--超combo释放时寻找目标
function XHaru2CommanderFightControlCenter:GetNearestEnemySearchTargetInRange(npcUUID, range)
    print("[Haru2PT] GetNearestEnemySearchTargetInRange enter", npcUUID, range)

    if npcUUID == nil or npcUUID == 0 or not self._proxy:CheckNpc(npcUUID) then
        print("[Haru2PT] 搜敌失败，释放者无效", npcUUID)
        return 0, 0
    end

    local targetNpcUUID1 = self._proxy:SearchNpc( -- 新增
        npcUUID,
        ENpcCampType.Camp3,
        ENpcTargetType.Enemy,
        range,
        -1
    )

    local targetNpcUUID2 = self._proxy:SearchNpc( -- 新增
        npcUUID,
        ENpcCampType.Camp2,
        ENpcTargetType.Enemy,
        range,
        -1
    )

    print("[Haru2PT] SearchNpc result", targetNpcUUID1, targetNpcUUID2) -- 修改

    local targetNpcUUID = 0 -- 新增

    if targetNpcUUID1 ~= nil and targetNpcUUID1 ~= 0 and self._proxy:CheckNpc(targetNpcUUID1) then -- 新增
        targetNpcUUID = targetNpcUUID1 -- 新增
    elseif targetNpcUUID2 ~= nil and targetNpcUUID2 ~= 0 and self._proxy:CheckNpc(targetNpcUUID2) then -- 新增
        targetNpcUUID = targetNpcUUID2 -- 新增
    end -- 新增

    if targetNpcUUID == nil or targetNpcUUID == 0 then -- 修改
        print("[Haru2PT] 20米内没有找到敌人", targetNpcUUID1, targetNpcUUID2) -- 修改
        return 0, 0 -- 修改
    end -- 修改

    print("[Haru2PT] 20米内找到敌人", targetNpcUUID)
    return 0, targetNpcUUID
end

--放技能
function XHaru2CommanderFightControlCenter:UpdatePendingSwitchInAction()
    if self._pendingSwitchInNpcUUID == 0 then
        return
    end

    if self._pendingSwitchInNpcUUID ~= self._proxy:GetLocalPlayerNpcId() or not self._proxy:CheckNpc(self._pendingSwitchInNpcUUID) then
        self:ClearPendingSwitchInAction()
        return
    end

    local canCast = self._proxy:CheckCanCastSkill(self._pendingSwitchInNpcUUID)
    if not canCast then
        self._pendingSwitchInRetryCount = self._pendingSwitchInRetryCount + 1
        if self._pendingSwitchInRetryCount >= SWITCH_IN_ACTION_MAX_RETRY then
            self:ClearPendingSwitchInAction()
        end
        return
    end

    --获取目标，朝目标放技能
    local lockTargetUid = self._proxy:GetLockTarget()
    local castSuccess = false

    if self._pendingSwitchInActionType == ECharSwitchType.PTCombo then -- 修改
        print("[Haru2PT] enter PTCombo target search")                 -- 新增

        local _, nearestNpcUUID = self:GetNearestEnemySearchTargetInRange(
            self._pendingSwitchInNpcUUID, 20
        ) -- 修改

        if nearestNpcUUID ~= nil and nearestNpcUUID ~= 0 then
            print("[Haru2PT] 超Combo使用20米内敌人", nearestNpcUUID) -- 新增
            castSuccess = self._proxy:CastActionToTarget(
                self._pendingSwitchInNpcUUID,
                self._pendingSwitchInActionId,
                nearestNpcUUID
            ) -- 新增
        else
            print("[Haru2PT] 超Combo周围20米没有敌人，原地释放") -- 新增
            castSuccess = self._proxy:CastAction(
                self._pendingSwitchInNpcUUID,
                self._pendingSwitchInActionId
            ) -- 新增
        end
    else
        if lockTargetUid ~= nil and lockTargetUid ~= 0 then
            castSuccess = self._proxy:CastActionToSearchTarget(
                self._pendingSwitchInNpcUUID,
                self._pendingSwitchInActionId,
                lockTargetUid
            )
        else
            castSuccess = self._proxy:CastAction(self._pendingSwitchInNpcUUID, self._pendingSwitchInActionId)
        end
    end


    --成功释放各种换人技能后
    if castSuccess then
        if self._pendingSwitchInActionType == ECharSwitchType.PTCombo then -- 新增：PTCombo登场技释放成功后推进阶段
            self._proxy:Haru2IncreasePTComboStage()                        -- 新增
            local ptComboStage = self._proxy:Haru2GetPTComboStage()        -- 新增：获取+1后的当前阶段数
            print("[Haru2PT] PTComboStage +1", ptComboStage)               -- 新增
        end

        self:ClearPendingSwitchInAction()
    else
        self._pendingSwitchInRetryCount = self._pendingSwitchInRetryCount + 1
        if self._pendingSwitchInRetryCount >= SWITCH_IN_ACTION_MAX_RETRY then
            self:ClearPendingSwitchInAction()
        end
    end
end

function XHaru2CommanderFightControlCenter:ClearPendingSwitchInAction()
    self._pendingSwitchInNpcUUID = 0
    self._pendingSwitchInActionId = 0
    self._pendingSwitchInSkillCfg = nil
    self._pendingSwitchInActionType = 0 -- 新增
    self._pendingSwitchInRetryCount = 0
end

function XHaru2CommanderFightControlCenter:SwitchPlayerNpcByPos(pos)
    local npc = self:GetPlayerNpcByPos(pos)
    local npcUuid = npc ~= nil and npc.UUID or 0
    if npcUuid == 0 then
        return
    end

    if not self._proxy:CheckNpc(npcUuid) or not self:IsNpcLoadCompleted(npc) then
        return
    end

    self._lastHandleTime = self._proxy:GetFightTime()
    local keyId = ENpcOperationKey.SwitchNpc1 + pos
    self._proxy:SwitchPlayerNpc(npcUuid, keyId)
end

function XHaru2CommanderFightControlCenter:SwitchCharByPos(pos, outState)
    local npc = self:GetPlayerNpcByPos(pos)
    local npcUuid = npc ~= nil and npc.UUID or 0
    if npcUuid == 0 then
        return
    end

    if not self._proxy:CheckNpc(npcUuid) or not self:IsNpcLoadCompleted(npc) then
        return
    end

    self._lastHandleTime = self._proxy:GetFightTime()
    local keyId = ENpcOperationKey.SwitchNpc1 + pos
    local curNpcUuid = self._proxy:GetLocalPlayerNpcId()
    if npcUuid == curNpcUuid then
        return
    end

    self:ExecSwitchCharByNpc(npc, keyId, outState, ECharSwitchType.Normal)
end

function XHaru2CommanderFightControlCenter:ChangeCharStayStateByPos(pos, state)
    local npc = self:GetPlayerNpcByPos(pos)
    local npcUuid = npc ~= nil and npc.UUID or 0
    if npcUuid == 0 then
        return
    end

    if not self._proxy:CheckNpc(npcUuid) or not self:IsNpcLoadCompleted(npc) then
        return
    end

    self._lastHandleTime = self._proxy:GetFightTime()
    self._proxy:ChangeCharStayState(npcUuid, state, self:GetSwitchPosition(npc))
end

function XHaru2CommanderFightControlCenter:GetSwitchPosition(fallbackNpc)
    local npcUuid = self._proxy:GetLocalPlayerNpcId()
    if npcUuid ~= 0 and self._proxy:CheckNpc(npcUuid) then
        return self._proxy:GetNpcPosition(npcUuid)
    end

    if fallbackNpc ~= nil then
        return fallbackNpc.Position
    end

    return Vector3.zero
end

function XHaru2CommanderFightControlCenter:GetPlayerNpcByPos(pos)
    local controller = self:GetSwitchController()
    if controller == nil or controller.AllPlayerNpcs == nil then
        return nil
    end

    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if npc ~= nil and npc.Pos == pos then
            enumerator:Dispose()
            return npc
        end
    end

    enumerator:Dispose()
    return nil
end

function XHaru2CommanderFightControlCenter:GetSwitchTargetNpc(keyId)
    local controller = self:GetSwitchController()
    if controller == nil then
        return nil
    end

    return controller:FindSwitchTargetNpc(keyId)
end

function XHaru2CommanderFightControlCenter:GetActualSwitchType(defaultSwitchType)
    return ECharSwitchType.Normal
end

function XHaru2CommanderFightControlCenter:GetSwitchController()
    local fight = XFightClient.FightInstance
    if fight == nil or fight.CurrentLevel == nil then
        return nil
    end

    return fight.CurrentLevel.CurrentController
end

function XHaru2CommanderFightControlCenter:IsNpcLoadCompleted(npc)
    return npc ~= nil and npc.RLNpc ~= nil and npc.RLNpc.LoadCompleted
end

--region Haru2 PT启动处理
--==================== Haru2 PT启动处理 开始 ====================
-- 作用 PT能量满后由C#进入Prepare并显示大PT按钮；按钮系统释放带PowerTimeBoost Tag的PT启动技。
-- 作用 Lua监听启动技Tag和帧事件，推进SuperCombo、打开PT面板并通知C#启动PT倒计时。
-- 注意 本框架只处理PT能量、倒计时和超Combo换人；其他扩展系统不在这里接线。

local PT_COMBO_PANEL_EVENT = "Haru2PowerTimeComboAtkUiEffect"
local PT_COUNT_DOWN_EVENT = "Haru2PowerTimeCountDown"
local PT_END_EVENT = "Haru2PowerTimeEnd"
local PT_START_SKILL_FEATURE_TAG = EGameplayTag.Skill_Haru2_Type_PowerTimeBoost

function XHaru2CommanderFightControlCenter:InitHaru2PowerTimeState()
    self._ptStartSkillTriggered = false
    self._ptStartSkillLauncherUUID = 0
    self._ptKeyframeEventRegistered = {}
end

function XHaru2CommanderFightControlCenter:TryOpenPtByPtStartSkill(launcherNpcUUID, targetNpcUUID, skillId, tags, releaseId)
    ---判断是否为PT启动技
    if not self:IsHaru2PTStartSkillTag(tags, launcherNpcUUID, skillId) then
        return false
    end

    local curState = self._proxy:Haru2GetPTState()
    local curStateValue = self:GetHaru2PTStateValue(curState)
    if curStateValue ~= EHaru2PTState.Prepare then
        print("[Haru2PT] 检测到PT启动技Tag，但当前PT状态不是Prepare，忽略推进:",
            "释放者:", launcherNpcUUID, "目标:", targetNpcUUID, "技能:", skillId,
            "原始状态:", curState, "归一化状态:", curStateValue)
        return false
    end

    --print("[Haru2PT] PT启动技Tag命中:", "释放者:", launcherNpcUUID, "目标:", targetNpcUUID, "技能:", skillId, "原始状态:", curState, "归一化状态:", curStateValue)
    if not self._proxy:Haru2BeginCommanderPT(launcherNpcUUID, skillId, releaseId or 0) then
        self:ClearHaru2PTStartSkillState()
        return false
    end

    -- PT启动成功后，只记录启动技上下文并注册帧事件。
    self._ptStartSkillTriggered = true
    self._ptStartSkillLauncherUUID = launcherNpcUUID
    -- 【无动作 PT 启动成功通知】真实 Begin 成功结果只在这里可得，角色据此记录本次归属。
    -- 只在技能绑定新专用脚本时通知；旧有动作技能仍按原帧事件流程执行。
    local npc = self._proxy.Level:GetActor(launcherNpcUUID)
    local found, startSkill
    if npc and npc.SkillComponentNew then found, startSkill = npc.SkillComponentNew:TryGetSkill(skillId) end
    if found and startSkill.Template.ScriptID == 7000115 then
        local template = self._proxy:GetNpcTemplate(launcherNpcUUID)
        local commander = template and template.ScriptId and template.ScriptId ~= 0
            and self._proxy:GetActorScriptObject(EScriptType.Npc, launcherNpcUUID, template.ScriptId)
        if commander and commander.OnActionlessCommanderPTStartBegan then
            commander:OnActionlessCommanderPTStartBegan(skillId, releaseId or 0)
        end
    end
    -- 【无动作 PT 启动成功通知结束】
    self:RegisterHaru2PTKeyframeEventByPlayers()
    return true
end

function XHaru2CommanderFightControlCenter:TrySetUiPanelByPtState(launcher, eventName, skillActionId, keyFrameId, skillId, castId)
    -- 通用SendEvent只转发一次，旧Combo面板/无上下文结束事件不再推进Commander。
    return self._proxy:Haru2HandleCommanderPTFrame(launcher, skillId, skillActionId, castId or 0, eventName)
end

function XHaru2CommanderFightControlCenter:GetHaru2PTStateValue(state)
    if type(state) == "number" then
        return state
    end

    if state == nil then
        return -1
    end

    local stateText = tostring(state)
    local value = string.match(stateText, ":%s*(%-?%d+)")
    if value ~= nil then
        return tonumber(value)
    end

    local pureNumber = tonumber(stateText)
    if pureNumber ~= nil then
        return pureNumber
    end

    return -1
end

function XHaru2CommanderFightControlCenter:IsHaru2PTActiveState(state)
    local stateValue = self:GetHaru2PTStateValue(state)
    return stateValue == EHaru2PTState.SuperCombo
end

function XHaru2CommanderFightControlCenter:IsHaru2PTStartKeyframeEvent(eventName)
    return eventName == PT_COMBO_PANEL_EVENT or
        eventName == PT_COUNT_DOWN_EVENT
end

function XHaru2CommanderFightControlCenter:IsHaru2PTKeyframeEvent(eventName)
    return self:IsHaru2PTStartKeyframeEvent(eventName) or eventName == PT_END_EVENT
end

function XHaru2CommanderFightControlCenter:IsHaru2PTStartSkillTag(tags, launcherNpcUUID, skillId)
    --local tagsCount = tags ~= nil and tags.Count or -1
    if tags == nil or tags.Count == nil then
        --print("[Haru2PT] 忽略PT启动技Tag判断: 技能启动事件未携带有效Tags","释放者:", launcherNpcUUID, "技能:", skillId, "Tags数量:", tagsCount)
        return false
    end

    return GameplayTag.CSMatchAnyTag(tags, { PT_START_SKILL_FEATURE_TAG })
end

function XHaru2CommanderFightControlCenter:ClearHaru2PTStartSkillState()
    self._ptStartSkillTriggered = false
    self._ptStartSkillLauncherUUID = 0
end

function XHaru2CommanderFightControlCenter:RegisterHaru2PTKeyframeEventByPlayers()
    local controller = self:GetSwitchController()
    if controller == nil or controller.AllPlayerNpcs == nil then
        return
    end

    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        local npcUUID = npc ~= nil and npc.UUID or 0
        if npcUUID ~= 0 and not self._ptKeyframeEventRegistered[npcUUID] then
            self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, npcUUID)
            self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendUIEvent, npcUUID)
            self._ptKeyframeEventRegistered[npcUUID] = true
        end
    end
    enumerator:Dispose()
end

--==================== Haru2 PT启动处理 结束 ====================
--endregion


-- 结构锁/在途请求由C#保持；Lua每帧仅重试已存在的回归意图，不创建新集合。
---@return nil
function XHaru2CommanderFightControlCenter:UpdateCommanderReturn()
    if not self._proxy:Haru2IsCommanderReturnPending() then return end
    -- 关卡可延迟自动回归；等待期间保留C#回归意图，不发换人请求，也不占用重试间隔。
    local level = self._level
    if level.ShouldDelayCommanderReturn and level:ShouldDelayCommanderReturn() then
        return
    end
    local now = self._proxy:GetFightTime()
    if self._nextReturnRetryTime and now < self._nextReturnRetryTime then return end
    self._nextReturnRetryTime = now + 0.25
    local targetUUID = self._proxy:Haru2GetCommanderControlNpcUUID()
    if self._proxy:GetLocalPlayerNpcId() == targetUUID then
        self._proxy:Haru2CompleteCommanderReturn()
        self._lastReturnFailure = nil
        return
    end
    local controller = self:GetSwitchController()
    if not controller then return end
    local npc = nil
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        if enumerator.Current.UUID == targetUUID then
            npc = enumerator.Current
            break
        end
    end
    enumerator:Dispose()
    if not npc or npc.IsDead then
        local reason = not npc and "TargetMissing" or "TargetDead"
        if self._lastReturnFailure ~= reason then
            self._lastReturnFailure = reason
            if self._level.OnCommanderReturnFailed then self._level:OnCommanderReturnFailed(targetUUID, reason) end
        end
        return
    end
    self:ExecSwitchCharByNpc(npc, ENpcOperationKey.None, ECharState.Stay, ECharSwitchType.Normal, true)
end

---先失效上下文，离关期间剩余帧不再由本玩法消费。
function XHaru2CommanderFightControlCenter:Terminate()
    self._terminated = true
    self._inputCacheMgr:ClearCache()
    self:ClearPendingSwitchInAction()
    self:ClearHaru2PTStartSkillState()
end

return XHaru2CommanderFightControlCenter
