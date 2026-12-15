local XUiGridDlcRelinkCharacterLevelUpProperty = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterLevelUpProperty")
local XUiGridDlcRelinkCharacterLevelUpTalent = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterLevelUpTalent")

---@class XUiDlcRelinkLevelUpTips : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkLevelUpTips = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkLevelUpTips")

function XUiDlcRelinkLevelUpTips:OnAwake()
    self.PropertyItem.gameObject:SetActiveEx(false)
    self.TalentItem.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkCharacterLevelUpProperty[]
    self.PropertyGridList = {}
    ---@type XUiGridDlcRelinkCharacterLevelUpTalent
    self.TalentGridNode = nil
    self:RegisterUiEvents()
end

--- 升级成功后打开
---@param characterId number 角色Id
---@param oldLevel number 升级前等级
---@param newLevel number 升级后等级
---@param gainedTalentPoint number 本次获得天赋点
function XUiDlcRelinkLevelUpTips:OnStart(characterId, oldLevel, newLevel, gainedTalentPoint)
    self.CharacterId = characterId
    self.OldLevel = oldLevel
    self.NewLevel = newLevel
    self.GainedTalentPoint = gainedTalentPoint or 0
    self:Refresh()
end

function XUiDlcRelinkLevelUpTips:Refresh()
    self:RefreshLevelInfo()
    self:RefreshAttributePreview()
    self:RefreshTalentPreview()
end

--region 等级文本
function XUiDlcRelinkLevelUpTips:RefreshLevelInfo()
    local levelDesc = self._Control:GetClientConfig("CharacterLevelDesc")
    self.TxtBeforeLv.text = string.format(levelDesc, self.OldLevel)
    self.TxtAfterLv.text = string.format(levelDesc, self.NewLevel)
end
--endregion

--region 属性提升
function XUiDlcRelinkLevelUpTips:RefreshAttributePreview()
    local attrList = self._Control:GetCharacterLevelAttributeEffectList(self.CharacterId, self.OldLevel, self.NewLevel)
    local count = attrList and #attrList or 0

    self.GroupAttribute.gameObject:SetActiveEx(count > 0)

    for index = 1, count do
        local grid = self.PropertyGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.PropertyItem, self.GroupAttribute)
            grid = XUiGridDlcRelinkCharacterLevelUpProperty.New(go, self)
            self.PropertyGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(attrList[index])
        grid:SetBg(index)
    end
    for index = count + 1, #self.PropertyGridList do
        self.PropertyGridList[index]:Close()
    end
end
--endregion

--region 天赋点提升
function XUiDlcRelinkLevelUpTips:RefreshTalentPreview()
    self.GroupTalent.gameObject:SetActiveEx(self.GainedTalentPoint > 0)
    if self.GainedTalentPoint <= 0 then
        return
    end

    if not self.TalentGridNode then
        self.TalentGridNode = XUiGridDlcRelinkCharacterLevelUpTalent.New(self.TalentItem, self)
    end
    self.TalentGridNode:Open()
    self.TalentGridNode:Refresh(self.GainedTalentPoint)
end
--endregion

--region 按钮事件
function XUiDlcRelinkLevelUpTips:RegisterUiEvents()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiDlcRelinkLevelUpTips:OnBtnCloseClick()
    self:Close()
end
--endregion

return XUiDlcRelinkLevelUpTips
