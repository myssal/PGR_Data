--v12
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8031 : XHaru20MonsterBase
---@field _cameraUpdateTime number
---@field _cameraTargetUUID number
---@field _cameraBuffId number
---@field _hp70Protected boolean
---@field _hp35Protected boolean
---@field _defenseBuffRemoveTime number
---@field _vortexHitMissiles table<number, boolean>|false
---@field _vortexRemovalUUIDs number[]|false
local XChar8031 = XDlcScriptManager.RegCharScript(8031, "XChar8031", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcCalcDamageAfter = EWorldEvent.NpcCalcDamageAfter
local abs = math.abs
local Error = XLog.Error
local ipairs = ipairs
local floor = math.floor
local Debug = XLog.Debug
local max = math.max
local IsDebug = XMain.IsDebug
local Life = ENpcAttrib.Life
local pairs = pairs
local Missile = CS.StatusSyncFight.EActorType.Missile
local NpcAddBuff = EWorldEvent.NpcAddBuff

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local VORTEX_ACTION_ID = 8031014
local VORTEX_MISSILE_ID = 8031011
local VORTEX_HIT_MARKER_BUFF_ID = 8031090
local VORTEX_EMPTY_LIFETIME = 3
local EMPTY_TAGS = {}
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
local PARRY_FEEDBACK_MISSILE_ID = 8021118
local PARRY_HIT_STOP_MAGIC_ID = 8020096
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5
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
-- 受击bufF/格挡buff存在期间，受击时打断技能，进入受击动画/格挡动画
local HIT_INTERRUPT_BUFF_ID = 8031009
local HIT_WINDOW_BUFF_MAGIC_ID = 8031082
local SUPER_ARMOR_BUFF_ID = 8038002
local DEFENSE_BUFF_ID = 8031011
local DEFENSE_ACTION_ID = 8031028
local DEFENSE_START_TIME = 0.267
local DEFENSE_BUFF_DURATION = 0.5
-- 普通伤害在扣血前触发一次阶段保底，分别记录两个血线是否已触发。
local INVINCIBLE_BUFF_ID = 7008001
local HP_GATES = {
    { Permille = 700, TriggeredKey = "_hp70Protected" },
    { Permille = 350, TriggeredKey = "_hp35Protected" },
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---关闭普通韧性与 OD，保留受击、血量伤害等其他基础模块。
function XChar8031:OnConfig()
    self.moduleConfigs.NormalBreakModule.Enabled = false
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
    -- 普通韧性停用后不再累计削韧，也不会进入普通破韧。
    self._proxy:SetNpcBreakGaugeActive(self._uuid, false)
    self._proxy:SetNpcOverDriveActive(self._uuid, false)
    self._cameraUpdateTime = 0
    self._cameraTargetUUID = 0
    self._cameraBuffId = 0
    self._hp70Protected = false
    self._hp35Protected = false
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
    -- 格挡窗口独立于镜头节流，按自身逻辑时间在 0.5 秒后移除。
    local defenseBuffRemoveTime = self._defenseBuffRemoveTime
    if defenseBuffRemoveTime >= 0 and self._proxy:GetNpcTime(self._uuid) >= defenseBuffRemoveTime then
        self._defenseBuffRemoveTime = -1
        self._proxy:RemoveBuff(self._uuid, DEFENSE_BUFF_ID)
    end

    -- 漩涡使用自身逻辑时间逐帧检查，不受镜头的 0.2 秒节流或提前返回影响。
    self:UpdateVortexLifetime(false)
    self._cameraUpdateTime = self._cameraUpdateTime + dt
    if self._cameraUpdateTime < CAMERA_UPDATE_INTERVAL then
        return
    end
    self._cameraUpdateTime = self._cameraUpdateTime % CAMERA_UPDATE_INTERVAL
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
    self._defenseBuffRemoveTime = -1
    self:UpdateVortexLifetime(true)
    self._vortexHitMissiles = false
    self._vortexRemovalUUIDs = false
    self._proxy:UnregisterEventByTarget(NpcCalcDamageAfter, self._uuid)
    self:ClearCameraBuff()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---命中标记由子弹的发射者 Magic 添加；原生 Buff 同步保留来源子弹 UUID。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffTableId number
---@param buffKinds table
---@param buffUUID number
function XChar8031:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffTableId ~= VORTEX_HIT_MARKER_BUFF_ID then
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

---仅在没有8038002时，受击添加8031082；保留原有受击打断与格挡处理，两个 Buff 同时存在时优先防御。
---@param launcherUUID number
---@param targetUUID number
---@param hitType number
function XChar8031:OnHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnHitBegin(self, launcherUUID, targetUUID, hitType)
    if targetUUID ~= self._uuid then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckBuffByKind(npcUUID, SUPER_ARMOR_BUFF_ID) then
        proxy:ApplyMagic(npcUUID, npcUUID, HIT_WINDOW_BUFF_MAGIC_ID, 1, 0, 0)
    end

    if proxy:GetBuffStacks(npcUUID, DEFENSE_BUFF_ID) > 0 then
        local defenseTargetUUID = launcherUUID
        -- 优先面向本次攻击者；攻击者失效时回退到当前最高仇恨目标。
        if defenseTargetUUID == npcUUID or not proxy:CheckNpc(defenseTargetUUID) or proxy:IsNpcDead(defenseTargetUUID) then
            defenseTargetUUID = self:GetMaxThreatNpc()
            if defenseTargetUUID == npcUUID or not proxy:CheckNpc(defenseTargetUUID) or proxy:IsNpcDead(defenseTargetUUID) then
                return
            end
        end

        -- 每次受击都打断当前动作，带有效目标从指定时间点重新播放防御动作。
        proxy:AbortAction(npcUUID, true)
        if not proxy:CastActionToTargetEx(npcUUID, DEFENSE_ACTION_ID, defenseTargetUUID, DEFENSE_START_TIME, 0) then
            Error("Char_8031 防御技能释放失败", DEFENSE_ACTION_ID)
        end
        return
    end

    if proxy:GetBuffStacks(npcUUID, HIT_INTERRUPT_BUFF_ID) > 0 then
        -- 默认受击会在此事件结束后由引擎启动，无需手动切换动画。
        proxy:AbortAction(npcUUID, true)
    end
end

---伤害公式算完、实际扣血前，将首次跨越血线的普通伤害截到血线并加无敌。
---@param eventArgs table
function XChar8031:AfterDamageCalc(eventArgs)
    Base.AfterDamageCalc(self, eventArgs)
    if not eventArgs or eventArgs.Target ~= self._uuid or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local physical = eventArgs.PhysicalDamage or 0
    local elemental = eventArgs.ElementDamage or 0
    -- 此接口只改写普通伤害；真实伤害和混合伤害需要在 C# 最终扣血处处理。
    if (eventArgs.RealDamage or 0) > 0 or (physical > 0 and elemental > 0) then
        return
    end
    local damage = physical + elemental
    if damage <= 0 then
        return
    end

    -- 护盾有伤害类型限制，护盾总值不能当作本次可抵扣量使用。
    if self._proxy:GetNpcProtector(self._uuid) > 0 then
        return
    end

    local maxHp = self._proxy:GetNpcAttribMaxValue(self._uuid, Life)
    local currentHp = self._proxy:GetNpcAttribValue(self._uuid, Life)
    if maxHp <= 0 or currentHp <= 0 then
        return
    end

    for _, gate in ipairs(HP_GATES) do
        -- 与状态树的千分比求值器一致：整数除法向下取整。
        local threshold = floor(maxHp * gate.Permille / 1000)
        if not self[gate.TriggeredKey] and currentHp >= threshold and currentHp - damage <= threshold then
            local cappedDamage = currentHp - threshold
            self._proxy:SetAfterDamageMagicContext(eventArgs.ContextId, physical > 0 and cappedDamage or 0, elemental > 0 and cappedDamage or 0, eventArgs.FinalHackDamage or 0)
            self[gate.TriggeredKey] = true
            if self._proxy:GetBuffStacks(self._uuid, INVINCIBLE_BUFF_ID) == 0 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, INVINCIBLE_BUFF_ID, 1, 0, 0)
            end
            return
        end
    end
end

---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8031:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 必须调用 Base，否则会丢失基类添加 1000521 的效果。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)

    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000524, 0, 0, 0)
    if IsDebug then
        Debug("Char_8031 即将进入普通破韧")
    end
end

---@param targetUUID number
function XChar8031:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._proxy:RemoveBuff(self._uuid, 1000524)
    if IsDebug then
        Debug("Char_8031 移除普通破韧瘫痪")
    end
end

---拼刀逻辑
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag userdata
---@param counterTag userdata
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
function XChar8031:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    if triggerNpcUUID ~= self._uuid then
        return
    end

    if not PARRY_MISSILE_IDS[triggerMissileTemplateId] then
        return
    end

    local triggerMatched = GameplayTag.CSMatchAnyTag(triggerTag or EMPTY_TAGS, PARRY_TRIGGER_TAGS)

    local counterMatched = GameplayTag.CSMatchAnyTag(counterTag or EMPTY_TAGS, PARRY_COUNTER_TAGS)

    if not triggerMatched or not counterMatched then
        return
    end

    if contextId then
        self._proxy:SetTriggerCounterContextValue(contextId, true)
    end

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
    Base.Update(self, dt)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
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
    self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, PARRY_FEEDBACK_MISSILE_ID, PARRY_FEEDBACK_MISSILE_ID, feedbackX, feedbackY, feedbackZ, feedbackX, feedbackY, feedbackZ, 1)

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
