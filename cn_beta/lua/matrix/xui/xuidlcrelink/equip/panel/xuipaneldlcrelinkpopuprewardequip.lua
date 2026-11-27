local XUiGridDlcRelinkEquipment = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipment")
local XUiPanelDlcRelinkEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipDetail")

---@class XUiPanelDlcRelinkPopupRewardEquip : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkPopupRewardDetail
local XUiPanelDlcRelinkPopupRewardEquip = XClass(XUiNode, "XUiPanelDlcRelinkPopupRewardEquip")

function XUiPanelDlcRelinkPopupRewardEquip:OnStart()
    self.GridEquipment.gameObject:SetActiveEx(false)

    self.EquipTemplateIds = {}
    self.CurSelectTemplateId = 0
    ---@type XUiGridDlcRelinkEquipment
    self.CurSelectGrid = nil

    self:InitDynamicTable()
end

--- 刷新装备掉落列表
---@param equipTemplateIds number[] 可掉落的装备模板Id列表
function XUiPanelDlcRelinkPopupRewardEquip:Refresh(equipTemplateIds)
    self.EquipTemplateIds = equipTemplateIds or {}
    self:SetupDynamicTable()
end

--region 装备列表
function XUiPanelDlcRelinkPopupRewardEquip:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelEquipScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipment, self, handler(self, self.OnEquipGridClick))
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelDlcRelinkPopupRewardEquip:SetupDynamicTable()
    local index = 1
    local isEmpty = XTool.IsTableEmpty(self.EquipTemplateIds)
    self.None.gameObject:SetActiveEx(isEmpty)
    if isEmpty then
        self.CurSelectTemplateId = 0
        self.CurSelectGrid = nil
    else
        -- 保留当前选中项，不在列表中则清空
        local isContain, selectIndex = table.contains(self.EquipTemplateIds, self.CurSelectTemplateId)
        index = selectIndex
        if XTool.IsNumberValid(self.CurSelectTemplateId) and not isContain then
            self.CurSelectTemplateId = 0
            self.CurSelectGrid = nil
        end

        -- 默认选中第一个
        if not XTool.IsNumberValid(self.CurSelectTemplateId) then
            index = 1
            self.CurSelectTemplateId = self.EquipTemplateIds[index]
        end
    end
    self.DynamicTable:SetDataSource(self.EquipTemplateIds)
    self.DynamicTable:ReloadDataASync(index)
    self:RefreshEquipDetail()
end

---@param grid XUiGridDlcRelinkEquipment
function XUiPanelDlcRelinkPopupRewardEquip:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local templateId = self.EquipTemplateIds[index]
        grid:RefreshByEquipId(templateId)
        local isSelected = templateId == self.CurSelectTemplateId
        grid:SetSelect(isSelected)
        if isSelected then
            self.CurSelectGrid = grid
        end
    end
end

---@param grid XUiGridDlcRelinkEquipment
function XUiPanelDlcRelinkPopupRewardEquip:OnEquipGridClick(grid)
    local templateId = grid:GetTemplateId()
    if not XTool.IsNumberValid(templateId) then
        return
    end
    if templateId == self.CurSelectTemplateId then
        return
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectTemplateId = templateId
    self.CurSelectGrid = grid
    self:RefreshEquipDetail()
end
--endregion

--region 装备详情
function XUiPanelDlcRelinkPopupRewardEquip:RefreshEquipDetail()
    if not XTool.IsNumberValid(self.CurSelectTemplateId) then
        self:CloseEquipDetail()
        return
    end
    if not self.EquipDetailNode then
        ---@type XUiPanelDlcRelinkEquipDetail
        self.EquipDetailNode = XUiPanelDlcRelinkEquipDetail.New(self.PanelEquipDetail, self)
    end
    self.EquipDetailNode:Open()
    -- 掉落为模板预览，无实例副词条，不显示空槽
    self.EquipDetailNode:SetShowNone(false)
    self.EquipDetailNode:RefreshByTemplateId(self.CurSelectTemplateId)
end

function XUiPanelDlcRelinkPopupRewardEquip:CloseEquipDetail()
    if self.EquipDetailNode then
        self.EquipDetailNode:Close()
    else
        self.PanelEquipDetail.gameObject:SetActiveEx(false)
    end
end
--endregion

return XUiPanelDlcRelinkPopupRewardEquip
