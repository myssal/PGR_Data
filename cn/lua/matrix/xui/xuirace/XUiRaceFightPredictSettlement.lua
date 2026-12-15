--region 结算依赖与展示常量

local XUiGridRaceFightPredictSettlement = require("XUi/XUiRace/Grid/XUiGridRaceFightPredictSettlement")

local FightSettlementUiName = "UiRaceFightSettlement"
local CourseUiName = "UiRaceCourse"
local EventRecordUiName = "UiRacePopupEventRecordToday"
local PlaybackTipTitleKey = "TipTitle"
local PlaybackTipContentKey = "RaceReviewPopupTitle"
local RaceTitleFormat = "%s %s"
local PredictInitialDelay = 500 -- 列表首次刷新延迟（毫秒）
local PredictShowInterval = 50 -- 相邻条目显示间隔（毫秒）
local PredictTitleConfigKey = "PredictSettlementTitle"
local PredictTitleIndex = {
    Settlement = 1, -- 本场奖励结算
    Review = 2, -- 赛事回顾
}
local PredictGridCount = 3 -- prefab 固定绑定 GridPredict01~03
local PredictGridNameFormat = "GridPredict%02d"

--endregion 结算依赖与展示常量

--region 结算界面声明

---

-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightPredictSettlement : XLuaUi
---@field TxtTitle UnityEngine.UI.Text
---@field TxtRace UnityEngine.UI.Text
---@field GridPredict01 UiObject
---@field GridPredict02 UiObject
---@field GridPredict03 UiObject
---@field BtnNext XUiComponent.XUiButton
---@field BtnEventRecord XUiComponent.XUiButton
---@field BtnGetReward XUiComponent.XUiButton
---@field BtnPlayback XUiComponent.XUiButton
---@field BtnRaceDetail XUiComponent.XUiButton
---@field TopControlWhite UiObject
-- ======== AUTO FIELDS END ========
---@field private _Control XRaceControl
---@field private _ResultRoundId number|nil 结算轮次，nil 表示赛事竞猜
---@field private _IsReview boolean 是否为回顾界面，决定标题及底部按钮布局
---@field private _ItemId number 奖励道具编号
---@field private _CanGainReward boolean 是否存在可领取的预测奖励
---@field private _IsFromRound boolean|nil 是否从单场结算进入
---@field private _IsFromAutoPopup boolean 是否由主界面自动弹出进入，此时不提供退出与回主界面入口
---@field private _PredictGrids table<number, XUiGridRaceFightPredictSettlement> 固定位置对应的结果条目，绑定缺失时该位置为空
---@field private _PredictCount number 本次使用的格子位置上限，不超过固定容量
---@field private _ReadyPredictIndices table<number, boolean> 已到显示时间的待显示条目
---@field private _IsPredictViewEnabled boolean 当前界面是否允许打开条目
---@field private _PredictTimerIds table<number, boolean> 预测列表定时器集合
---@field private _PredictRefreshVersion number 当前列表刷新批次
---@field private _ReturnState XRacePredictSettlementUiState|nil 本次离开前保存的状态引用
---@field private _PendingRestoreState XRacePredictSettlementUiState|nil 框架恢复时传回的状态引用
---@field private _IsFromCourse boolean 是否从赛程回顾进入
---@field private _CourseState XRaceCourseUiState|nil 对应赛程的状态引用
---@field private _IsExiting boolean 是否已发起退出
---@field private _IsReturningToCourse boolean 是否正在重建赛程，销毁时保留快照
local XUiRaceFightPredictSettlement = XLuaUiManager.Register(XLuaUi, "UiRaceFightPredictSettlement")

--endregion 结算界面声明

--region 结算生命周期

function XUiRaceFightPredictSettlement:OnAwake()
    self._PredictCount = 0
    self._ReadyPredictIndices = {}
    self._IsPredictViewEnabled = false
    self._PredictTimerIds = {}
    self._PredictRefreshVersion = 0
    self:_InitPredictGrids()
end

---打开竞猜结算或回顾：roundId 决定数据范围，isReview 决定标题和按钮布局。
---仅显式传 true 才进入回顾模式；其他值按奖励结算处理，旧数字索引1/2不再表示标题模式。
---isReview 不改变竞猜数据范围、Grid结果展示或 TxtRace 的比赛名称。
---回顾使用标题第2项并显示小报按钮；奖励结算使用第1项，按奖励领取状态显示领奖或Next。
---回放重建时，优先使用OnResume保存的状态。
---@param roundId number|nil 比赛轮次Id；nil表示赛事竞猜
---@param isReview boolean|nil true表示回顾，false或不传表示奖励结算
---@param returnState XRacePredictSettlementUiState|nil 显式指定的恢复状态
---@param isFromCourse boolean|nil 是否从赛程回顾进入
---@param isFromAutoPopup boolean|nil 是否由主界面自动弹出进入；此时隐藏退出与回主界面按钮，关闭后回赛事主界面
function XUiRaceFightPredictSettlement:OnStart(roundId, isReview, returnState, isFromCourse, isFromAutoPopup)
    self._IsReview = isReview == true
    self._ResultRoundId = roundId
    local param = self._Control:GetSettleParam()
    self._IsFromRound = param and param.IsFromRound
    self._IsFromCourse = isFromCourse == true
    self._IsFromAutoPopup = isFromAutoPopup == true
    self._CourseState = self._IsFromCourse and self._Control:GetCourseUiState(roundId) or nil
    self._IsExiting = false
    self._IsReturningToCourse = false

    local expectedState = self._PendingRestoreState or returnState
    if expectedState then
        self:_ApplyReturnState(expectedState)
    else
        local state
        if isReview == nil and isFromCourse == nil then
            state = self._Control:ConsumePredictSettlementUiStateFromDetail(roundId)
        end
        if state then
            self:_RestoreReturnState(state)
        else
            self._Control:ClearPredictSettlementUiState()
        end
    end
    self._PendingRestoreState = nil
    self._ReturnState = nil
    self:_InitButtons()
    self:_RefreshPredictContent()

    local endTime = self._Control:GetTime()
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
            return
        end
    end)
end

function XUiRaceFightPredictSettlement:OnReleaseInst()
    return self._ReturnState
end

function XUiRaceFightPredictSettlement:OnResume(state)
    self._PendingRestoreState = state
end

function XUiRaceFightPredictSettlement:OnEnable()
    self._IsPredictViewEnabled = true
    if self._ReturnState and not self._Control:IsEnterScene() then
        local isRestored = self:_ApplyReturnState(self._ReturnState)
        self._ReturnState = nil
        if isRestored then
            self:_RefreshPredictContent()
        end
    end
    self:_OpenReadyPredictGrids()
end

function XUiRaceFightPredictSettlement:OnDisable()
    self._IsPredictViewEnabled = false
end

function XUiRaceFightPredictSettlement:OnDestroy()
    self._IsPredictViewEnabled = false
    self:_ClearPredictTasks()
    self._PredictCount = 0
    if not self._ReturnState and not self._IsReturningToCourse then
        self:_ClearReturnStates()
    end
    self._ReturnState = nil
    self._PendingRestoreState = nil
    if not XLuaUiManager.IsUiShow(FightSettlementUiName) then
        self._Control:ClearSettleParam()
    end
end

--endregion 结算生命周期

--region 结算返回与刷新

function XUiRaceFightPredictSettlement:_SaveReturnState(isFromDetail)
    self._ReturnState = self._Control:SavePredictSettlementUiState({
        RoundId = self._ResultRoundId,
        IsReview = self._IsReview,
        IsFromRound = self._IsFromRound,
        IsFromCourse = self._IsFromCourse,
        IsFromAutoPopup = self._IsFromAutoPopup,
        IsFromDetail = isFromDetail == true,
        CourseState = self._CourseState,
    })
    return self._ReturnState
end

function XUiRaceFightPredictSettlement:_ApplyReturnState(expectedState)
    local state = self._Control:ConsumePredictSettlementUiState(expectedState, self._ResultRoundId)
    if not state then
        return false
    end
    self:_RestoreReturnState(state)
    return true
end

function XUiRaceFightPredictSettlement:_RestoreReturnState(state)
    self._ResultRoundId = state.RoundId
    self._IsReview = state.IsReview
    self._IsFromRound = state.IsFromRound
    self._IsFromCourse = state.IsFromCourse == true
    self._IsFromAutoPopup = state.IsFromAutoPopup == true
    self._CourseState = nil
    if state.CourseState and self._Control:GetCourseUiState(state.RoundId) == state.CourseState then
        self._CourseState = state.CourseState
    end
end

function XUiRaceFightPredictSettlement:_ClearReturnStates()
    if self._ReturnState then
        self._Control:ClearPredictSettlementUiState(self._ReturnState)
        self._ReturnState = nil
    end
    if self._CourseState then
        self._Control:ClearCourseUiState(self._CourseState)
        self._CourseState = nil
    end
end

function XUiRaceFightPredictSettlement:_TryReturnToCourse()
    if self._IsExiting then
        return true
    end
    if not self._IsFromCourse then
        return false
    end
    self._IsExiting = true
    if not XMVCA.XRace:GetTitleActivityId() then
        self:_ClearReturnStates()
        self._Control:HandleActivityEnd()
        return true
    end
    if XLuaUiManager.IsUiLoad(CourseUiName) then
        self:_ClearReturnStates()
        self:Close()
    else
        -- 仅允许恢复本次回顾关联的快照，不能使用其他入口留下的状态。
        local restoreState = self._CourseState ~= nil
            and self._Control:GetCourseUiState(self._ResultRoundId) == self._CourseState
        self._IsReturningToCourse = restoreState
        XLuaUiManager.PopThenOpen(CourseUiName, restoreState)
    end
    return true
end

function XUiRaceFightPredictSettlement:_RefreshPredictContent()
    self:_ClearPredictTasks()
    self:_RefreshTitle()
    self._ItemId = self._Control:GetCurrentConfig().ItemId
    local roundId = self._ResultRoundId
    local infoDict
    if roundId then
        --单场竞猜
        local cfg = self._Control:GetRaceRoundById(roundId)
        infoDict = self._Control:GetGuessInfoDict(roundId)

        if string.IsNilOrEmpty(cfg.SubTitle) then
            self.TxtRace.text = cfg.Name
        else
            self.TxtRace.text = string.format(RaceTitleFormat, cfg.Name, cfg.SubTitle)
        end
        self._Control:SetRoundResultCheck(roundId)
        --本地另记一份：服务端的已查看标记随玩家数据重新全量拉取会丢，自动弹出判定不能靠它
        self._Control:MarkRoundSettlementViewed(roundId)
    else
        --赛事竞猜
        infoDict = self._Control:GetGuessInfoDict(nil)

        self.TxtRace.text = ""
    end

    -- 猜中但已领取不再显示领奖按钮；没有奖励时同样进入Next分支。
    self._CanGainReward = not self._Control:IsAllGuessRewardGain(self._ResultRoundId)

    ---@type GuessInfo[]
    local infos = {}
    for _, v in pairs(infoDict) do
        table.insert(infos, v)
    end
    table.sort(infos, function(a, b)
        return a.GuessId < b.GuessId
    end)

    self:_RefreshButtons()

    self:_SchedulePredictTask(function()
        self:ShowPredictResult(infos)
    end, PredictInitialDelay)
end

--endregion 结算返回与刷新

--region 结算标题

---按已保存的界面模式读取标题：奖励结算取第1项，回顾取第2项。

function XUiRaceFightPredictSettlement:_RefreshTitle()
    if XTool.UObjIsNil(self.TxtTitle) then
        return
    end
    local titleIndex = self._IsReview and PredictTitleIndex.Review or PredictTitleIndex.Settlement
    self.TxtTitle.text = self._Control:GetClientConfig(PredictTitleConfigKey, titleIndex) or ""
end

--endregion 结算标题

--region 预测结果列表

---包装 prefab 上的固定格子；先激活以保证 UiObject 子节点可绑定，再关闭等待展示。

function XUiRaceFightPredictSettlement:_InitPredictGrids()
    self._PredictGrids = {}
    for index = 1, PredictGridCount do
        local nodeName = string.format(PredictGridNameFormat, index)
        local ui = self[nodeName]
        if XTool.UObjIsNil(ui) then
            XLog.Error(string.format("[RacePredictSettlement] 缺少固定格子绑定: %s", nodeName))
        else
            ui.gameObject:SetActiveEx(true)
            local grid = XUiGridRaceFightPredictSettlement.New(ui, self)
            self._PredictGrids[index] = grid
            grid:Close()
        end
    end
end

---@param infos GuessInfo[]
function XUiRaceFightPredictSettlement:ShowPredictResult(infos)
    self:_ClearPredictTasks()
    for index = 1, PredictGridCount do
        local grid = self._PredictGrids[index]
        if grid then
            grid:Close()
        end
    end

    if #infos > PredictGridCount then
        XLog.Error(string.format("[RacePredictSettlement] 竞猜条目数量%s超过固定容量%s，仅展示前%s项。",
            #infos, PredictGridCount, PredictGridCount))
    end
    self._PredictCount = math.min(#infos, PredictGridCount)
    local itemIcon = XDataCenter.ItemManager.GetItemIcon(self._ItemId)
    for index = 1, self._PredictCount do
        local grid = self._PredictGrids[index]
        if grid then
            grid:Refresh(infos[index], self._ResultRoundId, itemIcon, index)
            self:_SchedulePredictTask(function()
                self:_OnPredictGridReady(index)
            end, index * PredictShowInterval)
        end
    end
end

--endregion 预测结果列表

--region 预测展示时序

---@param callback function
---@param delay number 延迟毫秒数
---@return number
function XUiRaceFightPredictSettlement:_SchedulePredictTask(callback, delay)
    local refreshVersion = self._PredictRefreshVersion
    local timerId
    timerId = XScheduleManager.ScheduleOnce(function()
        self._PredictTimerIds[timerId] = nil
        self:_RemoveTimerIdAndDoCallback(timerId)
        if refreshVersion == self._PredictRefreshVersion then
            callback()
        end
    end, delay)
    self._PredictTimerIds[timerId] = true
    self:_AddTimerId(timerId)
    return timerId
end

function XUiRaceFightPredictSettlement:_ClearPredictTasks()
    self._PredictRefreshVersion = self._PredictRefreshVersion + 1
    for timerId in pairs(self._PredictTimerIds) do
        self:StopTweener(timerId)
    end
    self._PredictTimerIds = {}
    self._ReadyPredictIndices = {}
end

function XUiRaceFightPredictSettlement:_OnPredictGridReady(index)
    if index < 1 or index > self._PredictCount then
        return
    end
    self._ReadyPredictIndices[index] = true
    self:_OpenReadyPredictGrids()
end

function XUiRaceFightPredictSettlement:_OpenReadyPredictGrids()
    if not self._IsPredictViewEnabled then
        return
    end
    for index = 1, self._PredictCount do
        if self._ReadyPredictIndices[index] then
            local grid = self._PredictGrids[index]
            if grid and grid:IsValid() then
                grid:Open()
            end
            self._ReadyPredictIndices[index] = nil
        end
    end
end

--endregion 预测展示时序

--region 结算按钮绑定与显隐

---在OnStart统一注册点击，返回刷新只更新按钮显隐。

function XUiRaceFightPredictSettlement:_InitButtons()
    XUiHelper.NewPanelTopControl(self, self.TopControlWhite,
        handler(self, self.OnBtnBackClick), handler(self, self.OnBtnMainUiClick))
    self.BtnPlayback:AddEventListener(handler(self, self.OnBtnPlaybackClick))
    self.BtnRaceDetail:AddEventListener(handler(self, self.OnBtnRaceDetailClick))
    self.BtnNext:AddEventListener(handler(self, self.OnBtnNextClick))
    self.BtnGetReward:AddEventListener(handler(self, self.OnBtnGetRewardClick))
    if not XTool.UObjIsNil(self.BtnEventRecord) then
        self.BtnEventRecord:AddEventListener(handler(self, self.OnBtnEventRecordClick))
    end
end

function XUiRaceFightPredictSettlement:_RefreshButtons()
    if not XTool.UObjIsNil(self.BtnEventRecord) then
        self.BtnEventRecord.gameObject:SetActiveEx(self._IsReview)
    end

    self.BtnGetReward.gameObject:SetActiveEx(not self._IsReview and self._CanGainReward)
    self.BtnNext.gameObject:SetActiveEx(not self._IsReview and not self._CanGainReward)

    --自动弹出渠道只允许领奖或Next往下走，顶部的关闭与回主界面一并隐藏
    if not XTool.UObjIsNil(self.TopControlWhite) then
        self.TopControlWhite.gameObject:SetActiveEx(not self._IsFromAutoPopup)
    end

    -- 回放和详情仅在有具体轮次时显示，不区分进入来源。
    local isShowRoundButtons = self._ResultRoundId ~= nil
    self.BtnPlayback.gameObject:SetActiveEx(isShowRoundButtons)
    self.BtnRaceDetail.gameObject:SetActiveEx(isShowRoundButtons)
end

--endregion 结算按钮绑定与显隐

--region 结算退出处理

function XUiRaceFightPredictSettlement:ShowRewardAndClose(itemCount)
    local reward = {}
    reward.RewardType = XRewardManager.XRewardType.Item
    reward.TemplateId = self._ItemId
    reward.Count = itemCount
    self._Control:OpenUiObtain({ reward }, nil, function()
        self:OnClose()
    end)
end

function XUiRaceFightPredictSettlement:OnClose()
    if self:_TryReturnToCourse() then
        return
    end
    self:OnBtnBackClick()
end

--endregion 结算退出处理

--region 按钮响应

function XUiRaceFightPredictSettlement:OnBtnGetRewardClick()
    if self._ResultRoundId then
        self._Control:RequestSingleRoundGainReward(self._ResultRoundId, function(itemCount)
            self:ShowRewardAndClose(itemCount)
        end, handler(self, self.OnBtnBackClick))
    else
        self._Control:RequestGuessGlobalGainReward(function(itemCount)
            self:ShowRewardAndClose(itemCount)
        end, handler(self, self.OnBtnBackClick))
    end
end

function XUiRaceFightPredictSettlement:OnBtnNextClick()
    self:OnClose()
end

function XUiRaceFightPredictSettlement:OnBtnPlaybackClick()
    if self._ResultRoundId == nil then
        return
    end
    self._Control:OpenPopup(PlaybackTipTitleKey, PlaybackTipContentKey, nil, function()
        if XTool.UObjIsNil(self.GameObject) or self._Control:IsEnterScene() then
            return
        end
        if not self:_SaveReturnState(false) then
            return
        end
        self._Control:EnterGame(self._ResultRoundId, XEnumConst.Race.GameMode.Playback)
    end)
end

---打开当前场次的比赛结算详情，并关闭当前界面。

function XUiRaceFightPredictSettlement:OnBtnRaceDetailClick()
    if self._ResultRoundId == nil then
        return
    end
    local state = self:_SaveReturnState(true)
    if state then
        XLuaUiManager.PopThenOpen(FightSettlementUiName, self._ResultRoundId)
    end
end

function XUiRaceFightPredictSettlement:OnBtnEventRecordClick()
    XLuaUiManager.Open(EventRecordUiName, false, nil, self._ResultRoundId)
end

function XUiRaceFightPredictSettlement:OnBtnBackClick()
    if self:_TryReturnToCourse() then
        return
    end
    self._IsExiting = true
    self:_ClearReturnStates()
    self:Close()
end

function XUiRaceFightPredictSettlement:OnBtnMainUiClick()
    if self._IsExiting then
        return
    end
    self._IsExiting = true
    self:_ClearReturnStates()
    XLuaUiManager.RunMain()
end

--endregion 按钮响应

--region 结算模块导出

return XUiRaceFightPredictSettlement

--endregion 结算模块导出
