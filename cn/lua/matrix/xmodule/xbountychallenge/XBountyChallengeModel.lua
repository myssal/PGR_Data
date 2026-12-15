---@class XBountyChallengeModel : XModel
local XBountyChallengeModel = XClass(XModel, "XBountyChallengeModel")

function XBountyChallengeModel:OnInit()
    self._ActivityId = 0
    self._ServerData = false

    self._CurrentBossId = false
    self._CurrentDifficulty = false

    self._TaskState = false

    ---@type table<number, number> 隐藏难度最快通关时间（秒），按 bossId 存
    self._HideBestTime = {}
end

function XBountyChallengeModel:ClearPrivate()
end

function XBountyChallengeModel:ResetAll()
    self._ActivityId = 0
    self._ServerData = false
    self._TaskState = false
    self._HideBestTime = {}
end

function XBountyChallengeModel:SetActivityData(data)
    self._ActivityId = data.ActivityId
end

---@return number
function XBountyChallengeModel:GetActivityId()
    return self._ActivityId
end

function XBountyChallengeModel:SetServerData(data)
    if self._ServerData then
        -- 已有就更新
        local stateDict1 = self._ServerData.MonsterDifficultyState
        local stateDict2 = data.MonsterDifficultyState
        for k, v in pairs(stateDict2) do
            stateDict1[k] = v
        end
    else
        -- 没有就全覆盖
        self._ServerData = data
    end

    --同步服务端下推的最快通关时间
    local stateDict = data.MonsterDifficultyState
    if stateDict then
        for bossId, info in pairs(stateDict) do
            if info.BestTimeCost and info.BestTimeCost > 0 then
                self:SetHideBestTime(bossId, info.BestTimeCost)
            end
        end
    end
end

---该 boss 已通关的难度列表。没有服务端数据返回 nil，区别于"有数据但一个没通"的空表。
---@return number[]|nil
function XBountyChallengeModel:GetPassedDifficulties(bossId)
    if not self._ServerData then
        return nil
    end
    local stateDict = self._ServerData.MonsterDifficultyState
    local monsterDifficultyInfo = stateDict and stateDict[bossId]
    return monsterDifficultyInfo and monsterDifficultyInfo.PassedDifficulties
end

---隐藏难度最快通关时间（秒）。无记录返回 0。
---@return number
function XBountyChallengeModel:GetHideBestTime(bossId)
    return self._HideBestTime[bossId] or 0
end

---只保留更快的一条
function XBountyChallengeModel:SetHideBestTime(bossId, seconds)
    if not bossId or not seconds or seconds <= 0 then
        return
    end
    local best = self._HideBestTime[bossId]
    if not best or seconds < best then
        self._HideBestTime[bossId] = seconds
    end
end

function XBountyChallengeModel:SetCurrentBossIdAndDifficulty(bossId, difficulty)
    self._CurrentBossId = bossId
    self._CurrentDifficulty = difficulty
end

function XBountyChallengeModel:GetCurrentBossIdAndDifficulty()
    return self._CurrentBossId, self._CurrentDifficulty
end

function XBountyChallengeModel:SetTaskState(taskId, taskState)
    self._TaskState = self._TaskState or {}
    self._TaskState[taskId] = taskState
end

function XBountyChallengeModel:GetTaskState(taskId)
    if not self._TaskState then
        return nil
    end
    return self._TaskState[taskId]
end

local BOSS_NEW_RED_KEY = "BossNewRed_"
local HIDE_TIP_KEY = "HideUnlockTip_"

function XBountyChallengeModel:GetBossNewRed(bossId)
    return self._SaveUtil:GetData(BOSS_NEW_RED_KEY .. bossId) == true
end

function XBountyChallengeModel:SetBossNewRed(bossId, value)
    self._SaveUtil:SaveData(BOSS_NEW_RED_KEY .. bossId, value == true)
end

---隐藏难度解锁弹窗是否已对该 boss 弹过
function XBountyChallengeModel:IsHideUnlockTipShown(bossId)
    return self._SaveUtil:GetData(HIDE_TIP_KEY .. bossId) == true
end

function XBountyChallengeModel:SetHideUnlockTipShown(bossId)
    self._SaveUtil:SaveData(HIDE_TIP_KEY .. bossId, true)
end

return XBountyChallengeModel
