local XUiGridDlcRelinkEquipSlot = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipSlot")
local XUiGridDlcRelinkCharacterProperty = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterProperty")
local XUiGridDlcRelinkCharacterSkill = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterSkill")
---@class XUiPanelDlcRelinkCharacterInfo : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkCharacter
---@field BtnTab XUiButtonGroup
local XUiPanelDlcRelinkCharacterInfo = XClass(XUiNode, "XUiPanelDlcRelinkCharacterInfo")

-- 详情页签：1装备 2技能 3属性
local TabIndex = { Equipment = 1, Skill = 2, Properties = 3 }

function XUiPanelDlcRelinkCharacterInfo:OnStart()
    self.GridSkill.gameObject:SetActiveEx(false)
    self.PropertyItem.gameObject:SetActiveEx(false)
    self.TagLevelMax.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkEquipSlot[]
    self.EquipSlotGridList = {}
    ---@type XUiGridDlcRelinkCharacterSkill[]
    self.SkillGridList = {}
    ---@type XUiGridDlcRelinkCharacterProperty[]
    self.PropertyGridList = {}

    self.CurSelectSkillId = 0
    self.CurSelectSkillGrid = nil
    self.CurSelectTabIndex = TabIndex.Equipment

    self:RegisterUiEvents()
    self:InitBtnTab()
end

function XUiPanelDlcRelinkCharacterInfo:Refresh(characterId)
    self.CharacterId = characterId
    self.StyleType = self._Control:GetStyleTypeByCharacterId(characterId)
    self:RefreshInfo()
    self:RefreshScore()
    self:RefreshLevel()
    self:RefreshBtn()
    local index = self._Control:GetCharacterInfoTabCache() or TabIndex.Equipment
    self.BtnTab:SelectIndex(index)
end

function XUiPanelDlcRelinkCharacterInfo:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_SWITCH_STYLE,
    }
end

function XUiPanelDlcRelinkCharacterInfo:OnNotify(event, ...)
    local args = { ... }
    if event == XEventId.EVENT_DLC_RELINK_SWITCH_STYLE then
        if args[1] == self.CharacterId then
            self.StyleType = self._Control:GetStyleTypeByCharacterId(self.CharacterId)
            self:RefreshInfo()
            self:RefreshScore()
            self:RefreshBtn()
            self.BtnTab:SelectIndex(self.CurSelectTabIndex)
        end
    end
end

--region 页签
function XUiPanelDlcRelinkCharacterInfo:InitBtnTab()
    local btnTabList = { self.BtnEquipment, self.BtnSkill, self.BtnProperties }
    self.BtnTab:Init(btnTabList, handler(self, self.OnBtnTabClick))
end

function XUiPanelDlcRelinkCharacterInfo:OnBtnTabClick(index)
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
function XUiPanelDlcRelinkCharacterInfo:RefreshPanelEquipment()
    local isShowRedDot = false
    for index = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        local grid = self.EquipSlotGridList[index]
        if not grid then
            local slotGo = self[string.format("GridEquipSlot%d", index)]
            if not slotGo then
                XLog.Error("XUiPanelDlcRelinkCharacterInfo:RefreshPanelEquipment - GridEquipSlot" .. index .. " not found")
                return
            end
            grid = XUiGridDlcRelinkEquipSlot.New(slotGo, self)
            grid:SetBoardMode(true)
            self.EquipSlotGridList[index] = grid
        end
        grid:Open()
        local equipUid = self._Control:GetEquipUidByCharacterId(self.CharacterId, index)
        grid:Refresh(equipUid, index)
        -- 存在"未查看且更强"的可穿戴装备时显示红点
        local hasRedDot = self._Control:CheckEquipSlotHasStrongerUnviewed(self.CharacterId, index)
        isShowRedDot = isShowRedDot or hasRedDot
    end
    self.BtnEquipment:ShowReddot(isShowRedDot)
    self.BtnEquipBoard:ShowReddot(isShowRedDot)
end

function XUiPanelDlcRelinkCharacterInfo:CloseEquipmentGrid()
    for _, grid in pairs(self.EquipSlotGridList) do
        grid:Close()
    end
end
--endregion

--region 技能页
function XUiPanelDlcRelinkCharacterInfo:RefreshPanelSkill()
    local curSkillIds = self._Control:GetCharacterSkillIds(self.CharacterId, self.StyleType)
    for index, skillId in ipairs(curSkillIds) do
        local grid = self.SkillGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridSkill, self.PanelSkillContent)
            grid = XUiGridDlcRelinkCharacterSkill.New(go, self, handler(self, self.OnSkillGridClick))
            self.SkillGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(skillId, self.CharacterId)
    end
    for i = #curSkillIds + 1, #self.SkillGridList do
        self.SkillGridList[i]:Close()
    end
end

---@param grid XUiGridDlcRelinkCharacterSkill
function XUiPanelDlcRelinkCharacterInfo:OnSkillGridClick(grid)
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
        skillGrid:SetRespondPassEvent(skillGrid ~= grid)
    end
    -- 打开技能详情
    XLuaUiManager.Open("UiDlcRelinkPopupSkillDetail", skillId, self.CharacterId, grid:GetIsRemodel(), handler(self, self.OnSkillDetailClose))
end

function XUiPanelDlcRelinkCharacterInfo:OnSkillDetailClose()
    if self.CurSelectSkillGrid then
        self.CurSelectSkillGrid:SetSelect(false)
    end
    self.CurSelectSkillId = 0
    self.CurSelectSkillGrid = nil
end

function XUiPanelDlcRelinkCharacterInfo:CloseSkillGrid()
    for _, grid in pairs(self.SkillGridList) do
        grid:Close()
    end
end
--endregion

--region 属性页
function XUiPanelDlcRelinkCharacterInfo:RefreshPanelProperties()
    local totalAttributes = self._Control:GetCharacterAttributeList(self.CharacterId)
    local maxCount = XEnumConst.DlcRelink.MaxAttributeCount
    local showCount = math.min(#totalAttributes, maxCount)
    for index = 1, showCount do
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
    end
    for i = showCount + 1, #self.PropertyGridList do
        self.PropertyGridList[i]:Close()
    end
end

function XUiPanelDlcRelinkCharacterInfo:ClosePropertyGrid()
    for _, grid in pairs(self.PropertyGridList) do
        grid:Close()
    end
end
--endregion

--region 信息 / 评分 / 等级
function XUiPanelDlcRelinkCharacterInfo:RefreshInfo()
    self.TxtName01.text = XMVCA.XCharacter:GetCharacterFullNameStr(self.CharacterId)
    self.TxtName02.text = self._Control:GetCharacterStyleName(self.CharacterId, self.StyleType)
    local occupationIcon = self._Control:GetCharacterOccupationIconTwo(self.CharacterId, self.StyleType)
    if not string.IsNilOrEmpty(occupationIcon) then
        self.RawImage:SetRawImage(occupationIcon)
    end
    self.Txt.text = self._Control:GetCharacterOccupationName(self.CharacterId, self.StyleType)
end

-- 评分（总评分 = 装备评分 + 天赋评分）
function XUiPanelDlcRelinkCharacterInfo:RefreshScore()
    self.TxtScore.text = self._Control:GetCharacterTotalScore(self.CharacterId, self.StyleType)
end

-- 角色等级
function XUiPanelDlcRelinkCharacterInfo:RefreshLevel()
    local curLevel, curExp, needExp, isMax = self._Control:GetCharacterCurLevelInfo(self.CharacterId)
    local maxLevel = self._Control:GetCharacterMaxLevel(self.CharacterId)
    local levelDesc = self._Control:GetClientConfig("CharacterLevelDesc")
    self.TxtCurrentLevel.text = string.format(levelDesc, curLevel)
    self.TxtMaxLevel.text = string.format("/%s", maxLevel)
    if isMax then
        self.ImgCurrentProgress.fillAmount = 1
        self.TxtExp.text = self._Control:GetClientConfig("CharacterLevelMaxDesc")
    else
        self.ImgCurrentProgress.fillAmount = needExp > 0 and curExp / needExp or 0
        self.TxtExp.text = string.format("%s/%s", curExp, needExp)
    end
    self.BtnLevelUp.gameObject:SetActiveEx(not isMax)
    self.TagLevelMax.gameObject:SetActiveEx(isMax)
    if not isMax then
        self.BtnLevelUp:SetDisable(self._Control:IsPrepLocked())
        -- 材料足够可升级时显示红点
        self.BtnLevelUp:ShowReddot(self._Control:CheckCharacterLevelUpRedDot(self.CharacterId))
    end
end

function XUiPanelDlcRelinkCharacterInfo:RefreshBtn()
    -- 切换风格
    local styleIcon = self._Control:GetCharacterStyleIcon(self.CharacterId, self.StyleType)
    if not string.IsNilOrEmpty(styleIcon) then
        self.BtnSwitch:SetRawImage(styleIcon)
    end
    self.BtnSwitch:ShowReddot(self._Control:CheckCharacterHasAnyNewStyle(self.CharacterId))

    -- 出战
    local isOriginal = self.CharacterId == self.Parent.OriginalCharacterId
    local btnDesc = self._Control:GetClientConfig("CharacterBtnBattleDesc", isOriginal and 2 or 1)
    self.BtnBattle:SetNameByGroup(0, btnDesc)
    self.BtnBattle:SetButtonState(isOriginal and CS.UiButtonState.Disable or CS.UiButtonState.Normal)
end
--endregion

--region 按钮事件
function XUiPanelDlcRelinkCharacterInfo:RegisterUiEvents()
    self.BtnSwitch:AddEventListener(handler(self, self.OnBtnSwitchClick))
    self.BtnBattle:AddEventListener(handler(self, self.OnBtnBattleClick))
    self.BtnWiki:AddEventListener(handler(self, self.OnBtnWikiClick))
    self.BtnHelp:AddEventListener(handler(self, self.OnBtnHelpClick))
    self.BtnMore:AddEventListener(handler(self, self.OnBtnMoreClick))
    self.BtnLevelUp:AddEventListener(handler(self, self.OnBtnLevelUpClick))
    self.BtnEquipBoard:AddEventListener(handler(self, self.OnBtnEquipBoardClick))
end

function XUiPanelDlcRelinkCharacterInfo:OnBtnSwitchClick()
    XLuaUiManager.Open("UiDlcRelinkPopupSwitchCareer", self.CharacterId, self.StyleType, function()
        self:RefreshBtn()
    end)
end

function XUiPanelDlcRelinkCharacterInfo:OnBtnBattleClick()
    if self.CharacterId == self.Parent.OriginalCharacterId then
        return
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self._Control:RequestSwitchBattleCharacter(self.CharacterId, function()
        self.Parent:OnBtnBackClick()
    end)
end

function XUiPanelDlcRelinkCharacterInfo:OnBtnWikiClick()
    local wikiId = self._Control:GetCharacterJumpWikiId(self.CharacterId, self.StyleType)
    XLuaUiManager.Open("UiDlcRelinkEncyclopedia", wikiId)
end

-- 打开角色评分说明弹窗（点击去提升会关弹窗并切到对应养成页签）
function XUiPanelDlcRelinkCharacterInfo:OnBtnHelpClick()
    XLuaUiManager.Open("UiDlcRelinkLvScoreTips", self.CharacterId, self.StyleType, {
        -- 装备评分：切到角色装备页签
        OnEquipUp = function()
            self.Parent:SwitchToEquipTab()
        end,
        -- 天赋评分：切到角色天赋页签
        OnTalentUp = function()
            self.Parent:SwitchToTalentTab()
        end,
    })
end

function XUiPanelDlcRelinkCharacterInfo:OnBtnMoreClick()
    XLuaUiManager.Open("UiDlcRelinkPopupCharacterAttributeDetail", self.CharacterId)
end

-- 角色升级
function XUiPanelDlcRelinkCharacterInfo:OnBtnLevelUpClick()
    if self._Control:IsCharacterMaxLevel(self.CharacterId) then
        return
    end
    if self._Control:IsPrepLocked() then
        self._Control:OpenCommonTipCode(XCode.RelinkPrepareLocked)
        return
    end
    self.Parent:RefreshPanelLevelUpDetail()
end

-- 切换到角色装备页签
function XUiPanelDlcRelinkCharacterInfo:OnBtnEquipBoardClick()
    self.Parent:SwitchToEquipTab()
end
--endregion

return XUiPanelDlcRelinkCharacterInfo
