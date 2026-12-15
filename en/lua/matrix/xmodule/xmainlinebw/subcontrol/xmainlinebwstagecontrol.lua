---@class XMainLineBWTimeScoreDisplay
---@field TimeText string 格式化后的耗时文字
---@field RatingIcon string 评分图标路径，未匹配评分时为空字符串
---@field RatingId number 评分配置标识，未匹配评分时为 NONE

---@class XMainLineBWStageControl : XControl
---@field _Model XMainLineBWModel
---@field _MainControl XMainLineBWControl
local XMainLineBWStageControl = XClass(XControl, "XMainLineBWStageControl", true)

local MillisecondsPerSecond = 1000

--- XControl 基类要求子类覆盖 OnRelease，当前没有需要手工释放的资源。
function XMainLineBWStageControl:OnRelease()
end

--- 获取 MainLineBW 关卡配置。
---@param stageId number
---@return XTableBigWorldMainlineStage|nil
function XMainLineBWStageControl:GetStageConfig(stageId)
    return self._Model.ConfigModel:GetStageConfig(stageId)
end

---关卡未启用评分时返回空引用；已启用时按整数秒查询对应评分。
---@param stageId number 当前关卡Id
---@param passTimeSeconds number 与时间文字共用的整数秒耗时
---@return XTableBigWorldMainlineChallengeRating|nil
function XMainLineBWStageControl:GetStageRatingConfig(stageId, passTimeSeconds)
    local stageConfig = self:GetStageConfig(stageId)
    local groupId = stageConfig.RatingGroupId
    if groupId == 0 then
        return nil
    end
    return self._Model.ConfigModel:GetRatingConfigByPassTime(groupId, passTimeSeconds)
end

---时间文字与评分共用整数秒；调用方负责确认耗时可展示，不在此判断历史记录有效性。
---@param stageId number 当前实际关卡Id
---@param passTimeMilliseconds number 调用方提供的非负毫秒耗时，允许本次结算为0
---@return XMainLineBWTimeScoreDisplay
function XMainLineBWStageControl:GetStageTimeScoreDisplay(stageId, passTimeMilliseconds)
    local passTimeSeconds = math.floor(passTimeMilliseconds / MillisecondsPerSecond)
    local timeText = XUiHelper.GetTime(passTimeSeconds, XUiHelper.TimeFormatType.MINUTE_SECOND)
    local ratingConfig = self:GetStageRatingConfig(stageId, passTimeSeconds)
    local ratingIds = XMVCA.XMainLineBW.EnumConst.CHALLENGE_RATING_ID
    return {
        TimeText = timeText,
        RatingIcon = ratingConfig and ratingConfig.Icon or "",
        RatingId = ratingConfig and ratingConfig.Id or ratingIds.NONE,
    }
end

---每次读取最新历史最佳记录；原始毫秒大于0才有成绩，不附加关卡类型或首通条件。
---@param stageId number 当前实际关卡Id
---@return XMainLineBWTimeScoreDisplay|nil 无有效历史时间时返回空引用
function XMainLineBWStageControl:GetStageBestTimeScoreDisplay(stageId)
    local stageData = self:GetStageData(stageId)
    local passTimeMilliseconds = stageData and stageData.LowestPassTime
    if passTimeMilliseconds == nil or passTimeMilliseconds <= 0 then
        return nil
    end
    return self:GetStageTimeScoreDisplay(stageId, passTimeMilliseconds)
end

---查询当前关卡的全部评分门槛，未启用评分时返回空列表。
---@param stageId number 当前实际关卡Id
---@return XMainLineBWRatingTimeData[]
function XMainLineBWStageControl:GetStageRatingTimeList(stageId)
    local stageConfig = self:GetStageConfig(stageId)
    local groupId = stageConfig.RatingGroupId
    if groupId == 0 then
        return table.empty
    end
    return self._Model.ConfigModel:GetRatingTimeList(groupId)
end

---查询服务端累计关卡数据；每次读取最新对象，避免持有更新前的引用。
---@param stageId number
---@return XBigWorldStageDataProtocol|nil
function XMainLineBWStageControl:GetStageData(stageId)
    return XMVCA.XBigWorldGamePlay:GetStageData(stageId)
end

---关卡是否使用主线章节存档，详情页与退出按钮共用此规则。
---@param stageId number 关卡Id
---@return boolean
function XMainLineBWStageControl:HasChapterStageSave(stageId)
    return self._Model.ConfigModel:HasChapterStageSave(stageId)
end

---按章节独立木桩关配置判断身份，供设置界面控制重开入口。
---@param stageId number 当前实际关卡Id
---@return boolean
function XMainLineBWStageControl:IsTrainingStage(stageId)
    return self._Model.ConfigModel:IsTrainingStage(stageId)
end

---按统一章节存档规则决定设置界面是否直接退出。
---@param stageId number 当前实际关卡Id
---@return boolean
function XMainLineBWStageControl:IsDirectExitStage(stageId)
    return not self:HasChapterStageSave(stageId)
end

---查询当前超难关的任务与奖励配置。
---@param stageId number
---@return XTableBigWorldMainlineChallengeReward|nil
function XMainLineBWStageControl:GetChallengeRewardConfig(stageId)
    return self._Model.ConfigModel:GetChallengeRewardConfig(stageId)
end

---查询当前实际关卡的携带限制和临时赠送道具。
---@param stageId number 当前实际关卡Id
---@return XTableBigWorldMainlineStageItemLimit|nil
function XMainLineBWStageControl:GetStageItemLimitConfig(stageId)
    return self._Model.ConfigModel:GetStageItemLimitConfig(stageId)
end

--- 获取大世界通用关卡配置。
---@param stageId number
---@return XTableBigWorldStage|nil
function XMainLineBWStageControl:GetCommonStageConfig(stageId)
    return self._Model.ConfigModel:GetCommonStageConfig(stageId)
end

---战斗详情共用主副标题规则，挑战章节直接使用配置名称。
---@param stageId number 实际关卡Id
---@return string stageName 主标题，普通章节包含章节号
---@return string stageSubtitle 副标题，普通章节仅包含关卡编号
function XMainLineBWStageControl:GetStageBattleDetailNames(stageId)
    local commonStageConfig = self:GetCommonStageConfig(stageId)
    local stageConfig = self:GetStageConfig(stageId)
    local isChallengeChapter = self._Model.ConfigModel:IsChallengeChapter(stageConfig.ChapterId)
    if isChallengeChapter then
        return commonStageConfig.Name, commonStageConfig.Name
    end

    local mainId = self:GetStageMainId(stageId)
    local mainConfig = self._Model.ConfigModel:GetMainConfig(mainId)
    local orderSuffix = stageConfig.OrderSuffix or ""
    local stageName = string.format("%s-%s%s %s", mainConfig.Title, commonStageConfig.OrderId, orderSuffix, commonStageConfig.Name)
    local stageSubtitle = string.format("%s%s %s", commonStageConfig.OrderId, orderSuffix, commonStageConfig.Name)
    return stageName, stageSubtitle
end

---战斗成功和失败共用结算名称，普通章节保留编号与名称之间无空格的格式。
---@param stageId number 实际关卡Id
---@return string
function XMainLineBWStageControl:GetStageBattleResultName(stageId)
    local commonStageConfig = self:GetCommonStageConfig(stageId)
    local stageConfig = self:GetStageConfig(stageId)
    local isChallengeChapter = self._Model.ConfigModel:IsChallengeChapter(stageConfig.ChapterId)
    if isChallengeChapter then
        return commonStageConfig.Name
    end

    local orderSuffix = stageConfig.OrderSuffix or ""
    return string.format("%s%s%s", commonStageConfig.OrderId, orderSuffix, commonStageConfig.Name)
end

---剧情详情和章节结算共用名称，普通章节编号与名称之间保留空格，不带后缀。
---@param stageId number 实际关卡Id
---@return string
function XMainLineBWStageControl:GetStageChapterName(stageId)
    local commonStageConfig = self:GetCommonStageConfig(stageId)
    local stageConfig = self:GetStageConfig(stageId)
    if self._Model.ConfigModel:IsChallengeChapter(stageConfig.ChapterId) then
        return commonStageConfig.Name
    end

    local mainId = self._Model.ConfigModel:GetChapterMainId(stageConfig.ChapterId)
    local mainConfig = self._Model.ConfigModel:GetMainConfig(mainId)
    return string.format("%s-%s %s", mainConfig.Title, commonStageConfig.OrderId, commonStageConfig.Name)
end

---设置页当前关卡标题，挑战章节使用名称，普通章节保留多语言编号格式。
---@param stageId number 实际关卡Id
---@return string
function XMainLineBWStageControl:GetStageCurrentTitle(stageId)
    local commonStageConfig = self:GetCommonStageConfig(stageId)
    local stageConfig = self:GetStageConfig(stageId)
    if self._Model.ConfigModel:IsChallengeChapter(stageConfig.ChapterId) then
        return commonStageConfig.Name
    end

    local mainId = self._Model.ConfigModel:GetChapterMainId(stageConfig.ChapterId)
    local mainConfig = self._Model.ConfigModel:GetMainConfig(mainId)
    local currentStageFormat = XUiHelper.GetText("MainLineBWCurrentStage")
    return string.format(currentStageFormat, mainConfig.Title, commonStageConfig.OrderId)
end

---@param stageId number
---@return string|nil
function XMainLineBWStageControl:GetBeginStoryId(stageId)
    return XMVCA.XBigWorldGamePlay:GetBeginStoryId(stageId)
end

--- 关卡是否解锁。
---@param stageId number
---@return boolean isUnlocked
---@return string tips
function XMainLineBWStageControl:IsStageUnlocked(stageId)
    return self._Model.QueryModel:IsStageUnlocked(stageId)
end

--- 关卡是否显示。
---@param stageId number
---@return boolean
function XMainLineBWStageControl:IsStageShow(stageId)
    return self._Model.QueryModel:IsStageShow(stageId)
end

--- 关卡是否通关。
---@param stageId number
---@return boolean isPassed
---@return string|nil tips
function XMainLineBWStageControl:IsStagePassed(stageId)
    return self._Model.QueryModel:IsStagePassed(stageId)
end

--- 获取关卡所属章节。
---@param stageId number
---@return number
function XMainLineBWStageControl:GetStageChapterId(stageId)
    return self._Model.ConfigModel:GetStageChapterId(stageId)
end

--- 获取关卡所属主章节。
---@param stageId number
---@return number
function XMainLineBWStageControl:GetStageMainId(stageId)
    return self._Model.ConfigModel:GetStageMainId(stageId)
end

--- 获取章节的关卡节点展示数据。
---@param chapterId number
---@return XMainLineBWStageNodeData[]
function XMainLineBWStageControl:GetChapterStageNodeDataList(chapterId)
    return self._Model.ConfigModel:GetChapterStageNodeDataList(chapterId)
end

---根据组内任意关卡获取所属地图节点数据。
---@param stageId number
---@return XMainLineBWStageNodeData|nil
function XMainLineBWStageControl:GetStageNodeData(stageId)
    return self._Model.ConfigModel:GetStageNodeDataByStageId(stageId)
end

---获取章节当前推荐关卡对应的可见节点下标。
---@param chapterId number
---@return number stageNodeIndex
function XMainLineBWStageControl:GetChapterRecommendedStageNodeIndex(chapterId)
    local recommendedStageId = self._Model.QueryModel:GetChapterRecommendedStageId(chapterId)
    if recommendedStageId == 0 then
        return 0
    end

    for stageNodeIndex, stageNodeData in ipairs(self:GetChapterStageNodeDataList(chapterId)) do
        for _, stageId in ipairs(stageNodeData.StageIds) do
            if stageId == recommendedStageId then
                return stageNodeIndex
            end
        end
    end
    XLog.Error(string.format("MainLineBW章节%s的推荐关卡%s没有对应地图节点", tostring(chapterId), tostring(recommendedStageId)))
    return 0
end

---地图节点是否已经通关；忽略进度的关卡不阻塞节点完成状态。
---@param stageNodeData XMainLineBWStageNodeData
---@return boolean
function XMainLineBWStageControl:IsStageNodePassed(stageNodeData)
    for _, stageId in ipairs(stageNodeData.StageIds) do
        local stageConfig = self:GetStageConfig(stageId)
        if not stageConfig.Ignore and not self:IsStagePassed(stageId) then
            return false
        end
    end
    return true
end

---@param stageNodeData XMainLineBWStageNodeData
---@return boolean
function XMainLineBWStageControl:IsStageNodeShown(stageNodeData)
    return self:IsStageShow(stageNodeData.EntryStageId)
end

--- 节点内任意关卡配置长剧情标识时显示长剧情节点。
---@param stageNodeData XMainLineBWStageNodeData
---@return boolean
function XMainLineBWStageControl:IsStageNodeLongStory(stageNodeData)
    for _, stageId in ipairs(stageNodeData.StageIds) do
        local stageConfig = self:GetStageConfig(stageId)
        if stageConfig.IsLongStory then
            return true
        end
    end
    return false
end

---@param stageNodeData XMainLineBWStageNodeData
---@return boolean isUnlocked
---@return string tips
function XMainLineBWStageControl:IsStageNodeUnlocked(stageNodeData)
    return self:IsStageUnlocked(stageNodeData.EntryStageId)
end

--- 获取节点实际需要打开的关卡。外部指定关卡未解锁时，回退到组内首个已解锁关卡。
---@param stageNodeData XMainLineBWStageNodeData
---@param preferredStageId number|nil 希望打开的组内关卡；为空时使用节点入口关卡
---@return number|nil stageId 节点内不存在已解锁关卡时返回 nil
function XMainLineBWStageControl:ResolveStageNodeOpenStageId(stageNodeData, preferredStageId)
    local targetStageId = preferredStageId or stageNodeData.EntryStageId
    if self:IsStageUnlocked(targetStageId) then
        return targetStageId
    end

    for _, stageId in ipairs(stageNodeData.StageIds) do
        if self:IsStageUnlocked(stageId) then
            return stageId
        end
    end

    return nil
end

---@class XMainLineBWStageAchievementInfo
---@field Index number 同类型成就按关卡与配置顺序排列的序号
---@field Name string
---@field Desc string
---@field BriefDesc string
---@field UndoneDesc string
---@field FullDesc string
---@field Type number
---@field IsUnLock boolean 历史完成状态
---@field IsFightUnLock boolean 当前存档Pending已达成且尚未转正，非战中查询为false

---根据配置和累计完成状态构建单条成就，保留既有文案规则与返回字段。
---@param achievementConfig XTableBigWorldMainlineAchievement
---@param isCompleted boolean
---@param specialAchievementType number
---@param defaultUndoneDescription string
---@return XMainLineBWStageAchievementInfo
local function BuildStageAchievementInfo(achievementConfig, isCompleted, specialAchievementType, defaultUndoneDescription)
    local description = achievementConfig.Desc or ""
    local briefDescription = achievementConfig.BriefDesc or ""
    local fullDescription = description .. briefDescription
    local undoneDescription = achievementConfig.UndoneDesc or ""
    local isSpecial = achievementConfig.Type == specialAchievementType
    if string.IsNilOrEmpty(undoneDescription) then
        undoneDescription = isSpecial and defaultUndoneDescription or fullDescription
    end

    return {
        Name = achievementConfig.Name,
        Desc = description,
        BriefDesc = briefDescription,
        UndoneDesc = undoneDescription,
        FullDesc = fullDescription,
        Type = achievementConfig.Type,
        IsUnLock = isCompleted,
    }
end

---按关卡与配置顺序构建成就列表，再按类型及原始序号排序。
---@param stageIds number[]
---@param includePending boolean|nil 战中传true，默认只查询历史成就
---@return XMainLineBWStageAchievementInfo[]
function XMainLineBWStageControl:_BuildStageAchievementInfos(stageIds, includePending)
    local specialAchievementType = XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE.SPECIAL
    local defaultUndoneDesc
    local achievementInfos = {}
    for _, stageId in ipairs(stageIds) do
        local stageConfig = self:GetStageConfig(stageId)
        if #stageConfig.AchievementIds > 0 then
            if defaultUndoneDesc == nil then
                local clientConfig = self._MainControl:GetClientConfig("StageAchievementUnlockDesc")
                defaultUndoneDesc = clientConfig and clientConfig.Params[1] or ""
            end

            for _, achievementId in ipairs(stageConfig.AchievementIds) do
                local achievementConfig = self._Model.ConfigModel:GetStageAchievementConfig(achievementId)
                local isCompleted = XMVCA.XBigWorldGamePlay:IsStageAchievementCompleted(stageId, achievementId)
                local isFightCompleted = includePending == true and not isCompleted and XMVCA.XBigWorldGamePlay:IsStageAchievementCompleted(stageId, achievementId, true)
                local achievementInfo = BuildStageAchievementInfo(achievementConfig, isCompleted, specialAchievementType, defaultUndoneDesc)
                achievementInfo.IsFightUnLock = isFightCompleted
                achievementInfo.Index = #achievementInfos + 1
                table.insert(achievementInfos, achievementInfo)
            end
        end
    end

    if #achievementInfos == 0 then
        return table.empty
    end
    table.sort(achievementInfos, function(a, b)
        if a.Type ~= b.Type then
            return a.Type < b.Type
        end
        return a.Index < b.Index
    end)
    return achievementInfos
end

---获取单个实际关卡的成就，用于战斗详情和成就详情弹窗。
---@param stageId number
---@return XMainLineBWStageAchievementInfo[]
function XMainLineBWStageControl:GetStageAchievementInfos(stageId)
    return self:_BuildStageAchievementInfos({ stageId })
end

---获取地图节点内全部关卡的成就。
---@param stageId number 组内任意关卡
---@return XMainLineBWStageAchievementInfo[]
function XMainLineBWStageControl:GetStageNodeAchievementInfos(stageId)
    local stageNodeData = self:GetStageNodeData(stageId)
    return self:_BuildStageAchievementInfos(stageNodeData.StageIds)
end

---战中与结算共用成就范围；没有地图节点的独立关卡按单关处理。
---@param stageId number 当前实际关卡Id
---@return number[]
function XMainLineBWStageControl:_GetEffectiveAchievementStageIds(stageId)
    local stageNodeData = self:GetStageNodeData(stageId)
    if stageNodeData and stageNodeData.IsAchievementCombined then
        return stageNodeData.StageIds
    end
    return { stageId }
end

---仅检查有效范围内的成就配置，不读取完成状态或构建展示列表。
---@param stageId number 当前实际关卡Id
---@return boolean
function XMainLineBWStageControl:HasEffectiveAchievements(stageId)
    local stageIds = self:_GetEffectiveAchievementStageIds(stageId)
    for _, memberStageId in ipairs(stageIds) do
        local stageConfig = self:GetStageConfig(memberStageId)
        if #stageConfig.AchievementIds > 0 then
            return true
        end
    end
    return false
end

---获取战中与结算共用的成就，由组合配置决定是否聚合节点内全部关卡。
---@param stageId number 当前实际关卡Id
---@param includePending boolean|nil 战中传true，默认只查询历史成就
---@return XMainLineBWStageAchievementInfo[]
function XMainLineBWStageControl:GetEffectiveAchievementInfos(stageId, includePending)
    local stageIds = self:_GetEffectiveAchievementStageIds(stageId)
    return self:_BuildStageAchievementInfos(stageIds, includePending)
end

--- 根据条件选择关卡视频。
---@param stageId number
---@return number|nil
function XMainLineBWStageControl:GetStageVideoId(stageId)
    local stageConfig = self:GetStageConfig(stageId)
    if not stageConfig or #stageConfig.VideoIds == 0 then
        return nil
    end
    -- 第一项是默认视频；后续项按相同下标的条件选择。
    for index = 2, #stageConfig.VideoIds do
        local conditionId = stageConfig.VideoConditionIds[index]
        if XConditionManager.CheckCondition(conditionId) then
            return stageConfig.VideoIds[index]
        end
    end
    return stageConfig.VideoIds[1]
end

--- 获取章节最近通关的关卡。
---@param chapterId number
---@return number
function XMainLineBWStageControl:GetLastPassStage(chapterId)
    return self._Model.RuntimeModel:GetLastPassStage(chapterId)
end

return XMainLineBWStageControl
