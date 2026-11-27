-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictDetailInfoRootView : XUiNode 预测信息面板壳（角色/队伍两形态显隐）
---@field PanelRoleDetailView UiObject 角色详情视图挂载点
---@field PanelTeamDetailView UiObject 队伍详情面板挂载点
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRacePredict
---@field _Control XRaceControl
---@field private _RoleDetailView XUiRacePredictRoleDetailView
---@field private _TeamDetailView XUiRacePredictTeamDetailView
local XUiRacePredictDetailInfoRootView = XClass(XUiNode, "XUiRacePredictDetailInfoRootView")

function XUiRacePredictDetailInfoRootView:OnStart()
    local XUiRacePredictRoleDetailView = require("XUi/XUiRace/Predict/DetailView/XUiRacePredictRoleDetailView")
    ---@type XUiRacePredictRoleDetailView
    self._RoleDetailView = XUiRacePredictRoleDetailView.New(self.PanelRoleDetailView, self)
    local XUiRacePredictTeamDetailView = require("XUi/XUiRace/Predict/DetailView/XUiRacePredictTeamDetailView")
    ---@type XUiRacePredictTeamDetailView
    self._TeamDetailView = XUiRacePredictTeamDetailView.New(self.PanelTeamDetailView, self)
end

function XUiRacePredictDetailInfoRootView:OnEnable()
    self:_SetEvent(true)
end

function XUiRacePredictDetailInfoRootView:OnDestroy()
    self:_SetEvent(false)
end

---region ui event

---endregion

---region event

---事件增删收口
---@param flag boolean
function XUiRacePredictDetailInfoRootView:_SetEvent(flag)
    local eventIds = XMVCA.XRace.EventIds
    if flag then
        self:AddUIEventListener(eventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnSelectionChanged, self)
        self:AddUIEventListener(eventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnSelectionChanged, self)
    else
        self:RemoveUIEventListener(eventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnSelectionChanged, self)
        self:RemoveUIEventListener(eventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnSelectionChanged, self)
    end
end

function XUiRacePredictDetailInfoRootView:_OnSelectionChanged()
    local predictControl = self._Control:GetPredictControl()
    local optionType = predictControl:GetCurOptionType()
    local _, _, optionId = predictControl:GetCurSelection()
    local isCharacter = optionType == XMVCA.XRace.Enum.VoteType.Character
    local isTeam = optionType == XMVCA.XRace.Enum.VoteType.Team
    if optionId and (isCharacter or isTeam) then
        self:Open()
        self:_SwitchDetailForm(optionType)
        if isTeam then
            self._TeamDetailView:SetTeamId(optionId)
        elseif isCharacter then
            self._RoleDetailView:ShowRoleDetail(optionId)
        end
    else
        self:Close()
    end
end

---endregion

---region 形态显隐

---形态切换：角色⇄队伍互斥
---（两个形态均走 XUiNode Open/Close：非当前形态 Close 后级联校验按 IsNodeShow 跳过，避免 inactive 子节点校验红错）
---@param optionType number XRaceEnum.VoteType
function XUiRacePredictDetailInfoRootView:_SwitchDetailForm(optionType)
    local isCharacter = optionType == XMVCA.XRace.Enum.VoteType.Character
    if isCharacter then
        self._TeamDetailView:Close()
        self._RoleDetailView:Open()
    else
        self._RoleDetailView:Close()
        self._TeamDetailView:Open()
    end
end

---endregion

return XUiRacePredictDetailInfoRootView
