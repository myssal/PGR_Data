---@class XPreHeatingTaskAgency : XAgency
local XPreHeatingTaskAgency = XClass(XAgency, "XPreHeatingTaskAgency")


local STAGE_PROGRESS_TEXT = "ActivityCenterPreHeatingStageProgress"
local SCORE_PROGRESS_TEXT = "ActivityCenterPreHeatingScoreProgress"
local VIEWED_PROGRESS_TEXT = "ActivityCenterPreHeatingViewedProgress"

local gameType = XEnumConst.PreHeatingTask.GameType
local PRE_HEATING_PROGRESS_GETTERS = {
    [gameType.Puzzle] = "GetPuzzlePreHeatingProgress",
    [gameType.MineSweeping] = "GetMineSweepingPreHeatingProgress",
    [gameType.InvertCard] = "GetInvertCardPreHeatingProgress",
    [gameType.ConnectingLine] = "GetConnectingLinePreHeatingProgress",
    [gameType.Nonogram] = "GetNonogramPreHeatingProgress",
    [gameType.LivWarm] = "GetLivWarmPreHeatingProgress",
    [gameType.HitMouse] = "GetHitMousePreHeatingProgress",
    [gameType.DiceGame] = "GetDicePreHeatingProgress",
    [gameType.BodyCombine] = "GetBodyCombinePreHeatingProgress",
    [gameType.Anniversary] = "GetAnniversaryPreHeatingProgress",
}

local TableKey = {
    PreHeatingActivityTask = {
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.Int,
        Identifier = "Id",
    },
}


function XPreHeatingTaskAgency:OnInit()
    self:InitConfigByTabKey("MiniActivity/ActivityPreHeating", TableKey)
end

function XPreHeatingTaskAgency:CountTaskProgress(taskIds)
    local done, total, reddot = 0, 0, false
    local taskManager = XDataCenter.TaskManager
    local taskState = taskManager.TaskState
    for _, taskId in ipairs(taskIds or table.empty) do
        total = total + 1
        local task = taskManager.GetTaskDataById(taskId)
        if task then
            if task.State == taskState.Achieved or task.State == taskState.Finish then
                done = done + 1
            end
            reddot = reddot or task.State == taskState.Achieved
        end
    end
    return done, total, reddot
end

---活动中心使用本表行 Id 查询，不依赖活动中心的子表挂载。
---@param configId number PreHeatingActivityTask.Id
---@return number TaskTimeLimit.Id，未配置返回 0
function XPreHeatingTaskAgency:GetTaskGroupIdByConfigId(configId)
    if not XTool.IsNumberValid(configId) then
        return 0
    end
    local config = self:GetConfigByTabKeyAndIdKey(TableKey.PreHeatingActivityTask, configId, true)
    return config and config.TaskLimitId or 0
end

---独立玩法按类型及自身活动 Id 查询，同一组合必须唯一。
---@param gameType number XEnumConst.PreHeatingTask.GameType
---@param gameActivityId number 对应玩法活动表的 Id
---@return number TaskTimeLimit.Id，未配置或重复配置返回 0
function XPreHeatingTaskAgency:GetActivityTaskGroupId(gameType, gameActivityId)
    if not XTool.IsNumberValid(gameType) or not XTool.IsNumberValid(gameActivityId) then
        return 0
    end
    local matchedConfig
    for _, config in pairs(self:GetAllConfigByTabKey(TableKey.PreHeatingActivityTask)) do
        if config.GameType == gameType and config.GameActivityId == gameActivityId then
            if matchedConfig then
                return 0
            end
            matchedConfig = config
        end
    end
    return matchedConfig and matchedConfig.TaskLimitId or 0
end

---与活动中心任务按钮使用同一口径：达成和已领取都计入完成数，仅达成未领显示红点。
---@param taskGroupId number TaskTimeLimit.Id
---@return number done
---@return number total
---@return boolean reddot
---@return number timeId
function XPreHeatingTaskAgency:GetTaskGroupProgress(taskGroupId)
    if not XTool.IsNumberValid(taskGroupId) then
        return 0, 0, false, 0
    end
    local config = XTaskConfig.GetTimeLimitTaskCfg(taskGroupId)
    if not config then
        return 0, 0, false, 0
    end
    local done, total, reddot = self:CountTaskProgress(config.TaskId)
    local dayDone, dayTotal, dayReddot = self:CountTaskProgress(config.DayTaskId)
    local weekDone, weekTotal, weekReddot = self:CountTaskProgress(config.WeekTaskId)
    return done + dayDone + weekDone, total + dayTotal + weekTotal,
        reddot or dayReddot or weekReddot, config.TimeId or 0
end

---按预热配表的GameType分发，GameActivityId指定具体活动。
---@param configId number PreHeatingActivityTask.Id
---@return string textKey 不支持的玩法返回空字符串
---@return number current
---@return number total
function XPreHeatingTaskAgency:GetPreHeatingProgress(configId)
    local config = self:GetConfigByTabKeyAndIdKey(TableKey.PreHeatingActivityTask, configId, true)
    if not config then
        return "", 0, 0
    end
    return self:GetPreHeatingProgressByGameType(config.GameType, config.GameActivityId)
end

---按玩法类型与活动Id取进度，不读取任务配置。
---@param activityGameType number XEnumConst.PreHeatingTask.GameType
---@param gameActivityId number 对应玩法活动表的Id
---@return string textKey
---@return number current
---@return number total
function XPreHeatingTaskAgency:GetPreHeatingProgressByGameType(activityGameType, gameActivityId)
    if not XTool.IsNumberValid(gameActivityId) then
        return "", 0, 0
    end

    local getterName = PRE_HEATING_PROGRESS_GETTERS[activityGameType]
    if not getterName then
        return "", 0, 0
    end

    return self[getterName](self, gameActivityId)
end

function XPreHeatingTaskAgency:GetPuzzlePreHeatingProgress(gameActivityId)
    local current, total = XDataCenter.FubenActivityPuzzleManager.GetActivityStageProgress(gameActivityId)
    return STAGE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetMineSweepingPreHeatingProgress(gameActivityId)
    local current, total = XDataCenter.MineSweepingManager.GetActivityStageProgress(gameActivityId)
    return STAGE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetInvertCardPreHeatingProgress(gameActivityId)
    local current, total = XDataCenter.InvertCardGameManager.GetActivityStageProgress(gameActivityId)
    return STAGE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetConnectingLinePreHeatingProgress(gameActivityId)
    local current, total = XMVCA.XConnectingLine:GetActivityStageProgress(gameActivityId)
    return STAGE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetNonogramPreHeatingProgress(gameActivityId)
    local current, total = XMVCA.XNonogram:GetActivityStageProgress(gameActivityId)
    return STAGE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetLivWarmPreHeatingProgress(gameActivityId)
    local current, total = XDataCenter.LivWarmActivityManager.GetActivityStageProgress(gameActivityId)
    return STAGE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetHitMousePreHeatingProgress(gameActivityId)
    local current, total = XDataCenter.HitMouseManager.GetActivityScoreProgress(gameActivityId)
    return SCORE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetDicePreHeatingProgress(gameActivityId)
    local current, total = XDataCenter.DiceGameManager.GetActivityScoreProgress(gameActivityId)
    return SCORE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetBodyCombinePreHeatingProgress(gameActivityId)
    local current, total = XDataCenter.BodyCombineGameManager.GetActivityStageProgress(gameActivityId)
    return STAGE_PROGRESS_TEXT, current, total
end

function XPreHeatingTaskAgency:GetAnniversaryPreHeatingProgress(gameActivityId)
    local current, total = XMVCA.XAnniversaryPreHeating:GetActivityReadProgress(gameActivityId)
    return VIEWED_PROGRESS_TEXT, current, total
end

return XPreHeatingTaskAgency
