--region 数据定义

local XRaceConfig = require("XModule/XRace/XRaceConfig")
local XRaceEnum = require("XModule/XRace/XRaceEnum")
local TitleReadSaveBlock = "TitleReadState"
local TitleReadSaveKey = "Activities"
local TitleUnreadLevel = -1 --等级0也可有效，未读缺省值必须低于所有合法等级
local SettlementViewedSaveBlock = "SettlementViewedState"
local SettlementViewedSaveKey = "Activities"

---@class XRaceTitleReadState
---@field Initialized boolean 是否已建立首份全量数据的历史基线
---@field ReadLevels table<number,number> 各铭牌已读的最高等级

---@class XRaceRankData
---@field SelfRankPlayer table|nil 当前玩家信息，包含排名
---@field TotalCount number 排行榜总人数
---@field RankPlayerInfos table[] 玩家排名列表

---@class XRacePredictSettlementUiState
---@field RoundId number|nil 返回的比赛场次
---@field IsReview boolean 是否回顾模式
---@field IsFromRound boolean|nil 原进入来源
---@field IsFromCourse boolean 是否需要返回赛程
---@field IsFromAutoPopup boolean|nil 是否由主界面自动弹出进入
---@field IsFromDetail boolean 是否从比赛详情返回，false表示回放恢复
---@field CourseState XRaceCourseUiState|nil 对应的赛程状态引用
---@field ActivityId number 所属活动
---@field PlayerId number 所属玩家

---@class XRaceCourseUiState
---@field ReviewRoundId number 打开回顾的场次
---@field TabIndex number 赛程主页签
---@field PointGroupId number|nil 积分赛小组
---@field SelectedRoundId number|nil 淘汰赛场次
---@field IsShowTime boolean 是否显示比赛用时
---@field ActivityId number 所属活动
---@field PlayerId number 所属玩家

---@class XRaceModel : XRaceConfig
---@field private _PredictSettlementUiState XRacePredictSettlementUiState|nil 竞猜结算临时返回状态
---@field private _CourseUiState XRaceCourseUiState|nil 赛程临时返回状态
---@field private _FightModel XRaceFightModel
---@field private _EventRecordModel XRaceEventRecordModel
---@field private _PredictModel XRacePredictModel 预测协议数据 Model（纯后端数据，随模块生命周期，界面进出不清）
---@field private _GuessModel XRaceGuessModel
---@field private _PredictViewModel XRacePredictViewModel 预测界面选中信息容器（View 数据层，经 PredictControl 读写）
---@field private _RankDataDict table<number,XRaceRankData>|nil 按页签保存的排行榜缓存
---@field private _SelfRaceTitle table|nil 最近收到的本人排行榜铭牌快照
---@field private _RankDataVersion number 排行榜缓存生命周期，清理后阻止旧请求回写
---@field private _ChatRoundResults table|nil 聊天铭牌使用的比赛结果快照
---@field private _ChatRoundResultsActivityId number|nil 比赛结果快照所属活动
---@field private _ChatRoundResultsPlayerId number|nil 比赛结果快照所属玩家
---@field private _PendingTitleReadLevels table<number,table<number,table<number,number>>> 按玩家、活动、铭牌保存基线前推送的最低等级
---@field ActivityId number|nil 当前基础数据所属活动
---@field private _TitleDataVersion number 铭牌拥有和穿戴数据版本
---@field private _IsTitleWearDirty boolean 穿戴状态是否需要全量同步
---@field private _CurRoundId number|nil 当前比赛Id
---@field private _CurTrackInfo table|nil 当前比赛角色顺序
---@field private _BaseRoundDict table<number, RaceRoundResult> 基础比赛结果（key=RoundId）
---@field private _BasePlayerData table 玩家赛事基础存档
---@field private _BaseRoundGuessResult table 单场竞猜结果
---@field private _BaseMatchGuessResult table 赛事竞猜结果
---@field private _RoundSupportDict table 单场竞猜支持率
---@field private _MatchSupportDict table 赛事竞猜支持率
---@field private _EtcdRoundConfigs table|nil 服务端下发的赛程配置
---@field private _MaxCharacterGrade number|nil 角色最高评分缓存
---@field private _RoleRandomSite table|nil 角色随机位置缓存
---@field private _EliminatorOpenTime number|nil 淘汰赛开始时间缓存
---@field private _TimeStrToNumber table|nil 时间字符串转换缓存
---@field private _SortRoundId table|nil 排序后的比赛Id缓存
---@field private _SettleParam table|nil 结算参数
---@field private _SortBroadcasts table|nil 按界面分类排序的播报配置
---@field private _TipShowDict table|nil 播报已展示记录
---@field private _MainRIghtMidShowTime number|nil 主界面赛事提示展示时间
local XRaceModel = XClass(XRaceConfig, "XRaceModel")

---服务端用-1表示所有比赛已结束
local AllMatchFinishRoundId = -1

--endregion 数据定义

function XRaceModel:OnInit()
    XRaceConfig.OnInit(self)
    self._PendingTitleReadLevels = {}
    self._PredictSettlementUiState = nil
    self._CourseUiState = nil
    self._RankDataVersion = 0
    ---@type number
    self.ActivityId = nil
    self._TitleDataVersion = 0
    self._IsTitleWearDirty = false
    ---@type number 当前比赛Id
    self._CurRoundId = nil
    ---@type XRaceCharacterTrackInfo[] 进入当前比赛的角色顺序
    self._CurTrackInfo = nil
    ---@type RaceRoundResult[] 服务端下发的基础比赛信息
    self._RaceTimelineConfigs = {}
    self._BaseRoundDict = {}
    ---@type table 服务端下发的竞猜和个人信息
    self._BasePlayerData = {}
    ---@type table 服务端下发的单场竞猜结果
    self._BaseRoundGuessResult = {}
    ---@type table 服务端下发的赛事竞猜结果
    self._BaseMatchGuessResult = {}
    ---@type table<number,table<number,table<number,number>>> 单场竞猜支持率 key=roundId、guessId、characterId/OptionIdx
    self._RoundSupportDict = {}
    ---@type table<number,table<number,number>> 赛事竞猜支持率 key=guessId、characterId/OptionIdx
    self._MatchSupportDict = {}
    self._FightModel = self:AddSubModel(require("XModule/XRace/Fight/XRaceFightModel"))
    self._EventRecordModel = self:AddSubModel(require("XModule/XRace/EventRecord/XRaceEventRecordModel"))
    self._PredictModel = self:AddSubModel(require("XModule/XRace/Predict/XRacePredictModel"))
    self._GuessModel = self:AddSubModel(require("XModule/XRace/XRaceGuessModel"))
    self._PredictViewModel = self:AddSubModel(require("XModule/XRace/Predict/XRacePredictViewModel"))
end

function XRaceModel:ClearPrivate()
    XRaceConfig.ClearPrivate(self)
    self:ClearPredictSettlementUiState()
    self:ClearCourseUiState()
    self:ClearRankData()
    self._MaxCharacterGrade = nil
    self._RoleRandomSite = nil
    self._EliminatorOpenTime = nil
    self._TimeStrToNumber = nil
    self._SortRoundId = nil
    self._SettleParam = nil
end

function XRaceModel:SetInMatchScene(isInScene)
    self._IsInMatchScene = isInScene
end

function XRaceModel:IsInMatchScene()
    return self._IsInMatchScene == true
end

---当前场景模式（XEnumConst.Race.GameMode：LiveStream/Playback/Local）；进出比赛场景时由 XRaceMatchFlow 维护
function XRaceModel:SetMatchMode(mode)
    self._MatchMode = mode
end

---@return number|nil
function XRaceModel:GetMatchMode()
    return self._MatchMode
end

function XRaceModel:ResetAll()
    self._IsInMatchScene = false
    self._MatchMode = nil
    XRaceConfig.ResetAll(self)
    self._PendingTitleReadLevels = {}
    self:ClearPredictSettlementUiState()
    self:ClearCourseUiState()
    self:ClearRankData()
    self.ActivityId = nil
    self._TitleDataVersion = self._TitleDataVersion + 1
    self._IsTitleWearDirty = false
    self._CurRoundId = nil
    self._RaceTimelineConfigs = {}
    self._BaseRoundDict = {}
    self._ChatRoundResults = nil
    self._ChatRoundResultsActivityId = nil
    self._ChatRoundResultsPlayerId = nil
    self._BasePlayerData = {}
    self._BaseRoundGuessResult = {}
    self._BaseMatchGuessResult = {}
    self._RoundSupportDict = {}
    self._MatchSupportDict = {}
end

---@return XRaceFightModel
function XRaceModel:GetFightModel()
    return self._FightModel
end

---竞猜数据接口密集且结构稳定，外部直接链式访问子Model，不另做桥接
---@return XRaceGuessModel
function XRaceModel:GetGuessModel()
    return self._GuessModel
end

---@return XRacePredictViewModel
function XRaceModel:GetPredictViewModel()
    return self._PredictViewModel
end

---@return XRacePredictModel
function XRaceModel:GetPredictModel()
    return self._PredictModel
end

function XRaceModel:GetCurRound()
    return self._CurRoundId
end

---是否所有比赛结束
function XRaceModel:IsAllMatchFinish()
    return self._CurRoundId == AllMatchFinishRoundId
end

---预测项目的属性类型（名次/次数/时间/速度）
function XRaceModel:GetGuessPropertyType(guessId)
    local guessCfg = self:GetRaceGuessById(guessId)
    local guessTypeCfg = self:GetRaceGuessTypeById(guessCfg.GuessType)
    return guessTypeCfg.PropertyType
end

function XRaceModel:NotifyRacePlayerDataDb(data)
    self:UpdateBasePlayerData(data.RaceDataDb, data.RoundId)
end

function XRaceModel:NotifyRaceRoundConfig(data)
    ---@type table<number,RaceRoundEtcdConfig>
    self._EtcdRoundConfigs = data.RaceRoundConfigDict --如果此数据没发 表示活动没开启
    self._EventRecordModel:RefreshStartTime()
end

---@param configs XRaceTimeLineConfigProtocol[]|nil
function XRaceModel:SetRaceTimelineConfigs(configs)
    local configsById = {}
    for _, config in ipairs(configs or table.empty) do
        configsById[config.Id] = config
    end
    self._RaceTimelineConfigs = configsById
end

---@return table<number,XRaceTimeLineConfigProtocol>
function XRaceModel:GetRaceTimelineConfigs()
    return self._RaceTimelineConfigs
end

---@param id number
---@return XRaceTimeLineConfigProtocol|nil
function XRaceModel:GetRaceTimelineById(id)
    local config = self._RaceTimelineConfigs and self._RaceTimelineConfigs[id]
    if not config then
        XLog.Error("[RaceTimeline] 查询时间轴配置不存在，Id=" .. tostring(id))
    end
    return config
end

function XRaceModel:NotifyRaceRoundStart(data)
    self._CurRoundId = data.RoundId
end

function XRaceModel:UpdateBasePlayerData(data, roundId)
    if self.ActivityId ~= data.ActivityId then
        self:ClearPredictSettlementUiState()
        self:ClearCourseUiState()
        self._EventRecordModel:ClearUiState()
        self:ClearRankData()
        self._BaseRoundGuessResult = {}
        self._BaseMatchGuessResult = {}
    end
    self._BasePlayerData = data
    self._CurRoundId = roundId
    self.ActivityId = data.ActivityId
    self._TitleDataVersion = self._TitleDataVersion + 1
    self._IsTitleWearDirty = false
    self._GuessModel:ResetAll()
    self:_InitializeTitleReadState()
end

--region 排行榜缓存

function XRaceModel:ClearRankData()
    self._RankDataDict = nil
    self._SelfRaceTitle = nil
    self._RankDataVersion = (self._RankDataVersion or 0) + 1
end

---@return number
function XRaceModel:GetRankDataVersion()
    return self._RankDataVersion
end

---@param index number 排行榜页签
---@return XRaceRankData|nil
function XRaceModel:GetRankData(index)
    return self._RankDataDict and self._RankDataDict[index]
end

---@param index number 排行榜页签
---@param data XRaceRankData 整理后的服务器回包
function XRaceModel:SetRankData(index, data)
    self._RankDataDict = self._RankDataDict or {}
    self._RankDataDict[index] = data
    if data.SelfRankPlayer then
        --本人记录存在但快照为空，表示本次无铭牌，不沿用旧快照。
        self._SelfRaceTitle = data.SelfRankPlayer.RaceTitle
    end
end

---@return table|nil
function XRaceModel:GetSelfRankTitle()
    return self._SelfRaceTitle
end

--endregion 排行榜缓存

--region 活动铭牌数据

function XRaceModel:GetTitleDataVersion()
    return self._TitleDataVersion
end

function XRaceModel:HasTitleData()
    return XTool.IsNumberValid(self.ActivityId) and type(self._BasePlayerData.TitleDict) == "table"
end

---个人设置只消费铭牌字段；已有同活动存档时，不让取铭牌的快照覆盖期间更新的竞猜数据。
---首次取得存档或切换活动时仍接收完整RaceDataDb，供其他入口正常使用。
function XRaceModel:UpdateTitleSnapshot(data, roundId)
    if self.ActivityId ~= data.ActivityId or not self:HasTitleData() then
        self:UpdateBasePlayerData(data, roundId)
        return
    end
    self._BasePlayerData.TitleDict = data.TitleDict
    self._BasePlayerData.WearTeamTitleId = data.WearTeamTitleId
    self._BasePlayerData.GuessTitleId = data.GuessTitleId
    self._BasePlayerData.WearTitleIds = data.WearTitleIds
    self._TitleDataVersion = self._TitleDataVersion + 1
    self._IsTitleWearDirty = false
    self:_InitializeTitleReadState()
end

function XRaceModel:IsTitleWearDirty()
    return self._IsTitleWearDirty
end

function XRaceModel:MarkTitleWearDirty()
    self._IsTitleWearDirty = true
    self._TitleDataVersion = self._TitleDataVersion + 1
end

function XRaceModel:GetOwnedTitleConfig(titleId)
    local titles = self._BasePlayerData.TitleDict
    local info = titles and titles[titleId]
    return info and self:GetTitleConfig(info.TitleId, info.Level)
end

---把一条拥有信息并入TitleDict；本地没有或等级更低时才覆盖。
---不改脏标记和版本号，由调用方按自身语义处理。
---@param info table|nil 服务器XRaceTitleInfo
function XRaceModel:_UpsertTitleInfo(info)
    if not self:HasTitleData() or not info or not XTool.IsNumberValid(info.TitleId) then
        return
    end
    local old = self._BasePlayerData.TitleDict[info.TitleId]
    if not old or info.Level > old.Level then
        self._BasePlayerData.TitleDict[info.TitleId] = info
    end
end

---增量只更新拥有等级；穿戴状态必须随后请求全量数据。
function XRaceModel:UpdateTitleInfo(info)
    self:MarkTitleWearDirty()
    self:_UpsertTitleInfo(info)
end

---按服务器推送的穿戴快照全量覆盖穿戴态，后到的推送即为最终状态。
---推送只带穿戴项，顺带把其中的拥有等级并入TitleDict，避免穿戴项在本地查不到配置。
---@param raceTitle table|nil 服务器XRaceTitle，字段为RaceTeamTitleInfo、RaceGuessTitleInfo、RaceTitleInfos
---@return boolean 快照是否已落地，false表示数据不可用，调用方需要回查
function XRaceModel:UpdateWearTitleSnapshot(raceTitle)
    if not raceTitle or not self:HasTitleData() then
        return false
    end

    local teamTitleInfo = raceTitle.RaceTeamTitleInfo
    local guessTitleInfo = raceTitle.RaceGuessTitleInfo
    self:_UpsertTitleInfo(teamTitleInfo)
    self:_UpsertTitleInfo(guessTitleInfo)

    --推送是全量穿戴态，未出现的手动穿戴项一律视为已卸下，不保留旧值。
    local wearTitleIds = {}
    for _, info in ipairs(raceTitle.RaceTitleInfos or {}) do
        self:_UpsertTitleInfo(info)
        if XTool.IsNumberValid(info.TitleId) then
            wearTitleIds[#wearTitleIds + 1] = info.TitleId
        end
    end

    self._BasePlayerData.WearTeamTitleId = teamTitleInfo and teamTitleInfo.TitleId
    self._BasePlayerData.GuessTitleId = guessTitleInfo and guessTitleInfo.TitleId
    self._BasePlayerData.WearTitleIds = wearTitleIds
    --版本号自增会让在途的同步与穿戴请求按既有比对自行作废，正好实现后到者为准。
    self._TitleDataVersion = self._TitleDataVersion + 1
    self._IsTitleWearDirty = false
    return true
end

function XRaceModel:UpdateWearTitleIds(titleIds)
    self._BasePlayerData.WearTitleIds = titleIds or {}
    self._TitleDataVersion = self._TitleDataVersion + 1
end

---返回有效手动穿戴项的副本；强制穿戴项和重复Id不占手动名额。
---@return number[]
function XRaceModel:GetManualWearTitleIds()
    local result = {}
    local included = {}
    for _, titleId in ipairs(self._BasePlayerData.WearTitleIds or {}) do
        local config = self:GetOwnedTitleConfig(titleId)
        if config and config.Type == XRaceEnum.TitleType.Wear and not included[titleId] then
            result[#result + 1] = titleId
            included[titleId] = true
        end
    end
    return result
end

---列表标记与预览只认服务器穿戴字段；未指定或指定项无效时不选择替代项。
function XRaceModel:IsTitleWorn(titleId)
    local config = self:GetOwnedTitleConfig(titleId)
    if not config then
        return false
    end
    local titleType = XRaceEnum.TitleType
    if config.Type == titleType.SupportTeam then
        return self._BasePlayerData.WearTeamTitleId == titleId
    elseif config.Type == titleType.Guess then
        return self._BasePlayerData.GuessTitleId == titleId
    elseif config.Type == titleType.Wear then
        for _, id in ipairs(self._BasePlayerData.WearTitleIds or {}) do
            if id == titleId then
                return true
            end
        end
    end
    return false
end

---@return XTableRaceTitle[] 只包含已拥有的当前等级，按Type、TitleId排序
function XRaceModel:GetOwnedTitleConfigs()
    local result = {}
    for _, info in pairs(self._BasePlayerData.TitleDict or {}) do
        local config = self:GetTitleConfig(info.TitleId, info.Level)
        if config then
            result[#result + 1] = config
        end
    end
    table.sort(result, function(a, b)
        if a.Type ~= b.Type then
            return a.Type < b.Type
        end
        return a.TitleId < b.TitleId
    end)
    return result
end

---排行榜等快照包含已穿戴项的TitleId和Level，不依赖本人的拥有或穿戴数据。
---@param raceTitle table|nil 服务器XRaceTitle快照
---@return XTableRaceTitle[]
function XRaceModel:GetTitleConfigsBySnapshot(raceTitle)
    local configs = {}
    if type(raceTitle) ~= "table" then
        return configs
    end
    local included = {}
    local function addTitle(info)
        if type(info) ~= "table" or not XTool.IsNumberValid(info.TitleId)
            or not XTool.IsNumberValid(info.Level) or included[info.TitleId] then
            return
        end
        local config = self:GetTitleConfig(info.TitleId, info.Level)
        if config then
            included[info.TitleId] = true
            configs[#configs + 1] = config
        end
    end
    addTitle(raceTitle.RaceTeamTitleInfo)
    addTitle(raceTitle.RaceGuessTitleInfo)
    for _, info in ipairs(raceTitle.RaceTitleInfos or {}) do
        addTitle(info)
    end
    table.sort(configs, function(a, b)
        if a.Type ~= b.Type then
            return a.Type < b.Type
        end
        return a.TitleId < b.TitleId
    end)
    return configs
end

--endregion 活动铭牌数据

--region 铭牌红点存档

---只依据确认过的结束时间清理；配置缺失、时间数据未下发及尚未开始都不等于过期。
---@param activityId number
---@return boolean
function XRaceModel:_IsTitleActivityExpired(activityId)
    local config = self:GetActivityConfigs()[activityId]
    if not config then
        return false
    end
    local endTime = XFunctionManager.GetEndTimeByTimeId(config.TimeId)
    return endTime > 0 and XTime.GetServerNowTimestamp() >= endTime
end

---@param states table<number,XRaceTitleReadState>
---@return boolean 是否删除了持久化记录或临时推送记录
function XRaceModel:_CleanupExpiredTitleReadStates(states)
    local changed = false
    for activityId in pairs(states) do
        if self:_IsTitleActivityExpired(activityId) then
            states[activityId] = nil
            changed = true
        end
    end
    if changed then
        self._SaveUtil:SaveDataByBlockKey(TitleReadSaveBlock, TitleReadSaveKey, states)
    end
    for playerId, activities in pairs(self._PendingTitleReadLevels) do
        for activityId in pairs(activities) do
            if self:_IsTitleActivityExpired(activityId) then
                activities[activityId] = nil
                changed = true
            end
        end
        if next(activities) == nil then
            self._PendingTitleReadLevels[playerId] = nil
        end
    end
    return changed
end

---@return table<number,XRaceTitleReadState>|nil
---@return boolean 是否清除了过期记录
function XRaceModel:_GetTitleReadStates()
    if not XTool.IsNumberValid(XPlayer.Id) then
        return nil, false
    end
    local states = self._SaveUtil:GetDataByBlockKey(TitleReadSaveBlock, TitleReadSaveKey) or {}
    local changed = self:_CleanupExpiredTitleReadStates(states)
    return states, changed
end

---@return boolean 是否清除了过期记录
function XRaceModel:CleanupExpiredTitleReadStates()
    local _, changed = self:_GetTitleReadStates()
    return changed
end

---首次全量落地才建立历史已读基线；增量推送只压低基线，不补写拥有数据。
function XRaceModel:_InitializeTitleReadState()
    local states = self:_GetTitleReadStates()
    if not states or not self:HasTitleData() then
        return
    end
    local activityId = self.ActivityId
    local config = self:GetActivityConfigs()[activityId]
    if not config or not XFunctionManager.CheckInTimeByTimeId(config.TimeId)
        or self:_IsTitleActivityExpired(activityId) then
        return
    end
    local activities = self._PendingTitleReadLevels[XPlayer.Id]
    local pendingLevels = activities and activities[activityId]
    local state = states[activityId]
    if not state or not state.Initialized then
        local readLevels = {}
        for _, info in pairs(self._BasePlayerData.TitleDict) do
            if type(info) ~= "table" or not XTool.IsNumberValid(info.TitleId)
                or type(info.Level) ~= "number" or info.Level < 0
                or not self:GetTitleConfig(info.TitleId, info.Level) then
                --全量或配置尚不完整时保留pending，不能把缺失条目误记成后续新获得。
                return
            end
            local pendingLevel = pendingLevels and pendingLevels[info.TitleId]
            readLevels[info.TitleId] = pendingLevel and math.min(info.Level, pendingLevel - 1) or info.Level
        end
        states[activityId] = { Initialized = true, ReadLevels = readLevels }
        self._SaveUtil:SaveDataByBlockKey(TitleReadSaveBlock, TitleReadSaveKey, states)
    end
    if activities then
        activities[activityId] = nil
        if next(activities) == nil then
            self._PendingTitleReadLevels[XPlayer.Id] = nil
        end
    end
end

---只接收调用方已确认玩家与活动归属的首次全量前推送，同铭牌保留最低等级。
---@param activityId number
---@param playerId number
---@param info table|nil
function XRaceModel:RecordPendingTitleReadLevel(activityId, playerId, info)
    if playerId ~= XPlayer.Id or not XTool.IsNumberValid(activityId) or type(info) ~= "table"
        or not XTool.IsNumberValid(info.TitleId) or type(info.Level) ~= "number" or info.Level < 0
        or not self:GetTitleConfig(info.TitleId, info.Level) then
        return
    end
    local states = self:_GetTitleReadStates()
    local config = self:GetActivityConfigs()[activityId]
    if not states or not config or not XFunctionManager.CheckInTimeByTimeId(config.TimeId)
        or self:_IsTitleActivityExpired(activityId) then
        return
    end
    local state = states[activityId]
    if state and state.Initialized then
        return
    end
    local activities = self._PendingTitleReadLevels[playerId]
    if not activities then
        activities = {}
        self._PendingTitleReadLevels[playerId] = activities
    end
    local levels = activities[activityId]
    if not levels then
        levels = {}
        activities[activityId] = levels
    end
    local oldLevel = levels[info.TitleId]
    levels[info.TitleId] = oldLevel and math.min(oldLevel, info.Level) or info.Level
end

---@param titleId number
---@param state XRaceTitleReadState|nil
---@return boolean
function XRaceModel:_IsTitleUnread(titleId, state)
    if not state or not state.Initialized then
        return false
    end
    local config = self:GetOwnedTitleConfig(titleId)
    return config ~= nil and config.Level > (state.ReadLevels[titleId] or TitleUnreadLevel)
end

---@param titleId number
---@return boolean
function XRaceModel:CheckTitleRedPoint(titleId)
    local states = self:_GetTitleReadStates()
    return states ~= nil and self:HasTitleData() and self:_IsTitleUnread(titleId, states[self.ActivityId])
end

---@return boolean
function XRaceModel:CheckAnyTitleRedPoint()
    local states = self:_GetTitleReadStates()
    if not states or not self:HasTitleData() then
        return false
    end
    local state = states[self.ActivityId]
    for titleId in pairs(self._BasePlayerData.TitleDict) do
        if self:_IsTitleUnread(titleId, state) then
            return true
        end
    end
    return false
end

---仅保存已读最高等级；不变更数据版本、不发事件，重复读取不落盘。
---@param titleId number
---@return boolean 是否提升了已读等级
function XRaceModel:MarkTitleRead(titleId)
    local states = self:_GetTitleReadStates()
    if not states or not self:HasTitleData() then
        return false
    end
    local state = states[self.ActivityId]
    if not self:_IsTitleUnread(titleId, state) then
        return false
    end
    state.ReadLevels[titleId] = self:GetOwnedTitleConfig(titleId).Level
    self._SaveUtil:SaveDataByBlockKey(TitleReadSaveBlock, TitleReadSaveKey, states)
    return true
end

--endregion 铭牌红点存档

--region 竞猜结算已查看存档

---取本地存档中的“活动Id-比赛Id-已查看”表，顺带清掉已结束活动的记录
---服务端的已查看标记只存在于玩家基础数据里，重新全量拉取就会丢，故本地另记一份
---@return table<number,table<number,boolean>>|nil 玩家Id无效时为空
function XRaceModel:_GetSettlementViewedStates()
    if not XTool.IsNumberValid(XPlayer.Id) then
        return nil
    end
    local states = self._SaveUtil:GetDataByBlockKey(SettlementViewedSaveBlock, SettlementViewedSaveKey) or {}
    local changed = false
    for activityId in pairs(states) do
        if self:_IsTitleActivityExpired(activityId) then
            states[activityId] = nil
            changed = true
        end
    end
    if changed then
        self._SaveUtil:SaveDataByBlockKey(SettlementViewedSaveBlock, SettlementViewedSaveKey, states)
    end
    return states
end

---记录当前活动下该场竞猜结算已被查看；已记录过不重复落盘
---@param roundId number
function XRaceModel:SaveRoundSettlementViewed(roundId)
    local states = self:_GetSettlementViewedStates()
    local activityId = self.ActivityId
    if not states or not XTool.IsNumberValid(activityId) or not XTool.IsNumberValid(roundId) then
        return
    end
    local rounds = states[activityId]
    if not rounds then
        rounds = {}
        states[activityId] = rounds
    end
    if rounds[roundId] then
        return
    end
    rounds[roundId] = true
    self._SaveUtil:SaveDataByBlockKey(SettlementViewedSaveBlock, SettlementViewedSaveKey, states)
end

---当前活动下该场竞猜结算是否已被查看
---@param roundId number
---@return boolean
function XRaceModel:IsRoundSettlementViewed(roundId)
    local states = self:_GetSettlementViewedStates()
    local activityId = self.ActivityId
    if not states or not XTool.IsNumberValid(activityId) then
        return false
    end
    local rounds = states[activityId]
    return rounds ~= nil and rounds[roundId] == true
end

---清空全部已查看记录，所有场次的结算回到未查看态
---只清本存档的键，不动该数据块内其他模块数据
function XRaceModel:ClearRoundSettlementViewed()
    self._SaveUtil:SaveDataByBlockKey(SettlementViewedSaveBlock, SettlementViewedSaveKey, {})
end

--endregion 竞猜结算已查看存档

--region 活动时间数据

---@param activityId number|nil
---@return number 活动Id无效或配置缺失时返回0
function XRaceModel:GetActivityTimeIdById(activityId)
    if not XTool.IsNumberValid(activityId) then
        return 0
    end
    local config = self:GetActivityById(activityId)
    if not config then
        return 0
    end
    return config.TimeId
end

--endregion 活动时间数据

function XRaceModel:UpdateAllRoundResult(data)
    self._CurRoundId = data.CurRoundId
    if not self._BaseRoundDict then
        self._BaseRoundDict = {}
    else
        table.clear(self._BaseRoundDict)
    end
    if data.Results then
        for _, result in pairs(data.Results) do
            if result and result.RoundId then
                self._BaseRoundDict[result.RoundId] = result
            end
        end
    end
    self:_NormalizeRoundResultPassTimes(self._BaseRoundDict)

    self._CurTrackInfo = data.CurEnterRaceCharacterIds
    if not XTool.IsTableEmpty(self._CurTrackInfo) then
        table.sort(self._CurTrackInfo, function(a, b)
            return a.RaceId < b.RaceId
        end)
    end
end

---按名次升序修正每轮 RankResult 的通关耗时，相邻名次至少拉开 XRaceEnum.MinRankPassTimeGapMs
---@param roundDict table|nil
function XRaceModel:_NormalizeRoundResultPassTimes(roundDict)
    if not roundDict then
        return
    end
    local minGapMs = XRaceEnum.MinRankPassTimeGapMs
    local rankRows = {}
    for _, roundData in pairs(roundDict) do
        local rankResult = roundData and roundData.RankResult
        if rankResult then
            table.clear(rankRows)
            for _, row in ipairs(rankResult) do
                local rankIndex = row[1]
                if rankIndex then
                    rankRows[rankIndex] = row
                end
            end
            local prevPassTime = nil
            for rankIndex = 1, #rankRows do
                local row = rankRows[rankIndex]
                local passTime = row and row[3]
                if passTime and passTime >= 0 then
                    if prevPassTime and passTime < prevPassTime + minGapMs then
                        passTime = prevPassTime + minGapMs
                        row[3] = passTime
                    end
                    prevPassTime = passTime
                end
            end
        end
    end
end

function XRaceModel:UpdateBaseRoundGuess(guessId, characterId, guessOpt)
    local raceRoundInfo = self._BasePlayerData.RoundGuessDict[self._CurRoundId]
    if not raceRoundInfo then
        raceRoundInfo = {}
        raceRoundInfo.RaceRoundGuessInfoDict = {}
        self._BasePlayerData.RoundGuessDict[self._CurRoundId] = raceRoundInfo
    end
    local info = raceRoundInfo.RaceRoundGuessInfoDict[guessId]
    if not info then
        info = {}
        raceRoundInfo.RaceRoundGuessInfoDict[guessId] = info
    end
    info.CharacterId = characterId
    info.OptionId = guessOpt
    --数据源已变：标记竞猜缓存重建（GuessModel 惰性构建，不 MarkDirty 则 GetGuessInfo 读旧数据致已投判定失效）
    self:GetGuessModel():MarkDirty(self._CurRoundId)
end

function XRaceModel:UpdateBaseMatchGuess(guessId, characterId, guessOpt)
    local info = self._BasePlayerData.GlobalGuessDict[guessId]
    if not info then
        info = {}
        self._BasePlayerData.GlobalGuessDict[guessId] = info
    end
    info.CharacterId = characterId
    info.OptionId = guessOpt
    --数据源已变：标记竞猜缓存重建（nil=赛事竞猜键）
    self:GetGuessModel():MarkDirty(nil)
end

function XRaceModel:UpdateBaseRoundResult(roundId, results)
    self._BaseRoundGuessResult[roundId] = results
    -- 更新竞猜状态
    local info = self._BasePlayerData.RoundGuessDict[roundId]
    for _, result in pairs(results) do
        local guessId = result.GuessId
        local data = info and info.RaceRoundGuessInfoDict[guessId]
        self:UpdateBaseGuessInfo(data, result.PlayerGuessInfo)
    end
end

function XRaceModel:UpdateBaseMatchResult(results)
    self._BasePlayerData.IsSeeGlobal = true
    self._BaseMatchGuessResult = results
    -- 更新竞猜状态
    for _, result in pairs(results) do
        local guessId = result.GuessId
        local data = self._BasePlayerData.GlobalGuessDict[guessId]
        self:UpdateBaseGuessInfo(data, result.PlayerGuessInfo)
    end
end

-- 结算数据XRaceRoundGuessInfo继承自RaceRoundGuessInfo，所以不能直接覆盖
function XRaceModel:UpdateBaseGuessInfo(baseData, resultData)
    if not baseData or not resultData then
        return
    end
    baseData.GuessState = resultData.GuessState
    baseData.IsGain = resultData.IsGain
    baseData.TaskFinishCount = resultData.TaskFinishCount
end

function XRaceModel:UpdateMatchRewardGain()
    if self._BasePlayerData.GlobalGuessDict then
        for _, v in pairs(self._BasePlayerData.GlobalGuessDict) do
            v.IsGain = true
        end
    end
    if self._BaseMatchGuessResult then
        for _, baseGuess in pairs(self._BaseMatchGuessResult) do
            local info = baseGuess.PlayerGuessInfo
            if info then
                info.IsGain = true
            end
        end
    end
end

function XRaceModel:UpdateRoundRewardGain(roundId)
    local roundGuessDict = self._BasePlayerData.RoundGuessDict
    local roundGuess = roundGuessDict and roundGuessDict[roundId]
    local guessInfos = roundGuess and roundGuess.RaceRoundGuessInfoDict
    if guessInfos then
        local guessSuccess = XEnumConst.Race.GuessState.GuessSuccess
        for _, info in pairs(guessInfos) do
            if info.GuessState == guessSuccess then
                info.IsGain = true
            end
        end
    end

    local baseGuesses = self._BaseRoundGuessResult[roundId]
    if baseGuesses then
        for _, baseGuess in pairs(baseGuesses) do
            if baseGuess.PlayerGuessInfo then
                baseGuess.PlayerGuessInfo.IsGain = true
            end
        end
    end
end

function XRaceModel:SetRoundResultCheck(roundId)
    local raceRoundInfo = self._BasePlayerData.RoundGuessDict[roundId]
    if raceRoundInfo then
        raceRoundInfo.IsSee = true
    end
end

function XRaceModel:IsRoundResultCheck(roundId)
    local raceRoundInfo = self._BasePlayerData.RoundGuessDict[roundId]
    return raceRoundInfo and raceRoundInfo.IsSee
end

function XRaceModel:UpdateRoundSupport(roundId, supportInfos)
    local datas = {}
    if not XTool.IsTableEmpty(supportInfos) then
        for _, supportInfo in pairs(supportInfos) do
            datas[supportInfo.GuessId] = self:AnalysisBaseSupport(supportInfo)
        end
    end
    self._RoundSupportDict[roundId] = datas
end

function XRaceModel:UpdateMatchSupport(supportInfos)
    self._MatchSupportDict = {}
    if not XTool.IsTableEmpty(supportInfos) then
        for _, supportInfo in pairs(supportInfos) do
            self._MatchSupportDict[supportInfo.GuessId] = self:AnalysisBaseSupport(supportInfo)
        end
    end
end

---解析一个竞猜项的数据
function XRaceModel:AnalysisBaseSupport(supportInfo)
    local data = {}
    for roleId, info in pairs(supportInfo.CharacterSupportDict) do
        if roleId == 0 then
            for optionIdx, rate in pairs(info.Option2SupportRateDict) do
                data[optionIdx] = rate
            end
        else
            data[roleId] = info.SupportRate
        end
    end
    return data
end

---是否存在etcd数据
function XRaceModel:IsExistEtcdConfig()
    return not XTool.IsTableEmpty(self._EtcdRoundConfigs)
end

function XRaceModel:GetEtcdRoundConfig(roundId)
    if not self._EtcdRoundConfigs then return end
    return self._EtcdRoundConfigs[roundId]
end

function XRaceModel:GetEtcdRoundConfigs()
    return self._EtcdRoundConfigs
end

function XRaceModel:GetResultOptionIdx(guessId, value)
    local options = self:GetRaceGuessById(guessId).GuessOptions
    for i, optionId in ipairs(options) do
        local option = self:GetRaceGuessParamsById(optionId)
        if option.MinValue <= value and option.MaxValue >= value then
            return i
        end
    end
    XLog.Error(string.format("guessId=%s里找不到值为%s的选项", guessId, value))
    return 1
end

---保存已确认活动归属的结果，避免聊天铭牌使用其他活动的缓存。
function XRaceModel:UpdateChatRoundResults(results, activityId, playerId)
    self._ChatRoundResults = results
    self._ChatRoundResultsActivityId = activityId
    self._ChatRoundResultsPlayerId = playerId
end

---查找角色实际参赛的最近一场及其场内排名。
---@return number|nil, number|nil
function XRaceModel:GetLatestCharacterRaceRank(characterId, activityId, playerId)
    if not activityId or self._ChatRoundResultsActivityId ~= activityId or self._ChatRoundResultsPlayerId ~= playerId then
        return
    end
    local latestRoundId, latestStartTime, latestRank
    for roundId, result in pairs(self._ChatRoundResults or {}) do
        for _, rankResult in ipairs(result.RankResult or {}) do
            if rankResult[2] == characterId then
                local roundConfig = self:GetEtcdRoundConfig(roundId)
                local startTime = roundConfig and roundConfig.StartTimeLong
                if not startTime then
                    return
                end
                if not latestStartTime or startTime > latestStartTime
                    or (startTime == latestStartTime and roundId > latestRoundId) then
                    latestRoundId = roundId
                    latestStartTime = startTime
                    latestRank = rankResult[1]
                end
                break
            end
        end
    end
    return latestRoundId, latestRank
end

---@return table<number, RaceRoundResult>
function XRaceModel:GetRoundDict()
    return self._BaseRoundDict
end

function XRaceModel:GetBasePlayerData()
    return self._BasePlayerData
end

function XRaceModel:GetBaseRoundGuessResult()
    return self._BaseRoundGuessResult
end

function XRaceModel:GetBaseMatchGuessResult()
    return self._BaseMatchGuessResult
end

function XRaceModel:SetGainSkinReward()
    self._BasePlayerData.IsGainSkinReward = true
end

function XRaceModel:IsGainSkinReward()
    return self._BasePlayerData.IsGainSkinReward
end

function XRaceModel:IsSkinRewardGain()
    return self._BasePlayerData.IsGainSkinReward
end

function XRaceModel:GetMaxCharacterGrade()
    if not self._MaxCharacterGrade then
        self._MaxCharacterGrade = 0
        for _, v in pairs(self:GetRaceCharacterGradeConfigs()) do
            if v.MaxValue > self._MaxCharacterGrade then
                self._MaxCharacterGrade = v.MaxValue
            end
        end
    end
    return self._MaxCharacterGrade
end

function XRaceModel:GetCharacterGrade(value)
    for _, v in pairs(self:GetRaceCharacterGradeConfigs()) do
        if v.MaxValue >= value and v.MinValue <= value then
            return v
        end
    end
    XLog.Error(string.format("角色评分超出范围：%s", value))
    return nil
end

function XRaceModel:SetRoleRandomSite(sites)
    self._RoleRandomSite = sites
end

function XRaceModel:GetRoleRandomSite()
    return self._RoleRandomSite
end

function XRaceModel:GetEliminatorOpenTime()
    if not self._EliminatorOpenTime then
        for _, data in pairs(self._EtcdRoundConfigs) do
            local time = data.StartTimeLong
            if data.TypeId == XEnumConst.Race.Format.Eliminator then
                if not self._EliminatorOpenTime or self._EliminatorOpenTime > time then
                    self._EliminatorOpenTime = time
                end
            end
        end
    end
    return self._EliminatorOpenTime
end

function XRaceModel:ParseToTimestamp(timeStr)
    if not self._TimeStrToNumber then
        self._TimeStrToNumber = {}
    end
    local time = self._TimeStrToNumber[timeStr]
    if not time then
        time = XTime.ParseToTimestamp(timeStr)
        self._TimeStrToNumber[timeStr] = time
    end
    return time
end

function XRaceModel:GetSortRoundId()
    if not self._SortRoundId then
        self._SortRoundId = {}
        for _, data in pairs(self._EtcdRoundConfigs) do
            table.insert(self._SortRoundId, data.Id)
        end
        table.sort(self._SortRoundId, function(aId, bId)
            local aTime = self._EtcdRoundConfigs[aId].StartTimeLong
            local bTime = self._EtcdRoundConfigs[bId].StartTimeLong
            if aTime ~= bTime then
                return aTime < bTime
            end
            return aId < bId
        end)
    end
    return self._SortRoundId
end

function XRaceModel:GetSortBroadcasts(uiType)
    if not self._SortBroadcasts then
        ---@type table<number,XTableRaceBroadcast[]>
        self._SortBroadcasts = {}
        for _, cfg in pairs(self:GetRaceBroadcastConfigs()) do
            if not self._SortBroadcasts[cfg.Type] then
                self._SortBroadcasts[cfg.Type] = {}
            end
            table.insert(self._SortBroadcasts[cfg.Type], cfg)
        end
        for _, cfgs in pairs(self._SortBroadcasts) do
            table.sort(cfgs, function(a, b)
                if a.BeforeTime ~= b.BeforeTime then
                    return a.BeforeTime < b.BeforeTime
                end
                return a.Id < b.Id
            end)
        end
    end
    return self._SortBroadcasts[uiType]
end

function XRaceModel:IsTipHasShow(uiType, id)
    if not self._CurRoundId or self._CurRoundId == -1 then
        return false
    end
    local key = self._CurRoundId * 10000 + uiType * 1000 + id
    return self._TipShowDict and self._TipShowDict[key]
end

function XRaceModel:SetTipShow(uiType, id)
    if not self._CurRoundId or self._CurRoundId == -1 then
        return
    end
    local key = self._CurRoundId * 10000 + uiType * 1000 + id
    if not self._TipShowDict then
        self._TipShowDict = {}
    end
    self._TipShowDict[key] = true
end

function XRaceModel:GetMainRightMidShowTime()
    if not self._MainRIghtMidShowTime then
        local cfg = self:GetClintConfigById("MainRightMidShowTime")
        self._MainRIghtMidShowTime = tonumber(cfg.Values[1])
    end
    return self._MainRIghtMidShowTime
end

function XRaceModel:SetSettleParam(param)
    self._SettleParam = param
end

function XRaceModel:GetSettleParam()
    return self._SettleParam
end

--region 竞猜结算返回状态

function XRaceModel:SavePredictSettlementUiState(state)
    self._PredictSettlementUiState = state
end

function XRaceModel:GetPredictSettlementUiState()
    return self._PredictSettlementUiState
end

function XRaceModel:ConsumePredictSettlementUiState(expectedState)
    if expectedState and self._PredictSettlementUiState == expectedState then
        self._PredictSettlementUiState = nil
        return expectedState
    end
end

function XRaceModel:ClearPredictSettlementUiState(expectedState)
    if not expectedState or self._PredictSettlementUiState == expectedState then
        self._PredictSettlementUiState = nil
    end
end

--endregion 竞猜结算返回状态

--region 赛程返回状态

function XRaceModel:SaveCourseUiState(state)
    self._CourseUiState = state
end

function XRaceModel:GetCourseUiState()
    return self._CourseUiState
end

function XRaceModel:ConsumeCourseUiState(expectedState)
    if expectedState and self._CourseUiState == expectedState then
        self._CourseUiState = nil
        return expectedState
    end
end

function XRaceModel:ClearCourseUiState(expectedState)
    if not expectedState or self._CourseUiState == expectedState then
        self._CourseUiState = nil
    end
end

--endregion 赛程返回状态

--region 赛事事件记录（桥接子Model）

--数据与逻辑都在XRaceEventRecordModel，这里只做对外入口，外部不直接访问子Model。
--本块对外接口少且功能仍在迭代，加一层桥接可让子Model边界随时调整而不惊动调用方；
--弹幕那类接口密集且结构已稳定的子Model则直接链式访问，两种写法的取舍依据不同，勿照搬统一。

---@param eventRecords XRaceEventRecord[]|nil
function XRaceModel:UpdateEventRecords(eventRecords)
    self._EventRecordModel:UpdateEventRecords(eventRecords)
end

---@return table<number,XRaceEventRecordGroup>
function XRaceModel:GetEventRecords()
    return self._EventRecordModel:GetEventRecords()
end

---@param raceId number
---@return XRaceEventRecordGroup|nil
function XRaceModel:GetEventRecordsByRaceId(raceId)
    return self._EventRecordModel:GetEventRecordsByRaceId(raceId)
end

function XRaceModel:SaveEventRecordUiState(state)
    return self._EventRecordModel:SaveUiState(state)
end

function XRaceModel:GetEventRecordUiState()
    return self._EventRecordModel:GetUiState()
end

function XRaceModel:ConsumeEventRecordUiState(uiName)
    return self._EventRecordModel:ConsumeUiState(uiName)
end

function XRaceModel:ClearEventRecordUiState(expectedState)
    self._EventRecordModel:ClearUiState(expectedState)
end

---@param isAll boolean|nil 是否返回全量；缺省只返回今天及以前已开赛的场次
---@return XRaceEventRecordGroup[]
function XRaceModel:GetSortedEventRecordGroups(isAll)
    return self._EventRecordModel:GetSortedEventRecordGroups(isAll)
end

---@return XRaceEventRecordGroup|nil 今天没有比赛时为空
function XRaceModel:GetTodayEventRecordGroup()
    return self._EventRecordModel:GetTodayEventRecordGroup()
end

---@param raceId number
---@param isBefore boolean 本次读到的是否为赛前记录
function XRaceModel:SaveEventRecordReadState(raceId, isBefore)
    self._EventRecordModel:SaveEventRecordReadState(raceId, isBefore)
end

---@param raceId number
---@param isBefore boolean
---@return boolean
function XRaceModel:IsEventRecordRead(raceId, isBefore)
    return self._EventRecordModel:IsEventRecordRead(raceId, isBefore)
end

---清空全部已读记录，所有场次的小报红点重新亮起
function XRaceModel:ClearEventRecordReadState()
    self._EventRecordModel:ClearEventRecordReadState()
end

--endregion 赛事事件记录（桥接子Model）

--region 通用数据访问

---@return RaceCharacterTrackInfo[] 进入当前比赛的角色轨道
function XRaceModel:GetCurTrackInfo()
    return self._CurTrackInfo or table.empty
end

---@return table 单场竞猜支持率 key=roundId、guessId、角色Id/选项Id
function XRaceModel:GetRoundSupportDict()
    return self._RoundSupportDict
end

---@return table 赛事竞猜支持率 key=guessId、角色Id/选项Id
function XRaceModel:GetMatchSupportDict()
    return self._MatchSupportDict
end

--endregion 通用数据访问

return XRaceModel

--region 服务端数据结构

---@class RaceRoundResultInfo
---@field Results RaceRoundResult[]
---@field CurEnterRaceCharacterIds number[] 进入当前比赛的角色顺序
---@field CurRoundId number 当前比赛Id

---@class RaceRoundResult
---@field RoundId number 比赛轮次
---@field RankResult table<number,number[]> 比赛排名结果（已排序）[1]=排名 [2]=角色Id [3]=通关时长（毫秒）[4]=积分（积分赛才有）
---@field Time number 比赛总时长（毫秒）
---@field EnterRaceCharacterIds RaceCharacterTrackInfo[] 进入比赛的角色顺序
---@field PromotionCharacterIds number[] 晋级名单
---@field LoseCharacterIds number[] 淘汰名单

---@class RaceCharacterTrackInfo
---@field CharacterId number
---@field RaceId number 赛道Id

---@class RaceRoundEtcdConfig
---@field Id number
---@field TypeId number
---@field StartTimeId number
---@field CharacterGroupId number
---@field PromotionNum number
---@field FromRoundIds number[]
---@field Guess number[]
---@field PointGroupId number
---@field Seed number
---@field MapId number
---@field StartTimeLong number

---@class XRaceEventRecord 赛事事件记录（协议字段沿用服务端RaceGetNewsResponse.NewsConfigs）
---@field Id number 记录Id
---@field RaceId number 比赛Id
---@field IsBefore boolean true=赛前发布，false=赛后发布；发布后持续可见
---@field Title string 主题
---@field Name string 来源
---@field Icon string 头像
---@field IconBg string 小报背景图
---@field Decs string 内容

--endregion 服务端数据结构
