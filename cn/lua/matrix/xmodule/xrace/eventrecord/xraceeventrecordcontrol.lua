---@class XRaceEventRecordControl : XControl 赛事事件记录
---@field private _Model XRaceModel
---@field private _MainControl XRaceControl
---@field private _RequestRateBlock XTriggerFrequencyBlock 小报请求冷却，冷却窗口内最多实际发起1次
local XRaceEventRecordControl = XClass(XControl, "XRaceEventRecordControl")

function XRaceEventRecordControl:OnInit()
    local XTriggerFrequencyBlock = require("XCommon/XTriggerFrequencyBlock")
    local requestCd = self._MainControl:GetConfigControl():GetEventRecordRequestCd()
    self._RequestRateBlock = XTriggerFrequencyBlock.New(requestCd, 1)
end

---监听网络层的事件记录到达通知，转为本Control事件总线上的界面刷新通知
---与Release中的RemoveAgencyEvent对称
function XRaceEventRecordControl:AddAgencyEvent()
    self._MainControl:AddEventListener(XMVCA.XRace.EventIds.EVENT_REPLY_GET_EVENT_RECORD,
        self._OnEventRecordsUpdated, self)
end

function XRaceEventRecordControl:RemoveAgencyEvent()
    self._MainControl:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_REPLY_GET_EVENT_RECORD,
        self._OnEventRecordsUpdated, self)
end

function XRaceEventRecordControl:OnRelease()
    self._RequestRateBlock = nil
    --界面注册在本Control事件总线上的监听，由基类Release中的Clear统一清理，此处无需处理
end

--region 小报请求

---拉取全量已发布的赛事事件记录；回包入库后由网络层派发 EVENT_REPLY_GET_EVENT_RECORD，消费方自行取数刷新
---本Control不自行预拉，由各调用方在需要数据时按需拉取：主界面打开时的自动弹出判定、小报界面打开时各拉一次
---此处不做重试；静默拉取失败仅表现为红点与自动弹出算不出来，不打扰玩家
---冷却期内不重复发起（压制“主界面自动判定 + 小报界面打开”撞在一起的重复拉取；时长读 RaceClientConfig 表 EventRecordRequestCD）：
---直接按成功回调，调用方取本地缓存判定（数据层增量合并，陈旧只会漏新内容）
---@param isSilent boolean|nil 静默拉取：失败不弹错误码，供非玩家主动触发的场景使用
---@param cb fun(isSuccess:boolean)|nil 回包入库后的回调，供“等数据就绪再判断是否弹窗”的场景使用；true 表示数据可用，含冷却期内直接取本地缓存的情况
---活动未开时没有回包可等，直接按失败回调，避免调用方一直挂着
function XRaceEventRecordControl:RequestEventRecords(isSilent, cb)
    if not XMVCA.XRace:GetIsOpen(true) then
        if cb then
            cb(false)
        end
        return
    end
    if not self._RequestRateBlock:CheckCanTrigger() then
        if cb then
            cb(true)
        end
        return
    end
    --记在发起点而非回包点：网络慢时两次请求仍会都发出去，记在回包会让冷却失效
    self._RequestRateBlock:TriggerRecord()
    self._MainControl:GetNetWorkControl():SendGetEventRecordRequest(isSilent, cb)
end

--endregion 小报请求

--region 数据读取

---@param raceId number
---@return XRaceEventRecordGroup|nil
function XRaceEventRecordControl:GetEventRecordsByRaceId(raceId)
    return self._Model:GetEventRecordsByRaceId(raceId)
end

---取事件记录分组的有序视图，按开赛时间降序；小报列表界面的数据源
---@return XRaceEventRecordGroup[]
function XRaceEventRecordControl:GetSortedEventRecordGroups()
    local currentRoundId = self:_GetViewableCurrentRoundId()
    local groups = {}
    for _, group in ipairs(self._Model:GetSortedEventRecordGroups(true)) do
        if self:_IsRecordGroupVisible(group, currentRoundId) then
            groups[#groups + 1] = group
        end
    end
    return groups
end

---取已开放预测或正在比赛的当前轮次；配置未到达时不查询依赖配置的状态
function XRaceEventRecordControl:_GetViewableCurrentRoundId()
    local roundId = self._MainControl:GetCurRound()
    if not XTool.IsNumberValid(roundId) or self._MainControl:IsAllMatchFinish() then
        return nil
    end
    local config = self._MainControl:GetEtcdRoundConfig(roundId)
    if not config or not config.StartTimeLong then
        return nil
    end
    local state = self._MainControl:GetCurRoundInfo().State
    if state == XEnumConst.Race.RoundState.Guess or state == XEnumConst.Race.RoundState.InProgress then
        return roundId
    end
end

---列表、默认选场和红点共用范围；显式指定未来场次不受此筛选限制
function XRaceEventRecordControl:_IsRecordGroupVisible(group, currentRoundId)
    return not XTool.IsTableEmpty(group.Records)
        and (group.RaceId == currentRoundId or self._MainControl:IsRoundFinished(group.RaceId))
end

---直接扫描排序缓存，回退查询不额外创建分组数组
function XRaceEventRecordControl:GetLatestEventRecordGroup()
    local currentRoundId = self:_GetViewableCurrentRoundId()
    for _, group in ipairs(self._Model:GetSortedEventRecordGroups(true)) do
        if self:_IsRecordGroupVisible(group, currentRoundId) then
            return group
        end
    end
end

---沿用今日时间范围；同日多个可见场次时取最早开赛的一场
---@return XRaceEventRecordGroup|nil 今天没有可见记录时为空
function XRaceEventRecordControl:GetTodayEventRecordGroup()
    local dayStartTime = XTime.GetSeverTodayFreshTime()
    local dayEndTime = XTime.GetSeverTomorrowFreshTime()
    local currentRoundId = self:_GetViewableCurrentRoundId()
    local todayGroup
    for _, group in ipairs(self._Model:GetSortedEventRecordGroups(true)) do
        local startTime = group.StartTimeLong
        if not startTime or startTime < dayStartTime then
            break
        end
        if startTime < dayEndTime and self:_IsRecordGroupVisible(group, currentRoundId) then
            todayGroup = group
        end
    end
    return todayGroup
end

---标题只判断实际场次日期，不以默认选中场次代替今日判断
function XRaceEventRecordControl:IsTodayEventRecord(raceId)
    local group = self:GetEventRecordsByRaceId(raceId)
    local startTime = group and group.StartTimeLong
    return startTime ~= nil and startTime >= XTime.GetSeverTodayFreshTime()
        and startTime < XTime.GetSeverTomorrowFreshTime()
end

--endregion 数据读取

--region 事件记录更新通知

---事件记录已存入Model：在本Control的事件总线上转发给界面，事件不带数据，由界面自行取数刷新
---界面只与本Control打交道：请求、监听、取消监听三个触点同在一处，不必再去认主Control的回包事件
function XRaceEventRecordControl:_OnEventRecordsUpdated()
    self:DispatchEvent(XMVCA.XRace.EventIds.EVENT_VIEW_REFRESH_EVENT_RECORD)
end

--endregion 事件记录更新通知

--region 红点

---该场次当前是否只能看到赛前内容：比赛没结束，或赛后记录还没下发
---红点判定、标记已读与界面展示阶段必须取同一个阶段，故规则只写在这里
---比赛结束不代表赛后记录已经到达，必须按缓存里实际有没有赛后内容判断，否则会把空赛后记成已读
---@param raceId number
---@return boolean
function XRaceEventRecordControl:IsOnlyBeforeViewable(raceId)
    if not self._MainControl:IsRoundFinished(raceId) then
        return true
    end
    return not self:HasAfterRecord(raceId)
end

---该场次缓存里是否已有赛后记录
---@param raceId number
---@return boolean
function XRaceEventRecordControl:HasAfterRecord(raceId)
    local group = self._Model:GetEventRecordsByRaceId(raceId)
    if not group or XTool.IsTableEmpty(group.Records) then
        return false
    end
    for _, record in ipairs(group.Records) do
        if not record.IsBefore then
            return true
        end
    end
    return false
end

---取最近一场“赛后内容已经可以看”的分组；自动弹出赛后小报用
---可见范围与小报列表一致，再要求该场赛后记录已下发
---只有赛前内容的场次（未结束或赛后未下发，如正在预测的当前轮）跳过继续往前找，否则赛后小报在新一轮开启后弹不出来
---@return XRaceEventRecordGroup|nil
function XRaceEventRecordControl:GetLatestAfterViewableGroup()
    local currentRoundId = self:_GetViewableCurrentRoundId()
    for _, group in ipairs(self._Model:GetSortedEventRecordGroups(true)) do
        if self:_IsRecordGroupVisible(group, currentRoundId)
            and not self:IsOnlyBeforeViewable(group.RaceId) then
            return group
        end
    end
    return nil
end

---指定比赛的某一阶段是否已读；供自动弹出判定复用同一套已读口径
---@param raceId number
---@param isBefore boolean
---@return boolean
function XRaceEventRecordControl:IsEventRecordRead(raceId, isBefore)
    return self._Model:IsEventRecordRead(raceId, isBefore)
end

---指定比赛的事件记录是否需要展示红点：当前可看内容还没读到就亮
---比赛结束后赛后记录解锁，已读等级不够，红点会重新亮起
---@param raceId number
---@return boolean
function XRaceEventRecordControl:IsShowRedPoint(raceId)
    return not self._Model:IsEventRecordRead(raceId, self:IsOnlyBeforeViewable(raceId))
end

---是否存在任意需要展示红点的事件记录
---遍历范围与小报列表界面一致：有记录的已结束场次及当前预测或比赛中的场次
---@return boolean
function XRaceEventRecordControl:IsShowAnyRedPoint()
    for _, group in ipairs(self:GetSortedEventRecordGroups()) do
        if self:IsShowRedPoint(group.RaceId) then
            return true
        end
    end
    return false
end

---把指定比赛当前可看到的阶段标记为已读
---Model侧按等级覆盖，重复调用安全；赛后已读隐含赛前已读
---界面按“优先定位赛前”打开时，赛后内容仍然一并展示，故已读阶段只看实际可看内容，与定位偏好无关
---@param raceId number
function XRaceEventRecordControl:MarkEventRecordRead(raceId)
    self._Model:SaveEventRecordReadState(raceId, self:IsOnlyBeforeViewable(raceId))
end

---清空全部已读记录，所有场次的小报红点重新亮起
function XRaceEventRecordControl:ClearEventRecordReadState()
    self._Model:ClearEventRecordReadState()
end

--endregion 红点

--region 聊天预览与入口

local ChatUiName = "UiChatServeMain"

--回调只引用主Model与标量状态，不引用已关闭界面或可能释放的Control
local function isReturnStateValid(model, state)
    if not state or model:GetEventRecordUiState() ~= state then
        return false
    end
    if state.PlayerId ~= XPlayer.Id or state.ActivityId ~= XMVCA.XRace:GetTitleActivityId() then
        model:ClearEventRecordUiState(state)
        return false
    end
    return true
end

function XRaceEventRecordControl:ConsumeUiState(uiName)
    local state = self._Model:GetEventRecordUiState()
    if isReturnStateValid(self._Model, state) then
        return self._Model:ConsumeEventRecordUiState(uiName)
    end
end

function XRaceEventRecordControl:GetChatTipsText()
    return self._MainControl:GetClientConfig("EventRecordChatTips") or ""
end

function XRaceEventRecordControl:GetLatestChatPreviewText()
    local chatList = XDataCenter.ChatManager.GetActivityChatList()
    local chatData = chatList and chatList[1]
    if not chatData then
        return ""
    end
    local format = self._MainControl:GetClientConfig("EventRecordChatFormat")
    if string.IsNilOrEmpty(format) then
        return ""
    end
    local name = XDataCenter.SocialManager.GetPlayerRemark(chatData.SenderId, chatData.NickName)
    local content = chatData.MsgType == ChatMsgType.Emoji and CS.XTextManager.GetText("EmojiText") or chatData.Content
    return string.format(format, name or "", content or "")
end

---当前是否存在指定小报界面前往聊天后的待返回状态（用于区分“跳聊天暂关”与“真正关闭小报”）
---@param uiName string
---@return boolean
function XRaceEventRecordControl:HasPendingChatReturn(uiName)
    local model = self._Model
    local state = model:GetEventRecordUiState()
    return isReturnStateValid(model, state) and state.UiName == uiName
end

---清空小报前往聊天后保存的待返回快照（用于上游宿主强制退出时切断关聊天重开小报回调）
function XRaceEventRecordControl:ClearPendingChatReturn()
    self._Model:ClearEventRecordUiState()
end

function XRaceEventRecordControl:OpenRaceChat(state)
    if not state or not XLuaUiManager.IsUiShow(state.UiName) or XLuaUiManager.IsUiShow(ChatUiName) then
        return false
    end
    local model = self._Model
    if isReturnStateValid(model, model:GetEventRecordUiState()) then
        return false
    end
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.SocialChat) then
        return false
    end
    if not XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.Activity, true) then
        return false
    end
    local activityId = XMVCA.XRace:GetTitleActivityId()
    if not XTool.IsNumberValid(activityId) then
        return false
    end
    --与聊天打开助手一致，先处理旧缓存，再注册本次返回流程
    if XLuaUiManager.IsUiLoad(ChatUiName) then
        XLuaUiManager.Remove(ChatUiName)
    end
    state.ActivityId = activityId
    state.PlayerId = XPlayer.Id
    if not model:SaveEventRecordUiState(state) then
        return false
    end
    local returnRequested = false
    XLuaUiManager.CloseWithCallback(state.UiName, function()
        if not isReturnStateValid(model, state) then
            return
        end
        XLuaUiManager.OpenWithCloseCallback(ChatUiName, function()
            if returnRequested or not isReturnStateValid(model, state) then
                return
            end
            if XLuaUiManager.IsUiShow(state.UiName) then
                model:ClearEventRecordUiState(state)
                return
            end
            returnRequested = true
            local todayUiName = "UiRacePopupEventRecordToday"
            if state.UiName == todayUiName then
                XLuaUiManager.OpenWithCloseCallback(state.UiName, function()
                    if self:HasPendingChatReturn(todayUiName) then
                        return
                    end
                    if XLuaUiManager.IsUiShow("UiRaceMain") then
                        self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_AUTO_POPUP_MAIN_FINISHED)
                    elseif XLuaUiManager.IsUiShow("UiRacePredict") then
                        self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_AUTO_POPUP_PREDICT_FINISHED)
                    end
                end)
            else
                XLuaUiManager.Open(state.UiName)
            end
        end, false, {
            ChannelType = ChatChannelType.Activity,
        })
    end)
    return true
end

--endregion 聊天预览与入口

return XRaceEventRecordControl
