---@class XRaceControl : XEntityControl
---@field private _Model XRaceModel
---@field private _FightControl XRaceFightControl
---@field private _ConfigControl XRaceConfigControl
---@field private _NetWorkControl XRaceNetWorkControl
---@field private _EventRecordControl XRaceEventRecordControl
---@field private _PredictControl XRacePredictControl
---@field private _GuideControl XRaceGuideControl
---@field private _IsAutoPredictRecordChecked boolean 本次进入竞猜页面是否已检查过赛前小报
---@field private _IsPredictAutoPopupDeferred boolean 竞猜页自动赛前小报是否因引导运行中而延缓
---@field private _DeferredPredictPopupTimer number|nil 引导结束后恢复竞猜自动小报的下一帧定时器Id
---@field private _AutoSettlementTimer number|nil 自动结算请求的延迟定时器Id，无在飞请求时为空
---@field private _HasShownGameStartPopup boolean 本轮比赛是否已弹过开赛提示弹窗
---@field private _GameStartPopupTimer number|nil 延帧检查开赛提示弹窗的定时器Id
local XRaceControl = XClass(XEntityControl, "XRaceControl", true)
--部分类require
XClassPartialRequire("XModule/XRace/XRaceControlAutoPopup", "XRaceControl")

local EmptyReq = {}
local ServerRank = 1
local GuildRank = 2

function XRaceControl:OnInit()
    ----@type table<number,XRacePointsRaceData> 积分赛 key=PointGroupId
    self._PointsRaceDataDict = {}
    ---@type table<number,XRaceEliminatorData> 淘汰赛 key=RoundId
    self._EliminatorDataDict = {}
    ---@type number[]|nil 红队本局出场角色列表缓存（同轮固定；换轮回包后经轮次签名失效重算）
    self._RedEnterRoleIds = nil
    ---@type number[]|nil 蓝队本局出场角色列表缓存（同轮固定；换轮回包后经轮次签名失效重算）
    self._BlueEnterRoleIds = nil
    ---@type number|nil 出场角色缓存签名（算缓存时的轮次Id；与当前轮不符即失效）
    self._EnterRoleIdsRoundId = nil
    self._RaceRoadName = {
        "1", "2", "3", "4", "5", "6", "7", "8",
    }
    self._RaceEnterCountKey = XPlayer.Id.. "_RaceEnterCountKey"
    self._HasShownGameStartPopup = false
    self._GameStartPopupTimer = nil
    self:ResetAutoPopupState()
    self._ConfigControl = self:AddSubControl(require("XModule/XRace/XRaceConfigControl"))
    self._NetWorkControl = self:AddSubControl(require("XModule/XRace/XRaceNetWorkControl"))
    self._FightControl = self:AddSubControl(require("XModule/XRace/Fight/XRaceFightControl"))
    self._EventRecordControl = self:AddSubControl(require("XModule/XRace/EventRecord/XRaceEventRecordControl"))
    self._PredictControl = self:AddSubControl(require("XModule/XRace/Predict/XRacePredictControl"))
    self._GuideControl = self:AddSubControl(require("XModule/XRace/Guide/XRaceGuideControl"))
    self._MatchFlow = require("XModule/XRace/FightFlow/XRaceMatchFlow").New(self, self._Model)
end

function XRaceControl:AddAgencyEvent()
    self:AddEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_OPEN, self._OnMatchLoadingOpen, self)
    self:AddEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_EXIT, self._OnMatchViewExit, self)
    XEventManager.AddEventListener(XEventId.EVENT_RACE_GAME_START, self.StartGame, self)
    XEventManager.AddEventListener(XEventId.EVENT_RACE_GAME_END, self.EndGame, self)
    XEventManager.AddEventListener(XEventId.EVENT_RACE_GAME_END_IN_SCENE, self._OnGameEndInScene, self)
    XEventManager.AddEventListener(XEventId.EVENT_FUNCTION_EVENT_COMPLETE, self._OnFunctionEventComplete, self)
end

function XRaceControl:RemoveAgencyEvent()
    self:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_OPEN, self._OnMatchLoadingOpen, self)
    self:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_EXIT, self._OnMatchViewExit, self)
    self._MatchFlow:Release()
    self._MatchFlow = nil
    XEventManager.RemoveEventListener(XEventId.EVENT_RACE_GAME_START, self.StartGame, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_RACE_GAME_END, self.EndGame, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_RACE_GAME_END_IN_SCENE, self._OnGameEndInScene, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FUNCTION_EVENT_COMPLETE, self._OnFunctionEventComplete, self)
end

function XRaceControl:OnRelease()
    self:_CancelAutoSettlementRequest()
    self:_CancelDeferredPredictPopupTimer()
    self:_CancelGameStartPopupTimer()
    self._HasShownGameStartPopup = false
    self._RacePowerData = nil
end

---引导结束或跳过重置后统一恢复：先恢复被延缓的竞猜小报，再延2帧复查开赛提示（避开衔接下一条引导的同帧窗口）
function XRaceControl:_OnFunctionEventComplete()
    self:_OnGuideEndResumeAutoPopup()
    self:TryOpenGameStartPopup(2)
end

---@return XRaceFightControl
function XRaceControl:GetFightControl()
    return self._FightControl
end

---@return XRaceConfigControl
function XRaceControl:GetConfigControl()
    return self._ConfigControl
end

---@return XRacePredictControl
function XRaceControl:GetPredictControl()
    return self._PredictControl
end

---@return XRaceNetWorkControl
function XRaceControl:GetNetWorkControl()
    return self._NetWorkControl
end

---@return XRaceEventRecordControl
function XRaceControl:GetEventRecordControl()
    return self._EventRecordControl
end

---@return XRaceGuideControl
function XRaceControl:GetGuideControl()
    return self._GuideControl
end

--region 活动

---@return XTableRaceActivity
function XRaceControl:GetCurrentConfig()
    if not self._Model.ActivityId then
        return nil
    end
    return self._Model:GetActivityById(self._Model.ActivityId)
end

function XRaceControl:GetTime()
    local activity = self:GetCurrentConfig()
    if activity then
        return XFunctionManager.GetEndTimeByTimeId(activity.TimeId)
    end
    return 0
end

---@return string[]
function XRaceControl:GetClientConfigs(id)
    local cfg = self._Model:GetClintConfigById(id)
    if cfg then
        return cfg.Values
    end
    return nil
end

---@return string
function XRaceControl:GetClientConfig(id, index)
    index = index or 1
    local values = self:GetClientConfigs(id)
    if not values then return nil end
    return values[index]
end

---@return number
function XRaceControl:GetIntClientConfig(id)
    local strValue = self:GetClientConfig(id)
    if string.IsNilOrEmpty(strValue) then
        return 0
    end
    return tonumber(strValue)
end

---皮肤奖励是否已领取
function XRaceControl:IsSkinRewardGain()
    return self._Model:IsSkinRewardGain()
end

function XRaceControl:GetRaceHomeNewsConfigs()
    return self._Model:GetRaceHomeNewsConfigs()
end

---01:50.10（分:秒.毫秒）
---毫秒只保留十位和百位，eg：2600=00:02.60,2060=00:02.06,2006=00:02.00
---@param ms number 毫秒
function XRaceControl:GetPassTimeStr(ms)
    if not ms or ms < 0 then
        return nil
    end
    local totalSeconds = math.floor(ms / 1000)
    local minutes = math.floor(totalSeconds / 60)
    local seconds = totalSeconds % 60
    local hundredths = math.floor((ms % 1000) / 10)  -- 毫秒的十分位、百分位
    return string.format("%02d:%02d.%02d", minutes, seconds, hundredths)
end

function XRaceControl:GetFinalRoundId()
    local sortRoundIds = self._Model:GetSortRoundId()
    return sortRoundIds[#sortRoundIds]
end

function XRaceControl:GetEliminatorOpenTime()
    return self._Model:GetEliminatorOpenTime()
end

---时间字符串转数字（带池管理）
---@return number
function XRaceControl:ParseToTimestamp(timeStr)
    return self._Model:ParseToTimestamp(timeStr)
end

---获取上一轮实际提交过预测的比赛Id
function XRaceControl:GetLastGuessRoundId()
    local sortRoundId = self._Model:GetSortRoundId()
    local startIdx
    if self:IsAllMatchFinish() then
        startIdx = #sortRoundId
    else
        local idx = table.indexof(sortRoundId, self:GetCurRound())
        startIdx = idx and (idx - 1) or 0
    end
    for i = startIdx, 1, -1 do
        local roundId = sortRoundId[i]
        if self:IsJoinedRoundGuess(roundId) then
            return roundId
        end
    end
    return nil
end

function XRaceControl:IsGainSkinReward()
    return self._Model:IsGainSkinReward()
end

--endregion

--region 赛程

---@return XTableRaceRoundClient
function XRaceControl:GetRaceRoundById(id)
    return self._Model:GetRaceRoundById(id)
end

---@return RaceRoundEtcdConfig
function XRaceControl:GetEtcdRoundConfig(id)
    return self._Model:GetEtcdRoundConfig(id)
end

---@return RaceRoundEtcdConfig[]
function XRaceControl:GetEtcdRoundConfigs()
    return self._Model:GetEtcdRoundConfigs()
end

function XRaceControl:GetRaceRoundConfigs()
    return self._Model:GetRaceRoundConfigs()
end

function XRaceControl:GetRaceRoundPointGroupAutoConfigs()
    return self._Model:GetRaceRoundPointGroupAutoConfigs()
end

function XRaceControl:GetRaceRoundPointGroupAutoById(id)
    return self._Model:GetRaceRoundPointGroupAutoById(id)
end

function XRaceControl:GetCurRound()
    return self._Model:GetCurRound()
end

---是否所有比赛结束（服务端发-1）
function XRaceControl:IsAllMatchFinish()
    return self._Model:IsAllMatchFinish()
end

---指定比赛是否已结束（服务端已下发该场的RaceRoundResult）
---@param roundId number
---@return boolean
function XRaceControl:IsRoundFinished(roundId)
    return self._Model:GetRoundDict()[roundId] ~= nil
end

---淘汰赛是否已开启
function XRaceControl:IsEliminatorOpen()
    local openTime = self:GetEliminatorOpenTime()
    return XTime.GetServerNowTimestamp() >= openTime
end

---获取当前正在进行或者将要进行的赛程
---@return RaceRoundInfo
function XRaceControl:GetCurRoundInfo()
    return XMVCA.XRace:GetCurRoundInfo()
end

function XRaceControl:UpdateRaceData()
    for roundId, data in pairs(self._Model:GetRoundDict()) do
        local etcd = self:GetEtcdRoundConfig(roundId)
        if etcd.TypeId == XEnumConst.Race.Format.PointsRace then
            local round = self._PointsRaceDataDict[etcd.PointGroupId]
            if round then
                round:UpdateRoundData(roundId, data)
            end
        else
            local round = self._EliminatorDataDict[roundId]
            if round then
                round:UpdateRoundData(data)
            end
        end
    end
    --必须在上面写入已赛结果之后：下游名单读取的是上游晋升结果
    self:_RefreshDerivedEliminatorRoles()
end

---已缓存但尚未开赛的淘汰赛/总决赛，名单由上游晋升推导，上游出结果后需重算
---按开赛时间升序重算，保证总决赛读到的是已刷新过的淘汰赛晋升名单
function XRaceControl:_RefreshDerivedEliminatorRoles()
    local pendingList = {}
    for roundId, data in pairs(self._EliminatorDataDict) do
        if not data:IsMatchEnd() then
            local etcd = self:GetEtcdRoundConfig(roundId)
            if etcd then
                table.insert(pendingList, { Data = data, RoundId = roundId, StartTime = etcd.StartTimeLong })
            end
        end
    end
    if #pendingList == 0 then
        return
    end
    table.sort(pendingList, function(a, b)
        if a.StartTime ~= b.StartTime then
            return a.StartTime < b.StartTime
        end
        return a.RoundId < b.RoundId
    end)
    for _, pending in ipairs(pendingList) do
        pending.Data:UpdateRole()
    end
end

---@return XRacePointsRaceData
function XRaceControl:GetPointsRaceData(pointGroupId)
    local round = self._PointsRaceDataDict[pointGroupId]
    if not round then
        round = self:AddEntity(require("XModule/XRace/XEntity/XRacePointsRaceData"))
        round:InitData(pointGroupId)
        self._PointsRaceDataDict[pointGroupId] = round
    end
    return round
end

---@return XRaceEliminatorData
function XRaceControl:GetEliminatorData(roundId)
    local round = self._EliminatorDataDict[roundId]
    if not round then
        round = self:AddEntity(require("XModule/XRace/XEntity/XRaceEliminatorData"))
        round:InitData(roundId)
        self._EliminatorDataDict[roundId] = round
    end
    return round
end

---本局出场角色轨道（服务器下发，直播/回放通用数据）；消费方自扫取 CharacterId，接口零分配
---@return RaceCharacterTrackInfo[]
function XRaceControl:GetCurTrackInfo()
    return self._Model:GetCurTrackInfo()
end

---全轮次结果字典（服务器下发的比赛结果；历史战绩按角色拼装的推导源）
---@return RaceRoundResult[]
function XRaceControl:GetRoundDict()
    return self._Model:GetRoundDict()
end

---指定队伍的本局出场角色列表（红蓝两份同轮缓存直取；序=出场轨道序；数量自取 #list）
---换轮失效：数据源 _CurTrackInfo 随全轮结果回包更新，缓存签名=算缓存时的轮次Id，轮次变即重算（任何回包路径下消费必得新数据）
---@param teamId number XRaceEnum.TeamColor
---@return number[]
function XRaceControl:GetTeamEnterRoleIds(teamId)
    local XRaceEnum = XMVCA.XRace.Enum
    local curRoundId = self._Model:GetCurRound()
    if self._EnterRoleIdsRoundId ~= curRoundId then
        self._RedEnterRoleIds = nil
        self._BlueEnterRoleIds = nil
        self._EnterRoleIdsRoundId = curRoundId
    end
    if not self._RedEnterRoleIds then
        local red, blue = {}, {}
        local configControl = self:GetConfigControl()
        for _, trackInfo in ipairs(self:GetCurTrackInfo()) do
            local team = configControl:GetRaceTeamByCharacterId(trackInfo.CharacterId)
            if team then
                if team.Id == XRaceEnum.TeamColor.Red then
                    table.insert(red, trackInfo.CharacterId)
                else
                    table.insert(blue, trackInfo.CharacterId)
                end
            end
        end
        self._RedEnterRoleIds = red
        self._BlueEnterRoleIds = blue
    end
    return teamId == XRaceEnum.TeamColor.Red and self._RedEnterRoleIds or self._BlueEnterRoleIds
end

---进入比赛（直播/回放）
---@param mode number XEnumConst.Race.GameMode
function XRaceControl:EnterGame(roundId, mode)
    local etcd = self:GetEtcdRoundConfig(roundId)
    local roleIds = {}
    if mode == XEnumConst.Race.GameMode.LiveStream then
        for _, v in ipairs(self:GetCurTrackInfo()) do
            table.insert(roleIds, v.CharacterId)
        end
    else
        if etcd.TypeId == XEnumConst.Race.Format.PointsRace then
            local data = self:GetPointsRaceData(etcd.PointGroupId)
            roleIds = data:GetShowRoleIds()
        else
            local data = self:GetEliminatorData(roundId)
            roleIds = data:GetShowRoleIds()
        end
    end
    self:RequestEnterMatchScene(roundId, etcd.MapId, roleIds, mode)
end

function XRaceControl:RequestEnterMatchScene(roundId, mapId, roleIds, mode, reportName)
    return self._MatchFlow:Enter(roundId, mapId, roleIds, mode, reportName)
end

function XRaceControl:IsEnterScene()
    return self._MatchFlow ~= nil and self._MatchFlow:IsEnterScene()
end

function XRaceControl:_OnMatchLoadingOpen()
    XLuaUiManager.OpenWithCallback("UiRaceFightLoading", function()
        self:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_READY, true)
    end)
end

function XRaceControl:_OnMatchViewExit()
    self._MatchFlow:Exit()
end

function XRaceControl:IsRoundResultCheck(roundId)
    return self._Model:IsRoundResultCheck(roundId)
end

function XRaceControl:IsMatchResultCheck()
    return self._Model:GetBasePlayerData().IsSeeGlobal
end

--endregion

--region 预测

---@return XTableRaceGuess
function XRaceControl:GetRaceGuessById(id)
    return self._Model:GetRaceGuessById(id)
end

---@return XTableRaceGuessOption
function XRaceControl:GetRaceGuessParamsById(id)
    return self._Model:GetRaceGuessParamsById(id)
end

function XRaceControl:GetGuessParamDesc(id)
    local cfg = self:GetRaceGuessParamsById(id)
    if string.IsNilOrEmpty(cfg.Desc) then
        XLog.Error(string.format("竞猜选项描述没有配置 Id:%s", id))
        return ""
    end
    return string.format(cfg.Desc, cfg.MaxValue, cfg.MinValue)
end

function XRaceControl:GetGuessProperty(guessId)
    return self._Model:GetGuessPropertyType(guessId)
end

---玩家是否进行过预测
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:HasJoinGuess(roundId)
    return not XTool.IsTableEmpty(self._Model:GetGuessModel():GetGuessInfoDict(roundId))
end

---预测全部奖励是否已领取
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:IsAllGuessRewardGain(roundId)
    return self._Model:GetGuessModel():IsAllRewardGain(roundId)
end

---预测奖励是否已领取
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:IsGuessRewardGain(roundId, guessId)
    return self._Model:GetGuessModel():IsRewardGain(roundId, guessId)
end

---预测项目是否已预测
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:IsPredict(roundId, guessId)
    return self._Model:GetGuessModel():IsPredict(roundId, guessId)
end

---预测项目是否预测成功
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:IsPredictSuccess(roundId, guessId)
    return self._Model:GetGuessModel():IsPredictSuccess(roundId, guessId)
end

---预测项目是否有结果（保底）
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:IsPredictHasResult(roundId, guessId)
    return self._Model:GetGuessModel():HasResult(roundId, guessId)
end

---预测项目是否未开奖
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:IsPredictWaitOpen(roundId, guessId)
    return self._Model:GetGuessModel():IsWaitOpen(roundId, guessId)
end

---预测项目的信息
---@param roundId number 传nil表示赛事预测，否则表示单场预测
---@return GuessInfo
function XRaceControl:GetGuessInfo(roundId, guessId)
    return self._Model:GetGuessModel():GetGuessInfo(roundId, guessId)
end

---所有预测项目的信息
---@param roundId number 传nil表示赛事预测，否则表示单场预测
---@return table<number,GuessInfo>
function XRaceControl:GetGuessInfoDict(roundId)
    return self._Model:GetGuessModel():GetGuessInfoDict(roundId)
end

---玩家在该场基础存档中是否存在猜中且未领取的预测奖励（与 CheckRoundGuessRedPoint 同源，不依赖提前拉单场结果）
---@param roundId number
---@return boolean
function XRaceControl:HasUnclaimedRoundGuessReward(roundId)
    local roundGuessDict = self._Model:GetBasePlayerData().RoundGuessDict
    local info = roundGuessDict and roundGuessDict[roundId]
    local guessInfoDict = info and info.RaceRoundGuessInfoDict
    if XTool.IsTableEmpty(guessInfoDict) then
        return false
    end
    local guessSuccess = XEnumConst.Race.GuessState.GuessSuccess
    for _, guessInfo in pairs(guessInfoDict) do
        if guessInfo and guessInfo.GuessState == guessSuccess and not guessInfo.IsGain then
            return true
        end
    end
    return false
end

---获取【有预测奖励没领】或【参与预测且还没查看过】的已结束比赛（优先返回有奖励未领的场次）
---@return number|nil
function XRaceControl:GetDontViewedRoundId()
    local sortRoundIds = self._Model:GetSortRoundId()
    local firstUncheckedRoundId = nil
    for i = #sortRoundIds, 1, -1 do
        local roundId = sortRoundIds[i]
        if self:IsRoundFinished(roundId) and self:IsJoinedRoundGuess(roundId) then
            if self:HasUnclaimedRoundGuessReward(roundId) or not self:IsAllGuessRewardGain(roundId) then
                return roundId
            end
            if not firstUncheckedRoundId and not self:IsRoundResultCheck(roundId) then
                firstUncheckedRoundId = roundId
            end
        end
    end
    return firstUncheckedRoundId
end

---获取当前比赛预测状态（已预测数量、总预测数量）
---@return number,number
function XRaceControl:GetCurRoundGuessProgress()
    local roundId = self:GetCurRound()
    local infoDict = self:GetGuessInfoDict(roundId)
    local totalGuess = self:GetEtcdRoundConfig(roundId).Guess
    return table.size(infoDict), #totalGuess
end

---预测项目选择结果（角色Id/选项Id）
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:GetGuessProjectOption(roundId, guessId)
    local info = self:GetGuessInfo(roundId, guessId)
    if info then
        return XTool.IsNumberValid(info.GuessRoleId) and info.GuessRoleId or info.GuessOptionIndex
    end
    return nil
end

---预测项目最终结果（角色Id/选项Id）
---预测角色的项目可能有多个结果，如果玩家预测成功，则显示玩家预测的角色；如果玩家预测失败，则显示第一个角色
---@param roundId number 传nil表示赛事预测，否则表示单场预测
function XRaceControl:GetGuessProjectResult(roundId, guessId)
    local info = self:GetGuessInfo(roundId, guessId)
    if info then
        if self:IsGuessNeedCharacter(guessId) then
            if self:IsPredictSuccess(roundId, guessId) then
                return info.GuessRoleId
            else
                return info.ResultRoleIds and info.ResultRoleIds[1] --如果实际结果有多个角色，玩家预测错误则显示第一个；如果预测正确则显示玩家预测的那个
            end
        else
            return info.ResultOptionIndex
        end
    end
    return nil
end

function XRaceControl:IsGuessProjectMultiRole(roundId, guessId)
    if self:IsGuessNeedCharacter(guessId) then
        local info = self:GetGuessInfo(roundId, guessId)
        if info and info.ResultRoleIds then
            return #info.ResultRoleIds > 1
        end
    end
    return false
end

---队伍/选项类竞猜是否出现多个并列正确答案选项（如两队平局）
---@param roundId number|nil
---@param guessId number
---@return boolean
function XRaceControl:IsGuessProjectMultiOption(roundId, guessId)
    local info = self:GetGuessInfo(roundId, guessId)
    if info and info.ResultOptionIds then
        return #info.ResultOptionIds > 1
    end
    return false
end

---角色/选项投票率
---@param roundId number 传nil表示赛事预测，否则表示单场预测
---@param id number 角色Id/选项Id（GuessOptionId）
function XRaceControl:GetVotingRate(roundId, guessId, id)
    if roundId then
        if self._Model:GetRoundSupportDict() then
            if self._Model:GetRoundSupportDict()[roundId] then
                if self._Model:GetRoundSupportDict()[roundId][guessId] then
                    return self._Model:GetRoundSupportDict()[roundId][guessId][id] or 0
                end
            end
        end
    else
        if self._Model:GetMatchSupportDict() then
            if self._Model:GetMatchSupportDict()[guessId] then
                return self._Model:GetMatchSupportDict()[guessId][id] or 0
            end
        end
    end
    return 0
end

---单场竞猜的服务端数据有变化，下次读取时重建
---@param roundId number
function XRaceControl:MarkRoundGuessDirty(roundId)
    self._Model:GetGuessModel():MarkDirty(roundId)
end

---赛事竞猜的服务端数据有变化，下次读取时重建
function XRaceControl:MarkMatchGuessDirty()
    self._Model:GetGuessModel():MarkDirty(nil)
end

---设置单场竞猜结果已查看
function XRaceControl:SetRoundResultCheck(roundId)
    self._Model:SetRoundResultCheck(roundId)
end

---记录该场竞猜结算已被玩家看过；本地存档，重新拉取玩家数据与重登后仍有效
---@param roundId number
function XRaceControl:MarkRoundSettlementViewed(roundId)
    self._Model:SaveRoundSettlementViewed(roundId)
end

---该场竞猜结算是否已看过：仅以本地存档为准，避免后台静默预拉改写服务端 IsSee 导致漏弹
---@param roundId number
---@return boolean
function XRaceControl:IsRoundSettlementViewed(roundId)
    return self._Model:IsRoundSettlementViewed(roundId)
end

---清空全部本地结算已查看记录，所有场次回到未查看态
function XRaceControl:ClearRoundSettlementViewed()
    self._Model:ClearRoundSettlementViewed()
end

function XRaceControl:GetPropertyDesc(guessId, value)
    if not value then
        --没有数据 显示【未达成】
        return XUiHelper.GetText("RaceNotAchieved")
    end

    local property = self:GetGuessProperty(guessId)
    if property == XEnumConst.Race.PropertyType.Times then
        --{0}次
        return XUiHelper.GetText("RaceGuessPropertyTimes", value)
    elseif property == XEnumConst.Race.PropertyType.Time then
        --01:50.10
        return self:GetPassTimeStr(value)
    elseif property == XEnumConst.Race.PropertyType.Rank then
        --第{0}名
        if XTool.IsNumberValid(value) then
            return XUiHelper.GetText("RaceGuessPropertyRank", value)
        end
        --未达成
        return XUiHelper.GetText("RaceNotAchieved")
    else
        return value
    end
end

function XRaceControl:GetPropertyName(guessId)
    local property = self:GetGuessProperty(guessId)
    return XUiHelper.GetText(string.format("RacePropertyName%s", property))
end

---是否需要预测红点
function XRaceControl:IsEnterGuessRed(roundId, guessId)
    local key = self:GetEnterGuessRedPointKey(roundId, guessId)
    return not XSaveTool.GetData(key)
end

---红点：没有预测且没有打开浏览过
function XRaceControl:SetEnterGuess(roundId, guessId)
    local key = self:GetEnterGuessRedPointKey(roundId, guessId)
    XSaveTool.SaveData(key, true)
end

function XRaceControl:GetEnterGuessRedPointKey(roundId, guessId)
    local id
    if roundId then
        id = roundId * 1000 + guessId
    else
        id = guessId
    end
    return string.format("RaceEnterGuess_%s_%s", XPlayer.Id, id)
end

function XRaceControl:IsExistGuessResultData(roundId)
    local resultData = self._Model:GetBaseRoundGuessResult()
    return resultData and not XTool.IsTableEmpty(resultData[roundId])
end

--endregion

--region 角色

---@return XTableRaceCharacter
function XRaceControl:GetRaceCharacterById(id)
    return self._Model:GetRaceCharacterById(id)
end

---取角色所属队伍的显示颜色（头像栏/排名/小地图/赛程表共用同一套染色规则）
---@param characterId number
---@return UnityEngine.Color|nil 角色无队伍归属时为空，由调用方决定保持原色还是走兜底
function XRaceControl:GetTeamColorByCharacterId(characterId)
    local teamConfig = self:GetConfigControl():GetRaceTeamByCharacterId(characterId)
    if not teamConfig then
        return nil
    end
    local XRaceEnum = XMVCA.XRace.Enum
    local colorHex
    if teamConfig.Id == XRaceEnum.TeamColor.Red then
        colorHex = XRaceEnum.TeamDisplayColor.Red
    elseif teamConfig.Id == XRaceEnum.TeamColor.Blue then
        colorHex = XRaceEnum.TeamDisplayColor.Blue
    end
    if not colorHex then
        return nil
    end
    return XUiHelper.Hexcolor2Color(colorHex)
end

--region 队伍图标

---获取角色所属队伍的队徽路径
---@param characterId number|nil
---@return string|nil 角色、队伍或图标未配置时返回 nil
function XRaceControl:GetTeamIconByCharacterId(characterId)
    if not XTool.IsNumberValid(characterId) then
        return nil
    end

    local configControl = self:GetConfigControl()
    local teamConfig = configControl:GetRaceTeamByCharacterId(characterId)
    if not teamConfig or string.IsNilOrEmpty(teamConfig.Icon) then
        return nil
    end
    return teamConfig.Icon
end

--endregion 队伍图标

---@return XTableRaceCharacter[]
function XRaceControl:GetRaceCharacterConfigs()
    return self._Model:GetRaceCharacterConfigs()
end

---@return XTableRaceCharacterSkill
function XRaceControl:GetRaceCharacterSkillById(id)
    return self._Model:GetRaceCharacterSkillById(id)
end

---@return XTableRaceSignalBall
function XRaceControl:GetRaceSignalBallById(id)
    return self._Model:GetRaceSignalBallById(id)
end

---@return XTableRaceCharacterGroupAuto
function XRaceControl:GetRaceCharacterGroupById(id)
    return self._Model:GetRaceCharacterGroupById(id)
end

---@return XTableRaceMap
function XRaceControl:GetRaceMapById(id)
    return self._Model:GetRaceMapById(id)
end

function XRaceControl:GetRacePointById(rankIndex)
    local cfg = self._Model:GetRacePointById(rankIndex)
    return cfg and cfg.GetPoint or 0
end

---在某次比赛里，角色是否被淘汰
function XRaceControl:IsCharacterObsolete(roundId, roleId)
    local etcd = self:GetEtcdRoundConfig(roundId)
    if etcd.TypeId == XEnumConst.Race.Format.PointsRace then
        local data = self:GetPointsRaceData(etcd.PointGroupId)
        return data:IsRoleDown(roleId)
    else
        local data = self:GetEliminatorData(roundId)
        return data:IsRoleDown(roleId)
    end
end

---直到现在的赛程，角色是否被淘汰
function XRaceControl:IsCharacterObsoleteNow(roleId)
    local baseDict = self._Model:GetRoundDict()
    local hasCheckPoint = {}
    for _, base in pairs(baseDict) do
        local roundId = base.RoundId
        local etcd = self:GetEtcdRoundConfig(roundId)
        if etcd.TypeId == XEnumConst.Race.Format.PointsRace then
            local pointGroupId = etcd.PointGroupId
            if not hasCheckPoint[pointGroupId] then
                hasCheckPoint[pointGroupId] = true
                local data = self:GetPointsRaceData(pointGroupId)
                if data:IsRoleDown(roleId) then
                    return true
                end
            end
        else
            local data = self:GetEliminatorData(roundId)
            if data:IsRoleDown(roleId) then
                return true
            end
        end
    end
    return false
end

---全队存活人数与有效总人数；赛事结束仅冠军计入存活人数
---@param teamId number
---@return number, number
function XRaceControl:GetTeamAliveCount(teamId)
    local configControl = self:GetConfigControl()
    local teamCfg = configControl:GetRaceTeamById(teamId)
    if not teamCfg then
        return 0, 0
    end
    local aliveCount = 0
    local totalCount = 0
    local isFinished = self:IsAllMatchFinish()
    for _, roleId in ipairs(teamCfg.Characters) do
        if XTool.IsNumberValid(roleId) then
            totalCount = totalCount + 1
            if not isFinished and not self:IsCharacterObsoleteNow(roleId) then
                aliveCount = aliveCount + 1
            end
        end
    end
    if isFinished then
        local finalData = self:GetEliminatorData(self:GetFinalRoundId())
        if finalData then
            local championId = finalData:GetRankRoleId(1)
            if not XTool.IsNumberValid(championId) then
                local upIds = finalData:GetUpRoleIds()
                championId = upIds and upIds[1]
            end
            local championTeam = configControl:GetRaceTeamByCharacterId(championId)
            if championTeam and championTeam.Id == teamId then
                aliveCount = 1
            end
        end
    end
    return aliveCount, totalCount
end

function XRaceControl:GetMaxCharacterGrade()
    return self._Model:GetMaxCharacterGrade()
end

function XRaceControl:GetCharacterGradeShowText(value)
    local cfg = self._Model:GetCharacterGrade(value)
    return cfg and cfg.ShowText or ""
end

function XRaceControl:GetCharacterGradeIcon(value)
    local cfg = self._Model:GetCharacterGrade(value)
    return cfg and cfg.Icon or ""
end

---角色能力值转进度条填充比例（按所属评级档次映射固定格数，杜绝半格）
---@param value number|nil
---@return number
function XRaceControl:GetCharacterGradeProgress(value)
    if not value then
        return 0
    end
    local gradeCfg = self._Model:GetCharacterGrade(value)
    if not gradeCfg then
        return 0
    end
    local XRaceEnum = XMVCA.XRace.Enum
    local segments = XRaceEnum.CharacterGradeProgressSegments
    local filledSegments = XRaceEnum.CharacterGradeFillSegments[gradeCfg.Id]
    if not filledSegments or filledSegments <= 0 or not segments or segments <= 0 then
        return 0
    end
    return math.min(filledSegments, segments) / segments
end

function XRaceControl:GetRoleIdsByRoundId(roundId)
    local roleIds = {}
    if roundId then
        local etcd = self:GetEtcdRoundConfig(roundId)
        if etcd.TypeId == XEnumConst.Race.Format.PointsRace then
            local data = self:GetPointsRaceData(etcd.PointGroupId)
            roleIds = data:GetShowRoleIds()
        else
            local data = self:GetEliminatorData(roundId)
            roleIds = data:GetShowRoleIds()
        end
    else
        for _, data in pairs(self._Model:GetEtcdRoundConfigs()) do
            local groupId = data.CharacterGroupId
            if XTool.IsNumberValid(groupId) then
                local cfg = self._Model:GetRaceCharacterGroupById(groupId)
                for _, roleId in ipairs(cfg.CharacterId) do
                    table.insert(roleIds, roleId)
                end
            end
        end
    end
    return roleIds
end

---预测对象是否是角色
function XRaceControl:IsGuessNeedCharacter(guessId)
    local guessType = self:GetRaceGuessById(guessId).GuessType
    return self._Model:GetRaceGuessTypeById(guessType).NeedCharacter
end

function XRaceControl:IsGuessHidePlayback(guessId)
    local guessType = self:GetRaceGuessById(guessId).GuessType
    return self._Model:GetRaceGuessTypeById(guessType).IsHidePlayback
end

function XRaceControl:IsGuessHideRank(guessId)
    local guessType = self:GetRaceGuessById(guessId).GuessType
    return self._Model:GetRaceGuessTypeById(guessType).IsHideRank
end

function XRaceControl:GetPlaybackRoundId(guessId)
    local guessType = self:GetRaceGuessById(guessId).GuessType
    return self._Model:GetRaceGuessTypeById(guessType).PlaybackRoundId
end

-- 获取能量图
function XRaceControl:GetRaceSignalBallIconById(id)
    if id == 0 then
        return self:GetClientConfig("ZeroBallIcon")
    end
    return self._Model:GetRaceSignalBallById(id).Icon
end

--endregion

--region 界面临时数据

function XRaceControl:GetRoadNameByIndex(index)
    return self._RaceRoadName[index]
end

function XRaceControl:GetEnterRaceCount()
    return XSaveTool.GetData(self._RaceEnterCountKey) or 1
end

function XRaceControl:SetEnterRaceCount(cnt)
    XSaveTool.SaveData(self._RaceEnterCountKey, cnt)
end

function XRaceControl:InitRacePowerData(raceCnt)
    self._RacePowerData = {}
    for i = 1, raceCnt do
        self._RacePowerData[i] = {}
    end
end

function XRaceControl:UpdateRacePowerData(actorIndex, powerIndex, powerCnt, isLog)
    if not self._RacePowerData then return end
    self._RacePowerData[actorIndex][powerIndex] = powerCnt
    -- if isLog then
    --     XLog.Debug("UpdateRacePowerData", self._RacePowerData)
    -- end
end

function XRaceControl:GetRacePowerCount(actorIndex, powerIndex)
    if not self._RacePowerData then return 0 end
    local racePower = self._RacePowerData[actorIndex]
    if not racePower then return 0 end
    return racePower[powerIndex] or 0
end

function XRaceControl:GetRacePowerList(actorIndex, powerIndex)
    if not self._RacePowerData then return end
    return self._RacePowerData[actorIndex]
end

function XRaceControl:GetSkillShowList(actorIndex, skillConfig)
    local hasShow = {}
    local singalBallCosts = skillConfig.SignalBallCosts
    local powerList = self:GetRacePowerList(actorIndex)
    if powerList then
        local allColorCnt = 0
        for i = 4, 1, -1 do
            local num = singalBallCosts[i] or 0
            if num > 0 then
                local hasCnt = powerList[i] or 0
                if hasCnt + allColorCnt >= num then
                    hasShow[i] = num
                    if i == 4 then
                        allColorCnt = hasCnt - num
                    else
                        if hasCnt >= num then
                            hasShow[0] = (hasShow[0] or 0) + hasCnt - num
                        else
                            allColorCnt = allColorCnt + hasCnt - num
                        end
                    end
                else
                    hasShow[i] = hasCnt + allColorCnt
                    allColorCnt = 0
                end
            else
                if i == 4 then
                    allColorCnt = allColorCnt + (powerList[i] or 0)
                else
                    hasShow[0] = (hasShow[0] or 0) + (powerList[i] or 0)
                end
            end
        end
    end
    return hasShow
end

--endregion

--region 界面

function XRaceControl:HandleActivityEnd()
    self:_CancelAutoSettlementRequest()
    self:ClearPredictSettlementUiState()
    self:ClearCourseUiState()
    XLuaUiManager.RunMain()
    XUiManager.TipMsg(XUiHelper.GetText("ActivityAlreadyOver"))
end

---领奖
function XRaceControl:OpenUiObtain(...)
    XLuaUiManager.Open("UiRaceObtain", ...)
end

---飘字
function XRaceControl:OpenTip(key, ...)
    if XLuaUiManager.IsUiLoad("UiRaceToastCommon") then
        return
    end
    XLuaUiManager.Open("UiRaceToastCommon", XUiHelper.GetText(key, ...))
end

---弹框
function XRaceControl:OpenPopup(titleKey, contentKey, closeCb, sureCb)
    XLuaUiManager.Open("UiRacePopupCommon", XUiHelper.GetText(titleKey), XUiHelper.GetText(contentKey), closeCb, sureCb)
end

---记录角色随机站位
function XRaceControl:SetRoleRandomSite(sites)
    self._Model:SetRoleRandomSite(sites)
end

function XRaceControl:GetRoleRandomSite()
    return self._Model:GetRoleRandomSite()
end

function XRaceControl:StartGame()
    if self._GuideControl then
        self._GuideControl:InterruptGuideOnGameStart()
    end
    self._HasShownGameStartPopup = false
    self:TryOpenGameStartPopup(1)
end

---局内收到比赛结束通知时同步复位开赛弹窗标记，避免未走 EndGame 导致下一场开赛无法提示
function XRaceControl:_OnGameEndInScene()
    self:_CancelGameStartPopupTimer()
    self._HasShownGameStartPopup = false
end

---取消延帧检查开赛提示弹窗的定时器
function XRaceControl:_CancelGameStartPopupTimer()
    if self._GameStartPopupTimer then
        XScheduleManager.UnSchedule(self._GameStartPopupTimer)
        self._GameStartPopupTimer = nil
    end
end

---延帧检查并弹出开赛提示弹窗（避免与同帧触发的引导冲突）
---@param delayFrames number|nil 延迟帧数，默认 1 帧
function XRaceControl:TryOpenGameStartPopup(delayFrames)
    if self._HasShownGameStartPopup then
        return
    end
    local frames = delayFrames or 1
    self:_CancelGameStartPopupTimer()
    self._GameStartPopupTimer = XScheduleManager.ScheduleNextFrame(function()
        self._GameStartPopupTimer = nil
        if frames > 1 then
            self:TryOpenGameStartPopup(frames - 1)
            return
        end
        self:_DoTryOpenGameStartPopup()
    end)
end

---执行开赛提示弹窗最终条件校验：未弹过 + 活动内非赛场 + 比赛中 + 非引导中且完成2.0引导
function XRaceControl:_DoTryOpenGameStartPopup()
    if self._HasShownGameStartPopup then
        return
    end
    if not XLuaUiManager.IsUiLoad("UiRaceMain") or self:IsEnterScene() then
        --游戏开始弹框只在活动内非赛场显示（主界面会出现赛马横幅，control可能还没被销毁）
        return
    end
    if self:IsAllMatchFinish() or not XMVCA.XRace:IsRunninghMatch() then
        return
    end
    local curRoundId = self:GetCurRound()
    if not XTool.IsNumberValid(curRoundId) or self:IsRoundFinished(curRoundId) then
        return
    end
    if not self:CheckShowGameStart() then
        return
    end
    self._HasShownGameStartPopup = true
    XLuaUiManager.Open("UiRacePopupGameStart")
end

--局外用（协议在Agency里请求）
function XRaceControl:EndGame(roundId, finishCb)
    self:_CancelGameStartPopupTimer()
    self._HasShownGameStartPopup = false
    self:UpdateRaceData()
    -- 仅在赛马模块内弹出比赛结算：大主界面横幅/铭牌等会持有 XRaceControl 存活，模块外收到推送只刷数据不弹窗
    if not XLuaUiManager.IsUiLoad("UiRaceMain") then
        return
    end
    self:SetSettleParam(true)
    XLuaUiManager.Open("UiRaceFightSettlement", roundId)
    if finishCb then
        finishCb()
    end
end

--局内用
function XRaceControl:OpenSettlePanel(targetRoundId, finishCb)
    local roundId = targetRoundId or self:GetCurRound()
    self:RequestAllRoundResult(function()
        self:SetSettleParam(true)
        XLuaUiManager.Open("UiRaceFightSettlement", roundId)
        if finishCb then
            finishCb()
        end
    end)
end

---查询最新全服排行榜并打开排行榜界面。
---先刷新数据再打开，界面首次渲染即为最新数据，避免重复渲染重播列表入场动画。
---请求失败时XNetwork已弹出错误码且不会回调，界面不打开。
function XRaceControl:OpenRankUi()
    self:RequestRankQuery(function()
        XLuaUiManager.Open("UiRaceRank")
    end)
end

function XRaceControl:GetRankSprites(rank)
    local spList = {}
    if rank <= 9 then
        table.insert(spList, self:GetClientConfig("RankNumIcon", rank))
    else
        local n = rank
        local pow10 = 1
        while n >= 10 do
            n = math.floor(n / 10)
            pow10 = pow10 * 10
        end

        -- 从高位到低位依次取
        while pow10 > 0 do
            local digit = math.floor(rank / pow10) % 10
            if digit == 0 then
                table.insert(spList, self:GetClientConfig("RankWhiteZeroIcon"))
            elseif digit <= 3 then
                table.insert(spList, self:GetClientConfig("RankWhiteNumIcon", digit))
            else
                table.insert(spList, self:GetClientConfig("RankNumIcon", digit))
            end
            pow10 = math.floor(pow10 / 10)
        end
    end
    return spList
end

function XRaceControl:SetSettleParam(isFromRound)
    local param = {}
    param.IsFromRound = isFromRound
    self._Model:SetSettleParam(param)
end

function XRaceControl:ClearSettleParam()
    self._Model:SetSettleParam(nil)
end

function XRaceControl:GetSettleParam()
    return self._Model:GetSettleParam()
end

--region 竞猜结算返回状态

function XRaceControl:SavePredictSettlementUiState(state)
    local activityId = XMVCA.XRace:GetTitleActivityId()
    if not activityId or activityId ~= self._Model.ActivityId then
        return
    end
    state.ActivityId = activityId
    state.PlayerId = XPlayer.Id
    self._Model:SavePredictSettlementUiState(state)
    return state
end

function XRaceControl:ConsumePredictSettlementUiState(expectedState, roundId)
    if not expectedState or self._Model:GetPredictSettlementUiState() ~= expectedState then
        return
    end
    if expectedState.RoundId ~= roundId or expectedState.PlayerId ~= XPlayer.Id
        or expectedState.ActivityId ~= self._Model.ActivityId
        or expectedState.ActivityId ~= XMVCA.XRace:GetTitleActivityId() then
        self._Model:ClearPredictSettlementUiState(expectedState)
        return
    end
    return self._Model:ConsumePredictSettlementUiState(expectedState)
end

function XRaceControl:ClearPredictSettlementUiState(expectedState)
    self._Model:ClearPredictSettlementUiState(expectedState)
end

---@param roundId number
---@return XRacePredictSettlementUiState|nil
function XRaceControl:ConsumePredictSettlementUiStateFromDetail(roundId)
    local state = self._Model:GetPredictSettlementUiState()
    if not state or not state.IsFromDetail or state.RoundId ~= roundId then
        return nil
    end
    return self:ConsumePredictSettlementUiState(state, roundId)
end

--endregion 竞猜结算返回状态

--region 赛程返回状态

---@param state XRaceCourseUiState
---@return XRaceCourseUiState|nil
function XRaceControl:SaveCourseUiState(state)
    local activityId = XMVCA.XRace:GetTitleActivityId()
    if not activityId or activityId ~= self._Model.ActivityId then
        return nil
    end
    state.ActivityId = activityId
    state.PlayerId = XPlayer.Id
    self._Model:SaveCourseUiState(state)
    return state
end

---@param roundId number|nil 传入时要求与打开回顾的场次一致
---@return XRaceCourseUiState|nil
function XRaceControl:GetCourseUiState(roundId)
    local state = self._Model:GetCourseUiState()
    if not state then return nil end
    if state.PlayerId ~= XPlayer.Id or state.ActivityId ~= self._Model.ActivityId
        or state.ActivityId ~= XMVCA.XRace:GetTitleActivityId() then
        self._Model:ClearCourseUiState(state)
        return nil
    end
    if roundId and state.ReviewRoundId ~= roundId then return nil end
    return state
end

---@param expectedState XRaceCourseUiState
---@return XRaceCourseUiState|nil
function XRaceControl:ConsumeCourseUiState(expectedState)
    if expectedState and self:GetCourseUiState() == expectedState then
        return self._Model:ConsumeCourseUiState(expectedState)
    end
end

---@param expectedState XRaceCourseUiState|nil
function XRaceControl:ClearCourseUiState(expectedState)
    self._Model:ClearCourseUiState(expectedState)
end

--endregion 赛程返回状态

---对【当前是否在引导中】及【玩家是否已完成全部2.0引导】进行判定，未满足则不弹开赛提示
function XRaceControl:CheckShowGameStart()
    if XDataCenter.GuideManager.CheckIsInGuide() then
        return false
    end
    if XLuaUiManager.IsUiShow("UiRacePopupSkin") or XLuaUiManager.IsUiPushing("UiRacePopupSkin") then
        return false
    end
    if XLuaUiManager.IsUiShow("UiRacePopupGameStart") then
        return false
    end
    local values = self:GetClientConfigs("RaceGuideIds")
    if not XTool.IsTableEmpty(values) then
        for _, v in pairs(values) do
            local guideId = tonumber(v)
            if XTool.IsNumberValid(guideId) and not XDataCenter.GuideManager.CheckIsGuide(guideId) then
                return false
            end
        end
    end
    return true
end

function XRaceControl:CheckShowSkinPopup()
    local values = self:GetClientConfigs("PopupSkinCheckGuide")
    if not XTool.IsTableEmpty(values) then
        for _, v in pairs(values) do
            local guideId = tonumber(v)
            if XDataCenter.GuideManager.CheckIsGuide(guideId) then
                return true
            end
        end
        return false
    end
    return true
end

--endregion



---模块文本（RaceConfig 键值表 Param[1]，不走通用多语言表；带格式化参数走 string.format）
---@param key string 配置键
---@param ... any 格式化参数（文案含 %s 占位时传入）
---@return string
function XRaceControl:GetText(key, ...)
    local cfg = self:GetConfigControl():GetRaceConfigById(key)
    local text = cfg and cfg.Param and cfg.Param[1] or ""
    if select("#", ...) > 0 then
        return string.format(text, ...)
    end
    return text
end


--region 协议

---获取比赛排名信息
function XRaceControl:RequestAllRoundResult(cb)
    local activityId = XMVCA.XRace:GetTitleActivityId()
    local playerId = XPlayer.Id
    local sequence = XMVCA.XRace:BeginChatRoundResultRequest()
    XNetwork.CallWithAutoHandleErrorCode("RaceGetAllRoundResultRequest", EmptyReq, function(res)
        self._Model:UpdateAllRoundResult(res)
        XMVCA.XRace:PublishChatRoundResults(res, activityId, playerId, sequence)
        self:UpdateRaceData()
        if cb then
            cb()
        end
    end)
end

---单场比赛预测结果
function XRaceControl:RequestGuessSingleRoundResult(roundId, cb)
    local req = {
        RoundId = roundId,
    }
    XNetwork.CallWithAutoHandleErrorCode("RaceGuessSingleRoundResultRequest", req, function(res)
        self._Model:UpdateBaseRoundResult(roundId, res.Results)
        self:MarkRoundGuessDirty(roundId)
        if cb then
            cb()
        end
    end)
end

---单场比赛预测奖励领取
function XRaceControl:RequestSingleRoundGainReward(roundId, cb, errorCb)
    local req = {
        RoundId = roundId,
    }
    XNetwork.Call("RaceGuessSingleRoundGainRewardRequest", req, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            if errorCb then
                errorCb()
            end
            return
        end
        self._Model:UpdateRoundRewardGain(roundId)
        self:MarkRoundGuessDirty(roundId)
        if cb then
            cb(res.ItemCount)
        end
    end)
end

---全场比赛预测领取
function XRaceControl:RequestGuessGlobalGainReward(cb, errorCb)
    XNetwork.Call("RaceGuessGlobalGainRewardRequest", EmptyReq, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            if errorCb then
                errorCb()
            end
            return
        end
        self._Model:UpdateMatchRewardGain()
        self:MarkMatchGuessDirty()
        if cb then
            cb(res.ItemCount)
        end
    end)
end

---获取皮肤奖励
function XRaceControl:RequestGainSkinReward(cb)
    XNetwork.CallWithAutoHandleErrorCode("RaceGainSkinRewardRequest", EmptyReq, function(res)
        self._Model:SetGainSkinReward()
        self:OpenUiObtain(res.Results)
        if cb then
            cb()
        end
    end)
end

--region 排行榜数据与铭牌

---@param index number 排行榜页签
---@return XRaceRankData|nil
function XRaceControl:GetRankData(index)
    return self._Model:GetRankData(index)
end

---@param index number 排行榜页签
---@return table|nil
function XRaceControl:GetSelfRankTitle(index)
    local data = self._Model:GetRankData(index)
    if data and data.SelfRankPlayer then
        return data.SelfRankPlayer.RaceTitle
    end
    return self._Model:GetSelfRankTitle()
end

---整理列表名次并复制行数据，避免本人排名赋值修改同一列表记录。
---@param index number 排行榜页签
---@param response table 服务器回包
---@return XRaceRankData
function XRaceControl:_BuildRankData(index, response)
    local players = {}
    local selfRankPlayer
    for rank, info in ipairs(response.RankPlayerInfos or {}) do
        local player = {}
        for key, value in pairs(info) do
            player[key] = value
        end
        player.Rank = rank
        players[rank] = player
        if index == GuildRank and player.Id == XPlayer.Id then
            selfRankPlayer = player
        end
    end
    if index == ServerRank then
        local info = response.SelfRankPlayer
        if not info and XTool.IsNumberValid(response.SelfRank) then
            local player = players[response.SelfRank]
            if player and player.Id == XPlayer.Id then
                info = player
            end
        end
        if info then
            selfRankPlayer = {}
            for key, value in pairs(info) do
                selfRankPlayer[key] = value
            end
            selfRankPlayer.Rank = response.SelfRank
        end
    end
    return {
        SelfRankPlayer = selfRankPlayer,
        TotalCount = index == ServerRank and (response.TotalCount or #players) or #players,
        RankPlayerInfos = players,
    }
end

---@param index number 排行榜页签
---@param protocol string 请求协议名
---@param cb function|nil 成功缓存后回调，参数保留原始响应
function XRaceControl:_RequestRankData(index, protocol, cb)
    local model = self._Model
    local version = model:GetRankDataVersion()
    local activityId = model.ActivityId
    local playerId = XPlayer.Id
    XNetwork.CallWithAutoHandleErrorCode(protocol, EmptyReq, function(response)
        if self._Model ~= model or model:GetRankDataVersion() ~= version
            or model.ActivityId ~= activityId or XPlayer.Id ~= playerId then
            return
        end
        model:SetRankData(index, self:_BuildRankData(index, response))
        if cb then
            cb(response)
        end
    end)
end

---查询全服排行榜，成功后先缓存再通知界面。
function XRaceControl:RequestRankQuery(cb)
    self:_RequestRankData(ServerRank, "RaceRankQueryRequest", cb)
end

---查询公会排行榜，成功后先缓存再通知界面。
function XRaceControl:RequestGuildRankQuery(cb)
    self:_RequestRankData(GuildRank, "RaceGuildRankQueryRequest", cb)
end

---排行榜快照包含已穿戴项的TitleId和Level，不依赖本人的拥有或穿戴数据。
---实现已下沉到Model，聊天等非赛事界面不持有Control，需经Agency取用。
---@param raceTitle table|nil 服务器XRaceTitle快照
---@return XTableRaceTitle[]
function XRaceControl:GetTitleConfigsBySnapshot(raceTitle)
    return self._Model:GetTitleConfigsBySnapshot(raceTitle)
end

--endregion 排行榜数据与铭牌

---获取当前期的支持率
function XRaceControl:RequestCurRoundSupportRate(cb)
    XNetwork.CallWithAutoHandleErrorCode("RaceCurRoundSupportRateRequest", EmptyReq, function(res)
        self._Model:UpdateRoundSupport(res.RoundId, res.RaceGuessSupportInfos)
        if cb then
            cb()
        end
    end)
end

---获取全局支持率
function XRaceControl:RequestGlobalRoundSupportRate(cb)
    XNetwork.CallWithAutoHandleErrorCode("RaceGlobalRoundSupportRateRequest", EmptyReq, function(res)
        self._Model:UpdateMatchSupport(res.RaceGuessSupportInfos)
        if cb then
            cb()
        end
    end)
end

--endregion

return XRaceControl

---@class RaceRoundInfo
---@field Round XTableRaceRoundClient
---@field Etcd RaceRoundEtcdConfig
---@field LeftTime number
---@field State number
