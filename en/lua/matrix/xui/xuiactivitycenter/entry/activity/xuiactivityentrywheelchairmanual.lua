local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityEntryWheelchairManual = XClass(XUiActivityEntryBase, "XUiActivityEntryWheelchairManual")
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

function XUiActivityEntryWheelchairManual:OnGetLuaEvents()
    return {
        XEventId.EVENT_WHEELCHAIRMANUAL_LOTTO_DRAW_SUCCESS,
        XEventId.EVENT_LOTTO_UPDATE_GROUP_DATA,
        XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE,
    }
end

function XUiActivityEntryWheelchairManual:OnNotify(event, lottoId)

    if event == XEventId.EVENT_WHEELCHAIRMANUAL_LOTTO_DRAW_SUCCESS then
        if not XMVCA.XWheelchairManual:CheckCoreRewardContainsLottoId(lottoId) then
            return
        end
    end

    self:OnRefreshExtra()
end

function XUiActivityEntryWheelchairManual:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryWheelchairManual:OnInitExtra()
    self.Transform:SetAsFirstSibling()
    self.PanelOwnTitle.gameObject:SetActiveEx(true)

    local agency = XMVCA.XWheelchairManual

    self._CoreRewardProgressFormat = agency:GetWheelchairManualConfigString("CommonProcessLabel")
    self._CoreRewardTimeId = 0
    self._CoreRewardNextChangeTime = 0
    self._CoreRewardUpdateTime = 0

    self.BtnReward.gameObject:SetActiveEx(true)
    self.BtnReward:SetDisable(false)
    self.BtnReward:ShowReddot(false)
    self.BtnReward:SetNameByGroup(0, agency:GetWheelchairManualConfigString("CoreRewardTitle"))
    self.BtnReward.CallBack = handler(self, self.OnCoreRewardClick)

    self.RewardLimitedTime.gameObject:SetActiveEx(false)
    self.RewardCompleted.gameObject:SetActiveEx(false)
    self.RewardBubbleGridReward.gameObject:SetActiveEx(false)

    self._CoreRewardBubbleGrids = {}
    self.RewardBubble.gameObject:SetActiveEx(false)
end

function XUiActivityEntryWheelchairManual:RefreshCoreRewardBubble()
    local rewardList = self._Control:GetMainEntranceRewardPreviewList()
    local hasRewards = not XTool.IsTableEmpty(rewardList)

    self.RewardBubble.gameObject:SetActiveEx(hasRewards)

    XUiHelper.RefreshCustomizedList(
        self.RewardBubbleList,
        self.RewardBubbleGridReward,
        #rewardList,
        function(index, go)
            local grid = self._CoreRewardBubbleGrids[go]
            if not grid then
                grid = XUiGridCommon.New(self.RootUi, go)
                self._CoreRewardBubbleGrids[go] = grid
            end

            grid:Refresh(rewardList[index])
        end
    )
end
function XUiActivityEntryWheelchairManual:OnRefreshExtra()
    local receivedCount, totalCount, nearestTimeId, nextChangeTime = XMVCA.XWheelchairManual:GetCoreRewardSummary()

    self._CoreRewardTimeId = nearestTimeId
    self._CoreRewardNextChangeTime = nextChangeTime

    self.BtnReward:SetNameByGroup(
        1,
        XUiHelper.FormatText(self._CoreRewardProgressFormat, receivedCount, totalCount)
    )
    self.RewardCompleted.gameObject:SetActiveEx(receivedCount == totalCount)

    self:RefreshCoreRewardTime()
    self:RefreshCoreRewardBubble()
end

function XUiActivityEntryWheelchairManual:RefreshCoreRewardTime()
    local leftTime = 0

    if XTool.IsNumberValid(self._CoreRewardTimeId) then
        leftTime = XTimeUtil.GetLeftTimeByTimeId(self._CoreRewardTimeId)
    end

    local showTime = leftTime > 0
    self.RewardLimitedTime.gameObject:SetActiveEx(showTime)

    if showTime then
        self.TxtRewardLimitedTime.text = XTimeUtil.FormatDurationSingle(leftTime, XTimeUtil.DurationStyle.Short)
    else
        self.TxtRewardLimitedTime.text = ""
    end
end

function XUiActivityEntryWheelchairManual:OnCoreRewardClick()
    XLuaUiManager.Open("UiWheelChairManualPopupCoreReward")
end 

function XUiActivityEntryWheelchairManual:OnUpdateExtra(dt)
    if self._CoreRewardTimeId == 0 and self._CoreRewardNextChangeTime == 0 then
        return
    end

    self._CoreRewardUpdateTime = self._CoreRewardUpdateTime + dt
    if self._CoreRewardUpdateTime < 1 then
        return
    end
    self._CoreRewardUpdateTime = 0

    local nextChangeTime = self._CoreRewardNextChangeTime
    if nextChangeTime > 0 and XTime.GetServerNowTimestamp() >= nextChangeTime then
        self:OnRefreshExtra()
        return
    end

    self:RefreshCoreRewardTime()
end

return XUiActivityEntryWheelchairManual