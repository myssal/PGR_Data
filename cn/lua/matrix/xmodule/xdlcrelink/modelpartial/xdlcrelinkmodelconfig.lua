---@type XDlcRelinkModel
local XDlcRelinkModel = XClassPartial('XDlcRelinkModel')

--=============
--配置表枚举
--ReadFunc : 读取表格的方法，默认为XConfigUtil.ReadType.Int
--DirPath : 读取的文件夹类型XConfigUtil.DirectoryType，默认是Share
--Identifier : 读取表格的主键名，默认为Id
--TableDefinedName : 表定于名，默认同表名
--CacheType : 配置表缓存方式，默认XConfigUtil.CacheType.Private
--=============
local DlcRelinkTableKey = {
    DlcRelinkActivity = { CacheType = XConfigUtil.CacheType.Normal },
    DlcRelinkChapter = {
        Identifier = "ChapterId",
        CacheType = XConfigUtil.CacheType.Normal,
    },
    DlcRelinkCharacter = { CacheType = XConfigUtil.CacheType.Normal },
    DlcRelinkCharacterLevel = {},
    DlcRelinkCharacterMaxLevel = {
        Identifier = "CharacterId",
        DirPath = XConfigUtil.DirectoryType.Client,
    },
    DlcRelinkLevel = {
        Identifier = "LevelId",
        CacheType = XConfigUtil.CacheType.Normal,
    },
    DlcRelinkDropGroup = {},
    DlcRelinkRewardGroup = {},
    DlcRelinkEquip = {},
    DlcRelinkEquipQuality = { Identifier = "Quality", },
    DlcRelinkFactor = {},
    DlcRelinkFactorDesc = {},
    DlcRelinkCompose = {},
    DlcRelinkComposePool = {},
    DlcRelinkBreak = { Identifier = "BreakId", },
    DlcRelinkTextEmoji = {},
    DlcRelinkConfig = {
        CacheType = XConfigUtil.CacheType.Normal,
        ReadFunc = XConfigUtil.ReadType.String,
        Identifier = "Key",
    },
    DlcRelinkBossSkillDesc = { DirPath = XConfigUtil.DirectoryType.Client, },
    DlcRelinkMedalTag = {
        DirPath = XConfigUtil.DirectoryType.Client,
    },
    DlcRelinkSummaryFactor = {
        DirPath = XConfigUtil.DirectoryType.Client,
        CacheType = XConfigUtil.CacheType.Private,
    },
    DlcRelinkCharacterAttrib = {
        ReadFunc = XConfigUtil.ReadType.String,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Key",
    },
    DlcRelinkSkillDesc = {
        DirPath = XConfigUtil.DirectoryType.Client,
    },
    DlcRelinkShopTask = {
        DirPath = XConfigUtil.DirectoryType.Client,
        CacheType = XConfigUtil.CacheType.Normal,
    },
    DlcRelinkShowDrop = {
        DirPath = XConfigUtil.DirectoryType.Client,
    },
    DlcRelinkClientConfig = {
        CacheType = XConfigUtil.CacheType.Normal,
        ReadFunc = XConfigUtil.ReadType.String,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Key",
    },
    DlcRelinkWiki = {},
    DlcRelinkMechanismTeach = { DirPath = XConfigUtil.DirectoryType.Client },
    DlcRelinkItem = {},
    DlcRelinkAbsorbMaterialEffect = {},
    DlcRelinkTalent = {},
    DlcRelinkTalentMaxLevel = {
        Identifier = "TalentId",
        DirPath = XConfigUtil.DirectoryType.Client,
    },
    DlcRelinkTalentGroup = {},
    DlcRelinkTalentGroupNode = { Identifier = "TalentGroup", },
    DlcRelinkTalentTree = {},
    DlcRelinkTalentTreeNode = { Identifier = "TreeId", },
    DlcRelinkFinalRanking = {
        Identifier = "RankId",
        CacheType = XConfigUtil.CacheType.Normal,
    },
    DlcRelinkFinalRankingNode = {
        Identifier = "NodeId",
        CacheType = XConfigUtil.CacheType.Normal,
    },
    DlcRelinkLoadingTips = { DirPath = XConfigUtil.DirectoryType.Client, },
}

function XDlcRelinkModel:OnInitConfig()
    self._ConfigUtil:InitConfigByTableKey("DlcWorld/DlcRelink", DlcRelinkTableKey)
end

function XDlcRelinkModel:ConfigClearPrivate()
    self._EquipQualityTypeFactorDict = nil
    self._EquipQualityTypeFactorList = nil
    self._NormalChapterIds = nil
    self._TrainingChapterIds = nil
    self._TeachingLevelId = nil
    self._TrainingLevelId = nil
    self._ItemTypeItemIds = nil
    self._SortedItemTypes = nil
    self._FinalRankingSortedIds = nil
    self._LoadingTipsGroupDict = nil
    self._DropGroupConfigDict = nil
    self._RewardGroupConfigDict = nil
    self._DefaultCharacterConfigs = nil
end

--region 活动表相关

---@return XTableDlcRelinkActivity
function XDlcRelinkModel:GetActivityConfig()
    local curActivityId = self:GetActivityId()
    if not XTool.IsNumberValid(curActivityId) then
        return nil
    end
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkActivity, curActivityId)
end

--- 获取活动时间Id
function XDlcRelinkModel:GetActivityTimeId()
    local config = self:GetActivityConfig()
    return config and config.TimeId or 0
end

function XDlcRelinkModel:GetActivityWorldId()
    local config = self:GetActivityConfig()
    return config and config.WorldId or 0
end

--- 获取活动正常章节Id列表（非教学/训练章节）
function XDlcRelinkModel:GetActivityNormalChapterIds()
    if self._NormalChapterIds then
        return self._NormalChapterIds
    end
    local config = self:GetActivityConfig()
    if not config or not config.ChapterIds then
        return {}
    end
    self._NormalChapterIds = {}
    for _, chapterId in ipairs(config.ChapterIds) do
        if not self:GetChapterIsTutorial(chapterId) then
            table.insert(self._NormalChapterIds, chapterId)
        end
    end
    return self._NormalChapterIds
end

--- 获取活动训练章节Id列表（IsTutorial 章节）
function XDlcRelinkModel:GetActivityTrainingChapterIds()
    if self._TrainingChapterIds then
        return self._TrainingChapterIds
    end
    local config = self:GetActivityConfig()
    if not config or not config.ChapterIds then
        return {}
    end
    self._TrainingChapterIds = {}
    for _, chapterId in ipairs(config.ChapterIds) do
        if self:GetChapterIsTutorial(chapterId) then
            table.insert(self._TrainingChapterIds, chapterId)
        end
    end
    return self._TrainingChapterIds
end

--endregion

--region 章节表相关
---@return XTableDlcRelinkChapter[]
function XDlcRelinkModel:GetChapterConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkChapter)
end

---@return XTableDlcRelinkChapter
function XDlcRelinkModel:GetChapterConfig(chapterId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkChapter, chapterId)
end

function XDlcRelinkModel:GetChapterTimeId(chapterId)
    local config = self:GetChapterConfig(chapterId)
    return config and config.TimeId or 0
end

function XDlcRelinkModel:GetChapterConditionIds(chapterId)
    local config = self:GetChapterConfig(chapterId)
    return config and config.Condition or {}
end

function XDlcRelinkModel:GetChapterLevelIds(chapterId)
    local config = self:GetChapterConfig(chapterId)
    return config and config.LevelIds or {}
end

function XDlcRelinkModel:GetChapterName(chapterId)
    local config = self:GetChapterConfig(chapterId)
    return config and config.Name or ""
end

function XDlcRelinkModel:GetChapterIsTutorial(chapterId)
    local config = self:GetChapterConfig(chapterId)
    return config and config.IsTutorial or false
end

function XDlcRelinkModel:CheckChapterUnlock(chapterId)
    if not XTool.IsNumberValid(chapterId) then
        return false, ""
    end

    local timeId = self:GetChapterTimeId(chapterId)
    if timeId > 0 and not XFunctionManager.CheckInTimeByTimeId(timeId) then
        return false, string.format(self:GetClientConfig("ChapterNotOpenDesc", 1), self:GetChapterName(chapterId))
    end

    local conditionIds = self:GetChapterConditionIds(chapterId)
    for _, conditionId in ipairs(conditionIds) do
        if conditionId > 0 then
            local isOpen, desc = XConditionManager.CheckCondition(conditionId)
            if not isOpen then
                return false, desc
            end
        end
    end
    return true, ""
end

--endregion

--region 角色表相关

--- 同一角色的各风格共用默认记录上的外观
---@return XTableDlcRelinkCharacter
function XDlcRelinkModel:GetDefaultCharacterConfig(characterId)
    if not self._DefaultCharacterConfigs then
        self._DefaultCharacterConfigs = {}
        for _, config in pairs(self:GetCharacterConfigs()) do
            if config.IsDefaultTag then
                self._DefaultCharacterConfigs[config.CharacterId] = config
            end
        end
    end
    return self._DefaultCharacterConfigs[characterId]
end

---@return XTableDlcRelinkCharacter[]
function XDlcRelinkModel:GetCharacterConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkCharacter)
end

---@return XTableDlcRelinkCharacter
function XDlcRelinkModel:GetCharacterConfig(id, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkCharacter, id, noTips)
end

--endregion

--region 角色等级表相关
--- 角色等级配置Id = CharacterId * 100 + Level
function XDlcRelinkModel:GetCharacterLevelConfigId(characterId, level)
    if not XTool.IsNumberValid(characterId) or not XTool.IsNumberValid(level) then
        return 0
    end
    return characterId * 100 + level
end

---@return XTableDlcRelinkCharacterLevel[]
function XDlcRelinkModel:GetCharacterLevelConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkCharacterLevel)
end

--- 通过 CharacterId + Level 获取角色等级配置
---@return XTableDlcRelinkCharacterLevel
function XDlcRelinkModel:GetCharacterLevelConfig(characterId, level)
    local configId = self:GetCharacterLevelConfigId(characterId, level)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkCharacterLevel, configId)
end

---@return XTableDlcRelinkCharacterMaxLevel
function XDlcRelinkModel:GetCharacterMaxLevelConfig(characterId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkCharacterMaxLevel, characterId)
end
--endregion

--region 等级表相关

---@return XTableDlcRelinkLevel[]
function XDlcRelinkModel:GetLevelConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkLevel)
end

---@return XTableDlcRelinkLevel
function XDlcRelinkModel:GetLevelConfig(levelId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkLevel, levelId)
end

function XDlcRelinkModel:GetLevelName(levelId)
    local config = self:GetLevelConfig(levelId)
    return config and config.Name or ""
end

function XDlcRelinkModel:GetLevelPreLevelId(levelId)
    local config = self:GetLevelConfig(levelId)
    return config and config.PreLevelId or 0
end

function XDlcRelinkModel:GetLevelChapterId(levelId)
    local config = self:GetLevelConfig(levelId)
    return config and config.ChapterId or 0
end

function XDlcRelinkModel:GetLevelTimeId(levelId)
    local config = self:GetLevelConfig(levelId)
    return config and config.TimeId or 0
end

function XDlcRelinkModel:GetLevelConditionIds(levelId)
    local config = self:GetLevelConfig(levelId)
    return config and config.Condition or {}
end

--- 检查等级是否解锁
function XDlcRelinkModel:CheckLevelUnlock(levelId)
    if not XTool.IsNumberValid(levelId) then
        return false, ""
    end

    local preLevelId = self:GetLevelPreLevelId(levelId)
    if preLevelId > 0 and not self:CheckLevelPassed(preLevelId) then
        return false, string.format(self:GetClientConfig("LevelUnlockDesc", 1), self:GetLevelName(preLevelId))
    end

    local timeId = self:GetLevelTimeId(levelId)
    if timeId > 0 and not XFunctionManager.CheckInTimeByTimeId(timeId) then
        local remainTime = XFunctionManager.GetStartTimeByTimeId(timeId) - XTime.GetServerNowTimestamp()
        if remainTime > 0 then
            return false, string.format(self:GetClientConfig("LevelUnlockDesc", 2), XUiHelper.GetTime(remainTime, XUiHelper.TimeFormatType.MOE_WAR))
        end
        return false, ""
    end

    local conditionIds = self:GetLevelConditionIds(levelId)
    for _, conditionId in ipairs(conditionIds) do
        if conditionId > 0 then
            local isOpen, desc = XConditionManager.CheckCondition(conditionId)
            if not isOpen then
                return false, desc
            end
        end
    end
    return true, ""
end

--endregion

--region 掉落组表相关
---@return XTableDlcRelinkDropGroup[]
function XDlcRelinkModel:GetDropGroupConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkDropGroup)
end

---@return XTableDlcRelinkDropGroup
function XDlcRelinkModel:GetDropGroupConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkDropGroup, id)
end

---@return table<number, XTableDlcRelinkDropGroup[]>
function XDlcRelinkModel:GetDropGroupConfigDict()
    if self._DropGroupConfigDict then
        return self._DropGroupConfigDict
    end
    self._DropGroupConfigDict = {}
    for _, config in pairs(self:GetDropGroupConfigs()) do
        local groupId = config.DropGroupId
        if XTool.IsNumberValid(groupId) then
            self._DropGroupConfigDict[groupId] = self._DropGroupConfigDict[groupId] or {}
            table.insert(self._DropGroupConfigDict[groupId], config)
        end
    end
    return self._DropGroupConfigDict
end

--- 获取指定 DropGroupId 下的所有掉落组配置
---@return XTableDlcRelinkDropGroup[]
function XDlcRelinkModel:GetDropGroupConfigsByGroupId(dropGroupId)
    return self:GetDropGroupConfigDict()[dropGroupId] or {}
end
--endregion

--region 奖励组表相关
---@return XTableDlcRelinkRewardGroup[]
function XDlcRelinkModel:GetRewardGroupConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkRewardGroup)
end

---@return XTableDlcRelinkRewardGroup
function XDlcRelinkModel:GetRewardGroupConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkRewardGroup, id)
end

---@return table<number, XTableDlcRelinkRewardGroup[]>
function XDlcRelinkModel:GetRewardGroupConfigDict()
    if self._RewardGroupConfigDict then
        return self._RewardGroupConfigDict
    end
    self._RewardGroupConfigDict = {}
    for _, config in pairs(self:GetRewardGroupConfigs()) do
        local groupId = config.RewardGroupId
        if XTool.IsNumberValid(groupId) then
            self._RewardGroupConfigDict[groupId] = self._RewardGroupConfigDict[groupId] or {}
            table.insert(self._RewardGroupConfigDict[groupId], config)
        end
    end
    return self._RewardGroupConfigDict
end

--- 获取指定 RewardGroupId 下的所有奖励组配置
---@return XTableDlcRelinkRewardGroup[]
function XDlcRelinkModel:GetRewardGroupConfigsByGroupId(rewardGroupId)
    return self:GetRewardGroupConfigDict()[rewardGroupId] or {}
end
--endregion

--region 装备表相关

---@return XTableDlcRelinkEquip[]
function XDlcRelinkModel:GetEquipConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkEquip)
end

---@return XTableDlcRelinkEquip
function XDlcRelinkModel:GetEquipConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkEquip, id)
end

-- 构建装备索引：[品质][类型][词条Id]=装备Id，[品质][类型]=词条Id列表
function XDlcRelinkModel:InitEquipQualityTypeFactorIndex()
    if self._EquipQualityTypeFactorDict then
        return
    end
    self._EquipQualityTypeFactorDict = {}
    self._EquipQualityTypeFactorList = {}

    for _, config in pairs(self:GetEquipConfigs()) do
        local factorId = config.MainFactorId
        if XTool.IsNumberValid(factorId) then
            local quality = config.Quality
            local equipType = config.Type
            self._EquipQualityTypeFactorDict[quality] = self._EquipQualityTypeFactorDict[quality] or {}
            self._EquipQualityTypeFactorDict[quality][equipType] = self._EquipQualityTypeFactorDict[quality][equipType] or {}
            -- 同品质同类型同词条保留首个
            if not self._EquipQualityTypeFactorDict[quality][equipType][factorId] then
                self._EquipQualityTypeFactorDict[quality][equipType][factorId] = config.Id
                self._EquipQualityTypeFactorList[quality] = self._EquipQualityTypeFactorList[quality] or {}
                self._EquipQualityTypeFactorList[quality][equipType] = self._EquipQualityTypeFactorList[quality][equipType] or {}
                table.insert(self._EquipQualityTypeFactorList[quality][equipType], factorId)
            end
        end
    end
end

-- 按品质+类型+词条Id 获取装备Id（类型 0=不限，1~5=指定）
function XDlcRelinkModel:GetEquipIdByQualityTypeFactor(quality, equipType, factorId)
    if not XTool.IsNumberValid(quality) or not XTool.IsNumberValid(factorId) then
        return nil
    end
    self:InitEquipQualityTypeFactorIndex()
    local qualityDict = self._EquipQualityTypeFactorDict[quality]
    if not qualityDict then
        return nil
    end
    if XTool.IsNumberValid(equipType) then
        return qualityDict[equipType] and qualityDict[equipType][factorId] or nil
    end
    -- 不限类型：遍历所有类型
    for _, typeDict in pairs(qualityDict) do
        if typeDict[factorId] then
            return typeDict[factorId]
        end
    end
    return nil
end

-- 按品质+类型 获取词条Id列表（类型 0=不限，汇总去重）
function XDlcRelinkModel:GetFactorIdsByQualityType(quality, equipType)
    if not XTool.IsNumberValid(quality) then
        return {}
    end
    self:InitEquipQualityTypeFactorIndex()
    local qualityList = self._EquipQualityTypeFactorList[quality]
    if not qualityList then
        return {}
    end
    if XTool.IsNumberValid(equipType) then
        return qualityList[equipType] or {}
    end
    -- 不限类型：汇总所有类型并去重
    local result = {}
    local added = {}
    for _, factorIds in pairs(qualityList) do
        for _, factorId in ipairs(factorIds) do
            if not added[factorId] then
                added[factorId] = true
                result[#result + 1] = factorId
            end
        end
    end
    return result
end

--endregion

--region 装备品质表相关

---@return XTableDlcRelinkEquipQuality[]
function XDlcRelinkModel:GetEquipQualityConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkEquipQuality)
end

---@return XTableDlcRelinkEquipQuality
function XDlcRelinkModel:GetEquipQualityConfig(quality)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkEquipQuality, quality)
end

--endregion

--region 词条表相关

---@return XTableDlcRelinkFactor[]
function XDlcRelinkModel:GetFactorConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkFactor)
end

---@return XTableDlcRelinkFactor
function XDlcRelinkModel:GetFactorConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkFactor, id)
end

--endregion

--region 词条描述表相关

---@return XTableDlcRelinkFactorDesc[]
function XDlcRelinkModel:GetFactorDescConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkFactorDesc)
end

---@return XTableDlcRelinkFactorDesc
function XDlcRelinkModel:GetFactorDescConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkFactorDesc, id)
end

--endregion

--region 合成表相关

---@return XTableDlcRelinkCompose[]
function XDlcRelinkModel:GetComposeConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkCompose)
end

---@return XTableDlcRelinkCompose
function XDlcRelinkModel:GetComposeConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkCompose, id)
end

--endregion

--region 合成池表相关

---@return XTableDlcRelinkComposePool[]
function XDlcRelinkModel:GetComposePoolConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkComposePool)
end

---@return XTableDlcRelinkComposePool
function XDlcRelinkModel:GetComposePoolConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkComposePool, id)
end

--endregion

--region 分解表相关

---@return XTableDlcRelinkBreak[]
function XDlcRelinkModel:GetBreakConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkBreak)
end

---@return XTableDlcRelinkBreak
function XDlcRelinkModel:GetBreakConfig(breakId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkBreak, breakId)
end

--endregion

--region 表情表相关

---@return XTableDlcRelinkTextEmoji[]
function XDlcRelinkModel:GetTextEmojiConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkTextEmoji)
end

---@return XTableDlcRelinkTextEmoji
function XDlcRelinkModel:GetTextEmojiConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkTextEmoji, id)
end

--endregion

--region Boss技能描述表相关

---@return XTableDlcRelinkBossSkillDesc[]
function XDlcRelinkModel:GetBossSkillDescConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkBossSkillDesc)
end

---@return XTableDlcRelinkBossSkillDesc
function XDlcRelinkModel:GetBossSkillDescConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkBossSkillDesc, id)
end

--endregion

--region 勋章标签表相关

---@return XTableDlcRelinkMedalTag[]
function XDlcRelinkModel:GetMedalTagConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkMedalTag)
end

---@return XTableDlcRelinkMedalTag
function XDlcRelinkModel:GetMedalTagConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkMedalTag, id)
end

---@return XTableDlcRelinkSummaryFactor
function XDlcRelinkModel:GetDlcRelinkSummaryFactorConfig(id, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkSummaryFactor, id, noTips)
end

--endregion

--region 角色属性表相关

---@return XTableDlcRelinkCharacterAttrib[]
function XDlcRelinkModel:GetCharacterAttribConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkCharacterAttrib)
end

---@return XTableDlcRelinkCharacterAttrib
function XDlcRelinkModel:GetCharacterAttribConfig(key, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkCharacterAttrib, key, noTips)
end

--endregion

--region 技能描述表相关

---@return XTableDlcRelinkSkillDesc[]
function XDlcRelinkModel:GetSkillDescConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkSkillDesc)
end

---@return XTableDlcRelinkSkillDesc
function XDlcRelinkModel:GetSkillDescConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkSkillDesc, id)
end

--endregion

--region 商店任务表相关

---@return XTableDlcRelinkShopTask[]
function XDlcRelinkModel:GetShopTaskConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkShopTask)
end

---@return XTableDlcRelinkShopTask
function XDlcRelinkModel:GetShopTaskConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkShopTask, id)
end

--endregion

--region 展示掉落表相关
---@return XTableDlcRelinkShowDrop[]
function XDlcRelinkModel:GetShowDropConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkShowDrop)
end

---@return XTableDlcRelinkShowDrop
function XDlcRelinkModel:GetShowDropConfig(id, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkShowDrop, id, noTips)
end
--endregion

--region 配置表相关

function XDlcRelinkModel:GetConfig(key, index)
    local config = self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkConfig, key)
    if not config then
        return nil
    end
    return config.Param and config.Param[index]
end

function XDlcRelinkModel:GetConfigParams(key)
    ---@type XTableDlcRelinkConfig
    local config = self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkConfig, key)
    if not config then
        return nil
    end
    return config.Param
end

--- 终盘 Rank 开放时间 TimeId
function XDlcRelinkModel:GetFinalRankingOpenTimeId()
    local num = self:GetConfig("FinalRankingOpenTimeId", 1)
    return tonumber(num) or 0
end

--- 终盘 Rank开放通用条件 Id 列表（返回值是string[]需要转成number[]）
function XDlcRelinkModel:GetFinalRankingOpenConditionIds()
    return self:GetConfigParams("FinalRankingOpenCondition")
end

--- 检查 FinalRanking 是否开启
---@return boolean, string 是否开启, 未开启文本
function XDlcRelinkModel:CheckFinalRankingIsOpen()
    local timeId = self:GetFinalRankingOpenTimeId()
    if XTool.IsNumberValid(timeId) then
        local now = XTime.GetServerNowTimestamp()
        -- 未到开启时间
        local startTime = XFunctionManager.GetStartTimeByTimeId(timeId)
        if now < startTime then
            return false, XUiHelper.GetText("CommonActivityNotStart")
        end
        -- 时间已结束
        local endTime = XFunctionManager.GetEndTimeByTimeId(timeId)
        if XTool.IsNumberValid(endTime) and now >= endTime then
            return false, XUiHelper.GetText("ActivityAlreadyOver")
        end
    end
    -- 条件不满足
    local conditionIds = self:GetFinalRankingOpenConditionIds()
    if XTool.IsTableEmpty(conditionIds) then
        return true, ''
    end
    for _, conditionId in ipairs(conditionIds) do
        conditionId = tonumber(conditionId)
        if XTool.IsNumberValid(conditionId) then
            local isPass, desc = XConditionManager.CheckCondition(conditionId)
            if not isPass then
                return false, desc
            end
        end
    end
    return true, ''
end

--endregion

--region 客户端配置表相关

function XDlcRelinkModel:GetClientConfig(key, index)
    local config = self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkClientConfig, key)
    if not config then
        return nil
    end
    return config.Params and config.Params[index] or ""
end

function XDlcRelinkModel:GetClientConfigParams(key)
    local config = self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkClientConfig, key)
    if not config then
        return nil
    end
    return config.Params
end

function XDlcRelinkModel:GetTonumberClientConfig(key, index)
    local value = self:GetClientConfig(key, index)
    return tonumber(value) or 0
end

function XDlcRelinkModel:GetTeachingLevelId()
    if not self._TeachingLevelId then
        self._TeachingLevelId = tonumber(self:GetClientConfig("TeachingLevelId", 1))
    end
    return self._TeachingLevelId
end

function XDlcRelinkModel:GetTrainingLevelId()
    if not self._TrainingLevelId then
        self._TrainingLevelId = tonumber(self:GetClientConfig("TrainingLevelId", 1))
    end
    return self._TrainingLevelId
end

function XDlcRelinkModel:GetClientConfigBattleSettleShowTitleMaxCount()
    return self:GetTonumberClientConfig("BattleSettleShowTitleMaxCount", 1)
end
--endregion

--region 百科全书相关

---@return XTableDlcRelinkWiki
function XDlcRelinkModel:GetWikiConfigById(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkWiki, id)
end

---@return XTableDlcRelinkWiki[]
function XDlcRelinkModel:GetWikiConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkWiki)
end

function XDlcRelinkModel:GetHasWikiBeenViewed(wikiId)
    return XSaveTool.GetData(string.format("DlcRelink_Wiki_%s_%s", XPlayer.Id, wikiId)) == 1
end

function XDlcRelinkModel:SetWikiHasBeenViewed(wikiId)
    XSaveTool.SaveData(string.format("DlcRelink_Wiki_%s_%s", XPlayer.Id, wikiId), 1)
end

--endregion

--region 机制教学相关

function XDlcRelinkModel:GetMechanismTeachById(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkMechanismTeach, id)
end

function XDlcRelinkModel:GetMechanismTeachByLevelId(levelId)
    ---@type XTableDlcRelinkMechanismTeach[]
    local configs = self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkMechanismTeach)
    for _, v in pairs(configs) do
        if table.contains(v.LevelId, levelId) then
            if XSaveTool.GetData(string.format("DlcRelink_Mechanism_Teach_%s_%s", XPlayer.Id, v.Id)) ~= 1 then
                return v
            end
        end
    end
    return nil
end

function XDlcRelinkModel:SetMechanismTeachHasBeenViewed(id)
    XSaveTool.SaveData(string.format("DlcRelink_Mechanism_Teach_%s_%s", XPlayer.Id, id), 1)
end

--endregion

--region 道具表相关
---@return XTableDlcRelinkItem[]
function XDlcRelinkModel:GetItemConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkItem)
end

---@return XTableDlcRelinkItem
function XDlcRelinkModel:GetItemConfig(id, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkItem, id, noTips)
end

--- 按道具类型缓存并排序道具Id（品质降序 > Id升序）。
function XDlcRelinkModel:_EnsureItemTypeItemIds()
    if self._ItemTypeItemIds then
        return
    end
    ---@type table<number, number[]>
    local itemTypeItemIds = {}
    ---@type table<number, number> itemId -> Quality
    local itemQualityDict = {}
    for _, config in pairs(self:GetItemConfigs()) do
        local itemType = config.Type
        if itemType then
            itemTypeItemIds[itemType] = itemTypeItemIds[itemType] or {}
            table.insert(itemTypeItemIds[itemType], config.Id)
            itemQualityDict[config.Id] = config.Quality or 0
        end
    end
    local sortedItemTypes = {}
    for itemType, itemIds in pairs(itemTypeItemIds) do
        table.insert(sortedItemTypes, itemType)
        table.sort(itemIds, function(a, b)
            local qualityA, qualityB = itemQualityDict[a], itemQualityDict[b]
            if qualityA ~= qualityB then
                return qualityA > qualityB
            end
            return a < b
        end)
    end
    table.sort(sortedItemTypes, function(a, b)
        return a < b
    end)
    self._ItemTypeItemIds = itemTypeItemIds
    self._SortedItemTypes = sortedItemTypes
end

--- 获取所有道具Id列表（类型升序 > 品质降序 > Id升序）
---@return number[]
function XDlcRelinkModel:GetAllItemIds()
    self:_EnsureItemTypeItemIds()
    local allItemIds = {}
    for _, itemType in ipairs(self._SortedItemTypes) do
        for _, itemId in ipairs(self._ItemTypeItemIds[itemType]) do
            table.insert(allItemIds, itemId)
        end
    end
    return allItemIds
end

--- 获取指定类型的道具Id列表（品质降序 > Id升序）
---@return number[]
function XDlcRelinkModel:GetItemIdsByType(itemType)
    self:_EnsureItemTypeItemIds()
    return self._ItemTypeItemIds[itemType] or {}
end

--- 获取辅料效果配置
---@return XTableDlcRelinkAbsorbMaterialEffect
function XDlcRelinkModel:GetAbsorbMaterialEffectConfig(effectId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkAbsorbMaterialEffect, effectId)
end
--endregion

--region 天赋表相关
--- 天赋配置Id = TalentId * 10 + Level
function XDlcRelinkModel:GetTalentConfigId(talentId, level)
    if not XTool.IsNumberValid(talentId) or not XTool.IsNumberValid(level) then
        return 0
    end
    return talentId * 10 + level
end

---@return XTableDlcRelinkTalent[]
function XDlcRelinkModel:GetTalentConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkTalent)
end

--- 通过 TalentId + Level 获取天赋配置
---@return XTableDlcRelinkTalent
function XDlcRelinkModel:GetTalentConfig(talentId, level)
    local configId = self:GetTalentConfigId(talentId, level)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkTalent, configId)
end

---@return XTableDlcRelinkTalentMaxLevel
function XDlcRelinkModel:GetTalentMaxLevelConfig(talentId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkTalentMaxLevel, talentId)
end

---@return XTableDlcRelinkTalentGroup
function XDlcRelinkModel:GetTalentGroupConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkTalentGroup, id)
end

---@return XTableDlcRelinkTalentGroupNode
function XDlcRelinkModel:GetTalentGroupNodeConfig(groupId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkTalentGroupNode, groupId)
end

---@return XTableDlcRelinkTalentTree
function XDlcRelinkModel:GetTalentTreeConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkTalentTree, id)
end

---@return XTableDlcRelinkTalentTreeNode
function XDlcRelinkModel:GetTalentTreeNodeConfig(treeId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkTalentTreeNode, treeId)
end
--endregion

--region 终盘Rank段位表相关
---@return XTableDlcRelinkFinalRanking[]
function XDlcRelinkModel:GetFinalRankingConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkFinalRanking)
end

---@return XTableDlcRelinkFinalRanking
function XDlcRelinkModel:GetFinalRankingConfig(rankId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkFinalRanking, rankId, noTips)
end

---@return number[]
function XDlcRelinkModel:GetFinalRankingSortedIds()
    if self._FinalRankingSortedIds then
        return self._FinalRankingSortedIds
    end
    local ids = {}
    for _, config in pairs(self:GetFinalRankingConfigs()) do
        ids[#ids + 1] = config.RankId
    end
    table.sort(ids)
    self._FinalRankingSortedIds = ids
    return ids
end
--endregion

--region 终盘Rank节点表相关
---@return XTableDlcRelinkFinalRankingNode[]
function XDlcRelinkModel:GetFinalRankingNodeConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkFinalRankingNode)
end

---@return XTableDlcRelinkFinalRankingNode
function XDlcRelinkModel:GetFinalRankingNodeConfig(nodeId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(DlcRelinkTableKey.DlcRelinkFinalRankingNode, nodeId)
end
--endregion

--region Loading提示表相关
---@return XTableDlcRelinkLoadingTips[]
function XDlcRelinkModel:GetLoadingTipsConfigs()
    return self._ConfigUtil:GetByTableKey(DlcRelinkTableKey.DlcRelinkLoadingTips)
end

---@return table<number, XTableDlcRelinkLoadingTips[]>
function XDlcRelinkModel:GetLoadingTipsGroupDict()
    if self._LoadingTipsGroupDict then
        return self._LoadingTipsGroupDict
    end
    self._LoadingTipsGroupDict = {}
    for _, config in pairs(self:GetLoadingTipsConfigs()) do
        local groupId = config.TipsGroup
        if XTool.IsNumberValid(groupId) then
            self._LoadingTipsGroupDict[groupId] = self._LoadingTipsGroupDict[groupId] or {}
            table.insert(self._LoadingTipsGroupDict[groupId], config)
        end
    end
    for _, configs in pairs(self._LoadingTipsGroupDict) do
        table.sort(configs, function(a, b)
            return a.Id < b.Id
        end)
    end
    return self._LoadingTipsGroupDict
end

---@return XTableDlcRelinkLoadingTips[]
function XDlcRelinkModel:GetLoadingTipsConfigsByGroup(tipsGroup)
    return self:GetLoadingTipsGroupDict()[tipsGroup] or {}
end
--endregion

--region 招募记录
-- 只在本次登录内保留
function XDlcRelinkModel:ResetRecruitment()
    self._RecruitmentRecord = nil
    self._RecruitmentNextPublishTime = 0
end

---@return XDlcRelinkRecruitmentDraft
function XDlcRelinkModel:GetRecruitmentRecord()
    local record = self._RecruitmentRecord
    return {
        Text = record and record.Text or "",
        IsCustomText = record and record.IsCustomText or false,
        SubMode = record and record.SubMode,
        LevelId = record and record.LevelId or 0,
        Score = record and record.Score or 0,
        ToWorld = true, -- 世界频道默认勾选
        ToGuild = record and record.ToGuild or false,
    }
end

function XDlcRelinkModel:GetRecruitmentCooldown(now)
    return math.max(0, math.ceil(self._RecruitmentNextPublishTime - now))
end

function XDlcRelinkModel:StartRecruitmentCooldown(now, cooldown)
    self._RecruitmentNextPublishTime = now + cooldown
end

---@param draft XDlcRelinkRecruitmentDraft
function XDlcRelinkModel:RecordRecruitmentPublished(draft)
    self._RecruitmentRecord = {
        Text = draft.IsCustomText and draft.Text or "",
        IsCustomText = draft.IsCustomText,
        SubMode = draft.SubMode,
        LevelId = draft.LevelId,
        Score = draft.Score,
        ToWorld = draft.ToWorld,
        ToGuild = draft.ToGuild,
    }
end
--endregion

return XDlcRelinkModel
