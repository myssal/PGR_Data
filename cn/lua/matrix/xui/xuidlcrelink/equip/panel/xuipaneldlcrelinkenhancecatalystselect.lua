local XUiGridDlcRelinkEquipCatalystItem = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipCatalystItem")
---@class XUiPanelDlcRelinkEnhanceCatalystSelect : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkEnhanceEquipment
local XUiPanelDlcRelinkEnhanceCatalystSelect = XClass(XUiNode, "XUiPanelDlcRelinkEnhanceCatalystSelect")

function XUiPanelDlcRelinkEnhanceCatalystSelect:OnStart()
    self.GridCatalyst.gameObject:SetActiveEx(false)
    self.None.gameObject:SetActiveEx(false)

    self.CurSelectItemId = 0
    self.CurSelectGrid = nil

    self:InitDynamicTable()
end

function XUiPanelDlcRelinkEnhanceCatalystSelect:Refresh()
    self:SetupDynamicTable()
end

--region 辅料列表
function XUiPanelDlcRelinkEnhanceCatalystSelect:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelCatalystScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipCatalystItem, self, handler(self, self.OnCatalystItemClick), handler(self, self.OnCatalystItemRemoveBack))
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelDlcRelinkEnhanceCatalystSelect:SetupDynamicTable()
    self.CurSelectItemId = 0
    self.CurSelectGrid = nil
    self.CatalystItemIds = self._Control:GetOwnedItemIdsByType(XEnumConst.DlcRelink.ItemType.EquipMaterial)

    local isEmpty = XTool.IsTableEmpty(self.CatalystItemIds)
    self.None.gameObject:SetActiveEx(isEmpty)
    local index = 1
    if not isEmpty then
        index = self:GetDefaultSelectIndex()
    end
    self.DynamicTable:SetDataSource(self.CatalystItemIds)
    self.DynamicTable:ReloadDataASync(index)
end

function XUiPanelDlcRelinkEnhanceCatalystSelect:GetDefaultSelectIndex()
    local curItemId = self.Parent and self.Parent.CatalystItemId or 0
    if XTool.IsNumberValid(curItemId) then
        for i, itemId in ipairs(self.CatalystItemIds) do
            if itemId == curItemId then
                self.CurSelectItemId = curItemId
                return i
            end
        end
    end
    return -1
end

---@param grid XUiGridDlcRelinkEquipCatalystItem
function XUiPanelDlcRelinkEnhanceCatalystSelect:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local itemId = self.CatalystItemIds[index]
        grid:Refresh(itemId)
        local isSelected = XTool.IsNumberValid(self.CurSelectItemId) and itemId == self.CurSelectItemId
        grid:SetSelect(isSelected, true)
        if isSelected then
            self.CurSelectGrid = grid
        end
    end
end

-- 辅料列表项点击
---@param grid XUiGridDlcRelinkEquipCatalystItem
function XUiPanelDlcRelinkEnhanceCatalystSelect:OnCatalystItemClick(grid)
    local itemId = grid:GetItemId()
    if XTool.IsNumberValid(self.CurSelectItemId) and itemId == self.CurSelectItemId then
        return
    end
    -- 置入新辅料
    if self.Parent and self.Parent.OnCatalystSelect then
        if not self.Parent:OnCatalystSelect(itemId) then
            return
        end
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    grid:SetSelect(true, true)
    self.CurSelectItemId = itemId
    self.CurSelectGrid = grid
end

-- 辅料列表项移除
---@param grid XUiGridDlcRelinkEquipCatalystItem
function XUiPanelDlcRelinkEnhanceCatalystSelect:OnCatalystItemRemoveBack(grid)
    -- 清空辅料槽
    if self.Parent and self.Parent.OnCatalystSelect then
        self.Parent:OnCatalystSelect(0)
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    self.CurSelectItemId = 0
    self.CurSelectGrid = nil
end
--endregion

return XUiPanelDlcRelinkEnhanceCatalystSelect
