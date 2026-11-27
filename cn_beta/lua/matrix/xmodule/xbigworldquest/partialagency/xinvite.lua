---@type XBigWorldQuestAgency
local XBigWorldQuestAgency = XClassPartial("XBigWorldQuestAgency")

function XBigWorldQuestAgency:OpenInvitationDetail(questId, resultId, isSequence, showTagNew)
    if isSequence then
        return XMVCA.XBigWorldUI:OpenWithFightSequence("UiBigWorldTaskPopupEndingDetail", false, questId, resultId,
                showTagNew)
    end
    return XMVCA.XBigWorldUI:Open("UiBigWorldTaskPopupEndingDetail", questId, resultId, showTagNew)
end

function XBigWorldQuestAgency:OpenInvitationView(questId)
    if not XMVCA.XBigWorldFunction:DetectionFunction(XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetBelongFunctionId(XMVCA.XBigWorldFunction.FunctionId.BigWorldInviteQuest), true) then
        return
    end
    XMVCA.XBigWorldUI:Open("UiBigWorldTaskMainInvitation", questId)
end

function XBigWorldQuestAgency:OpenInvitationPopup(questId)
    XMVCA.XBigWorldUI:Open("UiBigWorldTaskObtainInvitation", questId)
end

function XBigWorldQuestAgency:IsFirstFinishResult()
    return self._Model:IsFirstFinishResult()
end

function XBigWorldQuestAgency:CheckInviteFinish(inviteId)
    local resultIds = self:GetInviteQuestResultIds(inviteId)
    if XTool.IsTableEmpty(resultIds) then
        return true
    end
    for _, resultId in ipairs(resultIds) do
        if not self:CheckInviteResultFinish(resultId) then
            return false
        end
    end
    return true
end

function XBigWorldQuestAgency:CheckInviteResultFinish(resultId)
    return self._Model:CheckInviteResultFinish(resultId)
end

function XBigWorldQuestAgency:CheckInviteRewardReceived(questId)
    return self._Model:CheckInviteRewardReceived(questId)
end

function XBigWorldQuestAgency:CheckAllInviteFinish()
    local inviteIds = self:GetInviteIds()
    if XTool.IsTableEmpty(inviteIds) then
        return true
    end
    for _, inviteId in ipairs(inviteIds) do
        if not self:CheckInviteFinish(inviteId) then
            return false
        end
    end
    return true
end

function XBigWorldQuestAgency:GetAllInviteProgress()
    local inviteIds = self:GetInviteIds()
    if XTool.IsTableEmpty(inviteIds) then
        return 0, 0
    end
    local finish, sum = 0, 0
    for _, inviteId in ipairs(inviteIds) do
        local resFinish, resSum = self:GetInviteProgress(inviteId)
        finish = finish + resFinish
        sum = sum + resSum
    end
    return finish, sum
end

function XBigWorldQuestAgency:GetInviteProgress(inviteId)
    local finish, sum = 0, 0
    local resultIds = self:GetInviteQuestResultIds(inviteId)
    if not XTool.IsTableEmpty(resultIds) then
        for _, resultId in ipairs(resultIds) do
            if self:CheckInviteResultFinish(resultId) then
                finish = finish + 1
            end
            sum = sum + 1
        end
    end
    return finish, sum
end

function XBigWorldQuestAgency:IsUnderTakenInviteQuest()
    return self._Model:IsUnderTakenInviteQuest()
end

function XBigWorldQuestAgency:IsInviteQuest(questId)
    return self:GetQuestCategory(questId) == self.QuestCategory.InviteQuest
end

function XBigWorldQuestAgency:IsInvitePopped(questId)
    return self._RecordInvitePopup and self._RecordInvitePopup[questId] ~= nil
end

function XBigWorldQuestAgency:SetInvitePopup(questId)
    if not self._RecordInvitePopup then
        self._RecordInvitePopup = {}
    end
    self._RecordInvitePopup[questId] = true
end

