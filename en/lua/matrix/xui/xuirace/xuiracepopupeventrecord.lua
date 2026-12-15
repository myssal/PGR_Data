local XUiGridRacePopupEventRecordLabel = require("XUi/XUiRace/Grid/XUiGridRacePopupEventRecordLabel")
local XUiGridRacePopupEventRecordBefore = require("XUi/XUiRace/Grid/XUiGridRacePopupEventRecordBefore")
local XUiGridRacePopupEventRecordAfter = require("XUi/XUiRace/Grid/XUiGridRacePopupEventRecordAfter")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePopupEventRecord : XLuaUi
---@field BtnTanchuangCloseBig XUiComponent.XUiButton
---@field BtnTanchuangClose XUiComponent.XUiButton
---@field LabelList XDynamicTableNormal
---@field LabelGrid DynamicGrid
---@field BtnChat XUiComponent.XUiButton
---@field TxtMessageContent UnityEngine.UI.Text
---@field TxtMessageLabel UnityEngine.UI.Text
---@field RecordList UnityEngine.UI.ScrollRect
---@field GridBefore UnityEngine.RectTransform
---@field GridAfter UnityEngine.RectTransform
---@field PanelAfterLock UnityEngine.RectTransform
---@field GridEventBefore1 UnityEngine.RectTransform
---@field GridEventBefore2 UnityEngine.RectTransform
---@field GridEventBefore3 UnityEngine.RectTransform
---@field GridEventAfter1 UnityEngine.RectTransform
---@field GridEventAfter2 UnityEngine.RectTransform
---@field TxtTime UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
---@field private _EventRecordControl XRaceEventRecordControl
---@field private _SelectedRaceId number|nil 当前选中的日期页签对应的比赛Id
---@field private _BeforeGrids XUiGridRacePopupEventRecordBefore[] 赛前事件格子，固定3个
---@field private _AfterGrids XUiGridRacePopupEventRecordAfter[]|nil 赛后事件格子，固定2个，首次需要展示赛后内容时才创建
---@field private _LabelList XDynamicTableNormal 日期页签列表
---@field private _PendingRestoreState XRaceEventRecordUiState|nil 已消费、等待布局完成的返回状态
local XUiRacePopupEventRecord = XLuaUiManager.Register(XLuaUi, "UiRacePopupEventRecord")

--region 模块常量

-- 赛前/赛后事件格子固定数量，分别对应 GridEventBefore1~3、GridEventAfter1~2
local BeforeGridCount = 3
local AfterGridCount = 2
local NextPageAnimName = "NextPage"
-- 日期格式，斜杠加引号转义，避免被当成日期分隔符占位符替换成当前区域的分隔符
local DayFormat = "MM'/'dd"

--endregion 模块常量

--region 生命周期

function XUiRacePopupEventRecord:OnAwake()
end

--endregion 生命周期

--region 初始化

function XUiRacePopupEventRecord:InitUi()
    self.LabelGrid.gameObject:SetActiveEx(false)
    self.TxtMessageLabel.text = self._EventRecordControl:GetChatTipsText()
    self.TxtMessageContent.text = ""
end

-- 赛前格子随界面常驻，固定挂在prefab上，直接按容器Transform包装成对应Grid类
function XUiRacePopupEventRecord:InitBeforeEventGrids()
    self._BeforeGrids = {}
    for i = 1, BeforeGridCount do
        self._BeforeGrids[i] = XUiGridRacePopupEventRecordBefore.New(self["GridEventBefore" .. i], self)
    end
end

-- 赛后格子在比赛结束前不展示，等到真要展示时才建，避免为看不见的内容白付构造开销
-- 以_AfterGrids是否存在作为“已建过”的标志，建好后常驻，重复调用直接返回
function XUiRacePopupEventRecord:_EnsureAfterEventGrids()
    if self._AfterGrids then
        return
    end
    self._AfterGrids = {}
    for i = 1, AfterGridCount do
        self._AfterGrids[i] = XUiGridRacePopupEventRecordAfter.New(self["GridEventAfter" .. i], self)
    end
end

-- 缓存本界面要用到的子 Control，避免各处重复链式取用

function XUiRacePopupEventRecord:InitControls()
    self._EventRecordControl = self._Control:GetEventRecordControl()
end

--endregion 初始化

--region 生命周期

---初始化控件和事件；数据不经打开参数传入，在OnEnable中读取并监听更新。
function XUiRacePopupEventRecord:OnStart()
    self:InitControls()
    self:InitUi()
    self:InitBeforeEventGrids()
    self:InitDynamicTable()
    self:RegisterComponentListeners()
end

---刷新收口在此：界面被复用重开时不再走OnStart
---先用Model里已有的数据刷一次避免空屏，再拉最新，回包后由Control经事件通知二次刷新
function XUiRacePopupEventRecord:OnEnable()
    self._PendingRestoreState = self._EventRecordControl:ConsumeUiState(self.Name)
    if self._PendingRestoreState then
        self._SelectedRaceId = self._PendingRestoreState.RaceId
    end
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatContent, self)
    XEventManager.AddEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatContent, self)
    self:RefreshChatContent()
    self._EventRecordControl:AddEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_REFRESH_EVENT_RECORD,
        self.RefreshEventRecord, self)
    self:RefreshEventRecord()
    self._EventRecordControl:RequestEventRecords()
end

function XUiRacePopupEventRecord:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self.RefreshChatContent, self)
    self._EventRecordControl:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_REFRESH_EVENT_RECORD,
        self.RefreshEventRecord, self)
end

function XUiRacePopupEventRecord:OnDestroy()
    self._PendingRestoreState = nil
end

--endregion 生命周期

--region UI 事件注册与响应

function XUiRacePopupEventRecord:RegisterComponentListeners()
    -- 大小两个关闭按钮行为一致，共用同一回调
    self.BtnTanchuangCloseBig:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnChat:AddEventListener(handler(self, self.OnBtnChatClick))
end

function XUiRacePopupEventRecord:OnBtnCloseClick()
    self:Close()
end

function XUiRacePopupEventRecord:OnBtnChatClick()
    self._EventRecordControl:OpenRaceChat(self:_BuildChatReturnState())
end

function XUiRacePopupEventRecord:_BuildChatReturnState()
    local scrollRect = self._LabelList:GetImpl().ScrRect
    return {
        UiName = self.Name,
        RaceId = self._SelectedRaceId,
        ContentPosition = self.RecordList.verticalNormalizedPosition,
        LabelStartIndex = self._LabelList:GetStartIndex(),
        LabelPositionX = scrollRect.horizontalNormalizedPosition,
        LabelPositionY = scrollRect.verticalNormalizedPosition,
    }
end

function XUiRacePopupEventRecord:_RestoreViewPosition(state)
    if not state or state.RaceId ~= self._SelectedRaceId then
        return
    end
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.RecordList.content)
    self.RecordList:StopMovement()
    self.RecordList.verticalNormalizedPosition = math.max(0, math.min(1, state.ContentPosition))
    local scrollRect = self._LabelList:GetImpl().ScrRect
    scrollRect:StopMovement()
    scrollRect.horizontalNormalizedPosition = math.max(0, math.min(1, state.LabelPositionX))
    scrollRect.verticalNormalizedPosition = math.max(0, math.min(1, state.LabelPositionY))
end

function XUiRacePopupEventRecord:RefreshChatContent()
    self.TxtMessageContent.text = self._EventRecordControl:GetLatestChatPreviewText()
end

--endregion UI 事件注册与响应

--region 日期页签与内容刷新

function XUiRacePopupEventRecord:InitDynamicTable()
    self._LabelList = XUiHelper.DynamicTableNormal(self, self.LabelList, XUiGridRacePopupEventRecordLabel)
end

function XUiRacePopupEventRecord:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self._LabelList:GetData(index))
    end
end

---Control登记的统一刷新入口：向Control现取分组刷新日期页签列表，并保持当前选中项
function XUiRacePopupEventRecord:RefreshEventRecord()
    local state = self._PendingRestoreState
    if not state and self._SelectedRaceId then
        state = self:_BuildChatReturnState()
    end
    local recordGroups = self._EventRecordControl:GetSortedEventRecordGroups()
    self._LabelList:SetDataSource(recordGroups)
    if XTool.IsTableEmpty(recordGroups) then
        self._SelectedRaceId = nil
        self:_ClearEventRecord()
        self._LabelList:ReloadDataSync()
        return
    end
    --先选中再重载，首个页签的红点在本次重载中就已熄灭
    self:_SelectRace(self:_ResolveSelectedRaceId(recordGroups))
    if state and state.RaceId == self._SelectedRaceId then
        local startIndex = math.max(1, math.min(#recordGroups, state.LabelStartIndex or 1))
        self._LabelList:ReloadDataSync(startIndex)
        self:_RestoreViewPosition(state)
    else
        self._LabelList:ReloadDataSync()
    end
    self._PendingRestoreState = nil
end

---定出本次要选中的场次：原选中项仍在列表里就沿用，否则回落到最新一场
---事件驱动下每次回包都会重刷，不保持选中会把玩家正在看的页签弹回最新一场

---@param recordGroups XRaceEventRecordGroup[] 非空分组列表
---@return number
function XUiRacePopupEventRecord:_ResolveSelectedRaceId(recordGroups)
    for _, group in ipairs(recordGroups) do
        if group.RaceId == self._SelectedRaceId then
            return self._SelectedRaceId
        end
    end
    return recordGroups[1].RaceId
end

---页签被点击：记录选中项后整表重载，由各格子自行重算选中态与红点
---@param raceId number
function XUiRacePopupEventRecord:OnLabelGridClick(raceId)
    if self._SelectedRaceId == raceId then
        return
    end
    self:_SelectRace(raceId)
    self._LabelList:ReloadDataSync()
    self:PlayAnimationWithMask(NextPageAnimName)
end

---选中某场次：先刷新内容，再标记已读，调用方随后重载页签列表刷新红点
---@param raceId number
function XUiRacePopupEventRecord:_SelectRace(raceId)
    self._SelectedRaceId = raceId
    --先定展示状态再填内容：赛后格子要等GridAfter激活之后才建得出来，建好了才轮得到往里写
    self:RefreshTime(raceId)
    self:RefreshRecordListState(raceId)
    self:RefreshEventGrids(raceId)
    self._EventRecordControl:MarkEventRecordRead(raceId)
end

---刷新日期显示，全语种统一按“M/d”展示选中场次的开赛日
---开赛时间要等etcd配置到达才补齐，缺时留空；直接交给取时间的工具会回落成服务器当天，反倒显示出一个假日期
---@param raceId number
function XUiRacePopupEventRecord:RefreshTime(raceId)
    local group = self._EventRecordControl:GetEventRecordsByRaceId(raceId)
    local startTime = group and group.StartTimeLong
    self.TxtTime.text = startTime and XTime.TimestampToGameDateTimeString(startTime, DayFormat) or ""
end

function XUiRacePopupEventRecord:_HideEventGrids()
    for _, grid in ipairs(self._BeforeGrids) do
        grid:Close()
    end
    if self._AfterGrids then
        for _, grid in ipairs(self._AfterGrids) do
            grid:Close()
        end
    end
end

function XUiRacePopupEventRecord:_ClearEventRecord()
    self._PendingRestoreState = nil
    self:_HideEventGrids()
    self.TxtTime.text = ""
    self.GridBefore.gameObject:SetActiveEx(false)
    self.GridAfter.gameObject:SetActiveEx(false)
    self.PanelAfterLock.gameObject:SetActiveEx(false)
    self.RecordList.verticalNormalizedPosition = 1
end

---刷新本场可见记录，保留已显示的格子，仅关闭本次未使用的条目
function XUiRacePopupEventRecord:RefreshEventGrids(raceId)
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

---@return number|nil
function XUiRacePopupEventRecord:GetSelectedRaceId()
    return self._SelectedRaceId
end

---页签红点由Control判定，格子经宿主回查，不跨层直接访问Control

---@param raceId number
---@return boolean
function XUiRacePopupEventRecord:IsShowLabelRedPoint(raceId)
    return self._EventRecordControl:IsShowRedPoint(raceId)
end

---每次刷新：本场赛后内容已可看才展示赛后格子并解锁，否则锁定赛后区域；同时把记录列表滚回最上，赛后未解锁时限制在内容边界内，解锁后恢复正常回弹
---“可看”由Control判定：比赛结束且赛后记录已下发，故比赛刚结束、赛后记录还没到时仍保持锁定
---首次展示赛后时顺带把赛后格子建出来，故本函数须先于RefreshEventGrids调用
---@param raceId number
function XUiRacePopupEventRecord:RefreshRecordListState(raceId)
    local isFinished = not self._EventRecordControl:IsOnlyBeforeViewable(raceId)
    self.GridBefore.gameObject:SetActiveEx(true)
    self.GridAfter.gameObject:SetActiveEx(isFinished)
    --构造必须在容器激活之后：GridAfter还隐藏着时建出来的格子取不到子节点，只能是个空壳
    if isFinished then
        self:_EnsureAfterEventGrids()
    end
    self.PanelAfterLock.gameObject:SetActiveEx(not isFinished)
    self.RecordList.verticalNormalizedPosition = 1
    self.RecordList.movementType = isFinished and CS.UnityEngine.UI.ScrollRect.MovementType.Elastic
        or CS.UnityEngine.UI.ScrollRect.MovementType.Clamped
end

--endregion 日期页签与内容刷新

return XUiRacePopupEventRecord
