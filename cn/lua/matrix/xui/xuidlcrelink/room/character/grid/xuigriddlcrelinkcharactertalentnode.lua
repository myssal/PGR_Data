---@class XUiGridDlcRelinkCharacterTalentNode : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkCharacterTalentNode = XClass(XUiNode, "XUiGridDlcRelinkCharacterTalentNode")

function XUiGridDlcRelinkCharacterTalentNode:OnStart(clickCb)
    self.ClickCb = clickCb
    self.BtnClick:AddEventListener(handler(self, self.OnBtnClick))
    self.Select.gameObject:SetActiveEx(false)
    self.TalentEffect.gameObject:SetActiveEx(false)
end

function XUiGridDlcRelinkCharacterTalentNode:OnDisable()
    self.TalentEffect.gameObject:SetActiveEx(false)
end

function XUiGridDlcRelinkCharacterTalentNode:GetTalentId()
    return self.TalentId
end

-- 所属分区的解锁点数需求，由天赋组下发
function XUiGridDlcRelinkCharacterTalentNode:SetRowUnlockPoint(unlockPoint)
    self.RowUnlockPoint = unlockPoint or 0
end

function XUiGridDlcRelinkCharacterTalentNode:GetRowUnlockPoint()
    return self.RowUnlockPoint or 0
end

-- 刷新节点
function XUiGridDlcRelinkCharacterTalentNode:Refresh(characterId, styleType, talentId, isRowUnlocked)
    -- 仅在切换节点时关闭特效，避免刷新时闪烁
    if self.CharacterId ~= characterId or self.StyleType ~= styleType or self.TalentId ~= talentId then
        self.TalentEffect.gameObject:SetActiveEx(false)
    end

    self.CharacterId = characterId
    self.StyleType = styleType
    self.TalentId = talentId

    local uiState = self._Control:GetTalentNodeUiState(characterId, styleType, talentId, isRowUnlocked)
    self:RefreshByUiState(uiState)
end

-- 按节点状态刷新底框显隐、图标、等级文本
function XUiGridDlcRelinkCharacterTalentNode:RefreshByUiState(uiState)
    self:RefreshStateNodes(uiState)
    self:RefreshIcon(uiState)
    self:RefreshCornerIcon(uiState)
    self:RefreshLevelText(uiState)
    self:RefreshTalentName()
end

-- 各态底框的显隐 NoApplied/Active 按配表 BottomType 切到对应的 Special 底框
function XUiGridDlcRelinkCharacterTalentNode:RefreshStateNodes(uiState)
    local isSpecial = self._Control:GetTalentBottomType(self.TalentId) == 1
    local isNoApplied = uiState == self._Control.TalentNodeUiState.NoApplied
    local isActive = uiState == self._Control.TalentNodeUiState.Active

    self.Lock.gameObject:SetActiveEx(uiState == self._Control.TalentNodeUiState.Lock)
    self.Inactive.gameObject:SetActiveEx(uiState == self._Control.TalentNodeUiState.Inactive)
    self.NoApplied.gameObject:SetActiveEx(isNoApplied and not isSpecial)
    self.NoAppliedSpecial.gameObject:SetActiveEx(isNoApplied and isSpecial)
    self.Active.gameObject:SetActiveEx(isActive and not isSpecial)
    self.ActiveSpecial.gameObject:SetActiveEx(isActive and isSpecial)
end

-- 各态底框内的图标
function XUiGridDlcRelinkCharacterTalentNode:RefreshIcon(uiState)
    local icon = self._Control:GetTalentIcon(self.TalentId)
    if string.IsNilOrEmpty(icon) then
        return
    end
    local stateNode = self:GetStateNode(uiState)
    if not stateNode then
        return
    end
    local imgIcon = stateNode:GetObject("ImgIcon")
    if imgIcon then
        imgIcon:SetSprite(icon)
    end
end

-- 已点亮/生效态显示等级文本
function XUiGridDlcRelinkCharacterTalentNode:RefreshLevelText(uiState)
    if uiState ~= self._Control.TalentNodeUiState.NoApplied and uiState ~= self._Control.TalentNodeUiState.Active then
        return
    end
    local stateNode = self:GetStateNode(uiState)
    if not stateNode then
        return
    end
    local txtTalent = stateNode:GetObject("TxtTalent")
    if txtTalent then
        local curLevel = self._Control:GetTalentLevel(self.CharacterId, self.StyleType, self.TalentId)
        local maxLevel = self._Control:GetTalentMaxLevel(self.TalentId)
        txtTalent.text = string.format("%d/%d", curLevel, maxLevel)
    end
end

-- 取当前实际展示的那个状态子 UiObject
function XUiGridDlcRelinkCharacterTalentNode:GetStateNode(uiState)
    local isSpecial = self._Control:GetTalentBottomType(self.TalentId) == 1
    if uiState == self._Control.TalentNodeUiState.Lock then
        return self.Lock
    elseif uiState == self._Control.TalentNodeUiState.Inactive then
        return self.Inactive
    elseif uiState == self._Control.TalentNodeUiState.NoApplied then
        return isSpecial and self.NoAppliedSpecial or self.NoApplied
    elseif uiState == self._Control.TalentNodeUiState.Active then
        return isSpecial and self.ActiveSpecial or self.Active
    end
    return nil
end

-- 播放天赋特效
function XUiGridDlcRelinkCharacterTalentNode:PlayTalentEffect()
    if not self:IsValid() or not self:IsNodeShow() then
        return
    end
    self.TalentEffect.gameObject:SetActiveEx(false)
    self.TalentEffect.gameObject:SetActiveEx(true)
end

function XUiGridDlcRelinkCharacterTalentNode:SetSelect(isSelect)
    self.Select.gameObject:SetActiveEx(isSelect)
end

function XUiGridDlcRelinkCharacterTalentNode:OnBtnClick()
    if self.ClickCb then
        self.ClickCb(self)
    end
end

-- 大天赋节点下方显示名称
function XUiGridDlcRelinkCharacterTalentNode:RefreshTalentName()
    -- 小节点GridTalent2没有这个文本引用
    if not self.TxtTalentName then
        return
    end

    local isSpecial = self._Control:GetTalentBottomType(self.TalentId) == 1
    self.TxtTalentName.gameObject:SetActiveEx(isSpecial)
    self.TxtTalentName.text = isSpecial and self._Control:GetTalentName(self.TalentId) or ""
end

-- 刷新当前状态下的左上角小图标
function XUiGridDlcRelinkCharacterTalentNode:RefreshCornerIcon(uiState)
    local stateNode = self:GetStateNode(uiState)
    if not stateNode then
        return
    end

    -- 从当前状态节点的UiObject引用中获取
    local imgIcon = stateNode:GetObject("ImgIcon1")
    local icon = self._Control:GetTalentCornerIcon(self.TalentId)
    local hasIcon = not string.IsNilOrEmpty(icon)

    imgIcon.gameObject:SetActiveEx(hasIcon)
    if hasIcon then
        imgIcon:SetSprite(icon)
    end
end

return XUiGridDlcRelinkCharacterTalentNode
