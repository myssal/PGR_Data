---@class XMainLineBWRatingTimeData
---@field Config XTableBigWorldMainlineChallengeRating 评分原始配置，只读
---@field MaxPassTimeSeconds number 向下取整后的有限耗时上限
---@field IsUnlimited boolean 仅原始毫秒门槛为0时不限时

---@class XMainLineBWConfigModel : XModel
local XMainLineBWConfigModel = XClass(XModel, "XMainLineBWConfigModel")

local NpcSkillDisplaySourcePath = "Product/SourceTable/BigWorld/Common/Character/BigWorldNpcSkillDisplay.stab"
local MillisecondsPerSecond = 1000

local MainlineTableKey = {
    BigWorldMainlineMain = { CacheType = XConfigUtil.CacheType.Normal },
    BigWorldMainlineTreasure = { CacheType = XConfigUtil.CacheType.Normal },
    BigWorldMainlineAchievement = { CacheType = XConfigUtil.CacheType.Normal },
    BigWorldMainlineAchievementReward = { CacheType = XConfigUtil.CacheType.Normal },
    BigWorldMainlineClientConfig = { CacheType = XConfigUtil.CacheType.Normal, ReadFunc = XConfigUtil.ReadType.String, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "Key" },
    BigWorldMainlineConfig = { CacheType = XConfigUtil.CacheType.Normal, ReadFunc = XConfigUtil.ReadType.String, Identifier = "Key" },
    BigWorldMainlineEggsTreasure = { CacheType = XConfigUtil.CacheType.Normal },
}

local CharacterTableKey = {
    BigWorldNpcSkillDisplay = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "NpcId" },
}

local MessageTableKey = {
    BigWorldMainlineMessageGroups = { CacheType = XConfigUtil.CacheType.Normal, ReadFunc = XConfigUtil.ReadType.Int, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "ChapterId" },
    BigWorldMainlineMessagePosition = { CacheType = XConfigUtil.CacheType.Normal, ReadFunc = XConfigUtil.ReadType.Int, DirPath = XConfigUtil.DirectoryType.Share, Identifier = "Id" },
    BigWorldMainlineMessageContents = { CacheType = XConfigUtil.CacheType.Normal, ReadFunc = XConfigUtil.ReadType.Int, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "Id" },
}

local StageTableKey = {
    BigWorldMainlineChapter = { CacheType = XConfigUtil.CacheType.Normal, Identifier = "ChapterId" },
    BigWorldMainlineAnimationRule = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "Id" },
    BigWorldMainlineStage = { CacheType = XConfigUtil.CacheType.Normal, Identifier = "StageId" },
    BigWorldMainlineStageItemLimit = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Share, Identifier = "StageId" },
    BigWorldMainlineChallengeReward = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Share, Identifier = "StageId" },
    BigWorldMainlineChallengeRating = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Client },
    BigWorldMainlineStageGroup = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "EntryStageId" },
    BigWorldMainlineStageAreaGroup = { CacheType = XConfigUtil.CacheType.Normal, ReadFunc = XConfigUtil.ReadType.Int, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "ChapterId" },
    BigWorldMainlineStageArea = { CacheType = XConfigUtil.CacheType.Normal, ReadFunc = XConfigUtil.ReadType.Int, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "Id" },
}

---注册配置读取方式，评分表仅在业务查询或Debug集中校验时加载。
function XMainLineBWConfigModel:OnInit()
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Fuben/BigWorldMainline", MainlineTableKey)
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Fuben/BigWorldMainline/Message", MessageTableKey)
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Fuben/BigWorldMainline/Stage", StageTableKey)
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Common/Character", CharacterTableKey)
    self._ConfigUtil:AddCheckerByTableKey(CharacterTableKey.BigWorldNpcSkillDisplay, self.CheckNpcSkillDisplayConfigs, self)
end

---按需遍历缓存配置，选取满足整数秒耗时的最小有限门槛，再使用不限时档。
---@param groupId number 已配置的评分组Id
---@param passTimeSeconds number 向下取整后的通关耗时，允许有效的0秒
---@return XTableBigWorldMainlineChallengeRating|nil 缺组或没有匹配档位时返回空引用
function XMainLineBWConfigModel:GetRatingConfigByPassTime(groupId, passTimeSeconds)
    ---@type table<number, XTableBigWorldMainlineChallengeRating>|nil
    local configs = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineChallengeRating)
    if not configs then
        return nil
    end

    ---@type XTableBigWorldMainlineChallengeRating|nil
    local ratingConfig
    ---@type number|nil
    local ratingMaxPassTimeSeconds
    ---@type XTableBigWorldMainlineChallengeRating|nil
    local unlimitedConfig
    for _, config in pairs(configs) do
        for index, configuredGroupId in ipairs(config.GroupIds) do
            if configuredGroupId == groupId then
                local maxPassTime = config.MaxPassTimes[index]
                if maxPassTime == 0 then
                    unlimitedConfig = config
                else
                    local maxPassTimeSeconds = math.floor(maxPassTime / MillisecondsPerSecond)
                    if passTimeSeconds <= maxPassTimeSeconds and (not ratingConfig or maxPassTimeSeconds < ratingMaxPassTimeSeconds) then
                        ratingConfig = config
                        ratingMaxPassTimeSeconds = maxPassTimeSeconds
                    end
                end
                break
            end
        end
    end
    return ratingConfig or unlimitedConfig
end

---提取指定组的评分门槛，有限档按整数秒升序排列，不限时档置于末尾。
---@param groupId number 评分组Id
---@return XMainLineBWRatingTimeData[] 不排序或修改原始配置，缺组时返回空列表
function XMainLineBWConfigModel:GetRatingTimeList(groupId)
    local configs = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineChallengeRating)
    if not configs then
        return table.empty
    end

    ---@type XMainLineBWRatingTimeData[]
    local ratingTimeList = {}
    for _, config in pairs(configs) do
        for index, configuredGroupId in ipairs(config.GroupIds) do
            if configuredGroupId == groupId then
                local maxPassTime = config.MaxPassTimes[index]
                local isUnlimited = maxPassTime == 0
                local maxPassTimeSeconds = math.floor(maxPassTime / MillisecondsPerSecond)
                ratingTimeList[#ratingTimeList + 1] = {
                    Config = config,
                    MaxPassTimeSeconds = maxPassTimeSeconds,
                    IsUnlimited = isUnlimited,
                }
                break
            end
        end
    end
    table.sort(ratingTimeList, function(left, right)
        if left.IsUnlimited ~= right.IsUnlimited then
            return not left.IsUnlimited
        end
        return left.MaxPassTimeSeconds < right.MaxPassTimeSeconds
    end)
    return ratingTimeList
end

---使用配置工具的缓存表查询，缺行仅输出一次带NpcId的补表指引。
---@param npcId number
---@return XTableBigWorldNpcSkillDisplay|nil
function XMainLineBWConfigModel:GetNpcSkillDisplayConfig(npcId)
    local configs = self._ConfigUtil:GetByTableKey(CharacterTableKey.BigWorldNpcSkillDisplay)
    if not configs then
        return nil
    end

    local config = configs[npcId]
    if not config then
        local message = string.format("主线操作说明：BigWorldNpcSkillDisplay缺少NpcId=%s。请在%s中补充该角色的展示配置，导出客户端配表后重试。", npcId, NpcSkillDisplaySourcePath)
        XLog.Error(message)
    end
    return config
end

---返回单行角色展示配置的具体错误，空字符串表示配置完整。
---@param npcId number
---@param config XTableBigWorldNpcSkillDisplay
---@return string
local function GetNpcSkillDisplayConfigError(npcId, config)
    if not XTool.IsNumberValid(npcId) then
        return "NpcId必须是有效的正数"
    end
    if config.Name == "" then
        return "Name为空，请填写角色名称"
    end
    if config.HeadIcon == "" then
        return "HeadIcon为空，请填写头像资源路径"
    end

    if #config.SkillTitles ~= #config.SkillContents then
        return string.format("SkillTitles数量=%s、SkillContents数量=%s，请按相同索引成对填写技能标题与正文", #config.SkillTitles, #config.SkillContents)
    end

    for index, title in ipairs(config.SkillTitles) do
        if title == "" then
            return string.format("SkillTitles[%s]为空，请补充该技能标题", index)
        end
        if config.SkillContents[index] == "" then
            return string.format("SkillContents[%s]为空，请补充该技能正文", index)
        end
    end

    return ""
end

---编辑器首次读表时检查角色信息及技能配对，不在每次打开面板时重复校验。
---@param configs table<number, XTableBigWorldNpcSkillDisplay>|nil 读取失败时可能为空
function XMainLineBWConfigModel:CheckNpcSkillDisplayConfigs(configs)
    if not XMain.IsDebug or CS.XTableManager.IsUsingBytes() then
        return
    end
    if not configs then
        local message = string.format("主线操作说明：BigWorldNpcSkillDisplay读取失败。请检查%s并重新导出客户端配表后重试。", NpcSkillDisplaySourcePath)
        XLog.Error(message)
        return
    end

    for npcId, config in pairs(configs) do
        local configError = GetNpcSkillDisplayConfigError(npcId, config)
        if configError ~= "" then
            local message = string.format("主线操作说明：BigWorldNpcSkillDisplay的NpcId=%s配置错误：%s。请修改%s，导出客户端配表后重试。", npcId, configError, NpcSkillDisplaySourcePath)
            XLog.Error(message)
        end
    end
end

---在 MainLineBW Agency 完成模块枚举和章节路由初始化后，集中校验配置归属、引用和启用功能契约。
---该校验不参与二进制性能测试和 Release 查询，也不提供遍历兜底。
---@param enumConst table MainLineBW Agency 持有的模块枚举
function XMainLineBWConfigModel:RunDebugConfigValidation(enumConst)
    -- 二进制配表模式用于性能测试，不执行全表遍历校验。
    if not XMain.IsDebug or CS.XTableManager.IsUsingBytes() then
        return
    end

    -- Debug 校验仅用于暴露配表与校验器问题，校验器自身异常不应阻断模块初始化。
    local success, errorMessage = xpcall(function()
        local XMainLineBWConfigValidator = require("XModule/XMainLineBW/SubModel/XMainLineBWConfigValidator")
        local configs = {
            Main = self._ConfigUtil:GetByTableKey(MainlineTableKey.BigWorldMainlineMain),
            Chapter = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineChapter),
            AnimationRule = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineAnimationRule) or table.empty,
            Stage = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineStage),
            ChallengeRating = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineChallengeRating),
            ChallengeReward = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineChallengeReward),
            CommonStage = XMVCA.XBigWorldGamePlay:GetStageConfigs(),
            StageGroup = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineStageGroup),
            Treasure = self._ConfigUtil:GetByTableKey(MainlineTableKey.BigWorldMainlineTreasure),
            Achievement = self._ConfigUtil:GetByTableKey(MainlineTableKey.BigWorldMainlineAchievement),
            AchievementReward = self._ConfigUtil:GetByTableKey(MainlineTableKey.BigWorldMainlineAchievementReward),
            Egg = self._ConfigUtil:GetByTableKey(MainlineTableKey.BigWorldMainlineEggsTreasure),
            MessageGroup = self._ConfigUtil:GetByTableKey(MessageTableKey.BigWorldMainlineMessageGroups),
            MessagePosition = self._ConfigUtil:GetByTableKey(MessageTableKey.BigWorldMainlineMessagePosition),
            MessageContent = self._ConfigUtil:GetByTableKey(MessageTableKey.BigWorldMainlineMessageContents),
            StageAreaGroup = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineStageAreaGroup),
            StageArea = self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldMainlineStageArea),
        }
        local errorsByScope = XMainLineBWConfigValidator.CollectErrors(enumConst, configs)
        XMainLineBWConfigValidator.ReportErrors(errorsByScope)
    end, debug.traceback)

    if not success then
        XLog.Error("[MainLineBW配置校验器异常] 校验已跳过，不影响模块初始化。\n" .. tostring(errorMessage))
    end
end

function XMainLineBWConfigModel:ClearPrivate()
    -- 配置由 ConfigUtil 管理，无需随 Control 释放。
end

function XMainLineBWConfigModel:ResetAll()
    -- 配置不属于登录态数据。
end

---@param mainId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineMain|nil
function XMainLineBWConfigModel:GetMainConfig(mainId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MainlineTableKey.BigWorldMainlineMain, mainId, noTips)
end

---获取指定故事类型和分组的主章节配置，供旧主线与浮点纪实入口聚合。
---@param storyType number
---@param groupId number
---@return XTableBigWorldMainlineMain[]
function XMainLineBWConfigModel:GetMainCfgsByStoryTypeGroupId(storyType, groupId)
    local result = {}
    local configs = self._ConfigUtil:GetByTableKey(MainlineTableKey.BigWorldMainlineMain)
    for _, config in pairs(configs) do
        if config.StoryType == storyType and config.GroupId == groupId then
            table.insert(result, config)
        end
    end
    return result
end

---@param chapterId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineChapter|nil
function XMainLineBWConfigModel:GetChapterConfig(chapterId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineChapter, chapterId, noTips)
end

---按本章引用的 ID 读取规则。缺行使用查表日志并跳过，空数组不读取规则表。
---@param chapterId number 已存在的章节 ID
---@return XTableBigWorldMainlineAnimationRule[] ruleConfigs 规则行只读，引用顺序不表示播放优先级
function XMainLineBWConfigModel:GetChapterAnimationRuleConfigs(chapterId)
    local chapterConfig = self:GetChapterConfig(chapterId)
    local ruleConfigs
    for _, ruleId in ipairs(chapterConfig.AnimationRuleIds) do
        local ruleConfig = self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineAnimationRule, ruleId)
        if ruleConfig then
            ruleConfigs = ruleConfigs or {}
            ruleConfigs[#ruleConfigs + 1] = ruleConfig
        end
    end
    return ruleConfigs or table.empty
end

---@param stageId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineStage|nil
function XMainLineBWConfigModel:GetStageConfig(stageId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineStage, stageId, noTips)
end

---查询超难关任务与奖励配置，允许关卡未配置。
---@param stageId number
---@return XTableBigWorldMainlineChallengeReward|nil
function XMainLineBWConfigModel:GetChallengeRewardConfig(stageId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineChallengeReward, stageId, true)
end

---按实际关卡查询携带限制与临时赠送配置，未配置时返回nil。
---@param stageId number 当前实际关卡Id
---@return XTableBigWorldMainlineStageItemLimit|nil
function XMainLineBWConfigModel:GetStageItemLimitConfig(stageId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineStageItemLimit, stageId, true)
end

---@param stageId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldStage|nil
function XMainLineBWConfigModel:GetCommonStageConfig(stageId, noTips)
    return XMVCA.XBigWorldGamePlay:GetStageCfg(stageId, noTips)
end

---@param entryStageId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineStageGroup|nil
function XMainLineBWConfigModel:GetStageGroupConfig(entryStageId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineStageGroup, entryStageId, noTips)
end

---@class XMainLineBWStageNodeData
---@field EntryStageId number 组内承担地图入口职责的关卡
---@field StageIds number[] 节点包含的全部关卡，包括入口关卡
---@field GroupName string 组合节点名称，独立节点为空字符串
---@field IsAchievementCombined boolean 战斗内及结算是否聚合节点内全部关卡成就

---按章节配置顺序构建地图可见节点；StageGroup 仅为入口关卡的可选扩展配置。
---该查询不会在登录时主动读取 StageGroup；章节首次构建节点时由 ConfigUtil 懒加载并缓存该表，再按章节内关卡主键探测。
---@param chapterId number
---@return XMainLineBWStageNodeData[]
function XMainLineBWConfigModel:GetChapterStageNodeDataList(chapterId)
    local chapterConfig = self:GetChapterConfig(chapterId)
    if #chapterConfig.StageIds == 0 then
        return table.empty
    end

    local entryStageIdByStageId = {}
    local stageGroupConfigByEntryStageId = {}
    for _, stageId in ipairs(chapterConfig.StageIds) do
        local stageGroupConfig = self:GetStageGroupConfig(stageId, true)
        if stageGroupConfig then
            entryStageIdByStageId[stageId] = stageId
            stageGroupConfigByEntryStageId[stageId] = stageGroupConfig
            for _, otherStageId in ipairs(stageGroupConfig.OtherStageIds) do
                entryStageIdByStageId[otherStageId] = stageId
            end
        end
    end

    local result = {}
    for _, stageId in ipairs(chapterConfig.StageIds) do
        local entryStageId = entryStageIdByStageId[stageId] or stageId
        if entryStageId == stageId then
            local stageGroupConfig = stageGroupConfigByEntryStageId[entryStageId]
            local stageIds = { entryStageId }
            if stageGroupConfig then
                for _, otherStageId in ipairs(stageGroupConfig.OtherStageIds) do
                    table.insert(stageIds, otherStageId)
                end
            end

            table.insert(result, {
                EntryStageId = entryStageId,
                StageIds = stageIds,
                GroupName = stageGroupConfig and stageGroupConfig.GroupName or "",
                IsAchievementCombined = stageGroupConfig and stageGroupConfig.IsAchievementCombined or false,
            })
        end
    end
    return result
end

---根据组内任意关卡获取所属地图节点数据；直接进入战斗或回放时无需依赖地图提前缓存。
---@param stageId number
---@return XMainLineBWStageNodeData|nil
function XMainLineBWConfigModel:GetStageNodeDataByStageId(stageId)
    local chapterId = self:GetStageChapterId(stageId)
    if chapterId == 0 then
        return nil
    end

    for _, stageNodeData in ipairs(self:GetChapterStageNodeDataList(chapterId)) do
        for _, memberStageId in ipairs(stageNodeData.StageIds) do
            if memberStageId == stageId then
                return stageNodeData
            end
        end
    end
    return nil
end

---@param treasureId number
---@return XTableBigWorldMainlineTreasure|nil
function XMainLineBWConfigModel:GetTreasureConfig(treasureId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MainlineTableKey.BigWorldMainlineTreasure, treasureId)
end

---@param achievementId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineAchievement|nil
function XMainLineBWConfigModel:GetStageAchievementConfig(achievementId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MainlineTableKey.BigWorldMainlineAchievement, achievementId, noTips)
end

---@param achievementRewardId number
---@return XTableBigWorldMainlineAchievementReward|nil
function XMainLineBWConfigModel:GetAchievementRewardConfig(achievementRewardId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MainlineTableKey.BigWorldMainlineAchievementReward, achievementRewardId)
end

---@param eggId number
---@return XTableBigWorldMainlineEggsTreasure|nil
function XMainLineBWConfigModel:GetEggConfig(eggId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MainlineTableKey.BigWorldMainlineEggsTreasure, eggId)
end

---@param key string
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineClientConfig|nil
function XMainLineBWConfigModel:GetClientConfig(key, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MainlineTableKey.BigWorldMainlineClientConfig, key, noTips)
end

---@param key string
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineConfig|nil
function XMainLineBWConfigModel:GetConfig(key, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MainlineTableKey.BigWorldMainlineConfig, key, noTips)
end

---@param chapterId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineMessageGroups|nil
function XMainLineBWConfigModel:GetMessageGroupConfig(chapterId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MessageTableKey.BigWorldMainlineMessageGroups, chapterId, noTips)
end

---@param positionId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineMessagePosition|nil
function XMainLineBWConfigModel:GetMessagePositionConfig(positionId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MessageTableKey.BigWorldMainlineMessagePosition, positionId, noTips)
end

---@param contentId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineMessageContents|nil
function XMainLineBWConfigModel:GetMessageContentConfig(contentId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(MessageTableKey.BigWorldMainlineMessageContents, contentId, noTips)
end

---按位置取首条内容；引用不完整时返回 nil，由交互入口处理。
---@param positionId number 交互点位置标识
---@return XTableBigWorldMainlineMessageContents|nil
function XMainLineBWConfigModel:GetMessageBeginContentConfig(positionId)
    local positionConfig = self:GetMessagePositionConfig(positionId, true)
    if not positionConfig or not XTool.IsNumberValidEx(positionConfig.BeginContentId) then
        return nil
    end

    return self:GetMessageContentConfig(positionConfig.BeginContentId, true)
end

---@param chapterId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineStageAreaGroup|nil
function XMainLineBWConfigModel:GetStageAreaGroupConfig(chapterId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineStageAreaGroup, chapterId, noTips)
end

---@param areaId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineStageArea|nil
function XMainLineBWConfigModel:GetStageAreaConfig(areaId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldMainlineStageArea, areaId, noTips)
end

---@param mainId number
---@return boolean
function XMainLineBWConfigModel:IsMainConfigured(mainId)
    return self:GetMainConfig(mainId, true) ~= nil
end

---@param chapterId number
---@return number
function XMainLineBWConfigModel:GetChapterMainId(chapterId)
    local config = self:GetChapterConfig(chapterId, true)
    return config and config.MainId or 0
end

---@param stageId number
---@return number
function XMainLineBWConfigModel:GetStageChapterId(stageId)
    local config = self:GetStageConfig(stageId, true)
    return config and config.ChapterId or 0
end

---按主章节的剧情/挑战选项判断挑战章节，不依赖关卡详情界面类型。
---@param chapterId number 关卡所属章节Id
---@return boolean
function XMainLineBWConfigModel:IsChallengeChapter(chapterId)
    local chapterConfig = self:GetChapterConfig(chapterId, true)
    if not chapterConfig then
        return false
    end
    local mainConfig = self:GetMainConfig(chapterConfig.MainId, true)
    if not mainConfig then
        return false
    end

    local enumConst = XMVCA.XMainLineBW.EnumConst
    return mainConfig.ChapterOptionType == enumConst.CHAPTER_OPTION_TYPE.MODE
        and mainConfig.ChapterIds[enumConst.CHAPTER_MODE_INDEX.CHALLENGE] == chapterId
end

---判断主线战斗流程的章节存档策略；排除困难业务、挑战模式和木桩，不依赖详情展示类型。
---@param stageId number 关卡Id
---@return boolean
function XMainLineBWConfigModel:HasChapterStageSave(stageId)
    local stageConfig = self:GetStageConfig(stageId, true)
    if not stageConfig or self:IsTrainingStage(stageId) then
        return false
    end

    local enumConst = XMVCA.XMainLineBW.EnumConst
    if stageConfig.MainlineStageType == enumConst.STAGE_TYPE.HARD_MODE then
        return false
    end

    local chapterId = stageConfig.ChapterId
    local mainId = self:GetChapterMainId(chapterId)
    local mainConfig = self:GetMainConfig(mainId)
    return mainConfig.ChapterOptionType ~= enumConst.CHAPTER_OPTION_TYPE.MODE
        or mainConfig.ChapterIds[enumConst.CHAPTER_MODE_INDEX.STORY] == chapterId
end

---根据关卡归属章节的独立木桩关配置判断身份。
---@param stageId number
---@return boolean
function XMainLineBWConfigModel:IsTrainingStage(stageId)
    local chapterId = self:GetStageChapterId(stageId)
    if chapterId == 0 then
        return false
    end

    local chapterConfig = self:GetChapterConfig(chapterId)
    return chapterConfig.TrainingStageId ~= 0 and chapterConfig.TrainingStageId == stageId
end

---@param stageId number
---@return number
function XMainLineBWConfigModel:GetStageMainId(stageId)
    local chapterId = self:GetStageChapterId(stageId)
    return chapterId ~= 0 and self:GetChapterMainId(chapterId) or 0
end

---@param stageId number
---@return boolean
function XMainLineBWConfigModel:IsStageInMainLineBW(stageId)
    return self:GetStageMainId(stageId) ~= 0
end

return XMainLineBWConfigModel
