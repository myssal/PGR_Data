local XUiGridDlcRelinkPlayerRank = require("XUi/XUiDlcRelink/Rank/XUiGridDlcRelinkPlayerRank")
---@class XUiDlcRelinkRank : XLuaUi
---@field private _Control XDlcRelinkControl
---@field PanelBtnGroup XUiButtonGroup
local XUiDlcRelinkRank = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkRank")

function XUiDlcRelinkRank:OnAwake()
    self.PanelSpecialTool.gameObject:SetActiveEx(false)
    self.PanelMyRank.gameObject:SetActiveEx(false)
    self.PlayerRank.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()
end

function XUiDlcRelinkRank:OnStart()
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    self:InitDynamicTable()
end

function XUiDlcRelinkRank:OnEnable()
    self:RequestRankData()
end

function XUiDlcRelinkRank:OnDisable()
    self:StopGridAnimation()
end

-- 请求终盘Rank全服排行榜
function XUiDlcRelinkRank:RequestRankData()
    self._Control:RequestQueryFinalRankingRank(function()
        self:SetupDynamicTable()
        self:OpenMyRank()
    end)
end

function XUiDlcRelinkRank:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PlayerRankList)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkPlayerRank, self)
    self.DynamicTable:SetDelegate(self)
end

function XUiDlcRelinkRank:SetupDynamicTable()
    self.RankInfos = self._Control:GetFinalRankingQueryRankTeamInfos()
    local isEmpty = XTool.IsTableEmpty(self.RankInfos)
    self.PanelNoRank.gameObject:SetActiveEx(isEmpty)
    if isEmpty then
        self.DynamicTable:Clear()
        return
    end
    self.DynamicTable:SetDataSource(self.RankInfos)
    self.DynamicTable:ReloadDataSync(1)
end

---@param grid XUiGridDlcRelinkPlayerRank
function XUiDlcRelinkRank:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self.RankInfos[index], index, false)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        self:PlayGridAnimation()
    end
end

function XUiDlcRelinkRank:OpenMyRank()
    if not self.PanelMyRankUi then
        ---@type XUiGridDlcRelinkPlayerRank
        self.PanelMyRankUi = XUiGridDlcRelinkPlayerRank.New(self.PanelMyRank, self)
    end

    local isEmpty = XTool.IsTableEmpty(self.RankInfos)
    if isEmpty then
        self.PanelMyRankUi:Close()
        return
    end

    local myRankInfo = self._Control:GetFinalRankingQueryRankMyTeamInfo()
    local myRank = self._Control:GetFinalRankingQueryRankMyRank()
    self.PanelMyRankUi:Open()
    self.PanelMyRankUi:Refresh(myRankInfo, myRank, true)
end

function XUiDlcRelinkRank:PlayGridAnimation()
    self:StopGridAnimation()

    ---@type XUiGridDlcRelinkPlayerRank[]
    local grids = self.DynamicTable:GetGrids()
    if XTool.IsTableEmpty(grids) then
        return
    end

    local visibleGrids = {}
    for _, grid in pairs(grids) do
        table.insert(visibleGrids, grid)
    end
    table.sort(visibleGrids, function(a, b)
        return a.Index < b.Index
    end)

    XLuaUiManager.SetMask(true, self.Name)

    local count = #visibleGrids
    for i = 1, count do
        local grid = visibleGrids[i]
        if grid then
            grid:Close()
        end
    end

    local index = 0
    self.AnimTimerId = XScheduleManager.Schedule(function()
        index = index + 1
        local grid = visibleGrids[index]
        if grid then
            grid:Open()
            grid:PlayAnimationWithMask("PlayerRankEnable")
        end
        if index >= count then
            self:StopGridAnimation()
        end
    end, 100, count)
end

function XUiDlcRelinkRank:StopGridAnimation()
    if self.AnimTimerId then
        XScheduleManager.UnSchedule(self.AnimTimerId)
        self.AnimTimerId = nil
    end
    if XLuaUiManager.IsMaskShow(self.Name) then
        XLuaUiManager.SetMask(false, self.Name)
    end
end

function XUiDlcRelinkRank:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnMainUi:AddEventListener(handler(self, self.OnBtnMainUiClick))
    self:BindHelpBtn(self.BtnHelp, self._Control:GetClientConfig("HelpKey"))
end

function XUiDlcRelinkRank:OnBtnBackClick()
    self:Close()
end

function XUiDlcRelinkRank:OnBtnMainUiClick()
    self._Control:CommonRunMainUiHandle()
end

return XUiDlcRelinkRank
