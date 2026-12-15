local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

---@class XUiGachaAlpha700StageDetail : XLuaUi
local XUiGachaAlpha700StageDetail = XLuaUiManager.Register(XLuaUi, "UiGachaAlpha700StageDetail")

function XUiGachaAlpha700StageDetail:OnAwake()
    self._RewardGrids = {}
    self:RegisterClickEvent(self.BtnMask, self.Close)
    self:RegisterClickEvent(self.BtnEnter, self.OnBtnEnterClick)
    self.BtnAutoFight.gameObject:SetActiveEx(false)
    self.GridRewards.gameObject:SetActiveEx(false)
end

---@param stageId number
---@param onEnter fun(stageId:number) 关卡条件、进入及剧情回刷仍由本期线路页负责。
function XUiGachaAlpha700StageDetail:OnStart(stageId, onEnter)
    self._StageId = stageId
    self._StageConfig = XDataCenter.FubenManager.GetStageCfg(stageId)
    self._OnEnter = onEnter
    self._Entering = false
end

function XUiGachaAlpha700StageDetail:OnEnable()
    local config = self._StageConfig
    self.TxtStoryName.text = config.Name
    self.TxtStoryDec.text = config.Description
    self.RImgStory:SetRawImage(config.Icon)
    local voiceTip = XMVCA.XFuben:GetStageVoiceTip()[self._StageId]
    self.PanelSound.gameObject:SetActiveEx(voiceTip ~= nil)
    self.TextSound.text = voiceTip and voiceTip.Text or ""
    local isFight = config.StageType == XDataCenter.FubenFestivalActivityManager.StageFuben
    self.BtnEnter:SetNameByGroup(0, XUiHelper.GetText(isFight and "StartFight" or "StartPlay"))
    self:RefreshRewards()
end

function XUiGachaAlpha700StageDetail:RefreshRewards()
    local rewardId = self._StageConfig.FirstRewardShow
    local hasReward = XTool.IsNumberValid(rewardId)
    self.PanelReward.gameObject:SetActiveEx(hasReward)
    local rewards = hasReward and XRewardManager.GetRewardList(rewardId) or {}
    local stageInfo = XDataCenter.FubenManager.GetStageInfo(self._StageId)
    for index, reward in ipairs(rewards) do
        local grid = self._RewardGrids[index]
        if not grid then
            local ui = XUiHelper.Instantiate(self.GridRewards, self.GridRewards.parent)
            grid = XUiGridCommon.New(self, ui)
            grid:SetCustomItemTip(function(data, hideSkipBtn, rootUiName, lackNum)
                XLuaUiManager.Open("UiGachaAlpha700Tip", data, hideSkipBtn, rootUiName, lackNum)
            end)
            self._RewardGrids[index] = grid
        end
        grid:Refresh(reward)
        grid:SetReceived(stageInfo.Passed)
        grid.GameObject:SetActiveEx(true)
    end
    for index = #rewards + 1, #self._RewardGrids do
        self._RewardGrids[index].GameObject:SetActiveEx(false)
    end
end

function XUiGachaAlpha700StageDetail:OnDestroy()
    self._OnEnter = nil
end

function XUiGachaAlpha700StageDetail:OnBtnEnterClick()
    if self._Entering then
        return
    end
    self._Entering = true
    local onEnter = self._OnEnter
    self:Close()
    onEnter(self._StageId)
end

return XUiGachaAlpha700StageDetail
