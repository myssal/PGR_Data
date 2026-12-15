---@class XMainLineBWItemModel : XModelBase
---@field private _SaveItems table<number, BigWorldMainlineItemProtocol>|nil 常驻背包全量数据
local XMainLineBWItemModel = XClass(XModelBase, "XMainLineBWItemModel")

local READ_ITEM_IDS_KEY = "ReadItemIds"

function XMainLineBWItemModel:OnInit()
    self._SaveItems = nil       -- 常驻背包（ItemDict，存档数据）
    self._TempItems = nil       -- 局内临时背包（TempItems，仅关卡内存在）
    self._ConsumablesSlots = {}
end

function XMainLineBWItemModel:ClearPrivate()
    -- XLog.Error("请对内部数据进行清理")
end

function XMainLineBWItemModel:ResetAll()
    -- XLog.Error("重登数据清理")
end

---同步常驻背包全量数据。
---@param items table<number, BigWorldMainlineItemProtocol>|nil 常驻背包全量数据
function XMainLineBWItemModel:UpdateSaveItems(items)
    self._SaveItems = items
end

---@param items table<number, BigWorldMainlineTempItemProtocol> 局内临时背包全量数据，nil表示清空
function XMainLineBWItemModel:UpdateTempItems(items)
    self._TempItems = items
end

function XMainLineBWItemModel:GetTempItems()
    return self._TempItems
end

function XMainLineBWItemModel:GetSaveItems()
    return self._SaveItems
end

--- 已查看的道具Id集合，无存档时返回只读空表
---@return table<number, boolean>
function XMainLineBWItemModel:_GetReadItemIds()
    return self._SaveUtil:GetData(READ_ITEM_IDS_KEY) or table.empty
end

--- 背包中未查看的道具Id集合
---@return table<number, boolean>
function XMainLineBWItemModel:GetUnreadItemIds()
    local readItemIds = self:_GetReadItemIds()
    local unreadItemIds = {}

    for itemId in pairs(self:GetCurrentBackpack()) do
        if self:GetItemCurrentCount(itemId) > 0 and not readItemIds[itemId] then
            unreadItemIds[itemId] = true
        end
    end

    return unreadItemIds
end

--- 背包道具全部记为已查看
function XMainLineBWItemModel:MarkAllItemsRead()
    local newReadItemIds = {}

    for itemId in pairs(self:_GetReadItemIds()) do
        newReadItemIds[itemId] = true
    end

    for itemId in pairs(self:GetCurrentBackpack()) do
        if self:GetItemCurrentCount(itemId) > 0 then
            newReadItemIds[itemId] = true
        end
    end

    self._SaveUtil:SaveData(READ_ITEM_IDS_KEY, newReadItemIds)
end

--- 当前生效背包：IsInGame为true时返回局内临时背包，否则返回常驻背包，直接使用服务端数据，不做缓存或合并。
function XMainLineBWItemModel:GetCurrentBackpack()
    if XMVCA.XBigWorldGamePlay:IsInGame() then
        return self._TempItems or table.empty
    end

    return self._SaveItems or table.empty
end

function XMainLineBWItemModel:GetItemCurrentCount(id)
    local backpack = self:GetCurrentBackpack()

    if XTool.IsTableEmpty(backpack) then
        return 0
    end

    local item = backpack[id]

    if not item then
        return 0
    end

    -- Count已包含带入的常驻数量，只叠加系统发放的临时额外数量
    return (item.Count or 0) + (item.ExtraTempCount or 0)
end


function XMainLineBWItemModel:UpdateSlotItems(consumablesSlots)
    if consumablesSlots then
        self._ConsumablesSlots = consumablesSlots
    end
end

function XMainLineBWItemModel:GetSlotEquip(index)
    return self._ConsumablesSlots[index]
end

function XMainLineBWItemModel:GetEquipSlot(itemId)
    for index, id in pairs(self._ConsumablesSlots) do
        if itemId == id then
            return index
        end
    end

    return 0
end

function XMainLineBWItemModel:CheckSlotItemEquip(slotIndex, itemId)
    return self._ConsumablesSlots[slotIndex] == itemId
end

function XMainLineBWItemModel:GetConsumablesSlots()
    return self._ConsumablesSlots
end

return XMainLineBWItemModel