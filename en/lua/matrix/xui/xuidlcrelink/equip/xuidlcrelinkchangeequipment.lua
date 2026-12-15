local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiPanelRoleModel = require("XUi/XUiCharacter/XUiPanelRoleModel")
local XUiGridDlcRelinkEquipment = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipment")
local XUiPanelDlcRelinkEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipDetail")
local XUiPanelDlcRelinkChangeEquipMiddle = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkChangeEquipMiddle")
---@class XUiDlcRelinkChangeEquipment : XLuaUi
---@field private _Control XDlcRelinkControl
---@field PanelTabAll XUiButtonGroup
---@field BtnFilter XUiComponent.XUiButton
local XUiDlcRelinkChangeEquipment = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkChangeEquipment")

function XUiDlcRelinkChangeEquipment:OnAwake()
    self.GridEquipment.gameObject:SetActiveEx(false)
    self.BtnType.gameObject:SetActiveEx(false)
    self.None.gameObject:SetActiveEx(false)
    self.PanelBubbleDetail.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    ---@type XUiComponent.XUiButton[]
    self.SlotBtnTabList = {}
    ---@type XDlcRelinkEquipFilterCache
    self.EquipFilterCache = {}
end

---@param characterId number 角色Id
---@param slotIndex number 进入时定位的部位槽位（可选，默认第一个槽位）
function XUiDlcRelinkChangeEquipment:OnStart(characterId, slotIndex)
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    self.CharacterId = characterId
    self.CurSelectSlotIndex = XTool.IsNumberValid(slotIndex) and slotIndex or XEnumConst.DlcRelink.EquipSlotIndex.FirstSlot
    self.CurSelectSlotEquipUid = 0

    self.CurSelectEquipUid = 0
    self.CurSelectGrid = nil

    self:InitSlotTab()
    self:InitDynamicTable()
    self:InitSceneModel()
end

function XUiDlcRelinkChangeEquipment:OnEnable()
    self:RefreshModel()
    self.PanelTabAll:SelectIndex(self.CurSelectSlotIndex)
end

function XUiDlcRelinkChangeEquipment:OnDisable()
    self.EquipFilterCache = {}
    -- 记录所有装备已查看状态
    self._Control:RecordAllEquipViewed()
end

--region 部位页签（5 个固定槽位）
function XUiDlcRelinkChangeEquipment:InitSlotTab()
    self.SlotBtnTabList = {}
    for index = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        ---@type XUiComponent.XUiButton
        local btnTab = XUiHelper.Instantiate(self.BtnType, self.PanelTabAll.transform)
        btnTab.gameObject:SetActiveEx(true)
        local slotTypeIcon = self._Control:GetClientConfig("EquipSlotTypeIcon", index)
        btnTab:SetSprite(slotTypeIcon)
        self.SlotBtnTabList[index] = btnTab
    end
    self.PanelTabAll:Init(self.SlotBtnTabList, handler(self, self.OnSlotTabClick))
end

function XUiDlcRelinkChangeEquipment:OnSlotTabClick(index)
    self.CurSelectSlotIndex = index
    -- 清除词条筛选条件
    self.EquipFilterCache.FactorIds = {}
    self:SetupDynamicTable()
    self:RefreshEquipFilter()
    self:RefreshFilterBtn()
    self:RefreshEquipTabRedPoint()
end
--endregion

--region 装备列表（动态表，按当前部位类型筛选）
function XUiDlcRelinkChangeEquipment:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelEquipScroll)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkEquipment, self, handler(self, self.OnEquipItemClick))
    self.DynamicTable:SetDelegate(self)
end

function XUiDlcRelinkChangeEquipment:SetupDynamicTable()
    self.CurSelectSlotEquipUid = self._Control:GetEquipUidByCharacterId(self.CharacterId, self.CurSelectSlotIndex)
    self.EquipUidList = self._Control:GetEquipUidListByTagType(self.CurSelectSlotIndex, self._Control.EquipUiType.ChangeEquipment, self.EquipFilterCache, self.CharacterId)

    local index = 1
    local isEmpty = XTool.IsTableEmpty(self.EquipUidList)
    self.None.gameObject:SetActiveEx(isEmpty)
    if isEmpty then
        self.CurSelectEquipUid = self.CurSelectSlotEquipUid
        self.CurSelectGrid = nil
    else
        self:SortNewEquipFirst(self.EquipUidList)
        index = self:GetDefaultSelectEquipIndex()
    end

    self.DynamicTable:SetDataSource(self.EquipUidList)
    self.DynamicTable:ReloadDataASync(index)
    self:RefreshEquipDetail()
end

function XUiDlcRelinkChangeEquipment:GetDefaultSelectEquipIndex()
    self.CurSelectGrid = nil
    if XTool.IsNumberValid(self.CurSelectSlotEquipUid) then
        for i, uid in ipairs(self.EquipUidList) do
            if uid == self.CurSelectSlotEquipUid then
                self.CurSelectEquipUid = self.CurSelectSlotEquipUid
                return i
            end
        end
    else
        for i, uid in ipairs(self.EquipUidList) do
            local wearCharacterId = self._Control:GetEquipWearCharacterId(uid)
            if not XTool.IsNumberValid(wearCharacterId) then
                self.CurSelectEquipUid = uid
                return i
            end
        end
    end
    self.CurSelectEquipUid = self.EquipUidList[1]
    return 1
end

---@param grid XUiGridDlcRelinkEquipment
function XUiDlcRelinkChangeEquipment:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local equipUid = self.EquipUidList[index]
        grid:Refresh(equipUid)
        grid:SetHead(self._Control:GetEquipWearCharacterId(equipUid))
        grid:SetPreset(self._Control:CheckEquipIsPresetByEquipUid(equipUid))
        local isSelected = equipUid == self.CurSelectEquipUid
        grid:SetSelect(isSelected)
        if isSelected then
            self.CurSelectGrid = grid
            self:RecordEquipViewed()
        end
        grid:SetRedDot(not self._Control:CheckEquipViewed(equipUid))
    end
end

---@param grid XUiGridDlcRelinkEquipment
function XUiDlcRelinkChangeEquipment:OnEquipItemClick(grid)
    local equipUid = grid:GetEquipUid()
    if equipUid == self.CurSelectEquipUid then
        return
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectEquipUid = equipUid
    self.CurSelectGrid = grid
    self:RefreshEquipDetail()
    self:RecordEquipViewed()
end

-- 将新获得（未查看）的装备按原来的顺序排在列表最前面
---@param equipUidList number[]
function XUiDlcRelinkChangeEquipment:SortNewEquipFirst(equipUidList)
    local n = #equipUidList
    if n <= 1 then
        return
    end
    local newList = {}
    local newCount = 0
    local oldList = {}
    local oldCount = 0
    for i = 1, n do
        local uid = equipUidList[i]
        if not self._Control:CheckEquipViewed(uid) then
            newCount = newCount + 1
            newList[newCount] = uid
        else
            oldCount = oldCount + 1
            oldList[oldCount] = uid
        end
    end
    -- 全部同类型（全新或全旧）无需重排
    if newCount == 0 or oldCount == 0 then
        return
    end
    -- 回写：新装备在前，旧装备在后
    for i = 1, newCount do
        equipUidList[i] = newList[i]
    end
    for i = 1, oldCount do
        equipUidList[newCount + i] = oldList[i]
    end
end

-- 记录装备已查看状态
function XUiDlcRelinkChangeEquipment:RecordEquipViewed()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return
    end
    self._Control:RecordEquipViewed(self.CurSelectEquipUid)
    if self.CurSelectGrid then
        self.CurSelectGrid:SetRedDot(false)
    end
    self:RefreshEquipTabRedPoint()
end

function XUiDlcRelinkChangeEquipment:RefreshEquipTabRedPoint()
    local equipDataList = self._Control:GetEquipsDataList()
    local tabRedDict = {}

    if not XTool.IsTableEmpty(equipDataList) then
        for _, equipData in pairs(equipDataList) do
            local equipType = self._Control:GetEquipType(equipData.TemplateId)
            if not tabRedDict[equipType] and not self._Control:CheckEquipViewed(equipData.Uid) then
                tabRedDict[equipType] = true
            end
        end
    end

    for index, btn in pairs(self.SlotBtnTabList) do
        local isRed = tabRedDict[index] or false
        if btn then
            btn:ShowReddot(isRed)
        end
    end
end
--endregion

--region 中部特性加成总览（预览态）
function XUiDlcRelinkChangeEquipment:InitSceneModel()
    ---@type UnityEngine.Transform
    local root = self.UiModelGo.transform
    self.PanelRoleModel1 = XUiHelper.TryGetComponent(root, "UiNearRoot/PanelRoleModel1")
    self.UiCamFarCharacter = XUiHelper.TryGetComponent(root, "UiFarRoot/UiCamFarCharacter")
    self.UiCamNearCharacter = XUiHelper.TryGetComponent(root, "UiNearRoot/UiCamNearCharacter")
    if self.UiCamFarCharacter then
        self.UiCamFarCharacter.gameObject:SetActiveEx(true)
    end
    if self.UiCamNearCharacter then
        self.UiCamNearCharacter.gameObject:SetActiveEx(true)
    end
end

function XUiDlcRelinkChangeEquipment:RefreshModel()
    if not self.RoleModel then
        ---@type XUiPanelRoleModel
        self.RoleModel = XUiPanelRoleModel.New(self.PanelRoleModel1, self.Name, nil, true)
    end
    self.RoleModel:ShowRoleModel()
    local fashionId = XMVCA.XDlcRelink:GetCharacterFashionId(self.CharacterId)
    local weaponId = XMVCA.XDlcRelink:GetCharacterWeaponId(self.CharacterId)
    self.RoleModel:UpdateRobotModel(nil, self.CharacterId, nil, fashionId, weaponId, nil, nil, self.PanelRoleModel1, self.Name)
end

-- 构建穿戴当前选中装备后的装备快照（用于预览加成）
function XUiDlcRelinkChangeEquipment:BuildPreviewEquipUids()
    local equipDict = self._Control:GetWearEquipUidsByCharacterId(self.CharacterId)
    local equipUids = {}
    local fromSlot = 0

    for slotIndex = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        local uid = equipDict[slotIndex]
        if XTool.IsNumberValid(uid) then
            equipUids[slotIndex] = uid
            if uid == self.CurSelectEquipUid then
                fromSlot = slotIndex
            end
        end
    end

    -- 选中装备可穿戴时，预览穿到当前部位
    if self:CheckCurrentEquipCanWear() then
        equipUids[self.CurSelectSlotIndex] = self.CurSelectEquipUid
        -- 选中装备原本穿在其他部位时，原部位置空
        if fromSlot > 0 and fromSlot ~= self.CurSelectSlotIndex then
            equipUids[fromSlot] = nil
        end
    end
    return equipUids
end

-- 刷新中部面板（评分 + 特性加成总览）
function XUiDlcRelinkChangeEquipment:RefreshPanelMiddle()
    if not self.MiddleNode then
        ---@type XUiPanelDlcRelinkChangeEquipMiddle
        self.MiddleNode = XUiPanelDlcRelinkChangeEquipMiddle.New(self.PanelMiddle, self)
    end
    self.MiddleNode:Open()
    self.MiddleNode:Refresh(self.CharacterId)
end

--- 提供给 XUiPanelDlcRelinkEquipDetail 调用：判断条件词条在预览穿戴下是否解锁
---@param attribute XDlcRelinkEquipAttribute
function XUiDlcRelinkChangeEquipment:CheckEquipFactorIsUnlock(attribute)
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return true, ""
    end
    if not self._Control:CheckFactorIsConditionalFactor(attribute.FactorId) then
        return true, ""
    end
    local equipUids = self:BuildPreviewEquipUids()
    return self._Control:CheckEquipFactorIsUnlock(attribute.FactorId, self.CharacterId, equipUids)
end
--endregion

--region 右侧装备详情
function XUiDlcRelinkChangeEquipment:RefreshEquipDetail()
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
    self:RefreshPanelMiddle()
    self:RefreshBtn()
end

-- 检查当前选中装备是否可穿戴
function XUiDlcRelinkChangeEquipment:CheckCurrentEquipCanWear()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return false
    end
    return self.CurSelectSlotEquipUid ~= self.CurSelectEquipUid
end
--endregion

--region 按钮刷新
function XUiDlcRelinkChangeEquipment:RefreshBtn()
    local isLocked = self._Control:IsPrepLocked()
    self.BtnCompose:SetDisable(isLocked)
    local isValidEquip = XTool.IsNumberValid(self.CurSelectEquipUid)
    -- 强化按钮
    self.BtnReform.gameObject:SetActiveEx(isValidEquip)
    if isValidEquip then
        -- 无副词条槽 / 无同部位装备 / 锁定状态 均置灰
        local isHasSlot = self._Control:CheckEquipHasDeputyFactorSlot(self.CurSelectEquipUid)
        local isHasSameType = self._Control:CheckHasSameTypeEquip(self.CurSelectEquipUid)
        self.BtnReform:SetDisable(not isHasSlot or not isHasSameType or isLocked)
    end

    -- 穿戴(更换) / 卸下
    if not isValidEquip then
        self.BtnReplace.gameObject:SetActiveEx(false)
        self.BtnRemove.gameObject:SetActiveEx(false)
        return
    end
    local isCanWear = self:CheckCurrentEquipCanWear()
    self.BtnReplace.gameObject:SetActiveEx(isCanWear)
    self.BtnRemove.gameObject:SetActiveEx(not isCanWear)
    if isCanWear then
        -- 当前部位有装备=更换(2)，无装备=穿戴(1)
        local operateType = XTool.IsNumberValid(self.CurSelectSlotEquipUid) and 2 or 1
        self.BtnReplace:SetNameByGroup(0, self._Control:GetClientConfig("EquipBagBtnReplaceDesc", operateType))
    end
end

-- 刷新筛选条件缓存
function XUiDlcRelinkChangeEquipment:RefreshEquipFilter()
    ---@type XUiDlcRelinkPopupFilter
    local luaUi = XLuaUiManager.GetTopLuaUi("UiDlcRelinkPopupFilter")
    if luaUi then
        local equipMainFactorIds = self._Control:GetEquipFilterFactorIds(self.CurSelectSlotIndex, self._Control.EquipUiType.ChangeEquipment, self.CharacterId)
        luaUi:RefreshFilter(equipMainFactorIds, self.EquipFilterCache)
    end
end

function XUiDlcRelinkChangeEquipment:RefreshFilterBtn()
    local isFilter = self._Control:CheckEquipFilterActive(self.EquipFilterCache)
    local name = self._Control:GetClientConfig("EquipFilterBtnName", isFilter and 2 or 1)
    self.BtnFilter:SetNameByGroup(0, name)
    self.BtnFilter:SetButtonState(isFilter and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end
--endregion

--region 气泡详情
-- 显示气泡详情
---@param targetTransform UnityEngine.RectTransform
---@param desc string|nil 说明文本，为空时沿用界面当前文本
function XUiDlcRelinkChangeEquipment:OnShowPanelDetail(targetTransform, desc)
    XUiDlcRelinkBubbleTip.Show(self, targetTransform, desc)
end

function XUiDlcRelinkChangeEquipment:OnBtnDetailCloseClick()
    XUiDlcRelinkBubbleTip.Hide(self)
end
--endregion

--region 词条溢出确认
--- 构建穿戴指定装备到指定部位后的快照
function XUiDlcRelinkChangeEquipment:BuildWearEquipSnapshot(targetSlotIndex, equipUid)
    local equipDict = self._Control:GetWearEquipUidsByCharacterId(self.CharacterId)
    local equipUids = {}
    local fromSlot = 0
    for slotIndex = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        local uid = equipDict[slotIndex]
        if XTool.IsNumberValid(uid) then
            equipUids[slotIndex] = uid
            if uid == equipUid then
                fromSlot = slotIndex
            end
        end
    end
    equipUids[targetSlotIndex] = equipUid
    if fromSlot > 0 and fromSlot ~= targetSlotIndex then
        equipUids[fromSlot] = nil
    end
    return equipUids
end

--- 穿戴前检查词条等级溢出，溢出则二次确认
function XUiDlcRelinkChangeEquipment:CheckAndConfirmFactorOverflow(targetSlotIndex, equipUid, callback)
    local equipUids = self:BuildWearEquipSnapshot(targetSlotIndex, equipUid)
    local overflowList = self._Control:CheckEquipFactorLevelOverflow(self.CharacterId, equipUids, equipUid)
    if not XTool.IsTableEmpty(overflowList) then
        local title = self._Control:GetClientConfig("TipTitle")
        local data = self._Control:GetClientConfigParams("EquipFactorOverflowWearTipContent")
        local content = data[1] or ""
        local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "EquipFactorOverflowWearTip" }
        local descriptions = {}
        local factorOverflowDesc = self._Control:GetClientConfig("EquipFactorOverflowDesc")
        for _, info in ipairs(overflowList) do
            table.insert(descriptions, string.format(factorOverflowDesc, info.Name, info.CurLevel, info.MaxLevel))
        end
        content = XUiHelper.ConvertLineBreakSymbol(content)
        content = XUiHelper.FormatText(content, table.concat(descriptions, "\n"))
        self._Control:OpenCommonTipDialog(title, content, nil, callback, extraData)
        return
    end
    if callback then
        callback()
    end
end

--- 穿戴前检查装备被其他角色穿戴，需要时二次确认
function XUiDlcRelinkChangeEquipment:WearEquipWithAllConfirms(targetSlotIndex, equipUid, onComplete)
    self:CheckAndConfirmFactorOverflow(targetSlotIndex, equipUid, function()
        self:CheckAndConfirmEquipReplace(targetSlotIndex, equipUid, onComplete)
    end)
end

--- 检查界面有效性及装备请求条件
function XUiDlcRelinkChangeEquipment:CheckCanRequestWearEquip()
    if XTool.UObjIsNil(self.GameObject) then
        return false
    end
    -- 确认弹窗期间可能进入准备、匹配或锁定，发请求前重新检查。
    return self._Control:AbleSyncDataToMatchServer()
end

--- 检查后发送穿戴请求
function XUiDlcRelinkChangeEquipment:RequestWearEquip(targetSlotIndex, equipUid, onComplete)
    if not self:CheckCanRequestWearEquip() then
        return
    end
    self._Control:RequestWearEquip(self.CharacterId, targetSlotIndex, equipUid, onComplete)
end

--- 装备被其他角色穿戴时确认更换
function XUiDlcRelinkChangeEquipment:CheckAndConfirmEquipReplace(targetSlotIndex, equipUid, onComplete)
    if not self:CheckCanRequestWearEquip() then
        return
    end
    local wearCharacterId = self._Control:GetEquipWearCharacterId(equipUid)
    if XTool.IsNumberValid(wearCharacterId) and wearCharacterId ~= self.CharacterId then
        local characterName = XMVCA.XCharacter:GetCharacterLogName(wearCharacterId)
        local title = self._Control:GetClientConfig("TipTitle")
        local data = self._Control:GetClientConfigParams("EquipReplaceWearTipContent")
        local content = string.format(data[1] or "", characterName)
        local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "EquipReplaceWearTip" }
        self._Control:OpenCommonTipDialog(title, content, nil, function()
            self:RequestWearEquip(targetSlotIndex, equipUid, onComplete)
        end, extraData)
        return
    end
    self:RequestWearEquip(targetSlotIndex, equipUid, onComplete)
end
--endregion

--region 按钮事件
function XUiDlcRelinkChangeEquipment:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnFilter:AddEventListener(handler(self, self.OnBtnFilterClick))
    self.BtnReform:AddEventListener(handler(self, self.OnBtnReformClick))
    self.BtnReplace:AddEventListener(handler(self, self.OnBtnReplaceClick))
    self.BtnRemove:AddEventListener(handler(self, self.OnBtnRemoveClick))
    self.BtnDetailClose:AddEventListener(handler(self, self.OnBtnDetailCloseClick))
    self.BtnCompose:AddEventListener(handler(self, self.OnBtnComposeClick))
end

function XUiDlcRelinkChangeEquipment:OnBtnBackClick()
    XLuaUiManager.SafeClose("UiDlcRelinkPopupFilter")
    self:Close()
end

function XUiDlcRelinkChangeEquipment:OnBtnFilterClick()
    if XLuaUiManager.IsUiShow("UiDlcRelinkPopupFilter") then
        XLuaUiManager.Close("UiDlcRelinkPopupFilter")
        return
    end
    local equipMainFactorIds = self._Control:GetEquipFilterFactorIds(self.CurSelectSlotIndex, self._Control.EquipUiType.ChangeEquipment, self.CharacterId)
    XLuaUiManager.Open("UiDlcRelinkPopupFilter", equipMainFactorIds, self.EquipFilterCache, function()
        self:SetupDynamicTable()
        self:RefreshFilterBtn()
    end)
end

-- 强化
function XUiDlcRelinkChangeEquipment:OnBtnReformClick()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return
    end
    -- 锁定状态
    if self._Control:IsPrepLocked() then
        self._Control:OpenCommonTipCode(XCode.RelinkPrepareLocked)
        return
    end
    -- 无副词条槽
    if not self._Control:CheckEquipHasDeputyFactorSlot(self.CurSelectEquipUid) then
        self._Control:OpenCommonTipText("EquipReformAbsorbFullTips")
        return
    end
    -- 无同部位装备
    if not self._Control:CheckHasSameTypeEquip(self.CurSelectEquipUid) then
        self._Control:OpenCommonTipText("EquipReformNeedSameTypeTips")
        return
    end
    XLuaUiManager.Open("UiDlcRelinkEnhanceEquipment", self.CurSelectEquipUid)
end

-- 穿戴 / 更换
function XUiDlcRelinkChangeEquipment:OnBtnReplaceClick()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return
    end
    if not self:CheckCurrentEquipCanWear() then
        return
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self:WearEquipWithAllConfirms(self.CurSelectSlotIndex, self.CurSelectEquipUid, function()
        self:SetupDynamicTable()
    end)
end

-- 卸下
function XUiDlcRelinkChangeEquipment:OnBtnRemoveClick()
    if not XTool.IsNumberValid(self.CurSelectEquipUid) then
        return
    end
    if self:CheckCurrentEquipCanWear() then
        return
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self._Control:RequestUnWearEquip(self.CharacterId, self.CurSelectSlotIndex, function()
        self:SetupDynamicTable()
    end)
end

-- 铸造
function XUiDlcRelinkChangeEquipment:OnBtnComposeClick()
    if self._Control:IsPrepLocked() then
        self._Control:OpenCommonTipCode(XCode.RelinkPrepareLocked)
        return
    end
    XLuaUiManager.SafeClose("UiDlcRelinkPopupFilter")
    XLuaUiManager.Open("UiDlcRelinkEquipCompose", true)
end

--endregion

return XUiDlcRelinkChangeEquipment
