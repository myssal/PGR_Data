---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 角色相关

function XDlcRelinkControl:GetFightCharacterId()
    return self._Model:GetFightCharacterId()
end

function XDlcRelinkControl:GetCharacterDataList()
    return self._Model:GetCharacterDataList()
end

--- 获取角色数据
function XDlcRelinkControl:GetCharacterDataByCharacterId(characterId)
    return self._Model:GetCharacterDataByCharacterId(characterId)
end

--- 获取所有角色Id列表
function XDlcRelinkControl:GetCharacterIdList()
    local charactersData = self:GetCharacterDataList()
    if XTool.IsTableEmpty(charactersData) then
        return {}
    end

    local characterIds = {}
    for _, character in pairs(charactersData) do
        table.insert(characterIds, character.CharacterId)
    end
    -- 已解锁角色优先，同状态按角色Id升序排列
    table.sort(characterIds, function(a, b)
        local isUnlockA = self:CheckCharacterUnlock(a)
        local isUnlockB = self:CheckCharacterUnlock(b)
        if isUnlockA ~= isUnlockB then
            return isUnlockA
        end
        return a < b
    end)
    return characterIds
end

--- 获取角色已穿戴的装备Uid列表
---@param characterId number 角色Id
---@param isNotSelf boolean 是否非自己角色（默认自己）
---@return table<number, number> key: 装备栏位索引 value: 装备Uid
function XDlcRelinkControl:GetWearEquipUidsByCharacterId(characterId, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetWearEquipUids(characterId)
end

--- 获取所有已穿戴的装备Uid列表
function XDlcRelinkControl:GetAllWearEquipUids()
    local charactersDataList = self:GetCharacterDataList()
    if XTool.IsTableEmpty(charactersDataList) then
        return {}
    end

    local equipUids = {}
    for _, character in pairs(charactersDataList) do
        local wearEquipUids = character.Equip or {}
        for _, equipUid in pairs(wearEquipUids) do
            if XTool.IsNumberValid(equipUid) then
                table.insert(equipUids, equipUid)
            end
        end
    end
    return equipUids
end

--- 获取角色风格类型
---@param characterId number 角色Id
---@param isNotSelf boolean 是否非自己角色（默认自己）
---@return number 风格类型
function XDlcRelinkControl:GetStyleTypeByCharacterId(characterId, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetStyleType(characterId)
end

--- 获取角色天赋数据列表
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param isNotSelf boolean 是否非自己角色（默认自己）
---@return table<number, XDlcRelinkTalentData> key: TalentId
function XDlcRelinkControl:GetCharacterTalentDataList(characterId, styleType, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetTalentDataList(characterId, styleType)
end

--- 获取角色配置列表
---@param characterId number 角色Id
---@return table<number, XTableDlcRelinkCharacter> key: styleType value: 角色配置
function XDlcRelinkControl:GetCharacterConfigs(characterId)
    if not XTool.IsNumberValid(characterId) then
        return {}
    end

    local configs = {}
    for _, styleType in pairs(XEnumConst.DlcRelink.StyleTypeEnum) do
        local configId = self:GetCharacterConfigId(characterId, styleType)
        local config = self._Model:GetCharacterConfig(configId, true)
        if config then
            configs[styleType] = config
        end
    end
    return configs
end

--- 检查角色风格是否已解锁，返回首个未满足条件的提示
---@return boolean, string
function XDlcRelinkControl:CheckCharacterStyleUnlock(characterId, styleType)
    if not XTool.IsNumberValid(characterId) or not XTool.IsNumberValid(styleType) then
        return false, ""
    end

    local conditionIds = self:GetCharacterConditionIds(characterId, styleType)
    for _, conditionId in ipairs(conditionIds) do
        if conditionId > 0 then
            local isUnlock, desc = XConditionManager.CheckCondition(conditionId)
            if not isUnlock then
                return false, desc
            end
        end
    end
    return true, ""
end

--- 角色列表仅检查1形态的解锁条件，与当前选择的形态无关
---@param characterId number
---@return boolean, string
function XDlcRelinkControl:CheckCharacterUnlock(characterId)
    -- 角色默认先解锁1形态，再解锁2形态
    return self:CheckCharacterStyleUnlock(characterId, 1)
end

--endregion

--region 技能描述相关

--- 获取技能伤害上限值
---@param skillId number 技能Id
---@param characterId number 角色Id
---@param isNotSelf boolean 是否是自己
---@return number 技能伤害上限值
function XDlcRelinkControl:GetSkillMaxDamageLimit(skillId, characterId, isNotSelf)
    if not XTool.IsNumberValid(skillId) or not XTool.IsNumberValid(characterId) then
        return 0
    end

    local baseDamageLimit = self:GetSkillDescBaseDamageLimit(skillId)
    if not XTool.IsNumberValid(baseDamageLimit) then
        return 0
    end

    local dmgLimitPValue = self:GetTotalAttributeValue(characterId, "DmgLimitP", isNotSelf)
    return math.round(baseDamageLimit * (1 + dmgLimitPValue / 10000))
end

--- 获取技能属性类型映射
function XDlcRelinkControl:GetSkillAttribTypeMap()
    self.AttrTypeMap = self.AttrTypeMap or {
        [1] = "PhysicalAmpP", -- 物理
        [2] = "Element1AmpP", -- 火
        [3] = "Element2AmpP", -- 雷
        [4] = "Element3AmpP", -- 冰
        [5] = "Element4AmpP", -- 暗
    }
    return self.AttrTypeMap
end

--- 获取技能当前伤害值
--- 计算伤害值 = 技能倍率(Rate) * 总攻击力 * （1+属性伤害提升【对应属性】） * （1+暴击率*（暴击伤害率-1））
---@param skillId number 技能Id
---@param characterId number 角色Id
---@param isNotSelf boolean 是否是自己
---@return number 技能当前伤害值
function XDlcRelinkControl:GetSkillCurrentDamage(skillId, characterId, isNotSelf)
    if not XTool.IsNumberValid(skillId) or not XTool.IsNumberValid(characterId) then
        return 0
    end

    local rate = self:GetSkillDescRate(skillId)
    if not XTool.IsNumberValid(rate) then
        return 0
    end

    local attribType = self:GetSkillDescAttribType(skillId)
    local attrTypeMap = self:GetSkillAttribTypeMap()
    local ampPName = attrTypeMap[attribType]
    if not ampPName then
        return 0
    end

    local attributeValues = self:GetTotalAttributeValueList(characterId, { "Attack", "CritP", "CritDmgRateP", ampPName }, isNotSelf)
    local attack = attributeValues["Attack"]
    local critP = attributeValues["CritP"]
    local critDmgRateP = attributeValues["CritDmgRateP"]
    local attribAmpP = attributeValues[ampPName]

    local damage = rate / 10000 * attack * (1 + attribAmpP / 10000) * (1 + critP / 10000 * (critDmgRateP / 10000 - 1))
    return math.max(math.round(damage), 1)
end

--endregion

--region 角色等级 / 经验
--- 获取角色当前等级
---@param characterId number 角色Id
---@param isNotSelf boolean 是否非自己角色（默认自己）
---@return number
function XDlcRelinkControl:GetCharacterCurLevel(characterId, isNotSelf)
    return self:GetDataProvider(isNotSelf):GetCharacterCurLevel(characterId)
end

--- 获取角色当前经验
function XDlcRelinkControl:GetCharacterCurExp(characterId)
    return self._Model:GetCharacterCurExp(characterId)
end

--- 获取角色累计获得的天赋点
function XDlcRelinkControl:GetCharacterTotalTalentPoint(characterId)
    return self._Model:GetCharacterTotalTalentPoint(characterId)
end

--- 角色是否已满级
function XDlcRelinkControl:IsCharacterMaxLevel(characterId)
    local maxLevel = self:GetCharacterMaxLevel(characterId)
    if not XTool.IsNumberValid(maxLevel) then
        return false
    end
    return self:GetCharacterCurLevel(characterId) >= maxLevel
end

--- 获取角色当前等级信息
---@return number curLevel 当前等级
---@return number curExp 当前经验
---@return number needExp 升至下一级所需经验（满级为0）
---@return boolean isMax 是否满级
function XDlcRelinkControl:GetCharacterCurLevelInfo(characterId)
    local curLevel = self:GetCharacterCurLevel(characterId)
    local curExp = self:GetCharacterCurExp(characterId)
    local isMax = self:IsCharacterMaxLevel(characterId)
    local needExp = isMax and 0 or self:GetCharacterLevelExp(characterId, curLevel)
    return curLevel, curExp, needExp, isMax
end

--- 检查角色升至指定等级的条件是否满足
function XDlcRelinkControl:CheckCharacterLevelUpCondition(characterId, level)
    local conditionId = self:GetCharacterLevelConditionId(characterId, level)
    if not XTool.IsNumberValid(conditionId) then
        return true
    end
    return XConditionManager.CheckCondition(conditionId)
end
--endregion

--region 升级/预览计算相关
--- 计算经验书提供的总经验
---@param addBooks table<number, number> 置入的经验书 itemId → 数量
---@return number 总经验
function XDlcRelinkControl:CalcExpBooksTotalExp(addBooks)
    if XTool.IsTableEmpty(addBooks) then
        return 0
    end
    local totalExp = 0
    for itemId, count in pairs(addBooks) do
        totalExp = totalExp + self:GetItemFirstParam(itemId) * (count or 0)
    end
    return totalExp
end

--- 计算当前持有的全部经验书能提供的总经验
---@return number 总经验
function XDlcRelinkControl:CalcOwnedExpBooksTotalExp()
    local expBookIds = self:GetOwnedItemIdsByType(XEnumConst.DlcRelink.ItemType.ExpBook)
    if XTool.IsTableEmpty(expBookIds) then
        return 0
    end
    local totalExp = 0
    for _, itemId in ipairs(expBookIds) do
        totalExp = totalExp + self:GetItemFirstParam(itemId) * self:GetRelinkItemCount(itemId)
    end
    return totalExp
end

--- 获取由指定等级升至下一级所需经验
--- 已满级 / 升级条件不满足 / 无经验配置 时返回0表示不可再升
---@param characterId number
---@param level number 当前等级
---@param maxLevel number 最大等级，可空
---@return number needExp 升至下一级所需经验
function XDlcRelinkControl:GetCharacterNextLevelNeedExp(characterId, level, maxLevel)
    maxLevel = maxLevel or self:GetCharacterMaxLevel(characterId)
    if not XTool.IsNumberValid(maxLevel) or level >= maxLevel then
        return 0
    end
    -- 升至下一级需满足该级升级条件
    if not self:CheckCharacterLevelUpCondition(characterId, level) then
        return 0
    end
    return self:GetCharacterLevelExp(characterId, level)
end

--- 逐级结算升级（满级 / 经验不足 / 升级条件不满足 时停止）
---@param characterId number
---@param curLevel number 当前等级
---@param totalExp number 当前经验 + 置入经验
---@param maxLevel number 最大等级
---@return number previewLevel 结算后等级
---@return number previewExp 结算后剩余经验
---@return number gainedTalentPoint 本次获得的天赋点
function XDlcRelinkControl:CalcCharacterLevelUpResult(characterId, curLevel, totalExp, maxLevel)
    local previewLevel = curLevel
    local previewExp = totalExp
    local gainedTalentPoint = 0
    while true do
        local needExp = self:GetCharacterNextLevelNeedExp(characterId, previewLevel, maxLevel)
        if needExp <= 0 or previewExp < needExp then
            break
        end
        previewExp = previewExp - needExp
        previewLevel = previewLevel + 1
        gainedTalentPoint = gainedTalentPoint + self:GetCharacterLevelTalentPoint(characterId, previewLevel)
    end
    return previewLevel, previewExp, gainedTalentPoint
end

--- 计算置入经验书后的升级预览
---@param characterId number
---@param addBooks table<number, number> 置入的经验书 itemId → 数量
---@return XDlcRelinkLevelUpPreview
function XDlcRelinkControl:CalcCharacterLevelUpPreview(characterId, addBooks)
    local curLevel = self:GetCharacterCurLevel(characterId)
    local curExp = self:GetCharacterCurExp(characterId)
    local maxLevel = self:GetCharacterMaxLevel(characterId)
    local hasMaxLevel = XTool.IsNumberValid(maxLevel)
    -- 当前等级是否已满级
    local isCurMax = hasMaxLevel and curLevel >= maxLevel

    -- 本次置入的总经验
    local addExp = self:CalcExpBooksTotalExp(addBooks)
    local previewLevel, previewExp, gainedTalentPoint = self:CalcCharacterLevelUpResult(characterId, curLevel, curExp + addExp, maxLevel)

    local isMaxAfter = hasMaxLevel and previewLevel >= maxLevel
    if isMaxAfter then
        previewExp = 0
    end

    -- 当前等级下一级所需经验仅用于显示，条件受限仍显示配置值，满级为0。
    local curNeedExp = isCurMax and 0 or self:GetCharacterLevelExp(characterId, curLevel)

    ---@type XDlcRelinkLevelUpPreview
    local preview = {
        CurLevel = curLevel,
        CurExp = curExp,
        AddExp = addExp,
        PreviewLevel = previewLevel,
        PreviewExp = previewExp,
        IsMax = isCurMax,
        IsLevelUp = previewLevel > curLevel,
        IsMaxAfter = isMaxAfter,
        GainedTalentPoint = gainedTalentPoint,
        CurNeedExp = curNeedExp,
    }
    return preview
end

--- 计算升至"可达的最高等级"还需补充的经验（逐级累加 遇到满级/条件不满足则停）
---@param characterId number
---@return number needExp 还需补充的经验（已扣除当前经验，最小为0）
function XDlcRelinkControl:CalcCharacterNeedExpToMaxLevel(characterId)
    local maxLevel = self:GetCharacterMaxLevel(characterId)
    local level = self:GetCharacterCurLevel(characterId)
    local totalNeedExp = 0
    while true do
        local levelExp = self:GetCharacterNextLevelNeedExp(characterId, level, maxLevel)
        if levelExp <= 0 then
            break
        end
        totalNeedExp = totalNeedExp + levelExp
        level = level + 1
    end
    return math.max(totalNeedExp - self:GetCharacterCurExp(characterId), 0)
end

--- 自动置入经验书
---@param characterId number
---@return table<number, number> itemId → 置入数量
function XDlcRelinkControl:CalcAutoFillExpBooks(characterId)
    local result = {}
    -- 已满级 / 条件受限无法再升时，需补经验为0
    local needTotalExp = self:CalcCharacterNeedExpToMaxLevel(characterId)
    if needTotalExp <= 0 then
        return result
    end

    local expBookIds = self:GetOwnedItemIdsByType(XEnumConst.DlcRelink.ItemType.ExpBook)
    if XTool.IsTableEmpty(expBookIds) then
        return result
    end

    -- 单本经验升序：先小后大（同经验值按Id升序）
    table.sort(expBookIds, function(a, b)
        local expA = self:GetItemFirstParam(a)
        local expB = self:GetItemFirstParam(b)
        if expA ~= expB then
            return expA < expB
        end
        return a < b
    end)

    local filledExp = 0
    for _, itemId in ipairs(expBookIds) do
        if filledExp >= needTotalExp then
            break
        end
        local singleExp = self:GetItemFirstParam(itemId)
        local ownCount = self:GetRelinkItemCount(itemId)
        if singleExp > 0 and ownCount > 0 then
            -- 计算还需多少本经验书
            local needCount = math.ceil((needTotalExp - filledExp) / singleExp)
            local useCount = math.min(needCount, ownCount)
            result[itemId] = useCount
            filledExp = filledExp + useCount * singleExp
        end
    end

    -- 回收冗余经验书（从大到小剔除）
    for index = #expBookIds, 1, -1 do
        local itemId = expBookIds[index]
        local useCount = result[itemId]
        if XTool.IsNumberValid(useCount) then
            local singleExp = self:GetItemFirstParam(itemId)
            -- 在仍能覆盖缺口的前提下，剔除多余的经验书
            local removeCount = math.min(useCount, math.floor((filledExp - needTotalExp) / singleExp))
            if removeCount > 0 then
                filledExp = filledExp - removeCount * singleExp
                useCount = useCount - removeCount
                result[itemId] = useCount > 0 and useCount or nil
            end
        end
    end
    return result
end

--- 获取角色等级提供的属性效果列表
---@param characterId number
---@param level number
---@return string[] names 属性名列表
---@return table<string, number> map 属性名 → 累计值
function XDlcRelinkControl:GetCharacterLevelAttributeMap(characterId, level)
    local names = self:GetCharacterLevelAttributeNames(characterId, level)
    local values = self:GetCharacterLevelAttributeValues(characterId, level)
    local map = {}
    for index, name in ipairs(names) do
        map[name] = values[index] or 0
    end
    return names, map
end

--- 尝试将一条等级属性效果加入结果列表（已加入 / 属性不存在 / 前后都无加成 则跳过）
---@param result { AttrName:string, OldValue:number, NewValue:number, Order:number }[] 结果列表
---@param addedMap table<string, boolean> 去重表
---@param name string 属性名
---@param oldValue number 当前等级累计值
---@param newValue number 升级后累计值，可空
function XDlcRelinkControl:TryAddCharacterLevelAttributeEffect(result, addedMap, name, oldValue, newValue)
    if addedMap[name] or not self:CheckCharacterAttribExist(name) then
        return
    end
    if not XTool.IsNumberValid(oldValue) and not XTool.IsNumberValid(newValue) then
        return
    end
    addedMap[name] = true
    table.insert(result, {
        AttrName = name,
        OldValue = oldValue,
        NewValue = newValue,
        Order = self:GetCharacterAttribOrder(name),
    })
end

--- 获取角色等级提供的属性效果列表
---@param characterId number
---@param curLevel number 当前等级
---@param previewLevel number 预计提升后等级，可空
---@return { AttrName:string, OldValue:number, NewValue:number, Order:number }[]
function XDlcRelinkControl:GetCharacterLevelAttributeEffectList(characterId, curLevel, previewLevel)
    local curNames, curMap = self:GetCharacterLevelAttributeMap(characterId, curLevel)
    -- 升级后的累计值（未触发升级时不显示）
    local isPreview = XTool.IsNumberValid(previewLevel) and previewLevel > curLevel
    local nextNames, nextMap = {}, {}
    if isPreview then
        nextNames, nextMap = self:GetCharacterLevelAttributeMap(characterId, previewLevel)
    end

    local result = {}
    local addedMap = {}
    for _, name in ipairs(curNames) do
        local oldValue = curMap[name] or 0
        local newValue = isPreview and (nextMap[name] or oldValue) or nil
        self:TryAddCharacterLevelAttributeEffect(result, addedMap, name, oldValue, newValue)
    end
    -- 升级后才出现的属性（当前等级配置里没有）
    for _, name in ipairs(nextNames) do
        self:TryAddCharacterLevelAttributeEffect(result, addedMap, name, curMap[name] or 0, nextMap[name] or 0)
    end

    table.sort(result, function(a, b)
        return a.Order < b.Order
    end)
    return result
end
--endregion

--region 天赋相关
--- 获取天赋指定等级的实际消耗列表（已支付等级不重复消耗金币和道具）
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@param level number 目标等级
function XDlcRelinkControl:GetTalentCostList(characterId, styleType, talentId, level)
    if self._Model:CheckTalentCostPaid(characterId, styleType, talentId, level) then
        return {}
    end
    ---@type number[]
    local costItemIds = {}
    ---@type table<number, number>
    local costCountMap = {}
    -- 金币
    local coin = self:GetTalentUseCoin(talentId, level)
    if XTool.IsNumberValid(coin) then
        local itemId = XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin
        table.insert(costItemIds, itemId)
        costCountMap[itemId] = coin
    end
    -- 配置道具
    local itemIds = self:GetTalentUseItemIds(talentId, level)
    local itemCounts = self:GetTalentUseItemCounts(talentId, level)
    for index, itemId in ipairs(itemIds) do
        if XTool.IsNumberValid(itemId) then
            if costCountMap[itemId] == nil then
                table.insert(costItemIds, itemId)
            end
            costCountMap[itemId] = (costCountMap[itemId] or 0) + (itemCounts[index] or 0)
        end
    end

    local costList = {}
    for _, itemId in ipairs(costItemIds) do
        local count = costCountMap[itemId]
        if XTool.IsNumberValid(itemId) and count > 0 then
            table.insert(costList, XRewardManager.CreateRewardGoods(itemId, count))
        end
    end
    return costList
end

--- 获取天赋节点前端展示状态
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@param isRowUnlocked boolean 所在行（梯度分区）是否已解锁
function XDlcRelinkControl:GetTalentNodeUiState(characterId, styleType, talentId, isRowUnlocked)
    local state = self:GetTalentState(characterId, styleType, talentId)
    if state == XEnumConst.DlcRelink.TalentState.Active then
        return self.TalentNodeUiState.Active
    elseif state == XEnumConst.DlcRelink.TalentState.Suspended then
        return self.TalentNodeUiState.NoApplied
    end
    if not isRowUnlocked then
        return self.TalentNodeUiState.Lock
    end
    return self.TalentNodeUiState.Inactive
end
--endregion

--region 天赋解锁/前置判断

--- 检查梯度分区（行）是否解锁
--- 注意：仅累积当前生效中（Active）天赋消耗的天赋点。
--- 回退操作会使天赋变为 Suspended，此类天赋虽占用过点数，但不应计入行解锁判断。
function XDlcRelinkControl:CheckTalentRowUnlock(characterId, styleType, unlockPoint)
    local activeUsedPoints = self:GetTalentActiveUsedPoints(characterId, styleType)
    return activeUsedPoints >= unlockPoint
end

--- 获取当前生效中（Active）天赋消耗的天赋点总和（不含 Suspended 等非生效状态）
function XDlcRelinkControl:GetTalentActiveUsedPoints(characterId, styleType)
    local talentDataList = self._Model:GetTalentDataList(characterId, styleType)
    if XTool.IsTableEmpty(talentDataList) then
        return 0
    end
    local usedPoints = 0
    for _, talentData in pairs(talentDataList) do
        if talentData.State == XEnumConst.DlcRelink.TalentState.Active then
            usedPoints = usedPoints + (talentData.UsedPoints or 0)
        end
    end
    return usedPoints
end

--- 检查天赋的前置天赋是否已激活
function XDlcRelinkControl:CheckTalentPreUnlock(characterId, styleType, talentId)
    local treeId = self:GetCharacterTreeId(characterId, styleType)
    local preTalentId = self:GetTalentPreTalentId(treeId, talentId)
    if not XTool.IsNumberValid(preTalentId) then
        return true
    end
    return self:GetTalentState(characterId, styleType, preTalentId) == XEnumConst.DlcRelink.TalentState.Active
end

--- 获取天赋在指定树内的前置天赋Id
function XDlcRelinkControl:GetTalentPreTalentId(treeId, talentId)
    local treeConfigIds = self:GetTalentTreeNodeIds(treeId)
    for _, treeConfigId in ipairs(treeConfigIds) do
        local talentGroup = self:GetTalentTreeTalentGroup(treeConfigId)
        local configIds = self:GetTalentGroupNodeIds(talentGroup)
        for _, configId in ipairs(configIds) do
            local Id = self:GetTalentGroupTalentId(configId)
            if Id == talentId then
                return self:GetTalentGroupPreTalentId(configId)
            end
        end
    end
    return 0
end

--- 检查天赋是否与已激活天赋互斥冲突
function XDlcRelinkControl:CheckTalentExclusiveConflict(characterId, styleType, talentId)
    local exclusiveId = self:GetTalentExclusive(talentId)
    if not XTool.IsNumberValid(exclusiveId) then
        return false
    end
    return self:GetTalentState(characterId, styleType, exclusiveId) == XEnumConst.DlcRelink.TalentState.Active
end

--endregion

--region 天赋点 / 评分

--- 获取角色某形态天赋树已消耗的天赋点
function XDlcRelinkControl:GetTalentTreeUsedPoints(characterId, styleType)
    return self._Model:GetTalentTreeUsedPoints(characterId, styleType)
end

--- 获取角色当前可用天赋点 = 累计获得 - 该形态已消耗
---@param characterId number 角色Id
---@param styleType number 风格类型
function XDlcRelinkControl:GetTalentPointOwnCount(characterId, styleType)
    local total = self:GetCharacterTotalTalentPoint(characterId)
    local used = self:GetTalentTreeUsedPoints(characterId, styleType)
    return math.max(total - used, 0)
end

--- 获取角色当前天赋评分
function XDlcRelinkControl:GetTalentTotalScore(characterId, styleType)
    local talentDataList = self._Model:GetTalentDataList(characterId, styleType)
    if XTool.IsTableEmpty(talentDataList) then
        return 0
    end
    local totalScore = 0
    for talentId, talentData in pairs(talentDataList) do
        -- 仅生效中的天赋计入评分
        if talentData.State == XEnumConst.DlcRelink.TalentState.Active and talentData.Level > 0 then
            totalScore = totalScore + self:GetTalentScore(talentId, talentData.Level)
        end
    end
    return totalScore
end

--- 获取角色总评分 = 装备评分 + 天赋评分
function XDlcRelinkControl:GetCharacterTotalScore(characterId, styleType)
    if not XTool.IsNumberValid(styleType) then
        styleType = self:GetStyleTypeByCharacterId(characterId)
    end
    local equipScore = self:GetEquipTotalAbilityByCharacterId(characterId)
    local talentScore = self:GetTalentTotalScore(characterId, styleType)
    return equipScore + talentScore
end

--- 当前形态天赋树的所有节点是否均已生效并升至满级
function XDlcRelinkControl:IsTalentTreeMaxLevel(characterId, styleType)
    local treeId = self:GetCharacterTreeId(characterId, styleType)
    local treeConfigIds = self:GetTalentTreeNodeIds(treeId)
    if XTool.IsTableEmpty(treeConfigIds) then
        return false
    end
    for _, treeConfigId in ipairs(treeConfigIds) do
        local talentGroup = self:GetTalentTreeTalentGroup(treeConfigId)
        local configIds = self:GetTalentGroupNodeIds(talentGroup)
        if XTool.IsTableEmpty(configIds) then
            return false
        end
        for _, configId in ipairs(configIds) do
            local talentId = self:GetTalentGroupTalentId(configId)
            if self:GetTalentState(characterId, styleType, talentId) ~= XEnumConst.DlcRelink.TalentState.Active then
                return false
            end
            local maxLevel = self:GetTalentMaxLevel(talentId)
            if maxLevel <= 0 or self:GetTalentLevel(characterId, styleType, talentId) < maxLevel then
                return false
            end
        end
    end
    return true
end

--endregion

--region 天赋详情面板数据

--- 获取回退指定天赋将返还的天赋点
function XDlcRelinkControl:GetTalentResetReturnPoint(characterId, styleType, talentId)
    return self._Model:GetTalentUsedPoints(characterId, styleType, talentId)
end

--- 获取天赋当前等级
function XDlcRelinkControl:GetTalentLevel(characterId, styleType, talentId)
    return self._Model:GetTalentLevel(characterId, styleType, talentId)
end

--- 获取天赋状态
function XDlcRelinkControl:GetTalentState(characterId, styleType, talentId)
    return self._Model:GetTalentState(characterId, styleType, talentId)
end

--- 获取天赋详情预览等级：未点亮取1，未满取当前+1，已满取当前
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@return number previewLevel 预览等级
---@return number curLevel 当前等级
---@return number maxLevel 最大等级
---@return boolean isMax 是否已满级
function XDlcRelinkControl:GetTalentPreviewLevel(characterId, styleType, talentId)
    local curLevel = self:GetTalentLevel(characterId, styleType, talentId)
    local maxLevel = self:GetTalentMaxLevel(talentId)
    local isMax = curLevel >= maxLevel and maxLevel > 0
    local previewLevel
    if curLevel <= 0 then
        previewLevel = 1
    elseif isMax then
        previewLevel = curLevel
    else
        previewLevel = curLevel + 1
    end
    return previewLevel, curLevel, maxLevel, isMax
end

--- 检查天赋激活/升级至指定等级的条件是否满足
---@param talentId number 天赋Id
---@param level number 本次激活/升级的目标等级
---@return boolean, string
function XDlcRelinkControl:CheckTalentActivateCondition(talentId, level)
    local conditionId = self:GetTalentConditionId(talentId, level)
    if not XTool.IsNumberValid(conditionId) then
        return true, ""
    end
    return XConditionManager.CheckCondition(conditionId)
end

--- 检查天赋激活/升级所需的天赋点与道具是否足够
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@param previewLevel number 预览等级
---@return boolean isEnough 是否足够
---@return boolean isPointEnough 天赋点是否足够
function XDlcRelinkControl:CheckTalentActivateEnough(characterId, styleType, talentId, previewLevel)
    local needPoint = self:GetTalentUsePoint(talentId, previewLevel)
    local isPointEnough = self:GetTalentPointOwnCount(characterId, styleType) >= needPoint

    -- 校验消耗（金币 + Relink道具）
    local isItemEnough = true
    for _, cost in ipairs(self:GetTalentCostList(characterId, styleType, talentId, previewLevel)) do
        if XGoodsCommonManager.GetGoodsCurrentCount(cost.TemplateId) < cost.Count then
            isItemEnough = false
            break
        end
    end

    return isPointEnough and isItemEnough, isPointEnough
end

--endregion

return XDlcRelinkControl
