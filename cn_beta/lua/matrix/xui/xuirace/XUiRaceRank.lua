--region 排行榜声明

local XUiGridRaceRank = require("XUi/XUiRace/Grid/XUiGridRaceRank")
local XUiGridRaceRankSelf = require("XUi/XUiRace/Grid/XUiGridRaceRankSelf")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceRank : XLuaUi
---@field TopControl UnityEngine.RectTransform
---@field ListRank XDynamicTableNormal
---@field GridRank UnityEngine.RectTransform
---@field ImgEmpty UnityEngine.UI.Image
---@field BtnTabGroup XUiButtonGroup
---@field GridTab1 XUiComponent.XUiButton
---@field GridTab2 XUiComponent.XUiButton
---@field PanelRank UnityEngine.CanvasGroup
---@field TxtTimeDesc UnityEngine.UI.Text
---@field GridRankSelf UiObject
-- ======== AUTO FIELDS END ========
---@field _Control XRaceControl
---@field private _MyRank XUiGridRaceRankSelf 个人排名组件
---@field private _ListRank XDynamicTableNormal 排名动态列表
---@field private _IsJoin boolean 是否加入公会
---@field private _CurIndex number|nil 当前页签
---@field private _RankAnimationVersion number 列表动画批次
---@field private _RankAnimationTimerIds table<number,number> 待执行的动画计时器
local XUiRaceRank = XLuaUiManager.Register(XLuaUi, "UiRaceRank")

local ServerRank = 1
local GuildRank = 2
local DefaultRankTab = ServerRank
local RankAnimationInterval = 50 --毫秒
local RankAnimationName = "GridRankEnable"

--endregion 排行榜声明

--region 生命周期

function XUiRaceRank:OnAwake()
    self._RankAnimationVersion = 0
    self._RankAnimationTimerIds = {}
    self:InitUi()
    self:InitSelfRank()
    self:InitDynamicTable()
end

function XUiRaceRank:OnStart()
    self:InitTab()
    self.BtnTabGroup:SelectIndex(DefaultRankTab)
end

function XUiRaceRank:OnEnable()
    --隐藏期间到达的回包只缓存，重新显示时恢复当前页签及取消过的入场动画。
    if self._CurIndex then
        self:UpdateRank()
    end
end

function XUiRaceRank:OnDisable()
    self:_ClearRankAnimations()
end

--endregion 生命周期

--region 界面初始化

function XUiRaceRank:InitUi()
    self.PanelRank.gameObject:SetActiveEx(false)
    self.GridRank.gameObject:SetActiveEx(false)
    self:SetAutoCloseInfo(self._Control:GetTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)
    XUiHelper.NewPanelTopControl(self, self.TopControl)
    self.TxtTimeDesc.text = XUiHelper.GetText("RaceRankDesc")
end

function XUiRaceRank:InitSelfRank()
    if self._MyRank then
        return
    end
    self.GridRankSelf.gameObject:SetActiveEx(false)
    self._MyRank = XUiGridRaceRankSelf.New(self.GridRankSelf, self)
end

function XUiRaceRank:InitDynamicTable()
    self._ListRank = XUiHelper.DynamicTableNormal(self, self.ListRank, XUiGridRaceRank)
end

function XUiRaceRank:InitTab()
    self._IsJoin = XDataCenter.GuildManager.IsJoinGuild()
    --公会排行榜入口已在预制体关闭，代码兜底隐藏，公会榜数据不再主动查询
    self.GridTab2.gameObject:SetActiveEx(false)
    self.GridTab2:SetButtonState(self._IsJoin and XUiButtonState.Normal or XUiButtonState.Disable)
    self.BtnTabGroup:Init({ self.GridTab1, self.GridTab2 }, handler(self, self.OnSelectedTag))
end

--endregion 界面初始化

--region 页签与请求

---@param index number 页签序号
function XUiRaceRank:OnSelectedTag(index)
    if index ~= ServerRank and index ~= GuildRank then
        return
    end
    if index == GuildRank and not self._IsJoin then
        self._Control:OpenTip("RaceNotJoinGuildTIp")
        return
    end
    self._CurIndex = index
    if self._Control:GetRankData(index) then
        self:UpdateRank()
    else
        self:_ClearRankAnimations()
        self.PanelRank.gameObject:SetActiveEx(false)
        self._MyRank:Close()
        self:_RequestRank(index)
    end
end

function XUiRaceRank:_RequestRank(index)
    local callback = function()
        self:_OnRankResponse(index)
    end
    if index == ServerRank then
        self._Control:RequestRankQuery(callback)
    else
        self._Control:RequestGuildRankQuery(callback)
    end
end

---@param index number 请求对应的页签
function XUiRaceRank:_OnRankResponse(index)
    if self:IsDestroy() or XTool.UObjIsNil(self.GameObject) then
        return
    end
    if self._CurIndex == index and self.GameObject.activeInHierarchy then
        self:UpdateRank()
    end
end

--endregion 页签与请求

--region 列表显示

function XUiRaceRank:UpdateRank()
    local data = self._Control:GetRankData(self._CurIndex)
    if not data then
        return
    end
    self:_ClearRankAnimations()
    self.PanelRank.gameObject:SetActiveEx(true)
    self._ListRank:SetDataSource(data.RankPlayerInfos)
    self._ListRank:ReloadDataSync(1)
    self.ImgEmpty.gameObject:SetActiveEx(XTool.IsTableEmpty(data.RankPlayerInfos))
    self._MyRank:Open()
    self._MyRank:Refresh(data.SelfRankPlayer, data.TotalCount, self._Control:GetSelfRankTitle(self._CurIndex))
end

---@param event number 动态列表事件
---@param index number 数据序号
---@param grid XUiGridRaceRank 格子
function XUiRaceRank:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local rankInfo = self._ListRank:GetData(index)
        if rankInfo then
            grid:Refresh(rankInfo)
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        self:_PlayRankAnimations()
    end
end

--endregion 列表显示

--region 列表滚动控制

---格子点击铭牌前调用：详情弹窗贴靠格子内的铭牌节点，
---若此时列表仍有惯性滚动，锚点会继续位移导致弹窗显示错位。
function XUiRaceRank:StopRankScroll()
    if not self._ListRank then
        return
    end
    local impl = self._ListRank:GetImpl()
    if XTool.UObjIsNil(impl) then
        return
    end
    local scrollRect = impl.ScrRect
    if XTool.UObjIsNil(scrollRect) then
        return
    end
    scrollRect:StopMovement()
end

--endregion 列表滚动控制

--region 列表入场动画

function XUiRaceRank:_ClearRankAnimations()
    self._RankAnimationVersion = self._RankAnimationVersion + 1
    for _, timerId in pairs(self._RankAnimationTimerIds) do
        self:StopTweener(timerId)
    end
    self._RankAnimationTimerIds = {}
end

function XUiRaceRank:_PlayRankAnimations()
    self:_ClearRankAnimations()
    local grids = self._ListRank:GetGrids()
    if XTool.IsTableEmpty(grids) then
        return
    end
    local indices = {}
    for index in pairs(grids) do
        indices[#indices + 1] = index
    end
    table.sort(indices)
    local version = self._RankAnimationVersion
    for order, index in ipairs(indices) do
        local grid = grids[index]
        if grid:IsValid() then
            grid:Close()
            local timerId
            timerId = XScheduleManager.ScheduleOnce(function()
                self._RankAnimationTimerIds[timerId] = nil
                self:_RemoveTimerIdAndDoCallback(timerId)
                if self:IsDestroy() or XTool.UObjIsNil(self.GameObject)
                    or not self.GameObject.activeInHierarchy or version ~= self._RankAnimationVersion
                    or not grid:IsValid() or self._ListRank:GetGrids()[index] ~= grid then
                    return
                end
                grid:Open()
                grid:PlayAnimationWithMask(RankAnimationName)
            end, RankAnimationInterval * order)
            self._RankAnimationTimerIds[timerId] = timerId
            self:_AddTimerId(timerId)
        end
    end
end

--endregion 列表入场动画

return XUiRaceRank
