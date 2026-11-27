local XSkyTowerChar = require("XModule/XSkyTower/XGameObject/XSkyTowerChar")

---@class XSkyTowerNpcLoader:XEntity
---@field _OwnControl XSkyTowerControl
---@field _Model XSkyTowerModel
local XSkyTowerNpcLoader = XClass(XEntity, "XSkyTowerNpcLoader")

function XSkyTowerNpcLoader:OnInit()
    self._AssetLoader = self._OwnControl:GetLoader()
    self._NpcModelState = XMVCA.XSkyTower.NpcModelState
    -- 按楼层Id、角色Uid登记角色。
    ---@type table<number, table<number, XSkyTowerChar>>
    self._Characters = {}
    -- 各角色的加载请求、可见性和模型持有状态。
    ---@type table<XSkyTowerChar, XSkyTowerNpcCharacterState>
    self._CharacterStates = {}
    -- 每帧检查用的角色快照，复用数组避免反复分配。
    ---@type XSkyTowerChar[]
    self._CharacterSnapshot = {}
    -- 所有楼层、所有角色类型共用这一份池，仅按 NpcId 分桶。
    ---@type table<number, XSkyTowerNpcModelEntry[]>
    self._Pool = {}
    -- 等待加载或交付模型的请求队列。
    ---@type XSkyTowerNpcLoadRequest[]
    self._LoadQueue = {}
    -- 等待分帧销毁的模型条目。
    ---@type XSkyTowerNpcModelEntry[]
    self._DestoryQueue = {}
    -- 切换状态后不再使用的旧树，记录安全清理帧，不为每棵树新建闭包。
    ---@type table<BehaviorTree.XBehaviorTree, number>
    self._RetiredBehaviorTrees = {}
    self._LoadNpcFrame = self._Model:GetIntClientConfigValue("LoadNpcFrame")
    self._DestoryNpcFrame = self._Model:GetIntClientConfigValue("DestoryNpcFrame")
    self._MoveToPoolTime = self._Model:GetIntClientConfigValue("MoveToPoolTime")
    self._DestoryNpcTime = self._Model:GetIntClientConfigValue("DestoryNpcTime")
    self._VisibleRange = self._Model:GetIntClientConfigValue("CharVisibleRange")
    self._NpcLoaderTimer = XScheduleManager.ScheduleForever(handler(self, self._OnFrameUpdate), 0, 0)
end

---停止帧调度，取消请求并清理角色、模型池及销毁队列。
function XSkyTowerNpcLoader:OnRelease()
    if self._Released then
        return
    end
    self._Released = true
    if self._NpcLoaderTimer then
        XScheduleManager.UnSchedule(self._NpcLoaderTimer)
        self._NpcLoaderTimer = nil
    end
    -- 先失效角色请求并归还在用模型，不依赖 Control 内实体的释放顺序。
    for character in pairs(self._CharacterStates) do
        self:UnregisterCharacter(character)
    end
    for _, request in ipairs(self._LoadQueue) do
        self:CancelLoad(request)
    end
    self._LoadQueue = {}
    for _, list in pairs(self._Pool) do
        for _, entry in ipairs(list) do
            self:_DestroyEntry(entry)
        end
    end
    for _, entry in ipairs(self._DestoryQueue) do
        self:_DestroyEntry(entry)
    end
    self._Pool = {}
    self._DestoryQueue = {}
    self._Characters = {}
    self._CharacterStates = {}
    self._CharacterSnapshot = {}
    if next(self._RetiredBehaviorTrees) then
        self:_ScheduleBehaviorTreeCleanup()
    end
    if not XTool.UObjIsNil(self._PoolRoot) then
        local obj = self._PoolRoot.gameObject
        XScheduleManager.ScheduleNextFrame(function()
            if not XTool.UObjIsNil(obj) then
                XUiHelper.Destroy(obj)
            end
        end)
        self._PoolRoot = nil
    end
end

---每帧检查角色可见性、迁移过期模型并按预算处理队列。
function XSkyTowerNpcLoader:_OnFrameUpdate()
    if self._Released then
        return
    end
    self:_ProcessRetiredBehaviorTrees()
    local now = CS.UnityEngine.Time.realtimeSinceStartup * XScheduleManager.SECOND
    local cameraModel = self._OwnControl:GetCameraModel()
    local camera = cameraModel and cameraModel.Camera
    if not XTool.UObjIsNil(camera) and camera.pixelWidth > 0 and camera.pixelHeight > 0 then
        local marginX = self._VisibleRange / camera.pixelWidth
        local marginY = self._VisibleRange / camera.pixelHeight
        -- 按楼层登记所有角色；缩放和聚焦镜头都可能让当前楼层以外的角色可见。
        local snapshot = self._CharacterSnapshot
        local count = 0
        for _, characters in pairs(self._Characters) do
            for _, character in pairs(characters) do
                count = count + 1
                snapshot[count] = character
            end
        end
        -- 回收可能触发订单退场并创建下一名角色，回调中不直接遍历登记表。
        for i = 1, count do
            local character = snapshot[i]
            snapshot[i] = nil
            local characters = self._Characters[character:GetFloorId()]
            if characters and characters[character:GetUid()] == character then
                local ok, err = pcall(self._UpdateCharacterVisibility, self, character, camera, -marginX, 1 + marginX, -marginY, 1 + marginY, now)
                if not ok then
                    XLog.Error("skyTower character visibility error: " .. tostring(err))
                end
            end
            if self._Released then
                return
            end
        end
    end
    self:_MoveExpiredModels(now)
    self:_ProcessLoadQueue()
    if not self._Released then
        self:_ProcessDestoryQueue()
    end
end

---旧树已由 PlayBehavior 回收，等当前节点退出后再清除 Lua 桥接。
---@param tree BehaviorTree.XBehaviorTree
function XSkyTowerNpcLoader:RetireBehaviorTree(tree)
    self._RetiredBehaviorTrees[tree] = CS.UnityEngine.Time.frameCount + 1
    if self._Released then
        self:_ScheduleBehaviorTreeCleanup()
    end
end

---场景代理退出时停止旧树；当前行为回调结束后由帧队列清理桥接。
---@param tree BehaviorTree.XBehaviorTree
function XSkyTowerNpcLoader:ReleaseBehaviorTree(tree)
    local ok, err = pcall(CS.BehaviorTree.XBehaviorTreeManager.Instance.DisableBehaviorTree, CS.BehaviorTree.XBehaviorTreeManager.Instance, tree)
    self:RetireBehaviorTree(tree)
    if not ok then
        XLog.Error("skyTower behavior tree recycle error: " .. tostring(err))
    end
end

---退出玩法后帧定时器已停止，用一次性回调收尾，避免清理仍在执行的节点。
function XSkyTowerNpcLoader:_ScheduleBehaviorTreeCleanup()
    if self._BehaviorTreeCleanupTimer then
        return
    end
    self._BehaviorTreeCleanupTimer = XScheduleManager.ScheduleNextFrame(function()
        self._BehaviorTreeCleanupTimer = nil
        self:_ProcessRetiredBehaviorTrees()
    end)
end

function XSkyTowerNpcLoader:_ProcessRetiredBehaviorTrees()
    local frame = CS.UnityEngine.Time.frameCount
    for tree, availableFrame in pairs(self._RetiredBehaviorTrees) do
        if frame >= availableFrame then
            self._RetiredBehaviorTrees[tree] = nil
            self:_ClearBehaviorTreeReferences(tree)
        end
    end
end

---按楼层登记角色，初始化其加载和可见性状态。
---@param character XSkyTowerChar
function XSkyTowerNpcLoader:RegisterCharacter(character)
    if self._Released then
        return
    end
    local floorId = character:GetFloorId()
    local characters = self._Characters[floorId]
    if not characters then
        characters = {}
        self._Characters[floorId] = characters
    end
    characters[character:GetUid()] = character
    if not self._CharacterStates[character] then
        self._CharacterStates[character] = { RequestVersion = 0 }
    end
end

---注销角色，取消加载并清理持有模型及独立定位节点。
---@param character XSkyTowerChar
function XSkyTowerNpcLoader:UnregisterCharacter(character)
    local state = self._CharacterStates[character]
    if state then
        -- 删除状态后，旧回调即使版本号相同也不能绑定到重新登记的角色。
        self._CharacterStates[character] = nil
        self:_CancelCharacterRequest(state)
        state.Callbacks = nil
        self:_ReleaseCharacterEntry(character, state, true)
        local transform = state.VisibilityTransform
        state.VisibilityTransform = nil
        if not XTool.UObjIsNil(transform) then
            XUiHelper.Destroy(transform.gameObject)
        end
    end
    local floorId = character:GetFloorId()
    local characters = self._Characters[floorId]
    if characters then
        characters[character:GetUid()] = nil
        if not next(characters) then
            self._Characters[floorId] = nil
        end
    end
end

---@param character XSkyTowerChar
---@return boolean 是否有尚未完成的模型请求
function XSkyTowerNpcLoader:IsCharacterLoading(character)
    local state = self._CharacterStates[character]
    return state ~= nil and state.Request ~= nil
end

---按出生点、当前摄像机及像素扩展范围判断角色是否可见。
---@param character XSkyTowerChar
---@return boolean
function XSkyTowerNpcLoader:IsCharacterVisible(character)
    if self._Released or not character:CanShowModel() then
        return false
    end
    local cameraModel = self._OwnControl:GetCameraModel()
    local camera = cameraModel and cameraModel.Camera
    if XTool.UObjIsNil(camera) or camera.pixelWidth <= 0 or camera.pixelHeight <= 0 then
        return false
    end
    local marginX, marginY = self._VisibleRange / camera.pixelWidth, self._VisibleRange / camera.pixelHeight
    return self:_IsCharacterInView(character, camera, -marginX, 1 + marginX, -marginY, 1 + marginY)
end

---@param character XSkyTowerChar
---@param camera UnityEngine.Camera
---@param minX number 视口左边界
---@param maxX number 视口右边界
---@param minY number 视口下边界
---@param maxY number 视口上边界
---@return boolean
function XSkyTowerNpcLoader:_IsCharacterInView(character, camera, minX, maxX, minY, maxY)
    local transform = self:_GetCharacterVisibilityTransform(character)
    if XTool.UObjIsNil(transform) then
        return false
    end
    return CS.XUiHelper.IsInView(camera, transform, minX, maxX, minY, maxY)
end

---标记出生点变化，下次使用可见性检测挂点时更新位置。
---@param character XSkyTowerChar
function XSkyTowerNpcLoader:InvalidateCharacterPosition(character)
    local state = self._CharacterStates[character]
    if state then
        state.VisibilityPositionDirty = true
    end
end

---显隐始终使用出生点：优先使用场景挂点，否则按出生坐标创建并复用定位节点。
---@param character XSkyTowerChar
---@return UnityEngine.Transform|nil
function XSkyTowerNpcLoader:_GetCharacterVisibilityTransform(character)
    local state = self._CharacterStates[character]
    if self._Released or not state or character:IsReleased() then
        return nil
    end
    local transform = character:GetVisibilityTransform()
    if not XTool.UObjIsNil(transform) then
        return transform
    end
    local root = character._Root
    if XTool.UObjIsNil(root) then
        return nil
    end
    transform = state.VisibilityTransform
    if XTool.UObjIsNil(transform) or state.VisibilityPositionDirty then
        local x, y, z = character:GetVisibilityPosition()
        if x == nil or self._Released or self._CharacterStates[character] ~= state
                or character:IsReleased() or XTool.UObjIsNil(root) then
            return nil
        end
        if XTool.UObjIsNil(transform) then
            -- 定位节点属于逻辑角色，与可跨角色复用、销毁的模型分开。
            local obj = CS.UnityEngine.GameObject("NpcVisibility")
            transform = obj.transform
            state.VisibilityTransform = transform
            obj:SetActiveEx(false)
            transform:SetParent(root, false)
        end
        -- 仅首次使用或出生点变化后同步；模型移动、回池均不更新检测节点。
        transform:SetPosition(x, y, z)
        state.VisibilityPositionDirty = false
    end
    return transform
end

---更新离屏计时，触发回池或重新申请模型。
---@param character XSkyTowerChar
---@param camera UnityEngine.Camera
---@param minX number 视口左边界
---@param maxX number 视口右边界
---@param minY number 视口下边界
---@param maxY number 视口上边界
---@param now number 当前运行时间，毫秒
function XSkyTowerNpcLoader:_UpdateCharacterVisibility(character, camera, minX, maxX, minY, maxY, now)
    local state = self._CharacterStates[character]
    if not state or character:IsReleased() or not state.NeedsModel then
        return
    end
    if state.Entry and XTool.UObjIsNil(state.Entry.GameObject) then
        self:ReleaseCharacterModel(character, true)
    end
    local visible = character:CanShowModel() and self:_IsCharacterInView(character, camera, minX, maxX, minY, maxY)
    if visible then
        state.InvisibleSince = nil
    else
        state.InvisibleSince = state.InvisibleSince or now
        -- 离屏后取消尚未完成的请求，保留业务回调，重新可见时再加载。
        if state.Request then
            self:_CancelCharacterRequest(state)
        end
        if now - state.InvisibleSince >= self._MoveToPoolTime and state.Entry then
            self:ReleaseCharacterModel(character)
        end
    end
    if self._CharacterStates[character] == state and not character:IsReleased()
            and not state.Entry and not state.Request and visible and now >= (state.RetryLoadTime or 0) then
        self:LoadCharacter(character)
    end
end

---角色只提出模型需求；可见性门控、请求取消与重试统一由加载器负责。
---@param character XSkyTowerChar
---@param onLoad fun() 模型绑定完成后的业务回调
function XSkyTowerNpcLoader:LoadCharacter(character, onLoad)
    local state = self._CharacterStates[character]
    if self._Released or not state or character:IsReleased() or not character:CheckBeforeLoad() then
        return
    end
    state.NeedsModel = true
    if state.Entry and XTool.UObjIsNil(state.Entry.GameObject) then
        self:ReleaseCharacterModel(character, true)
    end
    if onLoad then
        state.Callbacks = state.Callbacks or {}
        state.Callbacks[#state.Callbacks + 1] = onLoad
    end
    if state.Entry then
        self:_CompleteCharacterLoad(character, state, state.Entry)
        return
    end
    if state.Request then
        return
    end
    -- 首次加载和带完成回调的请求也检查可见性，回调留到实际绑定模型后执行。
    if not self:IsCharacterVisible(character) then
        return
    end
    state.RequestVersion = state.RequestVersion + 1
    local version = state.RequestVersion
    state.Request = self:LoadAsync(character:GetNpcId(), character:GetAssetPath(), function(entry)
        self:_OnCharacterLoaded(character, state, version, entry)
    end)
end

---校验请求版本，绑定模型；失效请求收到的模型归还对象池。
---@param character XSkyTowerChar
---@param state XSkyTowerNpcCharacterState 发起请求时的角色状态
---@param version number 请求版本号
---@param entry XSkyTowerNpcModelEntry|nil 加载失败时为空
function XSkyTowerNpcLoader:_OnCharacterLoaded(character, state, version, entry)
    if self._Released or self._CharacterStates[character] ~= state or state.RequestVersion ~= version or character:IsReleased() then
        self:AddToPool(entry)
        return
    end
    state.Request = nil
    if not entry then
        state.RetryLoadTime = CS.UnityEngine.Time.realtimeSinceStartup * XScheduleManager.SECOND + 1000
        XLog.Error("skyTower load resource error: asset path = " .. character:GetAssetPath())
        return
    end
    if not character:CheckAfterLoad() then
        self:AddToPool(entry)
        character:Release()
        return
    end
    if not self:IsCharacterVisible(character) then
        self:AddToPool(entry)
        return
    end
    state.Entry = entry
    entry.Owner = character
    state.Binding = true
    local ok, err = pcall(self._BindCharacterModel, self, character, entry)
    state.Binding = false
    if not ok then
        -- 失败时必须同时清除角色绑定；仅回池会让角色继续引用已交给别人的模型。
        if self._CharacterStates[character] == state and state.Entry == entry then
            self:_ReleaseCharacterEntry(character, state, true)
            state.RetryLoadTime = CS.UnityEngine.Time.realtimeSinceStartup * XScheduleManager.SECOND + 1000
        end
        XLog.Error("skyTower character bind error: " .. tostring(err))
        return
    end
    -- PlayBehaviour 可能同步退场，完成回调前重新检查条目归属。
    self:_CompleteCharacterLoad(character, state, entry)
end

---模型绑定完成后执行业务回调，并检查回调是否触发角色退场。
---@param character XSkyTowerChar
---@param state XSkyTowerNpcCharacterState 角色加载状态
---@param entry XSkyTowerNpcModelEntry 当前绑定的模型条目
function XSkyTowerNpcLoader:_CompleteCharacterLoad(character, state, entry)
    if state.Binding or self._CharacterStates[character] ~= state or state.Entry ~= entry or character:IsReleased() then
        return
    end
    local callbacks = state.Callbacks
    state.Callbacks = nil
    for _, callback in ipairs(callbacks or table.empty) do
        local ok, err = pcall(callback)
        if not ok then
            XLog.Error("skyTower character born callback error: " .. tostring(err))
        end
        if self._CharacterStates[character] ~= state or state.Entry ~= entry or character:IsReleased() then
            break
        end
    end
end

---按需加载动画控制器，资源引用随模型条目一起保留。
---@param character XSkyTowerChar
---@param entry XSkyTowerNpcModelEntry
function XSkyTowerNpcLoader:_LoadCharacterController(character, entry)
    local path = character:GetControllerPath()
    if string.IsNilOrEmpty(path) or entry.CtrlPath then
        return
    end
    local controller = self._AssetLoader:Load(path)
    if not controller then
        error(string.format("%s:角色状态机加载失败, 路径: %s", character:GetCharTypeDesc(), path))
    end
    entry.CtrlPath = path
    entry.Controller = controller
end

---取消当前请求并推进版本号，使晚到回调失效。
---@param state XSkyTowerNpcCharacterState 角色加载状态
function XSkyTowerNpcLoader:_CancelCharacterRequest(state)
    state.RequestVersion = state.RequestVersion + 1
    self:CancelLoad(state.Request)
    state.Request = nil
end

---取消角色的加载请求，并将其持有模型归还对象池。
---@param character XSkyTowerChar
---@param skipBusinessCallback boolean 是否跳过角色入池后的业务回调
function XSkyTowerNpcLoader:ReleaseCharacterModel(character, skipBusinessCallback)
    local state = self._CharacterStates[character]
    if not state then
        return
    end
    self:_CancelCharacterRequest(state)
    self:_ReleaseCharacterEntry(character, state, skipBusinessCallback)
end

---解绑角色表现并回收模型；解绑失败的模型直接进入销毁流程。
---@param character XSkyTowerChar
---@param state XSkyTowerNpcCharacterState 角色加载状态
---@param skipBusinessCallback boolean 是否跳过角色入池后的业务回调
function XSkyTowerNpcLoader:_ReleaseCharacterEntry(character, state, skipBusinessCallback)
    local entry = state.Entry
    if not entry then
        return
    end
    state.Entry = nil
    local ok, err = pcall(character.UnbindModel, character, entry)
    entry.Owner = nil
    if ok then
        self:AddToPool(entry)
    else
        -- 解绑失败的实例不能再复用，清除角色引用后销毁，继续处理其他角色。
        character:ClearModelReferences(entry)
        entry.AvailableFrame = CS.UnityEngine.Time.frameCount + 1
        self:_DestroyEntry(entry)
        XLog.Error("skyTower character unbind error: " .. tostring(err))
    end
    if not skipBusinessCallback and not self._Released and not character:IsReleased() then
        character:OnModelPooled()
    end
end

---按需创建共用的隐藏模型池根节点。
---@return UnityEngine.Transform|nil 场景不可用或 Loader 已释放时为空
function XSkyTowerNpcLoader:GetPoolRoot()
    if self._Released then
        return nil
    end
    if XTool.UObjIsNil(self._PoolRoot) then
        local scene = XMVCA.XSkyTower:GetSceneObj()
        if not scene or XTool.UObjIsNil(scene.Transform) then
            return nil
        end
        local obj = CS.UnityEngine.GameObject("NpcPool")
        obj:SetActiveEx(false)
        obj.transform:SetParent(scene.Transform, false)
        self._PoolRoot = obj.transform
    end
    return self._PoolRoot
end

---获取Npc
---1、从池子里拿
---2、从卸载队列里拿
---3、分帧加载
---@param npcId number NPC配置Id
---@param assetPath string 模型资源路径
---@param onLoad fun(entry: XSkyTowerNpcModelEntry|nil) 交付回调，加载失败时参数为空
---@return XSkyTowerNpcLoadRequest|nil 可用于取消的请求，Loader 已释放时为空
function XSkyTowerNpcLoader:LoadAsync(npcId, assetPath, onLoad)
    if self._Released then
        return nil
    end
    ---@type XSkyTowerNpcLoadRequest
    local request = { NpcId = npcId, ResPath = assetPath, OnLoad = onLoad }
    self._LoadQueue[#self._LoadQueue + 1] = request
    -- 池命中也在帧调度中交付，调用方可以先保存请求用于取消。
    return request
end

---取消请求并释放已返回的预制体引用；晚到资源由加载回调处理。
---@param request XSkyTowerNpcLoadRequest|nil
function XSkyTowerNpcLoader:CancelLoad(request)
    if not request or request.Cancelled or request.Completed then
        return
    end
    request.Cancelled = true
    request.OnLoad = nil
    if request.Asset then
        request.Asset = nil
        self:_UnloadNextFrame(request.ResPath)
    end
end

---条目同时持有模型及其资源引用，回池时不重复加载或卸载控制器。
---@param entry XSkyTowerNpcModelEntry|nil 待回收的模型条目
function XSkyTowerNpcLoader:AddToPool(entry)
    if not entry or entry.State == self._NpcModelState.Pool or entry.State == self._NpcModelState.DestroyQueued
            or entry.State == self._NpcModelState.DestroyPending or entry.State == self._NpcModelState.Destroyed then
        return
    end
    entry.AvailableFrame = CS.UnityEngine.Time.frameCount + 1
    if self._Released or XTool.UObjIsNil(entry.GameObject) then
        self:_DestroyEntry(entry)
        return
    end
    local root = self:GetPoolRoot()
    if XTool.UObjIsNil(root) then
        self:_DestroyEntry(entry)
        return
    end
    entry.GameObject:SetActiveEx(false)
    entry.GameObject.transform:SetParent(root, false)
    entry.State = self._NpcModelState.Pool
    entry.PoolTime = CS.UnityEngine.Time.realtimeSinceStartup * XScheduleManager.SECOND
    -- 行为树节点可能在自身回调内退场，本帧不把同一模型交给另一个角色。
    local list = self._Pool[entry.NpcId]
    if not list then
        list = {}
        self._Pool[entry.NpcId] = list
    end
    list[#list + 1] = entry
end

---将池内超时或模型已失效的条目移入销毁队列。
---@param now number 当前运行时间，毫秒
function XSkyTowerNpcLoader:_MoveExpiredModels(now)
    for npcId, list in pairs(self._Pool) do
        for i = #list, 1, -1 do
            local entry = list[i]
            if now - entry.PoolTime >= self._DestoryNpcTime or XTool.UObjIsNil(entry.GameObject) then
                table.remove(list, i)
                entry.State = self._NpcModelState.DestroyQueued
                self._DestoryQueue[#self._DestoryQueue + 1] = entry
            end
        end
        if #list == 0 then
            self._Pool[npcId] = nil
        end
    end
end

---从指定列表取出可复用的匹配条目，复用前清理旧角色绑定。
---@param list XSkyTowerNpcModelEntry[]|nil 模型条目列表
---@param npcId number NPC配置Id
---@param assetPath string 模型资源路径
---@return XSkyTowerNpcModelEntry|nil entry 可复用的模型条目
---@return boolean pending 是否存在匹配但尚未到安全复用帧的条目
function XSkyTowerNpcLoader:_TakeFromList(list, npcId, assetPath)
    if not list then
        return nil, false
    end
    local pending = false
    local frame = CS.UnityEngine.Time.frameCount
    for i = #list, 1, -1 do
        local entry = list[i]
        if entry.NpcId == npcId and entry.ResPath == assetPath and not XTool.UObjIsNil(entry.GameObject) then
            if frame >= entry.AvailableFrame then
                table.remove(list, i)
                if self:_BeforeReuse(entry) then
                    entry.State = self._NpcModelState.Active
                    return entry, false
                end
                -- 解绑失败的模型不能交给新角色，销毁后继续寻找可用实例。
                self:_DestroyEntry(entry)
            else
                pending = true
            end
        end
    end
    return nil, pending
end

---按对象池、销毁队列的顺序取模型，避免重复加载。
---@param npcId number NPC配置Id
---@param assetPath string 模型资源路径
---@return XSkyTowerNpcModelEntry|nil entry 可复用的模型条目
---@return boolean pending 是否仍有匹配条目需要等待安全复用帧
function XSkyTowerNpcLoader:_TakeModel(npcId, assetPath)
    local list = self._Pool[npcId]
    local entry, pending = self:_TakeFromList(list, npcId, assetPath)
    if list and #list == 0 then
        self._Pool[npcId] = nil
    end
    if entry then
        return entry, false
    end
    local queuedEntry, queuedPending = self:_TakeFromList(self._DestoryQueue, npcId, assetPath)
    return queuedEntry, pending or queuedPending
end

---发起异步资源加载，完成后仅标记就绪，由帧队列负责实例化。
---@param request XSkyTowerNpcLoadRequest
function XSkyTowerNpcLoader:_StartLoad(request)
    request.Loading = true
    self._AssetLoader:LoadAsync(request.ResPath, function(asset)
        request.Loading = false
        if self._Released or request.Cancelled or request.Completed then
            if asset then
                self:_UnloadNextFrame(request.ResPath)
            end
            return
        end
        -- 资源完成只入就绪状态，实例化和角色初始化仍受每帧数量限制。
        request.Asset = asset
        request.Ready = true
    end)
end

---在隐藏根节点下实例化模型，将请求的资源引用转交给模型条目。
---@param request XSkyTowerNpcLoadRequest 资源加载已完成的请求
---@return XSkyTowerNpcModelEntry|nil 实例化失败时为空
function XSkyTowerNpcLoader:_CreateModel(request)
    local asset = request.Asset
    request.Asset = nil
    if not asset then
        return nil
    end
    local root = self:GetPoolRoot()
    if XTool.UObjIsNil(root) then
        self:_UnloadNextFrame(request.ResPath)
        return nil
    end
    local obj = XUiHelper.Instantiate(asset, root)
    if XTool.UObjIsNil(obj) then
        self:_UnloadNextFrame(request.ResPath)
        return nil
    end
    obj:SetActiveEx(false)
    return { NpcId = request.NpcId, GameObject = obj, ResPath = request.ResPath, State = self._NpcModelState.Active }
end

---完成请求并交付模型；回调异常或缺失时回收未使用的模型。
---@param request XSkyTowerNpcLoadRequest
---@param entry XSkyTowerNpcModelEntry|nil 加载失败时为空
function XSkyTowerNpcLoader:_Deliver(request, entry)
    request.Completed = true
    local onLoad = request.OnLoad
    request.OnLoad = nil
    if onLoad then
        local ok, err = pcall(onLoad, entry)
        if not ok then
            XLog.Error("skyTower character load callback error: " .. tostring(err))
            if entry and entry.State == self._NpcModelState.Active then
                self:AddToPool(entry)
            end
        end
    elseif entry then
        self:AddToPool(entry)
    end
end

---入场房间初始化结束后启动已通过可见性检查的首批请求，本批加载和实例化不限数量。
---只标记当前已入队的请求，后续进入视野、新增角色及回池重载仍使用分帧预算。
function XSkyTowerNpcLoader:StartInitialLoad()
    if self._Released or self._InitialLoadStarted then
        return
    end
    self._InitialLoadStarted = true
    for _, request in ipairs(self._LoadQueue) do
        request.IsInitialLoad = true
    end
    self:_ProcessLoadQueue()
end

---首批入场请求不限数量，其他请求按每帧预算处理，同时移除已完成或取消的请求。
function XSkyTowerNpcLoader:_ProcessLoadQueue()
    local queue = self._LoadQueue
    local count = #queue
    local writeIndex = 1
    local started, delivered = 0, 0
    for i = 1, count do
        local request = queue[i]
        if not request.Cancelled and (request.IsInitialLoad or delivered < self._LoadNpcFrame) then
            local entry, pending = self:_TakeModel(request.NpcId, request.ResPath)
            if entry then
                if request.Asset then
                    request.Asset = nil
                    self:_UnloadNextFrame(request.ResPath)
                end
                if not request.IsInitialLoad then
                    delivered = delivered + 1
                end
                self:_Deliver(request, entry)
            elseif request.Ready and not pending then
                if not request.IsInitialLoad then
                    delivered = delivered + 1
                end
                self:_Deliver(request, self:_CreateModel(request))
            elseif not request.Ready and not request.Loading and not pending and (request.IsInitialLoad or started < self._LoadNpcFrame) then
                if not request.IsInitialLoad then
                    started = started + 1
                end
                self:_StartLoad(request)
            end
        end
        if self._Released then
            return
        end
        if not request.Cancelled and not request.Completed then
            queue[writeIndex] = request
            writeIndex = writeIndex + 1
        end
    end
    -- 回调中可能追加新请求，保留它们供下一帧处理。
    local lastIndex = #queue
    for i = count + 1, lastIndex do
        queue[writeIndex] = queue[i]
        writeIndex = writeIndex + 1
    end
    for i = lastIndex, writeIndex, -1 do
        queue[i] = nil
    end
end

---按每帧预算销毁已到安全处理帧的模型条目。
function XSkyTowerNpcLoader:_ProcessDestoryQueue()
    local count = 0
    local frame = CS.UnityEngine.Time.frameCount
    for i = #self._DestoryQueue, 1, -1 do
        local entry = self._DestoryQueue[i]
        if frame >= entry.AvailableFrame then
            table.remove(self._DestoryQueue, i)
            self:_DestroyEntry(entry)
            count = count + 1
            if count >= self._DestoryNpcFrame then
                return
            end
        end
    end
end

---清理旧角色绑定、销毁模型并延后释放资源；必要时推迟到下一帧。
---@param entry XSkyTowerNpcModelEntry
function XSkyTowerNpcLoader:_DestroyEntry(entry)
    if entry.State == self._NpcModelState.Destroyed or entry.State == self._NpcModelState.DestroyPending then
        return
    end
    if (entry.RecycleAgent or entry.RecycleTree) and CS.UnityEngine.Time.frameCount < entry.AvailableFrame then
        entry.State = self._NpcModelState.DestroyPending
        XScheduleManager.ScheduleNextFrame(function()
            entry.State = self._NpcModelState.DestroyQueued
            self:_DestroyEntry(entry)
        end)
        return
    end
    entry.State = self._NpcModelState.Destroyed
    self:_BeforeReuse(entry)
    local ok, err = pcall(XSkyTowerChar.ReleaseModelAgent, XSkyTowerChar, entry)
    if not ok then
        XLog.Error("skyTower character destroy cleanup error: " .. tostring(err))
    end
    local obj = entry.GameObject
    entry.GameObject = nil
    entry.Layers = nil
    entry.Input = nil
    entry.InputInitialized = nil
    entry.ClickLayerApplied = nil
    entry.ClickHandler = nil
    if not XTool.UObjIsNil(obj) then
        local animator = obj:GetComponent(typeof(CS.UnityEngine.Animator))
        if not XTool.UObjIsNil(animator) then
            animator.runtimeAnimatorController = nil
        end
        XUiHelper.Destroy(obj)
    end
    local resPath, ctrlPath = entry.ResPath, entry.CtrlPath
    entry.ResPath = nil
    entry.CtrlPath = nil
    entry.Controller = nil
    self:_UnloadNextFrame(resPath, ctrlPath)
end

---执行一次性的旧代理、行为树清理，供模型复用和销毁共用。
---@param entry XSkyTowerNpcModelEntry
---@return boolean 清理是否成功
function XSkyTowerNpcLoader:_BeforeReuse(entry)
    local tree = entry.RecycleTree
    local ok, err = pcall(XSkyTowerChar.ResetPooledModel, XSkyTowerChar, entry)
    if not ok then
        XLog.Error("skyTower character recycle error: " .. tostring(err))
    end
    if tree then
        self._RetiredBehaviorTrees[tree] = nil
        self:_ClearBehaviorTreeReferences(tree)
    end
    return ok
end

---下一帧释放模型和动画控制器的资源引用。
---@param resPath string|nil 模型资源路径
---@param ctrlPath string|nil 动画控制器资源路径
function XSkyTowerNpcLoader:_UnloadNextFrame(resPath, ctrlPath)
    local loader = self._AssetLoader
    XScheduleManager.ScheduleNextFrame(function()
        -- 销毁完成后再释放引用，也避免在 C# 加载回调中修改其回调列表。
        if not XTool.UObjIsNil(loader) then
            if not string.IsNilOrEmpty(ctrlPath) then
                loader:Unload(ctrlPath)
            end
            if not string.IsNilOrEmpty(resPath) then
                loader:Unload(resPath)
            end
        end
    end)
end

-- DisableBehaviorTree 只回收运行状态，Lua 节点与 C# 代理的双向引用需另行断开。
function XSkyTowerNpcLoader:_ClearBehaviorTreeReferences(tree)
    local nodes = tree.AllNodes
    if not nodes then
        return
    end
    for i = 0, nodes.Count - 1 do
        local node = nodes[i]
        local proxy = node.Proxy
        if node.NodeInfo.IsLua and proxy then
            local luaNode = proxy.LuaNodeProxy
            if luaNode then
                luaNode.Agent = nil
                luaNode.Proxy = nil
                luaNode.AgentProxy = nil
                luaNode.NodeProxy = nil
                luaNode.Node = nil
                luaNode.BehaviorTree = nil
                luaNode.Fields = nil
                proxy.LuaNodeProxy = nil
            end
        end
    end
end

---@param character XSkyTowerChar
function XSkyTowerNpcLoader:_BindCharacterModel(character, entry)
    self:_LoadCharacterController(character, entry)
    character:BindModel(entry)
end

return XSkyTowerNpcLoader

---模型实例及其资源、绑定信息，可在不同逻辑角色之间复用。
---@class XSkyTowerNpcModelEntry
---@field NpcId number NPC配置Id，对象池分桶键
---@field GameObject UnityEngine.GameObject|nil 模型实例，销毁时清空
---@field ResPath string|nil 模型资源路径，资源释放后清空
---@field State number 模型生命周期状态，使用 XSkyTowerAgency.NpcModelState
---@field Owner XSkyTowerChar|nil 当前持有模型的逻辑角色
---@field CtrlPath string|nil 动画控制器资源路径
---@field Controller UnityEngine.RuntimeAnimatorController|nil 动画控制器资源
---@field PoolTime number|nil 入池时的运行时间，毫秒
---@field AvailableFrame number|nil 最早可安全复用或销毁的帧号
---@field Initialized boolean|nil 是否完成过模型组件初始化
---@field Layers table<UnityEngine.GameObject, number>|nil 修改点击层级前的节点及原始Layer，避免每个节点创建一张表
---@field Input XGoInputHandler|nil 模型持有的点击组件，回池时保留，销毁时清空
---@field InputInitialized boolean|nil 是否检查过点击组件，无组件的模型也不重复查询
---@field ClickLayerApplied boolean|nil 是否已切到NPC点击层级，仅类型切换时修改层级
---@field ClickHandler fun(...: any) 模型点击回调，转发给当前 Owner
---@field AgentProxy BehaviorTree.XAgentLuaProxy|nil 模型持有的代理，销毁时断开 Lua 桥接
---@field BehaviorTree BehaviorTree.XBehaviorTree|nil 当前行为树，模型被外部销毁后仍可清理
---@field RecycleAgent BehaviorTree.XAgent|nil 待清理的旧行为树代理
---@field RecycleTree BehaviorTree.XBehaviorTree|nil 待回收的旧行为树

---一次模型获取请求，资源加载完成后仍需等待帧队列交付。
---@class XSkyTowerNpcLoadRequest
---@field NpcId number 目标NPC配置Id
---@field ResPath string 模型资源路径
---@field OnLoad fun(entry: XSkyTowerNpcModelEntry|nil) 交付回调，失败时参数为空
---@field Asset UnityEngine.GameObject|nil 已加载且尚未转交给模型条目的预制体
---@field Loading boolean|nil 是否正在异步加载资源
---@field Ready boolean|nil 资源加载回调是否已完成，失败时也会置为true
---@field IsInitialLoad boolean|nil 入场首批请求，发起加载和交付模型均不占分帧预算
---@field Cancelled boolean|nil 请求是否已取消
---@field Completed boolean|nil 请求是否已交付完成

---单个逻辑角色的加载、可见性和模型持有状态，登记时创建，注销时移除。
---@class XSkyTowerNpcCharacterState
---@field RequestVersion number 加载请求版本号，用于使旧回调失效
---@field Request XSkyTowerNpcLoadRequest|nil 当前尚未完成的模型请求
---@field Callbacks table<number, fun()>|nil 等待模型绑定完成的业务回调
---@field Entry XSkyTowerNpcModelEntry|nil 当前持有的模型条目，入池后清空
---@field NeedsModel boolean|nil 是否已请求模型，需要持续检查可见性
---@field Binding boolean|nil 是否正在绑定模型，避免提前执行完成回调
---@field InvisibleSince number|nil 本次连续不可见的起始时间，毫秒
---@field RetryLoadTime number|nil 允许重试加载的最早运行时间，毫秒
---@field VisibilityTransform UnityEngine.Transform|nil 按出生坐标创建的独立检测挂点，不随模型回池
---@field VisibilityPositionDirty boolean|nil 出生点变更后，检测挂点的位置是否需要更新
