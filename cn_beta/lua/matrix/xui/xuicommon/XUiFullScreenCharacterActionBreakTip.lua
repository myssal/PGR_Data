
local XUiFullScreenCharacterActionBreakTip = XLuaUiManager.Register(XLuaUi, "UiFullScreenCharacterActionBreakTip")

function XUiFullScreenCharacterActionBreakTip:OnAwake()
    XUiHelper.RegisterClickEvent(self, self.BtnClose, self.OnCloseCb)
    XUiHelper.RegisterClickEvent(self, self.BtnMask, self.OnBtnMaskClick)
    self.IsShowBtnClose = false
    self.NextAutoHideBtnTimeStamp = nil

    XScheduleManagerPro.ScheduleForever(XUiFullScreenCharacterActionBreakTip._OnActionStateUpdateScheduleCb, self, XScheduleManagerPro.SECOND, 0)
end

function XUiFullScreenCharacterActionBreakTip:UpdateSecond()
    if self.IsShowBtnClose and os.time() >= self.NextAutoHideBtnTimeStamp then
        self:OnBtnMaskClick()
    end

    if not self:CheckCanPlayActionByMainUi() then
        self:OnCloseCb()
    end

    -- 这里要屏蔽特殊动作的情况，特殊动作播完后会盖上一个SpecialTip用于选择播放其他特殊动作，不屏蔽BreakTips会被删掉
    if not self.IsSpecialAction and not self:CheckIsTop() and XLuaUiManager.IsUiLoad(self.Name) then
        XLuaUiManager.Remove(self.Name)
    end
end

function XUiFullScreenCharacterActionBreakTip:CheckCanPlayActionByMainUi()
    local targetUiName = "UiMain"
    local isMainUiLoad = XLuaUiManager.IsUiLoad(targetUiName)
    local isMainUiShow = XLuaUiManager.IsUiShow(targetUiName)
    if isMainUiLoad and not isMainUiShow then
        return false
    end

    return true
end

function XUiFullScreenCharacterActionBreakTip:CheckIsTop()
    local topUiName =  XLuaUiManager.GetTopUiName()
    local isTop = topUiName == self.Name
    return isTop
end

function XUiFullScreenCharacterActionBreakTip:OnBtnMaskClick()
    if self.IsShowBtnClose then
        self:PlayAnimationWithMask("BtnCloseDisable")
    else
        self:PlayAnimationWithMask("BtnCloseEnable")
        self.NextAutoHideBtnTimeStamp = os.time() + 2
    end

    self.IsShowBtnClose = not self.IsShowBtnClose
end

function XUiFullScreenCharacterActionBreakTip:OnDestroy()
    XScheduleManagerPro.UnSchedule(XUiFullScreenCharacterActionBreakTip._OnActionStateUpdateScheduleCb, self)
end

function XUiFullScreenCharacterActionBreakTip:OnCloseCb()
    self:Close()
end

---@param isSpecialAction boolean|nil
function XUiFullScreenCharacterActionBreakTip:OnEnable(isSpecialAction)
    self.IsSpecialAction = isSpecialAction == true
    -- 普通动作播放完后会自动关闭BreakTips，特殊动作不能关，因为SpecialTip在时还需要显示，其他逻辑会在播完最后一个特殊动作时关掉
    if not self.IsSpecialAction then
        XEventManager.AddEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_END, self.OnCloseCb, self)
    end
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UIMAIN_DISABLE, self.OnCloseCb, self)
end

function XUiFullScreenCharacterActionBreakTip:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_ROLE_ACTION_UIANIM_END, self.OnCloseCb, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_DISABLE, self.OnCloseCb, self)
end

function XUiFullScreenCharacterActionBreakTip:_OnActionStateUpdateScheduleCb()
    self:UpdateSecond()
end
