---Control部分类，此处用于营业状态、加速道具与离线账单
---@type XSkyTowerControl
local XSkyTowerControl = XClassPartial('XSkyTowerControl')

local AccelerateHintEvents = {
    XEventId.EVENT_SKY_TOWER_STORAGE_CHANGE,
    XEventId.EVENT_SKY_TOWER_WORK_POS_CHANGE,
    XEventId.EVENT_SKY_TOWER_FLOOR_CHANGE,
    XEventId.EVENT_SKY_TOWER_DATA_CHANGE,
    XEventId.EVENT_SKY_TOWER_STAFF_CHANGE,
    XEventId.EVENT_SKY_TOWER_SKILL_ACTIVE_CHANGE,
    XEventId.EVENT_SKY_TOWER_LEVEL_CHANGE,
    XEventId.EVENT_SKY_TOWER_TASK_SCHEDULE_UPDATE,
    XEventId.EVENT_SKY_TOWER_PERFORM_STATE_CHANGE,
    XEventId.EVENT_TASK_SYNC,
}

function XSkyTowerControl:ClearAccelerateHintTable(data)
    for key in pairs(data) do
        data[key] = nil
    end
end

--region 经营状态
--- 通天塔是否在营业时间内
---@return boolean
function XSkyTowerControl:IsActivityInTime()
    return self._Model:IsActivityInTime()
end

--- 今日已使用加速次数
---@return number
function XSkyTowerControl:GetAccelerateUseTimes()
    return self._Model:GetAccelerateUseTimes()
end

--- 离线账单收益
---@return number
function XSkyTowerControl:GetOfflineBill()
    return self._Model:GetOfflineBill()
end

--- 离线账单角色券收益
---@return number
function XSkyTowerControl:GetOfflineCharacterLvUpItemCount()
    return self._Model:GetOfflineCharacterLvUpItemCount()
end

--- 离线时长（秒）
---@return number
function XSkyTowerControl:GetOfflineSeconds()
    return self._Model:GetOfflineSeconds()
end

--- 快照本次进入是否要弹账单，弹过之后账单会被清空，故不能每次现算
function XSkyTowerControl:UpdateOfflineRecord()
    self._OfflineRecord = self:IsOfflineBillReady()
end

--- 关掉离线账单
function XSkyTowerControl:CloseOfflineBill()
    self._Model:UpdateAccount(0, 0, 0)
    self:UpdateOfflineRecord()
end

function XSkyTowerControl:IsShowOfflineBill()
    return self._OfflineRecord and true or false
end
--endregion

--region 加速道具
---打开使用加速道具弹窗
function XSkyTowerControl:OpenSpeedUpItemPopup(floorId, workPosId, count)
    XLuaUiManager.Open("UiSkyTowerAcceleratePopup", floorId, workPosId, count or 1)
end

--- 选择数量只受道具与使用额度限制
function XSkyTowerControl:GetSpeedUpSelectableMaxCount()
    local maxCount = math.min(self:GetIntConfigValue("AcceleratePerUseLimit"), self._Model:GetSpeedUpItemCount())
    local dailyLimit = self:GetConfigAccelerateUseLimit()
    if dailyLimit > 0 then
        maxCount = math.min(maxCount, dailyLimit - self:GetAccelerateUseTimes())
    end
    return math.max(0, maxCount)
end

--- 未生效的道具由服务端保留，此处仅展示，不修改余额
function XSkyTowerControl:OpenSpeedUpReturnPopup(returnCount)
    if returnCount <= 0 then
        return
    end
    local itemId = self:GetIntConfigValue("SpeedUpItemId")
    local title = self:GetClientConfigText("AccelerateReturnTip", 1)
    local content = self:GetClientConfigText("AccelerateReturnTip", 2, returnCount, self:GetItemName(itemId))
    self:OpenPopup(title, content, { Icon = self:GetItemIcon(itemId), Count = returnCount }, nil, nil, true)
end

---加速产出的图标：备菜/做菜给产物本身，售卖台给金币
---@param workInfo XSkyTowerWorkPosInfoProtocol
function XSkyTowerControl:GetSpeedUpProductIcon(workInfo)
    if not workInfo then
        return ""
    end
    local WorkType = XMVCA.XSkyTower.WorkType
    if workInfo.WorkType == WorkType.Ingredient then
        return self:GetIngredientIcon(workInfo.ProductId)
    elseif workInfo.WorkType == WorkType.Food then
        return self:GetFoodIcon(workInfo.ProductId)
    elseif workInfo.WorkType == WorkType.Sale then
        return self:GetItemIcon(XMVCA.XSkyTower.ItemId.SkyTowerCoin)
    end
    return ""
end

--- 已预扣占一轮；库存不足满批也可再售卖一轮，周期不缩短。
function XSkyTowerControl:GetSaleMaterialRounds(maxCount, stock, reservedRounds)
    if maxCount <= 0 then
        return 0
    end
    return math.ceil(stock / maxCount) + reservedRounds
end

--- 同一份预估同时给出数量和首个限制原因；两项同时到达时优先展示满仓
---@return number count
---@return boolean isFull
---@return boolean isLack 原料是否耗尽，用于限制继续增加加速数量
---@return number theoreticalCount 不受原料和仓库容量限制时的理论产量
function XSkyTowerControl:GetSpeedUpProductPreview(floorId, index, workInfo, totalTime)
    if not workInfo or totalTime <= 0 or not self:IsRunning(floorId, index) then
        return 0, false, false, 0
    end
    local singleTime = self:GetProduceSingleTime(floorId, index)
    if singleTime <= 0 then
        return 0, false, false, 0
    end
    -- 预览使用同一份服务端快照的工时、库存和预扣；显示倒计时不参与收益结算
    local workedSeconds = math.min(singleTime, self:GetWorkedSeconds(floorId, index))
    local timeRounds = math.floor((totalTime + workedSeconds) / singleTime)
    if workInfo.WorkType == XMVCA.XSkyTower.WorkType.Sale then
        -- 本次预览只读取一次售卖数量和库存，轮数限制与收益共用，不跨调用缓存。
        local maxCount = self:GetMaxSaleCount(floorId, index)
        local currentCount = self:GetCurrentSaleCount(floorId, index)
        local reservedRounds = currentCount > 0 and 1 or 0
        local groupId = self:_GetGroupId(floorId)
        local stock = self:GetStorageProductCount(groupId, XMVCA.XSkyTower.ProductType.Food, workInfo.ProductId)
        local materialRounds = self:GetSaleMaterialRounds(maxCount, stock, reservedRounds)
        local produceRounds = math.min(timeRounds, materialRounds)
        local futureRounds = math.max(0, produceRounds - reservedRounds)
        local saleCount = math.min(stock, futureRounds * maxCount)
        if produceRounds > 0 then
            saleCount = saleCount + currentCount
        end
        local price = self:GetFoodSinglePrice(floorId, index)
        return saleCount * price, false, materialRounds <= timeRounds, timeRounds * maxCount * price
    end
    if workInfo.WorkType == XMVCA.XSkyTower.WorkType.Food then
        local extraRatio, extraInputs = self:GetExtraProduceAdditions(floorId, index)
        if extraRatio > 0 or (workInfo.ReservedExtraProduceRatio or 0) > 0 then
            return self:GetExtraProduceSpeedUpPreview(floorId, index, workInfo, timeRounds, extraRatio, extraInputs)
        end
    end
    local materialRounds = self:GetSpeedUpProductLimit(floorId, index, workInfo) or math.huge
    local produceRounds = math.min(timeRounds, materialRounds)
    --增产余数是万分比数量，不是时间；按服务端逐轮累计的结果计算整份产出
    local ratioBase = XMVCA.XSkyTower.TenThousandRate
    local remainder = workInfo.ProduceRemainder or 0
    local outputRatio = math.floor(self:GetOutputCount(floorId, index) * ratioBase + 0.5)
    local groupId = self:_GetGroupId(floorId)
    local capacity = self:GetFreeCapacity(groupId, workInfo.ProductType, workInfo.ProductId)
    local produceCount = math.floor((produceRounds * outputRatio + remainder) / ratioBase)
    local theoreticalCount = math.floor((timeRounds * outputRatio + remainder) / ratioBase)
    local isFull = produceCount >= capacity
    local isLack = not isFull and materialRounds <= timeRounds
    return math.min(produceCount, capacity), isFull, isLack, theoreticalCount
end

--- 单工位加速的库存快照预测；不假设其他工位补货，不写库存/配方/本轮状态
--- 先完成已支付轮，再按“基础+额外齐套”轮数和之后的纯基础轮数分段计算
function XSkyTowerControl:GetExtraProduceSpeedUpPreview(floorId, index, workInfo, timeRounds, extraRatio, extraInputs)
    local groupId = self:_GetGroupId(floorId)
    local needs = {}
    local function AppendNeeds(inputs, isExtra)
        for _, input in ipairs(inputs) do
            local key = self._Model:MakeStorageKey(input.ProductType, input.ProductId)
            local need = needs[key]
            if not need then
                need = { Base = 0, Extra = 0, Stock = self:GetStorageProductCount(groupId, input.ProductType, input.ProductId) }
                needs[key] = need
            end
            if isExtra then
                need.Extra = need.Extra + input.Count
            else
                need.Base = need.Base + input.Count
            end
        end
    end
    AppendNeeds(self:GetLocalProductionInputs(workInfo, floorId, index), false)
    AppendNeeds(extraInputs, true)
    local started = workInfo.HasStartedRound or self:IsConsume(floorId, index) or (workInfo.WorkedSeconds or 0) > 0
    local currentRounds = started and math.min(1, timeRounds) or 0
    local futureRounds = timeRounds - currentRounds
    local extraRounds = extraRatio > 0 and #extraInputs > 0 and futureRounds or 0
    for _, need in pairs(needs) do
        extraRounds = math.min(extraRounds, math.floor(need.Stock / (need.Base + need.Extra)))
    end
    local baseLimit = math.huge
    for _, need in pairs(needs) do
        if need.Base > 0 then
            local remaining = need.Stock - extraRounds * (need.Base + need.Extra)
            baseLimit = math.min(baseLimit, math.floor(remaining / need.Base))
        end
    end
    local baseRounds = math.min(futureRounds - extraRounds, baseLimit)
    local ratioBase = XMVCA.XSkyTower.TenThousandRate
    local baseOutputRatio = math.floor(self:GetBaseOutputCount(floorId, index) * ratioBase + 0.5)
    local reservedRatio = workInfo.ReservedExtraProduceRatio or 0
    local remainder = workInfo.ProduceRemainder or 0
    local outputRatio = (currentRounds + extraRounds + baseRounds) * baseOutputRatio + currentRounds * reservedRatio + extraRounds * extraRatio
    local theoreticalRatio = timeRounds * baseOutputRatio + currentRounds * reservedRatio + futureRounds * extraRatio
    local produceCount = math.floor((outputRatio + remainder) / ratioBase)
    local theoreticalCount = math.floor((theoreticalRatio + remainder) / ratioBase)
    local capacity = self:GetFreeCapacity(groupId, workInfo.ProductType, workInfo.ProductId)
    local isFull = produceCount >= capacity
    local isLack = not isFull and currentRounds + extraRounds + baseLimit <= timeRounds
    return math.min(produceCount, capacity), isFull, isLack, theoreticalCount
end

--- 前置产物最多还能撑几轮，没有前置消耗（备菜台）时返回nil表示不限制
---@param workInfo XSkyTowerWorkPosInfoProtocol
function XSkyTowerControl:GetSpeedUpProductLimit(floorId, index, workInfo)
    local WorkType = XMVCA.XSkyTower.WorkType
    if workInfo.WorkType == WorkType.Sale then
        local maxCount = self:GetMaxSaleCount(floorId, index)
        if maxCount <= 0 then
            return 0
        end
        local groupId = self:_GetGroupId(floorId)
        local stock = self:GetStorageProductCount(groupId, XMVCA.XSkyTower.ProductType.Food, workInfo.ProductId)
        local reservedRounds = self:GetCurrentSaleCount(floorId, index) > 0 and 1 or 0
        return self:GetSaleMaterialRounds(maxCount, stock, reservedRounds)
    end
    if workInfo.WorkType ~= WorkType.Food then
        return nil
    end
    local groupId = self:_GetGroupId(floorId)
    --本轮材料在开工时就预扣了，那一份不占库存
    local consumed = self:IsConsume(floorId, index) and 1 or 0
    local consumes = self:GetFoodConsumes(workInfo.ProductId)
    if XTool.IsTableEmpty(consumes) then
        --没有配方需求，只受时间限制
        return nil
    end
    local limit
    for _, consume in ipairs(consumes) do
        if consume.Count > 0 then
            local stock = self:GetStorageProductCount(groupId, consume.ProductType, consume.Id)
            local canMake = math.floor(stock / consume.Count)
            limit = limit and math.min(limit, canMake) or canMake
        end
    end
    return limit and limit + consumed or nil
end
--endregion

--region 事件加速提示
function XSkyTowerControl:AddAccelerateHintEvents()
    self:InvalidateAccelerateHints()
    for _, eventId in ipairs(AccelerateHintEvents) do
        XEventManager.AddEventListener(eventId, self.InvalidateAccelerateHints, self)
    end
end

function XSkyTowerControl:RemoveAccelerateHintEvents()
    for _, eventId in ipairs(AccelerateHintEvents) do
        XEventManager.RemoveEventListener(eventId, self.InvalidateAccelerateHints, self)
    end
    self._PerformAccelerateHints = nil
    self._PerformAccelerateHintsDirty = nil
    self._PerformAccelerateHintTime = nil
    self._PerformAccelerateHintBuffers = nil
    self._PerformAccelerateHintBufferIndex = nil
end

function XSkyTowerControl:InvalidateAccelerateHints()
    self._PerformAccelerateHintsDirty = true
end

---本次同步计算独占的临时表，按上次用量复用；不能交给外部持有
function XSkyTowerControl:_AcquireAccelerateHintBuffer()
    local index = self._PerformAccelerateHintBufferIndex + 1
    self._PerformAccelerateHintBufferIndex = index
    local buffer = self._PerformAccelerateHintBuffers[index]
    if not buffer then
        buffer = {}
        self._PerformAccelerateHintBuffers[index] = buffer
    end
    return buffer
end

---工位需不需要显示图标
function XSkyTowerControl:IsPerformAccelerateHint(floorId, index)
    local now = XTime.GetServerNowTimestamp()
    if not self._PerformAccelerateHints or self._PerformAccelerateHintsDirty or self._PerformAccelerateHintTime ~= now then
        self:_BuildPerformAccelerateHints()
        self._PerformAccelerateHintsDirty = false
        self._PerformAccelerateHintTime = now
    end
    return self._PerformAccelerateHints[self:MakeWorkPosKey(floorId, index)] == true
end

--同产品的累计任务可共享一次产出/售卖进度，取最大剩余量，不重复相加
---获取事件缺少的产品数量
function XSkyTowerControl:_GetPerformAccelerateNeeds()
    local needs = self:_AcquireAccelerateHintBuffer()
    local TaskType = XMVCA.XSkyTower.PerformTaskType
    for _, info in pairs(self:GetPerformInfos()) do
        local performId = info.PerformId
        -- 已解锁但尚未观看的演出也计入加速需求
        if not self:IsOnGoing(performId) or not self:CheckPerformInTime(performId) then
            goto continue
        end
        local groupId = self:GetFloorGroupIdByFloorId(self:GetFloorId(performId))
        if not XTool.IsNumberValid(groupId) then
            goto continue
        end
        for _, taskId in ipairs(self:GetPerformTaskIds(performId)) do
            local data = self._TaskDataDict and self._TaskDataDict[taskId]
            if data and not data.IsAchieved
                and (data.TaskType == TaskType.Production or data.TaskType == TaskType.SellOut or data.TaskType == TaskType.Ingredient) then
                local remaining = math.max(0, data.Result - data.Schedule)
                local productId = data.Params[1]
                if remaining > 0 and XTool.IsNumberValid(productId) then
                    local group = needs[groupId] or self:_AcquireAccelerateHintBuffer()
                    needs[groupId] = group
                    local products = group[data.TaskType] or self:_AcquireAccelerateHintBuffer()
                    group[data.TaskType] = products
                    products[productId] = math.max(products[productId] or 0, remaining)
                end
            end
        end
        :: continue ::
    end
    return needs
end

--只扫描一次已安排且未主动停工的工位；优先正在生产的工位，同状态按单位时间产量比较
---获取每种产品用于加速提示的工位
function XSkyTowerControl:_GetAccelerateHintWork(neededGroups)
    local groups = self:_AcquireAccelerateHintBuffer()
    local WorkType = XMVCA.XSkyTower.WorkType
    local ratioBase = XMVCA.XSkyTower.TenThousandRate
    local maxFloorId = self:GetMaxFloorId()
    for key, workPos in pairs(self._Model:GetAllWorkPosInfos() or table.empty) do
        local floorId, index = self:ParseWorkPosKey(key)
        local groupId = self:GetFloorGroupIdByFloorId(floorId)
        local workType = workPos.WorkType
        if floorId <= 0 or floorId > maxFloorId or not neededGroups[groupId]
            or (workType ~= WorkType.Ingredient and workType ~= WorkType.Food and workType ~= WorkType.Sale)
            or not self:IsRunning(floorId, index) then
            goto continue
        end
        local cycle = self:GetProduceSingleTime(floorId, index)
        if cycle <= 0 then
            goto continue
        end
        local group = groups[groupId] or self:_AcquireAccelerateHintBuffer()
        groups[groupId] = group
        local products = group[workType] or self:_AcquireAccelerateHintBuffer()
        group[workType] = products
        -- 提示沿必需配方预算，只使用普通产量；可选增产不变成前置材料要求。
        local outputRatio = workType == WorkType.Sale and ratioBase or math.floor(self:GetBaseOutputCount(floorId, index) * ratioBase + 0.5)
        local speed = outputRatio / cycle
        local work
        if workType == WorkType.Sale then
            local list = products[workPos.ProductId] or self:_AcquireAccelerateHintBuffer()
            products[workPos.ProductId] = list
            work = self:_AcquireAccelerateHintBuffer()
            list[#list + 1] = work
        else
            --优先正在生产的工位；状态相同时，优先单位时间产量更高的；速度相同时，优先楼层编号更小的；同楼层则优先工位编号更小的
            local isWorking = self:IsWorking(floorId, index)
            local best = products[workPos.ProductId]
            if best then
                local isBetter
                if isWorking ~= best.IsWorking then
                    isBetter = isWorking
                elseif speed ~= best.Speed then
                    isBetter = speed > best.Speed
                elseif floorId ~= best.FloorId then
                    isBetter = floorId < best.FloorId
                else
                    isBetter = index < best.Index
                end
                if not isBetter then
                    goto continue
                end
            end
            -- 缺料工位不能挤掉已预扣原料的生产工位；全部暂停时仍保留最快工位供配方追溯
            work = best or self:_AcquireAccelerateHintBuffer()
            products[workPos.ProductId] = work
            work.IsWorking = isWorking
        end
        work.FloorId, work.Index, work.Key, work.WorkPos = floorId, index, key, workPos
        work.OutputRatio, work.Speed = outputRatio, speed
        :: continue ::
    end
    return groups
end

---同一条配方的多个分支共用库存预算，避免重复使用同一份材料；不修改真实库存
function XSkyTowerControl:_TakeAccelerateHintStock(context, productType, productId, count)
    local products = context.Stock[productType] or self:_AcquireAccelerateHintBuffer()
    context.Stock[productType] = products
    local stock = products[productId]
    if stock == nil then
        stock = self:GetStorageProductCount(context.GroupId, productType, productId)
    end
    local used = math.min(stock, count)
    products[productId] = stock - used
    return count - used
end

--只沿不足的材料向下找，直到可制作的中间产品或无需原料的采集工位
---成品或材料不够，继续往配方下层找
function XSkyTowerControl:_FindAccelerateProductionHint(context, workType, productId, count, hints)
    if count <= 0 then
        return
    end
    local WorkType = XMVCA.XSkyTower.WorkType
    local products = context.Work[workType]
    local work = products and products[productId]
    if workType == WorkType.Ingredient then
        if work then
            hints[work.Key] = true
        end
        return
    end
    -- 配方异常成环时终止当前分支，不能无限展开
    if context.Visiting[productId] then
        return
    end
    context.Visiting[productId] = true
    local rounds = count
    if work then
        local remainder = work.WorkPos.ProduceRemainder or 0
        local reservedExtraRatio = work.WorkPos.ReservedExtraProduceRatio or 0
        rounds = math.max(0, math.ceil((count * XMVCA.XSkyTower.TenThousandRate - remainder - reservedExtraRatio) / work.OutputRatio))
    end
    local inputWork = context.InputWork
    inputWork.ProductId = productId
    local inputs = self:GetLocalProductionInputs(inputWork)
    -- 只记录每种输入的缺口数量，直接复用缓存配方条目，不再逐项创建缺料记录
    local missingCounts = self:_AcquireAccelerateHintBuffer()
    local hasShortage = false
    for i, input in ipairs(inputs) do
        local required = rounds * input.Count
        -- 当前轮已预扣的材料不在仓库里，不能重复要求备料
        if work then
            if self:IsConsume(work.FloorId, work.Index) then
                -- ReservedInputs还可能含同类型同Id的额外材料，不能拿那部分抵扣下一轮基础需求。
                required = required - input.Count
            end
        end
        local missing = self:_TakeAccelerateHintStock(context, input.ProductType, input.ProductId, math.max(0, required))
        if missing > 0 then
            missingCounts[i] = missing
            hasShortage = true
        end
    end
    if not hasShortage then
        if work then
            hints[work.Key] = true
        end
    else
        for i, input in ipairs(inputs) do
            local missing = missingCounts[i]
            if missing then
                self:_FindAccelerateProductionHint(context, self:_GetWorkTypeByProductType(input.ProductType), input.ProductId, missing, hints)
            end
        end
    end
    context.Visiting[productId] = nil
end

function XSkyTowerControl:_BuildPerformAccelerateHints()
    local hints = self._PerformAccelerateHints
    if not hints then
        hints = {}
        self._PerformAccelerateHints = hints
    end
    self:ClearAccelerateHintTable(hints)
    local buffers = self._PerformAccelerateHintBuffers
    if not buffers then
        buffers = {}
        self._PerformAccelerateHintBuffers = buffers
    end
    -- 清理所有上次引用（含本轮用不到的工位），保留表容量供后续重算使用
    for _, buffer in ipairs(buffers) do
        self:ClearAccelerateHintTable(buffer)
    end
    self._PerformAccelerateHintBufferIndex = 0
    local needs = self:_GetPerformAccelerateNeeds()
    if XTool.IsTableEmpty(needs) then
        return hints
    end
    local groups = self:_GetAccelerateHintWork(needs)
    local WorkType = XMVCA.XSkyTower.WorkType
    for groupId, taskNeeds in pairs(needs) do
        local group = groups[groupId] or table.empty
        for taskType, products in pairs(taskNeeds) do
            for productId, count in pairs(products) do
                local context = self:_AcquireAccelerateHintBuffer()
                context.GroupId, context.Work = groupId, group
                context.Stock = self:_AcquireAccelerateHintBuffer()
                context.Visiting = self:_AcquireAccelerateHintBuffer()
                context.InputWork = self:_AcquireAccelerateHintBuffer()
                context.InputWork.WorkType = WorkType.Food
                if taskType == XMVCA.XSkyTower.PerformTaskType.SellOut then
                    local saleWorks = group[WorkType.Sale] and group[WorkType.Sale][productId] or table.empty
                    -- 售卖当前轮预扣的成品也能完成剩余任务，避免库存为0时误推荐制作
                    for _, work in ipairs(saleWorks) do
                        for _, reserved in ipairs(self:GetReservedInputs(work.FloorId, work.Index)) do
                            if reserved.ProductType == XMVCA.XSkyTower.ProductType.Food and reserved.ProductId == productId then
                                count = math.max(0, count - reserved.Count)
                            end
                        end
                    end
                    count = self:_TakeAccelerateHintStock(context, XMVCA.XSkyTower.ProductType.Food, productId, count)
                    if count <= 0 then
                        for _, work in ipairs(saleWorks) do
                            hints[work.Key] = true
                        end
                    end
                end
                -- 采集、制作任务累计新增产量，已有库存不能抵扣；售卖只补齐成品缺口
                local workType = taskType == XMVCA.XSkyTower.PerformTaskType.Ingredient
                    and WorkType.Ingredient or WorkType.Food
                self:_FindAccelerateProductionHint(context, workType, productId, count, hints)
            end
        end
    end
    return hints
end
--endregion

return XSkyTowerControl
