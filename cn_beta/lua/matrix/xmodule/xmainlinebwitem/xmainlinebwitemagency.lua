---@class (partial) XMainLineBWItemAgency : XAgency
---@field private _Model XMainLineBWItemModel
local XMainLineBWItemAgency = XClass(XAgency, "XMainLineBWItemAgency", true)

XClassPartialRequire("XModule/XMainLineBWItem/Config/XMainLineBWItemAgencyConfig", "XMainLineBWItemAgency")

function XMainLineBWItemAgency:OnInit()
    -- 初始化一些变量
    self:InitConfig()

    self.ItemUseType = { None = 0, BackpackAndQuickBar = 1, QuickBar = 2 }
end

function XMainLineBWItemAgency:InitRpc()
    -- 实现服务器事件注册
    -- XRpc.XXX or self:AddRpc
    XRpc.NotifyBigWorldMainlineTempItemBagUpdate = Handler(self, self.OnNotifyBigWorldMainlineTempItemBagUpdate)
end

function XMainLineBWItemAgency:InitEvent()
    -- 实现跨Agency事件注册
    -- self:AddAgencyEvent()
end

function XMainLineBWItemAgency:SendUesItemCmd(isActive, count)
    XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_SWITCH_ITEM_SLOT_ACTIVATE_STATE, {
        IsActivated = isActive,
        SlotCount = count
    })
end

function XMainLineBWItemAgency:SendEquipItemCmd(itemId, slotIndex)
    XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_EQUIP_ITEM, {
        ItemId = itemId,
        SlotIndex = slotIndex
    })
end

function XMainLineBWItemAgency:SendUpdateItemStateCmd(itemId, count)
    XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_UPDATE_ITEM_STATE, {
        ItemId = itemId,
        ItemCount = count
    })
end

function XMainLineBWItemAgency:InitConsumablesSlots()
    local slotsCount = self:GetSlotsCount()

    self:SendUesItemCmd(XTool.IsNumberValid(slotsCount), slotsCount)

    -- 战斗侧装配数据按关卡重置，进入关卡时全量下发一次
    self:SyncSlotsToFight()
end

--- 将装配栏全量数据下发到战斗侧：遍历全部槽位，有道具的下发装备，无道具的下发卸载
--- 战斗侧槽位无自主清理能力，移动/交换/卸载场景必须全量覆盖发送，避免旧槽位残留显示
function XMainLineBWItemAgency:SyncSlotsToFight()
    if not XMVCA.XBigWorldGamePlay:IsInGame() then
        return
    end

    local slots = self._Model:GetConsumablesSlots() or table.empty
    local slotsCount = self:GetSlotsCount()

    for slot = 1, slotsCount do
        self:SendEquipItemCmd(slots[slot] or -1, slot)
    end
end

function XMainLineBWItemAgency:OnNotifyBigWorldMainlineTempItemBagUpdate(res)
    -- 先取旧的临时背包和常驻背包用于diff，只有两边都不存在的新道具Id才参与自动装配
    local oldTempItems = self._Model:GetTempItems()
    local oldSaveItems = self._Model:GetSaveItems()

    self._Model:UpdateTempItems(res.TempItems)

    if not self:TryAutoEquip(oldTempItems, oldSaveItems, res.TempItems, res.ConsumablesSlots) then
        self._Model:UpdateSlotItems(res.ConsumablesSlots)
        self:SyncSlotsToFight()
    end

    self:SyncSlotItemCount(res.TempItems, self._Model:GetConsumablesSlots())
end

function XMainLineBWItemAgency:OnGetItemData(data)
    local itemId = data.ItemId
    local result = { HasItem = false }

    if XTool.IsNumberValid(itemId) then
        if self:CheckItemExist(itemId) then
            result.HasItem = true
            result.ItemCount = self:GetItemCurrentCount(itemId)
            result.ItemUseType = self:GetUseTypeByIdFromDlcMainlineQuestItem(itemId)
            result.ItemIcon = self:GetIconByIdFromDlcMainlineQuestItem(itemId)
            result.BuffId = self:GetBuffIdByIdFromDlcMainlineQuestItem(itemId)
            result.SkillActionId = self:GetSkillActionIdByIdFromDlcMainlineQuestItem(itemId)
            result.UseCd = self:GetUseCdByIdFromDlcMainlineQuestItem(itemId)
        end
    end

    return result
end

function XMainLineBWItemAgency:GetItemCurrentCount(id)
    return self._Model:GetItemCurrentCount(id)
end

---查询常驻背包道具数量，未加载或没有该道具时返回零。
---@param itemId number 道具Id
---@return number 常驻数量，不包含局内临时数量
function XMainLineBWItemAgency:GetSaveItemCount(itemId)
    local saveItems = self._Model:GetSaveItems()
    local saveItem = saveItems and saveItems[itemId]
    return saveItem and saveItem.Count or 0
end

function XMainLineBWItemAgency:CheckItemExist(itemId)
    local configs = self:GetDlcMainlineQuestItemConfigById(itemId, true)

    return configs ~= nil
end

function XMainLineBWItemAgency:GetSlotsCount()
    local slotsCount = XMVCA.XMainLineBW:GetConfig("MainlineConsumablesSlotMaxCount")

    if slotsCount then
        return tonumber(slotsCount) or 0
    end

    return 0
end

function XMainLineBWItemAgency:OpenBackpackUi()
    XLuaUiManager.Open("UiMainLineBackpack")
end

---全量同步指定主线的背包数据。
---@param mainlineId number 主线Id
function XMainLineBWItemAgency:RequestBigworldMainlineItemBagData(mainlineId)
    XNetwork.CallWithAutoHandleErrorCode(
        "BigWorldMainlineItemBagDataRequest",
        {
            MainlineId = mainlineId
        },
        function (res)
            -- ItemDict为常驻背包，TempItems为局内临时背包（nil表示未在关卡中）
            self._Model:UpdateSaveItems(res.ItemDict)
            self._Model:UpdateTempItems(res.TempItems)
            self._Model:UpdateSlotItems(res.ConsumablesSlots)
        end
    )
end

function XMainLineBWItemAgency:SyncSlotItemCount(items, consumablesSlots)
    if not XTool.IsTableEmpty(items) and not XTool.IsTableEmpty(consumablesSlots) then
        for id, item in pairs(items) do
            if XTool.IsNumberValid(self._Model:GetEquipSlot(id)) then
                self:SendUpdateItemStateCmd(id, self._Model:GetItemCurrentCount(id))
            end
        end
    end
end

--- 自动装配：与已有的常驻背包和临时背包做diff，只有两边都不存在的新道具Id才尝试装配
function XMainLineBWItemAgency:TryAutoEquip(oldTempItems, oldSaveItems, newItems, consumablesSlots)
    local isSuccess = false

    -- 仅在大世界玩法内才自动装配
    if not XMVCA.XBigWorldGamePlay:IsInGame() then
        return isSuccess
    end

    consumablesSlots = consumablesSlots or {}
    local currentSlotsCount = self:GetSlotsCount()

    if XTool.IsTableEmpty(newItems) then
        return isSuccess
    end

    local occupiedCount = 0

    for i = 1, currentSlotsCount do
        if not self:_IsSlotEffectiveEmpty(consumablesSlots[i], newItems) then
            occupiedCount = occupiedCount + 1
        end
    end

    if occupiedCount >= currentSlotsCount then
        return isSuccess
    end

    local newItemIds = {}

    for itemId, item in pairs(newItems) do
        -- 与常驻背包和临时背包diff，只有两边都不存在的新Id才自动装配
        local isNewId = (oldTempItems == nil or oldTempItems[itemId] == nil)
            and (oldSaveItems == nil or oldSaveItems[itemId] == nil)

        -- 仅自动装配可装配的道具，不可装配的道具请求会被服务器拒绝并弹出装配失败提示
        local useType = self:GetUseTypeByIdFromDlcMainlineQuestItem(itemId)

        if isNewId and XTool.IsNumberValid(itemId) and item.Count > 0 and useType ~= self.ItemUseType.None then
            local isInSlot = false

            -- 已在装配栏中的道具不再参与自动装配
            for _, slotItemId in pairs(consumablesSlots) do
                if slotItemId == itemId then
                    isInSlot = true
                    break
                end
            end

            if not isInSlot then
                table.insert(newItemIds, itemId)
            end
        end
    end

    if XTool.IsTableEmpty(newItemIds) then
        return isSuccess
    end

    -- 与背包界面展示顺序一致，按优先级从小到大装配
    table.sort(newItemIds, function(a, b)
        return self:GetPriorityByIdFromDlcMainlineQuestItem(a) < self:GetPriorityByIdFromDlcMainlineQuestItem(b)
    end)

    local levelId = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()
    local newItemIndex = 1
    local changes = {}

    for i = 1, currentSlotsCount do
        if self:_IsSlotEffectiveEmpty(consumablesSlots[i], newItems) then
            local itemId = newItemIds[newItemIndex]

            if not itemId then
                break
            end

            isSuccess = true
            newItemIndex = newItemIndex + 1
            consumablesSlots[i] = itemId
            changes[i] = itemId
        end
    end

    if isSuccess then
        self._Model:UpdateSlotItems(consumablesSlots)
        XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH)

        -- 批量装配协议一次提交全部变更，响应后统一同步战斗侧
        self:RequestBigWorldMainlineConsumablesSlotBatchChange(levelId, changes)
    end

    return isSuccess
end

--- 槽位中的道具已不在当前背包（往关用光后未带入本关）时视为空槽位
function XMainLineBWItemAgency:_IsSlotEffectiveEmpty(slotItemId, newItems)
    if not XTool.IsNumberValid(slotItemId) or slotItemId <= 0 then
        return true
    end

    return newItems[slotItemId] == nil
end

function XMainLineBWItemAgency:RequestBigWorldMainlineConsumablesSlotChange(levelId, slot, itemId)
    XNetwork.CallWithAutoHandleErrorCode(
        "BigWorldMainlineConsumablesSlotChangeRequest",
        {
            LevelId = levelId,
            SlotId = slot,
            ItemId = itemId
        },
        function (res)
            if res.ConsumablesSlots then
                self._Model:UpdateSlotItems(res.ConsumablesSlots)
                self:SyncSlotsToFight()
                XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH)
            end
        end
    )
end

--- 批量装配：一次请求提交全部槽位变更，避免逐个槽位发协议
---@param levelId number 关卡Id
---@param changes table<number, number> 槽位Id到道具Id的映射
function XMainLineBWItemAgency:RequestBigWorldMainlineConsumablesSlotBatchChange(levelId, changes)
    -- 强制按哈希表编码，避免连续槽位Id被识别为数组
    XMessagePack.MarkAsTable(changes)
    XNetwork.CallWithAutoHandleErrorCode(
        "BigWorldMainlineConsumablesSlotBatchChangeRequest",
        {
            LevelId = levelId,
            ConsumablesSlotChanges = changes
        },
        function (res)
            if res.ConsumablesSlots then
                self._Model:UpdateSlotItems(res.ConsumablesSlots)
                self:SyncSlotsToFight()
                XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH)
            end
        end
    )
end

return XMainLineBWItemAgency
