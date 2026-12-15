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
    self:_RefreshTagReddot()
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

-- endregion

-- region 私有方法

function XUiMainLineBackpack:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    self:RegisterClickEvent(self.BtnBgClose, self.Close, true)
    self.BagTags:Init(self._TagList, Handler(self, self.OnBagTagsClick))
end

function XUiMainLineBackpack:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBackpack:_RemoveSchedules()
    -- 在此处移除定时器
end

function XUiMainLineBackpack:_RegisterListeners()
    -- 在此处注册事件监听
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH, self.OnRefresh, self)
end

function XUiMainLineBackpack:_RemoveListeners()
    -- 在此处移除事件监听
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH, self.OnRefresh, self)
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
    local items = self._Control:GetCurrentBackpackItemsByTabId(self._IndexTypeMap[self._CurrentSelectIndex])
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
        self._DynamicTable:ReloadDataSync()
    else
        self._DynamicTable:SetActive(false)
        self.PaneNothing.gameObject:SetActiveEx(true)
    end
end

return XUiMainLineBackpack
