--v8
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8039 : XHaru20MonsterBase
---@field _topHpUiInitialized boolean 是否已禁用本单位顶部血条并清除已有绑定
---@field _topHpUiFailed boolean 本次初始化的禁用尝试是否失败；失败后不逐帧重试
---@field _flightGroundY number|false 召唤者提供的场地地面高度，false表示尚未取得
---@field private _lastBombingShakeTime number 上次地面轰炸震屏的战斗时间，同帧落地判定只震一次
local CharacterScript = XDlcScriptManager.RegCharScript(8039, "XChar8039", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local HARU2_TARGET_UI_TYPE = 46 -- EFightUiType.Haru2TargetInfo。
local COMMON_TARGET_UI_TYPE = 30 -- EFightUiType.CommonTargetInfo。
local SKY_GARDEN_COMBAT_UI_TYPE = 18 -- EFightUiType.UiSkyGardenCombat。
local TOP_HP_ENABLE_FIELD_NAME = "_enableTopHp"
local NONPUBLIC_INSTANCE_BINDING_FLAGS = 36 -- BindingFlags.Instance | BindingFlags.NonPublic。
local SUPER_ARMOR_MAGIC_ID = 1000418
local PULL_IMMUNE_MAGIC_ID = 1000423
local BOMBING_ACTION_ID = 8039001
local BOMBING_GROUND_MISSILE_ID = 8039102
-- 对应源表效果8032406；直接执行震屏，不额外给飞机或玩家添加临时Buff。
local BOMBING_GROUND_SHAKE_MAGIC_ID = 803240600
local PREPARE_FLIGHT_EVENT = "8039.Bombing.PrepareFlight"
local FLIGHT_HEIGHT = 20
local GROUND_PROBE_HEIGHT = 5
local GROUND_RAY_DISTANCE = 80
local BB_DOMAIN = 1 -- XVarDomain.Npc。
local FLIGHT_GROUND_Y_KEY = 803205902 -- 与Buff_8032059约定的父Npc地面高度黑板。
local MODEL_ROOT_NAME = "Mb1AirPlaneMd010001RM_LOD0"
local MODEL_LOCAL_YAW = 180

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
---@type System.Reflection.FieldInfo|false
local _topHpEnableField = false

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
-- 与8035、8036、8037一致：关闭普通破韧，保留其他基础战斗模块。
---@return nil
function CharacterScript:OnConfig()
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

---@return nil
function CharacterScript:OnInit()
    self._lastBombingShakeTime = -1
    self._topHpUiInitialized = false
    self._topHpUiFailed = false
    self._flightGroundY = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:SetNpcBreakGaugeActive(npcUUID, false)
    if IsClient then
        -- 资源完成事件为全局派发；控制权释放和销毁时由代理统一注销。
        proxy:RegisterEvent(EWorldEvent.NpcLoadComplete)
        proxy:RegisterEvent(EWorldEvent.MissileCreate)
        self:CorrectModelFacing()
    end
end

-- 出生和控制权接管均沿用基类初始化，不添加AI或技能释放逻辑。
---@return nil
function CharacterScript:ScriptInit()
    Base.ScriptInit(self)
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 清除对象池可能残留的表现偏移，使飞机模型与逻辑位置对齐。
    proxy:SetNpcRLPositionOffsetOptimise(npcUUID, 0, 0, 0)
    proxy:ApplyMagic(npcUUID, npcUUID, SUPER_ARMOR_MAGIC_ID, 0, 0, 0)
    proxy:ApplyMagic(npcUUID, npcUUID, PULL_IMMUNE_MAGIC_ID, 0, 0, 0)
end

---等待UI与表现层就绪后禁用本单位顶部血条；仅隔离非代理反射与面板调用，失败后不重复刷错。
---@param dt number
---@return nil
function CharacterScript:OnUpdate(dt)
    Base.OnUpdate(self, dt)
    if not IsClient or self._topHpUiInitialized or self._topHpUiFailed then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    local uiManager = proxy.Level.Fight.UiManager
    if uiManager == nil or uiManager.UiFightDLC == nil then
        return
    end

    local found, npc = proxy.Level:TryGetActor(npcUUID)
    if not found or npc.RLNpc == nil then
        return
    end

    -- 此函数不调用脚本代理；审核包可能限制私有字段反射，隔离失败以免逐帧重复异常。
    local success, result = pcall(self.DisableTopHpWithoutSetter, self, npc, uiManager)
    if not success then
        self._topHpUiFailed = true
        XLog.Error("Char_8039 顶部血条Lua禁用失败，已停止本次初始化的重试", npcUUID, result)
    elseif not result then
        self._topHpUiFailed = true
        XLog.Error("Char_8039 未取得顶部血条内部开关或写入未生效，已停止本次初始化的重试", npcUUID, TOP_HP_ENABLE_FIELD_NAME)
    else
        self._topHpUiInitialized = true
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---轰炸落地判定生成时震屏，不等待命中玩家，也不在预警或炸弹下落时提前震屏。
---@param missileUUID integer
---@return nil
function CharacterScript:OnMissileCreateEvent(missileUUID)
    Base.OnMissileCreateEvent(self, missileUUID)
    if not IsClient then
        return
    end
    local proxy = self._proxy
    local found, missile = proxy.Level:TryGetActor(missileUUID)
    if not found or missile.Template.Id ~= BOMBING_GROUND_MISSILE_ID then
        return
    end
    local launcher = missile.Launcher
    local npcUUID = self._uuid
    if not launcher or launcher.UUID ~= npcUUID then
        return
    end
    local fightTime = proxy:GetFightTime()
    if self._lastBombingShakeTime == fightTime then
        return
    end
    -- 同帧同机落地合并一次；正常0.25秒间隔的五次轰炸分别触发。
    self._lastBombingShakeTime = fightTime
    proxy:ApplyMagic(npcUUID, npcUUID, BOMBING_GROUND_SHAKE_MAGIC_ID, 1, 0, 1)
end

---异步加载完成后补偿飞机模型朝向；逻辑朝向和轰炸路径保持不变。
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@return nil
function CharacterScript:OnNpcLoadCompleteEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcLoadCompleteEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self:CorrectModelFacing()
    end
end

---仅在轰炸起手时调整一次逻辑高度，前飞交由原生 Move 帧事件处理。
---@param launcherUUID number
---@param eventName string
---@param skillActionId number
---@param keyFrameId number
---@param skillId number
---@return nil
function CharacterScript:OnSelfSkillActionKeyframeEvent(launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    Base.OnSelfSkillActionKeyframeEvent(self, launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    if launcherUUID ~= self._uuid or skillActionId ~= BOMBING_ACTION_ID or eventName ~= PREPARE_FLIGHT_EVENT then
        return
    end

    local proxy = self._proxy
    local positionX, positionY, positionZ = proxy:GetNpcPositionOptimise(self._uuid)
    if not self._flightGroundY then
        local npc = proxy.Level:GetActor(self._uuid)
        local parent = npc.Parent
        if parent then
            local hasGroundY, groundY = proxy:TryGetBBFloat(BB_DOMAIN, parent.UUID, FLIGHT_GROUND_Y_KEY)
            if hasGroundY then
                self._flightGroundY = groundY
            end
        end
    end
    if self._flightGroundY then
        -- 状态树可能在GenerateNpc返回前就执行起手；地面高度由召唤者预先提供，不依赖首帧仇恨。
        -- 保持场地地面上方20米，避免把镜头外建筑顶部作为地面，重复释放也不累加高度。
        proxy:SetNpcPositionOptimise(self._uuid, positionX, self._flightGroundY + FLIGHT_HEIGHT, positionZ, false)
        return
    end

    -- 非8032059生成或尚无约定黑板的飞机仍沿用原来的地面、目标兜底，不掩盖真实配置缺失。
    local probeY = positionY + GROUND_PROBE_HEIGHT
    local groundFound, distance = proxy:GetGroundDistOptimise(positionX, probeY, positionZ, GROUND_RAY_DISTANCE)
    local groundY = positionY
    if groundFound then
        groundY = probeY - distance
    else
        -- 服务器不提供地形射线；使用有效目标的高度兜底，避免重复释放时不断累加飞行高度。
        local targetUUID = proxy:GetMaxThreatNpc(self._uuid)
        if targetUUID == 0 or not proxy:CheckNpc(targetUUID) then
            XLog.Error("Char_8039 轰炸起手未取得地面或有效目标，保留当前高度", self._uuid, skillActionId)
            return
        end
        local _, targetY = proxy:GetNpcPositionOptimise(targetUUID)
        groundY = targetY
    end
    proxy:SetNpcPositionOptimise(self._uuid, positionX, groundY + FLIGHT_HEIGHT, positionZ, false)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---直接写入本单位的血条开关，绕开EnableTopHp setter中的空面板访问；逐一清除已存在的本单位绑定。
---@param npc StatusSyncFight.XNpc
---@param uiManager StatusSyncFight.XFightUiManager
---@return boolean
function CharacterScript:DisableTopHpWithoutSetter(npc, uiManager)
    local rlNpc = npc.RLNpc
    if rlNpc.EnableTopHp then
        if not _topHpEnableField then
            local field = rlNpc:GetType():GetField(TOP_HP_ENABLE_FIELD_NAME, NONPUBLIC_INSTANCE_BINDING_FLAGS)
            if field == nil then
                return false
            end
            -- 缓存字段元数据，不持有NPC；对象池复用后仍会为新实例重新写入开关。
            _topHpEnableField = field
        end
        _topHpEnableField:SetValue(rlNpc, false)
        if rlNpc.EnableTopHp then
            return false
        end
    end

    -- 不调用SetNpcTopHpEnable或UiManager.DisableForNpc，避免重新进入有空引用风险的原生链。
    local controlUi = uiManager.UiFightControlDLC
    if controlUi ~= nil then
        local topHpPanel = controlUi.TopHpPanel
        if topHpPanel ~= nil then
            topHpPanel:DisableForNpc(npc)
        end
    end

    local commonTargetUi = uiManager:GetUiByTypeID(COMMON_TARGET_UI_TYPE)
    if commonTargetUi ~= nil then
        commonTargetUi:DisableForNpc(npc)
    end

    local skyGardenUi = uiManager:GetUiByTypeID(SKY_GARDEN_COMBAT_UI_TYPE)
    if skyGardenUi ~= nil then
        local targetHpPanel = skyGardenUi.TargetHpPanel
        if targetHpPanel ~= nil then
            targetHpPanel:DisableForNpc(npc)
        end
    end

    local resilienceUi = uiManager.UiFightDlcResilience
    if resilienceUi ~= nil then
        resilienceUi:DisableForNpc(npc)
    end

    -- Haru2不在旧版原生禁用链中；解绑后再次命中也会由EnableTopHp=false拒绝绑定。
    local haru2TargetUi = uiManager:GetUiByTypeID(HARU2_TARGET_UI_TYPE)
    if haru2TargetUi ~= nil then
        haru2TargetUi:DisableForNpc(npc)
    end
    return true
end

---仅旋转表现模型子节点，不修改逻辑root、移动方向或挂点位置。
---@return nil
function CharacterScript:CorrectModelFacing()
    local npc = self._proxy.Level:GetActor(self._uuid)
    if npc == nil or npc.RLNpc == nil or not npc.RLNpc.LoadCompleted then
        return
    end

    local renderRoot = npc:GetTransform(true)
    if renderRoot == nil then
        XLog.Error("Char_8039 模型已加载但未取得表现根节点，无法补偿飞机朝向", self._uuid)
        return
    end
    local modelRoot = renderRoot:Find(MODEL_ROOT_NAME)
    if modelRoot == nil then
        XLog.Error("Char_8039 未找到飞机模型子节点，无法补偿飞机朝向", self._uuid, MODEL_ROOT_NAME)
        return
    end

    -- 绝对设置局部Y角，避免对象池复用或控制权接管时重复翻转。
    local angles = modelRoot.localEulerAngles
    angles.y = MODEL_LOCAL_YAW
    modelRoot.localEulerAngles = angles
end

return CharacterScript
