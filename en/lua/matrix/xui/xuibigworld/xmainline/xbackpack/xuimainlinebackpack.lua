local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiMainLineBackpackDetail = require("XUi/XUiBigWorld/XMainLine/XBackpack/XUiMainLineBackpackDetail")
local XUiMainLineBackpackItem = require("XUi/XUiBigWorld/XMainLine/XBackpack/XUiMainLineBackpackItem")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiMainLineBackpack : XBigWorldUi
---@field PanelItem UnityEngine.RectTransform
---@field PanelBagItem UnityEngine.RectTransform
---@field BtnBgClose XUiComponent.XUiButtonExt
---@field PanelItemDetail UnityEngine.RectTransform
---@field BagTags XUiButtonGroup
---@field BtnTog XUiComponent.XUiButtonExt
---@field PaneNothing UnityEngine.RectTransform
---@field PanelBackpackList UnityEngine.RectTransform
---@field _Control XMainLineBWItemControl
-- ======== AUTO FIELDS END ========
local XUiMainLineBackpack = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBackpack")

-- region 生命周期

function XUiMainLineBackpack:OnAwake()
    ---@type XUiMainLineBackpackDetail
    self._DetailUi = XUiMainLineBackpackDetail.New(self.PanelItemDetail, self)
    ---@type XUiComponent.XUiButton[]
    self._TagList = {}
    self._IndexTypeMap = {}

    self._CurrentSelectItemIndex = false
    self._CurrentSelectIndex = 0
    self._DefaultIndex = 4

    self:_InitUi()
    self:_InitTabs()
    self:_RegisterButtonClicks()
end

function XUiMainLineBackpack:OnStart()
    -- 打开时未查看的道具，用于显示格子蓝点
    self._UnreadItemIds = XMVCA.XMainLineBWItem:GetUnreadItemIds()
    XMVCA.XMainLineBWItem:MarkAllItemsRead()
    self._DynamicTable = XDynamicTableNormal.New(self.PanelItem)
    self._DynamicTable:SetProxy(XUiMainLineBackpackItem, self)
    self._DynamicTable:SetDelegate(self)
    self._DetailUi:Close()
end

function XUiMainLineBackpack:OnEnable()
    self:RefreshType()
    self:_RefreshTagReddot()
    self:_RegisterSchedules()
    self:_RegisterListeners()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBackpack:OnDisable()
    self:_RemoveSchedules()
    self:_RemoveListeners()
end

function XUiMainLineBackpack:OnDestroy()

end

-- endregion

-- region 按钮事件

function XUiMainLineBackpack:OnBagTagsClick(index)
    local selectType = self._IndexTypeMap[index]

    if selectType and self._CurrentSelectIndex ~= index then
        if self._CurrentSelectIndex ~= 0 then
            --- 动画还没做好
            -- self:PlayAnimation("QieHuan")
        end
        self._CurrentSelectIndex = index
        self._CurrentSelectItemIndex = false
        self._DetailUi:Close()
        self:_RefreshDynamicTable()
    end
end

function XUiMainLineBackpack:OnItemGridClick(index, itemParams, goodParams)
    if not itemParams or not goodParams then
        self._DetailUi:Close()
        return
    end

    local isSwitchItem = false

    if self._CurrentSelectItemIndex and self._CurrentSelectItemIndex ~= index then
        local grid = self._DynamicTable:GetGridByIndex(self._CurrentSelectItemIndex)

        if grid then
            grid:SetSelect(false)
        end
        isSwitchItem = true
    end

    self._CurrentSelectItemIndex = index
    -- 列表刷新会模拟点击默认选中格，只有玩家主动点击才清除未读蓝点
    if not self._IsRefreshingDynamicTable then
        self._UnreadItemIds[itemParams.TemplateId] = nil
        self:_RefreshTagReddot()
    end
    self._DetailUi:Open()
    self._DetailUi:Refresh(itemParams, goodParams)
    -- 切换选择不同道具时，播放右侧详情展开动画
    if isSwitchItem then
        self._DetailUi:PlayEnableAnimation()
    end
end

---@param grid XUiMainLineBackpackItem
function XUiMainLineBackpack:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self._DynamicTable:GetData(index)
        grid:Refresh(data, index, self._CurrentSelectItemIndex == index)
        grid:ShowReddot(self._UnreadItemIds[data.Id] == true)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        local allUseGird = self._DynamicTable:GetGrids()
        
        local grid = allUseGird[1]
        if not grid then return end

        if not self.ColCount then
            local tr = grid.Transform
            local itemSize = tr.rect
            local parentSize = tr.parent.parent.rect
            self.ColCount = math.floor(parentSize.width / itemSize.width)
            self.RowCount = math.ceil(parentSize.height / itemSize.height)
            self.MaxCount = self.ColCount * self.RowCount
        end

        for index, grid in pairs(allUseGird) do
            if index <= self.MaxCount then
                local col = math.ceil(index / self.ColCount)
                local row = (index - 1) % self.ColCount + 1
                grid:PlayEnableAnimation(col + row - 1 + self._DefaultIndex)
            else
                grid:PlayEnableAnimation(1)
            end
        end
        self._DefaultIndex = 0
    end
end

function XUiMainLineBackpack:OnRefresh()
    self:_RefreshDynamicTable()
end

function XUiMainLineBackpack:OnBackpackUpdate()
    -- 保留本次打开时尚未点击的蓝点，同时合并界面打开期间新获得的道具
    for itemId in pairs(XMVCA.XMainLineBWItem:GetUnreadItemIds()) do
        self._UnreadItemIds[itemId] = true
    end

    self:_RefreshTagReddot()
    self:_RefreshDynamicTable()
end

-- endregion

-- region 私有方法

function XUiMainLineBackpack:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    self:RegisterClickEvent(self.BtnBgClose, self.Close, true)
    self.BagTags:Init(self._TagList, Handler(self, self.OnBagTagsClick))
end

function XUiMainLineBackpack:_RegisterSchedules()
    self:_RemoveSchedules()
    -- 首次打开时等待安全区和布局完成，再按实际宽度校正空格数量
    self._LayoutRefreshTimerId = XScheduleManager.ScheduleNextFrame(Handler(self, self._OnLayoutRefresh))
end

function XUiMainLineBackpack:_RemoveSchedules()
    if self._LayoutRefreshTimerId then
        XScheduleManager.UnSchedule(self._LayoutRefreshTimerId)
        self._LayoutRefreshTimerId = nil
    end
end

function XUiMainLineBackpack:_OnLayoutRefresh()
    self._LayoutRefreshTimerId = nil
    self:_RefreshDynamicTable()
end

function XUiMainLineBackpack:_RegisterListeners()
    -- 在此处注册事件监听
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH, self.OnRefresh, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_BACKPACK_UPDATE, self.OnBackpackUpdate, self)
end

function XUiMainLineBackpack:_RemoveListeners()
    -- 在此处移除事件监听
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH, self.OnRefresh, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_BACKPACK_UPDATE, self.OnBackpackUpdate, self)
end

function XUiMainLineBackpack:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

function XUiMainLineBackpack:RefreshType(isForce)
    if isForce then
        self._CurrentSelectIndex = 0
    end

    if XTool.IsNumberValid(self._CurrentSelectIndex) then
        self.BagTags:SelectIndex(self._CurrentSelectIndex)
    else
        self.BagTags:SelectIndex(1)
    end
end

function XUiMainLineBackpack:_RefreshTagReddot()
    for index, button in pairs(self._TagList) do
        local tabId = self._IndexTypeMap[index]
        local items = self._Control:GetCurrentBackpackItemsByTabId(tabId) or table.empty
        local hasUnread = false

        for _, item in pairs(items) do
            if self._UnreadItemIds[item.Id] then
                hasUnread = true
                break
            end
        end

        button:ShowReddot(hasUnread)
    end
end

function XUiMainLineBackpack:_InitUi()
    self.PanelBagItem.gameObject:SetActiveEx(false)
end

function XUiMainLineBackpack:_InitTabs()
    local types = self._Control:GetDlcMainlineQuestItemTabsConfigs()
    local index = 1

    for _, config in pairs(types) do
        local button = XUiHelper.Instantiate(self.BtnTog, self.BagTags.transform)

        if button then
            button:SetSprite(config.Icon)
            button:ShowReddot(false)
            self._TagList[index] = button
            self._IndexTypeMap[index] = config.Id
            index = index + 1
        end
    end

    self.BtnTog.gameObject:SetActiveEx(false)
end

function XUiMainLineBackpack:_RefreshDynamicTable()
    local sourceItems = self._Control:GetCurrentBackpackItemsByTabId(self._IndexTypeMap[self._CurrentSelectIndex]) or table.empty
    -- Control返回的是缓存数据，展示用空格只能写入副本，避免后续刷新重复累计
    local items = {}
    for index, item in ipairs(sourceItems) do
        items[index] = item
    end
    local emptyItem = { Id = 0, Count = 0 }

    if not XTool.IsTableEmpty(items) then
        local gridSize = self._DynamicTable:GetGridSize()
        local viewSize = self.PanelItem.rect.size
        local spacing = self._DynamicTable:GetSpacing()
        local xCount = math.floor(viewSize.x / (gridSize.x + spacing.x))
        local maxFactor = 1
        local itemCount = table.nums(items)

        if XTool.IsNumberValid(xCount) then
            while maxFactor * xCount < itemCount do
                maxFactor = maxFactor + 1
            end
        end
        for i = 1, maxFactor * xCount do
            if i > itemCount then
                table.insert(items, emptyItem)
            end
        end

        self._CurrentSelectItemIndex = self._CurrentSelectItemIndex or 1
        self.PaneNothing.gameObject:SetActiveEx(false)
        self._DynamicTable:SetActive(true)
        self._DynamicTable:SetDataSource(items)
        self._IsRefreshingDynamicTable = true
        self._DynamicTable:ReloadDataSync()
        self._IsRefreshingDynamicTable = false
    else
        self._DynamicTable:SetActive(false)
        self.PaneNothing.gameObject:SetActiveEx(true)
    end
end

return XUiMainLineBackpack
