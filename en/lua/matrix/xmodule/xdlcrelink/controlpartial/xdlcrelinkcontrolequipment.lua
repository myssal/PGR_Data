---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 装备数据查询

---@return XDlcRelinkEquipData[]
function XDlcRelinkControl:GetEquipsDataList()
    return self._Model:GetEquipsDataList()
end

---@return XDlcRelinkEquipData
function XDlcRelinkControl:GetEquipDataByUid(equipUid)
    return self._Model:GetEquipsDataByUid(equipUid)
end

--- 获取所有的装备Uid列表
function XDlcRelinkControl:GetAllEquipUids()
    local equipsDataList = self:GetEquipsDataList()
    if XTool.IsTableEmpty(equipsDataList) then
        return {}
    end

    local equipUids = {}
    for _, equipData in pairs(equipsDataList) do
        table.insert(equipUids, equipData.Uid)
    end
    return equipUids
end

--endregion

--region 装备排序与过滤

--- 装备排序方法
--- 优先级分桶（PriorityRank 越小越靠前），桶内再按 品质/类型/战力/Uid 排序：
--- · 装备界面(ChangeEquipment)：当前角色穿戴 > 锁定 > 未穿戴 > 其它角色穿戴
--- · 分解界面(Decompose)：弃置置顶 > 普通 > 锁定/已穿戴置底
--- · 其它界面：未穿戴 > 已穿戴
---@param entries { Uid:number, Type:number, Quality:number, Ability:number, WearerId:number, IsLocked:boolean, IsDiscarded:boolean } 装备列表
---@param uiType string 界面类型
---@param characterId number 当前角色Id
function XDlcRelinkControl:SortEquipEntriesUnified(entries, uiType, characterId)
    if XTool.IsTableEmpty(entries) or #entries <= 1 then
        return
    end

    local isReverse = uiType and uiType == self.EquipUiType.Decompose -- 分解界面桶内排序取反

    -- 设置优先级分桶
    for i = 1, #entries do
        entries[i].PriorityRank = self:GetEquipSortPriorityRank(entries[i], uiType, characterId)
    end

    -- 排序
    table.sort(entries, function(a, b)
        -- 1. 优先级分桶
        if a.PriorityRank ~= b.PriorityRank then
            return a.PriorityRank < b.PriorityRank
        end
        -- 2. 品质降序
        if a.Quality ~= b.Quality then
            if isReverse then
                return a.Quality < b.Quality
            else
                return a.Quality > b.Quality
            end
        end
        -- 3. 装备类型(Type)升序
        if a.Type ~= b.Type then
            if isReverse then
                return a.Type > b.Type
            else
                return a.Type < b.Type
            end
        end
        -- 4. 战力降序
        if a.Ability ~= b.Ability then
            if isReverse then
                return a.Ability < b.Ability
            else
                return a.Ability > b.Ability
            end
        end
        -- 5. Uid升序/降序
        if isReverse then
            return a.Uid > b.Uid
        else
            return a.Uid < b.Uid
        end
    end)
end

--- 计算装备排序优先级分桶（越小越靠前）
---@param entry { WearerId:number, IsLocked:boolean, IsDiscarded:boolean }
---@param uiType string 界面类型
---@param characterId number 当前角色Id
function XDlcRelinkControl:GetEquipSortPriorityRank(entry, uiType, characterId)
    local wearer = entry.WearerId or 0
    local hasWearer = XTool.IsNumberValid(wearer)

    if uiType == self.EquipUiType.ChangeEquipment then
        -- 装备更换界面：当前角色穿戴(0) > 锁定(1) > 未穿戴普通(2) > 其它角色穿戴(3)
        if hasWearer and XTool.IsNumberValid(characterId) and wearer == characterId then
            return 0
        end
        if entry.IsLocked then
            return 1
        end
        if hasWearer then
            return 3
        end
        return 2
    elseif uiType == self.EquipUiType.Decompose then
        -- 分解界面：弃置置顶(0) > 普通(1) > 锁定/已穿戴置底(2)
        if entry.IsDiscarded then
            return 0
        end
        if entry.IsLocked or hasWearer then
            return 2
        end
        return 1
    else
        -- 其它界面：未穿戴置顶(0) > 已穿戴置底(1)
        return hasWearer and 1 or 0
    end
end

--endregion

--region 装备筛选

--- 检查装备是否匹配筛选条件
---@param equipData XDlcRelinkEquipData 装备数据
---@param filter XDlcRelinkEquipFilterCache 外部传入的筛选缓存
function XDlcRelinkControl:CheckEquipMatchFilter(equipData, filter)
    if not filter then
        return true
    end

    -- 改造类型
    if XTool.IsNumberValid(filter.ReformedType) and filter.ReformedType ~= self._Model:GetEquipReformedFlag(equipData) then
        return false
    end
    local templateId = equipData.TemplateId
    -- 装备品质
    if XTool.IsNumberValid(filter.EquipQuality) and filter.EquipQuality ~= self:GetEquipQuality(templateId) then
        return false
    end
    -- 装备弃置状态
    if XTool.IsNumberValid(filter.EquipDiscard) and filter.EquipDiscard ~= self._Model:GetEquipDiscardedFlag(equipData) then
        return false
    end
    -- 词条Id包含筛选（主属性命中即通过）
    if not XTool.IsTableEmpty(filter.FactorIds) then
        local isSet = {}
        for _, id in pairs(filter.FactorIds) do
            isSet[id] = true
        end

        local hit = false
        local mainFactors = equipData.MainFactors
        for _, factor in pairs(mainFactors) do
            if isSet[factor.FactorId] then
                hit = true
                break
            end
        end
        if not hit then
            return false
        end
    end
    return true
end

--- 检查筛选缓存是否处于生效（筛选中）状态
---@param filter XDlcRelinkEquipFilterCache 筛选缓存
function XDlcRelinkControl:CheckEquipFilterActive(filter)
    if XTool.IsTableEmpty(filter) then
        return false
    end
    return XTool.IsNumberValid(filter.ReformedType)
        or XTool.IsNumberValid(filter.EquipQuality)
        or XTool.IsNumberValid(filter.EquipDiscard)
        or not XTool.IsTableEmpty(filter.FactorIds)
end

--- 获取指定部位类型下全部装备的可筛选主词条Id（用于筛选弹窗的可选项）
---@param tagType number 标签类型（部位/全部）
---@param uiType number 界面类型
---@param characterId number 角色Id（可空）
function XDlcRelinkControl:GetEquipFilterFactorIds(tagType, uiType, characterId)
    local equipUidList = self:GetEquipUidListByTagType(tagType, uiType, nil, characterId)
    return self:GetEquipMainFactorIds(equipUidList)
end

--endregion

--region 装备槽位与穿戴查询

--- 根据标签类型获取装备Uid列表
---@param tagType number 标签类型
---@param uiType number 界面类型
---@param filter XDlcRelinkEquipFilterCache 筛选缓存
---@param characterId number 角色Id
---@return table<number> 装备Uid列表
function XDlcRelinkControl:GetEquipUidListByTagType(tagType, uiType, filter, characterId)
    local equipDataList = self:GetEquipsDataList()
    if XTool.IsTableEmpty(equipDataList) then
        return {}
    end

    local entries = {}
    for _, equipData in pairs(equipDataList) do
        local templateId = equipData.TemplateId
        local equipType = self:GetEquipType(templateId)

        -- 标签类型过滤：All 不限部位，否则按装备类型匹配槽位
        local isMatchTag = tagType == self.EquipSlotType.All or tagType == equipType
        if isMatchTag and self:CheckEquipMatchFilter(equipData, filter) then
            local equipUid = equipData.Uid
            local quality = self:GetEquipQuality(templateId)
            local ability = equipData.EquipAbility
            local wearerId = self:GetEquipWearCharacterId(equipUid)
            local isLocked = self:GetEquipIsLockedByEquipUid(equipUid)
            local isDiscarded = self:GetEquipIsDiscardedByEquipUid(equipUid)
            table.insert(entries, { Uid = equipUid, Type = equipType, Quality = quality, Ability = ability, WearerId = wearerId, IsLocked = isLocked, IsDiscarded = isDiscarded, })
        end
    end

    -- 排序
    self:SortEquipEntriesUnified(entries, uiType, characterId)

    -- 提取Uid列表
    local equipUids = {}
    for i = 1, #entries do
        equipUids[i] = entries[i].Uid
    end
    return equipUids
end

--- 获取角色所穿戴的装备Uid，未穿戴返回0
---@param characterId number 角色Id
---@param slotIndex number 装备栏位索引
---@return number 装备Uid
function XDlcRelinkControl:GetEquipUidByCharacterId(characterId, slotIndex)
    return self._Model:GetEquipUidByCharacterIdAndSlot(characterId, slotIndex)
end

--- 获取装备所穿戴的角色Id，未穿戴返回0
function XDlcRelinkControl:GetEquipWearCharacterId(equipUid)
    return self._Model:GetEquipWearCharacterIdByEquipUid(equipUid)
end

--- 获取装备所穿戴的栏位索引
function XDlcRelinkControl:GetEquipWearSlotIndex(characterId, equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipWearSlotIndexByEquipUid(characterId, equipUid)
end

--- 获取角色身上装备的总战力
function XDlcRelinkControl:GetEquipTotalAbilityByCharacterId(characterId)
    local equipDict = self:GetWearEquipUidsByCharacterId(characterId)
    if XTool.IsTableEmpty(equipDict) then
        return 0
    end

    local totalEquipAbility = 0
    for _, equipUid in pairs(equipDict) do
        totalEquipAbility = totalEquipAbility + self:GetEquipAbilityByUid(equipUid)
    end
    return totalEquipAbility
end

--- 获取装备配置Id
function XDlcRelinkControl:GetEquipTemplateIdByEquipUid(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipTemplateIdByEquipUid(equipUid)
end

--- 获取装备是否锁定
function XDlcRelinkControl:GetEquipIsLockedByEquipUid(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipIsLockedByEquipUid(equipUid)
end

--- 获取装备是否弃置
function XDlcRelinkControl:GetEquipIsDiscardedByEquipUid(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipIsDiscardedByEquipUid(equipUid)
end

--- 获取装备副词条总数量
function XDlcRelinkControl:GetEquipDeputyAttributeTotalCount(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipDeputyAttributeTotalCount(equipUid)
end

--- 获取装备所有主属性
---@param equipUid number 装备Uid
---@return XDlcRelinkEquipAttribute[]
function XDlcRelinkControl:GetEquipAllMainFactorByUid(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipAllMainFactorByEquipUid(equipUid)
end

--- 获取装备所有副属性
---@param equipUid number 装备Uid
---@return XDlcRelinkEquipAttributeSlot[]
function XDlcRelinkControl:GetEquipAllDeputyFactorByUid(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipAllDeputyFactorByEquipUid(equipUid)
end

--- 获取装备副属性
---@param equipUid number 装备Uid
---@param slotIndex number 副属性槽位索引，从1开始
---@return XDlcRelinkEquipAttributeSlot
function XDlcRelinkControl:GetEquipDeputyFactorByUid(equipUid, slotIndex, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipDeputyFactorByEquipUid(equipUid, slotIndex)
end

--- 获取装备战力
function XDlcRelinkControl:GetEquipAbilityByUid(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipAbilityByEquipUid(equipUid)
end

--- 获取装备最大战力
function XDlcRelinkControl:GetEquipMaxAbilityByUid(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipMaxAbilityByEquipUid(equipUid)
end

---@param attribute XDlcRelinkEquipAttribute
function XDlcRelinkControl:GetAttributeAbilityInternal(attribute, index)
    local factorAbilityList = self:GetEquipFactorAbility(attribute.EquipTemplate)
    if XTool.IsTableEmpty(factorAbilityList) then
        return 0
    end

    -- 未指定有效索引时，战力与最高等级使用同一个配置索引
    if not XTool.IsNumberValid(index) then
        local _, maxLevelIndex = self:GetEquipMaxMainFactorLevel(attribute.EquipTemplate)
        index = maxLevelIndex
    end
    return factorAbilityList[index] or 0
end

--- 获取装备模板主特性的最高等级及对应配置索引，不依赖配置排列顺序
---@param templateId number
---@return number level 最高等级，无配置时为0
---@return number index 对应配置索引，无配置时为0
function XDlcRelinkControl:GetEquipMaxMainFactorLevel(templateId)
    if not XTool.IsNumberValid(templateId) then
        return 0, 0
    end
    local factorLevelList = self:GetEquipMainFactorLevel(templateId)
    if XTool.IsTableEmpty(factorLevelList) then
        return 0, 0
    end

    local maxLevel = factorLevelList[1]
    local maxIndex = 1
    for index = 2, #factorLevelList do
        local level = factorLevelList[index]
        if level > maxLevel then
            maxLevel = level
            maxIndex = index
        end
    end
    return maxLevel, maxIndex
end

---@param attribute XDlcRelinkEquipAttribute
function XDlcRelinkControl:GetAttributeLevelInternal(attribute, index)
    -- 显式索引保留原读取语义，未指定时取真实最高等级
    if not XTool.IsNumberValid(index) then
        local maxLevel = self:GetEquipMaxMainFactorLevel(attribute.EquipTemplate)
        return maxLevel
    end
    local factorLevelList = self:GetEquipMainFactorLevel(attribute.EquipTemplate)
    if XTool.IsTableEmpty(factorLevelList) then
        return 0
    end
    return factorLevelList[index] or 0
end

--endregion

--region 装备查询与校验

--- 获取装备主属性Id列表
---@param equipUidList table<number> 装备Uid列表
---@return table<number> 主属性Id列表
function XDlcRelinkControl:GetEquipMainFactorIds(equipUidList)
    if XTool.IsTableEmpty(equipUidList) then
        return {}
    end

    local factorIdSet = {}
    for _, equipUid in pairs(equipUidList) do
        local equipData = self:GetEquipDataByUid(equipUid)
        if equipData then
            for _, attribute in pairs(equipData.MainFactors) do
                factorIdSet[attribute.FactorId] = true
            end
        end
    end

    local factorIds = {}
    for factorId in pairs(factorIdSet) do
        table.insert(factorIds, factorId)
    end
    table.sort(factorIds)
    return factorIds
end

--- 获取装备背包当前数量和最大数量
function XDlcRelinkControl:GetEquipBagCurCountAndMaxCount()
    local curCount = self._Model:GetEquipsDataCount()
    local maxCount = self:GetEquipBgMaxNum()
    return curCount, maxCount
end

--- 获取装备的副属性槽位当前数量和最大数量
function XDlcRelinkControl:GetEquipDeputyFactorSlotsCurCountAndMaxCount(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetEquipDeputyFactorSlotsCurCountAndMaxCount(equipUid)
end

--- 获取装备的副属性槽位数量
function XDlcRelinkControl:GetEquipDeputyFactorSlotsCount(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return 0
    end
    return self._Model:GetEquipAttributeSlotCount(equipData)
end

--- 获取装备吸收强化的消耗道具信息
---@param equipUid number 目标装备Uid
---@param absorbEquipCount number 消耗装备数量
---@return number, number, boolean, number 所需数量, 拥有数量, 是否足够, 消耗币道具Id
function XDlcRelinkControl:GetEquipAbsorbCostInfo(equipUid, absorbEquipCount)
    local coinId = XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin
    local templateId = self:GetEquipTemplateIdByEquipUid(equipUid)
    local quality = self:GetEquipQuality(templateId)
    local needCost = self:GetAbsorbFactorConsumeCounts(quality) * absorbEquipCount
    local haveCost = XDataCenter.ItemManager.GetCount(coinId)
    return needCost, haveCost, haveCost >= needCost, coinId
end

--- 检查装备是否最大战力
function XDlcRelinkControl:CheckEquipIsMaxAbility(equipUid, isNotSelf)
    -- 如果副属性槽位未满则不满足最大战力条件
    if not self:CheckEquipDeputyFactorSlotsIsFull(equipUid, isNotSelf) then
        return false
    end
    local curAbility = self:GetEquipAbilityByUid(equipUid, isNotSelf)
    local maxAbility = self:GetEquipMaxAbilityByUid(equipUid, isNotSelf)
    return curAbility >= maxAbility
end

--- 检查装备的副属性槽位是否已满
function XDlcRelinkControl:CheckEquipDeputyFactorSlotsIsFull(equipUid, isNotSelf)
    return self:GetDataProvider(isNotSelf):CheckEquipDeputyFactorSlotsIsFull(equipUid)
end

--- 检查装备是否有副属性槽位
function XDlcRelinkControl:CheckEquipHasDeputyFactorSlot(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    return equipData and self:GetEquipDeputyFactorMaxSlotCount(equipData.TemplateId) > 0 or false
end

-- 检查是否存在可用于强化的同部位装备（除自身外的同类型装备）
---@param equipUid number 目标装备Uid
function XDlcRelinkControl:CheckHasSameTypeEquip(equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return false
    end
    local equipDataList = self:GetEquipsDataList()
    if XTool.IsTableEmpty(equipDataList) then
        return false
    end
    local templateId = self:GetEquipTemplateIdByEquipUid(equipUid)
    if not XTool.IsNumberValid(templateId) then
        return false
    end
    local equipType = self:GetEquipType(templateId)
    for _, equipData in pairs(equipDataList) do
        if equipData.Uid ~= equipUid then
            if self:GetEquipType(equipData.TemplateId) == equipType then
                return true
            end
        end
    end
    return false
end

--- 检查装备背包是否已满
function XDlcRelinkControl:CheckEquipBagIsFull()
    local curCount, maxCount = self:GetEquipBagCurCountAndMaxCount()
    return curCount >= maxCount
end

--endregion

--region 词条槽位与品质

--- 获取装备详情中双词条的品质，按副属性的显示位置索引
---@param equipUid number|nil 装备Uid
---@param maxSlotCount number 装备模板的副词条槽位上限
---@param isNotSelf boolean|nil 是否非自己角色
---@return table<number, number[]> 仅记录双词条，内层保持两条词条的原顺序
function XDlcRelinkControl:GetEquipDeputyFactorSlotDoubleFactorQualityList(equipUid, maxSlotCount, isNotSelf)
    local attributeSlots = self:GetEquipAllDeputyFactorByUid(equipUid, isNotSelf)
    if XTool.IsTableEmpty(attributeSlots) then
        return {}
    end

    local doubleFactorQualityList = {}
    local displayIndex = 0
    for slotIndex = 1, maxSlotCount do
        local slot = attributeSlots[slotIndex]
        local attributes = slot and slot.Attributes
        local attributeCount = attributes and #attributes or 0
        -- 详情面板把空槽排在末尾，单词条也占一个显示位置。
        if attributeCount > 0 then
            displayIndex = displayIndex + 1
        end
        if attributeCount == 2 then
            local factorQualityList = {}
            for _, attribute in ipairs(attributes) do
                if attribute and attribute.EquipTemplate then
                    local quality = self:GetEquipQuality(attribute.EquipTemplate)
                    if quality > 0 then
                        table.insert(factorQualityList, quality)
                    end
                end
            end
            if #factorQualityList == 2 then
                doubleFactorQualityList[displayIndex] = factorQualityList
            end
        end
    end
    return doubleFactorQualityList
end

--endregion

--region 一键装备相关

--- 一键计算装备信息列表
--- 规则：每个固定槽位(1~5)选取「未穿戴或当前角色穿戴、未弃置、且 EquipType 与槽位对应」的最优装备
--- 最优排序：品质 > 专属 > 战力；同强度优先保留当前穿戴装备
---@param characterId number 角色Id
---@return { SlotIndex:number, CurrentEquipUid:number, NewEquipUid:number }[] 装备计划列表
function XDlcRelinkControl:CalcOneKeyEquipPlan(characterId)
    local curEquipDict = self:GetWearEquipUidsByCharacterId(characterId)
    local equipDataList = self:GetEquipsDataList()

    local styleType = self:GetStyleTypeByCharacterId(characterId)
    local characterUid = self:GetCharacterConfigId(characterId, styleType)

    -- 按装备类型选出最优候选（品质 > 专属 > 战力）
    ---@type table<number, { EquipUid:number, Quality:number, IsExclusive:boolean, Ability:number }>
    local bestByType = {}
    for _, equipData in pairs(equipDataList) do
        if not equipData.IsDiscarded then
            local wearerId = self:GetEquipWearCharacterId(equipData.Uid)
            -- 未穿戴或当前角色穿戴
            if not XTool.IsNumberValid(wearerId) or wearerId == characterId then
                local equipType = self:GetEquipType(equipData.TemplateId)
                if XTool.IsNumberValid(equipType) then
                    local entry = self:BuildEquipCompareEntryFromData(equipData, characterUid)
                    local best = bestByType[equipType]
                    local isCurrentEquip = equipData.Uid == curEquipDict[equipType]
                    -- 同强度时优先保留当前穿戴装备，避免因遍历顺序发生无效替换
                    if self:IsEquipStronger(entry, best) or (isCurrentEquip and not self:IsEquipStronger(best, entry)) then
                        bestByType[equipType] = entry
                    end
                end
            end
        end
    end

    local equipInfoList = {}
    for slotIndex = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        -- 槽位索引与装备类型一一对应
        local best = bestByType[slotIndex]
        local newEquipUid = best and best.EquipUid or 0
        local currentEquipUid = curEquipDict[slotIndex] or 0
        if currentEquipUid > 0 or newEquipUid > 0 then
            table.insert(equipInfoList, {
                SlotIndex = slotIndex,
                CurrentEquipUid = currentEquipUid,
                NewEquipUid = newEquipUid,
            })
        end
    end
    return equipInfoList
end

--- 检查一键装备计划是否有实际变化
---@param equipInfoList table[] 装备计划列表
---@return boolean, boolean hasReplace, hasAnyChange
function XDlcRelinkControl:CheckOneKeyEquipPlanChanged(equipInfoList)
    local hasReplace = false
    local hasAnyChange = false
    for _, info in pairs(equipInfoList) do
        local newValid = XTool.IsNumberValid(info.NewEquipUid)
        local curValid = XTool.IsNumberValid(info.CurrentEquipUid)
        if newValid and curValid and info.NewEquipUid ~= info.CurrentEquipUid then
            hasReplace = true
            hasAnyChange = true
            break
        elseif newValid and not curValid then
            -- 空槽位填充新装备
            hasAnyChange = true
        end
    end
    return hasReplace, hasAnyChange
end

--- 装备强弱比较：品质 > 专属 > 战力；同强度不视为更强
---@param a { EquipUid:number, Quality:number, IsExclusive:boolean, Ability:number }
---@param b { EquipUid:number, Quality:number, IsExclusive:boolean, Ability:number }|nil
---@return boolean a 是否强于 b
function XDlcRelinkControl:IsEquipStronger(a, b)
    if not b then
        return true
    end
    if a.Quality ~= b.Quality then
        return a.Quality > b.Quality
    end
    if a.IsExclusive ~= b.IsExclusive then
        return a.IsExclusive
    end
    if a.Ability ~= b.Ability then
        return a.Ability > b.Ability
    end
    return false
end

--- 从装备数据构建强弱比较项
---@param equipData XDlcRelinkEquipData
---@param characterUid number 当前角色配置Id（判专属）
---@return { EquipUid:number, Quality:number, IsExclusive:boolean, Ability:number }
function XDlcRelinkControl:BuildEquipCompareEntryFromData(equipData, characterUid)
    return {
        EquipUid = equipData.Uid,
        Quality = self:GetEquipQuality(equipData.TemplateId),
        Ability = equipData.EquipAbility,
        IsExclusive = characterUid == self:GetEquipCharacterUid(equipData.TemplateId),
    }
end

--- 按Uid构建强弱比较项，无效或数据缺失返回nil
---@param equipUid number
---@param characterUid number 当前角色配置Id（判专属）
---@return { EquipUid:number, Quality:number, IsExclusive:boolean, Ability:number }|nil
function XDlcRelinkControl:BuildEquipCompareEntry(equipUid, characterUid)
    if not XTool.IsNumberValid(equipUid) then
        return nil
    end
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return nil
    end
    return self:BuildEquipCompareEntryFromData(equipData, characterUid)
end

--- 装备槽红点：1.空槽有可穿戴装备；2.非空槽有未查看且更强的可替换装备
--- 候选：未穿戴、未弃置、类型对应；强弱按 品质 > 专属 > 战力
function XDlcRelinkControl:CheckEquipSlotHasStrongerUnviewed(characterId, slotIndex)
    local styleType = self:GetStyleTypeByCharacterId(characterId)
    local characterUid = self:GetCharacterConfigId(characterId, styleType)

    -- 当前穿戴装备作为比较基准（空槽位为nil）
    local currentEquipUid = self:GetEquipUidByCharacterId(characterId, slotIndex)
    local isEmptySlot = not XTool.IsNumberValid(currentEquipUid)
    local currentEntry = self:BuildEquipCompareEntry(currentEquipUid, characterUid)

    local equipDataList = self:GetEquipsDataList()
    if XTool.IsTableEmpty(equipDataList) then
        return false
    end

    for _, equipData in pairs(equipDataList) do
        if not equipData.IsDiscarded and self:GetEquipType(equipData.TemplateId) == slotIndex then
            local uid = equipData.Uid
            local wearerId = self:GetEquipWearCharacterId(uid)
            -- 空槽可穿戴提示不受查看状态影响；替换提示仅保留未查看装备
            if not XTool.IsNumberValid(wearerId) and (isEmptySlot or not self:CheckEquipViewed(uid)) then
                local entry = self:BuildEquipCompareEntryFromData(equipData, characterUid)
                if self:IsEquipStronger(entry, currentEntry) then
                    return true
                end
            end
        end
    end
    return false
end

--endregion

--region 装备掉落相关

function XDlcRelinkControl:GetEquipsMarkSettingDataList()
    return self._Model:GetEquipsMarkSettingDataList()
end

--- 检查弃置与锁定之间是否存在冲突
--- 冲突判定：所有双方都有选择的维度必须同时存在交集才算冲突
---@param settingData table<number, XDlcRelinkEquipMarkSettingData>
function XDlcRelinkControl:HasEquipsMarkSettingDataConflict(settingData)
    local lockData = settingData[XEnumConst.DlcRelink.EquipRuleType.Lock] or { EquipTypes = 0, QualityTypes = 0, FactorIds = {} }
    local discardData = settingData[XEnumConst.DlcRelink.EquipRuleType.Discard] or { EquipTypes = 0, QualityTypes = 0, FactorIds = {} }

    local hasAnyDimension = false -- 是否至少有一个维度双方都有选择

    -- 装备类型维度：双方都有选择时才比较
    if lockData.EquipTypes ~= 0 and discardData.EquipTypes ~= 0 then
        hasAnyDimension = true
        if (lockData.EquipTypes & discardData.EquipTypes) == 0 then
            return false -- 该维度无交集，整体不冲突
        end
    end

    -- 装备品质维度：双方都有选择时才比较
    if lockData.QualityTypes ~= 0 and discardData.QualityTypes ~= 0 then
        hasAnyDimension = true
        if (lockData.QualityTypes & discardData.QualityTypes) == 0 then
            return false -- 该维度无交集，整体不冲突
        end
    end

    -- 装备特性维度：双方都有选择时才比较
    if #lockData.FactorIds > 0 and #discardData.FactorIds > 0 then
        hasAnyDimension = true
        local lockSet = {}
        for _, id in ipairs(lockData.FactorIds) do
            lockSet[id] = true
        end
        local hasIntersection = false
        for _, id in ipairs(discardData.FactorIds) do
            if lockSet[id] then
                hasIntersection = true
                break
            end
        end
        if not hasIntersection then
            return false -- 该维度无交集，整体不冲突
        end
    end

    -- 所有双方都有选择的维度均存在交集，且至少有一个这样的维度
    return hasAnyDimension
end


--endregion

--region 合成相关

--- 根据物品id和数量计算可合成的最大次数
---@param composeId number 合成库Id
---@param equipType number 装备类型（>0 时叠加部位额外消耗），可空
---@param factorId number 词条Id（>0 时叠加词条额外消耗），可空
function XDlcRelinkControl:CalculateComposeMaxCount(composeId, equipType, factorId)
    -- 汇总消耗：基础消耗 + 指定部位的额外消耗 + 指定词条的额外消耗
    local needMap = self:GetComposeTotalConsumeMap(composeId, equipType, factorId)
    if XTool.IsTableEmpty(needMap) then
        return 0
    end

    -- 因物品id是列表，所以需要计算每个物品可合成的次数，取最小值为最终可合成次数
    local minCount
    for itemId, count in pairs(needMap) do
        if not XTool.IsNumberValid(itemId) or not XTool.IsNumberValid(count) then
            return 0
        end
        local haveCount = XGoodsCommonManager.GetGoodsCurrentCount(itemId)
        local curCount = math.floor(haveCount / count)
        if minCount == nil or curCount < minCount then
            minCount = curCount
        end
    end
    return minCount or 0
end

--- 汇总单次合成的消耗（itemId -> Count）：基础消耗 + 指定部位额外消耗 + 指定词条额外消耗
---@param composeId number 合成库Id
---@param equipType number 装备类型（>0 叠加部位额外消耗），可空
---@param factorId number 词条Id（>0 叠加词条额外消耗），可空
---@return table<number, number>
function XDlcRelinkControl:GetComposeTotalConsumeMap(composeId, equipType, factorId)
    local needMap = {}
    if not XTool.IsNumberValid(composeId) then
        return needMap
    end
    -- 基础消耗
    self:_AccumulateComposeConsumeMap(needMap, self:GetComposeConsumeIds(composeId), self:GetComposeConsumeCounts(composeId))
    -- 指定部位（非随机）叠加额外消耗
    if XTool.IsNumberValid(equipType) then
        self:_AccumulateComposeConsumeMap(needMap, self:GetComposeEquipTypeConsumeIds(composeId), self:GetComposeEquipTypeConsumeCounts(composeId))
    end
    -- 指定词条额外消耗
    if XTool.IsNumberValid(factorId) then
        self:_AccumulateComposeConsumeMap(needMap, self:GetComposeTargetingConsumeIds(composeId), self:GetComposeTargetingConsumeCounts(composeId))
    end
    return needMap
end

--- 累加一组物品Id和数量，合并同一物品的多项消耗
---@param needMap table<number, number>
---@param itemIds number[]
---@param itemCounts number[]
function XDlcRelinkControl:_AccumulateComposeConsumeMap(needMap, itemIds, itemCounts)
    for index = 1, #itemIds do
        local itemId = itemIds[index]
        local count = itemCounts[index]
        if XTool.IsNumberValid(itemId) and XTool.IsNumberValid(count) then
            needMap[itemId] = (needMap[itemId] or 0) + count
        end
    end
end

--endregion

--region 分解相关
--- 获取分解奖励物品列表
---@param equipUidList table<number> 装备Uid列表
---@return XRewardGoods[] 奖励物品列表
function XDlcRelinkControl:GetBreakRewardGoods(equipUidList)
    if XTool.IsTableEmpty(equipUidList) then
        return {}
    end

    local rewardMap = {}
    local equipUidSet = {}
    for _, equipUid in pairs(equipUidList) do
        -- 先对装备Uid去重，同一装备的本体和副槽只计算一次。
        if not equipUidSet[equipUid] then
            equipUidSet[equipUid] = true
            local equipTemplateId = self:GetEquipTemplateIdByEquipUid(equipUid)
            local breakId = self:GetEquipBreakId(equipTemplateId)
            if not self:_AccumulateBreakRewardGoods(rewardMap, breakId, false) then
                return {}
            end

            local attributeSlots = self:GetEquipAllDeputyFactorByUid(equipUid)
            for _, slot in pairs(attributeSlots) do
                -- 同槽的词条来源装备相同，按每个非空槽计算一次奖励。
                local attribute = slot.Attributes[1]
                if attribute then
                    local sourceBreakId = self:GetEquipBreakId(attribute.EquipTemplate)
                    if not self:_AccumulateBreakRewardGoods(rewardMap, sourceBreakId, true) then
                        return {}
                    end
                end
            end
        end
    end

    local rewardGoods = {}
    for itemId, count in pairs(rewardMap) do
        if XTool.IsNumberValid(itemId) and count > 0 then
            table.insert(rewardGoods, XRewardManager.CreateRewardGoods(itemId, count))
        end
    end
    return XRewardManager.MergeAndSortRewardGoodsList(rewardGoods)
end

--- 分解产出
---@param rewardMap table<number, number> 物品Id -> 数量
---@param breakId number 分解配置Id
---@param isFactor boolean 是否为副槽产出
---@return boolean 配置是否有效
function XDlcRelinkControl:_AccumulateBreakRewardGoods(rewardMap, breakId, isFactor)
    local config = self._Model:GetBreakConfig(breakId)
    if not config then
        return false
    end

    local outputIds = config.OutputId
    local outputCounts = isFactor and config.FactorOutputCount or config.FixOutputCount
    -- 物品Id和数量按下标一一对应
    for index = 1, math.min(#outputIds, #outputCounts) do
        local outputId = outputIds[index]
        if XTool.IsNumberValid(outputId) then
            rewardMap[outputId] = (rewardMap[outputId] or 0) + outputCounts[index]
        end
    end
    return true
end
--endregion

--region 装备预设相关

function XDlcRelinkControl:GetEquipPresetSetDataList()
    return self._Model:GetEquipPresetSetDataList()
end

function XDlcRelinkControl:GetEquipPresetSetDataByIndex(index)
    return self._Model:GetEquipPresetSetDataByIndex(index)
end

--- 获取已使用的装备预设套装数量
function XDlcRelinkControl:GetUsedEquipPresetCount()
    local count = 0
    local presetSetDataList = self:GetEquipPresetSetDataList()
    for _, presetSetData in pairs(presetSetDataList) do
        for _, equipUid in pairs(presetSetData.Slot2EquipUid) do
            if XTool.IsNumberValid(equipUid) then
                count = count + 1
                break
            end
        end
    end
    return count
end

--- 获取预设装备名称
function XDlcRelinkControl:GetEquipPresetSetNameByIndex(index, isDefault)
    local presetSetData = self:GetEquipPresetSetDataByIndex(index)
    local name = presetSetData and presetSetData.Name or ""
    if string.IsNilOrEmpty(name) and isDefault then
        name = string.format(self:GetClientConfig("EquipPresetSetDefaultName"), index)
    end
    return name
end

--- 获取预设装备装备Uids
function XDlcRelinkControl:GetEquipPresetSetEquipUidsByIndex(index)
    local presetSetData = self:GetEquipPresetSetDataByIndex(index)
    if not presetSetData then
        return {}
    end
    local equipUids = {}
    for slot, equipUid in pairs(presetSetData.Slot2EquipUid) do
        if XTool.IsNumberValid(equipUid) then
            equipUids[slot] = equipUid
        end
    end
    return equipUids
end

--- 获取预设装备战力
function XDlcRelinkControl:GetEquipPresetSetAbilityByIndex(index)
    local presetSetData = self:GetEquipPresetSetDataByIndex(index)
    if not presetSetData then
        return 0
    end

    local totalAbility = 0
    for _, equipUid in pairs(presetSetData.Slot2EquipUid) do
        totalAbility = totalAbility + self:GetEquipAbilityByUid(equipUid)
    end
    return totalAbility
end

--- 获取预设装备栏位对应的装备Uid，未设置返回0
function XDlcRelinkControl:GetEquipPresetSetEquipUidByIndexAndSlot(index, slot)
    local presetSetData = self:GetEquipPresetSetDataByIndex(index)
    if not presetSetData then
        return 0
    end
    return presetSetData.Slot2EquipUid[slot] or 0
end

--- 检查预设装备里的装备是否为空
function XDlcRelinkControl:CheckEquipPresetSetIsEmpty(index)
    local presetSetData = self:GetEquipPresetSetDataByIndex(index)
    if not presetSetData then
        return true
    end
    for _, equipUid in pairs(presetSetData.Slot2EquipUid) do
        if XTool.IsNumberValid(equipUid) then
            return false
        end
    end
    return true
end

--- 检查预设装备里的装备是否被其它角色穿戴
function XDlcRelinkControl:CheckEquipPresetSetIsWornByOtherCharacter(index, characterId)
    local presetSetData = self:GetEquipPresetSetDataByIndex(index)
    if not presetSetData then
        return false
    end
    for _, equipUid in pairs(presetSetData.Slot2EquipUid) do
        local wearerId = self:GetEquipWearCharacterId(equipUid)
        if XTool.IsNumberValid(wearerId) and wearerId ~= characterId then
            return true
        end
    end
    return false
end

--- 检查装备是否已被预设装备使用
function XDlcRelinkControl:CheckEquipIsPresetByEquipUid(equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return false
    end

    local presetSetDataList = self:GetEquipPresetSetDataList()
    if XTool.IsTableEmpty(presetSetDataList) then
        return false
    end

    for _, presetSetData in pairs(presetSetDataList) do
        for _, uid in pairs(presetSetData.Slot2EquipUid) do
            if uid == equipUid then
                return true
            end
        end
    end
    return false
end

--endregion

--region 展示相关
--- 获取装备模板的主属性列表
---@param templateId number 装备模板Id
---@return XDlcRelinkEquipAttribute[]
function XDlcRelinkControl:GetEquipTemplateMainFactors(templateId)
    if not XTool.IsNumberValid(templateId) then
        return {}
    end
    local mainFactorId = self:GetEquipMainFactorId(templateId)
    if not XTool.IsNumberValid(mainFactorId) then
        return {}
    end
    -- 展示等级取模板配置最高级
    local level = self:GetEquipMaxMainFactorLevel(templateId)
    return { { FactorId = mainFactorId, Level = level, EquipTemplate = templateId, IsActive = true } }
end

--- 获取装备模板总战力
function XDlcRelinkControl:GetEquipTemplateTotalAbility(templateId)
    if not XTool.IsNumberValid(templateId) then
        return 0
    end
    local factorAbilityList = self:GetEquipFactorAbility(templateId)
    -- 战力与预览最高等级使用同一个配置索引
    local _, maxLevelIndex = self:GetEquipMaxMainFactorLevel(templateId)
    local factorAbility = XTool.IsTableEmpty(factorAbilityList) and 0 or (factorAbilityList[maxLevelIndex] or 0)
    local ability = self:GetEquipAbility(templateId)
    return ability + factorAbility
end
--endregion

--region 其它

--- 根据显示等级与参照等级计算特性对比状态
---@param displayLevel number 显示态该特性等级（>0 表示有加成）
---@param compareLevel number 参照态该特性等级
function XDlcRelinkControl:CalcAttributeComparisonStatus(displayLevel, compareLevel)
    displayLevel = displayLevel or 0
    compareLevel = compareLevel or 0
    if displayLevel <= 0 then
        return self.ComparisonStatus.None
    end
    if compareLevel <= 0 then
        return self.ComparisonStatus.Add
    end
    if displayLevel > compareLevel then
        return self.ComparisonStatus.Up
    elseif displayLevel < compareLevel then
        return self.ComparisonStatus.Down
    end
    return self.ComparisonStatus.Same
end

--endregion

return XDlcRelinkControl
