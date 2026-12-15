local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

-- 复用玩法侧任务红点条件（已含活动开放判断），与大染色主界面 BtnTask 同源
local DYE_MERGE_TASK_CONDITIONS = { "CONDITION_DYEMERGE_TASK" }
-- 主界面入口红点：活动开放 且（任务红点 或 新章节红点）
local DYE_MERGE_MAIN_CONDITIONS = { "CONDITION_DYEMERGE_MAIN" }

---@class XActivityRedNodeDyeMerge : XActivityRedNodeBase
local XActivityRedNodeDyeMerge = XClass(XActivityRedNodeBase, "XActivityRedNodeDyeMerge")

---@param config table 主表整行
---@return table[] { Key=, RPCondition=, RPCustomCheck=, First= }
function XActivityRedNodeDyeMerge:OnInitChildren(config)
    return {
        { Key = "FuncBtnTask", RPCondition = DYE_MERGE_TASK_CONDITIONS },
        { Key = "GotoBtn", RPCondition = DYE_MERGE_MAIN_CONDITIONS },
    }
end

function XActivityRedNodeDyeMerge:CheckEntryRedPoint()
    return XRedPointManager.CheckConditions(DYE_MERGE_TASK_CONDITIONS) and true or false
end

return XActivityRedNodeDyeMerge
