local XUiPanelDlcRelinkChooseModeFight = require("XUi/XUiDlcRelink/Room/ChooseMode/Panel/XUiPanelDlcRelinkChooseModeFight")
local XUiPanelDlcRelinkChooseModeConsecutiveFight = require("XUi/XUiDlcRelink/Room/ChooseMode/Panel/XUiPanelDlcRelinkChooseModeConsecutiveFight")
local XUiPanelDlcRelinkChooseModeTraining = require("XUi/XUiDlcRelink/Room/ChooseMode/Panel/XUiPanelDlcRelinkChooseModeTraining")

---@class XUiDlcRelinkChooseMode : XLuaUi
---@field private _Control XDlcRelinkControl
---@field PanelBtnGroup XUiButtonGroup
local XUiDlcRelinkChooseMode = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkChooseMode")

-- 页签：1常规 2排位连战 3训练
local TabIndex = { Fight = 1, ConsecutiveFight = 2, Training = 3 }

function XUiDlcRelinkChooseMode:OnAwake()
    self:RegisterUiEvents()
end

function XUiDlcRelinkChooseMode:OnStart()
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)
    self:InitBtnTab()
end

function XUiDlcRelinkChooseMode:OnEnable()
    local index = self:GetDefaultTabIndex()
    self.PanelBtnGroup:SelectIndex(index)
    if not self._Control:CheckFinalRankingIsOpen() then
        self.BtnConsecutiveFight:SetDisable(true)
    end
end

--region 默认页签
function XUiDlcRelinkChooseMode:GetDefaultTabIndex()
    local subMode = self._Control:GetCurrentRoomSubMode()
    if subMode == XEnumConst.DlcRelink.RoomSubMode.Rank and self._Control:CheckFinalRankingIsOpen() then
        return TabIndex.ConsecutiveFight
    end
    if subMode == XEnumConst.DlcRelink.RoomSubMode.Training then
        return TabIndex.Training
    end
    return TabIndex.Fight
end
--endregion

--region 页签面板
function XUiDlcRelinkChooseMode:InitBtnTab()
    local btnTabList = { self.BtnFight, self.BtnConsecutiveFight, self.BtnTraining }
    self.PanelBtnGroup:Init(btnTabList, handler(self, self.OnBtnTabClick))
end

function XUiDlcRelinkChooseMode:OnBtnTabClick(index)
    if self.CurTabIndex == index then
        return
    end

    if index == TabIndex.ConsecutiveFight then
        local isOpen, tip = self._Control:CheckFinalRankingIsOpen()
        if not isOpen then
            self._Control:OpenCommonTipMsg(tip)
            self.PanelBtnGroup:SelectIndex(self.CurTabIndex)
            return
        end
    end

    self.CurTabIndex = index
    self:ClosePanelFight()
    self:ClosePanelConsecutiveFight()
    self:ClosePanelTraining()

    if index == TabIndex.Fight then
        self:RefreshPanelFight()
    elseif index == TabIndex.ConsecutiveFight then
        self:RefreshPanelConsecutiveFight()
    elseif index == TabIndex.Training then
        self:RefreshPanelTraining()
    end
end

function XUiDlcRelinkChooseMode:RefreshPanelFight()
    if not self.PanelFightNode then
        ---@type XUiPanelDlcRelinkChooseModeFight
        self.PanelFightNode = XUiPanelDlcRelinkChooseModeFight.New(self.PanelFight, self)
    end
    self.PanelFightNode:Open()
    self.PanelFightNode:Refresh()
end

function XUiDlcRelinkChooseMode:ClosePanelFight()
    if self.PanelFightNode then
        self.PanelFightNode:Close()
    else
        self.PanelFight.gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkChooseMode:RefreshPanelConsecutiveFight()
    if not self.PanelConsecutiveFightNode then
        ---@type XUiPanelDlcRelinkChooseModeConsecutiveFight
        self.PanelConsecutiveFightNode = XUiPanelDlcRelinkChooseModeConsecutiveFight.New(self.PanelConsecutiveFight, self)
    end
    self.PanelConsecutiveFightNode:Open()
    self.PanelConsecutiveFightNode:Refresh()
end

function XUiDlcRelinkChooseMode:ClosePanelConsecutiveFight()
    if self.PanelConsecutiveFightNode then
        self.PanelConsecutiveFightNode:Close()
    else
        self.PanelConsecutiveFight.gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkChooseMode:RefreshPanelTraining()
    if not self.PanelTrainingNode then
        ---@type XUiPanelDlcRelinkChooseModeTraining
        self.PanelTrainingNode = XUiPanelDlcRelinkChooseModeTraining.New(self.PanelTraining, self)
    end
    self.PanelTrainingNode:Open()
    self.PanelTrainingNode:Refresh()
end

function XUiDlcRelinkChooseMode:ClosePanelTraining()
    if self.PanelTrainingNode then
        self.PanelTrainingNode:Close()
    else
        self.PanelTraining.gameObject:SetActiveEx(false)
    end
end
--endregion

--region 确认选关
-- 确认关卡列表
function XUiDlcRelinkChooseMode:ConfirmSelectLevelIds(levelIds, subMode)
    if XMVCA.XDlcRoom:IsMatching() then
        self._Control:OpenCommonTipCode(XCode.MatchPlayerIsMatching)
        return
    end

    -- 在房间内时仅非备战流程中的队长可操作
    local isInRoom = XMVCA.XDlcRoom:IsInRoom()
    if isInRoom then
        if self._Control:IsInPrepProcess() then
            return
        end
        ---@type XDlcTeam
        local team = XMVCA.XDlcRoom:GetTeam()
        if not team or not team:IsSelfLeader() then
            self:Close()
            return
        end
    end

    if isInRoom then
        self._Control:RequestSetMatchSubMode(subMode, levelIds, function()
            self:Close()
        end)
    else
        self._Control:RequestCreateRoomAndSetMatchSubMode(subMode, levelIds)
    end
end
--endregion

--region 按钮事件
function XUiDlcRelinkChooseMode:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self:BindHelpBtn(self.BtnHelp, self._Control:GetClientConfig("HelpKey"))
end

function XUiDlcRelinkChooseMode:OnBtnBackClick()
    self:Close()
end
--endregion

return XUiDlcRelinkChooseMode
