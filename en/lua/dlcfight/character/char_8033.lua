--v2
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

local PARRY_COUNTER_TAGS = {
    EGameplayTag.Missile_Parry_Counter_Heavy,
    EGameplayTag.Missile_Parry_Counter_Light,
    EGameplayTag.Missile_Parry_Counter_Medium,
}

---8033 最小化 Haru20 怪物脚本。
---本文件刻意保持空白，只负责注册继承关系并转调 Base 生命周期；
---仇恨、普通破韧、OD、事件和模块更新全部由 XHaru20MonsterBase 统一负责。
---@class XChar8033 : XHaru20MonsterBase
local XChar8033 = XDlcScriptManager.RegCharScript(8033, "XChar8033", Base)



---拼刀子弹合集
local PARRY_MISSILE_IDS = {
    [8031010] = true,
    [8031014] = true,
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
local Vector3 =
XMain.IsClient
        and CS.UnityEngine.Vector3
        or CS.HaruMath.Vector3

local PARRY_MIN_FEEDBACK_HEIGHT = 1.5






---关闭普通韧性条及破韧模块，保留 OD 和其他战斗模块。
function XChar8033:OnConfig()
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

function XChar8033:OnInit()
    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:SetNpcBreakGaugeActive(npcUUID, false)
    -- 只隐藏目标面板的血条、韧性条与OD条，不停用对应战斗模块。
    proxy:SetNpcTopHpEnable(npcUUID, false)
end

---脚本初始化入口：启动 Base 的 Awake → Config → Init 流程。
function XChar8033:ScriptInit()
    Base.ScriptInit(self)
    --添加霸体
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000418,0,0,0)
    --添加免疫牵引
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000423,0,0,0)

end

---帧更新入口：不添加任何角色玩法，只转调 Base Update。
---@param dt number
function XChar8033:Update(dt)
    Base.Update(self, dt)


end
function XChar8033:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 必须调用 Base，否则会丢失基类添加 1000521 的效果。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)

    

    self._proxy:ApplyMagic(self._uuid,self._uuid,1000524,0,0,0)
    print("Char_8033 即将进入普通破韧")
end



function XChar8033:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._proxy:RemoveBuff(self._uuid,1000524)
    print("Char_8033 移除普通破韧瘫痪")
end




---拼刀逻辑
function XChar8033:OnBeforeTriggerCounter(
        triggerNpcUUID,
        counterNpcUUID,
        triggerTag,
        counterTag,
        triggerMissileTemplateId,
        triggerMissileUUID,
        contextId)

    Base.OnBeforeTriggerCounter(
            self,
            triggerNpcUUID,
            counterNpcUUID,
            triggerTag,
            counterTag,
            triggerMissileTemplateId,
            triggerMissileUUID,
            contextId
    )

    if triggerNpcUUID ~= self._uuid then
        return
    end

    if not PARRY_MISSILE_IDS[triggerMissileTemplateId] then
        return
    end

    local triggerMatched = GameplayTag.CSMatchAnyTag(
            triggerTag or {},
            { EGameplayTag.Missile_Parry_Trigger_Sustain }
    )

    local counterMatched = GameplayTag.CSMatchAnyTag(
            counterTag or {},
            PARRY_COUNTER_TAGS
    )

    if not triggerMatched or not counterMatched then
        return
    end

    if contextId then
        self._proxy:SetTriggerCounterContextValue(contextId, true)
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


function XChar8033:PlayParryFeedback(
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

    -- 延迟一点执行，与8020的拼刀反馈保持一致。
    self._proxy:AddTimerTask(
            PARRY_FEEDBACK_DELAY or 0,
            function()
                if not self._proxy:CheckNpc(self._uuid) then
                    return
                end

                -- Boss顿帧。
                self._proxy:ApplyMagic(
                        self._uuid,
                        self._uuid,
                        PARRY_HIT_STOP_MAGIC_ID,
                        1
                )

                if not counterNpcUUID
                        or not self._proxy:CheckNpc(counterNpcUUID)
                        or not self._proxy:IsPlayerNpc(counterNpcUUID) then
                    return
                end

                -- 玩家顿帧。
                self._proxy:ApplyMagic(
                        self._uuid,
                        counterNpcUUID,
                        PARRY_HIT_STOP_MAGIC_ID,
                        1
                )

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




return XChar8033
