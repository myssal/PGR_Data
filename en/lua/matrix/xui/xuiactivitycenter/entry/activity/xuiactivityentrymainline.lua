local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryMainLine : XUiActivityEntryBase
local XUiActivityEntryMainLine = XClass(XUiActivityEntryBase, "XUiActivityEntryMainLine")

function XUiActivityEntryMainLine:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryMainLine:OnRefreshExtra()
    self:GetCommonComp("GotoBtn"):ShowReddot(false)
    self:_RefreshProgress()
end

function XUiActivityEntryMainLine:_RefreshProgress()
    local chapterId = tonumber(self.Config.SubTableKey)
    if not XTool.IsNumberValid(chapterId) then
        self.TxtMainLineProgress.text = ""
        self.RImgChallenge.gameObject:SetActiveEx(false)
        return
    end

    local agency = XMVCA.XMainLineBW
    local done, total = agency:GetChapterProgress(chapterId)
    self.TxtMainLineProgress.text = XUiHelper.GetText("ActivityCenterMainLineProgress", done, total)

    local challengeChapterId = agency:GetChapterChallengeId(chapterId)
    local challengeTotal = 0
    if XTool.IsNumberValid(challengeChapterId) then
        local challengeDone
        challengeDone, challengeTotal = agency:GetChapterProgress(challengeChapterId)
        self.TxtChallengeProgress.text = XUiHelper.GetText("ActivityCenterMainLineChallengeProgress", challengeDone, challengeTotal)
    end
    -- 无挑战章，或挑战章没有有效关卡（total 0）→ 整块隐藏，主线行始终保留
    self.RImgChallenge.gameObject:SetActiveEx(challengeTotal > 0)
end

return XUiActivityEntryMainLine
