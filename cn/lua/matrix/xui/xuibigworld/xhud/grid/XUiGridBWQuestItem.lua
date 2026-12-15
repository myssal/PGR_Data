---@class XUiGridBWQuestItem : XUiNode
---@field Parent XUiBigWorldPanelQuest
local XUiGridBWQuestItem = XClass(XUiNode, "XUiGridBWQuestItem")

local CsHold = CS.UnityEngine.Playables.DirectorWrapMode.Hold

function XUiGridBWQuestItem:OnStart()
    XUiHelper.RegisterClickEvent(self.Parent, self.Transform, self.Parent.OnQuestClick)
    self.FxGridQuestEnable = self.Transform:FindTransform("FxGridQuestEnable")
    self.FxGridQuestFinish = self.Transform:FindTransform("FxGridQuestFinish")
    self.QuestEnable = self.Animation:FindTransform("QuestEnable")
end

function XUiGridBWQuestItem:OnEnable()
end

function XUiGridBWQuestItem:OnDisable()
    self.FxGridQuestEnable.gameObject:SetActiveEx(false)
    self.FxGridQuestFinish.gameObject:SetActiveEx(false)
end

---@param objective XBWQuestNodeViewData
function XUiGridBWQuestItem:Update(objective, index)
    self:SetObjectiveId(objective:GetNodeId())
    self.TxtContent.text = objective:GetTitle()
    local viewData = objective:GetParent()
    local isNegativeTrackUI = false
    if viewData then
        isNegativeTrackUI = XMVCA.XBigWorldQuest:IsNegativeTrackUI(viewData:GetBTreeClassification(), viewData:GetHostId(), objective:GetNodeId())
    end
    self:UpdateFinish(objective:IsFinished(), isNegativeTrackUI)
end

function XUiGridBWQuestItem:UpdateFinish(isFinish, isNegativeTrackUI)
    self.Complete.gameObject:SetActiveEx(isFinish)
    self.UnComplete.gameObject:SetActiveEx(not isFinish)
    --CheckMark/CrossMark 仅部分 prefab 存在(如主线 UiHaru2Hud)，缺失时跳过
    if self.CheckMark then
        self.CheckMark.gameObject:SetActiveEx(isFinish and not isNegativeTrackUI)
    end
    if self.CrossMark then
        self.CrossMark.gameObject:SetActiveEx(isFinish and isNegativeTrackUI)
    end
end

function XUiGridBWQuestItem:SetObjectiveId(id)
    self._Id = id
end

function XUiGridBWQuestItem:GetObjectiveId()
    return self._Id
end

function XUiGridBWQuestItem:CreateYellowFlash()
    return self.Parent:CreateObjectiveAnimation(self.GridQuestEnable)
end

function XUiGridBWQuestItem:CreateGreenFlash()
    return self.Parent:CreateObjectiveAnimation(self.GridQuestFinish)
end

function XUiGridBWQuestItem:CreateFade()
    return self.Parent:CreateObjectiveAnimation(self.QuestEnable)
end

function XUiGridBWQuestItem:PlayYellowFlash()
    self.GridQuestEnable:PlayTimelineAnimation(nil, nil, CsHold, true)
end

function XUiGridBWQuestItem:PlayGreenFlash()
    self.GridQuestFinish:PlayTimelineAnimation(nil, nil, CsHold, true)
end

function XUiGridBWQuestItem:PlayFade()
    self.QuestEnable:PlayTimelineAnimation(nil, nil, CsHold, true)
end

return XUiGridBWQuestItem