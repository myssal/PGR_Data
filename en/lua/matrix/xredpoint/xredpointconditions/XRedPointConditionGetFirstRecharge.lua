----------------------------------------------------------------
-- 首充奖励领取
local XRedPointConditionGetFirstRecharge = {}

local events
function XRedPointConditionGetFirstRecharge.GetSubEvents()
    events = events or { XRedPointEventElement.New(XEventId.EVENT_CARD_REFRESH_WELFARE_BTN) }
    return events
end

function XRedPointConditionGetFirstRecharge.Check()
    return not XDataCenter.PayManager.IsGotFirstReCharge()
end

return XRedPointConditionGetFirstRecharge