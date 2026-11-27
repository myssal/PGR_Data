local XUiDlcRelinkGridCommon = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkGridCommon")
local XUiGridDlcRelinkShowDrop = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkShowDrop")

---@class XUiPanelDlcRelinkChooseModeFightDetail : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkChooseModeFight
---@field VideoPlayer XVideoPlayerUGUI
local XUiPanelDlcRelinkChooseModeFightDetail = XClass(XUiNode, "XUiPanelDlcRelinkChooseModeFightDetail")

function XUiPanelDlcRelinkChooseModeFightDetail:OnStart()
    self.GridTag.gameObject:SetActiveEx(false)
    self.GridDot.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)
    self.GridDrop.gameObject:SetActiveEx(false)

    self:RegisterUiEvents()

    ---@type UiObject[]
    self.TagGridList = {}
    ---@type UiObject[]
    self.DotGridList = {}
    ---@type XUiDlcRelinkGridCommon[]
    self.RewardGridList = {}
    ---@type XUiGridDlcRelinkShowDrop[]
    self.DropGridList = {}

    self.SkillCount = 0
    self.CurSelectSkillIdIndex = 1
    self.CurSkillIds = {}
end

function XUiPanelDlcRelinkChooseModeFightDetail:OnDisable()
    self:StopVideo()
end

-- 刷新详情
---@param levelId number 关卡Id
function XUiPanelDlcRelinkChooseModeFightDetail:Refresh(levelId)
    self.LevelId = levelId

    self.TxtTitle.text = self._Control:GetLevelName(levelId)
    self.CurSelectSkillIdIndex = 1

    self:RefreshSkills()
    self:RefreshRewardUpNum()
    self:RefreshTime()
    self:RefreshReward()
end

--region boss技能
function XUiPanelDlcRelinkChooseModeFightDetail:RefreshSkills()
    self.CurSkillIds = self._Control:GetLevelSkills(self.LevelId)
    self.SkillCount = #self.CurSkillIds

    if self.SkillCount == 0 then
        self.CurSelectSkillIdIndex = 0
        self:_ApplySkillSelection()
        return
    end

    if self.CurSelectSkillIdIndex < 1 or self.CurSelectSkillIdIndex > self.SkillCount then
        self.CurSelectSkillIdIndex = 1
    end
    self:_ApplySkillSelection()
end

function XUiPanelDlcRelinkChooseModeFightDetail:_SetSkillIndex(index)
    if self.SkillCount <= 0 then
        self.CurSelectSkillIdIndex = 0
        return
    end
    if index < 1 then
        index = self.SkillCount
    elseif index > self.SkillCount then
        index = 1
    end
    self.CurSelectSkillIdIndex = index
end

function XUiPanelDlcRelinkChooseModeFightDetail:_ApplySkillSelection()
    local skillId = self.CurSkillIds[self.CurSelectSkillIdIndex]
    if not skillId then
        self.TxtDesc.text = ""
        self.Txt.text = ""
        self:RefreshTags(nil)
        self:RefreshVideos(nil)
        return
    end
    self.TxtDesc.text = self._Control:GetBossSkillDescDesc(skillId)
    self:RefreshTags(skillId)
    self:RefreshVideos(skillId)
end

function XUiPanelDlcRelinkChooseModeFightDetail:RefreshTags(skillId)
    local tags = {}
    if skillId then
        tags = self._Control:GetBossSkillDescTags(skillId)
    end
    local tagCount = #tags
    self.ListTag.gameObject:SetActiveEx(tagCount > 0)
    for index = 1, tagCount do
        local grid = self.TagGridList[index]
        if not grid then
            grid = XUiHelper.Instantiate(self.GridTag, self.ListTag)
            self.TagGridList[index] = grid
        end
        grid.gameObject:SetActiveEx(true)
        grid:GetObject("TxtTag").text = tags[index]
    end
    for index = tagCount + 1, #self.TagGridList do
        self.TagGridList[index].gameObject:SetActiveEx(false)
    end
end

function XUiPanelDlcRelinkChooseModeFightDetail:RefreshVideos(skillId)
    self.VideoPlayerGroup.gameObject:SetActiveEx(self.SkillCount > 0)
    if self.SkillCount == 0 then
        self:RefreshVideoBtn()
        return
    end
    self:RefreshDot()
    self:RefreshVideoBtn()
    self:PlaySelectedVideo(skillId)
end

function XUiPanelDlcRelinkChooseModeFightDetail:RefreshDot()
    self.PanelDot.gameObject:SetActiveEx(self.SkillCount > 0)
    for index = 1, self.SkillCount do
        local grid = self.DotGridList[index]
        if not grid then
            grid = XUiHelper.Instantiate(self.GridDot, self.PanelDot)
            self.DotGridList[index] = grid
        end
        grid.gameObject:SetActiveEx(true)
        grid:GetObject("ImgOff").gameObject:SetActiveEx(self.CurSelectSkillIdIndex ~= index)
        grid:GetObject("ImgOn").gameObject:SetActiveEx(self.CurSelectSkillIdIndex == index)
    end
    for index = self.SkillCount + 1, #self.DotGridList do
        self.DotGridList[index].gameObject:SetActiveEx(false)
    end
end

function XUiPanelDlcRelinkChooseModeFightDetail:RefreshVideoBtn()
    local hasMultiple = self.SkillCount > 1
    self.BtnLeft.gameObject:SetActiveEx(hasMultiple)
    self.BtnRight.gameObject:SetActiveEx(hasMultiple)
end

function XUiPanelDlcRelinkChooseModeFightDetail:PlaySelectedVideo(skillId)
    if not skillId then
        self:StopVideo()
        return
    end
    self.Txt.text = self._Control:GetBossSkillDescName(skillId)
    self:PlayVideo(self._Control:GetBossSkillDescVideoConfigId(skillId))
end

function XUiPanelDlcRelinkChooseModeFightDetail:PlayVideo(videoConfigId)
    if not self.VideoPlayer then
        return
    end
    if not XTool.IsNumberValid(videoConfigId) then
        self.VideoPlayer.gameObject:SetActiveEx(false)
        return
    end
    self.VideoPlayer.gameObject:SetActiveEx(true)
    self.VideoPlayer:SetInfoByVideoId(videoConfigId)
    self.VideoPlayer:RePlay()
end

function XUiPanelDlcRelinkChooseModeFightDetail:StopVideo()
    if self.VideoPlayer then
        self.VideoPlayer:Stop()
        self.VideoPlayer.gameObject:SetActiveEx(false)
    end
end
--endregion

--region 收益提升次数
function XUiPanelDlcRelinkChooseModeFightDetail:RefreshRewardUpNum()
    if not self._Control:IsCasualDropUpActive(self.LevelId) then
        self.PanelRewardUpNum.gameObject:SetActiveEx(false)
        return
    end
    local maxTimes = self._Control:GetCasualDropUpTimes()
    local usedTimes = self._Control:GetDropUpTimesUsed(false)
    local remain = math.max(maxTimes - usedTimes, 0)
    self.PanelRewardUpNum.gameObject:SetActiveEx(remain > 0)
    if remain > 0 then
        self.TxtProfit.text = string.format(self._Control:GetClientConfig("CasualDropUpTimesDesc"), remain, maxTimes)
    end
end
--endregion

--region 最佳时间
function XUiPanelDlcRelinkChooseModeFightDetail:RefreshTime()
    if not self.PanelTxt then
        return
    end
    local isPass = self._Control:CheckLevelPassed(self.LevelId)
    if isPass then
        local finishTime = self._Control:GetLevelFinishTime(self.LevelId)
        self.TxtTime.text = XUiHelper.GetTime(finishTime, XUiHelper.TimeFormatType.DAY_HOUR)
    else
        self.TxtTime.text = "00:00:00"
    end
end
--endregion

--region 奖励展示
function XUiPanelDlcRelinkChooseModeFightDetail:RefreshReward()
    local isPass = self._Control:CheckLevelPassed(self.LevelId)
    local rewardGoods, showRewardIds
    if isPass then
        rewardGoods, showRewardIds = self._Control:GetShowLevelRewardGoods(self.LevelId)
    else
        rewardGoods, showRewardIds = self._Control:GetShowLevelFirstRewardGoods(self.LevelId)
    end
    local rewardCount = #rewardGoods
    local showRewardCount = #showRewardIds
    self.ListReward.gameObject:SetActiveEx(rewardCount > 0 or showRewardCount > 0)
    if rewardCount == 0 and showRewardCount == 0 then
        return
    end

    -- 常规奖励
    for index = 1, rewardCount do
        local grid = self.RewardGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridReward, self.ListReward)
            grid = XUiDlcRelinkGridCommon.New(self.Parent.Parent, go)
            self.RewardGridList[index] = grid
        end
        grid:Refresh(rewardGoods[index])
        -- 首通标识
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

    -- 展示掉落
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
function XUiPanelDlcRelinkChooseModeFightDetail:RegisterUiEvents()
    self.BtnLeft:AddEventListener(handler(self, self.OnBtnLeftClick))
    self.BtnRight:AddEventListener(handler(self, self.OnBtnRightClick))
    self.BtnRewardInfo:AddEventListener(handler(self, self.OnBtnRewardInfoClick))
    self.BtnNumInfo:AddEventListener(handler(self, self.OnBtnNumInfoClick))
    self.BtnConfirm:AddEventListener(handler(self, self.OnBtnConfirmClick))
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiPanelDlcRelinkChooseModeFightDetail:OnBtnLeftClick()
    if self.SkillCount <= 0 then
        return
    end
    self:_SetSkillIndex(self.CurSelectSkillIdIndex - 1)
    self:_ApplySkillSelection()
end

function XUiPanelDlcRelinkChooseModeFightDetail:OnBtnRightClick()
    if self.SkillCount <= 0 then
        return
    end
    self:_SetSkillIndex(self.CurSelectSkillIdIndex + 1)
    self:_ApplySkillSelection()
end

-- 掉落详情弹窗入口
function XUiPanelDlcRelinkChooseModeFightDetail:OnBtnRewardInfoClick()
    if not XTool.IsNumberValid(self.LevelId) then
        return
    end
    local isPass = self._Control:CheckLevelPassed(self.LevelId)
    XLuaUiManager.Open("UiDlcRelinkPopupRewardDetail", self.LevelId, not isPass)
end

---@return XUiDlcRelinkChooseMode
function XUiPanelDlcRelinkChooseModeFightDetail:GetChooseMode()
    if self.Parent and self.Parent.Parent then
        return self.Parent.Parent
    end
    return nil
end

function XUiPanelDlcRelinkChooseModeFightDetail:OnBtnNumInfoClick()
    if self.Parent and self.Parent.OnShowProfitUpgradeDetail then
        self.Parent:OnShowProfitUpgradeDetail(self.PanelRewardUpNum.transform)
    end
end

-- 确认选关
function XUiPanelDlcRelinkChooseModeFightDetail:OnBtnConfirmClick()
    local chooseMode = self:GetChooseMode()
    if chooseMode and chooseMode.ConfirmSelectLevelIds then
        chooseMode:ConfirmSelectLevelIds({ self.LevelId }, XEnumConst.DlcRelink.RoomSubMode.Casual)
    end
end

-- 关闭详情
function XUiPanelDlcRelinkChooseModeFightDetail:OnBtnCloseClick()
    if self.Parent and self.Parent.CancelSelectLevel then
        self.Parent:CancelSelectLevel()
    end
end
--endregion

return XUiPanelDlcRelinkChooseModeFightDetail
