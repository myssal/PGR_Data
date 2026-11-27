local XRedPointConditionReCallH5RedPoint = {}
local Events = nil

function XRedPointConditionReCallH5RedPoint.GetSubEvents()
    Events = Events or {
        XRedPointEventElement.New(XEventId.EVENT_RECALL_OPEN_STATUS_UPDATE),
    }
    return Events
end

function XRedPointConditionReCallH5RedPoint.Check()
    return XMVCA.XReCallActivity:CheckH5RedPoint()
end

return XRedPointConditionReCallH5RedPoint
