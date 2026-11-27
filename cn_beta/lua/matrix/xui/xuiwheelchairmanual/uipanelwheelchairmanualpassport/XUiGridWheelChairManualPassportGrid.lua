local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
---@class XUiGridWheelChairManualPassportGrid: XUiNode
---@field _Control XWheelchairManualControl
local XUiGridWheelChairManualPassportGrid = XClass(XUiNode, 'XUiGridWheelChairManualPassportGrid')

-- 当前页面的固定奖励位置
local RewardSlot = {
    Common = 1, -- 基础协议原奖励
    Senior = 2, -- 进阶协议原奖励
    Addition = 3, -- 基础协议附加奖励
}

local TimedRewardSlots = { RewardSlot.Common, RewardSlot.Addition }

---@param rootUi XLuaUi
function XUiGridWheelChairManualPassportGrid:OnStart(rootUi)
    self.GridObjs = {}
    self.RootUi = rootUi

    -- 等奖励数据刷新后，按各自的时间配置显示标签
    self.TagLimitedTimeReward1.gameObject:SetActiveEx(false)
    self.TagLimitedTimeReward3.gameObject:SetActiveEx(false)
end

function XUiGridWheelChairManualPassportGrid:Refresh(level, commonRewardId, seniorRewardId, seniorManualId)
    self.Level = level
    self.CommonRewardId = commonRewardId
    self.SeniorRewardId = seniorRewardId
    self._SeniorManualId = seniorManualId
    self:UpdateLevelPanel()
    self:UpdatePermitPanel()
    self:UpdateRImgLock()
end

--当前等级没到显示黑色遮罩
function XUiGridWheelChairManualPassportGrid:UpdateRImgLock()
    local currLevel = self._Control:GetBpLevel()
    self.RImgLock.gameObject:SetActiveEx(currLevel < self:GetLevel())
end

--刷新物品格子
function XUiGridWheelChairManualPassportGrid:UpdatePermitPanel()
    self._RewardEndTimes = {}
    -- 动态格子会复用，先隐藏上一条数据的显示
    for _, uiIndex in pairs(RewardSlot) do
        self["PanelPermit" .. uiIndex].gameObject:SetActiveEx(false)
        self:SetGridCommonPermitEffectActive(uiIndex, false)
    end
    self:RefreshRewardTime(XTime.GetServerNowTimestamp())

    -- 基础协议：原奖励放 Common，附加奖励放 Addition
    local commonEntries = self._Control:GetBPRewardEntries(self.CommonRewardId)

    for _, entry in ipairs(commonEntries) do
        if entry.IsInTime then
            local slot = entry.IsAddition and RewardSlot.Addition or RewardSlot.Common
            self:_ShowRewardEntry(slot, self.CommonRewardId, entry, true)
        end
    end

    -- 当前选中的进阶协议：原奖励放 Senior
    local seniorEntries = self._Control:GetBPRewardEntries(self.SeniorRewardId)
    for _, entry in ipairs(seniorEntries) do
        if not entry.IsAddition and entry.IsInTime then
            self:_ShowRewardEntry(RewardSlot.Senior, self.SeniorRewardId, entry, false)
        end
    end
end

function XUiGridWheelChairManualPassportGrid:_ShowRewardEntry(uiIndex, rewardCfgId, entry, isCommon)
    local rewardGoodsList = XRewardManager.GetRewardList(entry.RewardId)
    if XTool.IsTableEmpty(rewardGoodsList) then
        return
    end
    
    local rewardData = rewardGoodsList[1]
    
    local grid = self.GridObjs[uiIndex]
    if not grid then
        grid = XUiGridCommon.New(self.RootUi, self["GridCommonPermit" .. uiIndex])
        self.GridObjs[uiIndex] = grid
    end
    
    local isUnlocked = isCommon or self._Control:CheckManualIsUnlocked(self._SeniorManualId)
    local isReceived = entry.IsReceived
    
    local canReceive = isUnlocked and self.Level <= self._Control:GetBpLevel() and entry.IsInTime and not isReceived
    
    grid:Refresh(rewardData)
    grid.GameObject:SetActiveEx(true)
    self["PanelPermit" .. uiIndex].gameObject:SetActiveEx(true)

    if canReceive then
        grid:SetClickCallback(function()
            if not XMVCA.XWheelchairManual:CheckInTime(entry.TimeId) then
                self:UpdatePermitPanel()
                return
            end
            self:GridOnClick(isCommon)
        end)
    else
        grid:AutoAddListener()
    end
    self:SetGridCommonPermitEffectActive(uiIndex, canReceive)
    
    self["ImgGetOutPermit" .. uiIndex].gameObject:SetActiveEx(isReceived)
    self["ImgLockingPermit" .. uiIndex].gameObject:SetActiveEx(not isUnlocked)
    
    local canvasGroup = self["GridCommonPermitCanvasGroup" .. uiIndex]
    if canvasGroup then
        canvasGroup.alpha = isUnlocked and 1 or 0.5
    end
    
    local primeList = self._Control:GetBPIsDisplaysById(rewardCfgId) or table.empty
    local isPrimeReward = not entry.IsAddition and table.contains(primeList, 1)
    self["RImgIsPrimeReward" .. uiIndex].gameObject:SetActiveEx(isPrimeReward)

    -- 原奖励、附加奖励分别使用自己的时间配置
    if uiIndex == RewardSlot.Common or uiIndex == RewardSlot.Addition then
        self._RewardEndTimes[uiIndex] = XTool.IsNumberValid(entry.TimeId) and XFunctionManager.GetEndTimeByTimeId(entry.TimeId) or 0
        self:RefreshRewardTime(XTime.GetServerNowTimestamp())
    end
end

function XUiGridWheelChairManualPassportGrid:RefreshRewardTime(now)
    local endTimes = self._RewardEndTimes or table.empty

    for _, uiIndex in ipairs(TimedRewardSlots) do
        local leftTime = (endTimes[uiIndex] or 0) - now
        local showTime = leftTime > 0

        self["TagLimitedTimeReward" .. uiIndex].gameObject:SetActiveEx(showTime)

        if showTime then
            self["TxtLimitedTimeReward" .. uiIndex].text = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY)
        end
    end
end

function XUiGridWheelChairManualPassportGrid:SetGridCommonPermitEffectActive(index, isActive)
    local effectObj = self["GridCommonPermitEffect" .. index]
    if effectObj then
        effectObj.gameObject:SetActiveEx(isActive)
    end
end

function XUiGridWheelChairManualPassportGrid:GridOnClick(isCommon)
    if XMVCA.XWheelchairManual:CheckManualAnyRewardCanGet() then
        XDataCenter.ItemManager.SetAutoGiftRewardShowLock(true)
        -- 0 表示领取基础协议及所有已购买进阶协议的可领奖励
        XMVCA.XWheelchairManual:RequestWheelchairManualGetManualReward(0, function(success, rewardGoodsList)
            if success then
                self.Parent:Refresh()
                self._Control:ShowRewardList(rewardGoodsList)
            else
                XDataCenter.ItemManager.SetAutoGiftRewardShowLock(false)
            end
        end)
    end
end

function XUiGridWheelChairManualPassportGrid:UpdateLevelPanel()
    local mylevel = self:GetLevel()
    local currLevel = self._Control:GetBpLevel()
    local levelDesc = CS.XTextManager.GetText("PassportLevelDesc", mylevel)

    --当前等级
    self.NowLevel.gameObject:SetActiveEx(currLevel == mylevel)
    self.TxtNowLevel.text = levelDesc

    --超过当前等级
    self.ReachLevel.gameObject:SetActiveEx(currLevel > mylevel)
    self.TxtReachLevel.text = levelDesc

    --当前等级未到达
    self.NotreachedLevel.gameObject:SetActiveEx(currLevel < mylevel)
    self.TxtNotReachedLevel.text = levelDesc
end

function XUiGridWheelChairManualPassportGrid:GetLevel()
    return self.Level
end

return XUiGridWheelChairManualPassportGrid