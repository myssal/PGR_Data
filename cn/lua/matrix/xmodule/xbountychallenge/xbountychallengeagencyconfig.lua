---@type XBountyChallengeAgency
local XBountyChallengeAgency = XClassPartial("XBountyChallengeAgency")

local Share = XConfigUtil.DirectoryType.Share

--默认解锁档位，读不到配置时的兜底
local DEFAULT_OPEN_STAGE = 1

local TableKey = {
    BountyChallengeActivity            = { DirPath = Share, Identifier = "Id" },
    BountyChallengeCharacterGroup      = { DirPath = Share, Identifier = "Id" },
    BountyChallengeDifficultyGroup     = { DirPath = Share, Identifier = "Id" },
    BountyChallengeMonster             = { DirPath = Share, Identifier = "Id" },
    BountyChallengeTask                = { DirPath = Share, Identifier = "Id" },
    BountyChallengeTrialCharacterGroup = { DirPath = Share, Identifier = "Id" },
    --KV 杂项表：结构体名与文件名不一致，必须显式指定
    BountyChallengeConfig              = { DirPath = Share, Identifier = "Key", ReadFunc = XConfigUtil.ReadType.String, TableDefinedName = "XTableBountyChallengeConstVar" },
}

function XBountyChallengeAgency:InitConfig()
    self:InitConfigByTabKey("Fuben/BountyChallenge", TableKey)
    ---@type table<number, table> 按 DifficultyGroupId 缓存的升序难度配置
    self._DifficultyCache = {}
end

--region 单条查询

---@return XTable.XTableBountyChallengeActivity
function XBountyChallengeAgency:GetActivityConfig()
    local activityId = self._Model:GetActivityId()
    if not activityId or activityId == 0 then
        return false
    end
    return self:GetConfigByTabKeyAndIdKey(TableKey.BountyChallengeActivity, activityId, true)
end

---@return XTable.XTableBountyChallengeMonster
function XBountyChallengeAgency:GetBossConfig(bossId)
    return self:GetConfigByTabKeyAndIdKey(TableKey.BountyChallengeMonster, bossId, true)
end

---@return XTable.XTableBountyChallengeCharacterGroup
function XBountyChallengeAgency:GetCharacterGroup(characterGroupId)
    return self:GetConfigByTabKeyAndIdKey(TableKey.BountyChallengeCharacterGroup, characterGroupId, true)
end

---@return XTable.XTableBountyChallengeTrialCharacterGroup
function XBountyChallengeAgency:GetCharacterGroupTrial(characterGroupId)
    return self:GetConfigByTabKeyAndIdKey(TableKey.BountyChallengeTrialCharacterGroup, characterGroupId, true)
end

--endregion

--region 全表查询

function XBountyChallengeAgency:GetBossConfigs()
    return self:GetAllConfigByTabKey(TableKey.BountyChallengeMonster)
end

---@return XTable.XTableBountyChallengeMonster[]
function XBountyChallengeAgency:GetAllBossConfigs()
    return self:GetAllConfigByTabKey(TableKey.BountyChallengeMonster)
end

function XBountyChallengeAgency:GetTaskConfigs()
    return self:GetAllConfigByTabKey(TableKey.BountyChallengeTask)
end

--endregion

--region 难度配置

---@return XTable.XTableBountyChallengeDifficultyGroup
function XBountyChallengeAgency:GetDifficultyConfig(difficultyGroupId, level)
    local difficulties = self:GetSortedDifficultyConfigs(difficultyGroupId)
    for i = 1, #difficulties do
        if difficulties[i].Difficulty == level then
            return difficulties[i]
        end
    end
    return false
end

---某个 boss 组下的全部难度配置，按 Difficulty 升序。配置表运行期不变，结果缓存。
---难度行缺 DifficultyGroupId 时按无配置处理，不写缓存防 nil key。
---@return XTable.XTableBountyChallengeDifficultyGroup[]
function XBountyChallengeAgency:GetSortedDifficultyConfigs(difficultyGroupId)
    if not difficultyGroupId then
        return table.empty
    end
    local cached = self._DifficultyCache[difficultyGroupId]
    if cached then
        return cached
    end
    local configs = self:GetAllConfigByTabKey(TableKey.BountyChallengeDifficultyGroup)
    local result = {}
    if configs then
        for _, config in pairs(configs) do
            if config.DifficultyGroupId == difficultyGroupId then
                result[#result + 1] = config
            end
        end
    end
    table.sort(result, function(a, b)
        return a.Difficulty < b.Difficulty
    end)
    self._DifficultyCache[difficultyGroupId] = result
    return result
end

---@return XTable.XTableBountyChallengeDifficultyGroup[]
function XBountyChallengeAgency:GetAllDifficultyConfigs(bossId)
    local boss = self:GetBossConfig(bossId)
    if not boss then
        return table.empty
    end
    return self:GetSortedDifficultyConfigs(boss.DifficultyGroupId)
end

function XBountyChallengeAgency:GetDifficultyConfigByBossAndLevel(bossId, level)
    local boss = self:GetBossConfig(bossId)
    if not boss then
        return nil
    end
    return self:GetDifficultyConfig(boss.DifficultyGroupId, level)
end

---配置里比 level 小的最大档位。返回 nil 表示 level 已是最低档。
function XBountyChallengeAgency:GetPreDifficultyLevel(bossId, level)
    local boss = self:GetBossConfig(bossId)
    if not boss then
        return nil
    end
    --升序，所以最后一个比 level 小的就是前置
    local difficulties = self:GetSortedDifficultyConfigs(boss.DifficultyGroupId)
    local pre
    for i = 1, #difficulties do
        if difficulties[i].Difficulty < level then
            pre = difficulties[i].Difficulty
        else
            break
        end
    end
    return pre
end

---策划约定 IsHide 只配在最高难度上，所以倒序找到第一档即是。
---@return number|nil
function XBountyChallengeAgency:GetHideDifficultyLevel(bossId)
    local difficulties = self:GetAllDifficultyConfigs(bossId)
    for i = #difficulties, 1, -1 do
        if difficulties[i].IsHide then
            return difficulties[i].Difficulty
        end
    end
    return nil
end

function XBountyChallengeAgency:IsHideDifficulty(bossId, difficultyLevel)
    return self:GetHideDifficultyLevel(bossId) == difficultyLevel
end

---@return number 配置里的最大档位（含未解锁的隐藏难度）
function XBountyChallengeAgency:GetBossMaxDifficultyLevel(bossId)
    local difficulties = self:GetAllDifficultyConfigs(bossId)
    local last = difficulties[#difficulties]
    return last and last.Difficulty or 1
end

--endregion

--region 角色与任务

-- 返回false代表可使用全部,返回table代表使用的角色有限制
-- 注意与 Agency 主体的 GetCharacters() 区分：那个返回 XCharacter 实体，这个只返回配置里的 id 列表
function XBountyChallengeAgency:GetSelectableCharacterIds(bossId, level)
    local boss = self:GetBossConfig(bossId)
    if not boss then
        return false
    end
    local config = self:GetDifficultyConfig(boss.DifficultyGroupId, level)
    if not config then
        return false
    end

    local characterGroupId = config.SelectableCharacterGroupId
    if characterGroupId == 0 then
        return false
    end

    local characterGroupConfig = self:GetCharacterGroup(characterGroupId)
    if not characterGroupConfig then
        return false
    end

    if not XTool.IsTableEmpty(characterGroupConfig.RobotIds) then
        return characterGroupConfig.RobotIds, true
    end

    return characterGroupConfig.CharacterIdList, false
end

---@return number[] 任务组下的 TaskId 列表
function XBountyChallengeAgency:GetTaskList(taskGroupId)
    local taskConfigs = self:GetAllConfigByTabKey(TableKey.BountyChallengeTask)
    local tasks = {}
    if taskConfigs then
        for _, config in pairs(taskConfigs) do
            if config.TaskGroupId == taskGroupId then
                tasks[#tasks + 1] = config.TaskId
            end
        end
    end
    return tasks
end

---@return XTable.XTableBountyChallengeTask[]
function XBountyChallengeAgency:GetTaskCfgList(taskGroupId)
    local taskConfigs = self:GetAllConfigByTabKey(TableKey.BountyChallengeTask)
    local tasks = {}
    if taskConfigs then
        for _, config in pairs(taskConfigs) do
            if config.TaskGroupId == taskGroupId then
                tasks[#tasks + 1] = config
            end
        end
    end
    return tasks
end

--endregion

--region 时间与 KV

function XBountyChallengeAgency:IsBossOpen(bossId)
    local config = self:GetBossConfig(bossId)
    if not config then
        return false
    end
    return XFunctionManager.CheckInTimeByTimeId(config.TimeId)
end

---@return number 玩家初始解锁的难度档位
function XBountyChallengeAgency:GetDefaultOpenStage()
    local config = self:GetConfigByTabKeyAndIdKey(TableKey.BountyChallengeConfig, "InitUnlockDifficulty", true)
    if not config then
        return DEFAULT_OPEN_STAGE
    end
    return tonumber(config.Values[1]) or DEFAULT_OPEN_STAGE
end

---@return string
function XBountyChallengeAgency:GetConfigStr(key, index, noTips)
    index = index or 1
    local config = self:GetConfigByTabKeyAndIdKey(TableKey.BountyChallengeConfig, key, noTips)
    if config then
        return config.Values[index] or ''
    end
    return ''
end

---@return number
function XBountyChallengeAgency:GetConfigNum(key, index, noTips)
    local numStr = self:GetConfigStr(key, index, noTips)

    if string.IsFloatNumber(numStr) then
        return tonumber(numStr)
    end

    return 0
end

--endregion

return XBountyChallengeAgency
