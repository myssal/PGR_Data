--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/FightCharBase/XHaru20MonsterBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XChar8039 : XHaru20MonsterBase
---@field _topHpUiInitialized boolean 是否已在UI就绪后禁用本单位顶部血条
local CharacterScript = XDlcScriptManager.RegCharScript(8039, "XChar8039", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local HARU2_TARGET_UI_TYPE = 46 -- EFightUiType.Haru2TargetInfo。
local SUPER_ARMOR_MAGIC_ID = 1000418
local PULL_IMMUNE_MAGIC_ID = 1000423
local BOMBING_ACTION_ID = 8039001
local PREPARE_FLIGHT_EVENT = "8039.Bombing.PrepareFlight"
local FLIGHT_HEIGHT = 20
local GROUND_PROBE_HEIGHT = 5
local GROUND_RAY_DISTANCE = 80
local MODEL_ROOT_NAME = "Mb1AirPlaneMd010001RM_LOD0"
local MODEL_LOCAL_YAW = 180

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
-- 与8035、8036、8037一致：关闭普通破韧，保留其他基础战斗模块。
---@return nil
function CharacterScript:OnConfig()
    self.moduleConfigs.NormalBreakModule.Enabled = false
end

---@return nil
function CharacterScript:OnInit()
    self._topHpUiInitialized = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:SetNpcBreakGaugeActive(npcUUID, false)
    if IsClient then
        -- 资源完成事件为全局派发；控制权释放和销毁时由代理统一注销。
        proxy:RegisterEvent(EWorldEvent.NpcLoadComplete)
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

---等待UI与表现层就绪后，仅关闭本单位的顶部血条，成功后不重复提交。
---@param dt number
---@return nil
function CharacterScript:OnUpdate(dt)
    Base.OnUpdate(self, dt)
    if not IsClient then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not self._topHpUiInitialized then
        local uiManager = proxy.Level.Fight.UiManager
        if uiManager ~= nil and uiManager.UiFightDLC ~= nil then
            local controlUi = uiManager.UiFightControlDLC
            -- 控制面板已创建但内部血条尚未创建时，避免原生禁用接口访问空节点。
            if controlUi == nil or controlUi.TopHpPanel ~= nil then
                local found, npc = proxy.Level:TryGetActor(npcUUID)
                if found and npc.RLNpc ~= nil then
                    -- 原生标记只禁止本单位绑定顶部血条，不隐藏公共面板或其他Boss。
                    proxy:SetNpcTopHpEnable(npcUUID, false)
                    -- Haru2面板不在原生禁用链中；仅清除已绑定本单位的节点。
                    local haru2TargetUi = uiManager:GetUiByTypeID(HARU2_TARGET_UI_TYPE)
                    if haru2TargetUi ~= nil then
                        haru2TargetUi:DisableForNpc(npc)
                    end
                    self._topHpUiInitialized = true
                end
            end
        end
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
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
