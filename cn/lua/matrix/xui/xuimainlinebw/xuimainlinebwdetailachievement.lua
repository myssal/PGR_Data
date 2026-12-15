---@class XUiMainLineBWDetailAchievement:XLuaUi
---@field private _Control XMainLineBWControl
local XUiMainLineBWDetailAchievement = XLuaUiManager.Register(XLuaUi, "UiMainLineBWDetailAchievement")

function XUiMainLineBWDetailAchievement:OnAwake()
    self.GridAchievement.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()
    local XUiMainLineBWAchievementList = require("XUi/XUiMainLineBW/Component/XUiMainLineBWAchievementList")
    self._AchievementList = XUiMainLineBWAchievementList.New(self.GridAchievement, self.GridAchievement.transform.parent, XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE)
end

function XUiMainLineBWDetailAchievement:OnStart(stageId)
    self.StageId = stageId
end

function XUiMainLineBWDetailAchievement:OnEnable()
    self:Refresh()
end

function XUiMainLineBWDetailAchievement:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnCloseBg, self.OnBtnCloseClick)
end

function XUiMainLineBWDetailAchievement:OnBtnCloseClick()
    self:Close()
end

function XUiMainLineBWDetailAchievement:Refresh()
    self:RefreshAchievements()
end

--- 刷新成就列表。
function XUiMainLineBWDetailAchievement:RefreshAchievements()
    local achievementInfos = self._Control.StageControl:GetStageAchievementInfos(self.StageId)
    self._AchievementList:Refresh(achievementInfos)
end

return XUiMainLineBWDetailAchievement
