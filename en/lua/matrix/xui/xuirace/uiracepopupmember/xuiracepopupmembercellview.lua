-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePopupMemberCellView : XUiNode 队伍成员格（头像复用赛程头像格：队伍色边框+淘汰遮罩）
---@field UiRaceCourseHead UiObject 内嵌赛程头像格（XUiGridRaceScheduleHead：头像+队伍色边框+点击开选手详情）
---@field TxtName UnityEngine.UI.Text 成员名称
---@field TxtEntryStatement UnityEngine.UI.Text 参赛宣言（表暂无字段，占位）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePopupMemberMainView
---@field _Control XRaceControl
---@field private _RoleId number|nil
---@field private _HeadCell XUiGridRaceScheduleHead 内嵌赛程头像格实例（懒建）
local XUiRacePopupMemberCellView = XClass(XUiNode, "XUiRacePopupMemberCellView")

---填充成员（拿 roleId 自取数刷新：头像+队伍色边框+淘汰遮罩+淘汰标签经内嵌赛程头像格；名称+参赛宣言查表）
---@param roleId number
function XUiRacePopupMemberCellView:Update(roleId)
    self._RoleId = roleId
    if not self._HeadCell then
        local XUiGridRaceScheduleHead = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead")
        self._HeadCell = XUiGridRaceScheduleHead.New(self.UiRaceCourseHead, self)
    end
    local isObsolete = self._Control:IsCharacterObsoleteNow(roleId)
    --第三参 isDown=淘汰遮罩（赛程头像格自带）
    self._HeadCell:SetRoleId(roleId, nil, isObsolete)
    --淘汰标签（GoTagOut 经接口显控）
    self._HeadCell:SetTagOutActivity(isObsolete)
    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    self.TxtName.text = roleCfg.Name
    --参赛宣言：RaceCharacter.Desc（当前为测试数据）
    self.TxtEntryStatement.text = roleCfg.Desc
end

---@return number|nil
function XUiRacePopupMemberCellView:GetRoleId()
    return self._RoleId
end

function XUiRacePopupMemberCellView:DoBeforeGridEnableAnimPlay()
    if not self:GetTimelineTransform("GridEnable") then return end
    self._IsMemberEnterPrepared = true
    self:PlayAnimation("GridEnable")
    self:StopAnimation("GridEnable", true, true)
end

function XUiRacePopupMemberCellView:ResetMemberEnter()
    if not self._IsMemberEnterPrepared or not self:GetTimelineTransform("GridEnable") then return end
    self:StopAnimation("GridEnable", true, false)
    self:ForceSkipToEndAnimation("GridEnable")
    self._IsMemberEnterPrepared = nil
end

return XUiRacePopupMemberCellView
