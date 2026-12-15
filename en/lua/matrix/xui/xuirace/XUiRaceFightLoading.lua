
---@class XUiRaceFightLoading : XUiRaceFightLoadingPartial
local XUiRaceFightLoading = XLuaUiManager.Register(XLuaUi, "UiRaceFightLoading")

function XUiRaceFightLoading:OnStart(...)
    self._IsClosing = false
    self._Control:AddEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_CLOSE, self._OnClose, self)
end

function XUiRaceFightLoading:OnDestroy()
    self._Control:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_CLOSE, self._OnClose, self)
end

---退场动画节点默认隐藏，直接播会报"隐藏的gameObject不能播放动画"
function XUiRaceFightLoading:_OnClose()
    if self._IsClosing then return end
    self._IsClosing = true
    local director = self:FindPlayable("AnimDisable")
    if not XTool.UObjIsNil(director) then
        local parent = director.transform.parent
        if not XTool.UObjIsNil(parent) and parent.gameObject.activeInHierarchy then
            director.gameObject:SetActive(true)
        end
    end
    if XTool.UObjIsNil(director) or not director.gameObject.activeInHierarchy then
        self:_OnExitFinished(true)
        return
    end
    self:PlayAnimation("AnimDisable", handler(self, self._OnExitFinished))
end

function XUiRaceFightLoading:_OnExitFinished(finished)
    local control = self._Control
    XLuaUiManager.CloseImmediately("UiRaceFightLoading")
    if finished then
        control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_CLOSED, true)
    end
end

return XUiRaceFightLoading
