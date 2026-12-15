-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictTypeToggleCell : XUiNode 投票问题卡片（Normal/Select 双态容器互斥，内容更新委托子视图）
---对外仅 SetData（绑题）；选中刷新事件驱动自消化
---@field Btn XUiComponent.XUiButtonExt 卡片按钮（点击切换投票类型）
---@field Normal UiObject 普通态容器（挂 XUiRacePredictTypeToggleStateCellView；显隐由按钮 NormalObj 驱动，此引用仅供子视图挂载）
---@field Select UiObject 选中态容器（挂 XUiRacePredictTypeToggleStateCellView，内容同构；显隐由按钮 SelectObj 驱动）
---@field GoRed UnityEngine.RectTransform 待办红点
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRaceGuessToggleListView
---@field _Control XRaceControl
---@field private _VoteType number 投票类型（XRaceEnum.VoteType）
---@field private _RoundId number 单场轮次Id
---@field private _GuessId number|nil 本类型当前题目Id（nil=本期无该类型题，空态）
---@field private _IsSelected boolean 选中态
---@field private _NormalView XUiRacePredictTypeToggleStateCellView
---@field private _SelectView XUiRacePredictTypeToggleStateCellView
local XUiRacePredictTypeToggleCell = XClass(XUiNode, "XUiRacePredictTypeToggleCell")


---@param voteType number XRaceEnum.VoteType
---@param roundId number 单场轮次Id
function XUiRacePredictTypeToggleCell:OnStart(voteType, roundId)
    self._VoteType = voteType
    self._RoundId = roundId
    --双态内容子视图（Normal/Select 同构，各挂一个实例接管内容更新）
    local XUiRacePredictTypeToggleStateCellView = require("XUi/XUiRace/Predict/PredictTypeToggleListView/XUiRacePredictTypeToggleStateCellView")
    self._NormalView = XUiRacePredictTypeToggleStateCellView.New(self.Normal, self)
    self._SelectView = XUiRacePredictTypeToggleStateCellView.New(self.Select, self)
    --点击自持：绑按钮（AddLuaEventListener 池化回调，随节点销毁自动回收）
    self.Btn:AddLuaEventListener(self._OnClick, self)
    --不在此刷：题未绑（SetData 在切换栏 OnStart 末尾统一绑），先数据后刷新
end

function XUiRacePredictTypeToggleCell:OnEnable()
    self:_SetEvent(true)
end

function XUiRacePredictTypeToggleCell:OnDisable()
    self:_SetEvent(false)
end

---region ui event

---点击卡片：调 PredictControl 选中题目（页签类型由题目推导）→ 派发 View 层 UI 事件，各视图监听读 Model 刷新
---同值点击不派发（选中恒定不取消）
function XUiRacePredictTypeToggleCell:_OnClick()
    local predictControl = self._Control:GetPredictControl()
    if predictControl:SelectGuess(self._GuessId) then
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._VoteType)
    else
        self:_SetSelected(predictControl:GetCurSelection() == self._VoteType)
    end
end

---endregion

---region event

---事件增删统一收口（A17）：类型选中事件刷选中态；投票回包刷已投内容
---@param flag boolean
function XUiRacePredictTypeToggleCell:_SetEvent(flag)
    local eventIds = XMVCA.XRace.EventIds
    if flag then
        self:AddUIEventListener(eventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnTypeSelectionChanged, self)
        self._Control:AddEventListener(eventIds.EVENT_REPLY_GUESS_ROUND, self._OnGuessReply, self)
        self._Control:AddEventListener(eventIds.EVENT_REPLY_GUESS_GLOBAL, self._OnGuessReply, self)
    else
        self:RemoveUIEventListener(eventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnTypeSelectionChanged, self)
        self._Control:RemoveEventListener(eventIds.EVENT_REPLY_GUESS_ROUND, self._OnGuessReply, self)
        self._Control:RemoveEventListener(eventIds.EVENT_REPLY_GUESS_GLOBAL, self._OnGuessReply, self)
    end
end

---类型选中写入完成通知：读 Model 刷新选中态
---@param voteType number XRaceEnum.VoteType
function XUiRacePredictTypeToggleCell:_OnTypeSelectionChanged(voteType)
    self:_SetSelected(voteType == self._VoteType)
end

---投票提交回包：成功时自主刷新已投内容
---@param isSuccess boolean
function XUiRacePredictTypeToggleCell:_OnGuessReply(isSuccess)
    if isSuccess then
        self:_RefreshContent()
    end
end

---endregion

---region 对外接口

---刷新（读 Model：选中态 + 双态子视图内容 + 红点；切换栏循环与回包均走此口）
function XUiRacePredictTypeToggleCell:Refresh()
    self:_SetSelected(self._Control:GetPredictControl():GetCurSelection() == self._VoteType)
    self:_RefreshContent()
end

---绑定本类型的当前题目（nil=本期无该类型题，卡片空态不可投）
---@param guessId number|nil
function XUiRacePredictTypeToggleCell:SetData(guessId)
    self._GuessId = guessId
    self:Refresh()
end

---@return number XRaceEnum.VoteType
function XUiRacePredictTypeToggleCell:GetVoteType()
    return self._VoteType
end

---@return number|nil
function XUiRacePredictTypeToggleCell:GetGuessId()
    return self._GuessId
end

---endregion

---region 私有

---选中态：经按钮状态接口驱动（XUiButtonExt 四态对象 NormalObj/SelectObj 自动互斥，prefab 侧绑定）
---@param isSelected boolean
function XUiRacePredictTypeToggleCell:_SetSelected(isSelected)
    self._IsSelected = isSelected
    local util = XMVCA.XRace.Util
    util.SetBtnStatusPro(self.Btn, isSelected and XUiButtonState.Select or XUiButtonState.Normal)
end

---刷新内容：双态子视图按当前题目重填 + 红点（本题未投提醒）
function XUiRacePredictTypeToggleCell:_RefreshContent()
    self._NormalView:Refresh(self._GuessId, self._RoundId)
    self._SelectView:Refresh(self._GuessId, self._RoundId)
    --红点：本题未被投票选中则点亮（已投即灭；无题空态不亮）
    local isPredicted = self._GuessId and self._Control:IsPredict(self._RoundId, self._GuessId)
    self.GoRed.gameObject:SetActiveEx(self._GuessId ~= nil and not isPredicted)
end

---endregion

return XUiRacePredictTypeToggleCell
