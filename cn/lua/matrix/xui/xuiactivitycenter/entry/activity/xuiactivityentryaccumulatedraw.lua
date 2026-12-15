local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiAccumulateDrawGrid = require("XUi/XUiAccumulateDraw/XUiAccumulateDrawGrid")
local XUiAccumulateDrawRewardGrid = require("XUi/XUiAccumulateDraw/XUiAccumulateDrawRewardGrid")
local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local DELEGATE_EVENT = DYNAMIC_DELEGATE_EVENT

local CSScrollRectType = typeof(CS.UnityEngine.UI.ScrollRect)

-- 底部大奖栏展示态
local SpecialRewardState = {
    Normal = 1,
    Receive = 2,
    Finish = 3,
}

---@class XUiActivityEntryAccumulateDraw : XUiActivityEntryBase
---累销活动中心入口：进度由 ShowText 格式化，Tips 显示 DescText，帮助弹窗显示 CapRule
local XUiActivityEntryAccumulateDraw = XClass(XUiActivityEntryBase, "XUiActivityEntryAccumulateDraw")

--region 虚方法 override

function XUiActivityEntryAccumulateDraw:_InitComponents()
    self._LastFocusIndex = nil
    self._ListSignature = nil

    if not self.SubPrefabGo then
        XLog.Error("[UiActivityEntryAccumulateDraw] 缺少子预制，累销界面无法展示")
        return
    end

    if self.GroupTag then
        self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    else
        XLog.Error("[UiActivityEntryAccumulateDraw] 缺少 GroupTag，活动标签无法展示")
    end

    self:_InitBottomReward()
    if self.BtnHelp then
        self.BtnHelp:AddEventListener(function() self:OnBtnHelpClick() end)
    end
    self:_SetTipsVisible(false)
end

function XUiActivityEntryAccumulateDraw:OnInitExtra()
    self:_InitDynamicTable()
    self:_RefreshTitle()
end

function XUiActivityEntryAccumulateDraw:OnShowContent()
    self:_SetTipsVisible(false)
    XEventManager.AddEventListener(XEventId.EVENT_ACCUMULATE_DRWA_UPDATE, self._OnAccumulateExpendUpdate, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self._OnAccumulateExpendUpdate, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self._OnAccumulateExpendUpdate, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self._OnAccumulateExpendUpdate, self)

    self:_RegisterScrollListener()
    self:_MarkActivityViewed()

    self:OnRefreshExtra()
end

function XUiActivityEntryAccumulateDraw:OnHideContent()
    self.Super.OnHideContent(self)
    self:_RestoreBottomRow()
    self:_SetTipsVisible(false)
    self:_RemoveListeners()
    self:_RemoveScrollListener()
end

function XUiActivityEntryAccumulateDraw:OnDisposeExtra()
    self._BottomRowGrid = nil
    self:_RemoveListeners()
    self:_RemoveScrollListener()

    if self._DynamicTable then
        self._DynamicTable:RecycleAllTableGrid()
        self._DynamicTable = nil
    end

    self._BottomRewardList = nil
end

function XUiActivityEntryAccumulateDraw:OnRefreshExtra()
    if not self.SubPrefabGo then
        return
    end

    self:_RefreshTitle()
    self:_RefreshList()
    self:_RefreshProgress()
    self:_RefreshBottomBar()
end

---按钮级红点：无按钮子节点，只触发活动节点重算
function XUiActivityEntryAccumulateDraw:OnRefreshExtraRedPoint()
    if not self.Config then
        return
    end
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

--endregion

--region 进度列表

function XUiActivityEntryAccumulateDraw:_InitDynamicTable()
    if self._DynamicTable or not self.SViewCourse then
        return
    end

    self._DynamicTable = XDynamicTableNormal.New(self.SViewCourse)
    if not self._DynamicTable then
        return
    end

    self._DynamicTable:SetProxy(XUiAccumulateDrawGrid, self)
    self._DynamicTable:SetDelegate(self)

    if self.GridCourseTemplate then
        self.GridCourseTemplate.gameObject:SetActiveEx(false)
    end
end

function XUiActivityEntryAccumulateDraw:_RefreshList()
    if not self._DynamicTable then
        return
    end

    -- 避免全局任务同步事件反复重建未变化的列表
    local rewardList = self:_GetAccumulateAgency():GetRewardList()
    local signature = self:_GetListSignature(rewardList)
    if self._ListSignature == signature then
        return
    end
    self._ListSignature = signature

    local prevCount = self._DynamicTable.DataSource and #self._DynamicTable.DataSource or 0
    self._DynamicTable:SetDataSource(rewardList)

    -- 档位数量不变时原地刷新可见 Grid：
    -- 1. 避免 ReloadDataSync/ASync 触发 Recycle→SetActive(false→true) 重播 GridEnable(playOnAwake)，
    --    导致一键领奖开 UiObtain 截屏时 ImgBlur 拍到 Grid 淡入第 0 帧空白；
    -- 2. 避免 ReloadDataASync 被 IsBgAsyncLoading/XScreenCapture.Captureing 挂起，拍到旧未领状态。
    local grids = self._DynamicTable:GetGrids()
    if prevCount == #rewardList and not self._DynamicTable:IsAsyncLoading() and not XTool.IsTableEmpty(grids) then
        for index, grid in pairs(grids) do
            self:_RefreshGrid(grid, index)
        end
        self:_ScrollToFocusReward()
        return
    end

    self._DynamicTable:ReloadDataASync()
end

---@param grid XUiAccumulateDrawGrid
---@param index number
function XUiActivityEntryAccumulateDraw:_RefreshGrid(grid, index)
    local reward = self._DynamicTable:GetData(index)
    if not reward then
        return
    end

    local preReward = index > 1 and self._DynamicTable:GetData(index - 1) or nil
    local nextReward = self._DynamicTable:GetData(index + 1)

    -- 奖励 Grid 通过 RootUi 获取品质图
    grid:SetDataSource(self:_GetAccumulateAgency(), self.RootUi)
    grid:Refresh(reward, preReward, nextReward)
    if grid.CanvasGroup then
        grid.CanvasGroup.blocksRaycasts = true
    end
end

---奖励列表内容签名：档位任务 Id + 状态 + 进度
---@param rewardList XAccumulateExpendReward[]
---@return string
function XUiActivityEntryAccumulateDraw:_GetListSignature(rewardList)
    if XTool.IsTableEmpty(rewardList) then
        return "0"
    end

    local parts = {}
    for i, reward in ipairs(rewardList) do
        local state = "N"
        if reward:IsAchieved() then
            state = "A"
        elseif reward:IsFinish() then
            state = "F"
        end
        parts[i] = reward:GetTaskId() .. state .. ":" .. tostring(reward:GetProgress())
    end

    return table.concat(parts, "|")
end

---@param event number
---@param index number
---@param grid XUiAccumulateDrawGrid
function XUiActivityEntryAccumulateDraw:OnDynamicTableEvent(event, index, grid)
    -- 首次创建时 INIT 与 ATINDEX 会连续派发，只按 ATINDEX 刷一次
    if event == DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        self:_RefreshGrid(grid, index)
        self:_RefreshBottomBar()
    elseif event == DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE then
        if grid == self._BottomRowGrid then
            self._BottomRowGrid = nil
        end
        if grid and grid.CanvasGroup then
            grid.CanvasGroup.alpha = 1
            grid.CanvasGroup.blocksRaycasts = true
        end
    elseif event == DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        local reward = self._DynamicTable:GetData(index)
        if reward and reward:IsAchieved() then
            self:_GetAccumulateAgency():ReceiveAllReward()
        end
    elseif event == DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        self:_ScrollToFocusReward()
        self:_RefreshBottomBar()
    end
end

---聚焦当前档位（仅焦点变化时滚动，避免打断玩家滚动）
function XUiActivityEntryAccumulateDraw:_ScrollToFocusReward()
    if not self._DynamicTable then
        return
    end

    local focusIndex = self:_GetAccumulateAgency():GetCurrentRewardIndex()
    if focusIndex <= 0 or focusIndex == self._LastFocusIndex then
        return
    end

    self._LastFocusIndex = focusIndex
    self._DynamicTable:ScrollToIndex(focusIndex, 0.5)
end

function XUiActivityEntryAccumulateDraw:_RegisterScrollListener()
    if self._ScrollRect or not self.SViewCourse then
        return
    end

    self._ScrollRect = self.SViewCourse:GetComponent(CSScrollRectType)
    if not self._ScrollRect then
        return
    end

    self._OnScrollValueChanged = function() self:_RefreshBottomBar() end
    self._ScrollRect.onValueChanged:AddListener(self._OnScrollValueChanged)
end

function XUiActivityEntryAccumulateDraw:_RemoveScrollListener()
    if self._ScrollRect and self._OnScrollValueChanged then
        self._ScrollRect.onValueChanged:RemoveListener(self._OnScrollValueChanged)
    end

    self._ScrollRect = nil
    self._OnScrollValueChanged = nil
end

--endregion

--region 进度与溢出展示

function XUiActivityEntryAccumulateDraw:_RefreshProgress()
    local agency = self:_GetAccumulateAgency()

    local itemIcon = agency:GetItemIcon()
    if self.RImgProgressItem and not string.IsNilOrEmpty(itemIcon) then
        self.RImgProgressItem:SetRawImage(itemIcon)
    end

    local info = agency:GetOverflowInfo()
    local hasDesc = info and info.HasText or false
    local hasCapRule = info and not string.IsNilOrEmpty(info.CapRule) or false
    if self.BtnHelp then
        self.BtnHelp.gameObject:SetActiveEx(hasCapRule)
    end
    if self.TxtTips then
        self.TxtTips.text = hasDesc and info.DescText or ""
    end
    self:_SetTipsVisible(hasDesc)

    if not self.TxtProgress then
        return
    end
    if not info or string.IsNilOrEmpty(info.ShowText) then
        self.TxtProgress.text = agency:GetProgressText()
        return
    end

    -- %s 使用未溢出累计值
    local totalConsume = info.TotalConsume or 0
    local progressText = totalConsume > 0
        and tostring(math.max(totalConsume - (info.Overflow or 0), 0))
        or agency:GetProgressText()
    self.TxtProgress.text = agency:FormatOverflowText(progressText)
end

function XUiActivityEntryAccumulateDraw:_SetTipsVisible(visible)
    if self.Tips then
        self.Tips.gameObject:SetActiveEx(visible)
    end
end

function XUiActivityEntryAccumulateDraw:OnBtnHelpClick()
    local info = self:_GetAccumulateAgency():GetOverflowInfo()
    if info and not string.IsNilOrEmpty(info.CapRule) then
        XUiManager.UiFubenDialogTip("", info.CapRule)
    end
end

--endregion

--region 底部大奖栏（对应档位滚入视口时隐藏）

function XUiActivityEntryAccumulateDraw:_InitBottomReward()
    self._BottomRewardList = {}

    if not self.PanelBottom then
        return
    end

    local stateNodeNames = {
        [SpecialRewardState.Normal] = "PanelBgSpecial",
        [SpecialRewardState.Receive] = "PanelBgSpecialReceive",
        [SpecialRewardState.Finish] = "PanelBgSpecialFinish",
    }

    -- 子 Grid 构造时会 Open 自身，父链必须激活；显隐由 _RefreshBottomBar 统一决定
    self.PanelBottom.gameObject:SetActiveEx(true)
    XUiHelper.RegisterClickEvent(self, self.PanelBottom, self.OnBottomRewardClick)

    for state, nodeName in pairs(stateNodeNames) do
        local trans = self[nodeName]
        if trans then
            ---@type XUiAccumulateDrawRewardGrid
            local grid = XUiAccumulateDrawRewardGrid.New(trans, self, self.RootUi)
            -- 不覆盖框架的 _Control
            grid._DataSource = self:_GetAccumulateAgency()
            self._BottomRewardList[state] = grid
        else
            XLog.Error("[UiActivityEntryAccumulateDraw] 底栏缺少节点: " .. nodeName)
        end
    end
end

function XUiActivityEntryAccumulateDraw:OnBottomRewardClick()
    if not self.PanelBottom or not self.PanelBottom.gameObject.activeInHierarchy then
        return
    end

    local reward = self:_GetAccumulateAgency():GetNextSpecialReward()
    if reward and reward:IsAchieved() then
        self:_GetAccumulateAgency():ReceiveAllReward()
    end
end

function XUiActivityEntryAccumulateDraw:_RestoreBottomRow()
    local grid = self._BottomRowGrid
    if grid and grid.CanvasGroup then
        grid.CanvasGroup.alpha = 1
        grid.CanvasGroup.blocksRaycasts = true
    end
    self._BottomRowGrid = nil
end

function XUiActivityEntryAccumulateDraw:_RefreshBottomBar()
    if not self.PanelBottom or XTool.IsTableEmpty(self._BottomRewardList) then
        return
    end

    local agency = self:_GetAccumulateAgency()
    local reward = agency:GetNextSpecialReward()
    local index = 0
    if reward then
        for i, item in ipairs(agency:GetRewardList()) do
            if item == reward then
                index = i
                break
            end
        end
    end

    -- Bottom 与列表行互斥展示，保留行布局
    local rowGrid = index > 0 and self._DynamicTable and self._DynamicTable:GetGridByIndex(index)
    local shouldShow = reward ~= nil and not self:_IsBottomRewardVisibleInList(rowGrid)
    self:_RestoreBottomRow()
    self.PanelBottom.gameObject:SetActiveEx(shouldShow)

    if shouldShow and rowGrid and rowGrid.CanvasGroup then
        rowGrid.CanvasGroup.alpha = 0
        rowGrid.CanvasGroup.blocksRaycasts = false
        self._BottomRowGrid = rowGrid
    end

    if not shouldShow then
        for _, grid in pairs(self._BottomRewardList) do
            grid:Close()
        end
        self._LastBottomTaskId = nil
        self._LastBottomState = nil
        return
    end

    local state = SpecialRewardState.Normal
    if reward:IsAchieved() then
        state = SpecialRewardState.Receive
    elseif reward:IsFinish() then
        state = SpecialRewardState.Finish
    end

    -- 滚动时只更新显隐
    if self._LastBottomTaskId ~= reward:GetTaskId() or self._LastBottomState ~= state then
        self._LastBottomTaskId = reward:GetTaskId()
        self._LastBottomState = state

        for s, grid in pairs(self._BottomRewardList) do
            if s == state then
                grid:Open()
                grid:Refresh(reward)
            else
                grid:Close()
            end
        end
    end
end

---吸底奖励对应的列表行是否已滚入视口
---@param grid XUiAccumulateDrawGrid|nil
---@return boolean
function XUiActivityEntryAccumulateDraw:_IsBottomRewardVisibleInList(grid)
    if not grid or not self.PanelBottom or not grid.GameObject or XTool.UObjIsNil(grid.GameObject) then
        return false
    end

    return grid.GameObject.transform.position.y > self.PanelBottom.position.y
end

--endregion

--region 标题

function XUiActivityEntryAccumulateDraw:_RefreshTitle()
    local cfg = self.Config
    if not cfg then
        return
    end

    if self.TxtActivityName then
        self.TxtActivityName.text = cfg.Name or ""
    end

    if self.TxtActivityInfo then
        local shortDes = cfg.ShortDes
        local hasDes = not string.IsNilOrEmpty(shortDes)
        self.TxtActivityInfo.gameObject:SetActiveEx(hasDes)
        if hasDes then
            self.TxtActivityInfo.text = shortDes
        end
    end
end

--endregion

--region 事件与红点

---进入界面时标记首开与溢出提示已读
function XUiActivityEntryAccumulateDraw:_MarkActivityViewed()
    local agency = self:_GetAccumulateAgency()
    local isChanged = false

    -- 兼顾从活动中心列表直接进入
    if agency:CheckIsFirstOpen() then
        agency:MarkActivityOpened()
        isChanged = true
    end

    if agency:IsOverflowTipNew() then
        agency:MarkOverflowTipRead()
        isChanged = true
    end

    if isChanged then
        XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
    end
end

---溢出一次性提示已读；返回是否有变化
---@return boolean
function XUiActivityEntryAccumulateDraw:_MarkOverflowTipRead()
    local agency = self:_GetAccumulateAgency()
    if not agency:IsOverflowTipNew() then
        return false
    end

    agency:MarkOverflowTipRead()
    return true
end

function XUiActivityEntryAccumulateDraw:_OnAccumulateExpendUpdate()
    if not self:IsValid() then
        return
    end

    -- 展示期间新收到文案，也标记已读
    self:_MarkOverflowTipRead()
    self:Refresh(self.Config.Id)
end

function XUiActivityEntryAccumulateDraw:_RemoveListeners()
    XEventManager.RemoveEventListener(XEventId.EVENT_ACCUMULATE_DRWA_UPDATE, self._OnAccumulateExpendUpdate, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self._OnAccumulateExpendUpdate, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self._OnAccumulateExpendUpdate, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self._OnAccumulateExpendUpdate, self)
end

---@return XAccumulateExpendAgency
function XUiActivityEntryAccumulateDraw:_GetAccumulateAgency()
    return XMVCA.XAccumulateExpend
end

--endregion

return XUiActivityEntryAccumulateDraw
