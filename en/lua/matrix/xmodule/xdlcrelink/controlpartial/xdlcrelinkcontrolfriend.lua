---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 好友相关

--- 打开好友邀请UI
---@param uiName string UI名称
function XDlcRelinkControl:OpenFriendInviteUi(uiName)
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.SocialFriend) then
        return
    end

    local nowTime = XTime.GetServerNowTimestamp()
    if self:ShouldRefreshFriendCache(nowTime) then
        self:RefreshFriendCache(uiName)
    else
        XLuaUiManager.Open(uiName, self.FriendCache)
    end
end

--- 检查是否需要刷新好友缓存
---@param nowTime number 当前时间
---@return boolean
function XDlcRelinkControl:ShouldRefreshFriendCache(nowTime)
    return not self.FriendCache or self.LastFriendInfoSyncTime + self.FriendInfoSyncTime <= nowTime
end

--- 刷新好友缓存
---@param uiName string UI名称
function XDlcRelinkControl:RefreshFriendCache(uiName)
    local friendList = XDataCenter.SocialManager.GetFriendList()
    if XTool.IsTableEmpty(friendList) then
        self.FriendCache = {}
        self.FriendInvitedTimeMap = {}
        XLuaUiManager.Open(uiName, self.FriendCache)
        return
    end

    local playerIds = {}
    for _, friend in pairs(friendList) do
        table.insert(playerIds, friend.FriendId)
    end
    self:RequestFriendInfoFromServer(playerIds, uiName)
end

--- 从服务器请求好友信息
---@param playerIds table<number> 玩家ID列表
---@param uiName string UI名称
function XDlcRelinkControl:RequestFriendInfoFromServer(playerIds, uiName)
    XDataCenter.SocialManager.GetPlayerInfoListByServer(playerIds, function(friendInfoList)
        self:UpdateFriendCache(friendInfoList)
        if not XMVCA.XDlcRoom:IsInRoom() or self:IsInPrepProcess() then
            return
        end
        XLuaUiManager.Open(uiName, self.FriendCache)
    end)
end

--- 更新好友缓存
---@param friendInfoList XDlcRelinkFriend[] 好友信息列表
function XDlcRelinkControl:UpdateFriendCache(friendInfoList)
    self.FriendCache = {}
    self.LastFriendInfoSyncTime = XTime.GetServerNowTimestamp()

    self:SortFriendList(friendInfoList)

    for i, friendInfo in pairs(friendInfoList) do
        self.FriendCache[i] = friendInfo
    end
end

--- 获取本地发起邀请的时间戳
---@param friendId number 玩家Id
---@return number
function XDlcRelinkControl:GetFriendInvitedTime(friendId)
    return self.FriendInvitedTimeMap[friendId] or 0
end

--- 记录本地发起邀请的时间戳
---@param friendId number 玩家Id
---@param time number 时间戳
function XDlcRelinkControl:SetFriendInvitedTime(friendId, time)
    self.FriendInvitedTimeMap[friendId] = time
end

--- 排序好友列表
---@param friendInfoList XDlcRelinkFriend[] 好友信息列表
function XDlcRelinkControl:SortFriendList(friendInfoList)
    if not friendInfoList or #friendInfoList <= 1 then
        return friendInfoList or {}
    end
    table.sort(friendInfoList, function(a, b)
        return self:CompareFriends(a, b)
    end)
    return friendInfoList
end

--- 比较两个好友的排序优先级
---@param friendA XDlcRelinkFriend 好友A
---@param friendB XDlcRelinkFriend 好友B
---@return boolean
function XDlcRelinkControl:CompareFriends(friendA, friendB)
    -- 在线状态优先
    if friendA.IsOnline ~= friendB.IsOnline then
        return friendA.IsOnline
    end

    if friendA.IsOnline then
        return self:CompareOnlineFriends(friendA, friendB)
    else
        return self:CompareOfflineFriends(friendA, friendB)
    end
end

--- 比较在线好友
---@param friendA XDlcRelinkFriend 好友A
---@param friendB XDlcRelinkFriend 好友B
---@return boolean
function XDlcRelinkControl:CompareOnlineFriends(friendA, friendB)
    -- 都在线，按亲密度、等级降序
    if friendA.FriendExp ~= friendB.FriendExp then
        return friendA.FriendExp > friendB.FriendExp
    end
    return friendA.Level > friendB.Level
end

--- 比较离线好友
---@param friendA XDlcRelinkFriend 好友A
---@param friendB XDlcRelinkFriend 好友B
---@return boolean
function XDlcRelinkControl:CompareOfflineFriends(friendA, friendB)
    -- 都不在线，按最后登录时间、亲密度、等级降序
    if friendA.LastLoginTime ~= friendB.LastLoginTime then
        return friendA.LastLoginTime > friendB.LastLoginTime
    end
    if friendA.FriendExp ~= friendB.FriendExp then
        return friendA.FriendExp > friendB.FriendExp
    end
    return friendA.Level > friendB.Level
end

--endregion

--region 聊天招募
--- 获取可招募的模式列表，按 SubMode、ChapterId、LevelId 降序排列。
function XDlcRelinkControl:GetRecruitmentModeList()
    local result = {}
    for _, chapterId in ipairs(self:GetActivityNormalChapterIds()) do
        if self:CheckChapterUnlock(chapterId) then
            for _, levelId in ipairs(self:GetChapterLevelIds(chapterId)) do
                if self:CheckLevelUnlock(levelId) then
                    table.insert(result, { SubMode = XEnumConst.DlcRelink.RoomSubMode.Casual, LevelId = levelId, ChapterId = chapterId })
                end
            end
        end
    end
    if self:CheckFinalRankingIsOpen() then
        table.insert(result, { SubMode = XEnumConst.DlcRelink.RoomSubMode.Rank, LevelId = 0, ChapterId = 0 })
    end
    table.sort(result, function(a, b)
        if a.SubMode ~= b.SubMode then
            return a.SubMode > b.SubMode
        end
        if a.ChapterId ~= b.ChapterId then
            return a.ChapterId > b.ChapterId
        end
        return a.LevelId > b.LevelId
    end)
    return result
end

--- 招募评分，非正数或无效值归零，向下取整。
function XDlcRelinkControl:NormalizeRecruitmentScore(value)
    local score = tonumber(value)
    if not score or score <= 0 or score == math.huge then
        return 0
    end
    return math.floor(score)
end

function XDlcRelinkControl:CanPublishRecruitment()
    if not XMVCA.XDlcRoom:IsInRoom() then
        return false
    end
    local team = XMVCA.XDlcRoom:GetTeam()
    return team and team:IsSelfLeader() or false
end

function XDlcRelinkControl:GetRecruitmentRecord()
    return self._Model:GetRecruitmentRecord()
end

function XDlcRelinkControl:GetRecruitmentCooldown()
    return self._Model:GetRecruitmentCooldown(XTime.GetServerNowTimestamp())
end

-- 计算 UTF-8 字符长度
function XDlcRelinkControl:GetInputLength(text)
    local s = text or ""
    local len = 0
    for _, _ in utf8.codes(s) do
        len = len + 1
    end
    return len
end

--- 检查招募表单，失败时返回对应提示文本。
---@param draft XDlcRelinkRecruitmentDraft
---@return boolean isValid 是否通过校验
---@return string errorText 校验失败的提示文本，成功时为空字符串
function XDlcRelinkControl:CheckRecruitmentForm(draft)
    if not draft.ToWorld and not draft.ToGuild then
        return false, self:GetClientConfig("RecruitmentSelectChannel")
    end
    local isModeSelected = false
    for _, mode in ipairs(self:GetRecruitmentModeList()) do
        if mode.SubMode == draft.SubMode and mode.LevelId == draft.LevelId then
            isModeSelected = true
            break
        end
    end
    if not isModeSelected then
        return false, self:GetClientConfig("RecruitmentSelectLevel")
    end
    local length = self:GetInputLength(draft.Text)
    if length > self:GetRecruitmentTextMaxLength() then
        return false, self:GetClientConfig("RecruitmentTextTooLong")
    end
    return true, ""
end

---@param draft XDlcRelinkRecruitmentDraft
---@param onSuccess function|nil 服务端确认发送招募成功后通知界面
function XDlcRelinkControl:RequestPublishRecruitment(draft, onSuccess)
    if not self:CanPublishRecruitment() then
        self:OpenCommonTipText("RecruitmentLeaderOnly")
        return false
    end
    local cooldown = self:GetRecruitmentCooldown()
    if cooldown > 0 then
        self:OpenCommonTipMsg(string.format(self:GetClientConfig("RecruitmentCooldown"), cooldown))
        return false
    end
    local isValid, errorText = self:CheckRecruitmentForm(draft)
    if not isValid then
        self:OpenCommonTipMsg(errorText)
        return false
    end

    if not self:AbleSyncDataToMatchServer() then
        return false
    end

    local channelList = {}
    if draft.ToWorld then
        table.insert(channelList, ChatChannelType.World)
    end
    if draft.ToGuild then
        table.insert(channelList, ChatChannelType.Guild)
    end
    local duration = self:GetRecruitmentCooldownDuration()
    self._Model:StartRecruitmentCooldown(XTime.GetServerNowTimestamp(), duration)
    self:RequestAnnounceRecruitment(draft.Text, channelList, draft.Score, draft.SubMode, draft.LevelId, function(res)
        self._Model:RecordRecruitmentPublished(draft)
        local channels = res.ChannelList
        if XTool.IsTableEmpty(channels) then
            XLog.Error("DlcRoomAnnounceRecruitResponse 成功但 ChannelList 为空")
            return
        end
        for _, channel in ipairs(channels) do
            if channel == ChatChannelType.World then
                self:SwitchToRecruitmentChatChannel(function()
                    self:RequestAnnounceRecruitmentAct(onSuccess)
                end)
                return
            end
        end
        self:RequestAnnounceRecruitmentAct(onSuccess)
    end)
    return true
end

function XDlcRelinkControl:SwitchToRecruitmentChatChannel(onSuccess)
    local channelId = XDataCenter.ChatManager.GetRecruitChannelId()
    if channelId <= 0 then
        self:OpenCommonTipText("RecruitmentChannelUnavailable")
        return
    end
    -- 已在招募频道时直接返回成功
    if channelId == XDataCenter.ChatManager.GetCurrentChatChannelId() then
        onSuccess()
        return
    end
    XDataCenter.ChatManager.SelectChatChannel(channelId, onSuccess)
end
--endregion

return XDlcRelinkControl
