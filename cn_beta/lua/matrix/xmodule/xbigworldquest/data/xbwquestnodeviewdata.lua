---@class XBWQuestNodeViewData
---@field _Parent XBWQuestViewData
---@field private _TrackUIDisplayEntries TrackUIDisplayEntry[]|nil 行为树任务追踪UI附加显示条目(按EntryIndex作下标，可有空洞)
local XBWQuestNodeViewData = XClass(nil, "XBWQuestNodeViewData")

local DefaultText = ""

function XBWQuestNodeViewData:Ctor(nodeId, parent)
    self:Reset()
    self:Init(nodeId, parent)
end

function XBWQuestNodeViewData:Reset()
    self._Parent = nil
    self._Title = false
    self._Description = false

    self._NodeId = 0
    self._MaxProgress = 0
    self._CurProgress = 0
    self._State = 0 --BTNodeState.InActive，节点状态镜像(以推送消息State字段为准，步骤/全量重建的子节点保持InActive)
    self._TrackUIDisplayEntries = nil
end

function XBWQuestNodeViewData:Init(nodeId, parent)
    self._NodeId = nodeId
    self._Parent = parent
end

function XBWQuestNodeViewData:UpdateData(data)
    self._Title = data.Title or DefaultText
    self._Description = data.Description or DefaultText
    self._MaxProgress = data.MaxProgress or 0
    self._CurProgress = data.CurProgress or 0
    self._TrackUIDisplayEntries = data.TrackUIDisplayEntries
    self._State = XMVCA.XBigWorldQuest.BTNodeState.Running
end

--- 从另一份节点快照复制全部展示字段
---@param other XBWQuestNodeViewData
function XBWQuestNodeViewData:CopyFrom(other)
    self._NodeId = other._NodeId
    self._Title = other._Title
    self._Description = other._Description
    self._MaxProgress = other._MaxProgress
    self._CurProgress = other._CurProgress
    self._State = other._State
    --条目表随快照克隆，避免后续增量更新污染原快照
    local trackUIDisplayEntries = other._TrackUIDisplayEntries
    if trackUIDisplayEntries then
        local copiedEntries = {}
        for entryIndex, entry in pairs(trackUIDisplayEntries) do
            copiedEntries[entryIndex] = entry
        end
        self._TrackUIDisplayEntries = copiedEntries
    else
        self._TrackUIDisplayEntries = nil
    end
end

function XBWQuestNodeViewData:SetState(state)
    self._State = state
end

function XBWQuestNodeViewData:SetProgress(progress, maxProgress)
    self._CurProgress = progress
    self._MaxProgress = maxProgress
end

function XBWQuestNodeViewData:SetTitle(title)
    self._Title = title
end

---@return number BTNodeState
function XBWQuestNodeViewData:GetState()
    return self._State
end

function XBWQuestNodeViewData:GetNodeId()
    return self._NodeId
end

function XBWQuestNodeViewData:GetMaxProgress()
    return self._MaxProgress
end

function XBWQuestNodeViewData:GetCurProgress()
    return self._CurProgress
end

function XBWQuestNodeViewData:GetTitle()
    return self._Title
end

function XBWQuestNodeViewData:GetDescription()
    return self._Description
end

---@return TrackUIDisplayEntry[]|nil
function XBWQuestNodeViewData:GetTrackUIDisplayEntries()
    return self._TrackUIDisplayEntries
end

---取首个附加显示条目(按EntryIndex升序)。
---TODO 暂不支持多条目显示，当前只取首个；后续需要多条目并存时在此扩展。
---@return TrackUIDisplayEntry|nil
function XBWQuestNodeViewData:GetFirstTrackUIDisplayEntry()
    local entries = self._TrackUIDisplayEntries
    if not entries then
        return
    end
    local firstEntry = nil
    for _, entry in pairs(entries) do
        if not firstEntry or (entry.EntryIndex or 0) < (firstEntry.EntryIndex or 0) then
            firstEntry = entry
        end
    end
    return firstEntry
end

---增量更新单个附加显示条目(CMD_LEVEL_BT_TRACK_UI_DISPLAY_ENTRY_PROGRESS_CHANGED)。
---@param data TrackUIDisplayEntry
function XBWQuestNodeViewData:UpdateTrackUIDisplayEntry(data)
    local entryIndex = data.EntryIndex
    if not entryIndex or entryIndex <= 0 then
        return
    end
    if not self._TrackUIDisplayEntries then
        self._TrackUIDisplayEntries = {}
    end
    self._TrackUIDisplayEntries[entryIndex] = {
        EntryIndex = entryIndex,
        DisplayType = data.DisplayType,
        Description = data.Description,
        CurProgress = data.CurProgress,
        MaxProgress = data.MaxProgress,
    }
end

function XBWQuestNodeViewData:IsFinished()
    return (self._CurProgress >= self._MaxProgress and self._CurProgress ~= 0) or self._State == XMVCA.XBigWorldQuest.BTNodeState.FinishedSuccess
end

function XBWQuestNodeViewData:IsRunning()
    return self._State == XMVCA.XBigWorldQuest.BTNodeState.Running
end

function XBWQuestNodeViewData:GetParent()
    return self._Parent
end

---@param other XBWQuestNodeViewData
function XBWQuestNodeViewData:Equal(other)
    if not other then
        return false
    end
    --进度参与等价判定：同一目标不同进度的快照不等价，保证队列判重后进度变化仍按序重放
    return other:GetNodeId() == self._NodeId
            and other:IsFinished() == self:IsFinished()
            and other:GetTitle() == self._Title
            and other:GetCurProgress() == self._CurProgress
end

return XBWQuestNodeViewData