local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")

---@class XActivityRedNodeRepeatChallenge : XActivityRedNodeBase
local XActivityRedNodeRepeatChallenge = XClass(XActivityRedNodeBase, "XActivityRedNodeRepeatChallenge")

local CONDITION_DOUBLE_REWARD = XRedPointConditions.Types.CONDITION_REPEAT_CHALLENGE_DOUBLE_REWARD

---@param config table 主表整行；SubTableKey 即 TaskTimeLimit.Id，与 XUiActivityEntryRepeatChallenge 同源
local function CheckTaskRedPoint(config)
    local _, _, hasAchieved = XDataCenter.FubenRepeatChallengeManager.GetTaskGroupProgress(tonumber(config.SubTableKey))
    return hasAchieved
end

function XActivityRedNodeRepeatChallenge:OnInitChildren()
    return {
        { Key = "FuncBtnTask", RPCustomCheck = CheckTaskRedPoint },
        -- 双倍奖励可领提示：亮在活动节点上（列表行 GO 注册的是 tostring(id)，父节点会聚合子节点）
        { Key = "DoubleReward", RPCondition = { CONDITION_DOUBLE_REWARD } },
    }
end

---玩家点开条目时清当日双倍提示（Agency.ExMarkActivityFirstRead 统一调 MarkFirstRead）
---基类 MarkFirstRead 只存首亮；业务红点的清除归各子类自己
function XActivityRedNodeRepeatChallenge:MarkFirstRead()
    XActivityRedNodeBase.MarkFirstRead(self)
    local condition = XRedPointConditions.GetModule(CONDITION_DOUBLE_REWARD)
    if condition then
        condition.MarkRead()
    end
end

return XActivityRedNodeRepeatChallenge
