local XUiGridDlcRelinkEquipAttributePreview = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipAttributePreview")
---@class XUiPanelDlcRelinkChangeEquipMiddle : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkChangeEquipment
local XUiPanelDlcRelinkChangeEquipMiddle = XClass(XUiNode, "XUiPanelDlcRelinkChangeEquipMiddle")

function XUiPanelDlcRelinkChangeEquipMiddle:OnStart()
    self.GridAttribute.gameObject:SetActiveEx(false)
    ---@type XUiGridDlcRelinkEquipAttributePreview[]
    self.EquipAttributeGridList = {}
    self:RegisterUiEvents()
end

function XUiPanelDlcRelinkChangeEquipMiddle:Refresh(characterId)
    self.CharacterId = characterId
    self:BuildComparisonContext()
    self:RefreshTotalAbility()
    self:RefreshAttributes()
end

--region 对比上下文
-- 预计算对比上下文（基础态 / 显示态 / 参照态 / 加成来源）
function XUiPanelDlcRelinkChangeEquipMiddle:BuildComparisonContext()
    local baseEquipUids = self._Control:GetWearEquipUidsByCharacterId(self.CharacterId)

    local displayEquipUids, compareEquipUids
    local hasComparison = false

    if self.Parent:CheckCurrentEquipCanWear() then
        -- 选中其他装备：显示=穿戴后，参照=基础态
        displayEquipUids = self.Parent:BuildPreviewEquipUids()
        compareEquipUids = XTool.CloneEx(baseEquipUids)
        hasComparison = true
    else
        -- 无有效选中：仅显示基础态，不展示对比
        displayEquipUids = XTool.CloneEx(baseEquipUids)
        compareEquipUids = displayEquipUids
        hasComparison = false
    end

    self.DisplayEquipUids = displayEquipUids
    self.CompareEquipUids = compareEquipUids
    self.HasComparison = hasComparison
    -- 参照态特性字典（FactorId -> CurLevel），用于逐项对比
    self.CompareLevelMap = self:BuildAttributeLevelMap(compareEquipUids)
    self.SelectedFactorIdMap = hasComparison and self:BuildEquipFactorIdMap(self.Parent.CurSelectEquipUid) or {}
end

--- 收集选中装备的主、副词条，限定持平标记的展示范围
---@param equipUid number
---@return table<number, boolean>
function XUiPanelDlcRelinkChangeEquipMiddle:BuildEquipFactorIdMap(equipUid)
    local factorIdMap = {}
    for _, attribute in pairs(self._Control:GetEquipAllMainFactorByUid(equipUid)) do
        factorIdMap[attribute.FactorId] = true
    end
    for _, slot in pairs(self._Control:GetEquipAllDeputyFactorByUid(equipUid)) do
        for _, attribute in pairs(slot.Attributes) do
            factorIdMap[attribute.FactorId] = true
        end
    end
    return factorIdMap
end

-- 计算装备快照的特性等级字典（FactorId -> CurLevel，未生效词条不计入对比基准）
---@param equipUids table<number, number>
function XUiPanelDlcRelinkChangeEquipMiddle:BuildAttributeLevelMap(equipUids)
    local levelMap = {}
    if XTool.IsTableEmpty(equipUids) then
        return levelMap
    end
    local attributes = self._Control:GetEquipTotalAttributeList(self.CharacterId, equipUids)
    for _, attribute in ipairs(attributes) do
        if attribute.IsUnlock then
            levelMap[attribute.FactorId] = attribute.CurLevel
        end
    end
    return levelMap
end

-- 计算装备快照的总战力
---@param equipUids table<number, number>
function XUiPanelDlcRelinkChangeEquipMiddle:CalcTotalAbility(equipUids)
    local totalAbility = 0
    if XTool.IsTableEmpty(equipUids) then
        return totalAbility
    end
    for _, uid in pairs(equipUids) do
        if XTool.IsNumberValid(uid) then
            totalAbility = totalAbility + self._Control:GetEquipAbilityByUid(uid)
        end
    end
    return totalAbility
end
--endregion

--region 评分
function XUiPanelDlcRelinkChangeEquipMiddle:RefreshTotalAbility()
    local displayAbility = self:CalcTotalAbility(self.DisplayEquipUids)
    self.TxtLv.text = displayAbility
    self:RefreshTotalAbilityComparison(displayAbility)
end

function XUiPanelDlcRelinkChangeEquipMiddle:RefreshTotalAbilityComparison(displayAbility)
    if not self.PanelComparison then
        return
    end
    if not self.HasComparison then
        self.PanelComparison.gameObject:SetActiveEx(false)
        return
    end
    local compareAbility = self:CalcTotalAbility(self.CompareEquipUids)
    local isUp = displayAbility > compareAbility
    local isDown = displayAbility < compareAbility
    if self.ImgUp then
        self.ImgUp.gameObject:SetActiveEx(isUp)
    end
    if self.ImgDown then
        self.ImgDown.gameObject:SetActiveEx(isDown)
    end
    if self.ImgUnchange then
        self.ImgUnchange.gameObject:SetActiveEx(not isUp and not isDown)
    end
    self.PanelComparison.gameObject:SetActiveEx(true)
end
--endregion

--region 特性加成总览（预览态）
-- 构建按对比状态排序的属性项（新增项 Add 置顶）
---@return { Attribute: table, Status: number }[]
function XUiPanelDlcRelinkChangeEquipMiddle:BuildOrderedAttributeItems()
    local totalAttributes = self._Control:GetEquipTotalAttributeList(self.CharacterId, self.DisplayEquipUids)

    local items = {}
    for _, attribute in ipairs(totalAttributes) do
        local status = self._Control.ComparisonStatus.None
        -- 未生效词条保留展示，但不标记新增/提升等对比状态
        if self.HasComparison and attribute.IsUnlock then
            local compareLevel = self.CompareLevelMap and self.CompareLevelMap[attribute.FactorId]
            status = self._Control:CalcAttributeComparisonStatus(attribute.CurLevel, compareLevel)
            if status == self._Control.ComparisonStatus.Same and not self.SelectedFactorIdMap[attribute.FactorId] then
                status = self._Control.ComparisonStatus.None
            end
        end
        items[#items + 1] = { Attribute = attribute, Status = status }
    end

    if self.HasComparison then
        -- 新增项在前
        local ordered = {}
        for _, item in ipairs(items) do
            if item.Status == self._Control.ComparisonStatus.Add then
                ordered[#ordered + 1] = item
            end
        end
        for _, item in ipairs(items) do
            if item.Status ~= self._Control.ComparisonStatus.Add then
                ordered[#ordered + 1] = item
            end
        end
        items = ordered
    end
    return items
end

function XUiPanelDlcRelinkChangeEquipMiddle:RefreshAttributes()
    local items = self:BuildOrderedAttributeItems()

    for index, item in ipairs(items) do
        local grid = self.EquipAttributeGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridAttribute, self.Attribute)
            grid = XUiGridDlcRelinkEquipAttributePreview.New(go, self)
            self.EquipAttributeGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(item.Attribute, index)
        if self.HasComparison then
            grid:RefreshComparison(item.Status)
        else
            grid:HideComparison()
        end
    end
    for i = #items + 1, #self.EquipAttributeGridList do
        local grid = self.EquipAttributeGridList[i]
        if grid then
            grid:Close()
        end
    end
end
--endregion

--region 按钮
function XUiPanelDlcRelinkChangeEquipMiddle:RegisterUiEvents()
    self.BtnLv:AddEventListener(handler(self, self.OnBtnLvClick))
end

-- 打开特性加成详情弹窗
function XUiPanelDlcRelinkChangeEquipMiddle:OnBtnLvClick()
    if XTool.IsTableEmpty(self.DisplayEquipUids) then
        return
    end
    -- 顺序与外层【预览信息】一致
    local items = self:BuildOrderedAttributeItems()
    if XTool.IsTableEmpty(items) then
        return
    end
    local totalAttributes = {}
    local statusMap = {}
    for _, item in ipairs(items) do
        totalAttributes[#totalAttributes + 1] = item.Attribute
        statusMap[item.Attribute.FactorId] = item.Status
    end
    local previewContext = {
        HasComparison = self.HasComparison,
        StatusMap = statusMap,
        CompareLevelMap = self.CompareLevelMap,
    }
    XLuaUiManager.Open("UiDlcRelinkPopupEquipAttributeDetail", self.CharacterId, totalAttributes, previewContext)
end
--endregion

return XUiPanelDlcRelinkChangeEquipMiddle
