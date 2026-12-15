local XBountyChallengeEnum = require("XModule/XBountyChallenge/XBountyChallengeEnum")
local XFubenActivityAgency = require("XModule/XBase/XFubenActivityAgency")

---@class XBountyChallengeAgency : XFubenActivityAgency
---@field private _Model XBountyChallengeModel
local XBountyChallengeAgency = XClass(XFubenActivityAgency, "XBountyChallengeAgency", true)
-- 配置查询部分类
XClassPartialRequire("XModule/XBountyChallenge/XBountyChallengeAgencyConfig", "XBountyChallengeAgency")

function XBountyChallengeAgency:OnInit()
    self:InitConfig()
    self:RegisterActivityAgency()
    self:RegisterFuben(XEnumConst.FuBen.StageType.BountyChallenge)
end

function XBountyChallengeAgency:InitRpc()
    --实现服务器事件注册
    XRpc.NotifyBountyChallengeData = Handler(self, self.NotifyBountyChallengeData)
    XRpc.NotifyBountyChallengeMonsterDifficultyState = Handler(self, self.NotifyBountyChallengeMonsterDifficultyState)
end

function XBountyChallengeAgency:InitEvent()
    --实现跨Agency事件注册
    --self:AddAgencyEvent()
end

function XBountyChallengeAgency:ExCheckInTime()
    local config = self:ExGetConfig()
    if not config then
        return false
    end
    if config.TimeId then
        if XFunctionManager.CheckInTimeByTimeId(config.TimeId) then
            return true
        end
    end
    
    local activityConfig = self:GetActivityConfig()
    if not activityConfig then
        return false
    end
    local isInTime = XFunctionManager.CheckInTimeByTimeId(activityConfig.TimeId)
    return isInTime
end

function XBountyChallengeAgency:ExOnSkip()
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.BountyChallenge) then
        return false
    end

    if not self:ExCheckInTime() then
        XUiManager.TipText("ActivityBranchNotOpen")
        return false
    end
    local functionOpen = XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.BountyChallenge)
    if not functionOpen then
        return false
    end
    XLuaUiManager.Open("UiBountyChallengeMain")
    return true
end

function XBountyChallengeAgency:NotifyBountyChallengeData(data)
    self._Model:SetActivityData(data)
end

function XBountyChallengeAgency:NotifyBountyChallengeMonsterDifficultyState(data)
    self._Model:SetServerData(data)
end

function XBountyChallengeAgency:ExCheckIsShowRedPoint()
    return self:IsRed()
end

function XBountyChallengeAgency:IsRed()
    local activityConfig = self:GetActivityConfig()
    if not activityConfig then
        return false
    end
    local isInTime = XFunctionManager.CheckInTimeByTimeId(activityConfig.TimeId)
    if not isInTime then
        return false
    end
    
    --1、有可领取奖励时
    --玩法主界面对应怪物入口显示蓝点
    --活动界面玩法入口显示蓝点
    if self:CheckTaskRedPoint() then
        return true
    end

    --新boss关卡开启时，玩法界面boss入口、玩法入口显示蓝点，点击boss入口后消除蓝点
    for bossId, _ in pairs(self:GetBossConfigs()) do
        if self:IsBossNewRed(bossId) then
            return true
        end
    end

    return false
end

---可见（未隐藏难度）任务组下的任务 Id 列表：隐藏难度的任务组不参与蓝点
---@return number[]
function XBountyChallengeAgency:GetVisibleTaskIds()
    local visibleTaskGroups = self:GetVisibleTaskGroupIds()
    local taskIds = {}
    for _, config in pairs(self:GetTaskConfigs()) do
        if visibleTaskGroups[config.TaskGroupId] then
            taskIds[#taskIds + 1] = config.TaskId
        end
    end
    return taskIds
end

---赏金任务可领奖蓝点（活动中心「任务」按钮；不含新 boss 关卡那一路）
---@return boolean
function XBountyChallengeAgency:CheckTaskRedPoint()
    local activityConfig = self:GetActivityConfig()
    if not activityConfig then
        return false
    end
    if not XFunctionManager.CheckInTimeByTimeId(activityConfig.TimeId) then
        return false
    end
    return XDataCenter.TaskManager.CheckAnyTaskAchievedByTaskIdList(self:GetVisibleTaskIds())
end

---可见任务的领取进度：done=已完成（已达成/已领取），received=已领取（全部领取才进完成态），total=可见任务总数
---@return number done
---@return number total
---@return number received
function XBountyChallengeAgency:GetVisibleTaskProgress()
    local TaskState = XDataCenter.TaskManager.TaskState
    local taskIds = self:GetVisibleTaskIds()
    local done, received = 0, 0
    for i = 1, #taskIds do
        local taskData = XDataCenter.TaskManager.GetTaskDataById(taskIds[i])
        local state = taskData and taskData.State
        if state == TaskState.Achieved or state == TaskState.Finish then
            done = done + 1
        end
        if state == TaskState.Finish then
            received = received + 1
        end
    end
    return done, #taskIds, received
end

--新boss关卡开启，能挑战，但是还没打过
function XBountyChallengeAgency:IsBossNewRed(bossId)
    local isBossOpen = self:IsBossOpen(bossId)
    if isBossOpen then
        return not self._Model:GetBossNewRed(bossId)
    end
    return false
end

function XBountyChallengeAgency:IsBossRed(bossId)
    --按可见难度遍历，不能按 1..99 递推（档位值有缺口）
    local difficulties = self:GetVisibleDifficultyConfigs(bossId)
    for i = 1, #difficulties do
        local tasks = self:GetTaskList(difficulties[i].TaskGroupId)
        for j = 1, #tasks do
            if XDataCenter.TaskManager.CheckTaskAchieved(tasks[j]) then
                return true
            end
        end
    end
    return false
end

--region 难度状态（配置 + 服务端通关数据）

function XBountyChallengeAgency:GetBossDifficultyState(bossId, difficultyLevel)
    local passedDifficulties = self._Model:GetPassedDifficulties(bossId)
    if passedDifficulties then
        --出现在 passed 里就是已通关
        for _, v in pairs(passedDifficulties) do
            if v == difficultyLevel then
                return XBountyChallengeEnum.DifficultyState.Passed
            end
        end
        --前置是配置里比它小的那一档，不是 difficultyLevel - 1
        local preLevel = self:GetPreDifficultyLevel(bossId, difficultyLevel)
        if preLevel then
            for _, v in pairs(passedDifficulties) do
                if v == preLevel then
                    return XBountyChallengeEnum.DifficultyState.Unlocked
                end
            end
        end
    end

    --服务端默认空数据，通关后才写入；最低档无条件解锁，否则 boss 最低档高于
    --初始解锁阈值时会一档都点不了
    local isEntryDifficulty = self:GetDifficultyConfigByBossAndLevel(bossId, difficultyLevel) ~= nil
            and self:GetPreDifficultyLevel(bossId, difficultyLevel) == nil
    if difficultyLevel <= self:GetDefaultOpenStage() or isEntryDifficulty then
        return XBountyChallengeEnum.DifficultyState.Unlocked
    end

    return XBountyChallengeEnum.DifficultyState.Locked
end

function XBountyChallengeAgency:IsBossDifficultyPassed(bossId, difficultyLevel)
    if not self._Model:GetPassedDifficulties(bossId) then
        return false
    end
    return self:GetBossDifficultyState(bossId, difficultyLevel) == XBountyChallengeEnum.DifficultyState.Passed
end

---隐藏难度在前置档位通关前不出现在页签/任务列表/进度统计里
function XBountyChallengeAgency:IsDifficultyVisible(bossId, difficultyLevel)
    if not self:IsHideDifficulty(bossId, difficultyLevel) then
        return true
    end
    return self:GetBossDifficultyState(bossId, difficultyLevel) ~= XBountyChallengeEnum.DifficultyState.Locked
end

---@return XTable.XTableBountyChallengeDifficultyGroup[]
function XBountyChallengeAgency:GetVisibleDifficultyConfigs(bossId)
    local difficulties = self:GetAllDifficultyConfigs(bossId)
    local visible = {}
    for i = 1, #difficulties do
        local difficulty = difficulties[i]
        if self:IsDifficultyVisible(bossId, difficulty.Difficulty) then
            visible[#visible + 1] = difficulty
        end
    end
    return visible
end

---当前可见难度对应的 TaskGroupId 集合，用于把隐藏难度的任务排除在列表与红点之外
---@return table<number, boolean>
function XBountyChallengeAgency:GetVisibleTaskGroupIds()
    local result = {}
    for bossId in pairs(self:GetBossConfigs()) do
        local difficulties = self:GetAllDifficultyConfigs(bossId)
        for i = 1, #difficulties do
            local difficulty = difficulties[i]
            -- TaskGroupId 为 nil 时不进集合，防 nil key
            if difficulty.TaskGroupId and self:IsDifficultyVisible(bossId, difficulty.Difficulty) then
                result[difficulty.TaskGroupId] = true
            end
        end
    end
    return result
end

---@return number[] 该 boss 当前可见难度下的全部任务 id
function XBountyChallengeAgency:GetBossAllTask(bossId)
    local tasks = {}
    local difficulties = self:GetVisibleDifficultyConfigs(bossId)
    for i = 1, #difficulties do
        local taskList = self:GetTaskList(difficulties[i].TaskGroupId)
        for j = 1, #taskList do
            tasks[#tasks + 1] = taskList[j]
        end
    end
    return tasks
end

---@return number 已通关的最高档位，没通过返 0
function XBountyChallengeAgency:GetBossPassedDifficulty(bossId)
    if not self._Model:GetPassedDifficulties(bossId) then
        return 0
    end
    local difficulties = self:GetAllDifficultyConfigs(bossId)
    for i = 1, #difficulties do
        local level = difficulties[i].Difficulty
        if self:GetBossDifficultyState(bossId, level) == XBountyChallengeEnum.DifficultyState.Passed then
            return level
        end
    end
    return 0
end

--endregion

function XBountyChallengeAgency:BountyChallengeSelectDifficultyMonsterRequest(bossId, difficultyLevel, callback)
    XNetwork.Call("BountyChallengeSelectDifficultyMonsterRequest", {
        MonsterId = bossId,
        Difficulty = difficultyLevel,
    }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        if callback then
            callback()
        end
    end)
end

function XBountyChallengeAgency:HasCharactersLimit()
    local bossId, difficulty = self._Model:GetCurrentBossIdAndDifficulty()
    local characterList = self:GetSelectableCharacterIds(bossId, difficulty)
    if not characterList then
        return false
    end
    if #characterList > 0 then
        return true
    end
    return false
end

function XBountyChallengeAgency:HasRobotsLimit()
    local bossId, difficulty = self._Model:GetCurrentBossIdAndDifficulty()
    local characterList, isRobot = self:GetSelectableCharacterIds(bossId, difficulty)
    if not characterList then
        return false
    end
    if #characterList > 0 then
        return isRobot
    end
    return false
end


-- 返回false代表可使用全部,返回table代表可试用的角色
function XBountyChallengeAgency:GetCharactersTrial(bossId, level)
    --3、试玩角色规则
    --
    --（1）不同难度需支持配置对应的试玩角色组
    --①难度表增加试玩角色组字段，配置 对应的试玩角色组id
    --
    --（1）增加试玩角色表配置
    --②增加试玩角色表，配置“试玩角色组”对应的“试玩角色id”
    --试玩角色id需支持数组配置多个id
    local boss = self:GetBossConfig(bossId)
    if not boss then
        return false
    end
    local difficultyGroupId = boss.DifficultyGroupId
    local config = self:GetDifficultyConfig(difficultyGroupId, level)
    if not config then
        return false
    end

    local characterGroupId = config.TrialCharacterGroupId
    if characterGroupId == 0 then
        return false
    end

    local characterGroupConfig = self:GetCharacterGroupTrial(characterGroupId)
    return characterGroupConfig.RobotIdList
end

function XBountyChallengeAgency:GetCharacters()
    local bossId, difficulty = self._Model:GetCurrentBossIdAndDifficulty()
    local characters = self:GetSelectableCharacterIds(bossId, difficulty)
    local characterList = {}
    if not characters or #characters == 0 then
        characterList = XMVCA.XCharacter:GetOwnCharacterList()
    else
        for _, characterId in pairs(characters) do
            local character = XMVCA.XCharacter:GetCharacter(characterId)
            if character then
                characterList[#characterList + 1] = character
            end
        end
    end

    local trialCharacterList = self:GetCharactersTrial(bossId, difficulty)
    if trialCharacterList then
        for _, robotId in pairs(trialCharacterList) do
            local XRobot = require("XEntity/XRobot/XRobot")
            local robot = XRobot.New(robotId)
            characterList[#characterList + 1] = robot
        end
    end

    return characterList
end

function XBountyChallengeAgency:GetCharacterIds()
    local bossId, difficulty = self._Model:GetCurrentBossIdAndDifficulty()
    local characters = self:GetSelectableCharacterIds(bossId, difficulty)
    
    return characters
end

function XBountyChallengeAgency:GetCharacterCanSelectAmount()
    local bossId, difficulty = self._Model:GetCurrentBossIdAndDifficulty()
    local difficultyConfig = self:GetDifficultyConfigByBossAndLevel(bossId, difficulty)
    if not difficultyConfig then
        return 3
    end
    return difficultyConfig.CharacterMaximumNum
end

-- 因为“自动选择下一关，和手动领取奖励”有冲突，所以去掉自动选择下一关
--function XBountyChallengeAgency:ShowReward(winData)
--    local bossId, level = self._Model:GetCurrentBossIdAndDifficulty()
--    if bossId and level then
--        local nextLevel = level + 1
--        local config = self._Model:GetDifficultyConfig(bossId, nextLevel)
--        if config and self._Model:GetBossDifficultyState(bossId, nextLevel) == XBountyChallengeEnum.DifficultyState.Passed then
--            XSaveTool.SaveData("BountyChallengeLevel" .. XPlayer.Id .. bossId, nextLevel)
--        end
--    end
--en

function XBountyChallengeAgency:GetCurrentBossIdAndDifficulty()
    return self._Model:GetCurrentBossIdAndDifficulty()
end

function XBountyChallengeAgency:PreFight(stage, teamId, isAssist, challengeCount, challengeId)
    local xteam = XDataCenter.TeamManager.GetXTeam(teamId) or XDataCenter.TeamManager.GetTempTeam(teamId)
    local preFight = {}
    preFight.CardIds = {}
    preFight.StageId = stage.StageId
    preFight.CaptainPos = xteam.CaptainPos
    preFight.FirstFightPos = xteam.FirstFightPos
    preFight.RobotIds = {}
    for _, v in pairs(xteam.EntitiyIds or {}) do
        if not XRobotManager.CheckIsRobotId(v) then
            table.insert(preFight.CardIds, v)
            table.insert(preFight.RobotIds, 0)
        else
            table.insert(preFight.CardIds, 0)
            table.insert(preFight.RobotIds, v)
        end
    end
    if xteam and xteam.GetCurGeneralSkill then
        preFight.GeneralSkill = xteam:GetCurGeneralSkill()
    end
    if xteam then
        if xteam.GetEnterCgIndex then
            preFight.EnterCgIndex = xteam:GetEnterCgIndex()
        end
        if xteam.GetSettleCgIndex then
            preFight.SettleCgIndex = xteam:GetSettleCgIndex()
        end
    end
    return preFight
end

return XBountyChallengeAgency