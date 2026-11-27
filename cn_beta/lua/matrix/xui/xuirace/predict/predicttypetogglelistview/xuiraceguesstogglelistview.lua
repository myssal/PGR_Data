-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceGuessToggleListView : XUiNode 投票切换栏（左侧固定三张卡片：支持选手/支持队伍/当日特殊预测梗项）
---卡片点击/选中/已投刷新均自持（Cell 内绑 Btn+读 Model）；本类只负责建卡与绑题（题解析经 PredictControl）
---三卡同构：单模板 ToggleCell 克隆分配（模板自己+克隆 2 张=3 张，按页签类型绑题；横向排布由容器 LayoutGroup 承担）
---@field ToggleCell UiObject 卡片模板（三页签共用同构结构，含模板自身共 3 张）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePredict
---@field _Control XRaceControl
---@field private _Cards XUiRacePredictTypeToggleCell[] 下标=XRaceEnum.VoteType
---@field private _RoundId number|nil 单场轮次Id（全局预测为 nil）
local XUiRaceGuessToggleListView = XClass(XUiNode, "XUiRaceGuessToggleListView")

---建固定三张卡（模板自己当第一张 + 克隆两张；点击绑定/事件监听/自刷由各卡自持）
---@param roundId number|nil 单场轮次Id（nil=全局预测）
function XUiRaceGuessToggleListView:OnStart(roundId)
    self._RoundId = roundId

    local XUiRacePredictTypeToggleCell = require("XUi/XUiRace/Predict/PredictTypeToggleListView/XUiRacePredictTypeToggleCell")
    local XRaceEnum = XMVCA.XRace.Enum
    local voteTypes = { XRaceEnum.VoteType.Character, XRaceEnum.VoteType.Team, XRaceEnum.VoteType.Special }
    self._Cards = {}
    for i, voteType in ipairs(voteTypes) do
        local node
        if i == 1 then
            --模板自己当第一张（角色卡）
            node = self.ToggleCell
        else
            --克隆两张（队伍/梗项卡；克隆体入模板父节点，横向排布由容器 LayoutGroup 承担；经 XUiHelper.Instantiate 项目封装）
            node = XUiHelper.Instantiate(self.ToggleCell, self.ToggleCell.transform.parent)
        end
        ---@type XUiRacePredictTypeToggleCell
        self._Cards[voteType] = XUiRacePredictTypeToggleCell.New(node, self, voteType, roundId)
    end
    --建卡完毕立即绑题刷新（Model 已在 MainView OnStart 经 OnEnterPredictUI 初始化就绪：先数据后刷新）
    self:Refresh()
end

function XUiRaceGuessToggleListView:OnEnable()
    self:Refresh()
end

function XUiRaceGuessToggleListView:OnDisable()
end

---region 刷新

---刷新（唯一外部入口）：每张卡绑本类型当前题并自刷（选中态/已投由卡片读 Model 初始化，无需选中决策）
---题解析经 PredictControl:GetGuessId（数据决策归 Control）
function XUiRaceGuessToggleListView:Refresh()
    local predictControl = self._Control:GetPredictControl()
    for voteType = XMVCA.XRace.Enum.VoteType.Character, XMVCA.XRace.Enum.VoteType.Special do
        local card = self._Cards[voteType]
        if card then
            card:SetData(predictControl:GetGuessId(voteType))
            card:Refresh()
        end
    end
end

---endregion

return XUiRaceGuessToggleListView
