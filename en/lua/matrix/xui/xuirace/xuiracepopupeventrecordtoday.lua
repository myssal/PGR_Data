local XUiGridRacePopupEventRecordBefore = require("XUi/XUiRace/Grid/XUiGridRacePopupEventRecordBefore")
local XUiGridRacePopupEventRecordAfter = require("XUi/XUiRace/Grid/XUiGridRacePopupEventRecordAfter")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePopupEventRecordToday : XLuaUi
---@field BtnTanchuangCloseBig XUiComponent.XUiButton
---@field BtnTanchuangClose XUiComponent.XUiButton
---@field TxtTime UnityEngine.UI.Text
---@field RecordList UnityEngine.UI.ScrollRect
---@field GridBefore UnityEngine.RectTransform
---@field GridAfter UnityEngine.RectTransform
---@field PanelAfterLock UnityEngine.RectTransform
---@field GridEventBefore1 UiObject
---@field GridEventBefore2 UiObject
---@field GridEventBefore3 UiObject
---@field GridEventAfter1 UiObject
---@field GridEventAfter2 UiObject
---@field BtnChat XUiComponent.XUiButton
---@field TxtMessageContent UnityEngine.UI.Text
---@field TxtMessageLabel UnityEngine.UI.Text
---@field TxtTitle UnityEngine.UI.Text
---@field BtnChatCanvasGroup UnityEngine.CanvasGroup
-- ======== AUTO FIELDS END ========
---@field private _EventRecordControl XRaceEventRecordControl
---@field private _BeforeGrids XUiGridRacePopupEventRecordBefore[] 赛前事件格子，固定3个
---@field private _AfterGrids XUiGridRacePopupEventRecordAfter[]|nil 赛后事件格子，固定2个，首次需要展示赛后内容时才创建
---@field private _IsPreferBefore boolean|nil true=优先定位赛前，其余值按可看内容定位
---@field private _IsHideChat boolean|nil 打开时外部指定是否隐藏聊天窗；true=隐藏，其余（含nil）=显示
---@field private _OpenRaceId number|nil 打开时外部指定要展示的场次Id；不传则展示今日场
---@field private _DisplayedRaceId number|nil 最近一次实际展示成功的场次
---@field private _PendingRestoreState XRaceEventRecordUiState|nil 已消费、等待布局完成的返回状态
local XUiRacePopupEventRecordToday = XLuaUiManager.Register(XLuaUi, "UiRacePopupEventRecordToday")

--region 模块常量

-- 赛前/赛后事件格子固定数量，分别对应 GridEventBefore1~3、GridEventAfter1~2
local BeforeGridCount = 3
local AfterGridCount = 2

-- 记录列表的归一化滚动位置
local ScrollPositionTop = 1
local ScrollPositionBottom = 0

-- 聊天窗显隐对应的CanvasGroup透明度
local ChatAlphaShow = 1
local ChatAlphaHide = 0
local EventRecordTitleConfigKey = "EventRecordTodayTitle"
local EventRecordTitleIndex = {
    Today = 1, -- 今日小报
    History = 2, -- 赛事小报
}
-- 日期格式，斜杠加引号转义，避免被当成日期分隔符占位符替换成当前区域的分隔符
local DayFormat = "MM'/'dd"

--endregion 模块常量

--region 生命周期

function XUiRacePopupEventRecordToday:OnAwake()
end

---初始化控件和事件；在OnEnable中读取数据并监听小报更新

function XUiRacePopupEventRecordToday:OnStart()
    self:InitControls()
    self:InitChatPreview()
    self:InitBeforeEventGrids()
    self:RegisterComponentListeners()
end

---刷新收口在此：界面被复用重开时不再走OnStart
---先用Model里已有的数据刷一次避免空屏，再拉最新，回包后由Control经事件通知二次刷新

---@param isBefore boolean|nil true=优先定位到赛前内容；其余值按本场可看内容定位
---@param isHideChat boolean|nil 是否隐藏聊天窗；true=隐藏，不传或false=显示
---@param raceId number|nil 不传则优先今日场；目标场次无记录时回退最新可见场次
function XUiRacePopupEventRecordToday:OnEnable(isBefore, isHideChat, raceId)
    self._PendingRestoreState = self._EventRecordControl:ConsumeUiState(self.Name)
    if self._PendingRestoreState then
        isBefore = self._PendingRestoreState.IsBefore
        isHideChat = self._PendingRestoreState.IsHideChat
        raceId = self._PendingRestoreState.RaceId
    else
        --本次是全新打开：上一次展示的场次与滚动位置都不再适用，必须让本次的定位偏好生效
        self._DisplayedRaceId = nil
    end
    --必须先于本次RefreshEventRecord存下，否则这一次刷新读到的还是上一次的残留
    self._IsPreferBefore = isBefore
    self._IsHideChat = isHideChat
    self._OpenRaceId = raceId
    self:RefreshChatState()
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatContent, self)
    if not self._IsHideChat then
        XEventManager.AddEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatContent, self)
        self:RefreshChatContent()
    end
    self._EventRecordControl:AddEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_REFRESH_EVENT_RECORD,
        self.RefreshEventRecord, self)
    self:RefreshEventRecord()
    self._EventRecordControl:RequestEventRecords()
end

function XUiRacePopupEventRecordToday:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatContent, self)
    self._EventRecordControl:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_REFRESH_EVENT_RECORD,
        self.RefreshEventRecord, self)
    --外部指定只在本次打开期间有效，离场即清，不带进下一次
    self._IsPreferBefore = nil
    self._IsHideChat = nil
    self._OpenRaceId = nil
end

function XUiRacePopupEventRecordToday:OnDestroy()
    self._PendingRestoreState = nil
    self._DisplayedRaceId = nil
end

--endregion 生命周期

--region 初始化

-- 缓存本界面要用到的子 Control，避免各处重复链式取用

function XUiRacePopupEventRecordToday:InitControls()
    self._EventRecordControl = self._Control:GetEventRecordControl()
end

function XUiRacePopupEventRecordToday:InitChatPreview()
    self.TxtMessageLabel.text = self._EventRecordControl:GetChatTipsText()
    self.TxtMessageContent.text = ""
end

-- 赛前格子随界面常驻，固定挂在prefab上，直接按容器Transform包装成对应Grid类

function XUiRacePopupEventRecordToday:InitBeforeEventGrids()
    self._BeforeGrids = {}
    for i = 1, BeforeGridCount do
        self._BeforeGrids[i] = XUiGridRacePopupEventRecordBefore.New(self["GridEventBefore" .. i], self)
    end
end

-- 赛后格子在比赛结束前不展示，等到真要展示时才建，避免为看不见的内容白付构造开销
-- 以_AfterGrids是否存在作为“已建过”的标志，建好后常驻，重复调用直接返回

function XUiRacePopupEventRecordToday:_EnsureAfterEventGrids()
    if self._AfterGrids then
        return
    end
    self._AfterGrids = {}
    for i = 1, AfterGridCount do
        self._AfterGrids[i] = XUiGridRacePopupEventRecordAfter.New(self["GridEventAfter" .. i], self)
    end
end

--endregion 初始化

--region UI 事件注册与响应

function XUiRacePopupEventRecordToday:RegisterComponentListeners()
    -- 大小两个关闭按钮行为一致，共用同一回调
    self.BtnTanchuangCloseBig:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnChat:AddEventListener(handler(self, self.OnBtnChatClick))
end

---按打开参数决定聊天窗显隐；透明度与可交互必须一起设，否则隐藏后透明的聊天窗仍会挡住点击

function XUiRacePopupEventRecordToday:RefreshChatState()
    if not self.BtnChatCanvasGroup then
        return
    end
    local isShow = not self._IsHideChat
    self.BtnChatCanvasGroup.alpha = isShow and ChatAlphaShow or ChatAlphaHide
    self.BtnChatCanvasGroup.interactable = isShow
    self.BtnChatCanvasGroup.blocksRaycasts = isShow
end

function XUiRacePopupEventRecordToday:OnBtnCloseClick()
    self:Close()
end

function XUiRacePopupEventRecordToday:OnBtnChatClick()
    self._EventRecordControl:OpenRaceChat(self:_BuildChatReturnState())
end

function XUiRacePopupEventRecordToday:_BuildChatReturnState()
    return {
        UiName = self.Name,
        RaceId = self._DisplayedRaceId,
        IsBefore = self._IsPreferBefore,
        IsHideChat = self._IsHideChat,
        ContentPosition = self.RecordList.verticalNormalizedPosition,
    }
end

function XUiRacePopupEventRecordToday:_RestoreViewPosition(state)
    if not state or state.RaceId ~= self._DisplayedRaceId then
        return
    end
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.RecordList.content)
    self.RecordList:StopMovement()
    self.RecordList.verticalNormalizedPosition = math.max(0, math.min(1, state.ContentPosition))
end

function XUiRacePopupEventRecordToday:RefreshChatContent()
    self.TxtMessageContent.text = self._EventRecordControl:GetLatestChatPreviewText()
end

--endregion UI 事件注册与响应

--region 事件记录刷新

---指定场次优先，否则取今日场；目标无记录时统一回退最新可见场次
---展示哪一场与标题算哪一场必须同源，故两者一并返回，避免内容是历史场、标题却是今日的错位
---@return XRaceEventRecordGroup|nil group 没有可展示的场次时为空
---@return boolean isToday 展示的是否今日场
function XUiRacePopupEventRecordToday:_ResolveShowGroup()
    local group
    if XTool.IsNumberValid(self._OpenRaceId) then
        group = self._EventRecordControl:GetEventRecordsByRaceId(self._OpenRaceId)
    else
        group = self._EventRecordControl:GetTodayEventRecordGroup()
    end
    if not group or XTool.IsTableEmpty(group.Records) then
        group = self._EventRecordControl:GetLatestEventRecordGroup()
    end
    local isToday = group ~= nil and self._EventRecordControl:IsTodayEventRecord(group.RaceId)
    return group, isToday
end

---打开界面及收到小报更新事件时，从Control取得待展示分组并刷新内容
function XUiRacePopupEventRecordToday:RefreshEventRecord()
    local state = self._PendingRestoreState
    if not state and self._DisplayedRaceId then
        state = self:_BuildChatReturnState()
    end
    local group, isToday = self:_ResolveShowGroup()
    --标题须先于早退落位，空界面也要有标题
    self:RefreshTitle(isToday)
    --没有可展示的场次时界面保持空白，不自关也不提示；继续往下会把nil当作比赛Id写进已读存档
    if not group then
        self:_ClearEventRecord()
        return
    end
    local raceId = group.RaceId
    self._DisplayedRaceId = raceId
    --可看内容只由本场实际有什么决定；外部的赛前偏好只影响初始滚动落点，不再遮挡赛后内容
    local isShowAfter = not self._EventRecordControl:IsOnlyBeforeViewable(raceId)
    --先定展示状态再填内容：赛后格子要等GridAfter激活之后才建得出来，建好了才轮得到往里写
    self:RefreshTime(group.StartTimeLong)
    self:RefreshRecordListState(isShowAfter, self._IsPreferBefore == true)
    self:RefreshEventGrids(raceId)
    self._EventRecordControl:MarkEventRecordRead(raceId)
    self:_RestoreViewPosition(state)
    self._PendingRestoreState = nil
end

---同一个标题节点按实际展示场次读取配置：第1项为今日小报，第2项为赛事小报。

---@param isToday boolean 本次展示的是否今日场
function XUiRacePopupEventRecordToday:RefreshTitle(isToday)
    if XTool.UObjIsNil(self.TxtTitle) then
        return
    end
    local titleIndex = isToday and EventRecordTitleIndex.Today or EventRecordTitleIndex.History
    self.TxtTitle.gameObject:SetActiveEx(true)
    self.TxtTitle.text = self._Control:GetClientConfig(EventRecordTitleConfigKey, titleIndex) or ""
end

---刷新日期显示，全语种统一按“M/d”展示本场比赛的开赛日
---开赛时间要等etcd配置到达才补齐，缺时留空；直接交给取时间的工具会回落成服务器当天，反倒显示出一个假日期
---@param startTime number|nil 开赛时间戳
function XUiRacePopupEventRecordToday:RefreshTime(startTime)
    self.TxtTime.text = startTime and XTime.TimestampToGameDateTimeString(startTime, DayFormat) or ""
end

function XUiRacePopupEventRecordToday:_HideEventGrids()
    for _, grid in ipairs(self._BeforeGrids) do
        grid:Close()
    end
    if self._AfterGrids then
        for _, grid in ipairs(self._AfterGrids) do
            grid:Close()
        end
    end
end

function XUiRacePopupEventRecordToday:_ClearEventRecord()
    self._PendingRestoreState = nil
    self._DisplayedRaceId = nil
    self:_HideEventGrids()
    self.TxtTime.text = ""
    self.GridBefore.gameObject:SetActiveEx(false)
    self.GridAfter.gameObject:SetActiveEx(false)
    self.PanelAfterLock.gameObject:SetActiveEx(false)
    self.RecordList.verticalNormalizedPosition = ScrollPositionTop
end

---刷新本场可见记录，保留已显示的格子，仅关闭本次未使用的条目
---@param raceId number
function XUiRacePopupEventRecordToday:RefreshEventGrids(raceId)
    local group = self._EventRecordControl:GetEventRecordsByRaceId(raceId)
    local records = group and group.Records
    if XTool.IsTableEmpty(records) then
        self:_HideEventGrids()
        return
    end
    local beforeIndex, afterIndex = 0, 0
    local isAfterVisible = self.GridAfter.gameObject.activeSelf and self._AfterGrids ~= nil
    for _, record in ipairs(records) do
        if record.IsBefore then
            beforeIndex = beforeIndex + 1
            local grid = self._BeforeGrids[beforeIndex]
            if grid then
                if not grid:IsNodeShow() then
                    grid:Open()
                end
                grid:Refresh(record)
            end
        elseif isAfterVisible then
            afterIndex = afterIndex + 1
            local grid = self._AfterGrids[afterIndex]
            if grid then
                if not grid:IsNodeShow() then
                    grid:Open()
                end
                grid:Refresh(record)
            end
        end
    end
    for i = beforeIndex + 1, #self._BeforeGrids do
        local grid = self._BeforeGrids[i]
        if grid:IsNodeShow() then
            grid:Close()
        end
    end
    if self._AfterGrids then
        for i = afterIndex + 1, #self._AfterGrids do
            local grid = self._AfterGrids[i]
            if grid:IsNodeShow() then
                grid:Close()
            end
        end
    end
end

---每次刷新：有赛后内容时解锁赛后格子，否则锁定赛后区域
---定位与显隐分开：赛后内容是否展示只看本场有没有，初始滚到哪一段另由定位偏好决定
---首次展示赛后时顺带把赛后格子建出来，故本函数须先于RefreshEventGrids调用
---@param isShowAfter boolean 本场赛后内容是否可看，由调用方从Control取得
---@param isPreferBefore boolean 是否优先定位到赛前内容
function XUiRacePopupEventRecordToday:RefreshRecordListState(isShowAfter, isPreferBefore)
    self.GridBefore.gameObject:SetActiveEx(true)
    self.GridAfter.gameObject:SetActiveEx(isShowAfter)
    --构造必须在容器激活之后：GridAfter还隐藏着时建出来的格子取不到子节点，只能是个空壳
    if isShowAfter then
        self:_EnsureAfterEventGrids()
    end
    self.PanelAfterLock.gameObject:SetActiveEx(not isShowAfter)
    --没有赛后内容时列表只有赛前一段，顶部就是赛前，定位偏好不改变结果
    local isScrollToAfter = isShowAfter and not isPreferBefore
    self.RecordList.verticalNormalizedPosition = isScrollToAfter and ScrollPositionBottom or ScrollPositionTop
    self.RecordList.movementType = isShowAfter and CS.UnityEngine.UI.ScrollRect.MovementType.Elastic
        or CS.UnityEngine.UI.ScrollRect.MovementType.Clamped
end

--endregion 事件记录刷新

return XUiRacePopupEventRecordToday
