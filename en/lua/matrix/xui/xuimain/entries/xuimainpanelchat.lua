local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")
local XUiMainPendingNotice = require("XUi/XUiMain/Entries/XUiMainPendingNotice")
local CSXTextManagerGetText = CS.XTextManager.GetText
local MAX_CHAT_WIDTH = 395

---@class XUiMainPanelChat : XUiMainPanelBase 聊天入口 + 消息条 + 待处理公告条（迁自旧 XUiMainLeftBottom，BtnChat 等绑定于皮肤根级 PanelLeftBottom 节点的 UiObject）
local XUiMainPanelChat = XClass(XUiMainPanelBase, "XUiMainPanelChat")

function XUiMainPanelChat:OnStart(rootUi)
    self.RootUi = rootUi
    local ok, err = xpcall(self.InitChatMsg, debug.traceback, self)
    if not ok then
        -- 仅此阶段尚未绑定按钮和创建子节点，可由皮肤节点安全摘除并释放。
        self._ChatTextInitializationFailed = true
        self._IsNodeShow = false
        error(err, 0)
    end
    self.BtnChat:AddLuaEventListener(self.OnBtnChat, self)
    self:CheckFilterFunctions()
    -- 待处理邮件/公告条挂在 PanelLeftBottom 下，由本面板（该节点根）承接；PanelNotice 是 UiObject 注册字段
    -- 构造时 GO 处于激活态会被框架自动 Open，无需手动 Open，以防止重复 Open 触发 _CheckUIActive 报错
    self.PendingNotice = self:CreateChildNodeSafely(XUiMainPendingNotice, self.PanelNotice)
end

-- 公告条内容有无变化（子节点上调）：铃铛动效归皮肤 Anim 系统，本面板的 Parent 即皮肤壳（PanelDefs 建面板时传入）
---@param isPlaying boolean
function XUiMainPanelChat:SetNoticeBellPlaying(isPlaying)
    self.Parent:GetSystem("Anim"):SetNoticeBellPlaying(isPlaying)
end

function XUiMainPanelChat:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_CHAT_RECEIVE_WORLD_MSG, self.RefreshChatMsg, self)
    XEventManager.AddEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatMsg, self)
    XEventManager.AddEventListener(XEventId.EVENT_GUILD_RECEIVE_CHAT, self.RefreshChatMsg, self)
    XEventManager.AddEventListener(XEventId.EVENT_CHAT_RECEIVE_MENTOR_MSG, self.RefreshChatMsg, self)
    XEventManager.AddEventListener(XEventId.EVENT_CHAT_EMOJI_REFRESH_RED, self.RefreshEmojiRed, self)
    XEventManager.AddEventListener(XEventId.EVENT_MENTOR_TEACHERORSTUDENT_CHANGE, self.OnRefreshChatBtn, self)
    XEventManager.AddEventListener(XEventId.EVENT_GUILD_GIFT_CONTRIBUTE_CHANGED, self.OnRefreshChatBtn, self)

    self:RefreshEmojiRed()
    if XDataCenter.ChatManager.CheckMainUIEntranceOpen() then
        self:RefreshChatMsg(XDataCenter.ChatManager.GetLatestChatData())
        self.BtnChat.transform.parent.gameObject:SetActiveEx(true)
    else
        self.BtnChat.transform.parent.gameObject:SetActiveEx(false)
    end
end

function XUiMainPanelChat:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_WORLD_MSG, self.RefreshChatMsg, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatMsg, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_GUILD_RECEIVE_CHAT, self.RefreshChatMsg, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_MENTOR_MSG, self.RefreshChatMsg, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_EMOJI_REFRESH_RED, self.RefreshEmojiRed, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MENTOR_TEACHERORSTUDENT_CHANGE, self.OnRefreshChatBtn, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_GUILD_GIFT_CONTRIBUTE_CHANGED, self.OnRefreshChatBtn, self)
end

function XUiMainPanelChat:CheckFilterFunctions()
    self.BtnChat.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.SocialChat) and not XUiManager.IsHideFunc)
end

function XUiMainPanelChat:OnBtnChat()
    if XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.SocialChat) then
        local dict = {}
        dict["ui_first_button"] = XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnChat
        dict["role_level"] = XPlayer.GetLevel()
        CS.XRecord.Record(dict, "200004", "UiOpen")
        XUiHelper.OpenUiChatServeMain(true)
    end
end

function XUiMainPanelChat:InitChatMsg()
    self.TxtMessageType.text = ""
    self.TxtMessageContent.text = ""
end

function XUiMainPanelChat:RefreshChatMsg(chatDataLua)
    if not chatDataLua then return end
    if not XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.SocialChat) then
        return
    end

    if chatDataLua.ChannelType == ChatChannelType.World then
        self.TxtMessageType.text = CSXTextManagerGetText("ChatWorldMsg")
    elseif chatDataLua.ChannelType == ChatChannelType.Activity then
        self.TxtMessageType.text = CSXTextManagerGetText("ChatActivityMsg")
    elseif chatDataLua.ChannelType == ChatChannelType.Private then
        self.TxtMessageType.text = CSXTextManagerGetText("ChatPrivateMsg")
    elseif chatDataLua.ChannelType == ChatChannelType.System then
        self.TxtMessageType.text = CSXTextManagerGetText("ChatSystemMsg")
    elseif chatDataLua.ChannelType == ChatChannelType.Guild then
        self.TxtMessageType.text = CSXTextManagerGetText("ChatGuildMsg")
    elseif chatDataLua.ChannelType == ChatChannelType.Mentor then
        self.TxtMessageType.text = CSXTextManagerGetText("ChatMentorMsg")
    else
        -- 未知频道类型不能沿用上一条消息的标签，否则消息与频道名错配
        self.TxtMessageType.text = ""
    end

    local name = XDataCenter.SocialManager.GetPlayerRemark(chatDataLua.SenderId, chatDataLua.NickName)
    if chatDataLua.MsgType == ChatMsgType.Emoji then
        self.TxtMessageContent.text = string.format("%s:%s", name, CSXTextManagerGetText("EmojiText"))
    elseif chatDataLua.MsgType == ChatMsgType.System and chatDataLua.ChannelType == ChatChannelType.Guild then
        local content = string.format("%s：%s", CSXTextManagerGetText("GuildChannelTypeAll"), chatDataLua.Content)
        self.TxtMessageContent.text = content
    else
        self.TxtMessageContent.text = string.format("%s:%s", name, chatDataLua.Content)
    end
    self.TxtMessageLabel.gameObject:SetActiveEx(XUiHelper.CalcTextWidth(self.TxtMessageContent) > MAX_CHAT_WIDTH)
end

function XUiMainPanelChat:OnRefreshChatBtn()
    if XDataCenter.ChatManager.CheckMainUIEntranceOpen() then
        self.BtnChat.transform.parent.gameObject:SetActiveEx(true)
    else
        self.BtnChat.transform.parent.gameObject:SetActiveEx(false)
    end
end

-- 表情红点：旧 v4.2 已去掉，保留空实现以匹配 OnEnable 注册的事件
function XUiMainPanelChat:RefreshEmojiRed()
end

return XUiMainPanelChat
