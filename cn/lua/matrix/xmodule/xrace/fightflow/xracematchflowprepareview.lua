local WaitEvent = require("XModule/XRace/FightFlow/XRaceMatchFlowWaitEvent")
local XRaceMatchFlowPrepareView = XClass(WaitEvent, "XRaceMatchFlowPrepareView")

function XRaceMatchFlowPrepareView:Ctor(control, flow)
    self._Flow = flow
end

function XRaceMatchFlowPrepareView:_GetEventId()
    return XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_READY
end

function XRaceMatchFlowPrepareView:OnEnter(entry)
    self._ViewOpened = false
    self._ViewReady = false
    self._Control:AddEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_OPENED, self._OnViewOpened, self)
    self.Super.OnEnter(self, entry)
end

function XRaceMatchFlowPrepareView:OnExit()
    self._Control:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_VIEW_OPENED, self._OnViewOpened, self)
    self.Super.OnExit(self)
end

function XRaceMatchFlowPrepareView:_Start(entry)
    self._Flow:LoadScene(entry)
end

function XRaceMatchFlowPrepareView:_OnViewOpened()
    self._ViewOpened = true
    self:_TryFinish()
end

function XRaceMatchFlowPrepareView:_OnReply(success)
    self._ViewReady = success
    self:_TryFinish()
end

---界面打开与就绪是两个异步信号，先后不定
function XRaceMatchFlowPrepareView:_TryFinish()
    if self._ViewOpened and self._ViewReady then
        self:OnDone(self.XFlowTreeEnum.Result.Succeed)
    end
end

return XRaceMatchFlowPrepareView
