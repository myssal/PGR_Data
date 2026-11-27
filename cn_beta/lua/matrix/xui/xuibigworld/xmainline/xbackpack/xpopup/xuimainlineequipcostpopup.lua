local XUiGridBWItem = require("XUi/XUiBigWorld/XCommon/Grid/XUiGridBWItem")
local XUiMainLineRoulette = require("XUi/XUiBigWorld/XMainLine/XBackpack/XPopup/XUiMainLineRoulette")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiMainLineEquipCostPopup : XBigWorldUi
---@field BtnTanchuangClose XUiComponent.XUiButtonExt
---@field PanelContent UnityEngine.RectTransform
---@field Roulette4 UnityEngine.RectTransform
---@field Roulette6 UnityEngine.RectTransform
---@field GridCommon UnityEngine.RectTransform
---@field SViewItem UnityEngine.UI.ScrollRect
---@field BtnCostSlot1 XUiComponent.XUiButton
---@field BtnCostSlot2 XUiComponent.XUiButton
---@field ImgIconCost UnityEngine.UI.Image
---@field TxtCostName UnityEngine.UI.Text
---@field TxtOwnedCount UnityEngine.UI.Text
---@field TxtInfo UnityEngine.UI.Text
---@field BtnEquip XUiComponent.XUiButtonExt
---@field BtnUnequip XUiComponent.XUiButtonExt
---@field BtnReplace XUiComponent.XUiButtonExt
---@field _Control XMainLineBWItemControl
-- ======== AUTO FIELDS END ========
local XUiMainLineEquipCostPopup = XMVCA.XBigWorldUI:Register(nil, "UiMainLineEquipCostPopup")

local RouletteType = {
    Five = 5,
    Seven = 7,
}

function XUiMainLineEquipCostPopup:OnAwake()
    self._CurrentSelectSlot = 1
    self._CurrentItemId = 0
    self._RouletteCount = RouletteType.Five

    ---@type XUiGridBWItem[]
    self._GridCommons = {}
    ---@type table<number, XUiGridBWItem>
    self._GridCommonMap = {}

    --- 轮盘有 4个和 6 个格子两种情况，但中间仍有一个槽位，所以是 count + 1 个格子
    ---@type XUiMainLineRoulette
    self._Roulette4 = XUiMainLineRoulette.New(self.Roulette4, self, RouletteType.Five, self._CurrentSelectSlot, Handler(self, self.OnRouletteSelect))
    ---@type XUiMainLineRoulette
    self._Roulette6 = XUiMainLineRoulette.New(self.Roulette6, self, RouletteType.Seven, self._CurrentSelectSlot, Handler(self, self.OnRouletteSelect))
    
    ---@type XUiMainLineRoulette
    self._CurrentRoulette = self._Roulette4

    self._CurrentItems = table.empty

    self:RegisterComponentListeners()
end

function XUiMainLineEquipCostPopup:OnStart(currentSelectId)
    self._CurrentItemId = currentSelectId
    -- 已装配物品默认选中其所在槽位，未装配物品保持默认中间槽位
    local equipSlot = self._Control:GetEquipSlot(currentSelectId)
    self._CurrentSelectSlot = XTool.IsNumberValid(equipSlot) and equipSlot or 1
    self._RouletteCount = XMVCA.XMainLineBWItem:GetSlotsCount()
    self._CurrentItems = self._Control:GetCurrentCouldEquipItems()

    self:RefreshPanelContent(self._CurrentItems, self._CurrentItemId)
    self:RefreshDetail(self._CurrentItemId)
    self:RefreshState(self._CurrentItemId)
    self:RefreshRoulette(self._RouletteCount)
end

function XUiMainLineEquipCostPopup:OnEnable()
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH, self.OnRefresh, self)
end

function XUiMainLineEquipCostPopup:OnDisable()
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH, self.OnRefresh, self)
end

function XUiMainLineEquipCostPopup:OnDestroy()
end

function XUiMainLineEquipCostPopup:RegisterComponentListeners()
    self.BtnTanchuangClose:AddEventListener(Handler(self, self.OnBtnTanchuangCloseClick))
    self.BtnEquip:AddEventListener(Handler(self, self.OnBtnEquipClick))
    self.BtnUnequip:AddEventListener(Handler(self, self.OnBtnUnequipClick))
    self.BtnReplace:AddEventListener(Handler(self, self.OnBtnReplaceClick))
end

function XUiMainLineEquipCostPopup:OnBtnTanchuangCloseClick()
    self:Close()
end

function XUiMainLineEquipCostPopup:OnBtnEquipClick()
    if not self._Control:CanOperateItem(self._CurrentItemId) then
        return
    end

    self._Control:EquipItem(self._CurrentItemId, self._CurrentSelectSlot)
end

function XUiMainLineEquipCostPopup:OnBtnUnequipClick()
    if not self._Control:CanOperateItem(self._CurrentItemId) then
        return
    end

    self._Control:UnEquipItem(self._CurrentSelectSlot)
end

function XUiMainLineEquipCostPopup:OnBtnReplaceClick()
    if not self._Control:CanOperateItem(self._CurrentItemId) then
        return
    end

    local itemId = self._Control:GetSlotEquip(self._CurrentSelectSlot)
    local currentIndex = self._Control:GetEquipSlot(self._CurrentItemId)

    self._Control:EquipItem(self._CurrentItemId, self._CurrentSelectSlot)

    -- 目标槽位为空时无需二次装配，否则会向服务器发送无效道具Id导致装配失败
    if XTool.IsNumberValid(itemId) and XTool.IsNumberValid(currentIndex) then
        self._Control:EquipItem(itemId, currentIndex)
    end
end

function XUiMainLineEquipCostPopup:OnGridClick(itemParam)
    local id = itemParam.TemplateId

    if self._CurrentItemId == id then
        return
    end

    self:RefreshGridSelect(id, self._CurrentItemId)
    self._CurrentItemId = id
    self:RefreshDetail(id)
    self:RefreshState(id)
end

function XUiMainLineEquipCostPopup:OnRouletteSelect(index)
    if self._CurrentSelectSlot == index then
        return
    end

    self:RefreshRouletteSelect(index, self._CurrentSelectSlot)
    self._CurrentSelectSlot = index

    -- 槽位有物品时联动选中该物品，空槽位默认选中列表第一项
    local itemId = self._Control:GetSlotEquip(index)
    if not self._Control:CheckSlotHasEquip(index) or not self._GridCommonMap[itemId] then
        local firstItem = self._CurrentItems[1]
        itemId = firstItem and firstItem.Id or 0
    end

    if XTool.IsNumberValid(itemId) and itemId ~= self._CurrentItemId then
        self:OnGridClick({ TemplateId = itemId })
    else
        self:RefreshState(self._CurrentItemId)
    end
end

function XUiMainLineEquipCostPopup:OnRefresh()
    -- 重新拉取列表，数据更新后旧表引用中的数量已过期（数量为0的道具会被过滤）
    self._CurrentItems = self._Control:GetCurrentCouldEquipItems()
    self:RefreshState(self._CurrentItemId)
    self:RefreshRoulette(self._RouletteCount)
    self:RefreshPanelContent(self._CurrentItems, self._CurrentItemId)
end

function XUiMainLineEquipCostPopup:RefreshPanelContent(datas, currentSelectId)
    self._GridCommonMap = {}
    if not XTool.IsTableEmpty(datas) then
        local index = 1

        for _, data in pairs(datas) do
            local grid = self._GridCommons[index]

            if not grid then
                local gridUi = index == 1 and self.GridCommon or XUiHelper.Instantiate(self.GridCommon, self.PanelContent)
                grid = XUiGridBWItem.New(gridUi, self, Handler(self, self.OnGridClick))
                self._GridCommons[index] = grid
            end

            index = index + 1
            grid:Open()
            grid:Refresh(data)

            self._GridCommonMap[data.Id] = grid
            grid.Select.gameObject:SetActiveEx(data.Id == currentSelectId)
            
            if grid.TagEquipped then
                grid.TagEquipped.gameObject:SetActiveEx(self._Control:CheckItemEquip(data.Id))
            end
        end
        for i = index, #self._GridCommons do
            self._GridCommons[i]:Close()
        end
    else
        for i = 1, #self._GridCommons do
            self._GridCommons[i]:Close()
        end
    end
end

function XUiMainLineEquipCostPopup:RefreshDetail(itemId)
    local quality = XMVCA.XMainLineBWItem:GetQualityByIdFromDlcMainlineQuestItem(itemId) or 1
    local agency = XMVCA.XBigWorldGamePlay:GetCurrentAgency()
    local qualityBgPath = agency:GetString("MainLineBackpackQualityBg" .. tostring(quality))

    self.ImgIconCost:SetImage(XMVCA.XMainLineBWItem:GetIconByIdFromDlcMainlineQuestItem(itemId))
    self.TxtCostName.text = XMVCA.XMainLineBWItem:GetNameByIdFromDlcMainlineQuestItem(itemId)
    self.TxtOwnedCount.text = self._Control:GetBackpackItemCount(itemId)
    self.TxtInfo.text = XMVCA.XMainLineBWItem:GetDescriptionByIdFromDlcMainlineQuestItem(itemId)

    if not string.IsNilOrEmpty(qualityBgPath) then
        self.QualityBg:SetRawImage(qualityBgPath)
    end
end

function XUiMainLineEquipCostPopup:RefreshGridSelect(id, oldId)
    local grid = self._GridCommonMap[id]

    if grid then
        grid.Select.gameObject:SetActiveEx(true)
    end

    local oldGrid = self._GridCommonMap[oldId]

    if oldGrid then
        oldGrid.Select.gameObject:SetActiveEx(false)
    end
end

function XUiMainLineEquipCostPopup:RefreshRouletteSelect(index, oldIndex)
    self._CurrentRoulette:SetGridSelect(index, true)
    self._CurrentRoulette:SetGridSelect(oldIndex, false)
end

function XUiMainLineEquipCostPopup:RefreshState(itemId)
    local isEquip = self._Control:CheckItemEquip(itemId)
    local index = self._Control:GetEquipSlot(itemId)
    local isSelfSlot = index == self._CurrentSelectSlot

    -- 已装配物品选择其他槽位时统一显示替换，目标槽位为空也走替换（移动）
    self.BtnEquip.gameObject:SetActiveEx(not isEquip)
    self.BtnUnequip.gameObject:SetActiveEx(isEquip and isSelfSlot)
    self.BtnReplace.gameObject:SetActiveEx(isEquip and not isSelfSlot)

    local isDisable = not self._Control:CanOperateItem(itemId)
    self.BtnEquip:SetDisable(isDisable, not isDisable)
    self.BtnUnequip:SetDisable(isDisable, not isDisable)
    self.BtnReplace:SetDisable(isDisable, not isDisable)
end

function XUiMainLineEquipCostPopup:RefreshRoulette(count)
    if count == RouletteType.Five then
        self._Roulette4:Open()
        self._Roulette6:Close()
        self._CurrentRoulette = self._Roulette4
    else
        self._Roulette6:Open()
        self._Roulette4:Close()
        self._CurrentRoulette = self._Roulette6
    end

    for i = 1, count + 1 do
        local itemId = self._Control:GetSlotEquip(i)

        -- 槽位道具数量为0时视为空槽位，不再显示（道具用光后服务器仍保留装配数据）
        if XTool.IsNumberValid(itemId) and self._Control:GetBackpackItemCount(itemId) > 0 then
            self._CurrentRoulette:SetGridShow(i, true)
            self._CurrentRoulette:RefreshGrid(i, itemId)
        else
            self._CurrentRoulette:SetGridShow(i, false)
        end
        self._CurrentRoulette:SetGridSelect(i, i == self._CurrentSelectSlot)
    end
end

return XUiMainLineEquipCostPopup
