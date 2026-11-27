
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiGridRegression4CheckIn = require("XUi/XUiRegression4/XUiGrid/XUiGridRegression4CheckIn")

---@class XUiPanelRegression4CheckIn: XUiNode
local XUiPanelRegression4CheckIn = XClass(XUiNode, "XUiPanelRegression4CheckIn")

local TeamMemberCount = 3

local SpineAnimEnable = "Enable"
local SpineAnimLoop = "Loop"

local TeamMemberConfig = {
    { NodeName = "V49Ui_Regression_Role3", DisableAnim = "Role_3_DisEnable" },
    { NodeName = "V49Ui_Regression_Role2", DisableAnim = "Role_2_DisEnable" },
    { NodeName = "V49Ui_Regression_Role1", DisableAnim = "Role_1_DisEnable" },
}

function XUiPanelRegression4CheckIn:OnStart()
    self.RootUi = self.Parent
    self.ViewModel = self._Control:GetMainViewModel()
    self:InitCb()
    self:InitUi()
end

function XUiPanelRegression4CheckIn:OnEnable()
    self:RefreshView()
    self:PlayTeamMemberEnable()
end

function XUiPanelRegression4CheckIn:InitCb()
    self.BtnPlot:AddEventListener(handler(self, self.OnBtnPlotClick))
    self.BtnGift:AddEventListener(handler(self, self.OnBtnGiftClick))
end

function XUiPanelRegression4CheckIn:InitUi()
    self.DynamicTable = XDynamicTableNormal.New(self.PanelTaskDailyList)
    self.DynamicTable:SetProxy(XUiGridRegression4CheckIn, self)
    self.DynamicTable:SetDelegate(self)
    self.GridDaily.gameObject:SetActiveEx(false)
    self:InitTeamMembers()
end

--- 灰鸦小队彩蛋：点击小人播放躲开动画后回到循环，各成员独立
function XUiPanelRegression4CheckIn:InitTeamMembers()
    self.TeamMemberSpines = {}
    for i = 1, TeamMemberCount do
        local btn = self["BtnMember" .. string.format("%02d", i)]
        if btn and not XTool.UObjIsNil(btn) then
            local roleTf = btn.transform:Find(TeamMemberConfig[i].NodeName)
            if roleTf then
                self.TeamMemberSpines[i] = roleTf:GetComponentInChildren(typeof(CS.Spine.Unity.SkeletonGraphic))
            end
            btn:AddEventListener(handler(self, self["OnBtnMember" .. i .. "Click"]))
        end
    end
end

function XUiPanelRegression4CheckIn:PlayTeamMemberEnable()
    for i = 1, TeamMemberCount do
        self:PlayTeamMemberAnim(i, SpineAnimEnable)
    end
end

function XUiPanelRegression4CheckIn:OnBtnMember1Click()
    self:HideTeamMember(1)
end

function XUiPanelRegression4CheckIn:OnBtnMember2Click()
    self:HideTeamMember(2)
end

function XUiPanelRegression4CheckIn:OnBtnMember3Click()
    self:HideTeamMember(3)
end

function XUiPanelRegression4CheckIn:HideTeamMember(index)
    self:PlayTeamMemberAnim(index, TeamMemberConfig[index].DisableAnim)
end

function XUiPanelRegression4CheckIn:PlayTeamMemberAnim(index, animName)
    local spine = self.TeamMemberSpines and self.TeamMemberSpines[index]
    if not spine or XTool.UObjIsNil(spine) then
        return
    end
    local animState = spine.AnimationState
    animState:SetAnimation(0, animName, false)
    animState:AddAnimation(0, SpineAnimLoop, true, 0)
end

function XUiPanelRegression4CheckIn:RefreshView()
    if not self._Control:CheckSignLocalRedPointData() then
        self._Control:MarkSignLocalRedPointData()
    end
    self:SetupDynamicTable()
    self:UpdateTime()
end

function XUiPanelRegression4CheckIn:SetupDynamicTable()
    local signViewModel = self.ViewModel:GetSignViewModel()
    self.SignList = signViewModel:GetSignInfos()
    self.DynamicTable:SetDataSource(self.SignList)
    self.DynamicTable:ReloadDataSync(1)
end

function XUiPanelRegression4CheckIn:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self.SignList[index])
    end
end

--- 回归剧情重播
function XUiPanelRegression4CheckIn:OnBtnPlotClick()
    XDataCenter.MovieManager.PlayMovie(self.ViewModel:GetStoryId())
end

--- 回归赠礼
function XUiPanelRegression4CheckIn:OnBtnGiftClick()
    local rewardId = self._Control:GetTriggerRewardId(self.ViewModel:GetProperty("_Id"))
    local rewardList = XRewardManager.GetRewardList(rewardId)
    if XTool.IsTableEmpty(rewardList) then
        return
    end
    XLuaUiManager.Open("UiRegression4TipReward", rewardList)
end

--- 领取当前页所有可领取的签到奖励（协议仅支持单个领取，循环请求；每个请求各自弹一次获得弹窗）
function XUiPanelRegression4CheckIn:RequestAllCanReceive()
    local signViewModel = self.ViewModel:GetSignViewModel()
    local signInfos = self.SignList or signViewModel:GetSignInfos()
    local cb = handler(self, self.RefreshGrids)
    for _, signData in ipairs(signInfos) do
        if not signViewModel:CheckIsReceive(signData.Id) and signViewModel:CheckIsSign(signData.Days) then
            self._Control:RequestSignIn(signData.Id, cb)
        end
    end
end

function XUiPanelRegression4CheckIn:RefreshGrids()
    for index, grid in pairs(self.DynamicTable:GetGrids()) do
        grid:Refresh(self.SignList[index])
    end
end

function XUiPanelRegression4CheckIn:UpdateTime()
end

return XUiPanelRegression4CheckIn
