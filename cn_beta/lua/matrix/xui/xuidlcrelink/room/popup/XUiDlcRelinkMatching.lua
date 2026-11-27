---@class XUiDlcRelinkMatching : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkMatching = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkMatching")

function XUiDlcRelinkMatching:OnAwake()
    self:RegisterUiEvents()
end

function XUiDlcRelinkMatching:OnStart()
    self.CountdownGroup.gameObject:SetActiveEx(true)
    self.TimeUpGroup.gameObject:SetActiveEx(false)
    self.ElapsedSeconds = 0
    self.IsMatchSuccess = false
    self:BeginMatching()
end

function XUiDlcRelinkMatching:OnEnable()
    -- 匹配期间屏蔽引导
    XDataCenter.GuideManager.SetDisableGuide(true)
end

function XUiDlcRelinkMatching:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_ROOM_MATCH_SUCCESS,
    }
end

function XUiDlcRelinkMatching:OnNotify(event, ...)
    if event == XEventId.EVENT_DLC_ROOM_MATCH_SUCCESS then
        self:OnMatchSuccess()
    end
end

function XUiDlcRelinkMatching:OnDisable()
    XDataCenter.GuideManager.SetDisableGuide(false)
end

function XUiDlcRelinkMatching:OnDestroy()
    self:StopMatchingTimer()
    self:StopMatchSuccessAnimation()
    -- 兜底复位
    XMVCA.XDlcRelink:SetSkipBackRoom(false)
end

function XUiDlcRelinkMatching:OnClose()
    if self.IsMatchSuccess then
        return
    end
    self:Close()
end

function XUiDlcRelinkMatching:BeginMatching()
    self:StopMatchingTimer()
    XScheduleManagerPro.ScheduleForeverEx(self._OnBeginMatchingScheduleCb, self, XScheduleManagerPro.SECOND)
end

function XUiDlcRelinkMatching:StopMatchingTimer()
    XScheduleManagerPro.UnSchedule(self._OnBeginMatchingScheduleCb, self)
end

function XUiDlcRelinkMatching:OnMatchSuccess()
    if self.IsMatchSuccess then
        return
    end
    self.IsMatchSuccess = true
    self:StopMatchingTimer()
    self.CountdownGroup.gameObject:SetActiveEx(false)
    self.TimeUpGroup.gameObject:SetActiveEx(true)

    -- 房间内保留即时刷新，房间外等成功展示结束后再返回。
    if not XUiManager.CheckTopUi(CsXUiType.Normal, "UiDlcRelinkRoom") then
        XMVCA.XDlcRelink:SetSkipBackRoom(true)
    end
    -- 保持匹配浮层占用串行队列，动画完成并关闭后再展示备战倒计时。
    self.IsMatchSuccessAnimationPlaying = true
    XLuaUiManager.SetMask(true, self.Name)
    self.AnimEnable.gameObject:PlayTimelineAnimation(function(isFinished)
        if not self.IsMatchSuccessAnimationPlaying then
            return
        end
        self.IsMatchSuccessAnimationPlaying = false
        XLuaUiManager.SetMask(false, self.Name)
        XMVCA.XDlcRelink:SetSkipBackRoom(false)
        -- Timeline 被隐藏或停止时也会回调，但不应继续回房。
        if not isFinished or XTool.UObjIsNil(self.GameObject) then
            return
        end
        if not XUiManager.CheckTopUi(CsXUiType.Normal, "UiDlcRelinkRoom") then
            self._Control:CommonRunRelinkRoomUiHandle()
        end
        self:Close()
    end)
end

function XUiDlcRelinkMatching:StopMatchSuccessAnimation()
    if not self.IsMatchSuccessAnimationPlaying then
        return
    end
    self.IsMatchSuccessAnimationPlaying = false
    if not XTool.UObjIsNil(self.AnimEnable) then
        self.AnimEnable.gameObject:StopTimelineAnimation(true, false)
    end
    XLuaUiManager.SetMask(false, self.Name)
    XMVCA.XDlcRelink:SetSkipBackRoom(false)
end

function XUiDlcRelinkMatching:RegisterUiEvents()
    self.BtnMatching:AddEventListener(handler(self, self.OnBtnMatchingClick))
end

function XUiDlcRelinkMatching:OnBtnMatchingClick()
    if self.IsMatchSuccess then
        return
    end
    self._Control:CommonRunRelinkRoomUiHandle()
end

function XUiDlcRelinkMatching:_OnBeginMatchingScheduleCb()
    if XTool.UObjIsNil(self.TxtTime) then
        return
    end

    self.ElapsedSeconds = (self.ElapsedSeconds or 0) + 1
    local m = math.floor(self.ElapsedSeconds / 60)
    local s = self.ElapsedSeconds % 60
    self.TxtTime.text = string.format("%02d:%02d", m, s)
end

return XUiDlcRelinkMatching
