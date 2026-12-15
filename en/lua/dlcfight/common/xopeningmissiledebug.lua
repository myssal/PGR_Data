-- 临时排查本地3508发射的子弹。只读取运行对象，不改碰撞、寿命或战斗结果。
local Debug = {}
local SAMPLE_LIMIT = 12 -- 每种子弹最多记录12颗；重新进战斗后重置。
local COLLIDER_LIMIT = 12
-- EDebugMissileDeathReason只在C#调试构建存在；反射值可能被xLua转换成整数。
local DEATH_REASON_NAMES = {
    [0] = "Unknown", [1] = "LifetimeExpired", [2] = "HitTarget", [3] = "Collision",
    [4] = "OwnerOrTargetInvalid", [5] = "ExternalDestroy", [6] = "NetworkDestroy",
}
local fieldCache = {}

local function ReadField(object, name)
    if not object then return nil end
    local objectType = object:GetType()
    local key = tostring(objectType) .. ":" .. name
    local field = fieldCache[key]
    if field == nil then
        -- BindingFlags.Instance | NonPublic；数值只用于CLR反射，不是战斗枚举。
        field = objectType:GetField(name, 36) or false
        fieldCache[key] = field
    end
    if field then return field:GetValue(object) end
end

local function PositionText(position)
    if not position then return "nil" end
    return string.format("(%.2f,%.2f,%.2f)", position.x, position.y, position.z)
end

local function PathText(transform)
    local names = {}
    for _ = 1, 32 do
        if not transform then break end
        table.insert(names, 1, transform.name)
        transform = transform.parent
    end
    return table.concat(names, "/")
end

local function DeathBranch()
    local frames = CS.System.Diagnostics.StackTrace():GetFrames()
    if not frames then return "Unknown" end
    for i = 0, frames.Length - 1 do
        local method = frames[i]:GetMethod()
        local name = method and method.Name
        if name == "AuthorityHinderHit" then return "TerrainOrNpcHinder" end
        if name == "AuthoritySceneObjectHit" then return "SceneObjectHit" end
        if name == "AuthorityNpcHit" then return "NpcHit" end
        if name == "HandleDestroyProcess" then return "NetworkDestroy" end
        if name == "HandleDestroyRequestProcess" then return "RemoteDestroyRequest" end
    end
    return "Unknown"
end

local function ColliderText(collider, missile)
    local transform = collider.transform
    local layer = collider.gameObject.layer
    local layerName = CS.UnityEngine.LayerMask.LayerToName(layer)
    local launcherRoot = missile.Launcher:GetTransform(false)
    local underLauncher = launcherRoot and transform:IsChildOf(launcherRoot) or false
    local npcHitTarget = collider:GetComponent(typeof(CS.StatusSyncFight.XIPartHitTarget))
    local npc = npcHitTarget and npcHitTarget.Npc
    local text = "path=" .. PathText(transform)
        .. ",instance=" .. tostring(collider:GetInstanceID())
        .. ",type=" .. tostring(collider:GetType().Name)
        .. ",layer=" .. tostring(layer) .. ":" .. tostring(layerName)
        .. ",trigger=" .. tostring(collider.isTrigger)
        .. ",underLauncher=" .. tostring(underLauncher)
        .. ",npcUUID=" .. tostring(npc and npc.UUID or 0)
        .. ",npcTemplateId=" .. tostring(npc and npc.Template.Id or 0)
        .. ",isSelfNpc=" .. tostring(npc and npc.UUID == missile.Launcher.UUID or false)
        .. ",position=" .. PositionText(transform.position)
    if layerName == "Terrain" then
        local map = missile.Level.PhysicsScene.EntityObstacle2TabMap
        local found, config = map:TryGetValue(collider)
        if found and config then
            text = text .. ",sceneColliderId=" .. tostring(config.Id)
                .. ",group=" .. tostring(config.Group) .. ",name=" .. tostring(config.Name)
        end
    elseif layerName == "SceneObject" then
        local component = collider:GetComponent(typeof(CS.StatusSyncFight.USceneObjectCollider))
        local object = component and component.SceneObject
        if object then text = text .. ",sceneObjectUUID=" .. tostring(object.UUID) end
    end
    return text
end

local function Observe(owner, eventType, args, state)
    local uuid = args.MissileUUID
    if not uuid then return end
    if eventType == EWorldEvent.MissileHit or eventType == EWorldEvent.OnMissileColliderNpc then
        local record = state.records[uuid]
        if record then
            record.hitNpcUUID = args.TargetUUID or args.TargetNpcUUID
            record.hitResult = args.Result or record.hitResult
        end
        return
    end
    local missile = owner._proxy.Level:GetActor(uuid)
    if not missile or not missile.Template
        or not missile.Launcher or missile.Launcher.UUID ~= owner._uuid then return end
    local id = missile.Template.Id
    if eventType == EWorldEvent.MissileCreate then
        local count = state.counts[id] or 0
        if count >= SAMPLE_LIMIT then return end
        state.counts[id] = count + 1
        state.records[uuid] = { bornTime = owner._proxy:GetFightTime() }
        local parameters = missile.Template.TrajectoryParam
        local trackTimeProperty = parameters and parameters:GetType():GetProperty("StartTrackTime")
        local startTrackTime = trackTimeProperty and trackTimeProperty:GetValue(parameters, nil)
        local forcedFaceProperty = parameters and parameters:GetType():GetProperty("ForcedFaceOriented")
        local forcedFaceOriented = forcedFaceProperty and forcedFaceProperty:GetValue(parameters, nil)
        local implement = missile.MoveComponent and missile.MoveComponent.Implement
        XLog.Warning("[3508MissileDebug][CREATE] id=" .. id .. " uuid=" .. uuid
            .. " launcher=" .. owner._uuid .. " target=" .. tostring(missile.TargetActor and missile.TargetActor.UUID or 0)
            .. " lifetime=" .. tostring(missile.LifetimeComponent.Lifetime)
            .. " speed=" .. tostring(missile.Speed) .. " startTrackTime=" .. tostring(startTrackTime)
            .. " forcedFaceOriented=" .. tostring(forcedFaceOriented)
            .. " trajectoryType=" .. tostring(missile.Template.TrajectoryType)
            .. " trajectoryImpl=" .. tostring(implement and implement:GetType().Name)
            .. " born=" .. PositionText(missile.Position)
            .. " launcherPos=" .. PositionText(missile.Launcher.Position)
            .. " sample=" .. tostring(count + 1) .. "/" .. SAMPLE_LIMIT)
        return
    end
    local record = state.records[uuid]
    if not record then return end
    state.records[uuid] = nil
    local reasonValue = ReadField(missile, "_debugDeathReason")
    local reason = DEATH_REASON_NAMES[reasonValue] or tostring(reasonValue or "Unavailable"):match("^[^:]+")
    local branch = DeathBranch()
    local hitNpc = record.hitNpcUUID and owner._proxy.Level:GetActor(record.hitNpcUUID)
    local text = "[3508MissileDebug][DEAD] id=" .. id .. " uuid=" .. uuid
        .. " reason=" .. reason .. " branch=" .. branch
        .. " ageFight=" .. string.format("%.3f", owner._proxy:GetFightTime() - record.bornTime)
        .. " ageMissile=" .. tostring(missile.TimeComponent.Time)
        .. " lifetime=" .. tostring(missile.LifetimeComponent.Lifetime)
        .. " pos=" .. PositionText(missile.Position)
        .. " hitNpcUUID=" .. tostring(record.hitNpcUUID or 0)
        .. " hitNpcTemplateId=" .. tostring(hitNpc and hitNpc.Template and hitNpc.Template.Id or 0)
        .. " hitResult=" .. tostring(record.hitResult)
        .. " hitSelf=" .. tostring(record.hitNpcUUID == owner._uuid)
        .. " requestNpcUUID=" .. tostring(missile.ReqDestroyNpcUUID)
    XLog.Warning(text)
    -- 此列表是当前帧通过筛选的碰撞候选，不保存OnMissileHit局部变量。
    -- 同帧多个碰撞体时不能把第一个候选当作已确认的销毁对象。
    if reason == "Collision" or reason == "HitTarget" or branch == "TerrainOrNpcHinder"
        or branch == "SceneObjectHit" or branch == "NpcHit" then
        local colliders = ReadField(missile.ColliderComponent, "_finalHitCollidersList")
        local count = colliders and colliders.Count or 0
        local descriptions = {}
        for i = 0, math.min(count, COLLIDER_LIMIT) - 1 do
            local ok, result = pcall(ColliderText, colliders[i], missile)
            descriptions[#descriptions + 1] = tostring(i + 1) .. ":" .. (ok and result or ("读取失败:" .. tostring(result)))
        end
        XLog.Warning("[3508MissileDebug][COLLISION_CANDIDATES] id=" .. id .. " uuid=" .. uuid
            .. " count=" .. count .. " shown=" .. #descriptions .. " branch=" .. branch
            .. " candidates={" .. table.concat(descriptions, " | ") .. "}")
    end
end

function Debug.New()
    return { records = {}, counts = {} }
end

function Debug.HandleEvent(owner, eventType, args)
    if eventType ~= EWorldEvent.MissileCreate and eventType ~= EWorldEvent.MissileDead
        and eventType ~= EWorldEvent.MissileHit and eventType ~= EWorldEvent.OnMissileColliderNpc then return end
    if not XMain.IsClient or not XMain.IsDebug or owner._uuid ~= owner._proxy:GetLocalPlayerNpcId() then return end
    local state = owner._openingMissileDebug
    if not state then
        state = Debug.New()
        owner._openingMissileDebug = state
    end
    if state.failed then return end
    local ok, errorMessage = pcall(Observe, owner, eventType, args, state)
    if not ok then
        state.failed = true
        XLog.Warning("[3508MissileDebug][UNAVAILABLE] 调试读取失败，已停止本轮记录:" .. tostring(errorMessage))
    end
end

return Debug
