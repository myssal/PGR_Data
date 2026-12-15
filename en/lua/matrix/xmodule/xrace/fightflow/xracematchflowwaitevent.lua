local XRaceMatchFlowWaitEvent = XClass(require("XFlowTree/Base/XFlowTreeAction"), "XRaceMatchFlowWaitEvent")

function XRaceMatchFlowWaitEvent:Ctor(control)
    self._Control = control
end

function XRaceMatchFlowWaitEvent:OnEnter(entry)
    self._Control:AddEventListener(self:_GetEventId(), self._OnReply, self)
    self:_Start(entry)
end

function XRaceMatchFlowWaitEvent:OnExit()
    self._Control:RemoveEventListener(self:_GetEventId(), self._OnReply, self)
end

---@param success boolean
function XRaceMatchFlowWaitEvent:_OnReply(success)
    self:OnDone(success and self.XFlowTreeEnum.Result.Succeed or self.XFlowTreeEnum.Result.Fail)
end

return XRaceMatchFlowWaitEvent
