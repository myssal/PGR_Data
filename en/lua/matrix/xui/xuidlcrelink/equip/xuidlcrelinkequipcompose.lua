local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiButtonLongClick = require("XUi/XUiCommon/XUiButtonLongClick")
local XUiPanelDlcRelinkEquipChooseAttribute = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipChooseAttribute")
local XUiGridDlcRelinkComposeItem = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkComposeItem")
local XUiGridDlcRelinkEquipSlot = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipSlot")
---@class XUiDlcRelinkEquipCompose : XLuaUi
---@field private _Control XDlcRelinkControl
---@field InputSelect UnityEngine.UI.InputField
local XUiDlcRelinkEquipCompose = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkEquipCompose")

local BubbleOptions = { Corner = XUiDlcRelinkBubbleTip.Corner.TopRight }
local Interval = 100
local SpeedBaseNumber = 150

function XUiDlcRelinkEquipCompose:OnAwake()
    self:RegisterUiEvents()

    self.PanelListType.gameObject:SetActiveEx(false)
    self.PanelItem.gameObject:SetActiveEx(false)
    self.GridCostItem.gameObject:SetActiveEx(false)

    ---@type UiObject[] 分组标题节点池
    self.ListTypeNodes = {}
    ---@type { Node:UiObject, Template:table, Grids:XUiGridDlcRelinkComposeItem[] }[] 分组容器节点池（每组一个 PanelItem，内含6个 GridEquipment）
    self.ItemGroupNodes = {}
    ---@type UiObject[]
    self.CostItemGrids = {}

    local itemIds = { XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin }
    self.AssetPanel = XUiHelper.NewPanelActivityAssetSafe(itemIds, self.PanelSpecialTool, self, nil, function(_, index)
        local itemId = itemIds[index]
        XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", itemId)
    end)
end

function XUiDlcRelinkEquipCompose:OnStart(fromCharacter)
    -- 从角色养成进入时显示分解入口，其他入口默认隐藏
    self.BtnDecompose.gameObject:SetActiveEx(fromCharacter == true)
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    -- 首次进入默认选择最低品质的随机项
    self.ComposeId = 0
    self.CurEquipType = XEnumConst.DlcRelink.EquipType.None -- 当前选中部位（0=随机）
    self.CurComposeCount = 1

    self:SetInputSelectData()
    self.InputSelect.onValueChanged:AddListener((handler(self, self.OnInputSelectValueChanged)))
    self.InputSelect.onEndEdit:AddListener((handler(self, self.OnInputSelectEndEdit)))

    self.WgtBtnAddSelect = self.BtnAddSelect.gameObject:GetComponent("XUiPointer")
    self.WgtBtnMinusSelect = self.BtnMinusSelect.gameObject:GetComponent("XUiPointer")
    XUiButtonLongClick.New(self.WgtBtnAddSelect, Interval, self, nil, self.BtnAddSelectLongClickCallback, nil, true)
    XUiButtonLongClick.New(self.WgtBtnMinusSelect, Interval, self, nil, self.BtnMinusSelectLongClickCallback, nil, true)

    ---@type XUiPanelDlcRelinkEquipChooseAttribute
    self.ChooseAttributeNode = XUiPanelDlcRelinkEquipChooseAttribute.New(self.PanelChooseAttribute, self)
    self.ChooseAttributeNode:Open()
end

function XUiDlcRelinkEquipCompose:OnEnable()
    self:RefreshComposeList()
    self:OnChooseAttrChange()
end

--region 全品质合成目标列表（每组为随机+所有部位）
-- 无有效选中时回到最低品质的随机格，并清空旧目标的定向词条
function XUiDlcRelinkEquipCompose:EnsureDefaultSelect()
    if self:GetCurSelectItemData() then
        return
    end
    local lastGroup = self.ComposeGroups and self.ComposeGroups[#self.ComposeGroups]
    local firstItem = lastGroup and lastGroup.Items[1]
    self.ComposeId = firstItem and firstItem.ComposeId or 0
    self.CurEquipType = firstItem and firstItem.EquipType or XEnumConst.DlcRelink.EquipType.None
    if self.ChooseAttributeNode then
        self.ChooseAttributeNode:ClearAttr()
    end
end

function XUiDlcRelinkEquipCompose:RefreshComposeList()
    self.ComposeGroups = self._Control:GetComposeTargetGroups()
    self:EnsureDefaultSelect()
    if self.ChooseAttributeNode then
        local factorId = self:GetSelectedAttrId()
        if XTool.IsNumberValid(factorId) and (not XTool.IsNumberValid(self.CurEquipType)
            or not self._Control:GetEquipIdByQualityTypeFactor(self.ComposeId, self.CurEquipType, factorId)) then
            self.ChooseAttributeNode:ClearAttr()
        end
        self.ChooseAttributeNode:CheckFuncUnlock()
        self.ChooseAttributeNode:UpdateAttribute()
    end

    self.CurSelectGrid = nil
    local typeIndex = 0
    for _, group in ipairs(self.ComposeGroups) do
        typeIndex = typeIndex + 1
        -- 分组标题
        local listType = self:EnsureListType(typeIndex)
        local txtType = listType and listType:GetObject("TxtType")
        if txtType then
            txtType.text = group.QualityTitle
        end
        -- 分组容器
        local itemGroup = self:EnsureItemGroup(typeIndex)
        self:RefreshGroupItems(itemGroup, group.Items)
    end

    -- 隐藏多余的分组标题/容器
    for i = typeIndex + 1, #self.ListTypeNodes do
        self.ListTypeNodes[i].gameObject:SetActiveEx(false)
    end
    for i = typeIndex + 1, #self.ItemGroupNodes do
        self.ItemGroupNodes[i].Node.gameObject:SetActiveEx(false)
    end
end

---@return UiObject 分组标题节点
function XUiDlcRelinkEquipCompose:EnsureListType(index)
    local listType = self.ListTypeNodes[index]
    if not listType then
        listType = XUiHelper.Instantiate(self.PanelListType, self.Content)
        self.ListTypeNodes[index] = listType
    end
    listType.gameObject:SetActiveEx(true)
    listType.transform:SetAsLastSibling()
    return listType
end

---@return UiObject 分组容器节点
function XUiDlcRelinkEquipCompose:EnsureItemGroup(index)
    local group = self.ItemGroupNodes[index]
    if not group then
        local go = XUiHelper.Instantiate(self.PanelItem, self.Content)
        local template = go:GetObject("GridEquipment")
        if template then
            template.gameObject:SetActiveEx(false)
        end
        group = { Node = go, Template = template, Grids = {} }
        self.ItemGroupNodes[index] = group
    end
    group.Node.gameObject:SetActiveEx(true)
    group.Node.transform:SetAsLastSibling()
    return group
end

-- 刷新对应品质的随机项与所有部位项
---@param group { Node:UiObject, Template:table, Grids:XUiGridDlcRelinkComposeItem[] }
function XUiDlcRelinkEquipCompose:RefreshGroupItems(group, items)
    if not group.Template then
        return
    end
    for i, itemData in ipairs(items) do
        local grid = group.Grids[i]
        if not grid then
            local go = XUiHelper.Instantiate(group.Template, group.Node.transform)
            grid = XUiGridDlcRelinkComposeItem.New(go, self, handler(self, self.OnComposeItemClick))
            group.Grids[i] = grid
        end
        grid:Open()
        grid:Refresh(itemData)
        local isSelected = itemData.ComposeId == self.ComposeId and itemData.EquipType == self.CurEquipType
        grid:SetSelect(isSelected)
        if isSelected then
            self.CurSelectGrid = grid
        end
    end
    for i = #items + 1, #group.Grids do
        group.Grids[i]:Close()
    end
end

-- 合成项点击：切换目标品质与部位
---@param grid XUiGridDlcRelinkComposeItem
function XUiDlcRelinkEquipCompose:OnComposeItemClick(grid)
    local itemData = grid:GetItemData()
    if not itemData then
        return
    end
    if itemData.ComposeId == self.ComposeId and itemData.EquipType == self.CurEquipType then
        return
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectGrid = grid
    self.ComposeId = itemData.ComposeId
    self.CurEquipType = itemData.EquipType

    -- 切换目标时清空已选词条
    if self.ChooseAttributeNode then
        self.ChooseAttributeNode:ClearAttr()
    end
    -- 切换目标后刷新预览、消耗、数量与按钮
    self:OnChooseAttrChange()
end
--endregion

--region 右侧合成目标预览槽
function XUiDlcRelinkEquipCompose:RefreshTargetPreview()
    if not self.TargetSlotNode then
        ---@type XUiGridDlcRelinkEquipSlot
        self.TargetSlotNode = XUiGridDlcRelinkEquipSlot.New(self.EquipSlot, self)
    end
    local itemData = self:GetCurSelectItemData()
    if itemData then
        local attrId = self:GetSelectedAttrId()
        local templateId
        if XTool.IsNumberValid(attrId) then
            templateId = self._Control:GetEquipIdByQualityTypeFactor(itemData.Quality, itemData.EquipType, attrId)
        end
        self.TargetSlotNode:Open()
        self.TargetSlotNode:RefreshByCompose(itemData, templateId)
    else
        self.TargetSlotNode:Close()
    end
end

-- 获取当前选中的合成项自定义信息
function XUiDlcRelinkEquipCompose:GetCurSelectItemData()
    if XTool.IsTableEmpty(self.ComposeGroups) then
        return nil
    end
    for _, group in ipairs(self.ComposeGroups) do
        for _, itemData in ipairs(group.Items) do
            if itemData.ComposeId == self.ComposeId and itemData.EquipType == self.CurEquipType then
                return itemData
            end
        end
    end
    return nil
end
--endregion

--region 铸造数量与消耗
-- 获取当前选中的属性Id，未选择或节点未初始化时返回 nil
function XUiDlcRelinkEquipCompose:GetSelectedAttrId()
    if self.ChooseAttributeNode and self.ChooseAttributeNode:IsChooseAttr() then
        return self.ChooseAttributeNode:GetAttrId()
    end
    return nil
end

function XUiDlcRelinkEquipCompose:UpdateMaxComposeCount()
    local attrId = self:GetSelectedAttrId()
    local maxCountByConsume = self._Control:CalculateComposeMaxCount(self.ComposeId, self.CurEquipType, attrId)
    local curCount, maxCount = self._Control:GetEquipBagCurCountAndMaxCount()
    local bagSpace = math.max(maxCount - curCount, 0)
    self.MaxComposeCount = math.max(1, math.min(maxCountByConsume, bagSpace))
end

function XUiDlcRelinkEquipCompose:OnChooseAttrChange()
    self:UpdateMaxComposeCount()
    self:RefreshTargetPreview()
    self:UpdateComposeCount(self.CurComposeCount, true)
end

---@param count number
---@param syncInput boolean 是否同步输入框；用户正常输入时不写回，保留编辑状态
function XUiDlcRelinkEquipCompose:UpdateComposeCount(count, syncInput)
    self.CurComposeCount = math.max(1, math.min(count, self.MaxComposeCount))
    if syncInput then
        -- 程序写回也会触发 onValueChanged，由当前入口统一刷新，避免回调重入。
        self._IsSyncingComposeCount = true
        self.InputSelect.text = self.CurComposeCount
        self._IsSyncingComposeCount = false
    end
    self:RefreshConsumes()
    self:RefreshBtnState()
end

function XUiDlcRelinkEquipCompose:SetInputSelectData()
    self.InputSelect.characterLimit = 4
    self.InputSelect.contentType = CS.UnityEngine.UI.InputField.ContentType.IntegerNumber
end

---@return table<number, number>
function XUiDlcRelinkEquipCompose:GetItemIdAndCountMap()
    local attrId = self:GetSelectedAttrId()
    return self._Control:GetComposeTotalConsumeMap(self.ComposeId, self.CurEquipType, attrId)
end

-- 检查本次合成（按当前数量）是否存在不足的材料
---@return boolean
function XUiDlcRelinkEquipCompose:HasLackItems()
    if not XTool.IsNumberValid(self.ComposeId) then
        return false
    end
    local needMap = self:GetItemIdAndCountMap()
    if XTool.IsTableEmpty(needMap) then
        return false
    end
    for itemId, count in pairs(needMap) do
        if XGoodsCommonManager.GetGoodsCurrentCount(itemId) < count * self.CurComposeCount then
            return true
        end
    end
    return false
end

function XUiDlcRelinkEquipCompose:RefreshConsumes()
    local needMap = self:GetItemIdAndCountMap()
    if XTool.IsTableEmpty(needMap) then
        self.PanelCostItem.gameObject:SetActiveEx(false)
        return
    end
    self.PanelCostItem.gameObject:SetActiveEx(true)

    local gridIndex = 0
    for itemId, count in pairs(needMap) do
        gridIndex = gridIndex + 1
        local grid = self.CostItemGrids[gridIndex]
        if not grid then
            grid = XUiHelper.Instantiate(self.GridCostItem, self.PanelCostItem)
            self.CostItemGrids[gridIndex] = grid
        end
        grid.gameObject:SetActiveEx(true)
        local icon = XGoodsCommonManager.GetGoodsIcon(itemId)
        grid:GetObject("RImgCostIcon"):SetRawImageEx(icon)
        local needCount = count * self.CurComposeCount
        local haveCount = XGoodsCommonManager.GetGoodsCurrentCount(itemId)
        grid:GetObject("TxtCostCount1").text = needCount
        grid:GetObject("TxtCostCount2").text = haveCount
        local color = self._Control:GetClientConfig("EquipComposeCountColor", haveCount >= needCount and 1 or 2)
        grid:GetObject("TxtCostCount1").color = XUiHelper.Hexcolor2Color(color)
    end

    for i = gridIndex + 1, #self.CostItemGrids do
        self.CostItemGrids[i].gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkEquipCompose:RefreshBtnState()
    self.BtnMinusSelect:SetDisable(self.CurComposeCount <= 1)
    self.BtnAddSelect:SetDisable(self.CurComposeCount >= self.MaxComposeCount)
    -- 本次实际所需材料不足时置灰
    self.BtnCompose:SetDisable(not self:GetCurSelectItemData() or self:HasLackItems())
end

function XUiDlcRelinkEquipCompose:OnInputSelectValueChanged(value)
    if self._IsSyncingComposeCount then
        return
    end
    local num = tonumber(value)
    if not num or num <= 0 then
        return
    end
    self:UpdateComposeCount(num, num > self.MaxComposeCount)
end

function XUiDlcRelinkEquipCompose:OnInputSelectEndEdit(value)
    local num = tonumber(value)
    if not num or num <= 0 then
        self:UpdateComposeCount(1, true)
        self._Control:OpenCommonTipText("EquipComposeInputTip")
    end
end

function XUiDlcRelinkEquipCompose:BtnAddSelectLongClickCallback(time)
    if self.CurComposeCount >= self.MaxComposeCount then
        self:ShowLimitTip(true)
        return
    end
    local delta = math.max(0, math.floor(time / SpeedBaseNumber))
    self:UpdateComposeCount(self.CurComposeCount + delta, true)
end

function XUiDlcRelinkEquipCompose:BtnMinusSelectLongClickCallback(time)
    if self.CurComposeCount <= 1 then
        self:ShowLimitTip(false)
        return
    end
    local delta = math.max(0, math.floor(time / SpeedBaseNumber))
    self:UpdateComposeCount(self.CurComposeCount - delta, true)
end

function XUiDlcRelinkEquipCompose:ShowLimitTip(isAdd)
    local curCount, maxCount = self._Control:GetEquipBagCurCountAndMaxCount()
    local isFull
    if isAdd then
        isFull = curCount + self.CurComposeCount >= maxCount
    else
        isFull = curCount >= maxCount
    end
    if isFull then
        self._Control:OpenCommonTipCode(XCode.RelinkEquipBagIsFull)
    else
        local tipType = isAdd and 2 or 1
        self._Control:OpenCommonTipText("EquipComposeCountLimitTips", tipType)
    end
end
--endregion

--region 按钮事件
function XUiDlcRelinkEquipCompose:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnAddSelect:AddEventListener(handler(self, self.OnBtnAddSelectClick))
    self.BtnMinusSelect:AddEventListener(handler(self, self.OnBtnMinusSelectClick))
    self.BtnMax:AddEventListener(handler(self, self.OnBtnMaxClick))
    self.BtnCompose:AddEventListener(handler(self, self.OnBtnComposeClick))
    self.BtnDetailClose:AddEventListener(handler(self, self.OnBtnDetailCloseClick))
    self.BtnDecompose:AddEventListener(handler(self, self.OnBtnDecomposeClick))
end

function XUiDlcRelinkEquipCompose:OnBtnBackClick()
    self:Close()
end

function XUiDlcRelinkEquipCompose:OnBtnAddSelectClick()
    if self.CurComposeCount < self.MaxComposeCount then
        self:UpdateComposeCount(self.CurComposeCount + 1, true)
    else
        self:ShowLimitTip(true)
    end
end

function XUiDlcRelinkEquipCompose:OnBtnMinusSelectClick()
    if self.CurComposeCount > 1 then
        self:UpdateComposeCount(self.CurComposeCount - 1, true)
    else
        self:ShowLimitTip(false)
    end
end

function XUiDlcRelinkEquipCompose:OnBtnMaxClick()
    if self.CurComposeCount < self.MaxComposeCount then
        self:UpdateComposeCount(self.MaxComposeCount, true)
    end
end

function XUiDlcRelinkEquipCompose:OnBtnComposeClick()
    if not self:GetCurSelectItemData() then
        self._Control:OpenCommonTipCode(XCode.RelinkEquipComposeNotUnlocked)
        return
    end
    local factorId = self:GetSelectedAttrId() or 0
    if XTool.IsNumberValid(factorId) and not XTool.IsNumberValid(self.CurEquipType) then
        self._Control:OpenCommonTipCode(XCode.RelinkTargetingComposeNeedEquipType)
        return
    end
    if XTool.IsNumberValid(factorId) and not self._Control:GetEquipIdByQualityTypeFactor(self.ComposeId, self.CurEquipType, factorId) then
        self._Control:OpenCommonTipCode(XCode.RelinkNoEquipToCompose)
        return
    end
    if self.CurComposeCount <= 0 then
        self._Control:OpenCommonTipText("EquipComposeCountZero")
        return
    end
    -- 存在不足材料时提示并拦截
    if self:HasLackItems() then
        self._Control:OpenCommonTipText("EquipComposeItemNotEnough")
        return
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    local curCount, maxCount = self._Control:GetEquipBagCurCountAndMaxCount()
    if curCount + self.CurComposeCount > maxCount then
        self._Control:OpenCommonTipCode(XCode.RelinkEquipBagIsFull)
        return
    end

    self._Control:RequestEquipCompose(self.ComposeId, self.CurComposeCount, factorId, self.CurEquipType, function(equipRewardGoodsList)
        self:RefreshComposeList()
        self:OnChooseAttrChange()

        if XTool.IsTableEmpty(equipRewardGoodsList) then
            return
        end
        local equipUidList = {}
        for _, goods in ipairs(equipRewardGoodsList) do
            if XTool.IsNumberValid(goods.EquipUid) then
                table.insert(equipUidList, goods.EquipUid)
            end
        end
        XLuaUiManager.Open("UiDlcRelinkPopupEquipComposeResult", equipUidList)
    end)
end
--endregion

--region 气泡详情
-- 显示气泡详情
---@param targetTransform UnityEngine.RectTransform
---@param desc string|nil 说明文本；nil = 不改文本，"" = 清空文本
function XUiDlcRelinkEquipCompose:OnShowPanelDetail(targetTransform, desc)
    XUiDlcRelinkBubbleTip.Show(self, targetTransform, desc, BubbleOptions)
end

function XUiDlcRelinkEquipCompose:OnBtnDetailCloseClick()
    XUiDlcRelinkBubbleTip.Hide(self)
end
--endregion

-- 打开装备分解界面
function XUiDlcRelinkEquipCompose:OnBtnDecomposeClick()
    XLuaUiManager.Open("UiDlcRelinkEquipDecompose")
end

return XUiDlcRelinkEquipCompose
