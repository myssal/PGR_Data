local XUiDlcRelinkGridCommon = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkGridCommon")
local XUiGridDlcRelinkEquipment = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipment")
local XUiPanelDlcRelinkEquipFilter = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipFilter")
local XUiPanelDlcRelinkEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipDetail")
---@class XUiDlcRelinkEquipDecompose : XLuaUi
---@field private _Control XDlcRelinkControl
---@field PanelTab XUiButtonGroup
---@field PanelBagFull UiObject
local XUiDlcRelinkEquipDecompose = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkEquipDecompose")

function XUiDlcRelinkEquipDecompose:OnAwake()
    self.GridEquipment.gameObject:SetActiveEx(false)
    self.BtnType.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    ---@type XUiComponent.XUiButton[]
    self.EquipBtnTabList = {}
    --- 装备筛选数据缓存
    ---@type XDlcRelinkEquipFilterCache
    self.EquipFilterCache = {}
    ---@type XUiDlcRelinkGridCommon[]
    self.RewardGridList = {}

    self:InitBagFull()
    self:InitAssetPanel()
end

function XUiDlcRelinkEquipDecompose:OnStart()
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    self.DefaultSelectTabIndex = 0 -- 进入时默认选择的Tab下标
    self.CurSelectTabIndex = -1 -- 当前选择的Tab下标

    ---@type table<number, boolean>
    self.SelectedEquipUidSet = {} -- 当前选中的装备uid集合

    self:InitPanelTab()
    self:InitDynamicTable()
end

function XUiDlcRelinkEquipDecompose:OnEnable()
    self:RefreshEquipCapacity()
    self.PanelTab:SelectIndex(self.DefaultSelectTabIndex)
end

function XUiDlcRelinkEquipDecompose:OnDisable()
    self.EquipFilterCache = {}
    self:ClearSelected()
end

function XUiDlcRelinkEquipDecompose:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_EQUIP_REMOVE,
    }
end

function XUiDlcRelinkEquipDecompose:OnNotify(event, ...)
    if event == XEventId.EVENT_DLC_RELINK_EQUIP_REMOVE then
        self:RefreshEquipCapacity()
        self.PanelTab:SelectIndex(self.CurSelectTabIndex)
    end
end

--region 资源面板 / 背包容量
function XUiDlcRelinkEquipDecompose:InitAssetPanel()
    local itemIds = { XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin }
    self.AssetPanel = XUiHelper.NewPanelActivityAssetSafe(itemIds, self.PanelSpecialTool, self, nil, function(data, index)
        local itemId = itemIds[index]
        XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", itemId)
    end)
end

-- 缓存 PanelBagFull 下的组件
function XUiDlcRelinkEquipDecompose:InitBagFull()
    self.BagFullTxt = self.PanelBagFull:GetObject("TxtCapacity")
    self.BagFullRedBg = self.PanelBagFull:GetObject("ImgRedBg")
    self.BagFullWarnIcon = self.PanelBagFull:GetObject("ImgIconWarn")
    local btnDelete = self.PanelBagFull:GetObject("BtnDelete")
    if btnDelete then
        btnDelete.gameObject:SetActiveEx(false)
    end
end

-- 刷新装备容量
function XUiDlcRelinkEquipDecompose:RefreshEquipCapacity()
    local curCount, maxCount = self._Control:GetEquipBagCurCountAndMaxCount()
    local warnCount = self._Control:GetTonumberClientConfig("EquipCapacityWarnCount")
    local isWarning = curCount >= warnCount
    local isFull = curCount >= maxCount
    local desc = self._Control:GetClientConfig("EquipCapacityDesc", isFull and 2 or 1)
    if self.BagFullTxt then
        self.BagFullTxt.text = string.format(desc, curCount, maxCount)
    end
    if self.BagFullRedBg then
        self.BagFullRedBg.gameObject:SetActiveEx(isWarning)
    end
    if self.BagFullWarnIcon then
        self.BagFullWarnIcon.gameObject:SetActiveEx(isWarning)
    end
end
--endregion

--region 部位页签
function XUiDlcRelinkEquipDecompose:InitPanelTab()
    self.EquipBtnTabList = {}
    -- 含【所有】页签（index=0，固定首位）+ 各部位页签
    for index = 0, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        ---@type XUiComponent.XUiButton
        local btnTab = XUiHelper.Instantiate(self.BtnType, self.PanelTab.transform)
        btnTab.gameObject:SetActiveEx(true)
        local tabIcon
        if index == self._Control.EquipSlotType.All then
            tabIcon = self._Control:GetClientConfig("EquipSlotTypeAllIcon")
        else
            tabIcon = self._Control:GetClientConfig("EquipSlotTypeIcon", index)
        end
        btnTab:SetSprite(tabIcon)
        self.EquipBtnTabList[index] = btnTab
    end
    self.PanelTab:Init(self.EquipBtnTabList, handler(self, self.OnEquipBtnTabClick))
end

-- 切页签
function XUiDlcRelinkEquipDecompose:OnEquipBtnTabClick(index)
    self.CurSelectTabIndex = index
    -- 清除词条筛选条件
    self.EquipFilterCache.FactorIds = {}
    self:SetupDynamicTable()
    self:RefreshPanelFilter()
    self:RefreshReward()
    self:CancelSelectAll()
end
--endregion

--region 装备列表
function XUiDlcRelinkEquipDecompose:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelEquipScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipment, self, handler(self, self.OnEquipItemCallBack), handler(self, self.OnEquipItemRemoveCallBack))
    self.DynamicTable:SetDelegate(self)
end

---@param isSelect boolean 是否同时勾选所有可选装备（全选用）
function XUiDlcRelinkEquipDecompose:SetupDynamicTable(isSelect)
    self:ClearSelected()
    -- 获取当前页签下、当前筛选条件下的装备列表
    self.EquipUidList = self._Control:GetEquipUidListByTagType(self.CurSelectTabIndex, self._Control.EquipUiType.Decompose, self.EquipFilterCache)
    local isEmpty = XTool.IsTableEmpty(self.EquipUidList)
    self.None.gameObject:SetActiveEx(isEmpty)
    if not isEmpty and isSelect then
        self:SelectFilterEquip()
    end
    self.DynamicTable:SetDataSource(self.EquipUidList)
    self.DynamicTable:ReloadDataASync()
end

-- 选中所有满足条件的装备
function XUiDlcRelinkEquipDecompose:SelectFilterEquip()
    for _, equipUid in ipairs(self.EquipUidList) do
        if self:CanSelect(equipUid) then
            self:SetSelected(equipUid, true)
        end
    end
end

---@param grid XUiGridDlcRelinkEquipment
function XUiDlcRelinkEquipDecompose:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local equipUid = self.EquipUidList and self.EquipUidList[index]

        -- 异步刷新过程中，原索引或装备可能已经失效。
        if not XTool.IsNumberValid(equipUid) or not self._Control:GetEquipDataByUid(equipUid) then
            grid:Refresh(nil)
            grid:SetHead(0)
            grid:SetPreset(false)
            grid:SetSelect(false, true)
            return
        end

        grid:Refresh(equipUid)
        grid:SetHead(self._Control:GetEquipWearCharacterId(equipUid))
        grid:SetPreset(self._Control:CheckEquipIsPresetByEquipUid(equipUid))
        grid:SetSelect(self:IsSelected(equipUid), true)
    end
end

---@param grid XUiGridDlcRelinkEquipment
function XUiDlcRelinkEquipDecompose:OnEquipItemCallBack(grid)
    local equipUid = grid:GetEquipUid()
    if not XTool.IsNumberValid(equipUid) then
        return
    end

    -- 始终先展示右侧详情
    self:RefreshEquipDetail(equipUid)
    -- 已选中：仅展示详情，不取消选择
    if self:IsSelected(equipUid) then
        return
    end
    -- 未选中：检查选择条件，满足后选中
    self:CheckSelectCondition(equipUid, function()
        self:SetSelected(equipUid, true)
        grid:SetSelect(true, true)
        self:RefreshReward()
    end)
end

---@param grid XUiGridDlcRelinkEquipment
function XUiDlcRelinkEquipDecompose:OnEquipItemRemoveCallBack(grid)
    local equipUid = grid:GetEquipUid()
    if not XTool.IsNumberValid(equipUid) then
        return
    end
    if not self:IsSelected(equipUid) then
        return
    end
    self:SetSelected(equipUid, false)
    grid:SetSelect(false, true)
    self:RefreshReward()
    self:CancelSelectAll()
end
--endregion

--region 装备详情
function XUiDlcRelinkEquipDecompose:RefreshEquipDetail(equipUid)
    if not self.EquipDetailNode then
        ---@type XUiPanelDlcRelinkEquipDetail
        self.EquipDetailNode = XUiPanelDlcRelinkEquipDetail.New(self.PanelEquipDetail, self)
    end
    self.EquipDetailNode:Open()
    self.EquipDetailNode:Refresh(equipUid)
end

function XUiDlcRelinkEquipDecompose:CloseEquipDetail()
    if self.EquipDetailNode then
        self.EquipDetailNode:Close()
    else
        self.PanelEquipDetail.gameObject:SetActiveEx(false)
    end
end
--endregion

--region 多选与选择条件
-- 刷新已选数量与分解按钮可用态
function XUiDlcRelinkEquipDecompose:RefreshSelectedCount()
    local count = table.size(self.SelectedEquipUidSet)
    local desc = self._Control:GetClientConfig("EquipDecomposeSelectedCountDesc", count > 0 and 2 or 1)
    if self.TxtTips then
        self.TxtTips.text = string.format(desc, count)
    end
    self.BtnBreak:SetDisable(count <= 0)
    if count <= 0 then
        self:CloseEquipDetail()
    end
end

-- 选中前的条件检查（锁定/佩戴/预设），通过后执行 callback
function XUiDlcRelinkEquipDecompose:CheckSelectCondition(equipUid, callback)
    -- 锁定不可选
    if self._Control:GetEquipIsLockedByEquipUid(equipUid) then
        self._Control:OpenCommonTipText("EquipDecomposeLockTips")
        return
    end

    local wearCharacterId = self._Control:GetEquipWearCharacterId(equipUid)
    local isPreset = self._Control:CheckEquipIsPresetByEquipUid(equipUid)
    local hasWearer = XTool.IsNumberValid(wearCharacterId)

    -- 有佩戴者：先佩戴提示，若同时在预设中再叠加预设提示
    if hasWearer then
        if isPreset then
            self:OpenWearTipDialog(wearCharacterId, function()
                self:OpenPresetTipDialog(callback)
            end)
        else
            self:OpenWearTipDialog(wearCharacterId, callback)
        end
        return
    end

    -- 仅预设中
    if isPreset then
        self:OpenPresetTipDialog(callback)
        return
    end

    if callback then
        callback()
    end
end

-- 佩戴中提示弹窗
---@param wearCharacterId number 佩戴角色Id
---@param callback function 确认回调
function XUiDlcRelinkEquipDecompose:OpenWearTipDialog(wearCharacterId, callback)
    local characterName = XMVCA.XCharacter:GetCharacterLogName(wearCharacterId)
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("WearEquipDecomposeTipContent")
    local content = string.format(data[1] or "", characterName)
    local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "WearEquipDecomposeTip" }
    self._Control:OpenCommonTipDialog(title, content, nil, callback, extraData)
end

-- 预设中提示弹窗
---@param callback function 确认回调
function XUiDlcRelinkEquipDecompose:OpenPresetTipDialog(callback)
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("PresetEquipDecomposeTipContent")
    local content = data[1] or ""
    local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "PresetEquipDecomposeTip" }
    self._Control:OpenCommonTipDialog(title, content, nil, callback, extraData)
end

-- 是否可被一键全选（锁定/佩戴/预设均不可选）
---@param equipUid number 装备uid
---@return boolean, string 是否可选 及不可选原因
function XUiDlcRelinkEquipDecompose:CanSelect(equipUid)
    if self._Control:GetEquipIsLockedByEquipUid(equipUid) then
        return false, self._Control:GetClientConfig("EquipDecomposeLockTips")
    end
    if XTool.IsNumberValid(self._Control:GetEquipWearCharacterId(equipUid)) then
        return false, self._Control:GetClientConfig("EquipDecomposeWearTips")
    end
    if self._Control:CheckEquipIsPresetByEquipUid(equipUid) then
        return false, self._Control:GetClientConfig("EquipDecomposePresetTips")
    end
    return true
end

function XUiDlcRelinkEquipDecompose:IsSelected(equipUid)
    return self.SelectedEquipUidSet and self.SelectedEquipUidSet[equipUid] == true
end

function XUiDlcRelinkEquipDecompose:SetSelected(equipUid, isSelect)
    if not self.SelectedEquipUidSet then
        self.SelectedEquipUidSet = {}
    end
    self.SelectedEquipUidSet[equipUid] = isSelect and true or nil
    self:RefreshSelectedCount()
end

function XUiDlcRelinkEquipDecompose:ClearSelected()
    self.SelectedEquipUidSet = {}
    self:RefreshSelectedCount()
end
--endregion

--region 装备筛选
function XUiDlcRelinkEquipDecompose:RefreshPanelFilter()
    if not self.EquipFilterNode then
        ---@type XUiPanelDlcRelinkEquipFilter
        self.EquipFilterNode = XUiPanelDlcRelinkEquipFilter.New(self.PanelFilter, self, handler(self, self.OnEquipFilterChange))
        self.EquipFilterNode:Open()
    end
    local equipMainFactorIds = self._Control:GetEquipFilterFactorIds(self.CurSelectTabIndex, self._Control.EquipUiType.Decompose)
    self.EquipFilterNode:Refresh(equipMainFactorIds, self.EquipFilterCache)
end

function XUiDlcRelinkEquipDecompose:OnEquipFilterChange()
    self:SetupDynamicTable()
    self:RefreshReward()
    self:CancelSelectAll()
end
--endregion

--region 分解奖励
function XUiDlcRelinkEquipDecompose:RefreshReward()
    local equipUidList = {}
    for equipUid in pairs(self.SelectedEquipUidSet) do
        table.insert(equipUidList, equipUid)
    end
    local rewardGoodsList = self._Control:GetBreakRewardGoods(equipUidList)
    local isEmpty = XTool.IsTableEmpty(rewardGoodsList)
    self.PanelReward.gameObject:SetActiveEx(not isEmpty)
    if isEmpty then
        return
    end

    for index, rewardGood in ipairs(rewardGoodsList) do
        local grid = self.RewardGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridReward, self.Reward)
            grid = XUiDlcRelinkGridCommon.New(self, go)
            self.RewardGridList[index] = grid
        end
        grid.GameObject:SetActiveEx(true)
        grid:Refresh(rewardGood)
    end

    -- 隐藏多余的奖励格子
    for i = #rewardGoodsList + 1, #self.RewardGridList do
        self.RewardGridList[i].GameObject:SetActiveEx(false)
    end
end
--endregion

--region 按钮事件
function XUiDlcRelinkEquipDecompose:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnBreak:AddEventListener(handler(self, self.OnBtnBreakClick))
    self.BtnSelectAll:AddEventListener(handler(self, self.OnBtnSelectAllClick))
    self.BtnClose:AddEventListener(handler(self, self.CloseEquipDetail))
    self.BtnDrop:AddEventListener(handler(self, self.OnBtnDropClick))
end

function XUiDlcRelinkEquipDecompose:OnBtnBackClick()
    self:Close()
end

-- 掉落设置
function XUiDlcRelinkEquipDecompose:OnBtnDropClick()
    XLuaUiManager.Open("UiDlcRelinkPopupAutoSetting")
end

function XUiDlcRelinkEquipDecompose:OnBtnBreakClick()
    if table.nums(self.SelectedEquipUidSet) <= 0 then
        self._Control:OpenCommonTipText("EquipDecomposeNoSelectTips")
        return
    end

    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end

    local equipUidList = {}
    for equipUid in pairs(self.SelectedEquipUidSet) do
        if self._Control:GetEquipIsLockedByEquipUid(equipUid) then
            self._Control:OpenCommonTipCode(XCode.RelinkEquipAlreadyLocked)
            return
        end
        table.insert(equipUidList, equipUid)
    end

    self._Control:RequestEquipBreak(equipUidList, function(rewardList)
        if XTool.IsTableEmpty(rewardList) then
            return
        end

        local rewardGoodsList = {}
        for _, reward in ipairs(rewardList) do
            if not XTool.IsTableEmpty(reward.RewardGoods) then
                table.insert(rewardGoodsList, reward.RewardGoods)
            end
        end

        XLuaUiManager.Open("UiDlcRelinkPopupEquipDecomposeResult", rewardGoodsList)
    end)
end

function XUiDlcRelinkEquipDecompose:OnBtnSelectAllClick()
    local isSelect = self.BtnSelectAll:GetToggleState()
    self:SetupDynamicTable(isSelect)
    self:RefreshReward()
end

-- 取消【全选】按钮的勾选态
function XUiDlcRelinkEquipDecompose:CancelSelectAll()
    if self.BtnSelectAll:GetToggleState() then
        self.BtnSelectAll:SetButtonState(XUiButtonState.Normal)
    end
end
--endregion

return XUiDlcRelinkEquipDecompose
