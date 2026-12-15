---@class XUiDlcRelinkPopupChooseAttribute : XLuaUi
---@field _Control XDlcRelinkControl
local XUiDlcRelinkPopupChooseAttribute = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupChooseAttribute")

function XUiDlcRelinkPopupChooseAttribute:OnAwake()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))

    self.GridCharacteristic.gameObject:SetActiveEx(false)
end

function XUiDlcRelinkPopupChooseAttribute:OnStart(quality, equipType, callBack)
    self.Quality = quality
    self.EquipType = equipType
    self.CallBack = callBack

    ---@type XUiComponent.XUiButton[]
    self.CharacteristicGridList = {}
    self:RefreshGridCharacteristic()
end

function XUiDlcRelinkPopupChooseAttribute:GetFactorIds()
    local factorIds = self._Control:GetFactorIdsByQualityType(self.Quality, self.EquipType)
    table.sort(factorIds, function(a, b)
        local orderA = self._Control:GetFactorDescOrder(a)
        local orderB = self._Control:GetFactorDescOrder(b)
        if orderA ~= orderB then
            return orderA < orderB
        end
        return a < b
    end)
    return factorIds
end

function XUiDlcRelinkPopupChooseAttribute:RefreshGridCharacteristic()
    self.CurFactorIds = self:GetFactorIds()
    if XTool.IsTableEmpty(self.CurFactorIds) then
        return
    end
    for index, factorId in ipairs(self.CurFactorIds) do
        local gridBtn = self.CharacteristicGridList[index]
        if not gridBtn then
            gridBtn = XUiHelper.Instantiate(self.GridCharacteristic, self.Content)
            self.CharacteristicGridList[index] = gridBtn
            gridBtn:AddEventListener(function()
                self:OnGridClick(index)
            end)
        end
        gridBtn.gameObject:SetActiveEx(true)
        local name = self._Control:GetFactorDescName(factorId)
        local characterIcon = self._Control:GetFactorDescCharacterIcon(factorId)
        gridBtn:SetName(name)
        local isShowIcon = not string.IsNilOrEmpty(characterIcon)
        gridBtn:SetSpriteVisible(isShowIcon)
        if isShowIcon then
            gridBtn:SetSprite(characterIcon)
        end
    end
    for index = #self.CurFactorIds + 1, #self.CharacteristicGridList do
        self.CharacteristicGridList[index].gameObject:SetActiveEx(false)
    end
end

function XUiDlcRelinkPopupChooseAttribute:OnGridClick(index)
    local factorId = self.CurFactorIds and self.CurFactorIds[index]
    if not XTool.IsNumberValid(factorId) then
        return
    end
    if self.CallBack then
        self.CallBack(factorId)
    end
    self:Close()
end

function XUiDlcRelinkPopupChooseAttribute:OnBtnCloseClick()
    self:Close()
end

return XUiDlcRelinkPopupChooseAttribute
