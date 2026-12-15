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
    self._CurrentBackpackCache = nil
end

---@param items table<number, BigWorldMainlineTempItemProtocol> 局内临时背包全量数据，nil表示清空
function XMainLineBWItemModel:UpdateTempItems(items)
    self._TempItems = items
    self._CurrentBackpackCache = nil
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
        if not readItemIds[itemId] then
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
        newReadItemIds[itemId] = true
    end

    self._SaveUtil:SaveData(READ_ITEM_IDS_KEY, newReadItemIds)
end

--- 当前生效背包：常驻背包与局内临时背包相互独立，二者取并集为总背包数据。
--- 同一道具数量为 临时背包(Count+ExtraTempCount) + 常驻背包(Count) 之和。
--- 数量为0的道具不显示在背包、装配、快捷使用栏（服务器扣减到0后仍保留条目），这里统一过滤。
--- 结果做缓存，数据更新时失效，保证界面刷新拿到的是同一份表
function XMainLineBWItemModel:GetCurrentBackpack()
    if not self._CurrentBackpackCache then
        local union = {}

        if self._SaveItems ~= nil then
            for id, item in pairs(self._SaveItems) do
                if (item.Count or 0) > 0 then
                    union[id] = item
                end
            end
        end

        if self._TempItems ~= nil then
            for id, item in pairs(self._TempItems) do
                local saveItem = union[id]

                -- 同一道具数量为两个背包之和，ExtraTempCount并入Count，避免下游重复累加
                local count = (item.Count or 0) + (item.ExtraTempCount or 0) + (saveItem and saveItem.Count or 0)

                if count > 0 then
                    union[id] = {
                        Id = id,
                        Count = count,
                        BaseCount = item.BaseCount,
                        ExtraTempCount = item.ExtraTempCount or 0,
                    }
                else
                    union[id] = nil
                end
            end
        end

        self._CurrentBackpackCache = union
    end

    return self._CurrentBackpackCache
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

    -- 并集条目的Count已是 临时背包(Count+ExtraTempCount) + 常驻背包(Count) 之和
    return item.Count or 0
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