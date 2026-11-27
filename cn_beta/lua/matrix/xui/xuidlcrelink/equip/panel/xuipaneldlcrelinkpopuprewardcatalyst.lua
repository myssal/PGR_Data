local XUiGridDlcRelinkEquipCatalystItem = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipCatalystItem")
local XUiPanelDlcRelinkCatalystDetail = require("XUi/XUiDlcRelink/Room/Bag/Panel/XUiPanelDlcRelinkCatalystDetail")

---@class XUiPanelDlcRelinkPopupRewardCatalyst : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkPopupRewardDetail
local XUiPanelDlcRelinkPopupRewardCatalyst = XClass(XUiNode, "XUiPanelDlcRelinkPopupRewardCatalyst")

function XUiPanelDlcRelinkPopupRewardCatalyst:OnStart()
    self.GridCatalyst.gameObject:SetActiveEx(false)

    self.ItemIds = {}
    self.CurSelectItemId = 0
    ---@type XUiGridDlcRelinkEquipCatalystItem
    self.CurSelectGrid = nil

    self:InitDynamicTable()
end

--- 刷新材料掉落列表
---@param itemIds number[] 可掉落的材料道具Id列表
function XUiPanelDlcRelinkPopupRewardCatalyst:Refresh(itemIds)
    self.ItemIds = itemIds or {}
    self:SetupDynamicTable()
end

function XUiPanelDlcRelinkPopupRewardCatalyst:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_ITEM_CHANGE,
    }
end

function XUiPanelDlcRelinkPopupRewardCatalyst:OnNotify(event, ...)
    if event == XEventId.EVENT_DLC_RELINK_ITEM_CHANGE then
        -- 拥有数量变化，刷新列表与详情
        self:SetupDynamicTable()
    end
end

--region 材料列表
function XUiPanelDlcRelinkPopupRewardCatalyst:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelCatalystScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipCatalystItem, self, handler(self, self.OnItemGridClick))
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelDlcRelinkPopupRewardCatalyst:SetupDynamicTable()
    local index = 1
    local isEmpty = XTool.IsTableEmpty(self.ItemIds)
    self.None.gameObject:SetActiveEx(isEmpty)
    if isEmpty then
        self.CurSelectItemId = 0
        self.CurSelectGrid = nil
    else
        -- 保留当前选中项，不在列表中则清空
        local isContain, selectIndex = table.contains(self.ItemIds, self.CurSelectItemId)
        index = selectIndex
        if XTool.IsNumberValid(self.CurSelectItemId) and not isContain then
            self.CurSelectItemId = 0
            self.CurSelectGrid = nil
        end

        -- 默认选中第一个
        if not XTool.IsNumberValid(self.CurSelectItemId) then
            index = 1
            self.CurSelectItemId = self.ItemIds[index]
        end
    end
    self.DynamicTable:SetDataSource(self.ItemIds)
    self.DynamicTable:ReloadDataASync(index)
    self:RefreshCatalystDetail()
end

---@param grid XUiGridDlcRelinkEquipCatalystItem
function XUiPanelDlcRelinkPopupRewardCatalyst:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local itemId = self.ItemIds[index]
        grid:Refresh(itemId)
        -- 掉落预览仅展示材料，隐藏左侧数量
        grid:SetCountActive(false)
        local isSelected = itemId == self.CurSelectItemId
        grid:SetSelect(isSelected)
        if isSelected then
            self.CurSelectGrid = grid
        end
    end
end

---@param grid XUiGridDlcRelinkEquipCatalystItem
function XUiPanelDlcRelinkPopupRewardCatalyst:OnItemGridClick(grid)
    local itemId = grid:GetItemId()
    if not XTool.IsNumberValid(itemId) then
        return
    end
    if itemId == self.CurSelectItemId then
        return
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectItemId = itemId
    self.CurSelectGrid = grid
    self:RefreshCatalystDetail()
end
--endregion

--region 材料详情
function XUiPanelDlcRelinkPopupRewardCatalyst:RefreshCatalystDetail()
    if not XTool.IsNumberValid(self.CurSelectItemId) then
        self:CloseCatalystDetail()
        return
    end
    if not self.DetailNode then
        ---@type XUiPanelDlcRelinkCatalystDetail
        self.DetailNode = XUiPanelDlcRelinkCatalystDetail.New(self.PanelRewardDetail, self)
    end
    self.DetailNode:Open()
    self.DetailNode:Refresh(self.CurSelectItemId)
end

function XUiPanelDlcRelinkPopupRewardCatalyst:CloseCatalystDetail()
    if self.DetailNode then
        self.DetailNode:Close()
    else
        self.PanelRewardDetail.gameObject:SetActiveEx(false)
    end
end
--endregion

return XUiPanelDlcRelinkPopupRewardCatalyst
