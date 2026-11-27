local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryHoldRegressionH5 : XUiActivityEntryBase
local XUiActivityEntryHoldRegressionH5 = XClass(XUiActivityEntryBase, "XUiActivityEntryHoldRegressionH5")

function XUiActivityEntryHoldRegressionH5:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self:OnRefreshExtra()
end

function XUiActivityEntryHoldRegressionH5:OnShowContent()
    self.TitleTag:Refresh(self.Config.Id)
    self:OnRefreshExtra()
end

function XUiActivityEntryHoldRegressionH5:OnRefreshExtra()
    self.TxtActivityName.gameObject:SetActiveEx(true)
    self.TxtActivityName.text = self.Config.Name or ""
    self.TxtActivityInfo.gameObject:SetActiveEx(true)
    self.TxtActivityInfo.text = self.Config.ShortDes or ""
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

return XUiActivityEntryHoldRegressionH5
