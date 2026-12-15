---@class XUiActivityRewardTips : XUiNode
---@field TxtCondition UnityEngine.UI.Text
local XUiActivityRewardTips = XClass(XUiNode, "XUiActivityRewardTips")

---@param conditionText string 提示文字，空值时隐藏提示
function XUiActivityRewardTips:Refresh(conditionText)
    local hasText = not string.IsNilOrEmpty(conditionText)
    self.TxtCondition.text = conditionText or ""
    if hasText then
        self:Open()
    else
        self:Close()
    end
end

return XUiActivityRewardTips
