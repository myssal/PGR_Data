---@class XRacePredictViewModel 预测界面数据容器（View 数据层，经 PredictControl 读写）
---最终数据模型：
---  可写（仅经 PredictControl 统一接口）：_CurGuessId / _CurOptions
---  静态（OnEnterPredictUI 一次性初始化，之后仅 Get）：_GuessIdConfigList / _GuessOptionsConfigList / _TeamRoles
---  其余（页签类型/选项类型）由控制器经题目现场推导，不落存
---@field private _CurGuessId number|nil 当前题目Id（页签类型由它推导）
---@field private _CurOptions table<number, number|nil> 各题目选中选项（选中具体 guessId 后定位；key=guessId，选项语义由控制器推导）
---@field private _GuessIdConfigList table<number, number|nil> 各页签绑定的题目 key=VoteType（界面显示用，仅首次初始化）
---@field private _GuessOptionsConfigList table<number, number[]> 各候选类型（OptionType）的选项列表（角色/队伍；选中题目后按候选态定位，仅首次初始化）
---@field private _TeamRoles table<number, number[]> 各队伍角色列表 key=teamId（仅首次初始化）
local XRacePredictViewModel = XClass(XModelBase, "XRacePredictViewModel")

function XRacePredictViewModel:Ctor()
    self:Reset()
end

---重置全部（界面重进/切场时由 PredictControl 调用）
function XRacePredictViewModel:Reset()
    self._CurGuessId = nil
    self._CurOptions = {}
    self._GuessIdConfigList = {}
    self._GuessOptionsConfigList = {}
    self._TeamRoles = {}
end

function XRacePredictViewModel:ClearPrivate()
end


---进入初始化（唯一静态写入入口，由 PredictControl OnEnterPredictUI 调用一次；此后静态三件仅 Get）
---@param guessIdConfigList table<number, number|nil> 各页签绑定的题目 key=VoteType
---@param guessOptionsConfigList table<number, number[]> 各候选类型的选项列表 key=OptionType
---@param teamRoles table<number, number[]> 各队伍角色列表 key=teamId
function XRacePredictViewModel:Init(guessIdConfigList, guessOptionsConfigList, teamRoles)
    self:Reset()
    self._GuessIdConfigList = guessIdConfigList
    self._GuessOptionsConfigList = guessOptionsConfigList
    self._TeamRoles = teamRoles
end

---各题目选项槽初始化（初始化性质写入；已投取所投值，未投取候选列表第一个）
---@param curOptions table<number, number|nil> key=guessId
function XRacePredictViewModel:InitCurOptions(curOptions)
    self._CurOptions = curOptions
end

--region 可写：当前选中（仅经 PredictControl 统一接口改）

---@return number|nil
function XRacePredictViewModel:GetCurGuessId()
    return self._CurGuessId
end

---@param guessId number|nil
function XRacePredictViewModel:SetCurGuessId(guessId)
    self._CurGuessId = guessId
end

---写当前题目的选中选项
---@param optionId number|nil
function XRacePredictViewModel:SetCurOption(optionId)
    self._CurOptions[self._CurGuessId] = optionId
end

---读当前题目的选中选项
---@return number|nil
function XRacePredictViewModel:GetCurOption()
    return self._CurOptions[self._CurGuessId]
end

--endregion

--region 静态：Init 一次性写入，之后仅 Get

---某页签绑定的题目
---@param voteType number XRaceEnum.VoteType
---@return number|nil
function XRacePredictViewModel:GetGuessId(voteType)
    return self._GuessIdConfigList[voteType]
end

---某候选类型的选项列表（角色/队伍）
---@param optionType number XRaceEnum.VoteType.Character / .Team
---@return number[]
function XRacePredictViewModel:GetGuessOptions(optionType)
    return self._GuessOptionsConfigList[optionType] or table.empty
end

---指定队伍的角色列表
---@param teamId number
---@return number[]
function XRacePredictViewModel:GetTeamRoleIds(teamId)
    return self._TeamRoles[teamId] or table.empty
end

--endregion

return XRacePredictViewModel
