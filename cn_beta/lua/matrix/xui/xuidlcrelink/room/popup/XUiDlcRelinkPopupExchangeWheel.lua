local XUiGridDlcRelinkExchangeWheelEmoji = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkExchangeWheelEmoji")
local XUiCommonDragContext = require("XUi/XUiCommon/XCommonDrag/XUiCommonDragContext")

---@class XUiDlcRelinkPopupExchangeWheel : XLuaUi
---@field private _Control XDlcRelinkControl
---@field BtnTab XUiButtonGroup
local XUiDlcRelinkPopupExchangeWheel = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupExchangeWheel")

local DraggingFromType = {
    List = 1, -- 从列表拖出
    Wheel = 2, -- 从轮盘拖出
}
local REMOVE_FROM_INDEX = 100 -- 删除区落点标识

function XUiDlcRelinkPopupExchangeWheel:OnAwake()
    self.GridEmoji.gameObject:SetActiveEx(false)
    self.GridEmoji2.gameObject:SetActiveEx(false)
    self.PanelDelete.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    ---@type XUiGridDlcRelinkExchangeWheelEmoji
    self.DragCloneGrid = nil            -- 拖拽中的克隆格子
    -- 点击选择状态
    self.ClickSelectFrom = nil          -- DraggingFromType
    self.ClickSelectEmojiId = nil       -- 选中的emojiId
    self.ClickSelectWheelIndex = nil    -- 选中的轮盘槽位index

    self.DragLocked = false             -- 交换面板打开时禁止拖拽
end

function XUiDlcRelinkPopupExchangeWheel:OnStart()
    self:InitBtnTab()
    self:InitDynamicTable()

    self.CurSelectIndex = 2
    ---@type XUiGridDlcRelinkExchangeWheelEmoji[]
    self.EmojiGridList = {}
    -- 缓存ImgSelect引用
    self.ImgSelectList = {}

    -- 轮盘最大槽位数
    self.MaxEmojiWheelCount = self._Control:GetActivityEmojiWheelMaxCount()
    -- 读取初始轮盘数据到临时表
    self.TempEmojiWheelIds = {}
    local origin = self._Control:GetEmojiWheelIds()
    for i = 1, self.MaxEmojiWheelCount do
        self.TempEmojiWheelIds[i] = origin[i] or 0
    end

    -- 初始化通用拖拽上下文（Rect 落点检测 + 长按进度条）
    self:InitDragContext()
end

function XUiDlcRelinkPopupExchangeWheel:OnEnable()
    self.BtnTab:SelectIndex(self.CurSelectIndex)
    self:RefreshPanelWheel()
end

function XUiDlcRelinkPopupExchangeWheel:OnDestroy()
    if self.DragContext then
        self.DragContext:Destroy()
        self.DragContext = nil
    end
end

function XUiDlcRelinkPopupExchangeWheel:InitBtnTab()
    local btnTabList = { self.Tab1, self.Tab2 }
    self.BtnTab:Init(btnTabList, handler(self, self.OnBtnTabClick))
end

function XUiDlcRelinkPopupExchangeWheel:OnBtnTabClick(index)
    self.CurSelectIndex = index
    self:SetupDynamicTable()
end

function XUiDlcRelinkPopupExchangeWheel:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelEmojiList)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkExchangeWheelEmoji, self)
    self.DynamicTable:SetDelegate(self)
end

function XUiDlcRelinkPopupExchangeWheel:SetupDynamicTable()
    self.TextEmojiIdList = self._Control:GetEmojiWheelIdsByType(self.CurSelectIndex)
    local isEmpty = XTool.IsTableEmpty(self.TextEmojiIdList)
    self.None.gameObject:SetActiveEx(isEmpty)
    self.DynamicTable:SetDataSource(self.TextEmojiIdList)
    self.DynamicTable:ReloadDataASync()
end

---@param grid XUiGridDlcRelinkExchangeWheelEmoji
function XUiDlcRelinkPopupExchangeWheel:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local emojiId = self.TextEmojiIdList[index]
        grid:Refresh(emojiId)
        -- 标记是否使用中（在轮盘上）
        local used = self:IsUsed(emojiId)
        grid:SetTag(used)
        -- 左侧选中
        local isSelect = self.ClickSelectFrom == DraggingFromType.List and self.ClickSelectEmojiId == emojiId
        grid:SetSelect(isSelect)
        -- 拖拽
        grid:InitGridDraggable()
    end
end

function XUiDlcRelinkPopupExchangeWheel:IsUsed(emojiId)
    if not XTool.IsNumberValid(emojiId) then
        return false
    end
    for _, id in ipairs(self.TempEmojiWheelIds) do
        if id == emojiId then
            return true
        end
    end
    return false
end

function XUiDlcRelinkPopupExchangeWheel:RefreshPanelWheel()
    for index = 1, self.MaxEmojiWheelCount do
        local grid = self.EmojiGridList[index]
        if not grid then
            local parent = self[string.format("GridEmoji0%s", index)]
            if not parent then
                XLog.Error("XUiDlcRelinkPopupExchangeWheel:RefreshPanelWheel error: not find parent for emoji grid, index:" .. index)
                return
            end
            -- 轮盘槽位为落点区域
            self.DragContext:AddDropZone(parent.transform, index)
            self.ImgSelectList[index] = self[string.format("ImgSelect0%s", index)]
            -- 实例化格子
            local go = XUiHelper.Instantiate(self.GridEmoji2, parent)
            grid = XUiGridDlcRelinkExchangeWheelEmoji.New(go, self)
            self.EmojiGridList[index] = grid
        end
        grid:Open()
        local emojiId = self.TempEmojiWheelIds[index] or 0
        grid:Refresh(emojiId)
        grid:SetIsWheelSlot(true)
        grid:SetWheelIndex(index)
        grid:InitGridDraggable()
    end
    self:UpdateWheelSelectState()
end

--region 轮盘状态刷新

-- 刷新轮盘选中状态
function XUiDlcRelinkPopupExchangeWheel:UpdateWheelSelectState()
    for i, grid in ipairs(self.EmojiGridList) do
        if grid then
            local isClickSelected = self.ClickSelectFrom == DraggingFromType.Wheel and self.ClickSelectWheelIndex == i
            grid:SetSelect(isClickSelected)
        end
    end
end

-- 刷新轮盘选择状态
function XUiDlcRelinkPopupExchangeWheel:UpdateWheelSelectableState(emojiId)
    local isValid = XTool.IsNumberValid(emojiId)
    for i, grid in ipairs(self.EmojiGridList) do
        if grid then
            local isCanSelect = isValid and grid:GetEmojiId() == emojiId
            local imgSelect = self.ImgSelectList[i]
            if imgSelect then
                imgSelect.gameObject:SetActiveEx(isCanSelect)
            end
        end
    end
end

-- 刷新轮盘悬停状态
function XUiDlcRelinkPopupExchangeWheel:UpdateWheelHoverState(hoverIndex)
    hoverIndex = hoverIndex or 0
    for i, grid in ipairs(self.EmojiGridList) do
        if grid then
            local imgSelect = self.ImgSelectList[i]
            if imgSelect then
                imgSelect.gameObject:SetActiveEx(hoverIndex == i)
            end
        end
    end
end

--endregion

--region 拖拽逻辑
-- 创建拖拽上下文（Rect 落点检测 + 长按进度条）
function XUiDlcRelinkPopupExchangeWheel:InitDragContext()
    local progressPath = self._Control:GetClientConfig("LongPressProgressBarPath")
    local progressGo = self.PanelInfo.transform:LoadPrefabEx(progressPath)
    local progressShowTime = tonumber(self._Control:GetClientConfig("LongPressProgressBarShowTime"))

    ---@type XUiCommonDragContext
    self.DragContext = XUiCommonDragContext.New(self, self.PanelInfo, {
        HitTest = XEnumConst.CommonDrag.HitTest.Rect,
        ProgressUi = progressGo,
        ProgressOrder = self:GetExchangeBaseOrder() + 3,
        ProgressShowTime = progressShowTime,
    })
    self.DragContext:SetOnHoverChange(handler(self, self.OnDragHoverChange))
    self.DragContext:SetOnDrop(handler(self, self.OnDragDrop))

    -- 删除区落点
    if self.PanelDelete then
        self.DragContext:AddDropZone(self.PanelDelete.transform, REMOVE_FROM_INDEX)
    end
end

-- 复用克隆格子，返回 (cloneTransform, cloneObj) 供 Context 跟手
---@param payload table { EmojiId, IsWheelSlot, WheelIndex }
function XUiDlcRelinkPopupExchangeWheel:CreateDragClone(payload)
    local emojiId = payload and payload.EmojiId or 0
    if not self.DragCloneGrid then
        local cloneGo = XUiHelper.Instantiate(self.GridEmoji, self.PanelInfo)
        ---@type XUiGridDlcRelinkExchangeWheelEmoji
        self.DragCloneGrid = XUiGridDlcRelinkExchangeWheelEmoji.New(cloneGo, self)
    end
    self.DragCloneGrid:Open()
    self.DragCloneGrid:Refresh(emojiId)
    self.DragCloneGrid:SetupAsDragClone(self:GetExchangeBaseOrder() + 5)
    return self.DragCloneGrid.Transform, self.DragCloneGrid
end

-- 命中落点变化：高亮悬停槽位；源自轮盘拖到删除区时显示删除提示
---@param payload table
---@param zoneId any 槽位 index / REMOVE_FROM_INDEX / nil
function XUiDlcRelinkPopupExchangeWheel:OnDragHoverChange(payload, zoneId)
    self:UpdateWheelHoverState(zoneId)
    local fromWheel = payload and payload.IsWheelSlot or false
    local showDelete = zoneId == REMOVE_FROM_INDEX and fromWheel
    self.PanelDelete.gameObject:SetActiveEx(showDelete)
end

-- 抬手放下：落删除区且源自轮盘→卸下；落槽位→装载/交换；落空→放弃
---@param payload table
---@param zoneId any
function XUiDlcRelinkPopupExchangeWheel:OnDragDrop(payload, zoneId)
    self:UpdateWheelHoverState()
    self.PanelDelete.gameObject:SetActiveEx(false)

    if not XTool.IsNumberValid(zoneId) then
        return
    end

    local emojiId = payload and payload.EmojiId or 0
    local fromWheel = payload and payload.IsWheelSlot or false
    local fromIndex = payload and payload.WheelIndex or nil

    if zoneId == REMOVE_FROM_INDEX then
        if fromWheel and fromIndex then
            self.TempEmojiWheelIds[fromIndex] = 0
            self:RefreshPanelWheel()
            self.DynamicTable:ReloadDataSync()
        end
    else
        self:ApplyEmojiToWheel(zoneId, emojiId, fromWheel and fromIndex or nil)
        self.DynamicTable:ReloadDataSync()
    end
end

--endregion

--region 轮盘数据应用

function XUiDlcRelinkPopupExchangeWheel:ApplyEmojiToWheel(targetIndex, emojiId, originIndex)
    if not XTool.IsNumberValid(emojiId) then
        return
    end
    if originIndex == targetIndex then
        return
    end
    -- 已存在该emoji则记录
    local existedIndex
    for i, id in ipairs(self.TempEmojiWheelIds) do
        if id == emojiId then
            existedIndex = i
            break
        end
    end
    if originIndex then
        -- 轮盘内部拖拽：交换或移动
        local prev = self.TempEmojiWheelIds[targetIndex]
        self.TempEmojiWheelIds[targetIndex] = emojiId
        self.TempEmojiWheelIds[originIndex] = prev or 0
    else
        -- 列表拖入：交换或移动
        if existedIndex and existedIndex ~= targetIndex then
            local prev = self.TempEmojiWheelIds[targetIndex]
            self.TempEmojiWheelIds[targetIndex] = emojiId
            self.TempEmojiWheelIds[existedIndex] = prev or 0
        else
            self.TempEmojiWheelIds[targetIndex] = emojiId
        end
    end
    self:RefreshPanelWheel()
end

--endregion

--region 点击操作

---@param grid XUiGridDlcRelinkExchangeWheelEmoji
function XUiDlcRelinkPopupExchangeWheel:OnClickListEmoji(grid)
    local emojiId = grid and grid:GetEmojiId() or 0
    if not XTool.IsNumberValid(emojiId) then
        return
    end

    -- 情况1：右侧槽位已有选择，点击列表项则替换并退出状态
    if self.ClickSelectFrom == DraggingFromType.Wheel and self.ClickSelectWheelIndex then
        self:ApplyEmojiToWheel(self.ClickSelectWheelIndex, emojiId, nil)
        self:ExitSelectionMode()
        return
    end

    -- 情况2/3：右侧槽位无选择。点击列表项, 则进入“从列表选择”模式；
    -- 若已经在列表选择模式, 再次点击同一项则取消选择
    if self.ClickSelectFrom == DraggingFromType.List and self.ClickSelectEmojiId == emojiId then
        self:ExitSelectionMode()
        return
    end

    -- 进入从列表选择模式
    self.ClickSelectFrom = DraggingFromType.List
    self.ClickSelectEmojiId = emojiId
    self.ClickSelectWheelIndex = nil

    self.DynamicTable:ReloadDataSync()
    self:UpdateWheelSelectableState(emojiId)
    self:OpenExchangePanel()
end

---@param grid XUiGridDlcRelinkExchangeWheelEmoji
function XUiDlcRelinkPopupExchangeWheel:OnClickWheelEmoji(grid)
    local targetIndex = grid and grid:GetWheelIndex() or nil
    if not targetIndex then
        return
    end

    local curWheelEmojiId = grid and grid:GetEmojiId() or 0

    -- 情况1：左侧已有选择，点击槽位则装载并退出状态
    if self.ClickSelectFrom == DraggingFromType.List and XTool.IsNumberValid(self.ClickSelectEmojiId) then
        self:ApplyEmojiToWheel(targetIndex, self.ClickSelectEmojiId, nil)
        self:ExitSelectionMode()
        return
    end

    -- 情况2/3：左侧无选择。若点击的是有内容的槽位，则进入“从轮盘选择”模式；
    -- 若已经在从轮盘选择模式，则点击任意其他槽位进行换位/装载，同一槽位则取消。
    if self.ClickSelectFrom == DraggingFromType.Wheel and self.ClickSelectWheelIndex then
        local originIndex = self.ClickSelectWheelIndex
        if originIndex == targetIndex then
            -- 再次点击同一槽位，取消选择
            self:ExitSelectionMode()
            return
        end
        local pickedEmojiId = self.TempEmojiWheelIds[originIndex] or 0
        if XTool.IsNumberValid(pickedEmojiId) then
            self:ApplyEmojiToWheel(targetIndex, pickedEmojiId, originIndex)
        end
        self:ExitSelectionMode()
        return
    end

    -- 情况4：左侧无选择，当前槽位无内容，点击无效
    if not XTool.IsNumberValid(curWheelEmojiId) then
        return
    end

    -- 进入从轮盘选择模式
    self.ClickSelectFrom = DraggingFromType.Wheel
    self.ClickSelectEmojiId = curWheelEmojiId
    self.ClickSelectWheelIndex = targetIndex

    self:UpdateWheelSelectState()
    self:UpdateWheelSelectableState(curWheelEmojiId)
    self:OpenExchangePanel()
end

---@param grid XUiGridDlcRelinkExchangeWheelEmoji
function XUiDlcRelinkPopupExchangeWheel:OnClickDeleteWheelEmoji(grid)
    local targetIndex = grid and grid:GetWheelIndex() or nil
    if not targetIndex then
        return
    end

    self.TempEmojiWheelIds[targetIndex] = 0
    self:RefreshPanelWheel()
    self:ExitSelectionMode()
end

-- 退出选择模式 & 刷新相关显示
function XUiDlcRelinkPopupExchangeWheel:ExitSelectionMode()
    self:ClearClickSelectState()
    if self.DynamicTable then
        self.DynamicTable:ReloadDataSync()
    end
    self:UpdateWheelSelectState()
    self:UpdateWheelSelectableState(nil)
    self:CloseExchangePanel()
end

function XUiDlcRelinkPopupExchangeWheel:ClearClickSelectState()
    self.ClickSelectFrom = nil
    self.ClickSelectEmojiId = nil
    self.ClickSelectWheelIndex = nil
end

--endregion

--region 层级调整

-- 获取遮罩的基础order
function XUiDlcRelinkPopupExchangeWheel:GetExchangeBaseOrder()
    return self.ExchangeCanvas and self.ExchangeCanvas.sortingOrder or 0
end

-- 打开交换面板并锁定拖拽
function XUiDlcRelinkPopupExchangeWheel:OpenExchangePanel()
    self.PanelExchange.gameObject:SetActiveEx(true)
    self.DragLocked = true
end

-- 关闭交换面板并解锁拖拽
function XUiDlcRelinkPopupExchangeWheel:CloseExchangePanel()
    self.PanelExchange.gameObject:SetActiveEx(false)
    self.DragLocked = false
end

--endregion

function XUiDlcRelinkPopupExchangeWheel:RegisterUiEvents()
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnSave:AddEventListener(handler(self, self.OnBtnSaveClick))
    self.BtnClose2:AddEventListener(handler(self, self.OnBtnClose2Click))
end

function XUiDlcRelinkPopupExchangeWheel:OnBtnCloseClick()
    self:Close()
end

function XUiDlcRelinkPopupExchangeWheel:OnBtnSaveClick()
    self._Control:RequestSetEmojiWheel(self.TempEmojiWheelIds, function()
        self:Close()
    end)
end

function XUiDlcRelinkPopupExchangeWheel:OnBtnClose2Click()
    self:ExitSelectionMode()
end

return XUiDlcRelinkPopupExchangeWheel
