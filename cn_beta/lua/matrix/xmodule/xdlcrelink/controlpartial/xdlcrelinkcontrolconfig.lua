---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 角色表相关

--- 获取角色配置Id
function XDlcRelinkControl:GetCharacterConfigId(characterId, styleType)
    if not XTool.IsNumberValid(characterId) or not XTool.IsNumberValid(styleType) then
        return 0
    end
    return characterId * 10 + styleType
end

--- 根据角色配置Id获取角色Id
function XDlcRelinkControl:GetCharacterIdByConfigId(configId)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.CharacterId or 0
end

function XDlcRelinkControl:GetCharacterStyleName(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.StyleName or ""
end

function XDlcRelinkControl:GetCharacterStyleIcon(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.StyleIcon or ""
end

function XDlcRelinkControl:GetCharacterStyleDesc(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.StyleDesc or ""
end

function XDlcRelinkControl:GetCharacterOccupationType(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.OccupationType or 0
end

function XDlcRelinkControl:GetCharacterIsDefaultTag(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.IsDefaultTag or 0
end

function XDlcRelinkControl:GetCharacterNpcId(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.NpcId or 0
end

function XDlcRelinkControl:GetCharacterConditionIds(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.Condition or {}
end

function XDlcRelinkControl:GetCharacterSkillIds(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.SkillIds or {}
end

function XDlcRelinkControl:GetCharacterJumpWikiId(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.JumpWikiId
end

--endregion

--region 风格和职业相关

function XDlcRelinkControl:GetCharacterOccupationName(characterId, styleType)
    local occupationType = self:GetCharacterOccupationType(characterId, styleType)
    return self:GetClientConfig("CharacterOccupationName", occupationType) or ""
end

function XDlcRelinkControl:GetCharacterOccupationIcon(characterId, styleType)
    local occupationType = self:GetCharacterOccupationType(characterId, styleType)
    return self:GetClientConfig("CharacterOccupationIcon", occupationType) or ""
end

function XDlcRelinkControl:GetCharacterOccupationIconTwo(characterId, styleType)
    local occupationType = self:GetCharacterOccupationType(characterId, styleType)
    return self:GetClientConfig("CharacterOccupationIconTwo", occupationType) or ""
end

--endregion

--region 角色属性表相关

function XDlcRelinkControl:CheckCharacterAttribExist(key)
    return self._Model:GetCharacterAttribConfig(key, true) ~= nil
end

function XDlcRelinkControl:GetCharacterAttribName(key)
    local config = self._Model:GetCharacterAttribConfig(key)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetCharacterAttribDesc(key)
    local config = self._Model:GetCharacterAttribConfig(key)
    return config and config.Desc or ""
end

function XDlcRelinkControl:GetCharacterAttribIcon(key)
    local config = self._Model:GetCharacterAttribConfig(key)
    return config and config.Icon or ""
end

function XDlcRelinkControl:GetCharacterAttribIsPercent(key)
    local config = self._Model:GetCharacterAttribConfig(key)
    return config and config.IsPercent == 1 or false
end

function XDlcRelinkControl:GetCharacterAttribOrder(key)
    local config = self._Model:GetCharacterAttribConfig(key)
    return config and config.Order or 0
end

--endregion

--region 技能描述表相关

function XDlcRelinkControl:GetSkillDescName(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetSkillDescSubtitle(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.Subtitle or ""
end

function XDlcRelinkControl:GetSkillDescDesc(id)
    local config = self._Model:GetSkillDescConfig(id)
    if not config then
        return ""
    end
    return self:_FormatSkillDescText(config.Desc, config.DescNum, config.EntryName)
end

function XDlcRelinkControl:GetSkillDescSimpleDesc(id)
    local config = self._Model:GetSkillDescConfig(id)
    if not config then
        return ""
    end
    return self:_FormatSkillDescText(config.SimpleDesc, config.SimpleDescNum, config.EntryName)
end

--- 将描述文本中的数值占位符和富文本占位符替换为实际内容
function XDlcRelinkControl:_FormatSkillDescText(desc, descNum, entryNameList)
    if string.IsNilOrEmpty(desc) then
        return ""
    end
    -- 替换数值占位符 {0}, {1}, ...
    if not string.IsNilOrEmpty(descNum) then
        local descNumSplit = string.Split(descNum, "|")
        desc = XUiHelper.FormatText(desc, table.unpack(descNumSplit))
    end
    -- 替换富文本占位符 %s
    if not XTool.IsTableEmpty(entryNameList) then
        local customRichTextDesc = self:GetClientConfig("CustomRichTextDesc")
        local richTextList = {}
        for index, entryName in pairs(entryNameList) do
            richTextList[index] = XUiHelper.FormatText(customRichTextDesc, index, entryName)
        end
        local replaceIndex = 0
        desc = desc:gsub("%%s", function()
            replaceIndex = replaceIndex + 1
            return richTextList[replaceIndex] or ""
        end)
    end
    return XUiHelper.ConvertLineBreakSymbol(desc)
end

function XDlcRelinkControl:GetSkillDescTypeDesc(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.TypeDesc or ""
end

function XDlcRelinkControl:GetSkillDescIcon(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.Icon or ""
end

function XDlcRelinkControl:GetSkillDescCd(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.Cd or 0
end

function XDlcRelinkControl:GetSkillDescBaseDamageLimit(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.BaseDamageLimit or 0
end

function XDlcRelinkControl:GetSkillDescRate(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.Rate or 0
end

function XDlcRelinkControl:GetSkillDescAttribType(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.AttribType or 0
end

function XDlcRelinkControl:GetSkillDescTags(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.Tags or {}
end

function XDlcRelinkControl:GetSkillDescEntryName(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.EntryName or {}
end

function XDlcRelinkControl:GetSkillDescEntryDesc(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.EntryDesc or {}
end

function XDlcRelinkControl:GetSkillDescVideoConfigId(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.VideoConfigId or 0
end

function XDlcRelinkControl:GetSkillDescSecondSkill(id)
    local config = self._Model:GetSkillDescConfig(id)
    return config and config.SecondSkill or {}
end

--endregion

--region 装备表相关

function XDlcRelinkControl:GetEquipName(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetEquipIcon(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.Icon or ""
end

function XDlcRelinkControl:GetEquipType(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.Type or 0
end

function XDlcRelinkControl:GetEquipCharacterUid(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.CharacterUid or 0
end

function XDlcRelinkControl:GetEquipQuality(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.Quality or 0
end

--- 装备分解获得材料的模板Id
function XDlcRelinkControl:GetEquipBreakId(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.BreakId or 0
end

function XDlcRelinkControl:GetEquipMainFactorId(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.MainFactorId or 0
end

function XDlcRelinkControl:GetEquipMainFactorLevel(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.MainFactorLevel or {}
end

function XDlcRelinkControl:GetEquipLevelWeights(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.LevelWeights or {}
end

function XDlcRelinkControl:GetEquipFactorAbility(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.FactorAbility or {}
end

function XDlcRelinkControl:GetEquipAbility(equipId)
    local config = self._Model:GetEquipConfig(equipId)
    return config and config.Ability or 0
end

-- 按品质+类型+词条Id 获取装备Id（类型 0=不限）
function XDlcRelinkControl:GetEquipIdByQualityTypeFactor(quality, equipType, factorId)
    return self._Model:GetEquipIdByQualityTypeFactor(quality, equipType, factorId)
end

-- 按品质+类型 获取词条Id列表（类型 0=不限）
function XDlcRelinkControl:GetFactorIdsByQualityType(quality, equipType)
    return self._Model:GetFactorIdsByQualityType(quality, equipType)
end

--- 获取装备副词条槽总容量，类型1在品质基础槽数上叠加额外槽数
---@param templateId number 装备模板Id
---@return number
function XDlcRelinkControl:GetEquipDeputyFactorMaxSlotCount(templateId)
    local quality = self:GetEquipQuality(templateId)
    local maxSlotCount = self:GetEquipQualityDeputyFactorNum(quality)
    if self:GetEquipType(templateId) == XEnumConst.DlcRelink.EquipType.First then
        local extraSlotCount = tonumber(self:GetConfig("CoreEquipExtraFactorSlotNum", quality)) or 0
        return maxSlotCount + extraSlotCount
    end
    return maxSlotCount
end

--endregion

--region 装备品质表相关

function XDlcRelinkControl:GetEquipQualityAssetsByEquipId(equipId)
    local quality = self:GetEquipQuality(equipId)
    return self:GetEquipQualityAssets(quality)
end

function XDlcRelinkControl:GetEquipBgQualityAssetsByEquipId(equipId)
    local quality = self:GetEquipQuality(equipId)
    return self:GetEquipBgQualityAssets(quality)
end

function XDlcRelinkControl:GetEquipQualityAssets(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.QualityAssets or ""
end

function XDlcRelinkControl:GetEquipBgQualityAssets(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.BgQualityAssets or ""
end

function XDlcRelinkControl:GetEquipQualityName(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.QualityName or ""
end

-- 品质标题
function XDlcRelinkControl:GetEquipQualityTitle(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.QualityTitle or ""
end

function XDlcRelinkControl:GetEquipQualityDeputyFactorNum(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.DeputyFactorNum or 0
end

function XDlcRelinkControl:GetEquipQualityAbsorbFactorWeight(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.AbsorbFactorWeight or 0
end

function XDlcRelinkControl:GetEquipQualityAbsorbFactorPaceMax(quality)
    local config = self._Model:GetEquipQualityConfig(quality)
    return config and config.AbsorbFactorPaceMax or 0
end

--endregion

--region 词条表相关

--- 获取词条配置Id
function XDlcRelinkControl:GetFactorConfigId(factorId, level)
    if not XTool.IsNumberValid(factorId) or not XTool.IsNumberValid(level) then
        return 0
    end
    local maxLevel = self:GetFactorDescMaxLevel(factorId)
    return factorId * 1000 + math.min(level, maxLevel)
end

function XDlcRelinkControl:GetFactorType(factorId, level)
    local configId = self:GetFactorConfigId(factorId, level)
    local config = self._Model:GetFactorConfig(configId)
    return config and config.Type or 0
end

function XDlcRelinkControl:GetFactorParams(factorId, level)
    local configId = self:GetFactorConfigId(factorId, level)
    local config = self._Model:GetFactorConfig(configId)
    return config and config.Params or {}
end

function XDlcRelinkControl:GetFactorDesc(factorId, level)
    local configId = self:GetFactorConfigId(factorId, level)
    local config = self._Model:GetFactorConfig(configId)
    return config and config.Desc or ""
end

function XDlcRelinkControl:GetFactorSkillDesc(factorId, level)
    local configId = self:GetFactorConfigId(factorId, level)
    local config = self._Model:GetFactorConfig(configId)
    return config and config.SkillDesc or ""
end

function XDlcRelinkControl:GetFactorAffectedSkillIds(factorId, level)
    local configId = self:GetFactorConfigId(factorId, level)
    local config = self._Model:GetFactorConfig(configId)
    return config and config.AffectedSkillIds or {}
end

function XDlcRelinkControl:GetFactorNewSkillIds(factorId, level)
    local configId = self:GetFactorConfigId(factorId, level)
    local config = self._Model:GetFactorConfig(configId)
    return config and config.NewSkillIds or {}
end

--endregion

--region 词条描述表相关

function XDlcRelinkControl:GetFactorDescAttributeName(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.AttributeName or ""
end

function XDlcRelinkControl:GetFactorDescAttributeDetailShowType(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.DetailShowType or 1
end

function XDlcRelinkControl:GetFactorDescName(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetFactorDescDesc(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    local desc = config and config.Desc or ""
    return XUiHelper.ConvertLineBreakSymbol(desc)
end

function XDlcRelinkControl:GetFactorDescIsPercent(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.IsPercent == 1 or false
end

function XDlcRelinkControl:GetFactorDescMaxLevel(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.MaxLevel or 0
end

function XDlcRelinkControl:GetFactorDescOrder(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.Order or 0
end

function XDlcRelinkControl:GetFactorDescAttributeType(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.AttributeType or 0
end

function XDlcRelinkControl:GetFactorDescLevelOverlyingType(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.LevelOverlyingType or 0
end

function XDlcRelinkControl:GetFactorDescConditions(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.Condition or {}
end

function XDlcRelinkControl:GetFactorDescCharacterIcon(factorId)
    local config = self._Model:GetFactorDescConfig(factorId)
    return config and config.CharacterIcon or ""
end

function XDlcRelinkControl:GetFactorDescConfigs()
    return self._Model:GetFactorDescConfigs()
end

--endregion

--region 合成表相关

--- 获取合成需要的物品Id列表
function XDlcRelinkControl:GetComposeConsumeIds(composeId)
    local config = self._Model:GetComposeConfig(composeId)
    return config and config.ConsumeIds or {}
end

--- 获取合成需要的物品数量列表
function XDlcRelinkControl:GetComposeConsumeCounts(composeId)
    local config = self._Model:GetComposeConfig(composeId)
    return config and config.ConsumeCounts or {}
end

-- 指定装备类型合成的额外消耗物品Id列表
function XDlcRelinkControl:GetComposeEquipTypeConsumeIds(composeId)
    local config = self._Model:GetComposeConfig(composeId)
    return config and config.EquipTypeConsumeIds or {}
end

-- 指定装备类型合成的额外消耗数量列表
function XDlcRelinkControl:GetComposeEquipTypeConsumeCounts(composeId)
    local config = self._Model:GetComposeConfig(composeId)
    return config and config.EquipTypeConsumeCounts or {}
end

-- 定向（指定词条）合成的额外消耗物品Id列表
function XDlcRelinkControl:GetComposeTargetingConsumeIds(composeId)
    local config = self._Model:GetComposeConfig(composeId)
    return config and config.TargetingConsumeIds or {}
end

-- 定向（指定词条）合成的额外消耗数量列表
function XDlcRelinkControl:GetComposeTargetingConsumeCounts(composeId)
    local config = self._Model:GetComposeConfig(composeId)
    return config and config.TargetingConsumeCounts or {}
end

--- 构建合成配方目标列表（按品质分组，每品质 6 项：1 随机 + 5 部位）
---@return { Quality:number, QualityTitle:string, Items:{ ComposeId:number, Quality:number, EquipType:number, EquipIcon:string, QualityAssets:string, BgQualityAssets:string, SlotTypeIcon:string, CanCompose:boolean }[] }[]
function XDlcRelinkControl:GetComposeTargetGroups()
    local groups = {}
    -- 部位图标与品质无关，仅在本次构建中缓存。
    local slotConfigs = {}
    local maxEquipSlotIndex = XEnumConst.DlcRelink.MaxEquipSlotIndex
    for _, config in pairs(self._Model:GetComposeConfigs()) do
        local quality = config.Id
        local qualityAssets = self:GetEquipQualityAssets(quality)
        local bgQualityAssets = self:GetEquipBgQualityAssets(quality)
        local items = {}
        for equipType = 0, maxEquipSlotIndex do
            local slotConfig = slotConfigs[equipType]
            if not slotConfig then
                slotConfig = {
                    EquipIcon = self:GetClientConfig("EquipComposeEquipIcon", equipType + 1),
                    SlotTypeIcon = equipType > 0 and self:GetClientConfig("EquipSlotTypeIcon", equipType) or self:GetClientConfig("EquipSlotTypeAllIcon"),
                }
                slotConfigs[equipType] = slotConfig -- 按装备类型缓存图标，供不同品质分组复用
            end
            items[equipType + 1] = {
                ComposeId = quality,
                Quality = quality,
                EquipType = equipType,
                EquipIcon = slotConfig.EquipIcon,
                QualityAssets = qualityAssets,
                BgQualityAssets = bgQualityAssets,
                SlotTypeIcon = slotConfig.SlotTypeIcon,
                CanCompose = self:CheckComposeCanCompose(quality, equipType),
            }
        end
        groups[#groups + 1] = {
            Quality = quality,
            QualityTitle = self:GetEquipQualityTitle(quality),
            Items = items,
        }
    end
    -- 按品质降序排列
    table.sort(groups, function(a, b)
        return a.Quality > b.Quality
    end)
    return groups
end

--- 检查指定合成库+部位是否可合成（持有材料可合成 ≥1）
---@param composeId number 合成库Id
---@param equipType number 装备类型（0随机不加额外消耗）
function XDlcRelinkControl:CheckComposeCanCompose(composeId, equipType)
    return self:CalculateComposeMaxCount(composeId, equipType) >= 1
end
--endregion

--region 分解表相关
function XDlcRelinkControl:GetBreakOutputId(breakId)
    local config = self._Model:GetBreakConfig(breakId)
    return config and config.OutputId or {}
end

function XDlcRelinkControl:GetBreakFixOutputCount(breakId)
    local config = self._Model:GetBreakConfig(breakId)
    return config and config.FixOutputCount or {}
end

function XDlcRelinkControl:GetBreakFactorOutputCount(breakId)
    local config = self._Model:GetBreakConfig(breakId)
    return config and config.FactorOutputCount or {}
end
--endregion

--region 教学/训练相关

function XDlcRelinkControl:GetTeachingLevelId()
    return self._Model:GetTeachingLevelId()
end

function XDlcRelinkControl:GetTrainingLevelId()
    return self._Model:GetTrainingLevelId()
end

--endregion

--region 活动表相关

-- 获取活动结束时间
function XDlcRelinkControl:GetActivityEndTime()
    local timeId = self._Model:GetActivityTimeId()
    return XFunctionManager.GetEndTimeByTimeId(timeId)
end

-- 获取活动名称
function XDlcRelinkControl:GetActivityName()
    local config = self._Model:GetActivityConfig()
    return config and config.Name or ""
end

-- 获取活动世界Id
function XDlcRelinkControl:GetActivityWorldId()
    return self._Model:GetActivityWorldId()
end

-- 获取表情轮盘最大数量
function XDlcRelinkControl:GetActivityEmojiWheelMaxCount()
    local config = self._Model:GetActivityConfig()
    return config and config.EmojiWheelMaxCount or 0
end

-- 获取活动默认签到Id
function XDlcRelinkControl:GetActivityDefaultSignId()
    local config = self._Model:GetActivityConfig()
    return config and config.DefaultSignId or 0
end

-- 获取出战角色Id列表
function XDlcRelinkControl:GetActivityBattleCharacterIds()
    local config = self._Model:GetActivityConfig()
    return config and config.BattleCharacterIds or {}
end

-- 获取视频配置Id
function XDlcRelinkControl:GetActivityVideoConfigId()
    local config = self._Model:GetActivityConfig()
    return config and config.VideoConfigId or 0
end

-- 获取提示列表
function XDlcRelinkControl:GetActivityTips()
    local config = self._Model:GetActivityConfig()
    return config and config.Tips or {}
end

-- 获取提示图标列表
function XDlcRelinkControl:GetActivityTipIcons()
    local config = self._Model:GetActivityConfig()
    return config and config.TipIcons or {}
end

--endregion

--region 章节表相关
function XDlcRelinkControl:GetChapterTimeId(chapterId)
    return self._Model:GetChapterTimeId(chapterId)
end

function XDlcRelinkControl:GetChapterConditionIds(chapterId)
    return self._Model:GetChapterConditionIds(chapterId)
end

function XDlcRelinkControl:GetChapterLevelIds(chapterId)
    return self._Model:GetChapterLevelIds(chapterId)
end

function XDlcRelinkControl:GetChapterName(chapterId)
    return self._Model:GetChapterName(chapterId)
end

function XDlcRelinkControl:GetChapterIsTutorial(chapterId)
    return self._Model:GetChapterIsTutorial(chapterId)
end
--endregion

--region 等级表相关
function XDlcRelinkControl:GetLevelName(levelId)
    return self._Model:GetLevelName(levelId)
end

function XDlcRelinkControl:GetLevelPreLevelId(levelId)
    return self._Model:GetLevelPreLevelId(levelId)
end

function XDlcRelinkControl:GetLevelChapterId(levelId)
    return self._Model:GetLevelChapterId(levelId)
end

function XDlcRelinkControl:GetLevelTimeId(levelId)
    return self._Model:GetLevelTimeId(levelId)
end

function XDlcRelinkControl:GetLevelConditionIds(levelId)
    return self._Model:GetLevelConditionIds(levelId)
end

function XDlcRelinkControl:GetLevelFirstDropIds(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.FirstDropIds or {}
end

function XDlcRelinkControl:GetLevelDropIds(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.DropIds or {}
end

function XDlcRelinkControl:GetLevelUpDropIds(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.UpDropIds or {}
end

function XDlcRelinkControl:GetLevelFirstCoin(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.FirstCoin or 0
end

function XDlcRelinkControl:GetLevelCoin(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.Coin or 0
end

function XDlcRelinkControl:GetLevelFirstGold(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.FirstGold or 0
end

function XDlcRelinkControl:GetLevelGold(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.Gold or 0
end

function XDlcRelinkControl:GetLevelAbilityLimit(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.AbilityLimit or 0
end

function XDlcRelinkControl:GetLevelLoadingTipsGroup(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.LoadingTipsGroup or 0
end

function XDlcRelinkControl:GetLevelFirstShowGroupId(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.FirstShowGroupId or 0
end

function XDlcRelinkControl:GetLevelShowGroupId(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.ShowGroupId or 0
end

function XDlcRelinkControl:GetLevelLockCharacterId(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.LockCharacterId or 0
end

function XDlcRelinkControl:GetLevelIcon(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.Icon or ""
end

function XDlcRelinkControl:GetLevelRoomIcon(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.RoomIcon or ""
end

function XDlcRelinkControl:GetLevelSkills(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.Skills or {}
end

function XDlcRelinkControl:GetLevelTrueOccupations(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.TrueOccupations or {}
end

function XDlcRelinkControl:GetLevelTutorialImage(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.TutorialImage or ""
end

function XDlcRelinkControl:GetLevelTutorialDesc(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.TutorialDesc or ""
end

function XDlcRelinkControl:GetLevelRecruitmentSelectIcon(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.RecruitmentSelectIcon or ""
end

function XDlcRelinkControl:GetLevelRecruitmentChatIcon(levelId)
    local config = self._Model:GetLevelConfig(levelId)
    return config and config.RecruitmentChatIcon or ""
end
--endregion

--region Boss技能描述表相关

function XDlcRelinkControl:GetBossSkillDescName(skillId)
    local config = self._Model:GetBossSkillDescConfig(skillId)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetBossSkillDescVideoConfigId(skillId)
    local config = self._Model:GetBossSkillDescConfig(skillId)
    return config and config.VideoConfigId or 0
end

function XDlcRelinkControl:GetBossSkillDescDesc(skillId)
    local config = self._Model:GetBossSkillDescConfig(skillId)
    local desc = config and config.Desc or ""
    return XUiHelper.ConvertLineBreakSymbol(desc)
end

function XDlcRelinkControl:GetBossSkillDescTags(skillId)
    local config = self._Model:GetBossSkillDescConfig(skillId)
    return config and config.Tags or {}
end

--endregion

--region 表情表相关

function XDlcRelinkControl:GetTextEmojiIcon(id)
    local emojiId = self:GetTextEmojiEmojiId(id)
    return XDataCenter.ChatManager.GetEmojiIcon(emojiId) or ""
end

function XDlcRelinkControl:GetTextEmojiConnotationDesc(id)
    local emojiId = self:GetTextEmojiEmojiId(id)
    return XChatConfigs.GetEmojiConnotationDesc(emojiId)
end

function XDlcRelinkControl:GetTextEmojiType(id)
    local config = self._Model:GetTextEmojiConfig(id)
    return config and config.Type or 0
end

function XDlcRelinkControl:GetTextEmojiText(id)
    local config = self._Model:GetTextEmojiConfig(id)
    return config and config.Text or ""
end

function XDlcRelinkControl:GetTextEmojiEmojiId(id)
    local config = self._Model:GetTextEmojiConfig(id)
    return config and config.EmojiId or 0
end

function XDlcRelinkControl:GetTextEmojiDefaultCanUse(id)
    local config = self._Model:GetTextEmojiConfig(id)
    return config and config.DefaultCanUse or false
end

--endregion

--region 商店任务表相关

function XDlcRelinkControl:GetShopTaskShopId(configId)
    local paramIds = self:GetShopTaskParamId(configId)
    return paramIds and paramIds[1] or 0
end

function XDlcRelinkControl:GetShopTaskType(id)
    local config = self._Model:GetShopTaskConfig(id)
    return config and config.Type or 0
end

function XDlcRelinkControl:GetShopTaskName(id)
    local config = self._Model:GetShopTaskConfig(id)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetShopTaskParamId(id)
    local config = self._Model:GetShopTaskConfig(id)
    return config and config.ParamId or {}
end

--endregion

--region 展示掉落表相关
function XDlcRelinkControl:GetShowDropIcon(id)
    local config = self._Model:GetShowDropConfig(id)
    return config and config.Icon or ""
end

function XDlcRelinkControl:GetShowDropName(id)
    local config = self._Model:GetShowDropConfig(id)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetShowDropDesc(id)
    local config = self._Model:GetShowDropConfig(id)
    return config and config.Desc or ""
end

function XDlcRelinkControl:GetShowDropQuality(id)
    local config = self._Model:GetShowDropConfig(id)
    return config and config.Quality or 0
end

function XDlcRelinkControl:GetShowDropQualityIcon(id)
    local quality = self:GetShowDropQuality(id)
    return self:GetEquipQualityAssets(quality)
end

function XDlcRelinkControl:GetShowDropBgQualityIcon(id)
    local quality = self:GetShowDropQuality(id)
    return self:GetEquipBgQualityAssets(quality)
end

--- 展示掉落排序：按品质降序，同品质Id升序
---@param showDropIds number[]
---@return number[]
function XDlcRelinkControl:SortShowDropIds(showDropIds)
    if XTool.IsTableEmpty(showDropIds) then
        return showDropIds
    end
    table.sort(showDropIds, function(a, b)
        local qualityA = self:GetShowDropQuality(a)
        local qualityB = self:GetShowDropQuality(b)
        if qualityA ~= qualityB then
            return qualityA > qualityB
        end
        return a < b
    end)
    return showDropIds
end

--- 获取展示掉落组内的掉落Id列表（Id 规则：组Id * 100 + 序号，序号从 1 连续递增，遇到缺失即停止）
---@param showGroupId number 展示掉落组Id
---@return number[]
function XDlcRelinkControl:GetShowDropIdsByGroupId(showGroupId)
    if not XTool.IsNumberValid(showGroupId) then
        return {}
    end
    local showDropIds = {}
    local baseId = showGroupId * 100
    for index = 1, 99 do
        local showDropId = baseId + index
        if not self._Model:GetShowDropConfig(showDropId, true) then
            break
        end
        showDropIds[#showDropIds + 1] = showDropId
    end
    return showDropIds
end
--endregion

--region 关卡掉落详情相关
--- 获取关卡掉落展示的装备模板Id列表和材料道具Id列表（按品质降序，同品质按Id升序）
---@param levelId number 关卡Id
---@param isFirst boolean 是否为首次掉落
---@return number[] equipTemplateIds 装备模板Id列表
---@return number[] itemIds 材料道具Id列表
function XDlcRelinkControl:GetLevelDropShowItems(levelId, isFirst)
    local dropGroupIds
    if not XTool.IsNumberValid(levelId) then
        local finalRankingId = self:GetFinalRankingId()
        dropGroupIds = self:GetFinalRankingDropGroupIds(finalRankingId)
    else
        dropGroupIds = isFirst and self:GetLevelFirstDropIds(levelId) or self:GetLevelDropIds(levelId)
    end
    if XTool.IsTableEmpty(dropGroupIds) then
        return {}, {}
    end

    local equipAddedDict = {}
    local itemAddedDict = {}
    local equipTemplateIds = {}
    local itemIds = {}

    for _, dropGroupId in ipairs(dropGroupIds) do
        local dropConfigs = self._Model:GetDropGroupConfigsByGroupId(dropGroupId)
        for _, dropConfig in ipairs(dropConfigs) do
            local rewardConfigs = self._Model:GetRewardGroupConfigsByGroupId(dropConfig.RewardGroupId)
            for _, rewardConfig in ipairs(rewardConfigs) do
                local rewardType = rewardConfig.RewardType
                local rewardId = rewardConfig.RewardId
                if rewardType == XEnumConst.DlcRelink.RewardType.Equip then
                    if XTool.IsNumberValid(rewardId) and not equipAddedDict[rewardId] then
                        equipAddedDict[rewardId] = true
                        table.insert(equipTemplateIds, rewardId)
                    end
                elseif rewardType == XEnumConst.DlcRelink.RewardType.RelinkItem then
                    if XTool.IsNumberValid(rewardId) and not itemAddedDict[rewardId] and self._Model:GetItemConfig(rewardId, true) then
                        itemAddedDict[rewardId] = true
                        table.insert(itemIds, rewardId)
                    end
                end
            end
        end
    end

    -- 按品质降序，同品质按Id升序
    table.sort(equipTemplateIds, function(a, b)
        local qualityA = self:GetEquipQuality(a)
        local qualityB = self:GetEquipQuality(b)
        if qualityA ~= qualityB then
            return qualityA > qualityB
        end
        return a < b
    end)
    table.sort(itemIds, function(a, b)
        local qualityA = self:GetItemQuality(a)
        local qualityB = self:GetItemQuality(b)
        if qualityA ~= qualityB then
            return qualityA > qualityB
        end
        return a < b
    end)

    return equipTemplateIds, itemIds
end
--endregion

--region 勋章标签表相关

function XDlcRelinkControl:GetMedalTagName(tagId)
    local config = self._Model:GetMedalTagConfig(tagId)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetMedalTagDesc(tagId)
    local config = self._Model:GetMedalTagConfig(tagId)
    local desc = config and config.Desc or ""
    return XUiHelper.ConvertLineBreakSymbol(desc)
end

--endregion

--region 百科全书相关

---@return XTableDlcRelinkWiki
function XDlcRelinkControl:GetWikiConfigById(id)
    return self._Model:GetWikiConfigById(id)
end

---@return XTableDlcRelinkWiki[]
function XDlcRelinkControl:GetWikiConfigs()
    return self._Model:GetWikiConfigs()
end

function XDlcRelinkControl:GetHasWikiBeenViewed(wikiId)
    return self._Model:GetHasWikiBeenViewed(wikiId)
end

function XDlcRelinkControl:SetWikiHasBeenViewed(wikiId)
    self._Model:SetWikiHasBeenViewed(wikiId)
end

--endregion

--region 机制教学相关

---@return XTableDlcRelinkMechanismTeach
function XDlcRelinkControl:GetMechanismTeachById(id)
    return self._Model:GetMechanismTeachById(id)
end

---@return XTableDlcRelinkMechanismTeach
function XDlcRelinkControl:GetMechanismTeachByLevelId(levelId)
    return self._Model:GetMechanismTeachByLevelId(levelId)
end

function XDlcRelinkControl:SetMechanismTeachHasBeenViewed(id)
    self._Model:SetMechanismTeachHasBeenViewed(id)
end

--endregion

--region 天赋配置表相关
--- 获取角色的天赋树Id
function XDlcRelinkControl:GetCharacterTreeId(characterId, styleType)
    local configId = self:GetCharacterConfigId(characterId, styleType)
    local config = self._Model:GetCharacterConfig(configId)
    return config and config.TreeId or 0
end

--- 获取天赋最大等级
function XDlcRelinkControl:GetTalentMaxLevel(talentId)
    local maxLevelConfig = self._Model:GetTalentMaxLevelConfig(talentId)
    return maxLevelConfig and maxLevelConfig.MaxLevel or 0
end

--- 获取天赋组配置Id列表
function XDlcRelinkControl:GetTalentGroupNodeIds(groupId)
    local nodeConfig = self._Model:GetTalentGroupNodeConfig(groupId)
    return nodeConfig and nodeConfig.NodeIds or {}
end

--- 获取天赋数配置Id列表
function XDlcRelinkControl:GetTalentTreeNodeIds(treeId)
    local nodeConfig = self._Model:GetTalentTreeNodeConfig(treeId)
    return nodeConfig and nodeConfig.NodeIds or {}
end

--- 获取天赋名称
function XDlcRelinkControl:GetTalentName(talentId, level)
    if not level then
        level = 1
    end
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.Name or ""
end

function XDlcRelinkControl:GetTalentIcon(talentId, level)
    if not level then
        level = 1
    end
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.Icon or ""
end

-- 获取天赋左上角小图标
function XDlcRelinkControl:GetTalentCornerIcon(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level or 1)
    return config and config.CornerIcon or ""
end

function XDlcRelinkControl:GetTalentBottomType(talentId, level)
    if not level then
        level = 1
    end
    local config = self._Model:GetTalentConfig(talentId, level)
    local btnType = config and config.BottomType
    return XTool.IsNumberValid(btnType) and btnType or 1
end

--- 获取天赋指定等级的效果描述
function XDlcRelinkControl:GetTalentDesc(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    local desc = config and config.Desc or ""
    return XUiHelper.ConvertLineBreakSymbol(desc)
end

--- 获取天赋指定等级的评分
function XDlcRelinkControl:GetTalentScore(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.Score or 0
end

--- 获取天赋指定等级激活条件
function XDlcRelinkControl:GetTalentConditionId(talentId, level)
    if not level then
        level = 1
    end
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.Condition or 0
end

--- 获取天赋指定等级激活消耗的天赋点
function XDlcRelinkControl:GetTalentUsePoint(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.UsePoint or 0
end

--- 获取天赋指定等级激活消耗的金币
function XDlcRelinkControl:GetTalentUseCoin(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.UseCoin or 0
end

--- 获取天赋指定等级激活消耗的道具Id列表
function XDlcRelinkControl:GetTalentUseItemIds(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.UseItemIds or {}
end

--- 获取天赋指定等级激活消耗的道具数量列表
function XDlcRelinkControl:GetTalentUseItemCounts(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.UseItemCounts or {}
end

function XDlcRelinkControl:GetTalentVideoConfigId(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.VideoConfigId or 0
end

function XDlcRelinkControl:GetTalentImage(talentId, level)
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.Image or ""
end

--- 获取互斥天赋
function XDlcRelinkControl:GetTalentExclusive(talentId, level)
    if not level then
        level = 1
    end
    local config = self._Model:GetTalentConfig(talentId, level)
    return config and config.ExclusiveTalent or 0
end

function XDlcRelinkControl:GetTalentGroupTalentId(id)
    local config = self._Model:GetTalentGroupConfig(id)
    return config and config.TalentId or 0
end

function XDlcRelinkControl:GetTalentGroupPreTalentId(id)
    local config = self._Model:GetTalentGroupConfig(id)
    return config and config.PreTalentId or 0
end

function XDlcRelinkControl:GetTalentGroupPov(id)
    local config = self._Model:GetTalentGroupConfig(id)
    return config and config.Pov or 0
end

function XDlcRelinkControl:GetTalentTreeTalentGroup(id)
    local config = self._Model:GetTalentTreeConfig(id)
    return config and config.TalentGroup or {}
end

function XDlcRelinkControl:GetTalentTreeUnlockPoint(id)
    local config = self._Model:GetTalentTreeConfig(id)
    return config and config.UnlockPoint or {}
end
--endregion

--region 角色等级配置表相关
--- 获取角色升至指定等级所需经验
function XDlcRelinkControl:GetCharacterLevelExp(characterId, level)
    local config = self._Model:GetCharacterLevelConfig(characterId, level)
    return config and config.Exp or 0
end

--- 获取角色升至指定等级获得的天赋点
function XDlcRelinkControl:GetCharacterLevelTalentPoint(characterId, level)
    local config = self._Model:GetCharacterLevelConfig(characterId, level)
    return config and config.TalentPoint or 0
end

--- 获取角色指定等级的升级条件Id
function XDlcRelinkControl:GetCharacterLevelConditionId(characterId, level)
    local config = self._Model:GetCharacterLevelConfig(characterId, level)
    return config and config.Condition or 0
end

--- 获取角色指定等级的属性名列表
function XDlcRelinkControl:GetCharacterLevelAttributeNames(characterId, level)
    local config = self._Model:GetCharacterLevelConfig(characterId, level)
    return config and config.AttributeNames or {}
end

--- 获取角色指定等级的属性值列表
function XDlcRelinkControl:GetCharacterLevelAttributeValues(characterId, level)
    local config = self._Model:GetCharacterLevelConfig(characterId, level)
    return config and config.AttributeValues or {}
end

--- 获取角色最大等级
function XDlcRelinkControl:GetCharacterMaxLevel(characterId)
    local maxLevelConfig = self._Model:GetCharacterMaxLevelConfig(characterId)
    return maxLevelConfig and maxLevelConfig.MaxLevel or 0
end
--endregion

--region 道具配置相关
--- 获取物品名称
function XDlcRelinkControl:GetItemName(itemId)
    local config = self._Model:GetItemConfig(itemId)
    return config and config.Name or ""
end

--- 获取物品图标
function XDlcRelinkControl:GetItemIcon(itemId)
    local config = self._Model:GetItemConfig(itemId)
    return config and config.Icon or ""
end

--- 获取道具描述
function XDlcRelinkControl:GetItemDesc(itemId)
    local config = self._Model:GetItemConfig(itemId)
    local desc = config and config.Desc or ""
    return XUiHelper.ConvertLineBreakSymbol(desc)
end

--- 获取道具品质
function XDlcRelinkControl:GetItemQuality(itemId)
    local config = self._Model:GetItemConfig(itemId)
    return config and config.Quality or 0
end

--- 获取道具最大数量
function XDlcRelinkControl:GetItemMaxCount(itemId)
    local config = self._Model:GetItemConfig(itemId)
    return config and config.MaxCount or 0
end

--- 获取道具参数列表
function XDlcRelinkControl:GetItemParams(itemId)
    local config = self._Model:GetItemConfig(itemId)
    return config and config.Params or {}
end
--endregion

--region 配置表相关

function XDlcRelinkControl:GetConfig(key, index)
    if not index then
        index = 1
    end
    return self._Model:GetConfig(key, index)
end

--- 仓库装备上限
function XDlcRelinkControl:GetEquipBgMaxNum()
    local num = self:GetConfig("EquipMaxNum")
    return tonumber(num) or 0
end

--- 装备预设套装数量上限
function XDlcRelinkControl:GetEquipPresetMaxNum()
    local num = self:GetConfig("EquipPresetMaxNum")
    return tonumber(num) or 0
end

--- 装备预设套装命名长度上限
function XDlcRelinkControl:GetEquipPresetNameMaxLength()
    local num = self:GetConfig("EquipPresetNameMaxLength")
    return tonumber(num) or 0
end

--- 预设套装ID由此值开始，且被置顶的预设套装的ID也会被设置为此值
function XDlcRelinkControl:GetEquipPresetBeginId()
    local num = self:GetConfig("EquipPresetBeginId")
    return tonumber(num) or 0
end

---定向合成出现条件（返回值是string[]需要转成number[]）
function XDlcRelinkControl:GetTargetingComposeConsumeConditionIds()
    return self._Model:GetConfigParams("TargetingComposeConsumeConditionIds")
end

--- 不同品质装备移除词条需要消耗的物品数量
function XDlcRelinkControl:GetRemoveFactorConsumeCounts(quality)
    local countList = self._Model:GetConfigParams("RemoveFactorConsumeCounts")
    local num = countList and countList[quality] or 0
    return tonumber(num) or 0
end

--- 删除词条时消耗的物品Id
function XDlcRelinkControl:GetRemoveFactorConsumeId()
    local num = self:GetConfig("RemoveFactorConsumeId")
    return tonumber(num) or 0
end

--- 不同品质装备吸收时需要消耗的物品数量
function XDlcRelinkControl:GetAbsorbFactorConsumeCounts(quality)
    local countList = self._Model:GetConfigParams("AbsorbConsumeCounts")
    local num = countList and countList[quality] or 0
    return tonumber(num) or 0
end

--- 终盘 Rank 开放时间 TimeId
function XDlcRelinkControl:GetFinalRankingOpenTimeId()
    return self._Model:GetFinalRankingOpenTimeId()
end

--- 终盘 Rank开放通用条件 Id 列表（返回值是string[]需要转成number[]）
function XDlcRelinkControl:GetFinalRankingOpenConditionIds()
    return self._Model:GetFinalRankingOpenConditionIds()
end

--- 终盘Rank备战倒计时秒数
function XDlcRelinkControl:GetFinalRankingPrepCountdownSeconds()
    local num = self:GetConfig("FinalRankingPrepCountdownSeconds")
    return tonumber(num) or 0
end

--- 终盘Rank积分上限
function XDlcRelinkControl:GetFinalRankingScoreUpperLimit()
    local num = self:GetConfig("FinalRankingScoreUpperLimit")
    return tonumber(num) or 0
end

--- 终盘Rank投票倒计时秒数
function XDlcRelinkControl:GetFinalRankingVoteCountdownSeconds()
    local num = self:GetConfig("FinalRankingVoteCountdownSeconds")
    return tonumber(num) or 0
end

function XDlcRelinkControl:GetFinalRankDropUpTimes()
    local num = self:GetConfig("FinalRankDropUpTimes")
    return tonumber(num) or 0
end

function XDlcRelinkControl:GetCasualDropUpTimes()
    local num = self:GetConfig("CasualDropUpTimes")
    return tonumber(num) or 0
end

--endregion

--region 客户端配置表相关

function XDlcRelinkControl:GetClientConfig(key, index)
    if not index then
        index = 1
    end
    return self._Model:GetClientConfig(key, index)
end

function XDlcRelinkControl:GetTonumberClientConfig(key, index)
    if not index then
        index = 1
    end
    return self._Model:GetTonumberClientConfig(key, index)
end

function XDlcRelinkControl:GetClientConfigParams(key)
    return self._Model:GetClientConfigParams(key)
end

--endregion

--region 段位表相关
--- 升到该段位所需积分
function XDlcRelinkControl:GetFinalRankingRankScore(rankId, noTips)
    local config = self._Model:GetFinalRankingConfig(rankId, noTips)
    return config and config.RankScore or 0
end

function XDlcRelinkControl:GetFinalRankingIcon(rankId)
    local config = self._Model:GetFinalRankingConfig(rankId)
    return config and config.Icon or ""
end

function XDlcRelinkControl:GetFinalRankingDropGroupIds(rankId)
    local config = self._Model:GetFinalRankingConfig(rankId)
    return config and config.DropGroupIds or {}
end

function XDlcRelinkControl:GetFinalRankingShowGroupIds(rankId)
    local config = self._Model:GetFinalRankingConfig(rankId)
    return config and config.ShowGroupIds or {}
end
--endregion

--region 段位节点表相关
function XDlcRelinkControl:GetFinalRankingNodeType(nodeId)
    local config = self._Model:GetFinalRankingNodeConfig(nodeId)
    return config and config.NodeType or XEnumConst.DlcRelink.FinalRankingNodeType.Open
end
--endregion

--region 招募配置
function XDlcRelinkControl:GetRecruitmentTextMaxLength()
    return CS.XGame.Config:GetInt("AnnounceRecruitTitleLimit")
end

function XDlcRelinkControl:GetRecruitmentCooldownDuration()
    return CS.XGame.Config:GetInt("AnnounceRecruitCdSec")
end
--endregion

return XDlcRelinkControl
