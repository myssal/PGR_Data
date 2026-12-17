--v39
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8032 : XHaru20MonsterBase
---@field private _cameraHardLockTargetUID number 本端硬锁本Boss时的搜索目标UID，0表示未硬锁本Boss
---@field private _cameraUnlockedPlayerUUID number 主动解锁后使用平地中距镜头的本端玩家UUID，0表示使用原分档
---@field private _lockUiHidden boolean 是否已成功提交本客户端的单目标锁定图标隐藏请求
---@field private _lockEffectPendingClear boolean 锁定变更后是否需在下一有效帧补清世界锁定特效
---@field private _restorePhase number 本次恢复门已准备的阶段；-1 表示尚未写入 Note
---@field private _blackHoleChargeActive boolean 本角色是否持有中央黑洞蓄力特效
---@field private _horizontalMoveBuff XBuffScript8032042|XBuffScript8032043|XBuffScript8032072|XBuffScript8032073|false 当前横移 Buff；false 表示没有逐帧横移
---@field private _reflectedFinalSwordQiMissiles table<integer, integer>|false 末发反弹子弹UUID到玩家UUID的映射；false表示脚本已结束
---@field private _pendingReflectedSwordQiParry integer 末发命中请求：0无请求，1待准备，2已打断待状态树重试
---@field private _pendingGuard boolean 是否等待进入格挡状态；同一更新前的连续命中合并
---@field private _pendingGuardRecovery boolean 本次命中是否已获得正式战斗后摇窗口授权
---@field private _pendingGuardActionId integer 命中时的动作ID，0表示没有当前动作
---@field private _pendingGuardActionCastId integer 命中时的动作释放批次，-1表示没有当前动作
---@field private _pendingGuardReselect boolean 格挡失败后是否等待从Root按正常进入条件重新选择
---@field private _guardReselectDelay number 重选失败或执行器忙时的重试间隔
---@field private _guardReselectActionId integer 失败跳转前的原动作ID，0表示没有原动作
---@field private _guardReselectActionCastId integer 原动作的释放批次，-1表示没有原动作
---@field private _guardReselectLastResult CS.StatusSyncFight.EStateTreeForceEnterResult|false 上次重选结果，仅用于错误日志去重
---@field private _guardDiagnosticReason string 上次格挡判定原因；仅调试日志去重，不参与业务判断
---@field private _normalBreakParalysisCleared boolean 是否已在首次更新清理旧版破韧瘫痪，热更新旧实例也需补清
---@field private _formalCombatSignaled boolean 是否已接收信号8；同步黑板保存，重进不依赖重发信号
---@field private _pendingFormalCombat boolean 是否已收到信号8但尚未被状态树消费；用于保护恢复门
---@field private _normalBreakSuperArmorBlocked boolean 是否禁止破韧期间添加常驻霸体8038006
---@field private _restoreNormalBreakSuperArmor boolean 破韧进入前是否持有8038006，恢复结束后补回
---@field private _lastSmallLightningShakeTime number 上次小雷落地震屏的战斗时间，同帧阵列只震一次
---@field private _blackHoleShakeMissileUUID integer 正在维持弱吸附震屏的黑洞子弹UUID，0表示没有
---@field private _streamShakeMissileUUID integer 正在维持强震屏的湍流伤害子弹UUID，0表示没有
---@field private _blackHoleWeakShakeDelay number 黑洞出生强吸附结束前的弱震屏等待时间
---@field private _areaShakeRefreshTime number 黑洞和湍流共用震屏通道的下次续播倒计时
---@field private _pendingLaserShakeMissiles table<integer, boolean>|false 尚未开始发射震屏的激光子弹UUID；false表示已结束
---@field private _lastLaserShakeTime number 上次激光发射震屏的战斗时间，同帧多束合并
local XChar8032 = XDlcScriptManager.RegCharScript(8032, "XChar8032", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local GetNodeStateForLua = XMain.IsClient and CS.StatusSyncFight.LevelManager.BehaviorTree.XBtRuntimeQuery.GetNodeStateForLua
local IsClient = XMain.IsClient
local IsDebug = XMain.IsDebug
local Debug = XLog.Debug
local pairs = pairs
local Success = CS.StatusSyncFight.EStateTreeForceEnterResult.Success
local Busy = CS.StatusSyncFight.EStateTreeForceEnterResult.Busy

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PARRY_TRIGGER_TAGS = { EGameplayTag.Missile_Parry_Trigger_Sustain }
local PARRY_COUNTER_TAGS = {
    EGameplayTag.Missile_Parry_Counter_Heavy,
    EGameplayTag.Missile_Parry_Counter_Light,
    EGameplayTag.Missile_Parry_Counter_Medium,
}



---拼刀子弹合集
local PARRY_MISSILE_IDS = {
    [8031010] = true,
    [8031014] = true,
}
---连斩剑气：成功拼刀只返还当前弹，不中断整个连斩动作。
local SWORD_QI_ACTION_ID = 8032051
local FINAL_SWORD_QI_MISSILE_ID = 8032053
local REFLECT_SWORD_QI_PARRY_STATE_ID = "803200041" -- 通用拼刀受击，动作由状态树Attack10ID配置。
local REFLECT_SWORD_QI_MISSILE_IDS = {
    [8032051] = true,
    [8032052] = true,
    [8032053] = true,
}
---拼刀成功标记
local PARRY_MARK_MAGIC_ID = 8020095
---玩家下次命中触发拼刀反馈的消耗型 Buff。
local PARRY_ON_HIT_BUFF_ID = 8082031

---通用拼刀效果
local PARRY_FEEDBACK_MISSILE_ID = 8021118
local PARRY_HIT_STOP_MAGIC_ID = 8033101
local PARRY_SHAKE_MAGIC_ID = 8020031
-- 对应源表效果8032400、8032401的震屏Magic；直接执行，不额外给Boss添加临时Buff。
local SMALL_LIGHTNING_SHAKE_MAGIC_ID = 803240000
local LARGE_LIGHTNING_SHAKE_MAGIC_ID = 803240100
-- 激光8032037带0.63秒预备期；按原生子弹时钟触发，36使用8032408的较强震屏，37使用8032407。
local LASER_SHAKE_MISSILE_ID = 8032037
local LASER_SINGLE_ACTION_ID = 8032036
local LASER_CONTINUOUS_ACTION_ID = 8032037
local LASER_SINGLE_FIRE_SHAKE_MAGIC_ID = 803240800
local LASER_CONTINUOUS_FIRE_SHAKE_MAGIC_ID = 803240700
local ARRAY_LIGHTNING_MISSILE_ID = 8032086
local TRACKING_LIGHTNING_MISSILE_ID = 8032079
local LARGE_LIGHTNING_DAMAGE_MISSILE_ID = 8032002
-- 黑洞出生、弱吸附和湍流伤害使用独立互斥通道；不修改其他技能的落雷震屏。
local BLACK_HOLE_SHAKE_MISSILE_ID = 8032038
local STREAM_SHAKE_MISSILE_ID = 8032040
local BLACK_HOLE_CREATE_SHAKE_MAGIC_ID = 803240200
local BLACK_HOLE_WEAK_SHAKE_MAGIC_ID = 803240300
local STREAM_SUSTAIN_SHAKE_MAGIC_ID = 803240400
local AREA_STOP_SHAKE_MAGIC_ID = 803240500
local BLACK_HOLE_INITIAL_PULL_TIME = 0.65
local AREA_SHAKE_REFRESH_INTERVAL = 0.2
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
---拼刀特效最低高度
local Vector3 =
XMain.IsClient
        and CS.UnityEngine.Vector3
        or CS.HaruMath.Vector3

local PARRY_MIN_FEEDBACK_HEIGHT = 1.5

-- 8032001～8032015 是相机参数 ID；镜头 Buff 使用独立的 8032101～8032115。
local CAMERA_BUFF_BASE_ID = 8032100
local CAMERA_OVERRIDE_BUFF_ID_1 = 8032116
local CAMERA_OVERRIDE_BUFF_ID_2 = 8032117
local CAMERA_DISABLE_BUFF_ID = 8031120
local CAMERA_UPDATE_INTERVAL = 0.2
local CAMERA_UNLOCKED_TIER = 2 -- 平地中距
local HARD_LOCK_TARGET_TYPE = 2 -- ELockTargetType.HardLock；强制锁定类型为3
local MONSTER_UI_HIDE = 2
local MONSTER_UI_SHOW = 1
local MONSTER_UI_CONTROL_SOURCE = 8 -- EUiStateControlSource.Monster
-- 100108使用UI资源组10，底层仍会创建这些不受Haru2图标权限控制的世界特效。
local SOFT_LOCK_START_EFFECT = "FxSuodibiaoji"
local SOFT_LOCK_LOOP_EFFECT = "FxSuodibiaojiLoop"
local HARD_LOCK_START_EFFECT = "FxSuodibiaojiRed"
local HARD_LOCK_LOOP_EFFECT = "FxSuodibiaojiRedLoop"
local CAMERA_NEAR_DISTANCE = 10
local CAMERA_FAR_DISTANCE = 25
local CAMERA_LEVEL_HEIGHT = 1.2
local CAMERA_HIGH_HEIGHT = 3.2

-- 与 72、73 当前 TimeScaleMask=0 保持一致，仅排除战斗演出的关卡 NPC 缩放。
local HORIZONTAL_MOVE_EXCLUDED_SCALE_REASON = 3

-- 黑洞蓄力与 Buff_8032064 使用同一固定世界坐标，不再依赖PB2点位或贴地射线。
local BLACK_HOLE_ACTION_ID = 8032038
local BLACK_HOLE_CHARGE_START_EVENT = "8032.BlackHoleCharge.Start"
local BLACK_HOLE_CHARGE_END_EVENT = "8032.BlackHoleCharge.End"
local BLACK_HOLE_CHARGE_EFFECT_NAME = "FxMb1Arius02MathDongXu"
local BLACK_HOLE_CENTER_X = 1679.66
local BLACK_HOLE_CENTER_Y = 507.5902
local BLACK_HOLE_CENTER_Z = 1683.07

local SIGNAL_ID = 4
local SIGNAL_BUFF_ID = 8032014
local SIGNAL_6_ID = 6
local SIGNAL_6_BUFF_ID = 8032016
local FORMAL_COMBAT_SIGNAL_ID = 8
local FORMAL_COMBAT_SIGNAL_MAGIC_ID = 8032018
local FORMAL_COMBAT_PHASE = 5
local SIGNAL_TO_ACTOR = 0 -- ECombatSignalFlow.ToActor
-- VarComponent 的同步黑板负责存档；Npc Note 仅供状态树读取本次恢复阶段。
local COMBAT_BB_DOMAIN = 1 -- XVarDomain.Npc
local COMBAT_PHASE_KEY = 803290001
local COMBAT_CITY_SIGNAL_KEY = 803290002
local COMBAT_WAR_SIGNAL_KEY = 803290003
local COMBAT_READY_KEY = 803290004
local NORMAL_BREAK_UNLOCK_KEY = 803290005
local FORMAL_COMBAT_SIGNAL_KEY = 803290006
local NORMAL_BREAK_UNLOCK_BUFF_ID = 8032037
local COMBAT_QUEST_ID = 100108
local COMBAT_QUEST_BT_TYPE = 0 -- EBtType.Quest
local COMBAT_STAGE_TWO_NODE_ID = 3
local COMBAT_STAGE_THREE_NODE_ID = 6
local COMBAT_NODE_RUNNING = 1
local COMBAT_NODE_FINISHING = 2
local COMBAT_NODE_FINISHED = 4
local COMBAT_TASK_RUNNING = 0
local COMBAT_TASK_SUCCEEDED = 1
local COMBAT_RESTORE_TASK = "8032.RestoreCombatCheckpoint"
local COMBAT_READY_TASK = "8032.SaveFightReady"

-- 五个徘徊标记或正式战斗后摇窗口期间保留90%减伤；格挡请求不依赖实际扣血。
local GUARD_WASTELAND_BUFF_ID = 8032019
local GUARD_MATH_BUFF_ID = 8032020
local GUARD_CITY_BUFF_ID = 8032021
local GUARD_WAR_BUFF_ID = 8032022
local GUARD_FORMAL_WANDER_BUFF_ID = 8032040
local GUARD_RECOVERY_WINDOW_BUFF_ID = 8031011
local GUARD_CIVILIZATION_BLACKBOARD_KEY = "CivilizationID"
local GUARD_INVINCIBLE_FLAG = CS.StatusSyncFight.ENpcFlag.Invincible
local GUARD_IMMUNE_BE_HIT_FLAG = CS.StatusSyncFight.ENpcFlag.ImmuneBeHit
local GUARD_STATE_ID = "803200124"
local GUARD_ACTION_ID = 8032008
local GUARD_RESELECT_ROOT_ID = "803200000" -- Root本身没有进入条件，其子级仍按正常条件选路。
local GUARD_RESELECT_INTERVAL = 0.2
local GUARD_DAMAGE_MULTIPLIER = 0.1
local NORMAL_BREAK_STATE_BUFF_ID = 1000523
local NORMAL_BREAK_SUPER_ARMOR_BUFF_ID = 8038006
local NORMAL_BREAK_GRAVITY_RESET_MAGIC_ID = 8031005
local LEGACY_NORMAL_BREAK_PARALYSIS_BUFF_ID = 1000524
-- 正式破韧只播放一次右轻受击（Hit2）；使用已有受击模板，不结算伤害、不附加位移或转向。
local NORMAL_BREAK_HIT_TEMPLATE_ID = 8032000
local NORMAL_BREAK_HIT_CONFIG_TYPE = CS.StatusSyncFight.EConfigHitType.HitRight
local NORMAL_BREAK_HIT_LOGIC_TYPE = CS.StatusSyncFight.LogicHitFSMType.None
local NORMAL_BREAK_HIT_ANIM_TYPE = CS.StatusSyncFight.EHitType.HitRight
local COMBAT_PHASE_TASKS = {
    ["8032.SaveCivilization1"] = 1,
    ["8032.SaveCivilization2"] = 2,
    ["8032.SaveCivilization3"] = 3,
    ["8032.SaveCivilization4"] = 4,
    ["8032.SaveCivilization5"] = 5,
}

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- NpcBeHit的Vector2、Vector3参数按值转换；固定零值缓冲可跨回调复用，不持有实例状态。
---@type table<string, number>
local _tempNormalBreakHitDirection = { x = 0, y = 0 }
---@type table<string, number>
local _tempNormalBreakHitPosition = { x = 0, y = 0, z = 0 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---出生时停用普通韧性，获得8032037后再开启；OD保持关闭，保留其他基础模块。
---@return nil
function XChar8032:OnConfig()
    -- 与本角色的拼刀条件一致，避免基类默认标签提前拒绝。
    local counterModule = self.moduleConfigs.CounterModule
    counterModule.TriggerTags = PARRY_TRIGGER_TAGS
    counterModule.CounterTags = PARRY_COUNTER_TAGS
    self.moduleConfigs.NormalBreakModule.Enabled = false
    self.moduleConfigs.OverDriveModule.Enabled = false
end

---脚本初始化入口：启动 Base 的 Awake → Config → Init 流程。
function XChar8032:ScriptInit()
    if IsClient then
        self:InitLaserShakeState()
    end
    self:ClearAreaShakeState()
    self._lastSmallLightningShakeTime = -1
    self._normalBreakParalysisCleared = false
    self._horizontalMoveBuff = false
    self:ClearGuardRequest()
    self:ClearGuardReselect()
    self._guardDiagnosticReason = ""
    self._pendingFormalCombat = false
    self._pendingReflectedSwordQiParry = 0
    self._reflectedFinalSwordQiMissiles = {}
    Base.ScriptInit(self)
    --添加霸体
    --self._proxy:ApplyMagic(self._uuid,self._uuid,8038002,0,0,0)
    --添加免疫牵引
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000423,0,0,0)

end

---由 Buff 生命周期绑定，不持有已回收的 C# Buff 或代理对象。
---@param buffScript XBuffScript8032042|XBuffScript8032043|XBuffScript8032072|XBuffScript8032073
function XChar8032:SetHorizontalMoveBuff(buffScript)
    self._horizontalMoveBuff = buffScript
end

---只解除指定实例，左右覆盖时旧 Buff 的结束不能误清除新 Buff。
---@param buffScript XBuffScript8032042|XBuffScript8032043|XBuffScript8032072|XBuffScript8032073
function XChar8032:ClearHorizontalMoveBuff(buffScript)
    if self._horizontalMoveBuff == buffScript then
        self._horizontalMoveBuff = false
    end
end

---基类完成仇恨模块初始化后，初始化锁定图标与镜头分档状态。
---@return nil
function XChar8032:OnInit()
    self._normalBreakSuperArmorBlocked = false
    self._restoreNormalBreakSuperArmor = false
    if IsDebug then
        Debug("[8032Guard][v36] 主干角色脚本初始化", self._uuid)
    end
    self:InitCameraLockState()
    self._lockUiHidden = false
    self._lockEffectPendingClear = true
    if IsClient then
        self._proxy:RegisterEvent(EWorldEvent.LockTargetChanged)
        self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
        self._proxy:RegisterEvent(EWorldEvent.MissileDead)
        self._lockUiHidden = self._proxy:SetHaru2LockUiState(MONSTER_UI_HIDE, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end
    self._proxy:SetNpcOverDriveActive(self._uuid, false)
    self._proxy:RegisterEventByTarget(EWorldEvent.CombatSignal, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, self._uuid)
    -- 必须先注册再读写，已有存档值不在 OnInit 中重置；主控交接沿用状态树快照。
    self._proxy:RegisterBBSync(COMBAT_BB_DOMAIN, self._uuid, COMBAT_PHASE_KEY)
    self._proxy:RegisterBBSync(COMBAT_BB_DOMAIN, self._uuid, COMBAT_CITY_SIGNAL_KEY)
    self._proxy:RegisterBBSync(COMBAT_BB_DOMAIN, self._uuid, COMBAT_WAR_SIGNAL_KEY)
    self._proxy:RegisterBBSync(COMBAT_BB_DOMAIN, self._uuid, COMBAT_READY_KEY)
    self._proxy:RegisterBBSync(COMBAT_BB_DOMAIN, self._uuid, NORMAL_BREAK_UNLOCK_KEY)
    self._proxy:RegisterBBSync(COMBAT_BB_DOMAIN, self._uuid, FORMAL_COMBAT_SIGNAL_KEY)
    local hasSavedSignal, savedSignal = self._proxy:TryGetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, FORMAL_COMBAT_SIGNAL_KEY)
    self._formalCombatSignaled = hasSavedSignal and savedSignal
    if self._formalCombatSignaled then
        local hasSavedPhase, savedPhase = self._proxy:TryGetBBInt(COMBAT_BB_DOMAIN, self._uuid, COMBAT_PHASE_KEY)
        -- 换主/重进时若信号已保存但阶段尚未保存，仍由状态树消费这次请求。
        self._pendingFormalCombat = not hasSavedPhase or savedPhase ~= FORMAL_COMBAT_PHASE
    else
        self._pendingFormalCombat = false
    end
    self._proxy:SetNpcNoteInt(self._uuid, FORMAL_COMBAT_SIGNAL_KEY, self._pendingFormalCombat and 1 or 0)
    local hasSavedUnlock, savedUnlock = self._proxy:TryGetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, NORMAL_BREAK_UNLOCK_KEY)
    if hasSavedUnlock and savedUnlock then
        -- 恢复此前已开启的状态，即使8032037已移除也不重新关闭。
        self:EnableModule("NormalBreakModule")
    elseif self._proxy:GetBuffStacks(self._uuid, NORMAL_BREAK_UNLOCK_BUFF_ID) > 0 then
        -- 出生Buff可能先于角色初始化完成，补处理已经存在的8032037。
        self:ActivateNormalBreak()
    else
        self._proxy:SetNpcBreakGaugeActive(self._uuid, false)
    end
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionEnd, self._uuid)
    self._blackHoleChargeActive = self._proxy:CheckLevelEffectExist(-self._uuid)
    self._restorePhase = -1
    self.cameraUpdateTime = 0
    self.cameraTargetUUID = 0
    self.cameraBuffId = 0
end

---技能帧事件只改变蓄力表现，不改变原来的黑洞发射 Buff 和时机。
---@param launcherUUID number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XChar8032:OnSelfSkillActionKeyframeEvent(launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    Base.OnSelfSkillActionKeyframeEvent(self, launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    if launcherUUID ~= self._uuid or skillActionId ~= BLACK_HOLE_ACTION_ID then
        return
    end
    if eventName == BLACK_HOLE_CHARGE_START_EVENT then
        self:StartBlackHoleCharge()
    elseif eventName == BLACK_HOLE_CHARGE_END_EVENT then
        self:ClearBlackHoleCharge()
    end
end

---正常结束和提前打断都移除蓄力，不留下固定点残影。
---@param sourceUUID number
---@param skillId number
---@param skillActionId number
---@param isAbort boolean
function XChar8032:OnNpcSkillActionEnd(sourceUUID, skillId, skillActionId, isAbort)
    Base.OnNpcSkillActionEnd(self, sourceUUID, skillId, skillActionId, isAbort)
    if sourceUUID == self._uuid and skillActionId == BLACK_HOLE_ACTION_ID then
        self:ClearBlackHoleCharge()
    end
    if IsDebug and sourceUUID == self._uuid and skillActionId == GUARD_ACTION_ID then
        Debug("[8032Guard][v36] 格挡动作结束：Boss/是否被打断", self._uuid, isAbort)
    end
end

---中央蓄力特效不绑定角色，角色移动或旋转不会带动特效。
function XChar8032:StartBlackHoleCharge()
    self:ClearBlackHoleCharge()
    local proxy = self._proxy
    local centerX = BLACK_HOLE_CENTER_X
    local centerY = BLACK_HOLE_CENTER_Y
    local centerZ = BLACK_HOLE_CENTER_Z
    -- 负 NPC UUID 是本角色的临时关卡特效引用，不占用正数配置 ID，多只8032也不会互相删除。
    proxy:CreateLevelEffect(-self._uuid, BLACK_HOLE_CHARGE_EFFECT_NAME, centerX, centerY, centerZ, 0, 0, 0, 0, 0, 0)
    self._blackHoleChargeActive = true
end

---只释放本角色创建的引用；重复清理不调用不存在的特效。
function XChar8032:ClearBlackHoleCharge()
    if self._blackHoleChargeActive then
        self._proxy:RemoveLevelEffect(-self._uuid)
        self._blackHoleChargeActive = false
    end
end

---平时只清理自己记录的档位；优先镜头接管时由 OnUpdate 清理整组普通镜头。
---@return nil
function XChar8032:ClearCameraBuff()
    local target = self.cameraTargetUUID
    local buffId = self.cameraBuffId
    if target ~= 0 and self._proxy:CheckNpc(target)
            and buffId ~= 0 and self._proxy:GetBuffStacks(target, buffId) > 0 then
        self._proxy:RemoveBuff(target, buffId)
    end
    self.cameraTargetUUID = 0
    self.cameraBuffId = 0
end

---主动解锁后使用平地中距；其余情况按高度、空地和水平距离分档，映射到 8032001～8032015。
---@param target number
---@return number
function XChar8032:GetCameraTier(target)
    if target == self._cameraUnlockedPlayerUUID then
        return CAMERA_UNLOCKED_TIER
    end
    local bossPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(target)
    if not bossPos or not targetPos then
        return 0
    end

    local dx = bossPos.x - targetPos.x
    local dz = bossPos.z - targetPos.z
    local horizontalDistanceSq = dx * dx + dz * dz
    local distanceBand = horizontalDistanceSq < CAMERA_NEAR_DISTANCE * CAMERA_NEAR_DISTANCE and 1
            or horizontalDistanceSq < CAMERA_FAR_DISTANCE * CAMERA_FAR_DISTANCE and 2 or 3
    local heightDelta = targetPos.y - bossPos.y
    local bossInAir = self._proxy:CheckNpcOnAir(self._uuid)
    local targetInAir = self._proxy:CheckNpcOnAir(target)
    local heightGroup = 0

    -- 同高度使用平地组；出现高度差或空地状态不同时选玩家/Boss 较高组。
    if math.abs(heightDelta) > CAMERA_LEVEL_HEIGHT or bossInAir ~= targetInAir then
        if heightDelta > 0 or targetInAir and not bossInAir then
            heightGroup = heightDelta >= CAMERA_HIGH_HEIGHT and 2 or 1
        elseif heightDelta < 0 or bossInAir and not targetInAir then
            heightGroup = -heightDelta >= CAMERA_HIGH_HEIGHT and 4 or 3
        end
    end
    return heightGroup * 3 + distanceBand
end

---每 0.2 秒检查一次；只在档位变化时切换 Buff，避免逐帧重复添加。
---@param dt number
---@return nil
function XChar8032:OnUpdate(dt)
    self:UpdateLaserShake()
    self:UpdateAreaShake(dt)
    -- 反弹命中不受当前技能是否已结束影响；只清理已销毁的子弹实例，不保留C#对象。
    local reflectedMissiles = self._reflectedFinalSwordQiMissiles
    if reflectedMissiles then
        for missileUUID in pairs(reflectedMissiles) do
            if not self._proxy:CheckActorExist(missileUUID) then
                reflectedMissiles[missileUUID] = nil
            end
        end
    end
    -- 事件内先清一次，下一有效帧再补清，避免C#与Lua事件分发顺序导致本帧重新创建。
    if IsClient and self._lockEffectPendingClear then
        self._lockEffectPendingClear = false
        self:ClearWorldLockEffects()
    end
    -- 热更时为已有实例补建解锁状态，并识别当前已存在的硬锁。
    if self._cameraHardLockTargetUID == nil then
        self:InitCameraLockState()
    end
    self.cameraUpdateTime = self.cameraUpdateTime + dt
    if self.cameraUpdateTime < CAMERA_UPDATE_INTERVAL then
        return
    end
    self.cameraUpdateTime = self.cameraUpdateTime % CAMERA_UPDATE_INTERVAL
    -- 按现有0.2秒节流重申权限，兼容UI重建或切阶段时隐藏权限被清空。
    if IsClient then
        self._lockUiHidden = self._proxy:SetHaru2LockUiState(MONSTER_UI_HIDE, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end

    local target = self:GetMaxThreatNpc()
    if IsClient and self._cameraUnlockedPlayerUUID ~= 0 then
        local localPlayerUUID = self._proxy:GetLocalPlayerNpcId()
        if self._cameraUnlockedPlayerUUID == localPlayerUUID then
            target = localPlayerUUID
        else
            -- 玩家切换控制角色后，不再把本端的解锁档位施加到旧角色。
            self._cameraUnlockedPlayerUUID = 0
        end
    end
    -- 禁用标记在Boss、当前玩家或旧镜头目标身上时，精确清理两组档位；无仇恨目标也能生效。
    local cameraTargetUUID = self.cameraTargetUUID
    local localPlayerUUID = self._proxy:GetLocalPlayerNpcId()
    -- 刚进场或镜头清理后，缓存目标可能为0或已离场；查询与清理只处理当前有效NPC。
    local isTargetValid = target ~= 0 and self._proxy:CheckNpc(target)
    local isCameraTargetValid = cameraTargetUUID ~= 0 and self._proxy:CheckNpc(cameraTargetUUID)
    local isLocalPlayerValid = localPlayerUUID ~= 0 and self._proxy:CheckNpc(localPlayerUUID)
    if self._proxy:GetBuffStacks(self._uuid, CAMERA_DISABLE_BUFF_ID) > 0
            or isTargetValid and self._proxy:GetBuffStacks(target, CAMERA_DISABLE_BUFF_ID) > 0
            or isCameraTargetValid and self._proxy:GetBuffStacks(cameraTargetUUID, CAMERA_DISABLE_BUFF_ID) > 0
            or isLocalPlayerValid and self._proxy:GetBuffStacks(localPlayerUUID, CAMERA_DISABLE_BUFF_ID) > 0 then
        self:ClearDisabledCameraBuffs(self._uuid)
        if isTargetValid then
            self:ClearDisabledCameraBuffs(target)
        end
        if isCameraTargetValid and cameraTargetUUID ~= self._uuid and cameraTargetUUID ~= target then
            self:ClearDisabledCameraBuffs(cameraTargetUUID)
        end
        if isLocalPlayerValid and localPlayerUUID ~= self._uuid and localPlayerUUID ~= target and localPlayerUUID ~= cameraTargetUUID then
            self:ClearDisabledCameraBuffs(localPlayerUUID)
        end
        -- 清空缓存，禁用Buff移除后重新计算并恢复档位，不保留已清理的镜头记录。
        self.cameraTargetUUID = 0
        self.cameraBuffId = 0
        return
    end

    if target == 0 or not self._proxy:CheckNpc(target) or not self._proxy:IsPlayerNpc(target) then
        self:ClearCameraBuff()
        return
    end

    -- 技能镜头的Cover已清除玩家常规镜头；这里只释放记录的档位并暂停分档，避免按共享类型误删技能镜头。
    if self:HasOverrideCameraBuff(self._uuid) or self:HasOverrideCameraBuff(target) then
        self:ClearCameraBuff()
        return
    end

    local tier = self:GetCameraTier(target)
    if tier == 0 then
        self:ClearCameraBuff()
        return
    end
    local buffId = CAMERA_BUFF_BASE_ID + tier
    if target == self.cameraTargetUUID and buffId == self.cameraBuffId
            and self._proxy:GetBuffStacks(target, buffId) > 0 then
        return
    end

    self:ClearCameraBuff()
    self._proxy:ApplyMagic(self._uuid, target, buffId, 1, 0, 0)
    self.cameraTargetUUID = target
    self.cameraBuffId = buffId
end

---Boss 离场时释放锁定图标隐藏请求，并清理玩家身上残留的镜头档位。
---@return nil
function XChar8032:OnTerminate()
    self._pendingLaserShakeMissiles = false
    self._lastLaserShakeTime = -1
    local blackHoleUUID = self._blackHoleShakeMissileUUID or 0
    local streamUUID = self._streamShakeMissileUUID or 0
    if IsClient and (blackHoleUUID ~= 0 or streamUUID ~= 0) then
        local npcUUID = self._uuid
        self._proxy:ApplyMagic(npcUUID, npcUUID, AREA_STOP_SHAKE_MAGIC_ID, 1, 0, 1)
    end
    self:ClearAreaShakeState()
    self._lastSmallLightningShakeTime = -1
    self._cameraHardLockTargetUID = 0
    self._cameraUnlockedPlayerUUID = 0
    if IsClient then
        self._proxy:UnregisterEvent(EWorldEvent.LockTargetChanged)
        self._proxy:UnregisterEvent(EWorldEvent.MissileCreate)
        self._proxy:UnregisterEvent(EWorldEvent.MissileDead)
    end
    self._lockEffectPendingClear = false
    if IsClient and self._lockUiHidden then
        self._proxy:SetHaru2LockUiState(MONSTER_UI_SHOW, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end
    self._lockUiHidden = false
    self._horizontalMoveBuff = false
    self:ClearGuardRequest()
    self:ClearGuardReselect()
    self._pendingFormalCombat = false
    self._pendingReflectedSwordQiParry = 0
    self._reflectedFinalSwordQiMissiles = false
    self._proxy:UnregisterEventByTarget(EWorldEvent.CombatSignal, self._uuid)
    self._proxy:UnregisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcCalcDamageAfter, self._uuid)
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcSkillActionEnd, self._uuid)
    self:ClearBlackHoleCharge()
    -- 不注销同步黑板，也不清除已保存的阶段和信号结果。
    self:ClearCameraBuff()
end

---末发反弹弹实际命中自身才请求拼刀受击；子弹碰撞事件早于正常受击和Magic，故延后到Update处理。
---@param missileUUID integer
---@param targetNpcUUID integer
---@param launcherNpcUUID integer
---@return nil
function XChar8032:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if targetNpcUUID ~= self._uuid then
        return
    end
    local reflectedMissiles = self._reflectedFinalSwordQiMissiles
    if not reflectedMissiles or reflectedMissiles[missileUUID] ~= launcherNpcUUID then
        return
    end
    -- 先消费实例资格；同一子弹重复命中部位时，不重复触发、添加反馈或奖励。
    reflectedMissiles[missileUUID] = nil
    self:ClearGuardRequest()
    self:ClearGuardReselect()
    if self._pendingReflectedSwordQiParry == 0 then
        self._pendingReflectedSwordQiParry = 1
    end
end

---受击开始独立于伤害计算；免伤期间仍可请求格挡，玩家持有8082031时优先沿用拼刀反馈。
---@param launcherUUID integer
---@param targetUUID integer
---@param hitType integer
---@return nil
function XChar8032:OnHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnHitBegin(self, launcherUUID, targetUUID, hitType)
    if targetUUID ~= self._uuid then
        return
    end
    -- 末发反弹保留本次伤害流程，但不再请求普通格挡或消耗其他攻击反馈窗口。
    if self._pendingReflectedSwordQiParry and self._pendingReflectedSwordQiParry > 0 then
        return
    end
    local proxy = self._proxy
    if launcherUUID and proxy:CheckNpc(launcherUUID) and proxy:IsPlayerNpc(launcherUUID) and proxy:GetBuffStacks(launcherUUID, PARRY_ON_HIT_BUFF_ID) > 0 then
        -- 先清除普通格挡请求并消费Buff，避免同一段攻击的多次受击反复触发反馈。
        self:ClearGuardRequest()
        self:ClearGuardReselect()
        proxy:RemoveBuff(launcherUUID, PARRY_ON_HIT_BUFF_ID)
        self:PlayParryFeedback(launcherUUID, nil)
        proxy:AbortAction(self._uuid, true)
        return
    end
    local canGuard, fromRecovery, guardReason = self:CanTriggerGuard(false)
    if IsDebug and self._guardDiagnosticReason ~= guardReason then
        self._guardDiagnosticReason = guardReason
        local hasCurrentAction, currentActionId = proxy:TryGetCurrentAction(self._uuid)
        local hasSavedPhase, savedPhase = proxy:TryGetBBInt(COMBAT_BB_DOMAIN, self._uuid, COMBAT_PHASE_KEY)
        Debug("[8032Guard][v36] 命中判定：Boss/攻击者/允许/后摇/原因/窗口层数/实时文明/存档存在/存档文明/当前动作", self._uuid, launcherUUID, canGuard, fromRecovery, guardReason,
            proxy:GetBuffStacks(self._uuid, GUARD_RECOVERY_WINDOW_BUFF_ID), self:GetGuardCivilizationPhase(), hasSavedPhase, savedPhase, hasCurrentAction and currentActionId or 0)
    end
    if canGuard then
        local hasCurrentAction, currentActionId = proxy:TryGetCurrentAction(self._uuid)
        self._pendingGuard = true
        self._pendingGuardRecovery = fromRecovery
        self._pendingGuardActionId = currentActionId
        self._pendingGuardActionCastId = hasCurrentAction and proxy:GetNpcSkillActionCastId(self._uuid, currentActionId) or -1
    end
end

---碰撞入口检查白名单；连斩剑气在销毁前保存本次拼刀位置与等级。
---@param context XHaru20ParryContext
---@return boolean
function XChar8032:OnBeforeParry(context)
    if context.SourceType == "MissileCollision" then
        if REFLECT_SWORD_QI_MISSILE_IDS[context.TriggerMissileTemplateId] then
            local proxy = self._proxy
            local hasAction, actionId = proxy:GetMissileActionId(context.TriggerMissileUUID)
            if not hasAction or actionId ~= SWORD_QI_ACTION_ID then
                return false
            end
            local found, missile = proxy.Level:TryGetActor(context.TriggerMissileUUID)
            local hasPosition, positionX, positionY, positionZ = proxy:TryGetMissilePositionByUUIDOptimise(context.TriggerMissileUUID)
            if not found or not hasPosition then
                return false
            end
            -- 复用基类逐次拼刀上下文，仅保存基本值，避免成功广播前原弹被其他回调删除。
            local data = context.CustomData
            data.ReflectX = positionX
            data.ReflectY = positionY
            data.ReflectZ = positionZ
            data.ReflectLevel = missile.MissileLevel
            return true
        end
        return PARRY_MISSILE_IDS[context.TriggerMissileTemplateId] == true
    end
    return Base.OnBeforeParry(self, context)
end

---成功广播确认后消费剑气；其他拼刀入口保持基类的原有消费规则。
---@param context XHaru20ParryContext
function XChar8032:OnConsumeParry(context)
    if context.SourceType == "MissileCollision" and REFLECT_SWORD_QI_MISSILE_IDS[context.TriggerMissileTemplateId] then
        self:ReflectSwordQi(context)
        return
    end
    Base.OnConsumeParry(self, context)
end

---基类拼刀条件通过后执行原有反馈。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag userdata
---@param counterTag userdata
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
function XChar8032:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    if REFLECT_SWORD_QI_MISSILE_IDS[triggerMissileTemplateId] then
        -- 此处仍是Before，等成功广播再返还；不添加动作打断标记、不取消后续剑气。
        return
    end

    --- 拼刀成立后先播放碰撞特效、顿帧和镜头反馈。
    self:PlayParryFeedback(
            counterNpcUUID,
            triggerMissileUUID
    )

    if triggerMissileUUID then
        self._proxy:DestroyMissileByUUID(triggerMissileUUID)
    end

    -- 通知状态树进入拼刀受击。
    self._proxy:ApplyMagic(
            self._uuid,
            self._uuid,
            PARRY_MARK_MAGIC_ID,
            1
    )

    self._proxy:AbortAction(self._uuid, true)
end


function XChar8032:PlayParryFeedback(
        counterNpcUUID,
        triggerMissileUUID)

    local feedbackPosition = nil

    -- 必须在 DestroyMissileByUUID 之前读取。
    if triggerMissileUUID then
        local success, missilePosition =
        self._proxy:TryGetMissilePositionByUUID(
                triggerMissileUUID
        )

        if success then
            feedbackPosition = missilePosition
        end
    end

    -- 读取失败时使用玩家位置兜底。
    if not feedbackPosition
            and counterNpcUUID
            and self._proxy:CheckNpc(counterNpcUUID) then
        feedbackPosition =
        self._proxy:GetNpcPosition(counterNpcUUID)
    end

    if not feedbackPosition then
        feedbackPosition =
        self._proxy:GetNpcPosition(self._uuid)
    end


    -- 限制特效最低高度。
    local bossPosition =
    self._proxy:GetNpcPosition(self._uuid)

    if feedbackPosition and bossPosition then
        local minY =
        bossPosition.y + PARRY_MIN_FEEDBACK_HEIGHT

        feedbackPosition = Vector3(
                feedbackPosition.x,
                math.max(feedbackPosition.y, minY),
                feedbackPosition.z
        )
    end

    -- 在修正后的位置生成特效。
    if feedbackPosition then
        self._proxy:LaunchMissileFromPosToPos(
                self._uuid,
                PARRY_FEEDBACK_MISSILE_ID,
                PARRY_FEEDBACK_MISSILE_ID,
                feedbackPosition,
                feedbackPosition,
                1
        )
    end

    -- 立即添加顿帧Buff，由配置延迟0.2秒生效；镜头反馈仍保留原延迟。
    self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_HIT_STOP_MAGIC_ID, 1)
    if counterNpcUUID and self._proxy:CheckNpc(counterNpcUUID) and self._proxy:IsPlayerNpc(counterNpcUUID) then
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, PARRY_HIT_STOP_MAGIC_ID, 1)
    end

    -- 震屏和FOV仍在0.2秒后播放，不重复延迟顿帧Buff。
    self._proxy:AddTimerTask(
            PARRY_FEEDBACK_DELAY or 0,
            function()
                if not self._proxy:CheckNpc(self._uuid) then
                    return
                end

                if not counterNpcUUID
                        or not self._proxy:CheckNpc(counterNpcUUID)
                        or not self._proxy:IsPlayerNpc(counterNpcUUID) then
                    return
                end

                -- 玩家震屏。
                self._proxy:ApplyMagic(
                        self._uuid,
                        counterNpcUUID,
                        PARRY_SHAKE_MAGIC_ID,
                        1
                )

                -- 玩家FOV变化。
                self._proxy:ApplyMagic(
                        self._uuid,
                        counterNpcUUID,
                        PARRY_FOV_MAGIC_ID,
                        1
                )
            end
    )
end




--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---雷电落地、黑洞出生和湍流判伤均按实际子弹创建触发，不依赖命中玩家。
---@param missileUUID integer
---@return nil
function XChar8032:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    if not IsClient then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    local found, missile = proxy.Level:TryGetActor(missileUUID)
    if not found then
        return
    end
    local missileId = missile.Template.Id
    if missileId ~= ARRAY_LIGHTNING_MISSILE_ID and missileId ~= TRACKING_LIGHTNING_MISSILE_ID and missileId ~= LARGE_LIGHTNING_DAMAGE_MISSILE_ID
            and missileId ~= BLACK_HOLE_SHAKE_MISSILE_ID and missileId ~= STREAM_SHAKE_MISSILE_ID and missileId ~= LASER_SHAKE_MISSILE_ID then
        return
    end
    local launcher = missile.Launcher
    if not launcher or launcher.UUID ~= npcUUID then
        return
    end
    if missileId == LASER_SHAKE_MISSILE_ID then
        local actionId = missile.SkillActionId
        if actionId ~= LASER_SINGLE_ACTION_ID and actionId ~= LASER_CONTINUOUS_ACTION_ID then
            return
        end
        if not self._pendingLaserShakeMissiles then
            self:InitLaserShakeState()
        end
        self._pendingLaserShakeMissiles[missileUUID] = true
        return
    end
    if missileId == BLACK_HOLE_SHAKE_MISSILE_ID then
        if self._blackHoleShakeMissileUUID == nil then
            self:ClearAreaShakeState()
        end
        self._blackHoleShakeMissileUUID = missileUUID
        self._blackHoleWeakShakeDelay = BLACK_HOLE_INITIAL_PULL_TIME
        self._areaShakeRefreshTime = AREA_SHAKE_REFRESH_INTERVAL
        -- 0.33秒的蓄力不震屏；1.13秒实际创建黑洞时仅强震一次。
        proxy:ApplyMagic(npcUUID, npcUUID, BLACK_HOLE_CREATE_SHAKE_MAGIC_ID, 1, 0, 1)
    elseif missileId == STREAM_SHAKE_MISSILE_ID then
        if self._blackHoleShakeMissileUUID == nil then
            self:ClearAreaShakeState()
        end
        self._streamShakeMissileUUID = missileUUID
        self._areaShakeRefreshTime = 0
        self:UpdateAreaShake(0)
    elseif missileId == LARGE_LIGHTNING_DAMAGE_MISSILE_ID then
        proxy:ApplyMagic(npcUUID, npcUUID, LARGE_LIGHTNING_SHAKE_MAGIC_ID, 1, 0, 1)
    else
        -- 同帧一排5道小雷合并一次；后续排和0.15秒间隔的终结小雷仍逐次震屏。
        local fightTime = proxy:GetFightTime()
        if self._lastSmallLightningShakeTime == fightTime then
            return
        end
        self._lastSmallLightningShakeTime = fightTime
        proxy:ApplyMagic(npcUUID, npcUUID, SMALL_LIGHTNING_SHAKE_MAGIC_ID, 1, 0, 1)
    end
end

---子弹死亡时只清理本角色的黑洞/湍流通道；仍存在的另一阶段立即续播。
---@param missileUUID integer
---@return nil
function XChar8032:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)
    if not IsClient then
        return
    end
    local pendingLasers = self._pendingLaserShakeMissiles
    if pendingLasers then
        pendingLasers[missileUUID] = nil
    end
    if missileUUID == self._blackHoleShakeMissileUUID then
        self._blackHoleShakeMissileUUID = 0
        self._blackHoleWeakShakeDelay = 0
    elseif missileUUID == self._streamShakeMissileUUID then
        self._streamShakeMissileUUID = 0
    else
        return
    end
    local npcUUID = self._uuid
    self._proxy:ApplyMagic(npcUUID, npcUUID, AREA_STOP_SHAKE_MAGIC_ID, 1, 0, 1)
    self._areaShakeRefreshTime = 0
    self:UpdateAreaShake(0)
end

---保留基类破韧通知与标记，移除旧版通用瘫痪；一次HIT2结束后仍可在破韧期间战斗。
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8032:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 先禁止重挂，再移除霸体，避免破韧通知或移除回调立即把它加回来。
    if not self._normalBreakSuperArmorBlocked then
        self._restoreNormalBreakSuperArmor = self._proxy:GetBuffStacks(self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID) > 0
        self._normalBreakSuperArmorBlocked = true
    end
    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID)
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)
    self._proxy:RemoveBuff(self._uuid, LEGACY_NORMAL_BREAK_PARALYSIS_BUFF_ID)
    if IsDebug then
        Debug("Char_8032 即将进入普通破韧")
    end
end

---正式破韧入口只触发一次原生受击；不维持瘫痪，受击结束后由状态树继续战斗。
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8032:OnNormalBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNormalBrokenAfter(self, launcherUUID, targetUUID, magicId)
    self:ClearGuardRequest()
    self:ClearGuardReselect()
    -- 仅控制端启动原生受击，镜像端沿用FSM同步；None逻辑受击不改变位置或朝向。
    local npc = self._proxy.Level:GetActor(self._uuid)
    if npc.IsLocalControl then
        -- 每次正式进入破韧仅由控制端给自身添加一次8031005，先恢复重力再触发受击。
        self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_GRAVITY_RESET_MAGIC_ID, 1)
        npc.HitComponent:NpcBeHit(NORMAL_BREAK_HIT_TEMPLATE_ID, NORMAL_BREAK_HIT_CONFIG_TYPE, NORMAL_BREAK_HIT_LOGIC_TYPE, NORMAL_BREAK_HIT_ANIM_TYPE, _tempNormalBreakHitDirection, _tempNormalBreakHitPosition, 0)
        if not npc.FSMComponent:IsNpcBeHit() then
            XLog.Error("[XChar8032] 正式破韧受击未进入，请检查免疫受击标记或投技状态", self._uuid, NORMAL_BREAK_HIT_TEMPLATE_ID)
        end
    end
end

---韧性恢复完成时保留基类清理，并兜底移除旧版瘫痪，不额外触发受击。
---@param targetUUID number
function XChar8032:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._proxy:RemoveBuff(self._uuid, LEGACY_NORMAL_BREAK_PARALYSIS_BUFF_ID)
    -- 到恢复完成才解除拦截，只补回本轮进入破韧前已有的常驻霸体。
    self._normalBreakSuperArmorBlocked = false
    if self._restoreNormalBreakSuperArmor then
        self._restoreNormalBreakSuperArmor = false
        if self._proxy:GetBuffStacks(self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID) == 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID, 1, 0, 0)
        end
    end
    if IsDebug then
        Debug("Char_8032 普通破韧恢复完成")
    end
end

---自身首次获得8032037时开启普通韧性，移除Buff后保持开启。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffTableId number
---@param buffKinds table
---@param buffUUID number
---@return nil
function XChar8032:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    if npcUUID == self._uuid and buffTableId == NORMAL_BREAK_SUPER_ARMOR_BUFF_ID and self._normalBreakSuperArmorBlocked then
        self._proxy:RemoveBuff(npcUUID, NORMAL_BREAK_SUPER_ARMOR_BUFF_ID)
        return
    end
    if npcUUID == self._uuid and buffTableId == NORMAL_BREAK_UNLOCK_BUFF_ID then
        self:ActivateNormalBreak()
    end
    if IsDebug and npcUUID == self._uuid and buffTableId == GUARD_RECOVERY_WINDOW_BUFF_ID then
        local hasSavedPhase, savedPhase = self._proxy:TryGetBBInt(COMBAT_BB_DOMAIN, self._uuid, COMBAT_PHASE_KEY)
        self._guardDiagnosticReason = ""
        Debug("[8032Guard][v36] 后摇窗口添加：Boss/实时文明/存档存在/存档文明/无敌/免疫受击", self._uuid, self:GetGuardCivilizationPhase(), hasSavedPhase, savedPhase,
            self._proxy:CheckNpcFlag(self._uuid, GUARD_INVINCIBLE_FLAG), self._proxy:CheckNpcFlag(self._uuid, GUARD_IMMUNE_BE_HIT_FLAG))
    end
end

---保留锁定表现清理；主动解除本Boss硬锁后，将本端玩家镜头保持在平地中距。
---@param lockTargetType number
---@param lastTargetUID number
---@param curTargetUID number
---@return nil
function XChar8032:OnLockTargetChanged(lockTargetType, lastTargetUID, curTargetUID)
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
        self.cameraUpdateTime = CAMERA_UPDATE_INTERVAL
    elseif targetUID ~= 0 and curLockTargetType >= HARD_LOCK_TARGET_TYPE then
        -- 重新硬锁或强制锁定后恢复原有距离、高度分档。
        self._cameraUnlockedPlayerUUID = 0
        self.cameraUpdateTime = CAMERA_UPDATE_INTERVAL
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

---状态树任务同步回报；ContextId 只在当前分发内有效，不跨帧持有。
---@param npcUUID number
---@param contextId number
---@param eventName string
function XChar8032:StateTreeTask(npcUUID, contextId, eventName)
    if eventName == COMBAT_RESTORE_TASK then
        local status = self:RestoreCombatCheckpoint()
        self._proxy:SetStateTreeTaskContextOptimise(contextId, status)
    elseif eventName == COMBAT_READY_TASK then
        -- 开场技能成功结束后才标记战斗就绪，避免被中断时提前跳过开场。
        self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, COMBAT_READY_KEY, true)
        self._proxy:SetStateTreeTaskContextOptimise(contextId, COMBAT_TASK_SUCCEEDED)
    else
        local phase = COMBAT_PHASE_TASKS[eventName]
        if phase ~= nil then
            self._proxy:SetBBInt(COMBAT_BB_DOMAIN, self._uuid, COMBAT_PHASE_KEY, phase)
            if phase == FORMAL_COMBAT_PHASE and self._pendingFormalCombat then
                -- 状态树已设置CivilizationID=5，保存成功后消费请求，不重复进入或重播开场。
                self._pendingFormalCombat = false
                self._proxy:SetNpcNoteInt(self._uuid, FORMAL_COMBAT_SIGNAL_KEY, 0)
                self._proxy:SetNpcNoteInt(self._uuid, COMBAT_PHASE_KEY, phase)
                self._restorePhase = phase
            end
            self._proxy:SetStateTreeTaskContextOptimise(contextId, COMBAT_TASK_SUCCEEDED)
        else
            Base.StateTreeTask(self, npcUUID, contextId, eventName)
        end
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---帧更新入口：保留 Base Update；横移逐帧执行，镜头分档仍在 OnUpdate 中低频更新。
---@param dt number
function XChar8032:Update(dt)
    if not self._normalBreakParalysisCleared then
        -- 旧实例热更新不重跑ScriptInit；只补清1000524，不清其他瘫痪、不强开AI或重播受击。
        self._normalBreakParalysisCleared = true
        self._proxy:RemoveBuff(self._uuid, LEGACY_NORMAL_BREAK_PARALYSIS_BUFF_ID)
    end
    Base.Update(self, dt)
    if dt > 0 and self._pendingReflectedSwordQiParry and self._pendingReflectedSwordQiParry > 0 then
        -- 原弹被拼中时不打断连斩；只有末发反弹已命中，才优先于普通格挡进入拼刀受击。
        self:ClearGuardRequest()
        self:ClearGuardReselect()
        self:EnterReflectedSwordQiParryState()
    elseif dt > 0 and self._pendingGuardReselect then
        self:ReselectAfterGuardFailure(dt)
    elseif dt > 0 and self._pendingGuard then
        -- 命中时的后摇授权不因本次受击打断、移除技能Buff而丢失；不抢占新一轮技能。
        local canGuard, fromRecovery, guardReason = self:CanTriggerGuard(true)
        if IsDebug then
            Debug("[8032Guard][v36] 执行复核：Boss/允许/后摇/原因", self._uuid, canGuard, fromRecovery, guardReason)
        end
        if canGuard then
            self:EnterGuardState()
        else
            self:ClearGuardRequest()
        end
    end
    local buffScript = self._horizontalMoveBuff
    if dt > 0 and buffScript then
        -- dt 已包含世界缩放，额外保留 Buff 原先参与的普通关卡 NPC 缩放。
        local moveDelta = dt * self._proxy.Level.NpcTimeScale:GetScaleExcept(HORIZONTAL_MOVE_EXCLUDED_SCALE_REASON)
        if not buffScript:MoveHorizontal(moveDelta) then
            self:ClearHorizontalMoveBuff(buffScript)
        end
    end
end

---@param eventType number
---@param eventArgs table
function XChar8032:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    -- 只处理关卡发给自身的信号，忽略 Buff 回传给关卡的同编号信号。
    if eventType ~= EWorldEvent.CombatSignal or not eventArgs
            or eventArgs.Flow ~= SIGNAL_TO_ACTOR then
        return
    end

    if eventArgs.SignalId == SIGNAL_ID then
        self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, COMBAT_CITY_SIGNAL_KEY, true)
        self._proxy:AddBuff(self._uuid, SIGNAL_BUFF_ID)
    elseif eventArgs.SignalId == SIGNAL_6_ID then
        self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, COMBAT_WAR_SIGNAL_KEY, true)
        -- 信号 6 只给 8032 自身添加 Buff，不影响现有信号 4 的处理。
        self._proxy:AddBuff(self._uuid, SIGNAL_6_BUFF_ID)
    elseif eventArgs.SignalId == FORMAL_COMBAT_SIGNAL_ID then
        if not self._formalCombatSignaled then
            -- 正式战斗请求只记录一次；文明阶段赋值和跳转仍由状态树执行。
            self._formalCombatSignaled = true
            self._pendingFormalCombat = true
            self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, FORMAL_COMBAT_SIGNAL_KEY, true)
            self._proxy:SetNpcNoteInt(self._uuid, FORMAL_COMBAT_SIGNAL_KEY, 1)
        end
        -- 每次收到关卡信号8时立即给自身添加Buff，不依赖后续开场技能。
        local npcUUID = self._uuid
        self._proxy:ApplyMagic(npcUUID, npcUUID, FORMAL_COMBAT_SIGNAL_MAGIC_ID, 1)
    end
end

---控制权移交不携带本端的短期命中与失败恢复请求，避免新控制端回放旧跳转。
---@return nil
function XChar8032:CancelControl()
    self:ClearGuardRequest()
    self:ClearGuardReselect()
    Base.CancelControl(self)
end

--------------------------------------------------------------------属性和伤害计算公式--------------------------------------------------------------------
---五个徘徊标记或正式战斗后摇窗口期间保留90%物理/元素减伤；格挡动画由OnHitBegin独立请求。
---真实伤害沿用引擎结算；不使用事后回血，也不改变本次削韧伤害。
---@param eventArgs AfterDamageCalcEventArgs
function XChar8032:AfterDamageCalc(eventArgs)
    Base.AfterDamageCalc(self, eventArgs)
    if eventArgs.Target ~= self._uuid then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if proxy:IsNpcDead(npcUUID) then
        return
    end
    if not self:HasRecoveryGuardWindow()
        and proxy:GetBuffStacks(npcUUID, GUARD_WASTELAND_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_MATH_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_CITY_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_WAR_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_FORMAL_WANDER_BUFF_ID) == 0 then
        return
    end
    local physicalDamage = eventArgs.PhysicalDamage
    local elementDamage = eventArgs.ElementDamage
    if physicalDamage <= 0 and elementDamage <= 0 and eventArgs.RealDamage <= 0 then
        return
    end
    if physicalDamage > 0 or elementDamage > 0 then
        -- 先修改本次上下文，即使格挡动作因其他原因释放失败，阶段减伤仍然生效。
        proxy:SetAfterDamageMagicContext(eventArgs.ContextId, physicalDamage * GUARD_DAMAGE_MULTIPLIER, elementDamage * GUARD_DAMAGE_MULTIPLIER, eventArgs.FinalHackDamage)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---只在本角色首次初始化时创建集合，重复初始化原地清空，不保存C#子弹对象。
---@return nil
function XChar8032:InitLaserShakeState()
    local pendingLasers = self._pendingLaserShakeMissiles
    if pendingLasers then
        for missileUUID in pairs(pendingLasers) do
            pendingLasers[missileUUID] = nil
        end
    else
        self._pendingLaserShakeMissiles = {}
    end
    self._lastLaserShakeTime = -1
end

---按原生子弹时钟对齐判定开启；预备期不震屏，销毁的激光不补震，同帧三束只震一次。
---@return nil
function XChar8032:UpdateLaserShake()
    local pendingLasers = self._pendingLaserShakeMissiles
    if not IsClient or not pendingLasers then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    for missileUUID in pairs(pendingLasers) do
        local found, missile = proxy.Level:TryGetActor(missileUUID)
        if not found then
            pendingLasers[missileUUID] = nil
        elseif missile.TimeComponent.Time - missile.Template.StartTime >= missile.Template.PhysicsStartTime then
            -- 移除本弹的待播记录；后续持续伤害不重复震屏，连射的新子弹仍各自触发。
            pendingLasers[missileUUID] = nil
            local fightTime = proxy:GetFightTime()
            if self._lastLaserShakeTime ~= fightTime then
                self._lastLaserShakeTime = fightTime
                local shakeMagicId = LASER_CONTINUOUS_FIRE_SHAKE_MAGIC_ID
                if missile.SkillActionId == LASER_SINGLE_ACTION_ID then
                    shakeMagicId = LASER_SINGLE_FIRE_SHAKE_MAGIC_ID
                end
                proxy:ApplyMagic(npcUUID, npcUUID, shakeMagicId, 1, 0, 1)
            end
        end
    end
end

---只保存数字状态，不持有C#子弹对象或临时Buff，也不新增定时器。
---@return nil
function XChar8032:ClearAreaShakeState()
    self._blackHoleShakeMissileUUID = 0
    self._streamShakeMissileUUID = 0
    self._blackHoleWeakShakeDelay = 0
    self._areaShakeRefreshTime = 0
end

---每0.2秒续播0.24秒固定振幅震屏；湍流优先于弱吸附，漏收死亡事件时按Actor存在性补清。
---@param dt number
---@return nil
function XChar8032:UpdateAreaShake(dt)
    if not IsClient then
        return
    end
    if self._blackHoleShakeMissileUUID == nil then
        self:ClearAreaShakeState()
    end
    local blackHoleUUID = self._blackHoleShakeMissileUUID
    local streamUUID = self._streamShakeMissileUUID
    if blackHoleUUID == 0 and streamUUID == 0 then
        return
    end
    local weakDelay = self._blackHoleWeakShakeDelay - dt
    if weakDelay < 0 then
        weakDelay = 0
    end
    self._blackHoleWeakShakeDelay = weakDelay
    local refreshTime = self._areaShakeRefreshTime - dt
    self._areaShakeRefreshTime = refreshTime
    if refreshTime > 0 then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if blackHoleUUID ~= 0 and not proxy:CheckActorExist(blackHoleUUID) then
        self._blackHoleShakeMissileUUID = 0
        self._blackHoleWeakShakeDelay = 0
        weakDelay = 0
        blackHoleUUID = 0
    end
    if streamUUID ~= 0 and not proxy:CheckActorExist(streamUUID) then
        self._streamShakeMissileUUID = 0
        streamUUID = 0
    end
    if streamUUID ~= 0 then
        proxy:ApplyMagic(npcUUID, npcUUID, STREAM_SUSTAIN_SHAKE_MAGIC_ID, 1, 0, 1)
    elseif blackHoleUUID ~= 0 then
        if weakDelay > 0 then
            -- 湍流提前结束时，仍等待出生强吸附结束，不提前进入弱吸附阶段。
            if weakDelay > AREA_SHAKE_REFRESH_INTERVAL then
                self._areaShakeRefreshTime = AREA_SHAKE_REFRESH_INTERVAL
            else
                self._areaShakeRefreshTime = weakDelay
            end
            return
        end
        proxy:ApplyMagic(npcUUID, npcUUID, BLACK_HOLE_WEAK_SHAKE_MAGIC_ID, 1, 0, 1)
    else
        proxy:ApplyMagic(npcUUID, npcUUID, AREA_STOP_SHAKE_MAGIC_ID, 1, 0, 1)
        self:ClearAreaShakeState()
        return
    end
    -- 不循环补播卡顿期间错过的段，避免一帧密集执行震屏Magic。
    self._areaShakeRefreshTime = AREA_SHAKE_REFRESH_INTERVAL
end

---禁用期间只移除8031101～8031115、8032101～8032115，不按共享Kind误删范围外的技能镜头。
---@param target number
---@return nil
function XChar8032:ClearDisabledCameraBuffs(target)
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

---由玩家返还原款剑气；无痕删除原弹，避免拼刀位置产生敌方死亡爆炸子弹。
---@param context XHaru20ParryContext
function XChar8032:ReflectSwordQi(context)
    local proxy = self._proxy
    local data = context.CustomData
    local missileId = context.TriggerMissileTemplateId
    local counterNpcUUID = context.CounterNpcUUID
    self:PlayParryFeedback(counterNpcUUID, context.TriggerMissileUUID)
    local found, missile = proxy.Level:TryGetActor(context.TriggerMissileUUID)
    if found then
        missile:DestroySilently(counterNpcUUID)
    end
    if not proxy:CheckNpc(self._uuid) or proxy:IsNpcDead(self._uuid)
        or not proxy:CheckNpc(counterNpcUUID) or proxy:IsNpcDead(counterNpcUUID) then
        return
    end
    local targetX, _, targetZ = proxy:GetNpcPositionOptimise(self._uuid)
    -- 反向保持原弹高度，水平朝向8032，不再朝脚底斜射；玩家持有，表现资源仍取自8032。
    local launched, reflectedMissileUUID = proxy:LaunchMissileFromPosToPosOptimise(counterNpcUUID, missileId, missileId,
        data.ReflectX, data.ReflectY, data.ReflectZ, targetX, data.ReflectY, targetZ, data.ReflectLevel, 0, self._uuid)
    if not launched then
        XLog.Error("[Char8032] 连斩拼刀返还剑气发射失败", self._uuid, counterNpcUUID, missileId, context.TriggerMissileUUID)
    elseif missileId == FINAL_SWORD_QI_MISSILE_ID then
        -- 兼容旧实例热更：首次使用时建立归属映射，后续原地复用；前五发不登记。
        if not self._reflectedFinalSwordQiMissiles then
            self._reflectedFinalSwordQiMissiles = {}
            self._pendingReflectedSwordQiParry = 0
        end
        self._reflectedFinalSwordQiMissiles[reflectedMissileUUID] = counterNpcUUID
    end
end

---复用通用拼刀受击状态；不重复广播原生拼刀成功（原弹被拼中时已广播），也不重复结算反弹伤害。
---@return nil
function XChar8032:EnterReflectedSwordQiParryState()
    local proxy = self._proxy
    if proxy:IsNpcDead(self._uuid) then
        self._pendingReflectedSwordQiParry = 0
        return
    end
    local stateTree = proxy.Level:GetActor(self._uuid).StateTreeComponent
    if not stateTree or not stateTree.IsRunning then
        -- 不强行恢复外部暂停的状态树，避免演出或离场后补播旧受击。
        if self._pendingReflectedSwordQiParry == 2 then
            proxy:RemoveBuff(self._uuid, PARRY_MARK_MAGIC_ID)
        end
        self._pendingReflectedSwordQiParry = 0
        if not stateTree then
            XLog.Error("[Char8032] 末发剑气反弹受击失败：没有战斗状态树", self._uuid, REFLECT_SWORD_QI_PARRY_STATE_ID)
        end
        return
    end
    if self._pendingReflectedSwordQiParry == 1 then
        -- 本次普通受击和伤害已执行完毕；只准备一次，Busy重试不反复打断或叠加标记。
        self._pendingReflectedSwordQiParry = 2
        proxy:ApplyMagic(self._uuid, self._uuid, PARRY_MARK_MAGIC_ID, 1)
        proxy:AbortAction(self._uuid, true)
    end
    local result = stateTree.Executor:ForceEnterState(REFLECT_SWORD_QI_PARRY_STATE_ID)
    if result == Busy then
        return
    end
    self._pendingReflectedSwordQiParry = 0
    if result ~= Success then
        proxy:RemoveBuff(self._uuid, PARRY_MARK_MAGIC_ID)
        XLog.Error("[Char8032] 末发剑气反弹拼刀受击状态跳转失败", self._uuid, REFLECT_SWORD_QI_PARRY_STATE_ID, result)
    end
end

---按具体Buff ID识别技能镜头，不依赖8031102类型，也不把普通中距档位当成技能镜头。
---@param target number
---@return boolean
function XChar8032:HasOverrideCameraBuff(target)
    local proxy = self._proxy
    return proxy:GetBuffStacks(target, CAMERA_OVERRIDE_BUFF_ID_1) > 0 or proxy:GetBuffStacks(target, CAMERA_OVERRIDE_BUFF_ID_2) > 0
end

---初始化本端镜头解锁状态；兼容脚本初始化前已硬锁本Boss的情况。
---@return nil
function XChar8032:InitCameraLockState()
    self._cameraHardLockTargetUID = 0
    self._cameraUnlockedPlayerUUID = 0
    if IsClient then
        local targetUID, actorUUID = self._proxy:GetLockTarget()
        if actorUUID == self._uuid and self._proxy:GetCurLockTargetType() == HARD_LOCK_TARGET_TYPE then
            self._cameraHardLockTargetUID = targetUID
        end
    end
end

---只在首次启用成功时保存解锁状态；重复添加8032037不重复启用或写黑板。
---@return nil
function XChar8032:ActivateNormalBreak()
    if self:EnableModule("NormalBreakModule") then
        self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, NORMAL_BREAK_UNLOCK_KEY, true)
    end
end

---清理本次命中的短期授权；拼刀、破韧、结束和请求消费共用，不持有技能对象。
---@return nil
function XChar8032:ClearGuardRequest()
    self._pendingGuard = false
    self._pendingGuardRecovery = false
    self._pendingGuardActionId = 0
    self._pendingGuardActionCastId = -1
end

---清理失败恢复请求；不改变树的暂停状态，也不持有运行时技能或任务对象。
---@return nil
function XChar8032:ClearGuardReselect()
    self._pendingGuardReselect = false
    self._guardReselectDelay = 0
    self._guardReselectActionId = 0
    self._guardReselectActionCastId = -1
    self._guardReselectLastResult = false
end

---目标或格挡任务失败时跳过格挡；只中止失败跳转留下的同一原动作批次。
---@param actionId integer
---@param actionCastId integer
---@return nil
function XChar8032:RequestGuardReselect(actionId, actionCastId)
    self:ClearGuardRequest()
    self._pendingGuardReselect = true
    self._guardReselectDelay = 0
    self._guardReselectActionId = actionId
    self._guardReselectActionCastId = actionCastId
    self._guardReselectLastResult = false
    local proxy = self._proxy
    local npc = proxy.Level:GetActor(self._uuid)
    local stateTree = npc.StateTreeComponent
    if not npc.IsLocalControl or not stateTree or not stateTree.IsRunning
        or proxy:IsNpcDead(self._uuid) or self:IsNormalBroken() or proxy:GetBuffStacks(self._uuid, NORMAL_BREAK_STATE_BUFF_ID) > 0 then
        -- ForceEnter的任务回调可能改变控制状态；此时不能中止演出或破韧动作。
        self:ClearGuardReselect()
        return
    end
    local hasAction, currentActionId = proxy:TryGetCurrentAction(self._uuid)
    if hasAction and currentActionId == actionId and proxy:GetNpcSkillActionCastId(self._uuid, currentActionId) == actionCastId then
        -- 技能任务Exit只退出任务，不保证旧技能退出。原生Abort负责恢复FSM、结束技能控件和清理技能Buff。
        -- 不移除全局移动锁、重力或演出控制，不误中止回调里已经开始的新技能。
        proxy:AbortAction(self._uuid, true)
        if IsDebug then
            local hasRemainingAction, remainingActionId = proxy:TryGetCurrentAction(self._uuid)
            Debug("[8032Guard][v36] 失败原动作已请求中止：Boss/原动作/批次/当前FSM/仍有动作/当前动作/空中", self._uuid, actionId, actionCastId,
                npc.FSMComponent.CurrentActionState, hasRemainingAction, remainingActionId, proxy:CheckNpcOnAir(self._uuid))
        end
    end
end

---下一有效帧从Root重选；只强制无条件的Root，死亡、阶段、挂机等子级条件仍由状态树判定。
---@param dt number
---@return nil
function XChar8032:ReselectAfterGuardFailure(dt)
    local proxy = self._proxy
    if proxy:IsNpcDead(self._uuid) or self:IsNormalBroken() or proxy:GetBuffStacks(self._uuid, NORMAL_BREAK_STATE_BUFF_ID) > 0 then
        self:ClearGuardRequest()
        self:ClearGuardReselect()
        return
    end
    local npc = proxy.Level:GetActor(self._uuid)
    local stateTree = npc.StateTreeComponent
    if not npc.IsLocalControl or not stateTree or not stateTree.IsRunning then
        -- 外部关AI、演出暂停、控制权交接都撤销旧请求，不能在恢复后补跳或强开状态树。
        self:ClearGuardRequest()
        self:ClearGuardReselect()
        return
    end
    self._guardReselectDelay = self._guardReselectDelay - dt
    if self._guardReselectDelay > 0 then
        return
    end
    local hasAction, currentActionId = proxy:TryGetCurrentAction(self._uuid)
    if hasAction then
        if currentActionId ~= self._guardReselectActionId
            or proxy:GetNpcSkillActionCastId(self._uuid, currentActionId) ~= self._guardReselectActionCastId then
            -- 原生过渡或回调已经成功启动新动作，不再用失败请求抢占新动作。
            self:ClearGuardReselect()
        else
            -- 原生Abort可能被占用保护延迟；同一旧批次仍残留时限频重试收尾，不永久等在原动作。
            self._guardReselectDelay = GUARD_RESELECT_INTERVAL
            proxy:AbortAction(self._uuid, true)
        end
        return
    end
    self:ClearGuardRequest()
    local result = stateTree.Executor:ForceEnterState(GUARD_RESELECT_ROOT_ID)
    if result == Success then
        if IsDebug then
            Debug("[8032Guard][v36] 格挡失败后Root重选成功", self._uuid, GUARD_RESELECT_ROOT_ID)
        end
        self:ClearGuardReselect()
    else
        -- 选不到子状态或进入失败时继续重发选择；每0.2秒最多一次，不把Busy当业务失败。
        self._guardReselectDelay = GUARD_RESELECT_INTERVAL
        if result ~= Busy and result ~= self._guardReselectLastResult then
            self._guardReselectLastResult = result
            XLog.Error("[8032Guard][v36] 格挡失败后Root重选未成功，将继续重试", self._uuid, GUARD_RESELECT_ROOT_ID, result)
        end
    end
end

---格挡与状态树使用同一实时CivilizationID；存档阶段只用于恢复，不作为当前战斗门槛。
---@return integer
function XChar8032:GetGuardCivilizationPhase()
    local stateTree = self._proxy.Level:GetActor(self._uuid).StateTreeComponent
    if not stateTree or not stateTree.Executor then
        return 0
    end
    local context = stateTree.Executor.Context
    local blackboard = context.Blackboard
    local hasPhase, phase = blackboard:TryGetInt(GUARD_CIVILIZATION_BLACKBOARD_KEY)
    if not hasPhase then
        return 0
    end
    return phase
end

---正式阶段的8031011后摇窗口；不依赖Lua存档键是否已被阶段保存任务更新。
---@return boolean
function XChar8032:HasRecoveryGuardWindow()
    return self._proxy:GetBuffStacks(self._uuid, GUARD_RECOVERY_WINDOW_BUFF_ID) > 0 and self:GetGuardCivilizationPhase() == FORMAL_COMBAT_PHASE
end

---命中时确认后摇授权；执行前只允许同一动作批次或已被本次受击打断后的空动作。
---@param usePendingAuthorization boolean 是否复核已记录的命中请求
---@return boolean canGuard
---@return boolean fromRecovery
---@return string reason
function XChar8032:CanTriggerGuard(usePendingAuthorization)
    local proxy = self._proxy
    local npcUUID = self._uuid
    if proxy:IsNpcDead(npcUUID) then
        return false, false, "Dead"
    end
    if self.isNormalBroken or proxy:GetNpcInBrokenState(npcUUID) or proxy:CheckBuffByKind(npcUUID, NORMAL_BREAK_STATE_BUFF_ID) then
        return false, false, "Broken"
    end
    local hasCurrentAction, currentActionId = proxy:TryGetCurrentAction(npcUUID)
    if usePendingAuthorization then
        if hasCurrentAction and (currentActionId ~= self._pendingGuardActionId or proxy:GetNpcSkillActionCastId(npcUUID, currentActionId) ~= self._pendingGuardActionCastId) then
            return false, false, "ActionChanged"
        end
        if self._pendingGuardRecovery then
            -- 窗口随原技能移除不撤销本次请求；以状态树实时文明确认仍在正式战斗。
            if self:GetGuardCivilizationPhase() ~= FORMAL_COMBAT_PHASE then
                return false, false, "CivilizationNotFormal"
            end
            return true, true, "RecoveryAuthorized"
        end
    end
    local hasRecoveryWindow = self:HasRecoveryGuardWindow()
    if not hasRecoveryWindow
        and proxy:GetBuffStacks(npcUUID, GUARD_WASTELAND_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_MATH_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_CITY_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_WAR_BUFF_ID) == 0
        and proxy:GetBuffStacks(npcUUID, GUARD_FORMAL_WANDER_BUFF_ID) == 0 then
        return false, false, "NoGuardWindow"
    end
    -- 只有正式后摇窗口允许打断其他技能；原徘徊标记仍只允许空动作或格挡重入。
    if hasCurrentAction and currentActionId ~= GUARD_ACTION_ID and not hasRecoveryWindow then
        return false, false, "AttackWithoutRecoveryWindow"
    end
    if hasRecoveryWindow then
        return true, true, "RecoveryWindow"
    end
    return true, false, "WanderWindow"
end

---格挡动作区间、朝向和结束跳转交给状态树；Busy保留原请求，不重读已被移除的后摇窗口。
---@return nil
function XChar8032:EnterGuardState()
    local npc = self._proxy.Level:GetActor(self._uuid)
    local stateTree = npc.StateTreeComponent
    if not stateTree then
        self:ClearGuardRequest()
        XLog.Error("Char_8032 格挡跳转失败：没有战斗状态树", self._uuid, GUARD_STATE_ID)
        return
    end
    if not stateTree.IsRunning then
        -- 不强行恢复外部暂停的树，也不在恢复后补播旧请求。
        self:ClearGuardRequest()
        if IsDebug then
            Debug("[8032Guard][v36] 状态树未运行，撤销格挡请求", self._uuid)
        end
        return
    end
    local fromRecovery = self._pendingGuardRecovery
    local actionId = self._pendingGuardActionId
    local actionCastId = self._pendingGuardActionCastId
    -- 跳转前消费；动作结束回调或格挡第零帧中新产生的请求不会被本次收尾清除。
    self:ClearGuardRequest()
    local result = stateTree.Executor:ForceEnterState(GUARD_STATE_ID)
    if IsDebug then
        Debug("[8032Guard][v36] 跳转结果：Boss/格挡状态/结果", self._uuid, GUARD_STATE_ID, result)
    end
    if result == Success then
        local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
        if not hasCurrentAction or currentActionId ~= GUARD_ACTION_ID then
            XLog.Error("[8032Guard][v36] 状态跳转成功但8032008未启动，将跳过格挡重新选择", self._uuid, currentActionId)
            self:RequestGuardReselect(actionId, actionCastId)
        elseif IsDebug then
            Debug("[8032Guard][v36] 格挡动作已启动", self._uuid, currentActionId)
        end
    elseif result == Busy then
        self._pendingGuard = true
        self._pendingGuardRecovery = fromRecovery
        self._pendingGuardActionId = actionId
        self._pendingGuardActionCastId = actionCastId
    elseif result ~= Success then
        XLog.Error("Char_8032 格挡状态跳转失败，将跳过格挡重新选择", self._uuid, GUARD_STATE_ID, result)
        self:RequestGuardReselect(actionId, actionCastId)
    end
end

---只移除标准锁定的开场与循环特效，不移除攻击特效，也不解除软锁、硬锁或强制锁。
---@return nil
function XChar8032:ClearWorldLockEffects()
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

---冷启动按任务存档点恢复，正常推进和主控交接不会重复进入状态树恢复节点。
---二阶段是固定存档区间，重进回区间起点；三阶段重进跳过历史核爆和开场演出。
---@return number
function XChar8032:RestoreCombatCheckpoint()
    -- 待处理信号由“存活”的条件过渡消费，恢复门不提前覆盖阶段或跳过首次开场。
    if self._pendingFormalCombat then
        return COMBAT_TASK_RUNNING
    end
    local phase = 0
    if self._formalCombatSignaled then
        -- 信号8可能在任务切阶段前发出；重进时直接恢复正式战斗，不依赖历史信号重发。
        phase = FORMAL_COMBAT_PHASE
    else
        -- 旧存档仍按原任务检查点迁移；客户端任务树尚未就绪时等待。
        if not GetNodeStateForLua then
            return COMBAT_TASK_RUNNING
        end
        local foundThird, thirdState = GetNodeStateForLua(COMBAT_QUEST_BT_TYPE, COMBAT_QUEST_ID, COMBAT_STAGE_THREE_NODE_ID)
        if foundThird and (thirdState == COMBAT_NODE_RUNNING or thirdState == COMBAT_NODE_FINISHING or thirdState == COMBAT_NODE_FINISHED) then
            phase = FORMAL_COMBAT_PHASE
        else
            local foundSecond, secondState = GetNodeStateForLua(COMBAT_QUEST_BT_TYPE, COMBAT_QUEST_ID, COMBAT_STAGE_TWO_NODE_ID)
            if not foundSecond or secondState ~= COMBAT_NODE_RUNNING and secondState ~= COMBAT_NODE_FINISHING then
                return COMBAT_TASK_RUNNING
            end
        end
    end
    -- Note 求值器在每帧任务执行前刷新；准备后至少等待下一帧再完成恢复门。
    if self._restorePhase == phase then
        return COMBAT_TASK_SUCCEEDED
    end
    local hasSavedPhase, savedPhase = self._proxy:TryGetBBInt(COMBAT_BB_DOMAIN, self._uuid, COMBAT_PHASE_KEY)
    if hasSavedPhase and savedPhase == phase then
        phase = savedPhase
    else
        -- 固定存档区间不能沿用退出前的子阶段；旧存档缺少键时也按任务检查点迁移。
        self._proxy:SetBBInt(COMBAT_BB_DOMAIN, self._uuid, COMBAT_PHASE_KEY, phase)
    end
    local fightReady = phase == 5
    self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, COMBAT_CITY_SIGNAL_KEY, fightReady)
    self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, COMBAT_WAR_SIGNAL_KEY, fightReady)
    self._proxy:SetBBBoolean(COMBAT_BB_DOMAIN, self._uuid, COMBAT_READY_KEY, fightReady)
    self._proxy:SetNpcNoteInt(self._uuid, COMBAT_PHASE_KEY, phase)
    self._restorePhase = phase
    return COMBAT_TASK_RUNNING
end

return XChar8032
