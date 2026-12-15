-- v7.0 主线（Haru2 prefab）强制短信 Tips：空花 XUiBigWorldMessageTips 的独立副本。
-- 仅类名/注册名为主线专属（表行 IsHideFightUi=0、弹窗按归属路由），子节点实现（Chat/Grid 等）仍复用空花共享层。
---@class XUiMainLineBWMessageTips : XBigWorldUi
---@field BtnClick XUiComponent.XUiButton
---@field ImgHead UnityEngine.UI.RawImage
---@field TxtTips UnityEngine.UI.Text
---@field Mask UnityEngine.CanvasGroup
---@field _Control XBigWorldMessageControl
local XUiMainLineBWMessageTips = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWMessageTips")

-- region 生命周期

function XUiMainLineBWMessageTips:OnAwake()
    ---@type XBWMessageData
    self._MessageData = false
    self._SequentialId = 0
    self._IsForce = false
    self._IsOpenedSingle = false

    self:_RegisterButtonClicks()
end

---@param messageData XBWMessageData
function XUiMainLineBWMessageTips:OnStart(messageData, sequentialId)
    self._MessageData = messageData
    self._SequentialId = sequentialId or 0
    
    self:_Init()
    XMVCA.XBigWorldMessage:RecordStatistical(messageData.MessageId, XMVCA.XBigWorldMessage.OperatorType.Enter, 0, self.Name)
end

function XUiMainLineBWMessageTips:OnEnable()
    self:_Refresh()
    self:_PlayEnableAnimation()
    self:_RegisterSchedules()
    self:_RegisterListeners()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBWMessageTips:OnDisable()
    self:_RemoveSchedules()
    self:_RemoveListeners()
end

function XUiMainLineBWMessageTips:OnDestroy()
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_FUNCTION_EVENT_COMPLETE)
    XMVCA.XBigWorldMessage:RecordStatistical(self._MessageData.MessageId, XMVCA.XBigWorldMessage.OperatorType.Leave, 0, self.Name)
    if self._IsForce then
        self:ChangeInput(false)
    end
    --如果是需要接Single界面，则流水线则在Single界面才完成
    if not self._IsOpenedSingle and XTool.IsNumberValid(self._SequentialId) then
        XMVCA.XBigWorldCommon:FinishSequentialJob(self._SequentialId)
    end
end

-- endregion

-- region 按钮事件

function XUiMainLineBWMessageTips:OnBtnClickClick()
    self:_AutoOpenMessage()
end

-- endregion

-- region 私有方法

function XUiMainLineBWMessageTips:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    self:RegisterClickEvent(self.BtnClick, self.OnBtnClickClick, true)
end

function XUiMainLineBWMessageTips:_RegisterSchedules()
    self:_RemoveSchedules()

    if not self._MessageData then
        return
    end

    -- 在此处注册定时器
    XScheduleManagerPro.ScheduleOnce(XUiMainLineBWMessageTips._OnHideMessageTipScheduleCb, self, self._Control:GetMessageTipShowTime() * XScheduleManagerPro.SECOND)

end

function XUiMainLineBWMessageTips:_RemoveSchedules()
    -- 在此处移除定时器
    XScheduleManagerPro.UnSchedule(XUiMainLineBWMessageTips._OnHideMessageTipScheduleCb, self)
end

function XUiMainLineBWMessageTips:_RegisterListeners()
    -- 在此处注册事件监听
end

function XUiMainLineBWMessageTips:_RemoveListeners()
    -- 在此处移除事件监听
end

function XUiMainLineBWMessageTips:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

function XUiMainLineBWMessageTips:_Refresh()
    if self._MessageData then
        self.ImgHead:SetRawImage(self._Control:GetContactsIconByMessageId(self._MessageData.MessageId))
    end
end

function XUiMainLineBWMessageTips:_PlayEnableAnimation()
    self:PlayAnimationWithMask("Enable", function()
        self.Mask.gameObject:SetActiveEx(self._IsForce or false)
    end)
end

function XUiMainLineBWMessageTips:_PlayDisableAnimation()
    self:PlayAnimationWithMask("Disable", function()
        if self._IsForce then
            self:_AutoOpenMessage()
        else
            self:Close()
        end
    end)
end

function XUiMainLineBWMessageTips:_AutoOpenMessage()
    local messageData = self._MessageData

    if messageData then
        if self._IsOpenedSingle then
            XLog.Error("[BigWorldMessage]: Repeat Open Single Message Tips.")
            return
        end

        self._IsOpenedSingle = true
        self:InsertQueueBeforeClose(XMVCA.XBigWorldMessage:GetUiName("UiBigWorldPopupMessageSingle"), messageData.MessageId, self._SequentialId)
    else
        self:Close()
    end
end

function XUiMainLineBWMessageTips:_Init()
    self._IsForce = self._Control:CheckMessageIsForcePlay(self._MessageData.MessageId)
    self.Mask.gameObject:SetActiveEx(true)
    self:ChangeInput(self._IsForce)
    self:ChangeHideFightUi(self._IsForce)
    if self._IsForce then
        self:ChangePopupUiArgByIndex(1, 1)
    else
        self:ChangePopupUiArgByIndex(1, 0)
    end
end

-- endregion

function XUiMainLineBWMessageTips:_OnHideMessageTipScheduleCb()
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_RECEIVE_MESSAGE_NOTIFY)
    self:_PlayDisableAnimation()
end

return XUiMainLineBWMessageTips
