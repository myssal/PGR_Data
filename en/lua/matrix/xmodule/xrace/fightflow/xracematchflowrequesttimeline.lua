local WaitEvent = require("XModule/XRace/FightFlow/XRaceMatchFlowWaitEvent")
local XRaceMatchFlowRequestTimeline = XClass(WaitEvent, "XRaceMatchFlowRequestTimeline")

function XRaceMatchFlowRequestTimeline:_GetEventId()
    return XMVCA.XRace.EventIds.EVENT_REPLY_GET_TIMELINE_CONFIG
end

function XRaceMatchFlowRequestTimeline:_Start(entry)
    self._Control:GetNetWorkControl():SendGetTimelineConfigRequest(entry.RoundId, entry.Mode)
end

return XRaceMatchFlowRequestTimeline
