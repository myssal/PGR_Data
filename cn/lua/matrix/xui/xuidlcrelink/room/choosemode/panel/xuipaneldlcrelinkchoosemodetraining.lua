local XUiDlcRelinkGridCommon = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkGridCommon")
local XUiGridDlcRelinkChooseModeBossLayout = require("XUi/XUiDlcRelink/Room/ChooseMode/Grid/XUiGridDlcRelinkChooseModeBossLayout")
local XUiGridDlcRelinkShowDrop = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkShowDrop")

---@class XUiPanelDlcRelinkChooseModeTraining : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkChooseMode
local XUiPanelDlcRelinkChooseModeTraining = XClass(XUiNode, "XUiPanelDlcRelinkChooseModeTraining")

function XUiPanelDlcRelinkChooseModeTraining:OnStart()
    self.GridBossLayout.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)
    self.GridDrop.gameObject:SetActiveEx(false)
    self.BtnConfirm:AddEventListener(handler(self, self.OnBtnConfirmClick))

    ---@type XUiGridDlcRelinkChooseModeBossLayout[]
    self.LayoutGridList = {}
    ---@type XUiDlcRelinkGridCommon[]
    self.RewardGridList = {}
    ---@type XUiGridDlcRelinkShowDrop[]
    self.DropGridList = {}

    self.CurSelectLevelId = 0
end

function XUiPanelDlcRelinkChooseModeTraining:Refresh()
    self:SyncSelectLevelId()
    if XTool.IsNumberValid(self.CurSelectLevelId) then
        self._Control:RecordLevelViewed(self.CurSelectLevelId)
    end
    self:RefreshBossLayout()
    self:RefreshSelectState()
    self:RefreshDetail()
end

--region 默认选中
function XUiPanelDlcRelinkChooseModeTraining:SyncSelectLevelId()
    local curLevelId = 0
    if self._Control:IsTrainingRoomSubMode() then
        local levelIds = self._Control:GetCurrentSelectLevelIds()
        curLevelId = levelIds and levelIds[1] or 0
    end
    if XTool.IsNumberValid(curLevelId) then
        self.CurSelectLevelId = curLevelId
        return
    end
    -- 默认选中训练关（无则教学关）
    local trainingId = self._Control:GetTrainingLevelId()
    self.CurSelectLevelId = XTool.IsNumberValid(trainingId) and trainingId or self._Control:GetTeachingLevelId()
end
--endregion

--region 训练关列表
function XUiPanelDlcRelinkChooseModeTraining:RefreshBossLayout()
    local chapterIds = self._Control:GetActivityTrainingChapterIds()
    if XTool.IsTableEmpty(chapterIds) then
        return
    end
    for index, chapterId in ipairs(chapterIds) do
        local grid = self.LayoutGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridBossLayout, self.Content)
            grid = XUiGridDlcRelinkChooseModeBossLayout.New(go, self)
            self.LayoutGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(chapterId)
    end
    for index = #chapterIds + 1, #self.LayoutGridList do
        local grid = self.LayoutGridList[index]
        if grid then
            grid:Close()
        end
    end
end

---@param grid XUiGridDlcRelinkChooseModeBoss
function XUiPanelDlcRelinkChooseModeTraining:OnBossGridClick(grid)
    local levelId = grid:GetLevelId()
    -- 未解锁提示
    local isUnlock, desc = self._Control:CheckLevelUnlock(levelId)
    if not isUnlock then
        self._Control:OpenCommonTipMsg(desc)
        return
    end
    if self.CurSelectLevelId == levelId then
        return
    end
    self.CurSelectLevelId = levelId
    self:RefreshSelectState()
    self:RefreshDetail()
    -- 记录关卡点击
    self._Control:RecordLevelViewed(levelId)
    -- 刷新红点
    grid:RefreshRedPoint()
end

function XUiPanelDlcRelinkChooseModeTraining:RefreshSelectState()
    for _, layoutNode in pairs(self.LayoutGridList) do
        layoutNode:SetSelect({ self.CurSelectLevelId }, false)
    end
end
--endregion

--region 训练关详情
function XUiPanelDlcRelinkChooseModeTraining:RefreshDetail()
    self.TxtTitle.text = self._Control:GetLevelName(self.CurSelectLevelId)
    self.PlayBanner:SetRawImageEx(self._Control:GetLevelTutorialImage(self.CurSelectLevelId))
    self.TxtDesc.text = self._Control:GetLevelTutorialDesc(self.CurSelectLevelId)
    self:RefreshReward()
end

function XUiPanelDlcRelinkChooseModeTraining:RefreshReward()
    local isPass = self._Control:CheckLevelPassed(self.CurSelectLevelId)
    local rewardGoods, showRewardIds
    if isPass then
        rewardGoods, showRewardIds = self._Control:GetShowLevelRewardGoods(self.CurSelectLevelId)
    else
        rewardGoods, showRewardIds = self._Control:GetShowLevelFirstRewardGoods(self.CurSelectLevelId)
    end
    local rewardCount = #rewardGoods
    local showRewardCount = #showRewardIds
    -- 若无则不显示
    self.ListReward.gameObject:SetActiveEx(rewardCount > 0 or showRewardCount > 0)
    self.PanelRewardTitle.gameObject:SetActiveEx(rewardCount > 0 or showRewardCount > 0)
    if rewardCount == 0 and showRewardCount == 0 then
        return
    end

    for index = 1, rewardCount do
        local grid = self.RewardGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridReward, self.ListReward)
            grid = XUiDlcRelinkGridCommon.New(self.Parent, go)
            self.RewardGridList[index] = grid
        end
        grid:Refresh(rewardGoods[index])
        grid:SetImgClear(not isPass)
        grid.GameObject:SetActiveEx(true)
        grid.Transform:SetAsLastSibling()
    end
    for index = rewardCount + 1, #self.RewardGridList do
        local grid = self.RewardGridList[index]
        if grid then
            grid.GameObject:SetActiveEx(false)
        end
    end

    for index = 1, showRewardCount do
        local grid = self.DropGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridDrop, self.ListReward)
            grid = XUiGridDlcRelinkShowDrop.New(go, self)
            self.DropGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(showRewardIds[index], not isPass)
        grid.Transform:SetAsLastSibling()
    end
    for index = showRewardCount + 1, #self.DropGridList do
        local grid = self.DropGridList[index]
        if grid then
            grid:Close()
        end
    end
end
--endregion

--region 按钮相关
function XUiPanelDlcRelinkChooseModeTraining:OnBtnConfirmClick()
    if not XTool.IsNumberValid(self.CurSelectLevelId) then
        return
    end

    if XMVCA.XDlcRoom:IsMatching() then
        self._Control:OpenCommonTipCode(XCode.MatchPlayerIsMatching)
        return
    end

    local isNeedQuit = false
    if XMVCA.XDlcRoom:IsInRoom() then
        --房间内有其他玩家时，无法选择训练关\教学关
        local team = XMVCA.XDlcRoom:GetTeam()
        if team and team:GetMemberAmount() > 1 then
            self._Control:OpenCommonTipText("SelectTrainingTip")
            return
        end
        --房间为空时，自动退出房间回到单人
        isNeedQuit = true
    end

    self._Control:SetCurrentSelectLevelIds({ self.CurSelectLevelId })

    if isNeedQuit then
        XMVCA.XDlcRoom:Quit(function()
            self.Parent:Close()
        end)
    else
        self.Parent:Close()
    end
end
--endregion

return XUiPanelDlcRelinkChooseModeTraining
