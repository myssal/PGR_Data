local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")

---@class XUiMainBtnNotice: XUiMainPanelBase 公告入口（迁自旧 XUiMainLeftBottom，BtnNotice 经 PanelRightMidSecond 的 UiObject NameList 反射）
local XUiMainBtnNotice = XClass(XUiMainPanelBase, "XUiMainBtnNotice")

local RedPointConditionGroup = {
    Notice = {
        XRedPointConditions.Types.CONDITION_MAIN_NOTICE
    }
}

function XUiMainBtnNotice:OnStart(rootUi)
    self.RootUi = rootUi
    self.BtnNotice.CallBack = function()
        self:OnBtnNotice()
    end
    self:AddRedPointEvent(self.BtnNotice.ReddotObj, self.OnCheckNoticeNews, self, RedPointConditionGroup.Notice)
    self:CheckFilterFunctions()
end

function XUiMainBtnNotice:CheckFilterFunctions()
    self.BtnNotice.gameObject:SetActiveEx(not XUiManager.IsHideFunc)
end

function XUiMainBtnNotice:OnBtnNotice()
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnNotice)
    local noticeType = XDataCenter.NoticeManager.GameNoticeType.Game
    if XDataCenter.NoticeManager.CheckInGameNoticeRedPoint(XDataCenter.NoticeManager.GameNoticeType.Activity) then
        noticeType = XDataCenter.NoticeManager.GameNoticeType.Activity
    end
    XDataCenter.NoticeManager.OpenGameNotice(noticeType)
end

function XUiMainBtnNotice:OnCheckNoticeNews(count)
    self.BtnNotice:ShowReddot(count >= 0)
end

return XUiMainBtnNotice
