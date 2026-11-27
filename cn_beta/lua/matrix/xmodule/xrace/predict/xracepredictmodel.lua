---@class XRacePredictModel : XModelBase 预测（竞猜）协议数据 Model
---纯记录后端协议数据；生命周期随模块（重登/活动重置时清），不因预测界面的进出而清理或改变
---（界面态选中信息在 XRacePredictViewModel，勿混）
---@field _MainModel XRaceModel
---@field private _RoundGuessDict table<number, XRaceGuessData> 单场竞猜数据 key=RoundId（协议下发）
---@field private _MatchGuess XRaceGuessData|nil 赛事竞猜数据（协议下发）
---@field private _RoundGuessResult table<number, table> 单场竞猜结果 key=RoundId（协议下发）
---@field private _MatchGuessResult table|nil 赛事竞猜结果（协议下发）
---@field private _RoundSupportDict table<number, table<number, table<number, number>>> 单场竞猜支持率 key=roundId、guessId、角色Id/选项Id
---@field private _MatchSupportDict table<number, table<number, number>> 赛事竞猜支持率 key=guessId、角色Id/选项Id
local XRacePredictModel = XClass(XModelBase, "XRacePredictModel")

function XRacePredictModel:OnInit()
    self:ResetAll()
end

---Control 生命周期结束钩子（基类协议）：本 Model 存协议数据，生命周期随模块而非 Control，
---界面/Control 销毁不清（数据跨界面存续），模块级重置统一走 ResetAll
function XRacePredictModel:ClearPrivate()
end

function XRacePredictModel:ResetAll()
    self._RoundGuessDict = {}
    self._MatchGuess = nil
    self._RoundGuessResult = {}
    self._MatchGuessResult = nil
    self._RoundSupportDict = {}
    self._MatchSupportDict = {}
end

return XRacePredictModel
