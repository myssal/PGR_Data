local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")

---@class XUiMainBtnMentor: XUiMainPanelBase 师徒入口（迁自旧 XUiMainLeftBottom，BtnMentor 经 PanelRightMidSecond 的 UiObject NameList 反射）
local XUiMainBtnMentor = XClass(XUiMainPanelBase, "XUiMainBtnMentor")

local RedPointConditionGroup = {
    Mentor = {
        XRedPointConditions.Types.CONDITION_MENTOR_APPLY_RED,
        XRedPointConditions.Types.CONDITION_MENTOR_REWARD_RED,
        XRedPointConditions.Types.CONDITION_MENTOR_TASK_RED
    }
}

function XUiMainBtnMentor:OnStart(rootUi)
    self.RootUi = rootUi
    self.BtnMentor.CallBack = function()
        self:OnBtnMentor()
    end
    self:AddRedPointEvent(self.BtnMentor.ReddotObj, self.OnCheckMentorNews, self, RedPointConditionGroup.Mentor)
    self:CheckFilterFunctions()
end

function XUiMainBtnMentor:CheckFilterFunctions()
    self.BtnMentor.gameObject:SetActiveEx(
        not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.MentorSystem) and not XUiManager.IsHideFunc
    )
end

function XUiMainBtnMentor:OnBtnMentor()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.MentorSystem) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnMentor)
    XLuaUiManager.Open("UiMentorMain")
end

function XUiMainBtnMentor:OnCheckMentorNews(count)
    self.BtnMentor:ShowReddot(count >= 0 and XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.MentorSystem))
end

return XUiMainBtnMentor
