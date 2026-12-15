---@class XMainLineBWChapterControl : XControl
---@field _Model XMainLineBWModel
---@field _MainControl XMainLineBWControl
local XMainLineBWChapterControl = XClass(XControl, "XMainLineBWChapterControl", true)

--- XControl 基类要求子类覆盖 OnRelease，当前没有需要手工释放的资源。
function XMainLineBWChapterControl:OnRelease()
end

---@param mainId number
---@return XTableBigWorldMainlineMain|nil
function XMainLineBWChapterControl:GetMainConfig(mainId)
    return self._Model.ConfigModel:GetMainConfig(mainId)
end

---@param chapterId number
---@return XTableBigWorldMainlineChapter|nil
function XMainLineBWChapterControl:GetChapterConfig(chapterId)
    return self._Model.ConfigModel:GetChapterConfig(chapterId)
end

---按章节引用读取存在的动画规则。
---@param chapterId number 已存在的章节 ID
---@return XTableBigWorldMainlineAnimationRule[] ruleConfigs
function XMainLineBWChapterControl:GetChapterAnimationRuleConfigs(chapterId)
    return self._Model.ConfigModel:GetChapterAnimationRuleConfigs(chapterId)
end

--- 主章节是否全部通关。
---@param mainId number
---@return boolean
function XMainLineBWChapterControl:IsMainPassed(mainId)
    return self._Model.QueryModel:IsMainPassed(mainId)
end

--- 获取主章节进度。
---@param mainId number
---@return number current
---@return number maximum
function XMainLineBWChapterControl:GetMainProgress(mainId)
    return self._Model.QueryModel:GetMainProgress(mainId)
end

--- 主章节进度奖励是否全部领取。
---@param mainId number
---@return boolean
function XMainLineBWChapterControl:IsMainTreasureComplete(mainId)
    return self._Model.QueryModel:IsMainTreasureComplete(mainId)
end

--- 章节是否解锁。
---@param chapterId number
---@return boolean isUnlocked
---@return string tips
function XMainLineBWChapterControl:IsChapterUnlocked(chapterId)
    return self._Model.QueryModel:IsChapterUnlocked(chapterId)
end

--- 章节是否通关。
---@param chapterId number
---@return boolean
function XMainLineBWChapterControl:IsChapterPassed(chapterId)
    return self._Model.QueryModel:IsChapterPassed(chapterId)
end

--- 获取章节进度。
---@param chapterId number
---@return number current
---@return number maximum
function XMainLineBWChapterControl:GetChapterProgress(chapterId)
    return self._Model.QueryModel:GetChapterProgress(chapterId)
end

---获取章节当前推荐进入的实际关卡。
---@param chapterId number
---@return number stageId
function XMainLineBWChapterControl:GetChapterRecommendedStageId(chapterId)
    return self._Model.QueryModel:GetChapterRecommendedStageId(chapterId)
end

---@class XMainLineBWAchievementDisplayData
---@field AchievementRewardId number
---@field Current number
---@field Maximum number
---@field IsReceived boolean
---@field Icon string
---@field LockIcon string
---@field RewardId number

---@param mainId number
---@return XMainLineBWAchievementDisplayData|nil
function XMainLineBWChapterControl:GetMainAchievementDisplayData(mainId)
    local mainConfig = self:GetMainConfig(mainId)
    if not mainConfig or mainConfig.AchievementRewardId == 0 then
        return nil
    end
    local achievementRewardConfig = self._Model.ConfigModel:GetAchievementRewardConfig(mainConfig.AchievementRewardId)
    if not achievementRewardConfig then
        return nil
    end
    local current, maximum = self._Model.QueryModel:GetMainAchievementProgress(mainId)
    return {
        AchievementRewardId = mainConfig.AchievementRewardId,
        Current = current,
        Maximum = maximum,
        IsReceived = self._Model.RuntimeModel:IsAchievementReceived(mainId),
        Icon = achievementRewardConfig.Icon,
        LockIcon = achievementRewardConfig.IconLock,
        RewardId = achievementRewardConfig.ClearRewardId,
    }
end

---@class XMainLineBWTreasureDisplayData
---@field Index number
---@field RequiredStageCount number
---@field IsReached boolean
---@field IsReceived boolean
---@field RewardId number
---@field HighlightRewardId number

---@param treasureConfig XTableBigWorldMainlineTreasure
---@param passedCount number
---@param isReceived fun(index:number):boolean
---@return XMainLineBWTreasureDisplayData[]
local function BuildTreasureDisplayData(treasureConfig, passedCount, isReceived)
    local result = {}
    for index, requiredStageCount in ipairs(treasureConfig.StageCounts) do
        local serverIndex = index - 1
        table.insert(result, {
            Index = serverIndex,
            RequiredStageCount = requiredStageCount,
            IsReached = passedCount >= requiredStageCount,
            IsReceived = isReceived(serverIndex),
            RewardId = treasureConfig.RewardIds[index],
            HighlightRewardId = treasureConfig.HighlightRewardIds[index],
        })
    end
    return result
end

---@param mainId number
---@return XMainLineBWTreasureDisplayData[]
function XMainLineBWChapterControl:GetMainTreasureDisplayData(mainId)
    local mainConfig = self:GetMainConfig(mainId)
    if not mainConfig or mainConfig.TreasureId == 0 then
        return table.empty
    end
    local treasureConfig = self._Model.ConfigModel:GetTreasureConfig(mainConfig.TreasureId)
    local passedCount = self:GetMainProgress(mainId)
    return BuildTreasureDisplayData(treasureConfig, passedCount, function(index)
        return self._Model.RuntimeModel:IsMainTreasureReceived(mainId, index)
    end)
end

---@class XMainLineBWEggDisplayData
---@field Id number
---@field Title string
---@field Description string
---@field TipsText string
---@field RewardId number

---@param eggId number
---@return XMainLineBWEggDisplayData|nil
function XMainLineBWChapterControl:GetEggDisplayData(eggId)
    local eggConfig = self._Model.ConfigModel:GetEggConfig(eggId)
    if not eggConfig then
        return nil
    end
    return {
        Id = eggId,
        Title = eggConfig.Title,
        Description = eggConfig.Desc,
        TipsText = eggConfig.TipsText,
        RewardId = eggConfig.RewardId,
    }
end

--- 记录章节界面释放数据。
---@param mainId number
---@param data table
function XMainLineBWChapterControl:PushMainReleaseData(mainId, data)
    self._Model.RuntimeModel:PushMainReleaseData(mainId, data)
end

--- 消费一条章节界面恢复数据。
---@param mainId number
---@return table|nil
function XMainLineBWChapterControl:TakeMainReleaseData(mainId)
    return self._Model.RuntimeModel:TakeMainReleaseData(mainId)
end

--- 胜利结算退出时登记实际关卡，训练场和非超难关不创建地图播放请求。
---@param stageId number
function XMainLineBWChapterControl:MarkPendingChallengeClearStage(stageId)
    local configModel = self._Model.ConfigModel
    if not XMVCA.XMainLineBW:IsChallengeStage(stageId) or configModel:IsTrainingStage(stageId) then
        return
    end
    self._Model.RuntimeModel:SetPendingChallengeClearStageId(stageId)
end

--- 首次回到对应章节时，把待播关卡交给该地图。
---@param chapterId number
---@return number pendingStageId 0 表示当前章节没有待播关卡
function XMainLineBWChapterControl:TakePendingChallengeClearStageId(chapterId)
    return self._Model.RuntimeModel:TakePendingChallengeClearStageId(chapterId)
end

--- 获取章节上次记录的最大解锁关卡下标。
---@param chapterId number
---@return number|nil
function XMainLineBWChapterControl:GetChapterLastUnlockedStageNodeIndex(chapterId)
    return self._Model.RuntimeModel:GetChapterLastUnlockedStageNodeIndex(chapterId)
end

--- 保存章节最大解锁关卡下标。
---@param chapterId number
---@param stageNodeIndex number
function XMainLineBWChapterControl:SetChapterLastUnlockedStageNodeIndex(chapterId, stageNodeIndex)
    self._Model.RuntimeModel:SetChapterLastUnlockedStageNodeIndex(chapterId, stageNodeIndex)
end

---@param chapterId number
function XMainLineBWChapterControl:OpenEggTreasureTips(chapterId)
    if XLuaUiManager.IsUiLoad("UiMainLineBWEggsTreasureTips") or XLuaUiManager.IsUiLoad("UiMainLineBWEggsTreasureMail") then
        return
    end

    local chapterConfig = self:GetChapterConfig(chapterId)
    if not chapterConfig then
        return
    end
    for _, eggId in ipairs(chapterConfig.EggIds) do
        if not self._Model.RuntimeModel:IsEggReceived(eggId) then
            local eggConfig = self._Model.ConfigModel:GetEggConfig(eggId)
            local isReached = XConditionManager.CheckCondition(eggConfig.ConditionId)
            if isReached then
                XLuaUiManager.Open("UiMainLineBWEggsTreasureTips", chapterId, eggId)
                return
            end
        end
    end
end

---@param mainId number
---@param callback fun()|nil
function XMainLineBWChapterControl:DoHandleMainAchievement(mainId, callback)
    local displayData = self:GetMainAchievementDisplayData(mainId)
    if not displayData then
        return
    end
    if not displayData.IsReceived and displayData.Current >= displayData.Maximum then
        self:RequestReceiveAchievement(mainId, callback)
        return
    end

    local rewardList = XRewardManager.GetRewardList(displayData.RewardId)
    local reward = rewardList and rewardList[1]
    if not reward then
        XLog.Error("MainLineBW 成就奖励配置为空，AchievementRewardId=" .. tostring(displayData.AchievementRewardId))
        return
    end
    local data = XDataCenter.MedalManager.GetScoreTitleById(reward.TemplateId)
    XLuaUiManager.Open("UiCollectionTip", data, XDataCenter.MedalManager.InType.Normal)
end

---@param callback fun(isSuccess:boolean, rewardGoodsList:table)|nil
local function NotifyProtocolUnavailable(callback)
    XLog.Error("MainLineBW 对应协议尚未接入")
    if callback then
        callback(false, table.empty)
    end
end

--- 请求领取主章节成就奖励。
---@param mainId number
---@param callback fun()|nil
function XMainLineBWChapterControl:RequestReceiveAchievement(mainId, callback)
    XNetwork.CallWithAutoHandleErrorCode("BigWorldMainlineReceiveAchievementRequest", { MainId = mainId }, function(response)
        local rewardGoodsList = response.RewardGoodsList or table.empty
        self._Model.RuntimeModel:SetAchievementReceived(mainId)

        if #rewardGoodsList > 0 then
            XUiManager.OpenUiObtain(rewardGoodsList)
        end

        if callback then
            callback()
        end
    end)
end

--- 请求领取主章节进度奖励。
---@param mainId number
---@param callback fun()|nil
function XMainLineBWChapterControl:RequestReceiveMainTreasure(mainId, callback)
    XNetwork.CallWithAutoHandleErrorCode("BigWorldMainlineReceiveTreasureRequest", { MainId = mainId }, function(response)
        local rewardGoodsList = response.RewardGoodsList or table.empty
        self._Model.RuntimeModel:SetMainTreasureIdx(mainId, response.RewardIdx)

        if #rewardGoodsList > 0 then
            XUiManager.OpenUiObtain(rewardGoodsList)
        end

        if callback then
            callback()
        end
    end)
end

--- 请求领取彩蛋奖励；新协议接入前保持失败占位。
---@param chapterId number
---@param eggId number
---@param callback fun(isSuccess:boolean, rewardGoodsList:table)|nil
function XMainLineBWChapterControl:RequestReceiveEggTreasure(chapterId, eggId, callback)
    NotifyProtocolUnavailable(callback)
end

return XMainLineBWChapterControl
