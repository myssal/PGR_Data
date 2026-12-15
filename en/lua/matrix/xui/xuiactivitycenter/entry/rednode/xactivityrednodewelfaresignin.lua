local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeWelfareSignIn : XActivityRedNodeBase
--- 福利签到活动红点：S 类构造新手签到红点
local XActivityRedNodeWelfareSignIn = XClass(XActivityRedNodeBase, "XActivityRedNodeWelfareSignIn")

---子节点声明：GotoBtn(ActivityCycle 首亮)
---@param config table 主表整行
---@return table[] { Key=, RPCondition=, RPCustomCheck=, FirstCheckTimeType= }
function XActivityRedNodeWelfareSignIn:OnInitChildren(config)
    return {
        { Key = "GotoBtn" },
    }
end

function XActivityRedNodeWelfareSignIn:CheckEntryRedPoint()
    if not self.Config then return false end
    return XSignInConfigs.CheckSClassConstructNoviceRedPoint(tonumber(self.Config.RedPointParam1)) and true or false
end

return XActivityRedNodeWelfareSignIn
