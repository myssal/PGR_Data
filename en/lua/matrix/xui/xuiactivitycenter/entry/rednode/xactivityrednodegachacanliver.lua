local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeGachaCanLiver : XActivityRedNodeBase
---可肝卡池红点：复用旧系统总蓝点条件 CONDITION_GACHACANLIVER_MAIN（内部聚合商店/任务/限时卡池/常驻卡池子条件，
---且已含 GetIsOpen 未开启不亮的判断）；GotoBtn 与列表条目红点同源（GotoBtnComponent:Refresh 查 Entry 级 IsRed）
local XActivityRedNodeGachaCanLiver = XClass(XActivityRedNodeBase, "XActivityRedNodeGachaCanLiver")

---子节点声明：中心通用任务/商店按钮各挂一个，条件与卡池界面同名按钮的红点同源
---@return table[]
function XActivityRedNodeGachaCanLiver:OnInitChildren()
    return {
        { Key = "FuncBtnTask", RPCondition = { XRedPointConditions.Types.CONDITION_GACHACANLIVER_TASK } },
        { Key = "FuncBtnShop", RPCondition = { XRedPointConditions.Types.CONDITION_GACHACANLIVER_SHOP } },
        { Key = "GotoBtn", RPCondition = { XRedPointConditions.Types.CONDITION_GACHACANLIVER_MAIN } },
    }
end

function XActivityRedNodeGachaCanLiver:CheckEntryRedPoint()
    return XRedPointManager.SafeCheckSingleRedCondition(XRedPointConditions.Types.CONDITION_GACHACANLIVER_MAIN)
end

return XActivityRedNodeGachaCanLiver
