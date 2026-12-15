---@class XUiRaceCourse : XLuaUi 赛程
---@field _Control XRaceControl
---@field private _ScheduleTable XUiPanelRaceScheduleTable 赛程总览
---@field private _ScheduleRank XUiPanelRaceScheduleRank 赛程排名
---@field private _SortRound function 场次排序回调
---@field private _PointGroupIds number[] 积分赛分组
---@field private _EliminatorIds number[] 淘汰赛场次
---@field private _CurIndex number 当前大页签
---@field private _JumpToPointGroupId number|nil 待选中的积分赛分组
---@field private _JumpToRoundId number|nil 待选中的淘汰赛场次
---@field private _IsEliminatorOpen boolean 淘汰赛是否开启
---@field private _TopTabButtons XUiComponent.XUiButton[] 顶部页签按钮列表
---@field private _IsPendingReturnFromReview boolean 是否从本页进入竞猜结算待返回重播动效
local XUiRaceCourse = XLuaUiManager.Register(XLuaUi, "UiRaceCourse")

local TabAll = 1
local TabPointsRace = 2
local TabEliminator = 3
local SwitchAnimName = "QieHuan"

function XUiRaceCourse:OnAwake()
    self._SortRound = handler(self, self.SortRound)
    self:BindHelpBtn(self.BtnHelp, "RaceCourseHelp")
end

function XUiRaceCourse:OnStart(restoreState)
    self:InitData()
    ---@type XUiPanelRaceScheduleTable
    self._ScheduleTable = require("XUi/XUiRace/Panel/XUiPanelRaceScheduleTable").New(self.PanelMatchTable, self)
    ---@type XUiPanelRaceScheduleRank
    self._ScheduleRank = require("XUi/XUiRace/Panel/XUiPanelRaceScheduleRank").New(self.PanelMatchRank, self)
    
    self:InitComponent()
    self:CountDown()
    local isRestored = false
    if restoreState == true then
        isRestored = self:_RestoreCourseState()
    else
        self._Control:ClearCourseUiState()
    end
    if not isRestored then
        self.PanelTopTags:SelectIndex(TabAll)
    end
end

function XUiRaceCourse:OnEnable()
    if self._IsPendingReturnFromReview then
        self._IsPendingReturnFromReview = false
        self:PlayAnimationWithMask(SwitchAnimName)
        if self._CurIndex == TabPointsRace or self._CurIndex == TabEliminator then
            self._ScheduleRank:PlayRankEnter()
        end
    end
end

function XUiRaceCourse:InitComponent()
    self._TopTabButtons = { self.GridTags1, self.GridTags2, self.GridTags3 }
    for _, btn in ipairs(self._TopTabButtons) do
        btn.enabled = true
    end
    self.PanelTopTags:Init(self._TopTabButtons, function(index)
        self:OnSelectTab(index)
    end)
    XUiHelper.NewPanelTopControl(self, self.TopControlWhite)
end

function XUiRaceCourse:InitData()
    ---@type number[]
    self._PointGroupIds = {}
    ---@type number[]
    self._EliminatorIds = {}

    --筛选出积分赛和淘汰赛
    local etcds = self._Control:GetEtcdRoundConfigs()
    for roundId, etcd in pairs(etcds) do
        if etcd.TypeId == XEnumConst.Race.Format.PointsRace then
            if not table.contains(self._PointGroupIds, etcd.PointGroupId) then
                table.insert(self._PointGroupIds, etcd.PointGroupId)
            end
        else
            table.insert(self._EliminatorIds, roundId)
        end
    end

    --根据比赛开始时间进行排序
    table.sort(self._PointGroupIds, function(aGroupId, bGroupId)
        local aRoundIds = self._Control:GetRaceRoundPointGroupAutoById(aGroupId).RoundIds
        local bRoundIds = self._Control:GetRaceRoundPointGroupAutoById(bGroupId).RoundIds
        return self:SortRound(aRoundIds[1], bRoundIds[1])
    end)

    table.sort(self._EliminatorIds, self._SortRound)
end

function XUiRaceCourse:OnSelectTab(index)
    local hasJumpTarget = (index == TabPointsRace and self._JumpToPointGroupId ~= nil)
        or (index == TabEliminator and self._JumpToRoundId ~= nil)
    if self._CurIndex == index and not hasJumpTarget then
        return
    end
    if index == TabEliminator and not self._IsEliminatorOpen then
        local startTime = self._Control:GetEliminatorOpenTime()
        local timeStr = XTime.TimestampToGameDateTimeString(startTime, XUiHelper.GetText("RaceTimeFormat"))
        self._Control:OpenTip("RaceRoundStartTime", timeStr)
        return
    end

    self._CurIndex = index
    self:_RefreshTopTabInteractable(index)
    if index == TabAll then
        self._ScheduleTable:Open()
        self._ScheduleRank:Close()
    elseif index == TabPointsRace then
        self._ScheduleTable:Close()
        self._ScheduleRank:Open()
        self._ScheduleRank:Switch(XEnumConst.Race.Format.PointsRace, self._JumpToPointGroupId)
    elseif index == TabEliminator then
        self._ScheduleTable:Close()
        self._ScheduleRank:Open()
        self._ScheduleRank:Switch(XEnumConst.Race.Format.Eliminator, self._JumpToRoundId)
    end
    self:UpdateState()
    self._JumpToPointGroupId = nil
    self._JumpToRoundId = nil
    self:PlayAnimationWithMask(SwitchAnimName)
end

---选中态顶部页签禁用点击，其余页签保持可点击
---@param selectedIndex number
function XUiRaceCourse:_RefreshTopTabInteractable(selectedIndex)
    for i, btn in ipairs(self._TopTabButtons) do
        btn.enabled = i ~= selectedIndex
    end
end

function XUiRaceCourse:SortRound(aId, bId)
    local aStartTime = self._Control:GetEtcdRoundConfig(aId).StartTimeLong
    local bStartTime = self._Control:GetEtcdRoundConfig(bId).StartTimeLong
    return aStartTime < bStartTime
end

function XUiRaceCourse:CountDown()
    local endTime = self._Control:GetTime()
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
            return
        end
        self:UpdateState()
    end)
    self:UpdateState()
end

function XUiRaceCourse:UpdateState()
    --淘汰赛是否已开启
    self._IsEliminatorOpen = self._Control:IsEliminatorOpen()
    if self.GridTags3.ButtonState ~= CS.UiButtonState.Select then
        self.GridTags3:SetButtonState(self._IsEliminatorOpen and XUiButtonState.Normal or XUiButtonState.Disable)
    end
    --实时更新赛程信息
    if self._CurIndex == TabAll then
        self._ScheduleTable:UpdateData()
    elseif self._CurIndex == TabEliminator then
        self._ScheduleRank:UpdateEliminatorTab()
    end
end

function XUiRaceCourse:JumpToPointsRace(pointGroupId)
    self._JumpToPointGroupId = pointGroupId
    self.PanelTopTags:SelectIndex(TabPointsRace)
end

function XUiRaceCourse:JumpToEliminator(roundId)
    self._JumpToRoundId = roundId
    self.PanelTopTags:SelectIndex(TabEliminator)
end

--region 赛程返回状态

function XUiRaceCourse:SaveReviewState(roundId)
    local state = self._ScheduleRank:GetViewState()
    state.TabIndex = self._CurIndex
    state.ReviewRoundId = roundId
    local saved = self._Control:SaveCourseUiState(state)
    if saved then
        self._IsPendingReturnFromReview = true
    end
    return saved
end

---@return boolean 是否成功直达恢复的目标页签
function XUiRaceCourse:_RestoreCourseState()
    local state = self._Control:GetCourseUiState()
    if not state then
        return false
    end
    local isRestored = false
    if state.TabIndex == TabPointsRace and table.contains(self._PointGroupIds, state.PointGroupId) then
        self:JumpToPointsRace(state.PointGroupId)
        self._ScheduleRank:RestoreViewState(state)
        isRestored = true
    elseif state.TabIndex == TabEliminator and self._IsEliminatorOpen
        and table.contains(self._EliminatorIds, state.SelectedRoundId) then
        local data = self._Control:GetEliminatorData(state.SelectedRoundId)
        if data and data:IsOpen() then
            self:JumpToEliminator(state.SelectedRoundId)
            self._ScheduleRank:RestoreViewState(state)
            isRestored = true
        end
    end
    -- 无效目标保留初始化的总览页签；快照只使用一次。
    self._Control:ConsumeCourseUiState(state)
    return isRestored
end

--endregion 赛程返回状态

return XUiRaceCourse