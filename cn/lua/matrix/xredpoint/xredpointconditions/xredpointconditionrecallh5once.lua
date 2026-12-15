local XRedPointConditionReCallH5Once = {}
local Events

function XRedPointConditionReCallH5Once.GetSubEvents()
    Events = Events or {
        XRedPointEventElement.New(XEventId.EVENT_RECALL_OPEN_STATUS_UPDATE),
        XRedPointEventElement.New(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE),
    }
    return Events
end

function XRedPointConditionReCallH5Once.Check()
    return XMVCA.XReCallActivity:CheckH5OnceRedPoint()
end

return XRedPointConditionReCallH5Once
