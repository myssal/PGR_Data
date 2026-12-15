local XUiStaggerInvoker = require("XUi/XUiCommon/XUiStaggerInvoker")

---@class XUiPanelRaceScheduleRank : XUiNode
---@field Parent XUiRaceCourse
---@field _Control XRaceControl
---@field BtnToggle XUiComponent.XUiButton|nil 积分赛名次与时间切换按钮
---@field private _RankCells XUiGridRaceScheduleRankCell[] 排名格子缓存
---@field private _IsShowTime boolean 是否显示比赛用时
---@field private _IsPointsRace boolean 是否积分赛
---@field private _EliminatorTabDict table<XRaceEliminatorData,XUiComponent.XUiButton> 淘汰赛页签
---@field private _LeftTabButtons XUiComponent.XUiButton[] 左侧页签按钮列表
---@field private _TabIndex number|nil 当前选中的页签序号
---@field private _IsSuppressSwitchAnim boolean 顶部切页联动初始化左侧页签时抑制重复播放切换动效
---@field private _RankEnterInvoker XUiStaggerInvoker 排行列表错位入场调度器
local XUiPanelRaceScheduleRank = XClass(XUiNode, "XUiPanelRaceScheduleRank")

local PredictSettlementUiName = "UiRaceFightPredictSettlement"
local RankEnterMaskKey = "XUiPanelRaceScheduleRankEnter"
local EnterTimeConfigKey = "ScheduleRankEnterTime"
local SwitchAnimName = "QieHuan"

function XUiPanelRaceScheduleRank:OnStart()
    self._RankCells = {}
    self._IsShowTime = false
    self._IsSuppressSwitchAnim = false
    if not XTool.UObjIsNil(self.BtnToggle) then
        self.BtnToggle:AddEventListener(handler(self, self.OnBtnToggleClick))
    end
    XUiHelper.RegisterClickEvent(self, self.BtnClose, self.OnBtnCloseClick)
    local interval = self:_GetRankEnterTime(2)
    self._RankEnterInvoker = XUiStaggerInvoker.New(self, interval, nil, nil, nil, RankEnterMaskKey)
end

function XUiPanelRaceScheduleRank:OnEnable()
    self:OnBtnCloseClick()
end

function XUiPanelRaceScheduleRank:OnDisable()
    self:_StopRankEnter()
end

function XUiPanelRaceScheduleRank:Switch(format, jumpTo)
    self._IsPointsRace = format == XEnumConst.Race.Format.PointsRace
    if not XTool.UObjIsNil(self.BtnToggle) then
        self.BtnToggle.gameObject:SetActiveEx(self._IsPointsRace)
    else
        self._IsShowTime = false
    end
    self:InitRoundTab(jumpTo)
end

function XUiPanelRaceScheduleRank:InitRoundTab(jumpTo)
    --小组页签
    ---@type table<XRaceEliminatorData,XUiComponent.XUiButton>
    self._EliminatorTabDict = {}
    local btns = {}
    local count = self._IsPointsRace and #self.Parent._PointGroupIds or #self.Parent._EliminatorIds
    XUiHelper.RefreshCustomizedList(self.GridTags.transform.parent, self.GridTags, count, function(i, go)
        local uiObject = {}
        local roundId
        XUiHelper.InitUiClass(uiObject, go)

        if self._IsPointsRace then
            local data = self._Control:GetPointsRaceData(self.Parent._PointGroupIds[i])
            roundId = data:GetRoundId()
        else
            local data = self._Control:GetEliminatorData(self.Parent._EliminatorIds[i])
            roundId = data:GetRoundId()
            self._EliminatorTabDict[data] = uiObject.GridTags
        end

        local cfg = self._Control:GetRaceRoundById(roundId)
        uiObject.GridTags.enabled = true
        uiObject.GridTags:SetButtonState(XUiButtonState.Normal)
        uiObject.GridTags:SetNameByGroup(0, cfg.Name)
        table.insert(btns, uiObject.GridTags)
    end)
    self._LeftTabButtons = btns
    self.PanelLeftTags:Init(btns, function(index)
        self:OnSelectTab(index)
    end)
    local selectIndex = 1
    if jumpTo then
        if self._IsPointsRace then
            selectIndex = table.indexof(self.Parent._PointGroupIds, jumpTo)
        else
            selectIndex = table.indexof(self.Parent._EliminatorIds, jumpTo)
        end
    end
    --重建左侧页签后由顶部页签统一播放切换动效，本次默认选中静默跳过左侧重复播动画
    self._TabIndex = nil
    self._IsSuppressSwitchAnim = true
    self.PanelLeftTags:SelectIndex(selectIndex)
    self._IsSuppressSwitchAnim = false
    --排行榜页签
    self:UpdateRankTab()
end

function XUiPanelRaceScheduleRank:UpdateEliminatorTab()
    if XTool.IsTableEmpty(self._EliminatorTabDict) then
        return
    end
    for data, btn in pairs(self._EliminatorTabDict) do
        if btn.ButtonState ~= CS.UiButtonState.Select then
            btn:SetButtonState(data:IsOpen() and XUiButtonState.Normal or XUiButtonState.Disable)
        end
    end
end

function XUiPanelRaceScheduleRank:UpdateRankTab()
    --页签
    if self._IsPointsRace then
        self.PanelTitle1.gameObject:SetActiveEx(true)
        self.PanelTitle2.gameObject:SetActiveEx(false)
        self.TxtRank1.text = XUiHelper.GetText(self._IsShowTime and "RaceScheduleRankTag12" or "RaceScheduleRankTag11")
        self.TxtRank2.text = XUiHelper.GetText(self._IsShowTime and "RaceScheduleRankTag22" or "RaceScheduleRankTag21")
    else
        self.PanelTitle1.gameObject:SetActiveEx(false)
        self.PanelTitle2.gameObject:SetActiveEx(true)
    end
end

---@param isPlayEnter boolean|nil 是否播放列表错位入场动效
function XUiPanelRaceScheduleRank:UpdateRankData(isPlayEnter)
    if self._IsPointsRace then
        self:UpdatePointsRaceData()
        self:UpdatePointsRaceReviewBtn()
    else
        self:UpdateEliminatorData()
        self:UpdateEliminatorReviewBtn()
    end
    if isPlayEnter then
        self:_PlayRankEnter()
    end
end

function XUiPanelRaceScheduleRank:UpdatePointsRaceData()
    local data = self._Control:GetPointsRaceData(self.Parent._PointGroupIds[self._TabIndex])
    local repeatPoint = {}
    local roleIds = data:GetRankRoleIds()
    if XTool.IsTableEmpty(roleIds) then
        roleIds = data:GetShowRoleIds()
    end

    -- 重复积分的排行项 需要显示tip
    for roleId, v in pairs(data:GetRoleRankDatas()) do
        if v.Point then
            if not repeatPoint[v.Point] then
                repeatPoint[v.Point] = {}
            end
            table.insert(repeatPoint[v.Point], roleId)
        end
    end

    local roleCount = #roleIds
    local totalCount = #self._RankCells
    for i = 1, roleCount do
        local rankCell = self:GetRankGrid(i)
        local roleId = roleIds[i]
        local rankData = data:GetRoleRankData(roleId)
        local point = rankData and rankData.Point
        local isPointRepeat = false
        if point and repeatPoint[point] and #repeatPoint[point] > 1 then
            isPointRepeat = true
        end
        rankCell:Open()
        rankCell:SetPointsRaceData(i, roleId, data, self._IsShowTime, isPointRepeat)
    end
    for i = roleCount + 1, totalCount do
        local rankCell = self:GetRankGrid(i)
        rankCell:Close()
    end
end

function XUiPanelRaceScheduleRank:UpdatePointsRaceReviewBtn()
    local data = self._Control:GetPointsRaceData(self.Parent._PointGroupIds[self._TabIndex])
    local roundIds = data:GetRounds()
    XUiHelper.RefreshCustomizedList(self.Review.parent, self.Review, #roundIds, function(i, go)
        local roundId = roundIds[i]
        local isMatchEnd = data:IsMatchEnd(roundId)
        local startTime = self._Control:GetEtcdRoundConfig(roundId).StartTimeLong
        local dataStr = XTime.TimestampToGameDateTimeString(startTime, "MM-dd")
        local uiObject = {}
        XUiHelper.InitUiClass(uiObject, go)
        uiObject.BtnPlayback:SetNameByGroup(0, XUiHelper.GetText("RaceReviewBtn1", i)) --第{0}场
        uiObject.BtnPlayback:SetButtonState(XUiButtonState.Normal)
        uiObject.BtnPlayback.gameObject:SetActiveEx(isMatchEnd)
        uiObject.BtnPlayback:SetNameByGroup(1, dataStr)
        uiObject.BtnPlayback.CallBack = function()
            if not isMatchEnd then
                return
            end
            self:OpenRoundReview(roundId)
        end
    end)
end

function XUiPanelRaceScheduleRank:UpdateEliminatorData()
    local data = self._Control:GetEliminatorData(self.Parent._EliminatorIds[self._TabIndex])
    local roleIds = data:GetRankRoleIds()
    if XTool.IsTableEmpty(roleIds) then
        roleIds = data:GetShowRoleIds()
    end
    local roleCount = #roleIds
    local totalCount = #self._RankCells
    for i = 1, roleCount do
        local rankCell = self:GetRankGrid(i)
        local roleId = roleIds[i]
        rankCell:Open()
        rankCell:SetEliminatorData(i, roleId, data)
    end
    for i = roleCount + 1, totalCount do
        local rankCell = self:GetRankGrid(i)
        rankCell:Close()
    end
end

function XUiPanelRaceScheduleRank:UpdateEliminatorReviewBtn()
    local data = self._Control:GetEliminatorData(self.Parent._EliminatorIds[self._TabIndex])
    XUiHelper.RefreshCustomizedList(self.Review.parent, self.Review, 1, function(i, go)
        local roundId = data:GetRoundId()
        local isMatchEnd = data:IsMatchEnd()
        local roundCfg = self._Control:GetRaceRoundById(roundId)
        local startTime = self._Control:GetEtcdRoundConfig(roundId).StartTimeLong
        local dataStr = XTime.TimestampToGameDateTimeString(startTime, "MM-dd")
        local uiObject = {}
        XUiHelper.InitUiClass(uiObject, go)
        uiObject.BtnPlayback:SetNameByGroup(0, roundCfg.Name)
        uiObject.BtnPlayback:SetButtonState(XUiButtonState.Normal)
        uiObject.BtnPlayback.gameObject:SetActiveEx(isMatchEnd)
        uiObject.BtnPlayback:SetNameByGroup(1, dataStr)
        uiObject.BtnPlayback.CallBack = function()
            if not isMatchEnd then
                return
            end
            self:OpenRoundReview(roundId)
        end
    end)
end

function XUiPanelRaceScheduleRank:OpenRoundReview(roundId)
    self._Control:RequestGuessSingleRoundResult(roundId, function()
        if XTool.UObjIsNil(self.GameObject) or not self:IsNodeShow() or not self.GameObject.activeInHierarchy then
            return
        end
        if self.Parent:SaveReviewState(roundId) then
            XLuaUiManager.Open(PredictSettlementUiName, roundId, true, nil, true)
        end
    end)
end

function XUiPanelRaceScheduleRank:GetRankGrid(index)
    ---@type XUiGridRaceScheduleRankCell
    local rankCell = self._RankCells[index]
    if not rankCell then
        local go = index == 1 and self.GridRaceDetail or XUiHelper.Instantiate(self.GridRaceDetail, self.GridRaceDetail.parent)
        rankCell = require("XUi/XUiRace/Grid/XUiGridRaceScheduleRankCell").New(go, self)
        self._RankCells[index] = rankCell
    end
    return rankCell
end

function XUiPanelRaceScheduleRank:OnSelectTab(index)
    if self._TabIndex == index then
        return
    end
    if not self._IsPointsRace then
        -- 淘汰赛未开启
        local roundId = self.Parent._EliminatorIds[index]
        local data = self._Control:GetEliminatorData(roundId)
        if not data:IsOpen() then
            local etcd = self._Control:GetEtcdRoundConfig(roundId)
            local timeStr = XTime.TimestampToGameDateTimeString(etcd.StartTimeLong, XUiHelper.GetText("RaceTimeFormat"))
            self._Control:OpenTip("RaceRoundStartTime", timeStr)
            return
        end
    end
    self._TabIndex = index
    self:_RefreshLeftTabInteractable(index)
    self:UpdateRankData(true)
    if not self._IsSuppressSwitchAnim then
        self.Parent:PlayAnimationWithMask(SwitchAnimName)
    end
end

---选中态左侧页签禁用点击，其余页签保持可点击
---@param selectedIndex number
function XUiPanelRaceScheduleRank:_RefreshLeftTabInteractable(selectedIndex)
    if not self._LeftTabButtons then
        return
    end
    for i, btn in ipairs(self._LeftTabButtons) do
        btn.enabled = i ~= selectedIndex
    end
end

function XUiPanelRaceScheduleRank:ShowPointTip(dimObj)
    self.BtnClose.gameObject:SetActiveEx(true)
    self.ImgTips.gameObject:SetActiveEx(true)
    local pos = self.ImgTips.parent:InverseTransformPoint(dimObj.position)
    self.ImgTips.localPosition = Vector3(pos.x, pos.y, 0)
end

function XUiPanelRaceScheduleRank:OnBtnToggleClick()
    if XTool.UObjIsNil(self.BtnToggle) then
        return
    end
    self._IsShowTime = self.BtnToggle:GetToggleState()
    self:UpdateRankTab()
    self:UpdateRankData()
end

function XUiPanelRaceScheduleRank:OnBtnCloseClick()
    self.BtnClose.gameObject:SetActiveEx(false)
    self.ImgTips.gameObject:SetActiveEx(false)
end

--region 赛程返回状态

function XUiPanelRaceScheduleRank:GetViewState()
    local state = { IsShowTime = self._IsShowTime }
    if self._IsPointsRace then
        state.PointGroupId = self.Parent._PointGroupIds[self._TabIndex]
    else
        state.SelectedRoundId = self.Parent._EliminatorIds[self._TabIndex]
    end
    return state
end

function XUiPanelRaceScheduleRank:RestoreViewState(state)
    self._IsShowTime = state.IsShowTime == true and not XTool.UObjIsNil(self.BtnToggle)
    if not XTool.UObjIsNil(self.BtnToggle) then
        self.BtnToggle:SetButtonState(self._IsShowTime and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    end
    self:UpdateRankTab()
    self:UpdateRankData(true)
end

--endregion 赛程返回状态

--region 入场动效

---供宿主界面从竞猜结算返回时重播排行榜列表错位入场动效
function XUiPanelRaceScheduleRank:PlayRankEnter()
    self:_PlayRankEnter()
end

function XUiPanelRaceScheduleRank:_PlayRankEnter()
    self:_StopRankEnter()
    local grids = {}
    for _, rankCell in ipairs(self._RankCells) do
        if rankCell:IsNodeShow() then
            table.insert(grids, rankCell)
        end
    end
    local delay = self:_GetRankEnterTime(1)
    self._RankEnterInvoker:Play(grids, nil, delay)
end

function XUiPanelRaceScheduleRank:_StopRankEnter()
    if self._RankEnterInvoker then
        self._RankEnterInvoker:Reset()
    end
    for _, rankCell in ipairs(self._RankCells) do
        rankCell:ResetGridEnableAnimation()
    end
end

---@param index number 配置项参数序号
---@return number|nil 毫秒值，未配置时由 XUiStaggerInvoker 自行兜底
function XUiPanelRaceScheduleRank:_GetRankEnterTime(index)
    return tonumber(self._Control:GetClientConfig(EnterTimeConfigKey, index))
end

--endregion 入场动效

return XUiPanelRaceScheduleRank
