local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XUiActivityRewardTips = require("XUi/XUiActivityCenter/Comp/XUiActivityRewardTips")

---@class XUiActivityEntryHoldRegressionH5 : XUiActivityEntryBase
local XUiActivityEntryHoldRegressionH5 = XClass(XUiActivityEntryBase, "XUiActivityEntryHoldRegressionH5")

function XUiActivityEntryHoldRegressionH5:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
        self._ActivityTips = XUiActivityRewardTips.New(self.PanelMailTips, self)
        self._ActivityTips:Refresh(CS.XTextManager.GetLuaText("ActivityRewardMailTip"))
    self:OnRefreshExtra()
end

function XUiActivityEntryHoldRegressionH5:OnShowContent()
    self.TitleTag:Refresh(self.Config.Id)
    self:OnRefreshExtra()
end

function XUiActivityEntryHoldRegressionH5:OnRefreshExtra()
    self.TxtActivityName.gameObject:SetActiveEx(false)
    self.TxtActivityName.text = self.Config.Name or ""
    self.TxtActivityInfo.gameObject:SetActiveEx(true)
    self.TxtActivityInfo.text = self.Config.ShortDes or ""
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

return XUiActivityEntryHoldRegressionH5
