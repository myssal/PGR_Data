local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

local XUiGridWheelChairManualCoreReward = XClass(XUiNode, "XUiGridWheelChairManualCoreReward")

function XUiGridWheelChairManualCoreReward:OnStart()
    self._RewardGrids = {}
    self.Grid256New.gameObject:SetActiveEx(false)
    self.BtnStageReward.CallBack = handler(self, self.OnBtnStageRewardClick)
end 

function XUiGridWheelChairManualCoreReward:Refresh(cfg)
    self._Config = cfg
    self.RoleName.text = cfg.Name
    self.RImgRole.gameObject:SetActiveEx(not string.IsNilOrEmpty(cfg.Icon))
    if not string.IsNilOrEmpty(cfg.Icon) then
        self.RImgRole:SetRawImage(cfg.Icon)
    end
    self.BtnStageReward:SetTxtByObjName("TxtRewardName", cfg.Desc, true)

    self:RefreshRewardGrids(cfg)
    local receivedCount, totalCount = XMVCA.XWheelchairManual:GetCoreRewardProgress(cfg)
    local isReceived = totalCount > 0 and receivedCount == totalCount
    
    self.ImgReceived.gameObject:SetActiveEx(isReceived)
    if self._IsReceived ~= isReceived then
        self._IsReceived = isReceived
        self.BtnStageReward:SetDisable(isReceived)
    end
    
    self:RefreshTime()
end 

function XUiGridWheelChairManualCoreReward:RefreshRewardGrids(cfg)
    local rewardIds = cfg.RewardIds
    local completeParams = cfg.CompleteParams

    local gridIndex = 0

    for index, rewardId in ipairs(rewardIds) do
        local isReceived = XMVCA.XWheelchairManual:CheckCoreRewardIsReceived(cfg.Type, completeParams[index])

        local rewards = XRewardManager.GetRewardList(rewardId) or table.empty
        for _, reward in ipairs(rewards) do
            gridIndex = gridIndex + 1

            local grid = self._RewardGrids[gridIndex]
            if not grid then
                local go = CS.UnityEngine.GameObject.Instantiate(
                    self.Grid256New.gameObject,
                    self.Grid256New.transform.parent
                )
                grid = XUiGridCommon.New(self.Parent, go)
                self._RewardGrids[gridIndex] = grid
            end

            grid:Refresh(reward)
            grid:ShowCount(false)
            grid:SetReceived(isReceived)
        end
    end

    for index = gridIndex + 1, #self._RewardGrids do
        self._RewardGrids[index].GameObject:SetActiveEx(false)
    end
end 

function XUiGridWheelChairManualCoreReward:RefreshTime()
    if not self._Config then
        return
    end
    local timeId = self._Config.TimeId
    local now = XTime.GetServerNowTimestamp()
    local endTime = XTool.IsNumberValid(timeId) and XFunctionManager.GetEndTimeByTimeId(timeId) or 0
    local showTime = endTime > now and XMVCA.XWheelchairManual:CheckInTime(timeId)
    
    self.TagLimitedTimeReward.gameObject:SetActiveEx(showTime)
    if showTime then
        self.TxtTime.text = XTimeUtil.FormatDurationSingle(endTime - now, XTimeUtil.DurationStyle.Short)
    end
end

function XUiGridWheelChairManualCoreReward:OnBtnStageRewardClick()
    if not XMVCA.XWheelchairManual:CheckInTime(self._Config.TimeId) then
        return
    end
    if self._IsReceived then
        return
    end
    local skipId = self._Config.SkipId
    if not XTool.IsNumberValid(skipId) then
        return
    end
    XFunctionManager.SkipInterface(skipId)
end

function XUiGridWheelChairManualCoreReward:SetRootCanvasGroupAlpha(alpha)
    self.CanvasGroup.alpha = alpha
end

return XUiGridWheelChairManualCoreReward
