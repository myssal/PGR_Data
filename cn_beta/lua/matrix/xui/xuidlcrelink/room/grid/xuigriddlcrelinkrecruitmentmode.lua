---@class XUiGridDlcRelinkRecruitmentMode : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkRecruitment
local XUiGridDlcRelinkRecruitmentMode = XClass(XUiNode, "XUiGridDlcRelinkRecruitmentMode")

function XUiGridDlcRelinkRecruitmentMode:OnStart()
    self.BtnMode:AddEventListener(handler(self, self.OnBtnModeClick))
end

--region 界面刷新
---@param mode { SubMode: number, LevelId: number, ChapterId: number }
function XUiGridDlcRelinkRecruitmentMode:RefreshView(mode)
    self.Mode = mode
    local name, icon, difficultyIndex
    local isRank = mode.SubMode == XEnumConst.DlcRelink.RoomSubMode.Rank
    if isRank then
        name = self._Control:GetClientConfig("RecruitmentRankName")
        icon = self._Control:GetClientConfig("RecruitmentRankSelectIcon")
        difficultyIndex = 0
    else
        local difficultyName = self._Control:GetChapterName(mode.ChapterId)
        local nameFormat = self._Control:GetClientConfig("RecruitmentModeNameFormat")
        name = string.format(nameFormat, difficultyName, self._Control:GetLevelName(mode.LevelId))
        icon = self._Control:GetLevelRecruitmentSelectIcon(mode.LevelId)
        difficultyIndex = mode.ChapterId
    end
    self.TxtBoss.text = name
    self.RImgBoss:SetRawImageEx(icon)
    self.PanelRank.gameObject:SetActiveEx(isRank)
    self.PanelDif01.gameObject:SetActiveEx(difficultyIndex == 1)
    self.PanelDif02.gameObject:SetActiveEx(difficultyIndex == 2)
    self.PanelDif03.gameObject:SetActiveEx(difficultyIndex == 3)
    self:RefreshSelected()
end

function XUiGridDlcRelinkRecruitmentMode:RefreshSelected()
    self.PanelSelect.gameObject:SetActiveEx(self.Parent:IsModeSelected(self.Mode))
end
--endregion

--region 按钮回调
function XUiGridDlcRelinkRecruitmentMode:OnBtnModeClick()
    self.Parent:OnSelectMode(self.Mode)
end
--endregion

return XUiGridDlcRelinkRecruitmentMode
