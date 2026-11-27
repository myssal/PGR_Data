local XUiGridDlcRelinkEquipCatalystItem = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipCatalystItem")
local XUiPanelDlcRelinkCatalystDetail = require("XUi/XUiDlcRelink/Room/Bag/Panel/XUiPanelDlcRelinkCatalystDetail")

---@class XUiPanelDlcRelinkDropBgCatalyst : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkPopupDropBag
local XUiPanelDlcRelinkDropBgCatalyst = XClass(XUiNode, "XUiPanelDlcRelinkDropBgCatalyst")

function XUiPanelDlcRelinkDropBgCatalyst:OnStart()
    self.GridCatalyst.gameObject:SetActiveEx(false)
    self.PanelCatalystDetail.gameObject:SetActiveEx(false)

    self.CurSelectItemId = 0
    self.CurSelectGrid = nil

    self:InitDynamicTable()
end

function XUiPanelDlcRelinkDropBgCatalyst:Refresh()
    self:SetupDynamicTable()
end

function XUiPanelDlcRelinkDropBgCatalyst:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_ITEM_CHANGE,
    }
end

function XUiPanelDlcRelinkDropBgCatalyst:OnNotify(evt, ...)
    if evt == XEventId.EVENT_DLC_RELINK_ITEM_CHANGE then
        self:SetupDynamicTable()
    end
end

--region 辅料列表
function XUiPanelDlcRelinkDropBgCatalyst:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelCatalystScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipCatalystItem, self, handler(self, self.OnCatalystGridClick))
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelDlcRelinkDropBgCatalyst:SetupDynamicTable()
    self.ItemIds = self._Control:GetOwnedItemIds()
    local index = 1
    local isEmpty = XTool.IsTableEmpty(self.ItemIds)
    self.None.gameObject:SetActiveEx(isEmpty)
    if isEmpty then
        self.CurSelectItemId = 0
        self.CurSelectGrid = nil
    else
        -- 默认选中当前选中项，如果当前选中项不在列表中，则清空当前选中项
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
function XUiPanelDlcRelinkDropBgCatalyst:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local itemId = self.ItemIds[index]
        grid:Refresh(itemId)
        local isSelected = XTool.IsNumberValid(self.CurSelectItemId) and itemId == self.CurSelectItemId
        grid:SetSelect(isSelected)
        if isSelected then
            self.CurSelectGrid = grid
        end
    end
end

---@param grid XUiGridDlcRelinkEquipCatalystItem
function XUiPanelDlcRelinkDropBgCatalyst:OnCatalystGridClick(grid)
    local itemId = grid:GetItemId()
    if XTool.IsNumberValid(self.CurSelectItemId) and itemId == self.CurSelectItemId then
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

--region 详情
function XUiPanelDlcRelinkDropBgCatalyst:RefreshCatalystDetail()
    if not self.DetailNode then
        ---@type XUiPanelDlcRelinkCatalystDetail
        self.DetailNode = XUiPanelDlcRelinkCatalystDetail.New(self.PanelCatalystDetail, self)
    end
    if XTool.IsNumberValid(self.CurSelectItemId) then
        self.DetailNode:Open()
        self.DetailNode:Refresh(self.CurSelectItemId)
    else
        self.DetailNode:Close()
    end
end
--endregion

return XUiPanelDlcRelinkDropBgCatalyst
