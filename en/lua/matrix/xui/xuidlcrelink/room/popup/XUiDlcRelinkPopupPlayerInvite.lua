local XUiGridDlcRelinkPopupPlayerInvite = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkPopupPlayerInvite")
local XUiPanelDlcRelinkRecruitment = require("XUi/XUiDlcRelink/Room/Panel/XUiPanelDlcRelinkRecruitment")
---@class XUiDlcRelinkPopupPlayerInvite : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkPopupPlayerInvite = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupPlayerInvite")

local TabIndex = { Friend = 1, Recruitment = 2 }

--region 生命周期
function XUiDlcRelinkPopupPlayerInvite:OnAwake()
    self.GridFriend.gameObject:SetActiveEx(false)
    self.PanelRecruitment.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()
    self:InitDynamicTable()
end

---@param friendInfoList XDlcRelinkFriend[]
function XUiDlcRelinkPopupPlayerInvite:OnStart(friendInfoList)
    self.FriendInfoList = friendInfoList
    self.SelectedTab = TabIndex.Friend
    self.PanelTab:Init({ self.BtnFriend, self.BtnRecruitment }, handler(self, self.OnTabSelected))
end

function XUiDlcRelinkPopupPlayerInvite:OnEnable()
    self:RefreshView()
    self:RegisterInviteTimer()
end

function XUiDlcRelinkPopupPlayerInvite:OnDisable()
    self:RemoveInviteTimer()
end
--endregion

--region 事件
function XUiDlcRelinkPopupPlayerInvite:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_ROOM_PLAYER_ENTER,
        XEventId.EVENT_DLC_ROOM_PLAYER_LEAVE,
        XEventId.EVENT_DLC_ROOM_CHANGE_LEADER,
        XEventId.EVENT_DLC_ROOM_LEAVE_ROOM,
    }
end

function XUiDlcRelinkPopupPlayerInvite:OnNotify(event, ...)
    if event == XEventId.EVENT_DLC_ROOM_LEAVE_ROOM then
        self:Close()
        return
    end
    self:RefreshInviteIdentity()
end
--endregion

--region Tab
function XUiDlcRelinkPopupPlayerInvite:OnTabSelected(index)
    if index == TabIndex.Recruitment and not self._Control:CanPublishRecruitment() then
        self:RefreshInviteIdentity()
        return
    end
    self.SelectedTab = index
    self:RefreshInvitePanels()
end
--endregion

--region 动态列表
function XUiDlcRelinkPopupPlayerInvite:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    ---@type XDynamicTableNormal
    self.DynamicTable = XDynamicTableNormal.New(self.PanelFriendList)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkPopupPlayerInvite, self)
    self.DynamicTable:SetDelegate(self)
end

---@param grid XUiGridDlcRelinkPopupPlayerInvite
function XUiDlcRelinkPopupPlayerInvite:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self.FriendInfoList[index])
    end
end
--endregion

--region 界面刷新
function XUiDlcRelinkPopupPlayerInvite:RefreshView()
    self:RefreshInviteIdentity()
    self:RefreshInvitedTime()
end

function XUiDlcRelinkPopupPlayerInvite:RefreshInviteIdentity()
    local canRecruit = self._Control:CanPublishRecruitment()
    self.PanelTab.gameObject:SetActiveEx(canRecruit)
    if not canRecruit then
        self.SelectedTab = TabIndex.Friend
    end
    -- 只同步按钮状态
    self.PanelTab:SelectIndex(self.SelectedTab, false)
    self:RefreshInvitePanels()
end

function XUiDlcRelinkPopupPlayerInvite:RefreshInvitePanels()
    local isFriend = self.SelectedTab == TabIndex.Friend
    self.PanelFriendList.gameObject:SetActiveEx(isFriend)
    if isFriend then
        self:CloseRecruitmentPanel()
        self:RefreshFriendList()
        return
    end
    self:RefreshEmptyState(false)
    self:OpenRecruitmentPanel()
end

function XUiDlcRelinkPopupPlayerInvite:OpenRecruitmentPanel()
    if not self.RecruitmentPanel then
        ---@type XUiPanelDlcRelinkRecruitment
        self.RecruitmentPanel = XUiPanelDlcRelinkRecruitment.New(self.PanelRecruitment, self)
    end
    self.RecruitmentPanel:Open()
    self.RecruitmentPanel:RefreshView()
end

function XUiDlcRelinkPopupPlayerInvite:CloseRecruitmentPanel()
    if self.RecruitmentPanel then
        self.RecruitmentPanel:Close()
    else
        self.PanelRecruitment.gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkPopupPlayerInvite:RefreshFriendList()
    self:RefreshEmptyState(XTool.IsTableEmpty(self.FriendInfoList))
    self.DynamicTable:SetDataSource(self.FriendInfoList or {})
    self.DynamicTable:ReloadDataASync()
end

function XUiDlcRelinkPopupPlayerInvite:RefreshEmptyState(isActive)
    if self.PanelNon then
        self.PanelNon.gameObject:SetActiveEx(isActive)
    end
end

function XUiDlcRelinkPopupPlayerInvite:RefreshInvitedTime()
    ---@type XUiGridDlcRelinkPopupPlayerInvite[]
    local gridList = self.DynamicTable:GetGrids()
    if XTool.IsTableEmpty(gridList) then
        return
    end
    for _, grid in pairs(gridList) do
        if grid and grid:IsNodeShow() then
            grid:RefreshState()
        end
    end
end
--endregion

--region 好友邀请
function XUiDlcRelinkPopupPlayerInvite:GetSendChat(friendId)
    local content = self:GetInviteContent()
    if not content then
        return nil
    end

    return {
        ChannelType = ChatChannelType.Private,
        MsgType = ChatMsgType.DlcRoomMsg,
        Content = content,
        TargetIds = { friendId },
    }
end

function XUiDlcRelinkPopupPlayerInvite:GetInviteContent()
    if not XMVCA.XDlcRoom:IsInRoom() then
        return nil
    end

    ---@type XDlcRoomData
    local roomData = XMVCA.XDlcRoom:GetRoomData()
    if not roomData then
        return nil
    end

    local contentId = RoomMsgContentId.FrinedInvite
    local worldId = roomData:GetWorldId()
    local levelId = roomData:GetLevelId()
    local roomId = roomData:GetId()
    local nodeId = roomData:GetNodeId()
    local roomType = MultipleRoomType.DlcWorld

    return XChatData.EncodeRoomMsg(contentId, XPlayer.Id, worldId, roomId, roomType, 0, nodeId, levelId)
end

function XUiDlcRelinkPopupPlayerInvite:OnInviteClick(friendId)
    if not XMVCA.XDlcRoom:IsInRoom() or self._Control:IsInPrepProcess() then
        return false
    end
    local team = XMVCA.XDlcRoom:GetTeam()
    if team and team:IsFull() then
        self._Control:OpenCommonTipMsg(XUiHelper.GetText("DlcMultiplayerFullInvitedTip"))
        return false
    end
    local chat = self:GetSendChat(friendId)
    if not chat then
        return false
    end
    self._Control:SetFriendInvitedTime(friendId, XTime.GetServerNowTimestamp())
    XDataCenter.ChatManager.SendChat(chat, function()
        self._Control:OpenCommonTipMsg(XUiHelper.GetText("OnlineSendWorldSuccess"))
    end, true)
    return true
end
--endregion

--region 邀请倒计时
function XUiDlcRelinkPopupPlayerInvite:RegisterInviteTimer()
    self:RemoveInviteTimer()
    XScheduleManagerPro.ScheduleForever(self.OnInviteTimerTick, self, XScheduleManagerPro.SECOND)
end

function XUiDlcRelinkPopupPlayerInvite:RemoveInviteTimer()
    XScheduleManagerPro.UnSchedule(self.OnInviteTimerTick, self)
end

function XUiDlcRelinkPopupPlayerInvite:OnInviteTimerTick()
    if XTool.UObjIsNil(self.GameObject) then
        self:RemoveInviteTimer()
        return
    end
    self:RefreshInvitedTime()
    if self.RecruitmentPanel and self.RecruitmentPanel:IsNodeShow() then
        self.RecruitmentPanel:RefreshReleaseState()
    end
end
--endregion

--region 按钮
function XUiDlcRelinkPopupPlayerInvite:RegisterUiEvents()
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiDlcRelinkPopupPlayerInvite:OnBtnCloseClick()
    self:Close()
end
--endregion

return XUiDlcRelinkPopupPlayerInvite
