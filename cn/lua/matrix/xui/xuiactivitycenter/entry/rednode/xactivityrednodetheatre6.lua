local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeTheatre6 : XActivityRedNodeBase
--- 雾夜镇魂曲活动红点：任务可领
local XActivityRedNodeTheatre6 = XClass(XActivityRedNodeBase, "XActivityRedNodeTheatre6")

---子节点声明：FuncBtnTask(Theatre6 任务红点)/FuncBtnShop(待 Entry 填)
---@param config table 主表整行
---@return table[] { Key=, RPCondition=, RPCustomCheck=, First= }
function XActivityRedNodeTheatre6:OnInitChildren(config)
    return {
        { Key = "FuncBtnTask", RPCustomCheck = function(cfg) return XMVCA.XTheatre6:CheckTaskRedPoint() and true or false end },
        { Key = "FuncBtnShop",  RPCustomCheck = function(cfg) return false end },
    }
end

function XActivityRedNodeTheatre6:CheckEntryRedPoint()
    return XMVCA.XTheatre6:CheckTaskRedPoint() and true or false
end

return XActivityRedNodeTheatre6
