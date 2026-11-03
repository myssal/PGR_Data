local XRedPointConditionRegression4Boost = {}
local Events = nil

function XRedPointConditionRegression4Boost.GetSubEvents()
    Events = Events or {
        XRedPointEventElement.New(XEventId.EVENT_REGRESSION4_BOOST_QUEST_CLICK),
        XRedPointEventElement.New(XEventId.EVENT_REGRESSION4_BOOST_ENTER),
        XRedPointEventElement.New(XEventId.EVENT_REGRESSION4_DOUBLE_STATUS_CHANGE),
        XRedPointEventElement.New(XEventId.EVENT_TASK_SYNC),
        XRedPointEventElement.New(XEventId.EVENT_REGRESSION4_TASK_STATUS_CHANGE),
    }
    return Events
end

function XRedPointConditionRegression4Boost.Check()
    return XMVCA.XRegression4:CheckBoostTabRedPoint()
end

return XRedPointConditionRegression4Boost
