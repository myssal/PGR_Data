local XUiGridSkyTower3DBase = require("XUi/XUiSkyTower/XUiGrid/3D/XUiGridSkyTower3DBase")

---@class XUiGridSkyTower3DIndentTime : XUiGridSkyTower3DBase
---@field _Control XSkyTowerControl
local XUiGridSkyTower3DIndentTime = XClass(XUiGridSkyTower3DBase, "XUiGridSkyTower3DIndentTime")

function XUiGridSkyTower3DIndentTime:OnRefresh(performId)
    if not XTool.IsNumberValid(performId) then
        return
    end
    local performType = self._Control:GetPerformType(performId)
    local timeId = self._Control:GetPerformConfig(performId).TimeId
    local startTime = XFunctionManager.GetStartTimeByTimeId(timeId)
    local index = performType == XMVCA.XSkyTower.PerformType.Indent and 1 or 2
    self.Txt.text = self._Control:GetClientConfigText("LockPerformText", index)
    self.TxtNextTime.text = XUiHelper.GetTime(startTime - XTime.GetServerNowTimestamp(), XUiHelper.TimeFormatType.Multi_Dim)
end

return XUiGridSkyTower3DIndentTime
