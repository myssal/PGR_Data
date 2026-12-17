--v10
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032029 : XBuffBase
---@field _consumed boolean 是否已经确认正式破韧并消费本次强化
---@field _processing boolean 是否正在处理命中或破韧，防止同步事件重入
---@field _hitTargetUUID number 主控卡俄斯本次有效命中的8032；下一次战斗更新处理，0表示没有目标
---@field _pendingTargetUUID number 等待韧性和正式破韧状态同步的8032；0表示没有目标
---@field _breakRequested boolean 是否已经请求正式削韧，避免每帧重复发送
---@field _ptCaptionEventRegistered boolean 是否已注册PT入场动作开始事件，兼容旧实例热重载
---@field _ptEntryCastId number PT生效时确认的入场动作批次，仅用于入场台词去重；-1表示尚未确认
local BuffScript = XDlcScriptManager.RegBuffScript(8032029, "XBuffScript8032029", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcDamage = EWorldEvent.NpcDamage
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local Control = CS.StatusSyncFight.ECharState.Control
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHAOS_NPC_KIND = 7013
local CHAOS_PT_ENTRY_ACTION_ID = 7013501 -- 100108实际PT登场动作Attack51，不是旧QTE3动作7013012。
local BOSS_NPC_TEMPLATE_ID = 8032 -- 单位模板ID，不是Kind；当前8032的Kind为5。
local BUFF_KIND = 8032029
local BREAK_STATE_CONDITION = 0 -- ENpcBreakStateCondition.None，不修改韧性系统的启用规则。
local REAL_BREAK_MAGIC_ID = 8006023 -- 现有纯RealBreak，最大韧性20%；在韧性已归零后仅推进正式破韧，不增加血量伤害。
local LOCK_BREAK_FLAG = 41
local LOCK_BROKEN_FLAG = 40
local IMMUNE_DAMAGE_FLAG = 28
local INVINCIBLE_FLAG = 26
local PARRY_FEEDBACK_LAUNCH_ID = 8031000
local PARRY_FEEDBACK_MISSILE_ID = 8031100
local EXTRA_FEEDBACK_LAUNCH_ID = 8005000
local EXTRA_FEEDBACK_MISSILE_ID = 8005174
local PARRY_HOLDER_HIT_STOP_MAGIC_ID = 8033104
local PARRY_TARGET_HIT_STOP_MAGIC_ID = 8033105
local PARRY_SHAKE_MAGIC_ID = 8025050
local PARRY_FOV_MAGIC_ID = 8033100
local PARRY_FEEDBACK_HEIGHT = 1.5
local PT_ENTRY_CAPTION = "Caption10010834"
local BREAK_HIT_CAPTION = "Caption10010835" -- 亚利乌斯破防台词，配置同时播放CV100024037。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function BuffScript:Ctor(proxy)
    self._consumed = false
    self._processing = false
    self._hitTargetUUID = 0
    self._pendingTargetUUID = 0
    self._breakRequested = false
    self._ptCaptionEventRegistered = false
    self._ptEntryCastId = -1
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(NpcDamage)
    self._proxy:RegisterEvent(NpcCastActionAfter)
    self._ptCaptionEventRegistered = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param eventArgs table
function BuffScript:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    if eventType == NpcCastActionAfter then
        if not self._consumed and eventArgs.LauncherId == self._uuid and eventArgs.SkillActionId == CHAOS_PT_ENTRY_ACTION_ID then
            -- 原PT入场台词继续按动作批次去重；不再用于限制破防命中。
            local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, CHAOS_PT_ENTRY_ACTION_ID)
            self:PlayPtEntryCaption(castId)
        end
        return
    end
    if self._consumed or self._processing or self._pendingTargetUUID ~= 0 or self._hitTargetUUID and self._hitTargetUUID ~= 0 then
        return
    end
    if eventType ~= NpcDamage or eventArgs.LauncherId ~= self._uuid then
        return
    end
    -- 只接受伤害发生当帧由玩家主控的卡俄斯；后台助战攻击不触发，也不消耗强化。
    -- 仅在此处确认主控，下一次更新不重复判断，避免命中后换人丢失已经成立的触发。
    if self._proxy:GetNpcCharState(self._uuid) ~= Control then
        return
    end
    -- 主控卡俄斯任意技能均可触发，不限制PT、动作ID、子弹ID、伤害Magic或释放批次。
    -- 纯表现事件不算命中；保留不掉血但仍有减伤前基础伤害的训练配置。
    if eventArgs.PhysicalDamage <= 0 and eventArgs.ElementDamage <= 0 and eventArgs.RealDamage <= 0 and eventArgs.ReceiveDamageBase <= 0 then
        return
    end
    local targetTemplate = self._proxy:GetNpcTemplate(eventArgs.TargetId)
    if not targetTemplate or targetTemplate.Id ~= BOSS_NPC_TEMPLATE_ID then
        return
    end
    -- 只保存目标UUID，不持有复用事件参数；下一次有效战斗更新处理，避免在伤害事件栈内重入。
    self._hitTargetUUID = eventArgs.TargetId
    if IsDebug then
        XLog.Debug("[Buff_8032029] 已记录主控卡俄斯技能有效命中8032", self._uuid, eventArgs.TargetId, eventArgs.SkillActionId, eventArgs.MagicId)
    end
end

---@param dt number
function BuffScript:Update(dt)
    Base.Update(self, dt)
    -- 兼容已有Buff实例热重载，只补齐新增目标字段和原PT台词事件，不重置待破韧状态。
    if self._hitTargetUUID == nil then
        self._hitTargetUUID = 0
    end
    if not self._ptCaptionEventRegistered then
        self._proxy:RegisterEvent(NpcCastActionAfter)
        self._ptCaptionEventRegistered = true
    end
    if dt <= 0 or self._consumed or self._processing then
        return
    end
    -- 仅补查当前PT入场动作的原台词；普通技能命中不依赖此动作或PT是否生效。
    if self._proxy:CheckNpcCurrentAction(self._uuid, CHAOS_PT_ENTRY_ACTION_ID) then
        local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, CHAOS_PT_ENTRY_ACTION_ID)
        self:PlayPtEntryCaption(castId)
        if self._consumed then
            return
        end
    end
    local hitTargetUUID = self._hitTargetUUID
    if hitTargetUUID ~= 0 then
        self._hitTargetUUID = 0
        self:TriggerHitBreak(hitTargetUUID)
        -- 成功可能移除自身Buff并回收代理，本次更新不再继续调用。
        return
    end
    if self._pendingTargetUUID ~= 0 then
        self:ResolvePendingBreak()
    end
end

---@return nil
function BuffScript:Terminate()
    self._consumed = true
    self._processing = false
    self._hitTargetUUID = 0
    self._pendingTargetUUID = 0
    self._breakRequested = false
    self._ptCaptionEventRegistered = false
    self._ptEntryCastId = -1
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---动作事件与补查共用，先标记本次批次再播放，避免字幕事件同步重入时重复播放。
---@param castId number
---@return nil
function BuffScript:PlayPtEntryCaption(castId)
    if castId <= 0 or self._ptEntryCastId == castId or not self._proxy:Haru2IsPTActive() then
        return
    end
    -- 同一动作也用于普通大招；仅PT生效时播放入场台词，与任意技能命中破防独立。
    self._ptEntryCastId = castId
    if IsDebug then
        XLog.Debug("[Buff_8032029] 已确认PT入场动作", self._uuid, CHAOS_PT_ENTRY_ACTION_ID, castId)
    end
    self._proxy:PlayDramaCaption(PT_ENTRY_CAPTION, false)
end

---@param targetUUID number
---@return nil
function BuffScript:TriggerHitBreak(targetUUID)
    local proxy = self._proxy
    local npcUUID = self._uuid
    if proxy:GetNpcKind(npcUUID) ~= CHAOS_NPC_KIND or not proxy:CheckNpc(targetUUID) or proxy:IsNpcDead(targetUUID) then
        return
    end
    local targetTemplate = proxy:GetNpcTemplate(targetUUID)
    if not targetTemplate or targetTemplate.Id ~= BOSS_NPC_TEMPLATE_ID then
        return
    end
    local target = proxy.Level:GetActor(targetUUID)
    local resilience = target.ResilienceComponent
    -- 8032仍由8032037开启普通韧性；关闭、已破韧、无敌或锁韧阶段不强制解锁，也不消耗强化。
    if not resilience or not resilience.BreakGauge.Active or proxy:GetNpcInBrokenState(targetUUID) or self:IsBreakBlocked(targetUUID) then
        if IsDebug then
            XLog.Warning("[Buff_8032029] 技能命中已确认，但目标韧性关闭、已破韧或仍受无敌/免伤/锁韧保护，保留强化", npcUUID, targetUUID)
        end
        return
    end
    local currentGauge, maxGauge = proxy:GetNpcBreakGauge(targetUUID)
    if maxGauge <= 0 then
        return
    end
    self._processing = true
    self._pendingTargetUUID = targetUUID
    self._breakRequested = false
    if currentGauge > 0 and not proxy:SetNpcBreakGaugeOptimise(targetUUID, 0, BREAK_STATE_CONDITION) then
        self._pendingTargetUUID = 0
        self._processing = false
        XLog.Error("[Buff_8032029] 卡俄斯技能命中8032，但清空韧性失败，保留强化", npcUUID, targetUUID)
        return
    end
    if self._consumed then
        return
    end
    self._processing = false
    self:ResolvePendingBreak()
end

---@param targetUUID number
---@return boolean
function BuffScript:IsBreakBlocked(targetUUID)
    local proxy = self._proxy
    return proxy:CheckNpcFlagOptimise(targetUUID, LOCK_BREAK_FLAG) or proxy:CheckNpcFlagOptimise(targetUUID, LOCK_BROKEN_FLAG)
        or proxy:CheckNpcFlagOptimise(targetUUID, IMMUNE_DAMAGE_FLAG) or proxy:CheckNpcFlagOptimise(targetUUID, INVINCIBLE_FLAG)
end

---@return nil
function BuffScript:ResolvePendingBreak()
    local proxy = self._proxy
    local targetUUID = self._pendingTargetUUID
    if not proxy:CheckNpc(targetUUID) or proxy:IsNpcDead(targetUUID) then
        self._pendingTargetUUID = 0
        self._breakRequested = false
        return
    end
    -- 必须确认正式Broken状态；仅看到韧性0，不能视为已经完成破韧和受击表现。
    if proxy:GetNpcInBrokenState(targetUUID) then
        self:CompleteBreakFeedback(targetUUID)
        return
    end
    local target = proxy.Level:GetActor(targetUUID)
    local resilience = target.ResilienceComponent
    if not resilience or not resilience.BreakGauge.Active or self:IsBreakBlocked(targetUUID) then
        self._pendingTargetUUID = 0
        self._breakRequested = false
        return
    end
    if self._breakRequested or proxy:GetNpcBreakGauge(targetUUID) ~= 0 then
        return
    end
    self._processing = true
    self._breakRequested = true
    -- 清韧请求落地后，复用受目标控制端执行的纯削韧Magic，进入引擎正式流程。
    -- 该流程通知8032角色脚本执行正式破韧回调及瘫痪表现，状态树格挡条件也会被正式破韧状态阻止。
    proxy:ApplyMagic(self._uuid, targetUUID, REAL_BREAK_MAGIC_ID, 1)
    if self._consumed then
        return
    end
    self._processing = false
    if proxy:GetNpcInBrokenState(targetUUID) then
        self:CompleteBreakFeedback(targetUUID)
    end
end

---@param targetUUID number
function BuffScript:CompleteBreakFeedback(targetUUID)
    -- 先消费，再播放反馈；反馈子弹或顿帧触发的新事件不能重复触发本次强化。
    self._consumed = true
    self._processing = true
    self._pendingTargetUUID = 0
    self._breakRequested = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    if IsDebug then
        XLog.Debug("[Buff_8032029] 已确认8032正式破韧，播放反馈并消费强化", npcUUID, targetUUID)
    end
    -- 正式破韧和Hit2表现已触发，同帧播放破防台词及其配置CV，不再额外播放相同的独立CV。
    proxy:PlayDramaCaption(BREAK_HIT_CAPTION, false)
    local feedbackX, feedbackY, feedbackZ = proxy:GetNpcPositionOptimise(targetUUID)
    feedbackY = feedbackY + PARRY_FEEDBACK_HEIGHT
    local feedbackSucceeded = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, PARRY_FEEDBACK_LAUNCH_ID, PARRY_FEEDBACK_MISSILE_ID, feedbackX, feedbackY, feedbackZ, feedbackX, feedbackY, feedbackZ, 1)
    if not feedbackSucceeded then
        XLog.Error("[Buff_8032029] 正式破韧成功，但拼刀反馈子弹发射失败", npcUUID, targetUUID, PARRY_FEEDBACK_MISSILE_ID, PARRY_FEEDBACK_LAUNCH_ID)
    end
    local extraFeedbackSucceeded = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, EXTRA_FEEDBACK_LAUNCH_ID, EXTRA_FEEDBACK_MISSILE_ID, feedbackX, feedbackY, feedbackZ, feedbackX, feedbackY, feedbackZ, 1)
    if not extraFeedbackSucceeded then
        XLog.Error("[Buff_8032029] 正式破韧成功，但附加反馈子弹发射失败", npcUUID, targetUUID, EXTRA_FEEDBACK_MISSILE_ID, EXTRA_FEEDBACK_LAUNCH_ID)
    end
    proxy:ApplyMagic(npcUUID, targetUUID, PARRY_TARGET_HIT_STOP_MAGIC_ID, 1)
    proxy:ApplyMagic(npcUUID, npcUUID, PARRY_HOLDER_HIT_STOP_MAGIC_ID, 1)
    -- 震屏和FOV给8032031原持有者，避免给后台助战添加镜头效果而玩家看不到。
    local playerUUID = self._casterUUID
    if not proxy:CheckNpc(playerUUID) or not proxy:IsPlayerNpc(playerUUID) or proxy:IsNpcDead(playerUUID) then
        playerUUID = npcUUID
    end
    proxy:ApplyMagic(npcUUID, playerUUID, PARRY_SHAKE_MAGIC_ID, 1)
    proxy:ApplyMagic(npcUUID, playerUUID, PARRY_FOV_MAGIC_ID, 1)
    -- 成功后移除8032029；自身代理可能被回收，此调用必须放在最后。
    proxy:RemoveBuff(npcUUID, BUFF_KIND)
end

return BuffScript
