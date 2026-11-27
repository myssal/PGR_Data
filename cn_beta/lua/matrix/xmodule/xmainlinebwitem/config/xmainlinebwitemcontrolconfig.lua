---@class (partial) XMainLineBWItemControl
local XMainLineBWItemControlConfig = XClassPartial("XMainLineBWItemControl")

local TableKey = {
    DlcMainlineQuestItemTabs = {
        ReadFunc = XConfigUtil.ReadType.Int,
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Id",
    },
}

function XMainLineBWItemControlConfig:InitConfig()
    self:InitConfigByTabKey("BigWorld/Fuben/BigWorldMainline/Item", TableKey)
end

---@return XTableDlcMainlineQuestItemTabs[]
function XMainLineBWItemControlConfig:GetDlcMainlineQuestItemTabsConfigs()
    return self:GetAllConfigByTabKey(TableKey.DlcMainlineQuestItemTabs)
end

---@return XTableDlcMainlineQuestItemTabs
function XMainLineBWItemControlConfig:GetDlcMainlineQuestItemTabsConfigById(Id, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.DlcMainlineQuestItemTabs, Id, notips)
end

---@return string
function XMainLineBWItemControlConfig:GetNameByIdFromDlcMainlineQuestItemTabs(Id)
    local config = self:GetDlcMainlineQuestItemTabsConfigById(Id)
    return config and config.Name or ""
end

---@return string
function XMainLineBWItemControlConfig:GetIconByIdFromDlcMainlineQuestItemTabs(Id)
    local config = self:GetDlcMainlineQuestItemTabsConfigById(Id)
    return config and config.Icon or ""
end

---@return number
function XMainLineBWItemControlConfig:GetSortIdByIdFromDlcMainlineQuestItemTabs(Id)
    local config = self:GetDlcMainlineQuestItemTabsConfigById(Id)
    return config and config.SortId or 0
end

return XMainLineBWItemControlConfig
