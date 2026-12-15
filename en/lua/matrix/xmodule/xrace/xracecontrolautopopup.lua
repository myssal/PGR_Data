---@type XRaceControl 自动弹窗部分类：竞猜结算与小报的自动弹出判定、请求与打开
local XRaceControl = XClassPartial("XRaceControl")

--region 自动弹出常量

local PredictSettlementUiName = "UiRaceFightPredictSettlement"
local EventRecordTodayUiName = "UiRacePopupEventRecordToday"
local MainUiName = "UiRaceMain"
local PredictUiName = "UiRacePredict"
local AutoSettlementRequestDelay = 1000 --毫秒；本地无结算数据时延迟发请求，避开主界面启用同帧的其他竞猜结果请求

--endregion 自动弹出常量

--region 自动弹出流程状态

---主界面的结算与赛后小报每次打开都重新检查，无需在此重置判定状态；
---但在飞的结算请求要取消，界面已销毁后再发请求没有意义
function XRaceControl:ResetAutoPopupState()
    self._IsAutoPredictRecordChecked = false
    self:_CancelAutoSettlementRequest()
end

---取消在飞的自动结算请求定时器；未排程时为空操作
function XRaceControl:_CancelAutoSettlementRequest()
    XScheduleManager.UnSchedule(self._AutoSettlementTimer)
    self._AutoSettlementTimer = nil
end

---竞猜页面每次进入只检查一次赛前小报，离开后重新允许检查
function XRaceControl:ResetAutoPredictRecordState()
    self._IsAutoPredictRecordChecked = false
end

--endregion 自动弹出流程状态

--region 主界面自动弹出入口

---主界面启用：先查未看过的竞猜结算，有则弹结算并结束，没有再查未读的赛后小报
---每次打开主界面都重新检查；结算弹出后该场即记为已看过，下次回到主界面自然落到小报分支
function XRaceControl:CheckMainAutoPopup()
    local roundId = self:GetAutoSettlementRoundId()
    if XTool.IsNumberValid(roundId) then
        self:_TryOpenAutoPredictSettlement(roundId)
        return
    end
    self:_TryOpenAutoAfterEventRecord()
end

---竞猜页面进入：查最新小报的赛前是否看过，没看过就弹出并定位赛前
function XRaceControl:CheckPredictAutoPopup()
    if self._IsAutoPredictRecordChecked then
        return
    end
    self._IsAutoPredictRecordChecked = true
    self:_TryOpenAutoBeforeEventRecord()
end

--endregion 主界面自动弹出入口

--region 自动竞猜结算

---取最近一场“已结束、玩家实际参与过、结算还没看过”的比赛
---由新到旧遍历，已看过的继续往前找，直到找到一场未看过的
---@return number|nil 没有候选时为空
function XRaceControl:GetAutoSettlementRoundId()
    local sortRoundIds = self._Model:GetSortRoundId()
    for i = #sortRoundIds, 1, -1 do
        local roundId = sortRoundIds[i]
        if self:IsRoundFinished(roundId) and self:IsJoinedRoundGuess(roundId)
            and not self:IsRoundSettlementViewed(roundId) then
            return roundId
        end
    end
    return nil
end

---玩家是否在该场实际提交过预测：以玩家存档里的提交记录为准
---派生竞猜数据会为未参与的题目补条目，不能用来判断参与
---@param roundId number
---@return boolean
function XRaceControl:IsJoinedRoundGuess(roundId)
    local roundGuessDict = self._Model:GetBasePlayerData().RoundGuessDict
    local info = roundGuessDict and roundGuessDict[roundId]
    return info ~= nil and not XTool.IsTableEmpty(info.RaceRoundGuessInfoDict)
end

---打开该场结算：本地已有结算数据直接打开，没有则延迟请求后再打开
---@param roundId number 已判定出的待弹结算场次
function XRaceControl:_TryOpenAutoPredictSettlement(roundId)
    if self:IsExistGuessResultData(roundId) then
        self:_OpenAutoPredictSettlement(roundId)
        return
    end
    self:_ScheduleAutoSettlementRequest(roundId)
end

---延迟发起该场结算数据请求，回包后再走打开流程
---每次排程前先取消在飞的那次：主界面每次启用都会重新判定，重复进出不叠加定时器
---@param roundId number 已判定出的待弹结算场次
function XRaceControl:_ScheduleAutoSettlementRequest(roundId)
    self:_CancelAutoSettlementRequest()
    self._AutoSettlementTimer = XScheduleManager.ScheduleOnce(function()
        self._AutoSettlementTimer = nil
        self:RequestGuessSingleRoundResult(roundId, function()
            self:_OpenAutoPredictSettlement(roundId)
        end)
    end, AutoSettlementRequestDelay)
end

---打开结算界面；延迟与回包期间玩家可能已离开主界面或已打开结算，故打开前复核
---复核不通过时不做任何已查看标记，该场次保持未查看态，下次回到主界面重新弹出
---（届时结算数据已在本地，直接走打开分支，不再请求）
---@param roundId number 已判定出的待弹结算场次
function XRaceControl:_OpenAutoPredictSettlement(roundId)
    if not XLuaUiManager.IsUiShow(MainUiName) or XLuaUiManager.IsUiShow(PredictSettlementUiName) then
        return
    end
    self:SetSettleParam(false)
    XLuaUiManager.Open(PredictSettlementUiName, roundId, false, nil, nil, true)
end

--endregion 自动竞猜结算

--region 自动小报

---取最近一场“有赛后内容可看且赛后还没看过”的小报场次
---只认最新一条有赛后内容的候选；已看过就不弹，不再往前回退找更旧的
---@return number|nil
function XRaceControl:GetAutoAfterEventRecordRaceId()
    local eventRecordControl = self:GetEventRecordControl()
    local group = eventRecordControl:GetLatestAfterViewableGroup()
    if not group or eventRecordControl:IsEventRecordRead(group.RaceId, false) then
        return nil
    end
    return group.RaceId
end

---取最新一场“赛前还没看过”的小报场次
---只认最新一条可看候选；已看过赛前就不弹，不再往前回退找更旧的
---@return number|nil
function XRaceControl:GetAutoBeforeEventRecordRaceId()
    local eventRecordControl = self:GetEventRecordControl()
    local group = eventRecordControl:GetLatestEventRecordGroup()
    if not group or eventRecordControl:IsEventRecordRead(group.RaceId, true) then
        return nil
    end
    return group.RaceId
end

---自动结算关闭回到主界面：补拉一次小报再查赛后未读
---拉取失败（含活动未开的同步失败回调）时不拿本地旧数据判定，与静默拉取“算不出来就不弹”的口径一致
function XRaceControl:_TryOpenAutoAfterEventRecord()
    self:GetEventRecordControl():RequestEventRecords(true, function(isSuccess)
        if not isSuccess then
            return
        end
        if not XLuaUiManager.IsUiShow(MainUiName) or XLuaUiManager.IsUiShow(EventRecordTodayUiName) then
            return
        end
        local raceId = self:GetAutoAfterEventRecordRaceId()
        if not XTool.IsNumberValid(raceId) then
            return
        end
        --赛后优先：定位到赛后内容，赛前赛后一并展示
        XLuaUiManager.Open(EventRecordTodayUiName, false, nil, raceId)
    end)
end

---进入竞猜页面：补拉一次小报再查赛前未读
---拉取失败时同上不弹；本次进入已记为检查过，离开竞猜页面再进时重试
function XRaceControl:_TryOpenAutoBeforeEventRecord()
    self:GetEventRecordControl():RequestEventRecords(true, function(isSuccess)
        if not isSuccess then
            return
        end
        if not XLuaUiManager.IsUiShow(PredictUiName)
            or XLuaUiManager.IsUiShow(EventRecordTodayUiName) then
            return
        end
        local raceId = self:GetAutoBeforeEventRecordRaceId()
        if not XTool.IsNumberValid(raceId) then
            return
        end
        --赛前优先：有赛后也一并展示，只是初始滚动定位在赛前
        XLuaUiManager.Open(EventRecordTodayUiName, true, nil, raceId)
    end)
end

--endregion 自动小报

--region 模块导出

return XRaceControl

--endregion 模块导出
