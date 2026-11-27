---@class XUiPanelDlcRelinkEquipChooseAttribute : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkEquipCompose
local XUiPanelDlcRelinkEquipChooseAttribute = XClass(XUiNode, "XUiPanelDlcRelinkEquipChooseAttribute")

function XUiPanelDlcRelinkEquipChooseAttribute:OnStart()
    self.BtnChoose:AddEventListener(handler(self, self.OnBtnChooseClick))
    self.BtnClear:AddEventListener(handler(self, self.OnBtnClearClick))
    self.BtnDetail:AddEventListener(handler(self, self.OnBtnDetailClick))
    self:CheckFuncUnlock()
end

function XUiPanelDlcRelinkEquipChooseAttribute:OnEnable()
    self._CurAttrId = nil
    self:UpdateAttribute()
end

function XUiPanelDlcRelinkEquipChooseAttribute:GetAttrId()
    return self._CurAttrId
end

function XUiPanelDlcRelinkEquipChooseAttribute:IsChooseAttr()
    return XTool.IsNumberValid(self._CurAttrId)
end

function XUiPanelDlcRelinkEquipChooseAttribute:CheckFuncUnlock()
    self._IsUnlock = true
    self._LockDesc = ""
    local conditionIds = self._Control:GetTargetingComposeConsumeConditionIds()
    if not XTool.IsTableEmpty(conditionIds) then
        for _, conditionId in ipairs(conditionIds) do
            self._IsUnlock, self._LockDesc = XConditionManager.CheckCondition(tonumber(conditionId))
            if not self._IsUnlock then
                return
            end
        end
    end
end

function XUiPanelDlcRelinkEquipChooseAttribute:UpdateAttribute()
    if self._CurAttrId then
        self.PanelRandom.gameObject:SetActiveEx(false)
        self.PanelNormal.gameObject:SetActiveEx(true)
        self.TxtData.text = self._Control:GetFactorDescName(self._CurAttrId)
        local characterIcon = self._Control:GetFactorDescCharacterIcon(self._CurAttrId)
        local isShowIcon = not string.IsNilOrEmpty(characterIcon)
        self.ImgAvatar.gameObject:SetActiveEx(isShowIcon)
        if isShowIcon then
            self.ImgAvatar:SetSprite(characterIcon)
        end
        self.BtnChoose.gameObject:SetActiveEx(false)
        self.BtnClear.gameObject:SetActiveEx(true)
    else
        self.PanelRandom.gameObject:SetActiveEx(true)
        self.PanelNormal.gameObject:SetActiveEx(false)
        self.BtnChoose.gameObject:SetActiveEx(true)
        local itemData = self.Parent:GetCurSelectItemData()
        local canChoose = self._IsUnlock and itemData and XTool.IsNumberValid(itemData.EquipType)
        self.BtnChoose:SetButtonState(canChoose and XUiButtonState.Normal or XUiButtonState.Disable)
        self.BtnClear.gameObject:SetActiveEx(false)
    end
end

function XUiPanelDlcRelinkEquipChooseAttribute:OnBtnChooseClick()
    if XTool.IsNumberValid(self._CurAttrId) then
        return
    end
    if not self._IsUnlock then
        self._Control:OpenCommonTipMsg(self._LockDesc)
        return
    end

    if self.Parent and self.Parent.GetCurSelectItemData then
        local itemData = self.Parent:GetCurSelectItemData()
        if not itemData then
            return
        end
        if not XTool.IsNumberValid(itemData.EquipType) then
            self._Control:OpenCommonTipCode(XCode.RelinkTargetingComposeNeedEquipType)
            return
        end
        XLuaUiManager.Open("UiDlcRelinkPopupChooseAttribute", itemData.Quality, itemData.EquipType, function(attrId)
            self._CurAttrId = attrId
            self:UpdateAttribute()
            self.Parent:OnChooseAttrChange()
        end)
    end
end

-- 清空已选词条
function XUiPanelDlcRelinkEquipChooseAttribute:ClearAttr()
    self._CurAttrId = nil
    self:UpdateAttribute()
end

function XUiPanelDlcRelinkEquipChooseAttribute:OnBtnClearClick()
    self:ClearAttr()
    self.Parent:OnChooseAttrChange()
end

function XUiPanelDlcRelinkEquipChooseAttribute:OnBtnDetailClick()
    if not XTool.IsNumberValid(self._CurAttrId) then
        return
    end
    self.Parent:OnShowPanelDetail(self.PanelNormal, self._Control:GetFactorDescDesc(self._CurAttrId))
end

return XUiPanelDlcRelinkEquipChooseAttribute
