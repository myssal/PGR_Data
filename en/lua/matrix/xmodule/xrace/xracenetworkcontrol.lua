---@class XRaceNetWorkControl : XControl
---@field private _Model XRaceModel
---@field private _MainControl XRaceControl
local XRaceNetWorkControl = XClass(XControl, "XRaceNetWorkControl")

function XRaceNetWorkControl:OnInit()
    XRpc.XRaceNotifyDanmaku = handler(self, self._OnNotifyDanmaku)
end

function XRaceNetWorkControl:AddAgencyEvent()
end

function XRaceNetWorkControl:RemoveAgencyEvent()
end

function XRaceNetWorkControl:OnRelease()
    XRpc.RemoveRpc("XRaceNotifyDanmaku")
end

function XRaceNetWorkControl:SendGetTimelineConfigRequest(roundId, mode)
    XNetwork.Call("RaceGetTimelineConfigRequest", { RoundId = roundId }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGetTimelineConfigReply(res, roundId, mode)
    end)
end

function XRaceNetWorkControl:OnGetTimelineConfigReply(response, roundId, mode)
    local isSuccess = response.Code == XCode.Success
    if isSuccess and (response.RoundId ~= roundId
        or (mode == XEnumConst.Race.GameMode.LiveStream and roundId ~= self._Model:GetCurRound())) then
        XUiManager.TipText("RaceErrorDesc")
        isSuccess = false
    end
    if isSuccess then
        self._Model:SetRaceTimelineConfigs(response.TimelineConfigs)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GET_TIMELINE_CONFIG, isSuccess)
end

---@param data table
function XRaceNetWorkControl:_OnNotifyDanmaku(data)
    --整数 Key 协议解码为 Lua 数组，Key(0)/Key(1) 对应下标 1/2。
    local roundId = data[1]
    if roundId ~= self._Model:GetCurRound() then
        return
    end
    self:_AddDanmakuRangeList(data[2])
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_NOTIFY_DANMAKU_UPDATE, true, roundId, data[2])
end

---@param roundId number
---@param autoAdd boolean|nil 默认自动入池；测试界面可自行处理回包数据
function XRaceNetWorkControl:SendGetDanmakuRequest(roundId, autoAdd)
    XNetwork.Call("RaceGetDanmakuRequest", { RoundId = roundId }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGetDanmakuReply(res, roundId, autoAdd)
    end)
end

---发送弹幕（A12一发一回：Request=DanmakuId；成功仅回Code，服务端存储/分发）
---@param danmakuId number 弹幕配置Id
function XRaceNetWorkControl:SendRaceSendDanmakuRequest(danmakuId)
    XNetwork.Call("RaceSendDanmakuRequest", { DanmakuId = danmakuId }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnRaceSendDanmakuReply(res, danmakuId)
    end)
end

---@param response table
---@param danmakuId number
function XRaceNetWorkControl:OnRaceSendDanmakuReply(response, danmakuId)
    local isSuccess = response.Code == XCode.Success
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_SEND_DANMAKU, isSuccess, danmakuId)
end

---@param response table
---@param roundId number
---@param autoAdd boolean|nil
function XRaceNetWorkControl:OnGetDanmakuReply(response, roundId, autoAdd)
    local isSuccess = response.Code == XCode.Success
    if isSuccess and autoAdd ~= false then
        self:_AddDanmakuRangeList(response.DanmakuRangeList)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GET_DANMAKU, isSuccess, response, roundId)
end

---@param danmakuRangeList table[]|nil
function XRaceNetWorkControl:_AddDanmakuRangeList(danmakuRangeList)
    local danmakuModel = self._Model:GetFightModel():GetDanmakuModel()
    --入池归一化（直播与录播统一）：服务端桶 0 点=开赛指令（早于帧 0 点约 RaceStartWaitTime），
    --统一减偏移段数换算成帧轴段号，等待期的桶即为负段号；
    --（录播仅裁掉前期等待桶的数据、编号保留从 ~offset+1 起，减偏移后与直播同轴）
    local offsetIndex = self._MainControl:GetConfigControl():GetDanmakuWaitSegmentOffset()
    for _, range in ipairs(danmakuRangeList or table.empty) do
        danmakuModel:AddDanmakuData(range.RangeId - offsetIndex, range.Counts)
    end
end

--region 直播注册（弹幕联调用：Lua 层拉起/挂断直播会话）
-- 常规链路是 C# XRaceViewFrameDataManager.StartLive()/EndLive() 在 Enter(Live)/Exit 时发；
-- 弹幕联调/测试场景下允许 Lua 直接拉起（不入比赛场景也能收 NotifyRaceLiveSector/弹幕推送）。

---拉起直播会话（等价 C# StartLive：注册直播，服务器开始推比赛帧/弹幕）
---成功后可选返回服务器时间，供调用方对齐时间轴
function XRaceNetWorkControl:SendRegisterRaceLiveRequest()
    XNetwork.Call("RaceRegisterRaceLiveRequest", {}, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnRegisterRaceLiveReply(res)
    end)
end

---拉起直播回包处理，转发服务器时间和扇区数据供调用方初始化
---@param response table
function XRaceNetWorkControl:OnRegisterRaceLiveReply(response)
    local isSuccess = response.Code == XCode.Success
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_REGISTER_RACE_LIVE, isSuccess, response)
end

---挂断直播会话（等价 C# EndLive：注销直播，服务器停止推送）
---常规退出场景 C# Exit 会发；Lua 测试拉起的会话必须由本方法收尾，否则服务器侧会话悬挂
function XRaceNetWorkControl:SendUnregisterRaceLiveRequest()
    XNetwork.Call("RaceUnregisterRaceLiveRequest", {}, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnUnregisterRaceLiveReply(res)
    end)
end

---@param response table
function XRaceNetWorkControl:OnUnregisterRaceLiveReply(response)
    local isSuccess = response.Code == XCode.Success
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_UNREGISTER_RACE_LIVE, isSuccess)
end

--endregion

--region 赛事小报

---拉取全量已发布的赛事事件记录（含已结束比赛）
---@param isSilent boolean|nil 静默拉取：失败不弹错误码，供非玩家主动触发的场景使用
---@param cb fun(isSuccess:boolean)|nil 回包处理完成后的回调，供“等数据就绪再打开界面”的场景使用
function XRaceNetWorkControl:SendGetEventRecordRequest(isSilent, cb)
    XNetwork.Call("RaceGetNewsRequest", {}, function(res)
        local isSuccess = res.Code == XCode.Success
        if not isSuccess and not isSilent then
            XUiManager.TipCode(res.Code)
        end
        self:OnGetEventRecordReply(res)
        --回调晚于入库与事件派发，保证调用方在回调里取到的已是最新数据
        if cb then
            cb(isSuccess)
        end
    end)
end

---赛事事件记录回包：存入Model并通知数据已到达，业务处理由XRaceEventRecordControl承接
---@param response table 服务端RaceGetNewsResponse，列表字段名沿用协议的NewsConfigs
function XRaceNetWorkControl:OnGetEventRecordReply(response)
    if response.Code ~= XCode.Success then
        return
    end
    self._Model:UpdateEventRecords(response.NewsConfigs)
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GET_EVENT_RECORD)
end

--endregion 赛事事件记录


--region 投票


--endregion 赛事事件记录



--region 投票

---预测单场比赛
---@param guessId number 预测Id
---@param characterId number 预测角色，没有传0
---@param guessOpt number 预测选项，没有传0
function XRaceNetWorkControl:SendGuessSingleRoundRequest(guessId, characterId, guessOpt)
    local req = {
        GuessId = guessId,
        CharacterId = characterId,
        GuessOpt = guessOpt,
    }
    XNetwork.Call("RaceGuessSingleRoundRequest", req, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGuessSingleRoundReply(res)
    end)
end

function XRaceNetWorkControl:OnGuessSingleRoundReply(response)
    local isSuccess = response.Code == XCode.Success
    if isSuccess then
        self._Model:UpdateBaseRoundGuess(response.GuessId, response.CharacterId, response.GuessOpt)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_ROUND, isSuccess)
end

---单场比赛预测结果
---@param roundId number
function XRaceNetWorkControl:SendGuessSingleRoundResultRequest(roundId)
    local req = {
        RoundId = roundId,
    }
    XNetwork.Call("RaceGuessSingleRoundResultRequest", req, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGuessSingleRoundResultReply(roundId, res)
    end)
end

function XRaceNetWorkControl:OnGuessSingleRoundResultReply(roundId, response)
    local isSuccess = response.Code == XCode.Success
    if isSuccess then
        self._Model:UpdateBaseRoundResult(roundId, response.Results)
        self._MainControl:MarkRoundGuessDirty(roundId)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_ROUND_RESULT, isSuccess, roundId)
end

---单场比赛预测奖励领取
---@param roundId number
function XRaceNetWorkControl:SendGuessSingleRoundGainRewardRequest(roundId)
    local req = {
        RoundId = roundId,
    }
    XNetwork.Call("RaceGuessSingleRoundGainRewardRequest", req, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGuessSingleRoundGainRewardReply(roundId, res)
    end)
end

function XRaceNetWorkControl:OnGuessSingleRoundGainRewardReply(roundId, response)
    local isSuccess = response.Code == XCode.Success
    local itemCount = isSuccess and response.ItemCount or 0
    if isSuccess then
        self._Model:UpdateRoundRewardGain(roundId)
        self._MainControl:UpdateRoundResultData(roundId)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_ROUND_REWARD, isSuccess, itemCount)
end

---全局预测比赛
---@param guessId number 预测Id
---@param characterId number 预测角色，没有传0
---@param guessOpt number 预测选项，没有传0
function XRaceNetWorkControl:SendGuessGlobalRequest(guessId, characterId, guessOpt)
    local req = {
        GuessId = guessId,
        CharacterId = characterId,
        GuessOpt = guessOpt,
    }
    XNetwork.Call("RaceGuessGlobalRequest", req, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGuessGlobalReply(res)
    end)
end

function XRaceNetWorkControl:OnGuessGlobalReply(response)
    local isSuccess = response.Code == XCode.Success
    if isSuccess then
        self._Model:UpdateBaseMatchGuess(response.GuessId, response.CharacterId, response.GuessOpt)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_GLOBAL, isSuccess)
end

---全场比赛预测+结果
function XRaceNetWorkControl:SendGuessGlobalResultRequest()
    XNetwork.Call("RaceGuessGlobalResultRequest", {}, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGuessGlobalResultReply(res)
    end)
end

function XRaceNetWorkControl:OnGuessGlobalResultReply(response)
    local isSuccess = response.Code == XCode.Success
    if isSuccess then
        self._Model:UpdateBaseMatchResult(response.Results)
        self._MainControl:UpdateMatchResultData()
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_GLOBAL_RESULT, isSuccess)
end

---全场比赛预测领取
function XRaceNetWorkControl:SendGuessGlobalGainRewardRequest()
    XNetwork.Call("RaceGuessGlobalGainRewardRequest", {}, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGuessGlobalGainRewardReply(res)
    end)
end

function XRaceNetWorkControl:OnGuessGlobalGainRewardReply(response)
    local isSuccess = response.Code == XCode.Success
    local itemCount = isSuccess and response.ItemCount or 0
    if isSuccess then
        self._Model:UpdateMatchRewardGain()
        self._MainControl:UpdateMatchResultData()
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_GLOBAL_REWARD, isSuccess, itemCount)
end

---获取当前期的支持率
function XRaceNetWorkControl:SendCurRoundSupportRateRequest()
    XNetwork.Call("RaceCurRoundSupportRateRequest", {}, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnCurRoundSupportRateReply(res)
    end)
end

function XRaceNetWorkControl:OnCurRoundSupportRateReply(response)
    local isSuccess = response.Code == XCode.Success
    if isSuccess then
        self._Model:UpdateRoundSupport(response.RoundId, response.RaceGuessSupportInfos)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_SUPPORT_RATE_ROUND, isSuccess)
end

---获取全局支持率
function XRaceNetWorkControl:SendGlobalRoundSupportRateRequest()
    XNetwork.Call("RaceGlobalRoundSupportRateRequest", {}, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
        end
        self:OnGlobalRoundSupportRateReply(res)
    end)
end

function XRaceNetWorkControl:OnGlobalRoundSupportRateReply(response)
    local isSuccess = response.Code == XCode.Success
    if isSuccess then
        self._Model:UpdateMatchSupport(response.RaceGuessSupportInfos)
    end
    self._MainControl:DispatchEvent(XMVCA.XRace.EventIds.EVENT_REPLY_SUPPORT_RATE_GLOBAL, isSuccess)
end

--endregion

return XRaceNetWorkControl
