--region 声明

local XUiGridPredictionNameplate = require("XUi/XUiPlayerPersonalizedSettings/XUiGridPredictionNameplate")

---@class XRaceNameplatePreviewItem
---@field GameObject UnityEngine.GameObject 缓存的预览节点
---@field Layout UnityEngine.UI.LayoutElement 预览节点的布局占位
---@field NormalGrid XUiComponent.XUiButton 普通样式铭牌
---@field ChampionGrid XUiComponent.XUiButton 冠军样式铭牌
---@field TitleId number|nil 当前显示的铭牌Id
---@field IconPath string|nil 上次加载的图片路径
---@field IsChampion boolean|nil 上次使用的样式

-- ======== AUTO FIELDS BEGIN ========
---@class XUiPanelHeadPredictionNameplate : XUiNode
---@field HeadNameplateEmpty UnityEngine.CanvasGroup
---@field NameplateScrollView XDynamicTableNormal
---@field GridPredictionNameplate DynamicGrid
---@field GridNameplate UnityEngine.RectTransform
---@field GridNameplate_Champion UnityEngine.RectTransform
---@field PanelNameplate UnityEngine.UI.LayoutElement
---@field PanelRaceTime UnityEngine.RectTransform
---@field TxtEndTime UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
---@field private _NameplateScrollView XDynamicTableNormal 铭牌动态列表
---@field private _SelectedTitleId number|nil 当前选中的逻辑TitleId，非配置行Id
---@field private _PendingTitleId number|nil 等待首次数据到达后定位的TitleId
---@field private _InitialTitleGridIds table<number,boolean> 本实例已完成首次绑定处理的逻辑铭牌Id
---@field private _TitleGridActivityId number|nil 首次绑定记录所属活动
---@field private _TitleGridPlayerId number|nil 首次绑定记录所属玩家
---@field private _EnableVersion number 打开批次，用于忽略离开页签后的异步回调
---@field private _PredictionDetailUi table 共用详情区的控件引用
---@field private _PredictionDetailStates table<UnityEngine.GameObject,boolean>|nil 切入Race前的详情节点显隐
---@field private _PredictionDetailHiddenNodes any[] 竞猜详情需要隐藏的辅助节点，可能未绑定
---@field private _PredictionPreviewItems XRaceNameplatePreviewItem[] 按显示顺序复用的预览节点
---@field private _PredictionPreviewSiblingIndex number 竞猜预览在普通铭牌父布局中的起始位置
---@field private _PredictionStatusNodes table<string,any[]> 按状态分组的禁用提示，可能未绑定
---@field private _PredictionEquipTextEnabled boolean|nil 切入竞猜前数量文本的启用状态
---@field private _DetailRoot UnityEngine.Transform 共用铭牌详情容器
---@field private _PreviewAnchor UnityEngine.Transform 普通铭牌预览锚点，用于确定竞猜预览的父节点与位置
local XUiPanelHeadPredictionNameplate = XClass(XUiNode, "XUiPanelHeadPredictionNameplate")

local PredictionCountFormat = "%d/%d"
local PredictionChampionLevel = 2
local PredictionStatus = { Permanent = "Permanent", Full = "Full", Using = "Using", Unowned = "Unowned" }
--穿戴、卸下按钮各有一组禁用提示，预制体上按按钮加前缀区分命名。
local PredictionStatusFields = {
    [PredictionStatus.Permanent] = { "EquipSureChangzhu", "EquipCancelChangzhu" },
    [PredictionStatus.Full] = { "EquipSureZanwucaowei", "EquipCancelZanwucaowei" },
    [PredictionStatus.Using] = { "EquipSureShiyongzhong", "EquipCancelShiyongzhong" },
    [PredictionStatus.Unowned] = { "EquipSureWeihuode", "EquipCancelWeihuode" },
}
local NameplateOutTimeTextKey = "NameplateOutTime"

--endregion 声明

--region 生命周期

function XUiPanelHeadPredictionNameplate:InitUi()
    self.GridPredictionNameplate.gameObject:SetActiveEx(false)
    self.GridNameplate.gameObject:SetActiveEx(false)
    self.GridNameplate_Champion.gameObject:SetActiveEx(false)
end

---@param detailRoot UnityEngine.Transform 共用铭牌详情容器
---@param previewAnchor UnityEngine.Transform 普通铭牌预览锚点
function XUiPanelHeadPredictionNameplate:OnStart(detailRoot, previewAnchor)
    self._EnableVersion = 0
    self._InitialTitleGridIds = {}
    self._DetailRoot = detailRoot
    self._PreviewAnchor = previewAnchor
    self:InitUi()
    self:InitDetailUi()
    self:InitPreview()
    self:InitDynamicTable()
end

function XUiPanelHeadPredictionNameplate:OnEnable()
    self._EnableVersion = self._EnableVersion + 1
    XMVCA.XRace:AddEventListener(XMVCA.XRace.EventIds.EVENT_RACE_DATA_CHANGED, self.Refresh, self)
    self:_EnterDetailMode()
    self.Parent:SetPredictionNameplateMode(true)
    self:Refresh()
end

function XUiPanelHeadPredictionNameplate:OnDisable()
    self._EnableVersion = self._EnableVersion + 1
    XMVCA.XRace:RemoveEventListener(XMVCA.XRace.EventIds.EVENT_RACE_DATA_CHANGED, self.Refresh, self)
    self.HeadNameplateEmpty.gameObject:SetActiveEx(false)
    --限时显示挂在本面板的兄弟位置，不随本面板隐藏，离开页签时显式关闭。
    self.PanelRaceTime.gameObject:SetActiveEx(false)
    self:_HidePreview()
    self:_LeaveDetailMode()
    self.Parent:SetPredictionNameplateMode(false)
end

--endregion 生命周期

--region 列表与选中

function XUiPanelHeadPredictionNameplate:InitDynamicTable()
    self._NameplateScrollView = XUiHelper.DynamicTableNormal(self, self.NameplateScrollView, XUiGridPredictionNameplate)
end

function XUiPanelHeadPredictionNameplate:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local config = self._NameplateScrollView:GetData(index)
        self:_HandleInitialTitleGrid(config)
        grid:Refresh(config)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        local config = self._NameplateScrollView:GetData(index)
        if config then
            self:OnTitleClicked(config.TitleId)
        end
    end
end

---程序预选只定位，真实点击才记录该项已读。
---@param titleId number 逻辑铭牌Id
function XUiPanelHeadPredictionNameplate:OnTitleClicked(titleId)
    if not XMVCA.XRace:GetOwnedTitleConfig(titleId) then
        return
    end
    self:_MarkTitleRead(titleId)
    self:SelectTitle(titleId)
end

---@param titleId number 逻辑铭牌Id
function XUiPanelHeadPredictionNameplate:_MarkTitleRead(titleId)
    if XMVCA.XRace:MarkTitleRead(titleId) then
        self.Parent:ShowPredictionNameplateRedPoint()
    end
end

---记录逻辑项而非复用格子，翻页、重载或升级不会再次自动清除。
---@param config XTableRaceTitle|nil 当前格子数据
function XUiPanelHeadPredictionNameplate:_HandleInitialTitleGrid(config)
    if not config or not XMVCA.XRace:HasTitleData() or self._InitialTitleGridIds[config.TitleId] then
        return
    end
    self._InitialTitleGridIds[config.TitleId] = true
    if XMVCA.XRace:IsTitleWorn(config.TitleId) then
        self:_MarkTitleRead(config.TitleId)
    end
end

---@param titleId number 逻辑铭牌Id
---@return boolean
function XUiPanelHeadPredictionNameplate:IsTitleUnread(titleId)
    return XMVCA.XRace:CheckTitleRedPoint(titleId)
end

function XUiPanelHeadPredictionNameplate:GetSelectedTitleId()
    return self._SelectedTitleId
end

function XUiPanelHeadPredictionNameplate:SelectTitle(titleId)
    self._PendingTitleId = titleId
    self:Refresh()
end

function XUiPanelHeadPredictionNameplate:Refresh()
    if not self:IsNodeShow() then
        return
    end
    local agency = XMVCA.XRace
    local activityId = agency:GetTitleActivityId()
    local playerId = XPlayer.Id
    if self._TitleGridActivityId ~= activityId or self._TitleGridPlayerId ~= playerId then
        if self._TitleGridPlayerId ~= nil then
            self._SelectedTitleId = nil
            self._PendingTitleId = nil
        end
        self._TitleGridActivityId = activityId
        self._TitleGridPlayerId = playerId
        self._InitialTitleGridIds = {}
    end
    local hasData = agency:HasTitleData()
    local configs = agency:GetOwnedTitleConfigs()
    local selected
    local selectedId = self._PendingTitleId or self._SelectedTitleId
    for _, config in ipairs(configs) do
        if config.TitleId == selectedId then
            selected = config
            break
        end
    end
    selected = selected or configs[1]
    if hasData then
        self._PendingTitleId = nil
    end
    self._SelectedTitleId = selected and selected.TitleId or nil
    self._NameplateScrollView:SetDataSource(configs)
    self._NameplateScrollView:ReloadDataSync()
    --未知数据/请求失败不能当作“没有铭牌”，只有已取得全量数据才能显示空提示。
    self.HeadNameplateEmpty.gameObject:SetActiveEx(hasData and #configs == 0)
    self:RefreshDetail(selected, hasData)
    self:RefreshPreview(configs)
    self:_RefreshRaceTime()
end

--endregion 列表与选中

--region 限时显示

---刷新铭牌限时显示。
---铭牌没有独立的过期时间，只受功能开关和活动时间约束，剩余时间取当前活动的结束时间。
function XUiPanelHeadPredictionNameplate:_RefreshRaceTime()
    self.PanelRaceTime.gameObject:SetActiveEx(true)
    local timeId = XMVCA.XRace:GetActivityTimeId()
    local leftTime = XTool.IsNumberValid(timeId)
        and XFunctionManager.GetEndTimeByTimeId(timeId) - XTime.GetServerNowTimestamp() or 0
    --活动已结束或时间Id异常时统一显示过期，不走时间格式化，避免显示出“0分钟”。
    if leftTime <= 0 then
        self.TxtEndTime.text = XUiHelper.GetText(NameplateOutTimeTextKey)
        return
    end
    self.TxtEndTime.text = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.HEADPORTRAIT)
end

--endregion 限时显示

--region 穿戴操作

function XUiPanelHeadPredictionNameplate:OnBtnEquipSureClick()
    self:WearSelectedTitle(true)
end

function XUiPanelHeadPredictionNameplate:OnBtnEquipCancelClick()
    self:WearSelectedTitle(false)
end

---@param isWear boolean true装备当前项，false仅卸下当前项
function XUiPanelHeadPredictionNameplate:WearSelectedTitle(isWear)
    if not self:IsNodeShow() or not self.Parent:IsPredictionNameplateMode()
        or not self._SelectedTitleId or not XMVCA.XRace:CanWearTitle() then
        return
    end
    local agency = XMVCA.XRace
    local config = agency:GetOwnedTitleConfig(self._SelectedTitleId)
    if not config or config.Type ~= agency.Enum.TitleType.Wear then
        return
    end
    local titleId = self._SelectedTitleId
    local version = self._EnableVersion
    agency:RequestWearTitle(titleId, isWear, function(success)
        if not self:IsValid() or not self:IsNodeShow() or self._EnableVersion ~= version then
            return
        end
        if success then
            XUiManager.TipText(isWear and "HeadFrameUsecomplete" or "HeadFrameNonUsecomplete")
        end
    end)
end

--endregion 穿戴操作

--region 共用详情显示

function XUiPanelHeadPredictionNameplate:InitDetailUi()
    self._PredictionDetailUi = XTool.InitUiObjectByUi({}, self._DetailRoot)
    local ui = self._PredictionDetailUi
    --预制体外层BtnHeadSure、BtnHeadCancel负责详情开关；PanelEquipNum内的才是竞猜穿戴与卸下。
    self._PredictionStatusNodes = {}
    for status, fields in pairs(PredictionStatusFields) do
        local nodes = {}
        for _, field in ipairs(fields) do
            nodes[#nodes + 1] = ui[field]
        end
        self._PredictionStatusNodes[status] = nodes
    end
    ui.BtnEquipSure:AddEventListener(handler(self, self.OnBtnEquipSureClick))
    ui.BtnEquipCancel:AddEventListener(handler(self, self.OnBtnEquipCancelClick))
    ui.PanelEquipNum.gameObject:SetActiveEx(false)
    self._PredictionDetailHiddenNodes = {}
    --PanelText、PanelText2隐藏后其下的条件面板一并隐藏，不必单独引用。
    for _, field in ipairs({ "BtnHeadSure", "BtnHeadCancel", "PanelTime", "PanelText", "PanelText2", "PanelTxt2", "PanelLevel", "IconLevel",
        "TxtCondition", "TxtCondition2", "TxtConditionLock", "BtnIsUsing", "BtnIsNotHave" }) do
        self._PredictionDetailHiddenNodes[#self._PredictionDetailHiddenNodes + 1] = ui[field]
    end
end

---@param node any 可能未绑定的节点或组件
---@param active boolean 目标显隐
function XUiPanelHeadPredictionNameplate:_SetDetailNodeActive(node, active)
    if XTool.UObjIsNil(node) then
        return
    end
    node = node.transform
    if not active then
        local ui = self._PredictionDetailUi
        for _, content in ipairs({ ui.TxtHeadName.transform, ui.TxtDecs.transform, ui.PanelEquipNum.transform }) do
            if content ~= node and content:IsChildOf(node) then
                for index = 0, node.childCount - 1 do
                    self:_SetDetailNodeActive(node:GetChild(index), false)
                end
                return
            end
        end
        if node == ui.TxtHeadName.transform or node == ui.TxtDecs.transform then
            return
        end
    end
    local gameObject = node.gameObject
    if self._PredictionDetailStates[gameObject] == nil then
        self._PredictionDetailStates[gameObject] = gameObject.activeSelf
    end
    gameObject:SetActiveEx(active)
end

function XUiPanelHeadPredictionNameplate:_EnterDetailMode()
    local ui = self._PredictionDetailUi
    if not self._PredictionDetailStates then
        self._PredictionDetailStates = {}
        for _, node in ipairs(self._PredictionDetailHiddenNodes) do
            self:_SetDetailNodeActive(node, false)
        end
        --普通页签可能隐藏过标题、描述或其父节点，竞猜模式明确恢复可见链路。
        for _, node in ipairs({ ui.TxtHeadName.transform, ui.TxtDecs.transform, ui.PanelEquipNum.transform }) do
            while not XTool.UObjIsNil(node) and node ~= self._DetailRoot.transform do
                self:_SetDetailNodeActive(node, true)
                node = node.parent
            end
        end
        self._PredictionEquipTextEnabled = ui.Tex.enabled
        ui.Tex.enabled = false
    end
end

function XUiPanelHeadPredictionNameplate:_LeaveDetailMode()
    local ui = self._PredictionDetailUi
    if self._PredictionDetailStates then
        for gameObject, active in pairs(self._PredictionDetailStates) do
            gameObject:SetActiveEx(active)
        end
        self._PredictionDetailStates = nil
    end
    if self._PredictionEquipTextEnabled ~= nil then
        ui.Tex.enabled = self._PredictionEquipTextEnabled
        self._PredictionEquipTextEnabled = nil
    end
    ui.PanelEquipNum.gameObject:SetActiveEx(false)
    self._DetailRoot.gameObject:SetActiveEx(false)
end

---@param config XTableRaceTitle|nil 当前选中的有效铭牌配置
---@param hasData boolean 是否已取得当前活动的铭牌数据
function XUiPanelHeadPredictionNameplate:RefreshDetail(config, hasData)
    if not self:IsNodeShow() or not self.Parent:IsPredictionNameplateMode() then
        return
    end
    self._DetailRoot.gameObject:SetActiveEx(config ~= nil)
    self.Parent:RefreshPredictionNoSelectInfo(not config and hasData)
    if not config then
        return
    end
    local agency = XMVCA.XRace
    local ui = self._PredictionDetailUi
    ui.TxtHeadName.text = config.Name or ""
    ui.TxtDecs.text = agency:GetTitleDescription(config)
    ui.TxtDecs.transform.anchoredPosition = Vector2.zero
    self:_RefreshWearUi(config.TitleId)
end

---数量、按钮和点击校验共用Agency提供的穿戴状态。

---@param titleId number 铭牌Id
function XUiPanelHeadPredictionNameplate:_RefreshWearUi(titleId)
    local agency = XMVCA.XRace
    local state = agency:GetTitleWearState(titleId)
    local ui = self._PredictionDetailUi
    local showUnload = state.IsManual and state.IsWorn
    local disabled = not state.IsManual or (not state.IsWorn and (state.IsFull or state.Limit == nil))
    ui.BtnEquipSure.gameObject:SetActiveEx(not showUnload)
    ui.BtnEquipCancel.gameObject:SetActiveEx(showUnload)
    ui.BtnEquipSure:SetButtonState(disabled and CS.UiButtonState.Disable or CS.UiButtonState.Normal)
    ui.BtnEquipCancel:SetButtonState(CS.UiButtonState.Normal)
    local canOperate = state.IsManual and not disabled and agency:CanWearTitle()
    ui.BtnEquipSure.interactable = not showUnload and canOperate
    ui.BtnEquipCancel.interactable = showUnload and canOperate
    self:_SetDetailNodeActive(ui.Tex, state.IsManual)
    self:_SetDetailNodeActive(ui.TexNum, state.IsManual)
    ui.Tex.enabled = state.IsManual
    ui.TexNum.text = state.Limit and string.format(PredictionCountFormat, state.Count, state.Limit) or ""
    --已穿戴使用Normal的卸下按钮，不激活Disable中的使用中提示。
    local status = state.IsPermanent and PredictionStatus.Permanent
        or (state.IsManual and not state.IsWorn and state.IsFull and PredictionStatus.Full)
    for name, nodes in pairs(self._PredictionStatusNodes) do
        for _, node in ipairs(nodes) do
            self:_SetDetailNodeActive(node, name == status)
        end
    end
end

--endregion 共用详情显示

--region 穿戴预览

function XUiPanelHeadPredictionNameplate:InitPreview()
    if self._PredictionPreviewItems then
        return
    end
    --预览整体克隆PanelNameplate，克隆体内自带普通与冠军两种样式，按需启用其一。
    self._PredictionPreviewItems = {}
    self._PredictionPreviewSiblingIndex = self._PreviewAnchor.transform:GetSiblingIndex()
end

---列表与穿戴预览共用冠军样式规则。

---@param config XTableRaceTitle
---@return boolean
function XUiPanelHeadPredictionNameplate:IsChampionNameplate(config)
    return config.Type == XMVCA.XRace.Enum.TitleType.SupportTeam and config.Level == PredictionChampionLevel
end

---@param index number 预览缓存序号，从1开始
---@return XRaceNameplatePreviewItem
function XUiPanelHeadPredictionNameplate:_GetOrCreatePreview(index)
    local items = self._PredictionPreviewItems
    local item = items[index]
    if item then
        return item
    end
    --克隆LayoutElement组件本身，返回值即克隆体上的同类组件，省去再取组件。
    local layout = CS.UnityEngine.Object.Instantiate(self.PanelNameplate, self._PreviewAnchor.transform.parent)
    layout.gameObject:SetActiveEx(false)
    local ui = XTool.InitUiObjectByUi({}, layout.transform)
    item = {
        GameObject = layout.gameObject,
        Layout = layout,
        NormalGrid = ui.GridNameplate,
        ChampionGrid = ui.GridNameplate_Champion,
    }
    items[index] = item
    return item
end

---@param item XRaceNameplatePreviewItem 复用的预览节点
---@param isChampion boolean 是否使用冠军样式
---@param icon string 铭牌图片路径
function XUiPanelHeadPredictionNameplate:_ApplyPreviewItem(item, isChampion, icon)
    item.NormalGrid.gameObject:SetActiveEx(not isChampion)
    item.ChampionGrid.gameObject:SetActiveEx(isChampion)
    --两种样式宽度不同，按对应原始模板尺寸提供布局占位。
    local template = isChampion and self.GridNameplate_Champion or self.GridNameplate
    item.Layout.preferredWidth = template.transform.rect.width
    if item.IconPath ~= icon or item.IsChampion ~= isChampion then
        local grid = isChampion and item.ChampionGrid or item.NormalGrid
        grid:SetRawImage(icon)
        item.IconPath = icon
        item.IsChampion = isChampion
    end
end

function XUiPanelHeadPredictionNameplate:_HidePreview()
    for _, item in ipairs(self._PredictionPreviewItems or {}) do
        item.GameObject:SetActiveEx(false)
        item.TitleId = nil
    end
end

---仅预览服务器确认的穿戴组合，沿用已排序的列表配置。

---@param configs XTableRaceTitle[]
function XUiPanelHeadPredictionNameplate:RefreshPreview(configs)
    if not self:IsNodeShow() or not self._PredictionPreviewItems then
        self:_HidePreview()
        return
    end
    local agency = XMVCA.XRace
    local count = 0
    for _, config in ipairs(configs) do
        if agency:IsTitleWorn(config.TitleId) and not string.IsNilOrEmpty(config.Icon) then
            local item = self:_GetOrCreatePreview(count + 1)
            self:_ApplyPreviewItem(item, self:IsChampionNameplate(config), config.Icon)
            item.TitleId = config.TitleId
            item.GameObject.transform:SetSiblingIndex(self._PredictionPreviewSiblingIndex + count)
            item.GameObject:SetActiveEx(true)
            count = count + 1
        end
    end
    for index = count + 1, #self._PredictionPreviewItems do
        local item = self._PredictionPreviewItems[index]
        item.GameObject:SetActiveEx(false)
        item.TitleId = nil
    end
end

--endregion 穿戴预览

return XUiPanelHeadPredictionNameplate
