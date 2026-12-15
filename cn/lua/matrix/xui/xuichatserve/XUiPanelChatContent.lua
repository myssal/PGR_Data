local XUiPanelChatPools = require("XUi/XUiChatServe/XUiPanelChatPools")

-- 条目内头像预制体(HeadV2P0)的进出场动画节点名, 退场节点实际拼写为 DisEnable
local HEAD_ANIM_ENABLE_NAME = "Enable"
local HEAD_ANIM_DISABLE_NAME = "DisEnable"
---@class XUiPanelChatContent : XUiNode
---@field RootUi XUiChatServeMain 聊天主界面
---@field DynamicListManager XDynamicList 聊天动态列表
---@field PanelChatPools XUiPanelChatPools 气泡对象池
---@field PanelChatView UnityEngine.Transform 聊天列表节点
---@field UnreadMsgCount number 未读消息数量
---@field ChannelType number 当前消息频道类型
---@field SpecialSoundMap table 控件音效映射
---@field AutoCreateListeners table 控件监听映射
---@field private _ShowedChatItemList XUiNode[] 已显示的气泡节点
---@field private _ChatScrollbarListener function|nil 聊天滚动条变化回调
---@field private _ShouldPlayHeadEnableAnim boolean 打开界面后的刷新中, 新建气泡头像播放入场动画
local XUiPanelChatContent = XClass(XUiNode, "XUiPanelChatContent")

XUiPanelChatContent.WorldChatBoxType = {
    OtherChatBox = 1,
    OtherChatBoxEmoji = 2,
    SelfChatBox = 3,
    SelfChatBoxEmoji = 4
}

function XUiPanelChatContent:OnStart(rootUi)
    self.RootUi = rootUi
    self:InitAutoScript()
    self.DynamicListManager = XDynamicList.New(self.PanelChatView.transform, self)
    self.DynamicListManager:SetReverse(true)

    self.PanelChatPools = XUiPanelChatPools.New(self.PanelChatPools)
    self.PanelChatPools:InitData(self.DynamicListManager)

    self.UnreadMsgCount = 0
    
    self._ShowedChatItemList = {}
    self._ShouldPlayHeadEnableAnim = false
end

function XUiPanelChatContent:OnEnable()
    local scrollbar = self.DynamicListManager.DynamicListBar
    if scrollbar then
        self._ChatScrollbarListener = self._ChatScrollbarListener or handler(self, self.OnChatScrollbarValueChanged)
        scrollbar.onValueChanged:AddListener(self._ChatScrollbarListener)
    end
end

function XUiPanelChatContent:OnDisable()
    local scrollbar = self.DynamicListManager.DynamicListBar
    if scrollbar and self._ChatScrollbarListener then
        scrollbar.onValueChanged:RemoveListener(self._ChatScrollbarListener)
    end
    -- XDynamicList内部在显示前会回收所有gameobject, 外部无法在回收期间获得对应grid，需要先手动关闭XUiNode
    if not XTool.IsTableEmpty(self._ShowedChatItemList) then
        for i = #self._ShowedChatItemList, 1, -1 do
            self._ShowedChatItemList[i]:Close()
            table.remove(self._ShowedChatItemList, i)
        end
    end
end


-- auto
-- Automatic generation of code, forbid to edit
function XUiPanelChatContent:InitAutoScript()
    self:AutoInitUi()
    self.SpecialSoundMap = {}
    self:AutoAddListener()
end

function XUiPanelChatContent:AutoInitUi()
    self.PanelChatView = self.Transform:Find("PanelChatView")
    self.PanelChatPools = self.Transform:Find("PanelChatView/PanelChatPools")
end

function XUiPanelChatContent:GetAutoKey(uiNode, eventName)
    if not uiNode then
        return
    end
    return eventName .. uiNode:GetHashCode()
end

function XUiPanelChatContent:RegisterListener(uiNode, eventName, func)
    local key = self:GetAutoKey(uiNode, eventName)
    if not key then
        return
    end
    local listener = self.AutoCreateListeners[key]
    if listener ~= nil then
        uiNode[eventName]:RemoveListener(listener)
    end

    if func ~= nil then
        if type(func) ~= "function" then
            XLog.Error("XUiPanelChatContent:RegisterListener函数错误, 参数func需要是function类型, func的类型是" .. type(func))
        end

        listener = function(...)
            XLuaAudioManager.PlayBtnMusic(self.SpecialSoundMap[key], eventName)
            func(self, ...)
        end

        uiNode[eventName]:AddListener(listener)
        self.AutoCreateListeners[key] = listener
    end
end

function XUiPanelChatContent:AutoAddListener()
    self.AutoCreateListeners = {}
end
-- auto
--region 聊天列表归属与刷新

function XUiPanelChatContent:_GetChatList()
    return XDataCenter.ChatManager.GetChatList(self.ChannelType)
end

--停止列表滚动。惯性残留会让XScrollRectEx在LateUpdate里持续改写滚动条值，
--进而被动派发onValueChanged，把刚打开的气泡详情误当成滚动关掉。
function XUiPanelChatContent:StopScroll()
    if not self.DynamicListManager then
        return
    end
    local dynamicList = self.DynamicListManager.DynamicList
    if XTool.UObjIsNil(dynamicList) then
        return
    end
    dynamicList:StopMovement()
end

--初始化聊天纪录
function XUiPanelChatContent:RefreshChatList(channelType)
    self.ChannelType = channelType
    self.UnreadMsgCount = 0
    self:InitWorldChatDynamicList(self:_GetChatList())
    self.RootUi:ShowUnreadMsgCount(self.UnreadMsgCount)
end

--- 打开界面期间的刷新: 本次新建的气泡头像播放入场动画
---@param isPlay boolean
function XUiPanelChatContent:SetPlayHeadEnableAnimOnRefresh(isPlay)
    self._ShouldPlayHeadEnableAnim = isPlay == true
end

--- 聊天界面开始关闭: 当前显示中的气泡头像统一播放退场动画
function XUiPanelChatContent:PlayHeadDisableAnim()
    -- 气泡脚本按池复用, 同一实例会多次进入已显示列表, 去重避免重复播放
    local playedItems = {}
    for index = #self._ShowedChatItemList, 1, -1 do
        local item = self._ShowedChatItemList[index]
        if item and not playedItems[item] then
            playedItems[item] = true
            self:_PlayItemHeadAnim(item, HEAD_ANIM_DISABLE_NAME)
        end
    end
end

---@param item XUiNode
---@param animName string
function XUiPanelChatContent:_PlayItemHeadAnim(item, animName)
    local playerHead = item and item.CommonPlayerHead
    if playerHead == nil then
        return
    end

    playerHead:PlayAnimation(animName)
end

function XUiPanelChatContent:ReceiveChatHandler(chatData)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end

    --接收到消息
    if chatData == nil then
        return
    end
    if self.ChannelType ~= chatData.ChannelType then
        return
    end
    local tempTable = {}
    table.insert(tempTable, chatData)

    if (self.DynamicListManager:GetBarValue() > 0.1 and chatData.SenderId ~= XPlayer.Id) or (chatData.SenderId ~= XPlayer.Id and self.RootUi:IsBtnReportActive()) then
        self.UnreadMsgCount = self.UnreadMsgCount + 1
        self.DynamicListManager:InsertData(tempTable, DLInsertDataDir.Head, false)
    else
        self.UnreadMsgCount = 0
        self:InitWorldChatDynamicList(self:_GetChatList())
    end
    XDataCenter.ChatManager.SetChatRead(self.ChannelType)
    XDataCenter.ChatManager.KeywordMatch(self.ChannelType, chatData)
    self.RootUi:ShowUnreadMsgCount(self.UnreadMsgCount)
end

--endregion 聊天列表归属与刷新

function XUiPanelChatContent:InitWorldChatDynamicList(msgData)
    --初始化私聊动态列表数据
    msgData = msgData or {}
    self.RootUi:CloseRaceNameplateDetail()
    self.DynamicListManager:SetData(msgData, function(data, cb)
        local poolName = nil
        local ctor = nil
        if data.MsgType == ChatMsgType.Normal and data.SenderId == XPlayer.Id then
            poolName = "myMsg"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyMsgItem').New
        elseif data.MsgType == ChatMsgType.Normal and data.SenderId ~= XPlayer.Id then
            poolName = "ohterMsg"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyMsgItem').New
        elseif data.MsgType == ChatMsgType.Emoji and data.SenderId == XPlayer.Id then
            poolName = "myEmoji"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyMsgEmoji').New
        elseif data.MsgType == ChatMsgType.Emoji and data.SenderId ~= XPlayer.Id then
            poolName = "otherEmoji"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyMsgEmoji').New
        elseif data.MsgType == ChatMsgType.System then
            poolName = "system"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatSystemItem').New
        elseif data.MsgType == ChatMsgType.SpringFestival and data.SenderId ~= XPlayer.Id then
            poolName = "otherHelp"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyHelp').New
        elseif data.MsgType == ChatMsgType.SpringFestival and data.SenderId == XPlayer.Id then
            poolName = "myHelp"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyHelp').New
        elseif data.MsgType == ChatMsgType.DlcRoomRecruit and data.SenderId == XPlayer.Id then
            poolName = "myRelinkRecruitment"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyRelinkItem').New
        elseif data.MsgType == ChatMsgType.DlcRoomRecruit and data.SenderId ~= XPlayer.Id then
            poolName = "otherRelinkRecruitment"
            ctor = require('XUi/XUiChatServe/Item/XUiPanelWorldChatMyRelinkItem').New
        end
        if cb and poolName and ctor then
            local item = cb(poolName, ctor, self)
            item.RootUi = self.RootUi
            item:Open()
            item:Refresh(data, handler(self, self.LongClickCb))
            -- 加入到列表以便控制其生命周期
            table.insert(self._ShowedChatItemList, item)

            if self._ShouldPlayHeadEnableAnim then
                self:_PlayItemHeadAnim(item, HEAD_ANIM_ENABLE_NAME)
            end
        else
            XLog.Error("------Init social worldChatData item is error!------")
        end
    end, handler(self, self.ScrollCallBack))
end

function XUiPanelChatContent:LongClickCb(msgItem)
    self.RootUi:LongClickMsgItem(msgItem)
end

function XUiPanelChatContent:OnChatScrollbarValueChanged()
    self.RootUi:CloseRaceNameplateDetail()
end

function XUiPanelChatContent:ScrollCallBack()
    self.RootUi:CloseRaceNameplateDetail()
    self.RootUi:SetBtnReportActive(false)

    if self.RootUi.BubbleCopy then
        self.RootUi.BubbleCopy:Close()
    end
end

return XUiPanelChatContent