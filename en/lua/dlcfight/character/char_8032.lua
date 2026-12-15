--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8032 : XHaru20MonsterBase
local XChar8032 = XDlcScriptManager.RegCharScript(8032, "XChar8032", Base)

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
---拼刀成功标记
local PARRY_MARK_MAGIC_ID = 8020095
---玩家下次命中触发拼刀反馈的消耗型 Buff。
local PARRY_ON_HIT_BUFF_ID = 8082031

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

local SIGNAL_ID = 4
local SIGNAL_BUFF_ID = 8032014
local SIGNAL_6_ID = 6
local SIGNAL_6_BUFF_ID = 8032016
local SIGNAL_TO_ACTOR = 0 -- ECombatSignalFlow.ToActor






---关闭普通韧性与 OD，保留受击、血量伤害等其他基础模块。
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
    Base.ScriptInit(self)
    --添加霸体
    --self._proxy:ApplyMagic(self._uuid,self._uuid,8038002,0,0,0)
    --添加免疫牵引
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000423,0,0,0)

end

---帧更新入口：转调 Base Update；镜头分档在 OnUpdate 中低频更新。
---@param dt number
function XChar8032:Update(dt)
    Base.Update(self, dt)
end

---基类完成仇恨模块初始化后，初始化镜头分档状态。
function XChar8032:OnInit()
    -- 普通韧性停用后不再累计削韧，也不会进入普通破韧。
    self._proxy:SetNpcBreakGaugeActive(self._uuid, false)
    self._proxy:SetNpcOverDriveActive(self._uuid, false)
    self._proxy:RegisterEventByTarget(EWorldEvent.CombatSignal, self._uuid)
    self.cameraUpdateTime = 0
    self.cameraTargetUUID = 0
    self.cameraBuffId = 0
end

function XChar8032:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
    -- 只处理关卡发给自身的信号，忽略 Buff 回传给关卡的同编号信号。
    if eventType ~= EWorldEvent.CombatSignal or not eventArgs
            or eventArgs.Flow ~= SIGNAL_TO_ACTOR then
        return
    end

    if eventArgs.SignalId == SIGNAL_ID then
        self._proxy:AddBuff(self._uuid, SIGNAL_BUFF_ID)
    elseif eventArgs.SignalId == SIGNAL_6_ID then
        -- 信号 6 只给 8032 自身添加 Buff，不影响现有信号 4 的处理。
        self._proxy:AddBuff(self._uuid, SIGNAL_6_BUFF_ID)
    end
end

---平时只清理自己记录的档位；优先镜头接管时由 OnUpdate 清理整组普通镜头。
function XChar8032:ClearCameraBuff()
    local target = self.cameraTargetUUID
    local buffId = self.cameraBuffId
    if target ~= 0 and self._proxy:CheckNpc(target)
            and buffId ~= 0 and self._proxy:GetBuffStacks(target, buffId) > 0 then
        -- 普通第二档的类型与优先镜头组重叠；两组共存时交由清理普通组的分支处理。
        if buffId ~= CAMERA_BUFF_BASE_ID + 2 or not self:HasOverrideCameraBuff(target) then
            self._proxy:RemoveBuff(target, buffId)
        end
    end
    self.cameraTargetUUID = 0
    self.cameraBuffId = 0
end

---普通镜头的第二档 8032102 也含优先类型，需从该类型的 Buff 数量中扣除。
function XChar8032:HasOverrideCameraBuff(target)
    local overrideCount = self._proxy:GetBuffCountByKind(target, CAMERA_OVERRIDE_KIND)
    local normalTierTwoCount = self._proxy:GetBuffStacks(target, CAMERA_BUFF_BASE_ID + 2) > 0 and 1 or 0
    return overrideCount > normalTierTwoCount
end

---高度和空地状态分五组，水平距离分三档，映射到 8032001～8032015。
function XChar8032:GetCameraTier(target)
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
function XChar8032:OnUpdate(dt)
    self.cameraUpdateTime = self.cameraUpdateTime + dt
    if self.cameraUpdateTime < CAMERA_UPDATE_INTERVAL then
        return
    end
    self.cameraUpdateTime = self.cameraUpdateTime % CAMERA_UPDATE_INTERVAL

    local target = self:GetMaxThreatNpc()
    if target == 0 or not self._proxy:CheckNpc(target) or not self._proxy:IsPlayerNpc(target) then
        self:ClearCameraBuff()
        return
    end

    -- 禁用标记在 Boss 或玩家身上时，都停止分档并清理当前玩家的镜头效果。
    if self._proxy:CheckBuffByKind(self._uuid, CAMERA_DISABLE_KIND)
            or self._proxy:CheckBuffByKind(target, CAMERA_DISABLE_KIND) then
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
    if target == self.cameraTargetUUID and buffId == self.cameraBuffId
            and self._proxy:GetBuffStacks(target, buffId) > 0 then
        return
    end

    self:ClearCameraBuff()
    self._proxy:ApplyMagic(self._uuid, target, buffId, 1, 0, 0)
    self.cameraTargetUUID = target
    self.cameraBuffId = buffId
end

---Boss 离场时清理玩家身上残留的镜头档位。
function XChar8032:OnTerminate()
    self._proxy:UnregisterEventByTarget(EWorldEvent.CombatSignal, self._uuid)
    self:ClearCameraBuff()
end
function XChar8032:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 必须调用 Base，否则会丢失基类添加 1000521 的效果。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)

    

    self._proxy:ApplyMagic(self._uuid,self._uuid,1000524,0,0,0)
    print("Char_8032 即将进入普通破韧")
end



function XChar8032:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._proxy:RemoveBuff(self._uuid,1000524)
    print("Char_8032 移除普通破韧瘫痪")
end




---玩家持有 8082031 时，将这次受击转为拼刀反馈，并消费玩家身上的 Buff。
function XChar8032:OnHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnHitBegin(self, launcherUUID, targetUUID, hitType)

    if targetUUID ~= self._uuid
            or not launcherUUID
            or not self._proxy:CheckNpc(launcherUUID)
            or not self._proxy:IsPlayerNpc(launcherUUID)
            or self._proxy:GetBuffStacks(launcherUUID, PARRY_ON_HIT_BUFF_ID) <= 0 then
        return
    end

    -- 先消费 Buff，避免同一段攻击的多次受击反复触发反馈。
    self._proxy:RemoveBuff(launcherUUID, PARRY_ON_HIT_BUFF_ID)
    self:PlayParryFeedback(launcherUUID, nil)
    self._proxy:AbortAction(self._uuid, true)
end

---碰撞入口先检查拼刀子弹白名单；Buff 命中入口沿用基类条件。
---@param context XHaru20ParryContext
---@return boolean
function XChar8032:OnBeforeParry(context)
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
function XChar8032:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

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




return XChar8032
