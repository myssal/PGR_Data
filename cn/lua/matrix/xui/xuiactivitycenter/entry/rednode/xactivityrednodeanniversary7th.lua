local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeAnniversary7th : XActivityRedNodeBase
---七周年庆典入口红点：五个按钮各自成节点，页签按钮 BtnFestival 注册活动节点 key（70402）聚合全部子节点
local XActivityRedNodeAnniversary7th = XClass(XActivityRedNodeBase, "XActivityRedNodeAnniversary7th")

local ConditionTypes = XRedPointConditions.Types
local AnniversaryActivityType = XEnumConst.Anniversary.ActivityType

---按钮自身是否可点，口径与 Entry 的 _GetOpenState 一致
---@param activityId number
---@return boolean
local function IsButtonOpen(activityId)
    local cfg = XMVCA.XAnniversary:GetActivityConfig(activityId)
    if not cfg or not XTool.IsNumberValid(cfg.SkipID) then
        return false
    end
    return XMVCA.XAnniversary:JudgeCanOpen(activityId) == true
end

---按钮没开放时红点不亮、也不参与父级聚合（父级聚合读本节点 _LastRed）
---子节点判定是 RPCondition or RPCustomCheck，只有 RPCustomCheck 能和门控做 AND，故条件本身也搬进来
---@param activityId number
---@param ... string
---@return function
local function MakeButtonRedCheck(activityId, ...)
    local conditions = { ... }
    return function()
        return IsButtonOpen(activityId) and XRedPointManager.CheckConditions(conditions) == true
    end
end

---@return boolean
function XActivityRedNodeAnniversary7th:CheckConfigRedPoint()
    if not self.Config then return false end
    return XMVCA.XActivityCenter:ExCheckConfigRedPointOnly(self.Config)
end

---@return table[]
function XActivityRedNodeAnniversary7th:OnInitChildren()
    -- 其余按钮的条件需要在自定义判断里合并开放门控，此条件只桥接刷新事件。
    local syncCondition = { ConditionTypes.CONDITION_ANNIVERSARY_BUTTON_SYNC }
    return {
        {
            Key = "BtnResearch",
            RPCondition = syncCondition,
            RPCustomCheck = MakeButtonRedCheck(AnniversaryActivityType.AnniversaryDraw, ConditionTypes.CONDITION_ANNIVERSARY_DRAW),
        },
        {
            Key = "BtnFourteenDay",
            RPCondition = { ConditionTypes.CONDITION_ANNIVERSARY_SIGN_IN_REWARD_FOURTEEN_DAY },
        },
        {
            Key = "BtnSignin",
            RPCondition = { ConditionTypes.CONDITION_ANNIVERSARY_SIGN_IN_REWARD_THREE_DAY },
        },
        {
            Key = "BtnMemory",
            RPCondition = syncCondition,
            RPCustomCheck = MakeButtonRedCheck(AnniversaryActivityType.RepeatChallenge, ConditionTypes.CONDITION_ANNIVERSARY_REPEATCHALLENGE),
        },
        {
            Key = "BtnRecall",
            RPCondition = syncCondition,
            RPCustomCheck = MakeButtonRedCheck(AnniversaryActivityType.ReCall,
                ConditionTypes.CONDITION_RECALL_H5_RED_POINT, ConditionTypes.CONDITION_RECALL_H5_ONCE),
        },
    }
end

return XActivityRedNodeAnniversary7th
