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

---旧探索点读过即消红点；独立 AVG 的完成状态确认后才消。
---@param messagePosId number 交互点位置标识
function XUiGridMainLineBWMessage:_RefreshStateShow(messagePosId)
    local messageControl = self._Control.MessageControl
    local curState = messageControl:GetMessageStateById(messagePosId)
    local enumConst = XMVCA.XMainLineBW.EnumConst
    local messageState = enumConst.MESSAGE_STATE
    if self.GridBtn then
        local showReddot = curState <= messageState.NONE
        if curState == messageState.READ then
            local contentConfig = messageControl:GetMessageBeginContentConfig(messagePosId)
            showReddot = contentConfig ~= nil and contentConfig.Type == enumConst.MESSAGE_CONTENT_TYPE.AVG
        end
        self.GridBtn:ShowReddot(showReddot)
    end

    if self.ImgFinish then
        local isCompleted = curState >= messageState.ALL_READ
        self.ImgFinish.gameObject:SetActiveEx(isCompleted)
    end
end

---按首条内容分流；只有未读的旧探索点在打开时上报 READ。
function XUiGridMainLineBWMessage:_OnBtnClickEvent()
    local positionId = self.MessagePosId
    local messageControl = self._Control.MessageControl
    local contentConfig = messageControl:GetMessageBeginContentConfig(positionId)
    if not contentConfig then
        local positionIdText = tostring(positionId)
        XLog.Error("MainLineBW 交互点缺少首条内容，PositionId=" .. positionIdText)
        return
    end

    local enumConst = XMVCA.XMainLineBW.EnumConst
    local messageContentType = enumConst.MESSAGE_CONTENT_TYPE
    local contentType = contentConfig.Type
    if contentType == messageContentType.AVG then
        XLuaUiManager.Open("UiMainLineBWMessageStoryDetail", positionId)
    elseif contentType == messageContentType.NORMAL or contentType == messageContentType.ITEM_SHOW or contentType == messageContentType.WITH_AUDIO then
        local curState = messageControl:GetMessageStateById(positionId)
        local messageState = enumConst.MESSAGE_STATE
        if curState == messageState.NONE then
            messageControl:DoMainLineBWMessageStateUpdateRequest(positionId, messageState.READ)
        end
        XLuaUiManager.Open("UiMainLineBWPopupExplore", positionId)
    else
        local positionIdText = tostring(positionId)
        local contentTypeText = tostring(contentType)
        local errorMessage = "MainLineBW 交互点首条内容类型无效，PositionId=" .. positionIdText .. ", Type=" .. contentTypeText
        XLog.Error(errorMessage)
    end
end

return XUiGridMainLineBWMessage
