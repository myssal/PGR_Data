local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiGridDlcRelinkPopupEquipAttributeDetail = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkPopupEquipAttributeDetail")
---@class XUiDlcRelinkPopupEquipAttributeDetail : XLuaUi
---@field private _Control XDlcRelinkControl
---@field PanelTab XUiButtonGroup
local XUiDlcRelinkPopupEquipAttributeDetail = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupEquipAttributeDetail")

function XUiDlcRelinkPopupEquipAttributeDetail:OnAwake()
    self.GridTab.gameObject:SetActiveEx(false)
    self.GridAttribute.gameObject:SetActiveEx(false)
    self.GridSkillAttribute.gameObject:SetActiveEx(false)
    self.GridAttribute2.gameObject:SetActiveEx(false)
    self.GridSpecialAttribute.gameObject:SetActiveEx(false)

    self:RegisterUiEvents()

    ---@type UiObject[]
    self.TabGridList = {}
    ---@type UiObject[]
    self.SkillAttributeGridList = {}
    ---@type XUiGridDlcRelinkPopupEquipAttributeDetail[]
    self.Attribute2GridList = {}
    ---@type XUiGridDlcRelinkPopupEquipAttributeDetail[]
    self.SpecialAttribute2GridList = {}
    -- 页签未生效说明文本与监听注册标记（按页签下标）
    self.TabNoEffectiveDescList = {}
    self.TabNoEffectiveRegistered = {}
end

---@param characterId number 角色Id
---@param totalAttributes XDlcRelinkDisplayFactor[] 属性列表（含未生效的条件词条）
---@param previewContext { HasComparison: boolean, StatusMap: table<number, number>, CompareLevelMap: table<number, number> } 预览对比上下文
function XUiDlcRelinkPopupEquipAttributeDetail:OnStart(characterId, totalAttributes, previewContext)
    self.CharacterId = characterId
    self.TotalAttributes = totalAttributes or {}
    self.PreviewContext = previewContext

    self.DefaultIndex = 1
    self.CurSelectIndex = 0

    self:InitPanelTab()
    self:InitDynamicTable()
end

--- 获取指定特性的预览对比状态
---@param factorId number
function XUiDlcRelinkPopupEquipAttributeDetail:GetPreviewStatus(factorId)
    if not self.PreviewContext or not self.PreviewContext.HasComparison then
        return self._Control.ComparisonStatus.None
    end
    local statusMap = self.PreviewContext.StatusMap
    if not statusMap then
        return self._Control.ComparisonStatus.None
    end
    return statusMap[factorId] or self._Control.ComparisonStatus.None
end

-- 对比时使用当前穿戴快照中的生效等级；基准缺失时不标记“当前”。
---@param attribute XDlcRelinkDisplayFactor
---@param maxLevel number
---@return number
function XUiDlcRelinkPopupEquipAttributeDetail:GetCurrentAttributeLevel(attribute, maxLevel)
    local curLevel = attribute.CurLevel
    if self:GetPreviewStatus(attribute.FactorId) ~= self._Control.ComparisonStatus.None then
        curLevel = self.PreviewContext.CompareLevelMap[attribute.FactorId] or 0
    end
    return math.min(curLevel, maxLevel)
end

function XUiDlcRelinkPopupEquipAttributeDetail:OnEnable()
    -- 角色图像
    local fashionId = XMVCA.XCharacter:GetCharacterTemplate(self.CharacterId).DefaultNpcFashtionId
    self.RImgHead:SetRawImage(XDataCenter.FashionManager.GetFashionSmallHeadIcon(fashionId))
    -- 刷新属性
    self.PanelTab:SelectIndex(self.DefaultIndex)
end

function XUiDlcRelinkPopupEquipAttributeDetail:InitPanelTab()
    local btnTabList = {}
    for index, attribute in ipairs(self.TotalAttributes) do
        local grid = self.TabGridList[index]
        if not grid then
            grid = XUiHelper.Instantiate(self.GridTab, self.PanelTab.transform)
            self.TabGridList[index] = grid
        end
        grid.gameObject:SetActiveEx(true)
        local maxLevel = self._Control:GetFactorDescMaxLevel(attribute.FactorId)
        local isMaxLevel = attribute.CurLevel >= maxLevel
        for i = 1, 3 do
            grid:GetObject("Normal" .. i).gameObject:SetActiveEx(not isMaxLevel)
            grid:GetObject("Max" .. i).gameObject:SetActiveEx(isMaxLevel)
        end
        ---@type XUiComponent.XUiButton
        local btnTab = grid:GetObject("BtnTab")
        btnTab:SetNameByGroup(0, attribute.CurLevel)
        btnTab:SetNameByGroup(1, self._Control:GetFactorDescName(attribute.FactorId))
        -- 页签对比角标
        self:RefreshTabComparison(grid, self:GetPreviewStatus(attribute.FactorId))
        -- 页签未生效警示icon
        self:RefreshTabNoEffective(grid, index, attribute)
        table.insert(btnTabList, btnTab)
    end

    self.PanelTab:Init(btnTabList, handler(self, self.OnPanelTabSelect))
end

-- 刷新页签对比角标
---@param grid UiObject
function XUiDlcRelinkPopupEquipAttributeDetail:RefreshTabComparison(grid, status)
    local panelComparison = grid:GetObject("PanelComparison", false)
    if not panelComparison then
        return
    end
    local imgUp = grid:GetObject("ImgUp", false)
    local imgUnchange = grid:GetObject("ImgUnchange", false)
    local imgAdd = grid:GetObject("ImgAdd", false)
    local imgDown = grid:GetObject("ImgDown", false)
    if imgUp then
        imgUp.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Up)
    end
    if imgUnchange then
        imgUnchange.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Same)
    end
    if imgAdd then
        imgAdd.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Add)
    end
    if imgDown then
        imgDown.gameObject:SetActiveEx(status == self._Control.ComparisonStatus.Down)
    end
    -- 仅有加成时显示角标
    panelComparison.gameObject:SetActiveEx(status ~= self._Control.ComparisonStatus.None)
end

-- 刷新页签未生效表现；按页签缓存说明
---@param grid UiObject
---@param attribute XDlcRelinkDisplayFactor
function XUiDlcRelinkPopupEquipAttributeDetail:RefreshTabNoEffective(grid, index, attribute)
    local isNoEffective = attribute.IsUnlock == false
    self.TabNoEffectiveDescList[index] = isNoEffective and (attribute.UnlockDesc or "") or ""

    ---@type XUiComponent.XUiButton
    local btnNoEffective = grid:GetObject("BtnNoEffective", false)
    if not btnNoEffective then
        return
    end
    btnNoEffective.gameObject:SetActiveEx(isNoEffective)
    -- 页签复用（TabGridList 缓存），监听只注册一次
    if not self.TabNoEffectiveRegistered[index] then
        self.TabNoEffectiveRegistered[index] = true
        btnNoEffective:AddEventListener(function()
            self:OnBtnTabNoEffectiveClick(index)
        end)
    end
end

function XUiDlcRelinkPopupEquipAttributeDetail:OnBtnTabNoEffectiveClick(index)
    local grid = self.TabGridList[index]
    if not grid then
        return
    end
    XUiDlcRelinkBubbleTip.Show(self, grid.transform, self.TabNoEffectiveDescList[index])
end

function XUiDlcRelinkPopupEquipAttributeDetail:OnPanelTabSelect(index)
    if self.CurSelectIndex == index then
        return
    end
    self.CurSelectIndex = index

    local attribute = self.TotalAttributes[index]
    if not attribute then
        return
    end

    -- 刷新属性列表
    local detailShowType = self._Control:GetFactorDescAttributeDetailShowType(attribute.FactorId)
    self.PanelAttribute.gameObject:SetActiveEx(detailShowType == XEnumConst.DlcRelink.FactorDetailShowType.Normal)
    self.PanelSkillAttribute.gameObject:SetActiveEx(detailShowType == XEnumConst.DlcRelink.FactorDetailShowType.Damage)
    self.PanelSpecialAttribute.gameObject:SetActiveEx(detailShowType == XEnumConst.DlcRelink.FactorDetailShowType.SpecialSkill)

    -- 属性描述
    local desc = self._Control:GetFactorDescDesc(attribute.FactorId)
    if detailShowType == XEnumConst.DlcRelink.FactorDetailShowType.Damage then
        self.TxtContent2.text = desc
        self:RefreshSkill()
        self:RefreshSkillAttribute(attribute)
    elseif detailShowType == XEnumConst.DlcRelink.FactorDetailShowType.SpecialSkill then
        self.TxtContent3.text = desc
        self:RefreshSpecialSkillAttribute(attribute)
    else
        self.TxtContent1.text = desc
        self:RefreshAttribute(attribute)
    end
end

function XUiDlcRelinkPopupEquipAttributeDetail:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.PanelAttributeDetails)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkPopupEquipAttributeDetail, self)
    self.DynamicTable:SetDelegate(self)
end

---@param attribute { FactorId: number, CurLevel:number }
function XUiDlcRelinkPopupEquipAttributeDetail:RefreshAttribute(attribute)
    local maxLevel = self._Control:GetFactorDescMaxLevel(attribute.FactorId)
    if maxLevel <= 0 then
        return
    end

    -- 当前与预览等级分别标记，对比角标只跟随预览等级行。
    local previewStatus = self:GetPreviewStatus(attribute.FactorId)
    local isPreview = previewStatus ~= self._Control.ComparisonStatus.None
    local curLevel = self:GetCurrentAttributeLevel(attribute, maxLevel)
    local previewLevel = math.min(attribute.CurLevel, maxLevel)

    self.AttributeLevelList = {}
    for level = 1, maxLevel do
        local isCur = (level == curLevel)
        self.AttributeLevelList[level] = {
            FactorId = attribute.FactorId,
            IsCur = isCur,
            Level = level,
            IsPreview = isPreview and level == previewLevel,
            PreviewStatus = previewStatus,
        }
    end

    self.DynamicTable:SetDataSource(self.AttributeLevelList)
    self.DynamicTable:ReloadDataSync(attribute.CurLevel)
end

---@param grid XUiGridDlcRelinkPopupEquipAttributeDetail
function XUiDlcRelinkPopupEquipAttributeDetail:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self.AttributeLevelList[index])
    end
end

function XUiDlcRelinkPopupEquipAttributeDetail:RefreshSkill()
    local styleType = self._Control:GetStyleTypeByCharacterId(self.CharacterId)
    local curSkillIds = self._Control:GetCharacterSkillIds(self.CharacterId, styleType)
    if XTool.IsTableEmpty(curSkillIds) then
        self.GridSkillAttributeList.gameObject:SetActiveEx(false)
        return
    end

    self.GridSkillAttributeList.gameObject:SetActiveEx(true)
    for index, skillId in pairs(curSkillIds) do
        local grid = self.SkillAttributeGridList[index]
        if not grid then
            grid = XUiHelper.Instantiate(self.GridSkillAttribute, self.GridSkillAttributeList)
            self.SkillAttributeGridList[index] = grid
        end
        grid.gameObject:SetActiveEx(true)
        -- 伤害
        local curDamage = self._Control:GetSkillCurrentDamage(skillId, self.CharacterId)
        local maxDamage = self._Control:GetSkillMaxDamageLimit(skillId, self.CharacterId)
        if maxDamage > 0 then
            curDamage = math.min(curDamage, maxDamage)
        end
        grid:GetObject("TxtNum").text = string.format("%s/%s", curDamage, maxDamage > 0 and maxDamage or "∞")
        grid:GetObject("TxtName").text = self._Control:GetSkillDescTypeDesc(skillId)
        grid:GetObject("Icon"):SetSprite(self._Control:GetSkillDescIcon(skillId))
    end

    for i = #curSkillIds + 1, #self.SkillAttributeGridList do
        local grid = self.SkillAttributeGridList[i]
        if grid then
            grid.gameObject:SetActiveEx(false)
        end
    end
end

---@param attribute { FactorId: number, CurLevel:number }
function XUiDlcRelinkPopupEquipAttributeDetail:RefreshSkillAttribute(attribute)
    local maxLevel = self._Control:GetFactorDescMaxLevel(attribute.FactorId)
    -- 当前与预览等级分别标记，对比角标只跟随预览等级行。
    local previewStatus = self:GetPreviewStatus(attribute.FactorId)
    local isPreview = previewStatus ~= self._Control.ComparisonStatus.None
    local curLevel = self:GetCurrentAttributeLevel(attribute, maxLevel)
    local previewLevel = math.min(attribute.CurLevel, maxLevel)
    for level = 1, maxLevel do
        local grid = self.Attribute2GridList[level]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridAttribute2, self.GridAttributeList)
            grid = XUiGridDlcRelinkPopupEquipAttributeDetail.New(go, self)
            self.Attribute2GridList[level] = grid
        end
        grid:Open()
        local isCur = (level == curLevel)
        grid:Refresh({
            FactorId = attribute.FactorId,
            IsCur = isCur,
            Level = level,
            IsPreview = isPreview and level == previewLevel,
            PreviewStatus = previewStatus,
        })
    end

    for i = maxLevel + 1, #self.Attribute2GridList do
        local grid = self.Attribute2GridList[i]
        if grid then
            grid:Close()
        end
    end
end

---@param attribute { FactorId: number, CurLevel:number }
function XUiDlcRelinkPopupEquipAttributeDetail:RefreshSpecialSkillAttribute(attribute)
    local maxLevel = self._Control:GetFactorDescMaxLevel(attribute.FactorId)
    -- 当前与预览等级分别标记，对比角标只跟随预览等级行。
    local previewStatus = self:GetPreviewStatus(attribute.FactorId)
    local isPreview = previewStatus ~= self._Control.ComparisonStatus.None
    local curLevel = self:GetCurrentAttributeLevel(attribute, maxLevel)
    local previewLevel = math.min(attribute.CurLevel, maxLevel)
    for level = 1, maxLevel do
        local grid = self.SpecialAttribute2GridList[level]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridSpecialAttribute, self.GridSpecialAttributeList)
            grid = XUiGridDlcRelinkPopupEquipAttributeDetail.New(go, self)
            self.SpecialAttribute2GridList[level] = grid
        end
        grid:Open()
        local isCur = (level == curLevel)
        grid:Refresh({
            FactorId = attribute.FactorId,
            IsCur = isCur,
            Level = level,
            IsShowSkillDesc = true,
            IsPreview = isPreview and level == previewLevel,
            PreviewStatus = previewStatus,
        })
    end

    for i = maxLevel + 1, #self.SpecialAttribute2GridList do
        local grid = self.SpecialAttribute2GridList[i]
        if grid then
            grid:Close()
        end
    end
end

function XUiDlcRelinkPopupEquipAttributeDetail:RegisterUiEvents()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    if self.BtnDetailClose then
        self.BtnDetailClose:AddEventListener(handler(self, self.OnBtnDetailCloseClick))
    end
end

function XUiDlcRelinkPopupEquipAttributeDetail:OnBtnCloseClick()
    self:Close()
end

function XUiDlcRelinkPopupEquipAttributeDetail:OnBtnDetailCloseClick()
    XUiDlcRelinkBubbleTip.Hide(self)
end

return XUiDlcRelinkPopupEquipAttributeDetail
