-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictRoleDetailView : XUiNode 角色详情视图（头部+页签+技能/历史排名双内容面板）
---@field BtnDetail XUiComponent.XUiButtonExt 页签-基础信息
---@field BtnRank XUiComponent.XUiButtonExt 页签-历史排名
---@field PanelRoleSkillDetailView UiObject 基础信息面板挂载点（XUiRacePredictRoleSkillDetailView）
---@field PanelRoleRankView UiObject 历史排名面板挂载点（XUiRacePredictRoleRankView）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePredictDetailInfoRootView
---@field _Control XRaceControl
---@field private _CharacterDetail XUiRacePredictRoleSkillDetailView
---@field private _RoleRankView XUiRacePredictRoleRankView
---@field private _IsDetailPanel boolean 当前页签：true=基础信息 / false=历史排名
local XUiRacePredictRoleDetailView = XClass(XUiNode, "XUiRacePredictRoleDetailView")

function XUiRacePredictRoleDetailView:OnStart()
    self:InitComponents()
    --双内容面板（skill 的 parent 传壳——一期类气泡链 self.Parent.BtnBubbleClose 在壳上）
    self._CharacterDetail = require("XUi/XUiRace/Predict/DetailView/XUiRacePredictRoleSkillDetailView").New(self.PanelRoleSkillDetailView, self.Parent)
    self._RoleRankView = require("XUi/XUiRace/Predict/DetailView/XUiRacePredictRoleRankView").New(self.PanelRoleRankView, self)
    --默认页签：基础信息
    self:_SwitchDetailPanel(true)
end

---按钮绑定统一入口
function XUiRacePredictRoleDetailView:InitComponents()
    self.BtnDetail:AddLuaEventListener(self._OnBtnDetailClick, self)
    self.BtnRank:AddLuaEventListener(self._OnBtnRankClick, self)
end

---region ui event

---页签-基础信息
function XUiRacePredictRoleDetailView:_OnBtnDetailClick()
    self:_SwitchDetailPanel(true)
end

---页签-历史排名：切页签并按当前角色填充历史成绩
function XUiRacePredictRoleDetailView:_OnBtnRankClick()
    self:_SwitchDetailPanel(false)
end

---endregion

---展开角色详情：内容面板填充（存当前角色；按当前页签分流刷新，避免切角色时双面板重叠）
---@param roleId number
function XUiRacePredictRoleDetailView:ShowRoleDetail(roleId)
    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    if not roleCfg then
        return
    end
    self._RoleId = roleId

    --按当前页签刷新当前面板（另一面板保持 Close，互斥不破）
    if self._IsDetailPanel then
        self._CharacterDetail:ShowDetail(roleId)
    else
        self._RoleRankView:SetRoleId(roleId)
    end
end

---收起角色详情
function XUiRacePredictRoleDetailView:CloseRoleDetail()
    self._CharacterDetail:Close()
end

---收起气泡（点属性展开的说明背景）
function XUiRacePredictRoleDetailView:CloseBubble()
end

---region 页签显隐

---页签切换：基础信息⇄历史排名双面板互斥 + 页签按钮选中态
---（两面板均走 XUiNode Open/Close：非当前面板 Close 后级联校验按 IsNodeShow 跳过，避免 inactive 子节点校验红错）
---@param isDetail boolean true=基础信息 / false=历史排名
function XUiRacePredictRoleDetailView:_SwitchDetailPanel(isDetail)
    self._IsDetailPanel = isDetail
    --页签按钮选中态（当前页签 Select / 另一 Normal）
    local XRaceUtil = require("XModule/XRace/XRaceUtil")
    XRaceUtil.SetBtnStatusPro(self.BtnDetail, isDetail and XUiButtonState.Select or XUiButtonState.Normal)
    XRaceUtil.SetBtnStatusPro(self.BtnRank, isDetail and XUiButtonState.Normal or XUiButtonState.Select)
    if isDetail then
        self._RoleRankView:Close()
        self._CharacterDetail:Open()
    else
        self._CharacterDetail:Close()
        self._RoleRankView:Open()
        --历史排名按当前角色填充
        if self._RoleId then
            self._RoleRankView:SetRoleId(self._RoleId)
        end
    end
end

---endregion

return XUiRacePredictRoleDetailView
