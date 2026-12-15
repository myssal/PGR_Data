---@class XRacePredictControl : XControl 预测界面选中状态控制（纯写入 Model 的 ViewModel；派发由 View 层以 UI 事件完成）
---最终口径：ViewModel 可写仅 _CurGuessId/_CurOptions，静态三件（页签题目绑定/候选列表/队伍角色）初始化一次仅 Get；
---页签类型/选项类型（角色态/队伍态）均由控制器经题目现场推导。
---@field private _MainControl XRaceControl
local XRacePredictControl = XClass(XControl, "XRacePredictControl")



--region 生命周期

function XRacePredictControl:OnInit()
    --ViewModel 挂在 Model 层（XRaceModel:GetPredictViewModel），随模块生命周期
end

function XRacePredictControl:AddAgencyEvent()
end

function XRacePredictControl:RemoveAgencyEvent()
end

function XRacePredictControl:OnRelease()
end

--endregion

--region 初始化

---@return XRacePredictViewModel
function XRacePredictControl:_GetViewModel()
    return self._Model:GetPredictViewModel()
end

---进入预测界面初始化（界面 OnStart 唯一初始化入口）
---@param roundId number 单场轮次Id
function XRacePredictControl:OnEnterPredictUI(roundId)
    local viewModel = self:_GetViewModel()
    local XRaceEnum = XMVCA.XRace.Enum

    --② 各页签题目绑定（按题目 GuessType 分类：14=角色赢 / 51=队伍赢 / 其他=特殊；同类先到先得，一次性确定）
    local guessIdConfigList = {}
    for _, id in ipairs(self:_GetCurGuesses()) do
        local voteType = self:GetVoteTypeByGuessId(id)
        if voteType and not guessIdConfigList[voteType] then
            guessIdConfigList[voteType] = id
        end
    end

    --③ 各候选类型列表（次序定死：角色 Id 升序 / 队伍 FixValue 锁定行 Id 升序）+ 各队角色列表
    local guessOptionsConfigList = {}
    local roleIds = self._MainControl:GetRoleIdsByRoundId(roundId) or {}
    table.sort(roleIds)
    guessOptionsConfigList[XRaceEnum.VoteType.Character] = roleIds
    local teamIds = {}
    local teamRoles = {}
    local teamConfigs = self._MainControl:GetConfigControl():GetRaceTeamConfigs()
    for _, cfg in pairs(teamConfigs or table.empty) do
        teamRoles[cfg.Id] = {}
        for _, rId in ipairs(cfg.Characters or table.empty) do
            if rId and rId > 0 then
                teamRoles[cfg.Id][#teamRoles[cfg.Id] + 1] = rId
            end
        end
        --FixValue>0 的行为投票锁定队伍（红蓝）；列未配置（nil）时回退全表兼容
        if not cfg.FixValue or cfg.FixValue > 0 then
            teamIds[#teamIds + 1] = cfg.Id
        end
    end
    table.sort(teamIds)
    guessOptionsConfigList[XRaceEnum.VoteType.Team] = teamIds

    --④ 静态三件一次性写入（唯一写入点，此后仅 Get）
    viewModel:Init(guessIdConfigList, guessOptionsConfigList, teamRoles)

    --已投恢复实际选项；未投按助理、历史支持与随机规则预选。
    local curOptions = {}
    for _, gId in pairs(guessIdConfigList) do
        if gId then
            local optionType = self:GetOptionTypeByGuessId(gId)
            if optionType then
                local voted
                if self._MainControl:IsPredict(roundId, gId) then
                    voted = self._MainControl:GetGuessProjectOption(roundId, gId)
                    if optionType == XRaceEnum.VoteType.Team then
                        --槽位语义=队伍Id（协议存选项Id，翻译对齐格子/队徽语义）
                        voted = self:GetTeamIdByGuessOption(gId, voted)
                    end
                end
                if self._MainControl:IsPredict(roundId, gId) then
                    curOptions[gId] = voted
                else
                    curOptions[gId] = self:_GetDefaultOption(roundId, optionType)
                end
            end
        end
    end
    viewModel:InitCurOptions(curOptions)

    self:SelectGuess(guessIdConfigList[XRaceEnum.VoteType.Character])
end

---按助理设置顺序匹配候选；首项为首席助理。
function XRacePredictControl:_GetAssistantDefault(optionType)
    local configControl = self._MainControl:GetConfigControl()
    local options = self:GetGuessOptions(optionType)
    local XRaceEnum = XMVCA.XRace.Enum
    for _, outCharId in ipairs(XPlayer.DisplayCharIdList or table.empty) do
        local roleId = configControl:GetRaceCharidByOutCharID(outCharId)
        if roleId then
            local optionId = roleId
            if optionType == XRaceEnum.VoteType.Team then
                local team = configControl:GetRaceTeamByCharacterId(roleId)
                optionId = team and team.Id
            end
            for _, candidate in ipairs(options) do
                if candidate == optionId then
                    return optionId
                end
            end
        end
    end
end

---角色仅查上一场；队伍倒序查最近已支持的队伍。
function XRacePredictControl:_GetHistoryDefault(roundId, optionType)
    local configControl = self._MainControl:GetConfigControl()
    local rounds = configControl:GetSortRoundId()
    local currentIndex = table.indexof(rounds, roundId)
    if not currentIndex or currentIndex <= 1 then
        return nil
    end
    local XRaceEnum = XMVCA.XRace.Enum
    local firstIndex = optionType == XRaceEnum.VoteType.Character and currentIndex - 1 or 1
    for index = currentIndex - 1, firstIndex, -1 do
        local previousRoundId = rounds[index]
        local round = configControl:GetEtcdRoundConfig(previousRoundId)
        for _, guessId in ipairs(round.Guess or table.empty) do
            if self:GetVoteTypeByGuessId(guessId) == optionType and self._MainControl:IsPredict(previousRoundId, guessId) then
                local optionId = self._MainControl:GetGuessProjectOption(previousRoundId, guessId)
                if optionType == XRaceEnum.VoteType.Team then
                    optionId = self:GetTeamIdByGuessOption(guessId, optionId)
                end
                for _, candidate in ipairs(self:GetGuessOptions(optionType)) do
                    if candidate == optionId then
                        return optionId
                    end
                end
                return nil
            end
        end
    end
end

---仅用于未投题目的界面预选，不发送投票。
function XRacePredictControl:_GetDefaultOption(roundId, optionType)
    local XRaceEnum = XMVCA.XRace.Enum
    local optionId
    if optionType == XRaceEnum.VoteType.Team then
        optionId = self:_GetHistoryDefault(roundId, optionType) or self:_GetAssistantDefault(optionType)
    else
        optionId = self:_GetAssistantDefault(optionType) or self:_GetHistoryDefault(roundId, optionType)
    end
    local options = self:GetGuessOptions(optionType)
    for _, candidate in ipairs(options) do
        if candidate == optionId then
            return optionId
        end
    end
    if #options > 0 then
        return options[math.random(#options)]
    end
end

---本期题目列表（当前轮 Etcd.Guess）
---@return number[]
function XRacePredictControl:_GetCurGuesses()
    local roundInfo = self._MainControl:GetCurRoundInfo()
    return (roundInfo and roundInfo.Etcd and roundInfo.Etcd.Guess) or table.empty
end

---是否需要重初始化（题源晚到场景：Etcd.Guess 已到但 Model 当前题为空——OnStart 时题源未到初始化成空）
---本期真无题（题源空）返回 false，不会循环重置
---@return boolean
function XRacePredictControl:NeedReInit()
    local viewModel = self:_GetViewModel()
    if viewModel:GetCurGuessId() then
        return false
    end
    return #self:_GetCurGuesses() > 0
end

---题目→候选状态推导（由 RaceGuessType 表指出：NeedCharacter=角色态 / IsGuessTeam=队伍态；与页签无关，问题类题目也据此判态）
---@param guessId number|nil nil=本期无该类型题（卡片空态），直接无候选态
---@return number|nil XRaceEnum.VoteType.Character / .Team；缺配置或无候选类返回 nil
function XRacePredictControl:GetOptionTypeByGuessId(guessId)
    if not guessId then
        return nil
    end
    local XRaceEnum = XMVCA.XRace.Enum
    local guessCfg = self._MainControl:GetRaceGuessById(guessId)
    if not guessCfg then
        return nil
    end
    local typeCfg = self._MainControl:GetConfigControl():GetRaceGuessTypeById(guessCfg.GuessType)
    if not typeCfg then
        return nil
    end
    if typeCfg.NeedCharacter then
        return XRaceEnum.VoteType.Character
    elseif typeCfg.IsGuessTeam then
        return XRaceEnum.VoteType.Team
    end
    return nil
end

---题目→页签类型推导（按题目配置的 GuessType：14=角色赢 / 51=队伍赢 / 其他=特殊——后端约定值）
---@param guessId number|nil
---@return number|nil XRaceEnum.VoteType（页签）
function XRacePredictControl:GetVoteTypeByGuessId(guessId)
    if not guessId then
        return nil
    end
    local guessCfg = self._MainControl:GetRaceGuessById(guessId)
    if not guessCfg then
        return nil
    end
    local XRaceEnum = XMVCA.XRace.Enum
    if guessCfg.GuessType == XRaceEnum.GuessType.RoleRank then
        return XRaceEnum.VoteType.Character
    elseif guessCfg.GuessType == XRaceEnum.GuessType.TeamWin then
        return XRaceEnum.VoteType.Team
    end
    return XRaceEnum.VoteType.Special
end

--endregion

--region 统一读写（可写仅 _CurGuessId/_CurOptions，均经本组接口）

---选中题目（页签点击/外部带入统一写入口）：写当前题目+可选初始选项
---@param guessId number|nil 题目Id（页签类型经它推导）
---@param optionId number|nil 初始/恢复的选中选项（角色Id或队伍Id；nil=不动当前题槽）
---@return boolean 是否变更
function XRacePredictControl:SelectGuess(guessId, optionId)
    local viewModel = self:_GetViewModel()
    if viewModel:GetCurGuessId() == guessId and (optionId == nil or viewModel:GetCurOption() == optionId) then
        return false
    end
    viewModel:SetCurGuessId(guessId)
    if optionId ~= nil then
        viewModel:SetCurOption(optionId)
    end
    return true
end

---选中候选（角色格/队伍格点击统一入口；选项类型由当前题目推导，具体选项由本控制器确定语义）
---@param optionId number 角色Id或队伍Id
---@return boolean 是否变更
function XRacePredictControl:TrySelectOption(optionId)
    local viewModel = self:_GetViewModel()
    if viewModel:GetCurOption() == optionId then
        return false
    end
    viewModel:SetCurOption(optionId)
    return true
end

---获得当前选中（统一读接口：页签类型 / 题目 / 选项；页签与选项类型均由控制器推导，供各 View 消费）
---@return number|nil voteType XRaceEnum.VoteType（页签，由题目推导）
---@return number|nil guessId 当前题目
---@return number|nil option 当前选中选项（角色Id/队伍Id，语义由题目推导）
function XRacePredictControl:GetCurSelection()
    local viewModel = self:_GetViewModel()
    local guessId = viewModel:GetCurGuessId()
    return self:GetVoteTypeByGuessId(guessId), guessId, viewModel:GetCurOption()
end

---当前选中选项（角色Id/队伍Id；语义由当前题目推导）
---@return number|nil
function XRacePredictControl:GetCurOption()
    return self:_GetViewModel():GetCurOption()
end

---重置选中信息（界面销毁/重进时由 View 层调用）
function XRacePredictControl:ResetSelection()
    self:_GetViewModel():Reset()
end

--endregion

--region 查询

---当前候选状态（推导：由当前题目查表；与页签无关）
---@return number|nil XRaceEnum.VoteType.Character / .Team
function XRacePredictControl:GetCurOptionType()
    return self:GetOptionTypeByGuessId(self:_GetViewModel():GetCurGuessId())
end

---某页签绑定的题目（初始化时已定，界面存续期恒定）
---@param voteType number XRaceEnum.VoteType（页签）
---@return number|nil
function XRacePredictControl:GetGuessId(voteType)
    return self:_GetViewModel():GetGuessId(voteType)
end

---某候选类型的选项列表（初始化时已定序；角色 Id 升序 / 队伍 FixValue 锁定行 Id 升序）
---@param optionType number XRaceEnum.VoteType.Character / .Team（候选类型）
---@return number[]
function XRacePredictControl:GetGuessOptions(optionType)
    return self:_GetViewModel():GetGuessOptions(optionType)
end

---获得指定队伍的角色列表（输入队伍type；初始化时经 RaceTeam.Characters 定序）
---@param teamId number 队伍Id
---@return number[]
function XRacePredictControl:GetTeamRoleIds(teamId)
    return self:_GetViewModel():GetTeamRoleIds(teamId)
end

--region 队伍Id ↔ 题目选项Id 翻译（按候选序映射：题 GuessOptions[n] ↔ 队伍候选列表第 n 项；角色态直传无需翻译）

---选中队伍Id → 协议选项Id（提交侧用：GuessOpt 填此值，非队伍Id）
---@param guessId number 题目Id
---@param teamId number 选中队伍Id（RaceTeam.Id）
---@return number|nil 协议选项Id（GuessOptions 对应项）；未命中返回 nil
function XRacePredictControl:GetGuessOptionByTeamId(guessId, teamId)
    local guessCfg = self._MainControl:GetRaceGuessById(guessId)
    if not guessCfg or not guessCfg.GuessOptions then
        return nil
    end
    local teamIds = self:GetGuessOptions(XMVCA.XRace.Enum.VoteType.Team)
    for i, id in ipairs(teamIds) do
        if id == teamId then
            return guessCfg.GuessOptions[i]
        end
    end
    return nil
end

---协议选项Id → 队伍Id（显示侧用：已投回包/数据的选项Id翻译成队伍Id 查队徽）
---@param guessId number 题目Id
---@param optionId number 协议选项Id（GuessOptions 对应项）
---@return number|nil 队伍Id（RaceTeam.Id）；未命中返回 nil
function XRacePredictControl:GetTeamIdByGuessOption(guessId, optionId)
    local guessCfg = self._MainControl:GetRaceGuessById(guessId)
    if not guessCfg or not guessCfg.GuessOptions then
        return nil
    end
    local teamIds = self:GetGuessOptions(XMVCA.XRace.Enum.VoteType.Team)
    for i, opt in ipairs(guessCfg.GuessOptions) do
        if opt == optionId then
            return teamIds[i]
        end
    end
    return nil
end

--endregion

---本队出场成员（推导：队伍角色列表 ∩ 本局出场角色）
---@param teamId number 队伍Id
---@return number[]
function XRacePredictControl:GetTeamMembers(teamId)
    local roundRoleSet = {}
    for _, roleId in ipairs(self:GetGuessOptions(XMVCA.XRace.Enum.VoteType.Character)) do
        roundRoleSet[roleId] = true
    end
    local members = {}
    for _, roleId in ipairs(self:GetTeamRoleIds(teamId)) do
        if roundRoleSet[roleId] then
            members[#members + 1] = roleId
        end
    end
    return members
end

---当前题目的选项支持率（轮次与题目取当前选中，格子直接消费免越层）
---@param id number 角色Id或队伍Id（角色态直传；队伍态传队伍Id，内部翻译成协议选项Id再查）
---@return number|nil
function XRacePredictControl:GetCurGuessVotingRate(id)
    local _, guessId = self:GetCurSelection()
    local submitId = id
    -- 队伍态：格子/顶栏传的是队伍Id，但支持率缓存 key 是协议选项Id（AnalysisBaseSupport 里 Option2SupportRateDict 的 optionIdx），需翻译对齐
    if self:GetCurOptionType() == XMVCA.XRace.Enum.VoteType.Team then
        submitId = self:GetGuessOptionByTeamId(guessId, id)
        if not submitId then
            return nil
        end
    end
    return self._MainControl:GetVotingRate(self._MainControl:GetCurRound(), guessId, submitId)
end

---是否处于预测时间内（当前轮竞猜态；提交/踢回/按钮态统一判定）
---@return boolean
function XRacePredictControl:IsInGuessTime()
    local roundInfo = self._MainControl:GetCurRoundInfo()
    return roundInfo and roundInfo.State == XEnumConst.Race.RoundState.Guess
end

---当前题目是否特殊梗项（页签③猜问题；文案"已预测/已支持"的判定源）
---@return boolean
function XRacePredictControl:IsCurGuessOptionHasBeenVoted()
    return self:GetCurSelection() == XMVCA.XRace.Enum.VoteType.Special
end

---当前选中的候选是否已投票（已支持标签判定，角色/队伍同用）
---队伍态：服务器已投值为协议选项Id、槽位为队伍Id，先翻译对齐再比对
---@return boolean
function XRacePredictControl:IsCurOptionVoted()
    local _, guessId, option = self:GetCurSelection()
    if not guessId or not option then
        return false
    end
    local votedId = self._MainControl:GetGuessProjectOption(self._MainControl:GetCurRound(), guessId)
    if not votedId then
        return false
    end
    if self:GetCurOptionType() == XMVCA.XRace.Enum.VoteType.Team then
        local votedTeamId = self:GetTeamIdByGuessOption(guessId, votedId)
        return votedTeamId ~= nil and votedTeamId == option
    end
    return votedId == option
end

--endregion

return XRacePredictControl
