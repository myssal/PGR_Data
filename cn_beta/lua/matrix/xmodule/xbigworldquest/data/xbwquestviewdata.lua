---@class XBWQuestViewData 任务界面展示的数据
---@field _Children XBWQuestNodeViewData[]
---@field _ChildrenCache XBWQuestNodeViewData[]
local XBWQuestViewData = XClass(nil, "XBWQuestViewData")

local DefaultText = ""

function XBWQuestViewData:Ctor(bTreeClassification, hostId)
    self:Reset()
    self:Init(bTreeClassification, hostId)
end

function XBWQuestViewData:Reset()
    self._Title = DefaultText
    self._CompositeId = 0 --需要展示的那个组合节点Id
    self._CompositeText = DefaultText --组合节点的文本
    self._LocationText = DefaultText --组合节点的文本
    self._StepValueDelta = 0 --步骤文本变量的变化差值，仅StepRefresh快照携带，不随CopyFrom复制

    self:ReleaseChildren()

    self._BTreeClassification = 0
    self._HostId = 0
    self._BTreeId = 0
    self._ChildrenCache = nil
    self._NumberDict = nil
end

function XBWQuestViewData:Init(bTreeClassification, hostId)
    self._BTreeClassification = bTreeClassification
    self._HostId = hostId
end

function XBWQuestViewData:InitData(btreeId, name, compositeInfo, children)
    self._Title = name or DefaultText
    self._CompositeId = compositeInfo and compositeInfo.Id or 0
    self._CompositeText = compositeInfo and compositeInfo.TrackText or DefaultText
    self._LocationText = compositeInfo and compositeInfo.LocationText or DefaultText
    self._BTreeId = btreeId
    self:InitChildren(children)
end

function XBWQuestViewData:InitChildren(children)
    if not children then
        return
    end
    self:_RecycleOrInitChildren()
    for _, child in pairs(children) do
        local node = XMVCA.XBigWorldQuest:SpawnQuestNodeViewData(child.Id, self)
        node:UpdateData(child)

        self._Children[#self._Children + 1] = node
    end
end

--- 增量合并：步骤级变更(或组合节点切换)时整体重建组合信息与子目标；
--- 目标级变更时按NodeId合并更新，新目标追加
---@param btDisplayInfo BtShowInfo
function XBWQuestViewData:MergeData(btDisplayInfo)
    local btreeId, compositeInfo, children = btDisplayInfo.BtId, btDisplayInfo.Step, btDisplayInfo.Objectives
    self._Title = btDisplayInfo.Name or DefaultText
    local compositeId = compositeInfo and compositeInfo.Id or 0
    self._CompositeId = compositeId
    self._CompositeText = compositeInfo and compositeInfo.TrackText or DefaultText
    self._LocationText = compositeInfo and compositeInfo.LocationText or DefaultText
    self._BTreeId = btreeId
    

    if children then
        if not self._NumberDict then
            self._NumberDict = {}
        else
            table.clear(self._NumberDict)
        end
        for _, child in pairs(children) do
            self._NumberDict[child.Id] = true
            local node = self:GetChild(child.Id)
            if node then
                node:UpdateData(child)
            else
                node = self:AddNode(child)
            end
        end
        for i = #self._Children, 1, -1 do
            local child = self._Children[i]
            if not self._NumberDict[child:GetNodeId()] then
                child:SetState(XMVCA.XBigWorldQuest.BTNodeState.FinishingFailure)
            end
        end
    end
end

--- 从另一份快照复制全部展示数据(含子节点克隆，子节点从对象池Spawn)
---@param other XBWQuestViewData
function XBWQuestViewData:CopyFrom(other)
    self._BTreeClassification = other._BTreeClassification
    self._HostId = other._HostId
    self._BTreeId = other._BTreeId
    self._CompositeId = other._CompositeId
    self._CompositeText = other._CompositeText
    self._LocationText = other._LocationText
    self._Title = other._Title

    self:ReleaseChildren()
    local children = other._Children
    if children then
        self:_RecycleOrInitChildren()
        for i = 1, #children do
            local source = children[i]
            local node = XMVCA.XBigWorldQuest:SpawnQuestNodeViewData(source:GetNodeId(), self)
            node:CopyFrom(source)
            self._Children[i] = node
        end
    end
end

function XBWQuestViewData:GetHostId()
    return self._HostId
end

function XBWQuestViewData:GetCompositeId()
    return self._CompositeId
end

function XBWQuestViewData:GetCompositeText()
    return self._CompositeText
end

function XBWQuestViewData:SetComposite(composeId, text)
    self._CompositeId = composeId
    self._CompositeText = text
end

function XBWQuestViewData:GetStepValueDelta()
    return self._StepValueDelta
end

function XBWQuestViewData:SetStepValueDelta(delta)
    self._StepValueDelta = delta or 0
end

function XBWQuestViewData:GetLocationText()
    return self._LocationText
end

function XBWQuestViewData:GetChild(nodeId)
    if not self._Children then
        return
    end
    for _, node in pairs(self._Children) do
        if node:GetNodeId() == nodeId then
            return node
        end
    end
end

---取当前展示快照中的首个附加显示条目(行为树任务追踪UI)。
---TODO 暂不支持多条目/多目标并存显示，当前取首个活跃目标的首个条目；后续需要时在此扩展。
---@return TrackUIDisplayEntry|nil
function XBWQuestViewData:GetTrackUIDisplayEntry()
    local children = self._Children
    if not children then
        return
    end
    local nodeState = XMVCA.XBigWorldQuest.BTNodeState
    for _, child in pairs(children) do
        local state = child:GetState()
        if state == nodeState.Running or state == nodeState.FinishingSuccess then
            local entry = child:GetFirstTrackUIDisplayEntry()
            if entry then
                return entry
            end
        end
    end
end

---@return XBWQuestNodeViewData
function XBWQuestViewData:AddNode(child)
    if not self._Children then
        self._Children = {}
    end
    local node = XMVCA.XBigWorldQuest:SpawnQuestNodeViewData(child.Id, self)
    node:UpdateData(child)

    self._Children[#self._Children + 1] = node
    return node
end

function XBWQuestViewData:GetChildren()
    return self._Children
end

---@return XBWQuestNodeViewData[]
function XBWQuestViewData:GetDisplayChildren()
    if not self._ChildrenCache then
        self._ChildrenCache = {}
    else
        table.clear(self._ChildrenCache)
    end
    if not XTool.IsTableEmpty(self._Children) then
        local State = XMVCA.XBigWorldQuest.BTNodeState
        for _, child in pairs(self._Children) do
            if child:GetState() == State.Running or child:GetState() == State.FinishingSuccess then
                self._ChildrenCache[#self._ChildrenCache + 1] = child
            end
        end
    end
    return self._ChildrenCache
end

function XBWQuestViewData:GetFirstRunningChild()
    if not self._Children then
        return
    end
    local target = nil
    for _, child in pairs(self._Children) do
        local state = XMVCA.XBigWorldQuest:GetBTNodeState(self._BTreeClassification, self._HostId, child:GetNodeId())
        if state == XMVCA.XBigWorldQuest.BTNodeState.Running then
            target = child
            if XMVCA.XBigWorldQuest:GetParentNodeId(self._BTreeClassification, self._HostId, child:GetNodeId()) == self._CompositeId then
                return child
            end
        end
    end
    return target
end

function XBWQuestViewData:RemoveChild(nodeId)
    if not self._Children then
        return
    end
    local index
    for i, node in pairs(self._Children) do
        if node:GetNodeId() == nodeId then
            XMVCA.XBigWorldQuest:DespawnNodeQuestViewData(node)
            index = i
            break
        end
    end

    if index then
        table.remove(self._Children, index)
    end
end

function XBWQuestViewData:ReleaseChildren()
    if not self._Children then
        return
    end
    for _, node in pairs(self._Children) do
        XMVCA.XBigWorldQuest:DespawnNodeQuestViewData(node)
    end
    self._Children = false
end

function XBWQuestViewData:GetBTreeClassification()
    return self._BTreeClassification
end

function XBWQuestViewData:GetTitle()
    return self._Title
end

function XBWQuestViewData:IsQuest()
    return self._BTreeClassification == XMVCA.XBigWorldQuest.BTreeClassification.Quest
end

function XBWQuestViewData:IsLevelPlay()
    return self._BTreeClassification == XMVCA.XBigWorldQuest.BTreeClassification.LevelPlay
end

function XBWQuestViewData:IsSequenceStep()
    if self._CompositeId and self._CompositeId > 0 then
        return XMVCA.XBigWorldQuest:IsSequenceStep(self._HostId, self._CompositeId)
    end
    if not self._Children then
        return true
    end
    local count = 0
    for _, child in pairs(self._Children) do
        if child:IsRunning() then
            count = count + 1
        end
        if count > 1 then
            return false
        end
    end
    return count <= 1
end

function XBWQuestViewData:IsParallelStep()
    if self._CompositeId and self._CompositeId > 0 then
        return XMVCA.XBigWorldQuest:IsParallelStep(self._HostId, self._CompositeId)
    end
    if not self._Children then
        return false
    end
    local count = 0
    for _, child in pairs(self._Children) do
        if child:IsRunning() then
            count = count + 1
        end
        if count > 1 then
            return true
        end
    end
    return count > 1
end

function XBWQuestViewData:_RecycleOrInitChildren()
    if not XTool.IsTableEmpty(self._Children) then
        for i = #self._Children, 1, -1 do
            local node = table.remove(self._Children, i)
            XMVCA.XBigWorldQuest:DespawnNodeQuestViewData(node)
        end
    else
        self._Children = {}
    end
end

---@param other XBWQuestViewData
---@return boolean
function XBWQuestViewData:Equal(other)
    if not other then
        return false
    end
    if self._BTreeClassification ~= other._BTreeClassification
            or self._HostId ~= other._HostId
            or self._CompositeText ~= other._CompositeText then
        return false
    end

    local childrenA = self._Children
    local childrenB = other._Children
    if not childrenA or not childrenB then
        --双方均无子节点视为相等，单侧有则不等
        return (not childrenA) == (not childrenB)
    end
    if #childrenA ~= #childrenB then
        return false
    end
    for i = 1, #childrenA do
        if not childrenA[i]:Equal(childrenB[i]) then
            return false
        end
    end
    return true
end

function XBWQuestViewData:Print()
    local children = {}
    if self._Children then
        for _, child in pairs(self._Children) do
            table.insert(children, string.format("Id = %s, Title = %s State = %s", child:GetNodeId(), child:GetTitle(), child:GetState()))
        end
    end
    return string.format("Title = %s\nChildren\n%s\n", self._Title, table.concat(children, ", "))
end

return XBWQuestViewData