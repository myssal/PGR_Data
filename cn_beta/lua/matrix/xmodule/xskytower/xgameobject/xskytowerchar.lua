
local XSkyTowerIScene = require("XModule/XSkyTower/XGameObject/XSkyTowerIScene")

---@class XSkyTowerChar : XSkyTowerIScene
---@field _Id
---@field _Animator UnityEngine.Animator
---@field _Input XGoInputHandler
---@field _BubbleOffset UnityEngine.Vector3 气泡偏移
---@field _Agent BehaviorTree.XAgent
---@field _EffectLoader XUiLoadPrefab
---@field _IsShowDelayBubble boolean
---@field _IsDoLoadBehaviour boolean
---@field _MoveSpeed number 移动速度
---@field _MoveAgent XMoveAgent
---@field _FloorId number 所在楼层
---@field _NpcLoader XSkyTowerNpcLoader
---@field _ModelEntry XSkyTowerNpcModelEntry 当前持有的模型及资源引用
local XSkyTowerChar = XClass(XSkyTowerIScene, "XSkyTowerChar")

---@param root UnityEngine.Transform 父节点
---@param id number 对象Id
---@param floorId number 所在楼层，由创建者（房间）传入
function XSkyTowerChar:OnInit(root, id, floorId)
    self._FloorId = floorId or 0
    XSkyTowerIScene.OnInit(self, root, id)
    self._Id = id
    self._BubbleOffset = XMVCA.XSkyTower:StrPos2Vector3(self._Model:GetClientConfigValue("CharacterProperty", 2))
    self:InitData()
    self._NpcLoader = self._OwnControl:GetNpcLoader()
    self._NpcLoader:RegisterCharacter(self)
end

function XSkyTowerChar:Init()
    self._MoveSpeed = tonumber(self._Model:GetClientConfigValue("CharacterProperty", 1))
    self._BubbleDuration = self._OwnControl:GetBubbleProperty()
end

function XSkyTowerChar:InitData()
    
end

function XSkyTowerChar:Born(bornCb)
    if self:IsReleased() then
        return
    end
    if self:Exist() then
        self:Show()
        --Show会播放行为树，可能触发角色退场，所以需要再判断一次Exist
        if bornCb and self:Exist() then
            bornCb()
        end
        return
    end
    self._Hidden = false
    self:Load(bornCb)
end

---加载资源
---@param onLoadCb function 加载成功回调
function XSkyTowerChar:Load(onLoadCb)
    self._NpcLoader:LoadCharacter(self, onLoadCb)
end

function XSkyTowerChar:IsLoading()
    return self._NpcLoader ~= nil and self._NpcLoader:IsCharacterLoading(self)
end

---@param entry XSkyTowerNpcModelEntry
function XSkyTowerChar:BindModel(entry)
    self._ModelVersion = (self._ModelVersion or 0) + 1
    self._ModelEntry = entry
    self._GameObject = entry.GameObject
    self._Transform = entry.GameObject.transform
    self._ResPath = entry.ResPath
    self:ResetTransform()
    self._GameObject.name = self:GetObjName()
    self:OnLoadSuccess()
    if self._ModelEntry ~= entry or self:IsReleased() then
        return
    end
    if self:CanShowModel() then
        self._GameObject:SetActiveEx(true)
        if not XTool.UObjIsNil(self._Animator) then
            local positionX, positionY, positionZ = self._Transform:GetPosition()
            local rotationX, rotationY, rotationZ = self._Transform:GetLocalRotation()
            local scaleX, scaleY, scaleZ = self._Transform:GetLocalScale()
            self._Animator:Rebind()
            -- Rebind 不改变父节点，恢复本次业务初始化的站位、本地旋转和缩放。
            self._Transform:SetPosition(positionX, positionY, positionZ)
            self._Transform:SetLocalRotation(rotationX, rotationY, rotationZ)
            self._Transform:SetLocalScale(scaleX, scaleY, scaleZ)
        end
        self:PlayBehaviour()
    end
end

function XSkyTowerChar:CheckAfterLoad()
    if XTool.UObjIsNil(self._Root) then
        return false
    end
    return true
end

function XSkyTowerChar:Dispose()
    self:Release()
end

function XSkyTowerChar:DisposeImmediately()
    self:Release()
end

function XSkyTowerChar:OnLoadSuccess()
    local entry = self._ModelEntry
    --动画
    self._Animator = self._GameObject:GetComponent(typeof(CS.UnityEngine.Animator))
    if not self._Model or not self:CheckAfterLoad() then
        self:Release()
        return
    end
    -- 资源由共用加载器持有，角色只负责绑定动画组件。
    self._ActionDurationCache = nil
    if not XTool.UObjIsNil(self._Animator) then
        if entry.Controller then
            self._Animator.runtimeAnimatorController = entry.Controller
        end
        self._Animator.enabled = true
        self._Animator.applyRootMotion = false
        self._Animator.cullingMode = CS.UnityEngine.AnimatorCullingMode.CullUpdateTransforms
    end
    -- 回池时旧特效组件会被销毁，不重新获取同帧仍待销毁的组件。
    if not entry.Initialized then
        self._EffectLoader = self._GameObject:GetComponent(typeof(CS.XUiLoadPrefab))
    end
    --行为树代理
    self._Agent = self._GameObject:GetComponent(typeof(CS.BehaviorTree.XAgent))
    if not self._Agent then
        self._Agent = self._GameObject:AddComponent(typeof(CS.BehaviorTree.XAgent))
    end
    if not self._Agent.Proxy or self._Agent.ProxyType ~= "SkyTowerChar" then
        self._Agent.ProxyType = "SkyTowerChar"
        self._Agent:InitProxy()
    end
    entry.AgentProxy = self._Agent.Proxy
    self._Agent.enabled = true
    self._Agent.Proxy.LuaAgentProxy:SetRole(self)
    self:InitModelInput(entry)
    entry.Initialized = true
    self:InitCharTransform()
    if XTool.UObjIsNil(self._MoveAgent) then
        self:TryAddNavMeshAgent(true)
    end
end

---点击组件和原始层级随模型复用，只有点击类型变化时才切换层级。
---@param entry XSkyTowerNpcModelEntry
function XSkyTowerChar:InitModelInput(entry)
    local needClick = self:IsNeedClick()
    local input = entry.Input
    if not entry.InputInitialized or (input and XTool.UObjIsNil(input)) or (needClick and not input) then
        input = self._GameObject:GetComponent(typeof(CS.XGoInputHandler))
        if needClick and XTool.UObjIsNil(input) then
            input = self._GameObject:AddComponent(typeof(CS.XGoInputHandler))
        end
        if input ~= entry.Input then
            -- 组件被外部销毁、替换时，需要给新组件重新注册监听。
            entry.ClickHandler = nil
        end
        entry.Input = input
        entry.InputInitialized = true
    end
    self._Input = input
    if needClick then
        if not entry.Layers then
            entry.Layers = {}
            local transforms = self._GameObject:GetComponentsInChildren(typeof(CS.UnityEngine.Transform), true)
            for i = 0, transforms.Length - 1 do
                local obj = transforms[i].gameObject
                entry.Layers[obj] = obj.layer
            end
        end
        if not entry.ClickLayerApplied then
            self._GameObject:SetLayerRecursively(CS.UnityEngine.LayerMask.NameToLayer(LayerMaskName.Npc))
            entry.ClickLayerApplied = true
        end
        if not entry.ClickHandler then
            -- 每个模型只注册一次，只转发给当前持有者，不捕获旧角色。
            entry.ClickHandler = function(...)
                local owner = entry.Owner
                if owner and owner._ModelEntry == entry and not owner:IsReleased() and owner:Exist() and not owner:IsHide() and owner:IsNeedClick() then
                    owner:OnClick(...)
                end
            end
            self._Input:AddPointerClickListener(entry.ClickHandler)
        end
    elseif entry.ClickLayerApplied then
        for obj, layer in pairs(entry.Layers) do
            if not XTool.UObjIsNil(obj) then
                obj.layer = layer
            end
        end
        entry.ClickLayerApplied = false
    end
    if not XTool.UObjIsNil(self._Input) then
        self._Input.enabled = needClick
    end
end

function XSkyTowerChar:IsHideWhenStopBusiness()
    return false
end

function XSkyTowerChar:Release()
    if self:IsReleased() then
        return
    end
    self:OnRelease()
    if self._OwnControl then
        self._OwnControl:RemoveEntity(self)
    end
    self._OwnControl = nil
end

function XSkyTowerChar:OnRelease()
    if self._Released then
        return
    end
    self._Released = true
    self._NpcLoader:UnregisterCharacter(self)
    self:RemoveEvent()
end

function XSkyTowerChar:IsReleased()
    return self._Released or not self._OwnControl
end

---持续一段时间不可见，将角色模型加入对象池
function XSkyTowerChar:ReleaseToPool(skipBusinessCallback)
    self._NpcLoader:ReleaseCharacterModel(self, skipBusinessCallback)
end

---模型归还前只清理角色自身的表现绑定，不操作队列和对象池。
---@param entry XSkyTowerNpcModelEntry
function XSkyTowerChar:UnbindModel(entry)
    if self._ModelEntry ~= entry then
        return
    end
    local agent = self._Agent
    local tree = not XTool.UObjIsNil(agent) and agent.BTree or entry.BehaviorTree
    entry.BehaviorTree = nil
    -- 先保存清理信息，隐藏气泡等外部回调报错时，销毁路径仍能回收行为树。
    entry.RecycleAgent = agent
    entry.RecycleTree = tree
    if not XTool.UObjIsNil(agent) then
        -- 先暂停，避免当前 Dispose 节点退出前把节点代理回收。
        agent.enabled = false
        agent.BTree = nil
    end
    self:StopBubbleTimers()
    if self:Exist() then
        self:DoHideBubble()
        self:DoStopMove()
        self._GameObject:SetActiveEx(false)
    end
    if not XTool.UObjIsNil(self._MoveAgent) then
        self._MoveAgent.enabled = false
    end
    if not XTool.UObjIsNil(self._Animator) then
        self._Animator.enabled = false
    end
    if not XTool.UObjIsNil(self._Input) then
        self._Input.enabled = false
    end
    self:DoDestroyEffect()
    self:ClearModelReferences(entry)
end

-- 模型最终销毁时才释放 Agent 桥接；入池期间保留它供下次绑定使用。
function XSkyTowerChar:ReleaseModelAgent(entry)
    local proxy = entry.AgentProxy
    entry.AgentProxy = nil
    if proxy then
        local luaAgent = proxy.LuaAgentProxy
        if luaAgent then
            luaAgent:SetRole(nil)
            luaAgent.Agent = nil
            luaAgent.AgentProxy = nil
            proxy.LuaAgentProxy = nil
        end
        proxy.BTAgent = nil
    end
end

function XSkyTowerChar:ResetPooledModel(entry)
    local agent, tree = entry.RecycleAgent, entry.RecycleTree
    entry.RecycleAgent = nil
    entry.RecycleTree = nil
    if tree then
        CS.BehaviorTree.XBehaviorTreeManager.Instance:DisableBehaviorTree(tree)
    end
    if not XTool.UObjIsNil(agent) then
        agent:ClearVarDic()
        if agent.Proxy and agent.Proxy.LuaAgentProxy then
            agent.Proxy.LuaAgentProxy:SetRole(nil)
        end
    end
end

---只清理 Lua 绑定；组件解绑异常时也必须断开旧模型引用。
function XSkyTowerChar:ClearModelReferences(entry)
    if self._ModelEntry ~= entry then
        return
    end
    self._ModelVersion = (self._ModelVersion or 0) + 1
    self._ModelEntry = nil
    self._Animator = nil
    self._ActionDurationCache = nil
    self._Input = nil
    self._Agent = nil
    self._EffectLoader = nil
    self._Effect = nil
    self._EffectPath = nil
    self._EffectTransform = nil
    self._MoveAgent = nil
    self._GameObject = nil
    self._Transform = nil
    self._ResPath = nil
    self._IsShowDelayBubble = false
    self._IsDoLoadBehaviour = false
end

function XSkyTowerChar:OnModelPooled()
end

function XSkyTowerChar:Hide()
    self._Hidden = true
    XSkyTowerIScene.Hide(self)
    self:StopBubbleTimers()
    self:DoHideBubble()
    self._IsDoLoadBehaviour = false
end

function XSkyTowerChar:Show()
    if self:IsReleased() then
        return
    end
    self._Hidden = false
    if not self:Exist() then
        self:Load()
    elseif self:IsHide() and self:CanShowModel() then
        self:InitCharTransform()
        self._GameObject:SetActiveEx(true)
        self:PlayBehaviour()
    end
end

function XSkyTowerChar:IsHide()
    return not self:Exist() or not self._GameObject.activeInHierarchy
end

function XSkyTowerChar:IsHiddenForFocus()
    return false
end

function XSkyTowerChar:CanShowModel()
    if self:IsReleased() or self._Hidden or self:IsHiddenForFocus() then
        return false
    end
    local room = self:GetRoom()
    return room and room:Exist() and (not self:IsHideWhenStopBusiness() or room:IsInBusinessScene())
end

---返回固定出生挂点，不随模型移动或回池切换检测位置。
---@return UnityEngine.Transform|nil
function XSkyTowerChar:GetVisibilityTransform()
    return nil
end

---没有场景挂点时，由子类提供出生点世界坐标，加载器缓存为独立 Transform。
---@return number|nil x
---@return number|nil y
---@return number|nil z
function XSkyTowerChar:GetVisibilityPosition()
    return nil
end

function XSkyTowerChar:GetControllerPath()
    return self._Model:GetNpcControllerUrl(self:GetNpcId())
end

function XSkyTowerChar:GetAssetPath()
    return self._Model:GetNpcModelUrl(self:GetNpcId())
end

--Debug 输出, 不用于实际业务
function XSkyTowerChar:GetCharTypeDesc()
    return ""
end

function XSkyTowerChar:IsNeedClick()
    return false
end

function XSkyTowerChar:OnClick()
    XLog.Warning("未实现点击方法！")
end

function XSkyTowerChar:InitCharTransform()
end

function XSkyTowerChar:PlayBehaviour()
    XLog.Error("子类未实现该方法")
end

---切换行为树时保留旧树到下一帧，等当前节点退出后断开桥接引用。
---@param behaviorId string
function XSkyTowerChar:PlayBehaviorId(behaviorId)
    local agent = self._Agent
    if XTool.UObjIsNil(agent) then
        return
    end
    local oldTree = agent.BTree
    local entry = self._ModelEntry
    local isDebug = CS.XApplication.Debug
    local logUid, logCount, luaMemoryBefore
    if isDebug then
        local now = CS.UnityEngine.Time.realtimeSinceStartup
        local lastBehaviorId = self._BehaviorLogId
        local interval = self._BehaviorLogTime and now - self._BehaviorLogTime or -1
        logUid = self:GetUid()
        logCount = (self._BehaviorLogCount or 0) + 1
        -- 播放可能同步重入，只保存标量，并在调用前更新计数。
        self._BehaviorLogId = behaviorId
        self._BehaviorLogTime = now
        self._BehaviorLogCount = logCount
        XLog.Debug(string.format("[XSkyTowerChar:PlayBehaviorId][Begin] uid=%s char=%s id=%s floor=%s modelVersion=%s call=%d "
                .. "behavior=%s lastBehavior=%s sameId=%s interval=%.3fs frame=%d oldTreeExists=%s luaKB=%.1f",
            tostring(logUid), tostring(self:GetObjName()), tostring(self._Id), tostring(self._FloorId), tostring(self._ModelVersion), logCount,
            tostring(behaviorId), tostring(lastBehaviorId), tostring(lastBehaviorId == behaviorId), interval,
            CS.UnityEngine.Time.frameCount, tostring(oldTree ~= nil), collectgarbage("count")))
        -- 在入口日志之后采样，减少日志自身分配对本次增量的干扰，不主动触发 GC。
        luaMemoryBefore = collectgarbage("count")
    end
    local ok, err = pcall(XLuaBehaviorManager.PlayId, behaviorId, agent)
    if self._ModelEntry == entry and entry and not XTool.UObjIsNil(agent) then
        entry.BehaviorTree = agent.BTree
    end
    -- 同步退场的树由模型回收流程先 OnRecycle，再清理，不能提前清空节点。
    if oldTree and (not entry or entry.RecycleTree ~= oldTree)
            and (XTool.UObjIsNil(agent) or agent.BTree ~= oldTree) then
        self._NpcLoader:RetireBehaviorTree(oldTree)
    end
    if isDebug then
        local newTree = not XTool.UObjIsNil(agent) and agent.BTree or nil
        local luaMemoryAfter = collectgarbage("count")
        -- 入口 XLog.Debug 已包含 Lua 调用栈，结果只输出一行；播放后模型可能已解绑。
        CS.XLog.Debug(string.format("[XSkyTowerChar:PlayBehaviorId][End] uid=%s call=%d behavior=%s ok=%s "
                .. "treeChanged=%s newTreeExists=%s modelChanged=%s luaKB=%.1f deltaKB=%.1f",
            tostring(logUid), logCount, tostring(behaviorId), tostring(ok), tostring(oldTree ~= newTree),
            tostring(newTree ~= nil), tostring(self._ModelEntry ~= entry), luaMemoryAfter, luaMemoryAfter - luaMemoryBefore))
    end
    if not ok then
        error(err)
    end
end

function XSkyTowerChar:ChangeState(state)
end

--播放动画
function XSkyTowerChar:DoAction(actionId, needFadeCross, crossDuration)
    if not self:Exist() or XTool.UObjIsNil(self._Animator) then
        return
    end
    if needFadeCross then
        self._Animator:CrossFade(actionId, crossDuration, -1, 0)
    else
        self._Animator:Play(actionId, -1, 0)
    end
end

--根据下标播放动画
function XSkyTowerChar:DoActionIndex(index, needFadeCross, crossDuration)
    self:DoAction(self:GetActionId(index), needFadeCross, crossDuration)
end

function XSkyTowerChar:CheckPlayRepeat(index, isRequireRepeat)
    if not self:Exist() or XTool.UObjIsNil(self._Animator) then
        return false
    end
    if isRequireRepeat then
        return true
    end

    local stateInfo = self._Animator:GetCurrentAnimatorStateInfo(0)
    local nextInfo = self._Animator:GetNextAnimatorStateInfo(0)
    
    local actionId = self:GetActionId(index)
    
    local newHash = CS.UnityEngine.Animator.StringToHash(actionId)

    if newHash == stateInfo.shortNameHash 
            or nextInfo.shortNameHash == newHash then
        return false
    end
    return true
end

function XSkyTowerChar:GetActionId(index)
    XLog.Error("子类调用，但未实现该方法")
    return "Error"
end

function XSkyTowerChar:GetActionDuration(index)
    if not self:Exist() or XTool.UObjIsNil(self._Animator) then
        return 0
    end
    local actionId = self:GetActionId(index)
    if string.IsNilOrEmpty(actionId) then
        return 0
    end
    local cache = self._ActionDurationCache
    if not cache then
        local controller = self._Animator.runtimeAnimatorController
        if XTool.UObjIsNil(controller) then
            return 0
        end

        cache = {}
        local animationClips = controller.animationClips
        for i = 0, animationClips.Length - 1 do
            local clip = animationClips[i]
            if clip then
                local name = clip.name
                -- 同名动画保留第一个，保持原有查找行为
                if cache[name] == nil then
                    cache[name] = clip.length
                end
            end
        end
        self._ActionDurationCache = cache
    end

    return cache[actionId] or 0
end

--弹出聊天气泡
function XSkyTowerChar:DoRandomBubble()
    if XTool.UObjIsNil(self._GameObject) or self:IsHide() then
        return
    end
    local text = self:GetRandomBubbleText()
    if string.IsNilOrEmpty(text) then
        return
    end
    
    XEventManager.DispatchEvent(XEventId.EVENT_SKY_TOWER_SHOW_3D_DIALOG, self:GetBubbleKey(), text, nil, self._Transform, self._BubbleOffset)
end

function XSkyTowerChar:DoBubble(index)
    if XTool.UObjIsNil(self._GameObject) or self:IsHide() then
        return
    end
    local text = self:GetBubbleText(index)
    if string.IsNilOrEmpty(text) then
        return
    end
    XEventManager.DispatchEvent(XEventId.EVENT_SKY_TOWER_SHOW_3D_DIALOG, self:GetBubbleKey(), text, nil, self._Transform, self._BubbleOffset)
end

--- 延时弹出气泡
---@param delay number 毫秒
function XSkyTowerChar:DoRandomBubbleDelay(delay)
    if self:IsShowDelayBubble() or not self:Exist() or self:IsHide() then
        return
    end
    local version = self._ModelVersion
    self._IsShowDelayBubble = true
    self._BubbleTimer = XScheduleManager.ScheduleOnce(function()
        if self:IsReleased() or self._ModelVersion ~= version then
            return
        end
        self._BubbleTimer = nil
        self:DoRandomBubble()
        self._HideBubbleTimer = XScheduleManager.ScheduleOnce(function()
            if self:IsReleased() or self._ModelVersion ~= version then
                return
            end
            self._HideBubbleTimer = nil
            self:DoHideBubble()
            self._IsShowDelayBubble = false
        end, (self._BubbleDuration or 0) * XScheduleManager.SECOND)
    end, delay)
end

function XSkyTowerChar:StopBubbleTimers()
    if self._BubbleTimer then
        XScheduleManager.UnSchedule(self._BubbleTimer)
        self._BubbleTimer = nil
    end
    if self._HideBubbleTimer then
        XScheduleManager.UnSchedule(self._HideBubbleTimer)
        self._HideBubbleTimer = nil
    end
    self._IsShowDelayBubble = false
end

function XSkyTowerChar:IsShowDelayBubble()
    return self._IsShowDelayBubble
end

--隐藏气泡
function XSkyTowerChar:DoHideBubble()
    if XTool.UObjIsNil(self._GameObject) then
        return
    end
    
    XEventManager.DispatchEvent(XEventId.EVENT_SKY_TOWER_HIDE_3D_DIALOG, self:GetBubbleKey())
end

--获取随机聊天气泡
function XSkyTowerChar:GetRandomBubbleText()
    XLog.Error("子类调用，但未实现该方法")
    return "Error"
end

--通过下标获取冒泡
function XSkyTowerChar:GetBubbleText(index)
    XLog.Error("子类调用，但未实现该方法")
    return "Error"
end

--获取气泡Id
function XSkyTowerChar:GetBubbleKey()
    return self:GetUid()
end

--随机寻路
function XSkyTowerChar:DoFindRandomPoint()
    if not self:Exist() or XTool.UObjIsNil(self._Agent) then
        return
    end
    local point = self:GetRandomPoint()
    self._Agent:SetVarDicByKey("TargetPosition", point)
end

--随机点位方法
function XSkyTowerChar:GetRandomPoint()
    XLog.Error("子类调用，但未实现该方法")
    return CS.UnityEngine.Vector3.zero
end

function XSkyTowerChar:DoStopMove()
    if not self:Exist() then
        return
    end
    if XTool.UObjIsNil(self._MoveAgent) then
        return
    end
    
    self._MoveAgent:Stop()
end

function XSkyTowerChar:GetId()
    return self._Id
end

function XSkyTowerChar:GetNpcId()
    XLog.Error("子类未重写GetNpcId方法")
end

--加载特效
function XSkyTowerChar:DoLoadEffect(effectId, x, y, z)
    if XTool.UObjIsNil(self._GameObject) then
        return
    end
    local path = self._Model:GetEffectUrl(effectId)
    if string.IsNilOrEmpty(path) then
        return
    end
    if self._EffectPath == path and not XTool.UObjIsNil(self._Effect) then
        self._Effect:SetActiveEx(true)
        self._EffectTransform:SetLocalPosition(x, y, z)
        return
    end

    if not XTool.UObjIsNil(self._EffectLoader)
            and XTool.UObjIsNil(self._EffectLoader.PrefabGameObject) then
        self:DoDestroyEffect()
    end
    if XTool.UObjIsNil(self._EffectLoader) then
        -- 直接使用新组件，避免同帧 GetComponent 取回待销毁的旧 loader
        self._EffectLoader = self._GameObject:AddComponent(typeof(CS.XUiLoadPrefab))
    end
    -- 由 Lua 主动加载，避免克隆组件的 Start 再次增加资源引用
    self._EffectLoader.enabled = false
    ---@type UnityEngine.GameObject
    local effect = self._EffectLoader:LoadPrefab(path)
    if XTool.UObjIsNil(effect) then
        self:DoDestroyEffect()
        return
    end

    self._Effect = effect
    self._EffectPath = path
    ---@type UnityEngine.Transform
    self._EffectTransform = effect.transform
    self._Effect:SetActiveEx(true)
    self._EffectTransform:SetLocalPosition(x, y, z)
end

--隐藏特效
function XSkyTowerChar:DoHideEffect()
    if XTool.UObjIsNil(self._GameObject) 
            or XTool.UObjIsNil(self._Effect) then
        return
    end
    self._Effect:SetActiveEx(false)
end

--销毁
function XSkyTowerChar:DoDestroyEffect()
    local effect = self._Effect
    local loader = self._EffectLoader
    self._Effect = nil
    self._EffectPath = nil
    self._EffectTransform = nil
    self._EffectLoader = nil
    if not XTool.UObjIsNil(effect) then
        effect:SetActiveEx(false)
        XUiHelper.Destroy(effect)
    end
    if not XTool.UObjIsNil(loader) then
        -- 重建组件以重置私有路径缓存，OnDestroy 负责释放资源引用
        loader.enabled = false
        XUiHelper.Destroy(loader)
    end
end

--是否在工作
function XSkyTowerChar:DoIsWorking()
    return false
end

function XSkyTowerChar:DoCheckInt(intValue)
    return false
end

function XSkyTowerChar:DoLoadComplete()
    self:OnLoadBehaviourComplete()
end

--加载行为完成
function XSkyTowerChar:OnLoadBehaviourComplete()
    self._IsDoLoadBehaviour = true
end

-- 添加移动控件
---@param onlyIfExists boolean 为true时只初始化已有组件，不给静态角色额外添加移动组件
function XSkyTowerChar:TryAddNavMeshAgent(onlyIfExists)
    if XTool.UObjIsNil(self._GameObject) then
        return
    end
    local agent = self._GameObject:GetComponent(typeof(CS.XMoveAgent))
    if not agent then
        if onlyIfExists then
            return
        end
        agent = CS.XNavMeshUtility.AddMoveAgent(self._GameObject)
        agent.Radius = 0.35
        agent.CeilSize = 0.3
        agent.Speed = self._MoveSpeed
    end
    --通天塔所有角色都允许相互穿过，新建和预制体自带的组件保持一致。
    agent.IsObstacle = false
    agent.IsIgnoreCollide = true
    --只在通天塔设置楼层隔离，预制体已有移动组件时也要更新。
    local floorHeight = XMVCA.XSkyTower:GetFloorTotalHeight()
    agent.MovementGroup = self:GetRoom():GetTransform()
    --采样距离小于半层高；只容忍本层地板附近的烘焙高度误差。
    agent.NavMeshSampleDistance = math.min(1, floorHeight * 0.45)
    agent.MaxGroundHeightDifference = math.min(0.5, floorHeight * 0.25)
    agent.enabled = true
    self._MoveAgent = agent
end

---获取对象所在楼层
function XSkyTowerChar:GetFloorId()
    return self._FloorId or 0
end

function XSkyTowerChar:GetRoom()
    local floorId = self:GetFloorId()
    return self._OwnControl and self._OwnControl:GetRoom(floorId)
end

return XSkyTowerChar
