---@type XBigWorldQuestAgency
local XBigWorldQuestAgency = XClassPartial("XBigWorldQuestAgency")

---@type StatusSyncFight.XQuestConfig
local QuestConfig = CS.StatusSyncFight.XQuestConfig
---@type StatusSyncFight.LevelManager.BehaviorTree.XBtConfigUtil
local BtConfigUtil = CS.StatusSyncFight.LevelManager.BehaviorTree.XBtConfigUtil
---@type StatusSyncFight.XLevelPlayConfig
local LevelPlayConfig = CS.StatusSyncFight.XLevelPlayConfig

local Pattern = "{(.-)}"

---@return StatusSyncFight.XTableBigWorldLevelPlay
function XBigWorldQuestAgency:GetLevelPlayTemplate(levelPlayId)
    local template = LevelPlayConfig.Inst:GetLevelPlayConfig(levelPlayId)
    if not template then
        XLog.Error(string.format("获取玩法配置失败: LevelPlayId:%s", levelPlayId))
        return table.empty
    end
    return template
end

---@return XTableDlcQuest
function XBigWorldQuestAgency:GetQuestTemplate(questId)
    local template = QuestConfig.GetQuestTemplate(questId)
    if not template then
        XLog.Error(string.format("获取任务配置失败: QuestId:%s", questId))
        return table.empty
    end
    return template
end

function XBigWorldQuestAgency:GetQuestName(questId)
    local t = self:GetQuestTemplate(questId)
    return t and t.Name or ""
end

function XBigWorldQuestAgency:GetQuestDescription(questId)
    local t = self:GetQuestTemplate(questId)
    return t and t.Desc or ""
end

function XBigWorldQuestAgency:GetQuestCategory(questId)
    if not questId or questId <= 0 then
        return 0
    end
    local t = self:GetQuestTemplate(questId)
    return t and t.Category:GetHashCode() or -1
end

function XBigWorldQuestAgency:IsLevelInstQuest(questId)
    local category = self:GetQuestCategory(questId)
    return category == self.QuestCategory.InstLevelPlayQuest or category == self.QuestCategory.InstLevelStoryQuest
end

function XBigWorldQuestAgency:IsTempTrack(bTreeClassification, hostId)
    if self.BTreeClassification.LevelPlay == bTreeClassification then
        return true
    end
    if self.BTreeClassification.Quest == bTreeClassification and self:IsLevelInstQuest(hostId) then
        return true
    end
    return false
end

---@return XConfigBtNode
function XBigWorldQuestAgency:GetCompositeNodeConfig(bTreeClassification, hostId, nodeId)
    return BtConfigUtil.GetCompositeNodeConfig(bTreeClassification, hostId, nodeId)
end

---@return XConfigBtNode
function XBigWorldQuestAgency:GetObjectiveNodeConfig(bTreeClassification, hostId, nodeId)
    return BtConfigUtil.GetObjectiveNodeConfig(bTreeClassification, hostId, nodeId)
end

function XBigWorldQuestAgency:IsFirstStatusBarPlay(questId)
    local template = self:GetQuestTemplate(questId)
    return template.FirstStatusBarPlay
end

function XBigWorldQuestAgency:IsManualPopQuest(questId)
    local template = self:GetQuestTemplate(questId)
    return template and template.IsManualPop or false
end

function XBigWorldQuestAgency:GetQuestType(questId)
    local template = self:GetQuestTemplate(questId)
    return template and template.Type or 0
end

function XBigWorldQuestAgency:GetLevelPlayType(levelPlayId)
    local template = self:GetLevelPlayTemplate(levelPlayId)
    return template and template.QuestType or 0
end

function XBigWorldQuestAgency:GetLevelPlayName(levelPlayId)
    local template = self:GetLevelPlayTemplate(levelPlayId)
    return template and template.Name or ""
end

function XBigWorldQuestAgency:GetQuestBanner(questId)
    local t = self:GetQuestTemplate(questId)
    return t and t.QuestBanner or ""
end

function XBigWorldQuestAgency:GetQuestRewardId(questId)
    local t = self:GetQuestTemplate(questId)
    return t and t.RewardId or 0
end

function XBigWorldQuestAgency:IsDefaultTrackQuest(questId)
    local t = self:GetQuestTemplate(questId)
    return t and t.IsDefaultTrack or false
end

function XBigWorldQuestAgency:GetQuestTrackPriority(questId)
    local t = self:GetQuestTemplate(questId)
    return t and t.TrackPriority or 0
end

function XBigWorldQuestAgency:GetQuestNodeTrackText(questId, nodeId)
    return BtConfigUtil.GetNodeTrackText(self.BTreeClassification.Quest, questId, nodeId)
end

function XBigWorldQuestAgency:GetQuestNodeDescription(questId, nodeId)
    local config = self:GetObjectiveNodeConfig(self.BTreeClassification.Quest, questId, nodeId)
    return config and config.Description or nil
end

function XBigWorldQuestAgency:GetQuestNodeMaxProgress(questId, nodeId)
    local config = self:GetObjectiveNodeConfig(self.BTreeClassification.Quest, questId, nodeId)
    return config and config.MaxProgress or 0
end

function XBigWorldQuestAgency:GetQuestNodeProgressDescription(questId, nodeId)
    local viewData = self._Model:GetDisplayViewData(self.BTreeClassification.Quest, questId)
    if not viewData then
        return ""
    end
    local node = viewData:GetChild(nodeId)
    if not node then
        return ""
    end
    return self:CalcQuestNodeProgressDescription(questId, nodeId, node:GetCurProgress(), node:GetMaxProgress())
end

function XBigWorldQuestAgency:CalcQuestNodeProgressDescription(questId, nodeId, current, max)
    local title = self:GetQuestNodeTrackText(questId, nodeId)
    self.PatternKeyToValue.Max = max
    self.PatternKeyToValue.Current = current
    return title:gsub(Pattern, self._ReplaceProgressHandler)
end

function XBigWorldQuestAgency:GetQuestNodeSkipUiRefreshEffect(bTreeClassification, questId, nodeId)
    local config = self:GetObjectiveNodeConfig(bTreeClassification, questId, nodeId)
    return config and config.SkipUiRefreshEffect or false
end

function XBigWorldQuestAgency:GetQuestDeliveryItemDict(questId, nodeId)
    local config = self:GetObjectiveNodeConfig(self.BTreeClassification.Quest, questId, nodeId)
    local dict = config and config.RequiredItemInfoDict or nil
    if not dict then
        return
    end
    return XTool.CsMap2LuaTable(dict)
end

function XBigWorldQuestAgency:GetQuestItemsDeliverType(questId, nodeId)
    local template = self:GetObjectiveNodeConfig(self.BTreeClassification.Quest, questId, nodeId)
    local type = template and template.ItemsDeliverType or nil
    if not type or not type.GetHashCode then
        return self.QuestDeliverClassification.Normal
    end
    return type:GetHashCode()
end

function XBigWorldQuestAgency:IsNegativeTrackUI(bTreeClassification, questId, nodeId)
    local template = self:GetObjectiveNodeConfig(bTreeClassification, questId, nodeId)
    if template then
        return template.IsNegativeTrackUI
    end
    return false
end

function XBigWorldQuestAgency:IsSequenceStep(questId, nodeId)
    if not nodeId or nodeId <= 0 then
        return true
    end
    local config = self:GetCompositeNodeConfig(self.BTreeClassification.Quest, questId, nodeId)
    if not config then
        return false
    end
    return config.Type == self.BTreeCompositeClassification.Sequence
end

function XBigWorldQuestAgency:IsParallelStep(questId, nodeId)
    if not nodeId or nodeId <= 0 then
        return false
    end
    local config = self:GetCompositeNodeConfig(self.BTreeClassification.Quest, questId, nodeId)
    if not config then
        return false
    end
    return config.Type == self.BTreeCompositeClassification.Parallel
end

function XBigWorldQuestAgency:GetCompositeChildNodeIds(bTreeClassification, hostId, nodeId)
    local config = self:GetCompositeNodeConfig(bTreeClassification, hostId, nodeId)
    return config and config.ChildIds or table.empty
end

function XBigWorldQuestAgency:GetParentNodeId(bTreeClassification, questId, nodeId)
    local config = self:GetObjectiveNodeConfig(bTreeClassification, questId, nodeId)
    return config and config.ParentId or 0
end

---@class XTableDlcQuest
---@field Id number
---@field Type number
---@field BtConfig XConfigBehaviorTree
---@field ShieldPopViewType number
---@field FirstStatusBarPlay boolean
---@field IsDefaultTrack boolean
---@field Desc string
---@field Name string

---@class XConfigBehaviorTree
---@field Type number
---@field RootNodeId number

---@class XConfigBtNode
---@field Type number
---@field ChildIds number[] 组合节点才有
---@field Id number
---@field ParentId number
---@field LevelId number
---@field MaxProgress number Objective 节点才有
---@field Description string Objective 节点才有
---@field SkipUiRefreshEffect boolean Objective 节点才有
---@field IsNegativeTrackUI boolean Objective 节点才有