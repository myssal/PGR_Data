---@class XBigWorldQuestControl : XControl
---@field private _Model XBigWorldQuestModel
local XBigWorldQuestControl = XClass(XControl, "XBigWorldQuestControl")

function XBigWorldQuestControl:OnInit()
end

function XBigWorldQuestControl:AddAgencyEvent()
end

function XBigWorldQuestControl:RemoveAgencyEvent()
end

function XBigWorldQuestControl:OnRelease()
end

function XBigWorldQuestControl:GetQuestTypeColorStr(typeId)
    if typeId <= 0 then
        return ""
    end
    local template = XMVCA.XBigWorldQuest:GetQuestTypeTemplate(typeId)
    return template and template.Color or ""
end

function XBigWorldQuestControl:GetQuestTypeIcon(typeId)
    if typeId <= 0 then
        return ""
    end
    local template = XMVCA.XBigWorldQuest:GetQuestTypeTemplate(typeId)
    return template and template.Icon or ""
end

function XBigWorldQuestControl:GetQuestTypeBriefIcon(typeId)
    if typeId <= 0 then
        return ""
    end
    local template = XMVCA.XBigWorldQuest:GetQuestTypeTemplate(typeId)
    return template and template.BriefIcon or ""
end

function XBigWorldQuestControl:GetQuestTypeName(typeId)
    if typeId <= 0 then
        return ""
    end
    local template = XMVCA.XBigWorldQuest:GetQuestTypeTemplate(typeId)
    return template and template.Name or ""
end

function XBigWorldQuestControl:GetQuestTypeBigIcon(typeId)
    if typeId <= 0 then
        return ""
    end
    local template = XMVCA.XBigWorldQuest:GetQuestTypeTemplate(typeId)
    return template and template.BigIcon or ""
end

function XBigWorldQuestControl:GetQuestIdsByGroupId(groupId, questIds)
    questIds = questIds or XMVCA.XBigWorldQuest:GetDisplayQuestIds()
    if XTool.IsTableEmpty(questIds) then
        return table.empty
    end

    local list
    for _, questId in pairs(questIds) do
        local gId = XMVCA.XBigWorldQuest:GetGroupIdByQuestId(questId, true)
        if gId > 0 and gId == groupId then
            if not list then
                list = {}
            end
            list[#list + 1] = questId
        end
    end
    if not list then
        return table.empty
    end
    return list
end

function XBigWorldQuestControl:RequestAcceptInviteQuest(questId, func)
    XNetwork.Call("DlcInviteQuestAcceptRequest", { QuestId = questId }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        if func then
            func()
        end
    end)
end

function XBigWorldQuestControl:RequestReceiveInviteReward(questId, func)
    if not questId or questId <= 0 then
        XLog.Error("XBigWorldQuestControl:RequestReceiveInviteReward questId is nil or 0, questId = ", questId)
        return
    end
    local isReceived = XMVCA.XBigWorldQuest:CheckInviteRewardReceived(questId)
    if isReceived then
        XLog.Error("XBigWorldQuestControl:RequestReceiveInviteReward reward is received, questId = ", questId)
        return
    end
    local results = XMVCA.XBigWorldQuest:GetInviteQuestResultIds(questId)
    local count = results and #results or 0

    XNetwork.Call("DlcInviteQuestResultNumRewardRequest", { QuestId = questId }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        self._Model:ReceiveInviteReward(questId, count)
        XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_QUEST_RED_POINT_REFRESH)
        if func then
            func()
        end
    end)
end

return XBigWorldQuestControl