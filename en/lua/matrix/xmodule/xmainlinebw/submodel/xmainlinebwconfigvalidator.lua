---@class XMainLineBWConfigValidationConfigs
---@field Main table<number, XTableBigWorldMainlineMain>
---@field Chapter table<number, XTableBigWorldMainlineChapter>
---@field AnimationRule table<number, XTableBigWorldMainlineAnimationRule>
---@field Stage table<number, XTableBigWorldMainlineStage>
---@field ChallengeRating table<number, XTableBigWorldMainlineChallengeRating>|nil
---@field ChallengeReward table<number, XTableBigWorldMainlineChallengeReward>|nil
---@field CommonStage table<number, XTableBigWorldStage>
---@field StageGroup table<number, XTableBigWorldMainlineStageGroup>
---@field Treasure table<number, XTableBigWorldMainlineTreasure>
---@field Achievement table<number, XTableBigWorldMainlineAchievement>
---@field AchievementReward table<number, XTableBigWorldMainlineAchievementReward>
---@field Egg table<number, XTableBigWorldMainlineEggsTreasure>
---@field MessageGroup table<number, XTableBigWorldMainlineMessageGroups>
---@field MessagePosition table<number, XTableBigWorldMainlineMessagePosition>
---@field MessageContent table<number, XTableBigWorldMainlineMessageContents>
---@field StageAreaGroup table<number, XTableBigWorldMainlineStageAreaGroup>
---@field StageArea table<number, XTableBigWorldMainlineStageArea>

---@class XMainLineBWConfigValidationContext
---@field EnumConst table
---@field Configs XMainLineBWConfigValidationConfigs
---@field ErrorsByScope table<string, string[]>

---@class XMainLineBWRatingGroupValidationData
---@field RatingCount number 该组实际配置的评分档位数量
---@field UnlimitedCount number 原始耗时为0的不限时档位数量
---@field RatingIdsByPassTimeSeconds table<number, number> 有限整数秒门槛对应的评分Id，用于检查重复门槛

---@class XMainLineBWConfigValidator
local XMainLineBWConfigValidator = {}

local ErrorScope = {
    Core = "Core",
    StageGroup = "StageGroup",
    Message = "Message",
    StageArea = "StageArea",
}

local ErrorScopeOrder = {
    ErrorScope.Core,
    ErrorScope.StageGroup,
    ErrorScope.Message,
    ErrorScope.StageArea,
}

---按固定错误域创建空错误列表，确保收集与输出阶段遵循同一集合契约。
---@return table<string, string[]>
local function CreateErrorsByScope()
    local errorsByScope = {}
    for _, scope in ipairs(ErrorScopeOrder) do
        errorsByScope[scope] = {}
    end
    return errorsByScope
end

local MillisecondsPerSecond = 1000

--region 通用校验规则

---@param context XMainLineBWConfigValidationContext
---@param scope string
---@param message string
local function AppendError(context, scope, message)
    local errors = context.ErrorsByScope[scope]
    errors[#errors + 1] = message
end

---@param context XMainLineBWConfigValidationContext
---@param configs table<number, any>
---@param id number
---@param owner string
---@param fieldName string
local function ValidateOptionalReference(context, configs, id, owner, fieldName)
    if id ~= 0 and not configs[id] then
        AppendError(context, ErrorScope.Core, string.format("%s 的 %s=%s 引用了不存在的配置", owner, fieldName, id))
    end
end

---@param context XMainLineBWConfigValidationContext
---@param values number[]
---@param owner string
---@param fieldName string
local function ValidateStrictlyIncreasing(context, values, owner, fieldName)
    for index = 2, #values do
        if values[index] <= values[index - 1] then
            AppendError(context, ErrorScope.Core, string.format("%s 的 %s 必须严格递增", owner, fieldName))
            return
        end
    end
end

---@param context XMainLineBWConfigValidationContext
---@param values number[]
---@param stageCount number
---@param owner string
---@param fieldName string
local function ValidateStageIndexes(context, values, stageCount, owner, fieldName)
    for index, value in ipairs(values) do
        if value < 1 or value > stageCount then
            AppendError(context, ErrorScope.Core, string.format("%s 的 %s[%s]=%s 必须位于 1 到 %s 之间", owner, fieldName, index, value, stageCount))
            return
        end
        if index > 1 and value <= values[index - 1] then
            AppendError(context, ErrorScope.Core, string.format("%s 的 %s 必须严格递增", owner, fieldName))
            return
        end
    end
end

--endregion

--region 主线核心关系

---@param context XMainLineBWConfigValidationContext
local function ValidateMainRoutes(context)
    local enumConst = context.EnumConst
    for mainId, mainConfig in pairs(context.Configs.Main) do
        local storyType = mainConfig.StoryType
        local groupId = mainConfig.GroupId
        if storyType == enumConst.STORY_TYPE.MAINLINE then
            if groupId <= 0 then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineMain Id=%s 为主线类型时，GroupId必须大于0", mainId))
            end
        elseif storyType == enumConst.STORY_TYPE.SHORT_STORY then
            if groupId ~= enumConst.SHORT_STORY_GROUP_ID then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineMain Id=%s 为浮点纪实类型时，GroupId必须为%s", mainId, enumConst.SHORT_STORY_GROUP_ID))
            end
        else
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineMain Id=%s 配置了不支持的StoryType=%s", mainId, storyType))
        end
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateMainChapterRelations(context)
    local mainConfigs = context.Configs.Main
    local chapterConfigs = context.Configs.Chapter
    local chapterOwner = {}
    for mainId, mainConfig in pairs(mainConfigs) do
        local optionType = context.EnumConst.CHAPTER_OPTION_TYPE
        if mainConfig.ChapterOptionType ~= optionType.DIFFICULTY and mainConfig.ChapterOptionType ~= optionType.MODE then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineMain Id=%s 的 ChapterOptionType=%s 无效", mainId, tostring(mainConfig.ChapterOptionType)))
        elseif mainConfig.ChapterOptionType == optionType.MODE and #mainConfig.ChapterIds ~= 2 then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineMain Id=%s 模式包装必须按剧情、挑战顺序配置两个 ChapterId", mainId))
        end
        if #mainConfig.ChapterIds == 0 then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineMain Id=%s 未配置 ChapterIds", mainId))
        end

        for _, chapterId in ipairs(mainConfig.ChapterIds) do
            local ownerMainId = chapterOwner[chapterId]
            if ownerMainId then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineChapter ChapterId=%s 同时归属 MainId=%s 和 MainId=%s", chapterId, ownerMainId, mainId))
            else
                chapterOwner[chapterId] = mainId
            end

            local chapterConfig = chapterConfigs[chapterId]
            if not chapterConfig then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineMain Id=%s 引用了不存在的 ChapterId=%s", mainId, chapterId))
            elseif chapterConfig.MainId ~= mainId then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineChapter ChapterId=%s 的 MainId=%s，与 BigWorldMainlineMain Id=%s 不一致", chapterId, chapterConfig.MainId, mainId))
            end
        end
    end

    for chapterId, chapterConfig in pairs(chapterConfigs) do
        if not mainConfigs[chapterConfig.MainId] then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineChapter ChapterId=%s 引用了不存在的 MainId=%s", chapterId, chapterConfig.MainId))
        end
        if not chapterOwner[chapterId] then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineChapter ChapterId=%s 未被任何 BigWorldMainlineMain.ChapterIds 引用", chapterId))
        end
    end
end

--- 仅模式包装的第二项挑战章节允许留空占位。
---@param context XMainLineBWConfigValidationContext
---@param chapterId number
---@param chapterConfig XTableBigWorldMainlineChapter
---@return boolean
local function IsEmptyChallengePlaceholder(context, chapterId, chapterConfig)
    local mainConfig = context.Configs.Main[chapterConfig.MainId]
    local enumConst = context.EnumConst
    return #chapterConfig.StageIds == 0 and mainConfig ~= nil
        and mainConfig.ChapterOptionType == enumConst.CHAPTER_OPTION_TYPE.MODE
        and #mainConfig.ChapterIds == 2
        and mainConfig.ChapterIds[enumConst.CHAPTER_MODE_INDEX.CHALLENGE] == chapterId
end

---@param context XMainLineBWConfigValidationContext
local function ValidateChapterStageRelations(context)
    local chapterConfigs = context.Configs.Chapter
    local stageConfigs = context.Configs.Stage
    local commonStageConfigs = context.Configs.CommonStage
    local stageOwner = {}
    for chapterId, chapterConfig in pairs(chapterConfigs) do
        if #chapterConfig.StageIds == 0 and not IsEmptyChallengePlaceholder(context, chapterId, chapterConfig) then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineChapter ChapterId=%s 未配置 StageIds", chapterId))
        end

        for _, stageId in ipairs(chapterConfig.StageIds) do
            local ownerChapterId = stageOwner[stageId]
            if ownerChapterId then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s 同时归属 ChapterId=%s 和 ChapterId=%s", stageId, ownerChapterId, chapterId))
            else
                stageOwner[stageId] = chapterId
            end

            local stageConfig = stageConfigs[stageId]
            if not stageConfig then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineChapter ChapterId=%s 引用了不存在的 StageId=%s", chapterId, stageId))
            elseif stageConfig.ChapterId ~= chapterId then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s 的 ChapterId=%s，与章节 ChapterId=%s 不一致", stageId, stageConfig.ChapterId, chapterId))
            end
        end
    end

    for chapterId, chapterConfig in pairs(chapterConfigs) do
        local trainingStageId = chapterConfig.TrainingStageId
        if trainingStageId ~= 0 then
            if stageOwner[trainingStageId] then
                AppendError(context, ErrorScope.Core, string.format("TrainingStageId=%s 重复引用或已配置在 StageIds 中", trainingStageId))
            else
                stageOwner[trainingStageId] = chapterId
            end
            local trainingStageConfig = stageConfigs[trainingStageId]
            if not trainingStageConfig or trainingStageConfig.ChapterId ~= chapterId then
                AppendError(context, ErrorScope.Core, string.format("ChapterId=%s 的 TrainingStageId=%s 缺失或归属错误", chapterId, trainingStageId))
            else
                if trainingStageConfig.AutoEnterNextStage then
                    AppendError(context, ErrorScope.Core, string.format("TrainingStageId=%s 不允许开启自动下一关", trainingStageId))
                end
            end
        end
    end

    for stageId, stageConfig in pairs(stageConfigs) do
        if not commonStageConfigs[stageId] then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s 未在通用 BigWorldStage 中登记", stageId))
        end
        if not chapterConfigs[stageConfig.ChapterId] then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s 引用了不存在的 ChapterId=%s", stageId, stageConfig.ChapterId))
        end
        if not stageOwner[stageId] then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s 未被任何 BigWorldMainlineChapter.StageIds 或 TrainingStageId 引用", stageId))
        end
    end

    for stageId, commonStageConfig in pairs(commonStageConfigs) do
        if commonStageConfig.Type == XEnumConst.FuBen.StageType.MainLineBW and not stageConfigs[stageId] then
            AppendError(context, ErrorScope.Core, string.format("通用 BigWorldStage StageId=%s 属于 MainLineBW，但未配置 BigWorldMainlineStage", stageId))
        end
    end
end

---自动下一关必须存在，并属于当前章节的正式关卡列表。
---@param context XMainLineBWConfigValidationContext
local function ValidateAutoEnterNextStageRequiredFields(context)
    for stageId, stageConfig in pairs(context.Configs.Stage) do
        if stageConfig.AutoEnterNextStage then
            local nextStageId = stageConfig.NextStageId
            if not XTool.IsNumberValid(nextStageId) then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s配置了自动下一关，但未配置NextStageId", stageId))
            elseif not context.Configs.Stage[nextStageId] then
                AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s 的 NextStageId=%s 不存在", stageId, nextStageId))
            else
                local chapterConfig = context.Configs.Chapter[stageConfig.ChapterId]
                if chapterConfig and not table.contains(chapterConfig.StageIds, nextStageId) then
                    AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage StageId=%s 的 NextStageId=%s 必须属于当前章节的正式 StageIds", stageId, nextStageId))
                end
            end
        end
    end
end

---校验自动下一关不会形成循环。
---@param context XMainLineBWConfigValidationContext
local function ValidateAutoEnterNextStageCycles(context)
    local stageConfigs = context.Configs.Stage
    local visitedStageIds = {}
    local visitingStageIds = {}
    local function visitStage(stageId)
        if visitedStageIds[stageId] then
            return
        end
        if visitingStageIds[stageId] then
            AppendError(context, ErrorScope.Core, string.format("BigWorldMainlineStage 自动下一关形成循环，StageId=%s", stageId))
            return
        end

        visitingStageIds[stageId] = true
        local stageConfig = stageConfigs[stageId]
        local nextStageId = stageConfig.NextStageId
        if stageConfig.AutoEnterNextStage and stageConfigs[nextStageId] then
            visitStage(nextStageId)
        end
        visitingStageIds[stageId] = nil
        visitedStageIds[stageId] = true
    end

    for stageId in pairs(stageConfigs) do
        visitStage(stageId)
    end
end

---@param context XMainLineBWConfigValidationContext
---@return table<number, number> areaIdByStageId
local function BuildAreaIdByStageId(context)
    local areaIdByStageId = {}
    for areaId, areaConfig in pairs(context.Configs.StageArea) do
        for _, stageId in ipairs(areaConfig.AreaStageIds) do
            areaIdByStageId[stageId] = areaId
        end
    end
    return areaIdByStageId
end

---@param context XMainLineBWConfigValidationContext
local function ValidateStageGroups(context)
    local configs = context.Configs
    local stageGroupConfigs = configs.StageGroup
    local groupedEntryStageIdByStageId = {}
    local areaIdByStageId = BuildAreaIdByStageId(context)
    local fightDetailTypes = {
        [context.EnumConst.STAGE_DETAIL_TYPE.FIGHT_NORMAL] = true,
        [context.EnumConst.STAGE_DETAIL_TYPE.FIGHT_SPECIAL] = true,
        [context.EnumConst.STAGE_DETAIL_TYPE.FIGHT_BOSS] = true,
        [context.EnumConst.STAGE_DETAIL_TYPE.FIGHT_CHALLENGE] = true,
    }

    local stageIndexByChapterId = {}
    for chapterId, chapterConfig in pairs(configs.Chapter) do
        local stageIndexByStageId = {}
        for stageIndex, stageId in ipairs(chapterConfig.StageIds) do
            stageIndexByStageId[stageId] = stageIndex
        end
        stageIndexByChapterId[chapterId] = stageIndexByStageId
    end

    for entryStageId, stageGroupConfig in pairs(stageGroupConfigs) do
        local owner = string.format("BigWorldMainlineStageGroup EntryStageId=%s", entryStageId)
        local entryStageConfig = configs.Stage[entryStageId]
        if not entryStageConfig then
            AppendError(context, ErrorScope.StageGroup, string.format("%s 引用了不存在的入口关卡", owner))
        else
            local chapterId = entryStageConfig.ChapterId
            local stageIndexByStageId = stageIndexByChapterId[chapterId]
            local entryStageIndex = stageIndexByStageId and stageIndexByStageId[entryStageId]
            if not entryStageIndex then
                AppendError(context, ErrorScope.StageGroup, string.format("%s 未配置在 ChapterId=%s 的 StageIds 中", owner, chapterId))
            end
            if #stageGroupConfig.OtherStageIds == 0 then
                AppendError(context, ErrorScope.StageGroup, string.format("%s 必须至少配置一个 OtherStageIds", owner))
            end
            if not fightDetailTypes[entryStageConfig.StageDetailType] then
                AppendError(context, ErrorScope.StageGroup, string.format("%s 第一版只支持组合战斗类型关卡", owner))
            end

            local existingEntryStageId = groupedEntryStageIdByStageId[entryStageId]
            if existingEntryStageId then
                AppendError(context, ErrorScope.StageGroup, string.format("%s 已属于 EntryStageId=%s 的组合节点", owner, existingEntryStageId))
            else
                groupedEntryStageIdByStageId[entryStageId] = entryStageId
            end

            local previousStageIndex = entryStageIndex
            for otherStageIndex, otherStageId in ipairs(stageGroupConfig.OtherStageIds) do
                if otherStageId == entryStageId then
                    AppendError(context, ErrorScope.StageGroup, string.format("%s 的 OtherStageIds[%s] 不得重复入口关卡", owner, otherStageIndex))
                else
                    if stageGroupConfigs[otherStageId] then
                        AppendError(context, ErrorScope.StageGroup, string.format("%s 的 OtherStageId=%s 不能同时作为另一组合节点的入口", owner, otherStageId))
                    end

                    local existingOwnerEntryStageId = groupedEntryStageIdByStageId[otherStageId]
                    if existingOwnerEntryStageId then
                        AppendError(context, ErrorScope.StageGroup, string.format("BigWorldMainlineStage StageId=%s 同时属于 EntryStageId=%s 和 EntryStageId=%s", otherStageId, existingOwnerEntryStageId, entryStageId))
                    else
                        groupedEntryStageIdByStageId[otherStageId] = entryStageId
                    end

                    local otherStageConfig = configs.Stage[otherStageId]
                    if not otherStageConfig then
                        AppendError(context, ErrorScope.StageGroup, string.format("%s 引用了不存在的 OtherStageId=%s", owner, otherStageId))
                    else
                        if otherStageConfig.ChapterId ~= chapterId then
                            AppendError(context, ErrorScope.StageGroup, string.format("%s 的 OtherStageId=%s 属于 ChapterId=%s，不是 %s", owner, otherStageId, otherStageConfig.ChapterId, chapterId))
                        end
                        if otherStageConfig.StageDetailType ~= entryStageConfig.StageDetailType then
                            AppendError(context, ErrorScope.StageGroup, string.format("%s 的 OtherStageId=%s 与入口关卡 StageDetailType 不一致", owner, otherStageId))
                        end
                    end

                    local currentStageIndex = stageIndexByStageId and stageIndexByStageId[otherStageId]
                    if not currentStageIndex then
                        AppendError(context, ErrorScope.StageGroup, string.format("%s 的 OtherStageId=%s 未配置在同章节 StageIds 中", owner, otherStageId))
                    elseif previousStageIndex and currentStageIndex <= previousStageIndex then
                        AppendError(context, ErrorScope.StageGroup, string.format("%s 的 OtherStageIds 必须位于入口关卡之后，并与 Chapter.StageIds 顺序一致", owner))
                    end
                    previousStageIndex = currentStageIndex or previousStageIndex

                    if areaIdByStageId[otherStageId] ~= areaIdByStageId[entryStageId] then
                        AppendError(context, ErrorScope.StageGroup, string.format("%s 的 OtherStageId=%s 与入口关卡不属于同一 StageArea", owner, otherStageId))
                    end
                end
            end
        end
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateMainFeatures(context)
    local treasureConfigs = context.Configs.Treasure
    local achievementRewardConfigs = context.Configs.AchievementReward
    for mainId, mainConfig in pairs(context.Configs.Main) do
        local owner = string.format("BigWorldMainlineMain Id=%s", mainId)
        ValidateOptionalReference(context, treasureConfigs, mainConfig.TreasureId, owner, "TreasureId")
        ValidateOptionalReference(context, achievementRewardConfigs, mainConfig.AchievementRewardId, owner, "AchievementRewardId")
    end
end

---@param context XMainLineBWConfigValidationContext
---@param chapterId number
---@return number stageNodeCount
local function GetChapterStageNodeCount(context, chapterId)
    local chapterConfig = context.Configs.Chapter[chapterId]
    local groupedOtherStageIds = {}
    for entryStageId, stageGroupConfig in pairs(context.Configs.StageGroup) do
        local entryStageConfig = context.Configs.Stage[entryStageId]
        if entryStageConfig and entryStageConfig.ChapterId == chapterId then
            for _, otherStageId in ipairs(stageGroupConfig.OtherStageIds) do
                local otherStageConfig = context.Configs.Stage[otherStageId]
                if otherStageConfig and otherStageConfig.ChapterId == chapterId then
                    groupedOtherStageIds[otherStageId] = true
                end
            end
        end
    end

    local stageNodeCount = 0
    for _, stageId in ipairs(chapterConfig.StageIds) do
        if not groupedOtherStageIds[stageId] then
            stageNodeCount = stageNodeCount + 1
        end
    end
    return stageNodeCount
end

---集中报告章表对动画规则的缺失和重复引用，游戏读取时无需维护校验状态。
---@param context XMainLineBWConfigValidationContext
---@param ruleIds number[]
---@param owner string 章节及其标识
local function ValidateAnimationRuleReferences(context, ruleIds, owner)
    if #ruleIds == 0 then
        return
    end

    local ruleConfigs = context.Configs.AnimationRule
    local seenRuleIds = {}
    for _, ruleId in ipairs(ruleIds) do
        if seenRuleIds[ruleId] then
            local message = string.format("%s 的 AnimationRuleIds 重复引用了 BigWorldMainlineAnimationRule.Id=%s", owner, ruleId)
            AppendError(context, ErrorScope.Core, message)
        elseif not ruleConfigs[ruleId] then
            local message = string.format("%s 的 AnimationRuleIds 引用了不存在的 BigWorldMainlineAnimationRule.Id=%s", owner, ruleId)
            AppendError(context, ErrorScope.Core, message)
        end
        seenRuleIds[ruleId] = true
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateChapterFeatures(context)
    local eggConfigs = context.Configs.Egg
    for chapterId, chapterConfig in pairs(context.Configs.Chapter) do
        local owner = string.format("BigWorldMainlineChapter ChapterId=%s", chapterId)

        for _, eggId in ipairs(chapterConfig.EggIds) do
            ValidateOptionalReference(context, eggConfigs, eggId, owner, "EggIds")
        end
        ValidateAnimationRuleReferences(context, chapterConfig.AnimationRuleIds, owner)

        if #chapterConfig.SkipConditions ~= #chapterConfig.SkipIds or #chapterConfig.SkipIcons ~= #chapterConfig.SkipIds or #chapterConfig.SkipNames ~= #chapterConfig.SkipIds then
            AppendError(context, ErrorScope.Core, string.format("%s 的 SkipConditions、SkipIcons、SkipNames 数量必须与 SkipIds 一致", owner))
        end
        local stageNodeCount = GetChapterStageNodeCount(context, chapterId)
        if not IsEmptyChallengePlaceholder(context, chapterId, chapterConfig) then
            ValidateStageIndexes(context, chapterConfig.BgStageIndexes, stageNodeCount, owner, "BgStageIndexes")
        end
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateStageFeatures(context)
    local achievementConfigs = context.Configs.Achievement
    for stageId, stageConfig in pairs(context.Configs.Stage) do
        local owner = string.format("BigWorldMainlineStage StageId=%s", stageId)
        local configuredAchievementIds = {}
        for _, achievementId in ipairs(stageConfig.AchievementIds) do
            if configuredAchievementIds[achievementId] then
                AppendError(context, ErrorScope.Core, string.format("%s 重复配置 AchievementId=%s", owner, achievementId))
            end
            configuredAchievementIds[achievementId] = true
            if not achievementConfigs[achievementId] then
                AppendError(context, ErrorScope.Core, string.format("%s 的 AchievementIds=%s 引用了不存在的配置", owner, achievementId))
            end
        end

        if stageConfig.VideoConditionIds[1] and stageConfig.VideoConditionIds[1] > 0 then
            AppendError(context, ErrorScope.Core, string.format("%s 的 VideoIds[1] 是默认视频，VideoConditionIds[1] 必须留空", owner))
        end
        for index = 2, #stageConfig.VideoIds do
            if not stageConfig.VideoConditionIds[index] or stageConfig.VideoConditionIds[index] <= 0 then
                AppendError(context, ErrorScope.Core, string.format("%s 的条件视频 VideoIds[%s] 缺少 VideoConditionIds[%s]", owner, index, index))
            end
        end
        for index in ipairs(stageConfig.VideoConditionIds) do
            if index > #stageConfig.VideoIds then
                AppendError(context, ErrorScope.Core, string.format("%s 配置了没有对应 VideoIds[%s] 的 VideoConditionIds[%s]", owner, index, index))
            end
        end

        if #stageConfig.MonsterHeads ~= #stageConfig.MonsterReplaceOrders then
            AppendError(context, ErrorScope.Core, string.format("%s 的 MonsterHeads 与 MonsterReplaceOrders 数量必须一致", owner))
        end
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateAchievementTypes(context)
    local achievementType = context.EnumConst.ACHIEVEMENT_TYPE
    for achievementId, achievementConfig in pairs(context.Configs.Achievement) do
        local owner = string.format("BigWorldMainlineAchievement Id=%s", achievementId)
        local type = achievementConfig.Type
        if type ~= achievementType.NORMAL and type ~= achievementType.SPECIAL and type ~= achievementType.HIDE then
            AppendError(context, ErrorScope.Core, string.format("%s 的 Type=%s 不合法", owner, type))
        end
    end
end

---集中校验全部挑战任务的同下标配对，界面只展示首个任务。
---@param context XMainLineBWConfigValidationContext
local function ValidateChallengeTasks(context)
    local configs = context.Configs.ChallengeReward
    if not configs then
        AppendError(context, ErrorScope.Core, "BigWorldMainlineChallengeReward读取失败，请检查挑战奖励表")
        return
    end

    for stageId, config in pairs(configs) do
        if #config.ChallengeQuestIds ~= #config.ChallengeQuestObjectiveIds then
            local message = string.format("BigWorldMainlineChallengeReward StageId=%s 的 ChallengeQuestIds 与 ChallengeQuestObjectiveIds 数组必须等长，请检查同下标配对", stageId)
            AppendError(context, ErrorScope.Core, message)
        end
    end
end

---评分校验只收集错误，不建立运行时索引；数组缺项不会中断其余规则。
---@param context XMainLineBWConfigValidationContext
local function ValidateChallengeRatings(context)
    local configs = context.Configs.ChallengeRating
    if not configs then
        AppendError(context, ErrorScope.Core, "BigWorldMainlineChallengeRating读取失败，请检查客户端评分表")
        return
    end

    ---@type table<number, XMainLineBWRatingGroupValidationData>
    local ratingGroups = {}
    local ratingCount = 0
    for ratingId, config in pairs(configs) do
        ratingCount = ratingCount + 1
        local owner = string.format("BigWorldMainlineChallengeRating Id=%s", ratingId)
        if config.Desc == "" or config.Icon == "" then
            AppendError(context, ErrorScope.Core, owner .. "的描述或图片为空")
        end
        if #config.GroupIds ~= #config.MaxPassTimes then
            AppendError(context, ErrorScope.Core, owner .. "的评分组与耗时数组必须等长")
        end

        local configuredGroupIds = {}
        for index, groupId in ipairs(config.GroupIds) do
            if groupId <= 0 or configuredGroupIds[groupId] then
                local message = string.format("%s的评分组Id=%s无效或重复", owner, groupId)
                AppendError(context, ErrorScope.Core, message)
            else
                configuredGroupIds[groupId] = true
                local group = ratingGroups[groupId]
                if not group then
                    group = { RatingCount = 0, UnlimitedCount = 0, RatingIdsByPassTimeSeconds = {} }
                    ratingGroups[groupId] = group
                end
                group.RatingCount = group.RatingCount + 1

                local maxPassTime = config.MaxPassTimes[index]
                if maxPassTime ~= nil then
                    if maxPassTime < 0 then
                        local message = string.format("%s的MaxPassTimes[%s]耗时上限不能为负数", owner, index)
                        AppendError(context, ErrorScope.Core, message)
                    elseif maxPassTime == 0 then
                        group.UnlimitedCount = group.UnlimitedCount + 1
                    else
                        local maxPassTimeSeconds = math.floor(maxPassTime / MillisecondsPerSecond)
                        local existingRatingId = group.RatingIdsByPassTimeSeconds[maxPassTimeSeconds]
                        if existingRatingId then
                            local message = string.format("BigWorldMainlineChallengeRating评分组Id=%s的Id=%s与Id=%s换算后的整数秒门槛重复", groupId, existingRatingId, ratingId)
                            AppendError(context, ErrorScope.Core, message)
                        else
                            group.RatingIdsByPassTimeSeconds[maxPassTimeSeconds] = ratingId
                        end
                    end
                end
            end
        end
    end

    for groupId, group in pairs(ratingGroups) do
        local owner = string.format("BigWorldMainlineChallengeRating评分组Id=%s", groupId)
        if group.RatingCount ~= ratingCount then
            AppendError(context, ErrorScope.Core, owner .. "缺少评分档位")
        end
        if group.UnlimitedCount == 0 then
            AppendError(context, ErrorScope.Core, owner .. "必须配置最低评分的不限时门槛")
        elseif group.UnlimitedCount > 1 then
            AppendError(context, ErrorScope.Core, owner .. "只能有一个不限时门槛")
        end
    end

    for stageId, stageConfig in pairs(context.Configs.Stage) do
        local groupId = stageConfig.RatingGroupId
        if groupId ~= 0 and not ratingGroups[groupId] then
            local message = string.format("BigWorldMainlineStage StageId=%s的RatingGroupId=%s无效或引用了不存在的评分组", stageId, groupId)
            AppendError(context, ErrorScope.Core, message)
        end
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateTreasures(context)
    for treasureId, treasureConfig in pairs(context.Configs.Treasure) do
        local owner = string.format("BigWorldMainlineTreasure Id=%s", treasureId)
        if #treasureConfig.StageCounts == 0 then
            AppendError(context, ErrorScope.Core, string.format("%s 未配置 StageCounts", owner))
        end
        if #treasureConfig.StageCounts ~= #treasureConfig.RewardIds or #treasureConfig.StageCounts ~= #treasureConfig.HighlightRewardIds then
            AppendError(context, ErrorScope.Core, string.format("%s 的 StageCounts、RewardIds、HighlightRewardIds 数量必须一致", owner))
        end
        ValidateStrictlyIncreasing(context, treasureConfig.StageCounts, owner, "StageCounts")
    end
end

--endregion

--region 消息配置

---只遍历玩家实际能走到的路径；AVG 仅能作为入口且没有后续内容。
---@param context XMainLineBWConfigValidationContext
---@param contentId number
---@param visiting table<number, boolean>
---@param visited table<number, boolean>
local function VisitMessageContent(context, contentId, visiting, visited)
    if visiting[contentId] then
        local message = string.format("BigWorldMainlineMessageContents 存在循环引用，ContentId=%s", contentId)
        AppendError(context, ErrorScope.Message, message)
        return
    end
    if visited[contentId] then
        return
    end

    local contentConfigs = context.Configs.MessageContent
    local contentConfig = contentConfigs[contentId]
    if not contentConfig then
        return
    end
    local avgType = context.EnumConst.MESSAGE_CONTENT_TYPE.AVG
    if contentConfig.Type == avgType then
        visited[contentId] = true
        return
    end

    visiting[contentId] = true
    for _, nextContentId in ipairs(contentConfig.NextContentIds) do
        local nextConfig = contentConfigs[nextContentId]
        if nextConfig and nextConfig.Type ~= avgType then
            VisitMessageContent(context, nextContentId, visiting, visited)
        end
    end
    visiting[contentId] = nil
    visited[contentId] = true
end

---校验旧对话的选项数量与跳转数量。
---@param context XMainLineBWConfigValidationContext
---@param contentId number 内容标识
---@param contentConfig XTableBigWorldMainlineMessageContents
local function ValidateExploreContentChoices(context, contentId, contentConfig)
    local confirmCount = #contentConfig.ConfirmContents
    local nextCount = #contentConfig.NextContentIds

    local message
    if confirmCount == 0 then
        message = string.format("BigWorldMainlineMessageContents Id=%s 未配置 ConfirmContents", contentId)
    elseif nextCount > 0 and nextCount ~= confirmCount then
        message = string.format("BigWorldMainlineMessageContents Id=%s 的 NextContentIds 与 ConfirmContents 数量必须一致", contentId)
    elseif nextCount == 0 and confirmCount ~= 1 then
        message = string.format("BigWorldMainlineMessageContents Id=%s 是终止节点，只能配置一个结束选项", contentId)
    end
    if message then
        AppendError(context, ErrorScope.Message, message)
    end
end

---逐行检查字段和直接引用，再从位置入口检查循环与不可达内容。
---@param context XMainLineBWConfigValidationContext
local function ValidateMessageContents(context)
    local configs = context.Configs
    local avgType = context.EnumConst.MESSAGE_CONTENT_TYPE.AVG
    for contentId, contentConfig in pairs(configs.MessageContent) do
        if contentConfig.Type == avgType then
            local storyId = contentConfig.StoryId or ""
            if not string.find(storyId, "%S") then
                local message = string.format("BigWorldMainlineMessageContents Id=%s 的 AVG 未配置 StoryId", contentId)
                AppendError(context, ErrorScope.Message, message)
            end
            if #contentConfig.NextContentIds > 0 then
                local message = string.format("BigWorldMainlineMessageContents Id=%s 的 AVG 不能配置 NextContentIds", contentId)
                AppendError(context, ErrorScope.Message, message)
            end
        else
            ValidateExploreContentChoices(context, contentId, contentConfig)
            for _, nextContentId in ipairs(contentConfig.NextContentIds) do
                local nextConfig = configs.MessageContent[nextContentId]
                local message
                if not nextConfig then
                    message = string.format("BigWorldMainlineMessageContents Id=%s 引用了不存在的 NextContentId=%s", contentId, nextContentId)
                elseif nextConfig.Type == avgType then
                    message = string.format("BigWorldMainlineMessageContents Id=%s 不能将 AVG %s 配为后续内容", contentId, nextContentId)
                end
                if message then
                    AppendError(context, ErrorScope.Message, message)
                end
            end
        end
    end

    local visiting = {}
    local visited = {}
    for _, positionConfig in pairs(configs.MessagePosition) do
        VisitMessageContent(context, positionConfig.BeginContentId, visiting, visited)
    end
    for contentId in pairs(configs.MessageContent) do
        if not visited[contentId] then
            local message = string.format("BigWorldMainlineMessageContents Id=%s 未被任何 BeginContentId 路径引用", contentId)
            AppendError(context, ErrorScope.Message, message)
        end
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateMessages(context)
    local configs = context.Configs
    local groupedPositionIds = {}
    for chapterId, groupConfig in pairs(configs.MessageGroup) do
        if not configs.Chapter[chapterId] then
            AppendError(context, ErrorScope.Message, string.format("BigWorldMainlineMessageGroups ChapterId=%s 引用了不存在的章节", chapterId))
        end
        if #groupConfig.MessagePositionIds == 0 then
            AppendError(context, ErrorScope.Message, string.format("BigWorldMainlineMessageGroups ChapterId=%s 未配置 MessagePositionIds", chapterId))
        end
        for _, positionId in ipairs(groupConfig.MessagePositionIds) do
            if groupedPositionIds[positionId] then
                AppendError(context, ErrorScope.Message, string.format("BigWorldMainlineMessagePosition Id=%s 被多个章节重复引用", positionId))
            end
            groupedPositionIds[positionId] = true
            if not configs.MessagePosition[positionId] then
                AppendError(context, ErrorScope.Message, string.format("BigWorldMainlineMessageGroups ChapterId=%s 引用了不存在的 MessagePositionId=%s", chapterId, positionId))
            end
        end
    end

    for positionId, positionConfig in pairs(configs.MessagePosition) do
        if not configs.MessageContent[positionConfig.BeginContentId] then
            AppendError(context, ErrorScope.Message, string.format("BigWorldMainlineMessagePosition Id=%s 引用了不存在的 BeginContentId=%s", positionId, positionConfig.BeginContentId))
        end
        if not groupedPositionIds[positionId] then
            AppendError(context, ErrorScope.Message, string.format("BigWorldMainlineMessagePosition Id=%s 未被任何 MessagePositionIds 引用", positionId))
        end
    end

    ValidateMessageContents(context)
end

--endregion

--region 章节区域

---@param context XMainLineBWConfigValidationContext
---@return table<number, boolean> groupedAreaIds
local function ValidateStageAreaGroups(context)
    local configs = context.Configs
    local groupedAreaIds = {}
    for chapterId, areaGroupConfig in pairs(configs.StageAreaGroup) do
        if not configs.Chapter[chapterId] then
            AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageAreaGroup ChapterId=%s 引用了不存在的章节", chapterId))
        end
        if #areaGroupConfig.AreaIds == 0 then
            AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageAreaGroup ChapterId=%s 未配置 AreaIds", chapterId))
        end

        local chapterMessagePositionIds = {}
        local messageGroupConfig = configs.MessageGroup[chapterId]
        if messageGroupConfig then
            for _, positionId in ipairs(messageGroupConfig.MessagePositionIds) do
                chapterMessagePositionIds[positionId] = true
            end
        end

        for _, areaId in ipairs(areaGroupConfig.AreaIds) do
            if groupedAreaIds[areaId] then
                AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageArea Id=%s 被多个章节重复引用", areaId))
            end
            groupedAreaIds[areaId] = true

            local areaConfig = configs.StageArea[areaId]
            if not areaConfig then
                AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageAreaGroup ChapterId=%s 引用了不存在的 AreaId=%s", chapterId, areaId))
            else
                for _, stageId in ipairs(areaConfig.AreaStageIds) do
                    local stageConfig = configs.Stage[stageId]
                    if not stageConfig then
                        AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageArea Id=%s 引用了不存在的 StageId=%s", areaId, stageId))
                    elseif stageConfig.ChapterId ~= chapterId then
                        AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageArea Id=%s 的 StageId=%s 属于 ChapterId=%s，不是 %s", areaId, stageId, stageConfig.ChapterId, chapterId))
                    end
                end
                for _, positionId in ipairs(areaConfig.AreaMessagePositionIds) do
                    if not chapterMessagePositionIds[positionId] then
                        AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageArea Id=%s 的 MessagePositionId=%s 不属于 ChapterId=%s", areaId, positionId, chapterId))
                    end
                end
            end
        end
    end
    return groupedAreaIds
end

---@param context XMainLineBWConfigValidationContext
---@param groupedAreaIds table<number, boolean>
local function ValidateStageAreaDefinitions(context, groupedAreaIds)
    local usedStageIds = {}
    for areaId, areaConfig in pairs(context.Configs.StageArea) do
        if not groupedAreaIds[areaId] then
            AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageArea Id=%s 未被任何 BigWorldMainlineStageAreaGroup.AreaIds 引用", areaId))
        end
        if #areaConfig.AreaStageIds == 0 then
            AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageArea Id=%s 必须至少配置一个 AreaStageIds", areaId))
        end

        local containsCenterStage = false
        for _, stageId in ipairs(areaConfig.AreaStageIds) do
            containsCenterStage = containsCenterStage or stageId == areaConfig.CenterStageId
            if usedStageIds[stageId] then
                AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStage StageId=%s 被多个 BigWorldMainlineStageArea 重复引用", stageId))
            end
            usedStageIds[stageId] = true
        end
        if not containsCenterStage then
            AppendError(context, ErrorScope.StageArea, string.format("BigWorldMainlineStageArea Id=%s 的 CenterStageId=%s 必须属于 AreaStageIds", areaId, areaConfig.CenterStageId))
        end
    end
end

---@param context XMainLineBWConfigValidationContext
local function ValidateStageAreas(context)
    local groupedAreaIds = ValidateStageAreaGroups(context)
    ValidateStageAreaDefinitions(context, groupedAreaIds)
end

--endregion

--region 对外接口

---收集 MainLineBW 全部配置关系和功能契约错误，不修改输入配置。
---@param enumConst table
---@param configs XMainLineBWConfigValidationConfigs
---@return table<string, string[]> errorsByScope
function XMainLineBWConfigValidator.CollectErrors(enumConst, configs)
    ---@type XMainLineBWConfigValidationContext
    local context = {
        EnumConst = enumConst,
        Configs = configs,
        ErrorsByScope = CreateErrorsByScope(),
    }

    ValidateMainRoutes(context)
    ValidateMainChapterRelations(context)
    ValidateChapterStageRelations(context)
    ValidateAutoEnterNextStageRequiredFields(context)
    ValidateAutoEnterNextStageCycles(context)
    ValidateStageGroups(context)
    ValidateMainFeatures(context)
    ValidateChapterFeatures(context)
    ValidateStageFeatures(context)
    ValidateChallengeTasks(context)
    ValidateChallengeRatings(context)
    ValidateAchievementTypes(context)
    ValidateTreasures(context)
    ValidateMessages(context)
    ValidateStageAreas(context)
    return context.ErrorsByScope
end

---按固定业务域顺序输出校验错误。
---@param errorsByScope table<string, string[]>
function XMainLineBWConfigValidator.ReportErrors(errorsByScope)
    for _, scope in ipairs(ErrorScopeOrder) do
        local errors = errorsByScope[scope]
        if #errors > 0 then
            table.sort(errors)
            XLog.Error(string.format("[MainLineBW配置校验失败][%s]\n%s", scope, table.concat(errors, "\n")))
        end
    end
end

--endregion

return XMainLineBWConfigValidator
