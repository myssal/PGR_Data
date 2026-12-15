---@type XBigWorldQuestAgency
local XBigWorldQuestAgency = XClassPartial("XBigWorldQuestAgency")

---@type X3CCommand
local Command = CS.X3CCommand

local EventId = XMVCA.XBigWorldService.DlcEventId

function XBigWorldQuestAgency:OnLevelChanged(levelId)
    local questId = self:GetTrackQuestId()
    local bTreeClassification = self._Model:GetTrackBTreeClassification()
    self:TrackQuest(bTreeClassification, questId)
end

--- 通过服务器数据初始化追踪数据
---@param traceQuestIds table<number, number> 追踪数据(category, questId)
---@param traceQuestData table 追踪数据
function XBigWorldQuestAgency:InitTrackDataByServer(traceQuestIds, traceQuestData)
    self._SyncTrackQuestId = 0
    -- 新版追踪的数据
    if traceQuestData and traceQuestData.IsEnabled then
        self._Model:InitTrackInfo(traceQuestData.CurrentTraceQuestId, traceQuestData.LastTraceQuestId)
    elseif traceQuestIds then
        --兼容旧版
        local questId = traceQuestIds[self.QuestCategory.NormalQuest] or 0
        self._Model:InitTrackInfo(questId, 0)
    end
end

function XBigWorldQuestAgency:TrackQuest(bTreeClassification, hostId, onTracked, onTrackFailed)
    if not hostId or hostId <= 0 then
        return
    end
    local curId = self._Model:GetTrackQuestId()
    local curBTreeClassification = self._Model:GetTrackBTreeClassification()
    if curId == hostId then
        --当前追踪的Id与服务器Id一致，仅通知战斗
        self:NotifyFightTrackQuest(bTreeClassification, hostId, true, onTracked)
        self:DispatchQuestTrack(bTreeClassification, hostId)
    else
        --如果需要追踪的任务是副本任务，则不需要同步到服务器
        --1. 因为重连后如果是进入副本，则会重新追踪
        --2. 如果是退出副本，则不会重新追踪副本任务，只需要追踪正常任务的数据即可
        if self:IsTempTrack(bTreeClassification, hostId) then
            if curId and curId > 0 then
                --先通知战斗取消追踪当前的任务
                self:NotifyFightTrackQuest(curBTreeClassification, curId, false)
            end
            --副本任务/玩法叠加在上层，不替换下层的追踪
            self._Model:PushTrackData(hostId, bTreeClassification)
            self:NotifyFightTrackQuest(bTreeClassification, hostId, true, onTracked)
            self:DispatchQuestTrack(bTreeClassification, hostId)
        else
            --追踪玩法/副本任务期间，不允许切换普通/邀约任务的追踪
            if curId and curId > 0 and self:IsTempTrack(curBTreeClassification, curId) then
                XLog.Error("追踪玩法/副本任务期间，不允许切换普通/邀约任务的追踪")
                if onTrackFailed then
                    onTrackFailed()
                end
                return
            end
            self._SyncTracking = true
            self._SyncTrackQuestId = hostId
            local req = {
                ChangeTraceQuestId = hostId
            }
            XNetwork.Call("DlcQuestTraceIdChangeRequest", req, function(res)
                self._SyncTracking = false
                if self._SyncTrackQuestId == hostId then
                    self._SyncTrackQuestId = 0
                end
                if res.Code ~= XCode.Success then
                    XUiManager.TipCode(res.Code)
                    if onTrackFailed then
                        onTrackFailed()
                    end
                    return
                end
                --请求期间栈顶可能变化，以回调时的栈顶为准；请求失败时保持原追踪不变
                local topId = self._Model:GetTrackQuestId()
                local topBTreeClassification = self._Model:GetTrackBTreeClassification()
                if topId and topId > 0 and topId ~= hostId then
                    --请求期间进入了玩法/副本任务，保持上层的追踪，不压到其上方
                    if self:IsTempTrack(topBTreeClassification, topId) then
                        if onTrackFailed then
                            onTrackFailed()
                        end
                        return
                    end
                    --先通知战斗取消追踪当前的任务
                    self:NotifyFightTrackQuest(topBTreeClassification, topId, false)
                    --普通任务/邀约任务共用服务器追踪，互相替换
                    self._Model:PopTrackData()
                end
                self._Model:PushTrackData(hostId, bTreeClassification)
                self:NotifyFightTrackQuest(bTreeClassification, hostId, true, onTracked)
                self:DispatchQuestTrack(bTreeClassification, hostId)
            end)
        end
    end
end

function XBigWorldQuestAgency:UnTrackQuest(bTreeClassification, hostId, onTracked)
    local curId = self._Model:GetTrackQuestId()
    local curBTreeClassification = self._Model:GetTrackBTreeClassification()
    --取消的不是当前追踪的
    if curId ~= hostId or curBTreeClassification ~= bTreeClassification then
        --玩法/副本任务在栈中间结束(上方还压着其他追踪)，直接移除，避免回退时恢复到已结束的追踪
        --它在被压住时已经通知过战斗取消追踪，这里不需要再通知
        if self:IsTempTrack(bTreeClassification, hostId) then
            self._Model:RemoveTrackData(hostId, bTreeClassification)
        end
        return
    end
    local revertHostId, revertBTreeClassification = 0, 0
    if self:IsTempTrack(bTreeClassification, hostId) then
        self._Model:PopTrackData()
        self:NotifyFightTrackQuest(bTreeClassification, hostId, false, onTracked)
        revertHostId = self._Model:GetTrackQuestId()
        revertBTreeClassification = self._Model:GetTrackBTreeClassification()
    else
        self._SyncTracking = true
        if self._SyncTrackQuestId == hostId then
            self._SyncTrackQuestId = 0
        end
        local req = {
            ChangeTraceQuestId = 0
        }
        XNetwork.Call("DlcQuestTraceIdChangeRequest", req, function(res)
            self._SyncTracking = false
            if res.Code ~= XCode.Success then
                XUiManager.TipCode(res.Code)
                return
            end
            self._Model:PopTrackData()
            self:NotifyFightTrackQuest(bTreeClassification, hostId, false, onTracked)
            --出栈后栈顶可能变化，主动通知面板按新栈顶刷新
            self:_NotifyTrackUIDisplayChanged(self._Model:GetTrackBTreeClassification(), self._Model:GetTrackQuestId())
        end)
    end
    self:DispatchQuestUnTrack(bTreeClassification, hostId)
    if revertHostId > 0 then
        if self:IsTempTrack(revertBTreeClassification, revertHostId) == XMVCA.XBigWorldGamePlay:IsInstLevel() then
            self:NotifyFightTrackQuest(revertBTreeClassification, revertHostId, true)
            self:DispatchQuestTrack(revertBTreeClassification, revertHostId)
        end
    end
end

function XBigWorldQuestAgency:TryTrackDefault()
    if self._SyncTracking then
        return false
    end
    local curId = self._Model:GetTrackQuestId()
    -- 当前类型已经有追踪的任务了
    if curId and curId > 0 then
        return false
    end
    local list = self:GetDefaultTrackList()
    if XTool.IsTableEmpty(list) then
        return false
    end
    list = self:SortDefaultTrackList(list)
    self:TrackQuest(self.BTreeClassification.Quest, list[1])
    return true
end

function XBigWorldQuestAgency:SortDefaultTrackList(list)
    if XTool.IsTableEmpty(list) then
        return list
    end
    if #list == 1 then
        return list
    end
    
    table.sort(list, function(a, b) 
        --任务类型：优先级越低越先追踪
        local pA = self:GetQuestTypePriorityByQuestId(a)
        local pB = self:GetQuestTypePriorityByQuestId(b)
        if pA ~= pB then
            return pA < pB
        end
        pA = self:GetQuestTrackPriority(a)
        pB = self:GetQuestTrackPriority(b)
        if pA ~= pB then
            return pA > pB
        end
        return a < b
    end)
    
    return list
end

function XBigWorldQuestAgency:GetDefaultTrackList()
    local viewDict = self._Model:GetDisplayViewByBTreeClassification(self.BTreeClassification.Quest)
    if not viewDict then
        return table.empty
    end
    if not self._DefaultTrackIds then
        self._DefaultTrackIds = {}
    else
        table.clear(self._DefaultTrackIds)
    end
    local list = self._DefaultTrackIds
    for id, _ in pairs(viewDict) do
        if self:CheckQuestInProgress(id) and not self:IsLevelInstQuest(id) and self:IsDefaultTrackQuest(id) then
            list[#list + 1] = id
        end
    end
    return list
end

function XBigWorldQuestAgency:GetTrackQuestId()
    return self._Model:GetTrackQuestId()
end

function XBigWorldQuestAgency:GetTrackBTreeClassification()
    return self._Model:GetTrackBTreeClassification()
end

---@param bTreeClassification number
---@param hostId number
---@return XBWQuestViewData|nil
function XBigWorldQuestAgency:GetDisplayViewData(bTreeClassification, hostId)
    return self._Model:GetDisplayViewData(bTreeClassification, hostId)
end

function XBigWorldQuestAgency:GetBTreeClassificationByHostId(hostId)
    return self._Model:GetBTreeClassificationByHostId(hostId)
end

function XBigWorldQuestAgency:IsTrackQuest(questId)
    return self._Model:IsTrackQuest(questId)
end

--- 该任务是否正处于异步追踪请求(DlcQuestTraceIdChangeRequest)等待回包中
function XBigWorldQuestAgency:IsPendingTrackQuest(questId)
    if not questId or questId <= 0 then
        return false
    end
    return self._SyncTrackQuestId == questId
end

function XBigWorldQuestAgency:NotifyFightTrackQuest(bTreeClassification, hostId, enable, onTracked)
    if not hostId or hostId <= 0 then
        return
    end
    if bTreeClassification == self.BTreeClassification.Quest then
        local isLevelInst = self:IsLevelInstQuest(hostId)
        local isLevelInstScene = XMVCA.XBigWorldGamePlay:IsInstLevel()

        if isLevelInstScene ~= isLevelInst then
            return
        end

        if self:CheckNormalQuestFinish(hostId) then
            return
        end
    end

    local request = {
        BtId = 0,
        BtType = bTreeClassification,
        BtHostId = hostId,
        Enable = enable
    }
    XMVCA.X3CProxy:Send(Command.CMD_LEVEL_BT_SET_TRACK_ENABLE, request)
    if onTracked then
        onTracked()
    end
end

function XBigWorldQuestAgency:OnLevelPlayTrackStateChange(data)
    if not data then
        return
    end
    local hostId = data.LevelPlayId
    local enterOrLeave = data.EnterOrLeave
    if enterOrLeave then
        if hostId > 0 then
            self:TrackQuest(self.BTreeClassification.LevelPlay, hostId)
        else
            XLog.Error("追踪LevelPlay异常， LevelPlayId 无效, Id = ", hostId)
        end
    else
        self:UnTrackQuest(self.BTreeClassification.LevelPlay, hostId)
    end
end

function XBigWorldQuestAgency:OnBTreeDestroy(data)
    if not data then
        return
    end
    local btHostId, btType = data.BtHostId, data.BtType
    if self:IsTempTrack(btType, btHostId) then
        self:UnTrackQuest(btType, btHostId)
    end
    if btType == self.BTreeClassification.Quest then
        self:RemoveQuestRedPoint(btHostId)
    end
    self._Model:RemoveDisplayViewData(btType, btHostId)
    --C#树销毁后不再推送UIShowInfo，主动通知面板清空，避免残留
    self:_NotifyTrackUIDisplayChanged(btType, btHostId)
end

function XBigWorldQuestAgency:OnBTRollBackBegin(data)
    if not data then
        return
    end
    local btHostId, btType = data.BtHostId, data.BtType
    if self:IsTempTrack(btType, btHostId) then
        self:UnTrackQuest(btType, btHostId)
    end
    if btType == self.BTreeClassification.Quest then
        self:RemoveQuestRedPoint(btHostId)
    end
    self._Model:RemoveDisplayViewData(btType, btHostId)
    --回滚期间C#不推送UIShowInfo，主动通知面板清空，避免残留
    self:_NotifyTrackUIDisplayChanged(btType, btHostId)
end

function XBigWorldQuestAgency:OnBTRollBackEnd(data)
    if not data then
        return
    end
    local btHostId, btType = data.BtHostId, data.BtType
    if self:IsTempTrack(btType, btHostId) then
        self:TrackQuest(btType, btHostId)
    end
end

--- CMD_QUEST_UNDERTAKEN：仅新接取时推送(见X3CCommander领取演出的时序说明)
function XBigWorldQuestAgency:OnQuestUndertaken(data)
    if not data then
        return
    end
    self:_HandleQuestUndertaken(data)
    self:TryDispatchQuestReceiveOnUndertaken(data.Id)
end

--- 新接取与重新激活的公共处理(追踪/地图/红点)，不含领取演出
function XBigWorldQuestAgency:_HandleQuestUndertaken(data)
    local questId, state = data.Id, data.State
    if self:IsLevelInstQuest(questId) then
        -- 玩法 > 副本任务 > 箱庭任务，正在追踪玩法时不抢占
        if self:GetTrackBTreeClassification() ~= self.BTreeClassification.LevelPlay then
            self:TrackQuest(self.BTreeClassification.Quest, questId)
        end
    else
        self:PopupTaskObtain(questId, false, false)
        self:TryTrackDefault()
    end
    XMVCA.XBigWorldMap:UpdateQuestMapPinState(questId, state)

    XEventManager.DispatchEvent(EventId.EVENT_MESSAGE_QUEST_NOTIFY, questId)
    --更新红点
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_RED_POINT_REFRESH)
end

function XBigWorldQuestAgency:OnQuestRelaunch(data)
    if not data then
        return
    end
    --重新激活不是新接取，不播领取演出
    for _, quest in pairs(data) do
        self:_HandleQuestUndertaken(quest)
    end
end

function XBigWorldQuestAgency:OnQuestFinished(data)
    if not data then
        return
    end
    local questId = data[1]
    self:ClearPendingQuestReceive(questId)
    local currentTrackId = self:GetTrackQuestId()
    local unTrackId
    if currentTrackId == questId then
        unTrackId = questId
    end
    if unTrackId then
        local function TrackDefault()
            self:TryTrackDefault()
        end
        self:UnTrackQuest(self.BTreeClassification.Quest, questId, TrackDefault)
    end
    
    self:PopupTaskObtain(questId, true, false)
    --刷新界面，推进演出(快照制：任务完成不需要数据内容，空壳快照承载宿主Id)
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.QuestOpType.QuestFinish,
            self:SpawnQuestViewData(self.BTreeClassification.Quest, questId), 0)
    --更新红点
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_RED_POINT_REFRESH)
    --任务完成
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_FINISH)

    self._Model:RemoveDisplayViewData(self.BTreeClassification.Quest, questId)
    --展示缓存已移除，主动通知面板清空(取消追踪的网络回调可能晚于本通知)
    self:_NotifyTrackUIDisplayChanged(self.BTreeClassification.Quest, questId)
end

--region 事件通知(快照制：派发方Spawn并填充快照，所有权随事件移交HUD队列)

function XBigWorldQuestAgency:DispatchQuestTrack(bTreeClassification, hostId)
    local viewData = self:SpawnCurrentQuestViewData(bTreeClassification, hostId)
    if not viewData then
        --展示缓存尚未建立(如追踪先于CMD_QUEST_ALL_UI_SHOW_INFO到达)：退化为无内容快照，只刷任务标题
        viewData = self:SpawnQuestViewData(bTreeClassification, hostId)
    end
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.QuestOpType.QuestTrack, viewData, 0)
end

function XBigWorldQuestAgency:DispatchQuestUnTrack(bTreeClassification, hostId)
    --取消追踪不需要数据内容，空壳快照仅承载宿主Id(供队列做副本匹配/抵消判定)
    local viewData = self:SpawnQuestViewData(bTreeClassification, hostId)
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.QuestOpType.QuestUnTrack, viewData, 0)
end

--endregion 事件通知