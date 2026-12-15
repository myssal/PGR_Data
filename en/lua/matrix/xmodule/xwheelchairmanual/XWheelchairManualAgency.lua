---@class XWheelchairManualAgency : XAgency
---@field private _Model XWheelchairManualModel
local XWheelchairManualAgency = XClass(XAgency, "XWheelchairManualAgency")
local ReddotIdMartix = XMath.ToMinInt(math.pow(2, 32)) -- 红点Id的位数计算（与服务端对应，long，前四位记录类型，后四位则是任意类型配置的Id）

-- 阶段奖励类型
local PlanRewardType = {
    NormalRewardId = 1, -- 原奖励
    ExtReward = 2,      -- 旧附赠奖励
    AdditionReward = 3, -- 附加奖励
}

-- 奖励展示排序优先级，数值越小越靠前
local PlanRewardPriority = {
    Limited = 1,
    Addition = 2,
    Normal = 3,
    Ext = 4,
}

local CoreRewardType = {
    StepReward = 1,
    LimitedStepReward = 2,
    BPReward = 3,
    BPAdditionReward = 4,
    Lotto = 5,
}

-- 页签类型-红点映射表
local TabTypeToRedPointMap = {
    [XEnumConst.WheelchairManual.TabType.StepReward] = XRedPointConditions.Types.CONDITION_WHEELCHAIRMANUAL_PLANREWARD,
    [XEnumConst.WheelchairManual.TabType.StepTask] = XRedPointConditions.Types.CONDITION_WHEELCHAIRMANUAL_PLANTASK,
    [XEnumConst.WheelchairManual.TabType.BPReward] = XRedPointConditions.Types.CONDITION_WHEELCHAIRMANUAL_BP,
    [XEnumConst.WheelchairManual.TabType.Lotto] = XRedPointConditions.Types.CONDITION_WHEELCHAIRMANUAL_LOTTO,
    [XEnumConst.WheelchairManual.TabType.Gift] = XRedPointConditions.Types.CONDITION_WHEELCHAIRMANUAL_GIFT,
    [XEnumConst.WheelchairManual.TabType.Teaching] = XRedPointConditions.Types.CONDITION_WHEELCHAIRMANUAL_TEACHING,
    [XEnumConst.WheelchairManual.TabType.Guide] = XRedPointConditions.Types.CONDITION_WHEELCHAIRMANUAL_GUIDE,
}

function XWheelchairManualAgency:OnInit()
    
end

function XWheelchairManualAgency:InitRpc()
    XRpc.NotifyWheelchairManualActivity = handler(self, self.OnNotifyWheelchairManualActivity)
    XRpc.NotifyWheelchairManualActivityUpdate = handler(self, self.OnNotifyWheelchairManualGuideActivityUpdate)
end

function XWheelchairManualAgency:InitEvent()

end

--- 判断该活动是否开启
function XWheelchairManualAgency:GetIsOpen(activityId, noTips)
    -- 提审屏蔽
    if XUiManager.IsHideFunc then
        return false
    end
    
    if XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.WheelchairManual, false, noTips) then
        local curActivityId = self._Model:GetActivityId()
        if XTool.IsNumberValid(curActivityId) then
            -- 如果有指定活动Id，则需要判断当前开启的活动id是否与指定的一致
            if XTool.IsNumberValid(activityId) and curActivityId ~= activityId then
                return false, XUiHelper.GetText('CommonActivityNotStart')
            end
            
            -- 判断是否倒计时结束
            local hasLeftTime, leftTime = self._Model:GetLeftTime()
            if not hasLeftTime or leftTime > 0 then
                return true
            end
        end
        return false, XUiHelper.GetText('CommonActivityNotStart')
    else
        return false, XFunctionManager.GetFunctionOpenCondition(XFunctionManager.FunctionName.WheelchairManual)
    end
end



--- 打开轮椅手册自己独立的界面
---@param activityId @判断指定的活动是否开启，传0或nil则不限定活动Id
---@param tabIndex @指定初始选择的页签，传0或nil则不指定
function XWheelchairManualAgency:OpenMainUi(activityId, tabIndex)
    local isOpen, lockdesc = self:GetIsOpen(activityId)

    if isOpen then
        XLuaUiManager.Open('UiWheelchairManualMain', tabIndex)
        return true
    else
        XUiManager.TipMsg(lockdesc)
        return false
    end
end

--- 主界面左上角入口UI控制类
function XWheelchairManualAgency:ExGetUIActivityBtnCls()
    return require('XUi/XUiWheelchairManual/UiExWheelchairManualMainEntrance/XUiGridMainWheelchairEntranceEx')
end

--region ActivityData
function XWheelchairManualAgency:GetCurActivityId()
    return self._Model:GetCurActivityId()
end

function XWheelchairManualAgency:GetPlanProcess(planId)
    if XTool.IsNumberValid(planId) then
        local taskIds = self._Model:GetManualPlanRewardTaskIds(planId)

        if not XTool.IsTableEmpty(taskIds) then
            local taskDataList = XDataCenter.TaskManager.GetTaskIdListData(taskIds)

            if not XTool.IsTableEmpty(taskDataList) then
                return XDataCenter.TaskManager.GetTaskProgressByTaskList(taskDataList)
            end
        end
    end

    return 0, 0
end

function XWheelchairManualAgency:GetPlanAnyTaskCanFinish(planId)
    if XTool.IsNumberValid(planId) then
        local taskIds = self._Model:GetManualPlanRewardTaskIds(planId)

        if not XTool.IsTableEmpty(taskIds) then
            for i, v in pairs(taskIds) do
                if XDataCenter.TaskManager.CheckTaskAchieved(v) then
                    return true
                end
            end
        end
    end

    return false
end

function XWheelchairManualAgency:CheckManualAnyRewardCanGet()
    local commonManualId = self._Model:GetCurActivityCommanManualId()
    if self:CheckManualHasRewardCanGet(commonManualId) then
        return true
    end

    for _, manualId in ipairs(self._Model:GetSeniorManualIds()) do
        if self:CheckManualHasRewardCanGet(manualId) then
            return true
        end
    end
    return false
end

--- 检查一行 BP 奖励是否存在可领取内容
--- 手册购买状态由调用方检查
---@param rewardConfigId number BP 奖励配置行 ID
---@return boolean
function XWheelchairManualAgency:CheckManualRewardCanGet(rewardConfigId)
    local cfg = self._Model:GetWheelchairManualBattlePassRewardCfg(rewardConfigId)
    if not cfg or cfg.Level > self._Model:GetBpLevel() then
        return false
    end

    -- 原奖励：独立检查时间和领取记录
    if XTool.IsNumberValid(cfg.RewardId) and self:CheckInTime(cfg.RewardTimeId) and not self._Model:CheckManualRewardIsGet(rewardConfigId) then
        return true
    end

    -- 附加奖励：逐个奖励包检查
    local timeIds = cfg.AdditionRewardTimeIds or table.empty
    for index, rewardId in ipairs(cfg.AdditionRewardIds or table.empty) do
        if XTool.IsNumberValid(rewardId) and self:CheckInTime(timeIds[index]) and not self._Model:CheckManualAdditionRewardIsGot(rewardConfigId, rewardId) then
            return true
        end
    end
    return false
end

function XWheelchairManualAgency:CheckManualHasRewardCanGet(manualId)
    if not self._Model:CheckManualIsUnlocked(manualId) then
        return false
    end
    
    local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    if not cfg then
        return false
    end
    
    local beginId = cfg.BpRewardConfig[1]
    local endId = cfg.BpRewardConfig[2]

    for rewardConfigId = beginId, endId do
        if self:CheckManualRewardCanGet(rewardConfigId) then
            return true
        end
    end
    return false
end

-- 判断当前活动引导里是否有任意一个活动是开启显示的
function XWheelchairManualAgency:CheckManualGuideHasAnyActivity()
    local list = self._Model:GetActivityDataList()

    if XTool.IsTableEmpty(list) then
        return false
    end

    local hasAnyActivityOpen = false
    ---@param v XWheelchairManualGuideViewData
    for i, v in pairs(list) do
        if v:IsTimelimitActivity() then
            if v:GetTimelimitActivityIsOpen() then
                hasAnyActivityOpen = true
            end
        else
            if self._Model:CheckWeekIsShow(v:GetMainId()) then
                hasAnyActivityOpen = true
            end
        end
    end
    
    return hasAnyActivityOpen
end

--- 手册入口保留在主界面，不再迁入活动面板
function XWheelchairManualAgency:CheckCurActivityEntranceChanged()
    return false
end

--- 当前付费 BP 是否已过购买截止时间
function XWheelchairManualAgency:CheckSeniorManualSaleEnded(manualId)
    if not XTool.IsNumberValid(manualId) then
        return false
    end

    local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    if not cfg or not XTool.IsNumberValid(cfg.BuyTimeId) then
        return false
    end

    local endTime = XFunctionManager.GetEndTimeByTimeId(cfg.BuyTimeId)
    if not XTool.IsNumberValid(endTime) then
        return false
    end

    return XTime.GetServerNowTimestamp() >= endTime
end

--- 当前付费 BP 是否允许购买
function XWheelchairManualAgency:CheckSeniorManualCanBuy(manualId)
    if not XTool.IsNumberValid(manualId) then
        return false
    end
    if not table.contains(self._Model:GetSeniorManualIds(), manualId) then
        return false
    end
    if not self:GetIsOpen(nil, true) then
        return false
    end

    if self._Model:CheckManualIsUnlocked(manualId) then
        return false
    end

    local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    if not cfg then
        return false
    end

    -- 没配置购买时间：沿用原有常驻购买规则
    if not XTool.IsNumberValid(cfg.BuyTimeId) then
        return true
    end

    -- 配置了购买时间：必须处于售卖时间内
    return XFunctionManager.CheckInTimeByTimeId(cfg.BuyTimeId)
end

--- 当前付费 BP 的奖励是否需要显示
function XWheelchairManualAgency:CheckSeniorManualRewardVisible(manualId)
    if not XTool.IsNumberValid(manualId) then 
        return false
    end
    local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    if not cfg then
        return false
    end
    
    --已购买的协议始终显示
    if self._Model:CheckManualIsUnlocked(manualId) then
        return true
    end
    
    --未配置购买时间，当常驻
    if not XTool.IsNumberValid(cfg.BuyTimeId) then
        return true
    end
    
    --未购买的协议，仅在售卖期间显示
    return XFunctionManager.CheckInTimeByTimeId(cfg.BuyTimeId,false)
end

function XWheelchairManualAgency:GetVisibleSeniorManualConfigs()
    local configs = {}
    for _, manualId in ipairs(self._Model:GetSeniorManualIds()) do
        if self:CheckSeniorManualRewardVisible(manualId) then
            configs[#configs + 1] = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
        end
    end
    table.sort(configs, function(a,b)
        local priorityA = a.Priority or 0
        local priorityB = b.Priority or 0
        if priorityA ~= priorityB then
            return priorityA > priorityB
        end
        return a.Id < b.Id
    end)
    return configs
end

--是否显示购买倒计时，以及剩余秒数
function XWheelchairManualAgency:GetSeniorManualBuyCountdown(manualId)
    if not self:CheckSeniorManualCanBuy(manualId) then
        return false,0
    end
    local cfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    if not cfg or not XTool.IsNumberValid(cfg.BuyTimeId) then
        return false,0
    end
    
    local endTime = XFunctionManager.GetEndTimeByTimeId(cfg.BuyTimeId)
    if not XTool.IsNumberValid(endTime) then
        return false,0
    end
    local leftTime = endTime - XTime.GetServerNowTimestamp()
    if leftTime <= 0 then
        return false,0
    end
    return true, leftTime
end

function XWheelchairManualAgency:CheckPassportCompletedForEntrance()
    local commonManualId = self._Model:GetCurActivityCommanManualId()
    return self:CheckManualRewardsCompletedForEntrance(commonManualId)
end

--- 入口专用：检查指定BP的所有未过期奖励是否已领取
--- 包含原奖励和附加奖励
function XWheelchairManualAgency:CheckManualRewardsCompletedForEntrance(manualId)
    if not XTool.IsNumberValid(manualId) then
        return false
    end

    local manualCfg = self._Model:GetWheelchairManualBattlePassManualCfg(manualId)
    if not manualCfg then
        return false
    end

    local rewardRange = manualCfg.BpRewardConfig or table.empty
    local beginId = rewardRange[1]
    local endId = rewardRange[2]

    if not XTool.IsNumberValid(beginId) or not XTool.IsNumberValid(endId) or beginId > endId then
        return false
    end

    local now = XTime.GetServerNowTimestamp()

    -- 没有奖励：不用检查
    -- 有奖励且未过期：必须领取
    -- 未到开放时间的奖励仍属于未完成，避免提前隐藏入口。
    local function needReceive(rewardId, timeId)
        if not XTool.IsNumberValid(rewardId) then
            return false
        end

        if not XTool.IsNumberValid(timeId) then
            return true
        end

        local endTime = XFunctionManager.GetEndTimeByTimeId(timeId)
        if not XTool.IsNumberValid(endTime) then
            -- 时间配置无效时，不把奖励误判为已经过期
            return true
        end

        return now < endTime
    end

    for rewardConfigId = beginId, endId do
        local rewardCfg = self._Model:GetWheelchairManualBattlePassRewardCfg(rewardConfigId)
        if not rewardCfg then
            return false
        end
        -- 原奖励
        if needReceive(rewardCfg.RewardId, rewardCfg.RewardTimeId) and not self._Model:CheckManualRewardIsGet(rewardConfigId) then
            return false
        end

        -- 附加奖励
        local additionTimeIds = rewardCfg.AdditionRewardTimeIds or table.empty
        for index, rewardId in ipairs(rewardCfg.AdditionRewardIds or table.empty) do
            if needReceive(rewardId, additionTimeIds[index]) and not self._Model:CheckManualAdditionRewardIsGot(rewardConfigId, rewardId) then
                return false
            end
        end
    end

    return true
end

--- 当前手册范围内的免费礼包是否都已领取完
function XWheelchairManualAgency:CheckCurActivityFreeGiftPackAllGot()
    local uiType = self._Model:GetCurActivityPurchaseUiType()
    if not XTool.IsNumberValid(uiType) then
        return false
    end

    local datas = XDataCenter.PurchaseManager.GetDatasByUiType(uiType)
    if datas == nil then
        -- 礼包数据尚未获取，不能当作全部完成
        return false
    end

    local showPackageIds = self._Model:GetCurActivityShowPurchaseIds()
    local hasPackageFilter = not XTool.IsTableEmpty(showPackageIds)
    local nowTime = XTime.GetServerNowTimestamp()

    for _, data in pairs(datas) do
        local inManual = not hasPackageFilter
            or table.contains(showPackageIds, data.Id)

        if inManual and (data.ConsumeCount or 0) == 0 then
            local endTime = data.TimeToUnShelve or 0
            local isExpired = endTime > 0 and nowTime >= endTime
            local buyLimit = data.BuyLimitTimes or 0
            local buyTimes = data.BuyTimes or 0
            local isAllGot = buyLimit > 0 and buyTimes >= buyLimit

            if not data.IsSelloutHide and not isExpired and not isAllGot then
                return false
            end
        end
    end

    return true
end

--- 对当前玩家而言，付费 BP 是否已下架
function XWheelchairManualAgency:CheckSeniorManualDelistedForPlayer(manualId)
    return not self._Model:CheckManualIsUnlocked(manualId) and self:CheckSeniorManualSaleEnded(manualId)    
end

--- 获取进阶协议购买倒计时文案，使用通用活动时间格式
function XWheelchairManualAgency:GetSeniorManualBuyCountdownText(manualId)
    local show, leftTime = self:GetSeniorManualBuyCountdown(manualId)
    if not show then
        return false, ""
    end

    local timeText = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY)
    local format = self:GetWheelchairManualConfigString("BpBuyCountdownFormat")
    return true, XUiHelper.FormatText(format, timeText)
end

function XWheelchairManualAgency:CheckLottoTabRedPoint(tabId)
    local tabCfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if not tabCfg or tabCfg.Type ~= XEnumConst.WheelchairManual.TabType.Lotto then
        return false
    end

    local params = tabCfg.Params or table.empty
    local lottoId = tonumber(params[1]) or 0
    local functionShowId = tonumber(params[2]) or 0

    if not XTool.IsNumberValid(lottoId) or not XTool.IsNumberValid(functionShowId) then
        return false
    end

    local lottoCfg = XLottoConfigs.GetLottoCfgById(lottoId)
    if not lottoCfg or not self:CheckInTime(lottoCfg.TimeId) then
        return false
    end

    local showCfg = XFunctionConfig.GetFunctionalShowCfg(functionShowId)
    if not showCfg then
        return false
    end

    if not XFunctionManager.CheckRedNodeIsCanShowByFunctionShowId(functionShowId) then
        return false
    end

    return XRedPointManager.CheckConditions(showCfg.RedPointConditions, showCfg.RedPointArgs)
end

function XWheelchairManualAgency:CheckLottoMainRedPoint()
    local tabIds = self:GetCurActivityTabs() or table.empty

    for _, tabId in ipairs(tabIds) do
        if self:CheckLottoTabRedPoint(tabId) then
            return true
        end
    end

    return false
end

---玩家点击购买时检查是否可以购买并弹提示
function XWheelchairManualAgency:CheckSeniorManualCanBuyWithTips(manualId)
    if self._Model:CheckManualIsUnlocked(manualId) then
        return false
    end

    if self:CheckSeniorManualSaleEnded(manualId) then
        XUiManager.TipMsg(self:GetWheelchairManualConfigString("BpSaleEndedTip"))
        return false
    end

    if not self:CheckSeniorManualCanBuy(manualId) then
        XUiManager.TipMsg(self:GetWheelchairManualConfigString("BpBuyUnavailableTip"))
        return false
    end
    return true
end

function XWheelchairManualAgency:CheckAllPlanRewardsReceived()
    local planIds = self._Model:GetCurActivityPlanIds()
    if XTool.IsTableEmpty(planIds) then
        return false
    end
    
    local now = XTime.GetServerNowTimestamp()
    for _, planId in ipairs(planIds) do
        local entries = self:GetPlanRewardEntries(planId)
        if XTool.IsTableEmpty(entries) then
            return false
        end

        for _,entry in ipairs(entries) do
            local endTime = entry.IsLimited and XFunctionManager.GetEndTimeByTimeId(entry.TimeId) or 0
            local isExpired = endTime > 0 and now >= endTime
            if not isExpired and not entry.IsReceived then
                return false
            end
        end
    end
    return true
end

function XWheelchairManualAgency:CheckCommonPassportAllGet()
    -- 获取普通手册的id范围
    local beginIndex, endIndex = self._Model:GetCurActivityCommanManualRewardIdRange()
    
    if not XTool.IsNumberValid(beginIndex) or not XTool.IsNumberValid(endIndex) then
        XLog.Error('普通手册奖励范围存在无效配置，起始索引:'..tostring(beginIndex)..' 末尾索引:'..tostring(endIndex))
        return false
    end
    
    local isAllGot = self._Model:CheckManualRewardIsAllGotInRange(beginIndex, endIndex)
    return isAllGot
end

function XWheelchairManualAgency:CheckSeniorPassportAllGet()
    -- 获取高级手册的id范围
    local beginIndex, endIndex = self._Model:GetCurActivitySeniorManualRewardIdRange()

    if not XTool.IsNumberValid(beginIndex) or not XTool.IsNumberValid(endIndex) then
        XLog.Error('高级手册奖励范围存在无效配置，起始索引:'..tostring(beginIndex)..' 末尾索引:'..tostring(endIndex))
        return false
    end

    local isAllGot = self._Model:CheckManualRewardIsAllGotInRange(beginIndex, endIndex)
    return isAllGot
end

function XWheelchairManualAgency:CheckCurActivityTeachingAllTaskRewardGot()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            local taskIds = cfg.TeachTaskIds

            if not XTool.IsTableEmpty(taskIds) then
                local taskList = XDataCenter.TaskManager.GetTaskIdListData(taskIds)

                if not XTool.IsTableEmpty(taskList) then
                    ---@param v XTaskData
                    for i, v in pairs(taskList) do
                        if v.State ~= XDataCenter.TaskManager.TaskState.Finish then
                            return false
                        end
                    end
                end
            end
        end
    end

    return true
end

function XWheelchairManualAgency:CheckCurActivityGiftPackAllSellOut()
    local datas = XDataCenter.PurchaseManager.GetDatasByUiType(self._Model:GetCurActivityPurchaseUiType())

    -- nil 表示尚无该列表的数据，不能当作全部买完。
    if datas == nil then
        return false
    end

    
    if not XTool.IsTableEmpty(datas) then
        local showPackageIds = self._Model:GetCurActivityShowPurchaseIds()

        if not XTool.IsTableEmpty(showPackageIds) then
            -- 筛选
            local showPackageIdsMap = {}
            for i, v in pairs(showPackageIds) do
                showPackageIdsMap[v] = true
            end

            local newDatas = {}

            for _,v in pairs(datas) do
                if showPackageIdsMap[v.Id] then
                    table.insert(newDatas, v)
                end
            end

            datas = newDatas
        end
        
        
        local nowTime = XTime.GetServerNowTimestamp()
        for _,v in pairs(datas) do
            if v and not v.IsSelloutHide then
                if v.TimeToUnShelve > 0 and v.TimeToUnShelve <= nowTime then--下架了
                    
                elseif v.TimeToShelve > 0 and v.TimeToShelve > nowTime then--待上架中, 即上架后可以买
                    return false
                elseif v.BuyTimes > 0 and v.BuyLimitTimes > 0 and v.BuyTimes >= v.BuyLimitTimes then--买完了
                    
                else        --上架中或锁定状态都表示没卖完，其中锁定状态因为会解锁所以等于后面还能买                                        
                    return false
                end
            end
        end    
        return true
    end
    return true
end

--- 判断是否有免费礼包可领取（没领完且解锁）
function XWheelchairManualAgency:CheckCurActivityAnyFreeGiftPackCanGet()
    local datas = XDataCenter.PurchaseManager.GetDatasByUiType(self._Model:GetCurActivityPurchaseUiType())

    if not XTool.IsTableEmpty(datas) then
        local showPackageIds = self._Model:GetCurActivityShowPurchaseIds()

        if not XTool.IsTableEmpty(showPackageIds) then
            -- 筛选
            local showPackageIdsMap = {}
            for i, v in pairs(showPackageIds) do
                showPackageIdsMap[v] = true
            end

            local newDatas = {}

            for _,v in pairs(datas) do
                if showPackageIdsMap[v.Id] then
                    table.insert(newDatas, v)
                end
            end

            datas = newDatas
        end
        

        local nowTime = XTime.GetServerNowTimestamp()
        local hasFreePackCanBuy = false
        for _,v in pairs(datas) do
            if v and not v.IsSelloutHide then
                local consumeCount = v.ConsumeCount or 0
                --- 必须是免费礼包
                if consumeCount == 0 then
                    if not XDataCenter.PurchaseManager.IsLBLock(v) then
                        if v.TimeToUnShelve > 0 and v.TimeToUnShelve <= nowTime then--下架了

                        elseif v.TimeToShelve > 0 and v.TimeToShelve > nowTime then--待上架中
                            
                        elseif v.BuyTimes > 0 and v.BuyLimitTimes > 0 and v.BuyTimes >= v.BuyLimitTimes then--买完了

                        else        --在上架中,还能买。                                               
                            hasFreePackCanBuy = true
                            break
                        end
                    end
                end
            end
        end
        return hasFreePackCanBuy
    end
    return false
end

function XWheelchairManualAgency:CheckLottoAllDrawGot()
    local lottoIds = self._Model:GetCurActivityLottoIds()

    for _, lottoId in ipairs(lottoIds) do
        local lottoCfg = XLottoConfigs.GetLottoCfgById(lottoId)

        if lottoCfg and self:CheckInTime(lottoCfg.TimeId) then
            local groupData = XDataCenter.LottoManager.GetLottoGroupDataByGroupId(lottoCfg.LottoGroupId)

            -- 有效期内但尚未取得数据，不能当作已抽完
            if not groupData then
                return false
            end

            local drawData = groupData.DrawDataDic[lottoId]
            if not drawData or not drawData:IsLottoCountFinish() then
                return false
            end
        end
    end

    return true
end

---@return boolean, number @是否有倒计时，剩余时间
function XWheelchairManualAgency:GetLeftTime()
    return self._Model:GetLeftTime()
end

function XWheelchairManualAgency:CheckIsCurActivityAllRewardGot()
    if not XTool.IsNumberValid(self._Model:GetActivityId()) then
        return false
    end

    return self:CheckAllPlanRewardsReceived()
        and self:CheckPassportCompletedForEntrance()
end

--- 活动中心：手册内容是否已全部完成
function XWheelchairManualAgency:CheckActivityCenterCompleted()
    -- 免费阶段奖励和基础 BP 奖励需要先领完
    -- 这个接口也会检查是否已收到手册数据
    if not self:CheckIsCurActivityAllRewardGot() then
        return false
    end

    -- 检查当前手册关联的所有进阶协议，包括旧协议
    for _, manualId in ipairs(self._Model:GetSeniorManualIds()) do
        if self._Model:CheckManualIsUnlocked(manualId) then
            -- 已购买：即使购买期限已过，仍要检查奖励领取情况
            if not self:CheckManualRewardsCompletedForEntrance(manualId) then
                return false
            end
        elseif not self:CheckSeniorManualSaleEnded(manualId) then
            -- 未购买且尚未下架：不算完成
            -- 已过购买截止时间、又未购买的协议跳过
            return false
        end
    end

    return self:CheckLottoAllDrawGot() and self:CheckCurActivityGiftPackAllSellOut()
end
--endregion

--region ActivityData-Configs
function XWheelchairManualAgency:GetCurActivityTabs()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityShowCfg(activityId)
        if cfg then
            return cfg.TabIds
        end
    end
end

function XWheelchairManualAgency:GetCurActivityTabIdAndPanelUrlByTabType(tabType)
    local tabIds = self:GetCurActivityTabs()

    if not XTool.IsTableEmpty(tabIds) then
        for i, v in pairs(tabIds) do
            local tabCfg = self._Model:GetWheelchairManualTabsCfg(v)
            
            if tabCfg then
                if tabCfg.Type == tabType then
                    return tabCfg.Id, tabCfg.UIPrefabUrl
                end    
            end
        end
    end
end

function XWheelchairManualAgency:GetCurActivityTabIndexByTabType(tabType)
    local tabIds = self:GetCurActivityTabs()

    if not XTool.IsTableEmpty(tabIds) then
        for i, v in pairs(tabIds) do
            local tabCfg = self._Model:GetWheelchairManualTabsCfg(v)

            if tabCfg then
                if tabCfg.Type == tabType then
                    return i
                end
            end
        end
    end
end

function XWheelchairManualAgency:GetCurActivityTabTypeByTabIndex(tabIndex)
    local tabIds = self:GetCurActivityTabs()

    if not XTool.IsTableEmpty(tabIds) then
        local tabId = tabIds[tabIndex]

        if XTool.IsNumberValid(tabId) then
            local tabCfg = self._Model:GetWheelchairManualTabsCfg(tabId)
            if tabCfg then
                return tabCfg.Type
            end
        end
    end
end

function XWheelchairManualAgency:CheckCurActivityHasCountDown()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            return XTool.IsNumberValid(cfg.CountDown)
        end
    end
    return false
end

function XWheelchairManualAgency:GetCurActivityLeftTime()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            local leftTime = cfg.CountDown
        end
    end
    return 0
end
--endregion

--region Configs
function XWheelchairManualAgency:GetManualTabTypeAndPanelUrl(tabId)
    local cfg = self._Model:GetWheelchairManualTabsCfg(tabId)
    if cfg then
        return cfg.Type, cfg.UIPrefabUrl
    end
end

---ClientConfig
function XWheelchairManualAgency:GetWheelchairManualConfigNum(key, index)
    return self._Model:GetWheelchairManualConfigNum(key, index)
end

function XWheelchairManualAgency:GetWheelchairManualConfigString(key, index)
    return self._Model:GetWheelchairManualConfigString(key, index)
end
--endregion

--region Network
function XWheelchairManualAgency:RequestWheelchairManualPurchase(manualId, cb)
    if not XTool.IsNumberValid(manualId)then
        if cb then
            cb(false)
        end
        return
    end

    if not self:CheckSeniorManualCanBuyWithTips(manualId) then
        if cb then
            cb(false)
        end
        return
    end
    XNetwork.Call("WheelchairManualPurchaseRequest", { ManualId = manualId }, function(res)
        local success = res.Code == XCode.Success

        if not success then
            XUiManager.TipCode(res.Code)
        end

        if cb then
            cb(success)
        end
        
    end)
end

function XWheelchairManualAgency:RequestWheelchairManualGetPlanReward(cb)
    XNetwork.Call("WheelchairManualGetPlanRewardRequest", nil, function(res)
        local success = res.Code == XCode.Success

        if not success then
            XUiManager.TipCode(res.Code)
        end

        if cb then
            cb(success, res.RewardList)
        end
    end)
end

function XWheelchairManualAgency:RequestWheelchairManualGetManualReward(manualId, cb)
    XNetwork.Call("WheelchairManualGetManualRewardRequest", {ManualId = manualId}, function(res)
        local success = res.Code == XCode.Success
        if not success then
            XUiManager.TipCode(res.Code)
        end

        if cb then
            local rewardList = {}
            -- 当期奖励
            for _, reward in ipairs(res.RewardList or table.empty) do
                rewardList[#rewardList + 1] = reward
            end
            -- 每个往期 BP 先独立合并奖励
            for pastManualId, pastRewards in pairs(res.PastRewardList or table.empty) do
                local mergedRewards = XRewardManager.MergeAndSortRewardGoodsList(pastRewards or table.empty)

                -- 合并后添加标记，防止进入公共弹窗时跨 BP 再次合并
                for _, reward in ipairs(mergedRewards) do
                    reward.ExtraData = reward.ExtraData or {}
                    reward.ExtraData.IsPastManualReward = true
                    reward.ExtraData.WheelchairManualId = pastManualId
                    rewardList[#rewardList + 1] = reward
                end
            end
            cb(success, rewardList)
        end
    end)
end

--- 请求消除首次未点击蓝点
function XWheelchairManualAgency:RequestWheelchairManualClickBluePoint(type, cb)
    XNetwork.Call("WheelchairManualClickBluePointRequest", {Type = type}, function(res)
        local success = res.Code == XCode.Success

        if not success then
            XUiManager.TipCode(res.Code)
        end

        if cb then
            cb(success)
        end
    end)
end

--- 请求消除新解锁蓝点
function XWheelchairManualAgency:RequestWheelchairManualClickRedPoint(id, cb)
    XNetwork.Call("WheelchairManualClickRedPointRequest", {Id = id}, function(res)
        local success = res.Code == XCode.Success

        if not success then
            XUiManager.TipCode(res.Code)
        end

        if cb then
            cb(success)
        end
    end)
end

--endregion

--region RPC
function XWheelchairManualAgency:OnNotifyWheelchairManualActivity(data)
    local wasLegacyUnlocked = self._Model:IsLegacySeniorManualUnlocked()
    local oldUnlockedIds = self._Model:GetUnlockedSeniorManualIds()
    
    self._Model:UpdateManualData(data)
    
    local unlockedIds = self._Model:GetUnlockedSeniorManualIds()
    local purchaseChanged = wasLegacyUnlocked ~= self._Model:IsLegacySeniorManualUnlocked() or #oldUnlockedIds ~= #unlockedIds

    if not purchaseChanged then
        for _, manualId in ipairs(unlockedIds) do
            if not table.contains(oldUnlockedIds, manualId) then
                purchaseChanged = true
                break
            end
        end
    end

    if purchaseChanged then
        XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_PASSPORTLIST)
        XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT)
    end

    if not XTool.IsTableEmpty(data) then
        --lotto数据要提前请求
        if XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Lotto, false, true) then
            XDataCenter.LottoManager.GetLottoRewardInfoRequest(nil, true)
        end
        
        XDataCenter.PurchaseManager.GetPurchaseListRequest({ self._Model:GetCurActivityPurchaseUiType() }, function() 
            -- 请求完礼包数据后通过事件触发入口的红点检测
            XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_MAINLEFTENTRANCE_REDDOT)
        end)
    end
end

function XWheelchairManualAgency:OnNotifyWheelchairManualGuideActivityUpdate(data)
    self._Model:UpdateGuideData(data)
end
--endregion

--region RedPoint
function XWheelchairManualAgency:CheckLocalReddotShow(key)
    return self._Model:CheckLocalReddotIsShow(key)
end

function XWheelchairManualAgency:SetLocalReddotAsOld(key)
    self._Model:SetLocalReddotAsOld(key)
end

function XWheelchairManualAgency:CheckSubActivityIsNew(key)
    return self._Model:CheckBulePointIsNew(key)
end

---@return boolean @是否将红点点掉（如果之前已经点掉了，或者失败，则返回false）
function XWheelchairManualAgency:SetSubActivityIsOld(key)
    if self._Model:SetBulePointAsOld(key) then
        self:RequestWheelchairManualClickBluePoint(key)
        return true
    end
    return false
end

function XWheelchairManualAgency:CheckNewUnlockReddotIsShow(key)
    return self._Model:CheckUnlockBulePointIsNew(key)
end

---@return boolean @是否将红点点掉（如果之前已经点掉了，或者失败，则返回false）
function XWheelchairManualAgency:SetNewUnlockReddotIsOld(key)
    if self._Model:SetUnlockBulePointAsOld(key) then
        self:RequestWheelchairManualClickRedPoint(key)
        return true
    end
    return false
end

function XWheelchairManualAgency:CheckPlanTasksFinished(planId)
    local taskIds = self._Model:GetManualPlanRewardTaskIds(planId)
    if XTool.IsTableEmpty(taskIds) then
        return false
    end

    for _, taskId in ipairs(taskIds) do
        if not XDataCenter.TaskManager.CheckTaskFinished(taskId) then
            return false
        end
    end
    return true
end

function XWheelchairManualAgency:CheckInTime(timeId)
    if not XTool.IsNumberValid(timeId) then
        return true
    end
    return XFunctionManager.CheckInTimeByTimeId(timeId,false)
end

function XWheelchairManualAgency:GetPlanRewardEntries(planId)
    local cfg = self._Model:GetWheelchairManualPlanCfg(planId)
    if not cfg then
        return table.empty
    end
    
    local entries = {}
    local isTaskFinished = self:CheckPlanTasksFinished(planId)
    local isNormalReceived = self._Model:CheckPlanIsGetReward(planId)

    local function appendReward(rewardType, rewardId, timeId, isReceived)
        if not XTool.IsNumberValid(rewardId) then
            return
        end
        
        timeId = timeId or 0
        local isLimited = XTool.IsNumberValid(timeId)
        local isInTime = self:CheckInTime(timeId)
        local priority
        if isLimited and isInTime then
            priority = PlanRewardPriority.Limited
        elseif rewardType == PlanRewardType.AdditionReward then
            priority = PlanRewardPriority.Addition
        elseif rewardType == PlanRewardType.NormalRewardId then
            priority = PlanRewardPriority.Normal
        else
            priority = PlanRewardPriority.Ext
        end
        
        entries[#entries + 1] = {
            RewardType = rewardType,
            RewardId = rewardId,
            TimeId = timeId,
            IsLimited = isLimited,
            IsInTime = isInTime,
            IsReceived = isReceived,
            CanReceive = isTaskFinished and isInTime and not isReceived,
            Priority = priority,
            Order = #entries + 1
        }
    end
    
    local additionTimeIds = cfg.AdditionRewardTimeIds or {}
    -- 附加奖励：逐个奖励包查询领取记录
    for index, rewardId in ipairs(cfg.AdditionRewardIds or {}) do
        local isReceived = self._Model:CheckPlanAdditionRewardIsGot(planId, rewardId)
        appendReward(PlanRewardType.AdditionReward, rewardId, additionTimeIds[index], isReceived)
    end
    -- 原奖励：沿用原阶段领取记录，增加时间控制
    appendReward(PlanRewardType.NormalRewardId, cfg.RewardId, cfg.RewardTimeId, isNormalReceived)
    -- 旧 ExtReward
    local isExtReceived = self._Model:CheckPlanExtRewardIsGot(planId)
    appendReward(PlanRewardType.ExtReward, cfg.ExtRewardId, 0, isExtReceived)
    table.sort(entries, function(a,b)
        if a.CanReceive ~= b.CanReceive then
            return a.CanReceive
        end

        if a.Priority ~= b.Priority then
            return a.Priority < b.Priority
        end

        return a.Order < b.Order
    end)
    return entries
end

-- 这个阶段只要有一个奖励包可领取，就返回 true
function XWheelchairManualAgency:CheckPlanCanGetReward(planId)
    for _, entry in ipairs(self:GetPlanRewardEntries(planId)) do
        if entry.CanReceive then
            return true
        end
    end
    return false
end

-- 用于点击某个奖励图标时，重新检查该奖励包是否可领取
function XWheelchairManualAgency:CheckPlanRewardEntryCanReceive(planId, rewardType,rewardId)
    for _,entry in ipairs(self:GetPlanRewardEntries(planId)) do
        if entry.RewardType == rewardType and entry.RewardId == rewardId then
            return entry.CanReceive
        end
    end
    return false
end

function XWheelchairManualAgency:CheckCurActivityAnyPlanCanGetReward()
    local planIds = self._Model:GetCurActivityPlanIds()

    if not XTool.IsTableEmpty(planIds) then
        for i, v in pairs(planIds) do
            if self:CheckPlanCanGetReward(v) then
                return true
            end
        end
    end

    return false
end

function XWheelchairManualAgency:CheckCurActivityAnyPlanCanGetTaskReward()
    local planIds = self._Model:GetCurActivityPlanIds()

    if not XTool.IsTableEmpty(planIds) then
        for i, v in pairs(planIds) do
            if self:GetPlanAnyTaskCanFinish(v) then
                return true
            end
        end
    end

    return false
end

function XWheelchairManualAgency:CheckCurActivityTeachingAnyTaskCanReward()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            local taskIds = cfg.TeachTaskIds

            if not XTool.IsTableEmpty(taskIds) then
                local taskList = XDataCenter.TaskManager.GetTaskIdListData(taskIds)

                if not XTool.IsTableEmpty(taskList) then
                    ---@param v XTaskData
                    for i, v in pairs(taskList) do
                        if v.State == XDataCenter.TaskManager.TaskState.Achieved then
                            return true
                        end
                    end
                end
            end
        end
    end
    
    return false
end

function XWheelchairManualAgency:CheckCoreRewardIsReceived(rewardType, completeParam)
    if not XTool.IsNumberValid(completeParam) then
        return false
    end

    if rewardType == CoreRewardType.StepReward then
        local cfg = self._Model:GetWheelchairManualPlanCfg(completeParam)
        if not cfg or XTool.IsTableEmpty(cfg.AdditionRewardIds) then
            return false
        end

        for _, additionRewardId in ipairs(cfg.AdditionRewardIds) do
            if not self._Model:CheckPlanAdditionRewardIsGot(completeParam, additionRewardId) then
                return false
            end
        end
        return true

    elseif rewardType == CoreRewardType.LimitedStepReward then
        return self._Model:CheckPlanIsGetReward(completeParam)

    elseif rewardType == CoreRewardType.BPReward or rewardType == CoreRewardType.BPAdditionReward then

        local beginId, endId = self._Model:GetCurActivityCommanManualRewardIdRange()
        if not beginId or not endId then
            return false
        end

        for rewardConfigId = beginId, endId do
            local cfg = self._Model:GetWheelchairManualBattlePassRewardCfg(rewardConfigId)

            if cfg and cfg.Level == completeParam then
                if rewardType == CoreRewardType.BPReward then
                    return self._Model:CheckManualRewardIsGet(rewardConfigId)
                end

                if XTool.IsTableEmpty(cfg.AdditionRewardIds) then
                    return false
                end

                for _, additionRewardId in ipairs(cfg.AdditionRewardIds) do
                    if not self._Model:CheckManualAdditionRewardIsGot(rewardConfigId, additionRewardId) then
                        return false
                    end
                end
                return true
            end
        end

    elseif rewardType == CoreRewardType.Lotto then
        local lottoCfg = XLottoConfigs.GetLottoCfgById(completeParam)
        if not lottoCfg then
            return false
        end

        local groupData = XDataCenter.LottoManager.GetLottoGroupDataByGroupId(lottoCfg.LottoGroupId)
        local drawData = groupData and groupData.DrawDataDic[completeParam]
        if not drawData then
            return false
        end
        
        local hasCoreReward = false
        for _,rewardData in ipairs(drawData:GetRewardDataList()) do
            if rewardData:GetRareLevel() == XLottoConfigs.RareLevel.One then
                hasCoreReward = true
                if not rewardData:GetIsGeted() then
                    return false
                end
            end
        end
        return hasCoreReward
    end

    return false
end

-- 当前有效的核心奖励卡片是否包含这个研发卡池
function XWheelchairManualAgency:CheckCoreRewardContainsLottoId(lottoId)
    if not XTool.IsNumberValid(lottoId) then
        return false
    end

    local configs = self._Model:GetWheelchairManualCoreRewardCfgs()

    for _, cfg in pairs(configs) do
        if cfg.Type == CoreRewardType.Lotto and self:CheckInTime(cfg.TimeId) and table.contains(cfg.CompleteParams or table.empty, lottoId) then
            return true
        end
    end

    return false
end

-- 返回这张卡的：已领取奖励数、奖励总数
-- 约定每个 RewardIds[i] 只展示一个物品
function XWheelchairManualAgency:GetCoreRewardProgress(cfg)
    if not self:CheckInTime(cfg.TimeId) then
        return 0, 0
    end

    local rewardIds = cfg.RewardIds or table.empty
    local completeParams = cfg.CompleteParams or table.empty
    local receivedCount = 0
    local totalCount = 0

    for index, rewardId in ipairs(rewardIds) do
        if XTool.IsNumberValid(rewardId) then
            totalCount = totalCount + 1
            if self:CheckCoreRewardIsReceived(cfg.Type, completeParams[index]) then
                receivedCount = receivedCount + 1
            end
        end
    end

    return receivedCount, totalCount
end

function XWheelchairManualAgency:GetCoreRewardSummary()
    local configs = self._Model:GetWheelchairManualCoreRewardCfgs()
    local now = XTime.GetServerNowTimestamp()
    
    local receivedCount = 0
    local totalCount = 0
    local nearestTimeId = 0
    local nearestEndTime = 0
    local nextChangeTime = 0

    for _, cfg in pairs(configs) do
        local received, total = self:GetCoreRewardProgress(cfg)
        receivedCount = receivedCount + received
        totalCount = totalCount + total

        if XTool.IsNumberValid(cfg.TimeId) then
            local startTime = XFunctionManager.GetStartTimeByTimeId(cfg.TimeId)
            local endTime = XFunctionManager.GetEndTimeByTimeId(cfg.TimeId)

            if total > 0 and received < total and endTime > now then
                if nearestEndTime == 0 or endTime < nearestEndTime then
                    nearestEndTime = endTime
                    nearestTimeId = cfg.TimeId
                end
            end

            if startTime > now and (nextChangeTime == 0 or startTime < nextChangeTime) then
                nextChangeTime = startTime
            end
            if endTime > now and (nextChangeTime == 0 or endTime < nextChangeTime) then
                nextChangeTime = endTime
            end
        end
    end
    return receivedCount, totalCount, nearestTimeId, nextChangeTime
end

--- 检查是否有关卡有新解锁蓝点
function XWheelchairManualAgency:CheckCurActivityTeachingAnyStageNewUnlock()
    local activityId = self._Model:GetActivityId()

    if XTool.IsNumberValid(activityId) then
        local cfg = self._Model:GetWheelchairManualActivityCfg(activityId)
        if cfg then
            local typeVal = XEnumConst.WheelchairManual.TabType.Teaching * ReddotIdMartix

            if XMVCA.XFuben:CheckStageIsUnlock(cfg.TeachConnectivityStageId) and self:CheckNewUnlockReddotIsShow(typeVal + cfg.TeachConnectivityStageId) then
                return true
            end

            for i, v in pairs(cfg.TeachCommonStageIds) do
                if XMVCA.XFuben:CheckStageIsUnlock(v) and self:CheckNewUnlockReddotIsShow(typeVal + v) then
                    return true
                end
            end
        end
    end

    return false
end

--- 检查是否有活动有新解锁蓝点
function XWheelchairManualAgency:CheckCurActivityAnyGuideNewUnlock()
    local list = self._Model:GetActivityDataList()

    if XTool.IsTableEmpty(list) then
        return false
    end

    ---@param v XWheelchairManualGuideViewData
    for i, v in pairs(list) do
        if v:IsTimelimitActivity() then
            if v:GetTimelimitActivityIsOpen() then
                local skipId = v:GetSkipId()
                if XTool.IsNumberValid(skipId) and XFunctionManager.IsCanSkip(skipId) then
                    local id = v:GetId()
                    local reddotId = XEnumConst.WheelchairManual.TabType.Guide * ReddotIdMartix + id
                    if self:CheckNewUnlockReddotIsShow(reddotId) then
                        return true
                    end
                end
            end
        else
            if self._Model:CheckWeekIsShow(v:GetMainId()) then
                local skipId = v:GetSkipId()
                if XTool.IsNumberValid(skipId) and XFunctionManager.IsCanSkip(skipId) then
                    local id = v:GetMainId()
                    local reddotId = XEnumConst.WheelchairManual.TabType.Guide * ReddotIdMartix + id
                    if self:CheckNewUnlockReddotIsShow(reddotId) then
                        return true
                    end
                end
            end
        end
    end

    return false
end

--- 判断是否有新解锁的礼包
function XWheelchairManualAgency:CheckCurActivityAnyNewUnlockGiftPack()
    local datas = XDataCenter.PurchaseManager.GetDatasByUiType(self._Model:GetCurActivityPurchaseUiType())

    if not XTool.IsTableEmpty(datas) then
        local showPackageIds = self._Model:GetCurActivityShowPurchaseIds()

        if not XTool.IsTableEmpty(showPackageIds) then
            -- 筛选
            local showPackageIdsMap = {}
            for i, v in pairs(showPackageIds) do
                showPackageIdsMap[v] = true
            end

            local newDatas = {}

            for _,v in pairs(datas) do
                if showPackageIdsMap[v.Id] then
                    table.insert(newDatas, v)
                end
            end

            datas = newDatas
        end

        local nowTime = XTime.GetServerNowTimestamp()
        for _,v in pairs(datas) do
            if v and not v.IsSelloutHide then
                if not XDataCenter.PurchaseManager.IsLBLock(v) then
                    if v.TimeToUnShelve > 0 and v.TimeToUnShelve <= nowTime then--下架了

                    elseif v.TimeToShelve > 0 and v.TimeToShelve > nowTime then--待上架中

                    elseif v.BuyTimes > 0 and v.BuyLimitTimes > 0 and v.BuyTimes >= v.BuyLimitTimes then--买完了

                    else        --在上架中,还能买。                                               
                        local id = XEnumConst.WheelchairManual.TabType.Gift * ReddotIdMartix + v.Id
                        if self:CheckNewUnlockReddotIsShow(id) then
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

function XWheelchairManualAgency:GetRedPointConditionTypeByTabType(tabType)
    return TabTypeToRedPointMap[tabType]
end
--endregion

return XWheelchairManualAgency
