---@type XBigWorldQuestAgency
local XBigWorldQuestAgency = XClassPartial("XBigWorldQuestAgency")

function XBigWorldQuestAgency:RequestEnvironmentQuestGroupChange(levelId, groupId, callback)
    if not XTool.IsNumberValid(levelId) or not XTool.IsNumberValid(groupId) then
        return
    end

    XNetwork.Call("DlcEnvironmentQuestGroupChangeRequest", {
        LevelId = levelId,
        QuestGroupId = groupId,
    }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end

        self._Model:UpdateEnvironmentOnDuty(res.EnvironmentQuestData)
        if callback then
            callback()
        end
    end)
end

function XBigWorldQuestAgency:UpdateEnvironmentOnDuty(data)
    self._Model:UpdateEnvironmentOnDuty(data)
end

function XBigWorldQuestAgency:CheckAllEnvironmentFinish()
    local environmentIds = self:GetEnvironmentIds()
    if XTool.IsTableEmpty(environmentIds) then
        return true
    end
    for _, environmentId in ipairs(environmentIds) do
        if not self:CheckEnvironmentFinish(environmentId) then
            return false
        end
    end
    return true
end

--- 获取环境任务的有效QuestId，未配置时报错并返回0
---@private
function XBigWorldQuestAgency:GetValidEnvironmentQuestId(id)
    local questId = self:GetEnvironmentalQuestId(id)
    if not questId or questId <= 0 then
        XLog.Error("DlcEnvironmentQuest.tab 未配置有效QuestId, Id = " .. id)
        return 0
    end
    return questId
end

function XBigWorldQuestAgency:CheckEnvironmentFinish(id)
    local objectiveIds = self:GetEnvironmentQuestObjectiveIds(id)
    if XTool.IsTableEmpty(objectiveIds) then
        return true
    end
    local questId = self:GetValidEnvironmentQuestId(id)
    if questId <= 0 then
        return false
    end
    for _, objectiveId in ipairs(objectiveIds) do
        local ids = string.ToIntArray(objectiveId)
        if #ids > 0 then
            local isFinish = false
            if #ids == 1 then
                local state = self:GetBTNodeState(self.BTreeClassification.Quest, questId, ids[1])
                isFinish = state == self.BTNodeState.FinishedSuccess or state == self.BTNodeState.FinishedFailure
            else
                local states = self:GetBTNodesState(self.BTreeClassification.Quest, questId, ids)
                for _, state in pairs(states) do
                    if state == self.BTNodeState.FinishedSuccess or state == self.BTNodeState.FinishedFailure then
                        isFinish = true
                        break
                    end
                end
            end
            if not isFinish then
                return false
            end
        end
    end
    return true
end

function XBigWorldQuestAgency:CheckEnvironmentGroupFinish(groupId)
    local environmentIds = self:GetEnvironmentIds()

    if XTool.IsTableEmpty(environmentIds) then
        return true
    end

    for _, environmentId in ipairs(environmentIds) do
        local environmentGroupId = self:GetEnvironmentQuestGroupId(environmentId)

        if environmentGroupId == groupId then
            if not self:CheckEnvironmentFinish(environmentId) then
                return false
            end
        end
    end

    return true
end

function XBigWorldQuestAgency:GetAllEnvironmentProgress()
    local environmentIds = self:GetEnvironmentIds()
    if XTool.IsTableEmpty(environmentIds) then
        return 0, 0
    end
    local finish, sum = 0, 0
    for _, id in ipairs(environmentIds) do
        local resFinish, resSum = self:GetEnvironmentProgress(id)
        finish = finish + resFinish
        sum = sum + resSum
    end
    return finish, sum
end

function XBigWorldQuestAgency:GetEnvironmentProgress(id)
    local finish, sum = 0, 0
    local objectiveIds = self:GetEnvironmentQuestObjectiveIds(id)
    local questId = self:GetValidEnvironmentQuestId(id)
    if questId <= 0 then
        return finish, sum
    end
    if not XTool.IsTableEmpty(objectiveIds) then
        for _, objectiveId in ipairs(objectiveIds) do
            local ids = string.ToIntArray(objectiveId)
            if #ids > 0 then
                local isFinish = false
                if #ids == 1 then
                    local state = self:GetBTNodeState(self.BTreeClassification.Quest, questId, ids[1])
                    isFinish = state == self.BTNodeState.FinishedSuccess or state == self.BTNodeState.FinishedFailure
                else
                    local states = self:GetBTNodesState(self.BTreeClassification.Quest, questId, ids)
                    for _, state in pairs(states) do
                        if state == self.BTNodeState.FinishedSuccess or state == self.BTNodeState.FinishedFailure then
                            isFinish = true
                            break
                        end
                    end
                end
                if isFinish then
                    finish = finish + 1
                end
                sum = sum + 1
            end
        end
    end
    return finish, sum
end

function XBigWorldQuestAgency:OpenEnvironmentPopupView(id)
    XMVCA.XBigWorldUI:Open("UiBigWorldPopupEnvironmentalStory", id)
end

---@return XTableDlcEnvironmentQuestLevel[]
function XBigWorldQuestAgency:GetEnvironmentQuestGroupLevelConfigs()
    local levelConfigs = self:GetAllEnvironmentQuestGroupLevelConfigs()
    local result = {}

    for _, config in pairs(levelConfigs) do
        local conditionId = config.ConditionId

        if not XTool.IsNumberValid(conditionId) or XMVCA.XBigWorldService:CheckCondition(conditionId) then
            table.insert(result, config)
        end
    end

    return result
end

function XBigWorldQuestAgency:GetRecordEnvironmentalGroup(levelId)
    return self._Model:GetRecordEnvironmentalGroup(levelId)
end

function XBigWorldQuestAgency:SetRecordEnvironmentalGroup(levelId)
    return self._Model:SetRecordEnvironmentalGroup(levelId)
end

function XBigWorldQuestAgency:SaveEnvironmentalGroupNews(levelId)
    return self._Model:SaveEnvironmentalGroupNews(levelId)
end

function XBigWorldQuestAgency:GetEnvironmentQuestGroupOnDuty(levelId)
    return self._Model:GetEnvironmentOnDuty(levelId)
end