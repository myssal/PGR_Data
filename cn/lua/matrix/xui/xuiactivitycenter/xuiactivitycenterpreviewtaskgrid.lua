local XUiGridCommonUiNode = require("XUi/XUiObtain/XUiGridCommonUiNode")
local XUiNodeList = require("XUi/XUiCommon/XUiNodeList")

---@class XUiActivityCenterPreviewTaskGrid : XUiNode
local XUiActivityCenterPreviewTaskGrid = XClass(XUiNode, "XUiActivityCenterPreviewTaskGrid")

function XUiActivityCenterPreviewTaskGrid:OnStart()
    self.BtnFinish:AddLuaEventListener(self.OnReceiveClick, self)
    self.BtnSkip:AddLuaEventListener(self.OnSkipClick, self)
    self.RewardList = XUiNodeList.New(self.GridCommon, self.Content.transform, XUiGridCommonUiNode, self.Parent)
end

function XUiActivityCenterPreviewTaskGrid:Update(taskData)
    self._TaskId = taskData.Id
    local taskConfig = XDataCenter.TaskManager.GetTaskTemplate(taskData.Id)
    self._SkipId = taskConfig.SkipId
    self.TxtTaskName.text = taskConfig.Title or ""
    self.TxtTaskDescribe.text = XUiHelper.ReplaceTextNewLine(taskConfig.Desc)
    self.TxtSubTypeTip.text = taskConfig.Suffix or ""
    local showProgress = #taskConfig.Condition < 2
    self.ImgProgress.transform.parent.gameObject:SetActiveEx(showProgress)
    self.TxtTaskNumQian.gameObject:SetActiveEx(showProgress)
    if showProgress then
        local target = taskConfig.Result > 0 and taskConfig.Result or 1
        local current = 0
        XTool.LoopMap(taskData.Schedule, function(_, pair)
            current = math.max(0, math.min(pair.Value, target))
        end)
        self.ImgProgress.fillAmount = current / target
        self.TxtTaskNumQian.text = current .. "/" .. target
    end
    local taskState = XDataCenter.TaskManager.TaskState
    local isFinished = taskData.State == taskState.Finish
    local canReceive = taskData.State == taskState.Achieved
    self.ImgComplete.gameObject:SetActiveEx(isFinished)
    self.BtnFinish.gameObject:SetActiveEx(canReceive)
    self.BtnSkip.gameObject:SetActiveEx(not canReceive and not isFinished)
    self.BtnSkip:SetButtonState(XTool.IsNumberValid(taskConfig.SkipId) and CS.UiButtonState.Normal or CS.UiButtonState.Disable)
    local rewards = XRewardManager.GetRewardList(taskConfig.RewardId) or {}
    self.RewardList:Refresh(#rewards, function(index, grid)
        grid:Refresh(rewards[index])
    end)
end

function XUiActivityCenterPreviewTaskGrid:OnDisable()
    self.RewardList:CloseAll()
end

function XUiActivityCenterPreviewTaskGrid:OnReceiveClick()
    local taskConfig = XDataCenter.TaskManager.GetTaskTemplate(self._TaskId)
    local rewards = XRewardManager.GetRewardList(taskConfig.RewardId) or {}
    local weaponCount, awarenessCount = 0, 0
    local equipAgency = XMVCA.XEquip
    local classify = XEnumConst.EQUIP.CLASSIFY
    for _, reward in ipairs(rewards) do
        if equipAgency:IsClassifyEqualByTemplateId(reward.TemplateId, classify.WEAPON) then
            weaponCount = weaponCount + 1
        elseif equipAgency:IsClassifyEqualByTemplateId(reward.TemplateId, classify.AWARENESS) then
            awarenessCount = awarenessCount + 1
        end
    end
    if weaponCount > 0 and not equipAgency:CheckBagCount(weaponCount, classify.WEAPON)
        or awarenessCount > 0 and not equipAgency:CheckBagCount(awarenessCount, classify.AWARENESS) then
        return
    end
    XDataCenter.TaskManager.FinishTask(self._TaskId, XUiManager.OpenUiObtain)
end

function XUiActivityCenterPreviewTaskGrid:OnSkipClick()
    if XTool.IsNumberValid(self._SkipId) then
        XFunctionManager.SkipInterface(self._SkipId)
    end
end

return XUiActivityCenterPreviewTaskGrid
