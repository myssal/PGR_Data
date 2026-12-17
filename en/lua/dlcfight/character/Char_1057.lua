--v16
--------------------------------------------------------------------require文件--------------------------------------------------------------------

---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
local WrestleDashImpact = { PassiveDelay = 0.05 }

local function FindGameplay(proxy)
    local actors = proxy.Level:GetActorListCopy()
    for index = 0, actors.Count - 1 do
        local actor = actors[index].Actor
        if actor and actor.ActorType == CS.StatusSyncFight.EActorType.Gameplay
            and actor.GameplayType == CS.StatusSyncFight.EGameplayType.Wrestle2 then
            return actor
        end
    end
end

function WrestleDashImpact.HandleEvent(character, eventType, args)
    if args.TRoleUUID ~= character._uuid then return end
    if eventType == EWorldEvent.Wrestle2End then
        character._wrestleDashImpact = nil
        return
    end
    if eventType ~= EWorldEvent.Wrestle2StageChanged then return end
    if args.IsResume then
        character._wrestleDashImpact = nil
        return
    end
    if args.Stage == EWrestle2Stage.Clash then
        local pending = character._wrestleDashImpact
        if pending and not pending.Applied and pending.BossUUID == args.BossUUID and pending.WrestleId == args.WrestleId
            and character._proxy:CheckActorExist(character._uuid) and character._proxy:CheckActorExist(args.BossUUID)
            and not character._proxy:IsNpcDead(character._uuid) and not character._proxy:IsNpcDead(args.BossUUID) then
            pending.ClashReached = true
            pending.ImpactAtTime = pending.ImpactAtTime or character._proxy:GetFightTime() + pending.ImpactDelay
            WrestleDashImpact.Update(character)
        else
            character._wrestleDashImpact = nil
        end
        return
    end
    if args.Stage ~= EWrestle2Stage.EnterDash then
        character._wrestleDashImpact = nil
        return
    end
    local pending = character._wrestleDashImpact
    if pending and pending.BossUUID == args.BossUUID and pending.WrestleId == args.WrestleId then return end
    character._wrestleDashImpact = nil
    local proxy = character._proxy
    local gameplay = FindGameplay(proxy)
    if not gameplay or gameplay.BossUUID ~= args.BossUUID or gameplay.RoleUUID ~= character._uuid then return end
    local bossConfig, roleConfig = gameplay.WrestleConfig, gameplay.CounterConfig
    local role = proxy.Level:GetActor(character._uuid)
    local boss = proxy.Level:GetActor(args.BossUUID)
    if not bossConfig or not roleConfig or not role or not boss or bossConfig.Id ~= args.WrestleId then return end
    local action = role.SkillActionComponent.CurrentSkillAction
    if not action or roleConfig.DashActiveAction == roleConfig.DashCounterFailEnterAction then return end
    local active = action.Id == roleConfig.DashActiveAction
    if not active and action.Id ~= roleConfig.DashCounterFailEnterAction then return end
    local config = active and roleConfig or bossConfig
    local localPoint = CS.UnityEngine.Vector3(bossConfig.DashVirtualPointX, 0, bossConfig.DashVirtualPointZ)
    local bonePosition = boss.Position + boss.Rotation * localPoint
    local pose = CS.StatusSyncFight.XGamePlayWrestle2.CalcDashPose(role.Position, role.Rotation,
        boss.Position, boss.Rotation, bonePosition, roleConfig.DashArenaDistance, active)
    character._wrestleDashImpact = {
        BossUUID = args.BossUUID,
        WrestleId = args.WrestleId,
        Gameplay = gameplay,
        IsActiveEnter = active,
        MoverUUID = active and character._uuid or args.BossUUID,
        TargetPosition = active and pose.RoleMoveTo or pose.BossMoveTo,
        StartTime = proxy:GetFightTime(),
        Duration = config.DashTriggerTime + math.max(0, config.DashMoveTime),
        ImpactDelay = active and 0 or WrestleDashImpact.PassiveDelay,
        Applied = false,
    }
end

function WrestleDashImpact.Update(character)
    local pending = character._wrestleDashImpact
    if not pending or pending.Applied then return end
    local proxy = character._proxy
    local gameplay = pending.Gameplay
    if not proxy:CheckActorExist(character._uuid) or not proxy:CheckActorExist(pending.BossUUID)
        or proxy:IsNpcDead(character._uuid) or proxy:IsNpcDead(pending.BossUUID)
        or not gameplay.Fsm
        or (gameplay.Fsm.CurrentStateId ~= CS.StatusSyncFight.EWrestle2Stage.EnterDash
            and not (pending.ClashReached and gameplay.Fsm.CurrentStateId == CS.StatusSyncFight.EWrestle2Stage.Clash))
        or gameplay.BossUUID ~= pending.BossUUID or gameplay.RoleUUID ~= character._uuid then
        character._wrestleDashImpact = nil
        return
    end
    local now = proxy:GetFightTime()
    if not pending.ImpactAtTime then
        if not pending.IsActiveEnter and now - pending.StartTime < pending.Duration then return end
        local mover = proxy.Level:GetActor(pending.MoverUUID)
        if not mover or CS.UnityEngine.Vector3.Distance(mover.Position, pending.TargetPosition) > 0.01 then return end
        pending.ImpactAtTime = now + pending.ImpactDelay
    end
    if now < pending.ImpactAtTime then return end
    pending.Applied = true
    proxy:ApplyMagic(character._uuid, character._uuid, 1052434, 1)
end

-- 角力2.0：档位入口Magic与Buff Kind同号；稳定0.3秒再切档。
local WrestleTierMagics = { 1052429, 1052430, 1052431 }
local WrestleWindowMagic = 1052432
local WrestleTierStableTime = 0.3


--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---首席指挥官角色脚本
---@class XChar1057 : XRelinkCharBase
---@field _swordSkill1CountdownOwned boolean 是否正在显示剑盾1派生倒计时。
---@field _skill2CountdownBuff number|false 当前占用技能2倒计时的派生Buff，防止旧形态清掉新提示。
---@field _pendingFormRecovery boolean 是否等待初始化完成后恢复形态。
---@field _pendingEnergyCapBuffCheck boolean 是否需要在下一次Update检查锋锐和超解上限Buff。
---@field _ownsSuperReleaseHoldTip boolean 切离本地角色时是否需要收回自己的长按提示。
---@field _talentSwordShieldForm boolean 当前是否为剑盾形态，用于区分真实变形与恢复。
---@field _fcTalentWindow boolean 当前是否处于FC超算空间。
---@field _pendingFcWindowRecovery boolean 是否等待初始化完成后核对FC同步状态。
---@field _fcTalentActive boolean FC技能3免CD天赋当前是否生效。
---@field _pendingFcCooldownClear boolean 是否等待下一帧补清技能3冷却。
---@field _fcSuperReleaseRemainder number FC超解值获取加成的百分比余数。
---@field _addingFcSuperReleaseBonus boolean 是否正在补发FC超解值加成。
---@field _thunderSpentRemainder number 消耗超解值获得雷霆之怒的不足100点余数。
---@field _wrestleTierSoundCurrent number|false 当前已进入的音效档位，false表示已退出。
---@field _pendingWrestleEffectCleanup boolean 是否等待首次更新清理恢复的角力特效。
local XCharR5Nanami2 = XDlcScriptManager.RegCharScript(1057, "XChar1057", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local floor = math.floor
local min = math.min
local max = math.max
local IsClient = XMain.IsClient
local Ball1 = ENpcOperationKey.Ball1
local Ball2 = ENpcOperationKey.Ball2

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local FORM_STATE_BB_KEY = 1057003
local SWORD_SHIELD_FORM_BUFF_ID = 105217
local AXE_FORM_BUFF_ID = 105218
local SWORD_SKILL1_WINDOW_BUFF = 105219
local SWORD_SKILL2_WINDOW_BUFF = 1057001
local AXE_SKILL2_WINDOW_BUFF = 1057003
-- 锋锐和超解上限的Buff模板、Kind与添加Magic分别同号。
local SHARPNESS_CAP_INIT_ID = 1057014
local SUPER_RELEASE_CAP_INIT_ID = 1057015
local SUPER_RELEASE_HOLD_TIP_BUFF = 1057030
local SUPER_RELEASE_HOLD_TIP_ENERGY = 900
local SUPER_RELEASE_HOLD_SKILL = 105732
local SUPER_RELEASE_HOLD_ACTION = 1057019
local WRESTLE_ACTION_ANIMATION_LAYERS = {
    [1052081] = 0, -- 斧形态角力接入使用剑盾动画。
    [1052094] = 1, -- 超解反击使用斧动画。
    [1052095] = 0, -- 跳斩反击使用剑盾动画。
}
local FULL_CHAIN_HYPER_COMPUTE_STATE = 3 -- EFullChainState.InHyperCompute。
local THUNDER_WRATH_BUFF_ID = 1057914
local THUNDER_WRATH_UUID_BB_KEY = 1057004
local THUNDER_WRATH_DURATION_BB_KEY = 1057005
local LIMIT_SKILL_CV_MAGIC = 1052514
local BREAK_PURSUIT_CV_MAGIC = 1052515
local WRESTLE_TIER_ENTER_SOUND_MAGICS = { 1052523, 1052524, 1052525 }
local WRESTLE_TIER_EXIT_SOUND_MAGICS = { 1052530, 1052531, 1052532 }
local WRESTLE_TIER_EXIT_SOUND_DELAY = 0.2
local WRESTLE_SUCCESS_EXIT_SOUND_DELAY = 0.5

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XCharR5Nanami2:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._pendingEnergyCapBuffCheck = true
    self._swordSkill1CountdownOwned = false
    self._skill2CountdownBuff = false
    self._ownsSuperReleaseHoldTip = false
    self._wrestleDashImpact = nil
    self._wrestleTierSoundCurrent = false
    -- 重连后的新实例没有角力记录；正常角力交还控制权时保留已有记录。
    self._pendingWrestleEffectCleanup = isGainControl and not self._wrestleTierBoss

    ---- 技能计时器
    self._skillTimer = 0
    self._chainsawFirstAttack = nil
    self._chainsawSuperReleaseRemainder = 0
    ---- 角力象限镜头用
    self._WristleCameraAngle = 0
    ---- 极限技1
    self._LimitSkill1 = 1057068
    ---- 极限技2
    self._LimitSkill2 = 1057087
    ---- 斧角力流程输入监听开关
    self.AxeWrestleInput = false
    ---- 角力用白龙锁定部位id
    self.LockPartForWrestle = 8001006
    ----角力期间部位锁定记录id（占位用，无实际对应id）
    self.LockTargetKeeper = 8001001
    ----斧角力期间计时
    self._WrestleTimer = 0
    ----斧角力期间输入计数
    self._WrestleInputCount = 0
    ----声明自定义属性1旧值
    self.CustomEnergyGroup1Old = 0
    ----声明自定义属性2旧值
    self.CustomEnergyGroup2Old = 0
    ----超解系数倍率修正
    self.OverReleaseDamageModifyCoe = 0.001
    ----超解值计数
    self.CustomPower2 = 0
    ----存个角力响应对象
    self.WrestleTarget = 0
    -- 读取同步形态，不能依赖获得控制权时已被清理的技能挂接标记。
    self:InitFormRecovery()
    self._proxy:RegisterBBSync(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY)
    self._proxy:RegisterBBSync(1, self._uuid, THUNDER_WRATH_DURATION_BB_KEY)
    self._chainsawReductionLevel = nil
    self._fcTalentActive = false
    self._fcTalentWindow = false
    self._pendingFcWindowRecovery = false
    self._pendingFcCooldownClear = false
    self._fcSuperReleaseRemainder = 0
    self._addingFcSuperReleaseBonus = false
    self._thunderSpentRemainder = 0
    if isGainControl then
        -- 恢复事件可能早于角色获得控制权，直接读取同步状态，不重发进入FC的奖励。
        self:RecoverFullChainTalentWindow()
        self._pendingFcWindowRecovery = true
    end
    --XLog.Warning("现在是1057")

    ----黑板值处理
    ----存超解系数到黑板
    self:RegBB(1057001)
    self:SetBBFloat(1057001, 0.001)
    ----存超解值到黑板
    self:RegBB(1057002)
    self:SetBBInt(1057002, self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2))
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
function XCharR5Nanami2:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    Base.OnWrestle2Result(self, bossUUID, tRoleUUID, wrestleId, result, failReason)
    if tRoleUUID == self._uuid and bossUUID == self._wrestleTierBoss then
        -- 结果先于收尾阶段派发，此时仍持有退出前最后一次真正进入的档位。
        self:ExitWrestleTierSound(result)
    end
end

function XCharR5Nanami2:OnSelfReviveEvent()
    Base.OnSelfReviveEvent(self)
    self._pendingEnergyCapBuffCheck = true
    -- 仅在自身真正复活后恢复挡泥板，出生和断线重连不触发。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052054, 1)
end

----region 黑板值同步封装用，省两个值
function XCharR5Nanami2:RegBB(key)
    self._proxy:RegisterBBSync(1, self._uuid, key)
end

function XCharR5Nanami2:SetBBInt(key, value)
    self._proxy:SetBBInt(1, self._uuid, key, value)
end

function XCharR5Nanami2:SetBBFloat(key, value)
    self._proxy:SetBBFloat(1, self._uuid, key, value)
end

function XCharR5Nanami2:TryGetBBInt(key)
    return self._proxy:TryGetBBInt(1, self._uuid, key)
end

function XCharR5Nanami2:TryGetBBFloat(key)
    return self._proxy:TryGetBBFloat(1, self._uuid, key)
end

----endregion

function XCharR5Nanami2:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup2)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup1)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2StageChanged)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2ProgressEvent)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2End)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2Result)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAfterSyncCounterSuccess, self._uuid)     --注册反击
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageBefore, self._uuid)            --注册伤害前事件
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid) -- 注册帧事件内发送事件执行
    self._proxy:RegisterEvent(EWorldEvent.NpcWrestleStart)                                    --注册角力开始事件
    self._proxy:RegisterEvent(EWorldEvent.NpcWrestlePursuit)                                  --注册角力失败事件
    self._proxy:RegisterEvent(EWorldEvent.NpcWrestleReversal)                                 --注册角力弹开事件
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)                                          --注册伤害事件
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)                                         --电锯每次有效作用回超解值
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)                                 --注册技能释放后事件
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)                                      --注册退出技能事件
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)                                 --注册护盾变化事件
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)                                     --注册怪物破韧监听
    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakAfter)                                    --注册怪物break监听
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number @ delta time
function XCharR5Nanami2:Update(dt)
    Base.Update(self, dt)
    if self._pendingEnergyCapBuffCheck then
        self._pendingEnergyCapBuffCheck = false
        local proxy = self._proxy
        local uuid = self._uuid
        if not proxy:CheckBuffByKind(uuid, SHARPNESS_CAP_INIT_ID) then
            proxy:ApplyMagic(uuid, uuid, SHARPNESS_CAP_INIT_ID, 1, 0, 1)
        end
        if not proxy:CheckBuffByKind(uuid, SUPER_RELEASE_CAP_INIT_ID) then
            proxy:ApplyMagic(uuid, uuid, SUPER_RELEASE_CAP_INIT_ID, 1, 0, 1)
        end
    end
    if self._pendingFormRecovery and not self._proxy:IsNpcDead(self._uuid) then
        self._pendingFormRecovery = false
        self:ReconnectedCheckSkillGroup()
    end
    if self._pendingFcWindowRecovery then
        self:RecoverFullChainTalentWindow()
    end
    WrestleDashImpact.Update(self)
    self:_UpdateWrestleTier(dt)
    self:UpdateFullChainTalent()
    if self._fcTalentActive and self._pendingFcCooldownClear then
        self._pendingFcCooldownClear = false
        self:RefreshFullChainTransformCd()
    end
    self:UpdateChainsawSharpness()
    self:UpdateChainsawDamageReduction()
    --self:TestInputLogic()
    self:CheckInputDuringAxeWrestle()
    self:EnergyBarChangeColorCheck()
    self:RefreshSuperReleaseHoldTip(true)
    self:CheckMoveAddParticle()
    --self:AxeHoldAttackEnhance()
    self:UpdateChainsawFirstAttack()
    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052059) then
        --更新角力时间
        self._WrestleTimer = self._WrestleTimer + dt
    end
    if self._proxy:CheckNpcFullActionState(self._uuid, 3, -1) then
        -- 更新技能时间
        self._skillTimer = self._skillTimer + dt
        self:SkillAtuoCombo()
        return
    end
end

---@param eventType number
---@param eventArgs userdata
function XCharR5Nanami2:HandleEvent(eventType, eventArgs)
    WrestleDashImpact.HandleEvent(self, eventType, eventArgs)
    self:_HandleWrestleTierEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XCharR5Nanami2:CancelControl()
    self:RefreshSwordSkill1Countdown(false)
    self:ClearSkill2Countdown()
    self:RefreshSuperReleaseHoldTip(false)
    self._pendingFormRecovery = false
    self._pendingFcWindowRecovery = false
    self._fcTalentWindow = false
    self._fcTalentActive = false
    self._pendingFcCooldownClear = false
    self._fcSuperReleaseRemainder = 0
    Base.CancelControl(self)
end

function XCharR5Nanami2:Terminate()
    self:RefreshSwordSkill1Countdown(false)
    self:ClearSkill2Countdown()
    self:RefreshSuperReleaseHoldTip(false)
    self._pendingFormRecovery = false
    self._pendingFcWindowRecovery = false
    self._fcTalentWindow = false
    self._fcSuperReleaseRemainder = 0
    self._wrestleDashImpact = nil
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.CustomEnergyGroup2)
    self:ClearFullChainTalent()
    self:ClearWrestleTier()
    self._proxy:UnregisterEvent(EWorldEvent.Wrestle2StageChanged)
    self._proxy:UnregisterEvent(EWorldEvent.Wrestle2ProgressEvent)
    self._proxy:UnregisterEvent(EWorldEvent.Wrestle2End)
    self._proxy:UnregisterEvent(EWorldEvent.Wrestle2Result)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 1057905, 0)
    Base.Terminate(self)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param isResume boolean 是否断线重连恢复。
function XCharR5Nanami2:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)
    -- 正常流程仍由进入/结束事件维护窗口；收到事件后不再执行待恢复的旧状态检查。
    self._pendingFcWindowRecovery = false
    local wasInWindow = self._fcTalentWindow
    self._fcTalentWindow = true
    if not wasInWindow then
        self._fcSuperReleaseRemainder = 0
    end
    if self._proxy:CheckBuffByKind(self._uuid, 1057906) and not isResume and not wasInWindow then
        local maximum = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.CustomEnergyGroup1)
        local current = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1)
        self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1, maximum - current, 0)
    end
    self:UpdateFullChainTalent()
end

---@param isForceEnd boolean 是否强制结束FC。
function XCharR5Nanami2:OnFullChainHyperComputeEnd(isForceEnd)
    Base.OnFullChainHyperComputeEnd(self, isForceEnd)
    self._pendingFcWindowRecovery = false
    self._fcTalentWindow = false
    self._fcSuperReleaseRemainder = 0
    self:ClearFullChainTalent()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

-- 超解值达到900且斧长按可以释放时显示普攻长按标识；不改变能量条颜色、输入或技能释放条件。
---@param checkReady boolean false 时仅清理本角色提示。
---@return nil
function XCharR5Nanami2:RefreshSuperReleaseHoldTip(checkReady)
    if not IsClient then
        return
    end
    local uuid = self._uuid
    local isLocalPlayer = uuid == self._localNpc
    if not isLocalPlayer and not self._ownsSuperReleaseHoldTip then
        return
    end
    local proxy = self._proxy
    -- 能量条在本帧已读取自定义能量2；满值后仍要随落地、形态及打断窗口变化刷新。
    local ready = checkReady and isLocalPlayer and self.CustomEnergyGroup2Old >= SUPER_RELEASE_HOLD_TIP_ENERGY
        and not proxy:IsNpcBackState(uuid) and proxy:CheckCanCastSkill(uuid)
        and proxy:CheckNpcActionCondition(uuid, SUPER_RELEASE_HOLD_ACTION)
        and proxy:CheckNpcCanAbortCurrentSkill(uuid, SUPER_RELEASE_HOLD_SKILL)
        and proxy:CheckNpcCanAbortCurrentAction(uuid, SUPER_RELEASE_HOLD_ACTION, 0)
    self._ownsSuperReleaseHoldTip = ready
    local hasTip = proxy:CheckBuffByKind(uuid, SUPER_RELEASE_HOLD_TIP_BUFF)
    if ready and not hasTip then
        proxy:ApplyMagic(uuid, uuid, SUPER_RELEASE_HOLD_TIP_BUFF, 1)
    elseif not ready and hasTip then
        proxy:RemoveBuff(uuid, SUPER_RELEASE_HOLD_TIP_BUFF)
    end
end

function XCharR5Nanami2:ClearFullChainTalent()
    self._fcTalentActive = false
    self._pendingFcCooldownClear = false
    -- 清理旧版本遗留的FC电锯Buff，不影响普通电锯天赋1057902。
    -- 当前SetBuffTime累加Duration；扣到零以结束指定配置的Buff，可重复清理。
    self._proxy:SetBuffTimeByTemplateId(1057907, -100000, 0, 0)
end

function XCharR5Nanami2:UpdateFullChainTalent()
    local active = self._fcTalentWindow
        and self._proxy:CheckBuffByKind(self._uuid, 1057906)
        and not self._proxy:IsNpcDead(self._uuid)
    if not active then
        if self._fcTalentActive then
            self:ClearFullChainTalent()
        end
        return
    end
    if not self._fcTalentActive then
        -- 与1052一致：进入时清已有CD，再在后续Update补清。
        self:RefreshFullChainTransformCd()
        self._pendingFcCooldownClear = true
    end
    self._fcTalentActive = true
end

function XCharR5Nanami2:RefreshFullChainTransformCd()
    -- 与1052的1052930/1052931一致，直接执行ChangeCd。
    -- 仅清剑盾/斧三技能组105705/105710的CD，不关联电锯。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105790800, 1, 0, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105790900, 1, 0, 1)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

-- FC获取效率天赋1057911；与1057906独立，仅放大实际获取的超解值。
---@param npcUUID number 能量变化的Npc。
---@param attribId number 能量属性编号。
---@param delta number 本次实际能量变化值。
function XCharR5Nanami2:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID == self._uuid and attribId == ENpcAttrib.CustomEnergyGroup1 then
        if delta < 0 then
            local isTransform = self._transformSharpnessConsumption
                or self._proxy:CheckNpcCurrentAction(self._uuid, 1057013)
                or self._proxy:CheckNpcCurrentAction(self._uuid, 1057014)
            local ratio = not isTransform and self._proxy:CheckBuffByKind(self._uuid, 1057902) and 1 or 1
            self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2, -delta * ratio, 0)
        end
        -- 先结算本次消耗，再同步电锯；斧形态回锋锐时也能立即重新开启。
        self:UpdateChainsawSharpness()
        self:UpdateChainsawDamageReduction()
        return
    end
    if npcUUID ~= self._uuid or attribId ~= ENpcAttrib.CustomEnergyGroup2
        or self._addingFcSuperReleaseBonus then
        return
    end
    if self._pendingFcWindowRecovery then
        -- 回能可能早于首帧Update，先核对同步状态，避免遗漏重连后的第一笔加成。
        self:RecoverFullChainTalentWindow()
    end
    self:AccumulateThunderWrath(delta)
    local hasTalent, level = self._proxy:TryQueryBuffLevel(self._uuid, 1057911)
    if not self._fcTalentWindow or not hasTalent or level < 1
        or self._proxy:IsNpcDead(self._uuid) then
        self._fcSuperReleaseRemainder = 0
        return
    end
    if delta <= 0 then
        return
    end
    local current = self._proxy:GetNpcAttribValue(self._uuid, attribId)
    local maximum = self._proxy:GetNpcAttribMaxValue(self._uuid, attribId)
    local space = math.max(0, maximum - current)
    if space == 0 then
        self._fcSuperReleaseRemainder = 0
        return
    end
    local scaled = delta * math.min(level, 5) * 20 + (self._fcSuperReleaseRemainder or 0)
    local bonus = math.min(math.floor(scaled / 100), space)
    self._fcSuperReleaseRemainder = bonus >= space and 0 or scaled % 100
    if bonus <= 0 then
        return
    end
    self._addingFcSuperReleaseBonus = true
    -- 1052839的1级为49|1|，count同步逐次执行；保护补发防止递归加成。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052839, 1, 0, bonus)
    self._addingFcSuperReleaseBonus = false
end

-- 1057912：破韧追击增加200点锋锐；烈刃仍追加/授予8秒，已有等级不变。
function XCharR5Nanami2:ExtendBreakPursuitTalentBuffs()
    self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1, 200, 0)
    local buffId = 1057021
    if self._proxy:TryQueryBuffLevel(self._uuid, buffId) then
        self._proxy:ChangeBuffTimeByTemplateId(buffId, 8, 0, 0)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
        -- 扣除表内默认Duration，再授予8秒。
        self._proxy:SetBuffTimeByTemplateId(buffId, -10000, 1, 0)
        self._proxy:ChangeBuffTimeByTemplateId(buffId, 8, 0, 0)
    end
end

-- 1057913：实际消耗100点超解值获得1秒雷霆之怒，零头跨次保留。
---@param delta number 本次实际超解值变化。
function XCharR5Nanami2:AccumulateThunderWrath(delta)
    if not self._proxy:CheckBuffByKind(self._uuid, 1057913) then
        self._thunderSpentRemainder = 0
        return
    end
    -- 不限制扣值时的动作：所有超解值负向变化均计入消耗。
    if delta >= 0 or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    local spent = (self._thunderSpentRemainder or 0) - delta
    local seconds = floor(spent / 100)
    self._thunderSpentRemainder = spent % 100
    if seconds == 0 then
        return
    end
    self:AddThunderWrathTime(seconds, true)
end

-- 1057918：只在真实姿态变化时延长已有雷霆之怒，不由刷新标记重复触发。
function XCharR5Nanami2:ExtendThunderWrathOnTransform()
    local hasTalent, level = self._proxy:TryQueryBuffLevel(self._uuid, 1057918)
    if hasTalent and level > 0 and self._proxy:TryQueryBuffLevel(self._uuid, THUNDER_WRATH_BUFF_ID) then
        self:AddThunderWrathTime(min(level, 5), false)
    end
end

function XCharR5Nanami2:_RemoveWrestleTierBuffs()
    for _, kind in ipairs(WrestleTierMagics) do
        self._proxy:RemoveBuff(self._uuid, kind)
    end
end

---@param result number|nil 不传表示普通退档；Success/Fail分别表示角力成功/失败结算。
function XCharR5Nanami2:ExitWrestleTierSound(result)
    local tier = self._wrestleTierSoundCurrent
    if not tier then
        return
    end
    local magicId = WRESTLE_TIER_EXIT_SOUND_MAGICS[tier]
    local delaySeconds = WRESTLE_TIER_EXIT_SOUND_DELAY
    if result == EWrestle2Result.Success then
        magicId = WRESTLE_TIER_EXIT_SOUND_MAGICS[3]
        delaySeconds = WRESTLE_SUCCESS_EXIT_SOUND_DELAY
    elseif result == EWrestle2Result.Fail then
        delaySeconds = 0
    end
    -- 先标记退出，结果通知、收尾阶段及特效清理不会重复预约或播放。
    self._wrestleTierSoundCurrent = false
    if delaySeconds > 0 then
        -- 每次回调独立捕获退出Magic，后续切档不会覆盖本次待播内容。
        self._proxy:AddTimerTask(delaySeconds, function()
            if self._proxy:CheckActorExist(self._uuid) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
            end
        end)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end
end

function XCharR5Nanami2:ClearWrestleTier()
    self._pendingWrestleEffectCleanup = false
    self:ExitWrestleTierSound()
    self._wrestleTierBoss = false
    self._wrestleTierCurrent = false
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    self:_RemoveWrestleTierBuffs()
    self._proxy:RemoveBuff(self._uuid, WrestleWindowMagic)
end

---@param tier number
function XCharR5Nanami2:ApplyWrestleTier(tier)
    -- 真正切档时预约旧档0.2秒后的退出音效，新档进入音效仍立即播放。
    self:ExitWrestleTierSound()
    -- 仅在窗口首次选档时添加，切档不重播；与档位窗口一起清理。
    if not self._wrestleTierCurrent then
        self._proxy:ApplyMagic(self._uuid, self._uuid, WrestleWindowMagic, 1)
    end
    -- 先清后加；不依赖表的Cover，任意时刻最多保留一种档位Buff。
    self:_RemoveWrestleTierBuffs()
    self._proxy:ApplyMagic(self._uuid, self._uuid, WrestleTierMagics[tier], 1)
    self._wrestleTierCurrent = tier
    self._wrestleTierPending = nil
    self._wrestleTierWait = 0
    self._wrestleTierSoundCurrent = tier
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_ENTER_SOUND_MAGICS[tier], 1)
end

function XCharR5Nanami2:_QueueWrestleTier(advantage)
    if type(advantage) ~= "number" then return end
    local tier = advantage < 40 and 1 or (advantage < 70 and 2 or 3)
    if not self._wrestleTierCurrent then
        self:ApplyWrestleTier(tier)
    elseif tier == self._wrestleTierCurrent then
        -- 回到原档取消待切换，边界抖动不会每帧重放Magic。
        self._wrestleTierPending = nil
        self._wrestleTierWait = 0
    elseif tier ~= self._wrestleTierPending then
        self._wrestleTierPending = tier
        self._wrestleTierWait = 0
    end
end

function XCharR5Nanami2:_HandleWrestleTierEvent(eventType, args)
    if eventType ~= EWorldEvent.Wrestle2StageChanged
        and eventType ~= EWorldEvent.Wrestle2ProgressEvent
        and eventType ~= EWorldEvent.Wrestle2End then
        return
    end
    if args.TRoleUUID ~= self._uuid then return end
    if eventType == EWorldEvent.Wrestle2StageChanged then
        if args.IsResume then
            -- 重连按角力失败处理，仅清理旧表现，不重播档位特效和退出音效。
            self._wrestleTierSoundCurrent = false
            self:ClearWrestleTier()
            return
        end
        if args.Stage ~= EWrestle2Stage.Clash and args.Stage ~= EWrestle2Stage.Punish then
            self:ClearWrestleTier()
            return
        end
        -- 与对抗条显隐一致：仅Clash/Punish选档；入场、冲刺、收尾均不显示。
        if self._wrestleTierBoss ~= args.BossUUID then
            self:ClearWrestleTier()
        end
        self._wrestleTierBoss = args.BossUUID
        self:_QueueWrestleTier(args.PlayerAdvantage)
    elseif args.BossUUID == self._wrestleTierBoss then
        if eventType == EWorldEvent.Wrestle2End then
            self:ClearWrestleTier()
        else
            self:_QueueWrestleTier(args.CurAdvantage)
        end
    end
end

function XCharR5Nanami2:_UpdateWrestleTier(dt)
    if self._pendingWrestleEffectCleanup then
        -- 已结束的角力重连后不补发结束事件，在Buff恢复完成后补清一次。
        self:ClearWrestleTier()
        return
    end
    if not self._wrestleTierBoss then return end
    if self._proxy:IsNpcDead(self._uuid)
        or self._proxy:Wrestle2GetFlowType() ~= EWrestle2FlowType.TWrestle then
        self:ClearWrestleTier()
        return
    end
    if self._wrestleTierPending then
        self._wrestleTierWait = self._wrestleTierWait + math.max(dt, 0)
        if self._wrestleTierWait >= WrestleTierStableTime then
            self:ApplyWrestleTier(self._wrestleTierPending)
        end
    end
end

-- 电锯仅随普通天赋、斧形态和锋锐同步，不受FC窗口控制。
function XCharR5Nanami2:UpdateChainsawSharpness()
    local hasChainsaw = self._proxy:TryQueryBuffLevel(self._uuid, 1057902)
    local shouldActivate = not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:CheckBuffByKind(self._uuid, 1057901)
        and self._proxy:CheckBuffByKind(self._uuid, 105218)
        and self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) > 0
    if shouldActivate then
        if not hasChainsaw then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057902, 1)
        end
    elseif hasChainsaw then
        -- 按模板结束普通电锯效果。
        self._proxy:SetBuffTimeByTemplateId(1057902, -100000, 0, 0)
    end
end

-- 1057904的电锯形态定义：斧形态且锋锐值>0，不依赖电锯效果Buff。
function XCharR5Nanami2:UpdateChainsawDamageReduction()
    local level = 0
    if not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:CheckBuffByKind(self._uuid, 105218)
        and self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) > 0 then
        local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, 1057904)
        if success and talentLevel and talentLevel > 0 then
            level = math.min(talentLevel, 5)
        end
    end
    local hasEffect = self._proxy:CheckBuffByKind(self._uuid, 1057905)
    if self._chainsawReductionLevel == level and hasEffect == (level > 0) then
        return
    end
    self._chainsawReductionLevel = level
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 1057905, 0)
    if level > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057905, level)
    end
end

local CHAINSAW_ATTACK_MISSILES = {
    [1057015] = { 10579101 },
    [1057016] = { 10579102, 10579103 },
    [1057017] = { 10579104, 10579105 },
}

-- 第二次挥击可独立重新长按；时间使用动作实际播放时长，随顿帧同步。
local CHAINSAW_REHOLD_WINDOWS = {
    [1057016] = { MissileId = 10579103, StartTime = 0.6, EndTime = 0.8 },
    [1057017] = { MissileId = 10579105, StartTime = 0.4, EndTime = 0.8 },
}

function XCharR5Nanami2:UpdateChainsawHoldState(state)
    local held = self._proxy:IsKeyHold(ENpcOperationKey.Attack)
    if not held then
        for _, id in ipairs(state.Missiles) do
            state.Released[id] = true
        end
        return
    end

    local window = CHAINSAW_REHOLD_WINDOWS[state.ActionId]
    if not window or state.Hits[window.MissileId]
        or not self._proxy:CheckNpcCurrentAction(self._uuid, state.ActionId) then
        return
    end
    local success, elapsedTime = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
    -- 容忍时间轴浮点误差；窗口内已按住或重新按住都有效，关闭窗口不结束已启动的电锯。
    if success and elapsedTime >= window.StartTime - 0.000001
        and elapsedTime <= window.EndTime + 0.000001 then
        state.Released[window.MissileId] = false
    end
end

-- 每个子弹独立保留首次命中，松开后不再持续伤害。
function XCharR5Nanami2:UpdateChainsawFirstAttack()
    local state = self._chainsawFirstAttack
    if not state then return end
    if not self._proxy:CheckNpcCurrentAction(self._uuid, state.ActionId)
        or not self._proxy:CheckBuffByKind(self._uuid, 1057902) then
        for _, id in ipairs(state.Missiles) do
            self._proxy:RemoveCurrentNpcMissileByTemplateId(id)
        end
        self._chainsawFirstAttack = nil
        return
    end
    self:UpdateChainsawHoldState(state)
    for _, id in ipairs(state.Missiles) do
        if state.Released[id] and state.Hits[id] then
            self._proxy:RemoveCurrentNpcMissileByTemplateId(id)
        end
    end
end

function XCharR5Nanami2:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if launcherNpcUUID ~= self._uuid then
        return
    end
    local state = self._chainsawFirstAttack
    if state then
        local found, templateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
        if found and state.Allowed[templateId] then
            -- 命中可能早于本帧Update，先处理窗口输入再锁定本次挥击，避免第二下误被销毁。
            self:UpdateChainsawHoldState(state)
            state.Hits[templateId] = true
            -- 延后到Update销毁，避免在子弹碰撞遍历中销毁自身。
        end
    end
    if not self._proxy:CheckBuffByKind(self._uuid, 1057903)
        or not self._proxy:CheckBuffByKind(self._uuid, 1057902) then
        return
    end
    local hasMissile, missileId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not hasMissile then
        return
    end
    -- 普通攻击共用伤害Magic，必须按电锯子弹筛选；不对重复命中去重。
    if missileId == 10579101 or missileId == 10579102 or missileId == 10579103
        or missileId == 10579104 or missileId == 10579105 or missileId == 10579110 then
        local success, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, 1057903)
        if success and talentLevel and talentLevel > 0 then
            -- 以十分之一点累计：各级每次命中1.5/2.4/3/4.5/6点。
            -- 余数跨攻击保留；1052839每次执行只授予整数1点。
            local gains = { 40, 60, 80, 100, 120 }
            local total = (self._chainsawSuperReleaseRemainder or 0) + gains[math.min(talentLevel, 5)]
            local points = math.floor(total / 10)
            self._chainsawSuperReleaseRemainder = total % 10
            if points > 0 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052839, talentLevel, 0, points)
            end
        end
    end
end

function XCharR5Nanami2:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    --XLog.Warning("收到了自己发送的技能帧事件")
    --XLog.Warning(eventName)
    if eventName == "AddCoreEnergyL1" then
        --XLog.Warning("跑逻辑")
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052819, 1)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057016, 1)
        end
    end

    if eventName == "AddCoreEnergyL2" then
        --XLog.Warning("跑逻辑")
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052819, 2)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057016, 2)
        end
    end

    if eventName == "AddCoreEnergyL3" then
        --XLog.Warning("跑逻辑")
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052819, 3)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057016, 3)
        end
    end

    if eventName == "AddCoreEnergy1L1" then
        --XLog.Warning("跑逻辑")
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052820, 1)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057017, 1)
        end
    end
    if eventName == "AddCoreEnergy1L2" then
        --XLog.Warning("跑逻辑")
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052820, 1)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057017, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057016, 5)
        end
    end
    if eventName == "CheckCoreEnergy1" then
        local CurEnergyValue = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2)
        if CurEnergyValue == 900 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057024, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057023, 1)
        elseif CurEnergyValue >= 600 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1057023, 1)
        end
        --XLog.Warning("跑逻辑")
    end

    if eventName == "SupportPortal" then
        self._proxy:AbortAction(self._uuid, true)
        --XLog.Warning("支援移动后进入回击流程")
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:CastActionEx(self._uuid, 1052050, 0, 5)
        else
            self._proxy:CastActionEx(self._uuid, 1052051, 0, 5)
        end
    end

    if eventName == "WrestleAtkLoop" then
        self._proxy:AbortAction(self._uuid, true)
        --XLog.Warning("帧事件，攻击完成后回归")
        self._proxy:CastActionEx(self._uuid, 1052045, 0, 5)
    end

    if eventName == "RandomEmoji" then
        --XLog.Warning("帧事件，极限技或大招随机表情")
        local index = math.random(1, 3)
        local messageid = 14
        if index == 2 then
            messageid = 15
        elseif index == 3 then
            messageid = 16
        end
        self._proxy:ShowQuickMessage(messageid)
    end

    if eventName == "StandUp" then
        self._proxy:AbortAction(self._uuid, true)
        --XLog.Warning("斧角力失败保底")
        self._proxy:CastActionEx(self._uuid, 1052079, 0, 5)
    end
end

function XCharR5Nanami2:XNpcChangeProtectorArgs(LauncherId, TargetId, Value, TotalValue)
    Base.XNpcChangeProtectorArgs(self, LauncherId, TargetId, Value, TotalValue)
    --XLog.Warning("TotalValue"..TotalValue)
    --XLog.Warning("Value"..Value)
    if TargetId == self._uuid and TotalValue > 0 then
        --XLog.Warning("添加弱霸体")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052388, 1)
    elseif TargetId == self._uuid and TotalValue == 0 then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052388, 0)
        --XLog.Warning("移除弱霸体")
    end
end

function XCharR5Nanami2:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    Base.OnNpcDodge(self, SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if (Type == 1) then
        --XLog.Warning("极限闪避成功:")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057025, 1)
    end
end

function XCharR5Nanami2:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    --XLog.Warning("怪物破韧时,超解值增加")
    if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052820, 3)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057017, 3)
    end
end

function XCharR5Nanami2:OnNpcODBreakAfter(targetUUID)
    --XLog.Warning("怪物break时，超解值增加")
    if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052820, 3)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057017, 3)
    end
end

function XCharR5Nanami2:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfNpcId()
    ----超解伤害修正
    if eventArgs.Id == 1057201 then
        --XLog.Warning("修正前："..eventArgs.PhysicalPermyriad)
        --XLog.Warning("能量点："..self.CustomPower2)
        local hasOverReleaseDamageModifyCoe, OverReleaseDamageModifyCoe = self:TryGetBBFloat(1057001)
        local hasCustomPower2, CustomPower2 = self:TryGetBBInt(1057002)
        local FinalDMGRate = math.floor(eventArgs.PhysicalPermyriad * (1 + (CustomPower2 * OverReleaseDamageModifyCoe)))
        self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, FinalDMGRate, eventArgs.ElementPermyriad,
            eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
        --XLog.Warning("修正后："..FinalDMGRate)
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffTableId table
---@param buffKinds number
function XCharR5Nanami2:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == SWORD_SHIELD_FORM_BUFF_ID then
        if self._talentSwordShieldForm == false then
            self:ExtendThunderWrathOnTransform()
        end
        self._talentSwordShieldForm = true
        self._proxy:SetBBInt(1, self._uuid, FORM_STATE_BB_KEY, buffId)
        self:RefreshFormSkillGroup(buffId)
    elseif buffId == AXE_FORM_BUFF_ID then
        if self._talentSwordShieldForm then
            self:ExtendThunderWrathOnTransform()
        end
        self._talentSwordShieldForm = false
        self._proxy:SetBBInt(1, self._uuid, FORM_STATE_BB_KEY, buffId)
        self:RefreshFormSkillGroup(buffId)
    end
    if buffId == 105217 or buffId == 105218 or buffId == 1057901 then
        self:UpdateChainsawSharpness()
    end
    if buffId == 105217 or buffId == 105218 or buffId == 1057904 then
        self:UpdateChainsawDamageReduction()
    end
    if buffId == SWORD_SKILL1_WINDOW_BUFF and self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
        self._proxy:SetSkillGroup(self._uuid, Ball1, 105709)
        self:RefreshSwordSkill1Countdown(true)
    end
    if buffId == SWORD_SKILL2_WINDOW_BUFF and self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
        --XLog.Warning("红球派生")
        self._proxy:SetSkillGroup(self._uuid, Ball2, 105711)
        self:RefreshSkill2Countdown(buffId)
    end
    if buffId == AXE_SKILL2_WINDOW_BUFF and self._proxy:CheckBuffByKind(self._uuid, AXE_FORM_BUFF_ID) then
        --XLog.Warning("斧红球派生")
        self._proxy:SetSkillGroup(self._uuid, Ball2, 105716)
        self:RefreshSkill2Countdown(buffId)
    end
    if buffId == 1057005 and self._proxy:CheckBuffByKind(self._uuid, AXE_FORM_BUFF_ID) then
        --XLog.Warning("龙车派生")
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105714)
    end
end

function XCharR5Nanami2:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == SHARPNESS_CAP_INIT_ID or buffId == SUPER_RELEASE_CAP_INIT_ID then
        -- 移除事件早于Kind索引清理，在下一次Update确认缺失后再补。
        self._pendingEnergyCapBuffCheck = true
    end
    if buffId == 1057901 then
        self:UpdateChainsawSharpness()
    end
    if buffId == 105218 or buffId == 1057904 then
        -- 移除事件早于Kind索引清理，直接清除，避免查询到正在移除的斧形态标记。
        self._chainsawReductionLevel = nil
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1057905, 0)
    end
    if buffId == SWORD_SKILL1_WINDOW_BUFF then
        self:RefreshSwordSkill1Countdown(false)
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105703)
        end
    end
    if buffId == SWORD_SKILL2_WINDOW_BUFF then
        self:ClearSkill2Countdown(buffId)
        --XLog.Warning("退出红球派生")
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105704)
        end
    end
    if buffId == AXE_SKILL2_WINDOW_BUFF then
        self:ClearSkill2Countdown(buffId)
        --XLog.Warning("退出斧红球派生")
        if self._proxy:CheckBuffByKind(self._uuid, 105218) then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105715)
        end
    end
    if buffId == 1057005 and self._proxy:CheckBuffByKind(self._uuid, AXE_FORM_BUFF_ID) then
        --XLog.Warning("退出龙车派生")
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105713)
    end
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR5Nanami2:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    -- 动作已提交且旧动作已退出；只提前对齐动画层，形态Buff和技能组仍由零秒帧事件处理。
    local animationLayer = WRESTLE_ACTION_ANIMATION_LAYERS[skillId]
    if animationLayer ~= nil then
        self._proxy:SetNpcAnimationLayer(self._uuid, animationLayer)
    end
end

function XCharR5Nanami2:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    if (skillId == 1052094 or skillId == 1052095) and not isAbort then
        -- 角力成功QTE施放后清空两种形态的三技能CD，不依赖FullChain天赋。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105790800, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105790900, 1)
    end

    if (skillId == 1057031 or skillId == 1057073) and not isAbort
        and self._proxy:CheckBuffByKind(self._uuid, 1057912) then
        self:ExtendBreakPursuitTalentBuffs()
    end

    local chainsawMissiles = CHAINSAW_ATTACK_MISSILES[skillId]
    if chainsawMissiles and self._proxy:CheckBuffByKind(self._uuid, 1057902) then
        local allowed = {}
        local released = {}
        for _, id in ipairs(chainsawMissiles) do
            self._proxy:RemoveCurrentNpcMissileByTemplateId(id)
            allowed[id] = true
            released[id] = false
        end
        self._chainsawFirstAttack = {
            ActionId = skillId,
            Missiles = chainsawMissiles,
            Allowed = allowed,
            Released = released,
            Hits = {},
        }
    end

    self:SkillCVCast(skillId, isAbort)

    self:UpdateFullChainTalent()
    -- FC内自身技能释放后补清剑盾/斧三技能组的CD。
    -- CastActionAfter早于技能Exec返回后的CD建立，下一次Update再清。
    if self._fcTalentActive then self._pendingFcCooldownClear = true end

    --[已废弃-待review] 极限技消耗已下沉基类XRelinkCharBase（Action表SkillType=60统一判定）
    --if skillId == self._LimitSkill1 or skillId == self._LimitSkill2 then
    --    self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 0)
    --end

    if skillId == 1057019 then
        --self.CustomPower2 = self._proxy:GetNpcAttribValue(self._uuid,ENpcAttrib.CustomEnergyGroup2)
        self._proxy:SetBBInt(1, self._uuid, 1057002,
            self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2))                                         --记录峰值
        --XLog.Warning("技能进入时能量点"..self.CustomPower2)
    end

    if skillId == 1057021 or skillId == 1057022 then
        --XLog.Warning("大招期间不被裁切")
        self._proxy:SetNpcDither(self._uuid, false)
    end

    if skillId == 1057013 then
        local Bufflevel = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) / 25
        --XLog.Warning("根据锋锐添加攻击加成效果")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057021, Bufflevel, 1)
    end

    if skillId == 1057014 then
        -- 盾斧变剑盾消耗全部锋锐；CastBefore 已供烈刃天赋保存变形前资源。
        local sharpness = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1)
        if sharpness > 0 then
            self._transformSharpnessConsumption = true
            self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1, -sharpness, 0)
            self._transformSharpnessConsumption = nil
        end
        --XLog.Warning("移除锋锐添加攻击加成效果")
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1057021, 0)
    end

    --角力相关技能进入
    if skillId == 1052044 then
        --XLog.Warning("角力僵持发生")
        --self:WrestleEnterCamera()--角力发生镜头
        self:WrestleEnterCameraNew() --角力发生新镜头
    end
    if skillId == 1052045 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052136, 1) --模拟扰动震屏
    end
    if skillId == 1052046 then
        --XLog.Warning("角力僵持失败")
        self:WrestleFailCameraNew()
    end
    if skillId == 1052047 then
        --XLog.Warning("角力僵持成功")
        --self:WrestleEndCamera()--角力退出镜头
        self:WrestleSuccessCameraNew()
    end

    if skillId == 1052049 then
        --XLog.Warning("支援角色响应")
        --self:SupportBlinkCamera()
    end
    if skillId == 1052052 then
        --XLog.Warning("终结角色响应")
        --self:SupportBlinkCamera()
        self:UltraBlinkCamera()
    end

    if skillId == 1052059 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052136, 1) --模拟扰动震屏
    end
    if skillId == 1052048 then
        local RandomInt = self._proxy:Random(1, 3)
        if RandomInt == 1 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052216, 1) --加速1.2
        elseif RandomInt == 2 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052217, 1) --加速1.3
        else
            --XLog.Warning("原速")
        end
    end
    if skillId == 1052069 then
        local RandomInt = self._proxy:Random(1, 4)
        if RandomInt == 1 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052218, 1) --减速0.8
        elseif RandomInt == 2 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052219, 1) --减速0.85
        elseif RandomInt == 3 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052220, 1) --减速0.7
        else
            --XLog.Warning("原速2")
        end
    end
    if skillId == 1052058 then
        self:WrestleEnterCameraNew()
        --XLog.Warning("角力僵持发生，斧")
    end
    if skillId == 1052060 then
        --XLog.Warning("角力僵持失败，斧")
        self:WrestleFailCameraNew()
    end
    if skillId == 1052061 then
        --XLog.Warning("角力僵持成功，斧")
        self:WrestleSuccessCameraNew()
    end
    if skillId == 1052071 then
        --XLog.Warning("测试瞬移流程镜头")
        self:SupportBlinkCamera()
    end
    if skillId == 1052076 then
        -- XLog.Warning("测试瞬移流程镜头")
        self:SupportBlinkCamera()
    end

    self._skillTimer = 0
end

function XCharR5Nanami2:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    local chainsawMissiles = CHAINSAW_ATTACK_MISSILES[skillId]
    if chainsawMissiles then
        for _, id in ipairs(chainsawMissiles) do
            self._proxy:RemoveCurrentNpcMissileByTemplateId(id)
        end
        if self._chainsawFirstAttack and self._chainsawFirstAttack.ActionId == skillId then
            self._chainsawFirstAttack = nil
        end
    end
    if skillId == 1057015 or skillId == 1057016 or skillId == 1057017 or skillId == 1057018 then
        --XLog.Warning("斧攻击退出增加标记")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057007, 1, 1)
    end

    if skillId == 1057026 then
        --XLog.Warning("闪避反击退出处理隐藏")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105203, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105204, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105202, 1)
    end

    if skillId == 1057021 or skillId == 1057022 then
        --XLog.Warning("裁切还原")
        self._proxy:SetNpcDither(self._uuid, true)
    end

    if skillId == 1052053 then
        --XLog.Warning("剑盾终结攻击退出处理隐藏")
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105203, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105204, 1)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105202, 1)
        end
    end

    self._skillTimer = 0
    self._WrestleInputCount = 0
end

---@param skillId number
---@param isAbort boolean
function XCharR5Nanami2:SkillCVCast(skillId, isAbort)
    --[已废弃-待review] 极限技和破韧追击改为帧事件通知，全队统一播放，不再本端直放。
    -- if not isAbort then
    --     if skillId == self._LimitSkill1 or skillId == self._LimitSkill2 then
    --         self._proxy:ApplyMagic(self._uuid, self._uuid, LIMIT_SKILL_CV_MAGIC, 1)
    --     elseif skillId == 1057031 or skillId == 1057073 then
    --         self._proxy:ApplyMagic(self._uuid, self._uuid, BREAK_PURSUIT_CV_MAGIC, 1)
    --     end
    -- end
    --cv语音播放
    --剑盾大招
    if skillId == 1057021 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052500, 1)
    end
    --盾斧大招
    if skillId == 1057022 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052501, 1)
    end
    --超解
    if skillId == 1057019 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052507, 1)
    end
    --龙车起始（仅1057）
    if skillId == 1057028 or skillId == 1057076 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052504, 1)
    end
    --龙车结束（仅1057）
    if skillId == 1057030 or skillId == 1057078 then
        local index = math.random(1, 2)
        local magicid = 1052511
        if index == 2 then
            magicid = 1052512
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1)
    end
    --切盾斧随机语音
    if skillId == 1057013 then
        local index = math.random(1, 2)
        local magicid = 1052503
        if index == 2 then
            magicid = 1052505
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1)
    end
    --切剑盾随机语音
    if skillId == 1057014 then
        local index = math.random(1, 2)
        local magicid = 1052502
        if index == 2 then
            magicid = 1052512
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1)
    end
    --普攻语音
    if skillId == 1057001 or skillId == 1057015 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052508, 1)
    end
    --剑盾普攻4随机语音
    if skillId == 1057004 then
        local index = math.random(1, 2)
        local magicid = 1052511
        if index == 2 then
            magicid = 1052512
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1)
    end
    --盾斧普攻3概率语音
    if skillId == 1057017 then
        local index = math.random(1, 2)
        if index == 2 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052511, 1)
        end
    end
    --盾斧普攻4概率语音
    if skillId == 1057018 then
        local index = math.random(1, 2)
        if index == 2 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052512, 1)
        end
    end
end

--region 按键测试逻辑
function XCharR5Nanami2:TestInputLogic()
    if self._proxy:IsKeyDown(ENpcOperationKey.Ball4) then
        --测试技能释放
        local testskill = 1057031
        XLog.Warning("放技能看效果:" .. testskill)
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastAction(self._uuid, testskill)
        --self._proxy:CastActionEx(self._uuid,testskill,0,5)
        --测试技能释放
    end

    if self._proxy:IsKeyDown(ENpcOperationKey.Ball5) then
        --self._proxy:SetPlayerButtonOpEnabled(ENpcOperationKey.RelinkBreakQte,self._uuid,false)
        --self._proxy:SetSkillGroup(self._uuid,ENpcOperationKey.Ball1,105211)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057111, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057112, 1)
        XLog.Warning("测试能量添加")
    end

    if self._proxy:IsKeyDown(ENpcOperationKey.Ball6) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057018, 1)
        XLog.Warning("测试添加镜头效果缓冲")
    end

    if self._proxy:IsKeyDown(ENpcOperationKey.Ball7) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052348, 1)
        XLog.Warning("破韧")
    end

    if self._proxy:IsKeyDown(ENpcOperationKey.Ball8) then
        XLog.Warning("怪物给予自己伤害")
        local npclist = self._proxy:GetNpcList()
        for _, npcuuid in apairs(npclist) do
            if npcuuid ~= self._uuid and not self._proxy:IsPlayerNpc(npcuuid) then
                XLog.Warning("怪物目标" .. npcuuid)
                self._proxy:ApplyMagic(npcuuid, self._uuid, 1052002, 1)
            end
        end
    end

    if self._proxy:IsKeyDown(ENpcOperationKey.Ball9) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057020, 1)
        XLog.Warning("测试添加镜头效果缓冲")
    end
end

--endregion


--region 自动连招内容
function XCharR5Nanami2:SkillAtuoCombo()
    --[[
    if self._proxy:CheckNpcCurrentAction(self._uuid,1052048) and self._skillTimer >= 0.8 then --剑盾角力攻击1完成时回到僵持循环的内容
        --XLog.Debug(self._skillTimer)
        self._proxy:AbortAction(self._uuid,true)
        self._proxy:CastActionEx(self._uuid,1052045,0,5)
        --XLog.Warning("完成攻击动作后回到僵持循环")
    end
--]]
    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052069) and self._skillTimer >= 0.6 then --剑盾角力攻击2完成时回到僵持循环的内容
        --XLog.Debug(self._skillTimer)
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 1052045, 0, 5)
        --XLog.Warning("完成攻击动作后回到僵持循环")
    end
    ----[[
    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052062) and self._skillTimer >= 0.8 then --斧角力攻击动作完成时回到僵持循环的内容
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 1052059, 0, 5)
        --XLog.Warning("斧完成攻击动作后回到僵持循环")
    end
    ----]]

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052052) and self._skillTimer >= 1 then
        self._proxy:AbortAction(self._uuid, true)
        --XLog.Warning("终结移动后攻击流程")
        local _, locktargetUUID = self._proxy:GetLockTarget(self._uuid)
        if locktargetUUID ~= 0 then
            self._proxy:CastActionToTargetEx(self._uuid, 1052053, locktargetUUID, 0, 5)
        else
            local searchtarget = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
            if searchtarget == 0 then
                return
            end
            self._proxy:SetSoftLock(self._uuid, searchtarget)
            local _, locktargetUUID = self._proxy:GetLockTarget(self._uuid)
            self._proxy:CastActionToTargetEx(self._uuid, 1052053, locktargetUUID, 0, 5)
        end
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052076) and self._skillTimer >= 0.9 then
        self._proxy:AbortAction(self._uuid, true)
        --XLog.Warning("斧终结移动后攻击流程")
        local _, locktargetUUID = self._proxy:GetLockTarget(self._uuid)
        if locktargetUUID ~= 0 then
            self._proxy:CastActionToTargetEx(self._uuid, 1052054, locktargetUUID, 0, 5)
        else
            local searchtarget = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
            if searchtarget == 0 then
                return
            end
            self._proxy:SetSoftLock(self._uuid, searchtarget)
            local _, locktargetUUID = self._proxy:GetLockTarget(self._uuid)
            self._proxy:CastActionToTargetEx(self._uuid, 1052054, locktargetUUID, 0, 5)
        end
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052047) and self._skillTimer >= 1.05 then
        --XLog.Warning("角力成功清除镜头")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1)
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052046) and self._skillTimer >= 0.7 then
        --XLog.Warning("角力失败清除镜头")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1)
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052060) and self._skillTimer >= 0.7 then
        --XLog.Warning("角力失败清除镜头")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1)
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052061) and self._skillTimer >= 0.95 then
        --XLog.Warning("角力失败清除镜头")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1)
    end
end

--endregion

--region 角力相关表现镜头
function XCharR5Nanami2:WrestleEnterCamera() --剑盾角力进入
    local _, npc = self._proxy:GetLockTarget()
    local _, angle = self._proxy:GetCameraPosInfo(self._uuid, npc)
    if angle >= 180 then
        self._WristleCameraAngle = 0
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052162, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052163, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052164, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052189, 1)
    else
        self._WristleCameraAngle = 1
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052162, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052163, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052164, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052189, 1)
    end
end

function XCharR5Nanami2:WrestleLoopingCamera()                  --剑盾角力持续中
    if not self._proxy:CheckBuffByKind(self._uuid, 1052165) then --排除重复进入导致的镜头效果问题
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052165, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052166, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052167, 1)
        --self._proxy:ApplyMagic(self._uuid,self._uuid,1052136,1) --模拟扰动震屏
    end
end

function XCharR5Nanami2:WrestleEndCamera() --剑盾角力成功
    --self._proxy:ApplyMagic(self._uuid,self._uuid,1052168,1)
    --self._proxy:ApplyMagic(self._uuid,self._uuid,1052169,1)
    --self._proxy:ApplyMagic(self._uuid,self._uuid,1052170,1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052172, 1)
end

function XCharR5Nanami2:WrestleEnterCameraNew() --角力进入新
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052313, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052314, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052315, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052316, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052317, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052318, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052319, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052320, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052321, 1)
end

function XCharR5Nanami2:WrestleFailCameraNew() --角力失败退出新
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052325, 1)
    --self._proxy:ApplyMagic(self._uuid,self._uuid,1052326,1)
end

function XCharR5Nanami2:WrestleSuccessCameraNew() --角力成功退出新
    --self._proxy:ApplyMagic(self._uuid,self._uuid,1052338,1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052168, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052169, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052170, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052172, 1)
end

--endregion

--region 镜头处理相关
function XCharR5Nanami2:SupportBlinkCamera() --支援位移镜头
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052341, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052342, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052343, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052344, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052345, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052346, 1)
end

function XCharR5Nanami2:UltraBlinkCamera() --终结位移镜头
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052390, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052391, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052392, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052393, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052394, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052395, 1)
end

--endregion

--region Update执行相关函数

function XCharR5Nanami2:CheckInputDuringAxeWrestle()
    if self.WrestleTarget == self._uuid then
        if self.AxeWrestleInput == true and self._proxy:IsKeyDown(ENpcOperationKey.RelinkQte) then
            if self._WrestleTimer >= 0.4 then
                --XLog.Warning("斧前顶镜头震动")
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052129, 1)
                self._WrestleInputCount = self._WrestleInputCount + 1
                self._WrestleTimer = 0
            end
            if self._WrestleInputCount < 3 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052361, 1) --火花
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052374, 1) --材质
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052378, 1) --爆发
            elseif self._WrestleInputCount < 6 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052362, 1) --火花
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052375, 1) --材质
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052378, 1) --爆发
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052363, 1) --火花
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052376, 1) --材质
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052379, 1) --爆发
            end
        end
    end
end

function XCharR5Nanami2:CheckMoveAddParticle()
    if self._proxy:CheckNpcFullActionState(self._uuid, ENpcAction.Move, -1) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105209, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105210, 1)
    elseif not self._proxy:CheckNpcFullActionState(self._uuid, ENpcAction.Jump, -1) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105209, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105210, 0)
    end
end

function XCharR5Nanami2:AxeHoldAttackEnhance()
    local Attackhold, Holdtime = self._proxy:IsKeyHold(ENpcOperationKey.Attack)
    local ChecktimingA = self._proxy:CheckActionTiming(self._uuid, 16)
    local ChecktimingB = self._proxy:CheckActionTiming(self._uuid, 17)
    local ChecktimingC = self._proxy:CheckActionTiming(self._uuid, 18)
    local AttackUp = self._proxy:IsKeyUp(ENpcOperationKey.Attack)
    if Attackhold and (ChecktimingA or ChecktimingB or ChecktimingC) then
        --XLog.Warning("测试命中slomo")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057107, 1)
    end
    if AttackUp and (ChecktimingA or ChecktimingB or ChecktimingC) then
        --XLog.Warning("测试抬起恢复")
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057108, 1)
    end
end

function XCharR5Nanami2:EnergyBarChangeColorCheck()
    if self.CustomEnergyGroup2Old ~= self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2) then
        self.CustomEnergyGroup2Old = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup2)
    end
    if self.CustomEnergyGroup2Old >= 300 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057018, 1)
        --XLog.Warning("处理超解值红字显示")
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057019, 1)
        --XLog.Warning("移除超解值红字显示")
    end
end

--endregion

--region 防御弹刀相关逻辑
function XCharR5Nanami2:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    -- 4.1：变形斩重弹刀成功，交给后续关键帧选择成功派生。
    if counterNpcUUID == self._uuid
        and self._proxy:CheckBuffByKind(self._uuid, 1057937)
        and self._proxy:CheckNpcCurrentAction(self._uuid, 1057013)
        and self:ContainsGameplayTag(counterTag,
            require("Enum/XGameplayTag").Missile_Parry_Counter_Heavy) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1057938, 1)
    end
    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052006) or self._proxy:CheckNpcCurrentAction(self._uuid, 1052024)
        or self._proxy:CheckNpcCurrentAction(self._uuid, 1052035) or self._proxy:CheckNpcCurrentAction(self._uuid, 1052036) then
        self._proxy:AbortAction(self._uuid, true)
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:CastActionEx(self._uuid, 1052040, 0.26, 3.83) --剑盾受击触发弹刀释放精确格挡
        elseif self._proxy:CheckBuffByKind(self._uuid, 105218) then
            self._proxy:CastActionEx(self._uuid, 1052043, 0, 2)    --斧受击触发弹刀释放精确格挡
        end
    end
end

--endregion

--region 角力监听节点(处理部分角力相关的保底内容)
function XCharR5Nanami2:OnNpcWrestleStart(launcherNpcUUID, targetNpcUUID, succeed)
    Base.OnNpcWrestleStart(self, launcherNpcUUID, targetNpcUUID, succeed)
    self.WrestleTarget = targetNpcUUID
    if targetNpcUUID ~= self._uuid then
        return
    end
    --使用旧有镜头设置
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052284, 1)
    --角力进入强制设置锁定目标
    self.LockTargetKeeper = self._proxy:GetLockTarget()
    --XLog.Warning("程序角力进入 "..self.LockTargetKeeper .. " launcherUUID" .. launcherNpcUUID .. " targetNpcUUID" .. targetNpcUUID)
    self._proxy:SetHardLockToPart(targetNpcUUID, launcherNpcUUID, self.LockPartForWrestle)
    --角力进入设置碰撞关闭
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105289, 1) --关闭碰撞
    --设置白龙不被裁切
    self._proxy:SetNpcDither(launcherNpcUUID, true)
    --移除斧形态offset内容
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052371, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052372, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052373, 1)
    --角力进入隐藏小飞机
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052380, 1)
    --斧角力进入开启角力输入监听
    if self._proxy:CheckBuffByKind(self._uuid, 105218) then
        self.AxeWrestleInput = true
    end
end

function XCharR5Nanami2:OnNpcWrestlePursuit(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestlePursuit(self, launcherNpcUUID, targetNpcUUID)
    --XLog.Warning("角力失败")
    self.WrestleTarget = 0
    if targetNpcUUID ~= self._uuid then
        return
    end
    --延时移除角力镜头参数
    self._proxy:AddTimerTask(0.5, function()
        self._proxy:RemoveBuffByKindAndCount(targetNpcUUID, 1052284, 0)
    end)
    self.AxeWrestleInput = false
    --角力退出还原锁定配置
    self._proxy:SetHardLock(targetNpcUUID, self.LockTargetKeeper)
    --设置白龙不被裁切
    self._proxy:SetNpcDither(launcherNpcUUID, false)
    --角力退出开启碰撞
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105290, 1) --开启碰撞
    --角力退出显示小飞机
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052381, 1)
    --角力失败隐藏材质效果
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052377, 1) --角力失败移除斧材质
    self.LockTargetKeeper = 8001001
end

function XCharR5Nanami2:OnNpcWrestleReversal(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestleReversal(self, launcherNpcUUID, targetNpcUUID)
    --XLog.Warning("角力成功")
    self.WrestleTarget = 0
    if targetNpcUUID ~= self._uuid then
        return
    end
    --延时移除角力镜头参数
    self._proxy:AddTimerTask(1.5, function()
        self._proxy:RemoveBuffByKindAndCount(targetNpcUUID, 1052284, 0)
    end)
    self.AxeWrestleInput = false
    --角力退出还原锁定配置
    self._proxy:SetHardLock(targetNpcUUID, self.LockTargetKeeper)
    --设置白龙不被裁切
    self._proxy:SetNpcDither(launcherNpcUUID, false)
    --角力退出开启碰撞
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105290, 1) --开启碰撞
    --角力退出显示小飞机
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052381, 1)
    self.LockTargetKeeper = 8001001
end

--endregion

--region 特殊保底用
function XCharR5Nanami2:OnEnterJumpWeaponHide() --进跳跃隐藏
    Base.OnEnterJumpWeaponHide(self._uuid)
    --XLog.Warning("跳跃隐藏")
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052276, 1)
    if self._proxy:CheckBuffByKind(self._uuid, 105217) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105200, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052277, 1)

        self._proxy:ApplyMagic(self._uuid, self._uuid, 105201, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052278, 1)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105202, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052279, 1)
    end
end

function XCharR5Nanami2:OnExitJumpWeaponShow() -- 出跳跃显示
    Base.OnExitJumpWeaponShow(self._uuid)
    --XLog.Warning("离开跳跃显示")
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052276, 0)
    if self._proxy:CheckBuffByKind(self._uuid, 105217) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105203, 1)

        self._proxy:ApplyMagic(self._uuid, self._uuid, 105204, 1)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105205, 1)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

---@return XBuff|false
function XCharR5Nanami2:GetThunderWrathBuff()
    -- Copy为组件复用的缓冲列表，只在本次只读查找中使用，不能跨回调保存。
    local buffs = self._proxy.Level:GetActor(self._uuid).BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff.Template.Id == THUNDER_WRATH_BUFF_ID then
            return buff
        end
    end
    return false
end

---@param seconds number 本次新增秒数。
---@param allowCreate boolean 是否允许消费超解值获得新的雷霆之怒。
function XCharR5Nanami2:AddThunderWrathTime(seconds, allowCreate)
    local buff = self:GetThunderWrathBuff()
    if buff then
        self:UpdateThunderWrathTime(buff, seconds, allowCreate, false)
    elseif allowCreate then
        self._proxy:ApplyMagic(self._uuid, self._uuid, THUNDER_WRATH_BUFF_ID, 1, 0, 1)
        local createdBuff = self:GetThunderWrathBuff()
        if createdBuff then
            self:UpdateThunderWrathTime(createdBuff, seconds, allowCreate, true)
        else
            XLog.Error("[雷霆之怒1057914] 添加Buff失败，无法保存本次时长。", self._uuid)
        end
    end
end

---@param buff XBuff 本次查询到的Buff，不跨回调保存。
---@param seconds number 本次新增秒数。
---@param allowCreate boolean 是否允许消耗超解值获得新的持续时间。
---@param created boolean 是否为本次刚添加的Buff。
function XCharR5Nanami2:UpdateThunderWrathTime(buff, seconds, allowCreate, created)
    local duration = buff.Duration
    local age = max(0, buff.ElapsedTime - buff.Delay)
    if created then
        duration = 0
    elseif duration < 0 then
        local hasUUID, savedUUID = self._proxy:TryGetBBInt(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY)
        local hasDuration, savedDuration = self._proxy:TryGetBBFloat(1, self._uuid, THUNDER_WRATH_DURATION_BB_KEY)
        if hasUUID and savedUUID == buff.Id and hasDuration and savedDuration >= 0 then
            -- 历史时长只在本地绝对恢复，不能当作新增时间广播给未掉线的镜像端。
            buff:SetDuration(savedDuration)
            duration = buff.Duration
        elseif hasUUID and savedUUID == buff.Id and hasDuration and savedDuration == -1 then
            -- 显式直接授予的永久Buff保持原语义，不把它误当作丢失时长的旧快照。
            return
        elseif allowCreate then
            -- 旧快照没有总时长，只保留本次真实新获得的秒数，不猜测原来的剩余时间。
            duration = age
            buff:SetDuration(duration)
        else
            return
        end
    end
    if not created and duration <= age then
        if not allowCreate then
            return
        end
        duration = age
    end
    -- 当前SetBuffTime也是累加；只同步本次真实追加时间，保留引擎同步的ElapsedTime。
    self._proxy:SetBuffTimeByTemplateId(THUNDER_WRATH_BUFF_ID, duration + seconds - buff.Duration, 0, 0)
    self._proxy:SetBBFloat(1, self._uuid, THUNDER_WRATH_DURATION_BB_KEY, buff.Duration)
    self._proxy:SetBBInt(1, self._uuid, THUNDER_WRATH_UUID_BB_KEY, buff.Id)
end

function XCharR5Nanami2:RecoverFullChainTalentWindow()
    -- 接口返回即时上下文；只在获得控制权及首次Update/回能时读取，不跨回调保存或逐帧创建。
    local context = self._proxy:GetFullChainContext()
    self._fcTalentWindow = context ~= nil and context.CurFullChainState:GetHashCode() == FULL_CHAIN_HYPER_COMPUTE_STATE
    self._pendingFcWindowRecovery = false
    if not self._fcTalentWindow then
        self._fcSuperReleaseRemainder = 0
    end
end

-- 剑盾1与技能2分别按各自派生Buff的实际剩余时间显示，重连时不重置窗口。
---@param buffId number 派生窗口标记。
---@return number 剩余秒数，无有效窗口时为0。
function XCharR5Nanami2:GetSkillWindowRemainingTime(buffId)
    local buffs = self._proxy.Level:GetActor(self._uuid).BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if not buff.IsEnd and buff.Template.Id == buffId and buff.Duration >= 0 then
            return buff.Duration + buff.Delay - buff.ElapsedTime
        end
    end
    return 0
end

-- 只控制剑盾1的按钮提示，不占用斧1或技能2的倒计时。
---@param showWindow boolean 是否显示剑盾1的派生窗口。
function XCharR5Nanami2:RefreshSwordSkill1Countdown(showWindow)
    if showWindow and IsClient and self._uuid == self._localNpc then
        local remaining = self:GetSkillWindowRemainingTime(SWORD_SKILL1_WINDOW_BUFF)
        if remaining > 0 then
            self._proxy:StartButtonCountDown(self._uuid, Ball1, remaining)
            self._swordSkill1CountdownOwned = true
            return
        end
    end
    if self._swordSkill1CountdownOwned then
        self._proxy:ClearButtonCountDown(self._uuid, Ball1)
        self._swordSkill1CountdownOwned = false
    end
end

-- 剑盾2和斧2共用一个按钮。旧形态的移除回调只能清自己的倒计时。
---@param buffId? number 指定派生Buff；失去控制时不指定，清当前窗口。
function XCharR5Nanami2:ClearSkill2Countdown(buffId)
    local owner = self._skill2CountdownBuff
    if owner and (not buffId or owner == buffId) then
        self._proxy:ClearButtonCountDown(self._uuid, Ball2)
        self._skill2CountdownBuff = false
    end
end

-- 开窗和重连都使用当前派生Buff的剩余时间，显示不改变派生时长或技能冷却。
---@param buffId number 当前形态的技能2派生Buff。
function XCharR5Nanami2:RefreshSkill2Countdown(buffId)
    if not IsClient or self._uuid ~= self._localNpc then
        return
    end
    local remaining = self:GetSkillWindowRemainingTime(buffId)
    if remaining > 0 then
        self._proxy:StartButtonCountDown(self._uuid, Ball2, remaining)
        self._skill2CountdownBuff = buffId
    else
        self:ClearSkill2Countdown()
    end
end

function XCharR5Nanami2:InitFormRecovery()
    self._proxy:RegisterBBSync(1, self._uuid, FORM_STATE_BB_KEY)
    if self._proxy:CheckBuffByKind(self._uuid, AXE_FORM_BUFF_ID) then
        self._proxy:SetBBInt(1, self._uuid, FORM_STATE_BB_KEY, AXE_FORM_BUFF_ID)
    elseif self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
        self._proxy:SetBBInt(1, self._uuid, FORM_STATE_BB_KEY, SWORD_SHIELD_FORM_BUFF_ID)
    end
    local hasForm, formBuffId = self._proxy:TryGetBBInt(1, self._uuid, FORM_STATE_BB_KEY)
    self._pendingFormRecovery = true
    self._talentSwordShieldForm = hasForm and formBuffId == SWORD_SHIELD_FORM_BUFF_ID
end

---@param formBuffId number
function XCharR5Nanami2:RefreshFormSkillGroup(formBuffId)
    if formBuffId == AXE_FORM_BUFF_ID then
        self._proxy:SetNpcAnimationLayer(self._uuid, 1)
        -- 清理剑盾派生及其天赋强化标记，避免旧回调或重连把剑盾技能组挂回斧形态。
        self:RefreshSwordSkill1Countdown(false)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, SWORD_SKILL1_WINDOW_BUFF, 0)
        self:ClearSkill2Countdown(SWORD_SKILL2_WINDOW_BUFF)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, SWORD_SKILL2_WINDOW_BUFF, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052834, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052835, 0)
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, 105710) --切换技能组3
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105713) --切换技能组为龙车1
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105715) --切换技能组为斧红球
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052359, 1, 0, 1) --常驻fov增加
    elseif formBuffId == SWORD_SHIELD_FORM_BUFF_ID then
        self._proxy:SetNpcAnimationLayer(self._uuid, 0)
        -- 清理斧形态派生；同形态恢复时不清理当前仍有效的记录。
        self:ClearSkill2Countdown(AXE_SKILL2_WINDOW_BUFF)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, AXE_SKILL2_WINDOW_BUFF, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1057005, 0)
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball3, 105705) --切换技能组3
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105703) --还原技能组1
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105704) --还原技能组2
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052360, 1, 0, 1) --移除常驻fov增加
    end
end

function XCharR5Nanami2:ReconnectedCheckSkillGroup()
    local hasForm, formBuffId = self._proxy:TryGetBBInt(1, self._uuid, FORM_STATE_BB_KEY)
    if not hasForm or formBuffId ~= SWORD_SHIELD_FORM_BUFF_ID and formBuffId ~= AXE_FORM_BUFF_ID then
        return
    end
    -- 先对齐形态记录，补标记产生的新增事件不应结算变形延长雷怒。
    self._talentSwordShieldForm = formBuffId == SWORD_SHIELD_FORM_BUFF_ID
    if self._proxy:CheckBuffByKind(self._uuid, formBuffId) then
        self:RefreshFormSkillGroup(formBuffId)
    else
        -- 不携带技能来源，避免下次获得控制权时再次被清除。
        self._proxy:ApplyMagic(self._uuid, self._uuid, formBuffId, 1, 0, 1)
    end
    -- 只恢复仍然存在且属于当前形态的派生，不重新授予派生Buff。
    if formBuffId == SWORD_SHIELD_FORM_BUFF_ID then
        if self._proxy:CheckBuffByKind(self._uuid, SWORD_SKILL1_WINDOW_BUFF) then
            self._proxy:SetSkillGroup(self._uuid, Ball1, 105709)
            self:RefreshSwordSkill1Countdown(true)
        else
            self:RefreshSwordSkill1Countdown(false)
        end
        if self._proxy:CheckBuffByKind(self._uuid, SWORD_SKILL2_WINDOW_BUFF) then
            self._proxy:SetSkillGroup(self._uuid, Ball2, 105711)
            self:RefreshSkill2Countdown(SWORD_SKILL2_WINDOW_BUFF)
        else
            self:ClearSkill2Countdown()
        end
    else
        if self._proxy:CheckBuffByKind(self._uuid, 1057005) then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball1, 105714)
        end
        if self._proxy:CheckBuffByKind(self._uuid, AXE_SKILL2_WINDOW_BUFF) then
            self._proxy:SetSkillGroup(self._uuid, Ball2, 105716)
            self:RefreshSkill2Countdown(AXE_SKILL2_WINDOW_BUFF)
        else
            self:ClearSkill2Countdown()
        end
    end
end

--endregion
return XCharR5Nanami2
