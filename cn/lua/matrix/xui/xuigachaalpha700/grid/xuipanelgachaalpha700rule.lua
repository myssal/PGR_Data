---@class XUiPanelGachaAlpha700Rule : XUiNode
---@field Parent XUiGachaAlpha700Log
local XUiPanelGachaAlpha700Rule = XClass(XUiNode, "XUiPanelGachaAlpha700Rule")

function XUiPanelGachaAlpha700Rule:OnStart()
    self._RuleRows = {}
    self.PanelTxt.gameObject:SetActiveEx(false)
end

function XUiPanelGachaAlpha700Rule:RefreshUiShow(gachaConfig)
    local rule = XGachaConfigs.GetGachaRuleCfgById(gachaConfig.Id)
    self._RuleRows = XUiHelper.RefreshUiObjectList(self._RuleRows, self.PanelContent, self.PanelTxt, #rule.BaseRules, function(index, row)
        row.TxtRuleTitle.text = XUiHelper.ConvertLineBreakSymbol(rule.BaseRuleTitles[index])
        row.TxtRule.text = XUiHelper.ConvertLineBreakSymbol(rule.BaseRules[index])
    end)
end

return XUiPanelGachaAlpha700Rule
