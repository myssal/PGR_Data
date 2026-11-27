---@class XBigWorldQuestModel : XModelBase
---@field _DisplayViewData table<number, table<number, XBWQuestViewData>>
local XBigWorldQuestModel = XClass(XModelBase, "XBigWorldQuestModel")

function XBigWorldQuestModel:OnInit()
    self._FinishInviteResultDict = {} --邀约任务
    self._OccupiedQuestDict = {}
    ---@type XStack
    self._TrackDataStack = XStack.New()
    self:Reset()
    self:LoadEnvironmentalGroupNews()
end

function XBigWorldQuestModel:ClearPrivate()
end

function XBigWorldQuestModel:ResetAll()
    self:Reset()
    self._FinishInviteResultDict = {} --邀约任务
    self._RecordEnvironmentalGroup = false
    self._OccupiedQuestDict = {}
    self._TrackDataStack:Clear()
end

function XBigWorldQuestModel:Reset()
    self._EnvironmentOnDuty = table.empty --环境剧情
    self._ReceiveInviteReward = false

    self:ClearDisplayViewData()
    self._DisplayViewData = false
end

--region 任务数据

function XBigWorldQuestModel:ClearDisplayViewData()
    if not self._DisplayViewData then
        return
    end
    for _, dict in pairs(self._DisplayViewData) do
        for _, viewData in pairs(dict) do
            XMVCA.XBigWorldQuest:DespawnQuestViewData(viewData)
        end
    end
    self._DisplayViewData = false
end

---@return XBWQuestViewData
function XBigWorldQuestModel:GetDisplayViewData(bTreeClassification, hostId)
    if not self._DisplayViewData then
        return
    end
    local dict = self._DisplayViewData[bTreeClassification]
    if not dict or not hostId or hostId <= 0 then
        return
    end
    return dict[hostId]
end

function XBigWorldQuestModel:GetDisplayViewByBTreeClassification(bTreeClassification)
    if not self._DisplayViewData then
        return
    end
    return self._DisplayViewData[bTreeClassification]
end

--- 增量更新展示数据：已有则原地合并(引用不变)，没有则新建
---@param btDisplayInfo BtShowInfo
---@return XBWQuestViewData|nil
function XBigWorldQuestModel:UpdateDisplayViewData(btDisplayInfo)
    if not btDisplayInfo then
        return
    end
    local viewData = self:GetDisplayViewData(btDisplayInfo.BtType, btDisplayInfo.BtHostId)
    if viewData then
        viewData:MergeData(btDisplayInfo)
        return viewData
    end
    self:AddDisplayViewData(btDisplayInfo)
    return self:GetDisplayViewData(btDisplayInfo.BtType, btDisplayInfo.BtHostId)
end

function XBigWorldQuestModel:RemoveDisplayViewData(bTreeClassification, hostId)
    if not self._DisplayViewData then
        return
    end
    local dict = self._DisplayViewData[bTreeClassification]
    if not dict or not hostId or hostId <= 0 then
        return
    end
    local viewData = dict[hostId]
    dict[hostId] = nil
    XMVCA.XBigWorldQuest:DespawnQuestViewData(viewData)
end

function XBigWorldQuestModel:AddDisplayViewData(btDisplayInfo)
    if not self._DisplayViewData then
        self._DisplayViewData = {}
    end
    if not btDisplayInfo then
        return
    end
    local btType, hostId = btDisplayInfo.BtType, btDisplayInfo.BtHostId
    local viewData = XMVCA.XBigWorldQuest:SpawnQuestViewData(btType, hostId)
    viewData:InitData(btDisplayInfo.BtId, btDisplayInfo.Name, btDisplayInfo.Step, btDisplayInfo.Objectives)

    local dict = self._DisplayViewData[btType]
    if not dict then
        dict = {}
        self._DisplayViewData[btType] = dict
    end
    --同宿主覆盖时旧快照回池
    XMVCA.XBigWorldQuest:DespawnQuestViewData(dict[hostId])
    dict[hostId] = viewData
end

function XBigWorldQuestModel:SetQuestOccupied(questId, infos)
    self._OccupiedQuestDict[questId] = infos
end

function XBigWorldQuestModel:IsQuestOccupied(questId)
    return not XTool.IsTableEmpty(self._OccupiedQuestDict[questId])
end

function XBigWorldQuestModel:GetQuestOccupationInfos(questId)
    return self._OccupiedQuestDict[questId]
end

function XBigWorldQuestModel:GetBTreeClassificationByHostId(hostId)
    if not self._DisplayViewData then
        return XMVCA.XBigWorldQuest.BTreeClassification.Quest
    end
    for bTreeClassification, viewDataDict in pairs(self._DisplayViewData) do
        if viewDataDict[hostId] ~= nil then
            return bTreeClassification
        end
    end
    return XMVCA.XBigWorldQuest.BTreeClassification.Quest
end

--endregion 任务数据

--region 任务追踪

--- 初始化追踪数据，服务器只会记录NormalQuest的任务追踪
---@param curId number 当前追踪的任务Id
---@param lastId number 上次追踪的任务Id
--------------------------
function XBigWorldQuestModel:InitTrackInfo(curId, lastId)
    local quest = XMVCA.XBigWorldQuest.BTreeClassification.Quest
    if curId and curId > 0 and lastId and lastId > 0 and not self:IsTrackContain(lastId, quest) then
        local data = XMVCA.XBigWorldQuest:SpawnTrackData(quest, lastId)
        self._TrackDataStack:Push(data)
    end
    if curId and curId > 0 and not self:IsTrackContain(curId, quest) then
        local data = XMVCA.XBigWorldQuest:SpawnTrackData(quest, curId)
        self._TrackDataStack:Push(data)
    end
end

function XBigWorldQuestModel:GetTrackQuestId()
    if not self._TrackDataStack then
        return 0
    end
    ---@type XBWTrackData
    local data = self._TrackDataStack:Peek()
    if not data then
        return 0
    end
    return data:GetHostId()
end

function XBigWorldQuestModel:GetTrackBTreeClassification()
    local default = XMVCA.XBigWorldQuest.BTreeClassification.Quest
    if not self._TrackDataStack then
        return default
    end
    ---@type XBWTrackData
    local data = self._TrackDataStack:Peek()
    if not data then
        return default
    end
    return data:GetBTreeClassification()
end

function XBigWorldQuestModel:IsTrackContain(hostId, bTreeClassification)
    if not self._TrackDataStack then
        return false
    end
    ---@type XBWTrackData[]
    local container = self._TrackDataStack:GetContainer()
    if not container then
        return false
    end
    for _, ele in pairs(container) do
        if ele:EqualValue(hostId, bTreeClassification) then
            return true
        end
    end
    return false
end

function XBigWorldQuestModel:PushTrackData(hostId, bTreeClassification)
    if not self._TrackDataStack then
        return
    end
    if not hostId or hostId <= 0 then
        return
    end
    if self:IsTrackContain(hostId, bTreeClassification) then
        return
    end
    local data = XMVCA.XBigWorldQuest:SpawnTrackData(bTreeClassification, hostId)
    self._TrackDataStack:Push(data)
end

function XBigWorldQuestModel:RemoveTrackData(hostId, bTreeClassification)
    if not self._TrackDataStack then
        return
    end
    if not hostId or hostId <= 0 then
        return
    end
    ---@type XBWTrackData[]
    local container = self._TrackDataStack:GetContainer()
    for idx = self._TrackDataStack:Count(), 1, -1 do
        if container[idx]:EqualValue(hostId, bTreeClassification) then
            local data = self._TrackDataStack:RemoveAt(idx)
            XMVCA.XBigWorldQuest:DespawnTrackData(data)
            break
        end
    end
end

function XBigWorldQuestModel:PopTrackData()
    if not self._TrackDataStack then
        return
    end
    local data = self._TrackDataStack:Pop()
    XMVCA.XBigWorldQuest:DespawnTrackData(data)
end

function XBigWorldQuestModel:IsTrackQuest(questId)
    if not questId or questId <= 0 then
        return false
    end
    return self:GetTrackQuestId() == questId
end

--endregion 任务追踪

--region 邀约任务

function XBigWorldQuestModel:CheckInviteResultFinish(resultId)
    return self._FinishInviteResultDict[resultId] ~= nil
end

function XBigWorldQuestModel:AddFinishInviteResult(resultId)
    self._FinishInviteResultDict[resultId] = true
end

function XBigWorldQuestModel:InitInviteInfo(inviteInfo)
    if not inviteInfo then
        return
    end
    local unlockResultIds = inviteInfo.UnlockedInviteQuestResultIds
    if not XTool.IsTableEmpty(unlockResultIds) then
        for _, v in ipairs(unlockResultIds) do
            self._FinishInviteResultDict[v] = true
        end
    end
    self._ReceiveInviteReward = inviteInfo.ReceivedRewardInviteQuestIds or {}
end

function XBigWorldQuestModel:ReceiveInviteReward(questId, count)
    if not self._ReceiveInviteReward then
        self._ReceiveInviteReward = {}
    end
    self._ReceiveInviteReward[questId] = count
end

function XBigWorldQuestModel:CheckInviteRewardReceived(questId)
    if not self._ReceiveInviteReward then
        return false
    end
    return self._ReceiveInviteReward[questId] ~= nil
end

function XBigWorldQuestModel:IsFirstFinishResult()
    local res = true
    local cnt = 0
    for _, status in pairs(self._FinishInviteResultDict) do
        if status then
            cnt = cnt + 1
        end

        if cnt >= 2 then
            res = false
            break
        end
    end
    return res
end

function XBigWorldQuestModel:IsUnderTakenInviteQuest()
    if not self._DisplayViewData then
        return false
    end
    local questData = self._DisplayViewData[XMVCA.XBigWorldQuest.BTreeClassification.Quest]
    if not questData then
        return false
    end
    for _, viewData in pairs(questData) do
        if XMVCA.XBigWorldQuest:IsInviteQuest(viewData:GetHostId()) then
            return true
        end
    end
    return false
end

--endregion

--region 环境剧情

function XBigWorldQuestModel:UpdateEnvironmentOnDuty(data)
    self._EnvironmentOnDuty = {}
    if not data or not data.ActivatedQuestGroupIds then
        return
    end
    for levelId, groupId in pairs(data.ActivatedQuestGroupIds) do
        self._EnvironmentOnDuty[levelId] = groupId
    end
end

function XBigWorldQuestModel:GetEnvironmentOnDuty(levelId)
    return self._EnvironmentOnDuty[levelId] or 0
end

function XBigWorldQuestModel:LoadEnvironmentalGroupNews()
    local group = XSaveTool.GetData(self:GetEnvironmentalGroupNewsKey())
    if not group then
        group = {}
    end
    self._RecordEnvironmentalGroup = group
end

function XBigWorldQuestModel:SaveEnvironmentalGroupNews()
    if not XTool.IsTableEmpty(self._RecordEnvironmentalGroup) then
        XSaveTool.SaveData(self:GetEnvironmentalGroupNewsKey(), self._RecordEnvironmentalGroup)
    end
end

function XBigWorldQuestModel:GetEnvironmentalGroupNewsKey()
    return "BW_ENV_QUEST_GROUP_NEWS_TAG_" .. tostring(XPlayer.Id)
end

function XBigWorldQuestModel:GetRecordEnvironmentalGroup(levelId)
    if not XTool.IsTableEmpty(self._RecordEnvironmentalGroup) then
        return self._RecordEnvironmentalGroup[levelId] or false
    end

    return false
end

function XBigWorldQuestModel:SetRecordEnvironmentalGroup(levelId)
    if not self._RecordEnvironmentalGroup then
        self._RecordEnvironmentalGroup = {}
    end

    self._RecordEnvironmentalGroup[levelId] = true
end

--endregion 环境剧情

--region 通用

function XBigWorldQuestModel:GetCookieKey(key)
    return string.format("BIG_WORLD_QUEST_%s_%s", tostring(XPlayer.Id), key)
end

--endregion 通用

return XBigWorldQuestModel