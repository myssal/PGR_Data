local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

-- Arena 主任务红点条件（XRedPointConditions 注册 key）
local ARENA_MAIN_TASK_CONDITIONS = { "CONDITION_ARENA_MAIN_TASK" }

---@class XActivityRedNodeArenaNew : XActivityRedNodeBase
--- 纷争战区活动红点：任务可领
local XActivityRedNodeArenaNew = XClass(XActivityRedNodeBase, "XActivityRedNodeArenaNew")

---子节点声明：FuncBtnTask(RPCondition)/FuncBtnShop(原版战区商店按钮无红点，忠实迁移恒不亮)/GotoBtn(ActivityCycle 首亮)
---@param config table 主表整行
---@return table[] { Key=, RPCondition=, RPCustomCheck=, First= }
function XActivityRedNodeArenaNew:OnInitChildren(config)
    return {
        { Key = "FuncBtnTask", RPCondition = ARENA_MAIN_TASK_CONDITIONS },
        { Key = "FuncBtnShop",  RPCustomCheck = function(cfg) return false end },
        { Key = "GotoBtn" },
    }
end

function XActivityRedNodeArenaNew:CheckEntryRedPoint()
    return XRedPointManager.CheckConditions(ARENA_MAIN_TASK_CONDITIONS) and true or false
end

return XActivityRedNodeArenaNew
