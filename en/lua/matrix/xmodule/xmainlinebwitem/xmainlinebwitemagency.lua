---@class (partial) XMainLineBWItemAgency : XAgency
---@field private _Model XMainLineBWItemModel
local XMainLineBWItemAgency = XClass(XAgency, "XMainLineBWItemAgency", true)

XClassPartialRequire("XModule/XMainLineBWItem/Config/XMainLineBWItemAgencyConfig", "XMainLineBWItemAgency")

function XMainLineBWItemAgency:OnInit()
    -- 初始化一些变量
    self:InitConfig()

    self.ItemUseType = { None = 0, BackpackAndQuickBar = 1, QuickBar = 2, FightInvokeOnly = 3 }
    -- 正在向服务器请求卸下的0数量槽位：槽位Id -> 道具Id，避免连续通知时重复发送
    self._ClearingSlots = {}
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
    self._ClearingSlots = {}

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
        local itemId = slots[slot]

        -- 数量为0的道具（用光后服务器仍保留装配数据）不下发，战斗侧快捷栏/轮盘上按空槽位处理
        if not self:_IsSlotItemAvailable(itemId) then
            itemId = -1
        end

        self:SendEquipItemCmd(itemId, slot)
    end
end

--- 槽位中的道具当前是否可用（数量大于0）
--- 局内背包数据（TempItems）尚未下发时无法判断数量，保持原有行为按可用处理，避免进关初期误清空槽位
---@param itemId number|nil 槽位中的道具Id
---@return boolean
function XMainLineBWItemAgency:_IsSlotItemAvailable(itemId)
    if not XTool.IsNumberValid(itemId) or itemId <= 0 then
        return false
    end

    if self._Model:GetTempItems() == nil then
        return true
    end

    return self._Model:GetItemCurrentCount(itemId) > 0
end

function XMainLineBWItemAgency:OnNotifyBigWorldMainlineTempItemBagUpdate(res)
    -- 先取旧的临时背包和常驻背包用于diff，只有两边都不存在的新道具Id才参与自动装配
    local oldTempItems = self._Model:GetTempItems()
    local oldSaveItems = self._Model:GetSaveItems()

    self._Model:UpdateTempItems(res.TempItems)

    local isAutoEquip = self:TryAutoEquip(oldTempItems, oldSaveItems, res.TempItems, res.ConsumablesSlots)

    if not isAutoEquip then
        self._Model:UpdateSlotItems(res.ConsumablesSlots)
        self:SyncSlotsToFight()
    end

    self:SyncSlotItemCount(res.TempItems, self._Model:GetConsumablesSlots())
    -- 数量归零的道具自动从槽位卸下（战斗侧立即清除，服务器侧静默同步）
    -- 发生了自动装配时，卸下变更已合并进自动装配的批量请求，无需再单独发送
    self:ClearEmptySlots(isAutoEquip)

    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_BACKPACK_UPDATE)
end

---@return table<number, boolean>
function XMainLineBWItemAgency:GetUnreadItemIds()
    return self._Model:GetUnreadItemIds()
end

--- 背包道具全部记为已查看
function XMainLineBWItemAgency:MarkAllItemsRead()
    self._Model:MarkAllItemsRead()
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_BACKPACK_UPDATE)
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

--- 仅背包和快捷栏可使用的道具允许装配，战斗侧专用等新增类型默认不可装配
function XMainLineBWItemAgency:CheckItemCanEquip(itemId)
    local useType = self:GetUseTypeByIdFromDlcMainlineQuestItem(itemId)

    return useType == self.ItemUseType.BackpackAndQuickBar or useType == self.ItemUseType.QuickBar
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
                -- 数量为0时也要下发：战斗侧据此清理该道具的持有记录，下次再获得时才能重新走“从无到有”的初始化（如道具技能同步）
                self:SendUpdateItemStateCmd(id, self._Model:GetItemCurrentCount(id))
            end
        end
    end
end

--- 数量归零的道具自动卸下：
--- 1. 战斗侧立即清除对应槽位，保证快捷栏/轮盘不再显示
--- 2. 向服务器静默发送卸下请求（批量协议，-1 表示卸下该槽位），让服务器装配数据与显示一致
--- 服务器请求只是善后，失败不弹提示：各界面和战斗侧始终按数量过滤，不依赖请求结果
---@param isMergedToAutoEquip boolean|nil 卸下变更是否已合并进自动装配的批量请求，是则不再单独发服务器请求
function XMainLineBWItemAgency:ClearEmptySlots(isMergedToAutoEquip)
    if not XMVCA.XBigWorldGamePlay:IsInGame() then
        return
    end

    local slots = self._Model:GetConsumablesSlots()

    if XTool.IsTableEmpty(slots) then
        return
    end

    local changes = {}
    local hasChange = false

    for slot, itemId in pairs(slots) do
        if XTool.IsNumberValid(itemId) and itemId > 0 and not self:_IsSlotItemAvailable(itemId) then
            -- 先同步数量0（清理战斗侧持有记录），再卸下槽位
            self:SendUpdateItemStateCmd(itemId, 0)
            self:SendEquipItemCmd(-1, slot)
            changes[slot] = itemId
            hasChange = true
        end
    end

    if not hasChange or isMergedToAutoEquip then
        return
    end

    local levelId = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()

    if XTool.IsNumberValid(levelId) then
        self:_RequestClearSlots(levelId, changes)
    end
end

--- 批量卸下槽位：一次请求提交全部变更
---@param levelId number 关卡Id
---@param emptySlots table<number, number> 槽位Id到当前槽位道具Id的映射
function XMainLineBWItemAgency:_RequestClearSlots(levelId, emptySlots)
    local changes = {}
    local hasChange = false

    for slot, itemId in pairs(emptySlots) do
        -- 同一槽位同一道具已有请求在途时不重复发送
        if self._ClearingSlots[slot] ~= itemId then
            changes[slot] = -1
            hasChange = true
        end
    end

    if not hasChange then
        return
    end

    local sentItems = {}

    for slot in pairs(changes) do
        sentItems[slot] = emptySlots[slot]
        self._ClearingSlots[slot] = emptySlots[slot]
    end

    -- 强制按哈希表编码，避免连续槽位Id被识别为数组
    XMessagePack.MarkAsTable(changes)
    XNetwork.Call(
        "BigWorldMainlineConsumablesSlotBatchChangeRequest",
        {
            LevelId = levelId,
            ConsumablesSlotChanges = changes
        },
        function(res)
            for slot, itemId in pairs(sentItems) do
                if self._ClearingSlots[slot] == itemId then
                    self._ClearingSlots[slot] = nil
                end
            end

            if res.Code ~= XCode.Success then
                XLog.Warning("[主线背包] 自动卸下数量为0的道具失败, code:", res.Code)
                return
            end

            -- 响应返回时已离开该关卡，丢弃结果
            if not XMVCA.XBigWorldGamePlay:IsInGame() or XMVCA.XBigWorldGamePlay:GetCurrentLevelId() ~= levelId then
                return
            end

            if res.ConsumablesSlots then
                self._Model:UpdateSlotItems(res.ConsumablesSlots)
                self:SyncSlotsToFight()
                XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH)
            end
        end
    )
end

--- 自动装配：道具总数从0变为大于0，且不在装配栏中时，才尝试装配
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

    for itemId in pairs(newItems) do
        -- "新获得"指道具总数从0变为大于0（以前捡到过用完的也算），而不是第一次遇到：
        -- 旧总数（临时背包 + 常驻背包，服务器扣减到0后仍保留条目，按数量0处理）为0，且现在总数大于0
        local isNewId = self:_GetItemCountInBags(oldTempItems, oldSaveItems, itemId) <= 0
            and self._Model:GetItemCurrentCount(itemId) > 0

        -- 仅自动装配可装配的道具，不可装配的道具请求会被服务器拒绝并弹出装配失败提示
        if isNewId and XTool.IsNumberValid(itemId) and self:CheckItemCanEquip(itemId) then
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
        -- 没被新道具占用的0数量残留槽位一并卸下（-1 表示卸下该槽位），合并进同一次批量请求
        for slot, slotItemId in pairs(consumablesSlots) do
            if changes[slot] == nil and XTool.IsNumberValid(slotItemId) and slotItemId > 0
                and not self:_IsSlotItemAvailable(slotItemId) then
                changes[slot] = -1
            end
        end

        self._Model:UpdateSlotItems(consumablesSlots)
        XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_MAIN_LINE_BACKPACK_EQUIP_REFRESH)

        -- 批量装配协议一次提交全部变更，响应后统一同步战斗侧
        self:RequestBigWorldMainlineConsumablesSlotBatchChange(levelId, changes)
    end

    return isSuccess
end

--- 旧背包快照里某道具的总数：临时背包（数量 + 额外数量）与常驻背包数量之和，与 Model 的并集口径一致
---@param tempItems table|nil 旧临时背包
---@param saveItems table|nil 旧常驻背包
---@param itemId number 道具Id
---@return number
function XMainLineBWItemAgency:_GetItemCountInBags(tempItems, saveItems, itemId)
    local count = 0
    local tempItem = tempItems and tempItems[itemId]
    local saveItem = saveItems and saveItems[itemId]

    if tempItem then
        count = count + (tempItem.Count or 0) + (tempItem.ExtraTempCount or 0)
    end

    if saveItem then
        count = count + (saveItem.Count or 0)
    end

    return count
end

--- 槽位中的道具已不在当前背包（往关用光后未带入本关），或数量为0（用光后服务器仍保留条目）时视为空槽位
function XMainLineBWItemAgency:_IsSlotEffectiveEmpty(slotItemId, newItems)
    if not XTool.IsNumberValid(slotItemId) or slotItemId <= 0 then
        return true
    end

    if newItems[slotItemId] == nil then
        return true
    end

    return self._Model:GetItemCurrentCount(slotItemId) <= 0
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
