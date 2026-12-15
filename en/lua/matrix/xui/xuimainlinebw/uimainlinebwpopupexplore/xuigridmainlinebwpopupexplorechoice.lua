---@class XUiGridMainLineBWPopupExploreChoice: XUiNode
---@field protected _Control XMainLineBWControl
---@field Parent XUiMainLineBWPopupExplore
local XUiGridMainLineBWPopupExploreChoice = XClass(XUiNode, "XUiGridMainLineBWPopupExploreChoice")

function XUiGridMainLineBWPopupExploreChoice:OnStart(clickHandler, ownMessageId)
    self._ClickHandler = clickHandler
    self.OwnMessageId = ownMessageId
    self.GridBtn:AddEventListener(handler(self, self.OnBtnClickEvent))
end

function XUiGridMainLineBWPopupExploreChoice:OnDestroy()
    self._ClickHandler = nil
end

function XUiGridMainLineBWPopupExploreChoice:Refresh(index, contentId, content)
    self.Index = index
    self.ContentId = contentId
    self.GridBtn:SetNameByGroup(0, content)

    -- 判断本地缓存，过去是否选择过
    self:_RefreshHistoryShow()
end

--- 新版预制体以按钮状态显示历史选择，阅读数据仍来自 BW。
function XUiGridMainLineBWPopupExploreChoice:_RefreshHistoryShow()
    local allReadState = XMVCA.XMainLineBW.EnumConst.MESSAGE_STATE.ALL_READ
    local isAllRead = XTool.IsNumberValidEx(self.OwnMessageId) and self._Control.MessageControl:GetMessageStateById(self.OwnMessageId) == allReadState
    local isChoiceSelected = isAllRead or self._Control.MessageControl:CheckContentChoiceHasSelected(self.ContentId, self.Index)
    local buttonState = isChoiceSelected and CS.UiButtonState.Disable or CS.UiButtonState.Normal
    self.GridBtn:SetButtonState(buttonState)
end

function XUiGridMainLineBWPopupExploreChoice:OnBtnClickEvent()
    if self._ClickHandler then
        self._ClickHandler(self.Index)
    end

    self._Control.MessageControl:SetContentChoiceHasSelected(self.ContentId, self.Index)
    self:_RefreshHistoryShow()
end

return XUiGridMainLineBWPopupExploreChoice
