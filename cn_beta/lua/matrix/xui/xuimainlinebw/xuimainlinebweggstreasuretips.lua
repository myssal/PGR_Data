---@class XUiMainLineBWEggsTreasureTips:XLuaUi
---@field private _Control XMainLineBWControl
local XUiMainLineBWEggsTreasureTips = XLuaUiManager.Register(XLuaUi, "UiMainLineBWEggsTreasureTips")

function XUiMainLineBWEggsTreasureTips:OnAwake()
    self:RegisterUiEvents()
end

function XUiMainLineBWEggsTreasureTips:OnStart(chapterId, eggId)
    self.ChapterId = chapterId
    self.EggId = eggId
end

function XUiMainLineBWEggsTreasureTips:OnEnable()
    self:Refresh()
end

function XUiMainLineBWEggsTreasureTips:OnDestroy()
    self:RemoveTimer()
end

function XUiMainLineBWEggsTreasureTips:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnTips, self.OnBtnTipsClick)
end

function XUiMainLineBWEggsTreasureTips:OnBtnTipsClick()
    local chapterId = self.ChapterId
    local eggId = self.EggId
    self:Close()
    XLuaUiManager.Open("UiMainLineBWEggsTreasureMail", chapterId, eggId)
end

function XUiMainLineBWEggsTreasureTips:Refresh()
    local displayData = self._Control.ChapterControl:GetEggDisplayData(self.EggId)
    self.TxtTitle.text = displayData.TipsText
    self:StartTimer()
end

function XUiMainLineBWEggsTreasureTips:StartTimer()
    self:RemoveTimer()
    self.Timer = XScheduleManager.ScheduleOnce(function()
        self.Timer = nil
        self:OnBtnTipsClick()
    end, 1000)
end

function XUiMainLineBWEggsTreasureTips:RemoveTimer()
    if self.Timer then
        XScheduleManager.UnSchedule(self.Timer)
        self.Timer = nil
    end
end

return XUiMainLineBWEggsTreasureTips
