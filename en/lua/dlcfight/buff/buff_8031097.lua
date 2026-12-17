--v7
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class X8031097ImpactState
---@field X number 固定爆点的世界X
---@field Y number 警戒和伤害共用的贴地高度
---@field Z number 固定爆点的世界Z
---@field WarningUUID number 本次警戒子弹UUID，0表示未创建或已清理
---@field DamageDone boolean 本次爆点是否已结算，控制权恢复时不补发过去的爆炸
---@class XBuffScript8031097 : XBuffBase
---@field _effectRefBase number|false 本Buff实例的五个关卡特效引用起点，false表示已清理
---@field _impactStates table<number, X8031097ImpactState>|false 本实例五个爆点的复用状态
---@field _effectStartTime number|false 特效创建时的战斗时钟，false表示尚未初始化
---@field _castId number 本次8031024动作实例ID，0表示尚未初始化
---@field _missileLevel number 伤害子弹使用的Buff等级
---@field _enabled boolean 是否继续处理警戒和爆炸
---@field _stopped boolean 是否已因打断或死亡永久取消本次调度
local BuffScript = XDlcScriptManager.RegBuffScript(8031097, "XBuffScript8031097", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
-- 保留当前已调整的五条轨迹根位置、旋转、缩放和播放时长，不继承角色朝向。
local WORLD_X = 1706.328
local WORLD_Y = 424.277
local WORLD_Z = 6756.702
local EFFECT_REF_START_ID = 803109700
local SKILL_ID = 8031024
local LAUNCH_ID = 8031057
local DAMAGE_MISSILE_ID = 8031057
local WARNING_MISSILE_ID = 8031058
local WARNING_DURATION = 1
local GROUND_PROBE_HEIGHT = 10
local GROUND_RAY_DISTANCE = 30
local GROUND_OFFSET_Y = 0.05
-- ImpactX/Z取各资源bao/q002的地面爆心；HitTime取主爆炸Baodian粒子的开始延迟。
-- 特效根上的Delay只在RES预览生效，CLIENT中不额外叠加到爆炸时序。
local EFFECT_CONFIGS = {
    { Name = "FxMb1Arius01Atk2401Trai", OffsetX = -26.557, OffsetY = 0.06, OffsetZ = -15.969, RotationY = 15, ImpactX = -6.310000, ImpactZ = 27.930000, HitTime = 8.4 },
    { Name = "FxMb1Arius01Atk2401Trai02", OffsetX = -15.75, OffsetY = 0, OffsetZ = -8.126, RotationY = 20, ImpactX = 2.020020, ImpactZ = 31.729980, HitTime = 8.1 },
    { Name = "FxMb1Arius01Atk2401Trai03", OffsetX = 4.954, OffsetY = -0.04, OffsetZ = -10.035, RotationY = -5, ImpactX = -3.040039, ImpactZ = 28.979980, HitTime = 8.8 },
    { Name = "FxMb1Arius01Atk2401Trai04", OffsetX = -5, OffsetY = 0.1, OffsetZ = -2.881, RotationY = 10, ImpactX = 10.959961, ImpactZ = 18.779785, HitTime = 8.8 },
    { Name = "FxMb1Arius01Atk2401Trai05", OffsetX = -20, OffsetY = 0.02, OffsetZ = 15.369, RotationY = 10, ImpactX = 7.040039, ImpactZ = 36.770020, HitTime = 9.25 },
}

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- 每次添加独占五个引用，避免不同NPC同时持有本Buff时互相覆盖或清理。
local _nextEffectRefId = EFFECT_REF_START_ID

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---每个Buff独立分配五份状态，后续更新和控制权恢复原地复用，不逐帧创建table。
---@return nil
function BuffScript:Ctor()
    self._effectRefBase = false
    self._effectStartTime = false
    self._castId = 0
    self._missileLevel = 1
    self._enabled = false
    self._stopped = false
    self._impactStates = {}
    for index = 1, #EFFECT_CONFIGS do
        self._impactStates[index] = { X = 0, Y = 0, Z = 0, WarningUUID = 0, DamageDone = false }
    end
end

---首次添加创建表现；控制权恢复不重放轨迹，只接续尚未发生的爆炸。
---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    local proxy = self._proxy
    self._enabled = false
    if not isGainControl then
        self._effectStartTime = proxy:GetFightTime()
        local effectRefBase = _nextEffectRefId
        self._effectRefBase = effectRefBase
        _nextEffectRefId = effectRefBase + #EFFECT_CONFIGS
        for index = 1, #EFFECT_CONFIGS do
            local effectConfig = EFFECT_CONFIGS[index]
            proxy:CreateLevelEffect(effectRefBase + index, effectConfig.Name, WORLD_X + effectConfig.OffsetX, WORLD_Y + effectConfig.OffsetY, WORLD_Z + effectConfig.OffsetZ, 0, effectConfig.RotationY, 0, 0, 0, 0)
        end
    end
    local npcUUID = self._uuid
    if self._stopped or not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    local hasAction, _, _, actionId, castId = proxy:TryGetNpcSkillLifecycle(npcUUID)
    if not hasAction or actionId ~= SKILL_ID or self._castId ~= 0 and self._castId ~= castId then
        self:StopBombardment()
        return
    end
    self._castId = castId
    if not self._effectStartTime then
        -- 镜像端首次获得控制权时没有Lua字段快照；本Buff在动作0秒创建，按动作进度恢复。
        local hasElapsed, actionElapsed = proxy:TryGetNpcCurrentActionElapsedTime(npcUUID)
        if not hasElapsed then
            return
        end
        self._effectStartTime = proxy:GetFightTime() - actionElapsed
    end
    if not proxy:GetMissileTemplateTags(WARNING_MISSILE_ID) or not proxy:GetMissileTemplateTags(DAMAGE_MISSILE_ID) then
        XLog.Error("[Buff_8031097] 缺少8031057爆炸伤害或8031058圆形警戒，请重载8031子弹源并保存导出")
        return
    end
    self._missileLevel = proxy:GetBuffLevel()
    local elapsed = proxy:GetFightTime() - self._effectStartTime
    local impactStates = self._impactStates
    local probeY = WORLD_Y + GROUND_PROBE_HEIGHT
    for index = 1, #EFFECT_CONFIGS do
        local effectConfig = EFFECT_CONFIGS[index]
        local impactState = impactStates[index]
        local rotationY = math.rad(effectConfig.RotationY)
        local sinY = math.sin(rotationY)
        local cosY = math.cos(rotationY)
        impactState.X = WORLD_X + effectConfig.OffsetX + cosY * effectConfig.ImpactX + sinY * effectConfig.ImpactZ
        impactState.Z = WORLD_Z + effectConfig.OffsetZ - sinY * effectConfig.ImpactX + cosY * effectConfig.ImpactZ
        local found, distance = proxy:GetGroundDistOptimise(impactState.X, probeY, impactState.Z, GROUND_RAY_DISTANCE)
        if found then
            impactState.Y = probeY - distance + GROUND_OFFSET_Y
        else
            impactState.Y = WORLD_Y + GROUND_OFFSET_Y
        end
        if isGainControl and elapsed >= effectConfig.HitTime then
            impactState.DamageDone = true
        end
    end
    self._enabled = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---以关卡特效使用的战斗时钟调度，避免NPC局部顿帧令判伤落后于世界特效。
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._enabled or dt <= 0 then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    local hasAction, _, _, actionId, castId = proxy:TryGetNpcSkillLifecycle(npcUUID)
    if not hasAction or actionId ~= SKILL_ID or castId ~= self._castId or proxy:IsNpcDead(npcUUID) then
        self:StopBombardment()
        return
    end
    local elapsed = proxy:GetFightTime() - self._effectStartTime
    local impactStates = self._impactStates
    local hasPending = false
    for index = 1, #EFFECT_CONFIGS do
        local effectConfig = EFFECT_CONFIGS[index]
        local impactState = impactStates[index]
        if not impactState.DamageDone then
            if elapsed >= effectConfig.HitTime then
                -- 即使本帧跨过警戒窗口，也不补一个瞬闪警戒；先清警戒，再结算一次爆炸。
                if impactState.WarningUUID > 0 then
                    proxy:DestroyMissileByUUID(impactState.WarningUUID)
                    impactState.WarningUUID = 0
                end
                impactState.DamageDone = true
                self:SpawnImpactMissile(index, DAMAGE_MISSILE_ID)
            else
                hasPending = true
                if impactState.WarningUUID == 0 and elapsed >= effectConfig.HitTime - WARNING_DURATION then
                    impactState.WarningUUID = self:SpawnImpactMissile(index, WARNING_MISSILE_ID)
                    if impactState.WarningUUID == 0 then
                        self:StopBombardment()
                        return
                    end
                end
            end
        end
    end
    self._enabled = hasPending
end

---停止旧控制端的调度并回收其警戒，不重放关卡轨迹。
---@return nil
function BuffScript:CancelControl()
    self._enabled = false
    self:ClearWarnings()
    Base.CancelControl(self)
end

---结束时释放本实例的特效引用和警戒，已结算的0.2秒伤害子弹自行结束。
---@return nil
function BuffScript:Terminate()
    self:StopBombardment()
    self._effectStartTime = false
    self._impactStates = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---警戒和伤害复用同一爆心，水平朝向固定，不生成第二套爆炸表现。
---@param index number
---@param missileId number
---@return number missileUUID 0表示发射失败
function BuffScript:SpawnImpactMissile(index, missileId)
    local impactState = self._impactStates[index]
    local posX = impactState.X
    local posY = impactState.Y
    local posZ = impactState.Z
    local success, missileUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, LAUNCH_ID, missileId, posX, posY, posZ, posX, posY, posZ + 1, self._missileLevel)
    if not success then
        XLog.Error("[Buff_8031097] 爆点子弹发射失败，请检查8031057发射配置和8031子弹导出，子弹ID=" .. missileId)
        return 0
    end
    return missileUUID
end

---只回收本Buff持有的警戒，不按模板ID批量删除其他施法的子弹。
---@return nil
function BuffScript:ClearWarnings()
    local impactStates = self._impactStates
    if not impactStates then
        return
    end
    local proxy = self._proxy
    for index = 1, #EFFECT_CONFIGS do
        local impactState = impactStates[index]
        if impactState.WarningUUID > 0 then
            proxy:DestroyMissileByUUID(impactState.WarningUUID)
            impactState.WarningUUID = 0
        end
    end
end

---打断、死亡或结束永久取消本次爆炸，防止旧Buff给下一次同名技能追加伤害。
---@return nil
function BuffScript:StopBombardment()
    self._enabled = false
    self._stopped = true
    self:ClearWarnings()
    local effectRefBase = self._effectRefBase
    if effectRefBase then
        self._effectRefBase = false
        local proxy = self._proxy
        for index = 1, #EFFECT_CONFIGS do
            proxy:RemoveLevelEffect(effectRefBase + index)
        end
    end
end

return BuffScript
