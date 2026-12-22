local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")

--打开界面的参数，占用原本传频道类型的参数位。
--频道类型是数值、本结构是表，按类型区分，与既有调用方式并存
---@class XUiChatServeMainOpenParam
---@field ChannelType number 初始选中的频道类型，取值见ChatChannelType
---@field ChannelId number|nil 初始所在的世界子频道号（客户端号段），仅频道类型为世界时有效

---@class XUiChatServeMain : XLuaUi
---@field private _OpenChannelId number|nil 打开界面时指定的世界子频道号，首次刷新消费后清空
---@field private _IsChatActive boolean 聊天界面是否处于启用状态
---@field private _ChannelSwitchPending boolean 是否有世界分片切换请求在途
---@field private _ChannelSwitchTarget number|nil 最近一次期望切换到的世界分片号
---@field private _ChannelSwitchSuccess function|nil 最近一次分片切换的成功回调
---@field private _ChannelSwitchFailed function|nil 最近一次分片切换的失败回调
---@field private _IsActivityChannelList boolean|nil 当前子频道选单是否处于活动频道模式
---@field private _ActivityChannelInfos table[]|nil 活动子频道选单数据源，与世界频道 ChannelInfos 隔离
---@field private _SelectedActivityChannelId string|nil 活动子频道选单中当前点选的频道Id，与世界频道 CurrentSelectedChannel 隔离
local XUiChatServeMain = XLuaUiManager.Register(XLuaUi, "UiChatServeMain")
local XUiPanelChatContent = require('XUi/XUiChatServe/XUiPanelChatContent')

local ToggleName = {
    CS.XTextManager.GetText("World"),
    CS.XTextManager.GetText("Team"),
    CS.XTextManager.GetText("Guild"),
    CS.XTextManager.GetText("Mentor"),
    --【新活动接入提示】活动频道底层已通用化（业务模块调 ActivateActivityChannelGroup 即可生效），
    --若新活动需替换页签名称或自定义气泡铭牌，对应调整此处页签文案与气泡 XUiPanelChatRaceNameplate 扩展点即可
    CS.XTextManager.GetText("RaceChatTabName"),
    -- CS.XTextManager.GetText("System"),
}

local ToggleType = {
    ChatChannelType.World,
    ChatChannelType.Room,
    ChatChannelType.Guild,
    ChatChannelType.Mentor,
    ChatChannelType.Activity, --活动频道（由已激活分组的活动模块驱动，见 XChatActivityChannel 头部接入说明）
    -- ChatChannelType.System,
}

local DefaultType = ChatChannelType.World
local ChannelRefreshTime = CS.XGame.ClientConfig:GetInt("ChannelInfoRefreshMin")
local FadeTime = CS.XGame.ClientConfig:GetInt("ChannelChangeFadeTime")
local XUiGridChatChannelItem = require("XUi/XUiChatServe/Item/XUiGridChatChannelItem")
local XUiGridChatActivityChannelItem = require("XUi/XUiChatServe/Item/XUiGridChatActivityChannelItem")
local MathLerp = CS.UnityEngine.Mathf.Lerp

local ChatRoomChannelNotOpen = CS.XTextManager.GetText("ChatRoomChannelNotOpen")
local IsMessageTipShow = false
local RaceNameplateDetailUiName = "UiRaceNameplateDetail"

function XUiChatServeMain:OnGetLuaEvents()
    return {
        XEventId.EVENT_CHAT_MSG_COPY_SHOW,
    }
end


function XUiChatServeMain:OnAwake()
    self:InitAutoScript()
    self.BtnRoom.CallBack = function() self:OnBtnRoomClick() end
    self.BtnChannelSure.CallBack = function() self:OnBtnChannelSureClick() end
    self.BtnChannelMask.CallBack = function() self:OnBtnChannelMaskClick() end

    self.DynamicTableChannels = XDynamicTableNormal.New(self.ChannelList.gameObject)
    self.DynamicTableChannels:SetProxy(XUiGridChatChannelItem)
    self.DynamicTableChannels:SetDelegate(self)

    self:SetBtnReportActive(false)

    if self.BtnSettings then
        self.BtnSettings.CallBack = function() XLuaUiManager.Open('UiPlayerPersonalizedSetting', XHeadPortraitConfigs.HeadType.ChatBoard) end
        self.BtnSettings:ShowReddot(XDataCenter.ChatManager.CheckHasNewChatBoard())
    end

    if self.PanelCopyRoot then
        self.PanelCopyRoot.gameObject:SetActiveEx(false)
        self.BubbleCopy = require('XUi/XUiChatServe/XUiPanelChatCopyBubble').New(self.PanelCopyRoot, self)
    end

    self:InitConcertPreHeatingToast()
end

-------------------赛事铭牌详情 begin---------------
---气泡上的赛事铭牌被点击时打开，展示该玩家当前佩戴的全部头衔
---@param raceTitle table 被点击气泡的赛事头衔快照
---@param isSelf boolean 该气泡是否由自己发送
---@param bubbleRect UnityEngine.RectTransform 气泡背景节点，作为详情贴靠的锚点
function XUiChatServeMain:OpenRaceNameplateDetail(raceTitle, isSelf, bubbleRect)
    local details = XMVCA.XRace:ExGetChatNameplateDetails(raceTitle)
    if XTool.IsTableEmpty(details) then
        return
    end
    --手指刚离开列表时惯性仍在滑动，残留会在随后几帧被动派发滚动回调并关掉本次详情，
    --故打开前先停住列表。
    self.UiPanelChatContent:StopScroll()
    XLuaUiManager.Open(RaceNameplateDetailUiName, raceTitle, isSelf, bubbleRect)
end

function XUiChatServeMain:CloseRaceNameplateDetail()
    if XLuaUiManager.IsUiShow(RaceNameplateDetailUiName) then
        XLuaUiManager.Close(RaceNameplateDetailUiName)
    end
end
-------------------赛事铭牌详情 end---------------

function XUiChatServeMain:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init(self.UiRoot)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local channelInfos = self._IsActivityChannelList and self._ActivityChannelInfos or self.ChannelInfos
        local curChannelData = channelInfos and channelInfos[index]
        if curChannelData then
            grid:SetItemData(curChannelData)
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        if self._IsActivityChannelList then
            self:_OnActivityChannelInfoClick(index)
        else
            self:OnChannelInfoClick(index)
        end
    end
end

---世界频道与活动子频道共用同一个选单列表节点，节点上只有一个C#动态列表组件，
---无法挂两个Lua列表，这里按当前页签切换格子类型并复用同一份数据源。
---@param isActivity boolean 是否切到活动子频道模式
function XUiChatServeMain:SwitchChannelListProxy(isActivity)
    if self._IsActivityChannelList == isActivity then
        return
    end
    self._IsActivityChannelList = isActivity
    local proxy = isActivity and XUiGridChatActivityChannelItem or XUiGridChatChannelItem
    --SetProxy会清空格子缓存，切换后必须重新Reload
    self.DynamicTableChannels:SetProxy(proxy)
end

---@param isMain boolean 是否从主界面打开
---@vararg number|XUiChatServeMainOpenParam 调用方声明可用的频道类型，首个参数也可传打开参数表，
---用于指定初始选中的频道与所在的世界子频道
function XUiChatServeMain:OnStart(isMain, ...)
    local args = { ... }
    self.Inited = true
    self.InputField.characterLimit = XDataCenter.ChatManager.GetWorldChatMaxCount()
    self:CreateObject()
    self.timerId = -1

    self.ChannelSet = {}
    for _, v in pairs(args) do
        --打开参数是表，与频道类型共用参数位，按类型区分，不能当频道类型写进集合
        if type(v) ~= "table" then
            self.ChannelSet[v] = true
        end
    end

    self.ChannelSet[ChatChannelType.World] = XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.World)
    self.ChannelSet[ChatChannelType.Guild] = XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.Guild)
    self.ChannelSet[ChatChannelType.Mentor] = XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.Mentor)
    self.ChannelSet[ChatChannelType.Activity] = XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.Activity)
    if self.ChannelSet[ChatChannelType.Guild] then
        XDataCenter.GuildManager.RequestGuildData()
    end

    local firstUnLockType = DefaultType
    for _, toggleType in ipairs(ToggleType) do
        if self.ChannelSet[toggleType] then
            firstUnLockType = toggleType
            break
        end
    end
    ---@type XUiChatServeMainOpenParam|nil
    local openParam = type(args[1]) == "table" and args[1] or nil
    local openChannelType = args[1]
    local openChannelId = nil
    if openParam then
        openChannelType = openParam.ChannelType
        openChannelId = openParam.ChannelId
    end

    if openChannelType and self.ChannelSet[openChannelType] then
        self.SelType = openChannelType
    else
        self.SelType = firstUnLockType
    end
    --子频道是世界频道独有的概念，指定了其他频道类型时直接忽略
    if self.SelType ~= ChatChannelType.World then
        openChannelId = nil
    end
    self._OpenChannelId = openChannelId

    self.CurrentSelectedChannel = XDataCenter.ChatManager.GetCurrentChatChannelId()
    self._ActivityChannelInfos = {}
    self._SelectedActivityChannelId = nil

    if isMain then
        self.ImgBgMain:SetActive(true)
        self.ImgBgCommon:SetActive(false)
    else
        self.ImgBgMain:SetActive(false)
        self.ImgBgCommon:SetActive(true)
    end
    self:AddRedPointEvent(self.Content, self.OnCheckRedPoint, self, { XRedPointConditions.Types.CONDITION_RECIEVE_CHAT }, nil, false)
end

function XUiChatServeMain:OnEnable()
    self._IsChatActive = true
    -- 有坑：必须先于 Refresh
    XDataCenter.ChatManager.SetChatBoardNeedPlayEnableAnim(true)
    self:Refresh()
    XDataCenter.ChatManager.SetChatBoardNeedPlayEnableAnim(false)
    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UICHAT_ENABLE)
end

function XUiChatServeMain:OnDisable()
    self:CloseRaceNameplateDetail()
    self._IsChatActive = false
    self:StopChannelTimer()
    self:StopMsgTipsTimer()
    self:StopInputCoolDownTimer()
    self:StopConcertPreHeatingToastStateTimers()
    self:StopConcertPreHeatingToastScroll()
    self.UiPanelEmoji:OnDisable()
    self.UiPanelEmojiSetting:OnDisable()
    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UICHAT_DISABLE)
end

function XUiChatServeMain:OnDestroy()
    self:StopChannelTimer()
    self:StopMsgTipsTimer()
    self:StopInputCoolDownTimer()
    self:StopConcertPreHeatingToastStateTimers()
    self:StopConcertPreHeatingToastScroll()
    self.UiPanelEmoji:OnDestroy()
    self.UiPanelEmojiSetting:OnDestroy()
    -- 重置特效冷却时间
    XDataCenter.ChatManager.SetEffectEnd(0)
end

function XUiChatServeMain:CreateObject()
    self.UiPanelChatContent = XUiPanelChatContent.New(self.PanelChatContent, self, self)
    local XUiPanelEmojiEx = require("XUi/XUiChatServe/ChatModel/EmojiModel/XUiPanelEmojiEx")
    self.UiPanelEmoji = XUiPanelEmojiEx.New(self, self.PanelEmoji, self)
    local clickCallBack = function(content)
        self.UiPanelEmoji:Hide()
        self:OnClickEmoji(content)
    end
    self.UiPanelEmoji:SetClickCallBack(clickCallBack)
    self.UiPanelEmoji:Hide()
    local XUiPanelEmojiSetting = require("XUi/XUiChatServe/ChatModel/EmojiModel/XUiPanelEmojiPackSetting")
    self.UiPanelEmojiSetting = XUiPanelEmojiSetting.New(self, self.PanelEmojiSetup)
    self.UiPanelEmojiSetting:Hide()
end

-- auto
-- Automatic generation of code, forbid to edit
function XUiChatServeMain:InitAutoScript()
    self:AutoInitUi()
    self:AutoAddListener()
end

function XUiChatServeMain:AutoInitUi()
    self.PanelChatServe = self.Transform:Find("SafeAreaContentPane/PanelChatServe")
    self.ImgBgleft = self.Transform:Find("SafeAreaContentPane/PanelChatServe/ImgBg/ImgBgleft")
    self.PanelChatContent = self.Transform:Find("SafeAreaContentPane/PanelChatServe/PanelChatContent")
    self.GridChatItem = self.Transform:Find("SafeAreaContentPane/PanelChatServe/PanelLeftToggle/Viewport/Content/GridChatItem")
    self.PanelMsgTips = self.Transform:Find("SafeAreaContentPane/PanelChatServe/PanelMsgTips")
    self.BtnPanelMsgTips = self.Transform:Find("SafeAreaContentPane/PanelChatServe/PanelMsgTips/BtnImgBg"):GetComponent(typeof(CS.UnityEngine.UI.Button))
    self.TxtMsgCount = self.Transform:Find("SafeAreaContentPane/PanelChatServe/PanelMsgTips/TxtMsgCount"):GetComponent(typeof(CS.UnityEngine.UI.Text))
    self.BtnSend = self.Transform:Find("SafeAreaContentPane/PanelChatServe/BtnContent/BtnSend"):GetComponent(typeof(CS.UnityEngine.UI.Button))
    -- self.BtnAdd = self.Transform:Find("SafeAreaContentPane/PanelChatServe/BtnContent/BtnAdd"):GetComponent(typeof(CS.UnityEngine.UI.Button))
    self.InputField = self.Transform:Find("SafeAreaContentPane/PanelChatServe/BtnContent/InF_Content"):GetComponent("InputField")
    self.TxtEnter = self.Transform:Find("SafeAreaContentPane/PanelChatServe/BtnContent/InF_Content/TxtEnter"):GetComponent(typeof(CS.UnityEngine.UI.Text))
    self.PanelEmoji = self.Transform:Find("SafeAreaContentPane/PanelChatServe/BtnContent/PanelEmoji")
    self.BtnBack = self.Transform:Find("SafeAreaContentPane/PanelChatServe/BtnContent/BtnBack"):GetComponent(typeof(CS.UnityEngine.UI.Button))
    self.BtnChat = self.Transform:Find("SafeAreaContentPane/PanelChatServe/BtnChat"):GetComponent(typeof(CS.UnityEngine.UI.Button))
    self.ImgBgMain = self.Transform:Find("SafeAreaContentPane/PanelChatServe/ImgBg/ImgBgMain").gameObject
    self.ImgBgCommon = self.Transform:Find("SafeAreaContentPane/PanelChatServe/ImgBg/ImgBgCommon").gameObject
end

function XUiChatServeMain:AutoAddListener()
    self:RegisterClickEvent(self.BtnPanelMsgTips, self.OnBtnPanelMsgTipsClick)
    self:RegisterClickEvent(self.BtnSend, self.OnBtnSendClick)
    self:RegisterClickEvent(self.BtnAdd, self.OnBtnAddClick)
    self:RegisterClickEvent(self.BtnBack, self.Close)
    self:RegisterClickEvent(self.BtnChat, self.OnBtnChatClick)
    if self.BtnReport then
        self:RegisterClickEvent(self.BtnReport, self.OnBtnReportClick)
    end
end
-- auto
-------------------------------Event beg-------------------------------
function XUiChatServeMain:OnGetEvents()
    return { XEventId.EVENT_CHAT_RECEIVE_WORLD_MSG, XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, XEventId.EVENT_CHAT_RECEIVE_ROOM_MSG,
             XEventId.EVENT_PULL_SCROLLVIEW_END, XEventId.EVENT_CHAT_CHANNEL_CHANGED,
             XEventId.EVENT_CHAT_SERVER_CHANNEL_CHANGED, XEventId.EVENT_GUILD_RECEIVE_CHAT,
             XEventId.EVENT_CHAT_ACTIVITY_CHANNEL_CHANGED,
             XEventId.EVENT_CHAT_RECEIVE_MENTOR_MSG, XEventId.EVENT_CHAT_MATCH_EFFECT, XEventId.EVENT_CHAT_EMOJI_REFRESH_RED, XEventId.EVENT_CHAT_BOARD_REFRESH_RED,
             XEventId.EVENT_CONCERT_PRE_HEATING_UPDATE, }
end

function XUiChatServeMain:OnNotify(evt, ...)
    if evt == XEventId.EVENT_CHAT_RECEIVE_WORLD_MSG or evt == XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG then
        self.UiPanelChatContent:ReceiveChatHandler(...)
    elseif evt == XEventId.EVENT_CHAT_RECEIVE_ROOM_MSG then
        self.UiPanelChatContent:ReceiveChatHandler(...)
    elseif evt == XEventId.EVENT_GUILD_RECEIVE_CHAT then
        self.UiPanelChatContent:ReceiveChatHandler(...)
    elseif evt == XEventId.EVENT_CHAT_RECEIVE_MENTOR_MSG then
        self.UiPanelChatContent:ReceiveChatHandler(...)
    elseif evt == XEventId.EVENT_PULL_SCROLLVIEW_END then
        self:ShowUnreadMsgCount(...)
    elseif evt == XEventId.EVENT_CHAT_CHANNEL_CHANGED then
        self:UpdateCurrentChannel()
    elseif evt == XEventId.EVENT_CHAT_ACTIVITY_CHANNEL_CHANGED then
        --订阅状态变化可能来自频道关闭续接，页签可用性与号码都要重判。
        --与世界分片一致，不清也不重刷聊天记录
        self:RefreshActivityTabVisible()
        if self.SelType == ChatChannelType.Activity then
            self:UpdateCurrentChannel()
            self:ShowChangeActivityChatChannel()
        end
    elseif evt == XEventId.EVENT_CHAT_SERVER_CHANNEL_CHANGED then
        if self.SelType == ChatChannelType.World then
            local args = { ... }
            local currentChannelId = args[1]
            self:ShowChangeChatChannel(currentChannelId)
            self:UpdateCurrentChannel()

            self:OnBtnChannelMaskClick()
        end
    elseif evt == XEventId.EVENT_CHAT_MATCH_EFFECT then
        self:ShowKeywordEffect(...)
    elseif evt == XEventId.EVENT_CHAT_EMOJI_REFRESH_RED then
        self:RefreshRedPoint()
    elseif evt == XEventId.EVENT_CHAT_BOARD_REFRESH_RED then
        self.BtnSettings:ShowReddot(XDataCenter.ChatManager.CheckHasNewChatBoard())
    elseif evt == XEventId.EVENT_CHAT_MSG_COPY_SHOW then
        if self.BubbleCopy then
            self.BubbleCopy:Open()
            self.BubbleCopy:ShowCopyByCopyContent(...)
        end
    elseif evt == XEventId.EVENT_CONCERT_PRE_HEATING_UPDATE then
        self:RefreshConcertPreHeatingToast(true)
    end
end
-------------------------------Event end-------------------------------
--------------------------------Btn Event beg-----------------------------------
function XUiChatServeMain:OnBtnPanelMsgTipsClick()
    self.UiPanelChatContent.UnreadMsgCount = 0
    if IsMessageTipShow then
        self.UiPanelChatContent:RefreshChatList(self.SelType)
    end
end

function XUiChatServeMain:OnBtnAddClick()
    self.UiPanelEmoji:OpenOrClosePanel()
end

function XUiChatServeMain:OnBtnChatClick(eventData)
    self:Close(eventData)
end

function XUiChatServeMain:OnBtnSendClick()
    if (self.SelType == ChatChannelType.World or self.SelType == ChatChannelType.Activity)
        and not XDataCenter.ChatManager.CheckCd() then
        return
    end

    if self.SelType == ChatChannelType.Guild and XDataCenter.GuildManager.IsJoinGuild() then
        if XDataCenter.GuildManager.IsGuildTourist() then
            XUiManager.TipMsg(CS.XTextManager.GetText("GuildTourstAccess"))
            return
        end
    end

    local mentorData = XDataCenter.MentorSystemManager.GetMentorData()
    if self.SelType == ChatChannelType.Mentor then
        if not mentorData:CheckCanUseChat(true) then
            return
        end
    end
    local content = self.InputField.text
    if string.IsNilOrEmpty(content) then
        self.InputField.text = ''
        -- 内容为空, 则选中它
        self.InputField:ActivateInputField()
        return
    end

    --活动频道需要额外的子频道ID；未建立有效订阅时拦截发送，保留输入框文本
    local activityChannelId = nil
    if self.SelType == ChatChannelType.Activity then
        activityChannelId = self:_TryGetActivitySendChannelId()
        if not activityChannelId then
            return
        end
    end

    local sendChat = {}
    sendChat.ChannelType = self.SelType
    sendChat.MsgType = ChatMsgType.Normal
    sendChat.Content = content
    sendChat.TargetIds = { XPlayer.Id }
    sendChat.ChannelId = activityChannelId

    self.InputField.text = ''

    self:SendChat(sendChat)
end

function XUiChatServeMain:OnClickEmoji(content)
    local mentorData = XDataCenter.MentorSystemManager.GetMentorData()
    if self.SelType == ChatChannelType.Mentor then
        if not mentorData:CheckCanUseChat(true) then
            return
        end
    end

    --活动频道需要额外的子频道ID；未建立有效订阅时拦截发送
    local activityChannelId = nil
    if self.SelType == ChatChannelType.Activity then
        activityChannelId = self:_TryGetActivitySendChannelId()
        if not activityChannelId then
            return
        end
    end

    local sendChat = {}
    sendChat.ChannelType = self.SelType
    sendChat.MsgType = ChatMsgType.Emoji
    sendChat.Content = content
    sendChat.TargetIds = { XPlayer.Id }
    sendChat.ChannelId = activityChannelId

    XDataCenter.ChatManager.SendChat(sendChat)

    self:RefreshRedPoint()
end

---获取活动频道发言所需的有效子频道Id；订阅尚未建立或频道已关闭时提示并拦截
---@return string|nil
function XUiChatServeMain:_TryGetActivitySendChannelId()
    local channelId = XDataCenter.ChatManager.GetCurrentActivityChannelId()
    if string.IsNilOrEmpty(channelId) then
        XUiManager.TipErrorWithKey("CommonActivityEnd")
        return nil
    end
    return channelId
end

function XUiChatServeMain:SendChat(sendChat)
    if not sendChat then
        return
    end

    --发送聊天信息
    local callBack = function(refreshCoolingTime)
        self:RefreshCoolTime(refreshCoolingTime)
    end

    if not XMVCA.XReCallActivity:CheckInviteCodeSendInvalidChannel(sendChat.Content, sendChat.ChannelType) then
        XDataCenter.ChatManager.SendChat(sendChat, callBack, true)
    end
end

function XUiChatServeMain:Close()
    if self.InputField.isFocused then
        return
    end
    XEventManager.DispatchEvent(XEventId.EVENT_CHAT_BOARD_PLAY_DISABLE)
    -- 先结束入场阶段同步(强制到末帧并清空调度)
    self.UiPanelChatContent:FinishHeadAnimSync()
    --关闭聊天
    local isCloseAnimFinished = false
    self:PlayAnimationWithMask("AnimChatOut", function()
        isCloseAnimFinished = true
        -- 退场结束强制头像进度到末帧, 规避每帧采样间隔/浮点误差
        self.UiPanelChatContent:FinishHeadAnimSync()
        self.Super.Close(self)
        XEventManager.DispatchEvent(XEventId.EVENT_CARD_REFRESH_WELFARE_BTN)
    end)
    if not isCloseAnimFinished then
        -- 顶层退场动画未同步结束(正常异步播放): 启动退场阶段头像进度同步
        self.UiPanelChatContent:StartHeadDisableSync(self:FindPlayable("AnimChatOut"))
    end

    XEventManager.DispatchEvent(XEventId.EVENT_CHAT_CLOSE_NAMEPLATE)
    XEventManager.DispatchEvent(XEventId.EVENT_CHAT_CLOSE)
    CsXGameEventManager.Instance:Notify(XEventId.EVENT_CHAT_CLOSE)
end
--------------------------------Btn Event end-----------------------------------
function XUiChatServeMain:Refresh()
    self:InitializationView()
    self:InitTabBtnGroup()
    self:RefreshActivityTabVisible()
    self:SyncTabSelected()
    self:ApplyOpenChannel()
    self:RefreshMsgPanel()
    self:UpdateCurrentChannel()
    self:RefreshRedPoint()
    self:RefreshConcertPreHeatingToast(true)
end

function XUiChatServeMain:RefreshRedPoint()
    local isRed = XDataCenter.ChatManager.CheckIsNewEmoji()
    self.BtnAdd:ShowReddot(isRed)
end

function XUiChatServeMain:InitializationView()
    --初始化界面
    self.PanelMsgTips.gameObject:SetActive(false)

    XLuaUiManager.SetMask(true)
    self:PlayAnimation("AnimChatEnter", function()
        -- 入场结束强制头像进度到末帧, 规避每帧采样间隔/浮点误差
        self.UiPanelChatContent:FinishHeadAnimSync()
        XLuaUiManager.SetMask(false)

        --活动频道号码取组内序号，与世界分片各走一套提示
        if self.SelType == ChatChannelType.World then
            self:ShowChangeChatChannel(self.CurrentSelectedChannel)
        elseif self.SelType == ChatChannelType.Activity then
            self:ShowChangeActivityChatChannel()
        end
    end)
    self.UiPanelChatContent:StartHeadEnableSync(self:FindPlayable("AnimChatEnter"))
    XEventManager.DispatchEvent(XEventId.EVENT_CHAT_OPEN)
    CsXGameEventManager.Instance:Notify(XEventId.EVENT_CHAT_OPEN)
end

function XUiChatServeMain:InitTabBtnGroup()
    if self.TabGroup then
        return
    end

    self.TabGroup = {}
    for i = 1, #ToggleType do
        local uiButton
        if i == 1 then
            uiButton = self.BtnTabMatch
        else
            local itemGo = CS.UnityEngine.Object.Instantiate(self.BtnTabMatch.gameObject)
            itemGo.transform:SetParent(self.ContentRT, false)
            uiButton = itemGo.transform:GetComponent("XUiButton")
        end

        local title = ToggleName[i]
        local type = ToggleType[i]
        local unlock = self.ChannelSet[type]
        uiButton:SetName(title)
        uiButton:SetDisable(not unlock)
        -- 如果其他频道需要红点显示，更换判断条件即可
        if (type == ChatChannelType.Guild or type == ChatChannelType.Mentor) then
            local needRedPoint = XDataCenter.ChatManager.CheckRedPointByType(type)
            if type == ChatChannelType.Mentor then
                local mentorData = XDataCenter.MentorSystemManager.GetMentorData()
                needRedPoint = needRedPoint and mentorData:CheckCanUseChat(false)
            end
            uiButton:ShowReddot(needRedPoint)
        end
        table.insert(self.TabGroup, uiButton)
    end

    self.Content:Init(self.TabGroup, function(tabIndex) self:OnClickTabCallBack(tabIndex) end)
end

--按当前频道类型对齐页签选中态。
--InitTabBtnGroup有一次性守卫，界面被缓存复用时不会重建页签，选中态要在这里每次刷新对齐
function XUiChatServeMain:SyncTabSelected()
    local tabIndex = self:TypeToTabIndex(self.SelType)
    if tabIndex <= 0 then
        return
    end
    self.Content:SelectIndex(tabIndex)
end

--切到打开界面时指定的世界子频道。只在界面首次刷新时消费一次，
--否则每次OnEnable都会把玩家拽回指定分片
function XUiChatServeMain:ApplyOpenChannel()
    local channelId = self._OpenChannelId
    if not XTool.IsNumberValid(channelId) then
        return
    end
    self._OpenChannelId = nil

    self:SwitchChatChannel(channelId, function()
        if not self._IsChatActive or XTool.UObjIsNil(self.GameObject) then
            return
        end
        self.CurrentSelectedChannel = channelId
        if self.SelType == ChatChannelType.World then
            self.UiPanelChatContent:RefreshChatList(ChatChannelType.World)
            self:UpdateCurrentChannel()
        end
    end)
end

function XUiChatServeMain:TypeToTabIndex(type)
    for i = 1, #ToggleType do
        if ToggleType[i] == type then
            return i
        end
    end
    return 0
end

function XUiChatServeMain:OnClickTabCallBack(tabIndex)
    local type = ToggleType[tabIndex]
    if not type or not self.ChannelSet[type] then
        if type == ChatChannelType.Room then
            XUiManager.TipText("ChatRoomChannelNotOpen")
        else
            local _, tipsKey = XDataCenter.ChatManager.CheckChatChannelOpenByType(type, true)
            if not string.IsNilOrEmpty(tipsKey) then
                XUiManager.TipText(tipsKey)
            end
        end

        return
    end

    self:ApplyTabSelected(tabIndex)
end

--落地页签选中态：红点、频道类型、聊天记录与分片栏
function XUiChatServeMain:ApplyTabSelected(tabIndex)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end

    --切大页签时收起子频道选单，避免跨页签保留另一种频道的选单面板与刷新定时器
    if self.PanelChannel and self.PanelChannel.gameObject.activeSelf then
        self:OnBtnChannelMaskClick()
    end

    local type = ToggleType[tabIndex]
    -- 如果其他频道需要红点显示，更换判断条件即可
    if (type == ChatChannelType.Guild or type == ChatChannelType.Mentor) then
        XDataCenter.ChatManager.SetChatRead(type)
        local needRedPoint = XDataCenter.ChatManager.CheckRedPointByType(type)
        self.TabGroup[tabIndex]:ShowReddot(needRedPoint)
    end
    self.SelType = type
    if self.SelType == ChatChannelType.Activity then
        XDataCenter.ChatManager.EnsureActivityChannelJoined()
    end
    self.UiPanelChatContent:RefreshChatList(type)
    --世界频道有分片概念，活动频道有按活动分组的子频道，两者都需要分片入口与号码
    local hasChannelLabel = self.SelType == ChatChannelType.World or self.SelType == ChatChannelType.Activity
    self.PanelChannelLabel.gameObject:SetActiveEx(hasChannelLabel)
    if hasChannelLabel then
        self:UpdateCurrentChannel()
    end
    self:RefreshConcertPreHeatingToast(true)
    -- 部队频道清除cd
    if self.SelType == ChatChannelType.Room then
        self:SetInputFieldText()
        self:SetInputInteractable(true)
        self:StopInputCoolDownTimer()
    end
end

function XUiChatServeMain:RefreshMsgPanel()
    self.UiPanelChatContent:RefreshChatList(self.SelType)
end

function XUiChatServeMain:RefreshCoolTime(refreshCoolingTime)
    if refreshCoolingTime <= 0 then
        return
    end

    -- 部队不走冷却时间逻辑
    if self.SelType == ChatChannelType.Room then return end

    self:SetInputInteractable(false)
    self:SetInputFieldText(CS.XTextManager.GetText("CountDownTips", refreshCoolingTime))

    self:StopInputCoolDownTimer()

    local refresh = function()
        refreshCoolingTime = refreshCoolingTime - 1
        local stop = refreshCoolingTime <= 0 or XTool.UObjIsNil(self.InputField)
        if stop then
            self:SetInputFieldText()
            self:SetInputInteractable(true)
            self:StopInputCoolDownTimer()
        else
            self:SetInputFieldText(CS.XTextManager.GetText("CountDownTips", refreshCoolingTime))
        end
    end
    self.timerId = XScheduleManager.ScheduleForever(refresh, XScheduleManager.SECOND)
end

function XUiChatServeMain:SetInputInteractable(flag)
    self.InputField.interactable = flag
    self.BtnSend.interactable = flag
    self.BtnAdd.interactable = flag
end

function XUiChatServeMain:SetInputFieldText(text)
    if not XTool.UObjIsNil(self.InputField) then
        self.InputField.text = text or ""
    end
end

function XUiChatServeMain:StopInputCoolDownTimer()
    if self.timerId ~= -1 then
        XScheduleManager.UnSchedule(self.timerId)
        self.timerId = -1
    end
end

function XUiChatServeMain:ShowUnreadMsgCount(count)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end

    if count <= 0 then
        -- 如果计时器开着，直接return
        self.UiPanelChatContent.UnreadMsgCount = 0
        if self.showMsgTimer and self.showMsgTimer ~= -1 then return end
        self.PanelMsgTips.gameObject:SetActive(false)
    else
        -- 关计时器如果有
        self:StopMsgTipsTimer()
        self.PanelMsgTips.gameObject:SetActive(true)
        self.TxtMsgCount.text = CS.XTextManager.GetText("ChatWorldNewMsg", count)
        IsMessageTipShow = true
    end
end

function XUiChatServeMain:ShowKeywordEffect(effectInfo)
    local index = XTool.RandomSelectByWeightArray(effectInfo.Weight)
    local path = effectInfo.Path[index]
    self.BgEffect.gameObject:SetActiveEx(false)
    if not string.IsNilOrEmpty(path) then
        self.BgEffect.gameObject:SetActiveEx(true)
        self.BgEffect.gameObject:LoadUiEffect(path)
    end
    -- 播放完特效后调用
    XDataCenter.ChatManager.SetEffectEnd()
end

function XUiChatServeMain:ShowChangeChatChannel(channelId)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end

    self.PanelMsgTips.gameObject:SetActive(true)

    local currentChannelId = XDataCenter.ChatManager.GetCurrentChatChannelId()
    local showChannelId = currentChannelId
    if not XOverseaManager.IsOverSeaRegion() then
        showChannelId = currentChannelId >= 5 and (currentChannelId + 1) or currentChannelId
    end

    local roomNumStr = ''

    if currentChannelId == XDataCenter.ChatManager.GetRecruitChannelId() then
        -- 优先招募频道
        roomNumStr = CS.XTextManager.GetText("ChannelRecruitIdStr")
    elseif XMVCA.XReCallActivity:CheckInviteActivityOpen() and currentChannelId == XMVCA.XReCallActivity:GetCurReCallChatChannelId() + 1 then -- 客户端缓存的频道id在服务端基础上+1，所以配置也要+1保持一致
        -- 回归频道次之
        roomNumStr = XMVCA.XReCallActivity:GetClientConfigReCallText('InviteChannelTitle', 2)
    else
        roomNumStr = tostring(showChannelId)
    end

    self.TxtMsgCount.text = CS.XTextManager.GetText("ChannelChanged", roomNumStr)
    -- 开计时器关闭
    self:StartMsgTipsTimer()
end

--活动频道没有分片概念，号码取组内序号，不走世界分片的偏移与招募/回归特例。
--订阅变化既可能来自玩家手动切换，也可能来自频道关闭后的自动续接，两种都要提示
function XUiChatServeMain:ShowChangeActivityChatChannel()
    if XTool.UObjIsNil(self.GameObject) then
        return
    end

    local indexStr = self:GetActivityChannelIndexStr()
    --订阅尚未建立或已退订时没有号码可报，不弹空提示
    if string.IsNilOrEmpty(indexStr) then
        return
    end

    self.PanelMsgTips.gameObject:SetActive(true)
    self.TxtMsgCount.text = CS.XTextManager.GetText("ChannelChanged", indexStr)
    self:StartMsgTipsTimer()
end

-- 只刷新tog红点不刷新界面
function XUiChatServeMain:OnCheckRedPoint()
    for index, uiButton in ipairs(self.TabGroup) do
        local type = ToggleType[index]
        -- 如果其他频道需要红点显示，更换判断条件即可
        if self.SelType ~= type and (type == ChatChannelType.Guild or type == ChatChannelType.Mentor) then
            local needRedPoint = XDataCenter.ChatManager.CheckRedPointByType(type)
            uiButton:ShowReddot(needRedPoint)
        end
    end
end

function XUiChatServeMain:StartMsgTipsTimer()
    self:StopMsgTipsTimer()
    self.showMsgTimer = XScheduleManager.ScheduleOnce(function()
        self.PanelMsgTips.gameObject:SetActive(false)
        IsMessageTipShow = false
    end, FadeTime * 1000)
end

function XUiChatServeMain:StopMsgTipsTimer()
    if self.showMsgTimer and self.showMsgTimer ~= -1 then
        XScheduleManager.UnSchedule(self.showMsgTimer)
        self.showMsgTimer = -1
    end
end

function XUiChatServeMain:SetChannelData()
    XDataCenter.ChatManager.GetWorldChannelInfos(function(channelInfos)
        -- 加载频道数据
        self.ChannelInfos = channelInfos
        self:InitChannelInfos(self.ChannelInfos)
        self.DynamicTableChannels:SetDataSource(self.ChannelInfos)
        self.DynamicTableChannels:ReloadDataASync()
        self:UpdateChannelTotalCount()
    end)
end

function XUiChatServeMain:InitChannelInfos(channelInfos)
    local currentChannelId = XDataCenter.ChatManager.GetCurrentChatChannelId()
    --打开世界分片选单时重置暂存选中项，防止不点格子直接点确定误用陈旧值
    self.CurrentSelectedChannel = currentChannelId

    --- 读缓存时需要剔除某些时效性的频道
    local needRemoveChannelIndexList = nil

    for _, info in pairs(channelInfos) do
        info.IsSelected = currentChannelId == info.ChannelId
        if info.IsInviteChannel then
            -- 检查活动开启了没
            if not XMVCA.XReCallActivity:CheckOpenChatChannel() then
                -- 移除，目前只会有一个频道是回归频道
                needRemoveChannelIndexList = needRemoveChannelIndexList or {}

                table.insert(needRemoveChannelIndexList, _)
            end
        end
    end

    if not XTool.IsTableEmpty(needRemoveChannelIndexList) then
        for i = #needRemoveChannelIndexList, 1, -1 do
            local index = needRemoveChannelIndexList[i]

            table.remove(channelInfos, index)
        end
    end
end

function XUiChatServeMain:OnChannelInfoClick(index)
    if self.ChannelInfos[index] then
        self.CurrentSelectedChannel = self.ChannelInfos[index].ChannelId
    end
    for i = 1, #self.ChannelInfos do
        local grid = self.DynamicTableChannels:GetGridByIndex(i)
        local info = self.ChannelInfos[i]
        info.IsSelected = i == index
        if grid then
            grid:SetChannelSelected(i == index)
        end
    end
end

---活动子频道选单数据（独立数据源 _ActivityChannelInfos 与暂存选中 _SelectedActivityChannelId）。
---选单由状态机返回当前激活分组剔除服务端关闭项后的开放列表，不与世界频道 ChannelInfos 混用
function XUiChatServeMain:SetActivityChannelData()
    local channelInfos = {}
    local currentChannelId = XDataCenter.ChatManager.GetCurrentActivityChannelId()
    self._SelectedActivityChannelId = currentChannelId
    local openChannels = XDataCenter.ChatManager.GetOpenActivityChannels()
    for index, config in ipairs(openChannels) do
        table.insert(channelInfos, {
            ChannelId = config.Id,
            Index = index,
            IsSelected = currentChannelId == config.Id,
        })
    end

    self._ActivityChannelInfos = channelInfos
    self.DynamicTableChannels:SetDataSource(self._ActivityChannelInfos)
    self.DynamicTableChannels:ReloadDataASync()
    self.TextTotalCount.text = #self._ActivityChannelInfos
end

---@param index number 活动子频道选单中的列表序号
function XUiChatServeMain:_OnActivityChannelInfoClick(index)
    local channelInfos = self._ActivityChannelInfos
    if not channelInfos then
        return
    end
    local selectedInfo = channelInfos[index]
    if selectedInfo then
        self._SelectedActivityChannelId = selectedInfo.ChannelId
    end
    for i = 1, #channelInfos do
        local grid = self.DynamicTableChannels:GetGridByIndex(i)
        local info = channelInfos[i]
        info.IsSelected = i == index
        if grid then
            grid:SetChannelSelected(i == index)
        end
    end
end

function XUiChatServeMain:OnBtnRoomClick()
    self.PanelChannel.gameObject:SetActive(true)

    --活动子频道选单来自本地配置，无需请求与定时刷新
    if self.SelType == ChatChannelType.Activity then
        self:SwitchChannelListProxy(true)
        self:SetActivityChannelData()
        return
    end

    self:SwitchChannelListProxy(false)

    -- 1分钟之内不重复请求
    local now = XTime.GetServerNowTimestamp()
    if now - XDataCenter.ChatManager.GetLastRequestChannelTime() <= 60 then
        self.ChannelInfos = XDataCenter.ChatManager.GetAllChannelInfos()
        self:InitChannelInfos(self.ChannelInfos)
        self.DynamicTableChannels:SetDataSource(self.ChannelInfos)
        self.DynamicTableChannels:ReloadDataASync()
        self:UpdateChannelTotalCount()
    else
        self:SetChannelData()
        XDataCenter.ChatManager.SetLastRequestChannelTime(now)
    end

    self:StartChannelTimer()
end

function XUiChatServeMain:StartChannelTimer()
    self:StopChannelTimer()
    self.channelTimer = XScheduleManager.ScheduleForever(function()
        self:SetChannelData()
    end, ChannelRefreshTime * 60 * 1000)
end

function XUiChatServeMain:StopChannelTimer()
    if self.channelTimer and self.channelTimer ~= -1 then
        XScheduleManager.UnSchedule(self.channelTimer)
        self.channelTimer = -1
    end
end

-- 切换窗口
function XUiChatServeMain:OnBtnChannelMaskClick()
    self:StopChannelTimer()
    self.PanelChannel.gameObject:SetActive(false)

end

function XUiChatServeMain:OnBtnChannelSureClick()
    self:StopChannelTimer()
    self.PanelChannel.gameObject:SetActive(false)

    if self._IsActivityChannelList then
        if not string.IsNilOrEmpty(self._SelectedActivityChannelId) then
            self:JoinActivityChannel(self._SelectedActivityChannelId)
        end
        return
    end

    if not self.CurrentSelectedChannel then
        return
    end

    local channelId = self.CurrentSelectedChannel
    self:SwitchChatChannel(channelId, function()
        if self._IsChatActive then
            self:ShowChangeChatChannel(channelId)
            self:UpdateCurrentChannel()
        end
    end, function()
        -- 发生服务端房间数量变化（例如当前房间不存在了）重新请求
        if self._IsChatActive then
            self:SetChannelData()
        end
    end)
end

---切换活动子频道。
---玩家处于非关闭频道时收不到其他频道的关闭通知，本地选单可能过期，
---因此被驳回时重建选单让玩家看到最新的开放频道，订阅状态保持不动
---@param channelId string 玩家选择的频道Id
function XUiChatServeMain:JoinActivityChannel(channelId)
    XDataCenter.ChatManager.JoinCurrentActivityChatChannel(channelId, function(code)
        if not self._IsChatActive then
            return
        end
        if code then
            XUiManager.TipCode(code)
        else
            XUiManager.TipErrorWithKey("CommonActivityEnd")
        end
        self:SetActivityChannelData()
    end)
end

function XUiChatServeMain:UpdateCurrentChannel()
    --活动频道Id是字符串，不参与世界频道的编号换算，显示组内序号
    if self.SelType == ChatChannelType.Activity then
        self.TxtRoomNumber.text = self:GetActivityChannelIndexStr()
        return
    end

    local currentChannelId = XDataCenter.ChatManager.GetCurrentChatChannelId()
    local showChannelId = currentChannelId
    if not XOverseaManager.IsOverSeaRegion() then
        showChannelId = currentChannelId >= 5 and (currentChannelId + 1) or currentChannelId
    end
    
    local roomNumStr = ''

    if currentChannelId == XDataCenter.ChatManager.GetRecruitChannelId() then
        -- 优先招募频道
        roomNumStr = CS.XTextManager.GetText("ChannelRecruitIdStr")
    elseif XMVCA.XReCallActivity:CheckInviteActivityOpen() and currentChannelId == XMVCA.XReCallActivity:GetCurReCallChatChannelId() + 1 then -- 客户端缓存的频道id在服务端基础上+1，所以配置也要+1保持一致
        -- 回归频道次之
        roomNumStr = XMVCA.XReCallActivity:GetClientConfigReCallText('InviteChannelTitle', 2)
    else
        roomNumStr = tostring(showChannelId)
    end
    
    self.TxtRoomNumber.text = roomNumStr
end

function XUiChatServeMain:UpdateChannelTotalCount()
    self.TextTotalCount.text = #XDataCenter.ChatManager.GetAllChannelInfos()
end

---当前订阅的活动频道在组内的序号，没订阅上时留空
---@return string
function XUiChatServeMain:GetActivityChannelIndexStr()
    local currentChannelId = XDataCenter.ChatManager.GetCurrentActivityChannelId()
    if string.IsNilOrEmpty(currentChannelId) then
        return ""
    end

    for index, config in ipairs(XDataCenter.ChatManager.GetOpenActivityChannels()) do
        if config.Id == currentChannelId then
            return tostring(index)
        end
    end
    return ""
end

-------------------音乐会预热聊天提示 begin---------------
-- PanelConcertPreHeating使用：初始化节点和点击入口
function XUiChatServeMain:InitConcertPreHeatingToast()
    self._PanelConcertPreHeating = {}
    XTool.InitUiObjectByUi(self._PanelConcertPreHeating, self.PanelConcertPreHeating)
    self.PanelConcertPreHeating.gameObject:SetActiveEx(false)
    self._PanelConcertPreHeating.BtnRaceToast.CallBack = handler(self, self.OnBtnConcertPreHeatingToastClick)
end

-- PanelConcertPreHeating使用：进入界面、切频道或数据变化时重判显隐
function XUiChatServeMain:RefreshConcertPreHeatingToast(restartScroll)
    if XTool.UObjIsNil(self.PanelConcertPreHeating) then
        return
    end

    local isShow = false
    local liveState
    if self.SelType == ChatChannelType.World then
        isShow, liveState = XMVCA.XConcertPreHeating:GetChatToastLiveState()
    end

    self:ApplyConcertPreHeatingToastState(isShow, liveState, restartScroll)
end

-- PanelConcertPreHeating使用：应用显隐结果并维护对应计时器
function XUiChatServeMain:ApplyConcertPreHeatingToastState(isShow, liveState, restartScroll)
    if not isShow then
        if self.PanelConcertPreHeating.gameObject.activeSelf then
            self.PanelConcertPreHeating.gameObject:SetActiveEx(false)
        end
        self:StopConcertPreHeatingToastStateTimers()
        self:StopConcertPreHeatingToastScroll()
        self:TryStartConcertPreHeatingToastShowTimer(liveState)
        return
    end

    if not self.PanelConcertPreHeating.gameObject.activeSelf then
        self.PanelConcertPreHeating.gameObject:SetActiveEx(true)
    end
    self:RefreshConcertPreHeatingToastText(liveState)
    self:StartConcertPreHeatingToastCountdownTimer()

    if restartScroll or (not self._ConcertPreHeatingScrollTimer and not self._ConcertPreHeatingScrollLoopTimer) then
        self:StartConcertPreHeatingToastScroll()
    end
end

-- PanelConcertPreHeating使用：直播前显示倒计时，直播中显示跳转文案
function XUiChatServeMain:RefreshConcertPreHeatingToastText(liveState)
    local ui = self._PanelConcertPreHeating
    local text
    if XMVCA.XConcertPreHeating:IsBeforeLive(liveState) then
        local countDownText = XMVCA.XConcertPreHeating:GetLiveCountDownText(liveState)
        text = XUiHelper.GetText("ConcertPreHeatingChatBeforeLiveText", countDownText)
    elseif XMVCA.XConcertPreHeating:IsLive(liveState) then
        text = XUiHelper.GetText("ConcertPreHeatingChatLiveText")
    end

    if string.IsNilOrEmpty(text) or text == self._ConcertPreHeatingToastText then
        return
    end

    self._ConcertPreHeatingToastText = text
    ui.BtnRaceToast:SetNameByGroup(0, text)

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(ui.Content1)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(ui.Content2)
end

-- PanelConcertPreHeating使用：显示期间开启倒计时刷新
function XUiChatServeMain:StartConcertPreHeatingToastCountdownTimer()
    if self._ConcertPreHeatingCountdownTimer then
        return
    end

    self._ConcertPreHeatingCountdownTimer = XScheduleManager.ScheduleForever(function()
        self:RefreshConcertPreHeatingToastCountdown()
    end, XScheduleManager.SECOND)
end

-- PanelConcertPreHeating使用：已显示时每秒刷新倒计时，窗口结束则隐藏
function XUiChatServeMain:RefreshConcertPreHeatingToastCountdown()
    if XTool.UObjIsNil(self.PanelConcertPreHeating) then
        return
    end

    local isShow = false
    local liveState
    if self.SelType == ChatChannelType.World then
        isShow, liveState = XMVCA.XConcertPreHeating:GetChatToastLiveState()
    end

    if not isShow then
        self:ApplyConcertPreHeatingToastState(false, liveState, false)
        return
    end

    self:RefreshConcertPreHeatingToastText(liveState)
end

-- PanelConcertPreHeating使用：停止显隐状态刷新定时器
function XUiChatServeMain:StopConcertPreHeatingToastStateTimers()
    if self._ConcertPreHeatingCountdownTimer then
        XScheduleManager.UnSchedule(self._ConcertPreHeatingCountdownTimer)
        self._ConcertPreHeatingCountdownTimer = nil
    end

    if self._ConcertPreHeatingShowTimer then
        XScheduleManager.UnSchedule(self._ConcertPreHeatingShowTimer)
        self._ConcertPreHeatingShowTimer = nil
    end
end

-- PanelConcertPreHeating使用：等待进入开播前24小时显示窗口
function XUiChatServeMain:TryStartConcertPreHeatingToastShowTimer(liveState)
    local waitTime = XMVCA.XConcertPreHeating:GetChatToastShowWaitSeconds(liveState)
    if waitTime <= 0 then
        return
    end

    self._ConcertPreHeatingShowTimer = XScheduleManager.ScheduleOnce(function()
        self._ConcertPreHeatingShowTimer = nil
        self:RefreshConcertPreHeatingToast(true)
    end, waitTime * 1000)
end

-- PanelConcertPreHeating使用：启动提示横向滚动
function XUiChatServeMain:StartConcertPreHeatingToastScroll()
    local scrollSeconds = 10 -- 单轮滚动耗时，单位秒
    local scrollLoopInterval = 2000 -- 单轮滚动结束后的停顿间隔，单位毫秒
    local ui = self._PanelConcertPreHeating
    if XTool.UObjIsNil(self.PanelConcertPreHeating) or not self.PanelConcertPreHeating.gameObject.activeSelf then
        return
    end

    self:StopConcertPreHeatingToastScroll()
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(ui.Content1)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(ui.Content2)

    local startPosX = ui.Viewport1.rect.width
    local endPosX = -ui.Content1.rect.width
    ui.Content1.anchoredPosition = Vector2(startPosX, 0)
    ui.Content2.anchoredPosition = Vector2(startPosX, 0)

    self._ConcertPreHeatingScrollTimer = self:Tween(scrollSeconds, function(t)
        if not ui.Content1:Exist() or not ui.Content2:Exist() then
            return true
        end

        ui.Content1.anchoredPosition = Vector2(MathLerp(startPosX, endPosX, t), 0)
        ui.Content2.anchoredPosition = Vector2(MathLerp(startPosX, endPosX, t), 0)
    end, function()
        self._ConcertPreHeatingScrollTimer = nil
        if self.PanelConcertPreHeating.gameObject.activeSelf then
            -- 滚动结束后间隔一段时间再循环播放
            self._ConcertPreHeatingScrollLoopTimer = XScheduleManager.ScheduleOnce(function()
                self._ConcertPreHeatingScrollLoopTimer = nil
                self:StartConcertPreHeatingToastScroll()
            end, scrollLoopInterval)
        end
    end)
end

-- PanelConcertPreHeating使用：停止提示横向滚动和循环等待
function XUiChatServeMain:StopConcertPreHeatingToastScroll()
    if self._ConcertPreHeatingScrollTimer then
        self:StopTweener(self._ConcertPreHeatingScrollTimer)
        self._ConcertPreHeatingScrollTimer = nil
    end

    if self._ConcertPreHeatingScrollLoopTimer then
        XScheduleManager.UnSchedule(self._ConcertPreHeatingScrollLoopTimer)
        self._ConcertPreHeatingScrollLoopTimer = nil
    end
end
-------------------音乐会预热聊天提示 end---------------

-------------------举报聊天的按钮相关 begin---------------
function XUiChatServeMain:OnBtnReportClick()
    self:SetBtnReportActive(false)
    local playerId = self.MsgItem and self.MsgItem:GetPlayerId()
    if not playerId then
        return
    end

    if XDataCenter.RoomManager.RoomData and playerId == XPlayer.Id then
        --在房间中不能在聊天打开自己详情面板
        return
    end

    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end

    local chatContent = self.MsgItem:GetChatContent()
    XDataCenter.PersonalInfoManager.ReqShowInfoPanel(playerId, nil, nil, nil, function(data)
        local dataTemp = { Id = data.Id, TitleName = data.Name, PlayerLevel = data.Level, PlayerIntroduction = data.Sign }
        XLuaUiManager.Open("UiReport", dataTemp, chatContent, nil, XReportConfigs.EnterType.Chat, nil, self.SelType)
    end)
end

--长按聊天内容回调，XUiPanelChatContent调用
function XUiChatServeMain:LongClickMsgItem(msgItem)
    self.MsgItem = msgItem
    local offsetY = 2
    local content = msgItem:GetContent()
    if XTool.UObjIsNil(content) then
        XLog.Error("检查当前长按的msgItem上是否有Content的引用")
        return
    end

    local contentPosition = content.transform.localPosition
    local height = content.rect.height
    local width = content.rect.width
    local localPositionX = contentPosition.x + width * 0.9
    local localPositionY = contentPosition.y - height - offsetY
    self.BtnReport.transform.position = content.transform:TransformPoint(CS.UnityEngine.Vector3(localPositionX, localPositionY, 0))
    self:SetBtnReportActive(true)
end

function XUiChatServeMain:SetBtnReportActive(isActive)
    if self.BtnReport then
        self.BtnReport.gameObject:SetActiveEx(isActive)
    end
end

function XUiChatServeMain:IsBtnReportActive()
    return self.BtnReport.gameObject.activeSelf
end

function XUiChatServeMain:OpenPanelEmojiSetup()
    self.UiPanelEmojiSetting:Show()
end

function XUiChatServeMain:OpenPanelEmoji()
    self.UiPanelEmoji:Show()
end
-------------------举报聊天的按钮相关 end---------------

-- PanelConcertPreHeating点击：打开直播链接
function XUiChatServeMain:OnBtnConcertPreHeatingToastClick()
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end

    if XMVCA.XConcertPreHeating:OpenLiveUrlWithTips(nil, false) then
        XMVCA.XConcertPreHeating:BuryingChatLiveJump()
    end
end

-------------------活动聊天频道相关 begin---------------
--活动页签是进入活动频道的唯一入口，不可用时整个按钮隐藏。
--只在界面刷新或订阅状态变更时判定一次，不开定时器轮询。
--新活动接入无需修改本界面：在活动模块调用 XDataCenter.ChatManager.ActivateActivityChannelGroup(groupId) 后页签自动显示
function XUiChatServeMain:RefreshActivityTabVisible()
    local activityTabIndex = self:TypeToTabIndex(ChatChannelType.Activity)
    local activityTabBtn = self.TabGroup[activityTabIndex]
    if XTool.UObjIsNil(activityTabBtn) then
        return
    end

    local isOpen = XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.Activity)
    self.ChannelSet[ChatChannelType.Activity] = isOpen
    -- 隐藏时置 Disable 防止按钮组 SelectIndex 误选；仅从 Disable 恢复开放时才解禁，避免把当前 Select 选中态重置回 Normal
    if not isOpen then
        activityTabBtn:SetDisable(true)
    elseif activityTabBtn.ButtonState == CS.UiButtonState.Disable then
        activityTabBtn:SetDisable(false)
    end
    activityTabBtn.gameObject:SetActiveEx(isOpen)

    --活动在界面关闭期间结束时，把还停在活动页签的玩家送回世界页签
    if not isOpen and self.SelType == ChatChannelType.Activity then
        self.Content:SelectIndex(self:TypeToTabIndex(ChatChannelType.World))
    end
end

--串行执行本界面的世界分片请求；在途时只保留最后一次目标，旧回包后继续向最新目标收敛
function XUiChatServeMain:SwitchChatChannel(channelId, success, failed)
    self._ChannelSwitchTarget = channelId
    self._ChannelSwitchSuccess = success
    self._ChannelSwitchFailed = failed
    self:ProcessChatChannelSwitch()
end

function XUiChatServeMain:ProcessChatChannelSwitch()
    if self._ChannelSwitchPending or not self._ChannelSwitchTarget then
        return
    end

    local channelId = self._ChannelSwitchTarget
    if channelId == XDataCenter.ChatManager.GetCurrentChatChannelId() then
        local success = self._ChannelSwitchSuccess
        self._ChannelSwitchTarget = nil
        self._ChannelSwitchSuccess = nil
        self._ChannelSwitchFailed = nil
        if success then
            success()
        end
        return
    end

    self._ChannelSwitchPending = true
    XDataCenter.ChatManager.SelectChatChannel(channelId, function()
        self._ChannelSwitchPending = false
        self:ProcessChatChannelSwitch()
    end, function()
        self._ChannelSwitchPending = false
        if self._ChannelSwitchTarget ~= channelId then
            self:ProcessChatChannelSwitch()
            return
        end
        local failed = self._ChannelSwitchFailed
        self._ChannelSwitchTarget = nil
        self._ChannelSwitchSuccess = nil
        self._ChannelSwitchFailed = nil
        if failed then
            failed()
        end
    end)
end
-------------------活动聊天频道相关 end---------------

return XUiChatServeMain
