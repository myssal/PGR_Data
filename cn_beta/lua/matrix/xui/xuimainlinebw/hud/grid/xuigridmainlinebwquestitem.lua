---@class XUiGridMainLineBWQuestItem : XUiNode
---@field Parent XUiMainLineBWPanelQuest
local XUiGridMainLineBWQuestItem = XClass(XUiNode, "XUiGridMainLineBWQuestItem")

local CsHold = CS.UnityEngine.Playables.DirectorWrapMode.Hold

function XUiGridMainLineBWQuestItem:OnStart()
    XUiHelper.RegisterClickEvent(self.Parent, self.Transform, self.Parent.OnQuestClick)
    self.FxGridQuestEnable = self.Transform:FindTransform("FxGridQuestEnable")
    self.FxGridQuestFinish = self.Transform:FindTransform("FxGridQuestFinish")
    self.QuestEnable = self.Animation:FindTransform("QuestEnable")
end

function XUiGridMainLineBWQuestItem:OnEnable()
end

function XUiGridMainLineBWQuestItem:OnDisable()
    self.FxGridQuestEnable.gameObject:SetActiveEx(false)
    self.FxGridQuestFinish.gameObject:SetActiveEx(false)
end

---@param objective XBWQuestNodeViewData
function XUiGridMainLineBWQuestItem:Update(objective, index)
    self:SetObjectiveId(objective:GetNodeId())
    self.TxtContent.text = objective:GetTitle()
    local viewData = objective:GetParent()
    local isNegativeTrackUI = false
    if viewData then
        isNegativeTrackUI = XMVCA.XBigWorldQuest:IsNegativeTrackUI(viewData:GetBTreeClassification(), viewData:GetHostId(), objective:GetNodeId())
    end
    self:UpdateFinish(objective:IsFinished(), isNegativeTrackUI)
end

function XUiGridMainLineBWQuestItem:UpdateFinish(isFinish, isNegativeTrackUI)
    self.Complete.gameObject:SetActiveEx(isFinish)
    self.UnComplete.gameObject:SetActiveEx(not isFinish)
    if self.CheckMark then
        self.CheckMark.gameObject:SetActiveEx(isFinish and not isNegativeTrackUI)
    end
    if self.CrossMark then
        self.CrossMark.gameObject:SetActiveEx(isFinish and isNegativeTrackUI)
    end
end

function XUiGridMainLineBWQuestItem:SetObjectiveId(id)
    self._Id = id
end

function XUiGridMainLineBWQuestItem:GetObjectiveId()
    return self._Id
end

function XUiGridMainLineBWQuestItem:CreateYellowFlash()
    return self.Parent:CreateObjectiveAnimation(self.GridQuestEnable)
end

function XUiGridMainLineBWQuestItem:CreateGreenFlash()
    return self.Parent:CreateObjectiveAnimation(self.GridQuestFinish)
end

function XUiGridMainLineBWQuestItem:CreateFade()
    return self.Parent:CreateObjectiveAnimation(self.QuestEnable)
end

function XUiGridMainLineBWQuestItem:PlayYellowFlash()
    self.GridQuestEnable:PlayTimelineAnimation(nil, nil, CsHold, true)
end

function XUiGridMainLineBWQuestItem:PlayGreenFlash()
    self.GridQuestFinish:PlayTimelineAnimation(nil, nil, CsHold, true)
end

function XUiGridMainLineBWQuestItem:PlayFade()
    self.QuestEnable:PlayTimelineAnimation(nil, nil, CsHold, true)
end

return XUiGridMainLineBWQuestItem