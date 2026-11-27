---@class XUiGridMainLineBWMessage: XUiNode
---@field protected _Control XMainLineBWControl
---@field Parent XUiMainLineBWPanelMessageCom
local XUiGridMainLineBWMessage = XClass(XUiNode, "XUiGridMainLineBWMessage")

function XUiGridMainLineBWMessage:OnStart(messagePosId)
    self.MessagePosId = messagePosId
    if self.GridBtn then
        self.GridBtn:AddEventListener(handler(self, self._OnBtnClickEvent))
    end
end

function XUiGridMainLineBWMessage:Refresh(messagePosId)
    self.MessagePosId = messagePosId or self.MessagePosId
    self:_RefreshIconShow(self.MessagePosId)
    self:_RefreshStateShow(self.MessagePosId)
end

function XUiGridMainLineBWMessage:GetMessagePosId()
    return self.MessagePosId
end

function XUiGridMainLineBWMessage:_RefreshIconShow(messagePosId)
    if self.GridBtn then
        local icon = self._Control.MessageControl:GetMessageIcon(messagePosId)
        if not string.IsNilOrEmpty(icon) then
            self.GridBtn:SetSprite(icon)
        end
    end
end

function XUiGridMainLineBWMessage:_RefreshStateShow(messagePosId)
    local curState = self._Control.MessageControl:GetMessageStateById(messagePosId)
    local messageState = XMVCA.XMainLineBW.EnumConst.MESSAGE_STATE
    if self.GridBtn then
        self.GridBtn:ShowReddot(curState <= messageState.NONE)
    end

    if self.ImgFinish then
        self.ImgFinish.gameObject:SetActiveEx(curState >= messageState.ALL_READ)
    end
end

function XUiGridMainLineBWMessage:_OnBtnClickEvent()
    self:_SetMessageHadRead()
    XLuaUiManager.Open("UiMainLineBWPopupExplore", self.MessagePosId)
end

function XUiGridMainLineBWMessage:_SetMessageHadRead()
    local curState = self._Control.MessageControl:GetMessageStateById(self.MessagePosId)
    local messageState = XMVCA.XMainLineBW.EnumConst.MESSAGE_STATE
    if curState == messageState.NONE then
        self._Control.MessageControl:DoMainLineBWMessageStateUpdateRequest(self.MessagePosId, messageState.READ)
    end
end

return XUiGridMainLineBWMessage
