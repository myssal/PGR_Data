local XUiGridDlcRelinkShowDrop = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkShowDrop")

---@class XUiGridDlcRelinkRankDetail : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkRankPopup
local XUiGridDlcRelinkRankDetail = XClass(XUiNode, "XUiGridDlcRelinkRankDetail")

-- 核心奖励固定展示数量
local CORE_REWARD_COUNT = 3

function XUiGridDlcRelinkRankDetail:OnStart()
    self.GridDrop.gameObject:SetActiveEx(false)
    ---@type XUiGridDlcRelinkShowDrop[]
    self.DropGridList = {}
end

-- 刷新段位卡片
---@param rankId number 段位Id
function XUiGridDlcRelinkRankDetail:Refresh(rankId)
    self.RankId = rankId
    self.IsCur = self._Control:IsFinalRankingCurRank(rankId)
    self:RefreshRankIcon()
    self:RefreshNowTag()
    self:RefreshScore()
    self:RefreshCoreReward()
end

--region 段位图标
function XUiGridDlcRelinkRankDetail:RefreshRankIcon()
    local icon = self._Control:GetFinalRankingIcon(self.RankId)
    self.ImgRank:SetSprite(icon)
end
--endregion

--region 【当前】标签
function XUiGridDlcRelinkRankDetail:RefreshNowTag()
    self.RImgNowBg.gameObject:SetActiveEx(self.IsCur)
end
--endregion

--region 分数
function XUiGridDlcRelinkRankDetail:RefreshScore()
    local score = self.IsCur and self._Control:GetFinalRankingScore() or self._Control:GetFinalRankingRankScore(self.RankId)
    local nextRankScore = self._Control:GetFinalRankingRankScore(self.RankId + 1, true)
    local maxScore
    if nextRankScore > 0 then
        maxScore = nextRankScore - 1
    else
        --最高段位直接使用积分上限
        maxScore = self._Control:GetFinalRankingScoreUpperLimit()
    end

    self.TxtScore1.text = score
    self.TxtScore2.text = string.format(self.IsCur and "/%d" or "-%d", maxScore)
end
--endregion

--region 核心奖励（固定3个）
function XUiGridDlcRelinkRankDetail:RefreshCoreReward()
    local showDropIds = self._Control:GetShowFinalRankingRewardGoods(self.RankId)
    local count = math.min(#showDropIds, CORE_REWARD_COUNT)
    for index = 1, count do
        local grid = self.DropGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridDrop, self.PanelDrop)
            grid = XUiGridDlcRelinkShowDrop.New(go, self)
            self.DropGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(showDropIds[index], false)
    end
    for index = count + 1, #self.DropGridList do
        local grid = self.DropGridList[index]
        if grid then
            grid:Close()
        end
    end

    -- 检查奖励数量是否超过固定数量
    if #showDropIds > CORE_REWARD_COUNT then
        XLog.Warning("XUiGridDlcRelinkRankDetail:RefreshCoreReward error: showDropIds count > CORE_REWARD_COUNT, rankId:", self.RankId)
    end
end
--endregion

return XUiGridDlcRelinkRankDetail
