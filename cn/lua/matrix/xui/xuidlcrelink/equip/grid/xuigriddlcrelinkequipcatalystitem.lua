---@class XUiGridDlcRelinkEquipCatalystItem : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkEnhanceCatalystSelect
local XUiGridDlcRelinkEquipCatalystItem = XClass(XUiNode, "XUiGridDlcRelinkEquipCatalystItem")

function XUiGridDlcRelinkEquipCatalystItem:OnStart(callback, removeCallBack)
    self.CallBack = callback
    self.RemoveCallBack = removeCallBack
    self.ImgSelect.gameObject:SetActiveEx(false)
    self.BtnClick:AddEventListener(handler(self, self.OnBtnClick))
    self.BtnRemove:AddEventListener(handler(self, self.OnBtnRemoveClick))
end

function XUiGridDlcRelinkEquipCatalystItem:GetItemId()
    return self.ItemId
end

-- 刷新辅料列表项
---@param itemId number 辅料道具Id
function XUiGridDlcRelinkEquipCatalystItem:Refresh(itemId)
    self.ItemId = itemId
    if not XTool.IsNumberValid(itemId) then
        return
    end
    if self.RImgIcon then
        self.RImgIcon:SetRawImageEx(self._Control:GetItemIcon(itemId))
    end
    if self.ImgQuality then
        local qualityIcon = self._Control:GetItemQualityAssets(itemId)
        if not string.IsNilOrEmpty(qualityIcon) then
            self.ImgQuality:SetSprite(qualityIcon)
        end
    end
    if self.ImgQualityBg then
        local qualityBgIcon = self._Control:GetItemBgQualityAssets(itemId)
        if not string.IsNilOrEmpty(qualityBgIcon) then
            self.ImgQualityBg:SetSprite(qualityBgIcon)
        end
    end
    if self.TxtCount then
        self.TxtCount.text = self._Control:GetRelinkItemCount(itemId)
    end
end

function XUiGridDlcRelinkEquipCatalystItem:SetSelect(isSelect, isRemove)
    if self.ImgSelect then
        self.ImgSelect.gameObject:SetActiveEx(isSelect)
    end
    local isShowRemove = isSelect and isRemove
    self.BtnRemove.gameObject:SetActiveEx(isShowRemove)
end

function XUiGridDlcRelinkEquipCatalystItem:SetCountActive(isActive)
    if self.TxtCount then
        self.TxtCount.gameObject:SetActiveEx(isActive)
    end
end

function XUiGridDlcRelinkEquipCatalystItem:OnBtnClick()
    if self.CallBack then
        self.CallBack(self)
    end
end

function XUiGridDlcRelinkEquipCatalystItem:OnBtnRemoveClick()
    if self.RemoveCallBack then
        self.RemoveCallBack(self)
    end
end

return XUiGridDlcRelinkEquipCatalystItem
