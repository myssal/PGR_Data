local XFubenActivityAgency = require("XModule/XBase/XFubenActivityAgency")
local TitleRequestTimeout = 15000 --毫秒；编码/解码失败时网络层不一定回调，避免永久锁住操作
local TitleRefreshDelay = 500 --毫秒；与Race协议限频保持一致
local ChampionTitleLevel = 2 --支持队伍头衔达到该等级时改用冠军样式展示
local ChatNameplateRankDescFormat = "ChatNameplateRankDescFormat"
local RoundNameFormatIndex = 1
local RoundSubTitleFormatIndex = 2
local RoundRankFormatIndex = 3
local ChatNameplateDetailFirstLimitIndex = 1
local ChatNameplateDetailSecondLimitIndex = 2
local MainUiName = "UiMain"
local RaceMainUiName = "UiRaceMain"
local ChatUiName = "UiChatServeMain"
local ToastHallUiName = "UiRaceToastHall"
local ToastHallChatUiName = "UiRaceToastHallChat"

---@class XRaceChatNameplateIcon
---@field Icon string 铭牌图标路径
---@field IsChampion boolean 是否使用冠军样式

---@class XRaceChatNameplateDetail
---@field Icon string 铭牌图标路径
---@field IsChampion boolean 是否使用冠军样式
---@field Name string 铭牌名称
---@field Desc string 铭牌描述

---@class XRaceTitleWearState
---@field IsOwned boolean 当前铭牌是否已拥有且配置有效
---@field IsPermanent boolean 是否为Type=1/2强制穿戴铭牌
---@field IsManual boolean 是否允许手动穿戴
---@field IsWorn boolean 当前是否已穿戴
---@field Count number 已穿戴的有效手动铭牌数量
---@field Limit number|nil 配置的手动穿戴上限，nil表示配置无效
---@field IsFull boolean 是否达到上限

---@class XRaceAgency : XFubenActivityAgency
---@field private _Model XRaceModel
---@field public EventIds XRaceEventId
---@field public Enum XRaceEnum
---@field public Util XRaceUtil
---@field private _TitleSyncRequest table|nil 当前铭牌全量请求
---@field private _ChatRoundResultRequest table|nil 当前聊天铭牌比赛结果请求
---@field private _ChatRoundResultSequence number 已发起的比赛结果请求序号
---@field private _ChatRoundResultAppliedSequence number 已应用的比赛结果请求序号
---@field private _TitleWearRequest table|nil 当前铭牌穿戴请求
---@field private _TitleRefreshTimer number|nil 合并增量通知后的刷新计时器
---@field private _IsTitleRefreshPending boolean 是否有查询需求等待穿戴请求结束
---@field private _WaitTimers table<number,number> 各播报类型对应的下一档倒计时定时器Id
---@field private _MainTipRecheckTimer number|nil 关闭聊天后延1帧复检主横幅的定时器Id
---@field private _TipUiNameMap table<number,string> 播报类型到横幅UI名的只读映射
---@field private _IsRunningMatch boolean|nil 比赛是否进行中
---@field private _TipShowDict table|nil 各场景的播报显示状态
---@field private _ChatChannelBoundGroupId number|nil 已绑定的活动聊天频道分组Id，用于去重与活动轮替时解绑旧组
---@field private _IsOpeningMain boolean OpenMain 两跳协议请求是否在途（防连点重复打开主界面）
local XRaceAgency = XClass(XFubenActivityAgency, "XRaceAgency")

function XRaceAgency:OnInit()
    self.EventIds = require("XModule/XRace/XRaceEventId")
    self.Enum = require("XModule/XRace/XRaceEnum")
    self.Util = require("XModule/XRace/XRaceUtil")
    self._WaitTimers = {}
    self._MainTipRecheckTimer = nil
    self._TipUiNameMap = {
        [XEnumConst.Race.Tip.Main] = ToastHallUiName,
        [XEnumConst.Race.Tip.Chat] = ToastHallChatUiName,
    }
    self._IsTitleRefreshPending = false
    self._ChatRoundResultSequence = 0
    self._ChatRoundResultAppliedSequence = 0
    self:RegisterActivityAgency()
    self._ActivityAgency = self:AddSubAgency(require("XModule/XRace/XRaceActivityAgency"))
end

---@return XRaceActivityAgency
function XRaceAgency:GetActivityAgency()
    return self._ActivityAgency
end

function XRaceAgency:InitRpc()
    XRpc.NotifyRaceTitleInfo = handler(self, self.NotifyRaceTitleInfo)
    XRpc.NotifyRaceTitleWearChange = handler(self, self.NotifyRaceTitleWearChange)
    XRpc.NotifyRacePlayerDataDb = handler(self, self.NotifyRacePlayerDataDb)
    XRpc.NotifyRaceRoundConfig = handler(self, self.NotifyRaceRoundConfig) --RaceRound表被放到etcd里面（热更） 客户端读不到 由服务端下发
    XRpc.NotifyRaceRoundStart = handler(self, self.NotifyRaceRoundStart)
    XRpc.NotifyRaceRoundEnd = handler(self, self.NotifyRaceRoundEnd)
end

function XRaceAgency:InitEvent()
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UIMAIN_ENABLE, self.CheckOpenMainTip, self)
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UIMAIN_DISABLE, self.CloseMainTip, self)
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UICHAT_ENABLE, self.CheckOpenChatTip, self)
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UICHAT_DISABLE, self.CloseChatTip, self)
end

function XRaceAgency:RemoveEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_ENABLE, self.CheckOpenMainTip, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_DISABLE, self.CloseMainTip, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UICHAT_ENABLE, self.CheckOpenChatTip, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UICHAT_DISABLE, self.CloseChatTip, self)
end

function XRaceAgency:ResetAll()
    self:_CancelTitleRequests()
    self._ChatRoundResultSequence = self._ChatRoundResultSequence + 1
    self._ChatRoundResultAppliedSequence = self._ChatRoundResultSequence
    if self._ChatRoundResultRequest then
        XScheduleManager.UnSchedule(self._ChatRoundResultRequest.Timer)
        self._ChatRoundResultRequest = nil
    end
    for _, timerId in pairs(self._WaitTimers) do
        XScheduleManager.UnSchedule(timerId)
    end
    self._WaitTimers = {}
    self:_CancelMainTipRecheckTimer()
    self._ChatChannelBoundGroupId = nil
end

----------public start----------

function XRaceAgency:GetCurrentConfig()
    if not self._Model.ActivityId then
        return nil
    end
    return self._Model:GetActivityById(self._Model.ActivityId)
end

function XRaceAgency:IsInActivity()
    local activity = self:GetCurrentConfig()
    if activity then
        return XFunctionManager.CheckInTimeByTimeId(activity.TimeId) and self._Model:IsExistEtcdConfig()
    end
    return false
end

function XRaceAgency:OpenMain()
    if self._IsOpeningMain then
        return
    end
    self._IsOpeningMain = true
    local emptyReq = {}
    XNetwork.Call("RaceGetMainPlainRequest", emptyReq, function(res)
        if res.Code ~= XCode.Success then
            self._IsOpeningMain = false
            XUiManager.TipCode(res.Code)
            return
        end
        self._Model:UpdateBasePlayerData(res.RaceDataDb, res.RoundId)
        self:_TryBindActivityChatChannel()
        self:_DispatchRaceDataChanged()
        local activityId = self:GetTitleActivityId()
        local playerId = XPlayer.Id
        local sequence = self:BeginChatRoundResultRequest()
        XNetwork.Call("RaceGetAllRoundResultRequest", emptyReq, function(roundRes)
            self._IsOpeningMain = false
            if roundRes.Code ~= XCode.Success then
                XUiManager.TipCode(roundRes.Code)
                return
            end
            self._Model:UpdateAllRoundResult(roundRes)
            self:PublishChatRoundResults(roundRes, activityId, playerId, sequence)
            XLuaUiManager.Open("UiRaceMain")
        end)
    end)
end

function XRaceAgency:IsGamePlaying()
    local roundId = self._Model:GetCurRound()
    if roundId ~= -1 then
        local etcd = self._Model:GetEtcdRoundConfig(roundId)
        if etcd then
            return etcd.StartTimeLong < XTime.GetServerNowTimestamp()
        end
    end
    return false
end

---@return RaceRoundInfo|nil 未收到轮次配置时返回 nil
function XRaceAgency:GetCurRoundInfo()
    if self._Model:IsAllMatchFinish() then
        return { State = XEnumConst.Race.RoundState.End }
    end
    local roundId = self._Model:GetCurRound()
    local etcd = self._Model:GetEtcdRoundConfig(roundId)
    if not etcd then
        return nil
    end
    local info = {
        Etcd = etcd,
        Round = self._Model:GetRaceRoundById(roundId),
    }
    local nowTime = XTime.GetServerNowTimestamp()
    if etcd.StartTimeLong >= nowTime then
        info.LeftTime = etcd.StartTimeLong - nowTime
        info.State = XEnumConst.Race.RoundState.Guess
    else
        info.State = XEnumConst.Race.RoundState.InProgress
    end
    return info
end

function XRaceAgency:GetRaceStartTime()
    local roundId = self._Model:GetCurRound()
    if roundId == -1 then
        return -1
    end
    local etcd = self._Model:GetEtcdRoundConfig(roundId)
    if not etcd then
        return -1
    end
    return etcd.StartTimeLong
end

--endregion

----------public end----------

----------副本扩展----------

function XRaceAgency:ExOpenMainUi()
    if not self:GetIsOpen() then
        return false
    end
    -- 打开主界面
    self:OpenMain()
    return true
end

function XRaceAgency:ExCheckInTime()
    if not self.Super.ExCheckInTime(self) then
        return false
    end
    local timeId = self:GetActivityTimeId()
    return XFunctionManager.CheckInTimeByTimeId(timeId)
end

function XRaceAgency:ExGetProgressTip()
    return ""
end

function XRaceAgency:ExGetRunningTimeStr()
    local isInGameTime = self:CheckActivityIsInGameTime()
    if isInGameTime then
        local timeId = self:GetActivityTimeId()
        local gameEndTime = XFunctionManager.GetEndTimeByTimeId(timeId)
        local gameTime = gameEndTime - XTime.GetServerNowTimestamp()
        local timeStr = XUiHelper.GetTime(gameTime, XUiHelper.TimeFormatType.ACTIVITY)
        return XUiHelper.GetText("RaceResetTime", timeStr)
    else
        return XUiHelper.GetText("RaceActivityEnd")
    end
end

function XRaceAgency:ExGetRightMidCustomText()
    if not self:GetIsOpen(true) then
        return nil
    end
    local roundId = self._Model:GetCurRound()
    if roundId == -1 then
        return nil
    end
    local etcd = self._Model:GetEtcdRoundConfig(roundId)
    local leftTime = etcd.StartTimeLong - XTime.GetServerNowTimestamp()
    if leftTime <= 0 then
        return XUiHelper.GetText("RaceRightMidRunning")
    end
    local leftMinute = math.ceil(leftTime / 60)
    if leftMinute > self._Model:GetMainRightMidShowTime() then
        return nil
    end
    return XUiHelper.GetText("RaceRightMidStartTime", leftMinute)
end

---活动是否开启
function XRaceAgency:GetIsOpen(noTips)
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Race, false, noTips) then
        return false
    end
    if not self:IsInActivity() then
        if not noTips then
            XUiManager.TipText("CommonActivityNotStart")
        end
        return false
    end
    return true
end

function XRaceAgency:GetActivityTimeId()
    return self._Model:GetActivityTimeIdById(self._Model.ActivityId)
end

---聊天气泡用赛事铭牌显示数据。
---只输出图标与样式，不输出配置行，避免冠军判定等赛事规则外泄到聊天模块。
---@param raceTitle table|nil 服务器XRaceTitle快照
---@return XRaceChatNameplateIcon[] 顺序即显示顺序，无可显示项时为空表
function XRaceAgency:ExGetChatNameplateIcons(raceTitle)
    local icons = {}
    local configs = self._Model:GetTitleConfigsBySnapshot(raceTitle)
    for _, config in ipairs(configs) do
        if not string.IsNilOrEmpty(config.Icon) then
            icons[#icons + 1] = {
                Icon = config.Icon,
                IsChampion = config.Type == self.Enum.TitleType.SupportTeam and config.Level == ChampionTitleLevel,
            }
        end
    end
    return icons
end

---获取聊天铭牌详情配置的两个限制值。
---@return number|nil 第一个限制值
---@return number|nil 第二个限制值
function XRaceAgency:GetChatNameplateDetailLimit()
    local config = self._Model:GetClintConfigById("ChatNameplateDetailLimit")
    if not config or not config.Values then
        return nil, nil
    end
    return tonumber(config.Values[ChatNameplateDetailFirstLimitIndex]), tonumber(config.Values[ChatNameplateDetailSecondLimitIndex])
end

---聊天气泡铭牌详情显示数据。
---与ExGetChatNameplateIcons各自独立，两边的冠军判定互不牵连，
---但同样跳过无图标的配置行，保证详情与气泡上显示的铭牌一一对应。
---@param raceTitle table|nil 服务器XRaceTitle快照
---@return XRaceChatNameplateDetail[] 顺序即显示顺序，依次为支持队伍、竞猜、可佩戴头衔
function XRaceAgency:ExGetChatNameplateDetails(raceTitle)
    local details = {}
    local configs = self._Model:GetTitleConfigsBySnapshot(raceTitle)
    for _, config in ipairs(configs) do
        if not string.IsNilOrEmpty(config.Icon) then
            details[#details + 1] = {
                Icon = config.Icon,
                IsChampion = config.Type == self.Enum.TitleType.SupportTeam and config.Level == ChampionTitleLevel,
                Name = config.Name or "",
                Desc = self:_GetChatNameplateDesc(config),
            }
        end
    end
    return details
end

---@param config XTableRaceTitle
---@return string
function XRaceAgency:_GetChatNameplateDesc(config)
    if config.Type ~= self.Enum.TitleType.Wear then
        return config.Desc or ""
    end
    local roundId, rank = self._Model:GetLatestCharacterRaceRank(config.CharacterId, self:GetTitleActivityId(), XPlayer.Id)
    if not roundId or not rank then
        return ""
    end
    local round = self._Model:GetRaceRoundById(roundId)
    local formatConfig = self._Model:GetClintConfigById(ChatNameplateRankDescFormat)
    if not round or not formatConfig then
        return ""
    end
    local values = formatConfig.Values
    local name = (round.Name or ""):match("^%s*(.-)%s*$")
    local subTitle = (round.SubTitle or ""):match("^%s*(.-)%s*$")
    local fragments = {}
    if name ~= "" then
        fragments[#fragments + 1] = string.format(values[RoundNameFormatIndex], name)
    end
    if subTitle ~= "" then
        fragments[#fragments + 1] = string.format(values[RoundSubTitleFormatIndex], subTitle)
    end
    fragments[#fragments + 1] = string.format(values[RoundRankFormatIndex], rank)
    return table.concat(fragments)
end

---生成比赛结果请求序号，防止较早发出的回包覆盖新数据。
function XRaceAgency:BeginChatRoundResultRequest()
    self._ChatRoundResultSequence = self._ChatRoundResultSequence + 1
    return self._ChatRoundResultSequence
end

---接收已确认活动及玩家归属的比赛结果，并通知聊天详情刷新。
function XRaceAgency:PublishChatRoundResults(response, activityId, playerId, sequence)
    if not activityId or activityId ~= self:GetTitleActivityId() or playerId ~= XPlayer.Id
        or sequence <= self._ChatRoundResultAppliedSequence then
        return
    end
    self._ChatRoundResultAppliedSequence = sequence
    self._Model:UpdateChatRoundResults(response.Results, activityId, playerId)
    self:_DispatchRaceDataChanged()
end

---打开聊天铭牌详情时请求比赛结果，在途请求由后续打开复用。
function XRaceAgency:RequestChatRoundResults()
    local activityId = self:GetTitleActivityId()
    if not activityId then
        return
    end
    local current = self._ChatRoundResultRequest
    if current then
        if current.ActivityId == activityId and current.PlayerId == XPlayer.Id then
            return
        end
        XScheduleManager.UnSchedule(current.Timer)
    end
    local request = { ActivityId = activityId, PlayerId = XPlayer.Id, Sequence = self:BeginChatRoundResultRequest() }
    self._ChatRoundResultRequest = request
    local function finish(response)
        if self._ChatRoundResultRequest ~= request then
            return
        end
        XScheduleManager.UnSchedule(request.Timer)
        self._ChatRoundResultRequest = nil
        local isCurrent = request.ActivityId == self:GetTitleActivityId() and request.PlayerId == XPlayer.Id
        if isCurrent and response and response.Code == XCode.Success then
            self:PublishChatRoundResults(response, request.ActivityId, request.PlayerId, request.Sequence)
        elseif isCurrent and response and request.Sequence > self._ChatRoundResultAppliedSequence then
            XUiManager.TipCode(response.Code)
        end
    end
    request.Timer = XScheduleManager.ScheduleOnce(function() finish(nil) end, TitleRequestTimeout)
    XNetwork.Call("RaceGetAllRoundResultRequest", {}, finish, nil, function() finish(nil) end, function() finish(nil) end)
end

---检查是否处于活动的游戏时间
function XRaceAgency:CheckActivityIsInGameTime()
    local timeId = self:GetActivityTimeId()
    return XFunctionManager.CheckInTimeByTimeId(timeId)
end

function XRaceAgency:FinishFight(settleData)

end

----------副本扩展 end----------

----------private start----------

---尝试绑定本活动的聊天频道分组。
---"该不该加入某个分组"由本模块判断：活动是否开启、本活动配了哪个分组，聊天模块不代为决定。
---活动真正开启必然伴随赛事数据下发，因此以"收到数据并写入"为触发时机，
---开启判定复用GetIsOpen(包含功能开放、配表时间与etcd下发三重条件)，避免活动未开启时空发订阅请求。
---NotifyRacePlayerDataDb与NotifyRaceRoundConfig各只提供开启条件的一部分且到达顺序不保证，
---故两处都要触发，由已绑定的分组Id去重保证只绑定一次
function XRaceAgency:_TryBindActivityChatChannel()
    local boundGroupId = self._ChatChannelBoundGroupId

    --被动回包时机不弹"活动未开启"提示
    if not self:GetIsOpen(true) then
        --活动已结束：主动解绑，不必等聊天频道配表TimeId到期
        if boundGroupId then
            self._ChatChannelBoundGroupId = nil
            XDataCenter.ChatManager.DeactivateActivityChannelGroup(boundGroupId)
        end
        return
    end

    local activity = self:GetCurrentConfig()
    local groupId = activity and activity.ChatGroupId
    --本活动没有配置聊天频道分组：不发任何订阅请求
    if not XTool.IsNumberValid(groupId) then
        if boundGroupId then
            self._ChatChannelBoundGroupId = nil
            XDataCenter.ChatManager.DeactivateActivityChannelGroup(boundGroupId)
        end
        return
    end

    --活动轮替到新分组：先退旧组，避免两个活动的消息同时落进活动页签
    if boundGroupId and boundGroupId ~= groupId then
        XDataCenter.ChatManager.DeactivateActivityChannelGroup(boundGroupId)
    end

    --不再因 boundGroupId == groupId 提前短路：由 XChatActivityChannel:_AlignGroup 内部做幂等收敛，
    --确保首次因网络失败或频道未到开放时间未订上时，后续进入可自动补订
    self._ChatChannelBoundGroupId = groupId
    XDataCenter.ChatManager.ActivateActivityChannelGroup(groupId)
end

function XRaceAgency:NotifyRacePlayerDataDb(data)
    self._Model:NotifyRacePlayerDataDb(data)
    self:_TryBindActivityChatChannel()
    self:_DispatchRaceDataChanged()
    if self._Model:GetEtcdRoundConfigs() then
        self:CheckOpenMainTip()
    end
end

function XRaceAgency:NotifyRaceRoundConfig(data)
    self._Model:NotifyRaceRoundConfig(data)
    self:_TryBindActivityChatChannel()
    self:_DispatchRaceDataChanged()
    if self._Model:GetCurRound() then
        self:CheckOpenMainTip()
    end
    XEventManager.DispatchEvent(XEventId.EVENT_RACE_TIME_UPDATE)
end

function XRaceAgency:IsRunninghMatch()
    if self._IsRunningMatch == nil then
        return XTime.GetServerNowTimestamp() >= self:GetRaceStartTime()
    end
    return self._IsRunningMatch
end


function XRaceAgency:NotifyRaceRoundStart(data)
    if not self:GetIsOpen(true) then
        return
    end
    self._IsRunningMatch = true
    self._Model:NotifyRaceRoundStart(data)
    XEventManager.DispatchEvent(XEventId.EVENT_RACE_GAME_START)
end

function XRaceAgency:NotifyRaceRoundEnd(data)
    if not self:GetIsOpen(true) then
        return
    end
    self._IsRunningMatch = false
    self._Model:SetRoleRandomSite(nil)
    -- 本场已结束，立刻关闭当前循环/残留的直播横幅与定时器
    self:CloseTip(XEnumConst.Race.Tip.Main)
    self:CloseTip(XEnumConst.Race.Tip.Chat)
    -- 只有"直播场景内"才走局内结算；回放/本地场景 IsInMatchScene 也是 true，
    -- 但直播结束不能被它们吞掉——否则跳过下面的局外刷新，主界面仍认为"比赛中"，再点观赛撞上已结束的直播→直播异常
    if self._Model:IsInMatchScene() and self._Model:GetMatchMode() == XEnumConst.Race.GameMode.LiveStream then
        XEventManager.DispatchEvent(XEventId.EVENT_RACE_GAME_END_IN_SCENE, data.RoundId)
        return --走局内的结算逻辑
    end
    local activityId = self:GetTitleActivityId()
    local playerId = XPlayer.Id
    local sequence = self:BeginChatRoundResultRequest()
    XNetwork.CallWithAutoHandleErrorCode("RaceGetAllRoundResultRequest", {}, function(res)
        self._Model:UpdateAllRoundResult(res)
        self:PublishChatRoundResults(res, activityId, playerId, sequence)
        -- 玩家还在场景内（比如看回放）：只刷新数据，不派发"局外结束"事件——否则 EndGame 会把结算界面强拉到回放上
        if self._Model:IsInMatchScene() then
            return
        end
        XEventManager.DispatchEvent(XEventId.EVENT_RACE_GAME_END, data.RoundId)
        -- 轮次推进到下一场后，若玩家正停留在 UiMain 或合法聊天界面，自动衔接下一场播报定时链
        self:CheckTip(XEnumConst.Race.Tip.Main)
        self:CheckTip(XEnumConst.Race.Tip.Chat)
    end)
end

--region 飘字

---校验当前界面上下文是否允许展示指定类型的赛马横幅：
---Tip.Main 仅限 UiMain 顶层；Tip.Chat 仅限在 UiMain 或 Race 模块内打开的 UiChatServeMain 顶层
---@param tipType number
---@return boolean
function XRaceAgency:IsCanShowTip(tipType)
    if tipType == XEnumConst.Race.Tip.Main then
        if XLuaUiManager.IsUiShow(ChatUiName) or XLuaUiManager.IsUiPushing(ChatUiName) then
            return false
        end
        if XLuaUiManager.IsTopUiShow(MainUiName) then
            return true
        end
        return XLuaUiManager.GetTopUiName() == ToastHallUiName and XLuaUiManager.IsUiShow(MainUiName)
    elseif tipType == XEnumConst.Race.Tip.Chat then
        -- 仅允许从 UiMain 或 Race 相关界面（UiRaceMain 已加载在栈内）打开的聊天界面展示横幅
        if not XLuaUiManager.IsUiShow(MainUiName) and not XLuaUiManager.IsUiLoad(RaceMainUiName) then
            return false
        end
        if XLuaUiManager.IsTopUiShow(ChatUiName) then
            return true
        end
        return XLuaUiManager.GetTopUiName() == ToastHallChatUiName and XLuaUiManager.IsUiShow(ChatUiName)
    end
    return false
end

---@param tipType number
---@return string|nil
function XRaceAgency:_GetTipUiName(tipType)
    return self._TipUiNameMap and self._TipUiNameMap[tipType]
end

---@param tipType number
function XRaceAgency:_CancelTipTimer(tipType)
    local timer = self._WaitTimers[tipType]
    if timer then
        XScheduleManager.UnSchedule(timer)
        self._WaitTimers[tipType] = nil
    end
end

function XRaceAgency:_CancelMainTipRecheckTimer()
    if self._MainTipRecheckTimer then
        XScheduleManager.UnSchedule(self._MainTipRecheckTimer)
        self._MainTipRecheckTimer = nil
    end
end

---@param callback function
function XRaceAgency:_ScheduleMainTipRecheck(callback)
    self:_CancelMainTipRecheckTimer()
    self._MainTipRecheckTimer = XScheduleManager.ScheduleNextFrame(function()
        self._MainTipRecheckTimer = nil
        callback()
    end)
end

---@param tipType number
---@param startTime number
---@param beforeTime number
function XRaceAgency:_ScheduleTipCheck(tipType, startTime, beforeTime)
    self:_CancelTipTimer(tipType)
    local nextTime = startTime - beforeTime * 60
    local waitTime = (nextTime - XTime.GetServerNowTimestamp()) * 1000
    self._WaitTimers[tipType] = XScheduleManager.ScheduleOnce(function()
        self._WaitTimers[tipType] = nil
        self:CheckTip(tipType)
    end, waitTime)
end

-- UiMain的OnEnable时机可能比协议下发快
function XRaceAgency:CheckOpenMainTip()
    self:CheckTip(XEnumConst.Race.Tip.Main)
end

function XRaceAgency:CheckOpenChatTip()
    -- 打开聊天前清理主横幅与主定时器，防止残留或在聊天内到点弹出
    self:CloseMainTip()
    self:CheckTip(XEnumConst.Race.Tip.Chat)
end

function XRaceAgency:CheckTip(tipType)
    self:_CancelTipTimer(tipType)
    if not self:IsCanShowTip(tipType) then
        return
    end
    if not self:GetIsOpen(true) then
        return
    end
    local configs = self._Model:GetSortBroadcasts(tipType)
    if XTool.IsTableEmpty(configs) then
        return
    end
    local roundId = self._Model:GetCurRound()
    if not roundId or roundId == -1 then
        return
    end
    local etcd = self._Model:GetEtcdRoundConfig(roundId)
    if not etcd then
        XLog.Error(string.format("【赛马】检查播报时找不到RoundId=%s的etcd配置", roundId))
        return
    end
    local nowTime = XTime.GetServerNowTimestamp()
    local startTime = etcd.StartTimeLong
    local leftMinute = math.max(startTime - nowTime, 0) / 60
    local maxBeforeTime = configs[#configs].BeforeTime
    if leftMinute > maxBeforeTime then
        -- 还未到首档播报时间，排程到首档时间点再检查
        self:_ScheduleTipCheck(tipType, startTime, maxBeforeTime)
        return
    end
    for i, v in ipairs(configs) do
        if leftMinute <= v.BeforeTime then
            if v.IsStill or not self._Model:IsTipHasShow(tipType, v.Id) then
                if self:IsTipShowing(tipType) then
                    XEventManager.DispatchEvent(XEventId.EVENT_RACE_TOAST_HALL_UPDATE, v, tipType)
                else
                    local uiName = self:_GetTipUiName(tipType)
                    if uiName and not XLuaUiManager.IsUiShow(uiName) and not XLuaUiManager.IsUiPushing(uiName) then
                        self:SetTipShowing(tipType, true)
                        XLuaUiManager.Open(uiName, v, tipType)
                    end
                end
            end
            -- 排程下一档更临近开赛的播报
            if i > 1 then
                self:_ScheduleTipCheck(tipType, startTime, configs[i - 1].BeforeTime)
            end
            return
        end
    end
end

--todo 停服公告出现时隐藏
function XRaceAgency:CloseMainTip()
    self:CloseTip(XEnumConst.Race.Tip.Main)
end

function XRaceAgency:CloseChatTip()
    self:CloseTip(XEnumConst.Race.Tip.Main)
    -- 待聊天横幅退场播完彻底退栈后再经白名单入口复检主横幅（仅退回 UiMain 顶层且未播过时放行）
    self:CloseTip(XEnumConst.Race.Tip.Chat, function()
        self:CheckOpenMainTip()
    end)
end

---@param tipType number
---@param closeCb function|nil 关闭完成后的可选回调
function XRaceAgency:CloseTip(tipType, closeCb)
    self:_CancelTipTimer(tipType)
    if tipType == XEnumConst.Race.Tip.Main then
        self:_CancelMainTipRecheckTimer()
    end
    local uiName = self:_GetTipUiName(tipType)
    if not uiName then
        return
    end
    if XLuaUiManager.IsUiShow(uiName) then
        if closeCb then
            XLuaUiManager.CloseWithCallback(uiName, closeCb)
        else
            XLuaUiManager.Close(uiName)
        end
    elseif XLuaUiManager.IsUiLoad(uiName) then
        -- 已被上层新 Normal 界面压在栈底隐藏：静默移出栈，避免返回时复原残留旧横幅
        XLuaUiManager.Remove(uiName)
        if closeCb then
            self:_ScheduleMainTipRecheck(closeCb)
        end
    elseif closeCb then
        -- 横幅未加载：延 1 帧待聊天退栈后执行复检
        self:_ScheduleMainTipRecheck(closeCb)
    end
end

---横幅是否正在显示
function XRaceAgency:SetTipShowing(tipType, isShowing)
    if not self._TipShowDict then
        self._TipShowDict = {}
    end
    self._TipShowDict[tipType] = isShowing
end

function XRaceAgency:IsTipShowing(tipType)
    return self._TipShowDict and self._TipShowDict[tipType]
end

function XRaceAgency:SetTipShow(tipType, id)
    self._Model:SetTipShow(tipType, id)
end

--endregion

--region 红点
function XRaceAgency:CheckTaskRedPoint()
    if self:GetIsOpen(true) then
        local taskId = self:GetCurrentConfig().TaskTimeLimitId
        local taskDatas = XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(taskId)
        for _, value in pairs(taskDatas) do
            local taskData = XDataCenter.TaskManager.GetTaskDataById(value.Id)
            if taskData.State == XDataCenter.TaskManager.TaskState.Achieved then
                return true
            end
        end
    end
    return false
end

function XRaceAgency:GetTimeToMatchCountDown()
    local config = self._Model:GetClintConfigById("TimeToMatchCountDown")
    return tonumber(config.Values[1]) * 24 * 60 * 60
end

function XRaceAgency:CheckMatchGuessRedpoint()
    if self:GetIsOpen(true) then
        local activity = self:GetCurrentConfig()
        local nowTime = XTime.GetServerNowTimestamp()
        local matchGuessEndTime = XFunctionManager.GetEndTimeByTimeId(activity.MatchGuessTime)
        local timeToMatchCountDown = self:GetTimeToMatchCountDown()
        local leftTime = matchGuessEndTime - nowTime
        if leftTime > 0 and leftTime < timeToMatchCountDown then
            --预测时间是否结束
            local matchGuess = activity.MatchGuess
            local playerData = self._Model:GetBasePlayerData()
            if playerData and playerData.GlobalGuessDict then
                for _, id in ipairs(matchGuess) do
                    local info = playerData.GlobalGuessDict[id]
                    if not (info and (XTool.IsNumberValid(info.CharacterId) or XTool.IsNumberValid(info.OptionId))) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

function XRaceAgency:CheckRoundGuessRedPoint()
    if self:GetIsOpen(true) then
        local hasPredicted = {}
        local curRoundId = self._Model:GetCurRound()
        local playerData = self._Model:GetBasePlayerData()
        
        if playerData and playerData.RoundGuessDict then
            for roundId, v in pairs(playerData.RoundGuessDict) do
                local infoDict = v.RaceRoundGuessInfoDict
                if infoDict then
                    for guessId, info in pairs(infoDict) do
                        if info.GuessState == XEnumConst.Race.GuessState.GuessSuccess and not info.IsGain then
                            return true --有奖励未领取
                        end
                        if curRoundId == roundId then
                            if XTool.IsNumberValid(info.CharacterId) or XTool.IsNumberValid(info.OptionId) then
                                --已预测选项
                                hasPredicted[guessId] = true
                            end
                        end
                    end
                end
            end
        end
        
        if curRoundId ~= -1 then
            --当前比赛所有预测选项
            local etcd = self._Model:GetEtcdRoundConfig(curRoundId)
            if etcd then
                for _, guessId in pairs(etcd.Guess) do
                    if not hasPredicted[guessId] then
                        return true
                    end
                end
            end
        end
    end
    return false
end
--endregion

----------private end----------

--region 活动铭牌

---铭牌只受功能开关和活动时间约束，全部比赛结束后仍可在活动期内使用。
---尚未收到玩家数据时查活动配置，使个人设置入口不依赖先打开赛事主界面。
---@return number|nil
function XRaceAgency:GetTitleActivityId()
    self:CleanupExpiredTitleReadStates()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Race, false, true) then
        return nil
    end
    local configs = self._Model:GetActivityConfigs()
    local current = configs[self._Model.ActivityId]
    if current and XFunctionManager.CheckInTimeByTimeId(current.TimeId) then
        return current.Id
    end
    for _, config in pairs(configs) do
        if XFunctionManager.CheckInTimeByTimeId(config.TimeId) then
            return config.Id
        end
    end
end

function XRaceAgency:HasTitleData()
    return self._Model:HasTitleData() and self._Model.ActivityId == self:GetTitleActivityId()
end

---只清理明确结束的活动，不经过功能开关检查，也不回调GetTitleActivityId。
---@return boolean 是否删除了过期记录
function XRaceAgency:CleanupExpiredTitleReadStates()
    return self._Model:CleanupExpiredTitleReadStates()
end

---@param titleId number
---@return boolean
function XRaceAgency:CheckTitleRedPoint(titleId)
    return self:HasTitleData() and self._Model:CheckTitleRedPoint(titleId)
end

---@return boolean
function XRaceAgency:CheckAnyTitleRedPoint()
    return self:HasTitleData() and self._Model:CheckAnyTitleRedPoint()
end

---@param titleId number
---@return boolean 是否提升了已读等级；调用方自行刷新红点，不广播数据事件
function XRaceAgency:MarkTitleRead(titleId)
    return self:HasTitleData() and self._Model:MarkTitleRead(titleId)
end

function XRaceAgency:GetOwnedTitleConfigs()
    if not self:HasTitleData() then
        return {}
    end
    return self._Model:GetOwnedTitleConfigs()
end

function XRaceAgency:GetOwnedTitleConfig(titleId)
    if self:HasTitleData() then
        return self._Model:GetOwnedTitleConfig(titleId)
    end
end

function XRaceAgency:IsTitleWorn(titleId)
    return self:HasTitleData() and self._Model:IsTitleWorn(titleId)
end

function XRaceAgency:GetTitleDescription(config)
    return config.Desc or ""
end

---@return number|nil
function XRaceAgency:GetTitleWearLimit()
    local activityId = self:GetTitleActivityId()
    if not activityId then
        return nil
    end
    local config = self._Model:GetActivityConfigs()[activityId]
    local limit = config and config.TitleWearLimit
    if type(limit) ~= "number" or limit < 0 or limit ~= math.floor(limit) then
        XLog.Error("RaceActivity.TitleWearLimit必须配置非负整数，ActivityId=" .. tostring(activityId))
        return nil
    end
    return limit
end

---@param titleId number
---@return XRaceTitleWearState
function XRaceAgency:GetTitleWearState(titleId)
    local config = self:GetOwnedTitleConfig(titleId)
    local titleType = config and config.Type
    local count = self:HasTitleData() and #self._Model:GetManualWearTitleIds() or 0
    local limit = self:GetTitleWearLimit()
    return {
        IsOwned = config ~= nil,
        IsPermanent = titleType == self.Enum.TitleType.SupportTeam or titleType == self.Enum.TitleType.Guess,
        IsManual = titleType == self.Enum.TitleType.Wear,
        IsWorn = self:IsTitleWorn(titleId),
        Count = count,
        Limit = limit,
        IsFull = limit ~= nil and count >= limit,
    }
end

function XRaceAgency:CanWearTitle()
    return self:HasTitleData() and not self._Model:IsTitleWearDirty()
        and not self._TitleSyncRequest and not self._TitleWearRequest
end

function XRaceAgency:_DispatchRaceDataChanged()
    self:DispatchEvent(self.EventIds.EVENT_RACE_DATA_CHANGED)
end

function XRaceAgency:_CancelTitleRequests()
    for _, request in pairs({ self._TitleSyncRequest, self._TitleWearRequest }) do
        if request.Timer then
            XScheduleManager.UnSchedule(request.Timer)
        end
    end
    if self._TitleRefreshTimer then
        XScheduleManager.UnSchedule(self._TitleRefreshTimer)
    end
    self._TitleSyncRequest = nil
    self._TitleWearRequest = nil
    self._TitleRefreshTimer = nil
    self._IsTitleRefreshPending = false
end

function XRaceAgency:_ScheduleTitleRefresh()
    if not self:GetTitleActivityId() then
        self._IsTitleRefreshPending = false
        return
    end
    if self._TitleWearRequest then
        self._IsTitleRefreshPending = true
        return
    end
    if self._TitleRefreshTimer then
        return
    end
    self._TitleRefreshTimer = XScheduleManager.ScheduleOnce(function()
        self._TitleRefreshTimer = nil
        self:RequestTitleData()
    end, TitleRefreshDelay)
end

---仅取RaceDataDb；不打开赛事主界面，不请求比赛结果或竞猜统计。
---查询状态和数据变化统一通过Agency本地EVENT_RACE_DATA_CHANGED通知。
function XRaceAgency:RequestTitleData()
    local activityId = self:GetTitleActivityId()
    for _, request in pairs({ self._TitleSyncRequest, self._TitleWearRequest }) do
        if request.ActivityId ~= activityId or request.PlayerId ~= XPlayer.Id then
            --旧域请求不再阻塞新域；既有finish通过请求引用比对丢弃迟到回包。
            self:_CancelTitleRequests()
            break
        end
    end
    if not activityId then
        self._IsTitleRefreshPending = false
        return
    end
    if self._TitleSyncRequest then
        return
    end
    if self._TitleWearRequest then
        self._IsTitleRefreshPending = true
        return
    end
    self._IsTitleRefreshPending = false
    if self._TitleRefreshTimer then
        XScheduleManager.UnSchedule(self._TitleRefreshTimer)
        self._TitleRefreshTimer = nil
    end
    local request = { ActivityId = activityId, PlayerId = XPlayer.Id, Version = self._Model:GetTitleDataVersion() }
    self._TitleSyncRequest = request
    local function finish(response)
        if self._TitleSyncRequest ~= request then
            return
        end
        XScheduleManager.UnSchedule(request.Timer)
        self._TitleSyncRequest = nil
        local isCurrent = request.PlayerId == XPlayer.Id and request.ActivityId == self:GetTitleActivityId()
        local success = isCurrent and response and response.Code == XCode.Success and response.RaceDataDb
            and response.RaceDataDb.ActivityId == request.ActivityId
        if success and request.Version ~= self._Model:GetTitleDataVersion() then
            --请求途中有更新，旧快照不能覆盖通知或其他入口取得的新数据。
            self:_ScheduleTitleRefresh()
            self:_DispatchRaceDataChanged()
            return
        end
        if success then
            self._Model:UpdateTitleSnapshot(response.RaceDataDb, response.RoundId)
        elseif isCurrent and response and response.Code ~= XCode.Success then
            XUiManager.TipCode(response.Code)
        end
        self:_DispatchRaceDataChanged()
    end
    request.Timer = XScheduleManager.ScheduleOnce(function() finish(nil) end, TitleRequestTimeout)
    self:_DispatchRaceDataChanged()
    XNetwork.Call("RaceGetMainPlainRequest", {}, finish, nil, function() finish(nil) end, function() finish(nil) end)
end

---通知没有活动字段，只用已确认的基础数据或同域在途请求，旧活动冲突时不猜归属。
function XRaceAgency:_RecordPendingTitleReadLevel(info)
    local activityId = self:GetTitleActivityId()
    if not activityId or not XTool.IsNumberValid(XPlayer.Id) then
        return
    end
    local modelActivityId = self._Model.ActivityId
    if XTool.IsNumberValid(modelActivityId) then
        if modelActivityId ~= activityId then
            return
        end
    else
        local request = self._TitleSyncRequest
        if not request or request.ActivityId ~= activityId or request.PlayerId ~= XPlayer.Id then
            return
        end
    end
    self._Model:RecordPendingTitleReadLevel(activityId, XPlayer.Id, info)
end

function XRaceAgency:NotifyRaceTitleInfo(data)
    self:_RecordPendingTitleReadLevel(data.TitleInfo)
    self._Model:UpdateTitleInfo(data.TitleInfo)
    self:_DispatchRaceDataChanged()
    --通知不含WearTeamTitleId/GuessTitleId/WearTitleIds，不能推测服务器是否自动穿戴。
    self:_ScheduleTitleRefresh()
end

---服务端推送当前穿戴铭牌，带完整穿戴态，正常情况下不必再回查。
---载荷在协议的SERVER分支内，XNetWorkExplain没有注解；
---data.RaceTitle的字段为RaceTeamTitleInfo、RaceGuessTitleInfo、RaceTitleInfos。
---后到的推送即为最终状态，不与在途请求比对版本。
function XRaceAgency:NotifyRaceTitleWearChange(data)
    if not self:GetTitleActivityId() then
        --活动未开或已切换，本地没有可更新的铭牌数据。
        return
    end
    if not self._Model:UpdateWearTitleSnapshot(data and data.RaceTitle) then
        --推送为空或本地还没有基础存档，退回全量同步。
        self:_ScheduleTitleRefresh()
    end
    self:_DispatchRaceDataChanged()
end

---提交完整手动穿戴列表：装备追加，卸下仅移除目标；不包含Type=1/2。
---@param titleId number 装备或卸下的实际TitleId
---@param isWear boolean true装备，false卸下
---@param callback function|nil 参数success表示服务器是否接受本次操作
function XRaceAgency:RequestWearTitle(titleId, isWear, callback)
    local state = self:GetTitleWearState(titleId)
    if not self:CanWearTitle() or not state.IsManual or type(isWear) ~= "boolean"
        or state.IsWorn == isWear or (isWear and (state.Limit == nil or state.IsFull)) then
        if callback then callback(false) end
        return
    end
    local titleIds = self._Model:GetManualWearTitleIds()
    if isWear then
        titleIds[#titleIds + 1] = titleId
    else
        for index = #titleIds, 1, -1 do
            if titleIds[index] == titleId then
                table.remove(titleIds, index)
            end
        end
    end
    local request = { ActivityId = self._Model.ActivityId, PlayerId = XPlayer.Id, Version = self._Model:GetTitleDataVersion() }
    self._TitleWearRequest = request
    local function finish(response)
        if self._TitleWearRequest ~= request then
            return
        end
        XScheduleManager.UnSchedule(request.Timer)
        self._TitleWearRequest = nil
        local isCurrent = request.PlayerId == XPlayer.Id and request.ActivityId == self:GetTitleActivityId()
            and request.ActivityId == self._Model.ActivityId
        local success = isCurrent and response and response.Code == XCode.Success
        if success and request.Version == self._Model:GetTitleDataVersion() then
            self._Model:UpdateWearTitleIds(response.WearTitleIds)
        elseif isCurrent and (success or not response) then
            --超时可能已在服务器执行；并发通知可能已改变穿戴，重新同步后才允许操作。
            self._Model:MarkTitleWearDirty()
        elseif isCurrent and response and response.Code ~= XCode.Success then
            XUiManager.TipCode(response.Code)
        end
        if self._Model:IsTitleWearDirty() or self._IsTitleRefreshPending then
            self:_ScheduleTitleRefresh()
        end
        self:_DispatchRaceDataChanged()
        if callback then callback(success and true or false) end
    end
    request.Timer = XScheduleManager.ScheduleOnce(function() finish(nil) end, TitleRequestTimeout)
    self:_DispatchRaceDataChanged()
    XNetwork.Call("RaceWearTitleRequest", { TitleIds = titleIds }, finish, nil, function() finish(nil) end, function() finish(nil) end)
end

--endregion 活动铭牌

return XRaceAgency
