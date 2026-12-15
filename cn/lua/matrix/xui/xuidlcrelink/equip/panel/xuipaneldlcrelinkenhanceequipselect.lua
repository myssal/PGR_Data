local XUiGridDlcRelinkEquipment = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipment")
---@class XUiPanelDlcRelinkEnhanceEquipSelect : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkEnhanceEquipment
local XUiPanelDlcRelinkEnhanceEquipSelect = XClass(XUiNode, "XUiPanelDlcRelinkEnhanceEquipSelect")

function XUiPanelDlcRelinkEnhanceEquipSelect:OnStart()
    self.GridEquipment.gameObject:SetActiveEx(false)
    self.None.gameObject:SetActiveEx(false)
    self.BtnType.gameObject:SetActiveEx(false)

    self.BtnFilter:AddEventListener(handler(self, self.OnBtnFilterClick))
    self.CurSelectEquipUid = 0

    self.CurSelectSlotIndex = 0
    self.SlotBtnTabList = {}

    ---@type XDlcRelinkEquipFilterCache
    self.EquipFilterCache = {}

    self:InitSlotTab()
    self:InitDynamicTable()
end

function XUiPanelDlcRelinkEnhanceEquipSelect:OnDisable()
    self.SelectContext = nil
    XLuaUiManager.SafeClose("UiDlcRelinkPopupFilter")
end

function XUiPanelDlcRelinkEnhanceEquipSelect:Refresh(operateSlotType)
    self.OperateSlotType = operateSlotType
    if operateSlotType == self._Control.EnhanceOperateSlotType.Catalyst then
        return
    end
    self.PanelListType.gameObject:SetActiveEx(operateSlotType == self._Control.EnhanceOperateSlotType.Reform)
    self.PanelTabAll.gameObject:SetActiveEx(operateSlotType == self._Control.EnhanceOperateSlotType.Main)
    local templateId = self._Control:GetEquipTemplateIdByEquipUid(self.Parent.MainEquipUid)
    local equipType = self._Control:GetEquipType(templateId)
    if operateSlotType == self._Control.EnhanceOperateSlotType.Reform then
        self:RefreshEquipListType(equipType)
        self:RefreshBySlotIndex(equipType)
    else
        self.PanelTabAll:SelectIndex(equipType)
    end
end

-- 刷新装备列表与筛选
function XUiPanelDlcRelinkEnhanceEquipSelect:RefreshBySlotIndex(slotIndex)
    self.CurSelectSlotIndex = slotIndex
    -- 清除词条筛选条件
    self.EquipFilterCache.FactorIds = {}
    self:SetupDynamicTable()
    self:RefreshEquipFilter()
    self:RefreshFilterBtn()
end

--region 列表标题
function XUiPanelDlcRelinkEnhanceEquipSelect:RefreshEquipListType(equipType)
    self.TxtType.text = self._Control:GetClientConfig("EquipSlotTypeName", equipType)
    self.ImgType:SetSprite(self._Control:GetClientConfig("EquipSlotTypeIcon", equipType))
end
--endregion

--region 部位页签（5 个固定槽位）
function XUiPanelDlcRelinkEnhanceEquipSelect:InitSlotTab()
    self.SlotBtnTabList = {}
    for index = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        ---@type XUiComponent.XUiButton
        local btnTab = XUiHelper.Instantiate(self.BtnType, self.PanelTabAll.transform)
        btnTab.gameObject:SetActiveEx(true)
        local slotTypeIcon = self._Control:GetClientConfig("EquipSlotTypeIcon", index)
        btnTab:SetSprite(slotTypeIcon)
        self.SlotBtnTabList[index] = btnTab
    end
    self.PanelTabAll:Init(self.SlotBtnTabList, handler(self, self.OnSlotTabClick))
end

function XUiPanelDlcRelinkEnhanceEquipSelect:OnSlotTabClick(index)
    self:RefreshBySlotIndex(index)
end
--endregion

--region 装备列表
function XUiPanelDlcRelinkEnhanceEquipSelect:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelEquipScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipment, self, handler(self, self.OnEquipItemClick), handler(self, self.OnEquipItemRemoveBack))
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelDlcRelinkEnhanceEquipSelect:SetupDynamicTable()
    self.SelectContext = nil
    self.CurSelectEquipUid = 0
    self.EquipUidList = self._Control:GetEquipUidListByTagType(self.CurSelectSlotIndex, self._Control.EquipUiType.EnhanceEquipment, self.EquipFilterCache)

    local isEmpty = XTool.IsTableEmpty(self.EquipUidList)
    self.None.gameObject:SetActiveEx(isEmpty)
    local index = 1
    if not isEmpty then
        -- 不可重复选中（已置入槽位）的装备置于列表首位
        self:SortSlotEquipToFirst()
        index = self:GetDefaultSelectEquipIndex()
    end
    self.DynamicTable:SetDataSource(self.EquipUidList)
    self.DynamicTable:ReloadDataASync(index)
end

-- 是否为不可重复选中的装备
---@param equipUid number
function XUiPanelDlcRelinkEnhanceEquipSelect:IsSlotEquip(equipUid)
    return self.Parent:IsEquipInOtherSlot(equipUid)
end

-- 将所有已置入其他槽位的装备稳定排到列表首位。
function XUiPanelDlcRelinkEnhanceEquipSelect:SortSlotEquipToFirst()
    local occupied, available = {}, {}
    for _, equipUid in ipairs(self.EquipUidList) do
        local list = self:IsSlotEquip(equipUid) and occupied or available
        list[#list + 1] = equipUid
    end
    for _, equipUid in ipairs(available) do
        occupied[#occupied + 1] = equipUid
    end
    self.EquipUidList = occupied
end

function XUiPanelDlcRelinkEnhanceEquipSelect:GetDefaultSelectEquipIndex()
    local equipUid
    if self.OperateSlotType == self._Control.EnhanceOperateSlotType.Reform then
        equipUid = self.Parent:GetCurrentReformEquipUid()
    elseif self.OperateSlotType == self._Control.EnhanceOperateSlotType.Main then
        equipUid = self.Parent.MainEquipUid
    end
    if XTool.IsNumberValid(equipUid) then
        for i, uid in ipairs(self.EquipUidList) do
            if uid == equipUid then
                self.CurSelectEquipUid = equipUid
                return i
            end
        end
    end
    return -1
end

---@param grid XUiGridDlcRelinkEquipment
function XUiPanelDlcRelinkEnhanceEquipSelect:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local equipUid = self.EquipUidList[index]
        grid:Refresh(equipUid)
        grid:SetHead(self._Control:GetEquipWearCharacterId(equipUid))
        grid:SetPreset(self._Control:CheckEquipIsPresetByEquipUid(equipUid))
        local isSelected = XTool.IsNumberValid(self.CurSelectEquipUid) and equipUid == self.CurSelectEquipUid
        grid:SetSelect(isSelected, self.OperateSlotType == self._Control.EnhanceOperateSlotType.Reform)
        -- 已置入槽位的装备：列表中标记为不可重复选中
        local isSlotEquip = self:IsSlotEquip(equipUid)
        grid:SetNon(isSlotEquip and not isSelected)
    end
end

---@param grid XUiGridDlcRelinkEquipment
function XUiPanelDlcRelinkEnhanceEquipSelect:OnEquipItemClick(grid)
    local equipUid = grid:GetEquipUid()
    if equipUid == self.CurSelectEquipUid then
        return
    end
    -- 确认期间列表可能重载或格子被回收，只保留装备Uid和本次选择上下文。
    local selectContext = {}
    self.SelectContext = selectContext
    self:CheckSelectEquipCondition(equipUid, function()
        if not self:IsSelectContextValid(selectContext) then
            return
        end
        self.SelectContext = nil
        self:DoSelectEquip(equipUid)
    end)
end

function XUiPanelDlcRelinkEnhanceEquipSelect:IsSelectContextValid(selectContext)
    return self:IsValid() and self.SelectContext == selectContext
end

function XUiPanelDlcRelinkEnhanceEquipSelect:OnEquipItemRemoveBack()
    if not self.Parent:OnLeftEquipRemove() then
        return
    end
    self.SelectContext = nil
    self.CurSelectEquipUid = 0
    self:RefreshGridSelection()
end

-- 应用选中
---@param equipUid number
function XUiPanelDlcRelinkEnhanceEquipSelect:DoSelectEquip(equipUid)
    if not self.Parent:OnLeftEquipSelect(equipUid) then
        return
    end
    self.CurSelectEquipUid = equipUid
    self:RefreshGridSelection()
end

-- 动态格子仅用于显示，选中身份始终由装备Uid决定。
function XUiPanelDlcRelinkEnhanceEquipSelect:RefreshGridSelection()
    local isReform = self.OperateSlotType == self._Control.EnhanceOperateSlotType.Reform
    for _, grid in pairs(self.DynamicTable:GetGrids()) do
        local equipUid = grid:GetEquipUid()
        local isSelected = XTool.IsNumberValid(self.CurSelectEquipUid) and equipUid == self.CurSelectEquipUid
        grid:SetSelect(isSelected, isReform)
        grid:SetNon(self:IsSlotEquip(equipUid) and not isSelected)
    end
end

-- 检查选择装备条件：被吸收者（消耗装备槽）为佩戴中或预设中的装备需弹二次确认
---@param equipUid number
---@param callback function 校验通过后的回调
function XUiPanelDlcRelinkEnhanceEquipSelect:CheckSelectEquipCondition(equipUid, callback)
    if not XTool.IsNumberValid(equipUid) then
        return
    end

    -- 目标与消耗不可为同一件
    if self:IsSlotEquip(equipUid) then
        self._Control:OpenCommonTipText("EquipReformSelectSameEquipTip")
        return
    end

    -- 仅消耗装备槽（被吸收者）需要校验
    if self.OperateSlotType ~= self._Control.EnhanceOperateSlotType.Reform then
        if callback then
            callback()
        end
        return
    end

    local wearCharacterId = self._Control:GetEquipWearCharacterId(equipUid)
    local isPreset = self._Control:CheckEquipIsPresetByEquipUid(equipUid)
    local hasWearer = XTool.IsNumberValid(wearCharacterId)

    -- 有佩戴者时处理（同时在预设中或仅佩戴中）
    if hasWearer then
        if isPreset then
            local selectContext = self.SelectContext
            self:OpenWearTipDialog(wearCharacterId, function()
                if self:IsSelectContextValid(selectContext) then
                    self:OpenPresetTipDialog(callback)
                end
            end)
        else
            self:OpenWearTipDialog(wearCharacterId, callback)
        end
        return
    end

    -- 仅预设中
    if isPreset then
        self:OpenPresetTipDialog(callback)
        return
    end

    if callback then
        callback()
    end
end

-- 打开佩戴中提示弹窗
---@param wearCharacterId number 佩戴角色Id
---@param callback function 确认后的回调
function XUiPanelDlcRelinkEnhanceEquipSelect:OpenWearTipDialog(wearCharacterId, callback)
    local characterName = XMVCA.XCharacter:GetCharacterLogName(wearCharacterId)
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("EquipReformAbsorbWearTipContent")
    local content = string.format(data and data[1] or "", characterName)
    local extraData = { ConfirmText = data and data[2] or "", CancelText = data and data[3] or "", TipsKey = "EquipReformAbsorbWearTip" }
    self._Control:OpenCommonTipDialog(title, content, nil, callback, extraData)
end

-- 打开预设中提示弹窗
---@param callback function 确认后的回调
function XUiPanelDlcRelinkEnhanceEquipSelect:OpenPresetTipDialog(callback)
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("EquipReformAbsorbPresetTipContent")
    local content = data and data[1] or ""
    local extraData = { ConfirmText = data and data[2] or "", CancelText = data and data[3] or "", TipsKey = "EquipReformAbsorbPresetTip" }
    self._Control:OpenCommonTipDialog(title, content, nil, callback, extraData)
end
--endregion

--region 筛选按钮
-- 刷新筛选条件缓存
function XUiPanelDlcRelinkEnhanceEquipSelect:RefreshEquipFilter()
    ---@type XUiDlcRelinkPopupFilter
    local luaUi = XLuaUiManager.GetTopLuaUi("UiDlcRelinkPopupFilter")
    if luaUi then
        local equipMainFactorIds = self._Control:GetEquipFilterFactorIds(self.CurSelectSlotIndex, self._Control.EquipUiType.EnhanceEquipment)
        luaUi:RefreshFilter(equipMainFactorIds, self.EquipFilterCache)
    end
end

-- 刷新筛选按钮选中态
function XUiPanelDlcRelinkEnhanceEquipSelect:RefreshFilterBtn()
    local isFilter = self._Control:CheckEquipFilterActive(self.EquipFilterCache)
    local name = self._Control:GetClientConfig("EquipFilterBtnName", isFilter and 2 or 1)
    self.BtnFilter:SetNameByGroup(0, name)
    self.BtnFilter:SetButtonState(isFilter and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiPanelDlcRelinkEnhanceEquipSelect:OnBtnFilterClick()
    if XLuaUiManager.IsUiShow("UiDlcRelinkPopupFilter") then
        XLuaUiManager.Close("UiDlcRelinkPopupFilter")
        return
    end
    local equipMainFactorIds = self._Control:GetEquipFilterFactorIds(self.CurSelectSlotIndex, self._Control.EquipUiType.EnhanceEquipment)
    XLuaUiManager.Open("UiDlcRelinkPopupFilter", equipMainFactorIds, self.EquipFilterCache, function()
        self:SetupDynamicTable()
        self:RefreshFilterBtn()
    end)
end
--endregion

-- 引导使用
function XUiPanelDlcRelinkEnhanceEquipSelect:GuideGetDynamicTableIndex(id)
    return tonumber(id)
end

return XUiPanelDlcRelinkEnhanceEquipSelect
