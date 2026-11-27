-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictTeamDetailView : XUiNode 预测队伍详情面板
---@field RaceCourseHeadCell UiObject 成员格模板（XUiGridRaceScheduleHead 复用：头像+队伍色边框+点击开选手详情）
---@field GoNoneMember UnityEngine.RectTransform 无成员缺省态
---@field BtnTeamMember XUiComponent.XUiButtonExt 放大镜（打开02队伍成员弹窗）
---@field TxtMemberNum UnityEngine.UI.Text 成员数量
---@field BtnCheckMatch XUiComponent.XUiButtonExt 查看赛程按钮（打开赛程界面）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePredictDetailInfoRootView
---@field _Control XRaceControl
---@field private _TeamId number|nil
---@field private _Members number[] 本队出场角色Id列表
---@field private _MemberCells XUiGridRaceScheduleHead[]
local XUiRacePredictTeamDetailView = XClass(XUiNode, "XUiRacePredictTeamDetailView")

function XUiRacePredictTeamDetailView:OnStart()
    self:InitComponents()
    self._MemberCells = {}
end

function XUiRacePredictTeamDetailView:InitComponents()
    self.BtnTeamMember:AddLuaEventListener(self._OnBtnTeamMemberClick, self)
    self.BtnCheckMatch:AddLuaEventListener(self._OnBtnCheckMatchClick, self)
end

---region ui event

---放大镜：打开02队伍成员弹窗（带入当前队伍）
function XUiRacePredictTeamDetailView:_OnBtnTeamMemberClick()
    XLuaUiManager.Open("UiRacePopupMember", self._TeamId)
end

---查看赛程：打开赛程界面
function XUiRacePredictTeamDetailView:_OnBtnCheckMatchClick()
    XLuaUiManager.Open("UiRaceCourse")
end

---endregion

---成员头像展示本局出场角色，人数展示全队存活人数/有效总人数
---@param teamId number RaceTeam.Id
function XUiRacePredictTeamDetailView:SetTeamId(teamId)
    self._TeamId = teamId
    self._Members = self._Control:GetPredictControl():GetTeamMembers(teamId)
    local aliveCount, totalCount = self._Control:GetTeamAliveCount(teamId)
    self.TxtMemberNum.text = string.format("%s/%s", aliveCount, totalCount)
    self.GoNoneMember.gameObject:SetActiveEx(#self._Members == 0)
    local XUiGridRaceScheduleHead = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead")
    XTool.UpdateDynamicItem(self._MemberCells, self._Members, self.RaceCourseHeadCell, XUiGridRaceScheduleHead, self)
end

---@return number|nil
function XUiRacePredictTeamDetailView:GetTeamId()
    return self._TeamId
end

return XUiRacePredictTeamDetailView
