--v28
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8031 : XHaru20MonsterBase
---@field _cameraUpdateTime number
---@field _lockUiHidden boolean 是否已成功提交本客户端的单目标锁定图标隐藏请求
---@field _lastResilienceHitTime number 最后受击的战斗时间，-1表示尚未受击
---@field _resilienceUiState number 本客户端已提交的韧性条权限状态，0表示尚未提交
---@field _resilienceForceShowState number 本客户端已提交的韧性条强显状态，0表示尚未提交
---@field _cameraTargetUUID number
---@field _cameraBuffId number
---@field _hp70Protected boolean
---@field _hp35Protected boolean
---@field _defenseBuffRemoveTime number
---@field _vortexHitMissiles table<number, boolean>|false
---@field _vortexRemovalUUIDs number[]|false
---@field _twinParryHitStopTime number 合击顿帧待执行的战斗时间，-1表示无待执行请求
---@field _twinParryHitStopUntil number 合击顿帧去重截止时间
---@field _phaseTimerStage number 0表示尚未开始，1至3对应三个阶段
---@field _phaseTimerStartTime number 当前阶段的起始NPC时间
---@field _phaseTimerTriggered boolean 当前阶段的释放标记是否已经处理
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
local PARRY_HIT_STOP_MAGIC_ID = 8020096
-- 玩家拼刀确认成功后立即获得原生0.5秒无敌，自动到期移除。
local PARRY_INVINCIBLE_MAGIC_ID = 1000479
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5
-- 直接执行原顿帧Buff的ChangeTimeScale，避免两个子NPC的独立Buff层数和刷新状态造成单边漏停。
local TWIN_PARRY_HIT_STOP_MAGIC_ID = 802009600
-- 保留8020096的0.5秒去重窗口；实际暂停时长仍由802009600配置的0.4秒决定。
local TWIN_PARRY_HIT_STOP_COOLDOWN = 0.5
local TWIN_CHAOS_NPC_ID = 8036
local TWIN_COMMANDER_NPC_ID = 8037
-- 8031001～8031015 是相机参数 ID；镜头 Buff 使用独立的 8031101～8031115。
local CAMERA_BUFF_BASE_ID = 8031100
local CAMERA_NORMAL_KIND = 8031101
local CAMERA_OVERRIDE_KIND = 8031102
local CAMERA_DISABLE_KIND = 8031120
local CAMERA_UPDATE_INTERVAL = 0.2
local CAMERA_NEAR_DISTANCE = 10
local CAMERA_FAR_DISTANCE = 25
local CAMERA_LEVEL_HEIGHT = 1.2
local CAMERA_HIGH_HEIGHT = 3.2
-- 仅隐藏当前8031实例的锁定图标，保留实际锁定和独立韧性条。
local MONSTER_UI_HIDE = 2
local MONSTER_UI_SHOW = 1
local MONSTER_UI_CONTROL_SOURCE = 8 -- EUiStateControlSource.Monster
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
local DEFENSE_START_TIME = 0.267
local DEFENSE_END_TIME = 0.9
local DEFENSE_BUFF_DURATION = 0.5
local DEFENSE_DAMAGE_MULTIPLIER = 0.5
local NORMAL_BREAK_STATE_BUFF_ID = 1000523
local BROKEN_VULNERABLE_BUFF_ID = 8033001
local BROKEN_RECOVERY_IMMUNE_BUFF_ID = 1000418
local PHASE_TIMER_START_BUFF_ID = 8031089
local PHASE_ONE_MARKER_BUFF_ID = 8031091
local PHASE_TWO_MARKER_BUFF_ID = 8031092
local PHASE_ONE_READY_MAGIC_ID = 8031086
local PHASE_TWO_READY_MAGIC_ID = 8031087
local PHASE_THREE_READY_MAGIC_ID = 8031088
local PHASE_ONE_DELAY = 20
local PHASE_TWO_DELAY = 20
local PHASE_THREE_DELAY = 30
-- 普通伤害在扣血前触发一次阶段保底，分别记录两个血线是否已触发。
local INVINCIBLE_BUFF_ID = 7008001
local HP_GATES = {
    { Permille = 700, TriggeredKey = "_hp70Protected" },
    { Permille = 350, TriggeredKey = "_hp35Protected" },
}

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- 原生Quaternion字段按值接收，不持有Lua table；出生回调之间复用同一参数缓冲。
local _tempBodyAimRotation = { x = 0, y = 0, z = 0, w = 1 }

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
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._lastResilienceHitTime = -1
    self._resilienceUiState = 0
    self._resilienceForceShowState = 0
    self:UpdateResilienceUi()
    self._lockUiHidden = false
    if IsClient then
        self._lockUiHidden = self._proxy:SetHaru2LockUiState(MONSTER_UI_HIDE, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end
    self._proxy:SetNpcOverDriveActive(self._uuid, false)
    self._cameraUpdateTime = 0
    self._cameraTargetUUID = 0
    self._cameraBuffId = 0
    self._hp70Protected = false
    self._hp35Protected = false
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
    self._cameraUpdateTime = self._cameraUpdateTime + dt
    if self._cameraUpdateTime < CAMERA_UPDATE_INTERVAL then
        return
    end
    self._cameraUpdateTime = self._cameraUpdateTime % CAMERA_UPDATE_INTERVAL
    -- UI未就绪时按现有0.2秒节流重试；类热更的在场实例也能补上请求。
    if IsClient and not self._lockUiHidden then
        self._lockUiHidden = self._proxy:SetHaru2LockUiState(MONSTER_UI_HIDE, self._uuid, MONSTER_UI_CONTROL_SOURCE)
    end
    self:TryApplyLowHpInvincibility()

    local target = self:GetMaxThreatNpc()
    if target == 0 or not self._proxy:CheckNpc(target) or not self._proxy:IsPlayerNpc(target) then
        self:ClearCameraBuff()
        return
    end

    -- 禁用标记在 Boss 或玩家身上时，都停止分档并清理当前玩家的镜头效果。
    if self._proxy:CheckBuffByKind(self._uuid, CAMERA_DISABLE_KIND) or self._proxy:CheckBuffByKind(target, CAMERA_DISABLE_KIND) then
        self:ClearCameraBuff()
        if self._proxy:CheckBuffByKind(target, CAMERA_NORMAL_KIND) then
            self._proxy:RemoveBuff(target, CAMERA_NORMAL_KIND)
        end
        if self._proxy:CheckBuffByKind(target, CAMERA_OVERRIDE_KIND) then
            self._proxy:RemoveBuff(target, CAMERA_OVERRIDE_KIND)
        end
        return
    end

    -- 优先镜头接管时只清理普通类型；避免 0.2 秒后又把普通镜头加回玩家身上。
    if self:HasOverrideCameraBuff(target) then
        self:ClearCameraBuff()
        if self._proxy:CheckBuffByKind(target, CAMERA_NORMAL_KIND) then
            self._proxy:RemoveBuff(target, CAMERA_NORMAL_KIND)
        end
        return
    end

    local tier = self:GetCameraTier(target)
    if tier == 0 then
        self:ClearCameraBuff()
        return
    end
    local buffId = CAMERA_BUFF_BASE_ID + tier
    if target == self._cameraTargetUUID and buffId == self._cameraBuffId and self._proxy:GetBuffStacks(target, buffId) > 0 then
        return
    end

    self:ClearCameraBuff()
    self._proxy:ApplyMagic(self._uuid, target, buffId, 1, 0, 0)
    self._cameraTargetUUID = target
    self._cameraBuffId = buffId
end

---Boss 离场时清理玩家身上残留的镜头档位。
function XChar8031:OnTerminate()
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
    self:UpdateVortexLifetime(true)
    self._vortexHitMissiles = false
    self._vortexRemovalUUIDs = false
    self._proxy:UnregisterEventByTarget(NpcCalcDamageAfter, self._uuid)
    self:ClearCameraBuff()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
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

---仅处理本Boss生成的8036/8037成功拼刀；请求合并到召唤者的同一更新点，不在双方脚本各自顿帧。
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
    if not parent or parent.UUID ~= self._uuid or templateId ~= TWIN_CHAOS_NPC_ID and templateId ~= TWIN_COMMANDER_NPC_ID then
        return
    end

    -- 去重按实际执行时刻判断，避免把冷却末尾、延迟后本应生效的下一次拼刀吞掉。
    local hitStopTime = self._proxy:GetFightTime() + PARRY_FEEDBACK_DELAY
    if self._twinParryHitStopTime >= 0 or hitStopTime < self._twinParryHitStopUntil then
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

---普通破韧时交由引擎处理受击；其余状态沿用受击窗口逻辑，格挡动作延后到本次伤害结算时触发。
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
    if not proxy:CheckBuffByKind(npcUUID, SUPER_ARMOR_BUFF_ID) then
        proxy:ApplyMagic(npcUUID, npcUUID, HIT_WINDOW_BUFF_MAGIC_ID, 1, 0, 0)
    end

    if proxy:GetBuffStacks(npcUUID, DEFENSE_BUFF_ID) > 0 and proxy:GetBuffStacks(npcUUID, DEFENSE_BLOCK_BUFF_ID) == 0 then
        -- 保留格挡优先级；这里只等待伤害结算，不提前释放格挡或执行普通受击中断。
        return
    end

    if proxy:GetBuffStacks(npcUUID, HIT_INTERRUPT_BUFF_ID) > 0 then
        -- 默认受击会在此事件结束后由引擎启动，无需手动切换动画。
        proxy:AbortAction(npcUUID, true)
    end
end

---普通伤害扣血前尝试格挡；释放成功后本次伤害减半，再执行首次跨越血线的保底。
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

    if not proxy:IsNpcDead(npcUUID)
        and not self.isNormalBroken
        and not proxy:GetNpcInBrokenState(npcUUID)
        and not proxy:CheckBuffByKind(npcUUID, NORMAL_BREAK_STATE_BUFF_ID)
        and proxy:GetBuffStacks(npcUUID, DEFENSE_BUFF_ID) > 0
        and proxy:GetBuffStacks(npcUUID, DEFENSE_BLOCK_BUFF_ID) == 0 then
        local defenseTargetUUID = eventArgs.Launcher or 0
        local defenseTargetValid = defenseTargetUUID ~= npcUUID and proxy:CheckNpc(defenseTargetUUID) and not proxy:IsNpcDead(defenseTargetUUID)
        -- 优先面向本次伤害发起者；无效时沿用最高仇恨目标，回退失败也不跳过血线保护。
        if not defenseTargetValid then
            defenseTargetUUID = self:GetMaxThreatNpc()
            defenseTargetValid = defenseTargetUUID ~= npcUUID and proxy:CheckNpc(defenseTargetUUID) and not proxy:IsNpcDead(defenseTargetUUID)
        end

        if defenseTargetValid then
            proxy:AbortAction(npcUUID, true)
            if proxy:CastActionToTargetEx(npcUUID, DEFENSE_ACTION_ID, defenseTargetUUID, DEFENSE_START_TIME, DEFENSE_END_TIME) then
                -- 与代理的整数四舍五入规则一致，血线判断也使用实际写入的减伤结果。
                physical = floor(physical * DEFENSE_DAMAGE_MULTIPLIER + 0.5)
                elemental = floor(elemental * DEFENSE_DAMAGE_MULTIPLIER + 0.5)
                damage = physical + elemental
                proxy:SetAfterDamageMagicContext(eventArgs.ContextId, physical, elemental, eventArgs.FinalHackDamage or 0)
            else
                Error("Char_8031 防御技能释放失败", DEFENSE_ACTION_ID, npcUUID, defenseTargetUUID, eventArgs.ContextId)
            end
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
        -- 释放8031024或持有8031092时跳过35%锁血和无敌，不消耗该血线的首次触发标记。
        if not self[gate.TriggeredKey] and currentHp >= threshold and currentHp - damage <= threshold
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
    -- 保留基类破韧通知与标记，不添加通用瘫痪，让状态树继续战斗。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)

    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:RemoveBuff(npcUUID, BROKEN_RECOVERY_IMMUNE_BUFF_ID)
    -- 本次伤害结算先于削韧，可能已经启动格挡；只中断该动作，不影响其他战斗技能。
    if proxy:CheckNpcCurrentAction(npcUUID, DEFENSE_ACTION_ID) then
        proxy:AbortAction(npcUUID, true)
    end

    if IsDebug then
        Debug("Char_8031 即将进入普通破韧")
    end
end

---破韧正式生效后添加易伤，并立即刷新韧性条显示。
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8031:OnNormalBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNormalBrokenAfter(self, launcherUUID, targetUUID, magicId)
    if self._proxy:GetBuffStacks(self._uuid, BROKEN_VULNERABLE_BUFF_ID) == 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, BROKEN_VULNERABLE_BUFF_ID, 1, 0, 0)
    end
    self:UpdateResilienceUi()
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
                self._twinParryHitStopUntil = now + TWIN_PARRY_HIT_STOP_COOLDOWN
            end
        end
    end
    Base.Update(self, dt)
end

---交出控制权时取消尚未执行的合击顿帧；已触发的原生时间缩放自行到期。
function XChar8031:CancelControl()
    self._twinParryHitStopTime = -1
    self._twinParryHitStopUntil = 0
    Base.CancelControl(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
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
            if templateId == TWIN_CHAOS_NPC_ID or templateId == TWIN_COMMANDER_NPC_ID then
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

---平时只清理自己记录的档位；优先镜头接管时由 OnUpdate 清理整组普通镜头。
function XChar8031:ClearCameraBuff()
    local target = self._cameraTargetUUID
    local buffId = self._cameraBuffId
    if target ~= 0 and self._proxy:CheckNpc(target) and buffId ~= 0 and self._proxy:GetBuffStacks(target, buffId) > 0 then
        -- 普通第二档的类型与优先镜头组重叠；两组共存时交由清理普通组的分支处理。
        if buffId ~= CAMERA_BUFF_BASE_ID + 2 or not self:HasOverrideCameraBuff(target) then
            self._proxy:RemoveBuff(target, buffId)
        end
    end
    self._cameraTargetUUID = 0
    self._cameraBuffId = 0
end

---普通镜头的第二档 8031102 也含优先类型，需从该类型的 Buff 数量中扣除。
---@param target number
---@return boolean
function XChar8031:HasOverrideCameraBuff(target)
    local overrideCount = self._proxy:GetBuffCountByKind(target, CAMERA_OVERRIDE_KIND)
    local normalTierTwoCount = self._proxy:GetBuffStacks(target, CAMERA_BUFF_BASE_ID + 2) > 0 and 1 or 0
    return overrideCount > normalTierTwoCount
end

---高度和空地状态分五组，水平距离分三档，映射到 8031001～8031015。
---@param target number
---@return number
function XChar8031:GetCameraTier(target)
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

    -- 延迟一点执行，与8020的拼刀反馈保持一致。
    self._proxy:AddTimerTask(PARRY_FEEDBACK_DELAY, function()
        if not self._proxy:CheckNpc(self._uuid) then
            return
        end

        -- Boss顿帧。
        self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)

        if not counterNpcUUID or not self._proxy:CheckNpc(counterNpcUUID) or not self._proxy:IsPlayerNpc(counterNpcUUID) then
            return
        end

        -- 玩家顿帧。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)

        -- 玩家震屏。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, PARRY_SHAKE_MAGIC_ID, 1, 0, 0)

        -- 玩家FOV变化。
        self._proxy:ApplyMagic(self._uuid, counterNpcUUID, PARRY_FOV_MAGIC_ID, 1, 0, 0)
    end)
end

return XChar8031
