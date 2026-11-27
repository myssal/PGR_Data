local XUiGridDlcRelinkEquipSlot = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipSlot")
local XUiGridDlcRelinkCharacterProperty = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterProperty")
local XUiGridDlcRelinkCharacterSkill = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterSkill")

---@class XUiPanelDlcRelinkCharacterInfoOther : XUiNode
---@field private _Control XDlcRelinkControl
---@field BtnTab XUiButtonGroup
---@field BtnSwitch XUiComponent.XUiButton
local XUiPanelDlcRelinkCharacterInfoOther = XClass(XUiNode, "XUiPanelDlcRelinkCharacterInfoOther")

-- 详情页签：1装备 2技能 3属性
local TabIndex = { Equipment = 1, Skill = 2, Properties = 3 }

function XUiPanelDlcRelinkCharacterInfoOther:OnStart()
    self.GridSkill.gameObject:SetActiveEx(false)
    self.PropertyItem.gameObject:SetActiveEx(false)
    self.TagLevelMax.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkEquipSlot[]
    self.EquipSlotGridList = {}
    ---@type XUiGridDlcRelinkCharacterSkill[]
    self.SkillGridList = {}
    ---@type XUiGridDlcRelinkCharacterProperty[]
    self.PropertyGridList = {}

    self.CurSelectEquipUid = 0
    self.CurSelectEquipGrid = nil
    self.CurSelectSkillId = 0
    self.CurSelectSkillGrid = nil
    self.CurSelectTabIndex = TabIndex.Equipment

    self:RegisterUiEvents()
    self:InitBtnTab()
end

---@param member XDlcMember 克隆后的成员数据
function XUiPanelDlcRelinkCharacterInfoOther:Refresh(member)
    self.Member = member
    self.CharacterId = member:GetCharacterId()
    self.StyleType = member:GetStyleType()
    self:RefreshInfo()
    self:RefreshScore()
    self:RefreshLevel()
    self:RefreshBtn()
    local index = self._Control:GetCharacterInfoTabCache() or TabIndex.Equipment
    self.BtnTab:SelectIndex(index)
end

function XUiPanelDlcRelinkCharacterInfoOther:OnDestroy()
    self.Member = nil
end

--region 页签
function XUiPanelDlcRelinkCharacterInfoOther:InitBtnTab()
    local btnTabList = { self.BtnEquipment, self.BtnSkill, self.BtnProperties }
    self.BtnTab:Init(btnTabList, handler(self, self.OnBtnTabClick))
end

function XUiPanelDlcRelinkCharacterInfoOther:OnBtnTabClick(index)
    self.CurSelectTabIndex = index
    -- 记录页签选中
    self._Control:RecordCharacterInfoTabCache(index)
    self.PanelEquipBoard.gameObject:SetActiveEx(index == TabIndex.Equipment)
    self.PanelSkill.gameObject:SetActiveEx(index == TabIndex.Skill)
    self.PanelProperties.gameObject:SetActiveEx(index == TabIndex.Properties)

    self:CloseEquipmentGrid()
    self:CloseSkillGrid()
    self:ClosePropertyGrid()

    if index == TabIndex.Equipment then
        self:RefreshPanelEquipment()
    elseif index == TabIndex.Skill then
        self:RefreshPanelSkill()
    elseif index == TabIndex.Properties then
        self:RefreshPanelProperties()
    end
end
--endregion

--region 装备缩略面板（固定 5 槽位 GridEquipSlot1~5）
function XUiPanelDlcRelinkCharacterInfoOther:RefreshPanelEquipment()
    for index = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        local grid = self.EquipSlotGridList[index]
        if not grid then
            local slotGo = self[string.format("GridEquipSlot%d", index)]
            if not slotGo then
                XLog.Error("XUiPanelDlcRelinkCharacterInfoOther:RefreshPanelEquipment - GridEquipSlot" .. index .. " not found")
                return
            end
            grid = XUiGridDlcRelinkEquipSlot.New(slotGo, self, handler(self, self.OnEquipSlotGridClick))
            grid:SetBoardMode(true)
            self.EquipSlotGridList[index] = grid
        end
        grid:Open()
        local equipUid = self._Control.OtherDataProvider:GetEquipWearEquipUidBySlot(index)
        grid:Refresh(equipUid, index, true)
        grid:SetRedDot(false)
    end
    self.BtnEquipment:ShowReddot(false)
end

---@param grid XUiGridDlcRelinkEquipSlot
function XUiPanelDlcRelinkCharacterInfoOther:OnEquipSlotGridClick(grid)
    local slotIndex = grid:GetSlotIndex()
    local equipUid = grid:GetEquipUid()
    if not XTool.IsNumberValid(equipUid) then
        self._Control:OpenCommonTipText("NoWearEquip")
        return
    end

    if self.CurSelectEquipUid == equipUid then
        return
    end
    if self.CurSelectEquipGrid then
        self.CurSelectEquipGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectEquipGrid = grid
    self.CurSelectEquipUid = equipUid
    -- 响应穿透事件屏蔽
    for _, equipGrid in pairs(self.EquipSlotGridList) do
        equipGrid:SetRespondPassEvent(equipGrid:GetSlotIndex() ~= slotIndex)
    end
    -- 打开装备详情气泡（他人查看：气泡内自动隐藏锁定/弃置按钮）
    XLuaUiManager.Open("UiDlcRelinkBubbleEquipDetail", equipUid, self.PanelEquipBoard.transform, handler(self, self.OnBubbleEquipDetailClose), {
        IsNotSelf = true,
        IsEventPass = true,
    })
end

function XUiPanelDlcRelinkCharacterInfoOther:OnBubbleEquipDetailClose()
    if self.CurSelectEquipGrid then
        self.CurSelectEquipGrid:SetSelect(false)
    end
    self.CurSelectEquipUid = 0
    self.CurSelectEquipGrid = nil
end

function XUiPanelDlcRelinkCharacterInfoOther:CloseEquipmentGrid()
    for _, grid in pairs(self.EquipSlotGridList) do
        grid:Close()
    end
end
--endregion

--region 技能页
function XUiPanelDlcRelinkCharacterInfoOther:RefreshPanelSkill()
    local curSkillIds = self._Control:GetCharacterSkillIds(self.CharacterId, self.StyleType)
    for index, skillId in ipairs(curSkillIds) do
        local grid = self.SkillGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridSkill, self.PanelSkillContent)
            grid = XUiGridDlcRelinkCharacterSkill.New(go, self, handler(self, self.OnSkillGridClick))
            self.SkillGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(skillId, self.CharacterId, false, true)
    end
    for i = #curSkillIds + 1, #self.SkillGridList do
        self.SkillGridList[i]:Close()
    end
end

---@param grid XUiGridDlcRelinkCharacterSkill
function XUiPanelDlcRelinkCharacterInfoOther:OnSkillGridClick(grid)
    local skillId = grid:GetSkillId()
    if not XTool.IsNumberValid(skillId) then
        return
    end
    if self.CurSelectSkillId == skillId then
        return
    end
    if self.CurSelectSkillGrid then
        self.CurSelectSkillGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectSkillId = skillId
    self.CurSelectSkillGrid = grid
    -- 响应穿透事件屏蔽
    for _, skillGrid in pairs(self.SkillGridList) do
        skillGrid:SetRespondPassEvent(skillGrid:GetSkillId() ~= skillId)
    end
    -- 打开技能详情（他人查看）
    XLuaUiManager.Open("UiDlcRelinkPopupSkillDetail", skillId, self.CharacterId, grid:GetIsRemodel(), handler(self, self.OnSkillDetailClose), true)
end

function XUiPanelDlcRelinkCharacterInfoOther:OnSkillDetailClose()
    if self.CurSelectSkillGrid then
        self.CurSelectSkillGrid:SetSelect(false)
    end
    self.CurSelectSkillId = 0
    self.CurSelectSkillGrid = nil
end

function XUiPanelDlcRelinkCharacterInfoOther:CloseSkillGrid()
    for _, grid in pairs(self.SkillGridList) do
        grid:Close()
    end
end
--endregion

--region 属性页
function XUiPanelDlcRelinkCharacterInfoOther:RefreshPanelProperties()
    local totalAttributes = self._Control:GetCharacterAttributeList(self.CharacterId, true)
    local maxCount = XEnumConst.DlcRelink.MaxAttributeCount
    local loopCount = math.min(#totalAttributes, maxCount)
    local showCount = 0
    for index = 1, loopCount do
        local attribute = totalAttributes[index]
        local grid = self.PropertyGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.PropertyItem, self.Properties)
            grid = XUiGridDlcRelinkCharacterProperty.New(go, self)
            self.PropertyGridList[index] = grid
        end
        grid:Open()
        local attrValue = attribute.CharacterValue + attribute.LevelValue + attribute.TalentValue + attribute.EquipValue
        grid:Refresh(attribute.AttrStr, attrValue)
        grid:SetBg(index)
        showCount = index
    end
    for i = showCount + 1, #self.PropertyGridList do
        self.PropertyGridList[i]:Close()
    end
end

function XUiPanelDlcRelinkCharacterInfoOther:ClosePropertyGrid()
    for _, grid in pairs(self.PropertyGridList) do
        grid:Close()
    end
end
--endregion

--region 信息 / 评分 / 等级
function XUiPanelDlcRelinkCharacterInfoOther:RefreshInfo()
    self.TxtName01.text = XMVCA.XCharacter:GetCharacterFullNameStr(self.CharacterId)
    self.TxtName02.text = self._Control:GetCharacterStyleName(self.CharacterId, self.StyleType)
    local occupationIcon = self._Control:GetCharacterOccupationIconTwo(self.CharacterId, self.StyleType)
    if not string.IsNilOrEmpty(occupationIcon) then
        self.RawImage:SetRawImage(occupationIcon)
    end
    self.Txt.text = self._Control:GetCharacterOccupationName(self.CharacterId, self.StyleType)
end

-- 评分（总评分 = 装备评分 + 天赋评分）
function XUiPanelDlcRelinkCharacterInfoOther:RefreshScore()
    self.TxtScore.text = self.Member:GetRelinkTotalScore()
end

-- 角色等级
function XUiPanelDlcRelinkCharacterInfoOther:RefreshLevel()
    local curLevel = self.Member:GetRelinkCharacterLevel()
    local maxLevel = self._Control:GetCharacterMaxLevel(self.CharacterId)
    local levelDesc = self._Control:GetClientConfig("CharacterLevelDesc")
    self.TxtCurrentLevel.text = string.format(levelDesc, curLevel)
    self.TxtMaxLevel.text = string.format("/%s", maxLevel)
    local isMax = maxLevel > 0 and curLevel >= maxLevel
    if isMax then
        self.ImgCurrentProgress.fillAmount = 1
        self.TxtExp.text = self._Control:GetClientConfig("CharacterLevelMaxDesc")
    else
        local curExp = self.Member:GetRelinkCharacterExp()
        local needExp = self._Control:GetCharacterLevelExp(self.CharacterId, curLevel)
        self.ImgCurrentProgress.fillAmount = needExp > 0 and curExp / needExp or 0
        self.TxtExp.text = string.format("%s/%s", curExp, needExp)
    end
    self.TagLevelMax.gameObject:SetActiveEx(isMax)
end

function XUiPanelDlcRelinkCharacterInfoOther:RefreshBtn()
    -- 切换风格
    local styleIcon = self._Control:GetCharacterStyleIcon(self.CharacterId, self.StyleType)
    self.BtnSwitch:SetRawImageEx(styleIcon)
    self.BtnSwitch:ShowReddot(false)
end
--endregion

--region 按钮事件
function XUiPanelDlcRelinkCharacterInfoOther:RegisterUiEvents()
    self.BtnSwitch:AddEventListener(handler(self, self.OnBtnSwitchClick))
    self.BtnMore:AddEventListener(handler(self, self.OnBtnMoreClick))
end

-- 切换形态弹窗
function XUiPanelDlcRelinkCharacterInfoOther:OnBtnSwitchClick()
    XLuaUiManager.Open("UiDlcRelinkPopupSwitchCareer", self.CharacterId, self.StyleType, nil, true)
end

-- 属性详情
function XUiPanelDlcRelinkCharacterInfoOther:OnBtnMoreClick()
    XLuaUiManager.Open("UiDlcRelinkPopupCharacterAttributeDetail", self.CharacterId, true)
end
--endregion

return XUiPanelDlcRelinkCharacterInfoOther
