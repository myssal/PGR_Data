--v11
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8035 : XHaru20MonsterBase
---@field _topHpUiInitialized boolean 是否已成功禁用本单位原生顶部血条标记
local XChar8035 = XDlcScriptManager.RegCharScript(8035, "XChar8035", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Debug = XLog.Debug
local ipairs = ipairs
local max = math.max
local IsDebug = XMain.IsDebug
local IsClient = XMain.IsClient

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DAMAGE_IMMUNITY_MAGIC_ID = 1000419
local COMMON_TARGET_UI_TYPE = 30 -- EFightUiType.CommonTargetInfo。
local HARU2_TARGET_UI_TYPE = 46 -- EFightUiType.Haru2TargetInfo。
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
    [8035003] = true,
}
---拼刀成功标记
local PARRY_MARK_MAGIC_ID = 8020095
---存在此 Buff 时保留当前技能动画，不进入拼刀受击。
local PARRY_KEEP_ACTION_BUFF_ID = 8031025
---通用拼刀效果
local PARRY_FEEDBACK_MISSILE_ID = 8021118
local PARRY_HIT_STOP_MAGIC_ID = 8033101
local PARRY_PARTNER_TEMPLATE_ID = 8037
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5
-- 100108 关卡一阶段的静态空气墙；仅对 8035 自身忽略碰撞。
local AIR_WALL_LEVEL_ID = 100108
local AIR_WALL_FIRST_ID = 90000007
local AIR_WALL_LAST_ID = 90000014
local RL_POSITION_OFFSET_Y = 0
local RL_POSITION_OFFSET_Z = -50

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---关闭普通韧性条及破韧模块，保留 OD 和其他战斗模块。
function XChar8035:OnConfig()
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

---@return nil
function XChar8035:OnInit()
    self._topHpUiInitialized = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:SetNpcBreakGaugeActive(npcUUID, false)
end

---脚本初始化入口：启动 Base 的 Awake → Config → Init 流程。
---@param isGainControl boolean
function XChar8035:ScriptInit(isGainControl)
    Base.ScriptInit(self)
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 出生及控制权切换时设置世界轴表现层偏移，不改变碰撞与战斗位置。
    proxy:SetNpcRLPositionOffset(npcUUID, 0, RL_POSITION_OFFSET_Y, RL_POSITION_OFFSET_Z)
    --添加霸体
    proxy:ApplyMagic(npcUUID, npcUUID, 1000418, 0, 0, 0)
    --添加免疫牵引
    proxy:ApplyMagic(npcUUID, npcUUID, 1000423, 0, 0, 0)
    -- 出生及控制权接管时补充常驻免疫伤害，叠加上限由通用Buff配置管理。
    proxy:ApplyMagic(npcUUID, npcUUID, DAMAGE_IMMUNITY_MAGIC_ID, 1)

    -- 初次出生时设置碰撞忽略；控制权转移时沿用关卡保存的状态，不重复同步。
    if not isGainControl and proxy:GetCurrentLevelId() == AIR_WALL_LEVEL_ID then
        for obstacleId = AIR_WALL_FIRST_ID, AIR_WALL_LAST_ID do
            proxy:SetNpcIgnoreObstacle(npcUUID, obstacleId, true)
        end
    end
end

---按实际加载的UI关闭本单位血条；缺少Relink目标面板时不进入原生禁用链。
---@param dt number
---@return nil
function XChar8035:OnUpdate(dt)
    Base.OnUpdate(self, dt)
    if not IsClient then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not self._topHpUiInitialized then
        local uiManager = proxy.Level.Fight.UiManager
        if uiManager ~= nil and uiManager.UiFightDLC ~= nil then
            local found, npc = proxy.Level:TryGetActor(npcUUID)
            if found and npc.RLNpc ~= nil then
                local rlNpc = npc.RLNpc
                local commonTargetUi = uiManager:GetUiByTypeID(COMMON_TARGET_UI_TYPE)
                local controlUi = uiManager.UiFightControlDLC
                -- 与8036一致：原生禁用会访问Relink目标面板，面板或顶部节点未就绪时等待重试。
                if rlNpc.EnableTopHp and commonTargetUi ~= nil and (controlUi == nil or controlUi.TopHpPanel ~= nil) then
                    proxy:SetNpcTopHpEnable(npcUUID, false)
                end
                local haru2TargetUi = uiManager:GetUiByTypeID(HARU2_TARGET_UI_TYPE)
                if haru2TargetUi ~= nil then
                    -- Haru2独立清除本单位绑定；原生标记未禁用前持续检查，防止受击重新绑定。
                    haru2TargetUi:DisableForNpc(npc)
                end
                self._topHpUiInitialized = not rlNpc.EnableTopHp
            end
        end
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8035:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 必须调用 Base，否则会丢失基类添加 1000521 的效果。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)

    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000524, 0, 0, 0)
    if IsDebug then
        Debug("Char_8035 即将进入普通破韧")
    end
end

---@param targetUUID number
function XChar8035:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._proxy:RemoveBuff(self._uuid, 1000524)
    if IsDebug then
        Debug("Char_8035 移除普通破韧瘫痪")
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
function XChar8035:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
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

    -- 8035003 拼刀成功时，给在场的 8037 同步拼刀标记及动作反馈。
    if triggerMissileTemplateId == 8035003 then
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
function XChar8035:Update(dt)
    Base.Update(self, dt)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param counterNpcUUID number
---@param triggerMissileUUID number
function XChar8035:PlayParryFeedback(counterNpcUUID, triggerMissileUUID)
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

    -- 立即添加顿帧Buff，由配置延迟0.2秒生效；镜头反馈仍保留原延迟。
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

return XChar8035
