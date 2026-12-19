
local XRedPointConditionTaskLimited = {}
local Events = nil
function XRedPointConditionTaskLimited.GetSubEvents()
    Events = Events or {
        XRedPointEventElement.New(XEventId.EVENT_TASK_SYNC),
    }
    return Events
end

---@param taskGroupId number|string
---@return boolean
function XRedPointConditionTaskLimited.CheckTaskGroupCanReceive(taskGroupId)
    local groupId = tonumber(taskGroupId)
    if not XTool.IsNumberValid(groupId) then
        return false
    end
    return XDataCenter.TaskManager.CheckLimitTaskList(groupId)
end

---支持单任务组 Id，也兼容旧的多个任务组 Id 列表
---@param limitedId number|string|table
function XRedPointConditionTaskLimited.Check(limitedId)
    if not limitedId then
        return false
    end
    if type(limitedId) ~= "table" then
        return XRedPointConditionTaskLimited.CheckTaskGroupCanReceive(limitedId)
    end
    for _, taskGroupId in pairs(limitedId) do
        if XRedPointConditionTaskLimited.CheckTaskGroupCanReceive(taskGroupId) then
            return true
        end
    end
    return false
end



return XRedPointConditionTaskLimited
