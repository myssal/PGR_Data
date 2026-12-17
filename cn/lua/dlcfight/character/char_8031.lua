--v45
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8031 : XHaru20MonsterBase
---@field _topHpGlobalUiRestored boolean 是否已清除旧召唤物残留的全局顶部血条隐藏位
---@field private _cameraHardLockTargetUID number 本端硬锁本Boss时的搜索目标UID，0表示未硬锁本Boss
---@field private _cameraUnlockedPlayerUUID number 主动解锁后使用平地中距镜头的本端玩家UUID，0表示使用原分档
---@field _cameraUpdateTime number
---@field _lockUiHidden boolean 是否已成功提交本客户端的单目标锁定图标隐藏请求
---@field _lockEffectPendingClear boolean 锁定变更后是否需在下一有效帧补清世界锁定特效
---@field _lastResilienceHitTime number 最后受击的战斗时间，-1表示尚未受击
---@field _resilienceUiState number 本客户端已提交的韧性条权限状态，0表示尚未提交
---@field _resilienceForceShowState number 本客户端已提交的韧性条强显状态，0表示尚未提交
---@field _cameraTargetUUID number
---@field _cameraBuffId number
---@field _hp70Protected boolean
---@field _hp35Protected boolean
---@field _defenseBuffRemoveTime number
---@field _pendingGuard boolean 是否待在下一有效帧进入格挡状态
---@field _pendingGuardTargetUUID number 格挡请求的伤害来源，0表示无待执行目标
---@field _vortexHitMissiles table<number, boolean>|false
---@field _vortexRemovalUUIDs number[]|false
---@field _twinParryHitStopTime number 合击顿帧Buff待添加的战斗时间，-1表示无待执行请求
---@field _twinParryHitStopUntil number 合击顿帧去重截止时间
---@field _phaseTimerStage number 0表示尚未开始，1至3对应三个阶段
---@field _phaseTimerStartTime number 当前阶段的起始NPC时间
---@field _phaseTimerTriggered boolean 当前阶段的释放标记是否已经处理
---@field _whaleSequenceActive boolean 是否仍在造鱼到回地的完整流程中
---@field _whaleCleanupPending boolean 已确认死亡或退出造鱼流程，待在安全更新中清理
---@field _whaleActionInterrupted boolean 造鱼动作疑似被中断，待事件栈结束后检查后续动作
---@field _whalePlayerUUID number 本次造鱼流程的主控玩家UUID，0表示尚未记录
---@field _whaleCleanupNpcUUIDs number[]|false 回收本Boss造鱼召唤物时复用的UUID缓冲
---@field private _normalBreakSuperArmorBlocked boolean 是否禁止破韧期间添加常驻霸体8038006
---@field private _restoreNormalBreakSuperArmor boolean 破韧进入前是否持有8038006，恢复结束后补回
local XChar8031 = XDlcScriptManager.RegCharScript(8031, "XChar8031", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcCalcDamageAfter = EWorldEvent.NpcCalcDamageAfter
local abs = math.abs
local Error = XLog.Error
local ipairs = ipairs
local floor = math.floor
local Debug = XLog.Debug
local max = math.max
local sqrt = math.sqrt
local IsDebug = XMain.IsDebug
local IsClient = XMain.IsClient
local Life = ENpcAttrib.Life
local pairs = pairs
local Missile = CS.StatusSyncFight.EActorType.Missile
local NpcAddBuff = EWorldEvent.NpcAddBuff
local Haru20ParrySuccess = EFightLuaEvent.Haru20ParrySuccess
local Npc = CS.StatusSyncFight.EActorType.Npc
local Success = CS.StatusSyncFight.EStateTreeForceEnterResult.Success
local Busy = CS.StatusSyncFight.EStateTreeForceEnterResult.Busy
local NpcDie = EWorldEvent.NpcDie
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcExitAction = EWorldEvent.NpcExitAction

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 仅修正后拉左右闪的远程弹；共享子弹在其他动作中仍沿用原生朝向。
local BODY_AIM_LEFT_ACTION_ID = 8031034
local BODY_AIM_RIGHT_ACTION_ID = 8031035
local BODY_AIM_MISSILE_ID = 8031014
local BODY_AIM_HEIGHT = 1.2
local BODY_AIM_DIRECTION_EPSILON = 0.000001
local VORTEX_ACTION_ID = 8031014
local VORTEX_MISSILE_ID = 8031011
local VORTEX_HIT_MARKER_BUFF_ID = 8031090
local VORTEX_EMPTY_LIFETIME = 3
local PARRY_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Sustain }
local PARRY_COUNTER_TAGS = {
    EGameplayTag.Missile_Parry_Counter_Heavy,
    EGameplayTag.Missile_Parry_Counter_Light,
    EGameplayTag.Missile_Parry_Counter_Medium,
}
---拼刀子弹合集
local PARRY_MISSILE_IDS = {
    [8031006] = true,
    [8031010] = true,
    [8031020] = true,
    [8031033] = true,
    [8031037] = true,
}
---拼刀成功标记
local PARRY_MARK_MAGIC_ID = 8020095
---通用拼刀效果
local PARRY_FEEDBACK_LAUNCH_ID = 8031000
local PARRY_FEEDBACK_MISSILE_ID = 8031100
local PARRY_HIT_STOP_MAGIC_ID = 8033101
-- 玩家拼刀确认成功后立即获得原生0.5秒无敌，自动到期移除。
local PARRY_INVINCIBLE_MAGIC_ID = 1000479
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5
-- 双子统一使用延迟顿帧Buff8033101，由PauseFrame执行顿帧，避免独立刷新导致单边漏停。
local TWIN_PARRY_HIT_STOP_MAGIC_ID = 8033101
-- 保留实际生效后的0.5秒去重窗口；新Buff8033101延迟0.2秒后暂停0.4秒。
local TWIN_PARRY_HIT_STOP_COOLDOWN = 0.5
local TWIN_CHAOS_NPC_ID = 8036
-- 四种指挥官模板共用脚本8037；事件识别与统一顿帧使用同一模板集合。
local TWIN_COMMANDER_NPC_IDS = {
    [8037] = true,
    [8049] = true,
    [8050] = true,
    [8065] = true,
}
-- 8031001～8031015 是相机参数 ID；镜头 Buff 使用独立的 8031101～8031115。
local CAMERA_BUFF_BASE_ID = 8031100
local CAMERA_NORMAL_KIND = 8031101
local CAMERA_OVERRIDE_KIND = 8031102
local CAMERA_OVERRIDE_BUFF_ID_1 = 8031116
local CAMERA_OVERRIDE_BUFF_ID_2 = 8031117
local CAMERA_OVERRIDE_BUFF_ID_3 = 8031118
local CAMERA_CLOSE_UP_BUFF_ID = 8031121
local CAMERA_OVERRIDE_EXTRA_FIRST_ID = 8031123
local CAMERA_OVERRIDE_EXTRA_LAST_ID = 8031139
local CAMERA_NON_BLOCKING_BUFF_ID = 8031136
local CAMERA_DISABLE_BUFF_ID = 8031120
-- 造鱼结束后原本经8031038恢复重力、移除无敌并回场地中心；中断时复用同一配置。
local WHALE_START_ACTION_ID = 8031021
local WHALE_LOOP_ACTION_ID = 8031022
local WHALE_END_ACTION_ID = 8031023
local WHALE_RETURN_ACTION_ID = 8031038
local WHALE_NPC_ID = 8035
local WHALE_LOCK_NPC_ID = 8038
local WHALE_PROJECTION_BUFF_ID = 8031079
local WHALE_CLEAR_PROJECTION_MAGIC_ID = 8031080
local WHALE_RESTORE_GRAVITY_MAGIC_ID = 8031005
local WHALE_REMOVE_INVINCIBLE_MAGIC_ID = 8031071
local WHALE_RETURN_MAGIC_ID = 8031059
local CAMERA_UPDATE_INTERVAL = 0.2
local CAMERA_UNLOCKED_TIER = 2 -- 平地中距
local HARD_LOCK_TARGET_TYPE = 2 -- ELockTargetType.HardLock；强制锁定类型为3
local CAMERA_NEAR_DISTANCE = 10
local CAMERA_FAR_DISTANCE = 25
local CAMERA_LEVEL_HEIGHT = 1.2
local CAMERA_HIGH_HEIGHT = 3.2
-- 仅隐藏当前8031实例的锁定图标，保留实际锁定和独立韧性条。
local MONSTER_UI_HIDE = 2
local MONSTER_UI_SHOW = 1
local MONSTER_UI_CONTROL_SOURCE = 8 -- EUiStateControlSource.Monster
local COMMON_TARGET_UI_TYPE = 30 -- EFightUiType.CommonTargetInfo。
local HARU2_TARGET_UI_TYPE = 46 -- EFightUiType.Haru2TargetInfo。
-- 100108使用UI资源组10，底层仍会创建这些不受Haru2图标权限控制的世界特效。
local SOFT_LOCK_START_EFFECT = "FxSuodibiaoji"
local SOFT_LOCK_LOOP_EFFECT = "FxSuodibiaojiLoop"
local HARD_LOCK_START_EFFECT = "FxSuodibiaojiRed"
local HARD_LOCK_LOOP_EFFECT = "FxSuodibiaojiRedLoop"
local RESILIENCE_HIT_SHOW_DURATION = 2
local RESILIENCE_FORCE_SHOW_ENABLE = 1
local RESILIENCE_FORCE_SHOW_RELEASE = 2
-- 受击窗口保留原生受击；格挡动作与减伤统一在本次普通伤害结算时触发。
local HIT_INTERRUPT_BUFF_ID = 8031009
local HIT_WINDOW_BUFF_MAGIC_ID = 8031082
local SUPER_ARMOR_BUFF_ID = 8038002
local DEFENSE_BUFF_ID = 8031011
local DEFENSE_BLOCK_BUFF_ID = 8031095
local DEFENSE_ACTION_ID = 8031028
local DEFENSE_STATE_ID = "803100100"
local DEFENSE_TARGET_NOTE_KEY = 8031028
local DEFENSE_BUFF_DURATION = 0.5
local DEFENSE_DAMAGE_MULTIPLIER = 0.5
local NORMAL_BREAK_STATE_BUFF_ID = 1000523
local NORMAL_BREAK_SUPER_ARMOR_BUFF_ID = 8038006
local NORMAL_BREAK_GRAVITY_RESET_MAGIC_ID = 8031005
local BROKEN_VULNERABLE_BUFF_ID = 8033001
local BROKEN_RECOVERY_IMMUNE_BUFF_ID = 1000418
-- 正式破韧只播放一次右轻受击（Hit2）；使用已有受击模板，不结算伤害、不附加位移或转向。
local NORMAL_BREAK_HIT_TEMPLATE_ID = 8031000
local NORMAL_BREAK_HIT_CONFIG_TYPE = CS.StatusSyncFight.EConfigHitType.HitRight
local NORMAL_BREAK_HIT_LOGIC_TYPE = CS.StatusSyncFight.LogicHitFSMType.None
local NORMAL_BREAK_HIT_ANIM_TYPE = CS.StatusSyncFight.EHitType.HitRight
local PHASE_TIMER_START_BUFF_ID = 8031089
local PHASE_ONE_MARKER_BUFF_ID = 8031091
local PHASE_TWO_MARKER_BUFF_ID = 8031092
local PHASE_ONE_READY_MAGIC_ID = 8031086
local PHASE_TWO_READY_MAGIC_ID = 8031087
local PHASE_THREE_READY_MAGIC_ID = 8031088
local PHASE_ONE_DELAY = 40
local PHASE_TWO_DELAY = 40
local PHASE_THREE_DELAY = 40
-- 普通伤害在扣血前触发一次阶段保底，分别记录两个血线是否已触发。
local INVINCIBLE_BUFF_ID = 7008001
local HP_GATES = {
    { Permille = 700, TriggeredKey = "_hp70Protected" },
    { Permille = 350, TriggeredKey = "_hp35Protected" },
}

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- 原生Quaternion字段按值接收，不持有Lua table；出生回调之间复用同一参数缓冲。
local _tempBodyAimRotation = { x = 0, y = 0, z = 0, w = 1 }
-- NpcBeHit的Vector2、Vector3参数按值转换；固定零值缓冲可跨回调复用，不持有实例状态。
---@type table<string, number>
local _tempNormalBreakHitDirection = { x = 0, y = 0 }
---@type table<string, number>
local _tempNormalBreakHitPosition = { x = 0, y = 0, z = 0 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---启用普通韧性，关闭 OD，保留受击、血量伤害等其他基础模块。
function XChar8031:OnConfig()
    -- 与本角色的拼刀条件一致，避免基类默认标签提前拒绝。
    local counterModule = self.moduleConfigs.CounterModule
    counterModule.TriggerTags = PARRY_TRIGGER_TAGS
    counterModule.CounterTags = PARRY_COUNTER_TAGS
    self.moduleConfigs.NormalBreakModule.Enabled = true
    self.moduleConfigs.OverDriveModule.Enabled = false
end

---脚本初始化入口：启动 Base 的 Awake → Config → Init 流程。
function XChar8031:ScriptInit()
    Base.ScriptInit(self)
    --添加免疫牵引
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000423, 0, 0, 0)
end

---基类完成仇恨模块初始化后，初始化镜头分档状态。
function XChar8031:OnInit()
    self._normalBreakSuperArmorBlocked = false
    self._restoreNormalBreakSuperArmor = false
    self._topHpGlobalUiRestored = false
    self:InitCameraLockState()
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._lastResilienceHitTime = -1
    self._resilienceUiState = 0
    self._resilienceForceShowState = 0
    self:UpdateResilienceUi()
    self._lockUiHidden = false
    self._lockEffectPendingClear = true
    if IsClient then
        self._proxy:RegisterEvent(EWorldEvent.LockTargetChanged)
        self._lockUiHidden = self._proxy:SetHaru2LockUiState(MONSTER_UI_HIDE, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end
    self._proxy:SetNpcOverDriveActive(self._uuid, false)
    self._cameraUpdateTime = 0
    self._cameraTargetUUID = 0
    self._cameraBuffId = 0
    self:InitWhaleSequenceTracking()
    self._hp70Protected = false
    self._hp35Protected = false
    self._pendingGuard = false
    self._pendingGuardTargetUUID = 0
    self._phaseTimerStage = 0
    self._phaseTimerStartTime = 0
    self._phaseTimerTriggered = false
    self._twinParryHitStopTime = -1
    self._twinParryHitStopUntil = 0
    self:RegisterLuaEvent(Haru20ParrySuccess)
    if not self._defenseBuffRemoveTime then
        self._defenseBuffRemoveTime = -1
    end
    if not self._vortexHitMissiles then
        self._vortexHitMissiles = {}
    end
    if not self._vortexRemovalUUIDs then
        self._vortexRemovalUUIDs = {}
    end
    self._proxy:RegisterEventByTarget(NpcAddBuff, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcRemoveBuff, self._uuid)
    self:RestoreVortexHitMarkers()
    self._proxy:RegisterEventByTarget(NpcCalcDamageAfter, self._uuid)
end

---每 0.2 秒检查一次；只在档位变化时切换 Buff，避免逐帧重复添加。
---@param dt number
function XChar8031:OnUpdate(dt)
    -- 只释放旧召唤物写入的Monster来源全局遮挡，保留演出等其他来源的UI控制。
    if IsClient and not self._topHpGlobalUiRestored then
        local uiManager = self._proxy.Level.Fight.UiManager
        if uiManager ~= nil then
            self._proxy:SetFightUiState(COMMON_TARGET_UI_TYPE, self._uuid, MONSTER_UI_CONTROL_SOURCE, MONSTER_UI_SHOW)
            self._proxy:SetFightUiState(HARU2_TARGET_UI_TYPE, self._uuid, MONSTER_UI_CONTROL_SOURCE, MONSTER_UI_SHOW)
            self._topHpGlobalUiRestored = true
        end
    end
    -- 事件内先清一次，下一有效帧再补清，避免C#与Lua事件分发顺序导致本帧重新创建。
    if IsClient and self._lockEffectPendingClear then
        self._lockEffectPendingClear = false
        self:ClearWorldLockEffects()
    end
    -- 韧性条独立于镜头节流，破韧切换和受击满2秒都在下一有效帧生效。
    self:UpdateResilienceUi()
    -- 格挡窗口独立于镜头节流，按自身逻辑时间在 0.5 秒后移除。
    local defenseBuffRemoveTime = self._defenseBuffRemoveTime
    if defenseBuffRemoveTime >= 0 and self._proxy:GetNpcTime(self._uuid) >= defenseBuffRemoveTime then
        self._defenseBuffRemoveTime = -1
        self._proxy:RemoveBuff(self._uuid, DEFENSE_BUFF_ID)
    end

    -- 三段倒计时独立于镜头节流，技能结束后的第一帧即可补发释放标记。
    self:UpdatePhaseTimer()
    -- 漩涡使用自身逻辑时间逐帧检查，不受镜头的 0.2 秒节流或提前返回影响。
    self:UpdateVortexLifetime(false)
    -- 热更时为已有实例补建解锁状态，并识别当前已存在的硬锁。
    if self._cameraHardLockTargetUID == nil then
        self:InitCameraLockState()
    end
    self._cameraUpdateTime = self._cameraUpdateTime + dt
    if self._cameraUpdateTime < CAMERA_UPDATE_INTERVAL then
        return
    end
    self._cameraUpdateTime = self._cameraUpdateTime % CAMERA_UPDATE_INTERVAL
    -- 按现有0.2秒节流重申权限，兼容UI重建或切阶段时隐藏权限被清空。
    if IsClient then
        self._lockUiHidden = self._proxy:SetHaru2LockUiState(MONSTER_UI_HIDE, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end
    self:TryApplyLowHpInvincibility()

    -- 镜头只跟随当前主控，不依赖Boss的最高仇恨目标；切人后解除旧角色的解锁档位。
    local proxy = self._proxy
    local target = proxy:GetLocalPlayerNpcId()
    if self._cameraUnlockedPlayerUUID ~= 0 and self._cameraUnlockedPlayerUUID ~= target then
        self._cameraUnlockedPlayerUUID = 0
    end
    local cameraTargetUUID = self._cameraTargetUUID
    local isTargetValid = target ~= 0 and proxy:CheckNpc(target) and not proxy:IsNpcDead(target)
    local isCameraTargetValid = cameraTargetUUID ~= 0 and proxy:CheckNpc(cameraTargetUUID)

    -- 只查询真实存在的目标；首次进入时旧镜头目标为0，不调用GetBuffStacks。
    if proxy:GetBuffStacks(self._uuid, CAMERA_DISABLE_BUFF_ID) > 0
        or isTargetValid and proxy:GetBuffStacks(target, CAMERA_DISABLE_BUFF_ID) > 0
        or isCameraTargetValid and proxy:GetBuffStacks(cameraTargetUUID, CAMERA_DISABLE_BUFF_ID) > 0 then
        self:ClearDisabledCameraBuffs(self._uuid)
        if isTargetValid and target ~= self._uuid then
            self:ClearDisabledCameraBuffs(target)
        end
        if isCameraTargetValid and cameraTargetUUID ~= self._uuid and cameraTargetUUID ~= target then
            self:ClearDisabledCameraBuffs(cameraTargetUUID)
        end
        -- 禁用结束后重新计算，不恢复已经清理的旧档位记录。
        self._cameraTargetUUID = 0
        self._cameraBuffId = 0
        return
    end

    if not isTargetValid then
        self:ClearCameraBuff()
        return
    end
    if cameraTargetUUID ~= 0 and cameraTargetUUID ~= target then
        self:ClearCameraBuff()
    end

    -- 接管期间清理普通档位并重置缓存，不打断仍存活的技能镜头。
    if self:HasOverrideCameraBuff(self._uuid) or self:HasOverrideCameraBuff(target) then
        self:ClearCameraBuff()
        if proxy:CheckBuffByKind(target, CAMERA_NORMAL_KIND) then
            proxy:RemoveBuff(target, CAMERA_NORMAL_KIND)
        end
        return
    end

    -- 所有接管Buff结束后，缓存已清空；按主控当前位置重新计算并恢复正常档位。
    local tier = self:GetCameraTier(target)
    if tier == 0 then
        self:ClearCameraBuff()
        return
    end
    local buffId = CAMERA_BUFF_BASE_ID + tier
    if target == self._cameraTargetUUID and buffId == self._cameraBuffId and proxy:GetBuffStacks(target, buffId) > 0 then
        return
    end

    self:ClearCameraBuff()
    proxy:ApplyMagic(self._uuid, target, buffId, 1, 0, 0)
    self._cameraTargetUUID = target
    self._cameraBuffId = buffId
end

---Boss 离场时清理玩家身上残留的镜头档位。
function XChar8031:OnTerminate()
    self:ClearWhaleCameraBuff(self._uuid)
    self:ClearWhaleCameraBuff(self._whalePlayerUUID or 0)
    self:ClearWhaleCameraBuff(self._proxy:GetLocalPlayerNpcId())
    self._whaleSequenceActive = false
    self._whaleCleanupPending = false
    self._whaleActionInterrupted = false
    self._whalePlayerUUID = 0
    self._whaleCleanupNpcUUIDs = false
    self._proxy:UnregisterEvent(NpcDie)
    self._proxy:UnregisterEvent(NpcCastActionBefore)
    self._proxy:UnregisterEvent(NpcExitAction)
    self._cameraHardLockTargetUID = 0
    self._cameraUnlockedPlayerUUID = 0
    if IsClient then
        self._proxy:UnregisterEvent(EWorldEvent.LockTargetChanged)
    end
    self._lockEffectPendingClear = false
    if IsClient then
        if self._resilienceUiState == MONSTER_UI_HIDE then
            self._proxy:SetHaru2ResilienceUiState(MONSTER_UI_SHOW, self._uuid, MONSTER_UI_CONTROL_SOURCE)
        end
        if self._resilienceForceShowState == RESILIENCE_FORCE_SHOW_ENABLE then
            self._proxy:SetHaru2ResilienceForceShow(self._uuid, RESILIENCE_FORCE_SHOW_RELEASE, MONSTER_UI_CONTROL_SOURCE)
        end
    end
    self._lastResilienceHitTime = -1
    self._resilienceUiState = 0
    self._resilienceForceShowState = 0
    if IsClient and self._lockUiHidden then
        self._proxy:SetHaru2LockUiState(MONSTER_UI_SHOW, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end
    self._lockUiHidden = false
    self._twinParryHitStopTime = -1
    self._twinParryHitStopUntil = 0
    self._defenseBuffRemoveTime = -1
    self._pendingGuard = false
    self._pendingGuardTargetUUID = 0
    self:UpdateVortexLifetime(true)
    self._vortexHitMissiles = false
    self._vortexRemovalUUIDs = false
    self._proxy:UnregisterEventByTarget(NpcCalcDamageAfter, self._uuid)
    self:ClearCameraBuff()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---动作事件只记录流程状态，不在技能分发栈中打断或传送。
---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XChar8031:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or self._whaleCleanupPending or not self:IsWhaleSequenceAction(skillActionId) or skillActionId == WHALE_RETURN_ACTION_ID then
        return
    end
    self._whaleSequenceActive = true
    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if playerUUID ~= 0 and self._proxy:CheckNpc(playerUUID) then
        self._whalePlayerUUID = playerUUID
    end
end

---正常切技也会先Abort旧动作；只记录疑似中断，在下一安全更新确认是否已衔接后续技能。
---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XChar8031:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not self._whaleSequenceActive or not self:IsWhaleSequenceAction(skillActionId) then
        return
    end
    if isAbort then
        self._whaleActionInterrupted = true
    elseif skillActionId == WHALE_RETURN_ACTION_ID and not self._whaleCleanupPending then
        self._whaleSequenceActive = false
        self._whaleActionInterrupted = false
        self._whalePlayerUUID = 0
    end
end

---仅主控或本次造鱼玩家死亡时取消流程，助战或召唤物死亡不触发。
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param rebootType number
---@param rebootId number
function XChar8031:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if self._whaleSequenceActive and isPlayer and (npcUUID == self._whalePlayerUUID or npcUUID == self._proxy:GetLocalPlayerNpcId()) then
        self._whaleCleanupPending = true
    end
end

---保留锁定表现清理；主动解除本Boss硬锁后，将本端玩家镜头保持在平地中距。
---@param lockTargetType number
---@param lastTargetUID number
---@param curTargetUID number
---@return nil
function XChar8031:OnLockTargetChanged(lockTargetType, lastTargetUID, curTargetUID)
    Base.OnLockTargetChanged(self, lockTargetType, lastTargetUID, curTargetUID)
    if not IsClient then
        return
    end
    local targetUID, actorUUID = self._proxy:GetLockTarget()
    local curLockTargetType = self._proxy:GetCurLockTargetType()
    -- 显式取消硬锁携带旧目标UID；被动失效通知或软锁取消不触发回档。
    if lockTargetType == HARD_LOCK_TARGET_TYPE and lastTargetUID ~= 0 and curTargetUID == 0
        and lastTargetUID == self._cameraHardLockTargetUID and curLockTargetType < HARD_LOCK_TARGET_TYPE then
        self._cameraUnlockedPlayerUUID = self._proxy:GetLocalPlayerNpcId()
        self._cameraUpdateTime = CAMERA_UPDATE_INTERVAL
    elseif targetUID ~= 0 and curLockTargetType >= HARD_LOCK_TARGET_TYPE then
        -- 重新硬锁或强制锁定后恢复原有距离、高度分档。
        self._cameraUnlockedPlayerUUID = 0
        self._cameraUpdateTime = CAMERA_UPDATE_INTERVAL
    end
    self._cameraHardLockTargetUID = 0
    if actorUUID == self._uuid and curLockTargetType == HARD_LOCK_TARGET_TYPE then
        self._cameraHardLockTargetUID = targetUID
    end
    if targetUID == 0 or actorUUID ~= self._uuid then
        return
    end
    self._lockUiHidden = self._proxy:SetHaru2LockUiState(MONSTER_UI_HIDE, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    self._lockEffectPendingClear = true
    self:ClearWorldLockEffects()
end

---原生出弹后、首次位移前修正初始方向，保留原子弹的出生位置、发射ID和技能来源。
---@param missileUUID number
function XChar8031:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    local proxy = self._proxy
    local found, missile = proxy.Level:TryGetActor(missileUUID)
    if not found or missile.ActorType ~= Missile or not missile.IsLocalControl or missile.Launcher == nil or missile.Launcher.UUID ~= self._uuid then
        return
    end
    if missile.Template.Id ~= BODY_AIM_MISSILE_ID or missile.SkillActionId ~= BODY_AIM_LEFT_ACTION_ID and missile.SkillActionId ~= BODY_AIM_RIGHT_ACTION_ID then
        return
    end
    local target = missile.UnifiedTarget
    if target == nil or not target.IsValid or not target.HasBelongingActor then
        return
    end
    local targetUUID = target.BelongingUUID
    if not proxy:CheckNpc(targetUUID) or not proxy:IsPlayerNpc(targetUUID) then
        return
    end
    local targetX, targetY, targetZ = proxy:GetNpcPositionOptimise(targetUUID)
    local position = missile.Position
    local directionX, directionY, directionZ = targetX - position.x, targetY + BODY_AIM_HEIGHT - position.y, targetZ - position.z
    local distance = sqrt(directionX * directionX + directionY * directionY + directionZ * directionZ)
    if distance <= BODY_AIM_DIRECTION_EPSILON then
        return
    end
    directionX, directionY, directionZ = directionX / distance, directionY / distance, directionZ / distance
    -- 与原生发射相同，计算从正Z轴到目标方向的最短旋转，不引入飞行过程中的追踪。
    local rotation = _tempBodyAimRotation
    if directionZ <= -1 + BODY_AIM_DIRECTION_EPSILON then
        rotation.x, rotation.y, rotation.z, rotation.w = 0, 1, 0, 0
    else
        local scale = sqrt(2 * (1 + directionZ))
        rotation.x, rotation.y, rotation.z, rotation.w = -directionY / scale, directionX / scale, 0, scale / 2
    end
    -- 当前版本没有子弹旋转代理；组件setter会同步碰撞节点，BornData同步保留修正后的出生朝向。
    missile.BornData.Rotation = rotation
    missile.MoveComponent.Rotation = rotation
end

---仅处理本Boss生成的8036及四种指挥官成功拼刀；请求合并到召唤者的同一更新点，不在双方脚本各自顿帧。
---@param eventType number
---@param eventArgs XHaru20ParryContext
function XChar8031:OnLuaEvent(eventType, eventArgs)
    Base.OnLuaEvent(self, eventType, eventArgs)
    if eventType ~= Haru20ParrySuccess or eventArgs.SourceType ~= "MissileCollision" then
        return
    end

    local found, triggerNpc = self._proxy.Level:TryGetActor(eventArgs.TriggerNpcUUID)
    if not found or triggerNpc.ActorType ~= Npc then
        return
    end
    local parent = triggerNpc.Parent
    local templateId = triggerNpc.Template.Id
    if not parent or parent.UUID ~= self._uuid or templateId ~= TWIN_CHAOS_NPC_ID and not TWIN_COMMANDER_NPC_IDS[templateId] then
        return
    end

    -- 去重仍按最终生效时刻判断；待执行记录只等事件退出，不再叠加Buff的0.2秒延迟。
    local hitStopTime = self._proxy:GetFightTime()
    if self._twinParryHitStopTime >= 0 or hitStopTime + PARRY_FEEDBACK_DELAY < self._twinParryHitStopUntil then
        return
    end
    self._twinParryHitStopTime = hitStopTime
end

---阶段标记重置计时；漩涡命中标记仍通过来源子弹 UUID 记录命中结果。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffTableId number
---@param buffKinds table
---@param buffUUID number
function XChar8031:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid then
        return
    end

    if buffTableId == NORMAL_BREAK_SUPER_ARMOR_BUFF_ID and self._normalBreakSuperArmorBlocked then
        self._proxy:RemoveBuff(npcUUID, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID)
        return
    end

    local stage = self._phaseTimerStage
    if buffTableId == PHASE_TIMER_START_BUFF_ID and stage == 0 then
        self._phaseTimerStage = 1
        self._phaseTimerStartTime = self._proxy:GetNpcTime(self._uuid)
        self._phaseTimerTriggered = false
    elseif buffTableId == PHASE_ONE_MARKER_BUFF_ID and stage == 1 then
        self._phaseTimerStage = 2
        self._phaseTimerStartTime = self._proxy:GetNpcTime(self._uuid)
        self._phaseTimerTriggered = false
    elseif buffTableId == PHASE_TWO_MARKER_BUFF_ID and stage and stage > 0 and stage < 3 then
        self._phaseTimerStage = 3
        self._phaseTimerStartTime = self._proxy:GetNpcTime(self._uuid)
        self._phaseTimerTriggered = false
    end

    if buffTableId ~= VORTEX_HIT_MARKER_BUFF_ID then
        return
    end

    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end

    local hasBuff, buff = npc.BuffComponent:GetBuffTable():TryGetValue(buffUUID)
    if hasBuff then
        self:MarkVortexHit(buff.Context.SourceMissileUuid)
    end
end

---8031082 结束后由其脚本添加格挡窗口；移除时限由角色持有，不随 Buff 销毁失效。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffTableId number
---@param buffKinds table
---@param buffUUID number
function XChar8031:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffTableId ~= HIT_WINDOW_BUFF_MAGIC_ID then
        return
    end

    self._defenseBuffRemoveTime = self._proxy:GetNpcTime(self._uuid) + DEFENSE_BUFF_DURATION
end

---受伤结算后立即检查血线；非伤害来源的血量变化由 OnUpdate 补充检查。
---@vararg any
function XChar8031:OnDamageReceived(...)
    Base.OnDamageReceived(self, ...)
    self:TryApplyLowHpInvincibility()
end

---普通破韧交由引擎处理；其他技能进行中拒绝格挡，格挡动作与空闲时沿用受击窗口。
---@param launcherUUID number
---@param targetUUID number
---@param hitType number
function XChar8031:OnHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnHitBegin(self, launcherUUID, targetUUID, hitType)
    if targetUUID ~= self._uuid then
        return
    end

    if IsClient then
        self._lastResilienceHitTime = self._proxy:GetFightTime()
        self:UpdateResilienceUi()
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 基类状态覆盖完整破韧生命周期；原生状态与标记同时保护事件切换期间的窗口。
    if self.isNormalBroken or proxy:GetNpcInBrokenState(npcUUID) or proxy:CheckBuffByKind(npcUUID, NORMAL_BREAK_STATE_BUFF_ID) then
        return
    end
    -- 正在释放格挡技能时不拒绝格挡；残留窗口仍不能抢占其他技能。
    local hasCurrentAction, currentActionId = proxy:TryGetCurrentAction(npcUUID)
    if hasCurrentAction and currentActionId ~= DEFENSE_ACTION_ID then
        return
    end
    if not proxy:CheckBuffByKind(npcUUID, SUPER_ARMOR_BUFF_ID) then
        proxy:ApplyMagic(npcUUID, npcUUID, HIT_WINDOW_BUFF_MAGIC_ID, 1, 0, 0)
    end

    if proxy:GetBuffStacks(npcUUID, DEFENSE_BUFF_ID) > 0 and proxy:GetBuffStacks(npcUUID, DEFENSE_BLOCK_BUFF_ID) == 0 then
        -- 保留格挡优先级；这里只等待伤害结算记录请求，不提前跳转状态树或执行普通受击中断。
        return
    end

    if proxy:GetBuffStacks(npcUUID, HIT_INTERRUPT_BUFF_ID) > 0 then
        -- 默认受击会在此事件结束后由引擎启动，无需手动切换动画。
        proxy:AbortAction(npcUUID, true)
    end
end

---普通伤害扣血前确认格挡请求并减伤；技能在下一有效帧交给状态树释放，再执行首次跨越血线的保底。
---@param eventArgs table
function XChar8031:AfterDamageCalc(eventArgs)
    Base.AfterDamageCalc(self, eventArgs)
    if not eventArgs or eventArgs.Target ~= self._uuid then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) then
        return
    end

    local physical = eventArgs.PhysicalDamage or 0
    local elemental = eventArgs.ElementDamage or 0
    -- 沿用普通伤害处理范围，真实伤害和混合伤害不进入格挡减伤及血线保底。
    if (eventArgs.RealDamage or 0) > 0 or (physical > 0 and elemental > 0) then
        return
    end
    local damage = physical + elemental
    if damage <= 0 then
        return
    end

    local canTriggerGuard, isGuarding = self:CanTriggerGuard()
    if canTriggerGuard then
        local defenseTargetUUID = eventArgs.Launcher or 0
        local defenseTargetValid = isGuarding
        if not isGuarding then
            defenseTargetValid = defenseTargetUUID ~= npcUUID and proxy:CheckNpc(defenseTargetUUID) and not proxy:IsNpcDead(defenseTargetUUID)
            -- 优先记录本次伤害发起者；无效时沿用最高仇恨目标，不跨回调保存伤害上下文。
            if not defenseTargetValid then
                defenseTargetUUID = self:GetMaxThreatNpc()
                defenseTargetValid = defenseTargetUUID ~= npcUUID and proxy:CheckNpc(defenseTargetUUID) and not proxy:IsNpcDead(defenseTargetUUID)
            end
            if defenseTargetValid then
                self._pendingGuardTargetUUID = defenseTargetUUID
                self._pendingGuard = true
            end
        end
        if defenseTargetValid then
            -- 状态树异步接管释放；本次减伤仍在扣血前结算，不能等待下一帧，也不跳过血线保底。
            physical = floor(physical * DEFENSE_DAMAGE_MULTIPLIER + 0.5)
            elemental = floor(elemental * DEFENSE_DAMAGE_MULTIPLIER + 0.5)
            damage = physical + elemental
            proxy:SetAfterDamageMagicContext(eventArgs.ContextId, physical, elemental, eventArgs.FinalHackDamage or 0)
        end
    end

    -- 护盾有伤害类型限制，护盾总值不能当作本次可抵扣量使用。
    if proxy:GetNpcProtector(npcUUID) > 0 then
        return
    end

    local maxHp = proxy:GetNpcAttribMaxValue(npcUUID, Life)
    local currentHp = proxy:GetNpcAttribValue(npcUUID, Life)
    if maxHp <= 0 or currentHp <= 0 then
        return
    end

    for _, gate in ipairs(HP_GATES) do
        -- 与状态树的千分比求值器一致：整数除法向下取整。
        local threshold = floor(maxHp * gate.Permille / 1000)
        -- 持有8031091时跳过70%保护；释放8031024或持有8031092时跳过35%保护，均不消耗首次触发标记。
        if not self[gate.TriggeredKey] and currentHp >= threshold and currentHp - damage <= threshold
            and (gate.Permille ~= 700 or proxy:GetBuffStacks(npcUUID, PHASE_ONE_MARKER_BUFF_ID) == 0)
            and (gate.Permille ~= 350 or not proxy:CheckNpcCurrentAction(npcUUID, 8031024) and proxy:GetBuffStacks(npcUUID, PHASE_TWO_MARKER_BUFF_ID) == 0) then
            local cappedDamage = currentHp - threshold
            proxy:SetAfterDamageMagicContext(eventArgs.ContextId, physical > 0 and cappedDamage or 0, elemental > 0 and cappedDamage or 0, eventArgs.FinalHackDamage or 0)
            self[gate.TriggeredKey] = true
            if proxy:GetBuffStacks(npcUUID, INVINCIBLE_BUFF_ID) == 0 then
                proxy:ApplyMagic(npcUUID, npcUUID, INVINCIBLE_BUFF_ID, 1, 0, 0)
            end
            return
        end
    end
end

---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8031:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 先禁止重挂，再移除霸体，避免破韧通知或移除回调立即把它加回来。
    if not self._normalBreakSuperArmorBlocked then
        self._restoreNormalBreakSuperArmor = self._proxy:GetBuffStacks(self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID) > 0
        self._normalBreakSuperArmorBlocked = true
    end
    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID)
    -- 保留基类破韧通知与标记，不添加通用瘫痪，让状态树继续战斗。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)
    self._pendingGuard = false
    self._pendingGuardTargetUUID = 0

    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:RemoveBuff(npcUUID, BROKEN_RECOVERY_IMMUNE_BUFF_ID)
    -- 本次伤害结算先于削韧；待执行请求已取消，已有格挡只中断该动作，不影响其他战斗技能。
    if proxy:CheckNpcCurrentAction(npcUUID, DEFENSE_ACTION_ID) then
        proxy:AbortAction(npcUUID, true)
    end

    if IsDebug then
        Debug("Char_8031 即将进入普通破韧")
    end
end

---破韧正式生效后添加易伤、刷新韧性条，并触发一次无位移的原生受击。
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8031:OnNormalBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNormalBrokenAfter(self, launcherUUID, targetUUID, magicId)
    if self._proxy:GetBuffStacks(self._uuid, BROKEN_VULNERABLE_BUFF_ID) == 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, BROKEN_VULNERABLE_BUFF_ID, 1, 0, 0)
    end
    self:UpdateResilienceUi()
    -- 仅控制端启动原生受击，镜像端沿用FSM同步；None逻辑受击不改变位置或朝向。
    local npc = self._proxy.Level:GetActor(self._uuid)
    if npc.IsLocalControl then
        -- 每次正式进入破韧仅由控制端给自身添加一次8031005，先恢复重力再触发受击。
        self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_GRAVITY_RESET_MAGIC_ID, 1)
        npc.HitComponent:NpcBeHit(NORMAL_BREAK_HIT_TEMPLATE_ID, NORMAL_BREAK_HIT_CONFIG_TYPE, NORMAL_BREAK_HIT_LOGIC_TYPE, NORMAL_BREAK_HIT_ANIM_TYPE, _tempNormalBreakHitDirection, _tempNormalBreakHitPosition, 0)
        if not npc.FSMComponent:IsNpcBeHit() then
            Error("[XChar8031] 正式破韧受击未进入，请检查免疫受击标记或投技状态", self._uuid, NORMAL_BREAK_HIT_TEMPLATE_ID)
        end
    end
end

---破韧恢复完成后移除易伤，并补回霸体 Buff 1000418。
---@param targetUUID number
function XChar8031:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self:UpdateResilienceUi()
    self._proxy:RemoveBuff(self._uuid, BROKEN_VULNERABLE_BUFF_ID)
    if self._proxy:GetBuffStacks(self._uuid, BROKEN_RECOVERY_IMMUNE_BUFF_ID) == 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, BROKEN_RECOVERY_IMMUNE_BUFF_ID, 1, 0, 0)
    end
    -- 到恢复完成才解除拦截，只补回本轮进入破韧前已有的常驻霸体。
    self._normalBreakSuperArmorBlocked = false
    if self._restoreNormalBreakSuperArmor then
        self._restoreNormalBreakSuperArmor = false
        if self._proxy:GetBuffStacks(self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID) == 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID, 1, 0, 0)
        end
    end
    if IsDebug then
        Debug("Char_8031 普通破韧恢复完成")
    end
end

---碰撞入口先检查拼刀子弹白名单；Buff 命中入口沿用基类条件。
---@param context XHaru20ParryContext
---@return boolean
function XChar8031:OnBeforeParry(context)
    if context.SourceType == "MissileCollision" then
        return PARRY_MISSILE_IDS[context.TriggerMissileTemplateId] == true
    end
    return Base.OnBeforeParry(self, context)
end

---仅在基类确认拼刀成功后，为本次成功拼刀的玩家添加0.5秒无敌。
---@param context XHaru20ParryContext
function XChar8031:OnAfterParry(context)
    Base.OnAfterParry(self, context)
    self._proxy:ApplyMagic(self._uuid, context.CounterNpcUUID, PARRY_INVINCIBLE_MAGIC_ID, 1)
end

---基类拼刀条件通过后执行原有反馈。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag userdata
---@param counterTag userdata
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
function XChar8031:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    --- 拼刀成立后先播放碰撞特效、顿帧和镜头反馈。
    self:PlayParryFeedback(counterNpcUUID, triggerMissileUUID)

    if triggerMissileUUID then
        self._proxy:DestroyMissileByUUID(triggerMissileUUID)
    end

    -- 通知状态树进入拼刀受击。
    self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_MARK_MAGIC_ID, 1, 0, 0)

    self._proxy:AbortAction(self._uuid, true)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---帧更新入口：转调 Base Update；镜头分档在 OnUpdate 中低频更新。
---@param dt number
function XChar8031:Update(dt)
    -- 兼容在场实例热更；安全更新先回收演出，随后基类才更新仇恨与镜头。
    if self._whaleSequenceActive == nil then
        self:InitWhaleSequenceTracking()
    end
    if self._whaleActionInterrupted == nil then
        self._whaleActionInterrupted = false
    end
    -- 死亡后NPC时间可能停在0；清理不计时，只要求事件分发已退出。
    self:UpdateWhaleSequenceCleanup()
    -- 类热更不会重跑已在场实例的OnInit；首次更新补齐新状态和监听，避免旧实例字段缺失。
    if self._twinParryHitStopTime == nil then
        self._twinParryHitStopTime = -1
        self._twinParryHitStopUntil = 0
        self:RegisterLuaEvent(Haru20ParrySuccess)
    end
    -- 独立于Boss自身动画时缓和镜头节流；子NPC从本Boss创建，其正常更新在召唤者之后。
    if self._twinParryHitStopTime >= 0 then
        local now = self._proxy:GetFightTime()
        if now >= self._twinParryHitStopTime then
            self._twinParryHitStopTime = -1
            if not self._proxy:IsNpcDead(self._uuid) then
                self:ApplyTwinParryHitStop()
                self._twinParryHitStopUntil = now + PARRY_FEEDBACK_DELAY + TWIN_PARRY_HIT_STOP_COOLDOWN
            end
        end
    end
    Base.Update(self, dt)
    -- 伤害事件已退出后才切树，避免在伤害分发栈内重建技能任务。
    if dt > 0 and self._pendingGuard then
        local defenseTargetUUID = self._pendingGuardTargetUUID
        self._pendingGuard = false
        self._pendingGuardTargetUUID = 0
        local canTriggerGuard, isGuarding = self:CanTriggerGuard()
        if canTriggerGuard and not isGuarding then
            self:EnterGuardState(defenseTargetUUID)
        end
    end
end

---交出控制权时取消尚未执行的格挡和合击顿帧；已触发的原生时间缩放自行到期。
function XChar8031:CancelControl()
    self._pendingGuard = false
    self._pendingGuardTargetUUID = 0
    self._twinParryHitStopTime = -1
    self._twinParryHitStopUntil = 0
    Base.CancelControl(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---禁用期间只移除8031101～8031115、8032101～8032115，不按共享Kind误删范围外的技能镜头。
---@param target number
---@return nil
function XChar8031:ClearDisabledCameraBuffs(target)
    local proxy = self._proxy
    local found, npc = proxy.Level:TryGetActor(target)
    if not found then
        return
    end

    local buffComponent = npc.BuffComponent
    for buffId = 8031101, 8031115 do
        if proxy:GetBuffStacks(target, buffId) > 0 then
            buffComponent:TryRemoveBuffByTemplateId(buffId)
        end
    end
    for buffId = 8032101, 8032115 do
        if proxy:GetBuffStacks(target, buffId) > 0 then
            buffComponent:TryRemoveBuffByTemplateId(buffId)
        end
    end
end

---初始化并监听全局动作/死亡事件；动作事件底层不派发到Npc个人通道。
---@return nil
function XChar8031:InitWhaleSequenceTracking()
    local proxy = self._proxy
    local hasAction, actionId = proxy:TryGetCurrentAction(self._uuid)
    self._whaleSequenceActive = hasAction and self:IsWhaleSequenceAction(actionId) and actionId ~= WHALE_RETURN_ACTION_ID or proxy:GetBuffStacks(self._uuid, WHALE_PROJECTION_BUFF_ID) > 0
    self._whaleCleanupPending = false
    self._whaleActionInterrupted = false
    self._whalePlayerUUID = 0
    if self._whaleSequenceActive then
        self._whalePlayerUUID = proxy:GetLocalPlayerNpcId()
    end
    if not self._whaleCleanupNpcUUIDs then
        self._whaleCleanupNpcUUIDs = {}
    end
    proxy:RegisterEvent(NpcDie)
    proxy:RegisterEvent(NpcCastActionBefore)
    proxy:RegisterEvent(NpcExitAction)
end

---回地技能只在已进入造鱼流程后属于本次清理链，不单独开启造鱼追踪。
---@param actionId number
---@return boolean
function XChar8031:IsWhaleSequenceAction(actionId)
    return actionId == WHALE_START_ACTION_ID or actionId == WHALE_LOOP_ACTION_ID or actionId == WHALE_END_ACTION_ID or actionId == WHALE_RETURN_ACTION_ID
end

---造鱼取消或离场时清除技能镜头组，覆盖Buff挂在Boss、旧主控或当前主控的情况。
---@param npcUUID number
---@return nil
function XChar8031:ClearWhaleCameraBuff(npcUUID)
    if npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) and self._proxy:CheckBuffByKind(npcUUID, CAMERA_OVERRIDE_KIND) then
        self._proxy:RemoveBuff(npcUUID, CAMERA_OVERRIDE_KIND)
    end
end

---只有确认死亡或实际退出造鱼链才清理；玩家短暂缺失不等于死亡，切技Abort也不等于取消。
---@return nil
function XChar8031:UpdateWhaleSequenceCleanup()
    if not self._whaleSequenceActive then
        return
    end
    local proxy = self._proxy
    local playerUUID = proxy:GetLocalPlayerNpcId()
    local playerExists = playerUUID ~= 0 and proxy:CheckNpc(playerUUID)
    if playerExists then
        if proxy:IsNpcDead(playerUUID) then
            self._whaleCleanupPending = true
        end
    elseif self._whalePlayerUUID ~= 0 and proxy:CheckNpc(self._whalePlayerUUID) and proxy:IsNpcDead(self._whalePlayerUUID) then
        -- 主控UUID短暂缺失时，只认已记录玩家的明确死亡；已回收的死亡由NpcDie事件锁存。
        self._whaleCleanupPending = true
    end
    if not self._whaleCleanupPending and self._whaleActionInterrupted then
        self._whaleActionInterrupted = false
        local hasAction, actionId = proxy:TryGetCurrentAction(self._uuid)
        if not hasAction or not self:IsWhaleSequenceAction(actionId) then
            self._whaleCleanupPending = true
        end
        -- 21→22、22重入/转23以及回地衔接：新动作已提交，不删除投影或打断它。
    end
    if not self._whaleCleanupPending then
        if playerExists then
            self._whalePlayerUUID = playerUUID
        end
        return
    end

    -- 先关闭本次流程，清理请求保留到最后，避免同步事件重新开启造鱼。
    self._whaleSequenceActive = false
    self._whaleActionInterrupted = false
    self._pendingGuard = false
    self._pendingGuardTargetUUID = 0
    self._twinParryHitStopTime = -1
    self._twinParryHitStopUntil = 0
    self:ClearWhaleCameraBuff(self._uuid)
    self:ClearWhaleCameraBuff(self._whalePlayerUUID)
    self:ClearWhaleCameraBuff(playerUUID)
    self:ClearWhaleCameraBuff(self._cameraTargetUUID)
    self:ClearCameraBuff()
    self._whalePlayerUUID = 0

    if not proxy:CheckNpc(self._uuid) or proxy:IsNpcDead(self._uuid) then
        self._whaleCleanupPending = false
        return
    end
    local hasAction, actionId = proxy:TryGetCurrentAction(self._uuid)
    if hasAction and self:IsWhaleSequenceAction(actionId) then
        proxy:AbortAction(self._uuid, true)
    end

    -- 只回收本Boss的造鱼召唤物，不枚举全场，也不销毁其他角色的同模板单位。
    local found, npc = proxy.Level:TryGetActor(self._uuid)
    if found then
        local removalUUIDs = self._whaleCleanupNpcUUIDs
        local removalCount = 0
        local children = npc.Children:GetEnumerator()
        while children:MoveNext() do
            local child = children.Current
            if child.ActorType == Npc and child.IsLocalControl then
                local templateId = child.Template.Id
                if templateId == WHALE_NPC_ID or templateId == WHALE_LOCK_NPC_ID or templateId == TWIN_CHAOS_NPC_ID or TWIN_COMMANDER_NPC_IDS[templateId] then
                    removalCount = removalCount + 1
                    removalUUIDs[removalCount] = child.UUID
                end
            end
        end
        children:Dispose()
        for index = 1, removalCount do
            local childUUID = removalUUIDs[index]
            removalUUIDs[index] = nil
            proxy:DestroyNpc(childUUID)
        end
    end

    -- 重力是直接修改属性的瞬时Magic，移除Buff不能还原，必须复用原恢复Magic。
    proxy:ApplyMagic(self._uuid, self._uuid, WHALE_CLEAR_PROJECTION_MAGIC_ID, 1)
    proxy:ApplyMagic(self._uuid, self._uuid, WHALE_RESTORE_GRAVITY_MAGIC_ID, 1)
    proxy:ApplyMagic(self._uuid, self._uuid, WHALE_REMOVE_INVINCIBLE_MAGIC_ID, 1)
    proxy:ApplyMagic(self._uuid, self._uuid, WHALE_RETURN_MAGIC_ID, 1)
    proxy:TeleportResetNpcOnGround(self._uuid)
    self._whaleCleanupPending = false
end

---确认格挡窗口及当前动作；不抢占其他技能，已经格挡时仅保留减伤，不重播。
---@return boolean canTriggerGuard
---@return boolean isGuarding
function XChar8031:CanTriggerGuard()
    local proxy = self._proxy
    local npcUUID = self._uuid
    if proxy:IsNpcDead(npcUUID) then
        return false, false
    end
    if proxy:GetBuffStacks(npcUUID, DEFENSE_BUFF_ID) == 0 or proxy:GetBuffStacks(npcUUID, DEFENSE_BLOCK_BUFF_ID) > 0 then
        return false, false
    end
    if self.isNormalBroken or proxy:GetNpcInBrokenState(npcUUID) or proxy:CheckBuffByKind(npcUUID, NORMAL_BREAK_STATE_BUFF_ID) then
        return false, false
    end
    local hasCurrentAction, currentActionId = proxy:TryGetCurrentAction(npcUUID)
    if hasCurrentAction and currentActionId ~= DEFENSE_ACTION_ID then
        return false, false
    end
    return true, hasCurrentAction
end

---在有效更新中进入格挡状态；动作区间、释放和结束过渡统一由状态树任务管理。
---@param defenseTargetUUID number
---@return nil
function XChar8031:EnterGuardState(defenseTargetUUID)
    local proxy = self._proxy
    local npcUUID = self._uuid
    local npc = proxy.Level:GetActor(npcUUID)
    local stateTree = npc.StateTreeComponent
    if not stateTree then
        Error("Char_8031 格挡跳转失败：没有战斗状态树", npcUUID, DEFENSE_STATE_ID)
        return
    end
    -- 与8032一致，不恢复关闭AI或被其他逻辑暂停的状态树。
    if not stateTree.IsRunning then
        return
    end
    if defenseTargetUUID == npcUUID or not proxy:CheckNpc(defenseTargetUUID) or proxy:IsNpcDead(defenseTargetUUID) then
        defenseTargetUUID = self:GetMaxThreatNpc()
        if defenseTargetUUID == npcUUID or not proxy:CheckNpc(defenseTargetUUID) or proxy:IsNpcDead(defenseTargetUUID) then
            return
        end
    end
    -- 只保存目标UUID，不持有伤害事件；状态树通过Npc整数记录读取本次目标。
    proxy:SetNpcNoteInt(npcUUID, DEFENSE_TARGET_NOTE_KEY, defenseTargetUUID)
    local result = stateTree.Executor:ForceEnterState(DEFENSE_STATE_ID)
    if result == Busy then
        self._pendingGuardTargetUUID = defenseTargetUUID
        self._pendingGuard = true
    elseif result ~= Success then
        Error("Char_8031 格挡状态跳转失败", npcUUID, DEFENSE_STATE_ID, defenseTargetUUID, result)
    end
end

---只移除标准锁定的开场与循环特效，不移除攻击特效，也不解除软锁、硬锁或强制锁。
---@return nil
function XChar8031:ClearWorldLockEffects()
    local proxy = self._proxy
    local placeId = proxy:GetNpcPlaceId()
    if placeId > 0 then
        proxy:UnBindNpcEffect(placeId, SOFT_LOCK_START_EFFECT)
        proxy:UnBindNpcEffect(placeId, SOFT_LOCK_LOOP_EFFECT)
        proxy:UnBindNpcEffect(placeId, HARD_LOCK_START_EFFECT)
        proxy:UnBindNpcEffect(placeId, HARD_LOCK_LOOP_EFFECT)
        return
    end
    -- UnBindNpcEffect只支持布设PlaceId；动态生成实例按UUID访问自身现有特效组件。
    local found, npc = proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end
    local effectComponent = npc.EffectComponent
    effectComponent:Remove(SOFT_LOCK_START_EFFECT)
    effectComponent:Remove(SOFT_LOCK_LOOP_EFFECT)
    effectComponent:Remove(HARD_LOCK_START_EFFECT)
    effectComponent:Remove(HARD_LOCK_LOOP_EFFECT)
end

---8031089 启动计时；8031091、8031092 各将计时重置到下一阶段，标记每阶段只发一次。
function XChar8031:UpdatePhaseTimer()
    local proxy = self._proxy
    local npcUUID = self._uuid
    local stage = self._phaseTimerStage
    -- 类热更和出生前已添加 Buff 时，首次更新从当前阶段重新计时。
    if stage == nil then
        stage = 0
        self._phaseTimerStage = stage
        self._phaseTimerStartTime = 0
        self._phaseTimerTriggered = false
    end
    if stage == 0 then
        if proxy:GetBuffStacks(npcUUID, PHASE_TIMER_START_BUFF_ID) == 0 then
            return
        end
        stage = 1
        self._phaseTimerStage = stage
        self._phaseTimerStartTime = proxy:GetNpcTime(npcUUID)
        self._phaseTimerTriggered = false
    end

    -- 兼容在事件注册前获得阶段 Buff；优先处理更晚的阶段，避免旧阶段标记误触发。
    if stage < 3 and proxy:GetBuffStacks(npcUUID, PHASE_TWO_MARKER_BUFF_ID) > 0 then
        stage = 3
        self._phaseTimerStage = stage
        self._phaseTimerStartTime = proxy:GetNpcTime(npcUUID)
        self._phaseTimerTriggered = false
    elseif stage == 1 and proxy:GetBuffStacks(npcUUID, PHASE_ONE_MARKER_BUFF_ID) > 0 then
        stage = 2
        self._phaseTimerStage = stage
        self._phaseTimerStartTime = proxy:GetNpcTime(npcUUID)
        self._phaseTimerTriggered = false
    end

    if self._phaseTimerTriggered then
        return
    end

    local elapsedTime = proxy:GetNpcTime(npcUUID) - self._phaseTimerStartTime
    if stage == 1 then
        if elapsedTime >= PHASE_ONE_DELAY and proxy:GetBuffStacks(npcUUID, PHASE_ONE_MARKER_BUFF_ID) == 0
            and not proxy:CheckNpcCurrentAction(npcUUID, 8031021) and not proxy:CheckNpcCurrentAction(npcUUID, 8031022) and not proxy:CheckNpcCurrentAction(npcUUID, 8031023) then
            self._phaseTimerTriggered = true
            if proxy:GetBuffStacks(npcUUID, PHASE_ONE_READY_MAGIC_ID) == 0 then
                proxy:ApplyMagic(npcUUID, npcUUID, PHASE_ONE_READY_MAGIC_ID, 1, 0, 0)
            end
        end
    elseif stage == 2 then
        if elapsedTime >= PHASE_TWO_DELAY and proxy:GetBuffStacks(npcUUID, PHASE_ONE_MARKER_BUFF_ID) > 0 and proxy:GetBuffStacks(npcUUID, PHASE_TWO_MARKER_BUFF_ID) == 0
            and not proxy:CheckNpcCurrentAction(npcUUID, 8031024) then
            self._phaseTimerTriggered = true
            if proxy:GetBuffStacks(npcUUID, PHASE_TWO_READY_MAGIC_ID) == 0 then
                proxy:ApplyMagic(npcUUID, npcUUID, PHASE_TWO_READY_MAGIC_ID, 1, 0, 0)
            end
        end
    elseif stage == 3 then
        if elapsedTime >= PHASE_THREE_DELAY and proxy:GetBuffStacks(npcUUID, PHASE_TWO_MARKER_BUFF_ID) > 0 and not proxy:CheckNpcCurrentAction(npcUUID, 8031039) then
            self._phaseTimerTriggered = true
            if proxy:GetBuffStacks(npcUUID, PHASE_THREE_READY_MAGIC_ID) == 0 then
                proxy:ApplyMagic(npcUUID, npcUUID, PHASE_THREE_READY_MAGIC_ID, 1, 0, 0)
            end
        end
    end
end

---未破韧时仅在最后受击后2秒内显示；破韧期间常显，隐藏权限覆盖锁定自带常显。
function XChar8031:UpdateResilienceUi()
    if not IsClient then
        return
    end

    -- 在场实例类热更不会重跑OnInit；只补齐新字段，不重置已有受击时间。
    if self._lastResilienceHitTime == nil then
        self._lastResilienceHitTime = -1
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    local shouldShow = proxy:GetNpcInBrokenState(npcUUID)
    if not shouldShow then
        local lastHitTime = self._lastResilienceHitTime
        shouldShow = lastHitTime >= 0 and proxy:GetFightTime() - lastHitTime < RESILIENCE_HIT_SHOW_DURATION
    end

    local uiState = MONSTER_UI_HIDE
    local forceShowState = RESILIENCE_FORCE_SHOW_RELEASE
    if shouldShow then
        uiState = MONSTER_UI_SHOW
        forceShowState = RESILIENCE_FORCE_SHOW_ENABLE
    end

    -- 只有状态改变或UI尚未就绪时提交；成功后不逐帧重复写UI权限。
    if self._resilienceUiState ~= uiState then
        if proxy:SetHaru2ResilienceUiState(uiState, npcUUID, MONSTER_UI_CONTROL_SOURCE) then
            self._resilienceUiState = uiState
        end
    end
    -- Show只恢复自然显示；额外持有本怪强显请求，保证完整2秒窗口和破韧常显。
    if self._resilienceForceShowState ~= forceShowState then
        if proxy:SetHaru2ResilienceForceShow(npcUUID, forceShowState, MONSTER_UI_CONTROL_SOURCE) then
            self._resilienceForceShowState = forceShowState
        end
    end
end

---在同一召唤者更新中重置双方的同源顿帧，只处理自己的存活子NPC，不影响其他Boss的召唤物。
function XChar8031:ApplyTwinParryHitStop()
    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end

    local children = npc.Children:GetEnumerator()
    while children:MoveNext() do
        local child = children.Current
        if child.ActorType == Npc and not child.IsDead then
            local templateId = child.Template.Id
            if templateId == TWIN_CHAOS_NPC_ID or TWIN_COMMANDER_NPC_IDS[templateId] then
                -- 旧顿帧Buff可能尚未到期，统一重置双方，避免同ID上限吞掉下一次请求。
                self._proxy:RemoveBuff(child.UUID, TWIN_PARRY_HIT_STOP_MAGIC_ID)
                self._proxy:ApplyMagic(self._uuid, child.UUID, TWIN_PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)
            end
        end
    end
    children:Dispose()
end

---只记录本 Boss、本动作产生的实际漩涡；不使用模板 ID 作为共享命中开关。
---@param missileUUID number
function XChar8031:MarkVortexHit(missileUUID)
    if missileUUID <= 0 then
        return
    end

    local found, missile = self._proxy.Level:TryGetActor(missileUUID)
    if not found or missile.ActorType ~= Missile or missile.Template.Id ~= VORTEX_MISSILE_ID or missile.SkillActionId ~= VORTEX_ACTION_ID then
        return
    end

    local launcher = missile.Launcher
    if launcher and launcher.UUID == self._uuid then
        self._vortexHitMissiles[missileUUID] = true
    end
end

---初始化或接管控制权时，从仍存活的标记 Buff 恢复命中结果。
function XChar8031:RestoreVortexHitMarkers()
    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end

    -- Copy 返回 Buff 组件复用的缓冲列表；本次遍历内只读，不保存到实例或再次调用 Copy。
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff.Template.Id == VORTEX_HIT_MARKER_BUFF_ID then
            self:MarkVortexHit(buff.Context.SourceMissileUuid)
        end
    end
end

---未命中漩涡满 3 秒提前销毁；命中过的漩涡保留原生 10 秒上限。
---@param forceClear boolean
function XChar8031:UpdateVortexLifetime(forceClear)
    local hitMissiles = self._vortexHitMissiles
    local removalUUIDs = self._vortexRemovalUUIDs
    if not hitMissiles or not removalUUIDs then
        return
    end

    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end

    local clearVortices = forceClear or npc.IsDead
    local removalCount = 0
    -- 只枚举本 Boss 子节点；每轮释放枚举器，不跨帧缓存，也不在枚举中修改 Children。
    local children = npc.Children:GetEnumerator()
    while children:MoveNext() do
        local child = children.Current
        if child.ActorType == Missile and child.Template.Id == VORTEX_MISSILE_ID and child.SkillActionId == VORTEX_ACTION_ID and child.IsLocalControl then
            local missileUUID = child.UUID
            local emptyLifetime = child.Template.StartTime + VORTEX_EMPTY_LIFETIME + child.LifetimeComponent.PauseTime
            if clearVortices or not hitMissiles[missileUUID] and child.TimeComponent.Time > emptyLifetime then
                removalCount = removalCount + 1
                removalUUIDs[removalCount] = missileUUID
            end
        end
    end
    children:Dispose()

    for index = 1, removalCount do
        local missileUUID = removalUUIDs[index]
        -- 先解除记录，避免销毁事件同步回调时仍看到待清理状态。
        hitMissiles[missileUUID] = nil
        removalUUIDs[index] = nil
        if not self._proxy:DestroyMissileByUUID(missileUUID) then
            Error("Char_8031 漩涡销毁失败，子弹UUID=" .. missileUUID)
        end
    end

    for missileUUID in pairs(hitMissiles) do
        if not self._proxy:CheckActorExist(missileUUID) then
            hitMissiles[missileUUID] = nil
        end
    end
end

---只按记录的Buff模板ID清理旧档位，避免第二档8031102误删相同Kind的演出镜头。
function XChar8031:ClearCameraBuff()
    local target = self._cameraTargetUUID
    local buffId = self._cameraBuffId
    self._cameraTargetUUID = 0
    self._cameraBuffId = 0
    if target == 0 or buffId == 0 then
        return
    end

    local found, npc = self._proxy.Level:TryGetActor(target)
    if found then
        npc.BuffComponent:TryRemoveBuffByTemplateId(buffId)
    end
end

---仅按优先镜头与技能特写的Buff ID检查；8031123～8031139中排除8031136，普通第二档8031102也不视为接管。
---@param target number
---@return boolean
function XChar8031:HasOverrideCameraBuff(target)
    local proxy = self._proxy
    if proxy:GetBuffStacks(target, CAMERA_OVERRIDE_BUFF_ID_1) > 0 or proxy:GetBuffStacks(target, CAMERA_OVERRIDE_BUFF_ID_2) > 0
        or proxy:GetBuffStacks(target, CAMERA_OVERRIDE_BUFF_ID_3) > 0 or proxy:GetBuffStacks(target, CAMERA_CLOSE_UP_BUFF_ID) > 0 then
        return true
    end

    for buffId = CAMERA_OVERRIDE_EXTRA_FIRST_ID, CAMERA_OVERRIDE_EXTRA_LAST_ID do
        if buffId ~= CAMERA_NON_BLOCKING_BUFF_ID and proxy:GetBuffStacks(target, buffId) > 0 then
            return true
        end
    end
    return false
end

---初始化本端镜头解锁状态；兼容脚本初始化前已硬锁本Boss的情况。
---@return nil
function XChar8031:InitCameraLockState()
    self._cameraHardLockTargetUID = 0
    self._cameraUnlockedPlayerUUID = 0
    if IsClient then
        local targetUID, actorUUID = self._proxy:GetLockTarget()
        if actorUUID == self._uuid and self._proxy:GetCurLockTargetType() == HARD_LOCK_TARGET_TYPE then
            self._cameraHardLockTargetUID = targetUID
        end
    end
end

---主动解锁后使用平地中距；其余情况按高度、空地和水平距离分档，映射到 8031001～8031015。
---@param target number
---@return number
function XChar8031:GetCameraTier(target)
    if target == self._cameraUnlockedPlayerUUID then
        return CAMERA_UNLOCKED_TIER
    end
    local bossX, bossY, bossZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local targetX, targetY, targetZ = self._proxy:GetNpcPositionOptimise(target)
    local dx = bossX - targetX
    local dz = bossZ - targetZ
    local horizontalDistanceSq = dx * dx + dz * dz
    local distanceBand = horizontalDistanceSq < CAMERA_NEAR_DISTANCE * CAMERA_NEAR_DISTANCE and 1 or horizontalDistanceSq < CAMERA_FAR_DISTANCE * CAMERA_FAR_DISTANCE and 2 or 3
    local heightDelta = targetY - bossY
    local bossInAir = self._proxy:CheckNpcOnAir(self._uuid)
    local targetInAir = self._proxy:CheckNpcOnAir(target)
    local heightGroup = 0

    -- 同高度使用平地组；出现高度差或空地状态不同时选玩家/Boss 较高组。
    if abs(heightDelta) > CAMERA_LEVEL_HEIGHT or bossInAir ~= targetInAir then
        if heightDelta > 0 or targetInAir and not bossInAir then
            heightGroup = heightDelta >= CAMERA_HIGH_HEIGHT and 2 or 1
        elseif heightDelta < 0 or bossInAir and not targetInAir then
            heightGroup = -heightDelta >= CAMERA_HIGH_HEIGHT and 4 or 3
        end
    end
    return heightGroup * 3 + distanceBand
end

function XChar8031:TryApplyLowHpInvincibility()
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) or self._proxy:GetBuffStacks(self._uuid, INVINCIBLE_BUFF_ID) > 0 then
        return
    end

    local maxHp = self._proxy:GetNpcAttribMaxValue(self._uuid, Life)
    local currentHp = self._proxy:GetNpcAttribValue(self._uuid, Life)
    if maxHp > 0 and currentHp > 0 and currentHp * 10 <= maxHp then
        -- 沿用已有血线保护的无敌 Buff；已持有时不重复添加。
        self._proxy:ApplyMagic(self._uuid, self._uuid, INVINCIBLE_BUFF_ID, 1, 0, 0)
    end
end

---@param counterNpcUUID number
---@param triggerMissileUUID number
function XChar8031:PlayParryFeedback(counterNpcUUID, triggerMissileUUID)
    local feedbackX, feedbackY, feedbackZ = 0, 0, 0
    local hasFeedbackPosition = false
    -- 子弹销毁前通过基本值返回接口读取位置。
    if triggerMissileUUID then
        local success, positionX, positionY, positionZ = self._proxy:TryGetMissilePositionByUUIDOptimise(triggerMissileUUID)
        if success then
            feedbackX, feedbackY, feedbackZ = positionX, positionY, positionZ
            hasFeedbackPosition = true
        end
    end
    if not hasFeedbackPosition and counterNpcUUID and self._proxy:CheckNpc(counterNpcUUID) then
        feedbackX, feedbackY, feedbackZ = self._proxy:GetNpcPositionOptimise(counterNpcUUID)
        hasFeedbackPosition = true
    end
    if not hasFeedbackPosition then
        feedbackX, feedbackY, feedbackZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    end
    local _, bossY = self._proxy:GetNpcPositionOptimise(self._uuid)
    feedbackY = max(feedbackY, bossY + PARRY_MIN_FEEDBACK_HEIGHT)
    self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, PARRY_FEEDBACK_LAUNCH_ID, PARRY_FEEDBACK_MISSILE_ID, feedbackX, feedbackY, feedbackZ, feedbackX, feedbackY, feedbackZ, 1)

    -- 立即添加顿帧Buff，由配置延迟0.2秒生效；镜头反馈仍保留原延迟。
    -- Boss顿帧。
    self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)
    if counterNpcUUID and self._proxy:CheckNpc(counterNpcUUID) and self._proxy:IsPlayerNpc(counterNpcUUID) then
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)
    end

    -- 震屏和FOV仍在0.2秒后播放，不重复延迟顿帧Buff。
    self._proxy:AddTimerTask(PARRY_FEEDBACK_DELAY, function()
        if not self._proxy:CheckNpc(self._uuid) then
            return
        end

        if not counterNpcUUID or not self._proxy:CheckNpc(counterNpcUUID) or not self._proxy:IsPlayerNpc(counterNpcUUID) then
            return
        end

        -- 玩家震屏。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, PARRY_SHAKE_MAGIC_ID, 1, 0, 0)

        -- 玩家FOV变化。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, PARRY_FOV_MAGIC_ID, 1, 0, 0)
    end)
end

return XChar8031
