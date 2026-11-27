---@class XUiGridDlcRelinkRoomSwitchCharacter : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkRoomSwitchCharacter = XClass(XUiNode, "XUiGridDlcRelinkRoomSwitchCharacter")

function XUiGridDlcRelinkRoomSwitchCharacter:OnStart(clickCb)
    self.ClickCb = clickCb
    self.BtnCharacter:AddEventListener(handler(self, self.OnBtnCharacterClick), true, true, 0.5)
end

function XUiGridDlcRelinkRoomSwitchCharacter:GetCharacterId()
    return self.CharacterId
end

---@param characterId number
function XUiGridDlcRelinkRoomSwitchCharacter:Refresh(characterId)
    self.CharacterId = characterId
    local styleType = self._Control:GetStyleTypeByCharacterId(characterId)
    -- 角色头像
    local template = XMVCA.XCharacter:GetCharacterTemplate(characterId)
    local fashionId = template and template.DefaultNpcFashtionId
    if XTool.IsNumberValid(fashionId) then
        self.RImgHead:SetRawImageEx(XDataCenter.FashionManager.GetFashionSmallHeadIcon(fashionId))
    end
    -- 角色职业图标
    local occupationIcon = self._Control:GetCharacterOccupationIcon(characterId, styleType)
    self.RImgType:SetRawImageEx(occupationIcon)
    -- 角色评分
    self.TxtScore.text = self._Control:GetCharacterTotalScore(characterId, styleType)
    -- 角色解锁状态
    local isUnlock = self._Control:CheckCharacterUnlock(characterId)
    if self.ImgLock then
        self.ImgLock.gameObject:SetActiveEx(not isUnlock)
    end
    -- 未解锁角色时隐藏角色评分
    self.TxtScore.transform.parent.gameObject:SetActiveEx(isUnlock)
end

-- 是否当前上阵角色
function XUiGridDlcRelinkRoomSwitchCharacter:SetNow(isNow)
    self.TxtNow.gameObject:SetActiveEx(isNow)
    self.RImgSelect.gameObject:SetActiveEx(isNow)
end

function XUiGridDlcRelinkRoomSwitchCharacter:OnBtnCharacterClick()
    if self.ClickCb then
        self.ClickCb(self.CharacterId)
    end
end

return XUiGridDlcRelinkRoomSwitchCharacter
