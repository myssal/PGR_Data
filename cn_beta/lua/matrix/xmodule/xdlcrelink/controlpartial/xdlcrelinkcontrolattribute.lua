---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 属性采集
--- 获取角色基础属性
---@param characterId number 角色Id
---@param isNotSelf boolean 是否非自己角色
---@return table<string, number> key: 属性名 value: 属性值
function XDlcRelinkControl:GetCharacterBaseAttributes(characterId, isNotSelf)
    if not XTool.IsNumberValid(characterId) then
        return {}
    end

    local styleType = self:GetStyleTypeByCharacterId(characterId, isNotSelf)
    local npcId = self:GetCharacterNpcId(characterId, styleType)
    if not XTool.IsNumberValid(npcId) then
        return {}
    end

    local template = CS.StatusSyncFight.XNpcConfig.GetTemplate(npcId)
    if not template or not XTool.IsNumberValid(template.AttribId) then
        return {}
    end

    local attribConfig = XMVCA.XDlcWorld:GetAttributeConfigById(template.AttribId)
    if not attribConfig then
        return {}
    end

    local attributes = {}
    local enlargedAttribs = XMVCA.XDlcRelink:DlcGetEnlargedAttribs() or {}

    for attrStr, attrValue in pairs(attribConfig) do
        local attribId = XDlcNpcAttribType[attrStr]
        if attribId and XTool.IsNumberValid(attrValue) then
            local value = enlargedAttribs[attribId] and attrValue * 1000 or attrValue
            attributes[attrStr] = math.floor(value + 0.5)
        end
    end

    return attributes
end

--- 获取角色等级属性
---@param characterId number 角色Id
---@param isNotSelf boolean 是否非自己角色
---@return table<string, number> key: 属性名 value: 属性值
function XDlcRelinkControl:GetCharacterLevelAttributes(characterId, isNotSelf)
    if not XTool.IsNumberValid(characterId) then
        return {}
    end
    local level = self:GetCharacterCurLevel(characterId, isNotSelf)
    if not XTool.IsNumberValid(level) or level <= 0 then
        return {}
    end
    local _, map = self:GetCharacterLevelAttributeMap(characterId, level)
    return map
end

--- 获取激活天赋提供的属性（仅 Active + EffectType==Attribute 生效）
---@param characterId number 角色Id
---@param isNotSelf boolean 是否非自己角色
---@return table<string, table<number, number>> key: attrStr, value: { [attrType] = value }
function XDlcRelinkControl:GetCharacterTalentAttributes(characterId, isNotSelf)
    if not XTool.IsNumberValid(characterId) then
        return {}
    end
    local styleType = self:GetStyleTypeByCharacterId(characterId, isNotSelf)
    local talentDataList = self:GetCharacterTalentDataList(characterId, styleType, isNotSelf)
    if XTool.IsTableEmpty(talentDataList) then
        return {}
    end

    local talentAttrData = {}
    for talentId, talentData in pairs(talentDataList) do
        if talentData.State == XEnumConst.DlcRelink.TalentState.Active then
            local config = self._Model:GetTalentConfig(talentId, talentData.Level)
            -- 只有 EffectType == Attribute 才是属性效果
            if config and config.EffectType == XEnumConst.DlcRelink.TalentEffectType.Attribute then
                local names = config.AttributeName or {}
                local types = config.AttributeType or {}
                local values = config.AttributeValue or {}
                for i, attrName in ipairs(names) do
                    if not string.IsNilOrEmpty(attrName) and XTool.IsNumberValid(values[i]) then
                        local attrType = types[i] or XEnumConst.DlcRelink.FactorAttributeType.Origin
                        if not talentAttrData[attrName] then
                            talentAttrData[attrName] = {}
                        end
                        talentAttrData[attrName][attrType] = (talentAttrData[attrName][attrType] or 0) + values[i]
                    end
                end
            end
        end
    end
    return talentAttrData
end

--- 计算词条等级（根据叠加类型：叠加/取最大）
function XDlcRelinkControl:CalculateFactorLevel(factorId, curLevel, newLevel)
    if not XTool.IsNumberValid(factorId) or not XTool.IsNumberValid(newLevel) then
        return curLevel
    end
    local levelOverlyingType = self:GetFactorDescLevelOverlyingType(factorId)
    if levelOverlyingType == XEnumConst.DlcRelink.FactorLevelOverlyingType.Overlying then
        return curLevel + newLevel
    elseif levelOverlyingType == XEnumConst.DlcRelink.FactorLevelOverlyingType.UseMax then
        return math.max(curLevel, newLevel)
    end
    -- 默认叠加
    return curLevel + newLevel
end

--- 累计词条等级到属性映射表
function XDlcRelinkControl:AccumulateFactorLevel(factorId, level, attributeMap)
    local entry = attributeMap[factorId]
    if not entry then
        attributeMap[factorId] = { FactorId = factorId, CurLevel = level }
    else
        entry.CurLevel = self:CalculateFactorLevel(factorId, entry.CurLevel, level)
    end
end

--- 处理单个词条（条件词条收集到待判定列表，非条件词条直接累积）
---@param factor XDlcRelinkEquipAttribute
function XDlcRelinkControl:HandleFactorNumericAttrib(factor, level, attributeMap, conditionalFactorList)
    if self:CheckFactorIsConditionalFactor(factor.FactorId) then
        if conditionalFactorList then
            table.insert(conditionalFactorList, { FactorId = factor.FactorId, Level = level })
        end
        return
    end
    self:AccumulateFactorLevel(factor.FactorId, level, attributeMap)
end

--- 累计词条属性（含复合词条的子词条）
---@param factor XDlcRelinkEquipAttribute
function XDlcRelinkControl:FactorAddNumericAttrib(factor, attributeMap, conditionalFactorList)
    local level = factor.Level
    if self:CheckFactorIsConditionalFactor(factor.FactorId) then
        -- 是条件词条：词条和所有子词条都收集到待判定列表，等条件满足后再统一处理
        if conditionalFactorList then
            table.insert(conditionalFactorList, {
                FactorId = factor.FactorId,
                Level = level,
                SecondFactors = factor.SecondFactors,
            })
        end
    else
        -- 非条件词条：正常处理词条和子词条
        self:HandleFactorNumericAttrib(factor, level, attributeMap, conditionalFactorList)
        if not XTool.IsTableEmpty(factor.SecondFactors) then
            for _, secondFactor in pairs(factor.SecondFactors) do
                -- 子词条继承词条等级（level），不使用 secondFactor.Level
                self:HandleFactorNumericAttrib(secondFactor, level, attributeMap, conditionalFactorList)
            end
        end
    end
end

--- 根据装备Uid列表累计全量属性（含子词条），将无条件属性和有条件词条分开返回
---@param equipUids table<number, number> key: 装备栏位索引，value: 装备Uid
---@param isNotSelf boolean 是否非自己角色
---@return table<number, { FactorId:number, CurLevel:number }> 无条件属性映射 key: FactorId
---@return { FactorId:number, Level:number }[] 有条件词条列表
function XDlcRelinkControl:AccumulateEquipAttributes(equipUids, isNotSelf)
    if XTool.IsTableEmpty(equipUids) then
        return {}, {}
    end

    local attributeMap = {}
    local conditionalFactorList = {}

    for _, equipUid in pairs(equipUids) do
        -- 主属性
        local mainFactors = self:GetEquipAllMainFactorByUid(equipUid, isNotSelf)
        for _, attribute in pairs(mainFactors) do
            self:FactorAddNumericAttrib(attribute, attributeMap, conditionalFactorList)
        end

        -- 副属性
        local attributeSlots = self:GetEquipAllDeputyFactorByUid(equipUid, isNotSelf)
        for _, slotsValue in pairs(attributeSlots) do
            for _, attribute in pairs(slotsValue.Attributes) do
                self:FactorAddNumericAttrib(attribute, attributeMap, conditionalFactorList)
            end
        end
    end

    return attributeMap, conditionalFactorList
end
--endregion

--region 属性公式计算
-- 属性百分比分母（万分比）
local PercentageDenominator = 10000

--- 属性因子统一求值：(基础值 * (1 + 基础百分比) + 平值 + 类型1固定值) * (1 + 额外百分比) + 类型3固定值
---@param baseValue number 参与基础百分比加成的部分（角色基础值）
---@param plainValue number 不参与基础百分比加成的部分（等级值）
---@param values table<number, number> { [attrType] = value }
---@return number
local function CalcAttributeValue(baseValue, plainValue, values)
    local origin = values[XEnumConst.DlcRelink.FactorAttributeType.Origin] or 0
    local basePercentage = values[XEnumConst.DlcRelink.FactorAttributeType.BasePercentage] or 0
    local extraFixed = values[XEnumConst.DlcRelink.FactorAttributeType.ExtraFixed] or 0
    local extraPercentage = values[XEnumConst.DlcRelink.FactorAttributeType.ExtraPercentage] or 0
    local value = (baseValue * (1 + basePercentage / PercentageDenominator) + plainValue + origin) * (1 + extraPercentage / PercentageDenominator) + extraFixed
    return math.floor(value + 0.5)
end

--- 聚合装备属性为按属性名+属性类型的映射
---@param equipAttributes { FactorId:number, CurLevel:number }[] 装备属性列表
---@return table<string, table<number, number>> key: attrStr, value: { [attrType] = value }
function XDlcRelinkControl:BuildEquipAttrData(equipAttributes)
    local equipAttrData = {}
    for _, attribute in pairs(equipAttributes) do
        local factorId = attribute.FactorId
        local curLevel = attribute.CurLevel
        local params = self:GetFactorParams(factorId, curLevel)
        local attrValue = (params and params[1]) or 0

        if XTool.IsNumberValid(attrValue) then
            local attrStr = self:GetFactorDescAttributeName(factorId)
            local attrType = self:GetFactorDescAttributeType(factorId)

            if not string.IsNilOrEmpty(attrStr) then
                -- 初始化属性数据结构
                if not equipAttrData[attrStr] then
                    equipAttrData[attrStr] = {}
                end
                equipAttrData[attrStr][attrType] = (equipAttrData[attrStr][attrType] or 0) + attrValue
            end
        end
    end
    return equipAttrData
end

--- 取出或新建总属性条目（共用，缺省值补零）
---@param attributeDict table<string, XDlcRelinkTotalAttribute> 总属性字典 key: attrStr
---@param attrStr string 属性名
---@return XDlcRelinkTotalAttribute
function XDlcRelinkControl:GetOrCreateTotalAttributeEntry(attributeDict, attrStr)
    local entry = attributeDict[attrStr]
    if not entry then
        entry = { AttrStr = attrStr, CharacterValue = 0, LevelValue = 0, TalentValue = 0, EquipValue = 0 }
        attributeDict[attrStr] = entry
    end
    return entry
end

--- 从角色属性、等级属性、天赋属性和装备属性列表计算总属性字典（公式计算）
---@param characterAttributes table<string, number> 角色基础属性 key: attrStr, value: 属性值
---@param levelAttributes table<string, number> 角色等级属性 key: attrStr, value: 属性值
---@param talentAttributes table<string, table<number, number>> 激活天赋属性 key: attrStr, value: { [attrType] = value }
---@param equipAttributes { FactorId:number, CurLevel:number }[] 装备属性列表
---@return table<string, XDlcRelinkTotalAttribute> 总属性字典 key: attrStr
function XDlcRelinkControl:ComputeTotalAttributeDict(characterAttributes, levelAttributes, talentAttributes, equipAttributes)
    local attributeDict = {}

    -- 角色基础属性
    for attrStr, attrValue in pairs(characterAttributes) do
        if XTool.IsNumberValid(attrValue) then
            self:GetOrCreateTotalAttributeEntry(attributeDict, attrStr).CharacterValue = attrValue
        end
    end

    -- 角色等级属性
    for attrStr, attrValue in pairs(levelAttributes) do
        if XTool.IsNumberValid(attrValue) then
            local entry = self:GetOrCreateTotalAttributeEntry(attributeDict, attrStr)
            entry.LevelValue = entry.LevelValue + attrValue
        end
    end

    -- 天赋与装备属性
    local talentAttrData = talentAttributes or {}
    local equipAttrData = self:BuildEquipAttrData(equipAttributes)
    for attrStr in pairs(talentAttrData) do
        self:GetOrCreateTotalAttributeEntry(attributeDict, attrStr)
    end
    for attrStr in pairs(equipAttrData) do
        self:GetOrCreateTotalAttributeEntry(attributeDict, attrStr)
    end

    -- 天赋与装备同级：各自相对(角色基础+等级)独立求值，互不叠加
    for attrStr, entry in pairs(attributeDict) do
        local baseSum = entry.CharacterValue + entry.LevelValue
        local talentValues = talentAttrData[attrStr]
        if talentValues then
            entry.TalentValue = CalcAttributeValue(entry.CharacterValue, entry.LevelValue, talentValues) - baseSum
        end
        local equipValues = equipAttrData[attrStr]
        if equipValues then
            entry.EquipValue = CalcAttributeValue(entry.CharacterValue, entry.LevelValue, equipValues) - baseSum
        end
    end

    return attributeDict
end

--- 将满足条件的词条加入装备属性映射
---@param conditionalFactorList { FactorId:number, Level:number, SecondFactors:XDlcRelinkEquipAttribute[]|nil }[] 有条件词条列表
---@param totalAttributeDict table<string, XDlcRelinkTotalAttribute> 无条件总属性字典
---@param equipAttributeMap table 装备属性映射（会被修改）
function XDlcRelinkControl:ResolveConditionalFactors(conditionalFactorList, totalAttributeDict, equipAttributeMap)
    if XTool.IsTableEmpty(conditionalFactorList) then
        return
    end
    for _, factorInfo in ipairs(conditionalFactorList) do
        if self:CheckFactorConditionWithTotalAttributes(factorInfo.FactorId, totalAttributeDict) then
            self:AccumulateFactorLevel(factorInfo.FactorId, factorInfo.Level, equipAttributeMap)

            -- 词条条件满足后，处理其复合子词条
            if not XTool.IsTableEmpty(factorInfo.SecondFactors) then
                for _, secondFactor in pairs(factorInfo.SecondFactors) do
                    -- 子词条如果也有条件，需同时满足自身条件；无条件则直接计入
                    if not self:CheckFactorIsConditionalFactor(secondFactor.FactorId) or self:CheckFactorConditionWithTotalAttributes(secondFactor.FactorId, totalAttributeDict) then
                        -- 子词条继承词条等级（factorInfo.Level），不使用 secondFactor.Level
                        self:AccumulateFactorLevel(secondFactor.FactorId, factorInfo.Level, equipAttributeMap)
                    end
                end
            end
        end
    end
end
--endregion

--region 条件词条判定
--- 获取属性Id → 属性名映射
---@return table<number, string>
function XDlcRelinkControl:GetAttribIdToNameMap()
    if not self._AttribIdToNameMap then
        self._AttribIdToNameMap = {}
        for name, id in pairs(XDlcNpcAttribType) do
            self._AttribIdToNameMap[id] = name
        end
    end
    return self._AttribIdToNameMap
end

--- 检查词条是否拥有条件
---@return boolean
function XDlcRelinkControl:CheckFactorIsConditionalFactor(factorId)
    if not self._IsConditionalFactorCache then
        self._IsConditionalFactorCache = {}
    end
    local isConditional = self._IsConditionalFactorCache[factorId]
    if isConditional == nil then
        isConditional = not XTool.IsTableEmpty(self:GetFactorDescConditions(factorId))
        self._IsConditionalFactorCache[factorId] = isConditional
    end
    return isConditional
end

--- 评估单个条件是否满足（使用总属性字典）
---@param conditionId number 条件Id
---@param totalAttributeDict table<string, XDlcRelinkTotalAttribute> 总属性字典 key: attrStr
---@return boolean 是否满足
function XDlcRelinkControl:EvaluateFactorConditionWithTotalAttributes(conditionId, totalAttributeDict)
    local conditionTemplate = XConditionManager.GetConditionTemplate(conditionId)
    if not conditionTemplate or XTool.IsTableEmpty(conditionTemplate.Params) then
        return true -- 无效条件参数，默认满足
    end

    local attributeId = conditionTemplate.Params[1] or 0
    local compareType = conditionTemplate.Params[2] or 0
    local attributeCompareValue = conditionTemplate.Params[3] or 0

    -- 通过属性Id找到对应的属性字符串
    local attrStr = self:GetAttribIdToNameMap()[attributeId]

    -- 从总属性字典中获取该属性的最终计算值（角色属性+等级属性+天赋属性+装备属性）
    local totalValue = 0
    if not string.IsNilOrEmpty(attrStr) then
        local entry = totalAttributeDict[attrStr]
        if entry then
            totalValue = (entry.CharacterValue or 0) + (entry.LevelValue or 0) + (entry.TalentValue or 0) + (entry.EquipValue or 0)
        end
    end

    if compareType == 1 then
        -- 大于
        return totalValue > attributeCompareValue
    elseif compareType == 2 then
        -- 大于等于
        return totalValue >= attributeCompareValue
    elseif compareType == 3 then
        -- 等于
        return totalValue == attributeCompareValue
    elseif compareType == 4 then
        -- 小于
        return totalValue < attributeCompareValue
    elseif compareType == 5 then
        -- 小于等于
        return totalValue <= attributeCompareValue
    end
    return false
end

--- 检查词条条件是否满足（使用总属性字典）
---@param factorId number 词条Id
---@param totalAttributeDict table<string, XDlcRelinkTotalAttribute> 总属性字典 key: attrStr
---@return boolean, number|nil 是否满足, 未满足的条件Id
function XDlcRelinkControl:CheckFactorConditionWithTotalAttributes(factorId, totalAttributeDict)
    local conditions = self:GetFactorDescConditions(factorId)
    if XTool.IsTableEmpty(conditions) then
        return true
    end

    for _, conditionId in ipairs(conditions) do
        if XTool.IsNumberValid(conditionId) and not self:EvaluateFactorConditionWithTotalAttributes(conditionId, totalAttributeDict) then
            return false, conditionId
        end
    end

    return true
end
--endregion

--region 属性快照（计算入口与缓存）
-- 只读元表全局共用一份
local ReadOnlyMeta = {
    __newindex = function()
        XLog.Error("XDlcRelinkControl: 属性快照为只读对象，禁止写入（如需附加字段请自行构造新表）")
    end,
}

--- 冻结属性快照为只读结构
local function MakeReadOnly(t, seen)
    if type(t) ~= "table" then
        return t
    end
    seen = seen or {}
    local cached = seen[t]
    if cached then
        return cached
    end
    local copy = {}
    seen[t] = copy
    for k, v in pairs(t) do
        copy[k] = MakeReadOnly(v, seen)
    end
    return setmetatable(copy, ReadOnlyMeta)
end

--- 构建装备Uid列表的指纹
---@param characterId number 角色Id
---@param equipUids table<number, number> key: 装备栏位索引 value: 装备Uid
---@param isNotSelf boolean 是否非自己角色
---@return string
function XDlcRelinkControl:BuildEquipUidsFingerprint(characterId, equipUids, isNotSelf)
    local slots = {}
    local count = 0
    for slot in pairs(equipUids or {}) do
        count = count + 1
        slots[count] = slot
    end
    table.sort(slots)

    for i = 1, count do
        local slot = slots[i]
        slots[i] = slot .. ":" .. equipUids[slot]
    end
    return (characterId or 0) .. "|" .. (isNotSelf and 1 or 0) .. "|" .. table.concat(slots, ",")
end

--- 构建属性快照：一次计算产出全部属性数据（总属性字典/总值映射/UI显示词条等）
---@param characterId number 角色Id
---@param equipUids table<number, number> key: 装备栏位索引 value: 装备Uid
---@param isNotSelf boolean 是否非自己角色
---@return XDlcRelinkAttributeSnapshot
function XDlcRelinkControl:BuildAttributeSnapshot(characterId, equipUids, isNotSelf)
    -- 角色基础属性 / 角色等级属性 / 激活天赋属性
    local characterAttributes = self:GetCharacterBaseAttributes(characterId, isNotSelf)
    local levelAttributes = self:GetCharacterLevelAttributes(characterId, isNotSelf)
    local talentAttributes = self:GetCharacterTalentAttributes(characterId, isNotSelf)
    -- 装备词条属性
    local equipAttributeMap, conditionalFactorList = self:AccumulateEquipAttributes(equipUids, isNotSelf)

    -- 无条件总属性字典（条件词条的判定依据）
    local baseAttributeDict = self:ComputeTotalAttributeDict(characterAttributes, levelAttributes, talentAttributes, equipAttributeMap)

    -- 解析条件词条后重新计算；无条件词条时直接复用
    local totalAttributeDict
    if XTool.IsTableEmpty(conditionalFactorList) then
        totalAttributeDict = baseAttributeDict
    else
        self:ResolveConditionalFactors(conditionalFactorList, baseAttributeDict, equipAttributeMap)
        totalAttributeDict = self:ComputeTotalAttributeDict(characterAttributes, levelAttributes, talentAttributes, equipAttributeMap)
    end

    -- 总属性列表与总值映射
    local totalAttributeList = {}
    local totalValueMap = {}
    for _, attribute in pairs(totalAttributeDict) do
        table.insert(totalAttributeList, attribute)
        totalValueMap[attribute.AttrStr] = (attribute.CharacterValue or 0) + (attribute.LevelValue or 0) + (attribute.TalentValue or 0) + (attribute.EquipValue or 0)
    end

    -- UI显示用词条映射（不含子词条；未满足条件的词条保留并标 IsUnlock=false）
    local displayFactorMap = self:CollectDisplayAttributes(equipUids, baseAttributeDict, isNotSelf)
    -- 排序结果随快照缓存
    local displayFactorList = self:SortEquipAttributeMap(displayFactorMap)

    ---@type XDlcRelinkAttributeSnapshot
    local snapshot = {
        CharacterId = characterId,
        CharacterAttributes = characterAttributes,
        LevelAttributes = levelAttributes,
        TalentAttributes = talentAttributes,
        EquipAttributeMap = equipAttributeMap,
        ConditionalFactorList = conditionalFactorList,
        BaseAttributeDict = baseAttributeDict,
        TotalAttributeDict = totalAttributeDict,
        TotalAttributeList = totalAttributeList,
        TotalValueMap = totalValueMap,
        DisplayFactorMap = displayFactorMap,
        DisplayFactorList = displayFactorList,
    }
    return snapshot
end

--- 快照缓存槽位数：换装预览类界面会在“当前穿戴/预览穿戴/对比基准”多套装备间来回取快照
local SnapshotCacheSize = 4

--- 读取快照缓存（版本号不匹配视为整表失效）
---@return XDlcRelinkAttributeSnapshot|nil
function XDlcRelinkControl:GetCachedSnapshot(fingerprint)
    if not self._AttrSnapshotCache or self._AttrSnapshotCache.Version ~= self._AttrDirtyVersion then
        return nil
    end
    return self._AttrSnapshotCache.Map[fingerprint]
end

--- 写入快照缓存（超出容量按写入顺序淘汰最早的槽位）
function XDlcRelinkControl:SetCachedSnapshot(fingerprint, snapshot)
    if not self._AttrSnapshotCache or self._AttrSnapshotCache.Version ~= self._AttrDirtyVersion then
        self._AttrSnapshotCache = { Version = self._AttrDirtyVersion, Map = {}, Keys = {} }
    end
    if self._AttrSnapshotCache.Map[fingerprint] == nil then
        self._AttrSnapshotCache.Keys[#self._AttrSnapshotCache.Keys + 1] = fingerprint
        if #self._AttrSnapshotCache.Keys > SnapshotCacheSize then
            self._AttrSnapshotCache.Map[table.remove(self._AttrSnapshotCache.Keys, 1)] = nil
        end
    end
    self._AttrSnapshotCache.Map[fingerprint] = snapshot
end

--- 获取属性快照
---@param characterId number 角色Id
---@param equipUids table<number, number> key: 装备栏位索引 value: 装备Uid
---@param isNotSelf boolean 是否非自己角色
---@return XDlcRelinkAttributeSnapshot
function XDlcRelinkControl:GetAttributeSnapshot(characterId, equipUids, isNotSelf)
    -- 他人角色的数据只在查看界面打开期间有效，直接计算不缓存
    if isNotSelf then
        return MakeReadOnly(self:BuildAttributeSnapshot(characterId, equipUids, true))
    end

    local fingerprint = self:BuildEquipUidsFingerprint(characterId, equipUids, false)
    local cached = self:GetCachedSnapshot(fingerprint)
    if cached then
        return cached
    end

    local snapshot = MakeReadOnly(self:BuildAttributeSnapshot(characterId, equipUids, false))
    self:SetCachedSnapshot(fingerprint, snapshot)
    return snapshot
end

--- 标记属性快照缓存失效
function XDlcRelinkControl:MarkAttributeDirty()
    self._AttrDirtyVersion = self._AttrDirtyVersion + 1
end

--- 属性数据变化 → 属性快照失效
function XDlcRelinkControl:OnAttributeDataChange()
    self:MarkAttributeDirty()
end
--endregion

--region 对外查询接口
--- 获取属性集合（角色基础属性 + 等级属性 + 天赋属性 + 装备属性，含子词条参与计算）
---@param characterId number 角色Id
---@param equipUids table<number, number> 装备Uid列表
---@param isNotSelf boolean 是否非自己角色
---@return XDlcRelinkTotalAttribute[]
function XDlcRelinkControl:GetTotalAttributes(characterId, equipUids, isNotSelf)
    local snapshot = self:GetAttributeSnapshot(characterId, equipUids, isNotSelf)
    return snapshot.TotalAttributeList
end

--- 获取属性值
---@param characterId number 角色Id
---@param attributeName string 属性名称
---@param isNotSelf boolean 是否是自己
---@return number 属性值
function XDlcRelinkControl:GetTotalAttributeValue(characterId, attributeName, isNotSelf)
    local equipUids = self:GetWearEquipUidsByCharacterId(characterId, isNotSelf)
    local snapshot = self:GetAttributeSnapshot(characterId, equipUids, isNotSelf)
    return snapshot.TotalValueMap[attributeName] or 0
end

--- 获取属性值列表
---@param characterId number 角色Id
---@param attributeNames table<string> 属性名称列表
---@param isNotSelf boolean 是否是自己
---@return table<string, number> 属性值字典 key: 属性名称，value: 属性值
function XDlcRelinkControl:GetTotalAttributeValueList(characterId, attributeNames, isNotSelf)
    local equipUids = self:GetWearEquipUidsByCharacterId(characterId, isNotSelf)
    local snapshot = self:GetAttributeSnapshot(characterId, equipUids, isNotSelf)

    local result = {}
    for _, attrName in ipairs(attributeNames) do
        result[attrName] = snapshot.TotalValueMap[attrName] or 0
    end
    return result
end

--- 获取角色属性列表（按角色属性表排序，仅保留可展示属性）
---@param characterId number 角色Id
---@param isNotSelf boolean 是否非自己角色
---@return XDlcRelinkTotalAttribute[] 含Order字段
function XDlcRelinkControl:GetCharacterAttributeList(characterId, isNotSelf)
    local equipUids = self:GetWearEquipUidsByCharacterId(characterId, isNotSelf)
    local snapshot = self:GetAttributeSnapshot(characterId, equipUids, isNotSelf)

    local attributeList = {}
    for _, attribute in pairs(snapshot.TotalAttributeList) do
        if self:CheckCharacterAttribExist(attribute.AttrStr) then
            table.insert(attributeList, {
                AttrStr = attribute.AttrStr,
                CharacterValue = attribute.CharacterValue,
                LevelValue = attribute.LevelValue,
                TalentValue = attribute.TalentValue,
                EquipValue = attribute.EquipValue,
                Order = self:GetCharacterAttribOrder(attribute.AttrStr),
            })
        end
    end
    table.sort(attributeList, function(a, b)
        return a.Order < b.Order
    end)
    return attributeList
end

--- 获取角色身上装备的总属性列表（用于UI显示，含未生效的条件词条，以 IsUnlock 区分）
---@return XDlcRelinkDisplayFactor[] 属性列表
function XDlcRelinkControl:GetEquipTotalAttributeList(characterId, equipUids, isNotSelf)
    if XTool.IsTableEmpty(equipUids) then
        return {}
    end
    local snapshot = self:GetAttributeSnapshot(characterId, equipUids, isNotSelf)
    return snapshot.DisplayFactorList
end

--- 检查词条是否解锁（基于属性快照判定，非条件词条恒解锁）
---@param factorId number 词条Id
---@param characterId number 角色Id
---@param equipUids table<number, number> 装备Uid列表
---@param isNotSelf boolean 是否非自己角色（默认自己）
---@return boolean, string 是否解锁, 未解锁时的描述
function XDlcRelinkControl:CheckEquipFactorIsUnlock(factorId, characterId, equipUids, isNotSelf)
    if XTool.IsTableEmpty(equipUids) or not XTool.IsNumberValid(characterId) then
        return true, ""
    end
    if not self:CheckFactorIsConditionalFactor(factorId) then
        return true, ""
    end

    -- 用快照的无条件总属性字典判定（与全量计算语义一致）
    local snapshot = self:GetAttributeSnapshot(characterId, equipUids, isNotSelf)
    local satisfied, failedConditionId = self:CheckFactorConditionWithTotalAttributes(factorId, snapshot.BaseAttributeDict)
    if not satisfied then
        return false, XConditionManager.GetConditionDescById(failedConditionId) or ""
    end
    return true, ""
end

--- 检查词条在“该装备当前穿戴者”上下文下是否解锁，供强化/改造/分解等无预览组合的界面直接复用
---@param factorId number 词条Id
---@param equipUid number 装备Uid
---@return boolean, string 是否解锁, 未解锁时的描述
function XDlcRelinkControl:CheckEquipFactorIsUnlockByWearer(factorId, equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return true, ""
    end
    if not self:CheckFactorIsConditionalFactor(factorId) then
        return true, ""
    end

    local characterId = self:GetEquipWearCharacterId(equipUid)
    if not XTool.IsNumberValid(characterId) then
        return true, ""
    end

    local equipUids = self:GetWearEquipUidsByCharacterId(characterId)
    if XTool.IsTableEmpty(equipUids) then
        return true, ""
    end
    return self:CheckEquipFactorIsUnlock(factorId, characterId, equipUids)
end

--- 批量获取条件词条的解锁状态（仅覆盖当前穿戴装备中收集到的条件词条）
---@param characterId number 角色Id
---@param equipUids table<number, number> 装备Uid列表
---@param isNotSelf boolean 是否非自己角色
---@return table<number, { IsUnlock:boolean, FailedConditionId:number|nil }> key: FactorId
function XDlcRelinkControl:GetFactorUnlockStateMap(characterId, equipUids, isNotSelf)
    local snapshot = self:GetAttributeSnapshot(characterId, equipUids, isNotSelf)
    local resultMap = {}
    for _, factorInfo in ipairs(snapshot.ConditionalFactorList) do
        local satisfied, failedConditionId = self:CheckFactorConditionWithTotalAttributes(factorInfo.FactorId, snapshot.BaseAttributeDict)
        resultMap[factorInfo.FactorId] = { IsUnlock = satisfied, FailedConditionId = failedConditionId }
    end
    return resultMap
end
--endregion

--region 词条等级溢出检查
--- 收集用于UI显示的词条属性（只遍历词条，不处理SecondFactors）
---@param equipUids table<number, number> 装备Uid列表
---@param totalAttributeDict table 总属性字典（用于条件判断）
---@param isNotSelf boolean 是否非自己角色
---@return table<number, XDlcRelinkDisplayFactor> key: FactorId
function XDlcRelinkControl:CollectDisplayAttributes(equipUids, totalAttributeDict, isNotSelf)
    if XTool.IsTableEmpty(equipUids) then
        return {}
    end

    local displayMap = {}
    local unlockMemo = {}
    for _, equipUid in pairs(equipUids) do
        -- 主属性
        local mainFactors = self:GetEquipAllMainFactorByUid(equipUid, isNotSelf)
        for _, factor in pairs(mainFactors) do
            self:AccumulateDisplayFactor(factor, displayMap, totalAttributeDict, unlockMemo)
        end

        -- 副属性
        local attributeSlots = self:GetEquipAllDeputyFactorByUid(equipUid, isNotSelf)
        for _, slotsValue in pairs(attributeSlots) do
            for _, factor in pairs(slotsValue.Attributes) do
                self:AccumulateDisplayFactor(factor, displayMap, totalAttributeDict, unlockMemo)
            end
        end
    end

    return displayMap
end

--- 查询词条解锁状态；同一FactorId可来自多件装备，用 memo 保证一次遍历内只判定一次
---@param factorId number 词条Id
---@param totalAttributeDict table 总属性字典（用于条件判断）
---@param memo table|nil 本次遍历的判定缓存 key: FactorId
---@return boolean, string 是否解锁, 未解锁时的描述
function XDlcRelinkControl:GetFactorUnlockInfo(factorId, totalAttributeDict, memo)
    local cached = memo and memo[factorId]
    if cached then
        return cached.IsUnlock, cached.UnlockDesc
    end

    local isUnlock, unlockDesc = true, ""
    if self:CheckFactorIsConditionalFactor(factorId) then
        local satisfied, failedConditionId = self:CheckFactorConditionWithTotalAttributes(factorId, totalAttributeDict)
        if not satisfied then
            isUnlock = false
            unlockDesc = XConditionManager.GetConditionDescById(failedConditionId) or ""
        end
    end

    if memo then
        memo[factorId] = { IsUnlock = isUnlock, UnlockDesc = unlockDesc }
    end
    return isUnlock, unlockDesc
end

--- 累积单个词条到显示映射（不处理子词条），未满足条件的词条不丢弃，标记 IsUnlock=false 供UI置灰（属性计算侧仍不生效）
---@param factor XDlcRelinkEquipAttribute
---@param displayMap table<number, XDlcRelinkDisplayFactor> 显示用属性映射
---@param totalAttributeDict table 总属性字典（用于条件判断）
---@param unlockMemo table|nil 本次遍历的解锁判定缓存
function XDlcRelinkControl:AccumulateDisplayFactor(factor, displayMap, totalAttributeDict, unlockMemo)
    local isUnlock, unlockDesc = self:GetFactorUnlockInfo(factor.FactorId, totalAttributeDict, unlockMemo)
    self:AccumulateFactorLevel(factor.FactorId, factor.Level, displayMap)

    -- 条件挂在词条上而非来源装备上，同FactorId状态一致，直接覆盖
    local entry = displayMap[factor.FactorId]
    entry.IsUnlock = isUnlock
    entry.UnlockDesc = unlockDesc
end

--- 对属性映射进行排序并返回列表
---@param attributeMap table<number, XDlcRelinkDisplayFactor>
---@return XDlcRelinkDisplayFactor[]
function XDlcRelinkControl:SortEquipAttributeMap(attributeMap)
    if not attributeMap then
        return {}
    end
    local attributeList = {}
    for _, attribute in pairs(attributeMap) do
        table.insert(attributeList, attribute)
    end
    table.sort(attributeList, function(a, b)
        local orderA = self:GetFactorDescOrder(a.FactorId)
        local orderB = self:GetFactorDescOrder(b.FactorId)
        if orderA ~= orderB then
            return orderA < orderB
        end
        return a.FactorId < b.FactorId
    end)
    return attributeList
end

--- 从属性映射中筛选出等级超过上限的词条信息
---@param attributeMap table<number, XDlcRelinkDisplayFactor> key: factorId
---@return { Name:string, CurLevel:number, MaxLevel:number }[]
function XDlcRelinkControl:FilterOverflowFactors(attributeMap, targetFactorIds)
    local overflowList = {}
    for factorId, attr in pairs(attributeMap) do
        if attr.IsUnlock ~= false and (not targetFactorIds or targetFactorIds[factorId]) then
            local maxLevel = self:GetFactorDescMaxLevel(factorId)
            if maxLevel > 0 and attr.CurLevel > maxLevel then
                table.insert(overflowList, {
                    Name = self:GetFactorDescName(factorId),
                    CurLevel = attr.CurLevel,
                    MaxLevel = maxLevel,
                })
            end
        end
    end
    return overflowList
end

--- 收集指定装备的所有词条Id集合（不含子词条，子词条不参与溢出检查）
---@param equipUid number 装备Uid
---@return table<number, boolean> factorId集合
function XDlcRelinkControl:CollectEquipFactorIds(equipUid)
    local factorIds = {}

    local mainFactors = self:GetEquipAllMainFactorByUid(equipUid)
    for _, attribute in pairs(mainFactors) do
        factorIds[attribute.FactorId] = true
    end

    local attributeSlots = self:GetEquipAllDeputyFactorByUid(equipUid)
    for _, slotsValue in pairs(attributeSlots) do
        for _, attribute in pairs(slotsValue.Attributes or {}) do
            factorIds[attribute.FactorId] = true
        end
    end

    return factorIds
end

--- 检查装备穿戴后词条等级是否存在溢出
---@param characterId number 角色Id
---@param equipUids table<number, number> 装备Uid快照（含新穿戴的装备）
---@param checkEquipUid number 需要检查的装备Uid，只检查该装备里的词条是否溢出
---@return { Name:string, CurLevel:number, MaxLevel:number }[] 溢出的词条信息列表
function XDlcRelinkControl:CheckEquipFactorLevelOverflow(characterId, equipUids, checkEquipUid)
    if XTool.IsTableEmpty(equipUids) then
        return {}
    end

    local snapshot = self:GetAttributeSnapshot(characterId, equipUids)
    local targetFactorIds = XTool.IsNumberValid(checkEquipUid) and self:CollectEquipFactorIds(checkEquipUid) or nil
    return self:FilterOverflowFactors(snapshot.DisplayFactorMap, targetFactorIds)
end

--- 按协议槽号收集候选词条；随机取全池，自选仅取指定槽，同一装备内去重。
---@param absorbEquipList XDlcRelinkAbsorbEquipInfo[]
---@param materialId number
---@return XDlcRelinkEquipAttribute[], table<number, boolean>
function XDlcRelinkControl:CollectAbsorbFactorAttributes(absorbEquipList, materialId)
    local isSelfChoose = self:CheckAbsorbMaterialIsSelfChoose(materialId)
    local attributeGroups = {}
    for _, absorbEquipInfo in ipairs(absorbEquipList) do
        local equipUid = absorbEquipInfo.EquipUid
        local inheritSlotsIndex = absorbEquipInfo.InheritSlotsIndex
        if XTool.IsNumberValid(equipUid) and (not isSelfChoose or not XTool.IsTableEmpty(inheritSlotsIndex)) then
            if isSelfChoose then
                local visitedSlots = {}
                for _, slotIndex in ipairs(inheritSlotsIndex) do
                    if not visitedSlots[slotIndex] then
                        visitedSlots[slotIndex] = true
                        if slotIndex == XEnumConst.DlcRelink.MainFactorInheritSlotIndex then
                            attributeGroups[#attributeGroups + 1] = self:GetEquipAllMainFactorByUid(equipUid)
                        else
                            local slot = self:GetEquipDeputyFactorByUid(equipUid, slotIndex)
                            if slot then
                                attributeGroups[#attributeGroups + 1] = slot.Attributes
                            end
                        end
                    end
                end
            else
                attributeGroups[#attributeGroups + 1] = self:GetEquipAllMainFactorByUid(equipUid)
                for _, slot in pairs(self:GetEquipAllDeputyFactorByUid(equipUid)) do
                    attributeGroups[#attributeGroups + 1] = slot.Attributes
                end
            end
        end
    end

    local absorbAttributes, targetFactorIds = {}, {}
    for _, attributes in ipairs(attributeGroups) do
        for _, attribute in pairs(attributes) do
            absorbAttributes[#absorbAttributes + 1] = attribute
            targetFactorIds[attribute.FactorId] = true
        end
    end
    return absorbAttributes, targetFactorIds
end

--- 合并本次吸收的全部材料词条后统一检查，避免漏掉跨装备累计或条件解锁导致的溢出。
---@param characterId number 角色Id
---@param absorbEquipList XDlcRelinkAbsorbEquipInfo[] 被吸收的装备
---@param materialId number 辅料Id；随机检查全候选池，自选只检查各材料的指定槽位
---@return { Name:string, CurLevel:number, MaxLevel:number }[]
function XDlcRelinkControl:CheckAbsorbFactorLevelOverflow(characterId, absorbEquipList, materialId)
    if not XTool.IsNumberValid(characterId) or XTool.IsTableEmpty(absorbEquipList) then
        return {}
    end
    local absorbAttributes, targetFactorIds = self:CollectAbsorbFactorAttributes(absorbEquipList, materialId)
    -- 没有可继承词条时不访问穿戴装备或属性快照。
    if XTool.IsTableEmpty(absorbAttributes) then
        return {}
    end
    local equipUids = self:GetWearEquipUidsByCharacterId(characterId)
    if XTool.IsTableEmpty(equipUids) then
        return {}
    end

    local snapshot = self:GetAttributeSnapshot(characterId, equipUids)
    -- 只复制本次继承的顶层词条，后续累计等级时不修改快照缓存。
    local overflowMap = {}
    local hasConditionalFactor = false
    for factorId in pairs(targetFactorIds) do
        local entry = snapshot.DisplayFactorMap[factorId]
        if entry then
            overflowMap[factorId] = {
                FactorId = factorId,
                CurLevel = entry.CurLevel,
                IsUnlock = entry.IsUnlock,
                UnlockDesc = entry.UnlockDesc,
            }
        end
        if not hasConditionalFactor and self:CheckFactorIsConditionalFactor(factorId) then
            hasConditionalFactor = true
        end
    end

    -- 只有选中的顶层词条带条件时，才需重算吸收后的无条件属性来判断解锁。
    local baseAttributeDict = snapshot.BaseAttributeDict
    if hasConditionalFactor then
        -- 快照的 EquipAttributeMap 已含生效条件词条，不能作为条件判定的起点。
        local combinedMap = self:AccumulateEquipAttributes(equipUids)
        for _, attribute in ipairs(absorbAttributes) do
            -- 不收集、不解析条件词条；条件父词条的子词条也由此排除。
            self:FactorAddNumericAttrib(attribute, combinedMap)
        end
        baseAttributeDict = self:ComputeTotalAttributeDict(snapshot.CharacterAttributes, snapshot.LevelAttributes, snapshot.TalentAttributes, combinedMap)
    end
    local unlockMemo = {}
    for _, attribute in ipairs(absorbAttributes) do
        self:AccumulateDisplayFactor(attribute, overflowMap, baseAttributeDict, unlockMemo)
    end
    return self:FilterOverflowFactors(overflowMap)
end
--endregion

return XDlcRelinkControl
