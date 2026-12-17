--v27
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8037 : XHaru20MonsterBase
---@field _topHpUiInitialized boolean 是否已成功禁用本单位原生顶部血条标记
---@field _parryMissileBlockUntil number
---@field _parryRemovalUUIDs number[]
---@field _parryPendingRemovalUUIDs number[] 出生回调登记的待清理子弹，不与现有子弹收集缓冲共用
---@field _parryPendingRemovalCount number
---@field _twinFrameHitchImmune boolean
---@field _twinFrameHitchRestoreOnInit boolean
---@field _summonAppearanceInitialized boolean
---@field _summonNativeParts boolean
---@field _summonAppearanceLogged boolean
---@field _summonFacePartId string
---@field _summonHairPartId string
---@field _summonFaceResource StatusSyncFight.IDynamicResource|false
---@field _summonHairResource StatusSyncFight.IDynamicResource|false
---@field _summonPartLoadCallback (fun(loadException: boolean))|false
---@field _summonModelInstanceId number
---@field _summonPartLoadCount number
---@field _summonPartLoadFailed boolean
---@field _summonPartsApplied boolean
---@field _summonEquipOwnerModelInstanceId number
---@field _summonGunModelInstanceId number
---@field _summonGunEquipUUID number
local XChar8037 = XDlcScriptManager.RegCharScript(8037, "XChar8037", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Debug = XLog.Debug
local max = math.max
local IsDebug = XMain.IsDebug
local IsClient = XMain.IsClient
local Npc = CS.StatusSyncFight.EActorType.Npc
local Missile = CS.StatusSyncFight.EActorType.Missile

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local FIRST_SKILL_ACTION_ID = 8037001
local LAST_SKILL_ACTION_ID = 8037008
local SUMMON_BLADE_EQUIP_ID = 700001
local SUMMON_GUN_EQUIP_ID = 700002
local SUMMON_GUN_ONLY_ACTION_ID = 8037002
local SUMMON_GUN_ONLY_DURATION = 5.2
local SUMMON_BLADE_NODE_NAME = "WeaponCase1"
local SUMMON_GUN_NODE_NAME = "WeaponCase2"
local SUMMON_GUN_HAND_NODE_NAME = "Bip001LHand"
local SUMMON_GUN_BONE_NAME = "GunBone08"
local SUMMON_GUN_BONE_POSITION_X = 0.0011
local SUMMON_GUN_BONE_POSITION_Y = -0.0994
local SUMMON_GUN_BONE_POSITION_Z = -0.0441
local SUMMON_GUN_BONE_ROTATION_Z = -18.953
local SUMMON_BLADE_EQUIP_IDS = { SUMMON_BLADE_EQUIP_ID }
local SUMMON_GUN_EQUIP_IDS = { SUMMON_GUN_EQUIP_ID }
local FEMALE_01_MODEL_ID = "Com1ChieffMd01001SG"
local MALE_02_MODEL_ID = "Com1ChiefmMd02001SG"
local FEMALE_02_MODEL_ID = "Com1ChieffMd02001SG"
local MALE_01_FACE_PART_ID = "Com1ChiefmMd01001Face"
local MALE_01_HAIR_PART_ID = "Com1ChiefmMd01001Hair"
local FEMALE_01_FACE_PART_ID = "Com1ChieffMd01001Face"
local FEMALE_01_HAIR_PART_ID = "Com1ChieffMd01001Hair"
local MALE_02_FACE_PART_ID = "Com1ChiefmMd02001Face"
local MALE_02_HAIR_PART_ID = "Com1ChiefmMd02001Hair"
local FEMALE_02_FACE_PART_ID = "Com1ChieffMd02001Face"
local FEMALE_02_HAIR_PART_ID = "Com1ChieffMd02001Hair"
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
    [8037000] = true,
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
local PARRY_PARTNER_TEMPLATE_ID = 8036
local PARRY_SYNC_OWNER_NPC_ID = 8031
local TWIN_FRAME_HITCH_BB_DOMAIN = 1 -- XVarDomain.Npc。
local TWIN_FRAME_HITCH_BB_KEY = 803700901 -- 本脚本普通顿帧免疫的同步归属，不是Buff ID。
local PARRY_SHAKE_MAGIC_ID = 8020031
local PARRY_FOV_MAGIC_ID = 8020034
local PARRY_FEEDBACK_DELAY = 0.2
local PARRY_MISSILE_BLOCK_DURATION = 0.5
---成功拼刀后沿世界 -Z 推开玩家，不使用角色朝向。
local PARRY_PLAYER_PUSH_OFFSET_Z = -5
---指定技能命中或拼刀成功时，按世界 Y 轴旋转 180 度的前方移动 7 米。
local PLAYER_PUSH_SKILL_ACTION_ID = 8037002
local PLAYER_PUSH_OFFSET_Z = -7
---拼刀特效最低高度
local PARRY_MIN_FEEDBACK_HEIGHT = 1.5

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---关闭普通韧性条及破韧模块，保留 OD 和其他战斗模块。
function XChar8037:OnConfig()
    -- 与本角色的拼刀条件一致，避免基类默认标签提前拒绝。
    local counterModule = self.moduleConfigs.CounterModule
    counterModule.TriggerTags = PARRY_TRIGGER_TAGS
    counterModule.CounterTags = PARRY_COUNTER_TAGS
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

---@return nil
function XChar8037:OnInit()
    self._topHpUiInitialized = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 在出生状态树启动前补齐动作技能，覆盖共用本脚本但未配置完整技能列表的模板。
    local npc = proxy.Level:GetActor(npcUUID)
    local skillActionComponent = npc.SkillActionComponent
    for skillActionId = FIRST_SKILL_ACTION_ID, LAST_SKILL_ACTION_ID do
        -- 已注册的技能由原生接口直接跳过，不重复添加。
        skillActionComponent:AddSkill(skillActionId)
    end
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
    if IsClient then
        self:InitSummonAppearance(npc)
    end
end

---脚本初始化入口：区分新实体与带原生Flag快照的控制权接管。
---@param isGainControl boolean
function XChar8037:ScriptInit(isGainControl)
    self._twinFrameHitchRestoreOnInit = isGainControl == true
    Base.ScriptInit(self)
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
function XChar8037:OnUpdate(dt)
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
    self:UpdateSummonAppearance()
end

---归还本脚本普通顿帧免疫并释放头部资源，保留基类结束流程。
---@return nil
function XChar8037:OnTerminate()
    self._parryMissileBlockUntil = 0
    -- 子弹实体仍交给原生父子生命周期清理，此处只释放脚本持有的UUID。
    local removalUUIDs = self._parryPendingRemovalUUIDs
    for index = 1, self._parryPendingRemovalCount do
        removalUUIDs[index] = nil
    end
    self._parryPendingRemovalCount = 0
    self:SetTwinFrameHitchImmunity(false)
    Base.OnTerminate(self)
    self:ReleaseSummonPartResources()
    self._summonAppearanceInitialized = false
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID number
---@param targetUUID number
---@param magicId number
function XChar8037:OnNormalBrokenBefore(launcherUUID, targetUUID, magicId)
    -- 必须调用 Base，否则会丢失基类添加 1000521 的效果。
    Base.OnNormalBrokenBefore(self, launcherUUID, targetUUID, magicId)

    self._proxy:ApplyMagic(self._uuid, self._uuid, 1000524, 0, 0, 0)
    if IsDebug then
        Debug("Char_8037 即将进入普通破韧")
    end
end

---@param targetUUID number
function XChar8037:OnNormalBrokenRecoverAfter(targetUUID)
    Base.OnNormalBrokenRecoverAfter(self, targetUUID)
    self._proxy:RemoveBuff(self._uuid, 1000524)
    if IsDebug then
        Debug("Char_8037 移除普通破韧瘫痪")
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
function XChar8037:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    if launcherId ~= self._uuid or skillActionId ~= PLAYER_PUSH_SKILL_ACTION_ID or physicalDamage + elementDamage + realDamage <= 0 then
        return
    end
    self:MovePlayerAlongWorldZ(targetId, PLAYER_PUSH_OFFSET_Z)
end

---碰撞入口先检查拼刀子弹白名单；Buff 命中入口沿用基类条件。
---@param context XHaru20ParryContext
---@return boolean
function XChar8037:OnBeforeParry(context)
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
function XChar8037:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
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

    -- 指挥官合击子弹被拼刀时，与8036侧一致地同步搭档标记和保护检查。
    if triggerMissileTemplateId == 8037000 then
        local partnerUUID = self:GetParryPartnerUUID()
        if partnerUUID ~= 0 then
            self._proxy:ApplyMagic(self._uuid, partnerUUID, PARRY_MARK_MAGIC_ID, 1, 0, 0)
            if not self._proxy:CheckBuffByKind(partnerUUID, PARRY_KEEP_ACTION_BUFF_ID) then
                self._proxy:AbortAction(partnerUUID, true)
            end
        end
    end
end

---确认玩家拼刀成功后清弹、开启禁发窗口并沿世界 -Z 推开玩家。
---@param context XHaru20ParryContext
function XChar8037:OnAfterParry(context)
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

    -- 只位移实际反击者；同步搭档只清弹，不额外位移玩家。
    local offsetZ = PARRY_PLAYER_PUSH_OFFSET_Z
    if context.CustomData.SkillActionId == PLAYER_PUSH_SKILL_ACTION_ID then
        offsetZ = PLAYER_PUSH_OFFSET_Z
    end
    self:MovePlayerAlongWorldZ(context.CounterNpcUUID, offsetZ)
end

---出生通知只屏蔽NPC命中并登记延迟清理，避免技能绑定拿到回收后UUID；纯拼刀反馈仍放行。
---@param missileUUID number
function XChar8037:OnMissileCreateEvent(missileUUID)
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
---保留Base更新；即使dt=0也清理出生回调登记的禁发子弹。
---@param dt number
function XChar8037:Update(dt)
    Base.Update(self, dt)
    self:RemovePendingParryMissiles()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---只屏蔽8031召唤期间的普通受击FrameHitch；统一拼刀ChangeNpcTimeScaleMagic仍然生效。
---原生Flag按层计数，本脚本只增减自己申请的一层，并同步记录归属。
---@param enabled boolean
---@return nil
function XChar8037:SetTwinFrameHitchImmunity(enabled)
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
function XChar8037:MovePlayerAlongWorldZ(playerUUID, offsetZ)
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
    proxy:MoveNpcOptimise(playerUUID, 0, 0, offsetZ)
    if savedStopType ~= 0 and skillActionComponent.CurrentSkillAction == action and action.SkillXZStopType == 0 then
        action:SetSkillXZStopType(savedStopType)
    end
end

---解除本实例的资源回调；共享的玩家部件数据只读，不在此清空。
---@return nil
function XChar8037:ReleaseSummonPartResources()
    if not self._summonPartLoadCallback then
        return
    end

    self._summonFaceResource:UnloadAsync(self._summonPartLoadCallback)
    self._summonHairResource:UnloadAsync(self._summonPartLoadCallback)
    self._summonFaceResource = false
    self._summonHairResource = false
    self._summonPartLoadCallback = false
end

---优先沿用玩家实际部件，由原生流程完成蒙皮、渲染和动态骨骼登记。
---@param npc StatusSyncFight.XNpc
---@return nil
function XChar8037:InitSummonAppearance(npc)
    if self._summonAppearanceInitialized then
        return
    end

    -- 热更新可能保留上一版的独立头部资源引用，切换装配方式前先解除。
    self:ReleaseSummonPartResources()
    self._summonAppearanceInitialized = true
    self._summonNativeParts = false
    self._summonAppearanceLogged = false
    self._summonPartLoadCount = 0
    self._summonPartLoadFailed = false
    self._summonPartsApplied = false
    self._summonModelInstanceId = 0
    self._summonEquipOwnerModelInstanceId = 0
    self._summonGunModelInstanceId = 0
    self._summonGunEquipUUID = 0

    if npc.RolePartModelData ~= nil and npc.RolePartModelData.Count > 0 then
        self._summonNativeParts = true
        return
    end

    local proxy = self._proxy
    local found, playerNpc = proxy.Level:TryGetActor(proxy:GetLocalPlayerSelfNpcId())
    if found then
        local playerRlNpc = playerNpc.RLNpc
        if playerRlNpc and playerRlNpc.ModelId == npc.Template.ModelId and playerNpc.RolePartModelData ~= nil and playerNpc.RolePartModelData.Count > 0 then
            -- 原生装配只读取此字典；玩家回收仅解除自身引用，不清空字典。
            npc.RolePartModelData = playerNpc.RolePartModelData
            self._summonNativeParts = true
            -- 角色脚本初始化晚于首次资源准备，必须重装才能让部件进入完整流程。
            local rlNpc = npc.RLNpc
            rlNpc:UnloadResource(false)
            rlNpc:LoadResource()
            return
        end
    end

    local facePartId = MALE_01_FACE_PART_ID
    local hairPartId = MALE_01_HAIR_PART_ID
    local modelId = npc.Template.ModelId
    if modelId == FEMALE_01_MODEL_ID then
        facePartId = FEMALE_01_FACE_PART_ID
        hairPartId = FEMALE_01_HAIR_PART_ID
    elseif modelId == MALE_02_MODEL_ID then
        facePartId = MALE_02_FACE_PART_ID
        hairPartId = MALE_02_HAIR_PART_ID
    elseif modelId == FEMALE_02_MODEL_ID then
        facePartId = FEMALE_02_FACE_PART_ID
        hairPartId = FEMALE_02_HAIR_PART_ID
    end

    self._summonFacePartId = facePartId
    self._summonHairPartId = hairPartId
    -- 没有同模型玩家部件时使用原来的默认脸、发资源，每个实例只创建一次回调。
    self._summonPartLoadCallback = function(loadException)
        self._summonPartLoadCount = self._summonPartLoadCount + 1
        if loadException and not self._summonPartLoadFailed then
            self._summonPartLoadFailed = true
            XLog.Error("Char_8037 召唤头部资源加载失败，NpcId=" .. self._uuid .. "，Face=" .. self._summonFacePartId .. "，Hair=" .. self._summonHairPartId)
        end
    end

    local resourceManager = npc.Level.Fight.FightResourceManager
    self._summonFaceResource = resourceManager:GetOrCreateRolePartModelDynamicRes(facePartId)
    self._summonHairResource = resourceManager:GetOrCreateRolePartModelDynamicRes(hairPartId)
    self._summonFaceResource:LoadAsync(self._summonPartLoadCallback)
    self._summonHairResource:LoadAsync(self._summonPartLoadCallback)
end

---补齐旧出生实例缺失的刀枪，按8037002动作时间切换显隐；头部优先由原生部件流程维护。
---@return nil
function XChar8037:UpdateSummonAppearance()
    local proxy = self._proxy
    local npcUUID = self._uuid
    local npc = proxy.Level:GetActor(npcUUID)
    -- 只补建本端控制实例的缺失装备，不重复创建，也不在镜像端生成同步对象。
    if not npc.IsReplica and npc.IsLocalControl then
        if not npc:GetEquipById(SUMMON_BLADE_EQUIP_ID) then
            npc:CreateEquip(SUMMON_BLADE_EQUIP_IDS)
        end
        if not npc:GetEquipById(SUMMON_GUN_EQUIP_ID) then
            npc:CreateEquip(SUMMON_GUN_EQUIP_IDS)
        end
    end
    -- 使用当前动作自身的时间，随技能变速与顿帧推进；打断、结束或切换技能后默认只显示刀。
    local showGun = false
    if proxy:CheckNpcCurrentAction(npcUUID, SUMMON_GUN_ONLY_ACTION_ID) then
        local hasActionTime, actionElapsedTime = proxy:TryGetNpcCurrentActionElapsedTime(npcUUID)
        showGun = hasActionTime and actionElapsedTime < SUMMON_GUN_ONLY_DURATION
    end
    local blade = npc:GetEquipById(SUMMON_BLADE_EQUIP_ID)
    if blade and blade.IsHide ~= showGun then
        proxy:SetNpcEquipHide(npcUUID, blade.UUID, showGun)
    end
    local gun = npc:GetEquipById(SUMMON_GUN_EQUIP_ID)
    local hideGun = not showGun
    if gun and gun.IsHide ~= hideGun then
        proxy:SetNpcEquipHide(npcUUID, gun.UUID, hideGun)
    end

    -- 热更新只替换方法，不会对已出生的单位重新调用 OnInit。
    if not self._summonAppearanceInitialized then
        self:InitSummonAppearance(npc)
    end

    local rlNpc = npc.RLNpc
    if not rlNpc or not rlNpc.LoadCompleted then
        self._summonModelInstanceId = 0
        self._summonPartsApplied = false
        return
    end

    -- 原生刀枪共用WeaponCase1渲染名，会在异步加载时互相移除；只为召唤实例分开登记，不改共享装备配置。
    if blade and gun then
        local rlBlade = blade.RLEquip
        local rlGun = gun.RLEquip
        if rlBlade.LoadCompleted and rlGun.LoadCompleted then
            local ownerModelInstanceId = rlNpc.Transform:GetInstanceID()
            local gunModelInstanceId = rlGun.Transform:GetInstanceID()
            if self._summonEquipOwnerModelInstanceId ~= ownerModelInstanceId or self._summonGunModelInstanceId ~= gunModelInstanceId or self._summonGunEquipUUID ~= gun.UUID then
                local rendering = rlNpc.Rendering:GetRendering()
                local gunNode = npc.NodeComponent:GetNode(SUMMON_GUN_NODE_NAME)
                if rendering and gunNode then
                    -- 保留Prop2的原生旋转和装备跟随链；实际枪位在下方按渲染左手校正。
                    gun:SetNode(gunNode, npc)
                    -- 按确认的局部参数调整召唤实例枪骨，不改装备根节点、原始模型和玩家装备。
                    local gunBone = rlGun.Transform:Find(SUMMON_GUN_BONE_NAME)
                    gunBone:SetLocalPosition(SUMMON_GUN_BONE_POSITION_X, SUMMON_GUN_BONE_POSITION_Y, SUMMON_GUN_BONE_POSITION_Z)
                    gunBone:SetLocalRotation(0, 0, SUMMON_GUN_BONE_ROTATION_Z)
                    local weaponModelPart = CS.XMaterialAnimation3StepData.ModelPart.Weapon
                    rendering:RemovePart(SUMMON_BLADE_NODE_NAME)
                    rendering:RemovePart(SUMMON_GUN_NODE_NAME)
                    rendering:AddPart(SUMMON_BLADE_NODE_NAME, rlBlade.Transform.gameObject, nil, weaponModelPart)
                    rendering:AddPart(SUMMON_GUN_NODE_NAME, rlGun.Transform.gameObject, nil, weaponModelPart)
                    self._summonEquipOwnerModelInstanceId = ownerModelInstanceId
                    self._summonGunModelInstanceId = gunModelInstanceId
                    self._summonGunEquipUUID = gun.UUID
                end
            end
            -- Prop2挂点在双持动作中不贴合左手；使用实际渲染手骨校正位置，同时包含渲染缩放与浮动原点偏移。
            -- 仅修正本实例的位置偏移，保留原生Prop2旋转、枪械动画和刀枪独立的渲染登记。
            local renderHand = rlNpc:GetJoint(SUMMON_GUN_HAND_NODE_NAME)
            local gunNode = gun.ModelComponent.Node
            if renderHand and gunNode then
                local worldHandPosition = npc.Fight.RLManager:GetWorldPos(renderHand.position - npc.RLOffset)
                gun:SetPositionOffset(gunNode:InverseTransformPoint(worldHandPosition))
            end
        end
    end

    if self._summonNativeParts then
        self._summonPartsApplied = true
    else
        local modelInstanceId = rlNpc.Transform:GetInstanceID()
        if self._summonModelInstanceId ~= modelInstanceId then
            self._summonModelInstanceId = modelInstanceId
            self._summonPartsApplied = false
        end
        if not self._summonPartsApplied and self._summonPartLoadCount >= 2 and not self._summonPartLoadFailed then
            rlNpc:CreateExtraPartCommand(self._summonFacePartId)
            rlNpc:CreateExtraPartCommand(self._summonHairPartId)
            self._summonPartsApplied = true
        end
    end

    if IsDebug and self._summonPartsApplied and not self._summonAppearanceLogged then
        self._summonAppearanceLogged = true
        Debug("Char_8037 装配检查：NpcUUID=", npcUUID, "，模板=", npc.Template.Id, "，原生部件=", self._summonNativeParts, "，刀已创建=", blade ~= nil, "，枪已创建=", gun ~= nil)
    end
end

---发射绑定完成后的Update清理待销毁弹；快照批次不包含销毁过程中再次出生的子弹。
---@return nil
function XChar8037:RemovePendingParryMissiles()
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
function XChar8037:BeginParryMissileBlock()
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

---只关联同一 8031 召唤者下的搭档，不按场上模板 ID 关联其他 Boss 的召唤物。
---@return number
function XChar8037:GetParryPartnerUUID()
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
function XChar8037:HasParrySyncOwner()
    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found then
        return false
    end
    local parent = npc.Parent
    return parent ~= nil and parent.ActorType == Npc and parent.Template.Id == PARRY_SYNC_OWNER_NPC_ID and parent.IsLocalControl and not parent.IsDead
end

---@param counterNpcUUID number
---@param triggerMissileUUID number
function XChar8037:PlayParryFeedback(counterNpcUUID, triggerMissileUUID)
    -- 指挥官拼刀（含8037000）统一使用普通表现。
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

return XChar8037
