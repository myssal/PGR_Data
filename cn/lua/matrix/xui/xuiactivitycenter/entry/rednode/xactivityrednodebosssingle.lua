local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

-- 讨伐值档位奖励可领（旧入口 ImgRedHint 同源；Condition 返回 1/-1，XRedPointManager 按 >0 判）
local BOSS_SINGLE_REWARD_CONDITIONS = { "CONDITION_BOSS_SINGLE_REWARD" }

---@class XActivityRedNodeBossSingle : XActivityRedNodeBase
---幻痛囚笼活动红点：讨伐值奖励可领
local XActivityRedNodeBossSingle = XClass(XActivityRedNodeBase, "XActivityRedNodeBossSingle")

---子节点声明：FuncBtnTask(讨伐值奖励可领)/商店按钮原版无红点（忠实迁移恒不亮）/GotoBtn(ActivityCycle 首亮)
---@param config table 主表整行
---@return table[] { Key=, RPCondition=, RPCustomCheck=, First= }
function XActivityRedNodeBossSingle:OnInitChildren(config)
    return {
        { Key = "FuncBtnTask", RPCondition = BOSS_SINGLE_REWARD_CONDITIONS },
        { Key = "FuncBtnShop", RPCustomCheck = function(cfg) return false end },
        { Key = "GotoBtn" },
    }
end

function XActivityRedNodeBossSingle:CheckEntryRedPoint()
    return XRedPointManager.CheckConditions(BOSS_SINGLE_REWARD_CONDITIONS)
end

return XActivityRedNodeBossSingle
