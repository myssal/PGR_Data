local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")

---@class XUiMainBtnTeam: XUiMainPanelBase 组队入口（BtnTeam 在 GroupBtn，走 SkipFunctional skipId 90049→SkipToTeamPrefab→UiTeamPrefabMain）
local XUiMainBtnTeam = XClass(XUiMainPanelBase, "XUiMainBtnTeam")

function XUiMainBtnTeam:OnStart(rootUi)
    self.RootUi = rootUi
    self.BtnTeam.CallBack = function() XFunctionManager.SkipInterface(90049) end
    self:CheckFilterFunctions()
end

-- 编队预设跳转（90049）配表 FunctionalId=0，没有功能号可做屏蔽层，只做提审屏蔽
function XUiMainBtnTeam:CheckFilterFunctions()
    self.BtnTeam.gameObject:SetActiveEx(not XUiManager.IsHideFunc)
end

return XUiMainBtnTeam
