local XUiDlcRelinkSlotDots = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkSlotDots")
local XUiPanelDlcRelinkEquipAttributeDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipAttributeDetail")
local XUiGridDlcRelinkEquipNone = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipNone")
---@class XUiPanelDlcRelinkEquipDetail : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkChangeEquipment | XUiDlcRelinkEnhanceEquipment | XUiDlcRelinkEquipDecompose
local XUiPanelDlcRelinkEquipDetail = XClass(XUiNode, "XUiPanelDlcRelinkEquipDetail")

function XUiPanelDlcRelinkEquipDetail:OnStart(isNotSelf)
    self.IsNotSelf = isNotSelf or false

    self.PanelAttribute.gameObject:SetActiveEx(false)
    self.Line.gameObject:SetActiveEx(false)
    self.GridNone.gameObject:SetActiveEx(false)
    self.Spacing.gameObject:SetActiveEx(false)

    self.BtnLock:AddEventListener(handler(self, self.OnBtnLockClick))
    self.BtnDiscard:AddEventListener(handler(self, self.OnBtnDiscardClick), true, true, 0.5)
    self.BtnDescFold:AddEventListener(handler(self, self.OnBtnDescFold))

    ---@type XUiPanelDlcRelinkEquipAttributeDetail[]
    self.EquipAttributePanelList = {}
    ---@type XUiGridDlcRelinkEquipNone[] 空槽位项
    self.EquipNoneGridList = {}
    ---@type table[] 分割线
    self.EquipLineList = {}
    ---@type table[] 副词条下方间隔
    self.EquipSpacingList = {}
    ---@type XUiDlcRelinkSlotDots
    self.SlotDots = XUiDlcRelinkSlotDots.New(self)

    -- 删除特性态
    self.IsDeleteMode = false
    self.DeleteFactorCallback = nil

    -- 自选继承勾选态
    self.IsChooseMode = false
    ---@type table<number, boolean> 已勾选的副词条槽位索引
    self.ChosenSlotDict = {}
    self.MaxChooseCount = 0

    -- 是否显示副词条空槽，默认显示
    self.ShowNone = true

    -- 是否显示词条详情
    self.IsShowDetail = self._Control:GetEquipAttrDescIsDetail()
end

-- 设置是否显示副词条空槽
function XUiPanelDlcRelinkEquipDetail:SetShowNone(isShow)
    self.ShowNone = isShow
end

function XUiPanelDlcRelinkEquipDetail:SetIsShowDetail(isShow)
    self.IsShowDetail = isShow
end

function XUiPanelDlcRelinkEquipDetail:Refresh(equipUid, isNotShowInfo)
    self.EquipUid = equipUid
    self.PreviewTemplateId = nil
    if not isNotShowInfo then
        self:RefreshEquipInfo()
        self:RefreshIsLocked()
        self:RefreshIsDiscard()
        self:RefreshIsDescFold()
    end
    self:RefreshEquipAttributes()
end

-- 仅按装备模板Id展示
---@param templateId number 装备模板Id
function XUiPanelDlcRelinkEquipDetail:RefreshByTemplateId(templateId)
    self.EquipUid = nil
    self.PreviewTemplateId = templateId
    self:RefreshEquipInfo()
    self:RefreshIsLocked()
    self:RefreshIsDiscard()
    self:RefreshIsDescFold()
    self:RefreshEquipAttributes()
end

-- 当前展示的装备模板Id
function XUiPanelDlcRelinkEquipDetail:GetCurTemplateId()
    if XTool.IsNumberValid(self.PreviewTemplateId) then
        return self.PreviewTemplateId
    end
    return self._Control:GetEquipTemplateIdByEquipUid(self.EquipUid, self.IsNotSelf)
end

-- 是否为模板预览模式
function XUiPanelDlcRelinkEquipDetail:IsPreviewMode()
    return XTool.IsNumberValid(self.PreviewTemplateId)
end

--region 装备信息
function XUiPanelDlcRelinkEquipDetail:RefreshEquipInfo()
    local templateId = self:GetCurTemplateId()
    -- 装备图标
    local equipIcon = self._Control:GetEquipIcon(templateId)
    self.RImgIcon:SetRawImageEx(equipIcon)
    -- 品质标记
    if self.ImgQuality then
        local qualityIcon = self._Control:GetEquipQualityAssetsByEquipId(templateId)
        if not string.IsNilOrEmpty(qualityIcon) then
            self.ImgQuality:SetSprite(qualityIcon)
        end
    end
    -- 品质背景
    if self.ImgQualityBg then
        local qualityBgIcon = self._Control:GetEquipBgQualityAssetsByEquipId(templateId)
        if not string.IsNilOrEmpty(qualityBgIcon) then
            self.ImgQualityBg:SetSprite(qualityBgIcon)
        end
    end
    -- 装备名称
    self.TxtName.text = self._Control:GetEquipName(templateId)
    -- 装备类型
    local equipType = self._Control:GetEquipType(templateId)
    self.ImgSlotType:SetSprite(self._Control:GetClientConfig("EquipSlotTypeIcon", equipType))
    self.TxtSlotType.text = self._Control:GetClientConfig("EquipSlotTypeName", equipType)
    -- 装备战力
    if self:IsPreviewMode() then
        self.TxtLv.text = self._Control:GetEquipTemplateTotalAbility(templateId)
    else
        self.TxtLv.text = self._Control:GetEquipAbilityByUid(self.EquipUid, self.IsNotSelf)
    end
    -- 特性槽星点
    self:RefreshFactorDots(templateId)
end

-- 特性槽位星点
function XUiPanelDlcRelinkEquipDetail:RefreshFactorDots(templateId)
    self.SlotDots:Refresh(templateId, self.EquipUid, self.IsNotSelf)
end

function XUiPanelDlcRelinkEquipDetail:RefreshIsLocked()
    if self.IsNotSelf or not XTool.IsNumberValid(self.EquipUid) then
        self.BtnLock.gameObject:SetActiveEx(false)
        return
    end
    self.BtnLock.gameObject:SetActiveEx(true)
    local isLocked = self._Control:GetEquipIsLockedByEquipUid(self.EquipUid, self.IsNotSelf)
    self.BtnLock:SetButtonState(isLocked and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiPanelDlcRelinkEquipDetail:RefreshIsDiscard()
    if not self.BtnDiscard then
        return
    end
    if self.IsNotSelf or not XTool.IsNumberValid(self.EquipUid) then
        self.BtnDiscard.gameObject:SetActiveEx(false)
        return
    end
    self.BtnDiscard.gameObject:SetActiveEx(true)
    local isDiscard = self._Control:GetEquipIsDiscardedByEquipUid(self.EquipUid, self.IsNotSelf)
    self.BtnDiscard:SetButtonState(isDiscard and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiPanelDlcRelinkEquipDetail:RefreshIsDescFold()
    if not self.BtnDescFold then
        return
    end
    self.BtnDescFold.gameObject:SetActiveEx(true)
    self.BtnDescFold:SetButtonState(self.IsShowDetail and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end
--endregion

--region 特性加成列表
function XUiPanelDlcRelinkEquipDetail:RefreshEquipAttributes()
    self:HideEquipAttributes()

    -- 自选继承勾选态：达上限后未勾选项压暗
    local reachMax = self:GetChosenSlotsCount() >= self.MaxChooseCount

    local gridIndex = 0
    -- 主属性（自选继承中，主属性对应槽位索引 0）
    local mainFactors
    if self:IsPreviewMode() then
        -- 预览态：按模板构造主属性
        mainFactors = self._Control:GetEquipTemplateMainFactors(self.PreviewTemplateId)
    else
        mainFactors = self._Control:GetEquipAllMainFactorByUid(self.EquipUid, self.IsNotSelf)
    end
    local hasMainFactor = not XTool.IsTableEmpty(mainFactors)
    if hasMainFactor then
        gridIndex = gridIndex + 1
        local node = self:EnsureAttributePanel(gridIndex)
        node:Refresh(mainFactors, gridIndex, XEnumConst.DlcRelink.MainFactorInheritSlotIndex)
        local isChosen = self.ChosenSlotDict[XEnumConst.DlcRelink.MainFactorInheritSlotIndex] or false
        node:SetChooseState(self.IsChooseMode, isChosen, reachMax)
    end

    -- 副属性：先收集有词条的槽与空槽数
    local templateId = self:GetCurTemplateId()
    local deputyNum = self._Control:GetEquipDeputyFactorMaxSlotCount(templateId)

    local factorSlots = {}
    local emptyCount = 0
    for index = 1, deputyNum do
        local slot = self._Control:GetEquipDeputyFactorByUid(self.EquipUid, index, self.IsNotSelf)
        if not slot or not slot.Attributes or #slot.Attributes == 0 then
            emptyCount = emptyCount + 1
        else
            factorSlots[#factorSlots + 1] = { Index = index, Slot = slot }
        end
    end

    -- 空槽状态列表（使用界面可返回完整列表，强化界面可超出实际空槽数）
    local noneList = self:GetNoneList(emptyCount)
    local noneCount = noneList and #noneList or 0

    -- 主副属性分割线：有主属性 且 下方有内容（词条 或 空槽）时显示
    if hasMainFactor and (#factorSlots > 0 or noneCount > 0) then
        self:EnsureLine(1)
    end

    -- 显示副词条（每条下方显示 Spacing 间隔）
    for index, data in ipairs(factorSlots) do
        gridIndex = gridIndex + 1
        local node = self:EnsureAttributePanel(gridIndex)
        node:Refresh(data.Slot.Attributes, gridIndex, data.Index)
        -- 删除态下显示该槽的删除按钮
        node:SetBtnRemoveActive(self.IsDeleteMode)
        -- 自选继承勾选态
        local isChosen = self.ChosenSlotDict[data.Index] or false
        node:SetChooseState(self.IsChooseMode, isChosen, reachMax)
        self:EnsureSpacing(index)
    end

    -- 显示空槽（GridNone 自带 Spacing）
    self:ShowNoneList(noneList)
end

-- 获取空槽状态列表（nil 表示不显示空槽）
-- 普通界面：emptyCount 个常态空槽
-- 强化界面：由 Parent:GetEquipNoneList 返回完整状态列表（可超出 emptyCount，超出项带警告角标）
---@param emptyCount number 实际空副词条槽数量
function XUiPanelDlcRelinkEquipDetail:GetNoneList(emptyCount)
    if not self.ShowNone then
        return nil
    end
    -- 使用界面返回完整列表则优先采用
    if self.Parent and self.Parent.GetEquipNoneList then
        local list = self.Parent:GetEquipNoneList(emptyCount)
        if list then
            return list
        end
    end
    -- 按实际空槽数生成常态空槽
    local list = {}
    for i = 1, emptyCount do
        list[i] = false
    end
    return list
end

-- 显示空槽列表
function XUiPanelDlcRelinkEquipDetail:ShowNoneList(noneList)
    if not noneList then
        return
    end
    for i = 1, #noneList do
        local none = self:EnsureNone(i)
        -- false 占位表示常态，转为 nil 传入
        none:Refresh(noneList[i] or nil)
    end
end

---@return XUiPanelDlcRelinkEquipAttributeDetail
function XUiPanelDlcRelinkEquipDetail:EnsureAttributePanel(index)
    local node = self.EquipAttributePanelList[index]
    if not node then
        local go = XUiHelper.Instantiate(self.PanelAttribute, self.PanelGroup)
        node = XUiPanelDlcRelinkEquipAttributeDetail.New(go, self)
        self.EquipAttributePanelList[index] = node
    end
    node:Open()
    node.Transform:SetAsLastSibling()
    return node
end

---@return XUiGridDlcRelinkEquipNone
function XUiPanelDlcRelinkEquipDetail:EnsureNone(index)
    local none = self.EquipNoneGridList[index]
    if not none then
        local go = XUiHelper.Instantiate(self.GridNone, self.PanelGroup)
        none = XUiGridDlcRelinkEquipNone.New(go, self)
        self.EquipNoneGridList[index] = none
    end
    none:Open()
    none.Transform:SetAsLastSibling()
    return none
end

function XUiPanelDlcRelinkEquipDetail:EnsureLine(index)
    local line = self.EquipLineList[index]
    if not line then
        line = XUiHelper.Instantiate(self.Line, self.PanelGroup)
        self.EquipLineList[index] = line
    end
    line.gameObject:SetActiveEx(true)
    line.transform:SetAsLastSibling()
end

-- 副词条下方间隔
function XUiPanelDlcRelinkEquipDetail:EnsureSpacing(index)
    local spacing = self.EquipSpacingList[index]
    if not spacing then
        spacing = XUiHelper.Instantiate(self.Spacing, self.PanelGroup)
        self.EquipSpacingList[index] = spacing
    end
    spacing.gameObject:SetActiveEx(true)
    spacing.transform:SetAsLastSibling()
end

function XUiPanelDlcRelinkEquipDetail:HideEquipAttributes()
    for _, node in pairs(self.EquipAttributePanelList) do
        node:Close()
    end
    for _, none in pairs(self.EquipNoneGridList) do
        none:Close()
    end
    for _, line in pairs(self.EquipLineList) do
        line.gameObject:SetActiveEx(false)
    end
    for _, spacing in pairs(self.EquipSpacingList) do
        spacing.gameObject:SetActiveEx(false)
    end
end
--endregion

--region 按钮
-- 锁定/解锁装备
function XUiPanelDlcRelinkEquipDetail:OnBtnLockClick()
    if self.IsNotSelf or not XTool.IsNumberValid(self.EquipUid) then
        return
    end
    local isLocked = self._Control:GetEquipIsLockedByEquipUid(self.EquipUid)
    local callback = function()
        self:RefreshIsLocked()
        self:RefreshIsDiscard()
    end
    if isLocked then
        self._Control:RequestUnlockEquip(self.EquipUid, callback)
    else
        self._Control:RequestLockEquip(self.EquipUid, callback)
    end
end

-- 弃置/取消弃置装备
function XUiPanelDlcRelinkEquipDetail:OnBtnDiscardClick()
    if self.IsNotSelf or not XTool.IsNumberValid(self.EquipUid) then
        return
    end
    local isDiscard = self._Control:GetEquipIsDiscardedByEquipUid(self.EquipUid)
    local callback = function()
        self:RefreshIsDiscard()
        self:RefreshIsLocked()
    end
    self._Control:RequestEquipDiscardSign(self.EquipUid, not isDiscard, callback)
end

-- 词条详情折叠
function XUiPanelDlcRelinkEquipDetail:OnBtnDescFold()
    self.IsShowDetail = not self.IsShowDetail
    self:RefreshEquipAttributes()
    self:RefreshIsDescFold()
    self._Control:SetEquipAttrDescIsDetail(self.IsShowDetail)
    if self.Parent and self.Parent.OnEquipDetailLayoutChanged then
        self.Parent:OnEquipDetailLayoutChanged()
    end
end
--endregion

--region 删除特性
-- 进入删除态：显示各副词条槽的删除按钮
---@param callback function 删除成功后的回调
function XUiPanelDlcRelinkEquipDetail:OpenDeleteFactorPanel(callback)
    self.IsDeleteMode = true
    self.DeleteFactorCallback = callback
    self:RefreshEquipAttributes()
end

-- 退出删除态：隐藏所有删除按钮
function XUiPanelDlcRelinkEquipDetail:CloseDeleteFactorPanel()
    self.IsDeleteMode = false
    self.DeleteFactorCallback = nil
    self:RefreshEquipAttributes()
end

-- 副词条槽删除按钮点击
---@param slotIndex number
function XUiPanelDlcRelinkEquipDetail:OnAttributeRemoveClick(slotIndex)
    if self.IsNotSelf or not XTool.IsNumberValid(self.EquipUid) then
        return
    end
    if not XTool.IsNumberValid(slotIndex) then
        return
    end
    -- 删除确认弹窗
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("EquipReformDeleteConfirmTipContent")
    local content = data[1] or ""
    local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "EquipReformDeleteConfirm" }
    content = self:GetDeleteFactorDescText(slotIndex, content)
    self._Control:OpenCommonTipDialog(title, content, nil, function()
        self:RequestRemoveFactor(slotIndex)
    end, extraData)
end

-- 获取删除弹框描述文本
function XUiPanelDlcRelinkEquipDetail:GetDeleteFactorDescText(slotIndex, content)
    local templateId = self._Control:GetEquipTemplateIdByEquipUid(self.EquipUid, self.IsNotSelf)
    local quality = self._Control:GetEquipQuality(templateId)
    local count = self._Control:GetRemoveFactorConsumeCounts(quality)
    local itemId = self._Control:GetRemoveFactorConsumeId()
    local itemName = XDataCenter.ItemManager.GetItemName(itemId)

    local slotsValue = self._Control:GetEquipDeputyFactorByUid(self.EquipUid, slotIndex, self.IsNotSelf)
    local factorNames = {}
    if slotsValue and slotsValue.Attributes then
        for _, attribute in ipairs(slotsValue.Attributes) do
            factorNames[#factorNames + 1] = self._Control:GetFactorDescName(attribute.FactorId)
        end
    end
    local factorsText = table.concat(factorNames, " + ")
    return string.format(content, count, itemName, factorsText)
end

-- 执行删除请求
---@param slotIndex number 副词条槽位索引
function XUiPanelDlcRelinkEquipDetail:RequestRemoveFactor(slotIndex)
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self._Control:RequestEquipRemoveFactor(self.EquipUid, slotIndex, function()
        self._Control:OpenCommonLeftTipDialog(self._Control:GetClientConfig("EquipReformDeleteSuccessTips"))
        self:RefreshEquipAttributes()
        if self.DeleteFactorCallback then
            self.DeleteFactorCallback()
        end
    end)
end
--endregion

--region 自选继承勾选
-- 设置自选继承勾选模式（消耗装备详情用）
---@param isOn boolean 是否开启勾选模式
---@param maxCount number 最多可勾选数
---@param callback function 勾选变化回调
---@param chosenSlots number[] 宿主当前已选槽位
function XUiPanelDlcRelinkEquipDetail:SetChooseMode(isOn, maxCount, callback, chosenSlots)
    self.IsChooseMode = isOn or false
    self.MaxChooseCount = maxCount or 0
    self.ChooseCallback = callback
    self.ChosenSlotDict = {}
    if isOn and not XTool.IsTableEmpty(chosenSlots) then
        for _, slotIndex in ipairs(chosenSlots) do
            self.ChosenSlotDict[slotIndex] = true
        end
    end
end

-- 获取已勾选的槽位索引数组
function XUiPanelDlcRelinkEquipDetail:GetChosenSlots()
    local list = {}
    for slotIndex, chosen in pairs(self.ChosenSlotDict) do
        if chosen then
            list[#list + 1] = slotIndex
        end
    end
    table.sort(list)
    return list
end

function XUiPanelDlcRelinkEquipDetail:GetChosenSlotsCount()
    local count = 0
    for _, chosen in pairs(self.ChosenSlotDict) do
        if chosen then
            count = count + 1
        end
    end
    return count
end

-- 词条项勾选点击
---@param slotIndex number 词条槽位索引（0=主属性，1+=副词条槽）
function XUiPanelDlcRelinkEquipDetail:OnAttributeChooseClick(slotIndex)
    if self.ChosenSlotDict[slotIndex] then
        self.ChosenSlotDict[slotIndex] = nil
    else
        -- 达到上限则不可再勾选
        if self:GetChosenSlotsCount() >= self.MaxChooseCount then
            return false
        end
        self.ChosenSlotDict[slotIndex] = true
    end
    self:RefreshEquipAttributes()
    if self.ChooseCallback then
        self.ChooseCallback(self:GetChosenSlots())
    end
    return true
end
--endregion

return XUiPanelDlcRelinkEquipDetail
