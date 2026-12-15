local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeAnniversary7th : XActivityRedNodeBase
---七周年庆典入口红点：五个按钮各自成节点，页签按钮 BtnFestival 注册活动节点 key（70402）聚合全部子节点
local XActivityRedNodeAnniversary7th = XClass(XActivityRedNodeBase, "XActivityRedNodeAnniversary7th")

local ConditionTypes = XRedPointConditions.Types

---@return boolean
function XActivityRedNodeAnniversary7th:CheckConfigRedPoint()
    if not self.Config then return false end
    return XMVCA.XActivityCenter:ExCheckConfigRedPointOnly(self.Config)
end

---@return table[]
function XActivityRedNodeAnniversary7th:OnInitChildren()
    -- 与红点树复合 key 同串，须与 Entry 落档时写的 key 一致
    local onceKey = tostring(self.Config.Id) .. ".BtnRecall"
    return {
        { Key = "BtnResearch", RPCondition = { ConditionTypes.CONDITION_ANNIVERSARY_DRAW } },
        { Key = "BtnFourteenDay", RPCondition = { ConditionTypes.CONDITION_SUMMER_SIGNIN_ACTIVITY } },
        { Key = "BtnSignin", RPCondition = { ConditionTypes.CONDITION_SUMMER_SIGNIN_ACTIVITY } },
        { Key = "BtnMemory", RPCondition = { ConditionTypes.CONDITION_ANNIVERSARY_REPEATCHALLENGE } },
        {
            Key = "BtnRecall",
            RPCondition = { ConditionTypes.CONDITION_RECALL_H5_RED_POINT },
            -- 一次性条件要 args 传 key，子节点判定却不传 args（塞进 RPCondition 只会收到 nil 恒为真）；
            -- RPCustomCheck 无事件桥接，点击后由 Entry 主动 ForceRefreshActivity 纠正
            RPCustomCheck = function()
                return XRedPointManager.SafeCheckSingleRedCondition(ConditionTypes.CONDITION_ACTIVITY_BTN_ONCE, onceKey)
            end,
        },
    }
end

return XActivityRedNodeAnniversary7th
