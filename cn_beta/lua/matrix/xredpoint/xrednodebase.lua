---通用红点树基类：树操作 + dirty 传播 + GameObject 持有 + 数据能力（RPCondition/RPCustomCheck/First）
---子类 override _CalculateRedPoint() 返回 boolean；IsRed() 读 _LastRed 缓存（O1），由 Agency.Refresh 重算回填
local XRedNodeBase = XClass(nil, "XRedNodeBase")

---@param key string|number 节点标识（父子间用 key 索引）
function XRedNodeBase:Ctor(key)
    self.Key = key
    self.Parent = nil
    self.Children = {}            -- { [key] = childNode }
    self._Dirty = true            -- 新建默认 dirty, 等首次 Refresh 算
    self._LastRed = false
    self._GameObjects = {}        -- 注册到此节点的 UI GameObject 列表
    self.RPCondition = nil        -- CONDITION_* key 列表
    self.RPCustomCheck = nil      -- fn(config)->boolean
    self.FirstCheckTimeType = nil              -- RedPointFirstType 枚举值
    self.FirstKey = nil           -- 本地存储 key
end

---添加子节点（防环 + 防重复 key）
function XRedNodeBase:AddChild(child)
    if not child then return end
    -- 防环：检查 child 的 Parent 链上是否已含 self
    local p = self
    while p do
        if p == child then
            XLog.Error("[XRedNodeBase] AddChild 拒绝环路: child=" .. tostring(child.Key) .. " 已在 Parent 链上")
            return
        end
        p = p.Parent
    end
    if self.Children[child.Key] then
        XLog.Warning("[XRedNodeBase] AddChild 覆盖重复 key: " .. tostring(child.Key))
    end
    child.Parent = self
    self.Children[child.Key] = child
    self:SetDirty()
end

---摘子节点（不 Release, 子树保留, 用于 MoveNode 复用）
function XRedNodeBase:RemoveChild(childKey)
    local child = self.Children[childKey]
    if not child then return nil end
    child.Parent = nil
    self.Children[childKey] = nil
    self:SetDirty()
    return child
end

---释放自身 + 递归子节点 + 清 GameObject 引用
function XRedNodeBase:Release()
    for key, child in pairs(self.Children) do
        child:Release()
        self.Children[key] = nil
    end
    self.Parent = nil
    self._GameObjects = nil
    self.RPCondition = nil
    self.RPCustomCheck = nil
    self.FirstCheckTimeType = nil
    self.FirstKey = nil
    self._Dirty = false
end

---读缓存（O1）。真实重算由 Agency.Refresh 调 _CalculateRedPoint 回填 _LastRed
function XRedNodeBase:IsRed()
    return self._LastRed
end

---子类 override, 默认 false。可读子节点 _LastRed（后序 DFS 保证子先算完）
function XRedNodeBase:_CalculateRedPoint()
    return false
end

---标 dirty 并向上传播到 Root
function XRedNodeBase:SetDirty()
    self._Dirty = true
    if self.Parent then
        self.Parent:SetDirty()
    end
end

---注册 UI GameObject 到此节点（_LastRed 变化时 _ApplyToGameObjects SetActive）
function XRedNodeBase:RegisterGameObject(go)
    if not go then return end
    self._GameObjects[#self._GameObjects + 1] = go
end

function XRedNodeBase:UnregisterGameObject(go)
    for i = #self._GameObjects, 1, -1 do
        if self._GameObjects[i] == go then
            table.remove(self._GameObjects, i)
        end
    end
end

---遍历 _GameObjects 移除已销毁的 go（Unity 销毁后 C# 对象变 null）
---与 _ApplyToGameObjects 同源清理逻辑，供 Agency.Refresh 末尾 _CleanupDestroyedGOs 调用，避免逻辑漂移
---@return number removedCount 本轮移除的数量
function XRedNodeBase:RemoveDestroyedGameObjects()
    if not self._GameObjects then return 0 end
    local removed = 0
    for i = #self._GameObjects, 1, -1 do
        local go = self._GameObjects[i]
        if go == nil or XTool.UObjIsNil(go) then
            table.remove(self._GameObjects, i)
            removed = removed + 1
        end
    end
    return removed
end

---遍历 _GameObjects SetActiveEx(red); 跳过已销毁 go（Unity 销毁后 C# 对象变 null）
function XRedNodeBase:_ApplyToGameObjects()
    if not self._GameObjects then return end
    local red = self._LastRed
    for i = #self._GameObjects, 1, -1 do
        local go = self._GameObjects[i]
        -- XTool.UObjIsNil 安全检查 destroyed C# 对象（go:Exist() 不会抛 NRE）
        if go == nil or XTool.UObjIsNil(go) then
            table.remove(self._GameObjects, i)
        else
            go.gameObject:SetActiveEx(red)
        end
    end
end

return XRedNodeBase
