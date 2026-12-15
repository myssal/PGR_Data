-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceCommonTeamInfoCellView : XUiNode 主界面队伍信息卡（队徽/队名/出场人数；点击开队伍成员弹窗）
---@field TxtMemberNumLeft UnityEngine.UI.Text 出场成员数/全队总数
---@field ImgIconTeam UnityEngine.UI.Image 队徽
---@field TxtTeamNameLeft UnityEngine.UI.Text 队伍名称
---@field BtnSelf XUiComponent.XUiButtonExt|nil 卡片按钮（点击开02队伍成员弹窗；复用方不传 enableClick=false 时必配）
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRaceMainCenterView
---@field _Control XRaceControl
---@field private _TeamId number|nil 当前展示队伍Id
local XUiRaceCommonTeamInfoCellView = XClass(XUiNode, "XUiRaceCommonTeamInfoCellView")

---卡片按钮绑定开关：nil/true=绑（prefab 需配 BtnSelf）；false=跳过（复用方无按钮节点，如队员弹窗内嵌）
---@param enableClick boolean|nil
function XUiRaceCommonTeamInfoCellView:OnStart(enableClick)
    self._EnableClick = enableClick ~= false
    if self._EnableClick then
        self:_BuildUIEvent(true)
    end
end

function XUiRaceCommonTeamInfoCellView:OnDestroy()
    if self._EnableClick then
        self:_BuildUIEvent(false)
    end
end

--region ui event

---按钮事件绑定收口（生命周期式，OnStart 建/OnDestroy 收）
---@param flag boolean
function XUiRaceCommonTeamInfoCellView:_BuildUIEvent(flag)
    if flag then
        self.BtnSelf:AddLuaEventListener(self._OnBtnSelfClick, self)
    else
        self.BtnSelf:RemoveLuaEventListener()
    end
end

---点击队伍卡：打开02队伍成员弹窗（带入当前队伍，与底部放大镜同目标）
function XUiRaceCommonTeamInfoCellView:_OnBtnSelfClick()
    if self._TeamId then
        XLuaUiManager.Open("UiRacePopupMember", self._TeamId)
    end
end

--endregion

--region 外部接口

---填充队伍信息（队徽/队名/全队尚未淘汰人数；全部结束时仅冠军计入剩余人数）
---@param teamId number XRaceEnum.TeamColor
function XUiRaceCommonTeamInfoCellView:SetTeamId(teamId)
    self._TeamId = teamId
    local teamCfg = self._Control:GetConfigControl():GetRaceTeamById(teamId)
    if not teamCfg then
        return
    end
    if self.ImgIconTeam then
        self.ImgIconTeam:SetSprite(teamCfg.Icon)
    end
    self.TxtTeamNameLeft.text = teamCfg.Name

    local memberCount, totalCount = self._Control:GetTeamAliveCount(teamId)
    self.TxtMemberNumLeft.text = string.format("%s/%s", memberCount, totalCount)
end

--endregion

return XUiRaceCommonTeamInfoCellView
