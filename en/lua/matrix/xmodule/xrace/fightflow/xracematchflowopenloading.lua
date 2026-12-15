local WaitEvent = require("XModule/XRace/FightFlow/XRaceMatchFlowWaitEvent")
local XRaceMatchFlowOpenLoading = XClass(WaitEvent, "XRaceMatchFlowOpenLoading")

function XRaceMatchFlowOpenLoading:_GetEventId()
    return XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_READY
end

function XRaceMatchFlowOpenLoading:_Start(entry)
    entry.LoadingOpened = true
    self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_OPEN)
end

return XRaceMatchFlowOpenLoading
