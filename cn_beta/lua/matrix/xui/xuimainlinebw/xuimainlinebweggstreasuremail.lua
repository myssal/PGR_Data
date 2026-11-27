---@class XUiMainLineBWEggsTreasureMail:XLuaUi
---@field private _Control XMainLineBWControl
local XUiMainLineBWEggsTreasureMail = XLuaUiManager.Register(XLuaUi, "UiMainLineBWEggsTreasureMail")

function XUiMainLineBWEggsTreasureMail:OnAwake()
    self.GridItem.gameObject:SetActiveEx(false)
    self.RewardGrids = {}
    self:RegisterUiEvents()
end

function XUiMainLineBWEggsTreasureMail:OnStart(chapterId, eggId)
    self.ChapterId = chapterId
    self.EggId = eggId
    self:Refresh()
end

function XUiMainLineBWEggsTreasureMail:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnClose, self.OnBtnCloseClick)
end

function XUiMainLineBWEggsTreasureMail:OnBtnCloseClick()
    local chapterId = self.ChapterId
    self:Close()
    self._Control.ChapterControl:OpenEggTreasureTips(chapterId)
end

function XUiMainLineBWEggsTreasureMail:Refresh()
    local displayData = self._Control.ChapterControl:GetEggDisplayData(self.EggId)
    self.TxtTitle.text = displayData.Title
    self.TxtDesc.text = XUiHelper.ReplaceTextNewLine(displayData.Description)

    -- 奖励
    self._Control.ChapterControl:RequestReceiveEggTreasure(self.ChapterId, self.EggId, function(isSuccess, rewardGoodsList)
        if not isSuccess then
            return
        end

        self:RefreshRewardGrids(rewardGoodsList)
    end)
end

function XUiMainLineBWEggsTreasureMail:RefreshRewardGrids(rewardGoodsList)
    if not rewardGoodsList or #rewardGoodsList == 0 then
        return
    end

    self.RewardGrids = self.RewardGrids or {}
    local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
    XUiHelper.CreateTemplates(self, self.RewardGrids, rewardGoodsList, XUiGridCommon.New, self.GridItem, self.GridItem.transform.parent, function(grid, data)
        grid:Refresh(data, nil, nil, false)
    end)
end

return XUiMainLineBWEggsTreasureMail
