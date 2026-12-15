---@class XUiDlcRelinkFightCd : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkFightCd = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkFightCd")

--region 生命周期
function XUiDlcRelinkFightCd:OnAwake()
    ---@type XAudioObjectPlayer
    self.AudioPlayer = self.Transform:GetComponent(typeof(CS.XAudioObjectPlayer))
    self:RegisterUiEvents()
end

function XUiDlcRelinkFightCd:OnEnable()
    -- 倒计时期间屏蔽引导
    XDataCenter.GuideManager.SetDisableGuide(true)
    self._LockEventDispatched = self._Control:IsPrepLockNotifiedByServer()
    self:RefreshCountDown(true)
    self:StartCountDownTimer()
end

function XUiDlcRelinkFightCd:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_PREP_LOCK, -- 全员备战完成提前锁定
    }
end

function XUiDlcRelinkFightCd:OnNotify(event, ...)
    if event == XEventId.EVENT_DLC_RELINK_PREP_LOCK then
        self._LockEventDispatched = true
        self:RefreshCountDown()
    end
end

function XUiDlcRelinkFightCd:OnDisable()
    XDataCenter.GuideManager.SetDisableGuide(false)
    self:StopCountDownTimer()
end
--endregion

--region 倒计时
-- 备战到锁定由客户端按LockTime本地切换，需轮询驱动
function XUiDlcRelinkFightCd:StartCountDownTimer()
    self:StopCountDownTimer()
    self.CountDownTimer = XScheduleManager.ScheduleForeverEx(function()
        if XTool.UObjIsNil(self.GameObject) then
            self:StopCountDownTimer()
            return
        end
        self:RefreshCountDown()
    end, XScheduleManager.SECOND)
end

function XUiDlcRelinkFightCd:StopCountDownTimer()
    if self.CountDownTimer then
        XScheduleManager.UnSchedule(self.CountDownTimer)
        self.CountDownTimer = nil
    end
end

-- 秒数为备战到开战的总剩余
---@param refreshLockOnEnable boolean|nil 浮层恢复时重新检查锁定后的房间状态
function XUiDlcRelinkFightCd:RefreshCountDown(refreshLockOnEnable)
    local remainSecond = self._Control:GetPrepStartRemainSeconds()
    -- 倒计时结束直接关闭界面
    if remainSecond <= 0 then
        self:StopCountDownTimer()
        self:Close()
        return
    end

    local stage = self._Control:GetPrepStage()
    local isLock = stage == XEnumConst.DlcRelink.PrepStage.Lock
    self:RefreshTitle(isLock)
    self:RefreshTime(isLock, remainSecond)

    local isStageChanged = stage ~= self._LastStage
    self._LastStage = stage

    -- 转入【前往战场】
    if isLock and (isStageChanged or refreshLockOnEnable) then
        if isStageChanged then
            if self.AudioPlayer then
                self.AudioPlayer:PlayByKeyName("CountDown")
            end
        end
        -- 到点锁定服务端不下发，由本层补发驱动房间界面；与 PREP_LOCK 互斥
        if not self._LockEventDispatched then
            self._LockEventDispatched = true
            XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_PREP_STAGE_CHANGE)
        end
        -- 不在房间界面时把玩家拉回来
        if not XUiManager.CheckTopUi(CsXUiType.Normal, "UiDlcRelinkRoom") then
            self._Control:CommonRunRelinkRoomUiHandle()
        end
    end
end

function XUiDlcRelinkFightCd:RefreshTitle(isLock)
    self.TxtTitle.text = self._Control:GetClientConfig("PrepCountDownTitle", isLock and 2 or 1)
end

function XUiDlcRelinkFightCd:RefreshTime(isLock, remainSecond)
    self.TxtTime.text = remainSecond
    local color = self._Control:GetClientConfig("PrepCountDownColor", isLock and 2 or 1)
    if not string.IsNilOrEmpty(color) then
        self.TxtTime.color = XUiHelper.Hexcolor2Color(color)
    end
end
--endregion

--region UI事件注册
function XUiDlcRelinkFightCd:RegisterUiEvents()
    self.BtnFightCd:AddEventListener(handler(self, self.OnBtnFightCdClick))
end

function XUiDlcRelinkFightCd:OnBtnFightCdClick()
    self._Control:CommonRunRelinkRoomUiHandle()
end
--endregion

return XUiDlcRelinkFightCd
