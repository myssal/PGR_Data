---@class XUiMainLineBWTeachTips : XBigWorldUi
---@field BtnTeach XUiComponent.XUiButton
---@field BtnClose XUiComponent.XUiButton
---@field ImgNomalFillBar UnityEngine.RectTransform
---@field ImgPressFillBar UnityEngine.RectTransform
---@field _Control XBigWorldTeachControl
local XUiMainLineBWTeachTips = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWTeachTips")

function XUiMainLineBWTeachTips:OnAwake()
    self._TeachId = 0
    self._Timer = false
    self._ShowTime = 0
    self._BeginTime = 0

    self:_RegisterButtonClicks()
end

function XUiMainLineBWTeachTips:OnStart(teachId)
    self._TeachId = teachId
end

function XUiMainLineBWTeachTips:OnEnable()
    self:_Refresh()
    self:_RegisterListeners()
    self:_RegisterSchedules()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBWTeachTips:OnDisable()
    self:_RemoveListeners()
    self:_RemoveSchedules()
end

function XUiMainLineBWTeachTips:OnDestroy()
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_TEACH_TIP_CLOSE)
end

function XUiMainLineBWTeachTips:OnGetEvents()
    return {
        CS.XEventId.EVENT_UI_AWAKE,
        CS.XEventId.EVENT_UI_DESTROY,
    }
end

function XUiMainLineBWTeachTips:OnNotify(event, ui)
    if event == CS.XEventId.EVENT_UI_AWAKE then
        local uiName = self:_GetUiNameByUiData(ui)
        
        if uiName then
            if XMVCA.XBigWorldUI:IsPauseFight(uiName) then
                self:_RemoveSchedules()
            end
        end
    elseif event == CS.XEventId.EVENT_UI_DESTROY then
        local uiName = self:_GetUiNameByUiData(ui)
        
        if uiName then
            if XMVCA.XBigWorldUI:IsPauseFight(uiName) then
                self:_Refresh()
            end
        end
    end
end

function XUiMainLineBWTeachTips:Close()
    XMVCA.XBigWorldUI:Close(self.Name, function()
        XMVCA.XBigWorldTeach:TryShowTeach()
    end)
end
-- region 按钮事件

function XUiMainLineBWTeachTips:OnBtnTeachClick()
    self._Control:ReadTeach(self._TeachId, function()
        XMVCA.XBigWorldUI:Close(self.Name, function()
            XMVCA.XBigWorldUI:Open("UiMainLineBWPopupTeach", self._TeachId)
        end)
    end)
end

function XUiMainLineBWTeachTips:OnBtnCloseClick()
    self:Close()
end

-- endregion

-- region 私有方法

function XUiMainLineBWTeachTips:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    self.BtnTeach:AddEventListener(handler(self, self.OnBtnTeachClick))
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiMainLineBWTeachTips:_RegisterListeners()
    -- 在此处注册事件监听
end

function XUiMainLineBWTeachTips:_RemoveListeners()
    -- 在此处移除事件监听
end

function XUiMainLineBWTeachTips:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBWTeachTips:_RemoveSchedules()
    -- 在此处移除定时器
    if self._Timer then
        XScheduleManager.UnSchedule(self._Timer)
        self._Timer = false
    end
end

function XUiMainLineBWTeachTips:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

function XUiMainLineBWTeachTips:_Refresh()
    self._ShowTime = self._Control:GetTeachTipShowTime()
    self._BeginTime = CS.UnityEngine.Time.time
    self.BtnTeach:SetNameByGroup(0, self._Control:GetTeachTitleByTeachId(self._TeachId))
    self.ImgNomalFillBar.fillAmount = 1
    self.ImgPressFillBar.fillAmount = 1

    self._Timer = XScheduleManager.ScheduleForever(Handler(self, self._Update), 1)
end

function XUiMainLineBWTeachTips:_Update()
    local offsetTime = (CS.UnityEngine.Time.time - self._BeginTime)
    
    self.ImgNomalFillBar.fillAmount = 1 - offsetTime / self._ShowTime
    self.ImgPressFillBar.fillAmount = 1 - offsetTime / self._ShowTime

    if offsetTime > self._ShowTime then
        self:_RemoveSchedules()
        self:Close()
    end
end

function XUiMainLineBWTeachTips:_GetUiNameByUiData(ui)
    if ui then
        local uiData = ui.UiData

        if uiData then
            return uiData.UiName
        end
    end

    return nil
end

-- endregion

return XUiMainLineBWTeachTips
