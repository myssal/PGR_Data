---@type XBigWorldQuestAgency
local XBigWorldQuestAgency = XClassPartial("XBigWorldQuestAgency")

local TableQuestKey = {
    DlcQuestItem = {},
    DlcQuestType = {
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
    },
    DlcQuestGroup = {
        ReadFunc = XConfigUtil.ReadType.IntAll
    },
}

local TableInviteQuestKey = {
    DlcInviteQuest = {
        ReadFunc = XConfigUtil.ReadType.IntAll,
    },
    DlcInviteQuestResult = {},
}

local TableEnvironmentQuestKey = {
    DlcEnvironmentQuest = {
        ReadFunc = XConfigUtil.ReadType.IntAll
    },
    DlcEnvironmentQuestGroup = {
    },
    DlcEnvironmentQuestLevel = {
        ReadFunc = XConfigUtil.ReadType.IntAll,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "LevelId"
    }
}

local TableMainLineTipKey = {
    MainLineTip = {
        DirPath = XConfigUtil.DirectoryType.Client,
    }
}

function XBigWorldQuestAgency:InitConfig()
    self:InitConfigByTabKey("DlcWorld/QuestSystem", TableQuestKey)
    self:InitConfigByTabKey("DlcWorld/QuestSystem/InviteQuest", TableInviteQuestKey)
    self:InitConfigByTabKey("DlcWorld/QuestSystem/EnvironmentQuest", TableEnvironmentQuestKey)
    self:InitConfigByTabKey("DlcWorld/QuestSystem/MainLineTip", TableMainLineTipKey)
end

function XBigWorldQuestAgency:ReleaseConfig()
    self._QuestTypeIds = false
    self._InviteQuestIds = false
    self._EnvironmentIds = false
    self._EnvironmentIdGroups = false
    self._EnvironmentGroups = false
    self._QuestId2GroupId = false
    self._Type2GroupIds = false
end

--region Quest Item

---@return XTableDlcQuestItem
function XBigWorldQuestAgency:GetQuestItemTemplate(templateId)
    return self:GetConfigByTabKeyAndIdKey(TableQuestKey.DlcQuestItem, templateId)
end

function XBigWorldQuestAgency:GetQuestItemIcon(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.Icon or ""
end

function XBigWorldQuestAgency:GetQuestItemName(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.Name or ""
end

function XBigWorldQuestAgency:GetQuestItemPriority(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.Priority or ""
end

function XBigWorldQuestAgency:GetQuestItemQuality(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.Quality or ""
end

function XBigWorldQuestAgency:GetQuestItemDescription(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.Description or ""
end

function XBigWorldQuestAgency:GetQuestItemWorldDescription(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.WorldDescription or ""
end

function XBigWorldQuestAgency:GetQuestItemType(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.Type or ""
end

function XBigWorldQuestAgency:GetQuestItemParams(templateId)
    local template = self:GetQuestItemTemplate(templateId)
    return template and template.Params or nil
end

--endregion Quest Item

--region DlcQuest

---@return XTableDlcQuestType
function XBigWorldQuestAgency:GetQuestTypeTemplate(typeId)
    return self:GetConfigByTabKeyAndIdKey(TableQuestKey.DlcQuestType, typeId)
end

function XBigWorldQuestAgency:GetQuestTypePriority(typeId)
    local t = self:GetQuestTypeTemplate(typeId)
    return t and t.Priority or math.maxinteger
end

function XBigWorldQuestAgency:GetQuestTypePriorityByQuestId(questId)
    local questType = self:GetQuestType(questId)
    if not questType or questType <= 0 then
        return 0
    end
    return self:GetQuestTypePriority(questType)
end

function XBigWorldQuestAgency:GetQuestTypeIds()
    if self._QuestTypeIds then
        return self._QuestTypeIds
    end
    local list = {}
    ---@type table<number, XTableDlcQuestType>
    local templates = self:GetAllConfigByTabKey(TableQuestKey.DlcQuestType)
    for id, _ in pairs(templates) do
        list[#list + 1] = id
    end

    table.sort(list, function(a, b)
        local pA = self:GetQuestTypePriority(a)
        local pB = self:GetQuestTypePriority(b)
        if pA ~= pB then
            return pA < pB
        end

        return a < b
    end)
    self._QuestTypeIds = list

    return list
end

function XBigWorldQuestAgency:GetQuestSystemUiStyleId(questId)
    local template = self:GetQuestTemplate(questId)
    if not template then
        return 0
    end
    local t = self:GetQuestTypeTemplate(template.Type)
    return t.PopTheme or 0
end

function XBigWorldQuestAgency:GetQuestTypeMessageColorWithQuestId(questId)
    local t = self:GetQuestTemplate(questId)
    if not t then
        return ""
    end
    local template = self:GetQuestTypeTemplate(t.Type)
    return template and template.MessageColor or ""
end

function XBigWorldQuestAgency:GetQuestTypeColorWithQuestId(questId)
    local t = self:GetQuestTemplate(questId)
    if not t then
        return ""
    end
    local template = self:GetQuestTypeTemplate(t.Type)
    return template and template.Color or ""
end

function XBigWorldQuestAgency:GetQuestIcon(questId)
    local t = self:GetQuestTypeTemplate(self:GetQuestType(questId))
    return t and t.Icon or ""
end

function XBigWorldQuestAgency:GetLevelPlayIcon(levelPlayId)
    local t = self:GetQuestTypeTemplate(self:GetLevelPlayType(levelPlayId))
    return t and t.Icon or ""
end

function XBigWorldQuestAgency:GetBTreeIcon(bTreeClassification, hostId)
    if bTreeClassification == self.BTreeClassification.LevelPlay then
        return self:GetLevelPlayIcon(hostId)
    elseif bTreeClassification == self.BTreeClassification.Quest then
        return self:GetQuestIcon(hostId)
    end
    XLog.Error(string.format("Type %s is Unsupported", bTreeClassification))
    return ""
end

function XBigWorldQuestAgency:GetBTreeName(bTreeClassification, hostId)
    if bTreeClassification == self.BTreeClassification.LevelPlay then
        return self:GetLevelPlayName(hostId)
    elseif bTreeClassification == self.BTreeClassification.Quest then
        return self:GetQuestName(hostId)
    end
    XLog.Error(string.format("Type %s is Unsupported", bTreeClassification))
    return ""
end

function XBigWorldQuestAgency:GetGroupIdByQuestId(questId, noTips)
    if self._QuestId2GroupId and self._QuestId2GroupId[questId] then
        return self._QuestId2GroupId[questId]
    end

    if not self._QuestId2GroupId then
        self._QuestId2GroupId = {}
    end
    local dict = {}
    ---@type table<number, XTableDlcQuestGroup>
    local templates = self:GetAllConfigByTabKey(TableQuestKey.DlcQuestGroup)
    for id, template in pairs(templates) do
        local questIds = template.Quest
        if not XTool.IsTableEmpty(questIds) then
            for _, qId in ipairs(questIds) do
                dict[qId] = id
            end
        end
    end
    self._QuestId2GroupId = dict
    if dict[questId] then
        return dict[questId]
    end
    if not noTips then
        XLog.Error("不存在任务组, QuestId = " .. questId)
    end
    return 0
end

function XBigWorldQuestAgency:GetGroupIdsByTypeId(typeId)
    if self._Type2GroupIds and self._Type2GroupIds[typeId] then
        return self._Type2GroupIds[typeId]
    end
    if not self._Type2GroupIds then
        self._Type2GroupIds = {}
    end
    local list = {}
    local isAll = typeId == self.QuestClassification.All
    ---@type table<number, XTableDlcQuestGroup>
    local templates = self:GetAllConfigByTabKey(TableQuestKey.DlcQuestGroup)
    for id, template in pairs(templates) do
        if isAll or template.Type == typeId then
            list[#list + 1] = id
        end
    end

    table.sort(list, function(a, b)
        local pA = self:GetGroupPriority(a)
        local pB = self:GetGroupPriority(b)
        if pA ~= pB then
            return pA < pB
        end

        return a < b
    end)
    self._Type2GroupIds[typeId] = list

    return list
end

---@return XTableDlcQuestGroup
function XBigWorldQuestAgency:GetGroupTemplate(groupId)
    return self:GetConfigByTabKeyAndIdKey(TableQuestKey.DlcQuestGroup, groupId)
end

function XBigWorldQuestAgency:GetGroupType(groupId)
    local template = self:GetGroupTemplate(groupId)
    return template and template.Type or 0
end

function XBigWorldQuestAgency:GetGroupName(groupId)
    local template = self:GetGroupTemplate(groupId)
    return template and template.Name or ""
end

function XBigWorldQuestAgency:GetGroupPriority(groupId)
    local template = self:GetGroupTemplate(groupId)
    return template and template.Priority or 0
end

function XBigWorldQuestAgency:GetGroupIncompleteText(groupId)
    local template = self:GetGroupTemplate(groupId)
    return template and template.IncompleteText or ""
end

function XBigWorldQuestAgency:GetGroupIcon(groupId)
    local template = self:GetGroupTemplate(groupId)
    if template and template.Type then
        local tempTemplate = self:GetQuestTypeTemplate(template.Type)
        return tempTemplate and tempTemplate.BigIcon or ""
    end
    return ""
end

function XBigWorldQuestAgency:GetGroupQuestIds(groupId)
    local template = self:GetGroupTemplate(groupId)
    return template and template.Quest or {}
end

--endregion DlcQuest

--region InviteQuest

function XBigWorldQuestAgency:GetInviteIds()
    if self._InviteQuestIds then
        return self._InviteQuestIds
    end
    local list = {}
    ---@type table<number, XTableDlcInviteQuest>
    local templates = self:GetAllConfigByTabKey(TableInviteQuestKey.DlcInviteQuest)
    for id, _ in pairs(templates) do
        list[#list + 1] = id
    end
    self._InviteQuestIds = list

    return list
end

---@return XTableDlcInviteQuest
function XBigWorldQuestAgency:GetInviteQuestTemplate(id, noTips)
    return self:GetConfigByTabKeyAndIdKey(TableInviteQuestKey.DlcInviteQuest, id, noTips)
end

function XBigWorldQuestAgency:GetInviteQuestName(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.Name
end

function XBigWorldQuestAgency:GetInviteQuestPriority(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.Priority or 0
end

function XBigWorldQuestAgency:GetInviteQuestCondition(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.Condition or 0
end

function XBigWorldQuestAgency:GetInviteQuestModelId(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.ModelId
end

function XBigWorldQuestAgency:GetInviteQuestRolePath(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.RolePath
end

function XBigWorldQuestAgency:GetInviteQuestRoleIcon(id, noTips)
    local t = self:GetInviteQuestTemplate(id, noTips)
    return t and t.RoleIcon
end

function XBigWorldQuestAgency:GetInviteQuestTotalRewardId(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.TotalRewardId or 0
end

function XBigWorldQuestAgency:GetInviteQuestResultIds(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.ResultIds
end

function XBigWorldQuestAgency:GetInviteQuestTipText(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.TipText
end

function XBigWorldQuestAgency:GetInviteQuestPopTipText(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.PopTipText
end

function XBigWorldQuestAgency:GetInviteQuestType(id)
    local t = self:GetInviteQuestTemplate(id)
    return t and t.Type
end

function XBigWorldQuestAgency:IsSingle2MultiInviteQuest(id)
    local type = self:GetInviteQuestType(id)
    return type == self.InviteQuestType.Single2Multi
end

---@return XTableDlcInviteQuestResult
function XBigWorldQuestAgency:GetInviteQuestResultTemplate(id)
    return self:GetConfigByTabKeyAndIdKey(TableInviteQuestKey.DlcInviteQuestResult, id)
end

function XBigWorldQuestAgency:GetInviteQuestResultName(id)
    local t = self:GetInviteQuestResultTemplate(id)
    return t and t.Name
end

function XBigWorldQuestAgency:GetInviteQuestResultBanner(id)
    local t = self:GetInviteQuestResultTemplate(id)
    return t and t.Banner
end

function XBigWorldQuestAgency:GetInviteQuestResultDesc(id)
    local t = self:GetInviteQuestResultTemplate(id)
    return t and t.Desc
end

function XBigWorldQuestAgency:GetInviteQuestResultCGAsset(id)
    local t = self:GetInviteQuestResultTemplate(id)
    return t and t.CGAsset
end

function XBigWorldQuestAgency:GetInviteQuestResultRewardId(id)
    local t = self:GetInviteQuestResultTemplate(id)
    return t and t.RewardId or 0
end

--endregion InviteQuest

--region EnvironmentQuest

function XBigWorldQuestAgency:GetEnvironmentIds()
    if self._EnvironmentIds then
        return self._EnvironmentIds
    end
    local ids = {}
    local index = 0
    ---@type table<number, XTableDlcEnvironmentQuest>
    local templates = self:GetAllConfigByTabKey(TableEnvironmentQuestKey.DlcEnvironmentQuest)
    for id, _ in pairs(templates) do
        ids[index + 1] = id
        index = index + 1
    end
    self._EnvironmentIds = ids
    return ids
end

---@return XTableDlcEnvironmentQuest
function XBigWorldQuestAgency:GetEnvironmentQuestTemplate(id)
    return self:GetConfigByTabKeyAndIdKey(TableEnvironmentQuestKey.DlcEnvironmentQuest, id)
end

function XBigWorldQuestAgency:GetEnvironmentIdsByGroup(groupId)
    if XTool.IsTableEmpty(self._EnvironmentIdGroups) then
        local templates = self:GetAllConfigByTabKey(TableEnvironmentQuestKey.DlcEnvironmentQuest)

        self._EnvironmentIdGroups = {}
        if not XTool.IsTableEmpty(templates) then
            for _, template in pairs(templates) do
                local environmentGroupId = template.GroupId

                if not self._EnvironmentIdGroups[environmentGroupId] then
                    self._EnvironmentIdGroups[environmentGroupId] = {}
                end

                table.insert(self._EnvironmentIdGroups[environmentGroupId], template.Id)
            end
        end
    end

    return self._EnvironmentIdGroups[groupId]
end

function XBigWorldQuestAgency:GetEnvironmentQuestName(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.Name or ""
end

function XBigWorldQuestAgency:GetEnvironmentQuestRoleIcon(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.RoleIcon or nil
end

function XBigWorldQuestAgency:GetEnvironmentQuestPriority(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.Priority or 0
end

function XBigWorldQuestAgency:GetEnvironmentQuestGroupId(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.GroupId or 0
end

function XBigWorldQuestAgency:GetEnvironmentQuestObjectiveIds(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.ObjectiveIds
end

function XBigWorldQuestAgency:GetEnvironmentalQuestId(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.QuestId or 0
end

function XBigWorldQuestAgency:GetEnvironmentQuestShowReward(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.ShowReward or 0
end

function XBigWorldQuestAgency:GetEnvironmentQuestSkipId(id)
    local t = self:GetEnvironmentQuestTemplate(id)
    return t and t.SkipId or 0
end

---@return XTableDlcEnvironmentQuestGroup
function XBigWorldQuestAgency:GetEnvironmentQuestGroupTemplate(id)
    return self:GetConfigByTabKeyAndIdKey(TableEnvironmentQuestKey.DlcEnvironmentQuestGroup, id)
end

function XBigWorldQuestAgency:GetEnvironmentQuestGroupLevelId(id)
    local config = self:GetEnvironmentQuestGroupTemplate(id)

    return config.LevelId
end

---@return XTableDlcEnvironmentQuestLevel[]
function XBigWorldQuestAgency:GetAllEnvironmentQuestGroupLevelConfigs()
    if XTool.IsTableEmpty(self._EnvironmentGroups) then
        local configs = self:GetAllConfigByTabKey(TableEnvironmentQuestKey.DlcEnvironmentQuestLevel)

        self._EnvironmentGroups = {}
        if not XTool.IsTableEmpty(configs) then
            for _, config in pairs(configs) do
                table.insert(self._EnvironmentGroups, config)
            end

            table.sort(self._EnvironmentGroups, function(a, b)
                return a.Priority >= b.Priority
            end)
        end
    end

    return self._EnvironmentGroups
end


--endregion EnvironmentQuest

--region MainLineTip

function XBigWorldQuestAgency:GetMainLineTipTemplate(tipId)
    return self:GetConfigByTabKeyAndIdKey(TableMainLineTipKey.MainLineTip, tipId)
end

---@return string @tips
function XBigWorldQuestAgency:GetMainlineSkipTipContent(tipId)
    local template = self:GetMainLineTipTemplate(tipId)
    if not template then
        return ""
    end
    return template.Desc
end
    
--endregion MainLineTip