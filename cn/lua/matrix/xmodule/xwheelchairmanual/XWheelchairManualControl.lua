---@class XWheelchairManualControl : XControl
---@field private _Model XWheelchairManualModel
local XWheelchairManualControl = XClass(XControl, "XWheelchairManualControl")
function XWheelchairManualControl:OnInit()
    --初始化内部变量
    
    -- 因为活动结束发生在领取奖励的时候，并且除了独立界面外，在公告活动界面内也有
    -- 需要考虑界面状态较多，暂时不实时踢出界面
    --self:StartTickOutCheckTimer()
    
    -- 检查Lotto是否解锁
    XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Lotto, true, true)
end

function XWheelchairManualControl:AddAgencyEvent()
    --control在生命周期启动的时候需要对Agency及对外的Agency进行注册
end

function XWheelchairManualControl:RemoveAgencyEvent()

end

function XWheelchairManualControl:OnRelease()
    --self:StopTickOutCheckTimer()
    XDataCenter.ItemManager.SetAutoGiftRewardShowLock(false)
end

--region ActivityData
function XWheelchairManualControl:GetCurActivityId()
    return self._Model:GetActivityId()    
end

function XWheelchairManualControl:CheckPlanIsGetReward(planId)
    return self._Model:CheckPlanIsGetReward(planId)
end

function XWheelchairManualControl:GetBpLevel()
    return self._Model:GetBpLevel()
end

function XWheelchairManualControl:CheckAnyPlanCanGetReward()
    return XMVCA.XWheelchairManual:CheckCurActivityAnyPlanCanGetReward()
end

function XWheelchairManualControl:CheckPlanIsCanReward(planId)
    return XMVCA.XWheelchairManual:CheckPlanTasksFinished(planId)
end

function XWheelchairManualControl:CheckManualRewardIsGet(id)
    return self._Model:CheckManualRewardIsGet(id)
end

function XWheelchairManualControl:CheckManualIsUnlocked(manualId)
    return self._Model:CheckManualIsUnlocked(manualId)
end

function XWheelchairManualControl:GetVisibleSeniorManualConfigs()
    return XMVCA.XWheelchairManual:GetVisibleSeniorManualConfigs()
end

function XWheelchairManualControl:GetSeniorManualVisibilityStates()
    local states = {}
    local agency = XMVCA.XWheelchairManual

    for _, manualId in ipairs(self._Model:GetSeniorManualIds()) do
        states[manualId] = agency:CheckSeniorManualRewardVisible(manualId)
    end

    return states
end

function XWheelchairManualControl:GetHasClickedSeniorManualSwitch()
    return self._Model:GetHasClickedSeniorManualSwitch()
end

function XWheelchairManualControl:SetSeniorManualSwitchClicked()
    self._Model:SetSeniorManualSwitchClicked()
end

function XWheelchairManualControl:GetHasViewedSeniorManual(manualId)
    return self._Model:GetHasViewedSeniorManual(manualId)
end

function XWheelchairManualControl:SetSeniorManualViewed(manualId)
    self._Model:SetSeniorManualViewed(manualId)
end

---@return table<number, XTableWheelchairManualCoreReward>
function XWheelchairManualControl:GetWheelchairManualCoreRewardCfgs()
    return self._Model:GetWheelchairManualCoreRewardCfgs()
end

---@return boolean, table<number> @是否有可完成的任务，可完成的任务Id列表
function XWheelchairManualControl:CheckPlanAnyTaskCanFinish()
    --只检查到当前阶段为止的任务
    local planIndex = self:GetCurActivityCurrentPlanIndex()
    local planIds = self:GetCurActivityPlanIds()

    if XTool.IsNumberValid(planIndex) and not XTool.IsTableEmpty(planIds) then
        local finishableTaskIds = {}
        for i = planIndex, 1, -1 do
            local planId = planIds[i]

            if XTool.IsNumberValid(planId) then
                local taskIds = self:GetManualPlanRewardTaskIds(planId)

                if not XTool.IsTableEmpty(taskIds) then
                    for k, v in pairs(taskIds) do
                        if XDataCenter.TaskManager.CheckTaskAchieved(v) then
                            table.insert(finishableTaskIds, v)    
                        end
                    end
                end
            end
        end
        
        return #finishableTaskIds > 0, finishableTaskIds
    end
    
    return false
end

---@return boolean, number @是否有这样的阶段， 阶段索引
function XWheelchairManualControl:GetMaxPlanWithFinishableTask()
    --只检查到当前阶段为止的任务
    local planIndex = self:GetCurActivityCurrentPlanIndex()
    local planIds = self:GetCurActivityPlanIds()

    if XTool.IsNumberValid(planIndex) and not XTool.IsTableEmpty(planIds) then
        for i = planIndex, 1, -1 do
            local planId = planIds[i]

            if XTool.IsNumberValid(planId) then
                local taskIds = self:GetManualPlanRewardTaskIds(planId)

                if not XTool.IsTableEmpty(taskIds) then
                    for k, v in pairs(taskIds) do
                        if XDataCenter.TaskManager.CheckTaskAchieved(v) then
                            return true, i
                        end
                    end
                end
            end
        end
    end

    return false
end

function XWheelchairManualControl:GetCurActivityGuideActivityList()
    local list = self._Model:GetActivityDataList()
    
    if XTool.IsTableEmpty(list) then
        return
    end
    
    -- 需要筛选出开放的活动
    local openedActivityList = {}
    ---@param v XWheelchairManualGuideViewData
    for i, v in pairs(list) do
        if v:IsTimelimitActivity() then
            if v:GetTimelimitActivityIsOpen() then
                table.insert(openedActivityList, v)
            end
        else
            if self._Model:CheckWeekIsShow(v:GetMainId()) then
                table.insert(openedActivityList, v)
            end
        end
    end
    
    -- 排序
    ---@param a XWheelchairManualGuideViewData
    ---@param b XWheelchairManualGuideViewData
    table.sort(openedActivityList, function(a, b)
        -- 未完成的在完成的前面
        local isFinishA = self:CheckGuideActivityIsFinishedByData(a)
        local isFinishB = self:CheckGuideActivityIsFinishedByData(b)

        if isFinishA ~= isFinishB then
            return not isFinishA and true or false
        end
        
        -- 序号大的在前面
        local sortA = a:GetSort()
        local sortB = b:GetSort()
        
        return sortA > sortB
    end)
    
    return openedActivityList
end

---@param viewData XWheelchairManualGuideViewData
function XWheelchairManualControl:CheckGuideActivityIsFinishedByData(viewData)
    if viewData:IsTimelimitActivity() then
        -- 获取当前活动的期数
        local periodId = self:GetTimelimitActivityCurPeriodId(viewData)

        if XTool.IsNumberValid(periodId) then
            local templateIds, templateCounts = self:GetPeriodTemplatesAndCount(periodId)

            if not XTool.IsTableEmpty(templateIds) and not XTool.IsTableEmpty(templateCounts) then
                local templateCountMap = viewData:GetReceiveTemplateCounts(periodId)

                if XTool.IsTableEmpty(templateCountMap) then
                    return false
                end
                
                for i, v in pairs(templateIds) do
                    if not XTool.IsNumberValid(templateCountMap[v]) or templateCountMap[v] < templateCounts[i] then
                        return false
                    end
                end
                return true
            end
        end
    else
        local templateIds, templateCounts = self:GetWeekActivityTemplatesAndCount(viewData)

        if not XTool.IsTableEmpty(templateIds) and not XTool.IsTableEmpty(templateCounts) then
            local templateCountMap = viewData:GetWeekActivityReceiveTemplateCounts()

            if XTool.IsTableEmpty(templateCountMap) then
                return false
            end

            for i, v in pairs(templateIds) do
                -- 如果存在配置填的上限是0，那么表示没有上限，则不可能完成
                if not XTool.IsNumberValid(templateCounts[i]) then
                    return false
                end
                if not XTool.IsNumberValid(templateCountMap[v]) or templateCountMap[v] < templateCounts[i] then
                    return false
                end
            end
            return true
        end
    end
    
    return false
end

---@param viewData XWheelchairManualGuideViewData
function XWheelchairManualControl:GetTimelimitActivityCurPeriodId(viewData)
    local periodIds = viewData:GetPeriodIds()

    if not XTool.IsTableEmpty(periodIds) then
        -- 查找最近的正在开始的期数
        for i, v in pairs(periodIds) do
            local periodCfg = self._Model:GetWheelchairManualGuideActivityPeriodCfg(v)

            if periodCfg and XFunctionManager.CheckInTimeByTimeId(periodCfg.TimeId) then
                return v
            end
        end
    end
    
    return 0
end

---@param viewData XWheelchairManualGuideViewData
function XWheelchairManualControl:GetWeekActivityTemplatesAndCount(viewData)
    local rewardCfgId = viewData:GetMainId() * 100 + viewData:GetSubId()
    
    local cfg = self._Model:GetWheelchairManualGuideWeekRewardCfg(rewardCfgId)

    if cfg then
        return cfg.MainTemplateId, cfg.MainTemplateCount
    else
        XLog.Error('活动找不到对应的奖励显示配置,请检查是否是配置表配置错误，或下发数据存在异常 mainId:'..tostring(viewData:GetMainId())..' subId:'..tostring(viewData:GetSubId()))
    end
end

function XWheelchairManualControl:GetWeekRemainingTimeDesc(mainId)
    return self._Model:GetWeekRemainingTimeDesc(mainId)
end

-- 检查周常是否显示领取的数量
function XWheelchairManualControl:CheckWeekIsShowReceiveCount(mainId)
    local refreshTime = self:GetGuideWeekActivityRefreshTime(mainId)
    if not string.IsNilOrEmpty(refreshTime) then
        local now = XTime.GetServerNowTimestamp()
        local refreshTimestamp = XTime.ParseToTimestamp(refreshTime)
        -- 刷新时间未到
        if XTool.IsNumberValid(refreshTimestamp) and now <= refreshTimestamp then
            return false
        end
    end
    return true
end

-- 检查周常是否显示提示信息
function XWheelchairManualControl:CheckWeekIsShowTips(mainId)
    return self._Model:CheckWeekIsShowTips(mainId)
end
--endregion

--region ActivityData-Configs

-- Activity

function XWheelchairManualControl:GetCurActivityPlanIds()
    return self._Model:GetCurActivityPlanIds()
end

function XWheelchairManualControl:GetCurActivityPlanCount()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            return #cfg.PlanIds
        end
    end
end

function XWheelchairManualControl:GetCurActivityCurrentPlanId()
    return self._Model:GetPlanId()
end

function XWheelchairManualControl:GetCurActivityCurrentPlanIndex()
    local planId = self:GetCurActivityCurrentPlanId()

    if XTool.IsNumberValid(planId) then
        local planIds = self:GetCurActivityPlanIds()

        if not XTool.IsTableEmpty(planIds) then
            for i, v in pairs(planIds) do
                if planId == v then
                    return i
                end
            end
        end
    end
end

--- 获取最低可领取奖励的阶段索引
function XWheelchairManualControl:GetCurActivityMinPlanCanGetIndex()
    local planIds = self:GetCurActivityPlanIds()

    if not XTool.IsTableEmpty(planIds) then
        for i, v in ipairs(planIds) do
            if XMVCA.XWheelchairManual:CheckPlanCanGetReward(v) then
                return i
            end
        end
    end
end

function XWheelchairManualControl:GetCurActivityPlanIdByIndex(index)
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            return cfg.PlanIds[index]
        end
    end
end

function XWheelchairManualControl:GetCurActivityTeachCommonStageIds()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            return cfg.TeachCommonStageIds
        end
    end
end

function XWheelchairManualControl:GetCurActivityTeachConnectivityStageId()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            return cfg.TeachConnectivityStageId
        end
    end
end

function XWheelchairManualControl:GetCurActivityTeachTaskIds()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            return cfg.TeachTaskIds
        end
    end
end

--- 判断当期活动BP等级是否到达最大，即BP等级数据 >= 配置BpLevelConfig[2] - BpLevelConfig[1]之差
function XWheelchairManualControl:CheckCurActivityBpLevelIsMax()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            local levelMax = cfg.BpLevelConfig[2] - cfg.BpLevelConfig[1]
            local curLevel = self:GetBpLevel()
            
            return curLevel >= levelMax
        end
    end
    
    return false
end

-- ActivityShow

function XWheelchairManualControl:GetCurActivityPurchaseUiType()
    return self._Model:GetCurActivityPurchaseUiType()
end

function XWheelchairManualControl:GetCurActivityShowPurchaseIds()
    return self._Model:GetCurActivityShowPurchaseIds()
end

function XWheelchairManualControl:GetCurActivityTeachingShowRewardId()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityShowCfg(activityId)
        if cfg then
            return cfg.TeachingShowRewardId
        end
    end
end

--- 当前活动的手册名称
function XWheelchairManualControl:GetCurActivityName()
    local activityId = self._Model:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return ""
    end

    local cfg = self._Model:GetWheelchairManualActivityShowCfg(activityId)
    return cfg and cfg.Name or ""
end
-- Plan

---@return XTableWheelchairManualCharacterPlan
function XWheelchairManualControl:GetCurActivityCharacterPlanCfg()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
       local cfg = self._Model:GetWheelchairManualCharacterPlanCfg(activityId)
        return cfg
    end
end

function XWheelchairManualControl:GetCurBPLevelNeedExp()
    local activityId = self._Model:GetActivityId()
    local bpLevel = self._Model:GetBpLevel()

    if XTool.IsNumberValid(activityId) and XTool.IsNumberValid(bpLevel) then
        local cfg = self._Model:GetWheelchairManualBattlePassLevelCfg(activityId * 1000 + bpLevel)
        if cfg then
            return cfg.NeedExp
        end
    end
    
    return 0
end

--获取距离最近的下一个特殊奖励
function XWheelchairManualControl:GetCurActivityNextSpecialLevel(curLevel)
    local activityId = self._Model:GetActivityId()
    local levelMax = self:GetActivityLevelMax(activityId)
    
    -- 从前往后找
    if XTool.IsNumberValid(levelMax) then
        for i = curLevel, levelMax do
            local id = activityId * 1000 + i
            local levelCfg = self._Model:GetWheelchairManualBattlePassLevelCfg(id)

            if levelCfg then
                if levelCfg.IsSpecial then
                    return levelCfg.Level
                end
            end
        end
    end
end

function XWheelchairManualControl:GetCurActivityCommanManualId()
    return self._Model:GetCurActivityCommanManualId()
end

function XWheelchairManualControl:GetLegacySeniorManualId()
    return self._Model:GetLegacySeniorManualId()
end

function XWheelchairManualControl:GetCurActivityCommanManualRewardCfgIds()
    return self._Model:GetCurActivityCommanManualRewardCfgIds()
end

function XWheelchairManualControl:GetManualRewardCfgId(manualId, level)
    return self._Model:GetManualRewardCfgId(manualId, level)
end

function XWheelchairManualControl:GetCurActivitySeniorManualRewardCfgIds()
    return self._Model:GetCurActivitySeniorManualRewardCfgIds()
end

-- WheelchairManualPassportScrollCards

function XWheelchairManualControl:GetCurActivityScrollCardSwitchInterval()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualPassportScrollCardsCfg(activityId)

        if cfg then
            return cfg.SwitchInterval
        end
    end
    
    return XScheduleManagerPro.SECOND
end

function XWheelchairManualControl:GetCurActivityScrollCardImages()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualPassportScrollCardsCfg(activityId)

        if cfg then
            return cfg.Images
        end
    end
end


function XWheelchairManualControl:GetCurActivityScrollCardBannerLabels()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualPassportScrollCardsCfg(activityId)

        if cfg then
            return cfg.BannerLabels
        end
    end
end

function XWheelchairManualControl:GetCurActivityScrollCardSkipIds()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualPassportScrollCardsCfg(activityId)

        if cfg then
            return cfg.ImgSkips
        end
    end
end

-- PassportCardPrefab
function XWheelchairManualControl:GetCurActivityPassportCardPrefabAddress(manualId)
    local cfg = self:GetCurActivityPassportCardPrefabCfg()
    if not cfg then
        return ""
    end

    -- 策划说先暴力适配下应急
    if manualId == self:GetLegacySeniorManualId() and not string.IsNilOrEmpty(cfg.OldPrefabAddress) then
        return cfg.OldPrefabAddress
    end

    return cfg.PrefabAddress
end

function XWheelchairManualControl:GetCurActivityPassportCardPrefabCfg()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local prefabCfg = self._Model:GetWheelchairManualPassportPrefabCfg(activityId)

        return prefabCfg
    end
end

-- GuideActivity
function XWheelchairManualControl:GetGuideActivitySortByData(data)
    if XTool.IsNumberValid(data.ActivityId) then
        local activityCfg = self._Model:GetWheelchairManualGuideActivityCfg(data.ActivityId)
        if activityCfg then
            return activityCfg.Sort
        end
    else
        
    end
    
    return 0
end

-- GuideWeekActivity
function XWheelchairManualControl:GetGuideWeekActivityRefreshTime(mainId)
    local config = self._Model:GetWheelchairManualGuideWeekActivityCfg(mainId)
    return config and config.RefreshTime or ""
end
--endregion

--region Configs

-- Activity

function XWheelchairManualControl:GetActivityLevelMax(activityId)
    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)

        if cfg then
            return cfg.BpLevelConfig[2]
        end
    end
    
    return 0
end

-- Tabs
function XWheelchairManualControl:GetManualTabMainTitle(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if cfg then
        return cfg.MainTitle
    end
end

function XWheelchairManualControl:GetManualTabSecondTitle(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if cfg then
        return cfg.SecondTitle
    end
end

function XWheelchairManualControl:GetManualTabCondition(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if cfg then
        return cfg.Condition
    end
end

function XWheelchairManualControl:GetManualTabLimitedRewardTimeId(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    return cfg and cfg.LimitedRewardTimeId or 0
end

function XWheelchairManualControl:GetManualTabImage(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if cfg then
        return cfg.Image
    end
    return ''
end

function XWheelchairManualControl:GetManualTabLottoConfig(tabId)
    local tabCfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if not tabCfg then
        return
    end

    local lottoId = tonumber(tabCfg.Params and tabCfg.Params[1]) or 0
    if not XTool.IsNumberValid(lottoId) then
        return
    end

    return XLottoConfigs.GetLottoCfgById(lottoId)
end

function XWheelchairManualControl:GetManualTabFunctionShowId(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    return tonumber(cfg and cfg.Params and cfg.Params[2]) or 0
end

function XWheelchairManualControl:GetManualTabCountdownEndTime(tabId)
    local tabCfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    local timeId = tonumber(tabCfg and tabCfg.LimitedRewardTimeId) or 0
    if not XTool.IsNumberValid(timeId) then
        return 0
    end

    return XFunctionManager.GetEndTimeByTimeId(timeId)
end

function XWheelchairManualControl:GetManualTabAssetCountColor(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if cfg and not string.IsNilOrEmpty(cfg.AssetCountColor) then
        return cfg.AssetCountColor
    end

    --旧配置PanelAssetCountColor的下标，适配一下
    local index = 1
    if cfg and cfg.Type == XEnumConst.WheelchairManual.TabType.Lotto then
        index = 2
    end

    return self._Model:GetWheelchairManualConfigString("PanelAssetCountColor", index)
end

local function HasUnclaimedLimitedReward(rewardId, timeId, isReceived)
    return not isReceived and XTool.IsNumberValid(rewardId) and XTool.IsNumberValid(timeId) and XMVCA.XWheelchairManual:CheckInTime(timeId)
end

function XWheelchairManualControl:HasPlanUnclaimedLimitedReward(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if not cfg then
        return false
    end

    if HasUnclaimedLimitedReward(cfg.RewardId, cfg.RewardTimeId, self._Model:CheckPlanIsGetReward(planId)) then
        return true
    end

    local timeIds = cfg.AdditionRewardTimeIds or table.empty
    for index, rewardId in ipairs(cfg.AdditionRewardIds or table.empty) do
        if HasUnclaimedLimitedReward(rewardId, timeIds[index], self._Model:CheckPlanAdditionRewardIsGot(planId, rewardId)) then
            return true
        end
    end

    return false
end

function XWheelchairManualControl:HasManualUnclaimedLimitedReward(manualId)
    if not XTool.IsNumberValid(manualId) then
        return false
    end

    local manualCfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    if not manualCfg then
        return false
    end

    for rewardCfgId = manualCfg.BpRewardConfig[1], manualCfg.BpRewardConfig[2] do
        local cfg = self._Model:GetWheelchairManualBattlePassRewardCfg(rewardCfgId)
        if cfg then
            if HasUnclaimedLimitedReward(cfg.RewardId, cfg.RewardTimeId, self._Model:CheckManualRewardIsGet(rewardCfgId)) then
                return true
            end

            local timeIds = cfg.AdditionRewardTimeIds or table.empty
            for index, rewardId in ipairs(cfg.AdditionRewardIds or table.empty) do
                if HasUnclaimedLimitedReward(rewardId, timeIds[index], self._Model:CheckManualAdditionRewardIsGot(rewardCfgId, rewardId)) then
                    return true
                end
            end
        end
    end

    return false
end

function XWheelchairManualControl:HasTabUnclaimedLimitedReward(tabType)
    if tabType == XEnumConst.WheelchairManual.TabType.StepReward then
        for _, planId in ipairs(self._Model:GetCurActivityPlanIds() or table.empty) do
            if self:HasPlanUnclaimedLimitedReward(planId) then
                return true
            end
        end

    elseif tabType == XEnumConst.WheelchairManual.TabType.BPReward then
        if self:HasManualUnclaimedLimitedReward(self._Model:GetCurActivityCommanManualId()) then
            return true
        end

        for _, manualId in ipairs(self._Model:GetSeniorManualIds()) do
            if XMVCA.XWheelchairManual:CheckSeniorManualRewardVisible(manualId) and self:HasManualUnclaimedLimitedReward(manualId) then
                return true
            end
        end
    end

    return false
end

-- Plans
function XWheelchairManualControl:GetManualPlanIsSpecial(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if cfg then
        return cfg.IsSpecial
    end
end

function XWheelchairManualControl:GetManualPlanRewardId(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if cfg then
        return cfg.RewardId
    end
end

function XWheelchairManualControl:GetManualPlanExtRewardId(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if cfg then
        return cfg.ExtRewardId
    end
end

function XWheelchairManualControl:GetManualPlanRewardHighlightList(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if cfg then
        return cfg.IsDisplays
    end
end

function XWheelchairManualControl:GetManualPlanName(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if cfg then
        return cfg.Name
    end
	return ''
end

function XWheelchairManualControl:GetManualPlanTitleIcon(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if cfg then
        return cfg.TitleIcon
    end
    return ''
end

function XWheelchairManualControl:GetManualPlanRewardTaskIds(planId)
    return self._Model:GetManualPlanRewardTaskIds(planId)
end

-- Level

function XWheelchairManualControl:GetManualBPLevelByLevelId(id)
    if XTool.IsNumberValid(id) then
        local cfg = self._Model:GetWheelchairManualBattlePassLevelCfg(id)

        if cfg then
            return cfg.Level
        end
    end

    return 0
end

-- Reward
function XWheelchairManualControl:GetBPRewardIdById(id)
    if XTool.IsNumberValid(id) then
        local cfg = self._Model:GetWheelchairManualBattlePassRewardCfg(id)

        if cfg then
            return cfg.RewardId
        end
    end
end

function XWheelchairManualControl:GetBPRewardEntries(rewardConfigId)
    if not XTool.IsNumberValid(rewardConfigId) then
        return table.empty
    end
    local cfg = self._Model:GetWheelchairManualBattlePassRewardCfg(rewardConfigId)
    if not cfg then
        return table.empty
    end
    local agency = XMVCA.XWheelchairManual
    local entries = {}
    local function appendReward(rewardId, timeId, isReceived, isAddition)
        if not XTool.IsNumberValid(rewardId) then
            return
        end
        timeId = timeId or 0
        entries[#entries + 1] = {
            RewardId = rewardId,
            TimeId = timeId,
            IsReceived = isReceived,
            IsInTime = agency:CheckInTime(timeId),
            IsAddition = isAddition,
        }
    end
    appendReward(cfg.RewardId, cfg.RewardTimeId, self._Model:CheckManualRewardIsGet(rewardConfigId), false)
    local timeIds = cfg.AdditionRewardTimeIds or table.empty
    for index, rewardId in ipairs(cfg.AdditionRewardIds or table.empty) do
        appendReward(rewardId, timeIds[index], self._Model:CheckManualAdditionRewardIsGot(rewardConfigId, rewardId), true)
    end
    return entries
end

function XWheelchairManualControl:GetBPRewardTimeStates()
    local states = {}
    local agency = XMVCA.XWheelchairManual
    
    local function addTimeId(rewardId, timeId)
        if XTool.IsNumberValid(rewardId) and XTool.IsNumberValid(timeId) and states[timeId] == nil then
            states[timeId] = agency:CheckInTime(timeId)
        end
    end
    
    local function addManual(manualId)
        if not XTool.IsNumberValid(manualId) then
            return
        end
        
        local manualCfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
        if not manualCfg then
            return
        end
        for rewardCfgId = manualCfg.BpRewardConfig[1], manualCfg.BpRewardConfig[2] do
            local cfg = self._Model:GetWheelchairManualBattlePassRewardCfg(rewardCfgId)
            if cfg then
                addTimeId(cfg.RewardId, cfg.RewardTimeId)
                local timeIds = cfg.AdditionRewardTimeIds or table.empty
                for index, rewardId in ipairs(cfg.AdditionRewardIds or table.empty) do
                    addTimeId(rewardId, timeIds[index])
                end
            end
        end
    end
    addManual(self._Model:GetCurActivityCommanManualId())

    for _, manualId in ipairs(self._Model:GetSeniorManualIds()) do
        addManual(manualId)
    end

    return states
end

function XWheelchairManualControl:GetBPIsDisplaysById(id)
    if XTool.IsNumberValid(id) then
        local cfg = self._Model:GetWheelchairManualBattlePassRewardCfg(id)

        if cfg then
            return cfg.IsDisplays
        end
    end
end

-- Manual
function XWheelchairManualControl:GetManualName(manualId)
    if XTool.IsNumberValid(manualId) then
        local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)

        if cfg then
            return cfg.Name
        end
    end
    
    return ''
end

function XWheelchairManualControl:GetManualBpName(manualId)
    if not XTool.IsNumberValid(manualId) then
        return ""
    end

    local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    return cfg and cfg.BpName or ""
end

function XWheelchairManualControl:GetManualBpIcon(manualId)
    if not XTool.IsNumberValid(manualId) then
        return ""
    end

    local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    return cfg and cfg.BpIcon or ""
end

function XWheelchairManualControl:GetManualUnLockRewardId(manualId)
    if XTool.IsNumberValid(manualId) then
        local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)

        if cfg then
            return cfg.RewardId
        end
    end

    return 0
end

function XWheelchairManualControl:GetManualPreviewRewardId(manualId)
    if XTool.IsNumberValid(manualId) then
        local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)

        if cfg then
            return cfg.PreviewRewardId
        end
    end

    return 0
end

function XWheelchairManualControl:GetManualConsumeItemId(manualId)
    if XTool.IsNumberValid(manualId) then
        local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)

        if cfg then
            return cfg.ConsumeItemId
        end
    end

    return 0
end

function XWheelchairManualControl:GetManualConsumeItemCount(manualId)
    if XTool.IsNumberValid(manualId) then
        local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)

        if cfg then
            return cfg.ConsumeItemCount
        end
    end

    return 0
end

function XWheelchairManualControl:GetManualDesc(manualId)
    if XTool.IsNumberValid(manualId) then
        local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)

        if cfg then
            return cfg.Desc
        end
    end

    return 0
end

--- Guide
function XWheelchairManualControl:GetManualGuideActivityCfg(id)
    return self._Model:GetWheelchairManualGuideActivityCfg(id)
end

--- GuideKind
function XWheelchairManualControl:GetWheelchairManualGuideKindCfg(id)
    return self._Model:GetWheelchairManualGuideKindCfg(id)
end

--- GuidePeriod
function XWheelchairManualControl:GetPeriodTemplatesAndCount(id)
    local periodCfg = self._Model:GetWheelchairManualGuideActivityPeriodCfg(id)

    if periodCfg then
        return periodCfg.MainTemplateIds, periodCfg.MainTemplateCounts
    end
end

--- ClientConfig

function XWheelchairManualControl:GetWheelchairManualConfigNumArray(key)
    return self._Model:GetWheelchairManualConfigNumArray(key)
end

--- WheelchairManualCoreRewardPreview

function XWheelchairManualControl:GetWheelchairManualCoreRewardPreviewCfgs()
    return self._Model:GetWheelchairManualCoreRewardPreviewCfgs()
end

-- 只判断对应来源是否还有有效期内未领取的原奖励或新增奖励。
-- 不判断任务完成、等级达标，也不使用 ShowReward 判断领取状态。
function XWheelchairManualControl:HasMainEntranceUnclaimedReward(previewCfg)
    local agency = XMVCA.XWheelchairManual

    if XTool.IsNumberValid(previewCfg.RewardId) then
        -- RewardId 是 BP 奖励配置行 ID。
        local entries = self:GetBPRewardEntries(previewCfg.RewardId)
        for _, entry in ipairs(entries) do
            if entry.IsInTime and not entry.IsReceived then
                return true
            end
        end

    elseif XTool.IsNumberValid(previewCfg.PlanId) then
        local planId = previewCfg.PlanId
        local planCfg = self._Model:GetWheelchairManualPlanCfg(planId)
        if not planCfg then
            return false
        end

        -- 阶段原奖励。
        if XTool.IsNumberValid(planCfg.RewardId) and agency:CheckInTime(planCfg.RewardTimeId) and not self._Model:CheckPlanIsGetReward(planId) then
            return true
        end

        -- 阶段新增奖励，任意一个未领取即可。
        local timeIds = planCfg.AdditionRewardTimeIds or table.empty
        for index, rewardId in ipairs(planCfg.AdditionRewardIds or table.empty) do
            if XTool.IsNumberValid(rewardId) and agency:CheckInTime(timeIds[index]) and not self._Model:CheckPlanAdditionRewardIsGot(
                planId, rewardId
            ) then
                return true
            end
        end

        -- 保持此前范围，不包含旧 ExtRewardId。
    end

    return false
end

-- 每行配置展示一个图标，ShowReward 只提供展示数据。
function XWheelchairManualControl:GetMainEntranceRewardPreviewList()
    local showList = {}

    -- 尚未收到手册数据，暂不展示奖励预览。
    if not XTool.IsNumberValid(self:GetCurActivityId()) then
        return showList
    end
    
    local cfgs = self:GetWheelchairManualCoreRewardPreviewCfgs()

    for _, previewCfg in pairs(cfgs or table.empty) do
        if XTool.IsNumberValid(previewCfg.ShowReward) and self:HasMainEntranceUnclaimedReward(previewCfg) then
            local reward = XRewardManager.GetRewardInListNoCount(previewCfg.ShowReward)
            if reward then
                showList[#showList + 1] = reward
            end
        end
    end

    return showList
end

--endregion

--region 活动关闭踢出
function XWheelchairManualControl:StartTickOutCheckTimer()
    self:StopTickOutCheckTimer()
    if not self:TickOutCheck() then
        XScheduleManagerPro.ScheduleForever(XWheelchairManualControl.TickOutCheck, self, XScheduleManagerPro.SECOND)
    end
end

function XWheelchairManualControl:StopTickOutCheckTimer()
    XScheduleManagerPro.UnSchedule(XWheelchairManualControl.TickOutCheck, self)
end

function XWheelchairManualControl:TickOutCheck()
    if XMVCA.XWheelchairManual:GetIsOpen() then
        return false
    end

    self:StopTickOutCheckTimer()
    XLuaUiManager.RunMain()
    XUiManager.TipText('ActivityMainLineEnd')    
    return true
end

--endregion

--region 界面数据

function XWheelchairManualControl:SetTabIndexCache(index)
    self._Model:SetTabIndexCache(index)
end

function XWheelchairManualControl:GetTabIndexCache()
    return self._Model:GetTabIndexCache()
end

--- 展示奖励的接口，会筛选出成员和武器使用单独的界面进行展示，之后再弹窗显示汇总的奖励
function XWheelchairManualControl:ShowRewardList(rewardList)
    -- 如果有武器和角色，需要单独弹窗
    if not XTool.IsTableEmpty(rewardList) then
        local weaponAndCharacterList = {}
        for i, v in pairs(rewardList) do
            if v.RewardType == XRewardManager.XRewardType.Character or v.RewardType == XRewardManager.XRewardType.Equip then
                v.Id = 0
                table.insert(weaponAndCharacterList, v)
            else
                -- 成员可能转化成碎片了
                if XTool.IsNumberValid(v.ConvertFrom) then
                    if XTypeManager.GetTypeById(v.ConvertFrom) == XRewardManager.XRewardType.Character then
                        table.insert(weaponAndCharacterList, v)
                    end
                end
            end
        end

        -- 先显示角色，再显示武器
        table.sort(weaponAndCharacterList, function(a, b)
            local aIsWeapon = a.RewardType == XRewardManager.XRewardType.Equip
            local bIsWeapon = b.RewardType == XRewardManager.XRewardType.Equip

            return not aIsWeapon and bIsWeapon
        end)

        local customParams = {
            OnRefreshGrid = function(grid, data)
                local isPastReward = data.ExtraData and data.ExtraData.IsPastManualReward == true or false

                grid:SetUiActive(grid.PanelPastReward, isPastReward)
            end,
        }
        
        if not XTool.IsTableEmpty(weaponAndCharacterList) then
            -- 先展示成员、武器，最后再弹窗汇总
            XLuaUiManager.Open("UiWheelchairManualDrawShowNew", nil, weaponAndCharacterList, nil, 1, function()
                XUiManager.OpenUiObtain(rewardList, nil, nil, nil, nil, customParams)
                XDataCenter.ItemManager.SetAutoGiftRewardShowLock(false)
                -- 领完奖要刷新下页签红点
                XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT)
            end, true)
        else
            XUiManager.OpenUiObtain(rewardList, nil, nil, nil, nil, customParams)
            XDataCenter.ItemManager.SetAutoGiftRewardShowLock(false)
            -- 领完奖要刷新下页签红点
            XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT)
        end
    else
        -- 领完奖要刷新下页签红点
        XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT)
        XLog.Error('服务端返回的奖励列表rewardList为空')
    end
end
--endregion

return XWheelchairManualControl