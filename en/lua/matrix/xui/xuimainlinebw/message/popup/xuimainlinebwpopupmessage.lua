-- v7.0 主线（Haru2 prefab）未读短信弹窗：空花 XUiBigWorldPopupMessage 的独立副本。
-- 仅类名/注册名为主线专属（表行 IsHideFightUi=0、弹窗按归属路由），子节点实现（Chat/Grid 等）仍复用空花共享层。
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiBigWorldPopupMessageGrid = require("XUi/XUiBigWorld/XMessage/Popup/XUiBigWorldPopupMessageGrid")
local XUiBigWorldMessageChat = require("XUi/XUiBigWorld/XMessage/Common/XUiBigWorldMessageChat")

---@class XUiMainLineBWPopupMessage : XBigWorldUi
---@field BtnBgClose XUiComponent.XUiButton
---@field ListContacts UnityEngine.RectTransform
---@field GridContacts UnityEngine.RectTransform
---@field BtnClose XUiComponent.XUiButton
---@field PanelChat UnityEngine.RectTransform
---@field PanelNone UnityEngine.RectTransform
---@field _Control XBigWorldMessageControl
local XUiMainLineBWPopupMessage = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWPopupMessage")

-- region 生命周期

function XUiMainLineBWPopupMessage:OnAwake()
    ---@type XUiBigWorldMessageChat
    self._ChatUi = XUiBigWorldMessageChat.New(self.PanelChat, self, self.XAudioObjectPlayer)
    self._DynamicTable = XDynamicTableNormal.New(self.ListContacts)
    self._CurrrentSelectIndex = 0
    self._MessageList = self._Control:GetUnreadMessageList()

    self:_InitUi()
    self:_RegisterButtonClicks()
end

function XUiMainLineBWPopupMessage:OnStart()
    self._DynamicTable:SetDelegate(self)
    self._DynamicTable:SetProxy(XUiBigWorldPopupMessageGrid, self)
    XMVCA.XBigWorldMessage:RecordStatistical(0, XMVCA.XBigWorldMessage.OperatorType.Enter, 0, self.Name)
end

function XUiMainLineBWPopupMessage:OnEnable()
    self:_RefreshDynamicTable()
    self:_RefreshChatPanel()
    self:_RegisterSchedules()
    self:_RegisterListeners()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBWPopupMessage:OnDisable()
    self:_RemoveSchedules()
    self:_RemoveListeners()
    self._CurrrentSelectIndex = 0
end

function XUiMainLineBWPopupMessage:OnDestroy()
    XMVCA.XBigWorldMessage:RecordStatistical(0, XMVCA.XBigWorldMessage.OperatorType.Leave, 0, self.Name)
end

-- endregion

---@param message XBWMessageEntity
function XUiMainLineBWPopupMessage:RefreshChat(selectIndex, message)
    if XTool.IsNumberValid(self._CurrrentSelectIndex) and self._CurrrentSelectIndex ~= selectIndex then
        ---@type XUiBigWorldPopupMessageGrid
        local grid = self._DynamicTable:GetGridByIndex(self._CurrrentSelectIndex)

        if grid then
            grid:SetSelect(false)
        end
    end
    if self._CurrrentSelectIndex ~= selectIndex then
        self._CurrrentSelectIndex = selectIndex
        self._ChatUi:RefreshChat(message)
    end
end

---@param grid XUiBigWorldPopupMessageGrid
function XUiMainLineBWPopupMessage:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self._DynamicTable:GetData(index)

        grid:Refresh(data, index)
        grid:SetSelect(self._CurrrentSelectIndex == index)
    end
end

-- region 按钮事件

function XUiMainLineBWPopupMessage:OnBtnBgCloseClick()
    self:Close()
end

function XUiMainLineBWPopupMessage:OnBtnCloseClick()
    self:Close()
end

function XUiMainLineBWPopupMessage:OnMessageFinish()
    self:_RefreshDynamicTable()
end

-- endregion

-- region 私有方法

function XUiMainLineBWPopupMessage:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    self:RegisterClickEvent(self.BtnBgClose, self.OnBtnBgCloseClick, true)
    self:RegisterClickEvent(self.BtnClose, self.OnBtnCloseClick, true)
end

function XUiMainLineBWPopupMessage:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBWPopupMessage:_RemoveSchedules()
    -- 在此处移除定时器
end

function XUiMainLineBWPopupMessage:_RegisterListeners()
    -- 在此处注册事件监听
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MESSAGE_FINISH_NOTIFY, self.OnMessageFinish,
        self)
end

function XUiMainLineBWPopupMessage:_RemoveListeners()
    -- 在此处移除事件监听
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_MESSAGE_FINISH_NOTIFY,
        self.OnMessageFinish, self)
end

function XUiMainLineBWPopupMessage:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

function XUiMainLineBWPopupMessage:_RefreshDynamicTable()
    local messageList = self._MessageList

    self.PanelNone.gameObject:SetActiveEx(XTool.IsTableEmpty(messageList))
    self._DynamicTable:SetDataSource(messageList)
    self._DynamicTable:ReloadDataASync()
end

function XUiMainLineBWPopupMessage:_RefreshChatPanel()
    self._ChatUi:RefreshChat()
end

function XUiMainLineBWPopupMessage:_InitUi()
    self.GridContacts.gameObject:SetActiveEx(false)
end

-- endregion

return XUiMainLineBWPopupMessage
