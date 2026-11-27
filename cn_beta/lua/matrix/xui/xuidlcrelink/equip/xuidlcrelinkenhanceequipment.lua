local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiPanelDlcRelinkEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipDetail")
local XUiPanelDlcRelinkAbsorbEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkAbsorbEquipDetail")
local XUiPanelDlcRelinkEnhanceEquipSelect = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEnhanceEquipSelect")
local XUiPanelDlcRelinkEnhanceCatalystSelect = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEnhanceCatalystSelect")
local XUiGridDlcRelinkEquipSlot = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipSlot")
local XUiGridDlcRelinkEquipCatalyst = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipCatalyst")
---@class XUiDlcRelinkEnhanceEquipment : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkEnhanceEquipment = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkEnhanceEquipment")

function XUiDlcRelinkEnhanceEquipment:OnAwake()
    self.TxtEmpty.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    local itemIds = { XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin }
    self.AssetPanel = XUiHelper.NewPanelActivityAssetSafe(itemIds, self.PanelSpecialTool, self, nil, function(_, index)
        local itemId = itemIds[index]
        XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", itemId)
    end)
end

---@param equipUid number 目标装备（被强化）Uid
function XUiDlcRelinkEnhanceEquipment:OnStart(equipUid)
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    self.MainEquipUid = equipUid        -- 目标（被强化）装备
    self.ReformEquipUids = { 0, 0 }     -- 消耗（被吸收）装备（索引 1 为右槽，索引 2 为左槽；缩回单槽只移除索引 2）
    self.ReformSlotCount = 1            -- 消耗装备槽位数（1 或 2）
    self.CurReformSlotIndex = 1         -- 当前选中消耗装备槽位索引（1 或 2）
    ---@type { EquipUid:number, SlotIndex:number, Attributes:XDlcRelinkEquipAttribute[], Quality:number }[]
    self.ReformFactorSources = {}       -- 合并词条列表：主词条在前、组内品质降序，保留完整槽组
    self.CatalystItemId = 0             -- 辅料
    self.SelectedSourceIndices = {}     -- 合并词条列表的选择序号
    -- 默认选中消耗装备槽位
    self.CurSlotType = self._Control.EnhanceOperateSlotType.Reform

    self:InitSlots()
    self:InitDetailPanels()
end

function XUiDlcRelinkEnhanceEquipment:OnEnable()
    self:RefreshSlots()
    self:SelectSlot(self.CurSlotType)
end

--region 装备与辅料槽位
function XUiDlcRelinkEnhanceEquipment:InitSlots()
    -- 目标装备槽（被强化）
    ---@type XUiGridDlcRelinkEquipSlot
    self.MainSlotNode = XUiGridDlcRelinkEquipSlot.New(self.MainEquipSlot, self, handler(self, self.OnMainSlotClick))
    self.MainSlotNode:Open()
    -- 消耗装备槽（被吸收）
    self.ReformEquipSlot.gameObject:SetActiveEx(false)
    ---@type XUiGridDlcRelinkEquipSlot[]
    self.ReformSlotNodes = {}
    for index = 1, #self.ReformEquipUids do
        local go = XUiHelper.Instantiate(self.ReformEquipSlot, self.ReformEquip)
        go.transform:SetAsFirstSibling()
        self.ReformSlotNodes[index] = XUiGridDlcRelinkEquipSlot.New(go, self, function()
            self:OnReformSlotClick(index)
        end)
    end
    -- 辅料槽
    ---@type XUiGridDlcRelinkEquipCatalyst
    self.CatalystNode = XUiGridDlcRelinkEquipCatalyst.New(self.GridCatalyst, self, handler(self, self.OnCatalystSlotClick))
    self.CatalystNode:Open()
end

function XUiDlcRelinkEnhanceEquipment:RefreshSlots()
    -- 目标装备槽
    self.MainSlotNode:Refresh(self.MainEquipUid)
    self.MainSlotNode:SetSelect(self.CurSlotType == self._Control.EnhanceOperateSlotType.Main)
    -- 消耗装备槽
    for index, node in ipairs(self.ReformSlotNodes) do
        if index <= self.ReformSlotCount then
            node:Open()
            node:Refresh(self.ReformEquipUids[index])
            node:SetSelect(self.CurSlotType == self._Control.EnhanceOperateSlotType.Reform and index == self.CurReformSlotIndex)
        else
            node:Close()
        end
    end
    -- 刷新消耗装备的全部词条列表
    self:RefreshReformFactorSources()
    -- 刷新单槽/双槽显示
    local isSingleSlot = self.ReformSlotCount == 1
    self.PanelBg1.gameObject:SetActiveEx(isSingleSlot)
    self.PanelBg2.gameObject:SetActiveEx(not isSingleSlot)
    self.BtnAddSelect.gameObject:SetActiveEx(isSingleSlot)
    self.BtnMinusSelect.gameObject:SetActiveEx(not isSingleSlot)
    -- 辅料槽
    self.CatalystNode:Refresh(self.CatalystItemId)
    self.CatalystNode:SetSelect(self.CurSlotType == self._Control.EnhanceOperateSlotType.Catalyst)

    self:RefreshRemoveBtn()
    self:RefreshEquipDetail()
    self:RefreshPanelTip()
    self:RefreshPreviewTitle()
    self:RefreshDeleteModeView()
end

-- 选中槽位 -> 切换左侧列表内容
function XUiDlcRelinkEnhanceEquipment:SelectSlot(slotType, reformSlotIndex)
    -- 切换槽位时退出删除特性态
    if self.IsDeleteMode then
        self:SetDeleteMode(false)
    end
    self.CurSlotType = slotType
    self.CurReformSlotIndex = reformSlotIndex or self.CurReformSlotIndex
    self.PanelUnselected.gameObject:SetActiveEx(slotType == self._Control.EnhanceOperateSlotType.None)
    self.MainSlotNode:SetSelect(slotType == self._Control.EnhanceOperateSlotType.Main)
    for index, node in ipairs(self.ReformSlotNodes) do
        node:SetSelect(slotType == self._Control.EnhanceOperateSlotType.Reform and index == self.CurReformSlotIndex)
    end
    self.CatalystNode:SetSelect(slotType == self._Control.EnhanceOperateSlotType.Catalyst)
    self:RefreshLeftPanel()
end

function XUiDlcRelinkEnhanceEquipment:OnMainSlotClick()
    if self.CurSlotType == self._Control.EnhanceOperateSlotType.Main then
        return
    end
    self:SelectSlot(self._Control.EnhanceOperateSlotType.Main)
end

function XUiDlcRelinkEnhanceEquipment:OnReformSlotClick(index)
    if self.CurSlotType == self._Control.EnhanceOperateSlotType.Reform and self.CurReformSlotIndex == index then
        return
    end
    self:SelectSlot(self._Control.EnhanceOperateSlotType.Reform, index)
end

function XUiDlcRelinkEnhanceEquipment:OnCatalystSlotClick()
    if self.CurSlotType == self._Control.EnhanceOperateSlotType.Catalyst then
        return
    end
    self:SelectSlot(self._Control.EnhanceOperateSlotType.Catalyst)
end

function XUiDlcRelinkEnhanceEquipment:OnBtnAddSelectClick()
    self.ReformSlotCount = 2
    self:SelectSlot(self._Control.EnhanceOperateSlotType.Reform, 2)
    self:RefreshSlots()
end

function XUiDlcRelinkEnhanceEquipment:OnBtnMinusSelectClick()
    self.ReformEquipUids[2] = 0
    self.ReformSlotCount = 1
    self.SelectedSourceIndices = {}
    self:SelectSlot(self._Control.EnhanceOperateSlotType.Reform, 1)
    self:RefreshSlots()
end

function XUiDlcRelinkEnhanceEquipment:GetCurrentReformEquipUid()
    return self.ReformEquipUids[self.CurReformSlotIndex]
end

function XUiDlcRelinkEnhanceEquipment:GetReformEquipCount()
    local count = 0
    for index = 1, self.ReformSlotCount do
        if XTool.IsNumberValid(self.ReformEquipUids[index]) then
            count = count + 1
        end
    end
    return count
end

function XUiDlcRelinkEnhanceEquipment:HasReformEquip()
    return self:GetReformEquipCount() > 0
end

function XUiDlcRelinkEnhanceEquipment:HasLockedReformEquip()
    for index = 1, self.ReformSlotCount do
        local equipUid = self.ReformEquipUids[index]
        if XTool.IsNumberValid(equipUid) and self._Control:GetEquipIsLockedByEquipUid(equipUid) then
            return true
        end
    end
    return false
end

-- 当前操作槽以外的已放入装备不可重复使用。
function XUiDlcRelinkEnhanceEquipment:IsEquipInOtherSlot(equipUid)
    local isReform = self.CurSlotType == self._Control.EnhanceOperateSlotType.Reform
    if isReform and self.MainEquipUid == equipUid then
        return true
    end
    for index = 1, self.ReformSlotCount do
        if (not isReform or index ~= self.CurReformSlotIndex) and self.ReformEquipUids[index] == equipUid then
            return true
        end
    end
    return false
end

-- 主词条在前、副词条在后，各组按品质降序；同品质按槽号升序、装备Uid降序。
function XUiDlcRelinkEnhanceEquipment:RefreshReformFactorSources()
    local sources = {}
    for index = self.ReformSlotCount, 1, -1 do
        local equipUid = self.ReformEquipUids[index]
        if XTool.IsNumberValid(equipUid) then
            local mainFactors = self._Control:GetEquipAllMainFactorByUid(equipUid)
            if not XTool.IsTableEmpty(mainFactors) then
                sources[#sources + 1] = { EquipUid = equipUid, SlotIndex = XEnumConst.DlcRelink.MainFactorInheritSlotIndex, Attributes = mainFactors }
            end
            local templateId = self._Control:GetEquipTemplateIdByEquipUid(equipUid)
            local maxSlotCount = self._Control:GetEquipDeputyFactorMaxSlotCount(templateId)
            for slotIndex = 1, maxSlotCount do
                local slot = self._Control:GetEquipDeputyFactorByUid(equipUid, slotIndex)
                if slot and not XTool.IsTableEmpty(slot.Attributes) then
                    sources[#sources + 1] = { EquipUid = equipUid, SlotIndex = slotIndex, Attributes = slot.Attributes }
                end
            end
        end
    end
    -- 双词条按组内最高品质参与排序，不改动组内词条顺序。
    for _, source in ipairs(sources) do
        local maxQuality = 0
        for _, attribute in ipairs(source.Attributes) do
            maxQuality = math.max(maxQuality, self._Control:GetEquipQuality(attribute.EquipTemplate))
        end
        source.Quality = maxQuality
    end
    table.sort(sources, function(a, b)
        local isMainA = a.SlotIndex == XEnumConst.DlcRelink.MainFactorInheritSlotIndex
        local isMainB = b.SlotIndex == XEnumConst.DlcRelink.MainFactorInheritSlotIndex
        if isMainA ~= isMainB then
            return isMainA
        end
        if a.Quality ~= b.Quality then
            return a.Quality > b.Quality
        end
        if a.SlotIndex ~= b.SlotIndex then
            return a.SlotIndex < b.SlotIndex
        end
        return a.EquipUid > b.EquipUid
    end)
    local previousSources = self.ReformFactorSources
    self.ReformFactorSources = sources
    self:RefreshReformFactorSelection(previousSources)
end

-- 普通刷新按装备Uid和原槽号保留勾选，避免列表重排后选择漂移。
function XUiDlcRelinkEnhanceEquipment:RefreshReformFactorSelection(previousSources)
    if not self:IsSelfChooseCatalyst() or #self.SelectedSourceIndices == 0 then
        self.SelectedSourceIndices = {}
        return
    end

    local selectedSlotsByEquip = {}
    for _, sourceIndex in ipairs(self.SelectedSourceIndices) do
        local source = previousSources[sourceIndex]
        if source then
            local selectedSlots = selectedSlotsByEquip[source.EquipUid]
            if not selectedSlots then
                selectedSlots = {}
                selectedSlotsByEquip[source.EquipUid] = selectedSlots
            end
            selectedSlots[source.SlotIndex] = true
        end
    end

    local selectedSourceIndices = {}
    local maxChooseCount = self:GetEnhanceInheritCount()
    for sourceIndex, source in ipairs(self.ReformFactorSources) do
        if #selectedSourceIndices >= maxChooseCount then
            break
        end
        local selectedSlots = selectedSlotsByEquip[source.EquipUid]
        if selectedSlots and selectedSlots[source.SlotIndex] then
            selectedSourceIndices[#selectedSourceIndices + 1] = sourceIndex
        end
    end
    self.SelectedSourceIndices = selectedSourceIndices
end

-- 生成本次材料快照；随机时槽位列表为空，自选时保留每件装备的原槽位索引。
---@return XDlcRelinkAbsorbEquipInfo[]
function XUiDlcRelinkEnhanceEquipment:GetAbsorbEquipList()
    local absorbEquipList, absorbEquipByUid = {}, {}
    for index = self.ReformSlotCount, 1, -1 do
        local equipUid = self.ReformEquipUids[index]
        if XTool.IsNumberValid(equipUid) then
            -- 未选继承词条的材料也保留在列表中，参与本次消耗。
            local absorbEquipInfo = { EquipUid = equipUid, InheritSlotsIndex = {} }
            absorbEquipList[#absorbEquipList + 1] = absorbEquipInfo
            absorbEquipByUid[equipUid] = absorbEquipInfo
        end
    end
    if self:IsSelfChooseCatalyst() then
        for _, sourceIndex in ipairs(self.SelectedSourceIndices) do
            local source = self.ReformFactorSources[sourceIndex]
            local slots = absorbEquipByUid[source.EquipUid].InheritSlotsIndex
            slots[#slots + 1] = source.SlotIndex
        end
    end
    return absorbEquipList
end
--endregion

--region 左侧面板
-- 根据当前选中槽位刷新左侧面板内容（装备列表/辅料列表）
function XUiDlcRelinkEnhanceEquipment:RefreshLeftPanel()
    if self.CurSlotType == self._Control.EnhanceOperateSlotType.None then
        self:CloseEquipSelect()
        self:CloseItemSelect()
        return
    end
    if self.CurSlotType == self._Control.EnhanceOperateSlotType.Catalyst then
        self:CloseEquipSelect()
        self:RefreshItemSelect()
    else
        self:CloseItemSelect()
        self:RefreshEquipSelect()
    end
end

function XUiDlcRelinkEnhanceEquipment:RefreshEquipSelect()
    if not self.EquipSelectNode then
        ---@type XUiPanelDlcRelinkEnhanceEquipSelect
        self.EquipSelectNode = XUiPanelDlcRelinkEnhanceEquipSelect.New(self.PanelEquipSelected, self)
    end
    self.EquipSelectNode:Open()
    self.EquipSelectNode:Refresh(self.CurSlotType)
end

function XUiDlcRelinkEnhanceEquipment:CloseEquipSelect()
    if self.EquipSelectNode then
        self.EquipSelectNode:Close()
    else
        self.PanelEquipSelected.gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkEnhanceEquipment:RefreshItemSelect()
    if not self.CatalystSelectNode then
        ---@type XUiPanelDlcRelinkEnhanceCatalystSelect
        self.CatalystSelectNode = XUiPanelDlcRelinkEnhanceCatalystSelect.New(self.PanelCatalystSelected, self)
    end
    self.CatalystSelectNode:Open()
    self.CatalystSelectNode:Refresh()
end

function XUiDlcRelinkEnhanceEquipment:CloseItemSelect()
    if self.CatalystSelectNode then
        self.CatalystSelectNode:Close()
    else
        self.PanelCatalystSelected.gameObject:SetActiveEx(false)
    end
end

-- 左侧装备点击回调
---@param equipUid number
function XUiDlcRelinkEnhanceEquipment:OnLeftEquipSelect(equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return false
    end

    if self:IsEquipInOtherSlot(equipUid) then
        self._Control:OpenCommonTipText("EquipReformSelectSameEquipTip")
        return false
    end
    if self.CurSlotType == self._Control.EnhanceOperateSlotType.Main then
        -- 更换目标装备：切换后若消耗装备不适用则移除
        self.MainEquipUid = equipUid
        self.SelectedSourceIndices = {}
        for index = 1, self.ReformSlotCount do
            local reformEquipUid = self.ReformEquipUids[index]
            if XTool.IsNumberValid(reformEquipUid) and not self:CheckSameRelinkType(self.MainEquipUid, reformEquipUid) then
                self.ReformEquipUids[index] = 0
            end
        end
    elseif self.CurSlotType == self._Control.EnhanceOperateSlotType.Reform then
        -- 更换消耗装备
        self.ReformEquipUids[self.CurReformSlotIndex] = equipUid
        self.SelectedSourceIndices = {}
    end
    self:RefreshSlots()
    return true
end

-- 左侧列表项取消回调
function XUiDlcRelinkEnhanceEquipment:OnLeftEquipRemove()
    if self.CurSlotType ~= self._Control.EnhanceOperateSlotType.Reform then
        return false
    end
    self.ReformEquipUids[self.CurReformSlotIndex] = 0
    self.SelectedSourceIndices = {}
    self:RefreshSlots()
    return true
end

-- 检查两件装备是否同类型（同类型才能进行强化吸收）
function XUiDlcRelinkEnhanceEquipment:CheckSameRelinkType(equipUidA, equipUidB)
    local typeA = self._Control:GetEquipType(self._Control:GetEquipTemplateIdByEquipUid(equipUidA))
    local typeB = self._Control:GetEquipType(self._Control:GetEquipTemplateIdByEquipUid(equipUidB))
    return typeA == typeB
end

-- 左侧辅料点击回调：置入/移除辅料槽（itemId=0 表示移除）
---@param itemId number
function XUiDlcRelinkEnhanceEquipment:OnCatalystSelect(itemId)
    self.CatalystItemId = itemId or 0
    -- 切换/移除辅料时清空已勾选的继承槽位
    self.SelectedSourceIndices = {}
    self:RefreshSlots()
    return true
end
--endregion

--region 装备详情
function XUiDlcRelinkEnhanceEquipment:InitDetailPanels()
    -- 右侧：被强化（目标）装备详情
    ---@type XUiPanelDlcRelinkEquipDetail
    self.MainDetailNode = XUiPanelDlcRelinkEquipDetail.New(self.PanelMainDetail, self)
    self.MainDetailNode:SetIsShowDetail(true)
    -- 中部：消耗（被吸收）装备词条详情
    ---@type XUiPanelDlcRelinkAbsorbEquipDetail
    self.ReformDetailNode = XUiPanelDlcRelinkAbsorbEquipDetail.New(self.PanelReformDetail, self)
    self.ReformDetailNode:SetIsShowDetail(true)
    self.ReformDetailNode:SetShowNone(false) -- 消耗装备详情不显示空槽
    self.OnReformFactorChooseCallback = handler(self, self.OnReformFactorChoose)
end

function XUiDlcRelinkEnhanceEquipment:RefreshEquipDetail()
    -- 右侧：被强化装备
    if XTool.IsNumberValid(self.MainEquipUid) then
        self.MainDetailNode:Open()
        self.MainDetailNode:Refresh(self.MainEquipUid, true)
    else
        self.MainDetailNode:Close()
    end

    -- 中部：消耗装备（未放入则隐藏，显示空提示）
    local hasReform = self:HasReformEquip()
    self.TxtEmpty.gameObject:SetActiveEx(not hasReform)
    if hasReform then
        self.ReformDetailNode:Open()
        local isSelfChoose = self:IsSelfChooseCatalyst()
        self.ReformDetailNode:SetChooseMode(isSelfChoose, self:GetEnhanceInheritCount(), self.OnReformFactorChooseCallback, self.SelectedSourceIndices)
        self.ReformDetailNode:RefreshSources(self.ReformFactorSources)
    else
        self.ReformDetailNode:SetChooseMode()
        self.ReformDetailNode:Close()
    end
end

function XUiDlcRelinkEnhanceEquipment:OnReformFactorChoose(sourceIndices)
    self.SelectedSourceIndices = sourceIndices
    self:RefreshPanelTip()
    self:RefreshPreviewTitle()
    self.MainDetailNode:Refresh(self.MainEquipUid, true)
    self:RefreshDeleteModeView()
end

-- 供 XUiPanelDlcRelinkEquipDetail 查询完整空槽列表
-- 右侧被强化装备：未放消耗装备时全常态；放入后前 N 个为预览态，超出实际空槽数的项带警告角标
---@param emptyCount number 实际空副词条槽数量
function XUiDlcRelinkEnhanceEquipment:GetEquipNoneList(emptyCount)
    -- 未放入消耗装备：全部常态空槽
    if not self:HasReformEquip() then
        return nil
    end

    local isSelfChoose = self:IsSelfChooseCatalyst()
    local inheritCount = self:GetEnhanceInheritCount()
    local total = math.max(emptyCount, inheritCount)
    local randomDesc = self._Control:GetAbsorbMaterialEffectDesc(self.CatalystItemId)

    local list = {}
    for i = 1, total do
        if i > inheritCount then
            -- 剩余空槽：常态
            list[i] = { State = self._Control.EquipNoneState.Normal }
        else
            local isEffective = i <= emptyCount -- 超出实际空槽数则挂警告角标
            if isSelfChoose then
                -- 自选辅料：按槽组展示完整词条，未勾选显示可填入
                local sourceIndex = self.SelectedSourceIndices[i]
                if sourceIndex ~= nil then
                    local factorName, factorDesc = self:GetEnhanceSlotFactorInfo(sourceIndex)
                    list[i] = {
                        State = self._Control.EquipNoneState.PendingSelected,
                        IsEffective = isEffective,
                        FactorName = factorName,
                        Desc = factorDesc,
                    }
                else
                    list[i] = { State = self._Control.EquipNoneState.PendingSelect, IsEffective = isEffective, Desc = randomDesc }
                end
            else
                -- 随机辅料：随机预览
                list[i] = { State = self._Control.EquipNoneState.PendingRandom, IsEffective = isEffective, Desc = randomDesc }
            end
        end
    end
    return list
end

-- 获取合并词条列表中指定槽组的完整名称与说明
---@param sourceIndex number 合并词条列表索引
function XUiDlcRelinkEnhanceEquipment:GetEnhanceSlotFactorInfo(sourceIndex)
    local source = self.ReformFactorSources[sourceIndex]
    local attributes = source and source.Attributes
    if XTool.IsTableEmpty(attributes) then
        return "", ""
    end
    local names, descriptions = {}, {}
    for _, attribute in ipairs(attributes) do
        local factorId = attribute.FactorId
        names[#names + 1] = self._Control:GetFactorDescName(factorId)
        local desc = self._Control:GetFactorDescDesc(factorId)
        if not string.IsNilOrEmpty(desc) then
            descriptions[#descriptions + 1] = desc
        end
    end
    return table.concat(names, " + "), table.concat(descriptions, "\n")
end

-- 本次强化可继承的槽组数
function XUiDlcRelinkEnhanceEquipment:GetEnhanceInheritCount()
    -- 随机（含无辅料）：继承 1 条
    if not self:IsSelfChooseCatalyst() then
        return 1
    end
    -- 自选上限不能超过消耗装备的实际槽组数，双词条仍算一组。
    local count = self._Control:GetAbsorbMaterialInheritSlotNum(self.CatalystItemId)
    if not self:HasReformEquip() then
        return count
    end
    local curSlotsNum, maxSlotsNum = self._Control:GetEquipDeputyFactorSlotsCurCountAndMaxCount(self.MainEquipUid)
    -- 目标装备剩余空槽数（不为负）
    local emptyCount = math.max(maxSlotsNum - curSlotsNum, 0)
    local sourceCount = #self.ReformFactorSources
    return math.min(count, sourceCount, emptyCount)
end

-- 本次强化后目标装备的预览副槽数量 = 当前已有副槽 + 本次将新增副槽（供强化校验使用）
function XUiDlcRelinkEnhanceEquipment:GetPreviewFactorCount()
    if not XTool.IsNumberValid(self.MainEquipUid) then
        return 0, 0, 0
    end
    local curSlotsNum, maxSlotsNum = self._Control:GetEquipDeputyFactorSlotsCurCountAndMaxCount(self.MainEquipUid)
    local addCount = 0
    if self:HasReformEquip() then
        addCount = self:IsSelfChooseCatalyst() and #self.SelectedSourceIndices or 1
    end
    return curSlotsNum + addCount, curSlotsNum, maxSlotsNum
end

-- 是否为自选类辅料
function XUiDlcRelinkEnhanceEquipment:IsSelfChooseCatalyst()
    return self._Control:CheckAbsorbMaterialIsSelfChoose(self.CatalystItemId)
end

function XUiDlcRelinkEnhanceEquipment:RefreshPanelTip()
    local isSelfChoose = self:IsSelfChooseCatalyst()
    self.PanelTipNormal.gameObject:SetActiveEx(not isSelfChoose)
    self.PanelTipLight.gameObject:SetActiveEx(isSelfChoose)

    local tipPanel = isSelfChoose and self.PanelTipLight or self.PanelTipNormal
    local txtTips = tipPanel and tipPanel:GetObject("TxtTips")
    if not txtTips then
        return
    end

    if isSelfChoose then
        -- 自选继承X条特性
        local count = self:GetEnhanceInheritCount()
        local desc = self._Control:GetClientConfig("EquipEnhanceInheritSelfChooseTip")
        txtTips.text = string.format(desc, count)
    else
        -- 槽位数 0、1、>=2 分别对应配置索引 1、2、3。
        local slotCount = #self.ReformFactorSources
        local tipIndex = math.min(slotCount, 2) + 1
        txtTips.text = self._Control:GetClientConfig("EquipEnhanceInheritRandomTip", tipIndex)
    end
end
--endregion

--region 特性预览标题（包含主特性）
function XUiDlcRelinkEnhanceEquipment:RefreshPreviewTitle()
    if not XTool.IsNumberValid(self.MainEquipUid) then
        self.TxtNum1.text = 0
        self.TxtNum2.text = 0
        self:RefreshPreviewTitleColor(0, 0, 0)
        return
    end
    local previewCount, curSlotsNum, maxSlotsNum = self:GetPreviewFactorCount()
    -- 主词条组计入标题，但不占用强化副槽，也不参与新增预览的字色判断。
    local mainFactors = self._Control:GetEquipAllMainFactorByUid(self.MainEquipUid)
    local mainFactorCount = XTool.IsTableEmpty(mainFactors) and 0 or 1
    self.TxtNum1.text = previewCount + mainFactorCount
    self.TxtNum2.text = string.format("/%s", maxSlotsNum + mainFactorCount)
    self:RefreshPreviewTitleColor(previewCount, curSlotsNum, maxSlotsNum)
end

-- 刷新预览数量字色
function XUiDlcRelinkEnhanceEquipment:RefreshPreviewTitleColor(previewCount, curSlotsNum, maxSlotsNum)
    local colorIndex
    if previewCount == curSlotsNum then
        colorIndex = 1
    elseif previewCount <= maxSlotsNum then
        colorIndex = 2
    else
        colorIndex = 3
    end
    local colorStr = self._Control:GetClientConfig("EquipReformPreviewTitleColor", colorIndex)
    if not string.IsNilOrEmpty(colorStr) then
        self.TxtNum1.color = XUiHelper.Hexcolor2Color(colorStr)
    end
end
--endregion

--region 刷新按钮
function XUiDlcRelinkEnhanceEquipment:CanRemoveFactor()
    return self._Control:GetEquipDeputyFactorSlotsCount(self.MainEquipUid) > 0
end

function XUiDlcRelinkEnhanceEquipment:RefreshRemoveBtn()
    if self.IsDeleteMode and not self:CanRemoveFactor() then
        self:SetDeleteMode(false)
    else
        self.BtnRemove:SetButtonState(self.IsDeleteMode and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    end
end

function XUiDlcRelinkEnhanceEquipment:RefreshEnhanceBtn()
    local hasReform = self:HasReformEquip()
    local hasCatalyst = XTool.IsNumberValid(self.CatalystItemId)

    local isLocked = hasReform and self:HasLockedReformEquip()
    local previewCount, _, maxSlotsNum = self:GetPreviewFactorCount()
    local isSlotFull = hasReform and previewCount > maxSlotsNum
    self.BtnEnhance:SetDisable(not hasReform or isLocked or isSlotFull)

    -- 未放材料时沿用单件费用预览，放入后按实际件数计算。
    local absorbEquipCount = math.max(self:GetReformEquipCount(), 1)
    local needCost, _, isEnough, coinId = self._Control:GetEquipAbsorbCostInfo(self.MainEquipUid, absorbEquipCount)
    -- 图标
    local coinIcon = XDataCenter.ItemManager.GetItemIcon(coinId)
    self.BtnEnhance:SetSprite(coinIcon)
    self.BtnEnhance:SetSpriteVisible(needCost > 0)
    -- 数量/颜色
    self.BtnEnhance:ActiveTextByGroup(1, needCost > 0)
    local colorStr = self._Control:GetClientConfig("CharacterCostCountColor", isEnough and 1 or 2)
    self.BtnEnhance:SetNameAndColorByGroup(1, needCost, XUiHelper.Hexcolor2Color(colorStr))

    -- 提示文本：未选辅料提示（PanelNoticeNormal）/ 槽位不足提示（PanelNoticeWarning）
    self.PanelNoticeWarning.gameObject:SetActiveEx(hasReform and isSlotFull)
    self.PanelNoticeNormal.gameObject:SetActiveEx(hasReform and not hasCatalyst and not isSlotFull)
end

function XUiDlcRelinkEnhanceEquipment:RefreshRemoveCost()
    local templateId = self._Control:GetEquipTemplateIdByEquipUid(self.MainEquipUid)
    local quality = self._Control:GetEquipQuality(templateId)
    local needCost = self._Control:GetRemoveFactorConsumeCounts(quality)
    local itemId = self._Control:GetRemoveFactorConsumeId()
    self.RImgIcon:SetRawImageEx(XDataCenter.ItemManager.GetItemIcon(itemId))
    self.TxtCount.text = needCost

    local isEnough = XDataCenter.ItemManager.GetCount(itemId) >= needCost
    local colorStr = self._Control:GetClientConfig("CharacterCostCountColor", isEnough and 1 or 2)
    self.TxtCount.color = XUiHelper.Hexcolor2Color(colorStr)
end
--endregion

--region 强化吸收（含词条溢出确认）
---@param equipUid number 目标装备Uid
---@param absorbEquipList XDlcRelinkAbsorbEquipInfo[] 本次请求的材料快照
---@param materialId number 辅料Id，用于区分随机与自选
---@param callback function
function XUiDlcRelinkEnhanceEquipment:CheckAndConfirmAbsorbFactorOverflow(equipUid, absorbEquipList, materialId, callback)
    local wearCharacterId = self._Control:GetEquipWearCharacterId(equipUid)
    if not XTool.IsNumberValid(wearCharacterId) then
        if callback then
            callback()
        end
        return
    end
    local overflowList = self._Control:CheckAbsorbFactorLevelOverflow(wearCharacterId, absorbEquipList, materialId)
    if not XTool.IsTableEmpty(overflowList) then
        local title = self._Control:GetClientConfig("TipTitle")
        local data = self._Control:GetClientConfigParams("EquipFactorOverflowAbsorbTipContent")
        local content = data[1] or ""
        local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "EquipFactorOverflowAbsorbTip" }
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
--endregion

--region 按钮事件
function XUiDlcRelinkEnhanceEquipment:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnEnhance:AddEventListener(handler(self, self.OnBtnEnhanceClick))
    self.BtnRemove:AddEventListener(handler(self, self.OnBtnRemoveClick))
    self.BtnDetailClose:AddEventListener(handler(self, self.OnBtnDetailCloseClick))
    self.BtnHelp:AddEventListener(handler(self, self.OnBtnHelpClick))
    self.BtnAddSelect:AddEventListener(handler(self, self.OnBtnAddSelectClick))
    self.BtnMinusSelect:AddEventListener(handler(self, self.OnBtnMinusSelectClick))
end

function XUiDlcRelinkEnhanceEquipment:OnBtnBackClick()
    self:Close()
end

-- 整顿特性说明
function XUiDlcRelinkEnhanceEquipment:OnBtnHelpClick()
    local desc = self._Control:GetClientConfig("EquipEnhanceInheritHelpDesc")
    self:OnShowPanelDetail(self.BtnHelp.transform, desc)
end

-- 删除特性
function XUiDlcRelinkEnhanceEquipment:OnBtnRemoveClick()
    if not XTool.IsNumberValid(self.MainEquipUid) then
        return
    end
    if not self:CanRemoveFactor() then
        self:RefreshRemoveBtn()
        self._Control:OpenCommonTipText("EquipEnhanceNoRemovableFactorTips")
        return
    end
    self:SetDeleteMode(self.BtnRemove:GetToggleState())
end

-- 切换删除特性状态（删除态下隐藏铸造按钮与提示）
---@param isEnter boolean 是否进入删除态
function XUiDlcRelinkEnhanceEquipment:SetDeleteMode(isEnter)
    if not self.MainDetailNode then
        return
    end
    -- 刷新删除态标记与按钮状态
    self.IsDeleteMode = isEnter
    self.BtnRemove:SetButtonState(isEnter and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    -- 隐藏/恢复铸造按钮与提示
    self:RefreshDeleteModeView()
    if isEnter then
        -- 进入删除态，删除成功后刷新评分、槽位与删除态
        self.MainDetailNode:OpenDeleteFactorPanel(function()
            self:RefreshSlots()
            if self.EquipSelectNode and self.EquipSelectNode:IsNodeShow() then
                self.EquipSelectNode:SetupDynamicTable()
            end
        end)
    else
        self.MainDetailNode:CloseDeleteFactorPanel()
    end
end

-- 删除态下显示删除消耗并隐藏铸造按钮/提示，退出后恢复
function XUiDlcRelinkEnhanceEquipment:RefreshDeleteModeView()
    self.PanelBreakdown.gameObject:SetActiveEx(self.IsDeleteMode)
    if self.IsDeleteMode then
        self:RefreshRemoveCost()
        self.BtnEnhance.gameObject:SetActiveEx(false)
        self.PanelNoticeWarning.gameObject:SetActiveEx(false)
        self.PanelNoticeNormal.gameObject:SetActiveEx(false)
    else
        self.BtnEnhance.gameObject:SetActiveEx(true)
        self:RefreshEnhanceBtn()
    end
end

-- 强化（执行吸收）
function XUiDlcRelinkEnhanceEquipment:OnBtnEnhanceClick()
    if not self:HasReformEquip() then
        self._Control:OpenCommonTipText("EquipReformAbsorbNoEquipTips")
        return
    end
    if self:HasLockedReformEquip() then
        self._Control:OpenCommonTipText("EquipReformAbsorbLockTips")
        return
    end
    if self._Control:CheckEquipDeputyFactorSlotsIsFull(self.MainEquipUid) then
        self._Control:OpenCommonTipText("EquipReformAbsorbFullTips")
        return
    end
    -- 自选继承类辅料校验
    if self:IsSelfChooseCatalyst() then
        if #self.SelectedSourceIndices <= 0 then
            self._Control:OpenCommonTipText("EquipEnhanceInheritEmptyTips")
            return
        end
        -- 空槽数不足以容纳自选继承的词条
        local previewCount, _, maxSlotsNum = self:GetPreviewFactorCount()
        if previewCount > maxSlotsNum then
            self._Control:OpenCommonTipText("EquipEnhanceInheritSlotNotEnoughTips")
            return
        end
    end
    -- 消耗道具不足校验
    local _, _, isEnough, coinId = self._Control:GetEquipAbsorbCostInfo(self.MainEquipUid, self:GetReformEquipCount())
    if not isEnough then
        local costName = XDataCenter.ItemManager.GetItemName(coinId)
        local desc = string.format(self._Control:GetClientConfig("EquipEnhanceAbsorbCoinNotEnoughTips"), costName)
        self._Control:OpenCommonTipMsg(desc)
        return
    end

    local usedEquipUids = { [self.MainEquipUid] = true }
    for index = 1, self.ReformSlotCount do
        local equipUid = self.ReformEquipUids[index]
        if XTool.IsNumberValid(equipUid) then
            if usedEquipUids[equipUid] then
                XLog.Error("强化吸收失败：目标装备与消耗装备不可重复")
                return
            end
            if not self:CheckSameRelinkType(self.MainEquipUid, equipUid) then
                XLog.Error("强化吸收失败：目标装备与消耗装备类型不一致")
                return
            end
            usedEquipUids[equipUid] = true
        end
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end

    local equipUid = self.MainEquipUid
    local materialId = self.CatalystItemId or 0
    local absorbEquipList = self:GetAbsorbEquipList()
    self:CheckAndConfirmAbsorbFactorOverflow(equipUid, absorbEquipList, materialId, function()
        if XTool.UObjIsNil(self.GameObject) then
            return
        end
        if not self._Control:AbleSyncDataToMatchServer() then
            return
        end
        self._Control:RequestEquipAbsorb(equipUid, absorbEquipList, materialId, function()
            self:OnEquipAbsorbSuccess(absorbEquipList)
        end)
    end)
end

-- 回包只清理本次已消耗的装备，避免覆盖等待期间新放入的材料。
function XUiDlcRelinkEnhanceEquipment:OnEquipAbsorbSuccess(absorbEquipList)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end
    local consumedEquipUids = {}
    for _, absorbEquipInfo in ipairs(absorbEquipList) do
        consumedEquipUids[absorbEquipInfo.EquipUid] = true
    end
    for index, equipUid in ipairs(self.ReformEquipUids) do
        if consumedEquipUids[equipUid] then
            self.ReformEquipUids[index] = 0
        end
    end
    -- 库存不足时移除辅料
    if XTool.IsNumberValid(self.CatalystItemId) and self._Control:GetRelinkItemCount(self.CatalystItemId) <= 0 then
        self.CatalystItemId = 0
    end
    self:RefreshSlots()
    if self:HasReformEquip() then
        self:RefreshLeftPanel()
    else
        self:SelectSlot(self._Control.EnhanceOperateSlotType.Reform, 1)
    end
end
--endregion

--region 条件词条解锁判定
-- 主/材料详情各按所属装备的当前穿戴者判定
---@param attribute XDlcRelinkEquipAttribute
---@param ownerEquipUid number 词条所属装备Uid
---@return boolean, string 是否解锁, 未解锁时的描述
function XUiDlcRelinkEnhanceEquipment:CheckEquipFactorIsUnlock(attribute, ownerEquipUid)
    return self._Control:CheckEquipFactorIsUnlockByWearer(attribute.FactorId, ownerEquipUid)
end
--endregion

--region 气泡详情
-- 显示气泡详情
---@param targetTransform UnityEngine.RectTransform
---@param desc string|nil 说明文本；nil = 不改文本，"" = 清空文本
function XUiDlcRelinkEnhanceEquipment:OnShowPanelDetail(targetTransform, desc)
    XUiDlcRelinkBubbleTip.Show(self, targetTransform, desc)
end

-- 关闭气泡详情
function XUiDlcRelinkEnhanceEquipment:OnBtnDetailCloseClick()
    XUiDlcRelinkBubbleTip.Hide(self)
end
--endregion

return XUiDlcRelinkEnhanceEquipment
