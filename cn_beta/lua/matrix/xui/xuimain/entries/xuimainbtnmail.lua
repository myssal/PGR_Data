local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")

local MailWillFullCount = CS.XGame.ClientConfig:GetInt("MailWillFullCount")

---@class XUiMainBtnMail: XUiMainPanelBase 邮件入口（迁自旧 XUiMainLeftBottom，BtnMail 经 PanelRightMidSecond 的 UiObject NameList 反射）
local XUiMainBtnMail = XClass(XUiMainPanelBase, "XUiMainBtnMail")

local RedPointConditionGroup = {
    Mail = {
        XRedPointConditions.Types.CONDITION_MAIN_MAIL
    }
}

function XUiMainBtnMail:OnStart(rootUi)
    self.RootUi = rootUi
    self.BtnMail.CallBack = function()
        self:OnBtnMail()
    end
    self:AddRedPointEvent(self.BtnMail, self.OnCheckMailNews, self, RedPointConditionGroup.Mail)
    self:CheckFilterFunctions()
end

function XUiMainBtnMail:OnEnable()
    self:OnCheckMailWillFull()
end

function XUiMainBtnMail:CheckFilterFunctions()
    local isShielded = XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Mail)
    local isHideForReview = XUiManager.IsHideFunc
    self.BtnMail.gameObject:SetActiveEx(not isShielded and not isHideForReview)
end

function XUiMainBtnMail:OnBtnMail()
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnMail)
    XLuaUiManager.Open("UiMail")
end

function XUiMainBtnMail:OnCheckMailNews(count)
    self.BtnMail:ShowReddot(count >= 0)
end

-- 邮箱将满：旧版 TxtMailWillFull 文本节点（按 MailCountLimit 分档显示 MailIsFull/MailWillFull）已随 v7.0 prefab 移除，现仅按 MailWillFullCount 单阈值 ShowTag
function XUiMainBtnMail:OnCheckMailWillFull()
    local mailAgency = XMVCA:GetAgency(ModuleId.XMail)
    local count = mailAgency:GetMailListCount()
    self.BtnMail:ShowTag(count >= MailWillFullCount)
end

function XUiMainBtnMail:OnGetLuaEvents()
    return {
        XAgencyEventId.EVENT_MAIL_COUNT_CHANGE,
    }
end

function XUiMainBtnMail:OnNotify(evt)
    if evt == XAgencyEventId.EVENT_MAIL_COUNT_CHANGE then
        self:OnCheckMailWillFull()
    end
end

return XUiMainBtnMail
