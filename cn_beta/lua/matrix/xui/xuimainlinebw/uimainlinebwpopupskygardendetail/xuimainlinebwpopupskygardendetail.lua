--- 空花跳转弹窗
---@class XUiMainLineBWPopupSkyGardenDetail: XLuaUi
---@field protected _Control XMainLineBWControl
local XUiMainLineBWPopupSkyGardenDetail = XLuaUiManager.Register(XLuaUi, "UiMainLineBWPopupSkyGardenDetail")

--region Ui生命周期

function XUiMainLineBWPopupSkyGardenDetail:OnAwake()
    self.BtnClose:AddEventListener(function()
        self:Close()
    end)

    self.BtnYes:AddEventListener(handler(self, self._OnBtnYesClick))
end

function XUiMainLineBWPopupSkyGardenDetail:OnStart()
    self._GridRewards = {}

    local entryConfig = self._Control:GetClientConfig("FaoSkyGardenEntry")
    self.TxtTitle.text = entryConfig.Params[2]
    self.TxtStory.text = XUiHelper.ReplaceTextNewLine(entryConfig.Params[3])
    self._TaskId = tonumber(entryConfig.Params[1]) or 0

    local isValidTask = self._TaskId and self._TaskId > 0
    local rewardConfig = self._Control:GetClientConfig("FaoSkyGardenEntryRewardId")
    local rewardId = tonumber(rewardConfig.Params[1]) or 0
    local skipId = 0
    local taskFinished = false
    if isValidTask then
        local taskTemplate = XTaskConfig.GetTaskCfgById(self._TaskId)
        skipId = taskTemplate and taskTemplate.SkipId or 0
        taskFinished = XDataCenter.TaskManager.CheckTaskFinished(self._TaskId)
    end

    self._SkipId = skipId
    self._Params = {
        ShowReceived = taskFinished
    }

    self:RefreshReward(rewardId)
end

--endregion

function XUiMainLineBWPopupSkyGardenDetail:_OnBtnYesClick()
    XFunctionManager.SkipInterface(self._SkipId)
end

function XUiMainLineBWPopupSkyGardenDetail:RefreshReward(rewardId)
    if not rewardId or rewardId <= 0 then
        XTool.UpdateDynamicGridCommon(self._GridRewards, nil, self.Grid256)
        self.PanelReward.gameObject:SetActiveEx(false)
    else
        self.PanelReward.gameObject:SetActiveEx(true)
        local rewardGoods = XRewardManager.GetRewardList(rewardId)
        XTool.UpdateDynamicGridCommon(self._GridRewards, rewardGoods, self.Grid256, nil, self._Params)
    end
end

return XUiMainLineBWPopupSkyGardenDetail
