---@class XMainLineBWQueryModel : XModelBase
---@field _MainModel XMainLineBWModel
local XMainLineBWQueryModel = XClass(XModelBase, "XMainLineBWQueryModel")

function XMainLineBWQueryModel:ClearPrivate()
    -- 查询层不持有 Control 生命周期缓存。
end

function XMainLineBWQueryModel:ResetAll()
    -- 查询结果全部由配置和运行态实时计算。
end

---@param mainId number
---@return boolean isUnlocked
---@return string tips
function XMainLineBWQueryModel:IsMainUnlocked(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return false, ""
    end

    local firstTips
    for _, chapterId in ipairs(mainConfig.ChapterIds) do
        local isUnlocked, tips = self:IsChapterUnlocked(chapterId)
        if isUnlocked then
            return true, ""
        end
        firstTips = firstTips or tips
    end
    return false, firstTips or ""
end

---@param mainId number
---@return boolean
function XMainLineBWQueryModel:IsMainPassed(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return false
    end
    for _, chapterId in ipairs(mainConfig.ChapterIds) do
        if not self:IsChapterPassed(chapterId) then
            return false
        end
    end
    return true
end

---@param mainId number
---@return number current
---@return number maximum
function XMainLineBWQueryModel:GetMainProgress(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return 0, 0
    end

    local current = 0
    local maximum = 0
    for _, chapterId in ipairs(mainConfig.ChapterIds) do
        local chapterCurrent, chapterMaximum = self:GetChapterProgress(chapterId)
        current = current + chapterCurrent
        maximum = maximum + chapterMaximum
    end
    return current, maximum
end

---@param mainId number
---@return number current
---@return number maximum
function XMainLineBWQueryModel:GetMainAchievementProgress(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return 0, 0
    end

    local current = 0
    for _, chapterId in ipairs(mainConfig.ChapterIds) do
        local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(chapterId)
        for _, stageId in ipairs(chapterConfig.StageIds) do
            local completedCount = self:GetStageAchievementMap(stageId)
            current = current + completedCount
        end
    end

    if mainConfig.AchievementRewardId == 0 then
        return current, 0
    end
    local achievementRewardConfig = self._MainModel.ConfigModel:GetAchievementRewardConfig(mainConfig.AchievementRewardId)
    return current, achievementRewardConfig and achievementRewardConfig.Count or 0
end

---@param mainId number
---@return boolean
function XMainLineBWQueryModel:IsMainTreasureComplete(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig or mainConfig.TreasureId == 0 then
        return true
    end

    local treasureConfig = self._MainModel.ConfigModel:GetTreasureConfig(mainConfig.TreasureId)
    for index in ipairs(treasureConfig.StageCounts) do
        if not self._MainModel.RuntimeModel:IsMainTreasureReceived(mainId, index - 1) then
            return false
        end
    end
    return true
end

---@param mainId number
---@return boolean
function XMainLineBWQueryModel:HasMainNewTag(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return false
    end
    for _, chapterId in ipairs(mainConfig.ChapterIds) do
        if self:IsChapterUnlocked(chapterId) and not self:IsChapterPassed(chapterId) then
            return true
        end
    end
    return false
end

--- 任一子章节的活动时间生效时，主章节显示限时开放标签，不受通关状态影响。
---@param mainId number 主章节标识
---@return boolean
function XMainLineBWQueryModel:HasMainTimeLimitTag(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return false
    end
    for _, chapterId in ipairs(mainConfig.ChapterIds) do
        local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(chapterId)
        if XFunctionManager.CheckInTimeByTimeId(chapterConfig.ActivityTimeId) then
            return true
        end
    end
    return false
end

---@param mainId number
---@return boolean
function XMainLineBWQueryModel:HasMainRedPoint(mainId)
    local runtimeModel = self._MainModel.RuntimeModel
    local current, maximum = self:GetMainAchievementProgress(mainId)
    if not runtimeModel:IsAchievementReceived(mainId) and maximum > 0 and current >= maximum then
        return true
    end

    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return false
    end
    if mainConfig.TreasureId ~= 0 then
        local treasureConfig = self._MainModel.ConfigModel:GetTreasureConfig(mainConfig.TreasureId)
        local passedCount = self:GetMainProgress(mainId)
        for index, requiredCount in ipairs(treasureConfig.StageCounts) do
            local isReceived = runtimeModel:IsMainTreasureReceived(mainId, index - 1)
            if not isReceived and passedCount >= requiredCount then
                return true
            end
        end
    end

    if XTool.IsNumberValidEx(mainConfig.TaskGroupId) then
        return XDataCenter.TaskManager.CheckStoryTaskCanGet(mainConfig.TaskGroupId)
    end
    return false
end

--- 查找主章节在聚合入口中应展示的当前进度关卡。
---@param mainConfig XTableBigWorldMainlineMain
---@return number chapterId
---@return number|nil stageId
function XMainLineBWQueryModel:_FindMainUiProgressStage(mainConfig)
    local progressChapterId = mainConfig.ChapterIds[1]
    local firstChapterConfig = self._MainModel.ConfigModel:GetChapterConfig(progressChapterId)
    local progressStageId = firstChapterConfig.StageIds[1]
    local chapterCount = #mainConfig.ChapterIds
    for chapterIndex, chapterId in ipairs(mainConfig.ChapterIds) do
        if not self:IsChapterPassed(chapterId) or chapterIndex == chapterCount then
            local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(chapterId)
            for _, stageId in ipairs(chapterConfig.StageIds) do
                local stageConfig = self._MainModel.ConfigModel:GetStageConfig(stageId)
                if not stageConfig.Ignore then
                    if self:IsStagePassed(stageId) then
                        progressChapterId = chapterId
                        progressStageId = stageId
                    elseif self:IsStageUnlocked(stageId) and self:IsStageShow(stageId) then
                        return chapterId, stageId
                    end
                end
            end
        end
    end
    return progressChapterId, progressStageId
end

---主界面使用中文模式名，挑战章节的进度直接显示关卡配置名称。
---@param mainId number
---@return string|nil progress
---@return string|nil difficulty 中文模式名称
function XMainLineBWQueryModel:GetMainUiProgress(mainId)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig or #mainConfig.ChapterIds == 0 then
        return nil, nil
    end

    local progressChapterId, progressStageId = self:_FindMainUiProgressStage(mainConfig)
    if not progressStageId then
        return nil, nil
    end

    local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(progressChapterId)
    local stageConfig = self._MainModel.ConfigModel:GetCommonStageConfig(progressStageId)
    local isChallengeChapter = self._MainModel.ConfigModel:IsChallengeChapter(progressChapterId)
    if isChallengeChapter then
        return stageConfig.Name, chapterConfig.ChapterOptionName
    else
        local progress = string.format("%s-%s", mainConfig.Title, stageConfig.OrderId)
        return progress, chapterConfig.ChapterOptionName
    end
end

---@param mainId number
---@param index number ChapterIds 中的展示顺序
---@return number|nil
function XMainLineBWQueryModel:GetChapterIdByIndex(mainId, index)
    local mainConfig = self._MainModel.ConfigModel:GetMainConfig(mainId)
    if not mainConfig then
        return nil
    end
    return mainConfig.ChapterIds[index]
end

---@param chapterId number
---@return boolean isUnlocked
---@return string tips
function XMainLineBWQueryModel:IsChapterUnlocked(chapterId)
    local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(chapterId)
    if not chapterConfig then
        return false, ""
    end

    if chapterConfig.OpenCondition ~= 0 then
        return XConditionManager.CheckCondition(chapterConfig.OpenCondition)
    end
    return true, ""
end

---@param chapterId number
---@return boolean
function XMainLineBWQueryModel:IsChapterPassed(chapterId)
    local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(chapterId)
    if not chapterConfig then
        return false
    end
    for _, stageId in ipairs(chapterConfig.StageIds) do
        local stageConfig = self._MainModel.ConfigModel:GetStageConfig(stageId)
        if not stageConfig.Ignore and not self:IsStagePassed(stageId) then
            return false
        end
    end
    return true
end

---@param chapterId number
---@return number current
---@return number maximum
function XMainLineBWQueryModel:GetChapterProgress(chapterId)
    local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(chapterId)
    if not chapterConfig then
        return 0, 0
    end

    local current = 0
    local maximum = 0
    for _, stageId in ipairs(chapterConfig.StageIds) do
        local stageConfig = self._MainModel.ConfigModel:GetStageConfig(stageId)
        if not stageConfig.Ignore then
            maximum = maximum + 1
            if self:IsStagePassed(stageId) then
                current = current + 1
            end
        end
    end
    return current, maximum
end

---@param chapterId number
---@return number challengeChapterId 0 表示没有高难关（传入的就是高难章本身时也返回 0）
function XMainLineBWQueryModel:GetChapterChallengeId(chapterId)
    local configModel = self._MainModel.ConfigModel
    local mainConfig = configModel:GetMainConfig(configModel:GetChapterMainId(chapterId), true)
    if not mainConfig then
        return 0
    end

    local hardDifficulty = XMVCA.XMainLineBW.EnumConst.CHAPTER_DIFFICULTY.HARD
    for _, siblingChapterId in ipairs(mainConfig.ChapterIds) do
        local siblingConfig = configModel:GetChapterConfig(siblingChapterId, true)
        if siblingConfig and siblingConfig.Difficult == hardDifficulty and siblingChapterId ~= chapterId then
            return siblingChapterId
        end
    end
    return 0
end

---@param chapterId number
---@return number stageId
function XMainLineBWQueryModel:GetChapterRecommendedStageId(chapterId)
    local chapterConfig = self._MainModel.ConfigModel:GetChapterConfig(chapterId)
    if not chapterConfig then
        return 0
    end

    local lastStageId = 0
    for _, stageId in ipairs(chapterConfig.StageIds) do
        lastStageId = stageId
        if self:IsStageUnlocked(stageId) and not self:IsStagePassed(stageId) then
            return stageId
        end
    end
    if lastStageId == 0 then
        return 0
    end
    return lastStageId
end

---@param stageId number
---@return boolean isUnlocked
---@return string tips
function XMainLineBWQueryModel:IsStageUnlocked(stageId)
    return XMVCA.XBigWorldGamePlay:IsStageUnlocked(stageId)
end

---@param stageId number
---@return boolean
function XMainLineBWQueryModel:IsStageShow(stageId)
    return XMVCA.XBigWorldGamePlay:IsStagePrePassed(stageId)
end

---@param stageId number
---@return boolean isPassed
---@return string|nil tips
function XMainLineBWQueryModel:IsStagePassed(stageId)
    if not self._MainModel.ConfigModel:GetStageConfig(stageId) then
        return false
    end
    return XMVCA.XBigWorldGamePlay:IsStagePassed(stageId)
end

---@param stageId number
---@return number completedCount
---@return boolean[] completedMap
function XMainLineBWQueryModel:GetStageAchievementMap(stageId)
    local stageConfig = self._MainModel.ConfigModel:GetStageConfig(stageId)
    local achievementIds = stageConfig.AchievementIds
    local achievementType = XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE
    local completedCount = 0
    local completedMap = {}
    for index, achievementId in ipairs(achievementIds) do
        local isCompleted = XMVCA.XBigWorldGamePlay:IsStageAchievementCompleted(stageId, achievementId)
        completedMap[index] = isCompleted
        if isCompleted then
            local achievementConfig = self._MainModel.ConfigModel:GetStageAchievementConfig(achievementId)
            local type = achievementConfig.Type
            if type == achievementType.NORMAL or type == achievementType.SPECIAL then
                completedCount = completedCount + 1
            end
        end
    end
    return completedCount, completedMap
end

return XMainLineBWQueryModel
