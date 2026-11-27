--v1
---@class XHaru2SwitchEffectConfig
---@field EffectName string DLC EffectLut 中的特效名
---@field Position Vector3|nil 世界位置；nil 使用最终入场位置
---@field Rotation Vector3|nil 世界欧拉角；nil 使用最终入场朝向
---@field FollowNpc boolean|nil 是否跟随角色位置与旋转，默认 false
---@field LifeTime number|nil 0 或 nil 使用资源时长，正数覆盖时长
---@field FollowNpcTimeScale boolean|nil 是否跟随 NPC 最终时间倍率，默认 false

---@class XHaru2SwitchCharContext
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
---@field NeedSwitchOutAction bool
---@field SwitchOutActionId integer
---@field StayActionId integer
---@field SwitchInActionId integer
---@field SwitchInTargetId integer
---@field ActualInPosition Vector3
---@field SwitchEffectMode integer 0 保持默认特效；1 替换；2 仅屏蔽，缺省为 0
---@field SwitchEffect XHaru2SwitchEffectConfig|nil 本次替换特效参数


---@class XHaru2FightControlCenter
---@field _pbKeyframeEventRegistered table<integer, boolean>
---@field _pbStartSkillTriggered boolean
---@field _pbStartSkillLauncherUUID integer
---@field _pbDirectEndPendingSkillId integer
---@field _pbRecoverBrokenEvents table|boolean 已缓存的恢复事件创建及派发委托；false表示未初始化。
---@field _pbRecoveryLockOwners table<string|table, table<integer, boolean>> QTE和动作各自持有的怪物快照。
---@field _pbRecoveryLockNpcMap table<integer, table> 各怪物的恢复锁计数和Buff归属。
---@field _pbDirectEndRecoveryActions table<integer, table> 按释放者保存的处决动作及目标记录。
---@field _pbSkillPanelControlNpcUUID integer
---@field _pbSkillPanelDisabledNpcUUIDMap table<integer, boolean>
---@field _pbStartLockSearchTargetId integer
---@field _pbStartLockNpcUUID integer
local XHaru2FightControlCenter = XClass(nil, "XHaru2FightControlCenter")
local InputCacheMgrBase = require("Gameplay/Haru2Fight/XHaru2SwitchCharInputCacheMgr")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local pairs = pairs
local ipairs = ipairs
local IsDebug = XMain.IsDebug

local ECharState = CS.StatusSyncFight.ECharState
local ECharSwitchType = CS.StatusSyncFight.ECharSwitchType
local ECharSwitchInType = CS.StatusSyncFight.ECharSwitchInType
local ESwitchInActionType = CS.StatusSyncFight.ESwitchInActionType
local Input = CS.UnityEngine.Input
local KeyCode = CS.UnityEngine.KeyCode
local Vector3 = CS.UnityEngine.Vector3
local XFightClient = CS.StatusSyncFight.XFightClient
local TargetUidNow = 1
local NORMAL_SWITCH_IN_ACTION = {
    [1051] = 1051092, -- 露西亚：QTE
    [7010] = 1027601, -- 火神威：普攻1
    [7008] = 7008011, -- 7008：普攻1
    [7009] = 7009001, -- 7009：普攻1
}
local SWITCH_IN_ACTION_MAX_RETRY = 5
local HARU2_PORTRAIT_PLAY_STATE_PT_COMBO_READY = 4
local HARU2_PORTRAIT_PLAY_STATE_BREAK_COMBO_READY = 6
local LEVEL_MEMORY_7009_BREAK_COMBO_SWITCH = 6018001


--#region 初始化

---@param level XHaru2LevelBase_Present
function XHaru2FightControlCenter:Ctor(level)
    self._level = level
    self._proxy = level._proxy

    self._pendingSwitchInNpcUUID = 0
    self._pendingSwitchInActionId = 0
    self._pendingSwitchInRetryCount = 0
    self:InitHaru2PoiseBreakPursuitState()
    self:InitHaru2PowerTimeState()
    self._stayOutNpcMap = {}            -- 新增：记录被换人流程设成 Stay 的离场角色
    self._pendingSwitchInSkillType = 0  -- 新增：记录本次登场技配置Type
    self._pendingSwitchInActionType = 0 -- 新增：记录本次登场技对应的ActionType

    ---@type XHaru2SwitchCharInputCacheMgr
    self._inputCacheMgr = InputCacheMgrBase.New(self)

    self._lockPtRankReduceWhenPlayerNpcBeDamaged = true --pt评分受击扣除锁

    self._ptNearTargetEffectTimer = 0                   -- 新增
    self._ptNearTargetEffectInterval = 0.2              -- 新增：每0.2秒检查一次，避免每帧刷
    self._ptNearTargetEffectRange = 50                  -- 新增：附近范围，按需要改
    self._ptNearTargetEffectNpcMap = {}
end

function XHaru2FightControlCenter:Init()
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar)
    self._proxy:RegisterEvent(EWorldEvent.Haru2PortraitClick)
    self._proxy:RegisterEvent(EWorldEvent.Haru2ComboPortraitClick)
    self._proxy:RegisterEvent(EWorldEvent.ActionStayTimeOut)
    self._proxy:RegisterEvent(EWorldEvent.CharStayStateChanged) -- 新增：监听留场状态实际变化
    -- Haru2破韧追击与PT启动接线
    self._proxy:RegisterEvent(EWorldEvent.Haru2PBAtkTargetListEmptyAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter) --注册技能释放成功事件
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction) -- 启动动作退出时解除自然韧性恢复暂停
    self._proxy:RegisterEvent(EWorldEvent.LevelDestroyNpc) -- 释放者销毁时清理其暂停记录
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendUIEvent)
    self._proxy:RegisterEvent(EWorldEvent.BreakPursuitCountDownFinish)
    self._proxy:RegisterEvent(EWorldEvent.BreakPursuitStateChanged)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeStateChanged)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeEnergyChanged)
    self._proxy:RegisterEvent(EWorldEvent.PtRateLevelChanged)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)         --注册伤害事件
    self._proxy:RegisterEvent(EWorldEvent.FullChainStageEnd) --FullChain终结技结束
end

--#region 事件注册

function XHaru2FightControlCenter:HandleEvent(eventType, eventArgs)
    -- Haru2破韧追击接线
    if self:HandleHaru2PoiseBreakEvent(eventType, eventArgs) then
        return
    end


    if eventType == EWorldEvent.NpcSkillBeginBefore then
        ---技能动作开始前事件
        self:OnNpcSkillActionBefore(eventArgs.LauncherNpcUUID, eventArgs.TargetNpcUUID, eventArgs.SkillId, eventArgs
            .Tags)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent then
        ---技能帧事件发送事件
        self:OnNpcSkillActionKeyFrameEvent(eventArgs.LauncherUUID, eventArgs.EventName, eventArgs.SkillActionId,
            eventArgs.KeyframeId, eventArgs.SkillId)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendUIEvent then
        ---技能帧事件发送UI事件
        self:OnNpcSkillActionKeyFrameUIEvent(eventArgs.LauncherUUID, eventArgs.EventName, eventArgs.SkillActionId,
            eventArgs.KeyframeId, eventArgs.SkillId)
    elseif eventType == EWorldEvent.PowerTimeStateChanged then
        ---PT状态变化事件
        self:OnHaru2PowerTimeStateChanged(eventArgs.PlayerUUID, eventArgs.PrevState, eventArgs.NextState)
    elseif eventType == EWorldEvent.PowerTimeEnergyChanged then
        ---PT能量变化事件
        self:OnHaru2PowerTimeEnergyChanged(eventArgs.PlayerUUID, eventArgs.CurrentEnergy, eventArgs.MaxEnergy,
            eventArgs.Delta)
    elseif eventType == EWorldEvent.PtRateLevelChanged then
        ---PT评分等级变化事件
        self:OnHaru2PTRankChangeAfter(eventArgs.OldLevel, eventArgs.NewLevel)
    elseif eventType == EWorldEvent.SwitchChar then
        ---触发换人事件
        self:OnSwitchChar(eventArgs.OutNpcUUID, eventArgs.InNpcUUID, eventArgs.KeyId, eventArgs.SwitchContext)
    elseif eventType == EWorldEvent.Haru2PortraitClick then
        ---缓存换人输入
        self._inputCacheMgr:RefreshSwitchCache(eventArgs.PlayState, eventArgs.KeyId, eventArgs.NpcUUID)

        ---点击换人头像面板
        self:OnHaru2PortraitClick(eventArgs.PlayState, eventArgs.KeyId, eventArgs.NpcUUID)
    elseif eventType == EWorldEvent.Haru2ComboPortraitClick then
        ---缓存合击输入
        self._inputCacheMgr:RefreshTeamAtkCache(eventArgs.IsBreak, eventArgs.KeyId, eventArgs.NpcUUID)

        ---点击合击头像
        self:OnHaru2ComboPortraitClick(eventArgs.IsBreak, eventArgs.KeyId, eventArgs.NpcUUID)
    elseif eventType == EWorldEvent.ActionStayTimeOut then
        ---留场超时离场
        self:OnActionStayTimeOut(eventArgs.NpcUUID, eventArgs.ActionId)
    elseif eventType == EWorldEvent.NpcDamage then
        ---全局 npc受伤事件
        self:OnNpcDamageEvent(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.MagicId, eventArgs.Kind,
            eventArgs.PhysicalDamage, eventArgs.ElementDamage, eventArgs.ElementType, eventArgs.RealDamage,
            eventArgs.IsCritical, eventArgs.SkillActionId, eventArgs.MagicTags, eventArgs.CustomValue, eventArgs.PartId)
    elseif eventType == EWorldEvent.FullChainStageEnd then
        self:OnFullChainStageEnd(eventArgs.gameplayActive, eventArgs.isInChain, eventArgs.chainRemainTime,
            eventArgs.chainNpcList, eventArgs.chainLevel)
    end
end

function XHaru2FightControlCenter:HandleLuaEvent(eventType, eventArgs)
end

function XHaru2FightControlCenter:DispatchLuaEvent(eventType, eventArgs, targetType)
    return self._level:DispatchLuaEvent(eventType, eventArgs, targetType)
end

--#endregion

--#region 事件回调

function XHaru2FightControlCenter:OnNpcSkillActionBefore(LauncherNpcUUID, TargetNpcUUID, SkillId, Tags)
    self:OnHaru2PBStartSkillBefore(LauncherNpcUUID, SkillId, Tags)
    ---PT启动模块,检查技能Tag 若为PT启动技则推进PT状态
    self:TryOpenPtByPtStartSkill(LauncherNpcUUID, TargetNpcUUID, SkillId, Tags)
    ---[FullChain] FC启动模块 检查技能Tag 若为超必杀则推进PT FullChain状态
    self:TryActiveFullChainBySkillTags(Tags)
end

function XHaru2FightControlCenter:OnNpcSkillActionKeyFrameEvent(LauncherUUID, EventName, SkillActionId, KeyframeId,
                                                                SkillId)
    --print("Npc Get SkillKeyFrame Event!")
    ---根据PT相关事件Tag处理UI面板
    self:TrySetUiPanelByPtState(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId)


    self._inputCacheMgr:OnNpcSkillActionKeyframeSendEvent(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId)
end

function XHaru2FightControlCenter:OnNpcSkillActionKeyFrameUIEvent(LauncherUUID, EventName, SkillActionId, KeyframeId,
                                                                  SkillId)
    ---根据PT相关事件Tag处理UI面板
    self:TrySetUiPanelByPtState(LauncherUUID, EventName, SkillActionId, KeyframeId, SkillId)
end

function XHaru2FightControlCenter:OnHaru2PowerTimeStateChanged(playerUUID, prevState, nextState)
    --[[
    print("[Haru2PT] PT状态变化事件:", "玩家:", playerUUID,
            "旧状态:", prevState, "旧状态归一化:", self:GetHaru2PTStateValue(prevState),
            "新状态:", nextState, "新状态归一化:", self:GetHaru2PTStateValue(nextState))
    ]]                                                                                        --
    if self:IsHaru2PTActiveState(prevState) and not self:IsHaru2PTActiveState(nextState) then -- 新增
        self:ClearPTNearTargetEffect()                                                        -- 新增
    end                                                                                       -- 新增
end

function XHaru2FightControlCenter:OnHaru2PowerTimeEnergyChanged(playerUUID, currentEnergy, maxEnergy, delta)
    --[[
    print("[Haru2PT] PT能量变化:", "玩家:", playerUUID,"当前能量:", currentEnergy, "最大能量:", maxEnergy, "变化量:", delta)
    ]] --
end

function XHaru2FightControlCenter:OnHaru2PTRankChangeAfter(OldLevel, NewLevel)
    self:TryPostPtRankChangeEventToLevel(OldLevel, NewLevel)
end

function XHaru2FightControlCenter:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
                                                   elementType, realDamage, isCritical, skillActionId, magicTags,
                                                   customValue, partId)
    if self._proxy:IsPlayerNpc(targetId) then
        ---玩家npc受伤害时 尝试扣除Pt评分
        self:TryReducePtRankValueWhenPlayerNpcBeDamaged(launcherId, targetId)
    end
end

function XHaru2FightControlCenter:OnFullChainStageEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList,
                                                      chainLevel)
    --print("FullChainStageEnd!")
    ---清空全队必杀能量
    self:ClearSuperSkillEnergy()
    ---还原界面显隐
    self:RecoverFullChainHideUI()
end

--#endregion

--#region 工具接口

function XHaru2FightControlCenter:GetControlledChar()
end

---@param keyId ENpcOperationKey
---@return XHaru2CharBase|nil
function XHaru2FightControlCenter:GetCharByOpKey(keyId)
    local uuid = self._proxy:GetCharByKey(keyId)
    if uuid == 0 then return end
    return self._proxy:GetActorScriptObject(EScriptType.Npc, uuid, self._proxy:GetNpcTemplate(uuid).ScriptId) --[[@as XHaru2CharBase]]
end

---检查指定动作是否可以被指定优先级的行为打断
---@param actionId integer 动作Id
---@param interruptPriority integer 新行为的打断优先级
---@return boolean
function XHaru2FightControlCenter:CheckCanInterruptAction(npcUUID, actionId, interruptPriority)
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
function XHaru2FightControlCenter:GetSwitchInterruptPriority(switchType)
    local haru2Const = self._proxy:Haru2GetConst()                           -- 新增
    if haru2Const == nil then                                                -- 新增
        return 0                                                             -- 新增
    end                                                                      -- 新增

    if switchType == ECharSwitchType.BreakCombo then                         -- 新增：破韧追击
        return haru2Const:GetInt("PoiseBreakQteAtkSwitchInterruptPriority")  -- 新增
    end                                                                      -- 新增

    if switchType == ECharSwitchType.SuperQTE then                           -- 新增：超QTE
        return haru2Const:GetInt("SuperQteSwitchInterruptPriority")          -- 新增
    end                                                                      -- 新增

    if switchType == ECharSwitchType.PTCombo then                            -- 新增：超Combo
        return haru2Const:GetInt("PowerTimeComboAtkSwitchInterruptPriority") -- 新增
    end                                                                      -- 新增

    if switchType == ECharSwitchType.Normal then                             -- 新增：普通换人
        -- print("普通换人优先级", haru2Const:GetInt("NormalSwitchInterruptPriority"))
        return haru2Const:GetInt("NormalSwitchInterruptPriority")            -- 新增
    end

    return 1 -- 新增：普通换人默认优先级
end

--#endregion

function XHaru2FightControlCenter:Update(deltaTime)
    self:UpdateHaru2PBRecoveryActions()
    self:UpdatePendingSwitchInAction()
    self:UpdateStayOutNpcTimeOut()           -- 新增：轮询留场角色是否超时
    self:UpdatePTNearTargetEffect(deltaTime) -- 新增
end

--遍历角色获取指定npc的UID
function XHaru2FightControlCenter:GetPlayerNpcUUIDByTemplateId(templateId)
    local controller = self:GetSwitchController()
    if controller == nil or controller.AllPlayerNpcs == nil then
        return 0
    end

    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        local npcUUID = npc ~= nil and npc.UUID or 0

        if npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) then
            local template = self._proxy:GetNpcTemplate(npcUUID)
            if template ~= nil and template.Id == templateId then
                enumerator:Dispose()
                return npcUUID
            end
        end
    end

    enumerator:Dispose()
    return 0
end

-- PT合击释放时，重新寻找20米内敌人，并转成Haru2CastPTTeamAtk需要的searchTargetId -- 新增
function XHaru2FightControlCenter:GetNearestEnemySearchTargetIdForPTTeamAtk(casterNpcUUID, range)
    if casterNpcUUID == nil or casterNpcUUID == 0 or not self._proxy:CheckNpc(casterNpcUUID) then -- 新增
        print("[Haru2PT] PT合击搜敌失败：释放者无效", casterNpcUUID) -- 新增
        return 0, 0 -- 新增
    end -- 新增

    local targetNpcUUID1 = self._proxy:SearchNpc( -- 新增
        casterNpcUUID, -- 新增
        ENpcCampType.Camp3, -- 新增
        ENpcTargetType.Enemy, -- 新增
        range, -- 新增
        -1 -- 新增
    ) -- 新增

    local targetNpcUUID2 = self._proxy:SearchNpc( -- 新增
        casterNpcUUID, -- 新增
        ENpcCampType.Camp2, -- 新增
        ENpcTargetType.Enemy, -- 新增
        range, -- 新增
        -1 -- 新增
    ) -- 新增

    print("[Haru2PT] PT合击SearchNpc result", targetNpcUUID1, targetNpcUUID2) -- 新增

    local targetNpcUUID = 0

    if targetNpcUUID1 ~= nil and targetNpcUUID1 ~= 0 and self._proxy:CheckNpc(targetNpcUUID1) then -- 新增
        targetNpcUUID = targetNpcUUID1 -- 新增：优先使用Camp3搜到的目标
    elseif targetNpcUUID2 ~= nil and targetNpcUUID2 ~= 0 and self._proxy:CheckNpc(targetNpcUUID2) then -- 新增
        targetNpcUUID = targetNpcUUID2 -- 新增：Camp3没有目标时，使用Camp2搜到的目标
    end -- 新增

    if targetNpcUUID == nil or targetNpcUUID == 0 then -- 修改：两个都无效时才失败
        print("[Haru2PT] PT合击失败：20米内没有敌人", targetNpcUUID1, targetNpcUUID2) -- 修改
        return 0, 0 -- 修改
    end -- 修改

    print("[Haru2PT] PT合击使用目标", targetNpcUUID) -- 新增

    -- 先把找到的NpcUUID设置成当前角色锁定/聚焦目标，再用GetLockTarget拿searchTargetId -- 新增
    self._proxy:SetNpcFocusTarget(casterNpcUUID, targetNpcUUID) -- 修改：使用最终目标
    self._proxy:SetSoftLockToPart(casterNpcUUID, targetNpcUUID, 802001) -- 修改：使用最终目标

    local searchTargetId, lockNpcUUID = self._proxy:GetLockTarget() -- 新增
    print("[Haru2PT] PT合击GetLockTarget after search", searchTargetId, lockNpcUUID) -- 新增

    if searchTargetId == nil or searchTargetId == 0 or lockNpcUUID ~= targetNpcUUID then -- 修改：校验最终目标
        print("[Haru2PT] PT合击失败：找到敌人但没有拿到有效searchTargetId", targetNpcUUID, searchTargetId, lockNpcUUID) -- 修改
        return 0, targetNpcUUID -- 修改
    end

    return searchTargetId, targetNpcUUID -- 新增
end

--PTCE处理：一定唤出慈悲者主控
function XHaru2FightControlCenter:PTTeamAttackCheck()
    local CEkeyid = 0
    if self:GetActualSwitchType(self:GetPortraitSwitchType()) == ECharSwitchType.PTLink then
        local SwitchNpc1 = self._proxy:GetCharByKey(ENpcOperationKey.SwitchNpc1)
        local SwitchNpc2 = self._proxy:GetCharByKey(ENpcOperationKey.SwitchNpc2)
        if SwitchNpc1 == self:GetPlayerNpcUUIDByTemplateId(7008) then
            CEkeyid = ENpcOperationKey.SwitchNpc1
        elseif
            SwitchNpc2 == self:GetPlayerNpcUUIDByTemplateId(7008) then
            CEkeyid = ENpcOperationKey.SwitchNpc2
        else
            CEkeyid = ENpcOperationKey.ComboAttack
        end
    end

    local inNpcUUID = 0 -- 新增
    if CEkeyid == ENpcOperationKey.SwitchNpc1 or CEkeyid == ENpcOperationKey.SwitchNpc2 then -- 新增
        inNpcUUID = self._proxy:GetCharByKey(CEkeyid) -- 新增
    elseif CEkeyid == ENpcOperationKey.ComboAttack then -- 新增
        inNpcUUID = self:GetPlayerNpcUUIDByTemplateId(7008) -- 新增
    end -- 新增

    if inNpcUUID == nil or inNpcUUID == 0 or not self._proxy:CheckNpc(inNpcUUID) then -- 新增
        print("[Haru2PT] PT合击失败，入场角色无效", CEkeyid, inNpcUUID) -- 新增
        return false -- 新增
    end -- 新增

    if not self._proxy:CheckCanCastSkill(inNpcUUID) then -- 新增
        print("[Haru2PT] PT合击失败，入场角色当前不能放技能", CEkeyid, inNpcUUID) -- 新增
        return false -- 新增
    end -- 新增
    
    --判断PT合击并启动
    if self:GetActualSwitchType(self:GetPortraitSwitchType()) == ECharSwitchType.PTLink and self._proxy:Haru2CheckCanCastPTTeamAtk(CEkeyid) then
        --打断优先级检查
        local curNpcUUID = self._proxy:GetCurChar()
        local interruptPriority = self._proxy:Haru2GetConst():GetInt("PowerTimeTeamAtkSwitchInterruptPriority")
        local hasAction, outNpcActionId = self._proxy:TryGetCurrentAction(curNpcUUID) -- 修改
        if hasAction and not self:CheckCanInterruptAction(curNpcUUID, outNpcActionId, interruptPriority) then
            print("[Haru2PT] PT合击失败，合击的打断优先级低于当前在场角色的动作") -- 新增
            return false
        end

        print("判断PT合击通过1")
        local casterNpcUUID = self._proxy:GetLocalPlayerNpcId() -- 新增，也可以换成7008对应的UUID
        local searchTargetId, targetNpcUUID = self:GetNearestEnemySearchTargetIdForPTTeamAtk(casterNpcUUID, 20) -- 新增
        if searchTargetId ~= 0 and targetNpcUUID ~= 0 then -- 新增
            print("[Haru2PT] PT合击使用PT启动技锁定目标", searchTargetId, targetNpcUUID) -- 新增
            self._proxy:Haru2CastPTTeamAtk(CEkeyid, searchTargetId) -- 修改
            --合击执行成功后, 清理换人输入缓存
            self._inputCacheMgr:ClearCache()
            return true
        end

        print("[Haru2PT] PT合击失败，PT启动技目标无效或超过20米") -- 新增
        return false -- 新增
    end
end

---点头像事件
function XHaru2FightControlCenter:OnHaru2PortraitClick(playState, keyId, npcUuid)
    local npc = self:GetSwitchTargetNpc(keyId)
    local curNpcUuid = self._proxy:GetLocalPlayerNpcId()

    ---当前npc处于动作时间轴101时不受理头像点击
    if self._proxy:CheckActionTiming(curNpcUuid, 101) then
        return
    end

    self._lastHandleTime = self._proxy:GetFightTime()
    local switchType = self:GetPortraitSwitchType()
    local actualSwitchType = self:GetActualSwitchType(switchType)
    local outState = ECharState.Background

    --留场换人类型
    if actualSwitchType == ECharSwitchType.SuperQTE or actualSwitchType == ECharSwitchType.BreakCombo or actualSwitchType == ECharSwitchType.PTCombo then
        outState = ECharState.Stay
    end
    print("点击换人", actualSwitchType)
    self:ExecSwitchCharByNpc(npc, keyId, outState, actualSwitchType)
end

-- 独立合击头像点击只处理合击释放，不进入普通换人链路。
function XHaru2FightControlCenter:OnHaru2ComboPortraitClick(isBreak, keyId, npcUuid)
    local curNpcUuid = self._proxy:GetLocalPlayerNpcId()
    --- 当前npc处于动作时间轴101时不受理合击头像点击
    if self._proxy:CheckActionTiming(curNpcUuid, 101) then
        return
    end

    if isBreak then
        if self:GetActualSwitchType(self:GetPortraitSwitchType()) ~= ECharSwitchType.BreakLink or
            not self._proxy:Haru2CheckCanCastPBTeamAtk(keyId) then
            return
        end

        --打断优先级检查
        local curNpcUUID = self._proxy:GetCurChar()
        local interruptPriority = self._proxy:Haru2GetConst():GetInt("PoiseBreakTeamAtkSwitchInterruptPriority")
        local hasAction, outNpcActionId = self._proxy:TryGetCurrentAction(curNpcUUID) -- 修改
        if hasAction and not self:CheckCanInterruptAction(curNpcUUID, outNpcActionId, interruptPriority) then return end

        local searchTargetId, targetNpcUUID = self:GetValidHaru2PBStartLockTarget(curNpcUuid)
        if searchTargetId ~= 0 and targetNpcUUID ~= 0 then
            print("[Haru2PB] 破韧合击使用启动技锁定目标", searchTargetId, targetNpcUUID)
            self._proxy:Haru2CastPBTeamAtk(keyId, searchTargetId)
            --合击执行成功后, 清理换人输入缓存
            self._inputCacheMgr:ClearCache()
            return
        end

        print("[Haru2PB] 破韧合击失败，启动技目标无效或超过20米")
        return
    end

    -- PT CE处理：当前合击资源只支持慈悲者主控。
    self:PTTeamAttackCheck()
end

function XHaru2FightControlCenter:ExecSwitchCharByNpc(npc, keyId, outState, switchType)
    ---@type table
    local switchContext = self._proxy:StartSwitchChar(keyId) --[[@as XHaru2SwitchCharContext]]

    print("换人这里", keyId, switchContext)
    if switchContext == nil then
        return
    end
    print("换人这里1")

    local outNpcUUID = switchContext.OutNpcUUID -- 新增：离场角色UUID
    local isOutNpcInAir = false -- 新增
    local switchInSkillCfg, Pos = self:GetSwitchInActionId(npc.UUID, outNpcUUID, switchType) -- 修改：提前拿换人技能配置
    local switchInActionId = switchInSkillCfg ~= nil and switchInSkillCfg.ActionID or 0 -- 新增

    if switchInActionId == nil or switchInActionId == 0 then -- 新增
        print("[SwitchInterrupt] 换人失败：没有可释放的换人技能", npc.UUID, switchType) -- 新增
        self._proxy:AbortSwitchChar(switchContext) -- 新增：如果此时已经StartSwitchChar，需要释放换人流程
        return -- 新增
    end -- 新增

    print("换人这里3", switchInSkillCfg.ActionID, switchInActionId)

    local needInterruptCheck = true -- 新增

    if switchType == ECharSwitchType.SuperQTE
        or switchType == ECharSwitchType.BreakCombo
        or switchType == ECharSwitchType.PTCombo then -- 新增：留场换人类型不走优先级判断
        needInterruptCheck = false -- 新增
    end -- 新增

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
    else
    end

    local actualInPosition = self:GetSwitchPosition(npc)

    if switchType == ECharSwitchType.SuperQTE then
        local switchInPosition, targetUid1 = self:SetInNpcPosition(switchContext.OutNpcUUID, switchInSkillCfg)
        self.TargetUidNow = targetUid1
        if switchInPosition ~= nil then
            actualInPosition = switchInPosition
        end
    elseif switchType == ECharSwitchType.BreakCombo then                                                        -- 新增：破韧追击特殊入场位置
        local pbQteStage = self._proxy:Haru2GetPBQteStage()                                                     -- 新增：当前破韧追击次数
        if pbQteStage ~= nil and pbQteStage > 0 then                                                            -- 新增：次数>1才调整位置
            local searchTargetId, targetNpcUUID = self:GetValidHaru2PBStartLockTarget(switchContext.OutNpcUUID) -- 新增
            if targetNpcUUID ~= nil and targetNpcUUID ~= 0 and self._proxy:CheckNpc(targetNpcUUID) then         -- 新增
                local outNpcPosition = self._proxy:GetNpcPosition(switchContext.OutNpcUUID)                     -- 新增：当前角色位置，用作“目标朝向当前角色”的方向基准
                if outNpcPosition ~= nil then                                                                   -- 新增
                    local angleY = 30                                                                           -- 新增
                    if pbQteStage % 2 == 0 then                                                                 -- 新增：偶数段
                        angleY = -30                                                                            -- 新增
                        self._proxy:ApplyMagic(npc.UUID, npc.UUID, 7009461, 0, 0, 0)                            -- 新增：给入场角色添加magic
                        self._proxy:ApplyMagic(npc.UUID, npc.UUID, 7009466, 0, 0, 0)                            -- 新增
                    else                                                                                        -- 新增：奇数段
                        angleY = 30                                                                             -- 新增
                        self._proxy:ApplyMagic(npc.UUID, npc.UUID, 7009461, 0, 0, 0)                            -- 新增
                        self._proxy:ApplyMagic(npc.UUID, npc.UUID, 7009462, 0, 0, 0)                            -- 新增
                    end

                    actualInPosition = self._proxy:GetNpcOffsetPosition(
                        targetNpcUUID,
                        outNpcPosition,
                        { x = 0, y = angleY, z = 0 },
                        10
                    ) -- 新增：以目标朝向当前角色方向为0°，偏移±30°，距离4米

                    print("[Haru2PB] BreakCombo入场位置调整",
                        "stage", pbQteStage,
                        "angle", angleY,
                        "distance", 10,
                        "target", targetNpcUUID
                    ) -- 新增
                end   -- 新增
            end       -- 新增
        end           -- 新增
    end

    -- 本次换人的所有决策字段必须在 ExecSwitchChar 前写入。

    switchContext.ActualOutState = outState

    --决策是否换人
    switchContext.ActualSwitchType = switchType
    switchContext.ExpectedSwitchInType = ECharSwitchInType.Move
    switchContext.ActualSwitchInType = ECharSwitchInType.NewSkill
    switchContext.ActualInPosition = actualInPosition
    switchContext.SwitchInActionId = switchInActionId -- 修改
    switchContext.IsInAir = isOutNpcInAir             -- 新增：把地空状态写入换人上下文
    if switchType == ECharSwitchType.BreakCombo then
        switchContext.ActualInPosition = self:FixPos(false, self._proxy:GetNpcPosition(switchContext.OutNpcUUID),
            actualInPosition, switchContext.OutNpcUUID)
    else
        switchContext.ActualInPosition = Pos
    end
    local _, targetNpcUUID = self._proxy:GetLockTarget()
    if targetNpcUUID ~= 0 then
        self._proxy:SetNpcFocusTarget(npc.UUID, targetNpcUUID)
        switchContext.TargetId = targetNpcUUID
    else
        switchContext.TargetId = 0
    end


    -- 预规划换人显式接管旧特效：沿用原资源，定点播放并使用资源时长。
    -- C# 执行前会复制参数；位置和朝向留空，取最终入场姿态。
    switchContext.SwitchEffectMode = 1
    switchContext.SwitchEffect = {
        EffectName = "FxBigWorldQiehuan",
        FollowNpc = false,
        LifeTime = 0,
        FollowNpcTimeScale = false,
    }
    self._proxy:ExecSwitchChar(switchContext, 0.1)
end

---@param switchContext XHaru2SwitchCharContext
---@
function XHaru2FightControlCenter:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    --换人执行成功后, 清理换人输入缓存
    self._inputCacheMgr:ClearCache()

    if switchContext == nil or switchContext.ActualSwitchInType ~= ECharSwitchInType.NewSkill then
        return
    end

    if switchContext.ActualOutState == ECharState.Stay and outNpcUUID ~= nil and outNpcUUID ~= 0 then                   -- 新增
        local _, stayActionId = self._proxy:TryGetCurrentAction(outNpcUUID)                                             -- 新增：记录换出时离场角色当前ActionId
        self._stayOutNpcMap[outNpcUUID] = {                                                                             -- 修改：value从true改成表
            ActionId = stayActionId or 0,                                                                               -- 新增
        }                                                                                                               -- 新增
        print("[StayTimeOut] record stay out npc", outNpcUUID, inNpcUUID, switchContext.ActualSwitchType, stayActionId) -- 新增
    end

    if inNpcUUID == nil or inNpcUUID == 0 or not self._proxy:CheckNpc(inNpcUUID) then
        return
    end

    if self:GetHaru2PBAtkStateValue(self._proxy:Haru2GetPBAtkState()) == EHaru2PBState.Qte then
        self:DisableHaru2PBSkillPanel(inNpcUUID)
    end

    local switchInActionId = switchContext.SwitchInActionId
    local switchInSkillCfg = self:GetSwitchInActionId(inNpcUUID, outNpcUUID, switchContext.ActualSwitchType) -- 新增
    local switchInSkillType = switchInSkillCfg ~= nil and switchInSkillCfg.Type or 0                         -- 新增
    self:ApplySwitchInSkillBuffIds(inNpcUUID, switchInSkillCfg)                                              -- 新增：把实际选中的换人技配置BuffIds加给入场角色

    if switchInActionId == nil or switchInActionId == 0 then
        switchInActionId = switchInSkillCfg ~= nil and switchInSkillCfg.ActionID or 0
    end

    if switchInActionId == nil or switchInActionId == 0 then
        return
    end

    local airGroundLimit = switchInSkillCfg ~= nil and switchInSkillCfg.AirGroundLimit or nil -- 新增


    self._proxy:SetNpcFocusTarget(inNpcUUID, self.TargetUidNow)
    -- 换人完成后立即尝试释放登场技
    self._pendingSwitchOutNpcUUID = outNpcUUID
    self._pendingSwitchInNpcUUID = inNpcUUID
    self._pendingSwitchInActionId = switchInActionId
    self._pendingSwitchInSkillType = switchInSkillType               -- 新增：保存当前释放技能的Type
    self._pendingSwitchInActionType = switchContext.ActualSwitchType -- 新增：记录本次实际换人类型
    self._pendingSwitchInRetryCount = 0

    -- print("换人类型", switchContext.ActualSwitchType)
    self:UpdatePendingSwitchInAction()
end

function XHaru2FightControlCenter:FixPos(IsAir, StartPos, TargetPos, Npc)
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

--遍历留场角色是否超时
function XHaru2FightControlCenter:UpdateStayOutNpcTimeOut()
    if self._stayOutNpcMap == nil then
        return
    end

    local leaveNpcList = {}

    for npcUUID, stayInfo in pairs(self._stayOutNpcMap) do
        if npcUUID ~= nil and npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) then
            local actionId = 0
            if type(stayInfo) == "table" then
                actionId = stayInfo.ActionId or 0
            end

            local hasCurAction, curActionId = self._proxy:TryGetCurrentAction(npcUUID) -- 新增
            if hasCurAction and curActionId ~= nil and curActionId ~= 0 then           -- 新增
                actionId = curActionId                                                 -- 新增
            end                                                                        -- 新增

            if actionId == 7010152 or actionId == 7010153 or actionId == 7010154 then  -- 新增
                -- 继续留场
            elseif actionId == 7010158 then                                            -- 新增
                local isTimeOut = self._proxy:IsActionStayTimeOut(npcUUID, actionId)   -- 新增
                if isTimeOut then
                    table.insert(leaveNpcList, npcUUID)
                end
            else
                local isTimeOut = self._proxy:IsActionStayTimeOut(npcUUID, actionId)
                if isTimeOut then
                    table.insert(leaveNpcList, npcUUID)
                end
            end
        else
            table.insert(leaveNpcList, npcUUID)
        end
    end

    for _, npcUUID in ipairs(leaveNpcList) do
        self:LeaveStayOutNpc(npcUUID)
    end
end

--留场角色超过离场时间下场后进行离场（保底留场时间配置为0或小于技能时长的情况
function XHaru2FightControlCenter:LeaveStayOutNpc(npcUUID)
    if npcUUID == nil or npcUUID == 0 then
        return
    end

    local position = self._proxy:GetNpcPosition(npcUUID)
    if not position then
        return
    end
    local success = self._proxy:ChangeCharStayState(npcUUID, ECharState.Background, position)

    if success then
        self._proxy:CreateCommonEffect("FxQte", position, { x = 0, y = 0, z = 0 }) -- 新增：在离场角色当前位置播放FxQte
        self._stayOutNpcMap[npcUUID] = nil
    end
end

--留场角色到达离场时间后离场
function XHaru2FightControlCenter:OnActionStayTimeOut(npcUUID, actionId)
    self:LeaveStayOutNpc(npcUUID)
end

--找登场技的buffid
function XHaru2FightControlCenter:ApplySwitchInSkillBuffIds(inNpcUUID, switchInSkillCfg)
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
function XHaru2FightControlCenter:GetSwitchInActionId(inNpcUUID, outNpcUUID2, switchType)
    local actionType = ESwitchInActionType.BaseAttack
    local isOutNpcInAir = true
    local Vect1 = self._proxy:GetNpcPosition(outNpcUUID2) --获取离场角色的坐标
    if switchType == ECharSwitchType.SuperQTE then
        actionType = ESwitchInActionType.SuperQTE
    elseif switchType == ECharSwitchType.BreakCombo then
        actionType = ESwitchInActionType.BreakCombo
    elseif switchType == ECharSwitchType.PTCombo then -- 新增
        actionType = ESwitchInActionType
            .PTCombo                                  -- 新增
    elseif switchType == ECharSwitchType.PTLink then  -- 新增
        actionType = ESwitchInActionType
            .PTLinkStart                              -- 新增，或按配置需要用 PTLinkAssist
    end

    if outNpcUUID2 ~= nil and outNpcUUID2 ~= 0 and self._proxy:CheckNpc(outNpcUUID2) then -- 新增
        if self._proxy:CheckNpcOnAir(outNpcUUID2) then
            local par1, par2 = self._proxy:GetGroundDist(Vect1, 20)
            if par2 > 1.5 then --离场角色高度高于预期值
                isOutNpcInAir = true
            else               --离场角色高度低于预期值
                isOutNpcInAir = false
            end
        else
            isOutNpcInAir = false
        end
    end
    local skillList = self._proxy:GetSuperQteCfg(inNpcUUID, actionType, isOutNpcInAir) --根据离场角色的高度判断是否取空中登场技

    if isOutNpcInAir == true then
        if skillList == nil or skillList.Count == 0 then
            isOutNpcInAir = false
            skillList = self._proxy:GetSuperQteCfg(inNpcUUID, actionType, isOutNpcInAir) --如果入场角色没有空中技能则取地面
        end
    end

    if skillList ~= nil and skillList.Count > 0 then
        if isOutNpcInAir == false then                        --地面登场技矫正
            if actionType == ESwitchInActionType.PTCombo then --找超combo技能
                local ptComboStage = self._proxy:Haru2GetPTComboStage() + 1
                for i = 1, skillList.Count do
                    local skillCfg = skillList[i - 1]
                    if skillCfg.Phase == ptComboStage and self._proxy:CheckNpcActionCondition(inNpcUUID, skillCfg.ActionID) then -- 新增
                        local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillCfg, Vect1)
                        local Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false)
                        if Bol1 == false then
                            Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true)
                        end
                        return skillCfg, Pos1
                    end    -- 新增
                end        -- 新增

                return nil -- 新增：PTCombo没有匹配Phase时不要随便拿第一条
            end
            -- for i = 1, skillList.Count do --不是超combo
            --     if self._proxy:CheckNpcActionCondition(inNpcUUID, skillList[i - 1].ActionID) then
            --         local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillList[i - 1], Vect1)
            --         local Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false)
            --         if Bol1 == false then
            --             Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true)
            --         end
            --         return skillList[i - 1], Pos1
            --     end
            -- end
            if skillList.Count == 2 then     -- 新增：两条配置时，优先尝试7009047
                local fallbackSkillCfg = nil -- 新增
                local Is7009047 = false

                for i = 1, skillList.Count do            -- 新增
                    local skillCfg = skillList[i - 1]    -- 新增
                    if skillCfg.ActionID == 7009047 then -- 新增
                        Is7009047 = true
                    end                                  -- 新增
                end
                if Is7009047 then
                    for i = 1, skillList.Count do                                                                    -- 新增
                        local skillCfg = skillList
                            [i - 1]                                                                                  -- 新增
                        if skillCfg.ActionID == 7009047 then                                                         -- 新增
                            if self._proxy:CheckNpcActionCondition(inNpcUUID, skillCfg.ActionID) then                -- 新增
                                local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillCfg, Vect1)        -- 新增
                                local Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false) -- 新增
                                if Bol1 == false then                                                                -- 新增
                                    Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true)    -- 新增
                                end                                                                                  -- 新增
                                return skillCfg,
                                    Pos1                                                                             -- 新增
                            end                                                                                      -- 新增
                        else
                            fallbackSkillCfg =
                                skillCfg -- 新增：不是7009047的那条作为兜底
                        end
                    end
                else
                    for i = 1, skillList.Count do                                                         -- 原逻辑
                        local skillCfg = skillList[i - 1]                                                 -- 修改
                        if self._proxy:CheckNpcActionCondition(inNpcUUID, skillCfg.ActionID) then         -- 修改
                            local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillCfg, Vect1) -- 修改
                            local Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false)
                            if Bol1 == false then
                                Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true)
                            end
                            return skillCfg, Pos1 -- 修改
                        end
                    end
                end


                if fallbackSkillCfg ~= nil then                                                           -- 新增：7009047不存在或条件不通过，最后返回另一条
                    local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, fallbackSkillCfg, Vect1) -- 新增
                    local Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false)  -- 新增
                    if Bol1 == false then                                                                 -- 新增
                        Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true)     -- 新增
                    end                                                                                   -- 新增
                    return fallbackSkillCfg, Pos1                                                         -- 新增
                end                                                                                       -- 新增
            else
                for i = 1, skillList.Count do                                                             -- 原逻辑
                    local skillCfg = skillList[i - 1]                                                     -- 修改
                    if self._proxy:CheckNpcActionCondition(inNpcUUID, skillCfg.ActionID) then             -- 修改
                        local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillCfg, Vect1)     -- 修改
                        local Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false)
                        if Bol1 == false then
                            Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true)
                        end
                        return skillCfg, Pos1 -- 修改
                    end
                end
            end
        elseif isOutNpcInAir == true then                     --空中登场技矫正
            if actionType == ESwitchInActionType.PTCombo then --找超combo技能
                local ptComboStage = self._proxy:Haru2GetPTComboStage() + 1
                for i = 1, skillList.Count do
                    local skillCfg = skillList[i - 1]
                    if skillCfg.Phase == ptComboStage and self._proxy:CheckNpcActionCondition(inNpcUUID, skillCfg.ActionID) then
                        local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillCfg, Vect1)
                        local Bol1, Pos1 = self._proxy:FixAirPosByNpc(Vect1, Vect2, inNpcUUID, 1.5)               --限制高于x米才能放空中登场技
                        if Bol1 == false then
                            Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false)        --尝试选地面登场技但无边缘回退检测
                            if Bol1 == false then
                                Bol1, Pos1 = self._proxy:FixAirPosByNpc(Vect1, Vect2, inNpcUUID, 1000)            --取消限制高度直接原地释放空中登场技
                                if Bol1 == false then
                                    Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true) --尝试选地面登场技但无边缘回退检测
                                end
                            end
                        end
                        return skillCfg, Pos1
                    end
                end

                return nil
            end
            for i = 1, skillList.Count do --不是超combo
                if self._proxy:CheckNpcActionCondition(inNpcUUID, skillList[i - 1].ActionID) then
                    local Vect2 = self:FindInNpcPosition(inNpcUUID, outNpcUUID2, skillList[i - 1], Vect1)
                    print("这里空中矫正非超combo", Vect2)
                    local Bol1, Pos1 = self._proxy:FixAirPosByNpc(Vect1, Vect2, inNpcUUID, 1.5)               --限制高于x米才能放空中登场技
                    if Bol1 == false then
                        Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, false)        --尝试选地面登场技但无边缘回退检测
                        if Bol1 == false then
                            Bol1, Pos1 = self._proxy:FixAirPosByNpc(Vect1, Vect2, inNpcUUID, 1000)            --取消限制高度直接原地释放空中登场技
                            if Bol1 == false then
                                Bol1, Pos1 = self._proxy:FixGroundPosByNpc(Vect1, Vect2, inNpcUUID, 20, true) --尝试选地面登场技但无边缘回退检测
                            end
                        end
                    end
                    return skillList[i - 1], Pos1
                end
            end
        end
    end
end

--计算入场角色的登场技位置
function XHaru2FightControlCenter:FindInNpcPosition(InNpc, OutNpc, skillCfg, Vect1)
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
function XHaru2FightControlCenter:GetNearestEnemySearchTargetInRange(npcUUID, range)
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
function XHaru2FightControlCenter:UpdatePendingSwitchInAction()
    if self._pendingSwitchInNpcUUID == 0 then
        return
    end

    if not self._proxy:CheckNpc(self._pendingSwitchInNpcUUID) then
        self:ClearPendingSwitchInAction()
        return
    end

    ----测试找目标
    local canCast = self._proxy:CheckCanCastSkill(self._pendingSwitchInNpcUUID)
    -- print("[SwitchDebug] CheckCanCastSkill", self._pendingSwitchInNpcUUID, canCast)

    if not canCast then
        self._pendingSwitchInRetryCount = self._pendingSwitchInRetryCount + 1
        if self._pendingSwitchInRetryCount >= SWITCH_IN_ACTION_MAX_RETRY then
            self:ClearPendingSwitchInAction()
        end
        return
    end

    -------
    if not self._proxy:CheckCanCastSkill(self._pendingSwitchInNpcUUID) then
        self._pendingSwitchInRetryCount = self._pendingSwitchInRetryCount + 1

        if self._pendingSwitchInRetryCount >= SWITCH_IN_ACTION_MAX_RETRY then
            self:ClearPendingSwitchInAction()
        end
        return
    end

    --获取目标，朝目标放技能
    local lockTargetUid, npcid = self._proxy:GetLockTarget()
    local castSuccess = false
    -- if lockTargetUid ~= nil and lockTargetUid ~= 0 then
    --     XLog.Debug("成功放技能", self._pendingSwitchInNpcUUID, lockTargetUid, npcid, self._pendingSwitchInActionId,
    --         self._pendingSwitchInActionType, self._pendingSwitchInSkillType)
    --     castSuccess = self._proxy:CastActionToSearchTarget(self._pendingSwitchInNpcUUID,
    --         self._pendingSwitchInActionId,
    --         lockTargetUid)
    -- else
    --     print("换人技能放失败")
    --     castSuccess = self._proxy:CastAction(self._pendingSwitchInNpcUUID, self._pendingSwitchInActionId)
    -- end
    if self._pendingSwitchInActionType == ECharSwitchType.BreakCombo then -- 新增
        local pbSearchTargetId, pbTargetNpcUUID = self:GetValidHaru2PBStartLockTarget(self._pendingSwitchInNpcUUID) -- 新增
        if pbSearchTargetId ~= 0 and pbTargetNpcUUID ~= 0 then -- 新增
            lockTargetUid = pbSearchTargetId -- 新增
            npcid = pbTargetNpcUUID -- 新增
            print("[Haru2PB] 破韧追击使用启动技锁定目标", lockTargetUid, npcid) -- 新增
        else
            print("[Haru2PB] 破韧追击目标无效或超过20米，不释放追击技能") -- 新增
            self:ClearPendingSwitchInAction() -- 新增
            return -- 新增
        end
    end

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
            -- if ptComboStage == 4 then -- 新增：达到第4阶段后进入PT合击准备
            --     self:SetHaru2PTState(EHaru2PTState.TeamAtkPrepare, "PTCombo阶段数达到4") -- 新增
            -- end -- 新增
        end                                         -- 新增

        if self._pendingSwitchInSkillType == 3 then -- 新增：Type为3时推进破韧追击阶段
            self._proxy:Haru2IncreasePBQteStage()   -- 新增
            self._proxy:Haru2ResetPBQteCountDown()  -- kyz:重置破韧追击倒计时
        end

        local pbQteStage = self._proxy:Haru2GetPBQteStage() -- 新增：获取当前破韧追击阶段数
        if pbQteStage == self._proxy:Haru2GetConst():GetInt("PoiseBreakQteAtkMaxCount") then -- 新增：阶段数达到3，进入破韧合击准备
            if self:SetHaru2PBAtkState(EHaru2PBState.TeamAtkPrepare, "破韧追击阶段数达到MAX") then -- 新增
                self._proxy:Haru2ShowPBTeamAtkPanel()
            end
        end

        self:ClearPendingSwitchInAction()
    else
        self._pendingSwitchInRetryCount = self._pendingSwitchInRetryCount + 1
        if self._pendingSwitchInRetryCount >= SWITCH_IN_ACTION_MAX_RETRY then
            self:ClearPendingSwitchInAction()
        end
    end
end

--设置换人位置：只计算本次入场位置，真正设置位置交给 ExecSwitchChar 统一执行。
function XHaru2FightControlCenter:SetInNpcPosition(npcUUID, switchInSkillCfg)
    if switchInSkillCfg == nil or switchInSkillCfg.Angle == nil or switchInSkillCfg.Distance == nil then
        return nil
    end

    local lockTargetUid, targetNpcUUID = self._proxy:GetLockTarget()
    if lockTargetUid == nil or lockTargetUid == 0 or targetNpcUUID == nil or targetNpcUUID == 0 then
        return nil
    end

    if not self._proxy:CheckNpc(targetNpcUUID) then
        return nil
    end

    -- local targetPosition = self._proxy:GetNpcPosition(npcUUID2)
    --离场角色位置
    local targetPosition = self._proxy:GetNpcPosition(npcUUID)
    --目标怪物位置
    local NpcPosition1 = self._proxy:GetNpcPosition(targetNpcUUID)
    local angle1 = {
        x = 0,
        y = switchInSkillCfg.Angle,
        z = 0
    }
    if NpcPosition1.y > 1 then
        targetPosition.y = NpcPosition1.y
    else
        targetPosition.y = 0.1
    end
    return self._proxy:GetNpcOffsetPosition(targetNpcUUID, targetPosition, angle1, switchInSkillCfg.Distance),
        targetNpcUUID
end

function XHaru2FightControlCenter:ClearPendingSwitchInAction()
    self._pendingSwitchInNpcUUID = 0
    self._pendingSwitchInActionId = 0
    self._pendingSwitchInSkillType = 0  -- 新增
    self._pendingSwitchInActionType = 0 -- 新增
    self._pendingSwitchInRetryCount = 0
end

function XHaru2FightControlCenter:SwitchPlayerNpcByPos(pos)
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

function XHaru2FightControlCenter:SwitchCharByPos(pos, outState)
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

function XHaru2FightControlCenter:ChangeCharStayStateByPos(pos, state)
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

function XHaru2FightControlCenter:GetSwitchPosition(fallbackNpc)
    local npcUuid = self._proxy:GetLocalPlayerNpcId()
    if npcUuid ~= 0 and self._proxy:CheckNpc(npcUuid) then
        return self._proxy:GetNpcPosition(npcUuid)
    end

    if fallbackNpc ~= nil then
        return fallbackNpc.Position
    end

    return Vector3.zero
end

function XHaru2FightControlCenter:GetPlayerNpcByPos(pos)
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

function XHaru2FightControlCenter:GetSwitchTargetNpc(keyId)
    local controller = self:GetSwitchController()
    if controller == nil then
        return nil
    end

    return controller:FindSwitchTargetNpc(keyId)
end

--判断超qte
function XHaru2FightControlCenter:GetPortraitSwitchType()
    if self._proxy:Haru2GetSuperQteState() ~= EHaru2SuperQteState.End then
        return ECharSwitchType.SuperQTE
    end

    return ECharSwitchType.Normal
end

--破韧追击、超combo类型变换控制（开or关
function XHaru2FightControlCenter:GetActualSwitchType(defaultSwitchType)
    local ptState = self._proxy:Haru2GetPTState()           -- 新增：获取当前PT状态
    local ptStateValue = self:GetHaru2PTStateValue(ptState) -- 新增：兼容 SuperCombo:3 这种返回值

    if ptStateValue == 3 then                               -- 新增：PT连携阶段
        return ECharSwitchType.PTCombo                      -- 新增
    end                                                     -- 新增

    if ptStateValue == 4 then
        return ECharSwitchType.PTLink
    end

    local pbState = self._proxy:Haru2GetPBAtkState()
    -- local pbStateText = tostring(pbState)
    if pbState == 4 then                 -- 新增
        return ECharSwitchType.BreakLink -- 新增
    end

    if pbState == 3 then
        return ECharSwitchType.BreakCombo
    end
    return defaultSwitchType
end

function XHaru2FightControlCenter:GetSwitchController()
    local fight = XFightClient.FightInstance
    if fight == nil or fight.CurrentLevel == nil then
        return nil
    end

    return fight.CurrentLevel.CurrentController
end

function XHaru2FightControlCenter:IsNpcLoadCompleted(npc)
    return npc ~= nil and npc.RLNpc ~= nil and npc.RLNpc.LoadCompleted
end

function XHaru2FightControlCenter:IsSwitchTestKeyDown(index)
    if index == 4 then
        return Input.GetKeyDown(KeyCode.Alpha4) or Input.GetKeyDown(KeyCode.Keypad4)
    elseif index == 5 then
        return Input.GetKeyDown(KeyCode.Alpha5) or Input.GetKeyDown(KeyCode.Keypad5)
    elseif index == 6 then
        return Input.GetKeyDown(KeyCode.Alpha6) or Input.GetKeyDown(KeyCode.Keypad6)
    elseif index == 7 then
        return Input.GetKeyDown(KeyCode.Alpha7) or Input.GetKeyDown(KeyCode.Keypad7)
    elseif index == 8 then
        return Input.GetKeyDown(KeyCode.Alpha8) or Input.GetKeyDown(KeyCode.Keypad8)
    elseif index == 9 then
        return Input.GetKeyDown(KeyCode.Alpha9) or Input.GetKeyDown(KeyCode.Keypad9)
    end

    return false
end

function XHaru2FightControlCenter:IsSwitchCharStayKeyDown(index)
    return (Input.GetKey(KeyCode.LeftShift) or Input.GetKey(KeyCode.RightShift)) and self:IsSwitchTestKeyDown(index)
end

function XHaru2FightControlCenter:IsSwitchCharBackgroundKeyDown(index)
    return (Input.GetKey(KeyCode.LeftControl) or Input.GetKey(KeyCode.RightControl)) and self:IsSwitchTestKeyDown(index)
end

function XHaru2FightControlCenter:IsSwitchTestStayOutKeyDown(pos)
    if pos == 0 then
        return Input.GetKeyDown(KeyCode.B)
    elseif pos == 1 then
        return Input.GetKeyDown(KeyCode.N)
    elseif pos == 2 then
        return Input.GetKeyDown(KeyCode.M)
    end

    return false
end

--region Haru2 PT启动处理
--==================== Haru2 PT启动处理 开始 ====================
-- 作用 PT能量满后由C#进入Prepare并显示大PT按钮；按钮系统释放带PowerTimeBoost Tag的PT启动技。
-- 作用 Lua监听启动技Tag和帧事件，推进SuperCombo、打开PT面板、显示评分、通知C#启动PT倒计时。
-- 注意 本区域不主动CastAction，不处理PT合击/段数/换人/技能组替换。

local PT_COMBO_PANEL_EVENT = "Haru2PowerTimeComboAtkUiEffect"
local PT_COUNT_DOWN_EVENT = "Haru2PowerTimeCountDown"
local PT_END_EVENT = "Haru2PowerTimeEnd"
local PT_RANK_PANEL_EVENT = "Haru2PowerTimeRankPanelShow"
local PT_START_SKILL_FEATURE_TAG = EGameplayTag.Skill_Haru2_Type_PowerTimeBoost

function XHaru2FightControlCenter:InitHaru2PowerTimeState()
    self._ptStartSkillTriggered = false
    self._ptStartSkillLauncherUUID = 0
    self._ptKeyframeEventRegistered = {}
    self._ptStartLockSearchTargetId = 0 -- 新增：PT启动技锁定目标SearchTargetId
    self._ptStartLockNpcUUID = 0
end

function XHaru2FightControlCenter:TryOpenPtByPtStartSkill(launcherNpcUUID, targetNpcUUID, skillId, tags)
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

    -- local lockTargetUid, lockNpcUUID = self._proxy:GetLockTarget() -- 新增
    -- if lockTargetUid ~= nil and lockTargetUid ~= 0 and lockNpcUUID ~= nil and lockNpcUUID ~= 0 and self._proxy:CheckNpc(lockNpcUUID) then -- 新增
    --     self._ptStartLockSearchTargetId = lockTargetUid -- 新增
    --     self._ptStartLockNpcUUID = lockNpcUUID -- 新增
    --     print("[Haru2PT] 记录PT启动技锁定目标", lockTargetUid, lockNpcUUID) -- 新增
    -- else
    --     self._ptStartLockSearchTargetId = 0 -- 新增
    --     self._ptStartLockNpcUUID = 0 -- 新增
    --     print("[Haru2PT] PT启动技时没有有效锁定目标") -- 新增
    -- end

    --print("[Haru2PT] PT启动技Tag命中:", "释放者:", launcherNpcUUID, "目标:", targetNpcUUID, "技能:", skillId, "原始状态:", curState, "归一化状态:", curStateValue)
    if not self:SetHaru2PTState(EHaru2PTState.SuperCombo, "PT启动技Tag命中") then
        self:ClearHaru2PTStartSkillState()
        return false
    end

    -- PT启动成功后，只记录启动技上下文并注册帧事件；PT合击可用性不在这里维护。
    self._ptStartSkillTriggered = true
    self._ptStartSkillLauncherUUID = launcherNpcUUID
    self:RegisterHaru2PTKeyframeEventByPlayers()
    return true
end

function XHaru2FightControlCenter:TrySetUiPanelByPtState(launcher, eventName, skillActionId, keyFrameId, skillId)
    if self:TryHandlePtStartKeyframeEvent(launcher, eventName, skillActionId, keyFrameId, skillId) then
        return true
    end

    if self:TryHandlePtEndKeyframeEvent(launcher, eventName, skillActionId, keyFrameId, skillId) then
        return true
    end

    return false
end

function XHaru2FightControlCenter:TryHandlePtStartKeyframeEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if not self._ptStartSkillTriggered then
        if self:IsHaru2PTStartKeyframeEvent(eventName) then
            print("[Haru2PT] 忽略PT帧事件: 尚未确认PT启动技Tag",
                eventName, launcher, skillActionId, keyFrameId, skillId)
        end
        return false
    end

    if launcher ~= self._ptStartSkillLauncherUUID then
        if self:IsHaru2PTStartKeyframeEvent(eventName) then
            print("[Haru2PT] 忽略PT帧事件: 释放者不匹配",
                "收到释放者:", launcher, "期望释放者:", self._ptStartSkillLauncherUUID,
                "事件:", eventName, "技能Action:", skillActionId, "技能Id:", skillId)
        end
        return false
    end

    if eventName == PT_COMBO_PANEL_EVENT then
        print("[Haru2PT] 收到PT超Combo面板帧事件:", eventName, launcher, skillActionId, keyFrameId, skillId)
        self._proxy:Haru2ShowPTQtePanel()
        return true
    end

    if eventName == PT_RANK_PANEL_EVENT then
        print("[Haru2PT] 收到PT评分面板帧事件:", eventName, launcher, skillActionId, keyFrameId, skillId)
        self._proxy:Haru2ShowPTRank()
        return true
    end

    if eventName == PT_COUNT_DOWN_EVENT then
        print("[Haru2PT] 收到PT倒计时帧事件:", eventName, launcher, skillActionId, keyFrameId, skillId)
        self._proxy:Haru2StartPtCountDown()
        return true
    end

    return false
end

function XHaru2FightControlCenter:TryHandlePtEndKeyframeEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    if eventName ~= PT_END_EVENT then
        return false
    end

    local curState = self._proxy:Haru2GetPTState()
    local curStateValue = self:GetHaru2PTStateValue(curState)
    if not self:IsHaru2PTActiveState(curState) then
        print("[Haru2PT] 忽略PT结束帧事件: 当前PT状态非活动态",
            "释放者:", launcher, "事件:", eventName, "技能Action:", skillActionId, "技能Id:", skillId,
            "原始状态:", curState, "归一化状态:", curStateValue)
        return false
    end

    local result = self:SetHaru2PTState(EHaru2PTState.End, "PT结束帧事件 Haru2PowerTimeEnd")
    if result then
        self:ClearHaru2PTStartSkillState()
    end

    return true
end

function XHaru2FightControlCenter:TryPostPtRankChangeEventToLevel(oldRank, newState)
    if self._level == nil or self._level.Haru2OnPTRankChangeAfter == nil then
        return
    end

    self._level:Haru2OnPTRankChangeAfter(oldRank, newState)
end

function XHaru2FightControlCenter:SetHaru2PTState(nextState, reason)
    local prevState = self._proxy:Haru2GetPTState()
    local result = self._proxy:Haru2SetPTState(nextState)
    local curState = self._proxy:Haru2GetPTState()
    print("[Haru2PT] PT状态切换:", reason,
        "旧状态:", prevState, "旧状态归一化:", self:GetHaru2PTStateValue(prevState),
        "目标状态:", nextState, "结果:", result,
        "当前状态:", curState, "当前状态归一化:", self:GetHaru2PTStateValue(curState))
    return result
end

function XHaru2FightControlCenter:GetHaru2PTStateValue(state)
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

function XHaru2FightControlCenter:IsHaru2PTActiveState(state)
    local stateValue = self:GetHaru2PTStateValue(state)
    return stateValue == EHaru2PTState.SuperCombo or
        stateValue == EHaru2PTState.TeamAtkPrepare or
        stateValue == EHaru2PTState.TeamAtkExec or
        stateValue == EHaru2PTState.FullChain
end

function XHaru2FightControlCenter:IsHaru2PTStartKeyframeEvent(eventName)
    return eventName == PT_COMBO_PANEL_EVENT or
        eventName == PT_RANK_PANEL_EVENT or
        eventName == PT_COUNT_DOWN_EVENT
end

function XHaru2FightControlCenter:IsHaru2PTKeyframeEvent(eventName)
    return self:IsHaru2PTStartKeyframeEvent(eventName) or eventName == PT_END_EVENT
end

function XHaru2FightControlCenter:IsHaru2PTStartSkillTag(tags, launcherNpcUUID, skillId)
    --local tagsCount = tags ~= nil and tags.Count or -1
    if tags == nil or tags.Count == nil then
        --print("[Haru2PT] 忽略PT启动技Tag判断: 技能启动事件未携带有效Tags","释放者:", launcherNpcUUID, "技能:", skillId, "Tags数量:", tagsCount)
        return false
    end

    return GameplayTag.CSMatchAnyTag(tags, { PT_START_SKILL_FEATURE_TAG })
end

function XHaru2FightControlCenter:ClearHaru2PTStartSkillState()
    self._ptStartSkillTriggered = false
    self._ptStartSkillLauncherUUID = 0
    self._ptStartLockSearchTargetId = 0 -- 新增：PT启动技锁定目标SearchTargetId
    self._ptStartLockNpcUUID = 0
end

function XHaru2FightControlCenter:GetHaru2PTStartLockTarget()                                     -- 新增
    return self._ptStartLockSearchTargetId, self._ptStartLockNpcUUID                              -- 新增
end                                                                                               -- 新增

function XHaru2FightControlCenter:GetValidHaru2PTStartLockTarget(casterNpcUUID)                   -- 新增
    local searchTargetId, targetNpcUUID = self:GetHaru2PTStartLockTarget()                        -- 新增

    if searchTargetId == nil or searchTargetId == 0 then                                          -- 新增
        return 0, 0                                                                               -- 新增
    end                                                                                           -- 新增

    if targetNpcUUID == nil or targetNpcUUID == 0 then                                            -- 新增
        return 0, 0                                                                               -- 新增
    end                                                                                           -- 新增

    if not self._proxy:CheckNpc(targetNpcUUID) then                                               -- 新增
        return 0, 0                                                                               -- 新增
    end                                                                                           -- 新增

    if casterNpcUUID == nil or casterNpcUUID == 0 or not self._proxy:CheckNpc(casterNpcUUID) then -- 新增
        return 0, 0                                                                               -- 新增
    end                                                                                           -- 新增

    if not self._proxy:CheckNpcDistance(casterNpcUUID, targetNpcUUID, 20) then                    -- 新增
        return 0, 0                                                                               -- 新增
    end                                                                                           -- 新增

    return searchTargetId, targetNpcUUID                                                          -- 新增
end                                                                                               --

function XHaru2FightControlCenter:RegisterHaru2PTKeyframeEventByPlayers()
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

--region Haru2破韧追击接入
--==================== Haru2破韧攻击启动处理 开始 ====================
-- 作用 C#维护目标机会并统一进入Prepare；Lua处理追击及全局列表清空后的退出。
-- 作用 Lua监听启动技Tag和帧事件，推进QTE、打开QTE面板、启动倒计时。
-- 注意 本区域不直接控制 Haru2BreakPursuitStartSkill 按钮，不处理完整追击/合击流程。

local PB_QTE_UI_EVENT = "Haru2PoiseBreakQteAtkUiEffect"
local PB_QTE_COUNT_DOWN_EVENT = "Haru2PoiseBreakQteAtkCountDown"
local PB_SKILL_UI_ENABLE_EVENT = "EnablePBSkillUISignal"
local PB_RECOVER_TARGET_EVENT = "Haru2PoiseBreakRecoverTarget"
local PB_UNLOCK_EVENT = "Haru2PoiseBreakUnlock"
local PB_START_SKILL_FEATURE_TAG = EGameplayTag.Skill_Haru2_Type_PoiseBreakBoost
local PB_START_END_SKILL_FEATURE_TAG = EGameplayTag.Skill_Haru2_Type_PoiseBreakBoostEnd
local PB_START_SKILL_TAGS = { PB_START_SKILL_FEATURE_TAG }
local PB_START_END_SKILL_TAGS = { PB_START_END_SKILL_FEATURE_TAG }
local PB_SKILL_PANEL_OPERATION_KEYS = {
    ENpcOperationKey.Attack,
    ENpcOperationKey.Dodge,
    ENpcOperationKey.Ball1,
    ENpcOperationKey.Ball2,
    ENpcOperationKey.Ball3,
    ENpcOperationKey.Ball4,
    ENpcOperationKey.Focus,
    ENpcOperationKey.ExSkill,
}

function XHaru2FightControlCenter:InitHaru2PoiseBreakPursuitState()
    self._pbKeyframeEventRegistered = {}
    self._pbStartSkillTriggered = false
    self._pbStartSkillLauncherUUID = 0
    self._pbDirectEndPendingSkillId = 0
    self._pbRecoverBrokenEvents = false
    self._pbRecoveryLockOwners = {}
    self._pbRecoveryLockNpcMap = {}
    self._pbDirectEndRecoveryActions = {}
    self._pbSkillPanelControlNpcUUID = 0
    self._pbSkillPanelDisabledNpcUUIDMap = {}
    self._pbStartLockSearchTargetId = 0 -- 破韧启动技释放时记录的锁定SearchTargetId，供后续追击/合击选目标使用。
    self._pbStartLockNpcUUID = 0        -- 破韧启动技释放时记录的锁定NpcUUID，供后续追击/合击校验目标使用。
end

---@param eventType EWorldEvent
---@param eventArgs table
---@return boolean
function XHaru2FightControlCenter:HandleHaru2PoiseBreakEvent(eventType, eventArgs)
    if eventType == EWorldEvent.Haru2PBAtkTargetListEmptyAfter then
        return self:Haru2OnPBAtkTargetListEmptyAfter()
    elseif eventType == EWorldEvent.NpcCastActionAfter then
        -- 以实际动作成功提交为准，此时已具备真实NPC与部位目标。
        return self:OnHaru2PBStartSkillBegin(eventArgs.LauncherId, eventArgs.TargetId,
            eventArgs.SkillId, eventArgs.Tags, eventArgs.SearchTargetId, eventArgs.SkillActionId)
    elseif eventType == EWorldEvent.NpcExitAction then
        return self:OnHaru2PBRecoveryActionExit(eventArgs.LauncherId, eventArgs.SkillActionId)
    elseif eventType == EWorldEvent.LevelDestroyNpc then
        return self:OnHaru2PBRecoveryNpcDestroyed(eventArgs.NpcId)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent and
        eventArgs.EventName == PB_RECOVER_TARGET_EVENT then
        return self:OnHaru2PBRecoverTargetKeyframe(eventArgs.LauncherUUID, eventArgs.SkillActionId,
            eventArgs.SkillActionCastId, eventArgs.SkillId)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent and
        eventArgs.EventName == PB_UNLOCK_EVENT then
        return self:OnHaru2PBUnlockKeyframe(eventArgs.LauncherUUID, eventArgs.SkillActionId,
            eventArgs.SkillActionCastId, eventArgs.SkillId)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent or
        eventType == EWorldEvent.NpcSkillActionKeyframeSendUIEvent then
        return self:OnHaru2PBStartSkillKeyframe(eventArgs.LauncherUUID, eventArgs.EventName,
            eventArgs.SkillActionId, eventArgs.KeyframeId, eventArgs.SkillId)
    elseif eventType == EWorldEvent.BreakPursuitCountDownFinish then
        return self:OnHaru2BreakPursuitCountDownFinish(eventArgs.PlayerUUID, eventArgs.State)
    elseif eventType == EWorldEvent.BreakPursuitStateChanged then
        return self:OnHaru2BreakPursuitStateChanged(eventArgs.PlayerUUID, eventArgs.PrevState, eventArgs.NextState)
    end

    return false
end

---@param rawState number|EHaru2PBState
---@return number|EHaru2PBState
function XHaru2FightControlCenter:GetHaru2PBAtkStateValue(rawState)
    if type(rawState) == "number" then
        return rawState
    end

    local stateText = tostring(rawState)
    local valueText = string.match(stateText, ":%s*(%d+)") or string.match(stateText, "^(%d+)$")
    return tonumber(valueText) or rawState
end

---同步破韧 QTE 技能面板及其对应按键的可用状态。
---@param npcUUID integer
---@param enabled boolean
function XHaru2FightControlCenter:SetHaru2PBSkillPanelEnabled(npcUUID, enabled)
    self._proxy:SetNpcUiState(EFightUiType.Haru2Control, npcUUID, enabled and 1 or 3)
    for _, operationKey in ipairs(PB_SKILL_PANEL_OPERATION_KEYS) do
        self._proxy:SetNpcButtonOpEnabled(operationKey, npcUUID, enabled)
    end
end

---@param npcUUID integer
function XHaru2FightControlCenter:DisableHaru2PBSkillPanel(npcUUID)
    if npcUUID == nil or npcUUID == 0 then
        return
    end

    self._pbSkillPanelDisabledNpcUUIDMap[npcUUID] = true
    self:SetHaru2PBSkillPanelEnabled(npcUUID, false)
end

function XHaru2FightControlCenter:EnableHaru2PBSkillPanel()
    for npcUUID in pairs(self._pbSkillPanelDisabledNpcUUIDMap) do
        self:SetHaru2PBSkillPanelEnabled(npcUUID, true)
    end

    for npcUUID in pairs(self._pbSkillPanelDisabledNpcUUIDMap) do
        self._pbSkillPanelDisabledNpcUUIDMap[npcUUID] = nil
    end
    self._pbSkillPanelControlNpcUUID = 0
end

-- 每个持有者保存开始时的怪物快照；QTE和启动动作共享计数，最后一个持有者退出才解锁。
local PB_RECOVERY_LOCK_BUFF = 1000522
local PB_QTE_RECOVERY_OWNER = "Qte"

---@param owner string|table
function XHaru2FightControlCenter:AcquireHaru2PBRecoveryLock(owner)
    if self._pbRecoveryLockOwners[owner] ~= nil then
        return
    end
    local targets = {}
    self._pbRecoveryLockOwners[owner] = targets
    for _, npcUUID in pairs(self._proxy:GetNpcList()) do
        if npcUUID and npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) and not self._proxy:IsNpcDead(npcUUID) then
            local npcKind = self._proxy:GetNpcKind(npcUUID)
            if (npcKind == ENpcKind.NormalMonster or npcKind == ENpcKind.EliteMonster or
                npcKind == ENpcKind.BossMonster) and not targets[npcUUID] then
                local lock = self._pbRecoveryLockNpcMap[npcUUID]
                if lock == nil then
                    local ownsBuff = not self._proxy:CheckBuffByKind(npcUUID, PB_RECOVERY_LOCK_BUFF)
                    if ownsBuff then
                        self._proxy:AddBuff(npcUUID, PB_RECOVERY_LOCK_BUFF)
                    end
                    -- 添加失败时不登记所有权，避免以后误删外部效果。
                    lock = { Count = 0, OwnsBuff = ownsBuff and
                        self._proxy:CheckBuffByKind(npcUUID, PB_RECOVERY_LOCK_BUFF) }
                    self._pbRecoveryLockNpcMap[npcUUID] = lock
                end
                lock.Count = lock.Count + 1
                targets[npcUUID] = true
            end
        end
    end
end

---@param owner string|table
function XHaru2FightControlCenter:ReleaseHaru2PBRecoveryLock(owner)
    local targets = self._pbRecoveryLockOwners[owner]
    if targets == nil then
        return
    end
    self._pbRecoveryLockOwners[owner] = nil
    for npcUUID in pairs(targets) do
        local lock = self._pbRecoveryLockNpcMap[npcUUID]
        lock.Count = lock.Count - 1
        if lock.Count == 0 then
            self._pbRecoveryLockNpcMap[npcUUID] = nil
            if lock.OwnsBuff and self._proxy:CheckNpc(npcUUID) then
                self._proxy:RemoveBuff(npcUUID, PB_RECOVERY_LOCK_BUFF)
            end
        end
    end
end

---带PoiseBreakBoostEnd TAG的动作已经提交；暂停到解锁帧事件，动作提前退出则兜底解锁。
---@param launcherNpcUUID integer
---@param skillActionId integer
---@param skillId integer
---@param targetNpcUUID integer
function XHaru2FightControlCenter:BeginHaru2PBRecoveryAction(launcherNpcUUID, skillActionId, skillId, targetNpcUUID)
    if skillActionId == nil or skillActionId == 0 or not self._proxy:CheckNpc(launcherNpcUUID) or
        self._proxy:IsNpcDead(launcherNpcUUID) or not self._proxy:CheckNpcCurrentAction(launcherNpcUUID, skillActionId) then
        if IsDebug then
            XLog.Debug("[Haru2PB] 无法记录启动动作，跳过动作期间的自然韧性恢复暂停:", launcherNpcUUID, skillActionId)
        end
        return
    end
    local castId = self._proxy:GetNpcSkillActionCastId(launcherNpcUUID)
    if castId < 0 then
        return
    end
    local previous = self._pbDirectEndRecoveryActions[launcherNpcUUID]
    if previous ~= nil and previous.ActionId == skillActionId and previous.CastId == castId then
        return
    end
    local action = { LauncherId = launcherNpcUUID, ActionId = skillActionId, CastId = castId,
        SkillId = skillId, TargetId = targetNpcUUID }
    self._pbDirectEndRecoveryActions[launcherNpcUUID] = action
    self:AcquireHaru2PBRecoveryLock(action)
    if previous ~= nil then
        self:ReleaseHaru2PBRecoveryLock(previous)
    end
end

---缓存现有C#泛型事件接口；必须使用具体事件类型，才能通知C#的PB目标记录监听者。
function XHaru2FightControlCenter:PrepareHaru2PBRecoverBrokenEvents()
    if self._pbRecoverBrokenEvents then
        return
    end
    local cs = CS.StatusSyncFight
    local createEvent = xlua.get_generic_method(cs.XFight, "CreateWorldEventArgs")
    local dispatchEvent = xlua.get_generic_method(cs.XWorldEventManager, "DispatchEvent")
    self._pbRecoverBrokenEvents = {
        CreateBefore = createEvent(cs.XNpcRecoverBrokenBeforeEventArgs),
        DispatchBefore = dispatchEvent(cs.XNpcRecoverBrokenBeforeEventArgs),
        CreateAfter = createEvent(cs.XNpcRecoverBrokenAfterEventArgs),
        DispatchAfter = dispatchEvent(cs.XNpcRecoverBrokenAfterEventArgs),
    }
end

---主动回满同时完成Broken退出，不等待受自然恢复锁限制的下一次UpdateBroken。
---@param targetNpcUUID integer
---@return boolean
function XHaru2FightControlCenter:RecoverHaru2PBActionTarget(targetNpcUUID)
    if targetNpcUUID == nil or targetNpcUUID == 0 or not self._proxy:CheckNpc(targetNpcUUID) or
        self._proxy:IsNpcDead(targetNpcUUID) then
        return false
    end
    local level = self._proxy.Level
    local npc = level ~= nil and level:GetActor(targetNpcUUID) or nil
    if npc == nil or npc.ResilienceComponent == nil then
        return false
    end
    local gauge = npc.ResilienceComponent.BreakGauge
    if gauge == nil then
        return false
    end
    -- 在添加回满Buff前确认通知接口可用，避免接口失败后留下满韧性但仍Broken的目标。
    if gauge.IsBrokenState then
        self:PrepareHaru2PBRecoverBrokenEvents()
    end
    self._proxy:AddBuff(targetNpcUUID, 1000475)
    local attrib = npc.AttribComponent
    local function isFullAndAlive()
        return self._proxy:CheckNpc(targetNpcUUID) and not self._proxy:IsNpcDead(targetNpcUUID) and
            level:GetActor(targetNpcUUID) == npc and
            attrib:GetEnergyValue(CS.StatusSyncFight.ENpcEnergy.BreakGauge) ==
                attrib:GetAttribMaxValue(CS.StatusSyncFight.ENpcAttrib.BreakGauge)
    end
    if not isFullAndAlive() then
        return false
    end
    if not gauge.IsBrokenState then
        return true
    end
    local events = self._pbRecoverBrokenEvents
    local function notify(createEvent, dispatchEvent)
        local args = createEvent(npc.Fight)
        args.Target = npc
        local ok, err = pcall(dispatchEvent, npc.Fight.WorldEventManager, args)
        args:Dispose()
        -- 通知监听者异常不能阻止满韧性目标退出Broken；后续状态同步和恢复后通知仍需执行。
        if not ok then
            XLog.Error("[Haru2PB] 目标韧性恢复通知异常，继续完成状态恢复:", targetNpcUUID, err)
        end
    end
    -- 与UpdateBroken的满值分支一致：恢复前通知、复查满值、切状态并同步、恢复后通知。
    notify(events.CreateBefore, events.DispatchBefore)
    if not isFullAndAlive() then
        return false
    end
    if gauge.IsBrokenState then
        gauge:EnterState(CS.StatusSyncFight.ENpcBreakState.Break)
        notify(events.CreateAfter, events.DispatchAfter)
    end
    return true
end

---按提交时的动作实例取记录；不依赖当前控制角色或PB状态，记录保留到动作退出。
---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return table|nil
function XHaru2FightControlCenter:GetHaru2PBRecoveryAction(launcherNpcUUID, skillActionId, castId, skillId)
    local action = self._pbDirectEndRecoveryActions[launcherNpcUUID]
    if action == nil or action.ActionId ~= skillActionId or action.CastId ~= castId or
        action.SkillId ~= skillId or not self._proxy:CheckNpc(launcherNpcUUID) or
        self._proxy:IsNpcDead(launcherNpcUUID) or
        not self._proxy:CheckNpcCurrentAction(launcherNpcUUID, action.ActionId) or
        self._proxy:GetNpcSkillActionCastId(launcherNpcUUID) ~= action.CastId then
        return nil
    end
    return action
end

---仅普通SendEvent可触发；恢复提交时选定的目标，不解除本次动作的自然恢复锁。
---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return boolean
function XHaru2FightControlCenter:OnHaru2PBRecoverTargetKeyframe(launcherNpcUUID, skillActionId, castId, skillId)
    local action = self:GetHaru2PBRecoveryAction(launcherNpcUUID, skillActionId, castId, skillId)
    if action == nil or action.RecoveryTriggered then
        return false
    end
    -- 先标记防重复或嵌套通知；保留记录供独立解锁事件使用。
    action.RecoveryTriggered = true
    local recovered = self:RecoverHaru2PBActionTarget(action.TargetId)
    if recovered then
        if IsDebug then
            XLog.Debug("[Haru2PB] 恢复帧事件已回满目标并退出Broken:", action.TargetId, skillId)
        end
    else
        if IsDebug then
            XLog.Debug("[Haru2PB] 恢复帧事件目标失效或未回满，跳过目标恢复:", action.TargetId, skillId)
        end
    end
    return true
end

---仅普通SendEvent可触发；只释放本次动作持有的恢复锁，不回满任何目标。
---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return boolean
function XHaru2FightControlCenter:OnHaru2PBUnlockKeyframe(launcherNpcUUID, skillActionId, castId, skillId)
    local action = self:GetHaru2PBRecoveryAction(launcherNpcUUID, skillActionId, castId, skillId)
    if action == nil or action.Unlocked then
        return false
    end
    -- 解锁后仍保留目标和动作记录，允许稍后的独立恢复事件生效。
    action.Unlocked = true
    self:ReleaseHaru2PBRecoveryLock(action)
    if IsDebug then
        XLog.Debug("[Haru2PB] 解锁帧事件已释放本次动作恢复锁:", launcherNpcUUID, skillActionId)
    end
    return true
end

---@param launcherNpcUUID integer
---@param skillActionId integer
---@return boolean
function XHaru2FightControlCenter:OnHaru2PBRecoveryActionExit(launcherNpcUUID, skillActionId)
    local action = self._pbDirectEndRecoveryActions[launcherNpcUUID]
    if action == nil or action.ActionId ~= skillActionId then
        return false
    end
    -- C#正常退出事件在清空当前动作后发送；仍播放本次动作时属于旧通知，不解锁。
    if self._proxy:CheckNpc(launcherNpcUUID) and
        self._proxy:CheckNpcCurrentAction(launcherNpcUUID, action.ActionId) and
        self._proxy:GetNpcSkillActionCastId(launcherNpcUUID) == action.CastId then
        return false
    end
    self._pbDirectEndRecoveryActions[launcherNpcUUID] = nil
    self:ReleaseHaru2PBRecoveryLock(action)
    return true
end

function XHaru2FightControlCenter:UpdateHaru2PBRecoveryActions()
    for launcherNpcUUID, action in pairs(self._pbDirectEndRecoveryActions) do
        if not self._proxy:CheckNpc(launcherNpcUUID) or self._proxy:IsNpcDead(launcherNpcUUID) or
            not self._proxy:CheckNpcCurrentAction(launcherNpcUUID, action.ActionId) or
            self._proxy:GetNpcSkillActionCastId(launcherNpcUUID) ~= action.CastId then
            self._pbDirectEndRecoveryActions[launcherNpcUUID] = nil
            self:ReleaseHaru2PBRecoveryLock(action)
        end
    end
end

---销毁事件直接按记录UUID处理；整关退出时怪物Buff由实体销毁清除，无需外部Terminate接线。
---@param npcUUID integer
---@return boolean
function XHaru2FightControlCenter:OnHaru2PBRecoveryNpcDestroyed(npcUUID)
    local handled = false
    local action = self._pbDirectEndRecoveryActions[npcUUID]
    if action ~= nil then
        self._pbDirectEndRecoveryActions[npcUUID] = nil
        self:ReleaseHaru2PBRecoveryLock(action)
        handled = true
    end
    -- 怪物已经销毁，不能再调用Buff接口；同时移除各快照中的UUID，避免保留失效计数。
    if self._pbRecoveryLockNpcMap[npcUUID] ~= nil then
        self._pbRecoveryLockNpcMap[npcUUID] = nil
        for _, targets in pairs(self._pbRecoveryLockOwners) do
            targets[npcUUID] = nil
        end
        handled = true
    end
    return handled
end

---@param playerUUID integer
---@param prevState number|EHaru2PBState
---@param nextState number|EHaru2PBState
---@return boolean
function XHaru2FightControlCenter:OnHaru2BreakPursuitStateChanged(playerUUID, prevState, nextState)
    local controller = self:GetSwitchController()
    if controller == nil or controller.Player.UUID ~= playerUUID then
        return false
    end
    local prevStateValue = self:GetHaru2PBAtkStateValue(prevState)
    local nextStateValue = self:GetHaru2PBAtkStateValue(nextState)
    if nextStateValue == EHaru2PBState.Prepare then
        self:RegisterHaru2PBKeyframeEventByPlayers()
    end
    local isEnterPursuit = nextStateValue == EHaru2PBState.Qte and prevStateValue ~= EHaru2PBState.Qte
    local isExitPursuit = nextStateValue == EHaru2PBState.End and
        (prevStateValue == EHaru2PBState.Qte or prevStateValue == EHaru2PBState.TeamAtkPrepare or
        prevStateValue == EHaru2PBState.TeamAtkExec)

    if isEnterPursuit then
        self:AcquireHaru2PBRecoveryLock(PB_QTE_RECOVERY_OWNER)
        local controlNpcUUID = self._proxy:GetLocalPlayerNpcId()
        if controlNpcUUID ~= nil and controlNpcUUID ~= 0 then
            self._pbSkillPanelControlNpcUUID = controlNpcUUID
            self:DisableHaru2PBSkillPanel(controlNpcUUID)
        end
    elseif isExitPursuit then
        self:ReleaseHaru2PBRecoveryLock(PB_QTE_RECOVERY_OWNER)
        self:EnableHaru2PBSkillPanel()
    end

    if isExitPursuit then
        for _, npcUUID in pairs(self._proxy:GetNpcList()) do
            if npcUUID and npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) and not self._proxy:IsNpcDead(npcUUID) then
                local npcKind = self._proxy:GetNpcKind(npcUUID)
                if npcKind == ENpcKind.NormalMonster or npcKind == ENpcKind.EliteMonster or
                    npcKind == ENpcKind.BossMonster then
                    self._proxy:AddBuff(npcUUID, 1000475)
                end
            end
        end
    end

    -- 从Prepare直接结束时只清除PB目标记录；动作恢复锁由解锁帧事件释放，提前退出则兜底解锁。
    if nextStateValue == EHaru2PBState.End then
        self:ClearHaru2PBTarget()
    end

    return true
end

---@param stateValue number
---@return boolean
function XHaru2FightControlCenter:IsHaru2PBAtkTargetListEmptyExitState(stateValue)
    return stateValue == EHaru2PBState.Prepare or
        stateValue == EHaru2PBState.Qte or
        stateValue == EHaru2PBState.TeamAtkPrepare
end

---@return boolean
function XHaru2FightControlCenter:Haru2OnPBAtkTargetListEmptyAfter()
    local curState = self._proxy:Haru2GetPBAtkState()
    local curStateValue = self:GetHaru2PBAtkStateValue(curState)
    if IsDebug then
        XLog.Debug("[Haru2PB] 收到可破韧追击目标列表清空通知:", "当前状态:", curState, "状态值:", curStateValue)
    end
    if self:IsHaru2PBAtkTargetListEmptyExitState(curStateValue) then
        -- 目标列表已经清空时，尚未进入合击执行的破韧流程需要直接结束，避免继续播放无目标的QTE/追击链路。
        self:ClearHaru2PBTarget()
        self:SetHaru2PBAtkState(EHaru2PBState.End, "可破韧追击目标列表清空")
    else
        self:ClearHaru2PBTarget()
        if IsDebug then
            XLog.Debug("[Haru2PB] 可破韧追击目标列表清空，但当前状态不由清空事件中断:", curState, curStateValue)
        end
    end

    return true
end

---@return integer
function XHaru2FightControlCenter:GetHaru2TeamAliveCount()
    local controller = self:GetSwitchController()
    if controller == nil or controller.AllPlayerNpcs == nil then
        return 0
    end

    local aliveCount = 0
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        local npcUUID = npc ~= nil and npc.UUID or 0
        if npcUUID ~= 0 and not self._proxy:IsNpcDead(npcUUID) then
            aliveCount = aliveCount + 1
        end
    end
    enumerator:Dispose()

    return aliveCount
end

--- 仅记录在Prepare发起的直结束技能；C#先切End再发动作提交事件。
---@param launcherNpcUUID integer
---@param skillId integer
---@param tags CS.System.Collections.Generic.IReadOnlyList<integer>|nil
function XHaru2FightControlCenter:OnHaru2PBStartSkillBefore(launcherNpcUUID, skillId, tags)
    if launcherNpcUUID ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    self._pbDirectEndPendingSkillId = 0
    if self:GetHaru2PBAtkStateValue(self._proxy:Haru2GetPBAtkState()) == EHaru2PBState.Prepare and
        tags ~= nil and GameplayTag.CSMatchAnyTag(tags, PB_START_END_SKILL_TAGS) then
        self._pbDirectEndPendingSkillId = skillId
    end
end

---@param launcherNpcUUID integer
---@param targetNpcUUID integer
---@param skillId integer
---@param tags CS.System.Collections.Generic.IReadOnlyList<integer>|nil
---@param searchTargetId integer
---@param skillActionId integer
---@return boolean
function XHaru2FightControlCenter:OnHaru2PBStartSkillBegin(launcherNpcUUID, targetNpcUUID, skillId, tags, searchTargetId, skillActionId)
    if launcherNpcUUID ~= self._proxy:GetLocalPlayerNpcId() then
        return false
    end
    -- C#在动作真正开始后已将Prepare切到End；此处只暂停并记录目标，回满由恢复帧事件触发。
    if tags ~= nil and GameplayTag.CSMatchAnyTag(tags, PB_START_END_SKILL_TAGS) then
        local isCommittedDirectEnd = self._pbDirectEndPendingSkillId == skillId and
            self:GetHaru2PBAtkStateValue(self._proxy:Haru2GetPBAtkState()) == EHaru2PBState.End
        self._pbDirectEndPendingSkillId = 0
        if not isCommittedDirectEnd then
            return true
        end
        local recoveryTargetId = targetNpcUUID
        if targetNpcUUID == nil or targetNpcUUID == 0 or searchTargetId == nil or searchTargetId == 0 or
            not self._proxy:CheckNpc(targetNpcUUID) or self._proxy:IsNpcDead(targetNpcUUID) then
            if IsDebug then
                XLog.Debug("[Haru2PB] 直结束技能已提交，但目标无效，跳过定向韧性恢复:", targetNpcUUID, searchTargetId, skillId)
            end
            recoveryTargetId = 0
        else
            local npcKind = self._proxy:GetNpcKind(targetNpcUUID)
            if npcKind ~= ENpcKind.NormalMonster and npcKind ~= ENpcKind.EliteMonster and
                npcKind ~= ENpcKind.BossMonster then
                if IsDebug then
                    XLog.Debug("[Haru2PB] 直结束技能目标不是怪物，跳过韧性恢复:", targetNpcUUID, npcKind, skillId)
                end
                recoveryTargetId = 0
            end
        end
        self:BeginHaru2PBRecoveryAction(launcherNpcUUID, skillActionId, skillId, recoveryTargetId)
        return true
    end
    if self:GetHaru2PBAtkStateValue(self._proxy:Haru2GetPBAtkState()) ~= EHaru2PBState.Prepare then
        return false
    end
    if not self:IsHaru2PBStartSkillTag(tags, launcherNpcUUID, skillId) then
        return false
    end

    if self._pbStartSkillTriggered and launcherNpcUUID == self._pbStartSkillLauncherUUID then
        if IsDebug then
            XLog.Debug("[Haru2PB] 忽略重复破韧启动技通知:", "释放者:", launcherNpcUUID, "技能:", skillId)
        end
        return true
    end

    if targetNpcUUID == nil or targetNpcUUID == 0 or searchTargetId == nil or searchTargetId == 0 then
        if IsDebug then
            XLog.Debug("[Haru2PB] 检测到破韧启动技Tag，但本次动作缺少有效目标，忽略推进:",
                "释放者:", launcherNpcUUID, "目标:", targetNpcUUID, "技能:", skillId)
        end
        return false
    end

    local aliveCount = self:GetHaru2TeamAliveCount()
    if aliveCount <= 1 then
        -- PB启动技释放后如果队伍只剩1名存活角色，直接结束破韧，不进入QTE与后续追击流程。
        if IsDebug then
            XLog.Debug("[Haru2PB] 队伍存活人数不足2人，破韧启动技释放后直接结束破韧:",
                "存活人数:", aliveCount, "释放者:", launcherNpcUUID, "目标:", targetNpcUUID, "技能:", skillId)
        end
        self:SetHaru2PBStartButtonEnabled(false)
        self:SetHaru2PBAtkState(EHaru2PBState.End, "队伍存活人数不足2人")
        self:ClearHaru2PBTarget()
        return true
    end

    self._pbStartLockSearchTargetId = searchTargetId
    self._pbStartLockNpcUUID = targetNpcUUID

    if not self:SetHaru2PBAtkState(EHaru2PBState.Qte, "破韧启动动作成功提交") then
        return false
    end

    -- PB启动成功后，记录启动技上下文并推进破韧阶段，后续面板和倒计时由帧事件触发。
    self._pbStartSkillTriggered = true
    self._pbStartSkillLauncherUUID = launcherNpcUUID
    self._proxy:Haru2IncreasePBQteStage() -- 释放破韧启动技时阶段数+1
    self:SetHaru2PBStartButtonEnabled(false)
    return true
end

---@param launcher integer
---@param eventName string
---@param skillActionId integer
---@param keyFrameId integer
---@param skillId integer
---@return boolean
function XHaru2FightControlCenter:OnHaru2PBStartSkillKeyframe(launcher, eventName, skillActionId, keyFrameId, skillId)
    if eventName == PB_SKILL_UI_ENABLE_EVENT then
        -- 仅当前追击持有的面板可被本地角色帧事件恢复，End后的迟到事件无效。
        local state = self:GetHaru2PBAtkStateValue(self._proxy:Haru2GetPBAtkState())
        if (state == EHaru2PBState.Qte or state == EHaru2PBState.TeamAtkPrepare or
            state == EHaru2PBState.TeamAtkExec) and self._pbSkillPanelDisabledNpcUUIDMap[launcher] then
            self:EnableHaru2PBSkillPanel()
            return true
        end
        return false
    end

    if not self._pbStartSkillTriggered or launcher ~= self._pbStartSkillLauncherUUID or
        self:GetHaru2PBAtkStateValue(self._proxy:Haru2GetPBAtkState()) ~= EHaru2PBState.Qte then
        return false
    end

    if eventName == PB_QTE_UI_EVENT then
        if IsDebug then
            XLog.Debug("[Haru2PB] 收到破韧QTE面板帧事件:", eventName, launcher, skillActionId, keyFrameId, skillId)
        end
        self._proxy:Haru2ShowPBQtePanel()
        return true
    end

    if eventName == PB_QTE_COUNT_DOWN_EVENT then
        if IsDebug then
            XLog.Debug("[Haru2PB] 收到破韧QTE倒计时帧事件:", eventName, launcher, skillActionId, keyFrameId, skillId)
        end
        self._proxy:Haru2StartPBQteCountDown()
        self:SetHaru2PBStartButtonEnabled(false)
        return true
    end

    return false
end

---@param playerUUID integer
---@param state number|EHaru2PBState
---@return boolean
function XHaru2FightControlCenter:OnHaru2BreakPursuitCountDownFinish(playerUUID, state)
    local curState = self._proxy:Haru2GetPBAtkState()
    local curStateValue = self:GetHaru2PBAtkStateValue(curState)
    if IsDebug then
        XLog.Debug("[Haru2PB] 收到C#破韧攻击倒计时结束信号:", "玩家:", playerUUID, "事件状态:", state,
            "当前状态:", curState, "状态值:", curStateValue,
            "已释放启动技:", self._pbStartSkillTriggered)
    end

    if not self._pbStartSkillTriggered and curStateValue ~= EHaru2PBState.Qte then
        if IsDebug then
            XLog.Debug("[Haru2PB] 忽略倒计时结束信号: 当前没有进行中的破韧攻击QTE")
        end
        return false
    end

    self:SetHaru2PBStartButtonEnabled(false)
    self:SetHaru2PBAtkState(EHaru2PBState.End, "C#破韧攻击倒计时结束")
    self:ClearHaru2PBTarget()
    -- C#在End清理完成后按本玩家剩余机会恢复下一轮Prepare。

    return true
end

---@param nextState number|EHaru2PBState
---@param reason string
---@return boolean
function XHaru2FightControlCenter:SetHaru2PBAtkState(nextState, reason)
    local prevState = self._proxy:Haru2GetPBAtkState()
    local result = self._proxy:Haru2SetPBAtkState(nextState)
    local curState = self._proxy:Haru2GetPBAtkState()
    if IsDebug then
        XLog.Debug("[Haru2PB] 破韧攻击状态切换:", reason, "旧状态:", prevState,
            "目标状态:", nextState, "结果:", result, "当前状态:", curState)
    end
    return result
end

---@param enabled boolean
function XHaru2FightControlCenter:SetHaru2PBStartButtonEnabled(enabled)
    -- Haru2BreakPursuitStartSkill 按钮由C# PB状态机根据EHaru2PBState统一控制。
    -- Lua只负责切换PB状态，避免同时操作CommonControl/RelinkControl导致按钮和换人UI互相覆盖。
end

function XHaru2FightControlCenter:ClearHaru2PBTarget()
    self._pbStartSkillTriggered = false
    self._pbStartSkillLauncherUUID = 0
    self._pbStartLockSearchTargetId = 0 -- 清理启动技锁定SearchTargetId
    self._pbStartLockNpcUUID = 0        -- 清理启动技锁定NpcUUID
end

--获取本次破韧启动技记录的目标；当前正式前置由C#可破韧追击目标列表维护，不再由Lua缓存Broken目标。
---@return integer
---@return integer
function XHaru2FightControlCenter:GetHaru2PBBrokenTarget()
    return self._pbStartLockSearchTargetId, self._pbStartLockNpcUUID
end

--获取破韧启动技释放时的锁定目标
---@return integer
---@return integer
function XHaru2FightControlCenter:GetHaru2PBStartLockTarget()
    if self._pbStartLockSearchTargetId ~= nil and self._pbStartLockSearchTargetId ~= 0 and
        self._pbStartLockNpcUUID ~= nil and self._pbStartLockNpcUUID ~= 0 then
        return self._pbStartLockSearchTargetId, self._pbStartLockNpcUUID
    end

    return self._pbStartLockSearchTargetId, self._pbStartLockNpcUUID
end

function XHaru2FightControlCenter:RegisterHaru2PBKeyframeEventByPlayers()
    local controller = self:GetSwitchController()
    if controller == nil or controller.AllPlayerNpcs == nil then
        return
    end

    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        local npcUUID = npc ~= nil and npc.UUID or 0
        if npcUUID ~= 0 and not self._pbKeyframeEventRegistered[npcUUID] then
            self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, npcUUID)
            self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendUIEvent, npcUUID)
            self._pbKeyframeEventRegistered[npcUUID] = true
        end
    end
    enumerator:Dispose()
end

---@param casterNpcUUID integer
---@return integer
---@return integer
function XHaru2FightControlCenter:GetValidHaru2PBStartLockTarget(casterNpcUUID) -- 新增
    local searchTargetId, targetNpcUUID = self:GetHaru2PBStartLockTarget()      -- 新增

    if searchTargetId == nil or searchTargetId == 0 then                        -- 新增
        return 0, 0                                                             -- 新增
    end                                                                         -- 新增

    if targetNpcUUID == nil or targetNpcUUID == 0 then                          -- 新增
        return 0, 0                                                             -- 新增
    end                                                                         -- 新增

    if not self._proxy:CheckNpc(targetNpcUUID) then                             -- 新增：目标不存在
        return 0, 0                                                             -- 新增
    end                                                                         -- 新增

    if self._proxy:IsNpcDead(targetNpcUUID) then                                -- 新增：目标死亡/濒死
        return 0, 0
    end

    if casterNpcUUID == nil or casterNpcUUID == 0 or not self._proxy:CheckNpc(casterNpcUUID) then -- 新增
        return 0, 0                                                                               -- 新增
    end                                                                                           -- 新增

    if not self._proxy:CheckNpcDistance(casterNpcUUID, targetNpcUUID, 20) then                    -- 新增：20米范围检查
        return 0, 0                                                                               -- 新增
    end                                                                                           -- 新增

    return searchTargetId, targetNpcUUID                                                          -- 新增
end

---@param tags CS.System.Collections.Generic.IReadOnlyList<integer>|nil
---@param launcherNpcUUID integer
---@param skillId integer
---@return boolean
function XHaru2FightControlCenter:IsHaru2PBStartSkillTag(tags, launcherNpcUUID, skillId)
    local tagsCount = tags ~= nil and tags.Count or -1
    if tags == nil or tags.Count == nil then
        if IsDebug then
            XLog.Debug("[Haru2PB] 忽略破韧启动技Tag判断: 技能启动事件未携带有效Tags",
                "释放者:", launcherNpcUUID, "技能:", skillId, "Tags数量:", tagsCount)
        end
        return false
    end

    return GameplayTag.CSMatchAnyTag(tags, PB_START_SKILL_TAGS)
end

--==================== Haru2破韧攻击启动处理 结束 ====================
--endregion

--region FullChain模块

---@desc 检测释放技能是否为超必杀 若为超必杀 则开启FullChain状态并以在场npc权限隐藏界面
---@param skillCasterId int
---@param skillId int
function XHaru2FightControlCenter:TryActiveFullChainBySkillTags(Tags)
    if Tags == nil or Tags.Count == nil then
        --print("Get SkillTags Failed!")
        return
    end
    if not GameplayTag.CSMatchAnyTag(Tags, { EGameplayTag.Skill_Haru2_Type_SuperUltra }) then
       return
    end
    self:SetHaru2PTState(6, "Active SuperSkillEx")
    local curPlayerNpc = self._proxy:GetCurChar()
    if curPlayerNpc then
        self:HideUiByNpc(curPlayerNpc,true)
    end
end

---@desc 受击时，减少pt评分
function XHaru2FightControlCenter:TryReducePtRankValueWhenPlayerNpcBeDamaged(damagedNpc)
    if not self._lockPtRankReduceWhenPlayerNpcBeDamaged then
        return
    end
    self._lockPtRankReduceWhenPlayerNpcBeDamaged = false
    self._proxy:ApplyMagic(damagedNpc, damagedNpc, 7008720)
    self._proxy:AddTimerTask(0.5, function()
        self._lockPtRankReduceWhenPlayerNpcBeDamaged = true
    end)
end

---FullChain终结技结束时，清空全队后台角色必杀能量
function XHaru2FightControlCenter:ClearSuperSkillEnergy()
    local teamCharList = self._proxy:GetPlayerNpcList(true)
    for _, j in ipairs(teamCharList) do
        if self._proxy:CheckNpc(j) then
            if not self._proxy:IsNpcDead(j) then
                self._proxy:ApplyMagic(j, j, 7008730, 1, 0, 1)
            end
        end
    end
end

---FullChain终结技结束时，还原界面
function XHaru2FightControlCenter:RecoverFullChainHideUI()
    local curPlayerNpc = self._proxy:GetCurChar()
    if curPlayerNpc == nil then
        return
    end
    self:HideUiByNpc(curPlayerNpc,false)
end

---以在场npc权限控制界面隐藏
function XHaru2FightControlCenter:HideUiByNpc(npcUUID, hideOrNot)
    local uiState = hideOrNot and 3 or 1
    ---处理UIpanel屏蔽
    self._proxy:SetNpcUiState(EFightUiType.Haru2Joystick, npcUUID, uiState)   --摇杆
    self._proxy:SetNpcUiState(EFightUiType.Haru2Control, npcUUID, uiState)    --右侧面板
    self._proxy:SetNpcUiState(EFightUiType.Haru2Energy, npcUUID, uiState)     --能量条
    self._proxy:SetNpcUiState(EFightUiType.Haru2HpBar, npcUUID, uiState)      --血条
    self._proxy:SetNpcUiState(EFightUiType.Haru2Portrait, npcUUID, uiState)   --头像
    self._proxy:SetNpcUiState(EFightUiType.Haru2PTPanel, npcUUID, uiState)    --PT按钮
    self._proxy:SetNpcUiState(EFightUiType.Haru2TargetInfo, npcUUID, uiState) --目标血条
    self._proxy:SetNpcUiState(EFightUiType.Haru2LockTarget, npcUUID, uiState) --锁定框和韧性条
    self._proxy:SetNpcUiState(EFightUiType.Haru2ComboRate, npcUUID, uiState)  --PT评分
    ---处理操作键屏蔽
    local operationEnabled = uiState ~= 3
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Attack, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Dodge, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball1, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball2, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball3, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball4, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Focus, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Jump, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Move, npcUUID, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.ExSkill, npcUUID, operationEnabled)
end

--endregion

function XHaru2FightControlCenter:UpdatePTNearTargetEffect(deltaTime)                             -- 新增
    local ptState = self._proxy:Haru2GetPTState()                                                 -- 新增
    if not self:IsHaru2PTActiveState(ptState) then                                                -- 新增
        self._ptNearTargetEffectTimer = 0                                                         -- 新增
        return                                                                                    -- 新增
    end                                                                                           -- 新增

    self._ptNearTargetEffectTimer = (self._ptNearTargetEffectTimer or 0) + deltaTime              -- 新增
    if self._ptNearTargetEffectTimer < self._ptNearTargetEffectInterval then                      -- 新增
        return                                                                                    -- 新增
    end                                                                                           -- 新增
    self._ptNearTargetEffectTimer = 0                                                             -- 新增

    local playerNpcUUID = self._proxy:GetLocalPlayerNpcId()                                       -- 新增
    if playerNpcUUID == nil or playerNpcUUID == 0 or not self._proxy:CheckNpc(playerNpcUUID) then -- 新增
        return                                                                                    -- 新增
    end                                                                                           -- 新增

    for _, targetNpcUUID in pairs(self._proxy:GetNpcList()) do                                    -- 新增
        if targetNpcUUID ~= nil
            and targetNpcUUID ~= 0
            and targetNpcUUID ~= playerNpcUUID
            and self._proxy:CheckNpc(targetNpcUUID)
            and not self._proxy:IsNpcDead(targetNpcUUID)
            and self._proxy:CheckNpcDistance(playerNpcUUID, targetNpcUUID, self._ptNearTargetEffectRange) then -- 新增
            local camp = self._proxy:GetNpcCamp(targetNpcUUID)                                                 -- 新增
            if camp == ENpcCampType.Camp2 or camp == ENpcCampType.Camp3 then                                   -- 新增：按你当前搜敌逻辑，敌人在Camp2/Camp3
                if not self._proxy:CheckBuffByKind(targetNpcUUID, 1000469) then
                    self._proxy:AddBuff(targetNpcUUID, 1000469)
                end                                                  -- 新增
                self._ptNearTargetEffectNpcMap[targetNpcUUID] = true -- 新增
            end                                                      -- 新增
        end                                                          -- 新增
    end                                                              -- 新增
end

function XHaru2FightControlCenter:ClearPTNearTargetEffect()                                         -- 新增
    if self._ptNearTargetEffectNpcMap == nil then                                                   -- 新增
        return                                                                                      -- 新增
    end                                                                                             -- 新增

    for targetNpcUUID, _ in pairs(self._ptNearTargetEffectNpcMap) do                                -- 新增
        if targetNpcUUID ~= nil and targetNpcUUID ~= 0 and self._proxy:CheckNpc(targetNpcUUID) then -- 新增
            self._proxy:RemoveBuff(targetNpcUUID, 1000469)                                          -- 新增
        end                                                                                         -- 新增
    end                                                                                             -- 新增

    self._ptNearTargetEffectNpcMap = {}                                                             -- 新增
end

return XHaru2FightControlCenter
