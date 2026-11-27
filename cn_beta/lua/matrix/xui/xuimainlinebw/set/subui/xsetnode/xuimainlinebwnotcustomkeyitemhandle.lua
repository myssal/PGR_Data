local XUiMainLineBWBtnKeyItem = require("XUi/XUiMainLineBW/Set/SubUi/XSetNode/XUiMainLineBWBtnKeyItem")
local XUiMainLineBWNotCustomKeyItemHandle = XClass(XUiMainLineBWBtnKeyItem, "XUiMainLineBWNotCustomKeyItemHandle")

function XUiMainLineBWNotCustomKeyItemHandle:OnStart()
    self.Super.OnStart(self)
    self.BtnClear.gameObject:SetActiveEx(false)
end

function XUiMainLineBWNotCustomKeyItemHandle:Refresh(data, cb, resetTextOnly, curInputMapId, curOperationType)
    self.Super.Refresh(self, data, cb, resetTextOnly, curInputMapId, curOperationType)
    self.GroupRecommend.gameObject:SetActiveEx(false)
end

function XUiMainLineBWNotCustomKeyItemHandle:SetRecommendText(operationKey)
    self.Super.SetRecommendText(self, operationKey)
    self.GroupRecommend.gameObject:SetActiveEx(false)
end

return XUiMainLineBWNotCustomKeyItemHandle