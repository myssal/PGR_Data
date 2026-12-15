---Control 部分类：Control 独占配置的注册点 + 其余配置的转发层
---Agency 需要的表在 XBountyChallengeAgencyConfig 注册（生命期全局，随模块释放）；
---只被 UI 用的表在此注册（Control scope，随界面释放），不占 Agency 常驻内存。
---@type XBountyChallengeControl
local XBountyChallengeControl = XClassPartial("XBountyChallengeControl")

local TableKey = {
    BountyChallengeStage = { DirPath = XConfigUtil.DirectoryType.Share, Identifier = "Id" },
}

function XBountyChallengeControl:InitConfig()
    self:InitConfigByTabKey("Fuben/BountyChallenge", TableKey)
end

--region 单条查询（转发 Agency）

---@return XTable.XTableBountyChallengeActivity
function XBountyChallengeControl:GetActivityConfig()
    return self:GetAgency():GetActivityConfig()
end

---@return XTable.XTableBountyChallengeMonster
function XBountyChallengeControl:GetBossConfig(bossId)
    return self:GetAgency():GetBossConfig(bossId)
end

---@return XTable.XTableBountyChallengeCharacterGroup
function XBountyChallengeControl:GetCharacterGroup(characterGroupId)
    return self:GetAgency():GetCharacterGroup(characterGroupId)
end

---@return XTable.XTableBountyChallengeTrialCharacterGroup
function XBountyChallengeControl:GetCharacterGroupTrial(characterGroupId)
    return self:GetAgency():GetCharacterGroupTrial(characterGroupId)
end

---@return XTable.XTableBountyChallengeStage
function XBountyChallengeControl:GetStageDescConfig(stageDescId)
    return self:GetConfigByTabKeyAndIdKey(TableKey.BountyChallengeStage, stageDescId, true)
end

--endregion

--region 全表查询（转发 Agency）

function XBountyChallengeControl:GetBossConfigs()
    return self:GetAgency():GetBossConfigs()
end

---@return XTable.XTableBountyChallengeMonster[]
function XBountyChallengeControl:GetAllBossConfigs()
    return self:GetAgency():GetAllBossConfigs()
end

function XBountyChallengeControl:GetTaskConfigs()
    return self:GetAgency():GetTaskConfigs()
end

--endregion

--region 难度配置（转发 Agency）

---@return XTable.XTableBountyChallengeDifficultyGroup
function XBountyChallengeControl:GetDifficultyConfig(difficultyGroupId, level)
    return self:GetAgency():GetDifficultyConfig(difficultyGroupId, level)
end

---@return XTable.XTableBountyChallengeDifficultyGroup[]
function XBountyChallengeControl:GetSortedDifficultyConfigs(difficultyGroupId)
    return self:GetAgency():GetSortedDifficultyConfigs(difficultyGroupId)
end

---@return XTable.XTableBountyChallengeDifficultyGroup[]
function XBountyChallengeControl:GetAllDifficultyConfigs(bossId)
    return self:GetAgency():GetAllDifficultyConfigs(bossId)
end

function XBountyChallengeControl:GetDifficultyConfigByBossAndLevel(bossId, level)
    return self:GetAgency():GetDifficultyConfigByBossAndLevel(bossId, level)
end

function XBountyChallengeControl:GetPreDifficultyLevel(bossId, level)
    return self:GetAgency():GetPreDifficultyLevel(bossId, level)
end

---@return number|nil
function XBountyChallengeControl:GetHideDifficultyLevel(bossId)
    return self:GetAgency():GetHideDifficultyLevel(bossId)
end

function XBountyChallengeControl:IsHideDifficulty(bossId, difficultyLevel)
    return self:GetAgency():IsHideDifficulty(bossId, difficultyLevel)
end

---@return number 配置里的最大档位（含未解锁的隐藏难度）
function XBountyChallengeControl:GetBossMaxDifficultyLevel(bossId)
    return self:GetAgency():GetBossMaxDifficultyLevel(bossId)
end

--endregion

--region 角色与任务（转发 Agency）

function XBountyChallengeControl:GetSelectableCharacterIds(bossId, level)
    return self:GetAgency():GetSelectableCharacterIds(bossId, level)
end

---@return number[] 任务组下的 TaskId 列表
function XBountyChallengeControl:GetTaskList(taskGroupId)
    return self:GetAgency():GetTaskList(taskGroupId)
end

---@return XTable.XTableBountyChallengeTask[]
function XBountyChallengeControl:GetTaskCfgList(taskGroupId)
    return self:GetAgency():GetTaskCfgList(taskGroupId)
end

--endregion

--region 时间与 KV（转发 Agency）

function XBountyChallengeControl:IsBossOpen(bossId)
    return self:GetAgency():IsBossOpen(bossId)
end

---@return number 玩家初始解锁的难度档位
function XBountyChallengeControl:GetDefaultOpenStage()
    return self:GetAgency():GetDefaultOpenStage()
end

---@return string
function XBountyChallengeControl:GetConfigStr(key, index, noTips)
    return self:GetAgency():GetConfigStr(key, index, noTips)
end

---@return number
function XBountyChallengeControl:GetConfigNum(key, index, noTips)
    return self:GetAgency():GetConfigNum(key, index, noTips)
end

--endregion

return XBountyChallengeControl
