--v25
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8036 : XHaru20MonsterBase
---@field _topHpUiInitialized boolean 是否已成功禁用本单位原生顶部血条标记
---@field _parryMissileBlockUntil number
---@field _parryRemovalUUIDs number[]
---@field _parryPendingRemovalUUIDs number[] 出生回调登记的待清理子弹，不与现有子弹收集缓冲共用
---@field _parryPendingRemovalCount number
---@field _twinFrameHitchImmune boolean
---@field _twinFrameHitchRestoreOnInit boolean
---@field _cameraTracePlayerUUID number
---@field _cameraTraceMoveCount number
---@field _cameraTraceSampleCount number
---@field _cameraTraceEndTime number
---@field _cameraTraceNextTime number
local XChar8036 = XDlcScriptManager.RegCharScript(8036, "XChar8036", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Debug = XLog.Debug
local max = math.max
local IsDebug = XMain.IsDebug
local IsClient = XMain.IsClient
local format = string.format
local tostring = tostring
-- 仅调试客户端缓存类型；每次采样仍读取当前相机与时钟，不缓存动态值。
local Time = IsClient and IsDebug and CS.UnityEngine.Time
local XFightRLManager = IsClient and IsDebug and CS.StatusSyncFight.XFightRLManager
local Npc = CS.StatusSyncFight.EActorType.Npc
local Missile = CS.StatusSyncFight.EActorType.Missile

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DAMAGE_IMMUNITY_MAGIC_ID = 1000419
local COMMON_TARGET_UI_TYPE = 30 -- EFightUiType.CommonTargetInfo。
local HARU2_TARGET_UI_TYPE = 46 -- EFightUiType.Haru2TargetInfo。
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
---普通拼刀成功表现，两角色共用。
local PARRY_FEEDBACK_MISSILE_ID = 8036011
---二人合击拼刀成功表现，与普通拼刀独立配置。
local TWIN_PARRY_FEEDBACK_MISSILE_ID = 8036012
local PARRY_HIT_STOP_MAGIC_ID = 8033101
-- 搭档按NPC模板识别，取脚本对象时统一使用这些模板共用的脚本ID8037。
local PARRY_PARTNER_SCRIPT_ID = 8037
local PARRY_PARTNER_NPC_IDS = {
    [8037] = true,
    [8049] = true,
    [8050] = true,
    [8065] = true,
}
local PARRY_SYNC_OWNER_NPC_ID = 8031
local TWIN_FRAME_HITCH_BB_DOMAIN = 1 -- XVarDomain.Npc。
local TWIN_FRAME_HITCH_BB_KEY = 803600901 -- 本脚本普通顿帧免疫的同步归属，不是Buff ID。
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
local PARRY_MISSILE_BLOCK_DURATION = 0.5
---成功拼刀后沿世界 -Z 推开玩家，不使用角色朝向。
local PARRY_PLAYER_PUSH_OFFSET_Z = -5
---指定技能命中或拼刀成功时，按世界 Y 轴旋转 180 度的前方移动 7 米。
local PLAYER_PUSH_SKILL_ACTION_ID = 8036002
local PLAYER_PUSH_OFFSET_Z = -7
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5
-- 临时相机诊断：按未缩放时钟采样，生命周期总量封顶，不申请定时器或保存 C# 对象。
local CAMERA_TRACE_DURATION = 2
local CAMERA_TRACE_INTERVAL = 0.1
local CAMERA_TRACE_MAX_MOVES = 12
local CAMERA_TRACE_MAX_SAMPLES = 80
local CAMERA_TRACE_MOVE_FORMAT = "[CameraTrace8036][Move] boss=%d move=%d player=%d frame=%d real=%.3f scale=%.5f offsetZ=%.3f before=(%.3f,%.3f,%.3f) after=(%.3f,%.3f,%.3f)"
local CAMERA_TRACE_PLAYER_FORMAT = "[CameraTrace8036][Player] boss=%d move=%d sample=%d player=%d world=(%.3f,%.3f,%.3f) modelWorld=(%.3f,%.3f,%.3f) modelReady=%s followWorld=(%.3f,%.3f,%.3f) rootId=%d followId=%d"
local CAMERA_TRACE_CAMERA_FORMAT = "[CameraTrace8036][Camera] boss=%d move=%d sample=%d refWorld=(%.3f,%.3f,%.3f) virtualWorld=(%.3f,%.3f,%.3f) outputWorld=(%.3f,%.3f,%.3f) outputEuler=(%.3f,%.3f,%.3f)"
local CAMERA_TRACE_STATE_FORMAT = "[CameraTrace8036][PreLate] boss=%d move=%d sample=%d frame=%d real=%.3f fight=%.3f dt=%.5f scale=%.5f enabled=%s update=%s fightDefault=%s blend=%s act=%d actT=%.3f mode=%s live2=%s live3=%s"

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---关闭普通韧性条及破韧模块，保留 OD 和其他战斗模块。
function XChar8036:OnConfig()
    -- 与本角色的拼刀条件一致，避免基类默认标签提前拒绝。
    local counterModule = self.moduleConfigs.CounterModule
    counterModule.TriggerTags = PARRY_TRIGGER_TAGS
    counterModule.CounterTags = PARRY_COUNTER_TAGS
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

---@return nil
function XChar8036:OnInit()
    self._topHpUiInitialized = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 同步保存本脚本申请的一层免疫；接管或重进时读取原归属，不重置原生Flag计数。
    proxy:RegisterBBSync(TWIN_FRAME_HITCH_BB_DOMAIN, npcUUID, TWIN_FRAME_HITCH_BB_KEY)
    local _, frameHitchImmune = proxy:TryGetBBBoolean(TWIN_FRAME_HITCH_BB_DOMAIN, npcUUID, TWIN_FRAME_HITCH_BB_KEY)
    if not self._twinFrameHitchRestoreOnInit then
        -- 新实体读档只恢复黑板，不恢复本脚本直接申请的Flag层；重新申请，不能认领其他Buff的层。
        frameHitchImmune = false
        proxy:SetBBBoolean(TWIN_FRAME_HITCH_BB_DOMAIN, npcUUID, TWIN_FRAME_HITCH_BB_KEY, false)
    end
    self._twinFrameHitchImmune = frameHitchImmune
    self:SetTwinFrameHitchImmunity(self:HasParrySyncOwner())
    self._parryMissileBlockUntil = 0
    self._cameraTracePlayerUUID = 0
    self._cameraTraceEndTime = 0
    self._cameraTraceNextTime = 0
    -- 控制权重入仅结束旧窗口，不重置该实例已消耗的日志预算。
    if self._cameraTraceMoveCount == nil then
        self._cameraTraceMoveCount = 0
        self._cameraTraceSampleCount = 0
    end
    if not self._parryRemovalUUIDs then
        self._parryRemovalUUIDs = {}
    end
    -- 同一实例控制权重入保留待清理UUID，交给下一次Update处理；只初始化一次缓冲。
    if not self._parryPendingRemovalUUIDs then
        self._parryPendingRemovalUUIDs = {}
        self._parryPendingRemovalCount = 0
    end
    proxy:RegisterEvent(EWorldEvent.MissileCreate)
    proxy:SetNpcBreakGaugeActive(npcUUID, false)
end

---脚本初始化入口：区分新实体与带原生Flag快照的控制权接管。
---@param isGainControl boolean
function XChar8036:ScriptInit(isGainControl)
    self._twinFrameHitchRestoreOnInit = isGainControl == true
    Base.ScriptInit(self)
    -- 清除 XNpc 对象池复用时可能继承的 8035 表现层偏移，确保 8036 的 Render 与逻辑位置对齐。
    self._proxy:SetNpcRLPositionOffset(self._uuid, 0, 0, 0)
    --添加霸体
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000418, 0, 0, 0)
    --添加免疫牵引
    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000423, 0, 0, 0)
    -- 出生及控制权接管时补充常驻免疫伤害，叠加上限由通用Buff配置管理。
    self._proxy:ApplyMagic(self._uuid, self._uuid, DAMAGE_IMMUNITY_MAGIC_ID, 1)
end

---按实际加载的UI关闭本单位血条；缺少Relink面板时不进入原生禁用链。
---@param dt number
---@return nil
function XChar8036:OnUpdate(dt)
    Base.OnUpdate(self, dt)
    self:SetTwinFrameHitchImmunity(self:HasParrySyncOwner())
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
                -- 原生禁用会访问Relink目标面板；缺少面板或顶部节点未就绪时不调用。
                if rlNpc.EnableTopHp and commonTargetUi ~= nil and (controlUi == nil or controlUi.TopHpPanel ~= nil) then
                    proxy:SetNpcTopHpEnable(npcUUID, false)
                end
                local haru2TargetUi = uiManager:GetUiByTypeID(HARU2_TARGET_UI_TYPE)
                if haru2TargetUi ~= nil then
                    -- Haru2独立清除本单位绑定；未禁用原生标记时持续检查，防止受击重新绑定。
                    haru2TargetUi:DisableForNpc(npc)
                end
                self._topHpUiInitialized = not rlNpc.EnableTopHp
            end
        end
    end
end

---只归还本脚本申请的一层普通顿帧免疫，保留其他来源及基类清理。
---@return nil
function XChar8036:OnTerminate()
    self._parryMissileBlockUntil = 0
    -- 子弹实体仍交给原生父子生命周期清理，此处只释放脚本持有的UUID。
    local removalUUIDs = self._parryPendingRemovalUUIDs
    for index = 1, self._parryPendingRemovalCount do
        removalUUIDs[index] = nil
    end
    self._parryPendingRemovalCount = 0
    self._cameraTracePlayerUUID = 0
    self._cameraTraceEndTime = 0
    self._cameraTraceNextTime = 0
    self:SetTwinFrameHitchImmunity(false)
    Base.OnTerminate(self)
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

---伤害结算保留基类受伤流程；只处理自身指定技能子弹对玩家造成的实际伤害。
---@param launcherId number
---@param targetId number
---@param magicId number
---@param kind number
---@param physicalDamage number
---@param elementDamage number
---@param elementType number
---@param realDamage number
---@param isCritical boolean
---@param skillActionId number
---@param magicTags userdata|nil
---@param customValue number
---@param partId number
function XChar8036:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    if launcherId ~= self._uuid or skillActionId ~= PLAYER_PUSH_SKILL_ACTION_ID or physicalDamage + elementDamage + realDamage <= 0 then
        return
    end
    self:MovePlayerAlongWorldZ(targetId, PLAYER_PUSH_OFFSET_Z)
end

---碰撞入口先检查拼刀子弹白名单；Buff 命中入口沿用基类条件。
---@param context XHaru20ParryContext
---@return boolean
function XChar8036:OnBeforeParry(context)
    if context.SourceType == "MissileCollision" then
        if PARRY_MISSILE_IDS[context.TriggerMissileTemplateId] ~= true then
            return false
        end
        -- 在原生拼刀消费销毁子弹前保存来源技能，不依赖 After 时的当前动作。
        local found, missile = self._proxy.Level:TryGetActor(context.TriggerMissileUUID)
        if found then
            context.CustomData.SkillActionId = missile.SkillActionId
        end
        return true
    end
    local accepted = Base.OnBeforeParry(self, context)
    if accepted ~= false then
        -- Buff 窗口拼刀也在消费/打断前记录动作，保持两种成功入口一致。
        local _, skillActionId = self._proxy:TryGetCurrentAction(self._uuid)
        context.CustomData.SkillActionId = skillActionId
    end
    return accepted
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
    self:PlayParryFeedback(counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId)

    if triggerMissileUUID then
        self._proxy:DestroyMissileByUUID(triggerMissileUUID)
    end

    -- 拼刀成功始终添加标记，供后续状态与表现读取。
    self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_MARK_MAGIC_ID, 1, 0, 0)

    -- 有保护 Buff 时仅跳过强制打断，当前技能动画继续播放。
    if not self._proxy:CheckBuffByKind(self._uuid, PARRY_KEEP_ACTION_BUFF_ID) then
        self._proxy:AbortAction(self._uuid, true)
    end

    -- 前两斩与双人终结斩拼刀成功时，给同一召唤者下的指挥官搭档同步拼刀标记及动作反馈。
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
            local partner = self._proxy:GetActorScriptObjectOptimise(EScriptType.Npc, partnerUUID, PARRY_PARTNER_SCRIPT_ID)
            if partner then
                partner:BeginParryMissileBlock()
            end
        end
    end

    -- 只位移实际反击者；同步搭档只清弹，不额外位移玩家。
    local offsetZ = PARRY_PLAYER_PUSH_OFFSET_Z
    if context.CustomData.SkillActionId == PLAYER_PUSH_SKILL_ACTION_ID then
        offsetZ = PLAYER_PUSH_OFFSET_Z
    end
    self:MovePlayerAlongWorldZ(context.CounterNpcUUID, offsetZ)
end

---出生通知只屏蔽NPC命中并登记延迟清理，避免技能绑定拿到回收后UUID；纯拼刀反馈仍放行。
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
    if found and missile.ActorType == Missile and missile.Launcher ~= nil and missile.Launcher.UUID == self._uuid
        and missile.Template.Id ~= PARRY_FEEDBACK_MISSILE_ID and missile.Template.Id ~= TWIN_PARRY_FEEDBACK_MISSILE_ID then
        -- 出生事件先于技能绑定，不能在此回收对象；先登记UUID，待发射调用返回后清理。
        local removalCount = self._parryPendingRemovalCount + 1
        self._parryPendingRemovalCount = removalCount
        self._parryPendingRemovalUUIDs[removalCount] = missileUUID
        -- 原生使用手动碰撞查询，仅关闭GameObject或Collider不能阻止伤害。
        -- 只修改此弹的命中忽略集合，不改共享模板、预制体或碰撞组，回收时由原生清理。
        local colliderComponent = missile.ColliderComponent
        local actors = proxy.Level:GetActors():GetEnumerator()
        while actors:MoveNext() do
            local actor = actors.Current
            if actor.ActorType == Npc then
                colliderComponent:IgnoreHitColliders(actor:GetColliders(), true)
            end
        end
        actors:Dispose()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---保留Base更新；延迟清弹和诊断直接放在入口，避免dt=0时跳过OnUpdate。
---@param dt number
function XChar8036:Update(dt)
    Base.Update(self, dt)
    self:RemovePendingParryMissiles()
    if IsClient and IsDebug and self._cameraTracePlayerUUID ~= 0 then
        local now = Time.unscaledTime
        if now > self._cameraTraceEndTime or self._cameraTraceSampleCount >= CAMERA_TRACE_MAX_SAMPLES then
            self._cameraTracePlayerUUID = 0
            return
        end
        if now < self._cameraTraceNextTime then
            return
        end
        -- 每次入口最多采样一次；低帧率不追补，后续命中也不重置累计上限。
        self._cameraTraceNextTime = now + CAMERA_TRACE_INTERVAL
        self._cameraTraceSampleCount = self._cameraTraceSampleCount + 1
        local proxy = self._proxy
        local playerUUID = self._cameraTracePlayerUUID
        local found, npc = proxy.Level:TryGetActor(playerUUID)
        if not found or npc.IsDead then
            self._cameraTracePlayerUUID = 0
            return
        end
        local camera = XFightRLManager.Camera
        local fight = proxy.Level.Fight
        local manager = fight.CameraManager
        if camera == nil or manager == nil then
            XLog.Error("[CameraTrace8036]采样终止：相机或相机管理器不存在，boss=", self._uuid, "player=", playerUUID)
            self._cameraTracePlayerUUID = 0
            return
        end
        local virtualTransform = camera.VCameraTransform
        local outputTransform = manager.UnityCameraTransform
        if virtualTransform == nil or outputTransform == nil then
            XLog.Error("[CameraTrace8036]采样终止：虚拟或输出相机节点不存在，boss=", self._uuid, "player=", playerUUID)
            self._cameraTracePlayerUUID = 0
            return
        end
        local playerX, playerY, playerZ = proxy:GetNpcPositionOptimise(playerUUID)
        local root = npc:GetTransform(false)
        local rootId = root:GetInstanceID()
        local follow = camera.CharacterTransform
        local followX, followY, followZ = 0, 0, 0
        local followId = 0
        if follow ~= nil then
            local followPosition = follow.position
            followX, followY, followZ = followPosition.x, followPosition.y, followPosition.z
            followId = follow:GetInstanceID()
        end
        -- 逻辑节点与 RefPosition 是世界坐标；模型、虚拟镜头与输出镜头需减去 RL 渲染偏移。
        local renderOffset = XFightRLManager.GetRenderPosOffset()
        local modelX, modelY, modelZ = 0, 0, 0
        local modelReady = false
        local rlNpc = npc.RLNpc
        if rlNpc ~= nil and rlNpc.Transform ~= nil then
            local modelPosition = rlNpc.Transform.position
            modelX, modelY, modelZ = modelPosition.x - renderOffset.x, modelPosition.y - renderOffset.y, modelPosition.z - renderOffset.z
            modelReady = true
        end
        local refPosition = camera.RefPosition
        local virtualPosition = virtualTransform.position
        local outputPosition = outputTransform.position
        local outputEuler = outputTransform.eulerAngles
        local modeName = "none"
        local activeMode = manager.ActiveCameraMode
        if activeMode ~= nil then
            modeName = tostring(activeMode)
        end
        local live2Name = "none"
        local brain2 = camera.Brain
        if brain2 ~= nil then
            live2Name = tostring(brain2.ActiveVirtualCamera)
        end
        local live3Name = "none"
        local brain3 = manager.Brain
        if brain3 ~= nil then
            live3Name = tostring(brain3.ActiveVirtualCamera)
        end
        local _, actionId = proxy:TryGetCurrentAction(self._uuid)
        local _, actionTime = proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
        local moveCount = self._cameraTraceMoveCount
        local sampleCount = self._cameraTraceSampleCount
        -- PreLate 表示在相机 LateUpdate 前读取，虚拟/输出镜头通常是上一显示帧；对比连续样本，不以单帧差值判错。
        Debug(format(CAMERA_TRACE_PLAYER_FORMAT, self._uuid, moveCount, sampleCount, playerUUID, playerX, playerY, playerZ,
            modelX, modelY, modelZ, tostring(modelReady), followX, followY, followZ, rootId, followId))
        Debug(format(CAMERA_TRACE_CAMERA_FORMAT, self._uuid, moveCount, sampleCount, refPosition.x, refPosition.y, refPosition.z,
            virtualPosition.x - renderOffset.x, virtualPosition.y - renderOffset.y, virtualPosition.z - renderOffset.z,
            outputPosition.x - renderOffset.x, outputPosition.y - renderOffset.y, outputPosition.z - renderOffset.z, outputEuler.x, outputEuler.y, outputEuler.z))
        Debug(format(CAMERA_TRACE_STATE_FORMAT, self._uuid, moveCount, sampleCount, Time.frameCount, now, proxy:GetFightTime(), dt, Time.timeScale,
            tostring(camera.Enabled), tostring(camera.UpdateEnabled), tostring(camera.IsRunningFightDefaultMode), tostring(camera:CheckIsBlendUpdate()), actionId, actionTime, modeName, live2Name, live3Name))
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---只屏蔽8031召唤期间的普通受击FrameHitch；统一拼刀ChangeNpcTimeScaleMagic仍然生效。
---原生Flag按层计数，本脚本只增减自己申请的一层，并同步记录归属。
---@param enabled boolean
---@return nil
function XChar8036:SetTwinFrameHitchImmunity(enabled)
    if self._twinFrameHitchImmune == nil then
        local proxy = self._proxy
        proxy:RegisterBBSync(TWIN_FRAME_HITCH_BB_DOMAIN, self._uuid, TWIN_FRAME_HITCH_BB_KEY)
        local _, frameHitchImmune = proxy:TryGetBBBoolean(TWIN_FRAME_HITCH_BB_DOMAIN, self._uuid, TWIN_FRAME_HITCH_BB_KEY)
        self._twinFrameHitchImmune = frameHitchImmune
    end
    if self._twinFrameHitchImmune == enabled then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if enabled then
        proxy:AddNpcFlag(npcUUID, CS.StatusSyncFight.ENpcFlag.ImmuneFrameHitch)
    else
        proxy:RemoveNpcFlag(npcUUID, CS.StatusSyncFight.ENpcFlag.ImmuneFrameHitch)
    end
    proxy:SetBBBoolean(TWIN_FRAME_HITCH_BB_DOMAIN, npcUUID, TWIN_FRAME_HITCH_BB_KEY, enabled)
    self._twinFrameHitchImmune = enabled
end

---使用世界坐标位移，不读取朝向、不改变高度；保留角色碰撞，避开技能停距裁剪。
---@param playerUUID number
---@param offsetZ number
---@return nil
function XChar8036:MovePlayerAlongWorldZ(playerUUID, offsetZ)
    local proxy = self._proxy
    local found, npc = proxy.Level:TryGetActor(playerUUID)
    if not found or not npc.IsPlayer or npc.IsDead then
        return
    end
    local skillActionComponent = npc.SkillActionComponent
    local action = skillActionComponent.CurrentSkillAction
    local savedStopType = 0
    if action then
        savedStopType = action.SkillXZStopType
        if savedStopType ~= 0 then
            -- 只临时调整当前动作实例，不改共享配置，也不打断玩家正在释放的技能。
            action:SetSkillXZStopType(0)
        end
    end
    local traceMove = IsClient and IsDebug and self._cameraTraceMoveCount < CAMERA_TRACE_MAX_MOVES and self._cameraTraceSampleCount < CAMERA_TRACE_MAX_SAMPLES
    local beforeX, beforeY, beforeZ = 0, 0, 0
    if traceMove then
        beforeX, beforeY, beforeZ = proxy:GetNpcPositionOptimise(playerUUID)
    end
    proxy:MoveNpcOptimise(playerUUID, 0, 0, offsetZ)
    if savedStopType ~= 0 and skillActionComponent.CurrentSkillAction == action and action.SkillXZStopType == 0 then
        action:SetSkillXZStopType(savedStopType)
    end
    if IsClient and IsDebug and traceMove then
        local afterX, afterY, afterZ = proxy:GetNpcPositionOptimise(playerUUID)
        local now = Time.unscaledTime
        self._cameraTraceMoveCount = self._cameraTraceMoveCount + 1
        self._cameraTracePlayerUUID = playerUUID
        self._cameraTraceEndTime = now + CAMERA_TRACE_DURATION
        self._cameraTraceNextTime = now
        Debug(format(CAMERA_TRACE_MOVE_FORMAT, self._uuid, self._cameraTraceMoveCount, playerUUID, Time.frameCount, now, Time.timeScale, offsetZ,
            beforeX, beforeY, beforeZ, afterX, afterY, afterZ))
    end
end

---发射绑定完成后的Update清理待销毁弹；快照批次不包含销毁过程中再次出生的子弹。
---@return nil
function XChar8036:RemovePendingParryMissiles()
    local removalCount = self._parryPendingRemovalCount
    if removalCount == 0 then
        return
    end
    local removalUUIDs = self._parryPendingRemovalUUIDs
    local proxy = self._proxy
    for index = 1, removalCount do
        local missileUUID = removalUUIDs[index]
        removalUUIDs[index] = nil
        -- 技能结束或其他拼刀清弹可能已移除实体，先查询避免重复销毁。
        local found, missile = proxy.Level:TryGetActor(missileUUID)
        if found and missile.ActorType == Missile and missile.Launcher ~= nil and missile.Launcher.UUID == self._uuid
            and missile.Template.Id ~= PARRY_FEEDBACK_MISSILE_ID and missile.Template.Id ~= TWIN_PARRY_FEEDBACK_MISSILE_ID then
            proxy:DestroyMissileByUUID(missileUUID)
        end
    end
    -- 销毁可能生成死亡子弹并再次入队；保留它们到后续Update，不覆盖或丢弃新登记。
    local pendingCount = self._parryPendingRemovalCount - removalCount
    for index = 1, pendingCount do
        removalUUIDs[index] = removalUUIDs[removalCount + index]
        removalUUIDs[removalCount + index] = nil
    end
    self._parryPendingRemovalCount = pendingCount
end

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
        if child.ActorType == Missile and child.Launcher ~= nil and child.Launcher.UUID == self._uuid
            and child.Template.Id ~= PARRY_FEEDBACK_MISSILE_ID and child.Template.Id ~= TWIN_PARRY_FEEDBACK_MISSILE_ID then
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

---只关联同一8031召唤者下的四种指挥官搭档，不按场上模板ID关联其他Boss的召唤物。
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
        if child.ActorType == Npc and PARRY_PARTNER_NPC_IDS[child.Template.Id] and child.IsLocalControl and not child.IsDead then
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
---@param triggerMissileTemplateId number
function XChar8036:PlayParryFeedback(counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId)
    local feedbackMissileId = PARRY_FEEDBACK_MISSILE_ID
    -- 仅双人终结斩8036008使用合击表现；前两斩8036009、8036010使用普通表现。
    if triggerMissileTemplateId == 8036008 then
        feedbackMissileId = TWIN_PARRY_FEEDBACK_MISSILE_ID
    end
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
    self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, feedbackMissileId, feedbackMissileId, feedbackX, feedbackY, feedbackZ, feedbackX, feedbackY, feedbackZ, 1)

    -- 立即添加顿帧Buff，由配置延迟0.2秒生效；镜头反馈仍保留原延迟。
    -- 8031召唤的双子由召唤者统一顿帧；独立放置或召唤者离场时保留本地反馈。
    if not self:HasParrySyncOwner() then
        self._proxy:ApplyMagic(self._uuid, self._uuid, PARRY_HIT_STOP_MAGIC_ID, 1, 0, 0)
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

return XChar8036
