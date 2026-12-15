---@class XUiActivityRewardTips : XUiNode
---@field TxtCondition UnityEngine.UI.Text
local XUiActivityRewardTips = XClass(XUiNode, "XUiActivityRewardTips")

---@param conditionText string 提示文字，空值时隐藏提示
function XUiActivityRewardTips:Refresh(conditionText)
    local hasText = not string.IsNilOrEmpty(conditionText)
    if self.TxtCondition then
        self.TxtCondition.text = conditionText or ""
    end

    if hasText then
        self:Open()
    else
        self:Close()
    end
end

-- 角标动效；角标显隐由动效自身控制，代码只负责播
function XUiActivityRewardTips:PlayLeft()
    self:PlayAnimation("LeftEnable")
end

function XUiActivityRewardTips:PlayRight()
    self:PlayAnimation("RightEnable")
end

function XUiActivityRewardTips:PlayTop()
    self:PlayAnimation("TopEnable")
end

function XUiActivityRewardTips:PlayDown()
    self:PlayAnimation("DownEnable")
end

return XUiActivityRewardTips
