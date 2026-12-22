local XUiPanelChatPools = require("XUi/XUiChatServe/XUiPanelChatPools")
local XUiChatHeadAnimScheduler = require("XUi/XUiChatServe/XUiChatHeadAnimScheduler")

-- 条目内头像预制体(HeadV2P0)的进出场动画节点名, 退场节点实际拼写为 DisEnable
local HEAD_ANIM_ENABLE_NAME = "Enable"
local HEAD_ANIM_DISABLE_NAME = "DisEnable"
-- 头像动画实际比顶层动画短约0.1~0.2s, 采用固定速度模式: 头像按自身时长正常播完, 顶层结束时统一强制到末帧截断
local HEAD_ANIM_IS_FIXED_SPEED = true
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
---@field private _HeadAnimScheduler XUiChatHeadAnimScheduler 聊天界面进出场头像动画进度同步调度器
---@field private _HeadAnimStageName string 当前阶段对应的头像动画节点名(调度不可用时用于按阶段对齐终态)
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
    self._HeadAnimScheduler = XUiChatHeadAnimScheduler.New()
    self._HeadAnimStageName = HEAD_ANIM_ENABLE_NAME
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
    -- 释放同步调度定时器, 防异常隐藏后仍写隐藏头像
    self:StopHeadAnimSync()
    -- XDynamicList内部在显示前会回收所有gameobject, 外部无法在回收期间获得对应grid，需要先手动关闭XUiNode
    if not XTool.IsTableEmpty(self._ShowedChatItemList) then
        for i = #self._ShowedChatItemList, 1, -1 do
            self._ShowedChatItemList[i]:Close()
            table.remove(self._ShowedChatItemList, i)
        end
    end
end

function XUiPanelChatContent:OnDestroy()
    -- XUiNode OnDestroyUi 不保证经过 OnDisable, 这里兜底停止同步调度
    self:StopHeadAnimSync()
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

--- 开始把已刷新气泡头像的入场进度与顶层入场动画同步
---@param rootDirector UnityEngine.Playables.PlayableDirector|nil 顶层动画的播放器
function XUiPanelChatContent:StartHeadEnableSync(rootDirector)
    self._HeadAnimStageName = HEAD_ANIM_ENABLE_NAME
    if self._HeadAnimScheduler == nil then
        return
    end
    if self._HeadAnimScheduler:Start(rootDirector, HEAD_ANIM_ENABLE_NAME, HEAD_ANIM_IS_FIXED_SPEED) then
        self:_SyncShownHeadAnims()
    end
end

--- 开始把当前显示中气泡头像的退场进度与顶层退场动画同步
---@param rootDirector UnityEngine.Playables.PlayableDirector|nil 顶层动画的播放器
function XUiPanelChatContent:StartHeadDisableSync(rootDirector)
    self._HeadAnimStageName = HEAD_ANIM_DISABLE_NAME
    if self._HeadAnimScheduler == nil then
        -- 调度器已切除: 保持退场动画逐个头像独立播放
        self:PlayHeadDisableAnim()
        return
    end
    if not self._HeadAnimScheduler:Start(rootDirector, HEAD_ANIM_DISABLE_NAME, HEAD_ANIM_IS_FIXED_SPEED) then
        -- 顶层退场未进入播放态: 兜底为逐个头像独立播放退场动画
        self:PlayHeadDisableAnim()
        return
    end
    self:_SyncShownHeadAnims()
end

--- 强制所有已同步头像对齐当前阶段动画终态并停止调度
function XUiPanelChatContent:FinishHeadAnimSync()
    if self._HeadAnimScheduler == nil then
        return
    end
    self._HeadAnimScheduler:Finish()
end

--- 停止头像动画进度同步调度(不写头像表现)
function XUiPanelChatContent:StopHeadAnimSync()
    if self._HeadAnimScheduler == nil then
        return
    end
    self._HeadAnimScheduler:Stop()
end

--- 把当前显示中的气泡头像全部纳入当前阶段的进度同步
function XUiPanelChatContent:_SyncShownHeadAnims()
    if self._HeadAnimScheduler == nil then
        return
    end
    -- 气泡脚本按池复用, 同一实例会多次进入已显示列表, 去重避免重复登记
    local syncedItems = {}
    for index = #self._ShowedChatItemList, 1, -1 do
        local item = self._ShowedChatItemList[index]
        if item and not syncedItems[item] then
            syncedItems[item] = true
            local playerHead = item.CommonPlayerHead
            if playerHead ~= nil then
                self._HeadAnimScheduler:SyncPlayerHead(playerHead)
            end
        end
    end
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

--- 同步单个气泡头像的当前阶段动画进度; 不在同步阶段或调度器已切除时按当前阶段对齐动画终态(入场不透明/退场隐藏)
---@param item XUiNode
function XUiPanelChatContent:_SyncItemHeadAnim(item)
    local playerHead = item and item.CommonPlayerHead
    if playerHead == nil then
        return
    end

    if self._HeadAnimScheduler ~= nil and self._HeadAnimScheduler:SyncPlayerHead(playerHead) then
        return
    end

    -- 调度不可用时按当前阶段对齐终态, 避免退场期间刷新出的头像被推到 Enable 末帧而常亮
    local fallbackAnimName = self._HeadAnimStageName or HEAD_ANIM_ENABLE_NAME
    playerHead:FinishAnimation(fallbackAnimName)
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
            self:_SyncItemHeadAnim(item)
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