local WaitEvent = require("XModule/XRace/FightFlow/XRaceMatchFlowWaitEvent")
local XRaceMatchFlowCloseLoading = XClass(WaitEvent, "XRaceMatchFlowCloseLoading")

function XRaceMatchFlowCloseLoading:_GetEventId()
    return XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_CLOSED
end

function XRaceMatchFlowCloseLoading:_Start()
    self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_CLOSE)
end

return XRaceMatchFlowCloseLoading
