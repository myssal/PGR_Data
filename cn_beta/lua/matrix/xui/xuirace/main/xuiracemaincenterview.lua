-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceMainCenterView : XUiNode 主界面中部视图（双方队伍卡）
---@field GridTeamRight UiObject 右侧队伍卡挂载点
---@field GridTeamLeft UiObject 左侧队伍卡挂载点
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRaceMain
---@field _Control XRaceControl
---@field private _TeamLeft XUiRaceCommonTeamInfoCellView 左侧队伍卡（红队）
---@field private _TeamRight XUiRaceCommonTeamInfoCellView 右侧队伍卡（蓝队）
local XUiRaceMainCenterView = XClass(XUiNode, "XUiRaceMainCenterView")

function XUiRaceMainCenterView:OnStart()
    --双方队伍卡（左红右蓝，出场名单随进界面定，一次性填充）
    local XUiRaceCommonTeamInfoCellView = require("XUi/XUiRace/common/XUiRaceCommonTeamInfoCellView")
    local XRaceEnum = XMVCA.XRace.Enum
    self._TeamLeft = XUiRaceCommonTeamInfoCellView.New(self.GridTeamLeft, self)
    self._TeamLeft:SetTeamId(XRaceEnum.TeamColor.Blue)
    self._TeamRight = XUiRaceCommonTeamInfoCellView.New(self.GridTeamRight, self)
    self._TeamRight:SetTeamId(XRaceEnum.TeamColor.Red)
end

return XUiRaceMainCenterView
