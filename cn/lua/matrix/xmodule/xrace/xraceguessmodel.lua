---@class XRaceGuessModel : XModelBase 竞猜数据
---@field private _MainModel XRaceModel
---@field private _GuessInfoDict table<number,table<number,GuessInfo>> 竞猜信息 key=存储键、竞猜Id
---@field private _UnclaimedDict table<number,table<number,boolean>> 奖励未领取的竞猜项 key=存储键、竞猜Id
---@field private _GuessStateDict table<number,table<number,number>> 竞猜结果状态 key=存储键、竞猜Id
---@field private _DirtyDict table<number,boolean> 构建状态 key=存储键，false表示已构建且有效，nil或true均表示需要构建
local XRaceGuessModel = XClass(XModelBase, "XRaceGuessModel")

local PropertyType = XEnumConst.Race.PropertyType
local GuessState = XEnumConst.Race.GuessState

---赛事竞猜的存储键，比赛Id从1开始，两者不会冲突
local MatchGuessKey = 0

--region 生命周期

function XRaceGuessModel:OnInit()
    self._GuessInfoDict = {}
    self._UnclaimedDict = {}
    self._GuessStateDict = {}
    self._DirtyDict = {}
end

function XRaceGuessModel:ClearPrivate()
    --全部是由服务端基础数据派生出来的缓存，离开模块后作废，重进时按当前数据重建
    self:_ClearAll()
end

function XRaceGuessModel:ResetAll()
    self:_ClearAll()
end

function XRaceGuessModel:_ClearAll()
    self._GuessInfoDict = {}
    self._UnclaimedDict = {}
    self._GuessStateDict = {}
    self._DirtyDict = {}
end

--endregion 生命周期

--region 构建

---单场竞猜与赛事竞猜共用一套存储，由存储键区分
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
---@return number
function XRaceGuessModel:_GetRoundKey(roundId)
    return roundId or MatchGuessKey
end

---服务端基础数据有变化时打脏，不立即重建，下次读取时才按最新数据算一次
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
function XRaceGuessModel:MarkDirty(roundId)
    self._DirtyDict[self:_GetRoundKey(roundId)] = true
end

---确保该存储键的数据可用：没构建过或已打脏时全量重建一次
---@param roundKey number
function XRaceGuessModel:_EnsureBuild(roundKey)
    if self._DirtyDict[roundKey] == false then
        return
    end
    self._GuessInfoDict[roundKey] = {}
    self._UnclaimedDict[roundKey] = {}
    self._GuessStateDict[roundKey] = {}
    if roundKey == MatchGuessKey then
        self:_BuildMatchGuess()
        self:_BuildMatchResult()
    else
        self:_BuildRoundGuess(roundKey)
        self:_BuildRoundResult(roundKey)
    end
    self._DirtyDict[roundKey] = false
end

---取某个预测项目的信息，没有则新建一条只带Id的空记录
---@return GuessInfo
function XRaceGuessModel:_GetOrCreateGuessInfo(roundKey, guessId)
    local infoDict = self._GuessInfoDict[roundKey]
    local info = infoDict[guessId]
    if not info then
        info = {}
        info.GuessId = guessId
        infoDict[guessId] = info
    end
    return info
end

---记录玩家的预测选择
function XRaceGuessModel:_SetPlayerGuess(roundKey, guessId, roleId, optionIndex)
    local info = self:_GetOrCreateGuessInfo(roundKey, guessId)

    info.GuessRoleId = roleId
    info.GuessOptionIndex = optionIndex
end

---记录某个预测项目开奖时完成的成就数量，数据来自玩家该项的预测信息
---@param count number|nil 未参与该项竞猜时没有预测信息，按0处理
function XRaceGuessModel:_SetTaskFinishCount(roundKey, guessId, count)
    local info = self:_GetOrCreateGuessInfo(roundKey, guessId)

    info.TaskFinishCount = count or 0
end

---所选角色是否与其他正确答案角色同名次。
function XRaceGuessModel:_IsGuessRoleRankParallel(guessRoleId, baseResultDatas)
    if not XTool.IsNumberValidEx(guessRoleId) or guessRoleId < 0 or XTool.IsTableEmpty(baseResultDatas) then
        return false
    end

    local guessRank
    for _, data in pairs(baseResultDatas) do
        if data.CharacterId == guessRoleId and XTool.IsNumberValidEx(data.RankParam) and data.RankParam > 0 then
            guessRank = data.RankParam
            break
        end
    end
    if not guessRank then
        return false
    end

    for _, data in pairs(baseResultDatas) do
        if data.CharacterId ~= guessRoleId and XTool.IsNumberValidEx(data.CharacterId)
            and data.CharacterId > 0 and data.RankParam == guessRank then
            return true
        end
    end
    return false
end

---汇总结果中的全部答案角色：同名次角色、互相超越角色对双方均计入，按下发顺序去重
---@param baseResultDatas table[] 服务端下发的RaceGuessFinalResult列表
---@return number[]
function XRaceGuessModel:_BuildResultRoleIds(baseResultDatas)
    local roleIds = {}
    local added = {}
    local function addRole(roleId)
        if XTool.IsNumberValid(roleId) and roleId > 0 and not added[roleId] then
            added[roleId] = true
            table.insert(roleIds, roleId)
        end
    end
    for _, data in ipairs(baseResultDatas) do
        addRole(data.CharacterId)
        addRole(data.OtherCharacterId)
    end
    return roleIds
end

---汇总结果中的全部答案选项Id（队伍/选项类平局时会有多个，按下发顺序去重）
---@param baseResultDatas table[] 服务端下发的RaceGuessFinalResult列表
---@return number[]
function XRaceGuessModel:_BuildResultOptionIds(baseResultDatas)
    local optionIds = {}
    local added = {}
    for _, data in ipairs(baseResultDatas) do
        local optionId = data.OptionId
        if XTool.IsNumberValid(optionId) and optionId > 0 and not added[optionId] then
            added[optionId] = true
            optionIds[#optionIds + 1] = optionId
        end
    end
    return optionIds
end

---记录某个预测项目的实际结果
function XRaceGuessModel:_SetResultData(roundKey, guessId, baseGuessData, baseResultDatas)
    local info = self:_GetOrCreateGuessInfo(roundKey, guessId)

    -- 名次/次数/时间/速度
    local baseResultData = baseResultDatas[1]
    local property = self._MainModel:GetGuessPropertyType(guessId)
    if property == PropertyType.Rank then
        info.ResultPropertyValue = baseResultData.RankParam
        info.GuessPropertyValue = baseGuessData and baseGuessData.RankParam
        info.IsGuessRoleRankParallel = self:_IsGuessRoleRankParallel(info.GuessRoleId, baseResultDatas)
    elseif property == PropertyType.Speed then
        info.ResultPropertyValue = baseResultData.SpeedParam
        info.GuessPropertyValue = baseGuessData and baseGuessData.SpeedParam
    elseif property == PropertyType.Time then
        info.ResultPropertyValue = baseResultData.TimeParam
        info.GuessPropertyValue = baseGuessData and baseGuessData.TimeParam
    elseif property == PropertyType.Times then
        info.ResultPropertyValue = baseResultData.TimesParam
        info.GuessPropertyValue = baseGuessData and baseGuessData.TimesParam
    else
        XLog.Error(string.format("未知类型:%s", info.ResultPropertyValue))
    end

    --多人同名次、互相超越角色对双方均计入答案
    info.ResultRoleIds = self:_BuildResultRoleIds(baseResultDatas)

    -- 实际选项由服务端结果提供，未参与竞猜时也需要保留。
    info.ResultOptionIndex = baseResultData.OptionId
    info.ResultOptionIds = self:_BuildResultOptionIds(baseResultDatas)
end

---构建单场竞猜数据
function XRaceGuessModel:_BuildRoundGuess(roundId)
    local basePlayerData = self._MainModel:GetBasePlayerData()
    local roundGuess = basePlayerData and basePlayerData.RoundGuessDict[roundId]
    if XTool.IsTableEmpty(roundGuess) then
        return
    end

    for guessId, baseInfo in pairs(roundGuess.RaceRoundGuessInfoDict) do
        self:_SetPlayerGuess(roundId, guessId, baseInfo.CharacterId, baseInfo.OptionId)
    end
end

---构建单场竞猜结果
function XRaceGuessModel:_BuildRoundResult(roundId)
    local baseDatas = self._MainModel:GetBaseRoundGuessResult()
    local baseGuesses = baseDatas and baseDatas[roundId]
    if XTool.IsTableEmpty(baseGuesses) then
        return
    end

    local unclaimeds = self._UnclaimedDict[roundId]
    local guessStates = self._GuessStateDict[roundId]
    for _, baseGuess in pairs(baseGuesses) do
        local guessId = baseGuess.GuessId
        local info = baseGuess.PlayerGuessInfo
        -- 选择以本次回包为准；未参与时清除旧选择，无实际答案也需同步。
        self:_SetPlayerGuess(roundId, guessId, info and info.CharacterId, info and info.OptionId)
        -- 成就数随玩家预测信息下发，要在跳过无结果项之前先记下来，未开奖时也同步为服务端当前值
        self:_SetTaskFinishCount(roundId, guessId, info and info.TaskFinishCount)
        if XTool.IsTableEmpty(baseGuess.ResultGuessResults) then
            --预测没有结果
            goto continue
        end
        if info then
            self:_SetResultData(roundId, guessId, info.RaceGuessFinalResult, baseGuess.ResultGuessResults)
            if info.GuessState == GuessState.GuessSuccess and not info.IsGain then
                -- 未领取奖励的预测项目
                unclaimeds[guessId] = true
            end
            guessStates[guessId] = info.GuessState
        else
            self:_SetResultData(roundId, guessId, nil, baseGuess.ResultGuessResults)
            guessStates[guessId] = GuessState.GuessFail
        end
        :: continue ::
    end
end

---构建赛事竞猜数据
function XRaceGuessModel:_BuildMatchGuess()
    local basePlayerData = self._MainModel:GetBasePlayerData()
    local matchGuess = basePlayerData and basePlayerData.GlobalGuessDict
    if XTool.IsTableEmpty(matchGuess) then
        return
    end

    for guessId, baseInfo in pairs(matchGuess) do
        self:_SetPlayerGuess(MatchGuessKey, guessId, baseInfo.CharacterId, baseInfo.OptionId)
    end
end

---构建赛事竞猜结果
function XRaceGuessModel:_BuildMatchResult()
    local unclaimeds = self._UnclaimedDict[MatchGuessKey]
    local guessStates = self._GuessStateDict[MatchGuessKey]
    local baseGuesses = self._MainModel:GetBaseMatchGuessResult()
    if XTool.IsTableEmpty(baseGuesses) then
        --服务端在登录协议里有下发IsGain
        local basePlayerData = self._MainModel:GetBasePlayerData()
        local matchGuess = basePlayerData and basePlayerData.GlobalGuessDict
        if not XTool.IsTableEmpty(matchGuess) then
            for guessId, info in pairs(matchGuess) do
                if info.GuessState == GuessState.GuessSuccess and not info.IsGain then
                    -- 未领取奖励的预测项目
                    unclaimeds[guessId] = true
                end
            end
        end
        return
    end

    for _, baseGuess in pairs(baseGuesses) do
        local guessId = baseGuess.GuessId
        local info = baseGuess.PlayerGuessInfo
        -- 选择以本次回包为准；未参与时清除旧选择，无实际答案也需同步。
        self:_SetPlayerGuess(MatchGuessKey, guessId, info and info.CharacterId, info and info.OptionId)
        -- 成就数随玩家预测信息下发，要在跳过无结果项之前先记下来，未开奖时也同步为服务端当前值
        self:_SetTaskFinishCount(MatchGuessKey, guessId, info and info.TaskFinishCount)
        if XTool.IsTableEmpty(baseGuess.ResultGuessResults) then
            --预测没有结果（赛事预测不会 做个保底）
            goto continue
        end
        self:_SetResultData(MatchGuessKey, guessId, info and info.RaceGuessFinalResult, baseGuess.ResultGuessResults)
        if info then
            if info.GuessState == GuessState.GuessSuccess and not info.IsGain then
                -- 未领取奖励的预测项目
                unclaimeds[guessId] = true
            end
            guessStates[guessId] = info.GuessState
        end
        :: continue ::
    end
end

--endregion 构建

--region 数据读取

---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
---@return GuessInfo
function XRaceGuessModel:GetGuessInfo(roundId, guessId)
    local roundKey = self:_GetRoundKey(roundId)
    self:_EnsureBuild(roundKey)
    return self._GuessInfoDict[roundKey][guessId]
end

---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
---@return table<number,GuessInfo>
function XRaceGuessModel:GetGuessInfoDict(roundId)
    local roundKey = self:_GetRoundKey(roundId)
    self:_EnsureBuild(roundKey)
    return self._GuessInfoDict[roundKey]
end

---是否预测
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
function XRaceGuessModel:IsPredict(roundId, guessId)
    local info = self:GetGuessInfo(roundId, guessId)
    if not info then
        return false
    end
    return XTool.IsNumberValid(info.GuessRoleId) or XTool.IsNumberValid(info.GuessOptionIndex)
end

---预测是否产生了结果
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
function XRaceGuessModel:HasResult(roundId, guessId)
    return self:_GetGuessState(roundId, guessId) ~= nil
end

---是否预测成功
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
function XRaceGuessModel:IsPredictSuccess(roundId, guessId)
    return self:_GetGuessState(roundId, guessId) == GuessState.GuessSuccess
end

---是否未开奖
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
function XRaceGuessModel:IsWaitOpen(roundId, guessId)
    if not self._MainModel:IsAllMatchFinish() then
        return true --比赛还未结束
    end
    return self:_GetGuessState(roundId, guessId) == GuessState.WaitOpen
end

---是否全部奖励已经领取
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
function XRaceGuessModel:IsAllRewardGain(roundId)
    local roundKey = self:_GetRoundKey(roundId)
    self:_EnsureBuild(roundKey)
    return XTool.IsTableEmpty(self._UnclaimedDict[roundKey])
end

---是否奖励未领取
---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
function XRaceGuessModel:IsRewardGain(roundId, guessId)
    local roundKey = self:_GetRoundKey(roundId)
    self:_EnsureBuild(roundKey)
    return not self._UnclaimedDict[roundKey][guessId]
end

---@param roundId number|nil 传nil表示赛事竞猜，否则表示单场竞猜
---@return number|nil
function XRaceGuessModel:_GetGuessState(roundId, guessId)
    local roundKey = self:_GetRoundKey(roundId)
    self:_EnsureBuild(roundKey)
    return self._GuessStateDict[roundKey][guessId]
end

--endregion 数据读取

return XRaceGuessModel

---@class GuessInfo
---@field GuessId number
---@field GuessRoleId number 预测角色Id
---@field GuessOptionIndex number 预测选项索引
---@field ResultRoleIds number[] 实际角色Id（可能有多个；含同名次角色及互相超越角色对双方，已去重）
---@field ResultOptionIndex number 实际选项索引
---@field ResultOptionIds number[]|nil 实际选项Id列表（平局时有多个，已去重）
---@field GuessPropertyValue number 预测对象属性值
---@field ResultPropertyValue number 实际结果属性值
---@field IsGuessRoleRankParallel boolean|nil 排名类竞猜中所选角色是否与其他正确答案角色同名次
---@field TaskFinishCount number 本次开奖该竞猜项完成的成就数量，无数据时为0
