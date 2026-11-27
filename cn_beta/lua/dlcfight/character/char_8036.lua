--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8036 : XHaru20MonsterBase
local XChar8036 = XDlcScriptManager.RegCharScript(8036, "XChar8036", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Debug = XLog.Debug
local ipairs = ipairs
local max = math.max
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local EMPTY_TAGS = {}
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
}
---拼刀成功标记
local PARRY_MARK_MAGIC_ID = 8020095
---存在此 Buff 时保留当前技能动画，不进入拼刀受击。
local PARRY_KEEP_ACTION_BUFF_ID = 8031025
---通用拼刀效果
local PARRY_FEEDBACK_MISSILE_ID = 8021118
local PARRY_HIT_STOP_MAGIC_ID = 8020096
local PARRY_PARTNER_TEMPLATE_ID = 8037
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---关闭普通韧性条及破韧模块，保留 OD 和其他战斗模块。
function XChar8036:OnConfig()
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

function XChar8036:OnInit()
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

---拼刀逻辑
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag userdata
---@param counterTag userdata
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
function XChar8036:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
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

    -- 拼刀成功始终添加标记，供后续状态与表现读取。
    self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_MARK_MAGIC_ID, 1, 0, 0)

    -- 有保护 Buff 时仅跳过强制打断，当前技能动画继续播放。
    if not self._proxy:CheckBuffByKind(self._uuid, PARRY_KEEP_ACTION_BUFF_ID) then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 8036003 拼刀成功时，给在场的 8037 同步拼刀标记及动作反馈。
    if triggerMissileTemplateId == 8036003 then
        for _, npcUUID in ipairs(self._proxy:GetNpcList()) do
            if npcUUID ~= self._uuid and self._proxy:CheckNpc(npcUUID) then
                local template = self._proxy:GetNpcTemplate(npcUUID)
                if template and template.Id == PARRY_PARTNER_TEMPLATE_ID then
                    self._proxy:ApplyMagic(self._uuid, npcUUID, PARRY_MARK_MAGIC_ID, 1, 0, 0)
                    -- 与自身一致：有保护 Buff 时保留当前技能动画。
                    if not self._proxy:CheckBuffByKind(npcUUID, PARRY_KEEP_ACTION_BUFF_ID) then
                        self._proxy:AbortAction(npcUUID, true)
                    end
                end
            end
        end
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---帧更新入口：不添加任何角色玩法，只转调 Base Update。
---@param dt number
function XChar8036:Update(dt)
    Base.Update(self, dt)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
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

        -- Boss顿帧。
        self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)

        -- 同步顿帧给仍在场的 8037，避免双方拼刀时重复添加。
        for _, npcUUID in ipairs(self._proxy:GetNpcList()) do
            if npcUUID ~= self._uuid and self._proxy:CheckNpc(npcUUID) then
                local template = self._proxy:GetNpcTemplate(npcUUID)
                if template and template.Id == PARRY_PARTNER_TEMPLATE_ID and not self._proxy:CheckBuffByKind(npcUUID, PARRY_HIT_STOP_MAGIC_ID) then
                    self._proxy:ApplyMagic(self._uuid, npcUUID, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)
                end
            end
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
