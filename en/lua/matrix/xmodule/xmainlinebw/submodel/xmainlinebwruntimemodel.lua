local tableInsert = table.insert
local tableRemove = table.remove

---@class XMainLineBWRuntimeModel : XModelBase
---@field _MainModel XMainLineBWModel
---@field private _PendingSettlementStageIds number[]
---@field private _PendingChallengeClearStageId number 尚未交给对应地图的胜利关卡，0 表示没有待播关卡
local XMainLineBWRuntimeModel = XClass(XModelBase, "XMainLineBWRuntimeModel")

local ReleaseRoundInterval = 2

function XMainLineBWRuntimeModel:OnInit()
    self:_ResetServerData()
    self._PendingSettlementStageIds = {}
    self._MainReleaseDataMap = {}
end

function XMainLineBWRuntimeModel:_ResetServerData()
    self._MainDataMap = {}
    self._LastPassStageMap = {}
    self._FirstPassTimeMap = {}
    self._EggReceivedMap = {}
    self._PendingChallengeClearStageId = 0
end

function XMainLineBWRuntimeModel:ClearPrivate()
    -- Control 释放不清理登录态、恢复队列和本地存档。
end

function XMainLineBWRuntimeModel:ResetAll()
    self:_ResetServerData()
    self._PendingSettlementStageIds = {}
    self._MainReleaseDataMap = {}
end

---指定关卡是否已通关但尚未展示结算。
---@param stageId number
---@return boolean
function XMainLineBWRuntimeModel:HasPendingSettlementStage(stageId)
    for _, pendingStageId in ipairs(self._PendingSettlementStageIds) do
        if pendingStageId == stageId then
            return true
        end
    end
    return false
end

---缓存已通关但尚未完成结算展示的关卡。
---@param stageId number
function XMainLineBWRuntimeModel:AddPendingSettlementStage(stageId)
    assert(XTool.IsNumberValid(stageId), "MainLineBW缓存结算关卡失败，StageId无效")
    if self:HasPendingSettlementStage(stageId) then
        return
    end

    tableInsert(self._PendingSettlementStageIds, stageId)
end

---获取待展示结算的关卡列表副本。
---@return number[]
function XMainLineBWRuntimeModel:GetPendingSettlementStageIds()
    local result = {}
    for _, stageId in ipairs(self._PendingSettlementStageIds) do
        tableInsert(result, stageId)
    end
    return result
end

---是否存在已通关但尚未展示结算界面的关卡。
---@return boolean
function XMainLineBWRuntimeModel:HasPendingSettlementStages()
    return #self._PendingSettlementStageIds > 0
end

---所有待结算关卡展示完成后清空缓存。
function XMainLineBWRuntimeModel:ClearPendingSettlementStages()
    self._PendingSettlementStageIds = {}
end

--- 记录最近一次超难胜利退出，只保留下一次返回地图要播的关卡。
---@param stageId number
function XMainLineBWRuntimeModel:SetPendingChallengeClearStageId(stageId)
    self._PendingChallengeClearStageId = stageId
end

--- 按关卡配置匹配章节，仅将待播关卡交给对应地图一次。
---@param chapterId number
---@return number pendingStageId 0 表示当前章节没有待播关卡
function XMainLineBWRuntimeModel:TakePendingChallengeClearStageId(chapterId)
    local pendingStageId = self._PendingChallengeClearStageId
    if pendingStageId == 0 or self._MainModel.ConfigModel:GetStageChapterId(pendingStageId) ~= chapterId then
        return 0
    end
    self._PendingChallengeClearStageId = 0
    return pendingStageId
end

---@param data table|nil
function XMainLineBWRuntimeModel:UpdateLoginData(data)
    data = data or table.empty
    self:_ResetServerData()
    self._LastPassStageMap = data.LastPassStage or {}
    self._FirstPassTimeMap = data.FirstPassTime or {}

    for _, mainData in ipairs(data.MainDatas or table.empty) do
        self._MainDataMap[mainData.Id] = mainData
    end
    self:RefreshEggReceived(data.EggsTreasureDistributeData)
end

---使用登录全量快照重建主线Main奖励领取数据。
---@param mainDataList BigWorldMainlineMainData[]|nil
function XMainLineBWRuntimeModel:ResetMainData(mainDataList)
    self._MainDataMap = {}

    for _, mainData in ipairs(mainDataList or table.empty) do
        self._MainDataMap[mainData.Id] = mainData
    end
end

---@param mainId number
function XMainLineBWRuntimeModel:SetAchievementReceived(mainId)
    local mainData = self._MainDataMap[mainId]
    if not mainData then
        mainData = {
            Id = mainId,
            IsAchievementGet = false,
            TreasureIdx = 0,
        }
        self._MainDataMap[mainId] = mainData
    end
    mainData.IsAchievementGet = true
end

---设置指定Main下一档待领取的通关奖励下标，已领取档位范围为[0, treasureIdx)。
---@param mainId number
---@param treasureIdx number 服务端返回的下一档待领取下标
function XMainLineBWRuntimeModel:SetMainTreasureIdx(mainId, treasureIdx)
    local mainData = self._MainDataMap[mainId]
    if not mainData then
        mainData = {
            Id = mainId,
            IsAchievementGet = false,
            TreasureIdx = 0,
        }
        self._MainDataMap[mainId] = mainData
    end
    mainData.TreasureIdx = treasureIdx
end

---@param eggIds number[]|nil
function XMainLineBWRuntimeModel:RefreshEggReceived(eggIds)
    self._EggReceivedMap = {}
    for _, eggId in ipairs(eggIds or table.empty) do
        self._EggReceivedMap[eggId] = true
    end
end

---@param eggId number
function XMainLineBWRuntimeModel:SetEggReceived(eggId)
    self._EggReceivedMap[eggId] = true
end

---@param mainId number
---@return boolean
function XMainLineBWRuntimeModel:IsAchievementReceived(mainId)
    local mainData = self._MainDataMap[mainId]
    return mainData and mainData.IsAchievementGet == true or false
end

---@param mainId number
---@param index number 服务端下标，从零开始
---@return boolean
function XMainLineBWRuntimeModel:IsMainTreasureReceived(mainId, index)
    local mainData = self._MainDataMap[mainId]
    local treasureIdx = mainData and mainData.TreasureIdx or 0
    return index < treasureIdx
end

---@param eggId number
---@return boolean
function XMainLineBWRuntimeModel:IsEggReceived(eggId)
    return self._EggReceivedMap[eggId] == true
end

---@param chapterId number
---@return number
function XMainLineBWRuntimeModel:GetLastPassStage(chapterId)
    return self._LastPassStageMap[chapterId] or 0
end

---@param chapterId number
---@param stageId number
function XMainLineBWRuntimeModel:SetLastPassStage(chapterId, stageId)
    self._LastPassStageMap[chapterId] = stageId
end

---@param stageId number
---@return number|nil
function XMainLineBWRuntimeModel:GetFirstPassTime(stageId)
    return self._FirstPassTimeMap[stageId]
end

---@param stageId number
---@param passTime number
function XMainLineBWRuntimeModel:SetFirstPassTime(stageId, passTime)
    if not self._FirstPassTimeMap[stageId] then
        self._FirstPassTimeMap[stageId] = passTime
    end
end

---@param mainData table
local function MergeReleaseQueue(mainData)
    local queue = mainData.Queue
    if not queue then
        return
    end

    local historyQueue = mainData.HistoryQueue or {}
    for _, data in ipairs(queue) do
        tableInsert(historyQueue, data)
    end
    mainData.HistoryQueue = historyQueue
    mainData.Queue = nil
end

---@param mainId number
---@param data table
function XMainLineBWRuntimeModel:PushMainReleaseData(mainId, data)
    local mainData = self._MainReleaseDataMap[mainId]
    if not mainData then
        mainData = {}
        self._MainReleaseDataMap[mainId] = mainData
    end

    local currentTime = XTime.GetServerNowTimestamp()
    if not mainData.Queue then
        mainData.Queue = {}
        mainData.LastQueueTime = currentTime
    elseif currentTime - mainData.LastQueueTime > ReleaseRoundInterval then
        MergeReleaseQueue(mainData)
        mainData.Queue = {}
        mainData.LastQueueTime = currentTime
    end
    tableInsert(mainData.Queue, data)
end

---@param mainId number
---@return table|nil
function XMainLineBWRuntimeModel:TakeMainReleaseData(mainId)
    local mainData = self._MainReleaseDataMap[mainId]
    if not mainData then
        return nil
    end

    MergeReleaseQueue(mainData)
    if not mainData.HistoryQueue or #mainData.HistoryQueue == 0 then
        return nil
    end
    return tableRemove(mainData.HistoryQueue, 1)
end

---@param chapterId number
---@return number|nil
function XMainLineBWRuntimeModel:GetChapterLastUnlockedStageNodeIndex(chapterId)
    -- 保留旧存档键，避免接口语义改名导致已有背景解锁记录失效。
    local key = "ChapterUnlockedStageIndex" .. tostring(chapterId)
    return self._MainModel._SaveUtil:GetData(key)
end

---@param chapterId number
---@param stageNodeIndex number
function XMainLineBWRuntimeModel:SetChapterLastUnlockedStageNodeIndex(chapterId, stageNodeIndex)
    local key = "ChapterUnlockedStageIndex" .. tostring(chapterId)
    self._MainModel._SaveUtil:SaveData(key, stageNodeIndex)
end

return XMainLineBWRuntimeModel
