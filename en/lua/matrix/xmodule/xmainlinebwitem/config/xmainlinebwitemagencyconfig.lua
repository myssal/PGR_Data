---@class (partial) XMainLineBWItemAgency
local XMainLineBWItemAgencyConfig = XClassPartial("XMainLineBWItemAgency")

local ItemTableKey = {
    DlcMainlineQuestItem = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "Id",
    },
    DlcMainlineQuestItemRewardGoods = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "SubId",
    },
    DlcMainlineQuestItemRewardGroup = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Share,
        Identifier = "GroupId",
    },
}

function XMainLineBWItemAgencyConfig:InitConfig()
    self:InitConfigByTabKey("BigWorld/Fuben/BigWorldMainline/Item", ItemTableKey)
end

---@return XTableDlcMainlineQuestItem
function XMainLineBWItemAgencyConfig:GetDlcMainlineQuestItemConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(ItemTableKey.DlcMainlineQuestItem, Id, notips)
end

---@return string
function XMainLineBWItemAgencyConfig:GetNameByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.Name or ""
end

---@return number
function XMainLineBWItemAgencyConfig:GetTypeByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.Type or 0
end

---@return string
function XMainLineBWItemAgencyConfig:GetDescriptionByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.Description or ""
end

---@return string
function XMainLineBWItemAgencyConfig:GetWorldDescriptionByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.WorldDescription or ""
end

---@return string
function XMainLineBWItemAgencyConfig:GetIconByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.Icon or ""
end

---@return number
function XMainLineBWItemAgencyConfig:GetQualityByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.Quality or 0
end

---@return number
function XMainLineBWItemAgencyConfig:GetPriorityByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.Priority or 0
end

---@return number
function XMainLineBWItemAgencyConfig:GetMaxCountByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.MaxCount or 0
end

---@return boolean
function XMainLineBWItemAgencyConfig:GetIsShowMaxCountByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.IsShowMaxCount or false
end

---@return number
function XMainLineBWItemAgencyConfig:GetTabIdByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.TabId or 0
end

---@return number
function XMainLineBWItemAgencyConfig:GetUseCdByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.UseCd or 0
end

---@return number
function XMainLineBWItemAgencyConfig:GetUseTypeByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.UseType or 0
end

---@return number
function XMainLineBWItemAgencyConfig:GetBuffIdByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.BuffId or 0
end

---@return number
function XMainLineBWItemAgencyConfig:GetSkillActionIdByIdFromDlcMainlineQuestItem(Id)
    local config = self:GetDlcMainlineQuestItemConfigById(Id)
    return config and config.SkillActionId or 0
end

---@return XTableDlcMainlineQuestItemRewardGoods
function XMainLineBWItemAgencyConfig:GetDlcMainlineQuestItemRewardGoodsConfigByRewardId(RewardId, notips)
    return self:GetConfigByTabKeyAndIdKey(ItemTableKey.DlcMainlineQuestItemRewardGoods, RewardId, notips)
end

---@return number
function XMainLineBWItemAgencyConfig:GetItemIdByRewardIdFromDlcMainlineQuestItemRewardGoods(RewardId)
    local config = self:GetDlcMainlineQuestItemRewardGoodsConfigByRewardId(RewardId)
    return config and config.ItemId or 0
end

---@return number
function XMainLineBWItemAgencyConfig:GetItemCountByRewardIdFromDlcMainlineQuestItemRewardGoods(RewardId)
    local config = self:GetDlcMainlineQuestItemRewardGoodsConfigByRewardId(RewardId)
    return config and config.ItemCount or 0
end

---@return XTableDlcMainlineQuestItemRewardGroup
function XMainLineBWItemAgencyConfig:GetDlcMainlineQuestItemRewardGroupConfigByGroupId(GroupId, notips)
    return self:GetConfigByTabKeyAndIdKey(ItemTableKey.DlcMainlineQuestItemRewardGroup, GroupId, notips)
end

---@return number[]
function XMainLineBWItemAgencyConfig:GetMainlineRewardIdsByGroupIdFromDlcMainlineQuestItemRewardGroup(GroupId)
    local config = self:GetDlcMainlineQuestItemRewardGroupConfigByGroupId(GroupId)
    return config and config.MainlineRewardIds or table.empty
end

return XMainLineBWItemAgencyConfig
