---@class (partial) XMainLineBWItemControl: XControl
---@field private _Model XMainLineBWItemModel
local XMainLineBWItemControl = XClass(XControl, "XMainLineBWItemControl", true)

XClassPartialRequire("XModule/XMainLineBWItem/Config/XMainLineBWItemControlConfig", "XMainLineBWItemControl")

function XMainLineBWItemControl:OnInit()
    -- 初始化内部变量
    self:InitConfig()

    self._SlotItems = {}
end

function XMainLineBWItemControl:AddAgencyEvent()
    -- control在生命周期启动的时候需要对Agency及对外的Agency进行注册
end

function XMainLineBWItemControl:RemoveAgencyEvent()
end

function XMainLineBWItemControl:OnRelease()
    -- XLog.Error("这里执行Control的释放")
end

-- region 背包

function XMainLineBWItemControl:GetCurrentBackpackItems()
    return self._Model:GetCurrentBackpack()
end

function XMainLineBWItemControl:GetCurrentCouldEquipItems()
    local items = {}
    local backpackItems = self:GetCurrentBackpackItems()

    if not XTool.IsTableEmpty(backpackItems) then
        for id, item in pairs(backpackItems) do
            if self:GetBackpackItemCount(id) > 0 and XMVCA.XMainLineBWItem:CheckItemCanEquip(id) then
                table.insert(items, item)
            end
        end

        table.sort(items, function(itemA, itemB)
            -- 已装配道具排在最前面，其余按配置优先级排序
            local isEquipA = self:CheckItemEquip(itemA.Id)
            local isEquipB = self:CheckItemEquip(itemB.Id)
            if isEquipA ~= isEquipB then
                return isEquipA
            end

            local priorityA = XMVCA.XMainLineBWItem:GetPriorityByIdFromDlcMainlineQuestItem(itemA.Id)
            local priorityB = XMVCA.XMainLineBWItem:GetPriorityByIdFromDlcMainlineQuestItem(itemB.Id)
            if priorityA ~= priorityB then
                return priorityA < priorityB
            end

            return itemA.Id < itemB.Id
        end)
    end

    return items
end

function XMainLineBWItemControl:GetCurrentBackpackItemsByTabId(id)
    -- 背包或装配数据更新后会替换为新表，通过引用比对失效旧的页签缓存，避免过期数量和排序
    local items = self:GetCurrentBackpackItems()
    local slots = self._Model:GetConsumablesSlots()

    if self._TabItemsCacheSource ~= items or self._TabItemsCacheSlotsSource ~= slots then
        self._TabItemsCacheSource = items
        self._TabItemsCacheSlotsSource = slots
        self._TabItemsCache = nil
    end

    if not self._TabItemsCache then
        self._TabItemsCache = {}
        for id, item in pairs(items) do
            if self:GetBackpackItemCount(id) > 0 then
                local tabId = XMVCA.XMainLineBWItem:GetTabIdByIdFromDlcMainlineQuestItem(id)

                self._TabItemsCache[tabId] = self._TabItemsCache[tabId] or {}
                table.insert(self._TabItemsCache[tabId], item)
            end
        end
        for _, tabItems in pairs(self._TabItemsCache) do
            table.sort(tabItems, function(itemA, itemB)
                -- 已装配道具排在最前面，其余按配置优先级排序
                local isEquipA = self:CheckItemEquip(itemA.Id)
                local isEquipB = self:CheckItemEquip(itemB.Id)
                if isEquipA ~= isEquipB then
                    return isEquipA
                end

                local priorityA = XMVCA.XMainLineBWItem:GetPriorityByIdFromDlcMainlineQuestItem(itemA.Id)
                local priorityB = XMVCA.XMainLineBWItem:GetPriorityByIdFromDlcMainlineQuestItem(itemB.Id)
                if priorityA ~= priorityB then
                    return priorityA < priorityB
                end

                return itemA.Id < itemB.Id
            end)
        end
    end

    return self._TabItemsCache[id]
end

function XMainLineBWItemControl:GetBackpackItemCount(itemId)
    return self._Model:GetItemCurrentCount(itemId)
end

function XMainLineBWItemControl:GetBackpackItemExtraTempCount(itemId)
    local items = self:GetCurrentBackpackItems()
    local item = items and items[itemId]
    return item and item.ExtraTempCount or 0
end

function XMainLineBWItemControl:GetSlotEquip(index)
    return self._Model:GetSlotEquip(index)
end

function XMainLineBWItemControl:GetEquipSlot(itemId)
    return self._Model:GetEquipSlot(itemId)
end

function XMainLineBWItemControl:EquipItem(itemId, slotIndex)
    local levelId = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()

    self:RequestBigWorldMainlineConsumablesSlotChange(levelId, slotIndex, itemId)
end

function XMainLineBWItemControl:UnEquipItem(slotIndex)
    local levelId = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()

    self:RequestBigWorldMainlineConsumablesSlotChange(levelId, slotIndex, -1)
end

function XMainLineBWItemControl:CheckSlotItemEquip(slotIndex, itemId)
    return self:GetSlotEquip(slotIndex) == itemId
end

function XMainLineBWItemControl:CheckItemEquip(itemId)
    return XTool.IsNumberValid(self:GetEquipSlot(itemId))
end

function XMainLineBWItemControl:CheckSlotHasEquip(slotIndex)
    local itemId = self:GetSlotEquip(slotIndex)
    return XTool.IsNumberValid(itemId) and self:GetBackpackItemCount(itemId) > 0
end

function XMainLineBWItemControl:CheckItemIsRecord(id)
    local unreadItemIds = self._Model:GetUnreadItemIds(id)

    return unreadItemIds and unreadItemIds[id] == true
end

function XMainLineBWItemControl:GetConsumablesSlots()
    return self._Model:GetConsumablesSlots()
end

function XMainLineBWItemControl:SendUpdateItemStateCmd(itemId, count)
    self:GetAgency():SendUpdateItemStateCmd(itemId, count)
end

function XMainLineBWItemControl:SendUesItemCmd(itemId, count)
    XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_USE_ITEM, {
        ItemId = itemId,
        UseCount = count
    })
end

--- 当前玩家状态是否允许使用道具（使用动画播放中或角色状态不允许时返回false）
function XMainLineBWItemControl:CanPlayerUseItem()
    local result = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAN_PLAYER_USE_ITEM, {})
    return not result or result.CanUse
end

--- 当前是否可以使用指定道具（包含玩家状态、道具CD、数量和技能释放条件判断）
function XMainLineBWItemControl:CanUseItem(itemId)
    local result = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_CAN_USE_ITEM, {
        ItemId = itemId
    })
    return not result or result.CanUse
end

--- 使用和装配操作共用同一可用性判断，避免置灰后从其他按钮绕过
function XMainLineBWItemControl:CanOperateItem(itemId)
    return self:CanPlayerUseItem() and self:CanUseItem(itemId)
end

function XMainLineBWItemControl:RequestBigWorldMainlineConsumablesSlotChange(levelId, slot, itemId)
    self:GetAgency():RequestBigWorldMainlineConsumablesSlotChange(levelId, slot, itemId)
end

-- endregion

return XMainLineBWItemControl
