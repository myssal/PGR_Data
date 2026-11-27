---@class XMainLineBWSetAchievementGridUi
---@field GameObject UnityEngine.GameObject 条目根节点，供列表工具控制显隐
---@field PanelIncomplete UiObject 未完成状态
---@field PanelComplete UiObject 本局已达成、尚未转正状态
---@field PanelEnd UiObject 历史完成状态

---@class XUiMainLineBWSetPanelAchievement : XUiNode
---@field Parent XUiMainLineBWSetPanelStageInfo
---@field _Control XMainLineBWControl
---@field GridAchieve UiObject 成就模板
---@field private _AchievementGrids XMainLineBWSetAchievementGridUi[] 可复用的成就条目UiObject绑定表
local XUiMainLineBWSetPanelAchievement = XClass(XUiNode, "XUiMainLineBWSetPanelAchievement")

---隐藏成就在历史完成或Pending达成后显示；保留原顺序和条目引用。
---@param achievementInfos XMainLineBWStageAchievementInfo[]
---@param hiddenAchievementType number 隐藏成就类型
---@return XMainLineBWStageAchievementInfo[]
local function FilterVisibleAchievementInfos(achievementInfos, hiddenAchievementType)
    local visibleInfos = {}
    for _, info in ipairs(achievementInfos) do
        local isVisible = info.Type ~= hiddenAchievementType or info.IsUnLock or info.IsFightUnLock
        if isVisible then
            table.insert(visibleInfos, info)
        end
    end
    if #visibleInfos == 0 then
        return table.empty
    end
    return visibleInfos
end

---建立可复用的成就条目缓存。
function XUiMainLineBWSetPanelAchievement:OnStart()
    self._AchievementGrids = {}
end

---每次进入页签都查询最新成就状态。
function XUiMainLineBWSetPanelAchievement:OnEnable()
    self:RefreshAchievements()
end

---过滤未达成隐藏成就，并复用条目；空列表也清理旧内容。
function XUiMainLineBWSetPanelAchievement:RefreshAchievements()
    local stageId = self.Parent:GetStageId()
    local achievementInfos = self._Control.StageControl:GetEffectiveAchievementInfos(stageId, true)
    local hiddenAchievementType = XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE.HIDE
    local visibleInfos = FilterVisibleAchievementInfos(achievementInfos, hiddenAchievementType)

    ---@param index number
    ---@param grid XMainLineBWSetAchievementGridUi
    local refreshGrid = function(index, grid)
        local info = visibleInfos[index]
        self:RefreshAchievementGrid(grid, info)
    end
    local achievementCount = #visibleInfos
    self._AchievementGrids = XUiHelper.RefreshUiObjectList(self._AchievementGrids, self.GridAchieve.transform.parent, self.GridAchieve, achievementCount, refreshGrid)
end

---历史完成优先于本局Pending达成，按MainLine2三态结构刷新标题、详情和类型。
---@param grid XMainLineBWSetAchievementGridUi 成就条目UiObject绑定表
---@param info XMainLineBWStageAchievementInfo
function XUiMainLineBWSetPanelAchievement:RefreshAchievementGrid(grid, info)
    grid.PanelIncomplete.gameObject:SetActiveEx(false)
    grid.PanelComplete.gameObject:SetActiveEx(false)
    grid.PanelEnd.gameObject:SetActiveEx(false)

    local panel = grid.PanelIncomplete
    if info.IsUnLock then
        panel = grid.PanelEnd
    elseif info.IsFightUnLock then
        panel = grid.PanelComplete
    end
    panel.gameObject:SetActiveEx(true)

    local achievementTypes = XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE
    local isNormal = info.Type == achievementTypes.NORMAL
    local isSpecial = info.Type == achievementTypes.SPECIAL
    local isHiddenType = info.Type == achievementTypes.HIDE
    local isCompleted = info.IsUnLock or info.IsFightUnLock
    local description = isCompleted and info.FullDesc or info.UndoneDesc

    local panelNormal = panel:GetObject("PanelNormal")
    local panelSpecial = panel:GetObject("PanelSpecial")
    local panelRealHide = panel:GetObject("PanelRealHide")
    panelNormal.gameObject:SetActiveEx(isNormal)
    panelSpecial.gameObject:SetActiveEx(isSpecial)
    panelRealHide.gameObject:SetActiveEx(isHiddenType)

    local txtTitleNormal = panel:GetObject("TxtTitleNormal")
    local txtTitleSpecial = panel:GetObject("TxtTitleSpecial")
    local txtTitleRealHide = panel:GetObject("TxtTitleRealHide")
    local txtDetail = panel:GetObject("TxtDetail")
    txtTitleNormal.text = info.Name
    txtTitleSpecial.text = info.Name
    txtTitleRealHide.text = info.Name
    txtDetail.text = description
end

return XUiMainLineBWSetPanelAchievement
