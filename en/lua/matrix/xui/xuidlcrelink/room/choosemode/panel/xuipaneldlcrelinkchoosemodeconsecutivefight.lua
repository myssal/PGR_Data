local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiGridDlcRelinkShowDrop = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkShowDrop")
---@class XUiPanelDlcRelinkChooseModeConsecutiveFight : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkChooseMode
local XUiPanelDlcRelinkChooseModeConsecutiveFight = XClass(XUiNode, "XUiPanelDlcRelinkChooseModeConsecutiveFight")

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnStart()
    self.GridReward.gameObject:SetActiveEx(false)
    self.GridDrop.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    ---@type XUiGridDlcRelinkShowDrop[]
    self.DropGridList = {}

    self.FinalRankingId = 0
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnEnable()
    self:Refresh()
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnDisable()
    XUiDlcRelinkBubbleTip.HidePanel(self.PanelProfitUpgradeDetail)
    XUiDlcRelinkBubbleTip.HidePanel(self.PanelShieldDetail)
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_FINAL_RANKING_DATA_CHANGE,
    }
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnNotify(event)
    if event == XEventId.EVENT_DLC_RELINK_FINAL_RANKING_DATA_CHANGE then
        self:Refresh()
    end
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:Refresh()
    self.FinalRankingId = self._Control:GetFinalRankingId()
    self:RefreshRank()
    self:RefreshRewardUpNum()
    self:RefreshReward()
end

--region 详情
function XUiPanelDlcRelinkChooseModeConsecutiveFight:RefreshRank()
    -- 图标
    local rankIcon = self._Control:GetFinalRankingIcon(self.FinalRankingId)
    self.ImgRankIcon:SetSprite(rankIcon)
    -- 积分：显示当前积分 / 本段最高积分。
    local curRankScore = self._Control:GetFinalRankingScore()
    local nextRankScore = self._Control:GetFinalRankingRankScore(self.FinalRankingId + 1, true)

    local maxScore
    if nextRankScore > 0 then
        maxScore = nextRankScore - 1
    else
        -- 最高段位直接使用配置的积分上限。
        maxScore = self._Control:GetFinalRankingScoreUpperLimit()
    end

    self.TxtRankScore.text = XUiHelper.FormatText("{0}/{1}", curRankScore, maxScore)
    -- 盾牌及已展开的保护说明。
    local shieldCount = self._Control:GetFinalRankingProtectNum()
    local hasShield = shieldCount > 0
    self.BtnDowngrade.gameObject:SetActiveEx(hasShield)

    if not hasShield then
        -- 次数耗尽，盾牌和说明一起收起。
        XUiDlcRelinkBubbleTip.HidePanel(self.PanelShieldDetail)
    elseif self.PanelShieldDetail.gameObject.activeSelf then
        -- 说明已经展开时，重新读取次数并刷新内容。
        self:OnShowShieldDetail(self.BtnDowngrade.transform)
    end
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:RefreshRewardUpNum()
    local curCount = self._Control:GetDropUpTimesUsed(true)
    local maxCount = self._Control:GetFinalRankDropUpTimes()
    local remain = math.max(maxCount - curCount, 0)
    self.PanelRewardUpNum.gameObject:SetActiveEx(remain > 0)
    if remain > 0 then
        self.TxtProfit.text = string.format(self._Control:GetClientConfig("FinalRankingDropUpDesc"), remain, maxCount)
    end
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:RefreshReward()
    local showDropIds = self._Control:GetShowFinalRankingRewardGoods(self.FinalRankingId)

    local showCount = #showDropIds
    self.ListReward.gameObject:SetActiveEx(showCount > 0)
    if showCount == 0 then
        return
    end

    for index = 1, showCount do
        local grid = self.DropGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridDrop, self.ListReward)
            grid = XUiGridDlcRelinkShowDrop.New(go, self)
            self.DropGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(showDropIds[index], false)
        grid.Transform:SetAsLastSibling()
    end
    for index = showCount + 1, #self.DropGridList do
        local grid = self.DropGridList[index]
        if grid then
            grid:Close()
        end
    end
end
--endregion

--region 气泡详情
---@param targetTransform UnityEngine.RectTransform
function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnShowShieldDetail(targetTransform)
    local shieldCount = self._Control:GetFinalRankingProtectNum()
    self.PanelShieldDetail:GetObject("TxtTitle").text = string.format(self._Control:GetClientConfig("FinalRankingProtectDesc"), shieldCount)
    XUiDlcRelinkBubbleTip.ShowFloat(self.PanelShieldDetail, targetTransform, XUiDlcRelinkBubbleTip.Corner.TopRight)
end

---@param targetTransform UnityEngine.RectTransform
function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnShowProfitUpgradeDetail(targetTransform)
    local title = self._Control:GetClientConfig("ChooseModeProfitUpgradeDetail", 1)
    local desc = self._Control:GetClientConfig("ChooseModeProfitUpgradeDetail", 2)
    self.PanelProfitUpgradeDetail:GetObject("TxtName").text = title
    self.PanelProfitUpgradeDetail:GetObject("TxtDesc").text = XUiHelper.ReplaceTextNewLine(desc)
    XUiDlcRelinkBubbleTip.ShowFloat(self.PanelProfitUpgradeDetail, targetTransform)
end
--endregion

--region 按钮相关
function XUiPanelDlcRelinkChooseModeConsecutiveFight:RegisterUiEvents()
    self.BtnDowngrade:AddEventListener(handler(self, self.OnBtnDowngradeClick))
    self.BtnRankInfo:AddEventListener(handler(self, self.OnBtnRankInfoClick))
    self.BtnNumInfo:AddEventListener(handler(self, self.OnBtnNumInfoClick))
    self.BtnRewardInfo:AddEventListener(handler(self, self.OnBtnRewardInfoClick))
    self.BtnConfirm:AddEventListener(handler(self, self.OnBtnConfirmClick))
    XUiDlcRelinkBubbleTip.InitPanel(self.PanelShieldDetail)
    XUiDlcRelinkBubbleTip.InitPanel(self.PanelProfitUpgradeDetail)
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnBtnDowngradeClick()
    self:OnShowShieldDetail(self.BtnDowngrade.transform)
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnBtnRankInfoClick()
    XLuaUiManager.Open("UiDlcRelinkRankPopup")
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnBtnNumInfoClick()
    self:OnShowProfitUpgradeDetail(self.PanelRewardUpNum.transform)
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnBtnRewardInfoClick()
    XLuaUiManager.Open("UiDlcRelinkPopupRewardDetail")
end

function XUiPanelDlcRelinkChooseModeConsecutiveFight:OnBtnConfirmClick()
    self.Parent:ConfirmSelectLevelIds({}, XEnumConst.DlcRelink.RoomSubMode.Rank)
end
--endregion

return XUiPanelDlcRelinkChooseModeConsecutiveFight
