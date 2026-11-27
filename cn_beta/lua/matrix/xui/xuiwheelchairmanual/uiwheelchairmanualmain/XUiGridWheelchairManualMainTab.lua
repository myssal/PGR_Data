---@class XUiGridWheelchairManualMainTab: XUiNode
---@field _Control XWheelchairManualControl
local XUiGridWheelchairManualMainTab = XClass(XUiNode, 'XUiGridWheelchairManualMainTab')

function XUiGridWheelchairManualMainTab:OnStart(tabId)
    self.TabId = tabId
    self.GridBtn:SetNameByGroup(0, self._Control:GetManualTabMainTitle(self.TabId))
    
    -- 设置副标题文本
    self._ShowTimeTag = false
    self:SetSecondTitle(self._Control:GetManualTabSecondTitle(self.TabId))
    
    self.GridBtn:SetRawImage(self._Control:GetManualTabImage(self.TabId))
    self.TabType = XMVCA.XWheelchairManual:GetManualTabTypeAndPanelUrl(self.TabId)

    self._IsLimitedRewardTab = self.TabType == XEnumConst.WheelchairManual.TabType.StepReward or self.TabType == XEnumConst.WheelchairManual.TabType.BPReward

    if self._IsLimitedRewardTab then
        self._LimitedRewardTimeId = self._Control:GetManualTabLimitedRewardTimeId(self.TabId)
        self._LimitedRewardEndTime = XTool.IsNumberValid(self._LimitedRewardTimeId) and XFunctionManager.GetEndTimeByTimeId(self._LimitedRewardTimeId) or 0
        self._LimitedRewardCountdownFormat = XMVCA.XWheelchairManual:GetWheelchairManualConfigString("LimitedRewardCountdownFormat")

    elseif self.TabType == XEnumConst.WheelchairManual.TabType.Lotto then
        self._LottoCountdownEndTime = self._Control:GetManualTabCountdownEndTime(self.TabId)
        self._LottoCountdownFormat = XMVCA.XWheelchairManual:GetWheelchairManualConfigString("LottoCountdownFormat")
        local lottoCfg = self._Control:GetManualTabLottoConfig(self.TabId)
        self._LottoEndTime = lottoCfg and XFunctionManager.GetEndTimeByTimeId(lottoCfg.TimeId) or 0
    end
    
    self.ReddotEvent = self:AddRedPointEvent(self, self.OnReddotEvent, self, { XMVCA.XWheelchairManual:GetRedPointConditionTypeByTabType(self.TabType) }, self.TabId)
    
    self.GameObject.name = 'BtnTab' .. tostring(self.TabId)

    self.PanelLimitTime.gameObject:SetActiveEx(false)
    self.GridBtn:ShowTag(false)
end

function XUiGridWheelchairManualMainTab:OnEnable()
    self:RefreshTimeTag()

    if not self:IsNodeShow() then
        return
    end

    if self._IsLimitedRewardTab then
        XEventManager.AddEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE, self.RefreshTimeTag, self)
    end

    local now = XTime.GetServerNowTimestamp()
    local needTimer = (self._IsLimitedRewardTab and self._LimitedRewardEndTime > now) or
        (self.TabType == XEnumConst.WheelchairManual.TabType.Lotto and (self._LottoEndTime > now or self._LottoCountdownEndTime > now))

    if needTimer then
        XScheduleManagerPro.ScheduleForever(self.RefreshTimeTag, self, XScheduleManagerPro.SECOND)
    end
end

function XUiGridWheelchairManualMainTab:RefreshTimeTag()
    local now = XTime.GetServerNowTimestamp()
    local showLimitedReward = false
    local showRemovalTime = false

    if self._IsLimitedRewardTab then
        local leftTime = self._LimitedRewardEndTime - now
        showLimitedReward = leftTime > 0 and XMVCA.XWheelchairManual:CheckInTime(self._LimitedRewardTimeId) and self._Control:HasTabUnclaimedLimitedReward(self.TabType)

        if showLimitedReward then
            local timeText = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY)

            self.TxtLimitTime.text = XUiHelper.FormatText(self._LimitedRewardCountdownFormat, timeText)
        end

    elseif self.TabType == XEnumConst.WheelchairManual.TabType.Lotto then
        if self:IsLottoExpired() then
            self:Close()
            return
        end

        local leftTime = self._LottoCountdownEndTime - now
        showRemovalTime = leftTime > 0

        if showRemovalTime then
            local timeText = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY)
            self.TxtBuyCountdown.text = XUiHelper.FormatText(self._LottoCountdownFormat, timeText)
        end
    end

    self.PanelLimitTime.gameObject:SetActiveEx(showLimitedReward)
    self.GridBtn:ShowTag(showRemovalTime)

    local showTimeTag = showLimitedReward or showRemovalTime
    if self._ShowTimeTag ~= showTimeTag then
        self._ShowTimeTag = showTimeTag
        self:RefreshSecondTitle()
    end
end

function XUiGridWheelchairManualMainTab:OnDisable()
    XScheduleManagerPro.UnSchedule(self.RefreshTimeTag, self)

    if self._IsLimitedRewardTab then
        XEventManager.RemoveEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE, self.RefreshTimeTag, self)
    end
end
function XUiGridWheelchairManualMainTab:OnClickEvent()
    self:RefreshReddot()
end

function XUiGridWheelchairManualMainTab:OnReddotEvent(count)
    self.GridBtn:ShowReddot(count >= 0)
end

function XUiGridWheelchairManualMainTab:SetSecondTitle(content)
    self._SecondTitle = content
    self.GridBtn:SetNameByGroup(1, content)
    self:RefreshSecondTitle()
end

function XUiGridWheelchairManualMainTab:RefreshSecondTitle()
    local show = not self._ShowTimeTag and not string.IsNilOrEmpty(self._SecondTitle)
    self.StateControl:ChangeState(show and 'ShowSecondTitle' or 'HideSecondTitle')
end

---@param state UiButtonState
function XUiGridWheelchairManualMainTab:SetButtonState(state)
    self.GridBtn:SetButtonState(state)
end

function XUiGridWheelchairManualMainTab:RefreshReddot()
    XRedPointManager.Check(self.ReddotEvent)
end

function XUiGridWheelchairManualMainTab:IsLottoExpired()
    return self.TabType == XEnumConst.WheelchairManual.TabType.Lotto and self._LottoEndTime > 0 and XTime.GetServerNowTimestamp() >= self._LottoEndTime
end

--- 检查页签是否可以进入
---@return boolean
---@return string|nil
function XUiGridWheelchairManualMainTab:CheckCanOpen()
    if not self:IsNodeShow() then
        return false
    end

    if self.TabType == XEnumConst.WheelchairManual.TabType.Lotto then
        local lottoCfg = self._Control:GetManualTabLottoConfig(self.TabId)
        if not lottoCfg then
            return false
        end

        if not XMVCA.XWheelchairManual:CheckInTime(lottoCfg.TimeId) then
            local textKey = self:IsLottoExpired() and "LottoActivityOver" or "ActivityBranchNotOpen"

            return false, CS.XTextManager.GetText(textKey)
        end
    end

    local condition = self._Control:GetManualTabCondition(self.TabId)
    if XTool.IsNumberValid(condition) then
        return XConditionManager.CheckCondition(condition)
    end

    return true
end

return XUiGridWheelchairManualMainTab