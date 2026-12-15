--v4
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8036 : XHaru20MonsterBase
---@field _parryMissileBlockUntil number
---@field _parryRemovalUUIDs number[]
local XChar8036 = XDlcScriptManager.RegCharScript(8036, "XChar8036", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Debug = XLog.Debug
local max = math.max
local IsDebug = XMain.IsDebug
local Npc = CS.StatusSyncFight.EActorType.Npc
local Missile = CS.StatusSyncFight.EActorType.Missile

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
    [8036003] = true,
    [8036008] = true,
    [8036009] = true,
    [8036010] = true,
}
---拼刀成功标记
local PARRY_MARK_MAGIC_ID = 8020095
---存在此 Buff 时保留当前技能动画，不进入拼刀受击。
local PARRY_KEEP_ACTION_BUFF_ID = 8031025
---通用拼刀效果
local PARRY_FEEDBACK_MISSILE_ID = 8021118
local PARRY_HIT_STOP_MAGIC_ID = 8020096
local PARRY_PARTNER_TEMPLATE_ID = 8037
local PARRY_SYNC_OWNER_NPC_ID = 8031
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
local PARRY_MISSILE_BLOCK_DURATION = 0.5
---成功拼刀后沿世界 -Z 推开玩家，不使用角色朝向。
local PARRY_PLAYER_PUSH_OFFSET_Z = -5
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---关闭普通韧性条及破韧模块，保留 OD 和其他战斗模块。
function XChar8036:OnConfig()
    -- 与本角色的拼刀条件一致，避免基类默认标签提前拒绝。
    local counterModule = self.moduleConfigs.CounterModule
    counterModule.TriggerTags = PARRY_TRIGGER_TAGS
    counterModule.CounterTags = PARRY_COUNTER_TAGS
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

function XChar8036:OnInit()
    self._parryMissileBlockUntil = 0
    if not self._parryRemovalUUIDs then
        self._parryRemovalUUIDs = {}
    end
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._proxy:SetNpcBreakGaugeActive(self._uuid, false)
end

---脚本初始化入口：启动 Base 的 Awake → Config → Init 流程。
function XChar8036:ScriptInit()
    Base.ScriptInit(self)
    -- 清除 XNpc 对象池复用时可能继承的 8035 表现层偏移，确保 8036 的 Render 与逻辑位置对齐。
    self._proxy:SetNpcRLPositionOffset(self._uuid, 0, 0, 0)
    --添加霸体
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000418, 0, 0, 0)
    --添加免疫牵引
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000423, 0, 0, 0)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8036:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 必须调用 Base，否则会丢失基类添加 1000521 的效果。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)

    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000524, 0, 0, 0)
    if IsDebug then
        Debug("Char_8036 即将进入普通破韧")
    end
end

---@param targetUUID number
function XChar8036:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._proxy:RemoveBuff(self._uuid, 1000524)
    if IsDebug then
        Debug("Char_8036 移除普通破韧瘫痪")
    end
end

---碰撞入口先检查拼刀子弹白名单；Buff 命中入口沿用基类条件。
---@param context XHaru20ParryContext
---@return boolean
function XChar8036:OnBeforeParry(context)
    if context.SourceType == "MissileCollision" then
        return PARRY_MISSILE_IDS[context.TriggerMissileTemplateId] == true
    end
    return Base.OnBeforeParry(self, context)
end

---基类拼刀条件通过后执行原有反馈。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag userdata
---@param counterTag userdata
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
function XChar8036:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    --- 拼刀成立后先播放碰撞特效、顿帧和镜头反馈。
    self:PlayParryFeedback(counterNpcUUID, triggerMissileUUID)

    if triggerMissileUUID then
        self._proxy:DestroyMissileByUUID(triggerMissileUUID)
    end

    -- 拼刀成功始终添加标记，供后续状态与表现读取。
    self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_MARK_MAGIC_ID, 1, 0, 0)

    -- 有保护 Buff 时仅跳过强制打断，当前技能动画继续播放。
    if not self._proxy:CheckBuffByKind(self._uuid, PARRY_KEEP_ACTION_BUFF_ID) then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 前两斩与双人终结斩拼刀成功时，给同一召唤者下的 8037 同步拼刀标记及动作反馈。
    if triggerMissileTemplateId == 8036003 or triggerMissileTemplateId == 8036008 or triggerMissileTemplateId == 8036009 or triggerMissileTemplateId == 8036010 then
        local partnerUUID = self:GetParryPartnerUUID()
        if partnerUUID ~= 0 then
            self._proxy:ApplyMagic(self._uuid, partnerUUID, PARRY_MARK_MAGIC_ID, 1, 0, 0)
            -- 与自身一致：有保护 Buff 时保留当前技能动画。
            if not self._proxy:CheckBuffByKind(partnerUUID, PARRY_KEEP_ACTION_BUFF_ID) then
                self._proxy:AbortAction(partnerUUID, true)
            end
        end
    end
end

---确认玩家拼刀成功后清弹、开启禁发窗口并沿世界 -Z 推开玩家。
---@param context XHaru20ParryContext
function XChar8036:OnAfterParry(context)
    Base.OnAfterParry(self, context)
    self:BeginParryMissileBlock()
    if context.SourceType == "MissileCollision" then
        local partnerUUID = self:GetParryPartnerUUID()
        if partnerUUID ~= 0 then
            local partner = self._proxy:GetActorScriptObjectOptimise(EScriptType.Npc, partnerUUID, PARRY_PARTNER_TEMPLATE_ID)
            if partner then
                partner:BeginParryMissileBlock()
            end
        end
    end

    -- Base 已确认玩家成功拼刀；只位移实际反击者，不给同步搭档再结算一次。
    local proxy = self._proxy
    local npc = proxy.Level:GetActor(context.CounterNpcUUID)
    local action = npc.SkillActionComponent.CurrentSkillAction
    local savedStopType = 0
    if action then
        savedStopType = action.SkillXZStopType
        if savedStopType ~= 0 then
            -- 本次外部击退不受玩家技能的贴近目标停距裁剪，不修改共享动作配置。
            action:SetSkillXZStopType(0)
        end
    end
    proxy:MoveNpcOptimise(context.CounterNpcUUID, 0, 0, PARRY_PLAYER_PUSH_OFFSET_Z)
    if savedStopType ~= 0 and npc.SkillActionComponent.CurrentSkillAction == action and action.SkillXZStopType == 0 then
        action:SetSkillXZStopType(savedStopType)
    end
end

---原生无创建前否决接口；在出生通知中立即销毁本单位新弹，只放行纯拼刀反馈。
---@param missileUUID number
function XChar8036:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    if self._parryMissileBlockUntil == 0 then
        return
    end
    local proxy = self._proxy
    if proxy:GetFightTime() >= self._parryMissileBlockUntil then
        self._parryMissileBlockUntil = 0
        return
    end
    local found, missile = proxy.Level:TryGetActor(missileUUID)
    if found and missile.ActorType == Missile and missile.Launcher ~= nil and missile.Launcher.UUID == self._uuid and missile.Template.Id ~= PARRY_FEEDBACK_MISSILE_ID then
        proxy:DestroyMissileByUUID(missileUUID)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---帧更新入口：不添加任何角色玩法，只转调 Base Update。
---@param dt number
function XChar8036:Update(dt)
    Base.Update(self, dt)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---使用战斗时钟，单位顿帧不会把窗口拉长；重复成功从最新一次重新计满 0.5 秒。
function XChar8036:BeginParryMissileBlock()
    local proxy = self._proxy
    self._parryMissileBlockUntil = proxy:GetFightTime() + PARRY_MISSILE_BLOCK_DURATION
    local found, npc = proxy.Level:TryGetActor(self._uuid)
    if not found then
        return
    end
    local removalUUIDs = self._parryRemovalUUIDs
    local removalCount = 0
    -- 先收集再销毁，避免原生删除子节点使 Children 枚举器失效；临时数组按实例原地复用。
    local children = npc.Children:GetEnumerator()
    while children:MoveNext() do
        local child = children.Current
        if child.ActorType == Missile and child.Launcher ~= nil and child.Launcher.UUID == self._uuid and child.Template.Id ~= PARRY_FEEDBACK_MISSILE_ID then
            removalCount = removalCount + 1
            removalUUIDs[removalCount] = child.UUID
        end
    end
    children:Dispose()
    for index = 1, removalCount do
        local missileUUID = removalUUIDs[index]
        removalUUIDs[index] = nil
        proxy:DestroyMissileByUUID(missileUUID)
    end
end

---只关联同一 8031 召唤者下的搭档，不按场上模板 ID 关联其他 Boss 的召唤物。
---@return number
function XChar8036:GetParryPartnerUUID()
    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return 0
    end
    local parent = npc.Parent
    if parent == nil or parent.ActorType ~= Npc or parent.Template.Id ~= PARRY_SYNC_OWNER_NPC_ID or not parent.IsLocalControl or parent.IsDead then
        return 0
    end
    local partnerUUID = 0
    local children = parent.Children:GetEnumerator()
    while children:MoveNext() do
        local child = children.Current
        if child.ActorType == Npc and child.Template.Id == PARRY_PARTNER_TEMPLATE_ID and child.IsLocalControl and not child.IsDead then
            partnerUUID = child.UUID
            break
        end
    end
    children:Dispose()
    return partnerUUID
end

---按实际父子关系识别合击顿帧归属，不按场上模板ID误关联其他Boss的召唤物。
---@return boolean
function XChar8036:HasParrySyncOwner()
    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return false
    end
    local parent = npc.Parent
    return parent ~= nil and parent.ActorType == Npc and parent.Template.Id == PARRY_SYNC_OWNER_NPC_ID and parent.IsLocalControl and not parent.IsDead
end

---@param counterNpcUUID number
---@param triggerMissileUUID number
function XChar8036:PlayParryFeedback(counterNpcUUID, triggerMissileUUID)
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

        -- 8031召唤的双子由召唤者统一顿帧；独立放置或召唤者离场时保留本地反馈。
        if not self:HasParrySyncOwner() then
            self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)
        end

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

return XChar8036
