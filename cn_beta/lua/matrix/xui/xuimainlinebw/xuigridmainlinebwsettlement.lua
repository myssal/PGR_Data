local XUiMainLineBWAchievementList = require("XUi/XUiMainLineBW/Component/XUiMainLineBWAchievementList")

---@class XUiGridMainLineBWSettlement : XUiNode
---@field private _Control XMainLineBWControl
---@field Parent XUiMainLineBWSettlement
---@field private _StageId number
---@field private _AchievementList XUiMainLineBWAchievementList
local XUiGridMainLineBWSettlement = XClass(XUiNode, "XUiGridMainLineBWSettlement")

function XUiGridMainLineBWSettlement:OnStart()
    self._StageId = 0
    self._AchievementList = XUiMainLineBWAchievementList.New(self.GridAchievement, self.PanelAchievement.transform, XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE, { self.GridAchievement })
end

---@param stageId number
function XUiGridMainLineBWSettlement:Update(stageId)
    self._StageId = stageId
    self:RefreshName()
    self:RefreshAchievements()
    self:RefreshClearState()
end

---使用共用章节名称，普通章节编号与名称之间保留空格。
function XUiGridMainLineBWSettlement:RefreshName()
    local stageName = self._Control.StageControl:GetStageChapterName(self._StageId)
    self.TxtName.text = stageName
end

---刷新当前关卡的结算成就。
function XUiGridMainLineBWSettlement:RefreshAchievements()
    local achievementInfos = self._Control.StageControl:GetEffectiveAchievementInfos(self._StageId)
    self.PanelAchievement.gameObject:SetActiveEx(#achievementInfos > 0)
    self._AchievementList:Refresh(achievementInfos)
end

---结算列表中除保存退出关卡外，其余关卡均为已完成。
function XUiGridMainLineBWSettlement:RefreshClearState()
    local isUnderway = self.Parent:IsStageUnderway(self._StageId)

    self.ClearTag.gameObject:SetActiveEx(not isUnderway)
    self.TxtUnderway.gameObject:SetActiveEx(isUnderway)
end

return XUiGridMainLineBWSettlement
