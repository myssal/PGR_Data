--v38
--------------------------------------------------------------------require文件--------------------------------------------------------------------

---@type XRelinkCharBase
local Base = require("Character/FightCharBase/XRelinkCharBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---Relink七实芒星之迹风格1角色脚本
---@class XChar1052 : XRelinkCharBase
---@field _skill1CountdownOwned boolean 是否正在显示剑盾技能1的派生倒计时。
---@field _pendingFormRecovery boolean 是否等待初始化完成后恢复形态。
---@field _pendingCoreEnergyBuffCheck boolean 是否需要在下一次Update检查星芯上限Buff。
---@field _overReleaseHintOwned boolean 是否需要在切离本地角色时收回普攻超解提示。
---@field _lastDefendHitTime number 上次有效防御结算的战斗时间，-1表示尚未结算。
---@field _defendInputUnlockTime number 普通格挡后允许再次进入举盾起手或loop的战斗时间。
---@field _preciseGuardSettled boolean 本次举盾的精防机会是否已消耗，普通格挡后也不再接收旧精防回调。
---@field _defendTransition boolean 是否正在防御动作之间切换，切换时保留结算间隔。
---@field _defendEnergyExhausted boolean 是否已经清理零能量防御效果。
---@field _preciseGuardWaitRelease boolean 剑盾精防后是否等待松键。
---@field _preciseGuardRepressed boolean 剑盾精防后是否已经重新按键。
---@field _wrestleDashImpact table|false
---@field _skillTimer number
---@field _wristleCameraAngle number
---@field _limitSkill1 number
---@field _limitSkill2 number
---@field AxeWrestleInput boolean
---@field LockPartForWrestle number
---@field LockTargetKeeper number
---@field _wrestleTimer number
---@field _wrestleInputCount number
---@field BladeReleaseCoe number
---@field OverReleaseCoe number
---@field OverReleaseCoeAdd number
---@field WrestleTarget number
---@field _skill10523203HitMissiles table
---@field _meteorGeneration number
---@field _meteorJumpAttempts number
---@field _meteorJumpSuccesses number
---@field _meteorJumpLastResult boolean
---@field _meteorJumpStreak number
---@field _skill10523208BurstOffsets table
---@field _meteorPendingHit table|false
---@field _switchMeteorCollecting boolean
---@field _switchMeteorRecord table|false
---@field _wrestleTierBoss number|false
---@field _wrestleTierCurrent number|false
---@field _wrestleTierPending number|false
---@field _wrestleTierWait number
---@field _wrestleTierEnding boolean
---@field _pendingWrestleEffectCleanup boolean 是否等待首次更新清理恢复的角力特效。
---@field _wrestleTierSoundCurrent number|false 当前已进入的音效档位，false表示已退出。
local XCharR5Nanami1 = XDlcScriptManager.RegCharScript(1052, "XChar1052", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local Gameplay = CS.StatusSyncFight.EActorType.Gameplay
local Wrestle2 = CS.StatusSyncFight.EGameplayType.Wrestle2
local Wrestle2End = EWorldEvent.Wrestle2End
local Wrestle2Result = EWorldEvent.Wrestle2Result
local Wrestle2StageChanged = EWorldEvent.Wrestle2StageChanged
---@type table
local Vector3
---@type function
local CalcDashPose
local max = math.max
---@type function
local Distance
local CustomEnergyGroup1 = ENpcAttrib.CustomEnergyGroup1
local Wrestle2ProgressEvent = EWorldEvent.Wrestle2ProgressEvent
local NpcAfterSyncCounterSuccess = EWorldEvent.NpcAfterSyncCounterSuccess
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcSkillActionKeyframeSendEvent = EWorldEvent.NpcSkillActionKeyframeSendEvent
local NpcWrestleStart = EWorldEvent.NpcWrestleStart
local NpcWrestlePursuit = EWorldEvent.NpcWrestlePursuit
local NpcWrestleReversal = EWorldEvent.NpcWrestleReversal
local NpcDamage = EWorldEvent.NpcDamage
local MissileHit = EWorldEvent.MissileHit
local MissileDead = EWorldEvent.MissileDead
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcChangeProtector = EWorldEvent.NpcChangeProtector
local NpcChangeDamageBeforeCalc = EWorldEvent.NpcChangeDamageBeforeCalc
local NpcHurtProtector = EWorldEvent.NpcHurtProtector
local random = math.random
local ipairs = ipairs
local pairs = pairs
local type = type
local Punish = EWrestle2Stage.Punish
local EndPerform = EWrestle2Stage.EndPerform
local None = EWrestle2Stage.None
local Success = EWrestle2Result.Success
local TWrestle = EWrestle2FlowType.TWrestle
local CustomEnergyGroup2 = ENpcAttrib.CustomEnergyGroup2
local insert = table.insert
local min = math.min
local Ball3 = ENpcOperationKey.Ball3
local Ball1 = ENpcOperationKey.Ball1
local floor = math.floor
local Ball4 = ENpcOperationKey.Ball4
local Ball5 = ENpcOperationKey.Ball5
local Ball6 = ENpcOperationKey.Ball6
local Ball7 = ENpcOperationKey.Ball7
local Ball8 = ENpcOperationKey.Ball8
local Ball9 = ENpcOperationKey.Ball9
local Enemy = ENpcTargetType.Enemy
local Dodge = ENpcOperationKey.Dodge
local Move = ENpcAction.Move
local Jump = ENpcAction.Jump
local RelinkQte = ENpcOperationKey.RelinkQte
local Error = XLog.Error
local DodgeEnergy = ENpcAttrib.DodgeEnergy
local IsClient = XMain.IsClient

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local METEOR_DAMAGE_MAGICS = { [10523203] = 1052017, [10521902] = 1052001, [10521402] = 1052014, [10521403] = 1052014 }
local DEFEND_HIT_INTERVAL = 0.5
local DEFEND_INPUT_UNLOCK_NOTE_KEY = 1052006
local SWORD_SHIELD_DEFEND_END_ACTION_ID = 1052025
local AXE_DEFEND_END_ACTION_ID = 1052037
local WRESTLE_TIER_MAGICS = { 1052429, 1052430, 1052431 }
local WRESTLE_WINDOW_MAGIC = 1052432
local WRESTLE_TIER_STABLE_TIME = 0.3
local WRESTLE_SUCCESS_EFFECT_END_TIME = 1.1
local STRONG_ATTACK_BUFF_ID = 1052254
local STRONG_ATTACK_BASE_DURATION = 3.5
local AXE_STRONG_ATTACK_DURATION = 5
local WAR_CRY_TALENT_ID = 1052904
local WAR_CRY_EXTRA_DURATION = 3
local FORM_STATE_BB_KEY = 1052005
local SWORD_SHIELD_FORM_BUFF_ID = 105217
local AXE_FORM_BUFF_ID = 105218
local SWORD_SKILL1_WINDOW_BUFF = 105219
-- 星芯上限初始化的Buff模板、Kind和添加Magic同号。
local CORE_ENERGY_INIT_ID = 105239
local OVER_RELEASE_ATTACK_HINT_BUFF = 1052438
local OVER_RELEASE_ATTACK_ENTRIES = {
    { SkillId = 105208, ActionId = 1052019 }, -- 斧长按超解
    { SkillId = 105218, ActionId = 1052027 }, -- 格挡派生超解
    { SkillId = 105240, ActionId = 1052042 }, -- 完美格挡派生超解
}
local WRESTLE_ACTION_ANIMATION_LAYERS = {
    [1052081] = 0, -- 斧形态角力接入使用剑盾动画。
    [1052094] = 1, -- 超解反击使用斧动画。
    [1052095] = 0, -- 跳斩反击使用剑盾动画。
}
local LIMIT_SKILL_CV_MAGIC = 1052514
local BREAK_PURSUIT_CV_MAGIC = 1052515
local WRESTLE_TIER_ENTER_SOUND_MAGICS = { 1052523, 1052524, 1052525 }
local WRESTLE_TIER_EXIT_SOUND_MAGICS = { 1052530, 1052531, 1052532 }
local WRESTLE_TIER_EXIT_SOUND_DELAY = 0.2
local WRESTLE_SUCCESS_EXIT_SOUND_DELAY = 0.5

--------------------------------------------------------------------临时变量--------------------------------------------------------------------

local _wrestleDashImpact = { PassiveDelay = 0.05 }
---@type function
local FindGameplay
-- 角力2.0：档位入口Magic与Buff Kind同号；稳定0.3秒再切档。

-- 1052085开始后1.1秒清理角力特效；提前退出动作时仍立即清理。

---@type function
local CanFinishMeteorJumpGroup

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XCharR5Nanami1:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._skill1CountdownOwned = false
    self._pendingCoreEnergyBuffCheck = true
    self._overReleaseHintOwned = false
    self._wrestleDashImpact = false
    self._wrestleTierSoundCurrent = false
    -- 重连后的新实例没有角力记录；正常角力交还控制权时保留已有记录和成功收尾。
    self._pendingWrestleEffectCleanup = isGainControl and not self._wrestleTierBoss

    self:ResetDefendState(true)
    ---- 技能计时器
    self._skillTimer = 0
    ---- 角力象限镜头用
    self._wristleCameraAngle = 0
    ---- 极限技1
    self._limitSkill1 = 1052068
    ---- 极限技2
    self._limitSkill2 = 1052074
    ---- 斧角力流程输入监听开关
    self.AxeWrestleInput = false
    ---- 角力用白龙锁定部位id
    self.LockPartForWrestle = 8001006
    ----角力期间部位锁定记录id（占位用，无实际对应id）
    self.LockTargetKeeper = 8001001
    ----斧角力期间计时
    self._wrestleTimer = 0
    ----斧角力期间输入计数
    self._wrestleInputCount = 0
    ----剑解气势系数
    self.BladeReleaseCoe = 0.0015
    ----超解气势系数
    self.OverReleaseCoe = 0.0015
    ----超解气势系数增长系数
    self.OverReleaseCoeAdd = 0.5
    ----存个角力响应对象
    self.WrestleTarget = 0
    ----记录10523203、10521902实例命中过的目标及追加子弹定时器状态
    self._skill10523203HitMissiles = self._skill10523203HitMissiles or {}
    for key in pairs(self._skill10523203HitMissiles) do
        self._skill10523203HitMissiles[key] = nil
    end
    self._meteorGeneration = 0
    ----成功召唤共用计数：前三次普通，第四次强化（跳斩2颗、超解5颗）
    -- 先天持有陨星开关时才初始化计数，避免未启用陨星的角色开局显示0。
    if self:IsMeteorEnabled() then
        self:SetMeteorLaunchCount(0)
    end
    self._meteorJumpAttempts = 0
    self._meteorJumpSuccesses = 0
    self._meteorJumpLastResult = false
    self._meteorJumpStreak = 0
    ----10523208连发时每一发的出生位置偏移（相对目标朝向：x左右、y上下、z前后）
    self._skill10523208BurstOffsets = {
        { x = -3, y = 0, z = -3 },
        { x = 3, y = 0, z = -3 },
        { x = 3, y = 0, z = 3 },
        { x = -3, y = 0, z = 3 },
    }

    ----黑板值处理
    ----存能量黑板值
    self._proxy:RegisterBBSync(1, self._uuid, 1052001)
    self._proxy:SetBBInt(1, self._uuid, 1052001, self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1))
    ----存剑解气势系数到黑板
    self:RegBB(1052002)
    self:SetBBFloat(1052002, 0.0015)
    ----存超解气势系数到黑板
    self:RegBB(1052003)
    self:SetBBFloat(1052003, 0.0015)
    ----存超解气势增长系数到黑板
    self:RegBB(1052004)
    self:SetBBFloat(1052004, 0.5)

    -- 保存同步形态；技能按钮在初始化完成后的首次更新恢复。
    self:InitFormRecovery()
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
function XCharR5Nanami1:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    Base.OnWrestle2Result(self, bossUUID, tRoleUUID, wrestleId, result, failReason)
    if tRoleUUID == self._uuid and bossUUID == self._wrestleTierBoss then
        -- 结果先于收尾阶段派发，此时仍持有退出前最后一次真正进入的档位。
        self:ExitWrestleTierSound(result)
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XCharR5Nanami1:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self:ResetDefendState(true)
    end
end

----endregion

---@param launcher number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
function XCharR5Nanami1:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)
    if eventName == "AddStrongAttack" then
        if launcher ~= self._uuid then
            return
        end
        if skillActionId == 1052011 then
            self:AddStrongAttack(STRONG_ATTACK_BASE_DURATION)
        elseif skillActionId == 1052012 then
            local duration = STRONG_ATTACK_BASE_DURATION
            if self._proxy:CheckBuffByKind(self._uuid, WAR_CRY_TALENT_ID) then
                duration = duration + WAR_CRY_EXTRA_DURATION
            end
            self:AddStrongAttack(duration)
        elseif skillActionId == 1052013 then
            self:AddStrongAttack(AXE_STRONG_ATTACK_DURATION)
        end
        return
    end
    if eventName == "AddCoreEnergyL1" then
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052818, 1, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105238, 1, 0, 0)
        end
    end

    if eventName == "AddCoreEnergyL2" then
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052818, 2, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105238, 2, 0, 0)
        end
    end

    if eventName == "AddCoreEnergyL3" then
        if self._proxy:CheckBuffByKind(self._uuid, 1052821) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052818, 3, 0, 0)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105238, 3, 0, 0)
        end
    end

    if eventName == "SupportPortal" then
        self._proxy:AbortAction(self._uuid, true)
        local _, locktargetUUID = self._proxy:GetLockTarget()
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:CastActionToTargetEx(self._uuid, 1052050, locktargetUUID, 0, 5)
        else
            self._proxy:CastActionToTargetEx(self._uuid, 1052051, locktargetUUID, 0, 5)
        end
    end

    if eventName == "WrestleAtkLoop" then
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 1052045, 0, 5)
    end

    if eventName == "RandomEmoji" then
        local index = random(1, 3)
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
        self._proxy:CastActionEx(self._uuid, 1052079, 0, 5)
    end
end

---@param missileUUID number
---@param targetNpcUUID number
---@param launcherNpcUUID number
function XCharR5Nanami1:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if not self:IsMeteorEnabled() then
        return
    end

    if launcherNpcUUID ~= self._uuid then
        return
    end

    local success, missileTemplateId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not success or (missileTemplateId ~= 10523203 and missileTemplateId ~= 10521902 and missileTemplateId ~= 10521402 and missileTemplateId ~= 10521403) then
        return
    end

    local isSwitch = missileTemplateId == 10521402 or missileTemplateId == 10521403
    local hitRecord = self._skill10523203HitMissiles[missileUUID]
    if isSwitch then
        local found, actionId, castId = self._proxy:GetMissileActionId(missileUUID)
        local record = self._switchMeteorRecord
        if not found or actionId ~= 1052014 or not record or record.CastId ~= castId then
            return
        end
        -- 105214两颗伤害子弹共用本次施放记录，只触发一次。
        hitRecord = record
        hitRecord.PrimaryTarget = hitRecord.PrimaryTarget or targetNpcUUID
        self._skill10523203HitMissiles[missileUUID] = hitRecord
    end
    if not hitRecord then
        hitRecord = {
            PrimaryTarget = targetNpcUUID,
            HitTargets = {},
            TimerStarted = false,
        }
        self._skill10523203HitMissiles[missileUUID] = hitRecord
    end

    local hasRecordedTarget = false
    for _, hitTargetNpcUUID in ipairs(hitRecord.HitTargets) do
        if hitTargetNpcUUID == targetNpcUUID then
            hasRecordedTarget = true
            break
        end
    end
    if not hasRecordedTarget then
        insert(hitRecord.HitTargets, targetNpcUUID)
    end

    -- MissileHit 在该次碰撞的伤害结算之前同步派发；NpcDamage 原始事件包含 PartId。
    -- 仅接收同来源动作、同次释放、同目标及该子弹伤害 Magic，下一帧即丢弃关联。
    if not hitRecord.MeteorPartId and not hitRecord.MeteorOriginFrozen then
        local found, actionId, castId = self._proxy:GetMissileActionId(missileUUID)
        if found and castId and castId >= 0 then
            local damageMagics = METEOR_DAMAGE_MAGICS
            local pending = { Record = hitRecord, Target = targetNpcUUID, ActionId = actionId, CastId = castId, MagicId = damageMagics[missileTemplateId], Generation = self._meteorGeneration }
            self._meteorPendingHit = pending
            self._proxy:AddTimerTask(0, function()
                if self._meteorPendingHit == pending then
                    self._meteorPendingHit = false
                end
            end)
        end
    end

    if hitRecord.TimerStarted then
        return
    end

    hitRecord.TimerStarted = true
    local isJump = missileTemplateId == 10523203
    if isSwitch and not hitRecord.MeteorSuccess then
        return
    end
    local consumedHundreds = isSwitch and hitRecord.ConsumedHundreds or 0
    local generation = self._meteorGeneration
    local function CanLaunchMeteor()
        return self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid) and generation == self._meteorGeneration and self:IsMeteorEnabled()
    end
    self._proxy:AddTimerTask(0.7, function()
        if not CanLaunchMeteor() then
            return
        end
        hitRecord.MeteorOriginFrozen = true
        local function GetLaunchTargetNpcUUID()
            local launchTargetNpcUUID = hitRecord.MeteorTarget or hitRecord.PrimaryTarget
            if self._proxy:CheckNpc(launchTargetNpcUUID) and not self._proxy:IsNpcDead(launchTargetNpcUUID) then
                return launchTargetNpcUUID
            end

            return 0
        end

        local function Launch10523208(launchOffset)
            if not CanLaunchMeteor() then
                return false
            end
            local launchTargetNpcUUID = GetLaunchTargetNpcUUID()
            if launchTargetNpcUUID == 0 then
                return false
            end

            -- 每颗星生成时取同一受击逻辑部位的当前位置，不查询当前锁定。
            local positionX, positionY, positionZ = self._proxy:GetNpcPartBonePositionOptimise(launchTargetNpcUUID, hitRecord.MeteorPartId or 0)
            if launchOffset then
                local offsetX, _, offsetZ = self._proxy:TransformPointByActorOptimise(launchTargetNpcUUID, launchOffset.x, launchOffset.y, launchOffset.z)
                local npcX, _, npcZ = self._proxy:GetNpcPositionOptimise(launchTargetNpcUUID)
                positionX = positionX + offsetX - npcX
                positionZ = positionZ + offsetZ - npcZ
            end
            -- 部位只决定水平中心；在散布后的实际落点查询地面，避免头部/翅膀高度使星落悬空。
            -- GetGroundDist 已扣除内部射线起点的上抬量，可直接用当前 y 减去距离。
            local groundFound, groundDistance = self._proxy:GetGroundDistOptimise(positionX, positionY, positionZ, 100)
            if groundFound then
                positionY = positionY - groundDistance
            else
                -- 无有效地面碰撞时回退到目标根节点高度，不回退到高处部位。
                local _, npcY = self._proxy:GetNpcPositionOptimise(launchTargetNpcUUID)
                positionY = npcY
            end
            local launchSuccess, missileUUID = self._proxy:LaunchMissile(self._uuid, launchTargetNpcUUID, 10523208, 10523208, 1)
            if not launchSuccess or missileUUID == 0 then
                return false
            end
            local fxSuccess, fxUUID = self._proxy:LaunchMissile(self._uuid, launchTargetNpcUUID, 10523208, 10523209, 1)
            -- 1052952：每颗伤害星星成功生成时回能，特效子弹不重复计数。
            if fxSuccess and fxUUID ~= 0 then
                if self._proxy:CheckBuffByKind(self._uuid, 1052954) then
                    self._proxy:DispatchLuaEvent(4, 1052954, { LauncherUUID = self._uuid })
                end
                local hasTalent, talentLevel = self._proxy:TryQueryBuffLevel(self._uuid, 1052952)
                if hasTalent and talentLevel >= 1 then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052953, min(talentLevel, 5), 0, 0)
                end
            end
            self._proxy:SetMissilePositionOptimise(missileUUID, positionX, positionY, positionZ)
            if fxSuccess and fxUUID ~= 0 then
                self._proxy:SetMissilePositionOptimise(fxUUID, positionX, positionY, positionZ)
            end
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052143, 1, 0, 0)
            return true
        end

        local launchTargetNpcUUID = GetLaunchTargetNpcUUID()
        if launchTargetNpcUUID == 0 then
            return
        end

        local enhanced = self:GetMeteorLaunchCount() >= 3
        if isSwitch then
            -- 继承扣资源时锁定的判定与强化类型，命中阶段不再掷概率。
            enhanced = hitRecord.MeteorEnhanced
        elseif not enhanced and isJump and not self:RollJumpMeteor() then
            return
        end
        if not Launch10523208() then
            return
        end
        if enhanced then
            self:SetMeteorLaunchCount(0)
            local extraCount = isSwitch and consumedHundreds or (isJump and 1 or 4)
            for i = 1, extraCount do
                local offset = self._skill10523208BurstOffsets[(i - 1) % #self._skill10523208BurstOffsets + 1]
                self._proxy:AddTimerTask(0.2 * i, function()
                    Launch10523208(offset)
                end)
            end
        else
            self:SetMeteorLaunchCount(self:GetMeteorLaunchCount() + 1)
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052143, 1, 0, 0)
    end)
end

---@param missileUUID number
function XCharR5Nanami1:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)
    self._skill10523203HitMissiles[missileUUID] = nil
end

---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param physicalDamage number
---@param elementDamage number
---@param elementType number
---@param realDamage number
---@param isCritical boolean
function XCharR5Nanami1:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical)
    if launcherId ~= targetId and targetId == self._uuid then
        if not self._preciseGuardSettled and self._proxy:CheckBuffByKind(self._uuid, 105233) then
            -- 兼容旧弹刀标记；返还和动作均由同一精防机会结算。
            self:TryHandleDefendHit(true, self._proxy:CheckBuffByKind(self._uuid, 8005501), true, launcherId)
        elseif self._proxy:CheckBuffByKind(self._uuid, 105234) then
            self:TryHandleDefendHit(false, false, true, launcherId)
        end
    end
end

---@param LauncherId number
---@param TargetId number
---@param Value number
---@param TotalValue number
function XCharR5Nanami1:XNpcChangeProtectorArgs(LauncherId, TargetId, Value, TotalValue)
    Base.XNpcChangeProtectorArgs(self)
    if TargetId == self._uuid and TotalValue > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052388, 1, 0, 0)
    elseif TargetId == self._uuid and TotalValue == 0 then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052388, 0)
    end
end

---计算伤害前
---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XCharR5Nanami1:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    self._uuid = self._proxy:GetSelfNpcId()
    ----超解伤害修正
    if eventArgs.Id == 1052001 then
        local CurCustomPower1 = self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1) --获取当前的能量
        local HasCustomPower, customPower = self._proxy:TryGetBBInt(1, self._uuid, 1052001) --获取黑板记录的峰值
        local HasOverReleaseCoeAdd, OverReleaseCoeAdd = self:TryGetBBFloat(1052004) --获取黑板中的气势强化系数
        local HasOverReleaseCoe, OverReleaseCoe = self:TryGetBBFloat(1052003) -- 获取黑板中的气势系数
        if self._proxy:CheckBuffByKind(self._uuid, 1052383) then --气势强化与否
            local FinalDMGRate = eventArgs.PhysicalPermyriad * (1 + (customPower - CurCustomPower1) * OverReleaseCoe * (1 + OverReleaseCoeAdd))
            self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, FinalDMGRate, eventArgs.ElementPermyriad, eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
        else
            local FinalDMGRate = eventArgs.PhysicalPermyriad * (1 + (customPower - CurCustomPower1) * OverReleaseCoe)
            self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, FinalDMGRate, eventArgs.ElementPermyriad, eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
        end
        self._proxy:SetBBInt(1, self._uuid, self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1), 0) -- 清除黑板中的峰值
    end
    ----剑解伤害修正
    if eventArgs.Id == 1052017 then
        local HasBladeReleaseCoe, BladeReleaseCoe = self:TryGetBBFloat(1052002)
        local FinalDMGRate = eventArgs.PhysicalPermyriad * (1 + (100 * BladeReleaseCoe))
        self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, FinalDMGRate, eventArgs.ElementPermyriad, eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
    end

    ----防御减伤相关逻辑处理
    if eventArgs.Launcher ~= eventArgs.Target and eventArgs.Target == self._uuid then --受击流程，伤害来源不是自己
        local _, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if self:IsDefendAction(actionId) then
            if self:CheckDefendResources() then
                if actionId == 1052006 or actionId == 1052035 then
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 105261, 1, 0, 0)
                elseif actionId == 1052024 or actionId == 1052036 or actionId == 1052034 or actionId == 1052039 then
                    -- 普通受击动作期间仍可继续防御，减伤不能只靠此前0.5秒Buff残留。
                    self._proxy:ApplyMagic(self._uuid, self._uuid, 105260, 1, 0, 0)
                end
            end
        elseif actionId == 1052025 and not (self._proxy:CheckBuffByKind(self._uuid, 105233) or self._proxy:CheckBuffByKind(self._uuid, 105234)) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105259, 1, 0, 0)
        end
    end

    ----格挡增伤相关处理
    if eventArgs.Id == 1052021 or eventArgs.Id == 1052022 or eventArgs.Id == 1052028 or eventArgs.Id == 1052029 then
        if self._proxy:CheckBuffByKind(self._uuid, 1052900) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052802, 1, eventArgs.ContextId, 1) --格挡伤害金增益
        elseif self._proxy:CheckBuffByKind(self._uuid, 1052906) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052803, 1, eventArgs.ContextId, 1) --格挡伤害红增益
        end
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffTableId table
---@param buffKinds number
function XCharR5Nanami1:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    if npcUUID ~= self._uuid then
        return
    end

    -- 以实际新增的形态标记更新黑板，不能在旧标记移除时清空。
    if buffId == SWORD_SHIELD_FORM_BUFF_ID or buffId == AXE_FORM_BUFF_ID then
        self._proxy:SetBBInt(1, self._uuid, FORM_STATE_BB_KEY, buffId)
        self:RefreshFormSkillGroup(buffId)
    end

    if buffId == SWORD_SKILL1_WINDOW_BUFF and self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
        self._proxy:SetSkillGroup(self._uuid, Ball1, 105209)
        self:RefreshSkill1Countdown(true)
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XCharR5Nanami1:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == CORE_ENERGY_INIT_ID then
        -- 回调触发时Kind索引尚未清理，在下一次Update确认缺失后再补。
        self._pendingCoreEnergyBuffCheck = true
    end
    if npcUUID == self._uuid and buffId == 1052949 then
        self:ResetMeteorState()
    end
    if npcUUID == self._uuid and buffId == SWORD_SKILL1_WINDOW_BUFF then
        self:RefreshSkill1Countdown(false)
        self._proxy:SetSkillGroup(self._uuid, Ball1, 105203)
    end
    if buffId == 105276 then
        self._proxy:AbortAction(self._uuid, true)
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:CastActionEx(self._uuid, 1052044, 0, 5)
        elseif self._proxy:CheckBuffByKind(self._uuid, 105218) then
            self._proxy:CastActionEx(self._uuid, 1052058, 0, 5)
        end
    end
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR5Nanami1:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    self._switchMeteorCollecting = skillId == 1052014 and self:IsMeteorEnabled()
    if self._switchMeteorCollecting then
        self._switchMeteorRecord = { Consumed = 0, HitTargets = {}, TimerStarted = false }
    end
    -- 动作已提交且旧动作已退出；只提前对齐动画层，形态Buff和技能组仍由零秒帧事件处理。
    local animationLayer = WRESTLE_ACTION_ANIMATION_LAYERS[skillId]
    if animationLayer ~= nil then
        self._proxy:SetNpcAnimationLayer(self._uuid, animationLayer)
    end
end

---@param npcUUID number
---@param attribId number
---@param delta number
function XCharR5Nanami1:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID == self._uuid and attribId == CustomEnergyGroup1 and self._switchMeteorCollecting and delta < 0 then
        local record = self._switchMeteorRecord
        record.Consumed = record.Consumed - delta
        -- 当前105214通过一次105238（4级）扣能量，在这次实际扣除时判定。
        self:DecideSwitchMeteor(record)
    end
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR5Nanami1:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid then
        if skillId == 1052014 then
            local record = self._switchMeteorRecord
            if record then
                record.CastId = self._proxy:GetNpcSkillActionCastId(self._uuid, 1052014)
                -- 零消耗没有负向变化事件，仍需判定独立强化。
                self:DecideSwitchMeteor(record)
            end
        end
        self._switchMeteorCollecting = false
    end

    if launcherId ~= self._uuid then
        return
    end

    if skillId == 1052006 or skillId == 1052035 or not self:IsDefendAction(skillId) then
        -- 新的举盾重新提供精防机会；恢复持盾和受击重播不重置间隔。
        self:ResetDefendState()
    end

    if (skillId == 1052094 or skillId == 1052095) and not isAbort then
        -- 角力成功QTE施放后清空两种形态的三技能CD，不等待后摇结束。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052930, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052931, 1, 0, 0)
    end

    if skillId == 1052020 or skillId == 1052040 then
        -- 精确格挡不沿用之前的防御长按，需松开后重新按下。
        self._preciseGuardWaitRelease = true
        self._preciseGuardRepressed = false
    end

    self:SkillCVCast(skillId, isAbort)

    --[已废弃-待review] 极限技消耗已下沉基类XRelinkCharBase（Action表SkillType=60统一判定）
    --if skillId == self._limitSkill1 or skillId == self._limitSkill2 then
    --    self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, 0)
    --end

    if skillId == 1052021 or skillId == 1052022 then
        self._proxy:SetNpcDither(self._uuid, false)
    end

    if skillId == 1052019 then
        --核心技能能量值消耗
        self._proxy:SetBBInt(1, self._uuid, 1052001, self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup1)) --记录峰值
    end

    if skillId == 1052035 or skillId == 1052036 or skillId == 1052037 or skillId == 1052034 or skillId == 1052038 or skillId == 1052039 or skillId == 1052040 or skillId == 1052043 then
        -- 进入斧格挡即断开普攻连段，包括直接进入loop及受击恢复，不保留第一次格挡的续接。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052365, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052366, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052367, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052368, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052369, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052370, 0)
    elseif skillId == 1052065 then
        -- 纯闪避沿用原有续接；后续一旦进入格挡，上面的分支立即清理。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052368, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052369, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052370, 0)
        local continuationBuffId = 0
        if self._proxy:CheckBuffByKind(self._uuid, 1052367) then
            continuationBuffId = 1052370
        elseif self._proxy:CheckBuffByKind(self._uuid, 1052366) then
            continuationBuffId = 1052369
        elseif self._proxy:CheckBuffByKind(self._uuid, 1052365) then
            continuationBuffId = 1052368
        end
        if continuationBuffId ~= 0 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, continuationBuffId, 1, 0, 0)
            -- 来源只使用一次，不能在后续loop、收盾或重新按键时再次生成旧段数。
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052365, 0)
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052366, 0)
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052367, 0)
        end
    end

    --角力相关技能进入
    if skillId == 1052044 then
        self:WrestleEnterCameraNew() --角力发生新镜头
    end
    if skillId == 1052056 then
    end
    if skillId == 1052045 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052136, 1, 0, 0) --模拟扰动震屏
    end
    if skillId == 1052046 then
        self:WrestleFailCameraNew()
    end
    if skillId == 1052047 then
        self:WrestleSuccessCameraNew()
    end

    if skillId == 1052049 then
        self:SupportBlinkCamera()
    end
    if skillId == 1052052 then
        self:UltraBlinkCamera()
    end
    if skillId == 1052056 then
    end
    if skillId == 1052057 then
    end
    if skillId == 1052050 then
    end
    if skillId == 1052051 then
    end
    if skillId == 1052053 then
    end
    if skillId == 1052054 then
    end
    if skillId == 1052058 then
        self:WrestleEnterCameraNew()
    end
    if skillId == 1052059 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052136, 1, 0, 0) --模拟扰动震屏
    end
    if skillId == 1052060 then
        self:WrestleFailCameraNew()
    end
    if skillId == 1052061 then
        self:WrestleSuccessCameraNew()
    end
    if skillId == 1052071 then
        self:SupportBlinkCamera()
    end
    if skillId == 1052076 then
        self:SupportBlinkCamera()
    end

    --弹刀派生相关进入
    if skillId == 1052041 then
        local angle = self._proxy:GetCameraPosInfoOptimise(self._uuid, 0)
        if angle < 70 or angle > 220 then
            return
        else
            self:CounterAttackCamera()
        end
    end
    self._skillTimer = 0
end

---@param skillId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XCharR5Nanami1:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    if self:IsDefendAction(skillId) and not self._defendTransition then
        self:ResetDefendState()
    end

    if skillId == 1052085 and self._wrestleTierEnding then
        self:ClearWrestleTier()
    end

    if skillId == 1052020 or skillId == 1052040 then
        self._preciseGuardWaitRelease = false
        self._preciseGuardRepressed = false
    end

    if skillId == 1052026 or skillId == 1052027 or skillId == 1052041 or skillId == 1052042 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105203, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105204, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105202, 1, 0, 0)
    end

    if skillId == 1052013 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105200, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105201, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105205, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052185, 1, 0, 0)
    end

    if skillId == 1052014 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105203, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105204, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105202, 1, 0, 0)
    end

    if skillId == 1052021 or skillId == 1052022 then
        self._proxy:SetNpcDither(self._uuid, true)
    end

    if skillId == 1052046 or skillId == 1052047 or skillId == 1052060 or skillId == 1052061 then
    end
    if skillId == 1052015 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052365, 1, 0, 0)
    elseif skillId == 1052016 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052366, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052371, 1, 0, 0)
    elseif skillId == 1052017 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052367, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052372, 1, 0, 0)
    elseif skillId == 1052018 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052373, 1, 0, 0)
    end
    if skillId == 1052061 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1, 0, 0)
    end

    if skillId == 1052053 then
        if self._proxy:CheckBuffByKind(self._uuid, 105217) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105203, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105204, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 105202, 1, 0, 0)
        end
    end
    self._skillTimer = 0
    self._wrestleInputCount = 0
end

---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag table
function XCharR5Nanami1:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterSyncCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    -- 变形斩期间自身重弹刀成功，添加后续帧事件使用的标记。
    if counterNpcUUID == self._uuid and self._proxy:CheckNpcCurrentAction(self._uuid, 1052013) and self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Heavy) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052914, 1, 0, 0)
    end

    if counterNpcUUID == self._uuid then
        local isPreciseGuard = self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Block_Precise)
        local isNormalGuard = self:ContainsGameplayTag(counterTag, EGameplayTag.Missile_Parry_Counter_Block_Normal)
        if isPreciseGuard or isNormalGuard then
            -- 普通受击动作中的新弹刀子弹也走此入口；其他弹刀标签不纳入格挡扣费。
            self:TryHandleDefendHit(isPreciseGuard, true, false, triggerNpcUUID)
        end
    end
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
---@param succeed boolean
function XCharR5Nanami1:OnNpcWrestleStart(launcherNpcUUID, targetNpcUUID, succeed)
    Base.OnNpcWrestleStart(self, launcherNpcUUID, targetNpcUUID, succeed)
    self.WrestleTarget = targetNpcUUID
    if targetNpcUUID ~= self._uuid then
        return
    end
    --使用旧有镜头设置
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052284, 1, 0, 0)
    --角力进入强制设置锁定目标
    self.LockTargetKeeper = self._proxy:GetLockTarget()
    self._proxy:SetHardLockToPart(targetNpcUUID, launcherNpcUUID, self.LockPartForWrestle)
    --角力进入设置碰撞关闭
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105289, 1, 0, 0) --关闭碰撞
    --设置白龙不被裁切
    self._proxy:SetNpcDither(launcherNpcUUID, true)
    --移除斧形态offset内容
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052371, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052372, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052373, 1, 0, 0)
    --角力进入隐藏小飞机
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052380, 1, 0, 0)
    --斧角力进入开启角力输入监听
    if self._proxy:CheckBuffByKind(self._uuid, 105218) then
        self.AxeWrestleInput = true
    end
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
function XCharR5Nanami1:OnNpcWrestlePursuit(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestlePursuit(self, launcherNpcUUID, targetNpcUUID)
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
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105290, 1, 0, 0) --开启碰撞
    --角力退出显示小飞机
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052381, 1, 0, 0)
    --角力失败隐藏材质效果
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052377, 1, 0, 0) --角力失败移除斧材质
    self.LockTargetKeeper = 8001001
end

---@param launcherNpcUUID number
---@param targetNpcUUID number
function XCharR5Nanami1:OnNpcWrestleReversal(launcherNpcUUID, targetNpcUUID)
    Base.OnNpcWrestleReversal(self, launcherNpcUUID, targetNpcUUID)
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
    self._proxy:ApplyMagic(self._uuid, self._uuid, 105290, 1, 0, 0) --开启碰撞
    --角力退出显示小飞机
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052381, 1, 0, 0)
    self.LockTargetKeeper = 8001001
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number @ delta time
function XCharR5Nanami1:Update(dt)
    Base.Update(self, dt)
    if self._pendingCoreEnergyBuffCheck then
        self._pendingCoreEnergyBuffCheck = false
        local proxy = self._proxy
        local uuid = self._uuid
        if not proxy:CheckBuffByKind(uuid, CORE_ENERGY_INIT_ID) then
            proxy:ApplyMagic(uuid, uuid, CORE_ENERGY_INIT_ID, 1, 0, 1)
        end
    end
    if self._pendingFormRecovery and not self._proxy:IsNpcDead(self._uuid) then
        self._pendingFormRecovery = false
        self:ReconnectedCheckSkillGroup()
    end
    _wrestleDashImpact.Update(self)
    self:UpdateWrestleTier(dt)
    self:CheckInputDuringAxeWrestle()
    self:UpdateDefendRecover()
    self:RefreshOverReleaseAttackHint(true)
    self:CheckMoveAddParticle()
    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052059) then
        --更新角力时间
        self._wrestleTimer = self._wrestleTimer + dt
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
function XCharR5Nanami1:HandleEvent(eventType, eventArgs)
    _wrestleDashImpact.HandleEvent(self, eventType, eventArgs)
    self:HandleWrestleTierEvent(eventType, eventArgs)
    if eventType == NpcDamage then
        self:CaptureMeteorHitPart(eventArgs)
    elseif eventType == MissileHit and eventArgs.LauncherUUID == self._uuid then
        -- 每次碰撞建立自己的短期关联，不让其他子弹借用上一条命中记录。
        self._meteorPendingHit = false
    end
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == NpcHurtProtector then
        self:XNpcHurtProtectorArgs(eventArgs.LauncherId, eventArgs.TargetId, eventArgs.Value, eventArgs.TotalValue)
    end
end

function XCharR5Nanami1:CancelControl()
    self:RefreshSkill1Countdown(false)
    self:RefreshOverReleaseAttackHint(false)
    self._pendingFormRecovery = false
    self:ResetDefendState(true)
    Base.CancelControl(self)
end

function XCharR5Nanami1:Terminate()
    self:RefreshSkill1Countdown(false)
    self:RefreshOverReleaseAttackHint(false)
    self._pendingFormRecovery = false
    self:ResetDefendState(true)
    self._wrestleDashImpact = false
    self:ClearWrestleTier()
    self._proxy:UnregisterEvent(Wrestle2StageChanged)
    self._proxy:UnregisterEvent(Wrestle2ProgressEvent)
    self._proxy:UnregisterEvent(Wrestle2End)
    self._proxy:UnregisterEvent(Wrestle2Result)
    self._proxy:UnregisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

-- 普攻超解提示跟随释放窗口，不依赖能量变化事件；失去控制时只清提示，不改普攻输入。
---@param checkReady boolean 是否检查释放条件；false 时只清理提示。
---@return nil
function XCharR5Nanami1:RefreshOverReleaseAttackHint(checkReady)
    if not IsClient then
        return
    end
    local proxy = self._proxy
    local uuid = self._uuid
    local isLocalPlayer = uuid == self._localNpc
    if not isLocalPlayer and not self._overReleaseHintOwned then
        return
    end
    local ready = false
    if checkReady and isLocalPlayer and not proxy:IsNpcBackState(uuid) and proxy:CheckCanCastSkill(uuid) then
        for i = 1, #OVER_RELEASE_ATTACK_ENTRIES do
            local entry = OVER_RELEASE_ATTACK_ENTRIES[i]
            -- 动作条件包含资源、形态和派生窗口；技能轨道和当前动作也必须允许打断。
            if proxy:CheckNpcActionCondition(uuid, entry.ActionId) and proxy:CheckNpcCanAbortCurrentSkill(uuid, entry.SkillId) and proxy:CheckNpcCanAbortCurrentAction(uuid, entry.ActionId, 0) then
                ready = true
                break
            end
        end
    end
    self._overReleaseHintOwned = ready
    local hasHint = proxy:CheckBuffByKind(uuid, OVER_RELEASE_ATTACK_HINT_BUFF)
    if ready and not hasHint then
        proxy:ApplyMagic(uuid, uuid, OVER_RELEASE_ATTACK_HINT_BUFF, 1)
    elseif not ready and hasHint then
        proxy:RemoveBuff(uuid, OVER_RELEASE_ATTACK_HINT_BUFF)
    end
end

---@param duration number 本次授予的强攻秒数，包含该来源对应的天赋延长
function XCharR5Nanami1:AddStrongAttack(duration)
    local proxy = self._proxy
    local extraDuration = duration
    if not proxy:CheckBuffByKind(self._uuid, STRONG_ATTACK_BUFF_ID) then
        proxy:ApplyMagic(self._uuid, self._uuid, STRONG_ATTACK_BUFF_ID, 1, 0, 0)
        -- 新建已自带3.5秒；只补本次应得的差值，已有Buff直接追加本次时长。
        extraDuration = extraDuration - STRONG_ATTACK_BASE_DURATION
    end
    if extraDuration ~= 0 then
        proxy:ChangeBuffTimeByTemplateId(STRONG_ATTACK_BUFF_ID, extraDuration, EBuffModifyType.Value, EBuffValueRefType.BornTime)
    end
end

function XCharR5Nanami1:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(Wrestle2StageChanged)
    self._proxy:RegisterEvent(Wrestle2ProgressEvent)
    self._proxy:RegisterEvent(Wrestle2End)
    self._proxy:RegisterEvent(Wrestle2Result)
    self._proxy:RegisterEventByTarget(NpcAfterSyncCounterSuccess, self._uuid) --注册反击
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid) --注册伤害前事件
    self._proxy:RegisterEventByTarget(NpcSkillActionKeyframeSendEvent, self._uuid) -- 注册帧事件内发送事件执行
    self._proxy:RegisterEvent(NpcWrestleStart) --注册角力开始事件
    self._proxy:RegisterEvent(NpcWrestlePursuit) --注册角力失败事件
    self._proxy:RegisterEvent(NpcWrestleReversal) --注册角力弹开事件
    self._proxy:RegisterEvent(NpcDamage) --注册伤害事件
    self._proxy:RegisterEvent(MissileHit) --注册子弹命中事件
    self._proxy:RegisterEvent(MissileDead) --注册子弹销毁事件
    self._proxy:RegisterEvent(NpcCastActionBefore)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, CustomEnergyGroup1)
    self._proxy:RegisterEvent(NpcCastActionAfter) --注册技能释放后事件
    self._proxy:RegisterEvent(NpcExitAction) --注册退出技能事件
    self._proxy:RegisterEvent(NpcChangeProtector) --注册护盾变化事件
    self._proxy:RegisterEventByTarget(NpcChangeDamageBeforeCalc, self._uuid)
end

---@param proxy XDlcCSharpFuncs
---@return XGamePlayWrestle2|nil
function FindGameplay(proxy)
    local actors = proxy.Level:GetActorListCopy()
    for index = 0, actors.Count - 1 do
        local actor = actors[index].Actor
        if actor and actor.ActorType == Gameplay and actor.GameplayType == Wrestle2 then
            return actor
        end
    end
end

---@param character table
---@param eventType number
---@param args table
function _wrestleDashImpact.HandleEvent(character, eventType, args)
    if args.TRoleUUID ~= character._uuid then
        return
    end
    if eventType == Wrestle2End then
        character._wrestleDashImpact = false
        return
    end
    if eventType ~= Wrestle2StageChanged then
        return
    end
    if args.IsResume then
        character._wrestleDashImpact = false
        return
    end
    if args.Stage == EWrestle2Stage.Clash then
        local pending = character._wrestleDashImpact
        if pending
            and not pending.Applied
            and pending.BossUUID == args.BossUUID
            and pending.WrestleId == args.WrestleId
            and character._proxy:CheckActorExist(character._uuid)
            and character._proxy:CheckActorExist(args.BossUUID)
            and not character._proxy:IsNpcDead(character._uuid)
            and not character._proxy:IsNpcDead(args.BossUUID) then
            pending.ClashReached = true
            pending.ImpactAtTime = pending.ImpactAtTime or character._proxy:GetFightTime() + pending.ImpactDelay
            _wrestleDashImpact.Update(character)
        else
            character._wrestleDashImpact = false
        end
        return
    end
    if args.Stage ~= EWrestle2Stage.EnterDash then
        character._wrestleDashImpact = false
        return
    end
    local pending = character._wrestleDashImpact
    if pending and pending.BossUUID == args.BossUUID and pending.WrestleId == args.WrestleId then
        return
    end
    character._wrestleDashImpact = false
    local proxy = character._proxy
    local gameplay = FindGameplay(proxy)
    if not gameplay or gameplay.BossUUID ~= args.BossUUID or gameplay.RoleUUID ~= character._uuid then
        return
    end
    local bossConfig, roleConfig = gameplay.WrestleConfig, gameplay.CounterConfig
    local role = proxy.Level:GetActor(character._uuid)
    local boss = proxy.Level:GetActor(args.BossUUID)
    if not bossConfig or not roleConfig or not role or not boss or bossConfig.Id ~= args.WrestleId then
        return
    end
    local action = role.SkillActionComponent.CurrentSkillAction
    if not action or roleConfig.DashActiveAction == roleConfig.DashCounterFailEnterAction then
        return
    end
    local active = action.Id == roleConfig.DashActiveAction
    if not active and action.Id ~= roleConfig.DashCounterFailEnterAction then
        return
    end
    local config = active and roleConfig or bossConfig
    if not Vector3 then
        Vector3 = CS.UnityEngine.Vector3
    end
    local localPoint = Vector3(bossConfig.DashVirtualPointX, 0, bossConfig.DashVirtualPointZ)
    local bonePosition = boss.Position + boss.Rotation * localPoint
    if not CalcDashPose then
        CalcDashPose = CS.StatusSyncFight.XGamePlayWrestle2.CalcDashPose
    end
    local pose = CalcDashPose(role.Position, role.Rotation, boss.Position, boss.Rotation, bonePosition, roleConfig.DashArenaDistance, active)
    character._wrestleDashImpact = {
        BossUUID = args.BossUUID,
        WrestleId = args.WrestleId,
        Gameplay = gameplay,
        IsActiveEnter = active,
        MoverUUID = active and character._uuid or args.BossUUID,
        TargetPosition = active and pose.RoleMoveTo or pose.BossMoveTo,
        StartTime = proxy:GetFightTime(),
        Duration = config.DashTriggerTime + max(0, config.DashMoveTime),
        ImpactDelay = active and 0 or _wrestleDashImpact.PassiveDelay,
        Applied = false,
    }
end

---@param character table
function _wrestleDashImpact.Update(character)
    local pending = character._wrestleDashImpact
    if not pending or pending.Applied then
        return
    end
    local proxy = character._proxy
    local gameplay = pending.Gameplay
    if not proxy:CheckActorExist(character._uuid)
        or not proxy:CheckActorExist(pending.BossUUID)
        or proxy:IsNpcDead(character._uuid)
        or proxy:IsNpcDead(pending.BossUUID)
        or not gameplay.Fsm
        or (gameplay.Fsm.CurrentStateId ~= CS.StatusSyncFight.EWrestle2Stage.EnterDash and not (pending.ClashReached and gameplay.Fsm.CurrentStateId == CS.StatusSyncFight.EWrestle2Stage.Clash))
        or gameplay.BossUUID ~= pending.BossUUID
        or gameplay.RoleUUID ~= character._uuid then
        character._wrestleDashImpact = false
        return
    end
    local now = proxy:GetFightTime()
    if not pending.ImpactAtTime then
        if not pending.IsActiveEnter and now - pending.StartTime < pending.Duration then
            return
        end
        local mover = proxy.Level:GetActor(pending.MoverUUID)
        if not mover then
            return
        end
        if not Distance then
            Distance = CS.UnityEngine.Vector3.Distance
        end
        if Distance(mover.Position, pending.TargetPosition) > 0.01 then
            return
        end
        pending.ImpactAtTime = now + pending.ImpactDelay
    end
    if now < pending.ImpactAtTime then
        return
    end
    pending.Applied = true
    proxy:ApplyMagic(character._uuid, character._uuid, 1052434, 1, 0, 0)
end

function XCharR5Nanami1:OnSelfReviveEvent()
    Base.OnSelfReviveEvent(self)
    self._pendingCoreEnergyBuffCheck = true
    -- 仅在自身真正复活后恢复挡泥板，出生和断线重连不触发。
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052054, 1, 0, 0)
end

----region 黑板值同步封装用，省两个值
---@param key number
function XCharR5Nanami1:RegBB(key)
    self._proxy:RegisterBBSync(1, self._uuid, key)
end

---@param key number
---@param value number
function XCharR5Nanami1:SetBBInt(key, value)
    self._proxy:SetBBInt(1, self._uuid, key, value)
end

---@param key number
---@param value number
function XCharR5Nanami1:SetBBFloat(key, value)
    self._proxy:SetBBFloat(1, self._uuid, key, value)
end

---@param key number
---@return boolean, number
function XCharR5Nanami1:TryGetBBInt(key)
    return self._proxy:TryGetBBInt(1, self._uuid, key)
end

---@param key number
---@return boolean, number
function XCharR5Nanami1:TryGetBBFloat(key)
    return self._proxy:TryGetBBFloat(1, self._uuid, key)
end

function XCharR5Nanami1:RemoveWrestleTierBuffs()
    for _, kind in ipairs(WRESTLE_TIER_MAGICS) do
        self._proxy:RemoveBuff(self._uuid, kind)
    end
end

---@param result number|nil 不传表示普通退档；Success/Fail分别表示角力成功/失败结算。
function XCharR5Nanami1:ExitWrestleTierSound(result)
    local tier = self._wrestleTierSoundCurrent
    if not tier then
        return
    end
    local magicId = WRESTLE_TIER_EXIT_SOUND_MAGICS[tier]
    local delaySeconds = WRESTLE_TIER_EXIT_SOUND_DELAY
    if result == Success then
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

function XCharR5Nanami1:ClearWrestleTier()
    self._pendingWrestleEffectCleanup = false
    self:ExitWrestleTierSound()
    self._wrestleTierBoss = false
    self._wrestleTierCurrent = false
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    self._wrestleTierEnding = false
    self:RemoveWrestleTierBuffs()
    self._proxy:RemoveBuff(self._uuid, WRESTLE_WINDOW_MAGIC)
end

---@return boolean
function XCharR5Nanami1:RetainWrestleTierForSuccess()
    if not self._wrestleTierCurrent or not self._proxy:CheckNpcCurrentAction(self._uuid, 1052085) then
        return false
    end
    -- 成功收尾保留盾特效；结果通知尚未处理时也按成功规则预约音效。
    self:ExitWrestleTierSound(Success)
    -- 保留最后显示的档位和盾特效，不重新加Buff，避免切入成功动作时重播。
    self._wrestleTierEnding = true
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    return true
end

---@param tier number
function XCharR5Nanami1:ApplyWrestleTier(tier)
    -- 真正切档时预约旧档0.2秒后的退出音效，新档进入音效仍立即播放。
    self:ExitWrestleTierSound()
    -- 仅在窗口首次选档时添加，切档不重播；与档位窗口一起清理。
    if not self._wrestleTierCurrent then
        self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_WINDOW_MAGIC, 1, 0, 0)
    end
    -- 先清后加；不依赖表的Cover，任意时刻最多保留一种档位Buff。
    self:RemoveWrestleTierBuffs()
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_MAGICS[tier], 1, 0, 0)
    self._wrestleTierCurrent = tier
    self._wrestleTierPending = false
    self._wrestleTierWait = 0
    self._wrestleTierSoundCurrent = tier
    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_TIER_ENTER_SOUND_MAGICS[tier], 1)
end

---@param advantage number
function XCharR5Nanami1:QueueWrestleTier(advantage)
    if type(advantage) ~= "number" then
        return
    end
    local tier = advantage < 40 and 1 or (advantage < 70 and 2 or 3)
    if not self._wrestleTierCurrent then
        self:ApplyWrestleTier(tier)
    elseif tier == self._wrestleTierCurrent then
        -- 回到原档取消待切换，边界抖动不会每帧重放Magic。
        self._wrestleTierPending = false
        self._wrestleTierWait = 0
    elseif tier ~= self._wrestleTierPending then
        self._wrestleTierPending = tier
        self._wrestleTierWait = 0
    end
end

---@param eventType number
---@param args table
function XCharR5Nanami1:HandleWrestleTierEvent(eventType, args)
    if eventType ~= Wrestle2StageChanged and eventType ~= Wrestle2ProgressEvent and eventType ~= Wrestle2End then
        return
    end
    if args.TRoleUUID ~= self._uuid then
        return
    end
    if eventType == Wrestle2StageChanged then
        if args.IsResume then
            -- 重连按角力失败处理，仅清理旧表现，不重播档位特效和退出音效。
            self._wrestleTierSoundCurrent = false
            self:ClearWrestleTier()
            return
        end
        if args.Stage ~= EWrestle2Stage.Clash and args.Stage ~= Punish then
            -- 成功动作在EndPerform阶段事件之前释放；角力回到None也不提前移除特效。
            if (args.Stage == EndPerform or args.Stage == None) and args.BossUUID == self._wrestleTierBoss and self:RetainWrestleTierForSuccess() then
                return
            end
            self:ClearWrestleTier()
            return
        end
        -- 仅Clash/Punish选档；成功收尾只保留已有特效，不继续切档。
        if self._wrestleTierBoss ~= args.BossUUID then
            self:ClearWrestleTier()
        end
        self._wrestleTierBoss = args.BossUUID
        self:QueueWrestleTier(args.PlayerAdvantage)
    elseif args.BossUUID == self._wrestleTierBoss then
        if eventType == Wrestle2End then
            if args.Result == Success and self:RetainWrestleTierForSuccess() then
                return
            end
            self:ClearWrestleTier()
        elseif not self._wrestleTierEnding then
            self:QueueWrestleTier(args.CurAdvantage)
        end
    end
end

---@param dt number
function XCharR5Nanami1:UpdateWrestleTier(dt)
    if self._pendingWrestleEffectCleanup then
        -- 已结束的角力重连后不补发结束事件，在Buff恢复完成后补清一次。
        self:ClearWrestleTier()
        return
    end
    if not self._wrestleTierBoss then
        return
    end
    if self._wrestleTierEnding then
        if self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckNpcCurrentAction(self._uuid, 1052085) then
            self:ClearWrestleTier()
        elseif WRESTLE_SUCCESS_EFFECT_END_TIME then
            local found, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
            if found and elapsed >= WRESTLE_SUCCESS_EFFECT_END_TIME then
                self:ClearWrestleTier()
            end
        end
        return
    end
    if self._proxy:IsNpcDead(self._uuid) or self._proxy:Wrestle2GetFlowType() ~= TWrestle then
        self:ClearWrestleTier()
        return
    end
    if self._wrestleTierPending then
        self._wrestleTierWait = self._wrestleTierWait + max(dt, 0)
        if self._wrestleTierWait >= WRESTLE_TIER_STABLE_TIME then
            self:ApplyWrestleTier(self._wrestleTierPending)
        end
    end
end

-- 检查剩余名额是否仍可满足每组3次成功且不连续3次同结果。
---@param remaining number
---@param successes number
---@param lastResult boolean
---@param streak number
---@return boolean
function CanFinishMeteorJumpGroup(remaining, successes, lastResult, streak)
    if successes < 0 or successes > remaining then
        return false
    end
    -- 每组最多六次；遍历余下结果组合，只判断可达性，不改动随机调用次数。
    for combination = 0, 2 ^ remaining - 1 do
        local sequence = combination
        local successCount = 0
        local previousResult = lastResult == true
        local currentStreak = streak
        local hasPrevious = lastResult ~= nil
        local valid = true
        for _ = 1, remaining do
            local result = sequence % 2 == 1
            sequence = sequence // 2
            if hasPrevious and result == previousResult then
                currentStreak = currentStreak + 1
            else
                currentStreak = 1
            end
            if currentStreak > 2 then
                valid = false
                break
            end
            previousResult = result
            hasPrevious = true
            if result then
                successCount = successCount + 1
            end
        end
        if valid and successCount == successes then
            return true
        end
    end
    return false
end

-- 1052949是整套陨星逻辑的开关。
---@return boolean
function XCharR5Nanami1:IsMeteorEnabled()
    return self._proxy:CheckBuffByKind(self._uuid, 1052949)
end

function XCharR5Nanami1:ResetMeteorState()
    -- 使旧的延迟任务失效，重新获得Buff也不会恢复旧任务。
    self._meteorGeneration = (self._meteorGeneration or 0) + 1
    self._skill10523203HitMissiles = self._skill10523203HitMissiles or {}
    for key in pairs(self._skill10523203HitMissiles) do
        self._skill10523203HitMissiles[key] = nil
    end
    self._switchMeteorCollecting = false
    self._switchMeteorRecord = false
    self._meteorJumpAttempts, self._meteorJumpSuccesses = 0, 0
    self._meteorJumpLastResult, self._meteorJumpStreak = false, 0
    self:SetMeteorLaunchCount(0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052947, 0)
end

-- 自定义能量2就是陨星次数，判定与UI读取同一份数据。
---@return number
function XCharR5Nanami1:GetMeteorLaunchCount()
    return self._proxy:GetNpcAttribValueOptimise(self._uuid, CustomEnergyGroup2)
end

-- 1052948的1~4级分别设置次数为0~3。
---@param count number
function XCharR5Nanami1:SetMeteorLaunchCount(count)
    -- 实际赋值时才补齐上限，避免未启用陨星时初始化属性触发计数UI。
    local meteorMaxValue = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, CustomEnergyGroup2)
    if meteorMaxValue < 3 then
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, CustomEnergyGroup2, 3 - meteorMaxValue, 0)
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052948, count + 1, 0, 0)
end

---@param chance number
---@return boolean
function XCharR5Nanami1:RollJumpMeteor(chance)
    if not self:IsMeteorEnabled() then
        return false
    end
    -- fullchain超算期间普通判定必出，不占用六次概率组或连续记录。
    local fullChainContext = self._proxy:GetFullChainContext()
    if fullChainContext and fullChainContext.CurFullChainState == 3 then
        return true
    end
    local remaining = 5 - self._meteorJumpAttempts
    local needed = 3 - self._meteorJumpSuccesses
    local successStreak = self._meteorJumpLastResult == true and self._meteorJumpStreak + 1 or 1
    local canSucceed = successStreak <= 2 and CanFinishMeteorJumpGroup(remaining, needed - 1, true, successStreak)
    local failureStreak = self._meteorJumpLastResult == false and self._meteorJumpStreak + 1 or 1
    local canFail = failureStreak <= 2 and CanFinishMeteorJumpGroup(remaining, needed, false, failureStreak)
    local result = canSucceed and (not canFail or self._proxy:Random(1, 100) <= (chance or 25))
    self._meteorJumpStreak = result == self._meteorJumpLastResult and self._meteorJumpStreak + 1 or 1
    self._meteorJumpLastResult = result
    self._meteorJumpAttempts = self._meteorJumpAttempts + 1
    self._meteorJumpSuccesses = self._meteorJumpSuccesses + (result and 1 or 0)
    if self._meteorJumpAttempts == 6 then
        self._meteorJumpAttempts, self._meteorJumpSuccesses = 0, 0
        -- 连续记录跨组保留，避免两组交界处出现连续3次。
    end
    return result
end

---@param args table
function XCharR5Nanami1:CaptureMeteorHitPart(args)
    local pending = self._meteorPendingHit
    if not pending
        or pending.Generation ~= self._meteorGeneration
        or args.LauncherId ~= self._uuid
        or args.TargetId ~= pending.Target
        or args.SkillActionId ~= pending.ActionId
        or args.SkillActionCastId ~= pending.CastId
        or args.MagicId ~= pending.MagicId
        or not args.PartId
        or args.PartId <= 0 then
        return
    end
    local record = pending.Record
    if not record.MeteorPartId and not record.MeteorOriginFrozen then
        record.MeteorPartId = args.PartId
        record.MeteorTarget = args.TargetId
    end
    self._meteorPendingHit = false
end

-- 105214消耗资源后立即锁定结果；挥空只放弃执行，不回滚普通概率记录。
---@param record table
function XCharR5Nanami1:DecideSwitchMeteor(record)
    if not self:IsMeteorEnabled() then
        return
    end
    if record.MeteorDecided then
        return
    end
    record.MeteorDecided = true
    record.ConsumedHundreds = floor(record.Consumed / 100)
    record.MeteorEnhanced = self:GetMeteorLaunchCount() >= 3
    record.MeteorSuccess = record.MeteorEnhanced or (record.ConsumedHundreds > 0 and self:RollJumpMeteor(min(record.ConsumedHundreds * 25, 100)))
    if record.MeteorSuccess then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052947, 1, 0, 0) -- 陨星成功提示，绑定Bip001Prop2。
    end
end

---@param skillId number
---@param isAbort boolean
function XCharR5Nanami1:SkillCVCast(skillId, isAbort)
    --[已废弃-待review] 极限技和破韧追击改为帧事件通知，全队统一播放，不再本端直放。
    -- if not isAbort then
    --     if skillId == self._limitSkill1 or skillId == self._limitSkill2 then
    --         self._proxy:ApplyMagic(self._uuid, self._uuid, LIMIT_SKILL_CV_MAGIC, 1)
    --     elseif skillId == 1052031 or skillId == 1052073 then
    --         self._proxy:ApplyMagic(self._uuid, self._uuid, BREAK_PURSUIT_CV_MAGIC, 1)
    --     end
    -- end
    --cv语音播放
    --剑盾大招
    if skillId == 1052021 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052500, 1, 0, 0)
    end
    --盾斧大招
    if skillId == 1052022 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052501, 1, 0, 0)
    end
    --超解
    if skillId == 1052019 or skillId == 1052027 or skillId == 1052042 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052507, 1, 0, 0)
    end
    --切盾斧随机语音
    if skillId == 1052013 then
        local index = random(1, 2)
        local magicid = 1052503
        if index == 2 then
            magicid = 1052505
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1, 0, 0)
    end
    --切剑盾随机语音
    if skillId == 1052014 then
        local index = random(1, 2)
        local magicid = 1052502
        if index == 2 then
            magicid = 1052512
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1, 0, 0)
    end
    --切格挡及防御随机语音
    if skillId == 1052038 or skillId == 1052043 or skillId == 1052020 or skillId == 1052040 then
        local index = random(1, 2)
        local magicid = 1052506
        if index == 2 then
            magicid = 1052510
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1, 0, 0)
    end
    --普通格挡概率语音
    if skillId == 1052039 or skillId == 1052034 then
        local index = random(1, 3)
        if index == 2 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052510, 1, 0, 0)
        end
    end
    --普攻语音
    if skillId == 1052001 or skillId == 1052015 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052508, 1, 0, 0)
    end
    --剑盾普攻4随机语音
    if skillId == 1052004 then
        local index = random(1, 2)
        local magicid = 1052511
        if index == 2 then
            magicid = 1052512
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicid, 1, 0, 0)
    end
    --盾斧普攻3概率语音
    if skillId == 1052017 then
        local index = random(1, 2)
        if index == 2 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052511, 1, 0, 0)
        end
    end
    --盾斧普攻4概率语音
    if skillId == 1052018 then
        local index = random(1, 2)
        if index == 2 then
            self._proxy:ApplyMagic(self._uuid, self._uuid, 1052512, 1, 0, 0)
        end
    end
end

function XCharR5Nanami1:TestInputLogic()
    if self._proxy:IsKeyDown(Ball4) then
        local TestAction = 1052068
        local _, locktargetUUID = self._proxy:GetLockTarget()
        self._proxy:CastSkillActionNotCheck(self._uuid, TestAction, 0, 999)
    end

    if self._proxy:IsKeyDown(Ball5) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052904, 1, 0, 0)
    end

    if self._proxy:IsKeyDown(Ball6) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052388, 0)
    end

    if self._proxy:IsKeyDown(Ball7) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052348, 1, 0, 0)
    end

    if self._proxy:IsKeyDown(Ball8) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052386, 1, 0, 0)
    end

    if self._proxy:IsKeyDown(Ball9) then
        if self._proxy:CheckNpcCurrentAction(self._uuid, 1052045) then
            self._proxy:CastAction(self._uuid, 1052048)
        end
    end
end

function XCharR5Nanami1:SkillAtuoCombo()
    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052069) and self._skillTimer >= 0.6 then --剑盾角力攻击2完成时回到僵持循环的内容
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 1052045, 0, 5)
    end
    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052062) and self._skillTimer >= 0.8 then --斧角力攻击动作完成时回到僵持循环的内容
        self._proxy:AbortAction(self._uuid, true)
        self._proxy:CastActionEx(self._uuid, 1052059, 0, 5)
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052052) and self._skillTimer >= 1 then
        self._proxy:AbortAction(self._uuid, true)
        local _, locktargetUUID = self._proxy:GetLockTarget()
        if locktargetUUID ~= 0 then
            self._proxy:CastActionToTargetEx(self._uuid, 1052053, locktargetUUID, 0, 5)
        else
            local searchtarget = self._proxy:GetFirstSearchTarget(self._uuid, Enemy)
            if searchtarget == 0 then
                return
            end
            self._proxy:SetSoftLock(self._uuid, searchtarget)
            local _, locktargetUUID = self._proxy:GetLockTarget()
            self._proxy:CastActionToTargetEx(self._uuid, 1052053, locktargetUUID, 0, 5)
        end
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052076) and self._skillTimer >= 0.9 then
        self._proxy:AbortAction(self._uuid, true)
        local _, locktargetUUID = self._proxy:GetLockTarget()
        if locktargetUUID ~= 0 then
            self._proxy:CastActionToTargetEx(self._uuid, 1052054, locktargetUUID, 0, 5)
        else
            local searchtarget = self._proxy:GetFirstSearchTarget(self._uuid, Enemy)
            if searchtarget == 0 then
                return
            end
            self._proxy:SetSoftLock(self._uuid, searchtarget)
            local _, locktargetUUID = self._proxy:GetLockTarget()
            self._proxy:CastActionToTargetEx(self._uuid, 1052054, locktargetUUID, 0, 5)
        end
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052047) and self._skillTimer >= 1.05 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1, 0, 0)
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052046) and self._skillTimer >= 0.7 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1, 0, 0)
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052060) and self._skillTimer >= 0.7 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1, 0, 0)
    end

    if self._proxy:CheckNpcCurrentAction(self._uuid, 1052061) and self._skillTimer >= 0.95 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052171, 1, 0, 0)
    end
end

function XCharR5Nanami1:WrestleEnterCamera() --剑盾角力进入
    local _, npc = self._proxy:GetLockTarget()
    local angle = self._proxy:GetCameraPosInfoOptimise(self._uuid, npc)
    if angle >= 180 then
        self._wristleCameraAngle = 0
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052162, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052163, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052164, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052189, 1, 0, 0)
    else
        self._wristleCameraAngle = 1
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052162, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052163, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052164, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052189, 1, 0, 0)
    end
end

function XCharR5Nanami1:WrestleLoopingCamera() --剑盾角力持续中
    if not self._proxy:CheckBuffByKind(self._uuid, 1052165) then --排除重复进入导致的镜头效果问题
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052165, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052166, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052167, 1, 0, 0)
    end
end

function XCharR5Nanami1:WrestleEndCamera() --剑盾角力成功
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052172, 1, 0, 0)
end

function XCharR5Nanami1:WrestleEnterCameraNew() --角力进入新
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052313, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052314, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052315, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052316, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052317, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052318, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052319, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052320, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052321, 1, 0, 0)
end

function XCharR5Nanami1:WrestleFailCameraNew() --角力失败退出新
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052325, 1, 0, 0)
end

function XCharR5Nanami1:WrestleSuccessCameraNew() --角力成功退出新
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052168, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052169, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052170, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052172, 1, 0, 0)
end

function XCharR5Nanami1:CounterAttackCamera() --格挡反击镜头
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052173, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052174, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052175, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052176, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052177, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052200, 1, 0, 0)
end

function XCharR5Nanami1:SupportBlinkCamera() --支援位移镜头(含加速处理)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052341, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052342, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052343, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052344, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052345, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052346, 1, 0, 0)
end

function XCharR5Nanami1:UltraBlinkCamera() --终结位移镜头
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052390, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052391, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052392, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052393, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052394, 1, 0, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052395, 1, 0, 0)
end

---@return nil
function XCharR5Nanami1:UpdateDefendRecover()
    local _, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not self:IsDefendAction(actionId) then
        return
    end

    if not self:CheckDefendResources() then
        -- 最后一次受击动作照常完成，但零能量不恢复持盾，也不能继续弹刀。
        if actionId == 1052024 then
            self:CastDefendAction(1052025, 0, 1.2)
        elseif actionId == 1052036 then
            self:CastDefendAction(1052037, 0, 1.3)
        end
        return
    end

    if actionId == 1052020 or actionId == 1052040 then
        if self._preciseGuardWaitRelease then
            if self._proxy:IsKeyUp(Dodge) or not self._proxy:IsKeyHold(Dodge) then
                self._preciseGuardWaitRelease = false
            end
            return
        end
        if self._proxy:IsKeyDown(Dodge) then
            self._preciseGuardRepressed = true
        end
        -- 允许提前重新按住，进入时机16后再恢复防御。
        if not self._preciseGuardRepressed then
            return
        end
    end

    if actionId == 1052038 or actionId == 1052039 or actionId == 1052043 or actionId == 1052020 or actionId == 1052034 or actionId == 1052040 then
        if self:IsDefendInputLocked() then
            return
        end
        if self._proxy:IsKeyHold(Dodge) and self._proxy:CheckActionTiming(self._uuid, 16) then
            -- 恢复举盾不扣费；普通扣费只发生在有效受击/弹刀结算时。
            if self._proxy:CheckBuffByKind(self._uuid, 105218) then
                self:CastDefendAction(1052036, 0, 9999)
            elseif self._proxy:CheckBuffByKind(self._uuid, 105217) then
                self:CastDefendAction(1052024, 0, 9999)
            end
        end
    elseif actionId == 1052024 or actionId == 1052036 then
        if not self._proxy:IsKeyHold(Dodge) then
            if actionId == 1052036 then
                self:CastDefendAction(1052037, 0, 1.3)
            else
                self:CastDefendAction(1052025, 0, 1.2)
            end
        end
    end
end

function XCharR5Nanami1:CheckMoveAddParticle()
    if self._proxy:CheckNpcFullActionState(self._uuid, Move, -1) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105209, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105210, 1, 0, 0)
    elseif not self._proxy:CheckNpcFullActionState(self._uuid, Jump, -1) then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105209, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105210, 0)
    end
end

function XCharR5Nanami1:CheckInputDuringAxeWrestle()
    if self.WrestleTarget == self._uuid then
        if self.AxeWrestleInput == true and self._proxy:IsKeyDown(RelinkQte) then
            if self._wrestleTimer >= 0.4 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052129, 1, 0, 0)
                self._wrestleInputCount = self._wrestleInputCount + 1
                self._wrestleTimer = 0
            end
            if self._wrestleInputCount < 3 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052361, 1, 0, 0) --火花
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052374, 1, 0, 0) --材质
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052378, 1, 0, 0) --爆发
            elseif self._wrestleInputCount < 6 then
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052362, 1, 0, 0) --火花
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052375, 1, 0, 0) --材质
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052378, 1, 0, 0) --爆发
            else
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052363, 1, 0, 0) --火花
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052376, 1, 0, 0) --材质
                self._proxy:ApplyMagic(self._uuid, self._uuid, 1052379, 1, 0, 0) --爆发
            end
        end
    end
end

---@param clearInputLock boolean|nil 是否清理生命周期结束时的防御输入锁；动作切换不清理。
function XCharR5Nanami1:ResetDefendState(clearInputLock)
    self._lastDefendHitTime = -1
    self._preciseGuardSettled = false
    self._defendTransition = false
    self._defendEnergyExhausted = false
    self._preciseGuardWaitRelease = false
    self._preciseGuardRepressed = false
    if clearInputLock then
        self._defendInputUnlockTime = 0
        self._proxy:SetNpcNoteFloat(self._uuid, DEFEND_INPUT_UNLOCK_NOTE_KEY, 0)
    end
end

---@return boolean 是否仍处于普通格挡后的防御输入锁内。
function XCharR5Nanami1:IsDefendInputLocked()
    return self._proxy:GetFightTime() < self._defendInputUnlockTime
end

---@param actionId number
---@return boolean
function XCharR5Nanami1:IsDefendAction(actionId)
    return actionId == 1052006 or actionId == 1052024 or actionId == 1052035 or actionId == 1052036 or actionId == 1052020 or actionId == 1052034 or actionId == 1052038 or actionId == 1052039 or actionId == 1052040 or actionId == 1052043
end

---@param actionId number
---@param startTime number
---@param endTime number
---@return boolean
function XCharR5Nanami1:CastDefendAction(actionId, startTime, endTime)
    if actionId == 1052006 or actionId == 1052035 or actionId == 1052024 or actionId == 1052036 then
        -- 与动作释放条件共用截止时间，先拦入口，不能先Abort再发现新动作仍被锁住。
        if self:IsDefendInputLocked() then
            return false
        end
    end
    self._defendTransition = true
    -- 收盾依赖当前防御loop，交给CastActionEx先校验再切换；其他防御切换保留强制退出。
    if actionId ~= SWORD_SHIELD_DEFEND_END_ACTION_ID and actionId ~= AXE_DEFEND_END_ACTION_ID then
        self._proxy:AbortAction(self._uuid, true)
    end
    local succeeded = self._proxy:CastActionEx(self._uuid, actionId, startTime, endTime)
    self._defendTransition = false
    if not succeeded then
        self:ResetDefendState()
        Error("七实1052防御动作切换失败，动作ID：" .. actionId)
    end
    return succeeded
end

---@param isPreciseGuard boolean
---@param isCounter boolean
---@param isDamageEvent boolean 是否来自受伤回调，保留旧弹刀标记入口的切入时间及斧反击标记。
---@param attackerNpcUUID number 本次触发格挡的攻击者NPC编号，不是锁定目标UID。
---@return boolean 是否完成一次新的防御结算。
function XCharR5Nanami1:TryHandleDefendHit(isPreciseGuard, isCounter, isDamageEvent, attackerNpcUUID)
    local _, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not self:IsDefendAction(actionId) or self._proxy:IsNpcDead(self._uuid) or not self:CheckDefendResources() then
        return false
    end

    if isPreciseGuard then
        if self._preciseGuardSettled then
            return false
        end
    elseif not self._proxy:CheckBuffByKind(self._uuid, 105234) then
        return false
    end

    -- 长按普通剑盾或盾斧格挡受击时面向本次攻击者；预先读取坐标，不改变玩家锁定目标。
    local turnToAttacker = not isPreciseGuard and self._uuid == self._localNpc
        and ((actionId == 1052006 or actionId == 1052024 or actionId == 1052034) and self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID)
            or (actionId == 1052035 or actionId == 1052036 or actionId == 1052039) and self._proxy:CheckBuffByKind(self._uuid, AXE_FORM_BUFF_ID))
        and self._proxy:IsKeyHold(Dodge)
        and attackerNpcUUID ~= 0 and attackerNpcUUID ~= self._uuid
        and self._proxy:CheckActorExist(attackerNpcUUID)
    local attackerPositionX, attackerPositionY, attackerPositionZ = 0, 0, 0
    if turnToAttacker then
        attackerPositionX, attackerPositionY, attackerPositionZ = self._proxy:GetNpcPositionOptimise(attackerNpcUUID)
    end

    local fightTime = self._proxy:GetFightTime()
    if not isPreciseGuard and self._lastDefendHitTime >= 0 and fightTime - self._lastDefendHitTime < DEFEND_HIT_INTERVAL then
        -- 间隔内不重播动作、不重复扣费，也不主动补弹刀盒子；新盒子仅由后续动作帧事件生成，防御减伤仍逐次处理。
        if turnToAttacker then
            self._proxy:SetNpcFaceToPositionOptimise(self._uuid, attackerPositionX, attackerPositionY, attackerPositionZ)
        end
        return false
    end

    self._lastDefendHitTime = fightTime
    if not isPreciseGuard then
        -- 普通格挡后锁住起手和loop，受击动作不生成新盒；其他动作退出也不能提前解除输入锁。
        self._defendInputUnlockTime = fightTime + DEFEND_HIT_INTERVAL
        self._proxy:SetNpcNoteFloat(self._uuid, DEFEND_INPUT_UNLOCK_NOTE_KEY, self._defendInputUnlockTime)
    end
    -- 首次有效格挡即占用本次机会，普通格挡后到达的旧精防回调也不能再次返还。
    self._preciseGuardSettled = true

    local isAxe = self._proxy:CheckBuffByKind(self._uuid, 105218)
    local reactionId = 1052034
    local startTime = 0.26
    local endTime = 3.83
    if isAxe then
        startTime = 0
        endTime = 2
        if isPreciseGuard then
            if isCounter then
                reactionId = 1052043
            else
                reactionId = 1052038
            end
        else
            reactionId = 1052039
        end
    elseif isPreciseGuard then
        if isCounter then
            reactionId = 1052040
            if not isDamageEvent then
                startTime = 0.3
            end
        else
            reactionId = 1052020
        end
    end

    if not self:CastDefendAction(reactionId, startTime, endTime) then
        return false
    end
    if turnToAttacker then
        -- 动作切换后再转向，避免受击动作起手覆盖朝向；连续受击不受扣费间隔限制。
        self._proxy:SetNpcFaceToPositionOptimise(self._uuid, attackerPositionX, attackerPositionY, attackerPositionZ)
    end
    if isAxe and isDamageEvent then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052283, 1, 0, 0)
    end
    if isPreciseGuard then
        -- 起手250由表格扣除，成功仅返50，不叠加普通受击扣费。
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052397, 1, 0, 0)
    elseif isAxe then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052280, 1, 0, 0)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052287, 1, 0, 0)
    end
    self:CheckDefendResources()
    return true
end

---@return boolean 是否仍有防御资源。
function XCharR5Nanami1:CheckDefendResources()
    if self._proxy:GetNpcAttribValueOptimise(self._uuid, DodgeEnergy) > 0 then
        self._defendEnergyExhausted = false
        return true
    end
    if not self._defendEnergyExhausted then
        self._defendEnergyExhausted = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052387, 1, 0, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105233, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105234, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105260, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 105261, 0)
        self._proxy:RemoveCurrentNpcMissileByTemplateId(10520604)
        self._proxy:RemoveCurrentNpcMissileByTemplateId(10520605)
    end
    return false
end

function XCharR5Nanami1:OnEnterJumpWeaponHide() --进跳跃隐藏
    Base.OnEnterJumpWeaponHide(self._uuid)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1052276, 1, 0, 0)
    if self._proxy:CheckBuffByKind(self._uuid, 105217) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105200, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052277, 1, 0, 0)

        self._proxy:ApplyMagic(self._uuid, self._uuid, 105201, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052278, 1, 0, 0)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105202, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052279, 1, 0, 0)
    end
end

function XCharR5Nanami1:OnExitJumpWeaponShow() -- 出跳跃显示
    Base.OnExitJumpWeaponShow(self._uuid)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052276, 0)
    if self._proxy:CheckBuffByKind(self._uuid, 105217) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105203, 1, 0, 0)

        self._proxy:ApplyMagic(self._uuid, self._uuid, 105204, 1, 0, 0)
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 105205, 1, 0, 0)
    end
end

-- 剑盾技能1的倒计时只提示派生窗口；重连读现存Buff，不从满时长重开。
---@param showWindow boolean 是否显示当前派生窗口。
function XCharR5Nanami1:RefreshSkill1Countdown(showWindow)
    local proxy = self._proxy
    if showWindow and IsClient and self._uuid == self._localNpc then
        local buffs = proxy.Level:GetActor(self._uuid).BuffComponent:GetBuffTable():Copy()
        for index = 0, buffs.Count - 1 do
            local buff = buffs[index]
            if not buff.IsEnd and buff.Template.Id == SWORD_SKILL1_WINDOW_BUFF and buff.Duration >= 0 then
                proxy:StartButtonCountDown(self._uuid, Ball1, buff.Duration + buff.Delay - buff.ElapsedTime)
                self._skill1CountdownOwned = true
                return
            end
        end
    end
    if self._skill1CountdownOwned then
        proxy:ClearButtonCountDown(self._uuid, Ball1)
        self._skill1CountdownOwned = false
    end
end

function XCharR5Nanami1:InitFormRecovery()
    self._proxy:RegisterBBSync(1, self._uuid, FORM_STATE_BB_KEY)
    if self._proxy:CheckBuffByKind(self._uuid, AXE_FORM_BUFF_ID) then
        self._proxy:SetBBInt(1, self._uuid, FORM_STATE_BB_KEY, AXE_FORM_BUFF_ID)
    elseif self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
        self._proxy:SetBBInt(1, self._uuid, FORM_STATE_BB_KEY, SWORD_SHIELD_FORM_BUFF_ID)
    end
    self._pendingFormRecovery = true
end

---@param formBuffId number
function XCharR5Nanami1:RefreshFormSkillGroup(formBuffId)
    if formBuffId == AXE_FORM_BUFF_ID then
        self._proxy:SetNpcAnimationLayer(self._uuid, 1)
        -- 剑盾派生不能跨形态保留，清理后还原技能组；同形态重连仍保留有效派生。
        self:RefreshSkill1Countdown(false)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, SWORD_SKILL1_WINDOW_BUFF, 0)
        self._proxy:SetSkillGroup(self._uuid, Ball1, 105203)
        self._proxy:SetSkillGroup(self._uuid, Ball3, 105210) --切换技能组3
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052359, 1, 0, 0) --常驻fov增加
    elseif formBuffId == SWORD_SHIELD_FORM_BUFF_ID then
        self._proxy:SetNpcAnimationLayer(self._uuid, 0)
        -- 只在剑盾形态清理，斧形态内部的防御续接继续有效。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052365, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052366, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052367, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052368, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052369, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 1052370, 0)
        self._proxy:SetSkillGroup(self._uuid, Ball3, 105205) --切换技能组3
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1052360, 1, 0, 0) --移除常驻fov增加
    end
end

function XCharR5Nanami1:ReconnectedCheckSkillGroup()
    local hasForm, formBuffId = self._proxy:TryGetBBInt(1, self._uuid, FORM_STATE_BB_KEY)
    if not hasForm or formBuffId ~= SWORD_SHIELD_FORM_BUFF_ID and formBuffId ~= AXE_FORM_BUFF_ID then
        return
    end
    if self._proxy:CheckBuffByKind(self._uuid, formBuffId) then
        self:RefreshFormSkillGroup(formBuffId)
    else
        -- 不携带技能来源，避免下次获得控制权时再次被当作技能挂接Buff清除。
        self._proxy:ApplyMagic(self._uuid, self._uuid, formBuffId, 1, 0, 1)
    end
    if formBuffId == SWORD_SHIELD_FORM_BUFF_ID and self._proxy:CheckBuffByKind(self._uuid, SWORD_SKILL1_WINDOW_BUFF) then
        self._proxy:SetSkillGroup(self._uuid, Ball1, 105209)
        self:RefreshSkill1Countdown(true)
    else
        self:RefreshSkill1Countdown(false)
    end
end

return XCharR5Nanami1
