local XUiGridDlcRelinkEquipment = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipment")
local XUiPanelDlcRelinkEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipDetail")

---@class XUiPanelDlcRelinkDropBgEquip : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkPopupDropBag
local XUiPanelDlcRelinkDropBgEquip = XClass(XUiNode, "XUiPanelDlcRelinkDropBgEquip")

function XUiPanelDlcRelinkDropBgEquip:OnStart()
    self.BtnType.gameObject:SetActiveEx(false)
    self.GridEquipment.gameObject:SetActiveEx(false)
    self.PanelEquipDetail.gameObject:SetActiveEx(false)

    ---@type XUiComponent.XUiButton[]
    self.EquipBtnTabList = {}
    --- 装备筛选数据缓存
    ---@type XDlcRelinkEquipFilterCache
    self.EquipFilterCache = {}

    self.DefaultSelectTabIndex = 0  -- 进入时默认选择的Tab下标
    self.CurSelectTabIndex = -1     -- 装备部位页签下标
    self.CurSelectEquipUid = 0
    self.CurSelectGrid = nil

    self:RegisterUiEvents()
    self:InitBagFull()
    self:InitEquipTab()
    self:InitDynamicTable()
end

function XUiPanelDlcRelinkDropBgEquip:Refresh()
    self:RefreshEquipCapacity()
    self.PanelTabGroup:SelectIndex(self.DefaultSelectTabIndex)
end

function XUiPanelDlcRelinkDropBgEquip:OnDisable()
    XLuaUiManager.SafeClose("UiDlcRelinkPopupFilter")
    self.EquipFilterCache = {}
    if self.CurSelectTabIndex >= 0 then
        self.DefaultSelectTabIndex = self.CurSelectTabIndex
    end
    self.CurSelectTabIndex = -1
end

function XUiPanelDlcRelinkDropBgEquip:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE,
        XEventId.EVENT_DLC_RELINK_EQUIP_COMPOSE_SUCCESS,
    }
end

function XUiPanelDlcRelinkDropBgEquip:OnNotify(evt, ...)
    if evt == XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE or evt == XEventId.EVENT_DLC_RELINK_EQUIP_COMPOSE_SUCCESS then
        self:RefreshEquipCapacity()
        self:SetupDynamicTable()
        self:RefreshEquipFilter()
        self:RefreshFilterBtn()
    end
end

--region 装备部位页签
function XUiPanelDlcRelinkDropBgEquip:InitEquipTab()
    -- 含【所有】页签（index=0，固定首位）+ 各部位页签
    for index = 0, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        ---@type XUiComponent.XUiButton
        local btnTab = XUiHelper.Instantiate(self.BtnType, self.PanelTabGroup.transform)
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
    self.PanelTabGroup:Init(self.EquipBtnTabList, handler(self, self.OnEquipBtnTabClick))
end

function XUiPanelDlcRelinkDropBgEquip:OnEquipBtnTabClick(index)
    self.CurSelectTabIndex = index
    -- 清除词条筛选条件
    self.EquipFilterCache.FactorIds = {}
    self:SetupDynamicTable()
    self:RefreshEquipFilter()
    self:RefreshFilterBtn()
end
--endregion

--region 装备列表
function XUiPanelDlcRelinkDropBgEquip:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelEquipScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipment, self, handler(self, self.OnEquipItemClick))
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelDlcRelinkDropBgEquip:SetupDynamicTable()
    self.EquipUidList = self._Control:GetEquipUidListByTagType(self.CurSelectTabIndex, self._Control.EquipUiType.Bg, self.EquipFilterCache)
    local index = 1
    local isEmpty = XTool.IsTableEmpty(self.EquipUidList)
    self.None.gameObject:SetActiveEx(isEmpty)
    if isEmpty then
        self.CurSelectEquipUid = 0
        self.CurSelectGrid = nil
    else
        -- 默认选中当前选中项，如果当前选中项不在列表中，则清空当前选中项
        local isContain, selectIndex = table.contains(self.EquipUidList, self.CurSelectEquipUid)
        index = selectIndex
        if XTool.IsNumberValid(self.CurSelectEquipUid) and not isContain then
            self.CurSelectEquipUid = 0
            self.CurSelectGrid = nil
        end

        -- 默认选中第一个
        if not XTool.IsNumberValid(self.CurSelectEquipUid) then
            index = 1
            self.CurSelectEquipUid = self.EquipUidList[index]
        end
    end
    self.DynamicTable:SetDataSource(self.EquipUidList)
    self.DynamicTable:ReloadDataASync(index)
    self:RefreshEquipDetail()
end

---@param grid XUiGridDlcRelinkEquipment
function XUiPanelDlcRelinkDropBgEquip:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local equipUid = self.EquipUidList[index]
        grid:Refresh(equipUid)
        grid:SetHead(self._Control:GetEquipWearCharacterId(equipUid))
        grid:SetPreset(self._Control:CheckEquipIsPresetByEquipUid(equipUid))
        local isSelected = equipUid == self.CurSelectEquipUid
        grid:SetSelect(isSelected)
        if isSelected then
            self.CurSelectGrid = grid
        end
    end
end

---@param grid XUiGridDlcRelinkEquipment
function XUiPanelDlcRelinkDropBgEquip:OnEquipItemClick(grid)
    local equipUid = grid:GetEquipUid()
    if XTool.IsNumberValid(self.CurSelectEquipUid) and equipUid == self.CurSelectEquipUid then
        return
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectEquipUid = equipUid
    self.CurSelectGrid = grid
    self:RefreshEquipDetail()
end
--endregion

--region 装备详情
function XUiPanelDlcRelinkDropBgEquip:RefreshEquipDetail()
    if not self.EquipDetailNode then
        ---@type XUiPanelDlcRelinkEquipDetail
        self.EquipDetailNode = XUiPanelDlcRelinkEquipDetail.New(self.PanelEquipDetail, self)
    end
    if XTool.IsNumberValid(self.CurSelectEquipUid) then
        self.EquipDetailNode:Open()
        self.EquipDetailNode:Refresh(self.CurSelectEquipUid)
    else
        self.EquipDetailNode:Close()
    end
    self:RefreshEquipDetailBtn()
end

-- 详情区按钮刷新
function XUiPanelDlcRelinkDropBgEquip:RefreshEquipDetailBtn()
    local isValidEquip = XTool.IsNumberValid(self.CurSelectEquipUid)
    self.PanelEquipStrengthen.gameObject:SetActiveEx(isValidEquip)
    if not isValidEquip then
        return
    end

    local wearCharacterId = self._Control:GetEquipWearCharacterId(self.CurSelectEquipUid)
    local hasWearer = XTool.IsNumberValid(wearCharacterId)
    self.BtnEquipped.gameObject:SetActiveEx(hasWearer)
    self.PanelHead.gameObject:SetActiveEx(hasWearer)
    if hasWearer then
        local fashionId = XMVCA.XCharacter:GetCharacterTemplate(wearCharacterId).DefaultNpcFashtionId
        self.Head:SetRawImage(XDataCenter.FashionManager.GetFashionRoundnessHeadIcon(fashionId))
    end

    self.BtnConfirm.gameObject:SetActiveEx(true)
    -- 无副词条槽 / 无同部位装备 / 锁定状态 均置灰
    self.BtnConfirm:SetDisable(not self:CheckCanEnhance())
end

-- 校验当前选中装备能否进入强化（改造）
---@return boolean canEnhance 是否可强化
---@return string tipKey 不可强化时对应的提示配置Key
---@return number tipCode 不可强化时对应的提示错误码
function XUiPanelDlcRelinkDropBgEquip:CheckCanEnhance()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return false
    end
    -- 锁定状态
    if self._Control:IsPrepLocked() then
        return false, nil, XCode.RelinkPrepareLocked
    end
    -- 无副词条槽
    if not self._Control:CheckEquipHasDeputyFactorSlot(self.CurSelectEquipUid) then
        return false, "EquipReformAbsorbFullTips"
    end
    -- 无同部位装备
    if not self._Control:CheckHasSameTypeEquip(self.CurSelectEquipUid) then
        return false, "EquipReformNeedSameTypeTips"
    end
    return true
end
--endregion

--region 背包容量 PanelBagFull
function XUiPanelDlcRelinkDropBgEquip:InitBagFull()
    self.BagFullTxt = self.PanelBagFull:GetObject("TxtCapacity")
    self.BagFullRedBg = self.PanelBagFull:GetObject("ImgRedBg")
    self.BagFullWarnIcon = self.PanelBagFull:GetObject("ImgIconWarn")
    self.BagFullBtnDelete = self.PanelBagFull:GetObject("BtnDelete")
    if self.BagFullBtnDelete then
        self.BagFullBtnDelete:AddEventListener(handler(self, self.OnBtnDeleteClick))
    end
end

function XUiPanelDlcRelinkDropBgEquip:RefreshEquipCapacity()
    local curCount, maxCount = self._Control:GetEquipBagCurCountAndMaxCount()
    local warnCount = self._Control:GetTonumberClientConfig("EquipCapacityWarnCount")
    if not XTool.IsNumberValid(warnCount) then
        warnCount = maxCount
    end
    local isWarning = XTool.IsNumberValid(warnCount) and curCount >= warnCount
    local isFull = XTool.IsNumberValid(maxCount) and curCount >= maxCount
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

--region 按钮刷新
-- 刷新筛选条件缓存
function XUiPanelDlcRelinkDropBgEquip:RefreshEquipFilter()
    ---@type XUiDlcRelinkPopupFilter
    local luaUi = XLuaUiManager.GetTopLuaUi("UiDlcRelinkPopupFilter")
    if luaUi then
        local equipMainFactorIds = self._Control:GetEquipFilterFactorIds(self.CurSelectTabIndex, self._Control.EquipUiType.Bg)
        luaUi:RefreshFilter(equipMainFactorIds, self.EquipFilterCache)
    end
end

function XUiPanelDlcRelinkDropBgEquip:RefreshFilterBtn()
    local isFilter = self._Control:CheckEquipFilterActive(self.EquipFilterCache)
    local name = self._Control:GetClientConfig("EquipFilterBtnName", isFilter and 2 or 1)
    self.BtnFilter:SetNameByGroup(0, name)
    self.BtnFilter:SetButtonState(isFilter and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end
--endregion

--region 按钮事件
function XUiPanelDlcRelinkDropBgEquip:RegisterUiEvents()
    self.BtnCompose:AddEventListener(handler(self, self.OnBtnComposeClick))
    self.BtnFilter:AddEventListener(handler(self, self.OnBtnFilterClick))
    self.BtnEquipped:AddEventListener(handler(self, self.OnBtnEquippedClick))
    self.BtnConfirm:AddEventListener(handler(self, self.OnBtnConfirmClick))
end

-- 打开装备合成
function XUiPanelDlcRelinkDropBgEquip:OnBtnComposeClick()
    if self._Control:IsPrepLocked() then
        self._Control:OpenCommonTipCode(XCode.RelinkPrepareLocked)
        return
    end
    XLuaUiManager.Open("UiDlcRelinkEquipCompose")
end

-- 打开装备丢弃界面
function XUiPanelDlcRelinkDropBgEquip:OnBtnDeleteClick()
    XLuaUiManager.Open("UiDlcRelinkEquipDecompose")
end

-- 筛选
function XUiPanelDlcRelinkDropBgEquip:OnBtnFilterClick()
    if XLuaUiManager.IsUiShow("UiDlcRelinkPopupFilter") then
        XLuaUiManager.Close("UiDlcRelinkPopupFilter")
        return
    end
    local equipMainFactorIds = self._Control:GetEquipFilterFactorIds(self.CurSelectTabIndex, self._Control.EquipUiType.Bg)
    XLuaUiManager.Open("UiDlcRelinkPopupFilter", equipMainFactorIds, self.EquipFilterCache, function()
        self:SetupDynamicTable()
        self:RefreshFilterBtn()
    end)
end

-- 打开装备穿戴界面
function XUiPanelDlcRelinkDropBgEquip:OnBtnEquippedClick()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return
    end
    local curCount = self._Control:GetEquipBagCurCountAndMaxCount()
    if curCount <= 0 then
        self._Control:OpenCommonTipText("EquipBagEmpty")
        return
    end
    local wearCharacterId = self._Control:GetEquipWearCharacterId(self.CurSelectEquipUid)
    if not XTool.IsNumberValid(wearCharacterId) then
        return
    end
    local slotIndex = self._Control:GetEquipWearSlotIndex(wearCharacterId, self.CurSelectEquipUid)
    XLuaUiManager.Open("UiDlcRelinkChangeEquipment", wearCharacterId, slotIndex)
end

-- 打开装备强化界面
function XUiPanelDlcRelinkDropBgEquip:OnBtnConfirmClick()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return
    end
    local canEnhance, tipKey, tipCode = self:CheckCanEnhance()
    if not canEnhance then
        if tipCode then
            self._Control:OpenCommonTipCode(tipCode)
        elseif tipKey then
            self._Control:OpenCommonTipText(tipKey)
        end
        return
    end
    XLuaUiManager.Open("UiDlcRelinkEnhanceEquipment", self.CurSelectEquipUid)
end
--endregion

return XUiPanelDlcRelinkDropBgEquip
